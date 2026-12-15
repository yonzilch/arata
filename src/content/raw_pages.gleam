//// Raw HTML page discovery: recursively finds `.html` files under
//// `content/pages/` and derives their routes.
////
//// Raw HTML pages are a first-class page source alongside Markdown
//// pages: a file like `content/pages/demo/index.html` owns the
//// `/demo` route and is emitted verbatim to
//// `dist/demo/index.html` by the build pipeline. Routing ownership is
//// decided here, before any rendering or output: a raw route that
//// collides with a Markdown page slug, another raw page, a built-in
//// SPA route prefix, or the homepage is a build error naming the
//// source files.
////
//// This module is **build-time only**. It must NOT be imported by the
//// SPA entry chain (`arata.gleam`); the SPA receives only the derived
//// route strings through `content_index.json` (see
//// `content/runtime.gleam`).
////
//// Important invariants:
//// - discovery is recursive and deterministic (entries are sorted);
//// - the derived route never escapes `content/pages/`: it is built
////   from relative path segments only;
//// - the empty route (`content/pages/index.html`) is always a
////   conflict: `/` belongs to the homepage;
//// - first segments `posts`, `projects`, `links`, and `tags` are
////   reserved for the SPA's built-in routes.

import gleam/dict.{type Dict}
import gleam/list
import gleam/string
import simplifile

/// A raw HTML page discovered under `content/pages/`.
///
/// `route` is the site-relative route without a leading slash (for
/// example `"demo"` or `"demo/landing"`). `title` is extracted from
/// the first `<title>` element for sitemap/llms listings; it falls
/// back to the last route segment.
pub type RawPage {
  RawPage(route: String, source_path: String, title: String)
}

const pages_dir = "content/pages"

const reserved_first_segments = ["posts", "projects", "links", "tags"]

/// Discover all raw HTML pages under `content/pages/` and validate
/// their routes against each other and the given Markdown page slugs.
///
/// Returns `Error` with a diagnostic naming the offending source file
/// on the first conflict or unreadable file.
pub fn load_raw_pages(
  markdown_slugs: List(String),
) -> Result(List(RawPage), String) {
  let relative_files = collect_html_files(pages_dir, "")

  let pages_result =
    list.fold(relative_files, Ok([]), fn(acc, relative) {
      case acc {
        Error(_) -> acc
        Ok(pages) ->
          case load_page(relative) {
            Ok(page) -> Ok(list.append(pages, [page]))
            Error(message) -> Error(message)
          }
      }
    })

  case pages_result {
    Error(message) -> Error(message)
    Ok(pages) ->
      case check_conflicts(pages, markdown_slugs) {
        Error(message) -> Error(message)
        Ok(_) -> Ok(pages)
      }
  }
}

fn load_page(relative_path: String) -> Result(RawPage, String) {
  let source_path = pages_dir <> "/" <> relative_path
  let route = route_of(relative_path)
  case simplifile.read(from: source_path) {
    Error(_) -> Error(source_path <> ": could not read raw HTML page")
    Ok(html) ->
      Ok(RawPage(
        route: route,
        source_path: source_path,
        title: extract_title(html, fallback_title(route)),
      ))
  }
}

fn fallback_title(route: String) -> String {
  case list.last(string.split(route, "/")) {
    Ok(segment) ->
      case segment {
        "" -> "index"
        _ -> segment
      }
    Error(_) -> route
  }
}

/// Derive the route for a raw HTML file from its path relative to
/// `content/pages/`.
///
/// `about.html` -> `about`, `demo/landing.html` -> `demo/landing`,
/// `demo/index.html` -> `demo`, and a root `index.html` -> `""` (the
/// empty route, which `check_conflicts` rejects).
pub fn route_of(relative_path: String) -> String {
  let without_extension = case string.ends_with(relative_path, ".html") {
    True -> {
      let size = string.length(relative_path)
      string.slice(relative_path, 0, size - 5)
    }
    False -> relative_path
  }
  case without_extension {
    "index" -> ""
    _ ->
      case string.ends_with(without_extension, "/index") {
        True -> {
          let size = string.length(without_extension)
          string.slice(without_extension, 0, size - 6)
        }
        False -> without_extension
      }
  }
}

/// Validate raw page routes against each other, the Markdown page
/// slugs, the built-in SPA route prefixes, and the homepage.
///
/// Returns `Error` naming the offending source file(s) on the first
/// conflict found, in page order.
pub fn check_conflicts(
  pages: List(RawPage),
  markdown_slugs: List(String),
) -> Result(Nil, String) {
  let slug_dict =
    dict.from_list(list.map(markdown_slugs, fn(slug) { #(slug, slug) }))

  let checked =
    list.fold(pages, Ok(dict.new()), fn(acc, page) {
      case acc {
        Error(_) -> acc
        Ok(seen) ->
          case check_one(page, seen, slug_dict) {
            Error(message) -> Error(message)
            Ok(_) -> Ok(dict.insert(seen, page.route, page.source_path))
          }
      }
    })

  case checked {
    Error(message) -> Error(message)
    Ok(_) -> Ok(Nil)
  }
}

fn check_one(
  page: RawPage,
  seen: Dict(String, String),
  markdown_slugs: Dict(String, String),
) -> Result(Nil, String) {
  case page.route {
    "" ->
      Error(
        page.source_path
        <> ": root raw HTML page (index.html) conflicts with the homepage"
        <> " (content/pages/home.md); rename or remove it",
      )
    _ ->
      case first_segment(page.route) {
        Ok(first) ->
          case list.contains(reserved_first_segments, first) {
            True ->
              Error(
                page.source_path
                <> ": route /"
                <> page.route
                <> " conflicts with the built-in SPA route prefix /"
                <> first
                <> "; move the file under a different top-level directory",
              )
            False -> check_route_free(page, seen, markdown_slugs)
          }
        Error(_) -> check_route_free(page, seen, markdown_slugs)
      }
  }
}

fn check_route_free(
  page: RawPage,
  seen: Dict(String, String),
  markdown_slugs: Dict(String, String),
) -> Result(Nil, String) {
  case dict.get(seen, page.route) {
    Ok(other_source) ->
      Error(
        other_source
        <> " and "
        <> page.source_path
        <> " both map to route /"
        <> page.route,
      )
    Error(_) ->
      case dict.get(markdown_slugs, page.route) {
        Ok(_) ->
          Error(
            page.source_path
            <> ": route /"
            <> page.route
            <> " conflicts with Markdown page "
            <> pages_dir
            <> "/"
            <> page.route
            <> ".md",
          )
        Error(_) -> Ok(Nil)
      }
  }
}

fn first_segment(route: String) -> Result(String, Nil) {
  list.first(string.split(route, "/"))
}

/// Recursively collect `.html` files under `dir`, as paths relative
/// to the starting directory. Entries are visited in sorted order so
/// discovery (and the first reported conflict) is deterministic.
fn collect_html_files(dir: String, relative_dir: String) -> List(String) {
  case simplifile.read_directory(at: dir) {
    Error(_) -> []
    Ok(entries) -> {
      let sorted = list.sort(entries, string.compare)
      list.fold(sorted, [], fn(acc, entry) {
        let path = dir <> "/" <> entry
        let relative = case relative_dir {
          "" -> entry
          _ -> relative_dir <> "/" <> entry
        }
        case simplifile.is_directory(path) {
          Ok(True) -> list.append(acc, collect_html_files(path, relative))
          _ ->
            case string.ends_with(entry, ".html") {
              True -> list.append(acc, [relative])
              False -> acc
            }
        }
      })
    }
  }
}

/// Extract the text of the first `<title>` element (matched
/// case-insensitively, attributes allowed), trimmed. Returns
/// `fallback` when there is no usable title text.
pub fn extract_title(html: String, fallback: String) -> String {
  let chars = string.to_graphemes(html)
  case find_ci(chars, ["<", "t", "i", "t", "l", "e"]) {
    Error(_) -> fallback
    Ok(#(_, after_open)) ->
      case find_ci(after_open, [">"]) {
        Error(_) -> fallback
        Ok(#(_, after_tag)) ->
          case find_ci(after_tag, ["<", "/", "t", "i", "t", "l", "e"]) {
            Error(_) -> fallback
            Ok(#(text_chars, _)) -> {
              let text = string.trim(string.join(text_chars, ""))
              case text {
                "" -> fallback
                _ -> text
              }
            }
          }
      }
  }
}

/// Find `needle` in `chars` (case-insensitive per grapheme). Returns
/// the graphemes before the match and the graphemes after it.
fn find_ci(
  chars: List(String),
  needle: List(String),
) -> Result(#(List(String), List(String)), Nil) {
  find_ci_go(chars, needle, [])
}

fn find_ci_go(
  chars: List(String),
  needle: List(String),
  before_rev: List(String),
) -> Result(#(List(String), List(String)), Nil) {
  case matches_at(chars, needle) {
    True -> Ok(#(list.reverse(before_rev), drop_n(chars, list.length(needle))))
    False ->
      case chars {
        [char, ..rest] -> find_ci_go(rest, needle, [char, ..before_rev])
        [] -> Error(Nil)
      }
  }
}

fn matches_at(chars: List(String), needle: List(String)) -> Bool {
  case needle {
    [] -> True
    [want, ..rest_want] ->
      case chars {
        [got, ..rest_got] ->
          case string.lowercase(got) == string.lowercase(want) {
            True -> matches_at(rest_got, rest_want)
            False -> False
          }
        [] -> False
      }
  }
}

fn drop_n(chars: List(String), count: Int) -> List(String) {
  case count <= 0 {
    True -> chars
    False ->
      case chars {
        [_, ..rest] -> drop_n(rest, count - 1)
        [] -> []
      }
  }
}
