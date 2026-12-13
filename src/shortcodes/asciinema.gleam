//// Asciinema shortcode.
////
//// Embeds an asciinema terminal recording (asciicast `.cast` file) with
//// the asciinema player. Authors describe the recording and basic playback
//// intent only; player-specific options beyond the stable contract,
//// JavaScript callbacks, and plugin configuration must never be added to
//// this module.
////
//// Authors embed recordings with Zola-style syntax:
////
////   {{ asciinema(src="/casts/demo.cast") }}
////   {{ asciinema(src="/casts/demo.cast", cols=80, rows=24, theme="dracula", autoplay=true, loop=true, speed=2, idle_time_limit=2, start_at="0:25", poster="npt:1:17", title="Demo", caption="A terminal session.") }}
////   {{ asciinema(src="https://asciinema.org/a/AbCdEf.cast") }}
////
//// Only `src` is required. All other parameters are optional:
//// `cols`, `rows`, `speed`, `idle_time_limit`, `start_at`, `poster`,
//// `theme`, `preload`, `title`, `caption`, `autoplay`, `loop`.
////
//// At build time `parse/1` validates and normalizes the parameters into a
//// typed `AsciinemaEmbed`, and `view/1` emits semantic, non-executable
//// markup: a `<figure>` with an empty player holder and a direct
//// recording-source link. The generated markup contains no initialization
//// scripts; a runtime enhancement discovers the stable
//// `data-arata-asciinema` marker and mounts the player in the holder.
////
//// Important invariants:
//// - generated text and attributes are escaped;
//// - unsafe source protocols are rejected;
//// - the recording-source link remains usable when runtime enhancement
////   fails.

import gleam.{type UtfCodepoint}
import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

/// Typed internal representation of an `asciinema` shortcode.
pub type AsciinemaEmbed {
  AsciinemaEmbed(
    src: String,
    cols: Option(Int),
    rows: Option(Int),
    speed: Option(Float),
    idle_time_limit: Option(Float),
    start_at: Option(String),
    poster: Option(String),
    theme: Option(String),
    autoplay: Bool,
    preload: Bool,
    loop: Bool,
    title: Option(String),
    caption: Option(String),
  )
}

/// Build-time failure for `asciinema` shortcode parameters.
pub type AsciinemaError {
  /// `src` was absent or empty.
  MissingSrc
  /// A parameter name outside the stable contract was used.
  UnknownParam(param: String)
  /// A boolean parameter was not `true` or `false`.
  InvalidBoolean(param: String, value: String)
  /// A numeric parameter was not a valid positive number.
  InvalidNumber(param: String, value: String)
  /// A string parameter had a value outside its supported format.
  InvalidValue(param: String, value: String)
  /// A parameter was used without a value (bare flag form).
  MissingValue(param: String)
  /// `src` used a protocol outside the safe set.
  UnsafeSource(param: String, value: String)
}

/// Render an `AsciinemaError` as a stable diagnostic message.
pub fn render_error(error: AsciinemaError) -> String {
  case error {
    MissingSrc -> "asciinema shortcode missing required parameter `src`"
    UnknownParam(param) ->
      "asciinema shortcode unknown parameter `" <> param <> "`"
    InvalidBoolean(param, value) ->
      "asciinema shortcode parameter `"
      <> param
      <> "` must be `true` or `false`, got `"
      <> value
      <> "`"
    InvalidNumber(param, value) ->
      "asciinema shortcode parameter `"
      <> param
      <> "` must be a positive number, got `"
      <> value
      <> "`"
    InvalidValue(param, value) ->
      "asciinema shortcode parameter `"
      <> param
      <> "` has an unsupported value: `"
      <> value
      <> "`"
    MissingValue(param) ->
      "asciinema shortcode parameter `" <> param <> "` requires a value"
    UnsafeSource(param, value) ->
      "asciinema shortcode parameter `"
      <> param
      <> "` uses unsafe protocol: `"
      <> value
      <> "`"
  }
}

/// Parse a shortcode argument string into a typed `AsciinemaEmbed`.
///
/// The argument string is the text inside `asciinema(...)`, for example:
/// `src="/demo.cast", cols=80`. Values may be double-quoted,
/// single-quoted, or bare. Boolean parameters additionally accept the bare
/// flag form (`autoplay` means `autoplay=true`).
pub fn parse(arg_string: String) -> Result(AsciinemaEmbed, AsciinemaError) {
  case parse_params(arg_string) {
    Error(error) -> Error(error)
    Ok(fields) -> build_embed(fields)
  }
}

/// Parse and render an argument string in one step.
pub fn render(arg_string: String) -> Result(String, AsciinemaError) {
  parse(arg_string)
  |> result.map(view)
}

/// Render the non-executable markup for a validated embed.
///
/// The output is a `<figure class="asciinema-embed">` containing an empty
/// player holder, an optional `<figcaption>`, and a direct source link.
/// Discovery attributes are `data-arata-asciinema` plus one
/// `data-asciinema-*` attribute per option the author set; options that
/// were omitted stay absent so player-side defaults apply.
pub fn view(embed: AsciinemaEmbed) -> String {
  let holder =
    "<div class=\"asciinema-embed-player\" data-asciinema-player=\"true\"></div>"

  let caption = caption_html(embed.title, embed.caption)

  let source_link =
    "<p class=\"asciinema-embed-source\"><a href=\""
    <> escape_attr(embed.src)
    <> "\">Recording source</a></p>"

  "<figure class=\"asciinema-embed\" data-arata-asciinema=\"true\" data-asciinema-src=\""
  <> escape_attr(embed.src)
  <> "\""
  <> discovery_attrs(embed)
  <> ">"
  <> holder
  <> caption
  <> source_link
  <> "</figure>"
}

fn discovery_attrs(embed: AsciinemaEmbed) -> String {
  []
  |> append_int_attr("cols", embed.cols)
  |> append_int_attr("rows", embed.rows)
  |> append_float_attr("speed", embed.speed)
  |> append_float_attr("idle-time-limit", embed.idle_time_limit)
  |> append_string_attr("start-at", embed.start_at)
  |> append_string_attr("poster", embed.poster)
  |> append_string_attr("theme", embed.theme)
  |> append_bool_attr("autoplay", embed.autoplay)
  |> append_bool_attr("loop", embed.loop)
  |> append_bool_attr("preload", embed.preload)
  |> string.join("")
}

fn append_int_attr(
  attrs: List(String),
  name: String,
  value: Option(Int),
) -> List(String) {
  case value {
    Some(number) ->
      list.append(attrs, [
        " data-asciinema-" <> name <> "=\"" <> int.to_string(number) <> "\"",
      ])
    None -> attrs
  }
}

fn append_float_attr(
  attrs: List(String),
  name: String,
  value: Option(Float),
) -> List(String) {
  case value {
    Some(number) ->
      list.append(attrs, [
        " data-asciinema-" <> name <> "=\"" <> float.to_string(number) <> "\"",
      ])
    None -> attrs
  }
}

fn append_string_attr(
  attrs: List(String),
  name: String,
  value: Option(String),
) -> List(String) {
  case value {
    Some(text) ->
      list.append(attrs, [
        " data-asciinema-" <> name <> "=\"" <> escape_attr(text) <> "\"",
      ])
    None -> attrs
  }
}

fn append_bool_attr(
  attrs: List(String),
  name: String,
  value: Bool,
) -> List(String) {
  case value {
    True -> list.append(attrs, [" data-asciinema-" <> name <> "=\"true\""])
    False -> attrs
  }
}

fn caption_html(title: Option(String), caption: Option(String)) -> String {
  case title, caption {
    None, None -> ""
    Some(text), None -> "<figcaption>" <> escape_text(text) <> "</figcaption>"
    None, Some(text) -> "<figcaption>" <> escape_text(text) <> "</figcaption>"
    Some(title_text), Some(caption_text) ->
      "<figcaption><span class=\"asciinema-embed-title\">"
      <> escape_text(title_text)
      <> "</span> "
      <> escape_text(caption_text)
      <> "</figcaption>"
  }
}

/// Report whether a URL (or root-relative/relative path) is safe as a
/// recording `src`.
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

const known_themes = [
  "asciinema",
  "dracula",
  "gruvbox-dark",
  "monokai",
  "nord",
  "solarized-dark",
  "solarized-light",
  "tango",
]

const known_params = [
  "src",
  "cols",
  "rows",
  "speed",
  "idle_time_limit",
  "start_at",
  "poster",
  "theme",
  "autoplay",
  "preload",
  "loop",
  "title",
  "caption",
]

const bool_params = ["autoplay", "preload", "loop"]

fn parse_params(
  arg_string: String,
) -> Result(Dict(String, String), AsciinemaError) {
  case split_params(arg_string) {
    Ok(chunks) -> collect_fields(chunks, dict.new())
    Error(error) -> Error(error)
  }
}

fn collect_fields(
  chunks: List(String),
  acc: Dict(String, String),
) -> Result(Dict(String, String), AsciinemaError) {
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

fn parse_chunk(chunk: String) -> Result(#(String, String), AsciinemaError) {
  let chunk = string.trim(chunk)
  case chunk {
    "" -> Error(MissingValue(""))
    _ -> parse_nonempty_chunk(chunk)
  }
}

fn parse_nonempty_chunk(
  chunk: String,
) -> Result(#(String, String), AsciinemaError) {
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
        True ->
          case list.contains(bool_params, key) {
            True -> Ok(#(key, "true"))
            False -> Error(MissingValue(key))
          }
      }
    }
  }
}

fn split_params(arg_string: String) -> Result(List(String), AsciinemaError) {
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
) -> Result(AsciinemaEmbed, AsciinemaError) {
  case dict.get(fields, "src") {
    Error(_) -> Error(MissingSrc)
    Ok(raw_src) -> {
      let src = string.trim(raw_src)
      case src {
        "" -> Error(MissingSrc)
        _ ->
          case is_safe_source(src) {
            False -> Error(UnsafeSource("src", src))
            True -> build_embed_rest(src, fields)
          }
      }
    }
  }
}

fn build_embed_rest(
  src: String,
  fields: Dict(String, String),
) -> Result(AsciinemaEmbed, AsciinemaError) {
  case resolve_int(fields, "cols") {
    Error(error) -> Error(error)
    Ok(cols) ->
      case resolve_int(fields, "rows") {
        Error(error) -> Error(error)
        Ok(rows) ->
          case resolve_number(fields, "speed") {
            Error(error) -> Error(error)
            Ok(speed) ->
              case resolve_number(fields, "idle_time_limit") {
                Error(error) -> Error(error)
                Ok(idle_time_limit) ->
                  case resolve_start_at(fields) {
                    Error(error) -> Error(error)
                    Ok(start_at) ->
                      case resolve_poster(fields) {
                        Error(error) -> Error(error)
                        Ok(poster) ->
                          case resolve_theme(fields) {
                            Error(error) -> Error(error)
                            Ok(theme) ->
                              case resolve_bools(fields) {
                                Error(error) -> Error(error)
                                Ok(#(autoplay, preload, loop)) ->
                                  Ok(AsciinemaEmbed(
                                    src: src,
                                    cols: cols,
                                    rows: rows,
                                    speed: speed,
                                    idle_time_limit: idle_time_limit,
                                    start_at: start_at,
                                    poster: poster,
                                    theme: theme,
                                    autoplay: autoplay,
                                    preload: preload,
                                    loop: loop,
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
  }
}

fn resolve_int(
  fields: Dict(String, String),
  key: String,
) -> Result(Option(Int), AsciinemaError) {
  case dict.get(fields, key) {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.trim(raw)
      case is_unsigned_decimal(value) {
        False -> Error(InvalidNumber(key, value))
        True ->
          case int.parse(value) {
            Ok(number) if number > 0 -> Ok(Some(number))
            _ -> Error(InvalidNumber(key, value))
          }
      }
    }
  }
}

fn resolve_number(
  fields: Dict(String, String),
  key: String,
) -> Result(Option(Float), AsciinemaError) {
  case dict.get(fields, key) {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.trim(raw)
      case is_decimal(value) {
        False -> Error(InvalidNumber(key, value))
        // `float.parse` rejects bare integers such as `2`, so fall back to
        // the integer parser for values without a decimal point.
        True ->
          case float.parse(value) {
            Ok(number) if number >. 0.0 -> Ok(Some(number))
            _ ->
              case int.parse(value) {
                Ok(number) if number > 0 -> Ok(Some(int.to_float(number)))
                _ -> Error(InvalidNumber(key, value))
              }
          }
      }
    }
  }
}

fn resolve_start_at(
  fields: Dict(String, String),
) -> Result(Option(String), AsciinemaError) {
  case dict.get(fields, "start_at") {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.trim(raw)
      case value {
        "" -> Ok(None)
        _ ->
          case is_time_value(value) {
            True -> Ok(Some(value))
            False -> Error(InvalidValue("start_at", value))
          }
      }
    }
  }
}

fn resolve_poster(
  fields: Dict(String, String),
) -> Result(Option(String), AsciinemaError) {
  case dict.get(fields, "poster") {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.trim(raw)
      case value {
        "" -> Ok(None)
        _ ->
          case is_valid_poster(value) {
            True -> Ok(Some(value))
            False -> Error(InvalidValue("poster", value))
          }
      }
    }
  }
}

fn is_valid_poster(value: String) -> Bool {
  case string.starts_with(value, "data:text/plain,") {
    True -> string.length(value) > string.length("data:text/plain,")
    False ->
      case string.split_once(value, ":") {
        Ok(#("npt", time)) -> is_time_value(time)
        _ -> False
      }
  }
}

fn resolve_theme(
  fields: Dict(String, String),
) -> Result(Option(String), AsciinemaError) {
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

fn resolve_bools(
  fields: Dict(String, String),
) -> Result(#(Bool, Bool, Bool), AsciinemaError) {
  case resolve_bool(fields, "autoplay") {
    Error(error) -> Error(error)
    Ok(autoplay) ->
      case resolve_bool(fields, "preload") {
        Error(error) -> Error(error)
        Ok(preload) ->
          case resolve_bool(fields, "loop") {
            Error(error) -> Error(error)
            Ok(loop) -> Ok(#(autoplay, preload, loop))
          }
      }
  }
}

fn resolve_bool(
  fields: Dict(String, String),
  key: String,
) -> Result(Bool, AsciinemaError) {
  case dict.get(fields, key) {
    Error(_) -> Ok(False)
    Ok(raw) -> {
      let lowered = string.lowercase(string.trim(raw))
      case lowered {
        "true" -> Ok(True)
        "false" -> Ok(False)
        _ -> Error(InvalidBoolean(key, string.trim(raw)))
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

fn is_unsigned_decimal(value: String) -> Bool {
  let chars = string.to_graphemes(value)
  case chars {
    [] -> False
    _ ->
      list.all(chars, fn(ch) {
        ch == "0"
        || ch == "1"
        || ch == "2"
        || ch == "3"
        || ch == "4"
        || ch == "5"
        || ch == "6"
        || ch == "7"
        || ch == "8"
        || ch == "9"
      })
  }
}

/// Whether `value` matches the player's time notations: seconds
/// (`123`, `12.5`), `mm:ss`, or `hh:mm:ss`.
fn is_time_value(value: String) -> Bool {
  let parts = string.split(value, ":")
  case list.length(parts) {
    1 -> is_decimal(value)
    2 | 3 -> list.all(parts, is_unsigned_decimal)
    _ -> False
  }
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
