//// Tests for the `echarts` shortcode.
////
//// Covers parsing, validation, escaping, generated markup, and Markdown
//// expansion. Runtime chart initialization, repeated initialization,
//// cleanup, and dependency loading live in the DOM FFI
//// (`src/ffi/echarts.ffi.mjs`); the source checks at the end of this file
//// guard its structural invariants because Gleeunit cannot run a browser
//// DOM.

import data/markdown
import gleam/option.{None, Some}
import gleam/string
import gleeunit
import gleeunit/should
import shortcodes/echarts
import simplifile

pub fn main() -> Nil {
  gleeunit.main()
}

fn must_parse(arg_string: String) -> echarts.EChartsEmbed {
  let assert Ok(embed) = echarts.parse(arg_string)
  embed
}

fn must_render(arg_string: String) -> String {
  let assert Ok(html) = echarts.render(arg_string)
  html
}

// PARSING -------------------------------------------------------------------

pub fn minimal_src_only_parses_test() {
  let embed = must_parse("src=\"/charts/line-chart.json\"")
  embed.src |> should.equal("/charts/line-chart.json")
  embed.height |> should.equal(None)
  embed.theme |> should.equal(None)
  embed.title |> should.equal(None)
  embed.caption |> should.equal(None)
}

pub fn full_params_parse_test() {
  let embed =
    must_parse(
      "src=\"/charts/line-chart.json\", height=\"420px\", theme=\"dark\", title=\"Demo\", caption=\"A chart.\"",
    )
  embed.height |> should.equal(Some("420px"))
  embed.theme |> should.equal(Some("dark"))
  embed.title |> should.equal(Some("Demo"))
  embed.caption |> should.equal(Some("A chart."))
}

pub fn theme_is_case_insensitive_test() {
  let embed = must_parse("src=\"/charts/line-chart.json\", theme=\"Dark\"")
  embed.theme |> should.equal(Some("dark"))
}

pub fn css_length_heights_parse_test() {
  must_parse("src=\"/charts/line-chart.json\", height=\"24rem\"")
  must_parse("src=\"/charts/line-chart.json\", height=\"50svh\"")
  must_parse("src=\"/charts/line-chart.json\", height=\"400.5px\"")
}

// VALIDATION ERRORS -----------------------------------------------------------

pub fn missing_src_is_an_error_test() {
  echarts.parse("height=\"400px\"") |> should.be_error()
  echarts.parse("") |> should.be_error()
  echarts.parse("src=\"\"") |> should.be_error()
}

pub fn unknown_param_is_an_error_test() {
  echarts.parse("src=\"/charts/line-chart.json\", renderer=\"svg\"")
  |> should.be_error()
}

pub fn bare_param_is_an_error_test() {
  echarts.parse("src=\"/charts/line-chart.json\", height") |> should.be_error()
}

pub fn invalid_height_is_an_error_test() {
  echarts.parse("src=\"/charts/line-chart.json\", height=\"400\"")
  |> should.be_error()
  echarts.parse("src=\"/charts/line-chart.json\", height=\"0px\"")
  |> should.be_error()
  echarts.parse("src=\"/charts/line-chart.json\", height=\"-5px\"")
  |> should.be_error()
  echarts.parse("src=\"/charts/line-chart.json\", height=\"abcpx\"")
  |> should.be_error()
}

pub fn unknown_theme_is_an_error_test() {
  echarts.parse("src=\"/charts/line-chart.json\", theme=\"blue\"")
  |> should.be_error()
  must_parse("src=\"/charts/line-chart.json\", theme=\"light\"")
  must_parse("src=\"/charts/line-chart.json\", theme=\"auto\"")
}

pub fn unsafe_src_is_an_error_test() {
  echarts.parse("src=\"javascript:alert(1)\"") |> should.be_error()
  echarts.parse("src=\"data:application/json,{}\"") |> should.be_error()
}

// RENDERED MARKUP -------------------------------------------------------------

pub fn render_emits_figure_and_holder_test() {
  let html = must_render("src=\"/charts/line-chart.json\"")
  string.contains(html, "<figure class=\"echarts-embed\"") |> should.be_true()
  string.contains(html, "data-arata-echarts=\"true\"") |> should.be_true()
  string.contains(html, "data-echarts-src=\"/charts/line-chart.json\"")
  |> should.be_true()
  string.contains(html, "data-echarts-player=\"true\"") |> should.be_true()
  string.contains(html, "<script") |> should.be_false()
}

pub fn render_emits_height_and_theme_only_when_set_test() {
  let html = must_render("src=\"/charts/line-chart.json\"")
  string.contains(html, "style=\"height:") |> should.be_false()
  string.contains(html, "data-echarts-theme=") |> should.be_false()

  let html =
    must_render(
      "src=\"/charts/line-chart.json\", height=\"420px\", theme=\"dark\"",
    )
  string.contains(html, "style=\"height:420px\"") |> should.be_true()
  string.contains(html, "data-echarts-theme=\"dark\"") |> should.be_true()
}

pub fn render_includes_source_link_and_caption_test() {
  let html =
    must_render(
      "src=\"/charts/line-chart.json\", title=\"Demo\", caption=\"A chart.\"",
    )
  string.contains(
    html,
    "<a href=\"/charts/line-chart.json\">Chart source (JSON)</a>",
  )
  |> should.be_true()
  string.contains(html, "<figcaption>") |> should.be_true()
  string.contains(html, "Demo") |> should.be_true()
  string.contains(html, "A chart.") |> should.be_true()
}

pub fn render_escapes_text_and_attributes_test() {
  let html =
    must_render(
      "src=\"/charts/line-chart.json\", title=\"<script>alert(1)</script>\"",
    )
  string.contains(html, "<script>alert") |> should.be_false()
  string.contains(html, "&lt;script&gt;") |> should.be_true()
}

// MARKDOWN EXPANSION ----------------------------------------------------------

pub fn expansion_renders_echarts_test() {
  let assert Ok(html) =
    markdown.expand_shortcodes(
      "Before\n\n{{ echarts(src=\"/charts/line-chart.json\") }}\n\nAfter",
    )
  string.contains(html, "<figure") |> should.be_true()
  string.contains(html, "data-arata-echarts") |> should.be_true()
  string.contains(html, "Before") |> should.be_true()
  string.contains(html, "After") |> should.be_true()
}

pub fn expansion_errors_on_invalid_echarts_test() {
  markdown.expand_shortcodes("{{ echarts(height=\"400px\") }}")
  |> should.be_error()
  markdown.expand_shortcodes("{{ echarts(src=\"/c.json\", theme=\"blue\") }}")
  |> should.be_error()
}

pub fn expansion_skips_fenced_code_test() {
  let md = "```markdown\n{{ echarts(src=\"/charts/line-chart.json\") }}\n```"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_skips_inline_code_test() {
  let md = "`{{ echarts(src=\"/charts/line-chart.json\") }}`"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_leaves_other_constructs_test() {
  let md = "{{ note(src=\"/charts/line-chart.json\") }} and {{ something }}"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

// FFI STRUCTURAL INVARIANTS -------------------------------------------------
// The DOM enhancement cannot run under Gleeunit, so these assertions guard
// the required lifecycle behavior directly in the FFI source: lazy runtime
// loading, option fetching, one chart per container, stale discard, and
// idempotent cleanup.

fn ffi_source() -> String {
  let assert Ok(contents) = simplifile.read("src/ffi/echarts.ffi.mjs")
  contents
}

pub fn ffi_lazy_loads_only_with_embeds_test() {
  let source = ffi_source()
  string.contains(source, "[data-arata-echarts]") |> should.be_true()
  string.contains(source, "loadECharts") |> should.be_true()
  string.contains(source, "setOption") |> should.be_true()
  string.contains(source, "fetch(src)") |> should.be_true()
  // No eager static import of the ECharts runtime.
  string.contains(source, "import echarts") |> should.be_false()
}

pub fn ffi_duplicate_stale_and_cleanup_guards_test() {
  let source = ffi_source()
  string.contains(source, "instances.has") |> should.be_true()
  string.contains(source, "generation") |> should.be_true()
  string.contains(source, "document.contains") |> should.be_true()
  string.contains(source, "dispose") |> should.be_true()
  string.contains(source, "pruneDetached") |> should.be_true()
  string.contains(source, "cleanup_echarts_embeds") |> should.be_true()
  string.contains(source, "enhance_echarts_embeds") |> should.be_true()
}

pub fn ffi_validates_echarts_global_shape_test() {
  // Regression: an `<h2 id="echarts">` heading makes `window.echarts` an
  // HTMLHeadingElement via named window properties, so the loader must
  // validate the callable surface (`init`) instead of mere existence.
  let source = ffi_source()
  string.contains(source, "getEChartsModule") |> should.be_true()
  string.contains(source, "typeof candidate.init") |> should.be_true()
}

pub fn effect_exposes_enhance_and_cleanup_test() {
  let assert Ok(source) = simplifile.read("src/effect/echarts.gleam")
  string.contains(source, "echarts.ffi.mjs") |> should.be_true()
  string.contains(source, "enhance_echarts_embeds") |> should.be_true()
  string.contains(source, "cleanup_echarts_embeds") |> should.be_true()
}

pub fn defaults_pin_echarts_version_test() {
  let assert Ok(source) = simplifile.read("src/config/defaults.gleam")
  string.contains(source, "echarts@6.1.0") |> should.be_true()
  string.contains(source, "echarts@6.0.0") |> should.be_false()
}
