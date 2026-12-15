//// Tests for raw HTML page discovery pure core: route derivation,
//// title extraction, and route conflict detection.
////
//// Filesystem walking itself is exercised by the build-pipeline smoke
//// checks, mirroring how the other loaders are covered.

import content/raw_pages
import gleeunit
import gleeunit/should

pub fn main() -> Nil {
  gleeunit.main()
}

fn page(route: String, source_path: String) -> raw_pages.RawPage {
  raw_pages.RawPage(route: route, source_path: source_path, title: "T")
}

// ROUTE DERIVATION ------------------------------------------------------------

pub fn route_of_flat_file_test() {
  raw_pages.route_of("about.html") |> should.equal("about")
}

pub fn route_of_branch_index_test() {
  raw_pages.route_of("demo/index.html") |> should.equal("demo")
}

pub fn route_of_nested_file_test() {
  raw_pages.route_of("demo/landing.html") |> should.equal("demo/landing")
  raw_pages.route_of("a/b/c.html") |> should.equal("a/b/c")
}

pub fn route_of_root_index_test() {
  raw_pages.route_of("index.html") |> should.equal("")
}

// TITLE EXTRACTION --------------------------------------------------------------

pub fn extract_title_reads_first_title_test() {
  raw_pages.extract_title("<title>Hello</title><title>Later</title>", "fb")
  |> should.equal("Hello")
}

pub fn extract_title_is_case_insensitive_test() {
  raw_pages.extract_title("<TITLE>Shout</TITLE>", "fb") |> should.equal("Shout")
  raw_pages.extract_title("<Title>Mixed</Title>", "fb") |> should.equal("Mixed")
}

pub fn extract_title_allows_attributes_and_trims_test() {
  raw_pages.extract_title("<title lang=\"en\">  Spaced  </title>", "fb")
  |> should.equal("Spaced")
}

pub fn extract_title_falls_back_test() {
  raw_pages.extract_title("<p>No title here</p>", "fb") |> should.equal("fb")
  raw_pages.extract_title("<title></title>", "fb") |> should.equal("fb")
  raw_pages.extract_title("<title>Unclosed", "fb") |> should.equal("fb")
}

// CONFLICT DETECTION --------------------------------------------------------------

pub fn conflict_free_pages_pass_test() {
  let pages = [
    page("about-demo", "content/pages/about-demo.html"),
    page("demo", "content/pages/demo/index.html"),
    page("demo/landing", "content/pages/demo/landing.html"),
  ]
  raw_pages.check_conflicts(pages, ["about", "home"]) |> should.be_ok()
}

pub fn empty_route_conflicts_with_homepage_test() {
  let pages = [page("", "content/pages/index.html")]
  raw_pages.check_conflicts(pages, ["home"]) |> should.be_error()
}

pub fn duplicate_routes_conflict_test() {
  let pages = [
    page("demo", "content/pages/demo.html"),
    page("demo", "content/pages/demo/index.html"),
  ]
  raw_pages.check_conflicts(pages, []) |> should.be_error()
}

pub fn markdown_slug_collision_conflicts_test() {
  let pages = [page("about", "content/pages/about/index.html")]
  raw_pages.check_conflicts(pages, ["about", "home"]) |> should.be_error()
}

pub fn reserved_prefix_conflicts_test() {
  raw_pages.check_conflicts([page("posts", "content/pages/posts.html")], [])
  |> should.be_error()
  raw_pages.check_conflicts(
    [page("posts/archive", "content/pages/posts/archive.html")],
    [],
  )
  |> should.be_error()
  raw_pages.check_conflicts(
    [page("projects/x", "content/pages/projects/x.html")],
    [],
  )
  |> should.be_error()
  raw_pages.check_conflicts([page("links", "content/pages/links.html")], [])
  |> should.be_error()
  raw_pages.check_conflicts([page("tags", "content/pages/tags.html")], [])
  |> should.be_error()
}
