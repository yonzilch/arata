// arata — asciinema FFI: runtime enhancement for `asciinema` shortcode output.
//
// The build-time `asciinema` shortcode emits semantic fallback markup:
// a <figure class="asciinema-embed" data-arata-asciinema="true"> containing
// an empty player holder plus a direct recording-source link. This module
// upgrades that placeholder with the asciinema-player bundle while
// preserving the baseline on failure.
//
// Important invariants:
// - The player script and stylesheet are loaded only when mounted content
//   contains asciinema shortcode output; pages without embeds never
//   download them.
// - Each mounted container owns at most one player instance; repeated
//   enhancement calls never create a second player.
// - Async initialization that completes after its container was removed is
//   discarded; cleanup is idempotent and disposes every live player.
// - Enhancement failure never removes the recording-source link.
// - Runtime asset URLs come from config (assets.asciinema_player_url /
//   assets.asciinema_player_css_url); defaults below are only fallbacks
//   for callers passing no URL.

const DEFAULT_PLAYER_URL =
  "https://cdn.jsdelivr.net/npm/asciinema-player@3.19.0/dist/bundle/asciinema-player.min.js";
const DEFAULT_PLAYER_CSS_URL =
  "https://cdn.jsdelivr.net/npm/asciinema-player@3.19.0/dist/bundle/asciinema-player.css";

const SELECTOR = "[data-arata-asciinema]";
const CSS_ATTRIBUTE = "data-arata-asciinema-css";
const OBSERVE_TIMEOUT_MS = 1500;

/**
 * @typedef {Object} ArataAsciinemaRecord
 * @property {Element} container
 * @property {HTMLElement} holder
 * @property {ArataAsciinemaPlayerInstance} player
 */

/** @type {Map<Element, ArataAsciinemaRecord>} */
let instances = new Map();
let generation = 0;
let scheduled = false;
/** @type {MutationObserver | null} */
let observer = null;
/** @type {number | null} */
let observerTimer = null;
/** @type {Promise<ArataAsciinemaPlayerModule> | null} */
let playerPromise = null;
/** @type {string | null} */
let playerUrl = null;
/** @type {string | null} */
let appliedCssUrl = null;

/**
 * @param {unknown} url
 * @param {string} fallback
 * @returns {string}
 */
function normalizeUrl(url, fallback) {
  if (typeof url === "string" && url.trim() !== "") return url.trim();
  return fallback;
}

/**
 * @param {string} player_url
 * @param {string} css_url
 */
export function enhance_asciinema_embeds(player_url, css_url) {
  if (typeof window === "undefined" || typeof document === "undefined") return;
  const resolvedPlayerUrl = normalizeUrl(player_url, DEFAULT_PLAYER_URL);
  const resolvedCssUrl = normalizeUrl(css_url, DEFAULT_PLAYER_CSS_URL);
  // Reset the cached load when the configured URL changes.
  if (playerPromise && playerUrl !== resolvedPlayerUrl) {
    playerPromise = null;
    playerUrl = null;
  }
  // Prune players whose containers left the document (SPA content swap).
  pruneDetached();
  if (scheduled) return;
  scheduled = true;
  afterPaint(() => {
    scheduled = false;
    const containers = findContainers();
    if (containers.length > 0) {
      stopObserver();
      ensureStylesheet(resolvedCssUrl);
      void enhanceAsync(containers, ++generation, resolvedPlayerUrl);
      return;
    }
    observeUntilEmbedsExist(resolvedPlayerUrl, resolvedCssUrl);
  });
}

export function cleanup_asciinema_embeds() {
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

/**
 * @param {string} resolvedPlayerUrl
 * @param {string} resolvedCssUrl
 */
function observeUntilEmbedsExist(resolvedPlayerUrl, resolvedCssUrl) {
  if (observer || typeof MutationObserver === "undefined") return;
  if (typeof document.body === "undefined" || document.body === null) {
    // Body may not exist yet; retry on the next paint.
    afterPaint(() =>
      observeUntilEmbedsExist(resolvedPlayerUrl, resolvedCssUrl),
    );
    return;
  }
  observer = new MutationObserver(() => {
    const containers = findContainers();
    if (containers.length > 0) {
      stopObserver();
      ensureStylesheet(resolvedCssUrl);
      void enhanceAsync(containers, ++generation, resolvedPlayerUrl);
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
 * Inject the player stylesheet once, replacing any previously managed
 * link when the configured URL changes.
 *
 * @param {string} url
 */
function ensureStylesheet(url) {
  if (appliedCssUrl === url) return;
  const existing = document.querySelector(`link[${CSS_ATTRIBUTE}]`);
  if (existing && existing.getAttribute("href") === url) {
    appliedCssUrl = url;
    return;
  }
  if (existing) existing.remove();
  const link = document.createElement("link");
  link.rel = "stylesheet";
  link.type = "text/css";
  link.href = url;
  link.setAttribute(CSS_ATTRIBUTE, url);
  document.head.appendChild(link);
  appliedCssUrl = url;
}

/**
 * @param {Element[]} containers
 * @param {number} gen
 * @param {string} resolvedPlayerUrl
 * @returns {Promise<void>}
 */
async function enhanceAsync(containers, gen, resolvedPlayerUrl) {
  let playerModule;
  try {
    playerModule = await loadPlayer(resolvedPlayerUrl);
  } catch {
    return;
  }
  if (gen !== generation) return;

  for (const container of containers) {
    if (gen !== generation) return;
    if (!document.contains(container)) continue;
    if (instances.has(container)) continue;
    enhanceOne(container, playerModule);
  }
}

/**
 * @param {Element} container
 * @param {ArataAsciinemaPlayerModule} playerModule
 */
function enhanceOne(container, playerModule) {
  const src = container.getAttribute("data-asciinema-src") || "";
  if (!src) return;
  const holder =
    /** @type {HTMLElement | null} */ (
      container.querySelector("[data-asciinema-player]")
    );
  if (!holder) return;

  const opts = buildOptions(container);

  let player;
  try {
    player = playerModule.create(src, holder, opts);
  } catch {
    return;
  }

  /** @type {ArataAsciinemaRecord} */
  const record = { container, holder, player };
  instances.set(container, record);
  container.classList.add("is-enhanced");
}

/**
 * Build the asciinema-player options object from the discovery attributes
 * emitted by the build-time shortcode. Only options the author actually
 * set are present, so player-side defaults apply to everything else.
 *
 * @param {Element} container
 * @returns {Record<string, unknown>}
 */
function buildOptions(container) {
  /** @type {Record<string, unknown>} */
  const opts = {};

  const cols = numberAttr(container, "data-asciinema-cols");
  if (cols !== undefined) opts.cols = cols;

  const rows = numberAttr(container, "data-asciinema-rows");
  if (rows !== undefined) opts.rows = rows;

  const speed = numberAttr(container, "data-asciinema-speed");
  if (speed !== undefined) opts.speed = speed;

  const idleTimeLimit = numberAttr(container, "data-asciinema-idle-time-limit");
  if (idleTimeLimit !== undefined) opts.idleTimeLimit = idleTimeLimit;

  if (container.getAttribute("data-asciinema-autoplay") === "true") {
    opts.autoplay = true;
  }

  if (container.getAttribute("data-asciinema-loop") === "true") {
    opts.loop = true;
  }

  if (container.getAttribute("data-asciinema-preload") === "true") {
    opts.preload = true;
  }

  const startAt = container.getAttribute("data-asciinema-start-at");
  if (startAt) opts.startAt = startAt;

  const poster = container.getAttribute("data-asciinema-poster");
  if (poster) opts.poster = poster;

  const theme = container.getAttribute("data-asciinema-theme");
  if (theme) opts.theme = theme;

  return opts;
}

/**
 * @param {Element} container
 * @param {string} name
 * @returns {number | undefined}
 */
function numberAttr(container, name) {
  const raw = container.getAttribute(name);
  if (raw === null || raw.trim() === "") return undefined;
  const value = Number(raw);
  return Number.isFinite(value) ? value : undefined;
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
    if (record.player && typeof record.player.dispose === "function") {
      record.player.dispose();
    }
  } catch {
    // Player may already be torn down.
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
 * @param {string} url
 * @returns {Promise<ArataAsciinemaPlayerModule>}
 */
function loadPlayer(url) {
  const resolvedUrl = normalizeUrl(url, DEFAULT_PLAYER_URL);
  if (typeof window.AsciinemaPlayer !== "undefined") {
    return Promise.resolve(window.AsciinemaPlayer);
  }
  if (playerPromise && playerUrl === resolvedUrl) return playerPromise;
  playerUrl = resolvedUrl;
  playerPromise = loadScript(resolvedUrl).then(() => {
    if (typeof window.AsciinemaPlayer === "undefined") {
      throw new Error("AsciinemaPlayer global missing after load");
    }
    return window.AsciinemaPlayer;
  });
  // Allow a retry after failure so a later route with an embed can succeed.
  playerPromise.catch(() => {
    playerPromise = null;
    playerUrl = null;
  });
  return playerPromise;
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
