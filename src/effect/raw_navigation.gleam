//// Raw HTML link bypass effect.
////
//// Modem intercepts same-origin anchor clicks and turns them into
//// SPA navigations. Links to raw HTML pages (emitted as real static
//// files by the build pipeline) must keep their default full-page
//// navigation instead: the host serves the emitted file, and SPA
//// routing never sees the route.
////
//// This effect arms the capture-phase bypass in
//// `src/ffi/raw_navigation.ffi.mjs` once the runtime configuration
//// (including the raw page routes from `content_index.json`) has
//// loaded. It is app-lifetime state: installed a single time after
//// `ContentLoaded`, idempotent across repeated calls, and never
//// removed — there is no SPA teardown for a listener that only ever
//// lets the browser navigate away.
////
//// Important invariants:
//// - callers pass the resolved `base_path` and raw page routes from
////   the decoded runtime content; the FFI must not guess them;
//// - the JavaScript side must never throw into a click handler.

import gleam/string
import lustre/effect.{type Effect}

/// Install the raw-page link bypass for the current document.
///
/// Safe to call repeatedly with the same arguments: already-installed
/// listeners are not stacked.
pub fn install(base_path: String, raw_pages: List(String)) -> Effect(Nil) {
  use _ <- effect.from
  install_raw_link_bypass(base_path, string.join(raw_pages, "\n"))
  Nil
}

@external(javascript, "../ffi/raw_navigation.ffi.mjs", "install_raw_link_bypass")
fn install_raw_link_bypass(base_path: String, raw_paths: String) -> Nil
