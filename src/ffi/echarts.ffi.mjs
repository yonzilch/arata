// arata — echarts FFI: runtime enhancement for `echarts` shortcode output.
//
// The build-time `echarts` shortcode emits semantic fallback markup:
// a <figure class="echarts-embed" data-arata-echarts="true"> containing
// an empty chart holder plus a direct option-source link. This module
// upgrades that placeholder with ECharts: it downloads the configured
// runtime bundle, fetches the option JSON from the recording-style `src`,
// and calls `echarts.init(...).setOption(...)`.
//
// Important invariants:
// - The ECharts runtime is loaded only when mounted content contains
//   echarts shortcode output; pages without embeds never download it.
// - Each mounted container owns at most one chart instance; repeated
//   enhancement calls never create a second chart.
// - Async initialization that completes after its container was removed is
//   discarded; cleanup is idempotent and disposes every live chart.
// - Enhancement failure never removes the option-source link.
// - Runtime asset URLs come from config (assets.echarts_url); the default
//   below is only a fallback for callers passing no URL.

const DEFAULT_ECHARTS_URL =
  "https://cdn.jsdelivr.net/npm/echarts@6.1.0/dist/echarts.min.js";

const SELECTOR = "[data-arata-echarts]";
const OBSERVE_TIMEOUT_MS = 1500;

/**
 * @typedef {Object} ArataEChartsRecord
 * @property {Element} container
 * @property {HTMLElement} holder
 * @property {ArataEChartsInstance} chart
 * @property {ResizeObserver | null} resizeObserver
 */

/** @type {Map<Element, ArataEChartsRecord>} */
let instances = new Map();
let generation = 0;
let scheduled = false;
/** @type {MutationObserver | null} */
let observer = null;
/** @type {number | null} */
let observerTimer = null;
/** @type {Promise<ArataEChartsModule> | null} */
let modulePromise = null;
/** @type {string | null} */
let moduleUrl = null;

/**
 * @param {unknown} url
 * @param {string} fallback
 * @returns {string}
 */
function normalizeUrl(url, fallback) {
  if (typeof url === "string" && url.trim() !== "") return url.trim();
  return fallback;
}

/** @param {string} echarts_url */
export function enhance_echarts_embeds(echarts_url) {
  if (typeof window === "undefined" || typeof document === "undefined") return;
  const resolvedUrl = normalizeUrl(echarts_url, DEFAULT_ECHARTS_URL);
  // Reset the cached load when the configured URL changes.
  if (modulePromise && moduleUrl !== resolvedUrl) {
    modulePromise = null;
    moduleUrl = null;
  }
  // Prune charts whose containers left the document (SPA content swap).
  pruneDetached();
  if (scheduled) return;
  scheduled = true;
  afterPaint(() => {
    scheduled = false;
    const containers = findContainers();
    if (containers.length > 0) {
      stopObserver();
      void enhanceAsync(containers, ++generation, resolvedUrl);
      return;
    }
    observeUntilEmbedsExist(resolvedUrl);
  });
}

export function cleanup_echarts_embeds() {
  generation += 1;
  stopObserver();
  scheduled = false;
  destroyAll();
}

/** @param {() => void} callback */
function afterPaint(callback) {
  if (typeof window.requestAnimationFrame === "function") {
    window.requestAnimationFrame(() => window.requestAnimationFrame(callback));
  } else {
    window.setTimeout(callback, 0);
  }
}

/** @param {string} resolvedUrl */
function observeUntilEmbedsExist(resolvedUrl) {
  if (observer || typeof MutationObserver === "undefined") return;
  if (typeof document.body === "undefined" || document.body === null) {
    // Body may not exist yet; retry on the next paint.
    afterPaint(() => observeUntilEmbedsExist(resolvedUrl));
    return;
  }
  observer = new MutationObserver(() => {
    const containers = findContainers();
    if (containers.length > 0) {
      stopObserver();
      void enhanceAsync(containers, ++generation, resolvedUrl);
    }
  });
  observer.observe(document.body, { childList: true, subtree: true });
  observerTimer = window.setTimeout(() => {
    stopObserver();
  }, OBSERVE_TIMEOUT_MS);
}

function stopObserver() {
  if (observer) {
    try {
      observer.disconnect();
    } catch {
      // Ignore disconnect errors during teardown.
    }
    observer = null;
  }
  if (observerTimer) {
    window.clearTimeout(observerTimer);
    observerTimer = null;
  }
}

/** @returns {Element[]} */
function findContainers() {
  return Array.from(document.querySelectorAll(SELECTOR)).filter(
    (el) => !instances.has(el),
  );
}

function pruneDetached() {
  for (const [container] of instances) {
    if (!document.contains(container)) {
      destroyInstance(container);
    }
  }
}

/**
 * @param {Element[]} containers
 * @param {number} gen
 * @param {string} resolvedUrl
 * @returns {Promise<void>}
 */
async function enhanceAsync(containers, gen, resolvedUrl) {
  let echartsModule;
  try {
    echartsModule = await loadECharts(resolvedUrl);
  } catch {
    return;
  }
  if (gen !== generation) return;

  for (const container of containers) {
    if (gen !== generation) return;
    if (!document.contains(container)) continue;
    if (instances.has(container)) continue;
    await enhanceOne(container, echartsModule, gen);
  }
}

/**
 * @param {Element} container
 * @param {ArataEChartsModule} echartsModule
 * @param {number} gen
 * @returns {Promise<void>}
 */
async function enhanceOne(container, echartsModule, gen) {
  const src = container.getAttribute("data-echarts-src") || "";
  if (!src) return;
  const holder =
    /** @type {HTMLElement | null} */ (
      container.querySelector("[data-echarts-player]")
    );
  if (!holder) return;

  let option;
  try {
    const response = await fetch(src);
    if (!response.ok) return;
    option = await response.json();
  } catch {
    return;
  }

  if (gen !== generation) return;
  if (!document.contains(container)) return;
  if (instances.has(container)) return;

  let chart;
  try {
    chart = echartsModule.init(holder, resolveTheme(container));
    chart.setOption(/** @type {Record<string, unknown>} */ (option));
  } catch {
    return;
  }

  /** @type {ResizeObserver | null} */
  let resizeObserver = null;
  if (typeof ResizeObserver !== "undefined") {
    resizeObserver = new ResizeObserver(() => {
      try {
        chart.resize();
      } catch {
        // The chart may already be disposed.
      }
    });
    resizeObserver.observe(holder);
  }

  /** @type {ArataEChartsRecord} */
  const record = { container, holder, chart, resizeObserver };
  instances.set(container, record);
  container.classList.add("is-enhanced");
}

/**
 * Resolve the ECharts theme for a container. Explicit `light`/`dark`
 * attributes win; `auto` (and the absent attribute) follows the site
 * dark class on `<html>`, with `null` meaning the default theme.
 *
 * @param {Element} container
 * @returns {string | null}
 */
function resolveTheme(container) {
  const theme = container.getAttribute("data-echarts-theme");
  if (theme === "dark") return "dark";
  if (theme === "light") return null;
  return document.documentElement.classList.contains("dark") ? "dark" : null;
}

function destroyAll() {
  // Copy keys first: destroyInstance mutates the map.
  for (const container of Array.from(instances.keys())) {
    destroyInstance(container);
  }
  instances.clear();
}

/** @param {Element} container */
function destroyInstance(container) {
  const record = instances.get(container);
  if (!record) return;
  instances.delete(container);
  try {
    if (record.resizeObserver) record.resizeObserver.disconnect();
  } catch {
    // Observer may already be disconnected.
  }
  try {
    if (record.chart && typeof record.chart.dispose === "function") {
      record.chart.dispose();
    }
  } catch {
    // Chart may already be torn down.
  }
  try {
    record.holder.textContent = "";
  } catch {
    // Holder may already be detached.
  }
  try {
    container.classList.remove("is-enhanced");
  } catch {
    // Class removal on detached nodes is best-effort.
  }
}

/**
 * Return the loaded ECharts module, or `null` when it is not usable yet.
 *
 * A plain `typeof window.echarts !== "undefined"` check is not enough:
 * browsers expose elements with an `id` as named properties on `window`,
 * so a heading such as `<h2 id="echarts">` makes `window.echarts` an
 * `HTMLHeadingElement` before the runtime has loaded. Validate the
 * callable surface instead, mirroring the Highlight.js global check in
 * `syntax_highlight.ffi.mjs`.
 *
 * @returns {ArataEChartsModule | null}
 */
function getEChartsModule() {
  const candidate = window.echarts;
  if (candidate && typeof candidate.init === "function") {
    return candidate;
  }
  return null;
}

/**
 * @param {string} url
 * @returns {Promise<ArataEChartsModule>}
 */
function loadECharts(url) {
  const resolvedUrl = normalizeUrl(url, DEFAULT_ECHARTS_URL);
  const existingModule = getEChartsModule();
  if (existingModule) {
    return Promise.resolve(existingModule);
  }
  if (modulePromise && moduleUrl === resolvedUrl) return modulePromise;
  moduleUrl = resolvedUrl;
  modulePromise = loadScript(resolvedUrl).then(() => {
    const loadedModule = getEChartsModule();
    if (!loadedModule) {
      throw new Error("ECharts global missing after load");
    }
    return loadedModule;
  });
  // Allow a retry after failure so a later route with an embed can succeed.
  modulePromise.catch(() => {
    modulePromise = null;
    moduleUrl = null;
  });
  return modulePromise;
}

/**
 * @param {string} url
 * @returns {Promise<void>}
 */
function loadScript(url) {
  return new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = url;
    script.async = true;
    script.onload = () => resolve(undefined);
    script.onerror = () => reject(new Error(`Failed to load ${url}`));
    document.head.appendChild(script);
  });
}
