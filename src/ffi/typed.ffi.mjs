// arata — typed FFI: runtime enhancement for `typed` shortcode output.
//
// The build-time `typed` shortcode emits a `<span data-arata-typed>`
// carrying the strings as a JSON discovery attribute plus the first
// string as visible fallback text inside its target span. This module
// upgrades that placeholder with Typed.js: it clears the fallback
// (Typed.js would otherwise adopt the existing target text as its
// first string), then constructs `new Typed(target, options)` with
// plain-text semantics (`contentType: "null"`).
//
// Important invariants:
// - The Typed.js runtime is loaded only when mounted content contains
//   typed shortcode output; pages without embeds never download it.
// - Each mounted container owns at most one Typed instance; repeated
//   enhancement calls never create a second instance.
// - Async initialization that completes after its container was removed is
//   discarded; cleanup is idempotent, destroys every live instance, and
//   restores the fallback text.
// - Enhancement failure never removes the fallback text: the target is
//   only cleared immediately before construction and restored on error.
// - Runtime asset URLs come from config (assets.typed_url); the default
//   below is only a fallback for callers passing no URL.

const DEFAULT_TYPED_URL =
  "https://cdn.jsdelivr.net/npm/typed.js@3.0.0/dist/typed.umd.js";

const SELECTOR = "[data-arata-typed]";
const TARGET_SELECTOR = "[data-typed-target]";
const OBSERVE_TIMEOUT_MS = 1500;
// Upstream Typed.js defaults `typeSpeed` to 0 (instant), which is not a
// sensible embed default; omitted `type_speed` therefore types at 50ms.
const DEFAULT_TYPE_SPEED = 50;

/**
 * @typedef {Object} ArataTypedRecord
 * @property {Element} container
 * @property {HTMLElement} target
 * @property {ArataTypedInstance | null} typed
 * @property {string} fallback
 */

/** @type {Map<Element, ArataTypedRecord>} */
let instances = new Map();
let generation = 0;
let scheduled = false;
/** @type {MutationObserver | null} */
let observer = null;
/** @type {number | null} */
let observerTimer = null;
/** @type {Promise<ArataTypedCtor> | null} */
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

/** @param {string} typed_url */
export function enhance_typed_embeds(typed_url) {
  if (typeof window === "undefined" || typeof document === "undefined") return;
  const resolvedUrl = normalizeUrl(typed_url, DEFAULT_TYPED_URL);
  // Reset the cached load when the configured URL changes.
  if (modulePromise && moduleUrl !== resolvedUrl) {
    modulePromise = null;
    moduleUrl = null;
  }
  // Prune instances whose containers left the document (SPA content swap).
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

export function cleanup_typed_embeds() {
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
  // Reduced-motion containers settle statically on their fallback text
  // without ever loading the runtime.
  /** @type {Element[]} */
  const pending = [];
  for (const container of containers) {
    if (gen !== generation) return;
    if (!document.contains(container)) continue;
    if (instances.has(container)) continue;
    if (prefersReducedMotion()) {
      settleStatic(container);
      continue;
    }
    pending.push(container);
  }
  if (pending.length === 0) return;

  let typedModule;
  try {
    typedModule = await loadTyped(resolvedUrl);
  } catch {
    return;
  }
  if (gen !== generation) return;

  for (const container of pending) {
    if (gen !== generation) return;
    if (!document.contains(container)) continue;
    if (instances.has(container)) continue;
    enhanceOne(container, typedModule, gen);
  }
}

/**
 * @param {Element} container
 * @param {ArataTypedCtor} typedModule
 * @param {number} gen
 */
function enhanceOne(container, typedModule, gen) {
  const target = resolveTarget(container);
  if (!target) return;
  const strings = resolveStrings(container);
  if (strings.length === 0) return;
  const fallback = target.textContent?.trim() || strings[0] || "";

  /** @type {Record<string, unknown>} */
  const options = {
    strings,
    typeSpeed: readIntAttr(
      container,
      "data-typed-type-speed",
      DEFAULT_TYPE_SPEED,
    ),
    // Strings are plain text: never parse them as HTML.
    contentType: "null",
    // Cursor blink and fade-out styles ship in arata's typed.css.
    autoInsertCss: false,
    fadeOutClass: "typed-fade-out",
  };
  applyIntOption(options, "backSpeed", container, "data-typed-back-speed");
  applyIntOption(options, "startDelay", container, "data-typed-start-delay");
  applyIntOption(options, "backDelay", container, "data-typed-back-delay");
  applyIntOption(options, "loopCount", container, "data-typed-loop-count");
  applyIntOption(
    options,
    "fadeOutDelay",
    container,
    "data-typed-fade-out-delay",
  );
  applyBoolOption(options, "loop", container, "data-typed-loop");
  applyBoolOption(
    options,
    "smartBackspace",
    container,
    "data-typed-smart-backspace",
  );
  applyBoolOption(options, "shuffle", container, "data-typed-shuffle");
  applyBoolOption(options, "showCursor", container, "data-typed-show-cursor");
  applyBoolOption(options, "fadeOut", container, "data-typed-fade-out");
  const cursorChar = container.getAttribute("data-typed-cursor-char");
  if (cursorChar) options.cursorChar = cursorChar;

  // Typed.js adopts any existing target text as its first string and
  // continues typing from its end, so the fallback must be cleared
  // right before construction (and is restored on failure/teardown).
  target.textContent = "";
  /** @type {ArataTypedInstance} */
  let typed;
  try {
    typed = new typedModule(target, options);
  } catch {
    target.textContent = fallback;
    return;
  }

  if (gen !== generation || !document.contains(container)) {
    try {
      typed.destroy();
    } catch {
      // Instance may already be torn down.
    }
    return;
  }
  if (instances.has(container)) {
    try {
      typed.destroy();
    } catch {
      // Instance may already be torn down.
    }
    return;
  }

  /** @type {ArataTypedRecord} */
  const record = { container, target, typed, fallback };
  instances.set(container, record);
  container.classList.add("is-enhanced");
}

/**
 * Settle a container on its static fallback text (reduced motion):
 * register it so repeated enhancement skips it, but never construct a
 * Typed instance.
 *
 * @param {Element} container
 */
function settleStatic(container) {
  const target = resolveTarget(container);
  if (!target) return;
  const strings = resolveStrings(container);
  const fallback = target.textContent?.trim() || strings[0] || "";
  target.textContent = fallback;
  /** @type {ArataTypedRecord} */
  const record = { container, target, typed: null, fallback };
  instances.set(container, record);
  container.classList.add("is-enhanced");
}

/**
 * @param {Element} container
 * @returns {HTMLElement | null}
 */
function resolveTarget(container) {
  return /** @type {HTMLElement | null} */ (
    container.querySelector(TARGET_SELECTOR)
  );
}

/**
 * @param {Element} container
 * @returns {string[]}
 */
function resolveStrings(container) {
  const raw = container.getAttribute("data-typed-strings");
  if (!raw) return [];
  try {
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter(
        (/** @type {unknown} */ value) =>
          typeof value === "string" && value.trim() !== "",
      )
      .map((/** @type {string} */ value) => value.trim());
  } catch {
    return [];
  }
}

/**
 * @param {Element} container
 * @param {string} attr
 * @param {number} fallback
 * @returns {number}
 */
function readIntAttr(container, attr, fallback) {
  const raw = container.getAttribute(attr);
  if (raw === null) return fallback;
  const value = Number(raw);
  if (!Number.isInteger(value) || value < 0) return fallback;
  return value;
}

/**
 * Set `options[name]` only when the container carries `attr` with a
 * valid non-negative integer, so omitted options keep Typed.js
 * defaults.
 *
 * @param {Record<string, unknown>} options
 * @param {string} name
 * @param {Element} container
 * @param {string} attr
 */
function applyIntOption(options, name, container, attr) {
  const raw = container.getAttribute(attr);
  if (raw === null) return;
  const value = Number(raw);
  if (!Number.isInteger(value) || value < 0) return;
  options[name] = value;
}

/**
 * Set `options[name]` only when the container carries `attr` with an
 * explicit `true`/`false`, so omitted options keep Typed.js defaults.
 *
 * @param {Record<string, unknown>} options
 * @param {string} name
 * @param {Element} container
 * @param {string} attr
 */
function applyBoolOption(options, name, container, attr) {
  const raw = container.getAttribute(attr);
  if (raw === "true") {
    options[name] = true;
  } else if (raw === "false") {
    options[name] = false;
  }
}

function prefersReducedMotion() {
  return (
    typeof window.matchMedia === "function" &&
    window.matchMedia("(prefers-reduced-motion: reduce)").matches
  );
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
    if (record.typed && typeof record.typed.destroy === "function") {
      record.typed.destroy();
    }
  } catch {
    // Instance may already be torn down.
  }
  try {
    // Typed.destroy clears the target; restore the readable fallback.
    record.target.textContent = record.fallback;
  } catch {
    // Target may already be detached.
  }
  try {
    container.classList.remove("is-enhanced");
  } catch {
    // Class removal on detached nodes is best-effort.
  }
}

/**
 * Return the loaded Typed constructor, or `null` when it is not usable yet.
 *
 * A plain `typeof window.Typed !== "undefined"` check is not enough:
 * browsers expose elements with an `id` as named properties on `window`,
 * so an element such as `<div id="Typed">` makes `window.Typed` an
 * `HTMLElement` before the runtime has loaded. Validate the callable
 * surface instead, mirroring the ECharts global check.
 *
 * @returns {ArataTypedCtor | null}
 */
function getTypedModule() {
  const candidate = window.Typed;
  if (candidate && typeof candidate === "function") {
    return candidate;
  }
  return null;
}

/**
 * @param {string} url
 * @returns {Promise<ArataTypedCtor>}
 */
function loadTyped(url) {
  const resolvedUrl = normalizeUrl(url, DEFAULT_TYPED_URL);
  const existingModule = getTypedModule();
  if (existingModule) {
    return Promise.resolve(existingModule);
  }
  if (modulePromise && moduleUrl === resolvedUrl) return modulePromise;
  moduleUrl = resolvedUrl;
  modulePromise = loadScript(resolvedUrl).then(() => {
    const loadedModule = getTypedModule();
    if (!loadedModule) {
      throw new Error("Typed global missing after load");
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
