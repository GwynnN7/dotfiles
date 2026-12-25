const MILLENNIUM_IS_CLIENT_MODULE = true;
const pluginName = "dotfiles-sync";

const FILE_HASH_KEY = "dotfiles-sync.fileHash";
const LEGACY_HASH_KEY = "dotfiles-sync.hash";

const MANAGED_KEYS = [
  "se-settings",
  "se-home-board",
  "se-fdock",
  "se-fdock-hidden",
  "se-list-hidden",
  "se-list-w",
  "se-view-collections",
];

const JSON_KEYS = new Set([
  "se-settings",
  "se-home-board",
]);

const FALLBACK_PALETTE = {
  custom: {
    bg: "#141218",
    sidebar: "#19171d",
    surface: "#1d1b20",
    surface2: "#2b2930",
    field: "#0f0d13",
    ink: "#0d0b10",
    hover: "#36333d",
    selected: "#4a4458",
    track: "#49454f",
    border: "#5b5763",
    hairline: "rgba(255, 255, 255, .06)",
    divider: "rgba(255, 255, 255, .08)",
    strong: "#ffffff",
    text: "#e6e0e9",
    dim: "#ddd7e0",
    muted: "#cac4d0",
    faint: "#a49eac",
    accent: "#d0bcff",
    onAccent: "#381e72",
    play: "#388620",
  },
  vars: {
    "--se-bg": "#141218",
    "--se-sidebar": "#19171d",
    "--se-surface": "#1d1b20",
    "--se-surface-2": "#2b2930",
    "--se-field": "#0f0d13",
    "--se-bg-ink": "#0d0b10",
    "--se-hover": "#36333d",
    "--se-selected": "#4a4458",
    "--se-track": "#49454f",
    "--se-border-strong": "#5b5763",
    "--se-hairline": "rgba(255, 255, 255, .06)",
    "--se-divider": "rgba(255, 255, 255, .08)",
    "--se-text-strong": "#ffffff",
    "--se-text": "#e6e0e9",
    "--se-text-dim": "#ddd7e0",
    "--se-text-muted": "#cac4d0",
    "--se-text-faint": "#a49eac",
    "--se-color-accent": "#d0bcff",
    "--se-on-accent": "#381e72",
    "--se-play": "#388620",
  },
};

function hashString(str) {
  let h = 2166136261;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return (h >>> 0).toString(16);
}

function sortKeys(value) {
  if (Array.isArray(value)) {
    return value.map(sortKeys);
  }
  if (value && typeof value === "object") {
    const out = {};
    for (const key of Object.keys(value).sort()) {
      if (value[key] !== undefined) {
        out[key] = sortKeys(value[key]);
      }
    }
    return out;
  }
  return value;
}

function stableStringify(value) {
  return JSON.stringify(sortKeys(value), null, 2) + "\n";
}

function deepClone(value) {
  return JSON.parse(JSON.stringify(value));
}

// Strip live Caelestia palette colours when palette === "custom" so wallpaper
// scheme updates never dirty settings.json on disk.
function normalizeSnapshot(rawSnapshot) {
  if (!rawSnapshot || typeof rawSnapshot !== "object") return null;
  const out = {};
  for (const key of MANAGED_KEYS) {
    if (!(key in rawSnapshot) || rawSnapshot[key] === undefined || rawSnapshot[key] === null) {
      continue;
    }
    out[key] = deepClone(rawSnapshot[key]);
  }
  const se = out["se-settings"];
  if (se && typeof se === "object" && se.values?.palette === "custom") {
    delete se.values["palette-custom"];
    delete se.vars;
  }
  return out;
}

function readLocalSnapshot(baseSettings) {
  const seRaw = localStorage.getItem("se-settings");
  if (!seRaw) return null;

  const snapshot = {};
  for (const key of MANAGED_KEYS) {
    const raw = localStorage.getItem(key);
    if (raw === null) {
      if (baseSettings && key in baseSettings) {
        snapshot[key] = deepClone(baseSettings[key]);
      }
      continue;
    }
    if (JSON_KEYS.has(key)) {
      try {
        snapshot[key] = JSON.parse(raw);
      } catch {
        if (baseSettings && key in baseSettings) {
          snapshot[key] = deepClone(baseSettings[key]);
        }
      }
    } else {
      snapshot[key] = raw;
    }
  }
  return normalizeSnapshot(snapshot);
}

function hexOf(c, fallback) {
  const raw = (c || fallback || "").replace(/^#/, "");
  return /^[0-9a-f]{6}$/i.test(raw) ? `#${raw.toLowerCase()}` : fallback;
}

function rgbaOf(hex, alpha) {
  const clean = (hex || "ffffff").replace(/^#/, "");
  if (!/^[0-9a-f]{6}$/i.test(clean)) return `rgba(255, 255, 255, ${alpha})`;
  const r = parseInt(clean.slice(0, 2), 16);
  const g = parseInt(clean.slice(2, 4), 16);
  const b = parseInt(clean.slice(4, 6), 16);
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

function mapCaelestiaPalette(colours) {
  const onSurface = hexOf(colours.onSurface, "#e6e0e9");
  const bg = hexOf(colours.background, "#141218");
  const sidebar = hexOf(colours.surfaceContainerLow, "#19171d");
  const surface = hexOf(colours.surfaceContainer, "#1d1b20");
  const surface2 = hexOf(colours.surfaceContainerHigh, "#2b2930");
  const field = hexOf(colours.surfaceContainerLowest, "#0f0d13");
  const ink = hexOf(colours.crust || colours.surfaceContainerLowest, "#0d0b10");
  const hover = hexOf(colours.surfaceContainerHighest, "#36333d");
  const selected = hexOf(colours.secondaryContainer, "#4a4458");
  const track = hexOf(colours.surfaceVariant || colours.surfaceContainerHighest, "#49454f");
  const border = hexOf(colours.outlineVariant, "#5b5763");
  const hairline = rgbaOf(onSurface, ".06");
  const divider = rgbaOf(onSurface, ".08");
  const strong = onSurface;
  const text = onSurface;
  const dim = hexOf(colours.subtext1 || colours.onSurfaceVariant, "#ddd7e0");
  const muted = hexOf(colours.onSurfaceVariant, "#cac4d0");
  const faint = hexOf(colours.outline, "#a49eac");
  const accent = hexOf(colours.primary, "#d0bcff");
  const onAccent = hexOf(colours.onPrimary, "#381e72");
  const play = hexOf(colours.success || colours.green, "#388620");

  return {
    custom: {
      bg, sidebar, surface, surface2, field, ink,
      hover, selected, track, border, hairline, divider,
      strong, text, dim, muted, faint, accent, onAccent, play,
    },
    vars: {
      "--se-bg": bg,
      "--se-sidebar": sidebar,
      "--se-surface": surface,
      "--se-surface-2": surface2,
      "--se-field": field,
      "--se-bg-ink": ink,
      "--se-hover": hover,
      "--se-selected": selected,
      "--se-track": track,
      "--se-border-strong": border,
      "--se-hairline": hairline,
      "--se-divider": divider,
      "--se-text-strong": strong,
      "--se-text": text,
      "--se-text-dim": dim,
      "--se-text-muted": muted,
      "--se-text-faint": faint,
      "--se-color-accent": accent,
      "--se-on-accent": onAccent,
      "--se-play": play,
    },
  };
}

function clearLegacyLiveStyle() {
  try {
    document.getElementById("se-caelestia-live")?.remove();
  } catch {}
}

function notifySettingsChanged(prev, next) {
  try {
    window.dispatchEvent(new StorageEvent("storage", { key: "se-settings", oldValue: prev, newValue: next }));
  } catch {}
  try {
    window.__seClient?.applyOptions?.();
  } catch {}
}

function applySnapshotToLocalStorage(snapshot) {
  let existingSe = null;
  try {
    const raw = localStorage.getItem("se-settings");
    existingSe = raw ? JSON.parse(raw) : null;
  } catch {}

  for (const [key, rawValue] of Object.entries(snapshot)) {
    let value = deepClone(rawValue);

    // Keep currently active custom palette colours until syncCaelestiaPalette() refreshes them.
    if (key === "se-settings" && value && typeof value === "object" && value.values?.palette === "custom") {
      if (!value.values["palette-custom"]) {
        value.values["palette-custom"] =
          existingSe?.values?.["palette-custom"] || FALLBACK_PALETTE.custom;
      }
      if (!value.vars) {
        value.vars = existingSe?.vars || FALLBACK_PALETTE.vars;
      }
    }

    const encoded = typeof value === "object" && value !== null
      ? JSON.stringify(value)
      : String(value);
    const prev = localStorage.getItem(key);
    if (prev !== encoded) {
      localStorage.setItem(key, encoded);
      try {
        window.dispatchEvent(new StorageEvent("storage", { key, oldValue: prev, newValue: encoded }));
      } catch {}
    }
  }

  try {
    window.__seClient?.applyOptions?.();
  } catch {}
}

let syncReady = false;
let initInProgress = false;
let savingSettings = false;
let lastFileSettings = null;
let lastSyncedHash = null;

async function saveSnapshotToDisk(snapshot) {
  if (savingSettings || typeof Millennium?.callServerMethod !== "function") return false;
  savingSettings = true;
  try {
    const serialized = stableStringify(snapshot);
    const hash = hashString(serialized);
    const res = await Millennium.callServerMethod(pluginName, "save_settings", {
      settings_json: serialized,
    });
    if (res === "ok") {
      lastFileSettings = snapshot;
      lastSyncedHash = hash;
      localStorage.setItem(FILE_HASH_KEY, hash);
      localStorage.removeItem(LEGACY_HASH_KEY);
      return true;
    }
    console.warn(`[${pluginName}] failed to save settings.json:`, res);
    return false;
  } catch (err) {
    console.warn(`[${pluginName}] failed to save settings.json:`, err);
    return false;
  } finally {
    savingSettings = false;
  }
}

async function initTwoWaySync() {
  if (syncReady || initInProgress) return;
  if (location.hostname !== "steamloopback.host") return;
  if (typeof Millennium?.callServerMethod !== "function") return;

  initInProgress = true;
  try {
    const rawFile = await Millennium.callServerMethod(pluginName, "get_settings", {});
    let fileSettings = null;
    if (rawFile && rawFile !== "null") {
      try {
        fileSettings = normalizeSnapshot(JSON.parse(rawFile));
      } catch (err) {
        console.warn(`[${pluginName}] invalid settings.json, ignoring file:`, err);
      }
    }

    const storedFileHash = localStorage.getItem(FILE_HASH_KEY);

    if (fileSettings) {
      const fileSerialized = stableStringify(fileSettings);
      const fileHash = hashString(fileSerialized);
      lastFileSettings = fileSettings;

      const localSnapshot = readLocalSnapshot(fileSettings);
      const localHash = localSnapshot ? hashString(stableStringify(localSnapshot)) : null;

      if (storedFileHash === null && localSnapshot && localStorage.getItem(LEGACY_HASH_KEY)) {
        // First run after upgrading from v1.2.0: preserve any tweaks already made in Steam.
        lastSyncedHash = fileHash;
        localStorage.setItem(FILE_HASH_KEY, fileHash);
        localStorage.removeItem(LEGACY_HASH_KEY);
        if (localHash && localHash !== fileHash) {
          await saveSnapshotToDisk(localSnapshot);
        }
      } else if (storedFileHash !== fileHash) {
        // Fresh install or settings.json updated externally (e.g. via waysync deploy).
        applySnapshotToLocalStorage(fileSettings);
        lastSyncedHash = fileHash;
        localStorage.setItem(FILE_HASH_KEY, fileHash);
        localStorage.removeItem(LEGACY_HASH_KEY);
      } else {
        // File has not changed externally since last sync; export any unsaved Steam edits.
        lastSyncedHash = fileHash;
        if (localSnapshot && localHash !== fileHash) {
          await saveSnapshotToDisk(localSnapshot);
        }
      }
    } else {
      const localSnapshot = readLocalSnapshot(null);
      if (localSnapshot) {
        await saveSnapshotToDisk(localSnapshot);
      }
    }

    syncReady = true;
    await syncCaelestiaPalette();
  } catch (err) {
    console.warn(`[${pluginName}] failed to initialize settings sync:`, err);
  } finally {
    initInProgress = false;
  }
}

async function exportLocalChangesIfNeeded() {
  if (!syncReady || savingSettings) return;
  if (location.hostname !== "steamloopback.host") return;

  const localSnapshot = readLocalSnapshot(lastFileSettings);
  if (!localSnapshot) return;

  const localHash = hashString(stableStringify(localSnapshot));
  if (localHash !== lastSyncedHash) {
    await saveSnapshotToDisk(localSnapshot);
  }
}

let lastSchemeHash = null;
let syncingPalette = false;

async function syncCaelestiaPalette() {
  if (syncingPalette) return;
  syncingPalette = true;
  try {
    if (location.hostname !== "steamloopback.host") return;
    clearLegacyLiveStyle();

    const currentRaw = localStorage.getItem("se-settings");
    const current = currentRaw ? JSON.parse(currentRaw) : null;
    if (current?.values?.palette !== "custom") {
      // Respect any built-in preset (including default "enhanced", where palette is omitted).
      // Reset lastSchemeHash so switching back to "custom" re-applies Caelestia immediately.
      lastSchemeHash = null;
      return;
    }

    if (typeof Millennium?.callServerMethod !== "function") return;

    const raw = await Millennium.callServerMethod(pluginName, "get_caelestia_scheme", {});
    if (!raw || raw === "null") return;

    const schemeHash = hashString(raw);
    if (schemeHash === lastSchemeHash) return;

    const scheme = JSON.parse(raw);
    if (!scheme || typeof scheme.colours !== "object") return;

    // Re-read after the async IPC call in case the user switched presets while waiting.
    const latestRaw = localStorage.getItem("se-settings");
    const latest = latestRaw ? JSON.parse(latestRaw) : null;
    if (!latest || typeof latest !== "object" || latest.values?.palette !== "custom") {
      lastSchemeHash = null;
      return;
    }

    const mapped = mapCaelestiaPalette(scheme.colours);
    latest.values = latest.values || {};
    latest.values.palette = "custom";
    latest.values["palette-custom"] = mapped.custom;
    latest.vars = { ...(latest.vars || {}), ...mapped.vars };

    const updatedRaw = JSON.stringify(latest);
    if (updatedRaw !== latestRaw) {
      localStorage.setItem("se-settings", updatedRaw);
      notifySettingsChanged(latestRaw, updatedRaw);
    }

    lastSchemeHash = schemeHash;
  } catch (err) {
    console.warn(`[${pluginName}] failed to sync Caelestia palette:`, err);
  } finally {
    syncingPalette = false;
  }
}

async function tick() {
  if (!syncReady) {
    await initTwoWaySync();
    return;
  }
  await exportLocalChangesIfNeeded();
  await syncCaelestiaPalette();
}

(window.PLUGIN_LIST ||= {})[pluginName] ||= {};
clearLegacyLiveStyle();
tick();
window.addEventListener("focus", tick);
window.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "hidden") {
    exportLocalChangesIfNeeded();
  }
});
window.addEventListener("pagehide", () => {
  exportLocalChangesIfNeeded();
});
window.addEventListener("storage", (e) => {
  if (!e.key || MANAGED_KEYS.includes(e.key)) {
    tick();
  }
});
setInterval(tick, 2000);
