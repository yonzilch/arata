// arata — site chrome boot script for raw HTML pages.
//
// The build pipeline injects this bundle (as `arata-chrome.js`) only
// into raw HTML pages that contain a `<div data-arata-site-chrome>`
// mount point. When such a page loads, this script discovers the
// mount, fetches the small `arata-site.json` manifest emitted next to
// the bundle, and mounts the site navigation (brand, menu, theme
// toggle) into it. Pages without a mount point are never touched:
// standalone raw pages stay byte-identical.
//
// Important invariants:
// - Enhancement is progressive: on any failure (no mount, fetch
//   error, malformed manifest) the mount's author-provided fallback
//   content is left untouched and the script exits silently.
// - Repeated execution never mounts a second chrome.
// - The script never throws into the host page.
// - Theme state is shared with the SPA through the same
//   `localStorage["theme-storage"]` key and `<html>` dark/light
//   classes (see theme.ffi.mjs), so a toggle here applies on the next
//   SPA load in the same browser profile.
// - All manifest text is inserted with textContent/createElement,
//   never innerHTML.

const MOUNT_SELECTOR = "[data-arata-site-chrome]";
const CHROME_STYLE_ID = "arata-site-chrome-css";
const THEME_STORAGE_KEY = "theme-storage";

/**
 * @typedef {Object} ArataSiteChromeMenuItem
 * @property {string} name
 * @property {string} url
 */

/**
 * @typedef {Object} ArataSiteChromeData
 * @property {string} title
 * @property {string} basePath
 * @property {ArataSiteChromeMenuItem[]} menu
 */

const CHROME_CSS = `
.arata-chrome {
  --arata-chrome-bg: #ffffff;
  --arata-chrome-text: #1a1a1a;
  --arata-chrome-border: #dddddd;
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 0.5rem 1rem;
  padding: 0.75rem 1rem;
  background: var(--arata-chrome-bg);
  color: var(--arata-chrome-text);
  border-bottom: 1px solid var(--arata-chrome-border);
  font-family: inherit;
}
.arata-chrome[data-arata-theme="dark"] {
  --arata-chrome-bg: #141414;
  --arata-chrome-text: #eeeeee;
  --arata-chrome-border: #333333;
}
.arata-chrome-brand {
  font-weight: 700;
  color: inherit;
  text-decoration: none;
}
.arata-chrome-menu {
  display: flex;
  flex-wrap: wrap;
  gap: 1rem;
  list-style: none;
  margin: 0;
  padding: 0;
}
.arata-chrome-menu a {
  color: inherit;
  text-decoration: none;
}
.arata-chrome-menu a:hover {
  text-decoration: underline;
}
.arata-chrome-theme {
  margin-left: auto;
  font: inherit;
  color: inherit;
  background: transparent;
  border: 1px solid var(--arata-chrome-border);
  border-radius: 999px;
  padding: 0.25rem 0.75rem;
  cursor: pointer;
}
`;

function boot() {
  void init().catch((error) => {
    console.warn("arata site chrome:", error);
  });
}

if (typeof window !== "undefined" && typeof document !== "undefined") {
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot, { once: true });
  } else {
    boot();
  }
}

async function init() {
  const mount = document.querySelector(MOUNT_SELECTOR);
  if (!mount) return;
  if (mount.getAttribute("data-arata-chrome-enhanced") === "true") return;

  const scriptUrl = findScriptUrl();
  if (!scriptUrl) return;

  const site = await fetchSiteData(scriptUrl);
  if (!site) return;

  mount.setAttribute("data-arata-chrome-enhanced", "true");
  ensureChromeStyle();
  mount.replaceChildren(buildChrome(site));
}

/** @returns {string | null} */
function findScriptUrl() {
  const current =
    /** @type {HTMLScriptElement | null} */ (document.currentScript);
  if (current && current.src) return current.src;
  const injected = document.querySelector('script[src$="arata-chrome.js"]');
  if (injected && injected instanceof HTMLScriptElement && injected.src) {
    return injected.src;
  }
  return null;
}

/**
 * @param {string} scriptUrl
 * @returns {Promise<ArataSiteChromeData | null>}
 */
async function fetchSiteData(scriptUrl) {
  const response = await fetch(new URL("arata-site.json", scriptUrl));
  if (!response.ok) return null;
  const data = /** @type {unknown} */ (await response.json());
  return parseSiteData(data);
}

/**
 * @param {unknown} data
 * @returns {ArataSiteChromeData | null}
 */
function parseSiteData(data) {
  if (typeof data !== "object" || data === null) return null;
  const record = /** @type {Record<string, unknown>} */ (data);
  const title = typeof record.title === "string" ? record.title : "";
  const basePath =
    typeof record.base_path === "string" ? record.base_path : "";
  /** @type {ArataSiteChromeMenuItem[]} */
  const menu = [];
  if (Array.isArray(record.menu)) {
    for (const item of record.menu) {
      if (typeof item !== "object" || item === null) continue;
      const entry = /** @type {Record<string, unknown>} */ (item);
      if (typeof entry.name === "string" && typeof entry.url === "string") {
        menu.push({ name: entry.name, url: entry.url });
      }
    }
  }
  return { title, basePath, menu };
}

function ensureChromeStyle() {
  if (document.getElementById(CHROME_STYLE_ID)) return;
  const style = document.createElement("style");
  style.id = CHROME_STYLE_ID;
  style.textContent = CHROME_CSS;
  document.head.appendChild(style);
}

/**
 * @param {ArataSiteChromeData} site
 * @returns {HTMLElement}
 */
function buildChrome(site) {
  const nav = document.createElement("nav");
  nav.className = "arata-chrome";
  nav.setAttribute("aria-label", "Site");

  const brand = document.createElement("a");
  brand.className = "arata-chrome-brand";
  brand.href = joinBase(site.basePath, "/");
  brand.textContent = site.title !== "" ? site.title : "Home";
  nav.appendChild(brand);

  if (site.menu.length > 0) {
    const list = document.createElement("ul");
    list.className = "arata-chrome-menu";
    for (const item of site.menu) {
      const entry = document.createElement("li");
      const link = document.createElement("a");
      link.href = item.url;
      link.textContent = item.name;
      entry.appendChild(link);
      list.appendChild(entry);
    }
    nav.appendChild(list);
  }

  const toggle = document.createElement("button");
  toggle.type = "button";
  toggle.className = "arata-chrome-theme";
  toggle.textContent = "Theme";
  toggle.setAttribute("aria-label", "Toggle color theme");
  toggle.addEventListener("click", () => {
    applyTheme(nav, resolveTheme() === "dark" ? "light" : "dark", true);
  });
  nav.appendChild(toggle);

  applyTheme(nav, resolveTheme(), false);
  return nav;
}

/**
 * @param {string} basePath
 * @param {string} path
 * @returns {string}
 */
function joinBase(basePath, path) {
  const base = basePath.endsWith("/")
    ? basePath.slice(0, -1)
    : basePath;
  return base + path;
}

/** @returns {"light" | "dark"} */
function resolveTheme() {
  let stored = null;
  try {
    stored = window.localStorage.getItem(THEME_STORAGE_KEY);
  } catch {
    stored = null;
  }
  if (stored === "dark" || stored === "light") return stored;
  return window.matchMedia("(prefers-color-scheme: dark)").matches
    ? "dark"
    : "light";
}

/**
 * @param {Element} root
 * @param {"light" | "dark"} mode
 * @param {boolean} persist
 */
function applyTheme(root, mode, persist) {
  root.setAttribute("data-arata-theme", mode);
  document.documentElement.classList.toggle("dark", mode === "dark");
  document.documentElement.classList.toggle("light", mode === "light");
  if (persist) {
    try {
      window.localStorage.setItem(THEME_STORAGE_KEY, mode);
    } catch {
      // Storage unavailable (privacy mode); the toggle still applies
      // to this page.
    }
  }
}
