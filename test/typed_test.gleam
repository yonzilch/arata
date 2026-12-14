//// Tests for the `typed` shortcode.
////
//// Covers parsing, validation, escaping, generated markup, and Markdown
//// expansion. Runtime animation initialization, repeated initialization,
//// cleanup, and dependency loading live in the DOM FFI
//// (`src/ffi/typed.ffi.mjs`); the source checks at the end of this file
//// guard its structural invariants because Gleeunit cannot run a browser
//// DOM.

import data/markdown
import gleam/option.{None, Some}
import gleam/string
import gleeunit
import gleeunit/should
import shortcodes/typed
import simplifile

pub fn main() -> Nil {
  gleeunit.main()
}

fn must_parse(arg_string: String) -> typed.TypedEmbed {
  let assert Ok(embed) = typed.parse(arg_string)
  embed
}

fn must_render(arg_string: String) -> String {
  let assert Ok(html) = typed.render(arg_string)
  html
}

// PARSING -------------------------------------------------------------------

pub fn minimal_strings_only_parses_test() {
  let embed = must_parse("strings=\"Hello, world.\"")
  embed.strings |> should.equal(["Hello, world."])
  embed.type_speed |> should.equal(None)
  embed.back_speed |> should.equal(None)
  embed.start_delay |> should.equal(None)
  embed.back_delay |> should.equal(None)
  embed.loop_count |> should.equal(None)
  embed.fade_out_delay |> should.equal(None)
  embed.cursor_char |> should.equal(None)
  embed.loop |> should.equal(None)
  embed.smart_backspace |> should.equal(None)
  embed.shuffle |> should.equal(None)
  embed.show_cursor |> should.equal(None)
  embed.fade_out |> should.equal(None)
}

pub fn pipe_separated_strings_are_trimmed_test() {
  let embed = must_parse("strings=\" First sentence. || Second sentence. | \"")
  embed.strings |> should.equal(["First sentence.", "Second sentence."])
}

pub fn full_params_parse_test() {
  let embed =
    must_parse(
      "strings=\"First.|Second.\", type_speed=50, back_speed=0, start_delay=100, back_delay=700, loop_count=3, fade_out_delay=250, cursor_char=\"▎\", loop=true, smart_backspace=false, shuffle=true, show_cursor=false, fade_out=true",
    )
  embed.type_speed |> should.equal(Some(50))
  embed.back_speed |> should.equal(Some(0))
  embed.start_delay |> should.equal(Some(100))
  embed.back_delay |> should.equal(Some(700))
  embed.loop_count |> should.equal(Some(3))
  embed.fade_out_delay |> should.equal(Some(250))
  embed.cursor_char |> should.equal(Some("▎"))
  embed.loop |> should.equal(Some(True))
  embed.smart_backspace |> should.equal(Some(False))
  embed.shuffle |> should.equal(Some(True))
  embed.show_cursor |> should.equal(Some(False))
  embed.fade_out |> should.equal(Some(True))
}

pub fn bare_bool_flags_parse_as_true_test() {
  let embed = must_parse("strings=\"Hi.\", loop, shuffle")
  embed.loop |> should.equal(Some(True))
  embed.shuffle |> should.equal(Some(True))
}

pub fn bool_values_are_case_insensitive_test() {
  let embed = must_parse("strings=\"Hi.\", loop=\"TRUE\", fade_out=\"False\"")
  embed.loop |> should.equal(Some(True))
  embed.fade_out |> should.equal(Some(False))
}

// VALIDATION ERRORS -----------------------------------------------------------

pub fn missing_strings_is_an_error_test() {
  typed.parse("") |> should.be_error()
  typed.parse("type_speed=50") |> should.be_error()
  typed.parse("strings=\"\"") |> should.be_error()
  typed.parse("strings=\" | \"") |> should.be_error()
}

pub fn unknown_param_is_an_error_test() {
  // Typed.js options outside the stable contract (attribute typing,
  // callbacks) are rejected rather than passed through.
  typed.parse("strings=\"Hi.\", attr=\"placeholder\"") |> should.be_error()
  typed.parse("strings=\"Hi.\", on_begin=\"x\"") |> should.be_error()
}

pub fn bare_non_bool_param_is_an_error_test() {
  typed.parse("strings=\"Hi.\", type_speed") |> should.be_error()
  typed.parse("strings") |> should.be_error()
}

pub fn invalid_number_is_an_error_test() {
  typed.parse("strings=\"Hi.\", type_speed=-5") |> should.be_error()
  typed.parse("strings=\"Hi.\", type_speed=1.5") |> should.be_error()
  typed.parse("strings=\"Hi.\", back_delay=\"fast\"") |> should.be_error()
  typed.parse("strings=\"Hi.\", loop_count=-1") |> should.be_error()
}

pub fn invalid_bool_is_an_error_test() {
  typed.parse("strings=\"Hi.\", loop=yes") |> should.be_error()
  typed.parse("strings=\"Hi.\", shuffle=\"1\"") |> should.be_error()
}

// RENDERED MARKUP -------------------------------------------------------------

pub fn render_emits_span_target_and_fallback_test() {
  let html = must_render("strings=\"Hello, world.\"")
  string.contains(html, "<span class=\"typed-embed\"") |> should.be_true()
  string.contains(html, "data-arata-typed=\"true\"") |> should.be_true()
  string.contains(html, "data-typed-strings=\"[&quot;Hello, world.&quot;]\"")
  |> should.be_true()
  string.contains(html, "data-typed-target=\"true\"") |> should.be_true()
  string.contains(html, ">Hello, world.</span>") |> should.be_true()
  string.contains(html, "<script") |> should.be_false()
}

pub fn render_emits_options_only_when_set_test() {
  let html = must_render("strings=\"Hi.\"")
  string.contains(html, "data-typed-type-speed=") |> should.be_false()
  string.contains(html, "data-typed-loop=") |> should.be_false()
  string.contains(html, "data-typed-cursor-char=") |> should.be_false()

  let html =
    must_render(
      "strings=\"First.|Second.\", type_speed=50, loop=true, smart_backspace=false, cursor_char=\"▎\"",
    )
  string.contains(html, "data-typed-type-speed=\"50\"") |> should.be_true()
  string.contains(html, "data-typed-loop=\"true\"") |> should.be_true()
  string.contains(html, "data-typed-smart-backspace=\"false\"")
  |> should.be_true()
  string.contains(html, "data-typed-cursor-char=\"▎\"") |> should.be_true()
  string.contains(html, "[&quot;First.&quot;,&quot;Second.&quot;]")
  |> should.be_true()
}

pub fn render_exposes_strings_to_assistive_tech_test() {
  let html = must_render("strings=\"First.|Second.\"")
  string.contains(html, "aria-label=\"First. Second.\"") |> should.be_true()
  string.contains(html, "aria-hidden=\"true\"") |> should.be_true()
}

pub fn render_escapes_text_and_attributes_test() {
  let html = must_render("strings=\"<script>alert(1)</script>\"")
  string.contains(html, "<script>alert") |> should.be_false()
  string.contains(html, "&lt;script&gt;") |> should.be_true()
}

pub fn render_preserves_typed_pause_escapes_test() {
  let html = must_render("strings=\"First ^1000 sentence.\"")
  string.contains(html, "First ^1000 sentence.") |> should.be_true()
}

// MARKDOWN EXPANSION ----------------------------------------------------------

pub fn expansion_renders_typed_test() {
  let assert Ok(html) =
    markdown.expand_shortcodes(
      "Before\n\n{{ typed(strings=\"First.|Second.\", loop=true) }}\n\nAfter",
    )
  string.contains(html, "<span") |> should.be_true()
  string.contains(html, "data-arata-typed") |> should.be_true()
  string.contains(html, "Before") |> should.be_true()
  string.contains(html, "After") |> should.be_true()
}

pub fn expansion_errors_on_invalid_typed_test() {
  markdown.expand_shortcodes("{{ typed(type_speed=50) }}")
  |> should.be_error()
  markdown.expand_shortcodes("{{ typed(strings=\"Hi.\", type_speed=-1) }}")
  |> should.be_error()
}

pub fn expansion_skips_fenced_code_test() {
  let md = "```markdown\n{{ typed(strings=\"Hi.\") }}\n```"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_skips_inline_code_test() {
  let md = "`{{ typed(strings=\"Hi.\") }}`"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_leaves_other_constructs_test() {
  let md = "{{ typedx(strings=\"Hi.\") }} and {{ something }}"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

// FFI STRUCTURAL INVARIANTS -------------------------------------------------
// The DOM enhancement cannot run under Gleeunit, so these assertions guard
// the required lifecycle behavior directly in the FFI source: lazy runtime
// loading, one instance per container, stale discard, fallback restore,
// reduced-motion settling, and idempotent cleanup.

fn ffi_source() -> String {
  let assert Ok(contents) = simplifile.read("src/ffi/typed.ffi.mjs")
  contents
}

pub fn ffi_lazy_loads_only_with_embeds_test() {
  let source = ffi_source()
  string.contains(source, "[data-arata-typed]") |> should.be_true()
  string.contains(source, "loadTyped") |> should.be_true()
  string.contains(source, "new typedModule") |> should.be_true()
  // No eager static import of the Typed.js runtime.
  string.contains(source, "import Typed") |> should.be_false()
}

pub fn ffi_uses_plain_text_content_type_test() {
  let source = ffi_source()
  string.contains(source, "contentType: \"null\"") |> should.be_true()
}

pub fn ffi_clears_and_restores_fallback_test() {
  let source = ffi_source()
  // The target must be cleared before construction: Typed.js would
  // otherwise adopt the fallback text as its first string.
  string.contains(source, "target.textContent = \"\"") |> should.be_true()
  string.contains(source, "target.textContent = fallback") |> should.be_true()
  string.contains(source, "record.fallback") |> should.be_true()
}

pub fn ffi_duplicate_stale_and_cleanup_guards_test() {
  let source = ffi_source()
  string.contains(source, "instances.has") |> should.be_true()
  string.contains(source, "generation") |> should.be_true()
  string.contains(source, "document.contains") |> should.be_true()
  string.contains(source, "destroy") |> should.be_true()
  string.contains(source, "pruneDetached") |> should.be_true()
  string.contains(source, "cleanup_typed_embeds") |> should.be_true()
  string.contains(source, "enhance_typed_embeds") |> should.be_true()
}

pub fn ffi_settles_reduced_motion_without_loading_test() {
  let source = ffi_source()
  string.contains(source, "prefers-reduced-motion: reduce") |> should.be_true()
  string.contains(source, "settleStatic") |> should.be_true()
}

pub fn ffi_validates_typed_global_shape_test() {
  // Regression guard (mirrors the ECharts check): an element with
  // `id="Typed"` makes `window.Typed` an HTMLElement via named window
  // properties, so the loader must validate the constructor surface
  // instead of mere existence.
  let source = ffi_source()
  string.contains(source, "getTypedModule") |> should.be_true()
  string.contains(source, "typeof candidate === \"function\"")
  |> should.be_true()
}

pub fn effect_exposes_enhance_and_cleanup_test() {
  let assert Ok(source) = simplifile.read("src/effect/typed.gleam")
  string.contains(source, "typed.ffi.mjs") |> should.be_true()
  string.contains(source, "enhance_typed_embeds") |> should.be_true()
  string.contains(source, "cleanup_typed_embeds") |> should.be_true()
}

pub fn defaults_pin_typed_version_test() {
  let assert Ok(source) = simplifile.read("src/config/defaults.gleam")
  string.contains(source, "typed.js@3.0.0/dist/typed.umd.js")
  |> should.be_true()
  string.contains(source, "typed.js@2.0.0") |> should.be_false()
}
