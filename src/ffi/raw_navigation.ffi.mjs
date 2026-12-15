// arata — raw navigation FFI: keep raw HTML page links out of SPA routing.
//
// The SPA's modem router intercepts every same-origin anchor click
// (except `target="_blank"` / `download`) and turns it into a
// `pushState` navigation. Links to raw HTML pages — emitted as real
// static files by the build — must instead perform a normal full-page
// navigation so the host serves the file.
//
// This module installs a capture-phase click listener (it therefore
// runs before modem's bubble-phase document listener). When the
// clicked anchor targets a known raw page route, it stops the event
// from reaching modem — without preventing the browser default — so
// the navigation proceeds as a plain document load. Anchors to SPA
// routes are left completely untouched.
//
// Important invariants:
// - Installation is idempotent for a given (base path, route set);
//   repeated calls with the same arguments never stack listeners.
// - The handler never throws and never calls preventDefault.
// - Trade-off: capture-phase stopping also hides raw-page clicks
//   from other bubble-phase delegated click listeners (e.g. analytics
//   trackers). SPA-route clicks are unaffected.

/** @type {string | null} */
let installedKey = null;

/**
 * Install the capture-phase bypass for the given raw page routes.
 *
 * @param {string} base_path deployment base path ("" or "/prefix")
 * @param {string} raw_paths newline-joined raw page routes
 *   (e.g. "demo\nbio/about"), as emitted by the build pipeline
 */
export function install_raw_link_bypass(base_path, raw_paths) {
  if (typeof window === "undefined" || typeof document === "undefined") {
    return;
  }
  const routes = new Set(
    raw_paths
      .split("\n")
      .map((route) => route.trim())
      .filter((route) => route !== "")
      .map((route) => normalizePath("/" + route, base_path)),
  );
  const key = base_path + "\n" + Array.from(routes).sort().join("\n");
  if (installedKey === key) return;
  installedKey = key;

  document.addEventListener(
    "click",
    (event) => {
      try {
        handleClick(event, routes, base_path);
      } catch {
        // Navigation bypass is best-effort; never break the click.
      }
    },
    true,
  );
}

/**
 * @param {MouseEvent} event
 * @param {Set<string>} routes normalized raw page paths
 * @param {string} basePath
 */
function handleClick(event, routes, basePath) {
  const anchor = findAnchor(event.target);
  if (!anchor) return;
  if (anchor.target === "_blank" || anchor.hasAttribute("download")) return;

  /** @type {URL} */
  let url;
  try {
    url = new URL(anchor.href);
  } catch {
    return;
  }
  if (url.host !== window.location.host) return;

  const path = normalizePath(url.pathname, basePath);
  if (routes.has(path)) {
    // Capture phase: stopping here keeps modem's bubble-phase
    // listener from seeing the click, while the browser default
    // (full document navigation) proceeds untouched.
    event.stopPropagation();
  }
}

/**
 * @param {unknown} target
 * @returns {HTMLAnchorElement | null}
 */
function findAnchor(target) {
  let node =
    target instanceof Element ? target : null;
  while (node && node.tagName !== "A") {
    node = node.parentElement;
  }
  return /** @type {HTMLAnchorElement | null} */ (node);
}

/**
 * Normalize a pathname (or route) for comparison: strip the base
 * path prefix, ensure a leading slash, and drop any trailing slash.
 *
 * @param {string} path
 * @param {string} basePath
 * @returns {string}
 */
function normalizePath(path, basePath) {
  let result = path;
  if (basePath !== "") {
    if (result === basePath) {
      result = "/";
    } else if (result.startsWith(basePath + "/")) {
      result = result.slice(basePath.length);
    }
  }
  if (!result.startsWith("/")) result = "/" + result;
  if (result.length > 1 && result.endsWith("/")) {
    result = result.slice(0, -1);
  }
  return result;
}
