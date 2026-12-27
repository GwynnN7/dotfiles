#!/usr/bin/env python3
"""
novae-openrgb.py — standalone, stdlib-only OpenRGB SDK bridge for the RGB plugin.

Reads newline-delimited JSON commands on stdin and emits newline-delimited JSON
events on stdout. Speaks OpenRGB SDK protocol v0..v4 directly over TCP.
"""

from __future__ import annotations

import colorsys
import json
import math
import os
import select
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time
from dataclasses import dataclass, field
from typing import Any

ORGB_MAGIC = b"ORGB"
ORGB_HEADER = struct.Struct("<4sIII")
MAX_PROTOCOL_VERSION = 4
MAX_PACKET_SIZE = 16 * 1024 * 1024
MAX_SERVER_FAILURES = 3
LOCAL_HOSTS = ("127.0.0.1", "localhost", "::1")

PKT_REQUEST_CONTROLLER_COUNT = 0
PKT_REQUEST_CONTROLLER_DATA = 1
PKT_REQUEST_PROTOCOL_VERSION = 40
PKT_SET_CLIENT_NAME = 50
PKT_DEVICE_LIST_UPDATED = 100
PKT_UPDATE_LEDS = 1050
PKT_UPDATE_MODE = 1101

MODE_FLAG_HAS_BRIGHTNESS = 1 << 4
MODE_FLAG_HAS_PER_LED_COLOR = 1 << 5
MODE_FLAG_HAS_MODE_SPECIFIC_COLOR = 1 << 6
MODE_COLORS_NONE = 0
MODE_COLORS_PER_LED = 1
MODE_COLORS_MODE_SPECIFIC = 2

DEVICE_TYPES = (
    "Motherboard", "DRAM", "GPU", "Cooler", "LED Strip", "Keyboard", "Mouse",
    "Mouse Mat", "Headset", "Headset Stand", "Gamepad", "Light", "Speaker",
    "Virtual", "Storage", "Case", "Microphone", "Accessory", "Keypad", "Laptop",
)


# ---------------------------------------------------------------------------
# Colour math
# ---------------------------------------------------------------------------

def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else hi if v > hi else v


def _vec3(val: Any, default: tuple[float, float, float]) -> tuple[float, float, float]:
    if isinstance(val, (list, tuple)) and len(val) >= 3:
        try:
            return float(val[0]), float(val[1]), float(val[2])
        except (TypeError, ValueError):
            pass
    return default


def hex_to_rgb(h: str) -> tuple[float, float, float]:
    s = h.strip().lstrip("#")
    if len(s) == 8:  # Qt #AARRGGBB
        s = s[2:]
    if len(s) != 6:
        return 0.0, 0.0, 0.0
    try:
        return int(s[0:2], 16) / 255.0, int(s[2:4], 16) / 255.0, int(s[4:6], 16) / 255.0
    except ValueError:
        return 0.0, 0.0, 0.0


def rgb_to_hex(r: int, g: int, b: int) -> str:
    return f"#{r:02x}{g:02x}{b:02x}"


def _kelvin_raw(kelvin: float) -> tuple[float, float, float]:
    """Tanner Helland colour temperature approximation."""
    t = clamp(kelvin, 1000.0, 40000.0) / 100.0
    r = 1.0 if t <= 66.0 else clamp(329.698727446 * ((t - 60.0) ** -0.1332047592) / 255.0)
    if t <= 66.0:
        g = 0.0 if t <= 1.0 else clamp((99.4708025861 * math.log(t) - 161.1195681661) / 255.0)
    else:
        g = clamp(288.1221695283 * ((t - 60.0) ** -0.0755148492) / 255.0)
    if t >= 66.0:
        b = 1.0
    elif t <= 19.0:
        b = 0.0
    else:
        b = clamp((138.5177312231 * math.log(t - 10.0) - 305.0447927307) / 255.0)
    return r, g, b


_KELVIN_6500 = _kelvin_raw(6500.0)


def kelvin_multipliers(kelvin: float) -> tuple[float, float, float]:
    r, g, b = _kelvin_raw(kelvin)
    br, bg, bb = _KELVIN_6500
    return (r / br if br else r, g / bg if bg else g, b / bb if bb else b)


def _gain_gamma(r: float, g: float, b: float, cfg: dict[str, Any]) -> tuple[float, float, float]:
    gain = _vec3(cfg.get("gain"), (1.0, 1.0, 1.0))
    gamma = _vec3(cfg.get("gamma"), (1.0, 1.0, 1.0))
    res = []
    for v, gn, gm in zip((r, g, b), gain, gamma):
        v = clamp(v * gn)
        res.append(v ** max(0.05, gm) if v > 0.0 else 0.0)
    return res[0], res[1], res[2]


def apply_global_correction(
    r: float, g: float, b: float, gc: dict[str, Any], hue_corrections: list[dict[str, Any]],
) -> tuple[float, float, float]:
    gain = _vec3(gc.get("gain"), (1.0, 1.0, 1.0))
    brightness = clamp(float(gc.get("brightness", 1.0)), 0.0, 2.0)
    gamma = max(0.05, float(gc.get("gamma", 1.0)))
    kr, kg, kb = kelvin_multipliers(float(gc.get("colorTemperature", 6500.0)))

    r, g, b = (
        clamp((clamp(v * gn * brightness) ** gamma if v * gn * brightness > 0.0 else 0.0) * k)
        for v, gn, k in zip((r, g, b), gain, (kr, kg, kb))
    )

    h, s, _ = colorsys.rgb_to_hsv(r, g, b)
    for hc in hue_corrections:
        if not isinstance(hc, dict):
            continue
        hc_gain = _vec3(hc.get("gain"), (1.0, 1.0, 1.0))
        if hc.get("saturationMax") is not None:
            if s > float(hc["saturationMax"]):
                continue
            mults = hc_gain
        else:
            center = float(hc.get("hueCenter", 0.0)) % 1.0
            half = max(1e-4, float(hc.get("hueWidth", 0.1))) / 2.0
            dist = min(abs(h - center), 1.0 - abs(h - center))
            if dist > half:
                continue
            w = 1.0 - dist / half
            mults = (1.0 + w * (hc_gain[0] - 1.0), 1.0 + w * (hc_gain[1] - 1.0), 1.0 + w * (hc_gain[2] - 1.0))
        r, g, b = clamp(r * mults[0]), clamp(g * mults[1]), clamp(b * mults[2])

    return r, g, b


def compute_rgb(
    base_rgb: tuple[float, float, float],
    dev_cfg: dict[str, Any],
    gc: dict[str, Any],
    hue_corrections: list[dict[str, Any]],
    zone_cfg: dict[str, Any] | None = None,
    apply_global: bool = True,
) -> tuple[int, int, int]:
    """Pipeline: saturation -> per-device gain/gamma -> global -> per-zone -> black_point."""
    r, g, b = base_rgb
    if r <= 0.0 and g <= 0.0 and b <= 0.0:
        return 0, 0, 0

    sat = float(gc.get("saturation", 1.0))
    if abs(sat - 1.0) >= 1e-6:
        h, s, v = colorsys.rgb_to_hsv(r, g, b)
        r, g, b = colorsys.hsv_to_rgb(h, clamp(s * sat), v)

    r, g, b = _gain_gamma(r, g, b, dev_cfg)
    if apply_global:
        r, g, b = apply_global_correction(r, g, b, gc, hue_corrections)

    bp = _vec3(dev_cfg.get("blackPoint"), (0.0, 0.0, 0.0))
    if zone_cfg:
        if zone_cfg.get("skip"):
            return 0, 0, 0
        r, g, b = _gain_gamma(r, g, b, zone_cfg)
        if "blackPoint" in zone_cfg:
            bp = _vec3(zone_cfg.get("blackPoint"), bp)

    # Apply minimum PWM floor only to non-zero channels
    r = max(r, bp[0]) if r > 0.0 else 0.0
    g = max(g, bp[1]) if g > 0.0 else 0.0
    b = max(b, bp[2]) if b > 0.0 else 0.0
    return int(round(clamp(r) * 255)), int(round(clamp(g) * 255)), int(round(clamp(b) * 255))


# ---------------------------------------------------------------------------
# OpenRGB SDK binary TCP client (pure stdlib, protocol v0..v4)
# ---------------------------------------------------------------------------

class _Reader:
    def __init__(self, data: bytes) -> None:
        self._data = data
        self._pos = 0

    def unpack(self, fmt: str) -> tuple[Any, ...]:
        st = struct.Struct(fmt)
        if self._pos + st.size > len(self._data):
            raise ValueError("Truncated OpenRGB packet")
        vals = st.unpack_from(self._data, self._pos)
        self._pos += st.size
        return vals

    def string(self) -> str:
        (length,) = self.unpack("<H")
        if self._pos + length > len(self._data):
            raise ValueError("Truncated OpenRGB string")
        raw = self._data[self._pos : self._pos + length]
        self._pos += length
        return raw.rstrip(b"\x00").decode("utf-8", errors="replace")

    def skip(self, n: int) -> None:
        if self._pos + n > len(self._data):
            raise ValueError("Truncated OpenRGB payload")
        self._pos += n


def _pack_string(text: str) -> bytes:
    raw = text.encode("utf-8") + b"\x00"
    return struct.pack("<H", len(raw)) + raw


@dataclass
class ModeInfo:
    index: int
    name: str
    value: int
    flags: int
    speed_min: int
    speed_max: int
    brightness_min: int
    brightness_max: int
    colors_min: int
    colors_max: int
    speed: int
    brightness: int
    direction: int
    color_mode: int
    colors: list[tuple[int, int, int]] = field(default_factory=list)

    def effective_color_mode(self) -> int:
        if self.color_mode in (MODE_COLORS_PER_LED, MODE_COLORS_MODE_SPECIFIC):
            return self.color_mode
        if self.flags & MODE_FLAG_HAS_PER_LED_COLOR:
            return MODE_COLORS_PER_LED
        if self.flags & MODE_FLAG_HAS_MODE_SPECIFIC_COLOR:
            return MODE_COLORS_MODE_SPECIFIC
        return self.color_mode

    def pack(
        self,
        proto: int,
        color_override: tuple[int, int, int] | None = None,
        brightness_override: int | None = None,
    ) -> bytes:
        brightness = self.brightness
        if self.flags & MODE_FLAG_HAS_BRIGHTNESS:
            if brightness_override is not None:
                brightness = max(self.brightness_min, min(self.brightness_max, brightness_override))
            elif self.brightness_max > 0:
                brightness = self.brightness_max

        color_mode = self.effective_color_mode()
        colors = list(self.colors)
        if color_override is not None and color_mode == MODE_COLORS_MODE_SPECIFIC:
            count = max(len(colors), self.colors_min, 1)
            if self.colors_max > 0:
                count = min(count, self.colors_max)
            colors = [color_override] * count

        parts = [
            _pack_string(self.name),
            struct.pack("<iIII", self.value, self.flags, self.speed_min, self.speed_max),
        ]
        if proto >= 3:
            parts.append(struct.pack("<II", self.brightness_min, self.brightness_max))
        parts.append(struct.pack("<III", self.colors_min, self.colors_max, self.speed))
        if proto >= 3:
            parts.append(struct.pack("<I", brightness))
        parts.append(struct.pack("<IIH", self.direction, color_mode, len(colors)))
        parts.extend(struct.pack("<BBBB", r, g, b, 0) for r, g, b in colors)
        return b"".join(parts)


@dataclass
class ZoneInfo:
    name: str
    start_idx: int
    leds_count: int


@dataclass
class DeviceInfo:
    index: int
    key: str
    name: str
    vendor: str
    device_type: str
    active_mode: int
    modes: list[ModeInfo]
    zones: list[ZoneInfo]
    led_count: int
    dimmed_off: bool = False

    def mode_by_name(self, name: str) -> ModeInfo | None:
        low = name.lower()
        return next((m for m in self.modes if m.name.lower() == low), None)

    def preferred_mode(self, requested: str) -> ModeInfo | None:
        if requested:
            found = self.mode_by_name(requested)
            if found is not None:
                return found
        for fallback in ("direct", "static", "custom"):
            found = self.mode_by_name(fallback)
            if found is not None:
                return found
        for m in self.modes:
            if m.effective_color_mode() in (MODE_COLORS_PER_LED, MODE_COLORS_MODE_SPECIFIC):
                return m
        return self.modes[0] if self.modes else None

    def to_dict(self) -> dict[str, Any]:
        active = self.modes[self.active_mode].name if 0 <= self.active_mode < len(self.modes) else ""
        return {
            "key": self.key,
            "index": self.index,
            "name": self.name,
            "vendor": self.vendor,
            "type": self.device_type,
            "activeMode": active,
            "modes": [m.name for m in self.modes],
            "ledCount": self.led_count,
            "zones": [{"name": z.name, "ledsCount": z.leds_count} for z in self.zones],
        }


class OpenRGBClient:
    """Minimal synchronous OpenRGB SDK TCP client (protocol v0..v4)."""

    def __init__(self, host: str = "127.0.0.1", port: int = 6742, timeout: float = 2.0) -> None:
        self.host = host
        self.port = port
        self.timeout = timeout
        self.sock: socket.socket | None = None
        self.protocol_version = 0
        self.devices: list[DeviceInfo] = []
        self.list_dirty = False
        self._connect()

    def _connect(self) -> None:
        s = socket.create_connection((self.host, self.port), timeout=self.timeout)
        s.settimeout(self.timeout)
        try:
            s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        except OSError:
            pass
        self.sock = s

        self._send(0, PKT_REQUEST_PROTOCOL_VERSION, struct.pack("<I", MAX_PROTOCOL_VERSION))
        try:
            self.sock.settimeout(0.6)
            _, _, payload = self._recv(expected_pkt=PKT_REQUEST_PROTOCOL_VERSION)
            self.protocol_version = min(MAX_PROTOCOL_VERSION, struct.unpack("<I", payload[:4])[0])
        except (TimeoutError, socket.timeout):
            self.protocol_version = 0
        finally:
            self.sock.settimeout(self.timeout)

        self._send(0, PKT_SET_CLIENT_NAME, b"novae-rgb\x00")
        self.refresh_devices()

    def close(self) -> None:
        if self.sock is not None:
            try:
                self.sock.close()
            except OSError:
                pass
            self.sock = None

    def _send(self, dev_idx: int, pkt_id: int, payload: bytes = b"") -> None:
        if self.sock is None:
            raise ConnectionError("Not connected to OpenRGB")
        self.sock.sendall(ORGB_HEADER.pack(ORGB_MAGIC, dev_idx, pkt_id, len(payload)) + payload)

    def _recv_exact(self, n: int) -> bytes:
        if self.sock is None:
            raise ConnectionError("Not connected to OpenRGB")
        buf = bytearray()
        while len(buf) < n:
            chunk = self.sock.recv(n - len(buf))
            if not chunk:
                raise ConnectionResetError("OpenRGB server closed connection")
            buf.extend(chunk)
        return bytes(buf)

    def _recv(self, expected_pkt: int | None = None) -> tuple[int, int, bytes]:
        while True:
            magic, dev_idx, pkt_id, size = ORGB_HEADER.unpack(self._recv_exact(ORGB_HEADER.size))
            if magic != ORGB_MAGIC:
                raise ValueError(f"Invalid OpenRGB magic: {magic!r}")
            if size > MAX_PACKET_SIZE:
                raise ValueError(f"OpenRGB packet too large: {size}")
            payload = self._recv_exact(size) if size else b""
            if pkt_id == PKT_DEVICE_LIST_UPDATED:
                self.list_dirty = True
                if expected_pkt is not None and expected_pkt != pkt_id:
                    continue
            if expected_pkt is not None and pkt_id != expected_pkt:
                raise ValueError(f"Unexpected OpenRGB packet {pkt_id}, expected {expected_pkt}")
            return dev_idx, pkt_id, payload

    def poll_notifications(self) -> bool:
        """Drain all queued unsolicited server packets without blocking."""
        if self.sock is None:
            return False
        old_timeout = self.sock.gettimeout()
        self.sock.settimeout(0.2)
        try:
            while select.select([self.sock], [], [], 0.0)[0]:
                self._recv()
        finally:
            if self.sock is not None:
                self.sock.settimeout(old_timeout)
        return self.list_dirty

    def refresh_devices(self) -> list[DeviceInfo]:
        self.list_dirty = False
        self._send(0, PKT_REQUEST_CONTROLLER_COUNT)
        _, _, payload = self._recv(expected_pkt=PKT_REQUEST_CONTROLLER_COUNT)
        (count,) = struct.unpack("<I", payload[:4])

        raw: list[DeviceInfo] = []
        req = struct.pack("<I", self.protocol_version) if self.protocol_version >= 1 else b""
        for idx in range(count):
            self._send(idx, PKT_REQUEST_CONTROLLER_DATA, req)
            _, _, data = self._recv(expected_pkt=PKT_REQUEST_CONTROLLER_DATA)
            raw.append(self._parse_controller(idx, data))

        # Assign stable keys: "<name>" if unique, "<name> #<n>" if duplicated
        counts: dict[str, int] = {}
        for d in raw:
            counts[d.name] = counts.get(d.name, 0) + 1
        seen: dict[str, int] = {}
        for d in raw:
            if counts[d.name] > 1:
                n = seen.get(d.name, 0)
                seen[d.name] = n + 1
                d.key = f"{d.name} #{n}"
            else:
                d.key = d.name

        self.devices = raw
        return raw

    def _parse_controller(self, idx: int, data: bytes) -> DeviceInfo:
        r = _Reader(data)
        proto = self.protocol_version
        _, dev_type_id = r.unpack("<Ii")
        name = r.string()
        vendor = r.string() if proto >= 1 else ""
        for _ in range(4):  # description, version, serial, location
            r.string()

        num_modes, active_mode = r.unpack("<Hi")
        modes: list[ModeInfo] = []
        for m_idx in range(num_modes):
            m_name = r.string()
            m_val, m_flags, s_min, s_max = r.unpack("<iIII")
            b_min, b_max = r.unpack("<II") if proto >= 3 else (0, 0)
            c_min, c_max, speed = r.unpack("<III")
            (brightness,) = r.unpack("<I") if proto >= 3 else (0,)
            direction, color_mode, num_colors = r.unpack("<IIH")
            colors = [r.unpack("<BBBB")[:3] for _ in range(num_colors)]
            modes.append(ModeInfo(
                m_idx, m_name, m_val, m_flags, s_min, s_max,
                b_min, b_max, c_min, c_max, speed, brightness, direction, color_mode, colors,
            ))

        (num_zones,) = r.unpack("<H")
        zones: list[ZoneInfo] = []
        led_offset = 0
        for _ in range(num_zones):
            z_name = r.string()
            _, _, _, leds_count, matrix_len = r.unpack("<iIIIH")
            if matrix_len > 0:
                r.skip(matrix_len)
            if proto >= 4:
                (num_segments,) = r.unpack("<H")
                for _ in range(num_segments):
                    r.string()
                    r.skip(12)  # type (i32) + start_idx (u32) + leds_count (u32)
            zones.append(ZoneInfo(z_name, led_offset, leds_count))
            led_offset += leds_count

        (num_leds,) = r.unpack("<H")
        for _ in range(num_leds):
            r.string()
            r.skip(4)

        dev_type = DEVICE_TYPES[dev_type_id] if 0 <= dev_type_id < len(DEVICE_TYPES) else "Device"
        return DeviceInfo(idx, name, name, vendor, dev_type, active_mode, modes, zones, num_leds)

    def set_mode(
        self,
        dev: DeviceInfo,
        mode: ModeInfo,
        color_override: tuple[int, int, int] | None = None,
        brightness_override: int | None = None,
    ) -> None:
        body = struct.pack("<i", mode.index) + mode.pack(
            self.protocol_version, color_override=color_override, brightness_override=brightness_override,
        )
        self._send(dev.index, PKT_UPDATE_MODE, struct.pack("<I", 4 + len(body)) + body)
        dev.active_mode = mode.index

    def update_leds(self, dev: DeviceInfo, colors: list[tuple[int, int, int]]) -> None:
        buf = bytearray(struct.pack("<IH", 6 + len(colors) * 4, len(colors)))
        for r, g, b in colors:
            buf.extend((r, g, b, 0))
        self._send(dev.index, PKT_UPDATE_LEDS, bytes(buf))


# ---------------------------------------------------------------------------
# Bridge coordinator
# ---------------------------------------------------------------------------

def emit(obj: dict[str, Any]) -> None:
    try:
        sys.stdout.write(json.dumps(obj, separators=(",", ":")) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        pass


def resolve_device_cfg(dev: DeviceInfo, devices_cfg: dict[str, Any]) -> dict[str, Any]:
    exact = devices_cfg.get(dev.key)
    base = devices_cfg.get(dev.name) if dev.key != dev.name else None
    if isinstance(exact, dict) and isinstance(base, dict):
        return {**base, **exact}
    if isinstance(exact, dict):
        return exact
    if isinstance(base, dict):
        return base
    return {}


def apply_device(
    client: OpenRGBClient,
    dev: DeviceInfo,
    base_rgb: tuple[float, float, float],
    dc: dict[str, Any],
    gc: dict[str, Any],
    hue_corrections: list[dict[str, Any]],
    apply_global: bool,
) -> tuple[str, str]:
    """Apply colour/mode to one device. Returns (output_hex, active_mode_name)."""
    requested_mode = str(dc.get("mode") or gc.get("mode") or "direct")
    mode = dev.preferred_mode(requested_mode)
    force_mode = bool(dc.get("forceMode", False))
    zones_cfg = dc.get("zones") if isinstance(dc.get("zones"), dict) else {}

    device_rgb = compute_rgb(base_rgb, dc, gc, hue_corrections, apply_global=apply_global)
    mode_name = mode.name if mode is not None else ""

    # Treat as full blackout only when source is black, or device + all zones are black
    is_blackout = base_rgb == (0.0, 0.0, 0.0)
    if not is_blackout and device_rgb == (0, 0, 0) and not zones_cfg:
        is_blackout = True

    if is_blackout:
        off_mode = dev.mode_by_name("off")
        if off_mode is not None:
            if force_mode or dev.active_mode != off_mode.index:
                client.set_mode(dev, off_mode)
            dev.dimmed_off = False
            if dev.led_count > 0 and off_mode.effective_color_mode() == MODE_COLORS_PER_LED:
                client.update_leds(dev, [(0, 0, 0)] * dev.led_count)
            return "#000000", off_mode.name

        if mode is not None:
            cm = mode.effective_color_mode()
            if (mode.flags & MODE_FLAG_HAS_BRIGHTNESS) and mode.brightness_min == 0:
                client.set_mode(dev, mode, color_override=(0, 0, 0), brightness_override=0)
                dev.dimmed_off = True
            elif cm == MODE_COLORS_MODE_SPECIFIC:
                client.set_mode(dev, mode, color_override=(0, 0, 0))
                return "#000000", mode_name
            elif force_mode or dev.active_mode != mode.index:
                client.set_mode(dev, mode)

        if dev.led_count > 0 and (mode is None or mode.effective_color_mode() == MODE_COLORS_PER_LED):
            client.update_leds(dev, [(0, 0, 0)] * dev.led_count)
        return "#000000", mode_name

    if mode is not None:
        cm = mode.effective_color_mode()
        need_mode = force_mode or (dev.active_mode != mode.index) or dev.dimmed_off
        if cm == MODE_COLORS_NONE:
            if need_mode:
                client.set_mode(dev, mode)
                dev.dimmed_off = False
            return rgb_to_hex(*device_rgb), mode_name
        if cm == MODE_COLORS_MODE_SPECIFIC:
            client.set_mode(dev, mode, color_override=device_rgb)
            dev.dimmed_off = False
            return rgb_to_hex(*device_rgb), mode_name
        if need_mode:
            client.set_mode(dev, mode)
            dev.dimmed_off = False

    if dev.led_count <= 0:
        return rgb_to_hex(*device_rgb), mode_name

    colors = [device_rgb] * dev.led_count
    if zones_cfg:
        for z in dev.zones:
            zc = zones_cfg.get(z.name)
            if not isinstance(zc, dict):
                continue
            if zc.get("skip") or any(k in zc for k in ("gain", "gamma", "blackPoint")):
                z_rgb = compute_rgb(base_rgb, dc, gc, hue_corrections, zone_cfg=zc, apply_global=apply_global)
                for i in range(z.start_idx, min(dev.led_count, z.start_idx + z.leds_count)):
                    colors[i] = z_rgb

    client.update_leds(dev, colors)
    return rgb_to_hex(*device_rgb), mode_name


class Bridge:
    def __init__(self) -> None:
        self.host = "127.0.0.1"
        self.port = 6742
        self.auto_start = False
        self.enabled = True
        self.global_cfg: dict[str, Any] = {}
        self.devices_cfg: dict[str, Any] = {}
        self.hue_corrections: list[dict[str, Any]] = []

        self.current_hex: str | None = None
        self.apply_global = True
        self.target_device = ""

        self.client: OpenRGBClient | None = None
        self.server_proc: subprocess.Popen[bytes] | None = None
        self.server_stderr: Any = None
        self.server_failures = 0
        self.last_connect_try = 0.0
        self.connect_backoff = 1.0
        self.last_status_key: tuple[Any, ...] | None = None
        self.has_config = False

        # Background worker for slow force_mode devices
        self._force_lock = threading.Lock()
        self._force_event = threading.Event()
        self._force_stop = threading.Event()
        self._force_job: dict[str, Any] | None = None
        threading.Thread(target=self._force_loop, daemon=True).start()

    @property
    def openrgb_installed(self) -> bool:
        return shutil.which("openrgb") is not None

    @property
    def managed_server_running(self) -> bool:
        return self.server_proc is not None and self.server_proc.poll() is None

    def report_status(self, state: str, message: str = "") -> None:
        proto = self.client.protocol_version if self.client else 0
        key = (state, message, self.openrgb_installed, self.managed_server_running, proto, self.host, self.port)
        if key == self.last_status_key:
            return
        self.last_status_key = key
        emit({
            "event": "status",
            "state": state,
            "message": message,
            "openrgbInstalled": self.openrgb_installed,
            "managedServer": self.managed_server_running,
            "protocolVersion": proto,
            "host": self.host,
            "port": self.port,
        })

    def report_devices(self) -> None:
        emit({"event": "devices", "devices": [d.to_dict() for d in self.client.devices] if self.client else []})

    def _read_server_error(self) -> str:
        if self.server_stderr is None:
            return ""
        try:
            self.server_stderr.seek(0)
            lines = [ln.strip() for ln in self.server_stderr.read().decode("utf-8", errors="replace").splitlines() if ln.strip()]
            return lines[-1][:200] if lines else ""
        except OSError:
            return ""

    def _close_server_stderr(self) -> None:
        if self.server_stderr is not None:
            try:
                self.server_stderr.close()
            except OSError:
                pass
            self.server_stderr = None

    def stop_managed_server(self) -> None:
        proc = self.server_proc
        self.server_proc = None
        if proc is not None and proc.poll() is None:
            try:
                os.killpg(proc.pid, signal.SIGTERM)
            except OSError:
                proc.terminate()
            try:
                proc.wait(timeout=3.0)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(proc.pid, signal.SIGKILL)
                except OSError:
                    proc.kill()
        self._close_server_stderr()

    def start_managed_server(self, manual: bool = False) -> bool:
        if manual:
            self.server_failures = 0
        if not self.openrgb_installed:
            self.report_status("no_openrgb", "OpenRGB is not installed")
            return False
        if self.managed_server_running or self.host not in LOCAL_HOSTS:
            return self.managed_server_running
        if self.server_failures >= MAX_SERVER_FAILURES:
            return False

        self._close_server_stderr()
        err_file = tempfile.TemporaryFile()
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen")
        try:
            self.server_proc = subprocess.Popen(
                ["openrgb", "--server", "--server-host", self.host, "--server-port", str(self.port)],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=err_file,
                env=env,
                start_new_session=True,
            )
            self.server_stderr = err_file
            self.report_status("starting", "Starting OpenRGB server")
            return True
        except OSError as e:
            err_file.close()
            self.server_failures += 1
            self.report_status("error", str(e))
            return False

    def _signal_force(self, job: dict[str, Any]) -> None:
        with self._force_lock:
            self._force_job = job
        self._force_event.set()

    def disconnect(self) -> None:
        if self.client is not None:
            self.client.close()
            self.client = None
        self._signal_force({"disconnect": True})

    def try_connect(self, force: bool = False) -> bool:
        now = time.monotonic()
        if not force and now - self.last_connect_try < self.connect_backoff:
            return False
        self.last_connect_try = now

        try:
            self.client = OpenRGBClient(self.host, self.port, timeout=1.5)
            self.connect_backoff = 1.0
            self.server_failures = 0
            self.report_status("connected")
            self.report_devices()
            if self.current_hex is not None:
                self.apply_current()
            return True
        except (OSError, ValueError):
            self.client = None
            if self.host in LOCAL_HOSTS and not self.openrgb_installed:
                self.report_status("no_openrgb", "OpenRGB is not installed")
                self.connect_backoff = 10.0
                return False

            # Detect if a managed server exited early
            if self.server_proc is not None and self.server_proc.poll() is not None:
                err = self._read_server_error()
                rc = self.server_proc.returncode
                self.server_proc = None
                self._close_server_stderr()
                self.server_failures += 1
                if self.server_failures >= MAX_SERVER_FAILURES:
                    detail = err or f"OpenRGB server exited with code {rc}"
                    self.report_status("error", detail)
                    self.connect_backoff = 10.0
                    return False

            if self.auto_start and self.host in LOCAL_HOSTS and self.server_failures < MAX_SERVER_FAILURES:
                if not self.managed_server_running:
                    self.start_managed_server()
                    self.connect_backoff = 1.0
                else:
                    self.report_status("starting", "Waiting for OpenRGB server")
                    self.connect_backoff = min(self.connect_backoff * 1.4, 5.0)
            else:
                self.report_status("disconnected", f"Cannot reach OpenRGB at {self.host}:{self.port}")
                self.connect_backoff = min(self.connect_backoff * 1.5, 8.0)
            return False

    def apply_current(self) -> None:
        if not self.enabled or self.current_hex is None:
            return
        if self.client is None:
            self.try_connect()
            return

        base_rgb = hex_to_rgb(self.current_hex)
        gc = dict(self.global_cfg)
        devices_cfg = dict(self.devices_cfg)
        hue_corr = list(self.hue_corrections)
        apply_global = self.apply_global
        target = self.target_device

        outputs: dict[str, str] = {}
        active_modes: dict[str, str] = {}
        has_force = False

        try:
            if self.client.poll_notifications():
                self.client.refresh_devices()
                self.report_devices()

            for dev in self.client.devices:
                if target and dev.key != target:
                    continue
                dc = resolve_device_cfg(dev, devices_cfg)
                if dc.get("skip"):
                    continue
                if dc.get("forceMode"):
                    has_force = True
                    out_rgb = compute_rgb(base_rgb, dc, gc, hue_corr, apply_global=apply_global)
                    outputs[dev.key] = rgb_to_hex(*out_rgb)
                    m = dev.preferred_mode(str(dc.get("mode") or gc.get("mode") or "direct"))
                    active_modes[dev.key] = (dev.mode_by_name("off") or m).name if base_rgb == (0.0, 0.0, 0.0) and dev.mode_by_name("off") else (m.name if m else "")
                    continue
                outputs[dev.key], active_modes[dev.key] = apply_device(
                    self.client, dev, base_rgb, dc, gc, hue_corr, apply_global,
                )
        except (OSError, ValueError) as e:
            self.disconnect()
            self.report_status("disconnected", str(e))
            return

        if has_force:
            self._signal_force({
                "host": self.host, "port": self.port, "base_rgb": base_rgb, "gc": gc,
                "devices_cfg": devices_cfg, "hue_corr": hue_corr,
                "apply_global": apply_global, "target": target,
            })

        emit({"event": "applied", "sourceHex": self.current_hex, "outputs": outputs, "activeModes": active_modes})

    def _force_loop(self) -> None:
        fc: OpenRGBClient | None = None
        fc_addr: tuple[str, int] | None = None
        try:
            while not self._force_stop.is_set():
                self._force_event.wait(timeout=2.0)
                self._force_event.clear()
                if self._force_stop.is_set():
                    break
                with self._force_lock:
                    job = self._force_job
                    self._force_job = None
                if job is None:
                    continue
                if job.get("disconnect"):
                    if fc is not None:
                        fc.close()
                        fc = None
                    continue

                addr = (job["host"], job["port"])
                if fc is not None and fc_addr != addr:
                    fc.close()
                    fc = None
                if fc is None:
                    try:
                        fc = OpenRGBClient(addr[0], addr[1], timeout=2.0)
                        fc_addr = addr
                    except (OSError, ValueError):
                        continue

                try:
                    if fc.poll_notifications():
                        fc.refresh_devices()
                    for dev in fc.devices:
                        if job["target"] and dev.key != job["target"]:
                            continue
                        dc = resolve_device_cfg(dev, job["devices_cfg"])
                        if dc.get("skip") or not dc.get("forceMode"):
                            continue
                        apply_device(
                            fc, dev, job["base_rgb"], dc, job["gc"], job["hue_corr"], job["apply_global"],
                        )
                except (OSError, ValueError):
                    fc.close()
                    fc = None
        finally:
            if fc is not None:
                fc.close()

    def handle_command(self, msg: dict[str, Any]) -> bool:
        cmd = msg.get("cmd")
        if cmd == "quit":
            return False

        if cmd == "config":
            new_host = str(msg.get("host") or "127.0.0.1").strip() or "127.0.0.1"
            try:
                new_port = max(1, min(65535, int(msg.get("port", 6742))))
            except (TypeError, ValueError):
                new_port = 6742

            addr_changed = (new_host != self.host) or (new_port != self.port)
            new_auto = bool(msg.get("autoStart", False))
            if new_auto and not self.auto_start:
                self.server_failures = 0

            self.host, self.port, self.auto_start = new_host, new_port, new_auto
            self.enabled = bool(msg.get("enabled", True))
            if isinstance(msg.get("global"), dict):
                self.global_cfg = msg["global"]
            if isinstance(msg.get("devices"), dict):
                self.devices_cfg = msg["devices"]
            if isinstance(msg.get("hueCorrections"), list):
                self.hue_corrections = msg["hueCorrections"]
            self.has_config = True

            if addr_changed:
                self.disconnect()
                self.stop_managed_server()
                self.server_failures = 0

            if not self.enabled:
                self.disconnect()
                self.report_status("disconnected", "Sync paused")
            elif self.client is None:
                self.try_connect(force=True)
            else:
                self.apply_current()

        elif cmd == "color":
            self.current_hex = str(msg.get("hex") or "#000000")
            self.apply_global = bool(msg.get("applyGlobal", True))
            self.target_device = str(msg.get("deviceKey") or "")
            if self.enabled:
                self.apply_current()

        elif cmd == "rescan":
            if self.client is not None:
                try:
                    self.client.refresh_devices()
                    self.report_devices()
                    self.apply_current()
                except (OSError, ValueError) as e:
                    self.disconnect()
                    self.report_status("disconnected", str(e))
                    self.try_connect(force=True)
            else:
                self.try_connect(force=True)

        elif cmd == "start_server":
            if self.start_managed_server(manual=True):
                self.connect_backoff = 1.0
                self.last_connect_try = 0.0

        elif cmd == "reconnect":
            self.server_failures = 0
            self.disconnect()
            self.try_connect(force=True)

        return True

    def run(self) -> int:
        stdin_fd = sys.stdin.fileno()
        buf = ""
        try:
            while True:
                watch: list[Any] = [stdin_fd]
                sock = self.client.sock if self.client is not None else None
                if sock is not None:
                    watch.append(sock)

                ready, _, _ = select.select(watch, [], [], 0.5)
                if stdin_fd in ready:
                    chunk = os.read(stdin_fd, 65536)
                    if not chunk:
                        break
                    buf += chunk.decode("utf-8", errors="replace")
                    while "\n" in buf:
                        line, buf = buf.split("\n", 1)
                        line = line.strip()
                        if not line:
                            continue
                        try:
                            msg = json.loads(line)
                        except json.JSONDecodeError:
                            continue
                        if isinstance(msg, dict) and not self.handle_command(msg):
                            return 0

                if sock is not None and sock in ready and self.client is not None:
                    try:
                        if self.client.poll_notifications():
                            self.client.refresh_devices()
                            self.report_devices()
                            self.apply_current()
                    except (OSError, ValueError) as e:
                        self.disconnect()
                        self.report_status("disconnected", str(e))

                if not ready and self.has_config and self.enabled and self.client is None:
                    self.try_connect()
        finally:
            self._force_stop.set()
            self._force_event.set()
            self.disconnect()
            self.stop_managed_server()
        return 0


def main() -> int:
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    signal.signal(signal.SIGINT, lambda *_: sys.exit(0))
    return Bridge().run()


if __name__ == "__main__":
    sys.exit(main())
