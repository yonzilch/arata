//// Tests for the `asciinema` shortcode.
////
//// Covers parsing, validation, escaping, generated markup, and Markdown
//// expansion. Runtime player initialization, repeated initialization,
//// cleanup, and dependency loading live in the DOM FFI
//// (`src/ffi/asciinema.ffi.mjs`); the source checks at the end of this file
//// guard its structural invariants because Gleeunit cannot run a browser
//// DOM.

import data/markdown
import gleam/option.{None, Some}
import gleam/string
import gleeunit
import gleeunit/should
import shortcodes/asciinema
import simplifile

pub fn main() -> Nil {
  gleeunit.main()
}

fn must_parse(arg_string: String) -> asciinema.AsciinemaEmbed {
  let assert Ok(embed) = asciinema.parse(arg_string)
  embed
}

fn must_render(arg_string: String) -> String {
  let assert Ok(html) = asciinema.render(arg_string)
  html
}

// PARSING -------------------------------------------------------------------

pub fn minimal_src_only_parses_test() {
  let embed = must_parse("src=\"/casts/demo.cast\"")
  embed.src |> should.equal("/casts/demo.cast")
  embed.cols |> should.equal(None)
  embed.rows |> should.equal(None)
  embed.speed |> should.equal(None)
  embed.idle_time_limit |> should.equal(None)
  embed.start_at |> should.equal(None)
  embed.poster |> should.equal(None)
  embed.theme |> should.equal(None)
  embed.autoplay |> should.equal(False)
  embed.preload |> should.equal(False)
  embed.loop |> should.equal(False)
}

pub fn full_params_parse_test() {
  let embed =
    must_parse(
      "src=\"/casts/demo.cast\", cols=80, rows=24, speed=2, idle_time_limit=2.5, start_at=\"0:25\", poster=\"npt:1:17\", theme=\"dracula\", title=\"Demo\", caption=\"A session.\", autoplay=true, preload=true, loop=true",
    )
  embed.cols |> should.equal(Some(80))
  embed.rows |> should.equal(Some(24))
  embed.speed |> should.equal(Some(2.0))
  embed.idle_time_limit |> should.equal(Some(2.5))
  embed.start_at |> should.equal(Some("0:25"))
  embed.poster |> should.equal(Some("npt:1:17"))
  embed.theme |> should.equal(Some("dracula"))
  embed.title |> should.equal(Some("Demo"))
  embed.caption |> should.equal(Some("A session."))
  embed.autoplay |> should.equal(True)
  embed.preload |> should.equal(True)
  embed.loop |> should.equal(True)
}

pub fn bare_bool_flag_parses_as_true_test() {
  let embed = must_parse("src=\"/casts/demo.cast\", autoplay")
  embed.autoplay |> should.equal(True)
}

pub fn hosted_cast_url_parses_test() {
  let embed = must_parse("src=\"https://asciinema.org/a/AbCd123.cast\"")
  embed.src |> should.equal("https://asciinema.org/a/AbCd123.cast")
}

// VALIDATION ERRORS -----------------------------------------------------------

pub fn missing_src_is_an_error_test() {
  asciinema.parse("cols=80") |> should.be_error()
  asciinema.parse("") |> should.be_error()
  asciinema.parse("src=\"\"") |> should.be_error()
}

pub fn unknown_param_is_an_error_test() {
  asciinema.parse("src=\"/casts/demo.cast\", frobnicate=1") |> should.be_error()
}

pub fn invalid_boolean_is_an_error_test() {
  asciinema.parse("src=\"/casts/demo.cast\", autoplay=\"yes\"")
  |> should.be_error()
}

pub fn invalid_cols_and_rows_are_errors_test() {
  must_parse("src=\"/casts/demo.cast\", cols=80")
  asciinema.parse("src=\"/casts/demo.cast\", cols=0") |> should.be_error()
  asciinema.parse("src=\"/casts/demo.cast\", cols=-1") |> should.be_error()
  asciinema.parse("src=\"/casts/demo.cast\", cols=abc") |> should.be_error()
  asciinema.parse("src=\"/casts/demo.cast\", rows=24.5") |> should.be_error()
}

pub fn invalid_speed_and_idle_time_limit_are_errors_test() {
  asciinema.parse("src=\"/casts/demo.cast\", speed=0") |> should.be_error()
  asciinema.parse("src=\"/casts/demo.cast\", speed=abc") |> should.be_error()
  asciinema.parse("src=\"/casts/demo.cast\", idle_time_limit=-2")
  |> should.be_error()
}

pub fn invalid_start_at_is_an_error_test() {
  asciinema.parse("src=\"/casts/demo.cast\", start_at=\"soon\"")
  |> should.be_error()
  asciinema.parse("src=\"/casts/demo.cast\", start_at=\"1:2:3:4\"")
  |> should.be_error()
  must_parse("src=\"/casts/demo.cast\", start_at=\"125\"")
  must_parse("src=\"/casts/demo.cast\", start_at=\"2:03\"")
  must_parse("src=\"/casts/demo.cast\", start_at=\"1:02:03\"")
}

pub fn invalid_poster_is_an_error_test() {
  asciinema.parse("src=\"/casts/demo.cast\", poster=\"/images/poster.jpg\"")
  |> should.be_error()
  must_parse("src=\"/casts/demo.cast\", poster=\"npt:83\"")
  must_parse("src=\"/casts/demo.cast\", poster=\"data:text/plain,Hello\"")
}

pub fn unknown_theme_is_an_error_test() {
  asciinema.parse("src=\"/casts/demo.cast\", theme=\"solarized\"")
  |> should.be_error()
  must_parse("src=\"/casts/demo.cast\", theme=\"Nord\"")
}

pub fn unsafe_src_is_an_error_test() {
  asciinema.parse("src=\"javascript:alert(1)\"") |> should.be_error()
  asciinema.parse("src=\"data:text/plain,hi\"") |> should.be_error()
}

// RENDERED MARKUP -------------------------------------------------------------

pub fn render_emits_figure_and_holder_test() {
  let html = must_render("src=\"/casts/demo.cast\"")
  string.contains(html, "<figure class=\"asciinema-embed\"") |> should.be_true()
  string.contains(html, "data-arata-asciinema=\"true\"") |> should.be_true()
  string.contains(html, "data-asciinema-src=\"/casts/demo.cast\"")
  |> should.be_true()
  string.contains(html, "data-asciinema-player=\"true\"") |> should.be_true()
  string.contains(html, "<script") |> should.be_false()
}

pub fn render_emits_only_set_options_test() {
  let html = must_render("src=\"/casts/demo.cast\"")
  string.contains(html, "data-asciinema-cols=") |> should.be_false()
  string.contains(html, "data-asciinema-theme=") |> should.be_false()

  let html =
    must_render("src=\"/casts/demo.cast\", cols=80, theme=\"nord\", loop=true")
  string.contains(html, "data-asciinema-cols=\"80\"") |> should.be_true()
  string.contains(html, "data-asciinema-theme=\"nord\"") |> should.be_true()
  string.contains(html, "data-asciinema-loop=\"true\"") |> should.be_true()
}

pub fn render_includes_source_link_and_caption_test() {
  let html =
    must_render(
      "src=\"/casts/demo.cast\", title=\"Demo\", caption=\"A session.\"",
    )
  string.contains(html, "<a href=\"/casts/demo.cast\">Recording source</a>")
  |> should.be_true()
  string.contains(html, "<figcaption>") |> should.be_true()
  string.contains(html, "Demo") |> should.be_true()
  string.contains(html, "A session.") |> should.be_true()
}

pub fn render_escapes_text_and_attributes_test() {
  let html =
    must_render("src=\"/casts/demo.cast\", title=\"<script>alert(1)</script>\"")
  string.contains(html, "<script>alert") |> should.be_false()
  string.contains(html, "&lt;script&gt;") |> should.be_true()
}

// MARKDOWN EXPANSION ----------------------------------------------------------

pub fn expansion_renders_asciinema_test() {
  let assert Ok(html) =
    markdown.expand_shortcodes(
      "Before\n\n{{ asciinema(src=\"/casts/demo.cast\") }}\n\nAfter",
    )
  string.contains(html, "<figure") |> should.be_true()
  string.contains(html, "data-arata-asciinema") |> should.be_true()
  string.contains(html, "Before") |> should.be_true()
  string.contains(html, "After") |> should.be_true()
}

pub fn expansion_errors_on_invalid_asciinema_test() {
  markdown.expand_shortcodes("{{ asciinema(cols=80) }}") |> should.be_error()
  markdown.expand_shortcodes(
    "{{ asciinema(src=\"/casts/demo.cast\", speed=0) }}",
  )
  |> should.be_error()
}

pub fn expansion_skips_fenced_code_test() {
  let md = "```markdown\n{{ asciinema(src=\"/casts/demo.cast\") }}\n```"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_skips_inline_code_test() {
  let md = "`{{ asciinema(src=\"/casts/demo.cast\") }}`"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_leaves_other_constructs_test() {
  let md = "{{ note(src=\"/casts/demo.cast\") }} and {{ something }}"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

// FFI STRUCTURAL INVARIANTS -------------------------------------------------
// The DOM enhancement cannot run under Gleeunit, so these assertions guard
// the required lifecycle behavior directly in the FFI source: lazy player
// loading, one player per container, stale discard, and idempotent cleanup.

fn ffi_source() -> String {
  let assert Ok(contents) = simplifile.read("src/ffi/asciinema.ffi.mjs")
  contents
}

pub fn ffi_lazy_loads_only_with_embeds_test() {
  let source = ffi_source()
  string.contains(source, "[data-arata-asciinema]") |> should.be_true()
  string.contains(source, "AsciinemaPlayer") |> should.be_true()
  string.contains(source, "loadPlayer") |> should.be_true()
  string.contains(source, "ensureStylesheet") |> should.be_true()
  // No eager static import of the player bundle.
  string.contains(source, "import AsciinemaPlayer") |> should.be_false()
}

pub fn ffi_duplicate_stale_and_cleanup_guards_test() {
  let source = ffi_source()
  string.contains(source, "instances.has") |> should.be_true()
  string.contains(source, "generation") |> should.be_true()
  string.contains(source, "document.contains") |> should.be_true()
  string.contains(source, "dispose") |> should.be_true()
  string.contains(source, "pruneDetached") |> should.be_true()
  string.contains(source, "cleanup_asciinema_embeds") |> should.be_true()
  string.contains(source, "enhance_asciinema_embeds") |> should.be_true()
}

pub fn effect_exposes_enhance_and_cleanup_test() {
  let assert Ok(source) = simplifile.read("src/effect/asciinema.gleam")
  string.contains(source, "asciinema.ffi.mjs") |> should.be_true()
  string.contains(source, "enhance_asciinema_embeds") |> should.be_true()
  string.contains(source, "cleanup_asciinema_embeds") |> should.be_true()
}

pub fn defaults_pin_player_version_test() {
  let assert Ok(source) = simplifile.read("src/config/defaults.gleam")
  string.contains(source, "asciinema-player@3.19.0") |> should.be_true()
  string.contains(source, "asciinema-player@3.18.0") |> should.be_false()
}
