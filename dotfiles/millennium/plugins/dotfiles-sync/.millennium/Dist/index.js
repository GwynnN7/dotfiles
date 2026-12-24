const MILLENNIUM_IS_CLIENT_MODULE = true;
const pluginName = "dotfiles-sync";

// Managed Steam-Enhanced (1.9.1+) and Millennium plugin localStorage snapshot.
// Re-applied automatically on Steam launch whenever this object changes.
const SETTINGS = {
  "se-settings": {
    "values": {
      "font": "motiva",
      "palette": "custom",
      "game-colour": "on",
      "play-colour": "accent",
      "blur-material": "mica",
      "see-through-tint": "strong",
      "menu-hover": "on",
      "hover-delay": "short",
      "rail-recent": "on",
      "rail-recent-click": "page",
      "search": "list",
      "stage-collection": "uc-ZK1BLnwwh*+Bw",
      "stage-count": "8",
      "stage-cycle": "off",
      "panel-style": "open",
      "stage-motion": "parallax",
      "game-sections": [
        "cover",
        "info",
        "hltb",
        "achievements",
        "friends",
        "news",
        "activity",
        "screenshots",
        "cards",
        "dlc",
        "additionalcontent",
        "controller",
        "review",
        "notes",
        "notice"
      ],
      "section-style": "open",
      "side-cards": "right",
      "logo-place": "free",
      "game-list-store": "off",
      "game-list-community": "off",
      "game-names-marks": "hidden",
      "game-list-width": "adjustable",
      "dock-start": "folded",
      "offline-friends": "shown",
      "dock-width": "adjustable",
      "store-title": "both",
      "palette-custom": {
        "bg": "#141218",
        "sidebar": "#19171d",
        "surface": "#1d1b20",
        "surface2": "#2b2930",
        "field": "#0f0d13",
        "ink": "#0d0b10",
        "hover": "#36333d",
        "selected": "#4a4458",
        "track": "#49454f",
        "border": "#5b5763",
        "hairline": "rgba(255, 255, 255, .06)",
        "divider": "rgba(255, 255, 255, .08)",
        "strong": "#ffffff",
        "text": "#e6e0e9",
        "dim": "#ddd7e0",
        "muted": "#cac4d0",
        "faint": "#a49eac",
        "accent": "#d0bcff",
        "onAccent": "#381e72",
        "play": "#388620"
      }
    },
    "client": [
      "options/appearance/font-motiva-sans.css",
      "options/appearance/play-colour-accent.css",
      "options/appearance/material-mica.css",
      "options/appearance/see-through-strong.css",
      "options/appearance/popups-solid.css",
      "options/navigation/hover-short.css",
      "options/library/logo-free.css",
      "options/library/cover-chips-hover.css",
      "options/library/collection-header-collapse.css",
      "options/library/game-list-adjustable.css",
      "options/friends/dock-adjustable.css"
    ],
    "web": [
      "options/appearance/font-motiva-sans.css",
      "options/appearance/play-colour-accent.css",
      "options/web/store-title-both.css"
    ],
    "vars": {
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
      "--se-play": "#388620"
    },
    "hide": [
      "[data-se-sec=\"reviewask\"]",
      "[data-se-sec=\"workshop\"]",
      "[data-se-ov-part=\"playtime\"]",
      "[data-se-ov-part=\"recent\"]"
    ],
    "rail": 1,
    "band": 1,
    "news": 1,
    "extras": 1,
    "summary": 1,
    "notice": 1
  },
  "se-home-board": {
    "order": [
      "fav",
      "added",
      "recent",
      "random",
      "picks",
      "factivity",
      "whatsnew"
    ],
    "panels": [
      {
        "type": "recent",
        "span": 4,
        "opts": {
          "sort": "5",
          "hours": "on",
          "installed": "off"
        }
      },
      {
        "type": "factivity",
        "span": 4,
        "opts": {
          "achievements": "on",
          "firstplays": "on",
          "purchases": "on",
          "wishlists": "on",
          "recommended": "on",
          "shots": "on"
        }
      },
      {
        "type": "whatsnew",
        "span": 4,
        "opts": {
          "updates": "on",
          "releases": "on",
          "sales": "on",
          "events": "on",
          "news": "on"
        }
      }
    ],
    "folded": true,
    "add": true
  },
  "se-fdock": "rail",
  "se-fdock-hidden": "0",
  "se-list-hidden": "1",
  "se-list-w": "0.193",
  "se-view-collections": "grid",
  "global_launch_options.config": {
    "globalLaunchOptions": "gamerun %command%",
    "excludedGameIds": ""
  }
};

function hashString(str) {
  let h = 2166136261;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return (h >>> 0).toString(16);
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

function applyDotfilesSettings() {
  try {
    if (location.hostname !== "steamloopback.host") return;

    const hashKey = "dotfiles-sync.hash";
    const snapshotHash = hashString(JSON.stringify(SETTINGS));
    if (localStorage.getItem(hashKey) === snapshotHash) return;

    for (const [key, value] of Object.entries(SETTINGS)) {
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

    localStorage.setItem(hashKey, snapshotHash);
    try {
      window.__seClient?.applyOptions?.();
    } catch {}
  } catch (err) {
    console.warn(`[${pluginName}] failed to sync settings:`, err);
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

(window.PLUGIN_LIST ||= {})[pluginName] ||= {};
clearLegacyLiveStyle();
applyDotfilesSettings();
syncCaelestiaPalette();
window.addEventListener("focus", syncCaelestiaPalette);
window.addEventListener("storage", (e) => {
  if (e.key === "se-settings" || e.key === null) {
    syncCaelestiaPalette();
  }
});
setInterval(syncCaelestiaPalette, 2000);
