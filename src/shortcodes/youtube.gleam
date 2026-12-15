//// YouTube shortcode.
////
//// Embeds a YouTube video, following Hugo's `youtube` shortcode
//// contract adapted to arata's conventions. Authors describe the
//// video and basic playback intent only; arbitrary embed-URL
//// parameters, a custom wrapper `class`, and player-plugin
//// configuration must never be added to this module.
////
//// Authors embed videos with Zola-style syntax:
////
////   {{ youtube(id="0RKpf3rK57I") }}
////   {{ youtube(id="0RKpf3rK57I", title="Demo", caption="A demo video.", loading="lazy", start=30, end=60) }}
////   {{ youtube(id="0RKpf3rK57I", autoplay=true, loop=true) }}
////
//// Only `id` is required: the 11-character YouTube video ID. All other
//// parameters are optional: `title` (the iframe `title` attribute,
//// default `"YouTube video"`), `caption` (rendered as a `<figcaption>`),
//// `loading` (`"lazy"` by default, or `"eager"`), `start` and `end`
//// (seconds from the video start; `end` must be after `start`), and
//// the booleans `autoplay`, `mute`, `loop`, `controls`,
//// `allow_fullscreen`.
////
//// At build time `parse/1` validates and normalizes the parameters
//// into a typed `YoutubeEmbed`, and `view/1` emits semantic markup: a
//// `<figure>` with a responsive 16/9 iframe holder. Unlike the other
//// media shortcodes this embed needs no runtime enhancement and no
//// initialization scripts — the iframe is the baseline and works
//// without JavaScript.
////
//// Deliberate deviations from Hugo's shortcode:
//// - snake_case parameter names (`allow_fullscreen`, not Hugo's
////   `allowFullScreen`), matching the other arata shortcodes;
//// - the privacy-enhanced `www.youtube-nocookie.com` host is always
////   used, instead of Hugo's opt-in `privacyEnhanced` setting;
//// - `loading` defaults to `"lazy"` (Hugo defaults to `"eager"`);
//// - no `class` passthrough: the wrapper styling is fixed in
////   `src/css/youtube.css`.
////
//// Important invariants:
//// - `id` is validated to exactly 11 characters from the YouTube ID
////   alphabet before it is interpolated into the embed URL, so it can
////   never break out of the URL path;
//// - generated text and attributes are escaped;
//// - `autoplay=true` forces `mute=1` in the embed URL (Hugo semantics,
////   and what browser autoplay policies require);
//// - `loop=true` also sets `playlist=<id>`, which the YouTube embed
////   API requires to loop a single video.

import gleam.{type UtfCodepoint}
import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string

/// Typed internal representation of a `youtube` shortcode.
pub type YoutubeEmbed {
  YoutubeEmbed(
    id: String,
    title: Option(String),
    caption: Option(String),
    loading: Option(String),
    start: Option(Int),
    end: Option(Int),
    autoplay: Option(Bool),
    mute: Option(Bool),
    loop: Option(Bool),
    controls: Option(Bool),
    allow_fullscreen: Option(Bool),
  )
}

/// Build-time failure for `youtube` shortcode parameters.
pub type YoutubeError {
  /// `id` was absent or empty.
  MissingId
  /// A parameter name outside the stable contract was used.
  UnknownParam(param: String)
  /// A boolean parameter was not `true` or `false`.
  InvalidBoolean(param: String, value: String)
  /// An integer parameter was not a non-negative integer.
  InvalidNumber(param: String, value: String)
  /// A parameter had a value outside its supported format.
  InvalidValue(param: String, value: String)
  /// A parameter was used without a value (bare flag form).
  MissingValue(param: String)
}

/// Render a `YoutubeError` as a stable diagnostic message.
pub fn render_error(error: YoutubeError) -> String {
  case error {
    MissingId -> "youtube shortcode missing required parameter `id`"
    UnknownParam(param) ->
      "youtube shortcode unknown parameter `" <> param <> "`"
    InvalidBoolean(param, value) ->
      "youtube shortcode parameter `"
      <> param
      <> "` must be `true` or `false`, got `"
      <> value
      <> "`"
    InvalidNumber(param, value) ->
      "youtube shortcode parameter `"
      <> param
      <> "` must be a non-negative integer, got `"
      <> value
      <> "`"
    InvalidValue(param, value) ->
      "youtube shortcode parameter `"
      <> param
      <> "` has an unsupported value: `"
      <> value
      <> "`"
    MissingValue(param) ->
      "youtube shortcode parameter `" <> param <> "` requires a value"
  }
}

/// Parse a shortcode argument string into a typed `YoutubeEmbed`.
///
/// The argument string is the text inside `youtube(...)`, for example:
/// `id="0RKpf3rK57I", start=30`. Values may be double-quoted,
/// single-quoted, or bare. Boolean parameters additionally accept the
/// bare flag form (`autoplay` means `autoplay=true`).
pub fn parse(arg_string: String) -> Result(YoutubeEmbed, YoutubeError) {
  case parse_params(arg_string) {
    Error(error) -> Error(error)
    Ok(fields) -> build_embed(fields)
  }
}

/// Parse and render an argument string in one step.
pub fn render(arg_string: String) -> Result(String, YoutubeError) {
  parse(arg_string)
  |> result.map(view)
}

/// Render the markup for a validated embed.
///
/// The output is a `<figure class="youtube-embed">` containing a
/// responsive player holder with the YouTube iframe and an optional
/// `<figcaption>`. The iframe always targets the privacy-enhanced
/// `www.youtube-nocookie.com` embed endpoint.
pub fn view(embed: YoutubeEmbed) -> String {
  let iframe =
    "<iframe class=\"youtube-embed-frame\" src=\""
    <> escape_attr(embed_url(embed))
    <> "\" title=\""
    <> escape_attr(iframe_title(embed))
    <> "\" loading=\""
    <> escape_attr(loading_value(embed))
    <> "\""
    <> allowfullscreen_attr(embed.allow_fullscreen)
    <> "></iframe>"

  let player = "<div class=\"youtube-embed-player\">" <> iframe <> "</div>"

  "<figure class=\"youtube-embed\">"
  <> player
  <> caption_html(embed.caption)
  <> "</figure>"
}

fn iframe_title(embed: YoutubeEmbed) -> String {
  case embed.title {
    Some(text) -> text
    None -> "YouTube video"
  }
}

fn loading_value(embed: YoutubeEmbed) -> String {
  case embed.loading {
    Some(value) -> value
    None -> "lazy"
  }
}

fn allowfullscreen_attr(allow_fullscreen: Option(Bool)) -> String {
  case allow_fullscreen {
    Some(False) -> ""
    _ -> " allowfullscreen"
  }
}

fn caption_html(caption: Option(String)) -> String {
  case caption {
    None -> ""
    Some(text) -> "<figcaption>" <> escape_text(text) <> "</figcaption>"
  }
}

/// Build the privacy-enhanced embed URL for a validated embed.
///
/// Query parameters are emitted in a fixed order and only when the
/// author opted in (or, for `controls=0`, explicitly opted out), so an
/// all-defaults embed has no query string at all.
fn embed_url(embed: YoutubeEmbed) -> String {
  let base = "https://www.youtube-nocookie.com/embed/" <> embed.id
  let autoplay = embed.autoplay == Some(True)
  let mute = autoplay || embed.mute == Some(True)

  let params =
    []
    |> append_flag_param("autoplay", autoplay)
    |> append_controls_param(embed.controls)
    |> append_int_param("end", embed.end)
    |> append_loop_params(embed)
    |> append_flag_param("mute", mute)
    |> append_int_param("start", embed.start)

  case params {
    [] -> base
    _ -> base <> "?" <> string.join(params, "&")
  }
}

fn append_flag_param(
  params: List(String),
  name: String,
  enabled: Bool,
) -> List(String) {
  case enabled {
    True -> list.append(params, [name <> "=1"])
    False -> params
  }
}

fn append_controls_param(
  params: List(String),
  controls: Option(Bool),
) -> List(String) {
  case controls {
    Some(False) -> list.append(params, ["controls=0"])
    _ -> params
  }
}

fn append_int_param(
  params: List(String),
  name: String,
  value: Option(Int),
) -> List(String) {
  case value {
    Some(number) -> list.append(params, [name <> "=" <> int.to_string(number)])
    None -> params
  }
}

fn append_loop_params(
  params: List(String),
  embed: YoutubeEmbed,
) -> List(String) {
  case embed.loop == Some(True) {
    True -> list.append(params, ["loop=1", "playlist=" <> embed.id])
    False -> params
  }
}

const known_params = [
  "id",
  "title",
  "caption",
  "loading",
  "start",
  "end",
  "autoplay",
  "mute",
  "loop",
  "controls",
  "allow_fullscreen",
]

const bool_params = ["autoplay", "mute", "loop", "controls", "allow_fullscreen"]

fn parse_params(
  arg_string: String,
) -> Result(Dict(String, String), YoutubeError) {
  case split_params(arg_string) {
    Ok(chunks) -> collect_fields(chunks, dict.new())
    Error(error) -> Error(error)
  }
}

fn collect_fields(
  chunks: List(String),
  acc: Dict(String, String),
) -> Result(Dict(String, String), YoutubeError) {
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

fn parse_chunk(chunk: String) -> Result(#(String, String), YoutubeError) {
  let chunk = string.trim(chunk)
  case chunk {
    "" -> Error(MissingValue(""))
    _ -> parse_nonempty_chunk(chunk)
  }
}

fn parse_nonempty_chunk(
  chunk: String,
) -> Result(#(String, String), YoutubeError) {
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

fn split_params(arg_string: String) -> Result(List(String), YoutubeError) {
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
) -> Result(YoutubeEmbed, YoutubeError) {
  case resolve_id(fields) {
    Error(error) -> Error(error)
    Ok(id) -> build_embed_rest(fields, id)
  }
}

fn build_embed_rest(
  fields: Dict(String, String),
  id: String,
) -> Result(YoutubeEmbed, YoutubeError) {
  case resolve_loading(fields) {
    Error(error) -> Error(error)
    Ok(loading) ->
      case resolve_int(fields, "start") {
        Error(error) -> Error(error)
        Ok(start) ->
          case resolve_int(fields, "end") {
            Error(error) -> Error(error)
            Ok(end) ->
              case resolve_time_range(start, end) {
                Error(error) -> Error(error)
                Ok(_) ->
                  case resolve_bools(fields) {
                    Error(error) -> Error(error)
                    Ok(#(autoplay, mute, loop, controls, allow_fullscreen)) ->
                      Ok(YoutubeEmbed(
                        id: id,
                        title: optional_trimmed(fields, "title"),
                        caption: optional_trimmed(fields, "caption"),
                        loading: loading,
                        start: start,
                        end: end,
                        autoplay: autoplay,
                        mute: mute,
                        loop: loop,
                        controls: controls,
                        allow_fullscreen: allow_fullscreen,
                      ))
                  }
              }
          }
      }
  }
}

fn resolve_id(fields: Dict(String, String)) -> Result(String, YoutubeError) {
  case dict.get(fields, "id") {
    Error(_) -> Error(MissingId)
    Ok(raw) -> {
      let id = string.trim(raw)
      case id {
        "" -> Error(MissingId)
        _ ->
          case is_valid_video_id(id) {
            True -> Ok(id)
            False -> Error(InvalidValue("id", id))
          }
      }
    }
  }
}

/// Whether `value` is a YouTube video ID: exactly 11 characters from
/// the ID alphabet (`A-Z`, `a-z`, `0-9`, `-`, `_`).
pub fn is_valid_video_id(value: String) -> Bool {
  case string.length(value) == 11 {
    False -> False
    True -> list.all(string.to_graphemes(value), is_video_id_char)
  }
}

fn is_video_id_char(char: String) -> Bool {
  case char {
    "A"
    | "B"
    | "C"
    | "D"
    | "E"
    | "F"
    | "G"
    | "H"
    | "I"
    | "J"
    | "K"
    | "L"
    | "M"
    | "N"
    | "O"
    | "P"
    | "Q"
    | "R"
    | "S"
    | "T"
    | "U"
    | "V"
    | "W"
    | "X"
    | "Y"
    | "Z"
    | "a"
    | "b"
    | "c"
    | "d"
    | "e"
    | "f"
    | "g"
    | "h"
    | "i"
    | "j"
    | "k"
    | "l"
    | "m"
    | "n"
    | "o"
    | "p"
    | "q"
    | "r"
    | "s"
    | "t"
    | "u"
    | "v"
    | "w"
    | "x"
    | "y"
    | "z"
    | "0"
    | "1"
    | "2"
    | "3"
    | "4"
    | "5"
    | "6"
    | "7"
    | "8"
    | "9"
    | "-"
    | "_" -> True
    _ -> False
  }
}

fn resolve_loading(
  fields: Dict(String, String),
) -> Result(Option(String), YoutubeError) {
  case dict.get(fields, "loading") {
    Error(_) -> Ok(None)
    Ok(raw) -> {
      let value = string.lowercase(string.trim(raw))
      case value {
        "" -> Ok(None)
        "lazy" -> Ok(Some("lazy"))
        "eager" -> Ok(Some("eager"))
        _ -> Error(InvalidValue("loading", string.trim(raw)))
      }
    }
  }
}

fn resolve_int(
  fields: Dict(String, String),
  key: String,
) -> Result(Option(Int), YoutubeError) {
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

/// `end` must be after `start` when both are set; an empty or reversed
/// window would make the player stop before it starts.
fn resolve_time_range(
  start: Option(Int),
  end: Option(Int),
) -> Result(Nil, YoutubeError) {
  case start, end {
    Some(start_seconds), Some(end_seconds) if end_seconds <= start_seconds ->
      Error(InvalidValue("end", int.to_string(end_seconds)))
    _, _ -> Ok(Nil)
  }
}

fn resolve_bools(
  fields: Dict(String, String),
) -> Result(
  #(Option(Bool), Option(Bool), Option(Bool), Option(Bool), Option(Bool)),
  YoutubeError,
) {
  case resolve_bool(fields, "autoplay") {
    Error(error) -> Error(error)
    Ok(autoplay) ->
      case resolve_bool(fields, "mute") {
        Error(error) -> Error(error)
        Ok(mute) ->
          case resolve_bool(fields, "loop") {
            Error(error) -> Error(error)
            Ok(loop) ->
              case resolve_bool(fields, "controls") {
                Error(error) -> Error(error)
                Ok(controls) ->
                  case resolve_bool(fields, "allow_fullscreen") {
                    Error(error) -> Error(error)
                    Ok(allow_fullscreen) ->
                      Ok(#(autoplay, mute, loop, controls, allow_fullscreen))
                  }
              }
          }
      }
  }
}

fn resolve_bool(
  fields: Dict(String, String),
  key: String,
) -> Result(Option(Bool), YoutubeError) {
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
