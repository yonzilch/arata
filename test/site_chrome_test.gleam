//// Structural invariants for the site chrome boot script and the raw
//// link bypass FFI.
////
//// Both are plain-JavaScript DOM enhancements that Gleeunit cannot
//// execute, so these assertions guard their lifecycle contract
//// directly in the FFI sources, mirroring the shortcode FFI tests:
//// mount discovery, idempotency, fallback preservation, theme
//// sharing, and capture-phase bypass.

import gleam/string
import gleeunit
import gleeunit/should
import simplifile

pub fn main() -> Nil {
  gleeunit.main()
}

fn chrome_source() -> String {
  let assert Ok(contents) = simplifile.read("src/ffi/site_chrome.mjs")
  contents
}

fn bypass_source() -> String {
  let assert Ok(contents) = simplifile.read("src/ffi/raw_navigation.ffi.mjs")
  contents
}

// SITE CHROME ---------------------------------------------------------------

pub fn chrome_discovers_mount_and_manifest_test() {
  let source = chrome_source()
  string.contains(source, "[data-arata-site-chrome]") |> should.be_true()
  string.contains(source, "arata-site.json") |> should.be_true()
  string.contains(source, "arata-chrome.js") |> should.be_true()
}

pub fn chrome_is_progressive_and_idempotent_test() {
  let source = chrome_source()
  // Failed enhancement leaves the author's fallback content untouched:
  // the mount is only replaced after data loaded successfully.
  string.contains(source, "replaceChildren") |> should.be_true()
  string.contains(source, "data-arata-chrome-enhanced") |> should.be_true()
  // The boot script must never throw into the host page.
  string.contains(source, "catch") |> should.be_true()
}

pub fn chrome_shares_theme_with_spa_test() {
  let source = chrome_source()
  string.contains(source, "theme-storage") |> should.be_true()
  string.contains(source, "prefers-color-scheme: dark") |> should.be_true()
}

pub fn chrome_inserts_text_safely_test() {
  // Manifest text goes through textContent, never innerHTML.
  let source = chrome_source()
  string.contains(source, "textContent") |> should.be_true()
  string.contains(source, ".innerHTML") |> should.be_false()
}

// RAW LINK BYPASS -------------------------------------------------------------

pub fn bypass_captures_before_modem_test() {
  let source = bypass_source()
  string.contains(source, "addEventListener") |> should.be_true()
  string.contains(source, "stopPropagation") |> should.be_true()
  // Registered in the capture phase so modem's bubble listener at the
  // document never sees raw-page clicks.
  string.contains(source, "true,") |> should.be_true()
}

pub fn bypass_never_prevents_default_test() {
  // The browser's own full-page navigation must proceed untouched.
  let source = bypass_source()
  string.contains(source, "event.preventDefault") |> should.be_false()
}

pub fn bypass_install_is_idempotent_test() {
  let source = bypass_source()
  string.contains(source, "installedKey") |> should.be_true()
  string.contains(source, "install_raw_link_bypass") |> should.be_true()
}

pub fn bypass_normalizes_base_path_test() {
  let source = bypass_source()
  string.contains(source, "normalizePath") |> should.be_true()
  string.contains(source, "window.location.host") |> should.be_true()
}

pub fn effect_exposes_install_test() {
  let assert Ok(source) = simplifile.read("src/effect/raw_navigation.gleam")
  string.contains(source, "raw_navigation.ffi.mjs") |> should.be_true()
  string.contains(source, "install_raw_link_bypass") |> should.be_true()
}

pub fn pipeline_emits_chrome_assets_test() {
  let assert Ok(source) = simplifile.read("src/build/pipeline.gleam")
  string.contains(source, "arata-chrome.js") |> should.be_true()
  string.contains(source, "arata-site.json") |> should.be_true()
  string.contains(source, "data-arata-site-chrome") |> should.be_true()
  string.contains(source, "bundle_site_chrome") |> should.be_true()
  string.contains(source, "site_chrome.mjs") |> should.be_true()
}
