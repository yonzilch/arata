//// Tests for the `youtube` shortcode.
////
//// Covers parsing, validation, escaping, generated markup, and Markdown
//// expansion. The embed needs no runtime enhancement (the iframe is the
//// baseline), so unlike the other media shortcodes there is no FFI
//// surface to guard here.

import data/markdown
import gleam/option.{None, Some}
import gleam/string
import gleeunit
import gleeunit/should
import shortcodes/youtube
import simplifile

pub fn main() -> Nil {
  gleeunit.main()
}

fn must_parse(arg_string: String) -> youtube.YoutubeEmbed {
  let assert Ok(embed) = youtube.parse(arg_string)
  embed
}

fn must_render(arg_string: String) -> String {
  let assert Ok(html) = youtube.render(arg_string)
  html
}

// PARSING -------------------------------------------------------------------

pub fn minimal_id_only_parses_test() {
  let embed = must_parse("id=\"FtutLA63Cp8\"")
  embed.id |> should.equal("FtutLA63Cp8")
  embed.title |> should.equal(None)
  embed.caption |> should.equal(None)
  embed.loading |> should.equal(None)
  embed.start |> should.equal(None)
  embed.end |> should.equal(None)
  embed.autoplay |> should.equal(None)
  embed.mute |> should.equal(None)
  embed.loop |> should.equal(None)
  embed.controls |> should.equal(None)
  embed.allow_fullscreen |> should.equal(None)
}

pub fn full_params_parse_test() {
  let embed =
    must_parse(
      "id=\"FtutLA63Cp8\", title=\"Demo\", caption=\"A demo video.\", loading=\"eager\", start=30, end=60, autoplay=true, mute=false, loop=true, controls=false, allow_fullscreen=false",
    )
  embed.title |> should.equal(Some("Demo"))
  embed.caption |> should.equal(Some("A demo video."))
  embed.loading |> should.equal(Some("eager"))
  embed.start |> should.equal(Some(30))
  embed.end |> should.equal(Some(60))
  embed.autoplay |> should.equal(Some(True))
  embed.mute |> should.equal(Some(False))
  embed.loop |> should.equal(Some(True))
  embed.controls |> should.equal(Some(False))
  embed.allow_fullscreen |> should.equal(Some(False))
}

pub fn bare_bool_flags_parse_as_true_test() {
  let embed = must_parse("id=\"FtutLA63Cp8\", autoplay, loop")
  embed.autoplay |> should.equal(Some(True))
  embed.loop |> should.equal(Some(True))
}

pub fn bool_and_loading_values_are_case_insensitive_test() {
  let embed = must_parse("id=\"FtutLA63Cp8\", mute=\"TRUE\", loading=\"LAZY\"")
  embed.mute |> should.equal(Some(True))
  embed.loading |> should.equal(Some("lazy"))
}

pub fn id_alphabet_includes_hyphen_and_underscore_test() {
  youtube.is_valid_video_id("aB3-_xY9zQ1") |> should.be_true()
  youtube.is_valid_video_id("FtutLA63Cp8") |> should.be_true()
}

// VALIDATION ERRORS -----------------------------------------------------------

pub fn missing_id_is_an_error_test() {
  youtube.parse("") |> should.be_error()
  youtube.parse("title=\"Demo\"") |> should.be_error()
  youtube.parse("id=\"\"") |> should.be_error()
}

pub fn invalid_id_is_an_error_test() {
  // Too short, too long, and characters outside the ID alphabet.
  youtube.parse("id=\"abc\"") |> should.be_error()
  youtube.parse("id=\"FtutLA63Cp8x\"") |> should.be_error()
  youtube.parse("id=\"0RKpf3rK57!\"") |> should.be_error()
  youtube.parse("id=\"0RKpf3rK5/I\"") |> should.be_error()
  youtube.parse("id=\"0RKp f3rK57\"") |> should.be_error()
  youtube.is_valid_video_id("0RKpf3rK57") |> should.be_false()
  youtube.is_valid_video_id("") |> should.be_false()
}

pub fn unknown_param_is_an_error_test() {
  // Hugo's `class` passthrough and generic player parameters are
  // deliberately outside the arata contract.
  youtube.parse("id=\"FtutLA63Cp8\", class=\"wide\"") |> should.be_error()
  youtube.parse("id=\"FtutLA63Cp8\", src=\"/v.mp4\"") |> should.be_error()
}

pub fn bare_non_bool_param_is_an_error_test() {
  youtube.parse("id=\"FtutLA63Cp8\", title") |> should.be_error()
  youtube.parse("id") |> should.be_error()
}

pub fn invalid_number_is_an_error_test() {
  youtube.parse("id=\"FtutLA63Cp8\", start=-5") |> should.be_error()
  youtube.parse("id=\"FtutLA63Cp8\", end=1.5") |> should.be_error()
  youtube.parse("id=\"FtutLA63Cp8\", start=\"soon\"") |> should.be_error()
}

pub fn end_not_after_start_is_an_error_test() {
  youtube.parse("id=\"FtutLA63Cp8\", start=60, end=60") |> should.be_error()
  youtube.parse("id=\"FtutLA63Cp8\", start=60, end=30") |> should.be_error()
  must_parse("id=\"FtutLA63Cp8\", start=30, end=60")
  must_parse("id=\"FtutLA63Cp8\", end=60")
  must_parse("id=\"FtutLA63Cp8\", start=0")
}

pub fn invalid_bool_is_an_error_test() {
  youtube.parse("id=\"FtutLA63Cp8\", loop=yes") |> should.be_error()
  youtube.parse("id=\"FtutLA63Cp8\", autoplay=\"1\"") |> should.be_error()
}

pub fn invalid_loading_is_an_error_test() {
  youtube.parse("id=\"FtutLA63Cp8\", loading=\"auto\"") |> should.be_error()
}

// RENDERED MARKUP -------------------------------------------------------------

pub fn render_emits_figure_iframe_and_defaults_test() {
  let html = must_render("id=\"FtutLA63Cp8\"")
  string.contains(html, "<figure class=\"youtube-embed\">") |> should.be_true()
  string.contains(
    html,
    "src=\"https://www.youtube-nocookie.com/embed/FtutLA63Cp8\"",
  )
  |> should.be_true()
  string.contains(html, "title=\"YouTube video\"") |> should.be_true()
  string.contains(html, "loading=\"lazy\"") |> should.be_true()
  string.contains(html, "allowfullscreen") |> should.be_true()
  string.contains(html, "<figcaption>") |> should.be_false()
  string.contains(html, "<script") |> should.be_false()
}

pub fn render_emits_query_params_in_fixed_order_test() {
  let html =
    must_render(
      "id=\"FtutLA63Cp8\", start=30, end=60, autoplay=true, loop=true, controls=false",
    )
  string.contains(
    html,
    "https://www.youtube-nocookie.com/embed/FtutLA63Cp8?autoplay=1&amp;controls=0&amp;end=60&amp;loop=1&amp;playlist=FtutLA63Cp8&amp;mute=1&amp;start=30",
  )
  |> should.be_true()
}

pub fn render_autoplay_forces_mute_test() {
  let html = must_render("id=\"FtutLA63Cp8\", autoplay=true")
  string.contains(html, "autoplay=1") |> should.be_true()
  string.contains(html, "mute=1") |> should.be_true()

  let html = must_render("id=\"FtutLA63Cp8\", mute=true")
  string.contains(html, "autoplay=1") |> should.be_false()
  string.contains(html, "mute=1") |> should.be_true()

  let html = must_render("id=\"FtutLA63Cp8\", mute=false")
  string.contains(html, "mute=1") |> should.be_false()
}

pub fn render_loop_and_controls_only_when_opted_in_test() {
  let html = must_render("id=\"FtutLA63Cp8\", loop=false, controls=true")
  string.contains(html, "loop=1") |> should.be_false()
  string.contains(html, "playlist=") |> should.be_false()
  string.contains(html, "controls=0") |> should.be_false()
}

pub fn render_allow_fullscreen_and_loading_test() {
  let html =
    must_render("id=\"FtutLA63Cp8\", allow_fullscreen=false, loading=\"eager\"")
  string.contains(html, "allowfullscreen") |> should.be_false()
  string.contains(html, "loading=\"eager\"") |> should.be_true()

  let html = must_render("id=\"FtutLA63Cp8\", allow_fullscreen=true")
  string.contains(html, "allowfullscreen") |> should.be_true()
}

pub fn render_title_and_caption_test() {
  let html =
    must_render("id=\"FtutLA63Cp8\", title=\"Demo\", caption=\"A demo video.\"")
  string.contains(html, "title=\"Demo\"") |> should.be_true()
  string.contains(html, "<figcaption>A demo video.</figcaption>")
  |> should.be_true()

  // An explicitly empty title falls back to the default iframe title.
  let html = must_render("id=\"FtutLA63Cp8\", title=\"\"")
  string.contains(html, "title=\"YouTube video\"") |> should.be_true()
}

pub fn render_escapes_text_and_attributes_test() {
  let html =
    must_render(
      "id=\"FtutLA63Cp8\", title=\"<script>alert(1)</script>\", caption=\"<b>x</b>\"",
    )
  string.contains(html, "<script>alert") |> should.be_false()
  string.contains(html, "&lt;script&gt;") |> should.be_true()
  string.contains(html, "&lt;b&gt;x&lt;/b&gt;") |> should.be_true()
}

// MARKDOWN EXPANSION ----------------------------------------------------------

pub fn expansion_renders_youtube_test() {
  let assert Ok(html) =
    markdown.expand_shortcodes(
      "Before\n\n{{ youtube(id=\"FtutLA63Cp8\", loading=\"lazy\") }}\n\nAfter",
    )
  string.contains(html, "<figure") |> should.be_true()
  string.contains(html, "youtube-nocookie.com/embed/FtutLA63Cp8")
  |> should.be_true()
  string.contains(html, "Before") |> should.be_true()
  string.contains(html, "After") |> should.be_true()
}

pub fn expansion_errors_on_invalid_youtube_test() {
  markdown.expand_shortcodes("{{ youtube(title=\"Demo\") }}")
  |> should.be_error()
  markdown.expand_shortcodes("{{ youtube(id=\"too-short\") }}")
  |> should.be_error()
  markdown.expand_shortcodes(
    "{{ youtube(id=\"FtutLA63Cp8\", start=60, end=30) }}",
  )
  |> should.be_error()
}

pub fn expansion_skips_fenced_code_test() {
  let md = "```markdown\n{{ youtube(id=\"FtutLA63Cp8\") }}\n```"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_skips_inline_code_test() {
  let md = "`{{ youtube(id=\"FtutLA63Cp8\") }}`"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

pub fn expansion_leaves_other_constructs_test() {
  // Hugo's positional form is not an arata shortcode call shape and is
  // left verbatim, like every other unrecognized construct.
  let md = "{{ youtube FtutLA63Cp8 }} and {{ youtubex(id=\"FtutLA63Cp8\") }}"
  let assert Ok(html) = markdown.expand_shortcodes(md)
  html |> should.equal(md)
}

// SOURCE INVARIANTS -----------------------------------------------------------
// There is no runtime FFI for this shortcode; these checks pin that the
// stylesheet the pipeline bundles actually carries the embed rules.

pub fn css_carries_embed_layout_rules_test() {
  let assert Ok(css) = simplifile.read("src/css/youtube.css")
  string.contains(css, ".youtube-embed-player") |> should.be_true()
  string.contains(css, "aspect-ratio: 16 / 9") |> should.be_true()
  string.contains(css, ".youtube-embed-frame") |> should.be_true()
}
