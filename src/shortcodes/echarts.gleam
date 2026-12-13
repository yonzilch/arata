//// ECharts shortcode.
////
//// Embeds an ECharts chart whose option is a JSON document. Authors
//// describe the chart source and basic presentation intent only;
//// ECharts-specific options beyond the stable contract, JavaScript
//// callbacks, and plugin configuration must never be added to this
//// module — chart configuration lives in the JSON document itself.
////
//// Authors embed charts with Zola-style syntax:
////
////   {{ echarts(src="/charts/line-chart.json") }}
////   {{ echarts(src="/charts/line-chart.json", height="420px", theme="dark", title="Demo", caption="A line chart.") }}
////
//// Only `src` is required. All other parameters are optional:
//// `height`, `theme`, `title`, `caption`.
////
//// At build time `parse/1` validates and normalizes the parameters into
//// a typed `EChartsEmbed`, and `view/1` emits semantic, non-executable
//// markup: a `<figure>` with an empty chart holder and a direct
//// option-source link. The generated markup contains no initialization
//// scripts; a runtime enhancement discovers the stable
//// `data-arata-echarts` marker, fetches the option JSON, and mounts
//// the chart in the holder.
////
//// Important invariants:
//// - generated text and attributes are escaped;
//// - unsafe source protocols are rejected;
//// - the option-source link remains usable when runtime enhancement
////   fails.

import gleam.{type UtfCodepoint}
import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

/// Typed internal representation of an `echarts` shortcode.
pub type EChartsEmbed {
  EChartsEmbed(
    src: String,
    height: Option(String),
    theme: Option(String),
    title: Option(String),
    caption: Option(String),
  )
}

/// Build-time failure for `echarts` shortcode parameters.
pub type EChartsError {
  /// `src` was absent or empty.
  MissingSrc
  /// A parameter name outside the stable contract was used.
  UnknownParam(param: String)
  /// A parameter had a value outside its supported format.
  InvalidValue(param: String, value: String)
  /// A parameter was used without a value.
  MissingValue(param: String)
  /// `src` used a protocol outside the safe set.
  UnsafeSource(param: String, value: String)
}

/// Render an `EChartsError` as a stable diagnostic message.
pub fn render_error(error: EChartsError) -> String {
  case error {
    MissingSrc -> "echarts shortcode missing required parameter `src`"
    UnknownParam(param) ->
      "echarts shortcode unknown parameter `" <> param <> "`"
    InvalidValue(param, value) ->
      "echarts shortcode parameter `"
      <> param
      <> "` has an unsupported value: `"
      <> value
      <> "`"
    MissingValue(param) ->
      "echarts shortcode parameter `" <> param <> "` requires a value"
    UnsafeSource(param, value) ->
      "echarts shortcode parameter `"
      <> param
      <> "` uses unsafe protocol: `"
      <> value
      <> "`"
  }
}

/// Parse a shortcode argument string into a typed `EChartsEmbed`.
///
/// The argument string is the text inside `echarts(...)`, for example:
/// `src="/charts/line.json", height="420px"`. Values may be
/// double-quoted, single-quoted, or bare.
pub fn parse(arg_string: String) -> Result(EChartsEmbed, EChartsError) {
  case parse_params(arg_string) {
    Error(error) -> Error(error)
    Ok(fields) -> build_embed(fields)
  }
}

/// Parse and render an argument string in one step.
pub fn render(arg_string: String) -> Result(String, EChartsError) {
  parse(arg_string)
  |> result.map(view)
}

/// Render the non-executable markup for a validated embed.
///
/// The output is a `<figure class="echarts-embed">` containing an empty
/// chart holder, an optional `<figcaption>`, and a direct source link.
/// Discovery attributes are `data-arata-echarts` plus `data-echarts-src`
/// and, when set, `data-echarts-theme`; a `height` parameter becomes an
/// inline style on the holder.
pub fn view(embed: EChartsEmbed) -> String {
  let holder =
    "<div class=\"echarts-embed-player\" data-echarts-player=\"true\""
    <> height_style_attr(embed.height)
    <> "></div>"

  let caption = caption_html(embed.title, embed.caption)

  let source_link =
    "<p class=\"echarts-embed-source\"><a href=\""
    <> escape_attr(embed.src)
    <> "\">Chart source (JSON)</a></p>"

  "<figure class=\"echarts-embed\" data-arata-echarts=\"true\" data-echarts-src=\""
  <> escape_attr(embed.src)
  <> "\""
  <> theme_attr(embed.theme)
  <> ">"
  <> holder
  <> caption
  <> source_link
  <> "</figure>"
}

fn height_style_attr(height: Option(String)) -> String {
  case height {
    Some(value) -> " style=\"height:" <> escape_attr(value) <> "\""
    None -> ""
  }
}

fn theme_attr(theme: Option(String)) -> String {
  case theme {
    Some(value) -> " data-echarts-theme=\"" <> escape_attr(value) <> "\""
    None -> ""
  }
}

fn caption_html(title: Option(String), caption: Option(String)) -> String {
  case title, caption {
    None, None -> ""
    Some(text), None -> "<figcaption>" <> escape_text(text) <> "</figcaption>"
    None, Some(text) -> "<figcaption>" <> escape_text(text) <> "</figcaption>"
    Some(title_text), Some(caption_text) ->
      "<figcaption><span class=\"echarts-embed-title\">"
      <> escape_text(title_text)
      <> "</span> "
      <> escape_text(caption_text)
      <> "</figcaption>"
  }
}

/// Report whether a URL (or root-relative/relative path) is safe as a
/// chart option `src`.
pub fn is_safe_source(url: String) -> Bool {
  let trimmed = string.trim(url)
  case trimmed {
    "" -> False
    _ -> !contains_whitespace(trimmed) && is_safe_form(trimmed)
  }
}

fn is_safe_form(url: String) -> Bool {
  let lowered = string.lowercase(url)
  case string.starts_with(lowered, "http://") {
    True -> has_host_after_scheme(lowered, 7)
    False ->
      case string.starts_with(lowered, "https://") {
        True -> has_host_after_scheme(lowered, 8)
        False -> is_safe_without_http(url, lowered)
      }
  }
}

fn is_safe_without_http(url: String, lowered: String) -> Bool {
  case string.starts_with(lowered, "/") {
    True -> True
    False ->
      case
        string.starts_with(lowered, "./") || string.starts_with(lowered, "../")
      {
        True -> True
        False -> has_no_scheme(url)
      }
  }
}

fn has_no_scheme(url: String) -> Bool {
  case string.split_once(url, ":") {
    Error(_) -> True
    Ok(#(before_colon, _)) ->
      string.contains(before_colon, "/")
      || string.contains(before_colon, "?")
      || string.contains(before_colon, "#")
  }
}

fn has_host_after_scheme(lowered: String, scheme_len: Int) -> Bool {
  let rest =
    string.slice(lowered, scheme_len, string.length(lowered) - scheme_len)
  let host = case string.split_once(rest, "/") {
    Ok(#(host, _)) -> host
    Error(_) -> rest
  }
  let host = case string.split_once(host, "?") {
    Ok(#(host, _)) -> host
    Error(_) -> host
  }
  let host = case string.split_once(host, "#") {
    Ok(#(host, _)) -> host
    Error(_) -> host
  }
  string.trim(host) != ""
}

fn contains_whitespace(value: String) -> Bool {
  string.contains(value, " ")
  || string.contains(value, "\t")
  || string.contains(value, "\n")
  || string.contains(value, "\r")
}

const known_themes = ["light", "dark", "auto"]

const known_params = ["src", "height", "theme", "title", "caption"]

fn parse_params(
  arg_string: String,
) -> Result(Dict(String, String), EChartsError) {
  case split_params(arg_string) {
    Ok(chunks) -> collect_fields(chunks, dict.new())
    Error(error) -> Error(error)
  }
}

fn collect_fields(
  chunks: List(String),
  acc: Dict(String, String),
) -> Result(Dict(String, String), EChartsError) {
  case chunks {
    [] -> Ok(acc)
    [chunk, ..rest] ->
      case parse_chunk(chunk) {
        Ok(#(key, value)) ->
          case list.contains(known_params, key) {
            False -> Error(UnknownParam(key))
            True -> collect_fields(rest, dict.insert(acc, key, value))
          }
        Error(error) -> Error(error)
      }
  }
}

fn parse_chunk(chunk: String) -> Result(#(String, String), EChartsError) {
  let chunk = string.trim(chunk)
  case chunk {
    "" -> Error(MissingValue(""))
    _ -> parse_nonempty_chunk(chunk)
  }
}

fn parse_nonempty_chunk(
  chunk: String,
) -> Result(#(String, String), EChartsError) {
  case string.split_once(chunk, "=") {
    Ok(#(key, raw_value)) -> {
      let key = string.lowercase(string.trim(key))
      let value = unquote(string.trim(raw_value))
      Ok(#(key, value))
    }
    Error(_) -> {
      let key = string.lowercase(string.trim(chunk))
      case list.contains(known_params, key) {
        False -> Error(UnknownParam(key))
        True -> Error(MissingValue(key))
      }
    }
  }
}

fn split_params(arg_string: String) -> Result(List(String), EChartsError) {
  case string.trim(arg_string) {
    "" -> Ok([])
    _ -> Ok(split_params_go(arg_string))
  }
}

fn split_params_go(arg_string: String) -> List(String) {
  let chars = string.to_utf_codepoints(arg_string)
  let #(chunks_rev, current) = split_loop(chars, [], "", False, False, False)
  chunk_strings(chunks_rev, current)
}

fn split_loop(
  chars: List(UtfCodepoint),
  chunks_rev: List(String),
  current: String,
  in_single: Bool,
  in_double: Bool,
  escaped: Bool,
) -> #(List(String), String) {
  case chars {
    [] -> #(chunks_rev, current)
    [char, ..rest] -> {
      let text = string.from_utf_codepoints([char])
      case escaped {
        True ->
          split_loop(
            rest,
            chunks_rev,
            current <> text,
            in_single,
            in_double,
            False,
          )
        False ->
          case text {
            "\\" ->
              split_loop(
                rest,
                chunks_rev,
                current <> text,
                in_single,
                in_double,
                True,
              )
            "'" ->
              case in_double {
                True ->
                  split_loop(
                    rest,
                    chunks_rev,
                    current <> text,
                    in_single,
                    in_double,
                    False,
                  )
                False ->
                  split_loop(
                    rest,
                    chunks_rev,
                    current <> text,
                    !in_single,
                    in_double,
                    False,
                  )
              }
            "\"" ->
              case in_single {
                True ->
                  split_loop(
                    rest,
                    chunks_rev,
                    current <> text,
                    in_single,
                    in_double,
                    False,
                  )
                False ->
                  split_loop(
                    rest,
                    chunks_rev,
                    current <> text,
                    in_single,
                    !in_double,
                    False,
                  )
              }
            "," ->
              case in_single || in_double {
                True ->
                  split_loop(
                    rest,
                    chunks_rev,
                    current <> text,
                    in_single,
                    in_double,
                    False,
                  )
                False ->
                  split_loop(
                    rest,
                    [current, ..chunks_rev],
                    "",
                    in_single,
                    in_double,
                    False,
                  )
              }
            _ ->
              split_loop(
                rest,
                chunks_rev,
                current <> text,
                in_single,
                in_double,
                False,
              )
          }
      }
    }
  }
}

fn chunk_strings(chunks_rev: List(String), current: String) -> List(String) {
  list.append(list.reverse(chunks_rev), [current])
  |> list.filter(fn(s) { string.trim(s) != "" })
}

fn unquote(value: String) -> String {
  let len = string.length(value)
  case len {
    0 -> value
    _ -> {
      let first = string.slice(value, 0, 1)
      let last = string.slice(value, len - 1, 1)
      case first, last {
        "\"", "\"" -> unescape(string.slice(value, 1, len - 2))
        "'", "'" -> unescape(string.slice(value, 1, len - 2))
        _, _ -> value
      }
    }
  }
}

fn unescape(value: String) -> String {
  value
  |> string.replace("\\\"", "\"")
  |> string.replace("\\'", "'")
  |> string.replace("\\\\", "\\")
}

fn build_embed(
  fields: Dict(String, String),
) -> Result(EChartsEmbed, EChartsError) {
  case dict.get(fields, "src") {
    Error(_) -> Error(MissingSrc)
    Ok(raw_src) -> {
      let src = string.trim(raw_src)
      case src {
        "" -> Error(MissingSrc)
        _ ->
          case is_safe_source(src) {
            False -> Error(UnsafeSource("src", src))
            True ->
              case resolve_height(fields) {
                Error(error) -> Error(error)
                Ok(height) ->
                  case resolve_theme(fields) {
                    Error(error) -> Error(error)
                    Ok(theme) ->
                      Ok(EChartsEmbed(
                        src: src,
                        height: height,
                        theme: theme,
                        title: optional_trimmed(fields, "title"),
                        caption: optional_trimmed(fields, "caption"),
                      ))
                  }
              }
          }
      }
    }
  }
}

fn resolve_height(
  fields: Dict(String, String),
) -> Result(Option(String), EChartsError) {
  case dict.get(fields, "height") {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.trim(raw)
      case value {
        "" -> Ok(None)
        _ ->
          case is_css_length(value) {
            True -> Ok(Some(value))
            False -> Error(InvalidValue("height", value))
          }
      }
    }
  }
}

fn resolve_theme(
  fields: Dict(String, String),
) -> Result(Option(String), EChartsError) {
  case dict.get(fields, "theme") {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.lowercase(string.trim(raw))
      case value {
        "" -> Ok(None)
        _ ->
          case list.contains(known_themes, value) {
            True -> Ok(Some(value))
            False -> Error(InvalidValue("theme", string.trim(raw)))
          }
      }
    }
  }
}

fn optional_trimmed(
  fields: Dict(String, String),
  key: String,
) -> Option(String) {
  case dict.get(fields, key) {
    Error(_) -> None
    Ok(raw) -> {
      let trimmed = string.trim(raw)
      case trimmed {
        "" -> None
        _ -> Some(trimmed)
      }
    }
  }
}

/// Whether `value` is a positive CSS length with an absolute or viewport
/// unit (`400px`, `24rem`, `50vh`).
fn is_css_length(value: String) -> Bool {
  // Longest suffixes first so `svh` is not consumed as `vh`, etc.
  let units = ["svh", "rem", "vh", "px", "em"]
  case list.find(units, fn(unit) { string.ends_with(value, unit) }) {
    Error(_) -> False
    Ok(unit) -> {
      let numeric =
        string.slice(value, 0, string.length(value) - string.length(unit))
      is_positive_decimal(numeric)
    }
  }
}

fn is_positive_decimal(value: String) -> Bool {
  case is_decimal(value) {
    False -> False
    True ->
      case float.parse(value) {
        Ok(number) if number >. 0.0 -> True
        _ ->
          case int.parse(value) {
            Ok(number) -> number > 0
            Error(_) -> False
          }
      }
  }
}

/// Whether `value` is a plain unsigned decimal (`2`, `0.5`) with at most
/// one dot and at least one digit.
fn is_decimal(value: String) -> Bool {
  let chars = string.to_graphemes(value)
  let #(digits, dots) =
    list.fold(chars, #(0, 0), fn(acc, ch) {
      case ch {
        "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" -> #(
          acc.0 + 1,
          acc.1,
        )
        "." -> #(acc.0, acc.1 + 1)
        _ -> #(-1, 99)
      }
    })
  digits > 0 && dots <= 1
}

fn escape_text(value: String) -> String {
  value
  |> string.replace("&", "&amp;")
  |> string.replace("<", "&lt;")
  |> string.replace(">", "&gt;")
}

fn escape_attr(value: String) -> String {
  value
  |> escape_text
  |> string.replace("\"", "&quot;")
  |> string.replace("'", "&#39;")
}
