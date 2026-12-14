//// Typed.js shortcode.
////
//// Embeds a Typed.js typing animation. Authors describe the strings to
//// type and basic playback intent only; Typed.js callbacks
//// (`onBegin`, `preStringTyped`, ...), `stringsElement` overrides,
//// attribute typing, and plugin configuration must never be added to
//// this module.
////
//// Authors embed animations with Zola-style syntax:
////
////   {{ typed(strings="Hello, world.") }}
////   {{ typed(strings="First sentence.|Second sentence.", type_speed=50, loop=true) }}
////   {{ typed(strings="This is a JavaScript library|This is an ES6 module", smart_backspace=true, cursor_char="▎") }}
////
//// Only `strings` is required: a `|`-separated list of plain-text
//// strings. Each segment is trimmed and empty segments are dropped, so
//// a string cannot itself contain `|`. All other parameters are
//// optional: `type_speed`, `back_speed`, `start_delay`, `back_delay`,
//// `loop_count`, `fade_out_delay` (non-negative integer milliseconds,
//// `loop_count` being a count), `cursor_char`, and the booleans `loop`,
//// `smart_backspace`, `shuffle`, `show_cursor`, `fade_out`.
////
//// At build time `parse/1` validates and normalizes the parameters into
//// a typed `TypedEmbed`, and `view/1` emits semantic, non-executable
//// markup: an inline `<span>` carrying the strings as a JSON discovery
//// attribute plus the first string as visible fallback text. The
//// generated markup contains no initialization scripts; a runtime
//// enhancement discovers the stable `data-arata-typed` marker, clears
//// the fallback, and mounts Typed.js on the target span.
////
//// Important invariants:
//// - strings are plain text: the runtime mounts Typed.js with
////   `contentType: "null"`, so string content is never parsed as HTML
////   and generated fallback text is escaped;
//// - generated text and attributes are escaped;
//// - Typed.js's native `^1000` pause escapes inside strings keep
////   working because they are plain text to Typed.js;
//// - the fallback text remains readable when runtime enhancement
////   fails or the user prefers reduced motion;
//// - options the author omitted stay absent from the markup so
////   runtime-side defaults apply (the FFI defaults `type_speed` to
////   50ms, unlike upstream Typed.js's instant 0).

import gleam.{type UtfCodepoint}
import gleam/dict.{type Dict}
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

/// Typed internal representation of a `typed` shortcode.
pub type TypedEmbed {
  TypedEmbed(
    strings: List(String),
    type_speed: Option(Int),
    back_speed: Option(Int),
    start_delay: Option(Int),
    back_delay: Option(Int),
    loop_count: Option(Int),
    fade_out_delay: Option(Int),
    cursor_char: Option(String),
    loop: Option(Bool),
    smart_backspace: Option(Bool),
    shuffle: Option(Bool),
    show_cursor: Option(Bool),
    fade_out: Option(Bool),
  )
}

/// Build-time failure for `typed` shortcode parameters.
pub type TypedError {
  /// `strings` was absent, empty, or contained only empty segments.
  MissingStrings
  /// A parameter name outside the stable contract was used.
  UnknownParam(param: String)
  /// A boolean parameter was not `true` or `false`.
  InvalidBoolean(param: String, value: String)
  /// An integer parameter was not a non-negative integer.
  InvalidNumber(param: String, value: String)
  /// A parameter was used without a value (bare flag form).
  MissingValue(param: String)
}

/// Render a `TypedError` as a stable diagnostic message.
pub fn render_error(error: TypedError) -> String {
  case error {
    MissingStrings -> "typed shortcode missing required parameter `strings`"
    UnknownParam(param) -> "typed shortcode unknown parameter `" <> param <> "`"
    InvalidBoolean(param, value) ->
      "typed shortcode parameter `"
      <> param
      <> "` must be `true` or `false`, got `"
      <> value
      <> "`"
    InvalidNumber(param, value) ->
      "typed shortcode parameter `"
      <> param
      <> "` must be a non-negative integer, got `"
      <> value
      <> "`"
    MissingValue(param) ->
      "typed shortcode parameter `" <> param <> "` requires a value"
  }
}

/// Parse a shortcode argument string into a typed `TypedEmbed`.
///
/// The argument string is the text inside `typed(...)`, for example:
/// `strings="First.|Second.", type_speed=50`. Values may be
/// double-quoted, single-quoted, or bare. Boolean parameters
/// additionally accept the bare flag form (`loop` means `loop=true`).
pub fn parse(arg_string: String) -> Result(TypedEmbed, TypedError) {
  case parse_params(arg_string) {
    Error(error) -> Error(error)
    Ok(fields) -> build_embed(fields)
  }
}

/// Parse and render an argument string in one step.
pub fn render(arg_string: String) -> Result(String, TypedError) {
  parse(arg_string)
  |> result.map(view)
}

/// Render the non-executable markup for a validated embed.
///
/// The output is a `<span class="typed-embed">` whose target span holds
/// the first string as fallback text. Discovery attributes are
/// `data-arata-typed` plus `data-typed-strings` (the strings as a JSON
/// array) and one `data-typed-*` attribute per option the author set;
/// options that were omitted stay absent so runtime-side defaults
/// apply. The target is `aria-hidden` because the animation rewrites
/// it character by character; the full string list is exposed instead
/// through `aria-label` on the outer span.
pub fn view(embed: TypedEmbed) -> String {
  let fallback = case list.first(embed.strings) {
    Ok(text) -> text
    Error(_) -> ""
  }

  let target =
    "<span class=\"typed-embed-target\" data-typed-target=\"true\" aria-hidden=\"true\">"
    <> escape_text(fallback)
    <> "</span>"

  "<span class=\"typed-embed\" data-arata-typed=\"true\" data-typed-strings=\""
  <> escape_attr(strings_json(embed.strings))
  <> "\""
  <> discovery_attrs(embed)
  <> " aria-label=\""
  <> escape_attr(string.join(embed.strings, " "))
  <> "\">"
  <> target
  <> "</span>"
}

fn strings_json(strings: List(String)) -> String {
  strings
  |> json.array(json.string)
  |> json.to_string
}

fn discovery_attrs(embed: TypedEmbed) -> String {
  []
  |> append_int_attr("type-speed", embed.type_speed)
  |> append_int_attr("back-speed", embed.back_speed)
  |> append_int_attr("start-delay", embed.start_delay)
  |> append_int_attr("back-delay", embed.back_delay)
  |> append_int_attr("loop-count", embed.loop_count)
  |> append_int_attr("fade-out-delay", embed.fade_out_delay)
  |> append_string_attr("cursor-char", embed.cursor_char)
  |> append_bool_attr("loop", embed.loop)
  |> append_bool_attr("smart-backspace", embed.smart_backspace)
  |> append_bool_attr("shuffle", embed.shuffle)
  |> append_bool_attr("show-cursor", embed.show_cursor)
  |> append_bool_attr("fade-out", embed.fade_out)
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
        " data-typed-" <> name <> "=\"" <> int.to_string(number) <> "\"",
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
        " data-typed-" <> name <> "=\"" <> escape_attr(text) <> "\"",
      ])
    None -> attrs
  }
}

fn append_bool_attr(
  attrs: List(String),
  name: String,
  value: Option(Bool),
) -> List(String) {
  case value {
    Some(boolean) ->
      list.append(attrs, [
        " data-typed-" <> name <> "=\"" <> bool_to_string(boolean) <> "\"",
      ])
    None -> attrs
  }
}

fn bool_to_string(value: Bool) -> String {
  case value {
    True -> "true"
    False -> "false"
  }
}

const known_params = [
  "strings",
  "type_speed",
  "back_speed",
  "start_delay",
  "back_delay",
  "loop_count",
  "fade_out_delay",
  "cursor_char",
  "loop",
  "smart_backspace",
  "shuffle",
  "show_cursor",
  "fade_out",
]

const bool_params = [
  "loop",
  "smart_backspace",
  "shuffle",
  "show_cursor",
  "fade_out",
]

fn parse_params(
  arg_string: String,
) -> Result(Dict(String, String), TypedError) {
  case split_params(arg_string) {
    Ok(chunks) -> collect_fields(chunks, dict.new())
    Error(error) -> Error(error)
  }
}

fn collect_fields(
  chunks: List(String),
  acc: Dict(String, String),
) -> Result(Dict(String, String), TypedError) {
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

fn parse_chunk(chunk: String) -> Result(#(String, String), TypedError) {
  let chunk = string.trim(chunk)
  case chunk {
    "" -> Error(MissingValue(""))
    _ -> parse_nonempty_chunk(chunk)
  }
}

fn parse_nonempty_chunk(
  chunk: String,
) -> Result(#(String, String), TypedError) {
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

fn split_params(arg_string: String) -> Result(List(String), TypedError) {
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

fn build_embed(fields: Dict(String, String)) -> Result(TypedEmbed, TypedError) {
  case resolve_strings(fields) {
    Error(error) -> Error(error)
    Ok(strings) -> build_embed_rest(fields, strings)
  }
}

fn build_embed_rest(
  fields: Dict(String, String),
  strings: List(String),
) -> Result(TypedEmbed, TypedError) {
  case resolve_int(fields, "type_speed") {
    Error(error) -> Error(error)
    Ok(type_speed) ->
      case resolve_int(fields, "back_speed") {
        Error(error) -> Error(error)
        Ok(back_speed) ->
          case resolve_int(fields, "start_delay") {
            Error(error) -> Error(error)
            Ok(start_delay) ->
              case resolve_int(fields, "back_delay") {
                Error(error) -> Error(error)
                Ok(back_delay) ->
                  case resolve_int(fields, "loop_count") {
                    Error(error) -> Error(error)
                    Ok(loop_count) ->
                      case resolve_int(fields, "fade_out_delay") {
                        Error(error) -> Error(error)
                        Ok(fade_out_delay) ->
                          case resolve_bools(fields) {
                            Error(error) -> Error(error)
                            Ok(#(
                              loop,
                              smart_backspace,
                              shuffle,
                              show_cursor,
                              fade_out,
                            )) ->
                              Ok(TypedEmbed(
                                strings: strings,
                                type_speed: type_speed,
                                back_speed: back_speed,
                                start_delay: start_delay,
                                back_delay: back_delay,
                                loop_count: loop_count,
                                fade_out_delay: fade_out_delay,
                                cursor_char: optional_trimmed(
                                  fields,
                                  "cursor_char",
                                ),
                                loop: loop,
                                smart_backspace: smart_backspace,
                                shuffle: shuffle,
                                show_cursor: show_cursor,
                                fade_out: fade_out,
                              ))
                          }
                      }
                  }
              }
          }
      }
  }
}

/// Split the `strings` parameter on `|`, trimming each segment and
/// dropping empty ones. At least one segment must remain.
fn resolve_strings(
  fields: Dict(String, String),
) -> Result(List(String), TypedError) {
  case dict.get(fields, "strings") {
    Error(_) -> Error(MissingStrings)
    Ok(raw) -> {
      let strings =
        raw
        |> string.split("|")
        |> list.map(string.trim)
        |> list.filter(fn(s) { s != "" })
      case strings {
        [] -> Error(MissingStrings)
        _ -> Ok(strings)
      }
    }
  }
}

fn resolve_int(
  fields: Dict(String, String),
  key: String,
) -> Result(Option(Int), TypedError) {
  case dict.get(fields, key) {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.trim(raw)
      case is_unsigned_decimal(value) {
        False -> Error(InvalidNumber(key, value))
        True ->
          case int.parse(value) {
            Ok(number) -> Ok(Some(number))
            Error(_) -> Error(InvalidNumber(key, value))
          }
      }
    }
  }
}

fn resolve_bools(
  fields: Dict(String, String),
) -> Result(
  #(Option(Bool), Option(Bool), Option(Bool), Option(Bool), Option(Bool)),
  TypedError,
) {
  case resolve_bool(fields, "loop") {
    Error(error) -> Error(error)
    Ok(loop) ->
      case resolve_bool(fields, "smart_backspace") {
        Error(error) -> Error(error)
        Ok(smart_backspace) ->
          case resolve_bool(fields, "shuffle") {
            Error(error) -> Error(error)
            Ok(shuffle) ->
              case resolve_bool(fields, "show_cursor") {
                Error(error) -> Error(error)
                Ok(show_cursor) ->
                  case resolve_bool(fields, "fade_out") {
                    Error(error) -> Error(error)
                    Ok(fade_out) ->
                      Ok(#(
                        loop,
                        smart_backspace,
                        shuffle,
                        show_cursor,
                        fade_out,
                      ))
                  }
              }
          }
      }
  }
}

fn resolve_bool(
  fields: Dict(String, String),
  key: String,
) -> Result(Option(Bool), TypedError) {
  case dict.get(fields, key) {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let lowered = string.lowercase(string.trim(raw))
      case lowered {
        "true" -> Ok(Some(True))
        "false" -> Ok(Some(False))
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

/// Whether `value` is a plain unsigned decimal integer (`0`, `50`).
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
