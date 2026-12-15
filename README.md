<div align="center">
<br />

# Arata

**A faithful reimplementation of the [apollo](https://github.com/not-matthias/apollo) blog theme, built with [Gleam](https://gleam.run) and the [Lustre](https://hexdocs.pm/lustre) framework.**

[![License](https://img.shields.io/badge/LICENSE-MIT-blue.svg)](LICENSE)
[![Status](https://img.shields.io/badge/Status-Stable-green.svg)](https://github.com/yonzilch/arata/deployments)
[![Lastest Tag](https://img.shields.io/github/v/tag/yonzilch/arata)](https://github.com/yonzilch/arata/tags)
[![Gleam](https://img.shields.io/badge/Gleam-ffaff3?logo=gleam&labelColor=292d3e&color=ffaff3)](https://gleam.run)

</div>

Arata reproduces apollo's minimal, typography-driven aesthetic as a client-side single-page application.

Content is authored in Markdown, parsed at build time by [MÖRK](https://hex.pm/packages/mork) (a pure-Gleam CommonMark + GFM parser)

And served as a [Lustre](https://github.com/lustre-labs/lustre) SPA that fetches a single `content_index.json` at runtime.

> Load once, then everything done in client-side browser.
>
> The tech structure bring a remarkable performance experience.

![Arata Lighthouse Score](static/images/perfect-lighthouse-score.svg)

```mermaid
flowchart TD
    subgraph Build["Build Time (once)"]
        M["Markdown Content"] --> P["MÖRK Parser"]
        P --> J["content_index.json"]
    end

    U["User visits site<br/>in browser"] --> S["Load Lustre SPA"]
    S --> F["Fetch content_index.json<br/>(once)"]
    J -.deploy.-> F
    F --> R["Client-side rendering<br/>(zero further requests)"]
```

## Stack

- **Language:** Gleam (compiles to JavaScript)
- **Framework:** Lustre (The Elm Architecture, client-side SPA)
- **Routing:** modem (History API)
- **Markdown:** mork with opt-in extensions enabled for GFM tables, task lists, emoji shortcodes, autolinks, and footnotes
- **HTTP:** rsvp (browser `fetch` for `content_index.json`)
- **Frontmatter / files:** tom (TOML parser), simplifile (build-time file I/O)
- **JSON:** gleam_json
- **Build/dev:** `bun run build` (no Erlang/OTP required); `bun run dev` (dev)
- **FFI type checking:** TypeScript in `checkJs` mode over the JSDoc-typed `.mjs` FFI in `src/ffi/` (run `bun run typecheck`; FFI files stay plain `.mjs` — no TS compile step)

## Features

- **File-based content model** — posts, pages, links, and projects are `.md` files under `content/` with TOML frontmatter
- **Markdown rendering** — Markdown bodies are parsed at build time and stored as pre-rendered HTML in `content_index.json`
- **GFM Markdown extensions** — tables, task lists, emoji shortcodes, autolinks, and footnotes are enabled through mork options
- **9 routes**: `/`, `/posts`, `/posts/{slug}`, `/projects`, `/links`, `/tags`, `/tags/{name}`, `/{slug}` (standalone pages), and a 404 page
- **Theme toggle** (Light / Dark) with `localStorage` persistence; the system `prefers-color-scheme` choice is resolved once at first load, then clicks flip between light and dark
- **Cmd/Ctrl+K search** modal with keyboard navigation (toggle with `search`)
- **Table of contents** with scroll-driven `IntersectionObserver` highlighting
- **Floating ToC + Tags button** visible on **all screen sizes** — opens an overlay with the ToC tree and a Tags list for quick navigation
- **Fancy code blocks** with copy button + language label
- **Video shortcode** — `{{ video(...) }}` is expanded at build time; `note`, `character`, and `image` are Gleam view helpers in `src/shortcodes/` (not Markdown-expanded)
- **Asciinema shortcode** — `{{ asciinema(src="/casts/demo.cast", ...) }}` embeds terminal recordings with the asciinema player, expanded at build time and enhanced lazily at runtime (player JS/CSS load only on pages with embeds; URLs configurable via `[assets]`)
- **ECharts shortcode** — `{{ echarts(src="/charts/line-chart.json", height="420px", theme="dark") }}` embeds ECharts charts from a JSON option document, expanded at build time and enhanced lazily at runtime (ECharts loads only on pages with embeds, charts resize with their container and follow the site theme by default; URL configurable via `[assets]`)
- **Typed shortcode** — `{{ typed(strings="First sentence.|Second sentence.", type_speed=50, loop=true) }}` embeds Typed.js typing animations from pipe-separated plain-text strings, expanded at build time and enhanced lazily at runtime (Typed.js loads only on pages with embeds; the first string is the fallback when enhancement fails or reduced motion is preferred; URL configurable via `[assets]`)
- **YouTube shortcode** — `{{ youtube(id="FtutLA63Cp8", loading="lazy", start=30) }}` embeds YouTube videos in a responsive 16/9 iframe, expanded at build time (privacy-enhanced `youtube-nocookie.com` host, no runtime assets or JavaScript needed; playback parameters such as `autoplay`, `loop`, and `start`/`end` are validated at build time)
- **Raw HTML pages** — `.html` files anywhere under `content/pages/` (e.g. `demo/index.html`) publish standalone pages at file-system routes (`/demo`), emitted verbatim to `dist/`; add a `data-arata-site-chrome` mount point and arata mounts the site navigation there at runtime, so special pages stay connected to the site without giving up page-level control
- **MathJax Rendering** toggle with `mathjax`
- **Mermaid diagrams** — use native Markdown fenced code blocks with `mermaid` language for client-side rendering
- **Post cards** — each post on `/posts` is wrapped in a bordered card with a hover effect, with clickable tag pills between the title and content
- **Page-jump input** — type a page number in the pagination bar and press Enter to jump straight to that page
- **CJK-aware** slugify (punctuation-denylist, sequential fallback IDs) and word count (multi-byte characters counted as individual words)
- **Weighted friend links** — `/links` supports Zola-style `weight`; lower values appear earlier, with deterministic lowercase-title fallback ordering
- **Zola-compatible friend link fields** — links can use `[extra].link_to` and `[extra].remote_image`
- **Multi-platform Git hosting** — the `Project` type has `github`, `gitlab`, `codeberg`, and `forgejo` fields so projects hosted on any of those platforms link correctly from the card footer
- **SEO** meta, OpenGraph, Atom/RSS feeds, sitemap, `robots.txt`, and `llms.txt`
- **Analytics**: GoatCounter, Umami, Liwan (Google Analytics intentionally not supported)
- **Comments**: Giscus, Utterances
- **Inline CSS shell** — CSS modules are bundled by Bun into a single minified `dist/css/arata.css`, then inlined into `index.html` and `404.html` to remove render-blocking stylesheet requests
- **Config toggles** — features like `sidebar`, `floating_buttons`, `search`, `rss`, `mathjax`, and `aratafetch` can be toggled on or off in `content/arata.toml` without touching view code
- **Configurable logo and favicon** — both are configured from `content/arata.toml`
- **Build pipeline**: `gleam run -m build/pipeline` → complete static site in `dist/` (no Erlang/OTP required)

- **aratafetch** — optional neofetch-style ASCII site summary showing site title, published post count, total word count, unique tag count, friend link count, project count, and optional maintenance string

- **Theme-Aware Accent Color** — switch by one botton between light <img src="https://placehold.co/15x15/2f4fa3/2f4fa3.png" width="15" height="15" alt="#2f4fa3"> `#2f4fa3` (Royal Azure) and dark <img src="https://placehold.co/15x15/5f7eea/5f7eea.png" width="15" height="15" alt="#5f7eea"> `#5f7eea` (Cornflower Blue).

### Dependencies

- [Bun](https://bun.com/)
- [Gleam](https://gleam.run/)

| Package            | Version constraint      | Purpose                          |
| ------------------ | ----------------------- | -------------------------------- |
| `gleam_stdlib`     | `>= 1.0.0 and < 2.0.0`  | stdlib                           |
| `lustre`           | `>= 5.7.0 and < 6.0.0`  | UI framework (Elm Architecture)  |
| `modem`            | `>= 2.1.3 and < 3.0.0`  | client-side routing              |
| `gleam_json`       | `>= 3.1.0 and < 4.0.0`  | JSON encode/decode               |
| `simplifile`       | `>= 2.5.0 and < 3.0.0`  | build-time file I/O              |
| `mork`             | `>= 1.12.1 and < 2.0.0` | CommonMark + GFM markdown parser |
| `mork_to_lustre`   | `>= 1.0.0 and < 2.0.0`  | mork → Lustre element bridge     |
| `tom`              | `>= 2.1.0 and < 3.0.0`  | TOML frontmatter parser          |
| `rsvp`             | `>= 2.0.0 and < 3.0.0`  | HTTP (content index fetch)       |
| `gleeunit` _(dev)_ | `>= 1.11.0 and < 2.0.0` | unit tests                       |

## Quick start

```sh
# Install JS dev dependencies (TypeScript checker for the FFI layer)
bun install

# Type-check and compile the project
gleam build

# Run the test suite
gleam test

# Type-check the JavaScript FFI (strict tsc over JSDoc types)
bun run typecheck

# Build a complete static site into dist/
gleam run -m build/pipeline

# Serve dist/ directory locally
bun run dev

# open in browser

http://localhost:3333/

```

The build pipeline is self-contained: it reads the `.md` files under `content/`, parses the TOML frontmatter with `tom`, renders the Markdown bodies with `mork`, serializes everything to `dist/content_index.json`, emits feeds, sitemap, `robots.txt`, and `llms.txt`, writes `index.html` and `404.html` with inline CSS, copies `static/` to `dist/`, and bundles the SPA into `dist/app.mjs` via `bun run build`.

At runtime, the SPA fetches `/content_index.json` once on boot (`rsvp`), decodes it with `gleam/dynamic/decode`, and hands the typed content tree to the Lustre view layer. The browser never touches the file system.

## Project layout

```txt
arata/
├── content/                   # file-based content (authored Markdown)
│   ├── posts/*.md             # blog posts
│   │   ├── CHANGELOG.md       # CHANGELOG of Arata project (Only in demo site)
│   │   ├── ROADMAP.md         # v1.0.0 ROADMAP of Arata project (Future plans not included)
│   │   └── ...                # Other demo site content (markdown-test.md, deployment.md etc.)
│   ├── pages/*.md             # standalone pages (incl. home.md, about.md)
│   ├── links/*.md             # friend-link cards
│   ├── projects/*.md          # project showcase cards
│   └── arata.toml             # user-owned site configuration
├── src/
│   ├── arata.gleam            # entry point (boots Lustre)
│   ├── config.gleam           # top-level stable config API and backward-compatible default accessors
│   ├── route.gleam            # URL <-> Route mapping (modem)
│   ├── config/                # configuration module
│   │   ├── defaults.gleam     # default configuration values
│   │   ├── decoder.gleam      # configuration decoder
│   │   ├── encoder.gleam      # configuration encoder
│   │   ├── error.gleam        # configuration error types
│   │   ├── loader.gleam       # configuration loader
│   │   ├── raw.gleam          # raw configuration types
│   │   ├── resolve.gleam      # configuration resolver
│   │   ├── runtime.gleam      # runtime configuration types
│   │   ├── url.gleam          # URL canonicalization helpers
│   │   └── validate.gleam     # configuration validator
│   ├── build/                 # content -> dist/ pipeline + feeds + crawler files
│   │   ├── pipeline.gleam     # orchestrator
│   │   ├── feeds.gleam        # atom.xml, rss.xml, sitemap.xml
│   │   ├── robots.gleam       # robots.txt
│   │   └── llms.gleam         # llms.txt
│   ├── content/
│   │   ├── loader.gleam       # build-time .md reader (simplifile + tom + mork)
│   │   └── runtime.gleam      # browser-side content_index.json fetch (rsvp)
│   │── css/                   # CSS modules (bundled by Bun, inlined into the HTML shell)
│   │   ├── fonts.css          # bundled font faces
│   │   ├── theme.css          # theme vars, html/body, headings, links
│   │   ├── globals.css        # document defaults, responsive root scaling
│   │   ├── typography.css     # headings, links, selection, MathJax overflow
│   │   ├── home.css           # homepage latest-post styles
│   │   ├── aratafetch.css     # homepage neofetch-style summary
│   │   ├── layout.css         # .arata-shell, .content, nav, .logo
│   │   ├── components.css     # .page-header, .post-list, tags, icon buttons, sidebar post tags
│   │   ├── pagination.css     # pagination links and page-jump input
│   │   ├── post.css           # blockquote, .tldr, img/figure, table, code, labels
│   │   ├── cards.css          # .cards, .card-*, project cards
│   │   ├── links.css          # friend-link avatars
│   │   ├── search.css         # search button/modal/results
│   │   ├── toc.css            # table of contents
│   │   ├── syntax.css         # giallo light/dark syntax highlighting
│   │   ├── lightbox.css       # Markdown image lightbox overlay
│   │   ├── video.css          # video shortcode / player
│   │   ├── asciinema.css      # asciinema shortcode embed
│   │   ├── echarts.css        # echarts shortcode embed
│   │   ├── typed.css          # typed shortcode cursor/fade animations
│   │   ├── youtube.css        # youtube shortcode embed
│   │   └── accessibility.css  # :focus-visible outlines + .skip-link
│   ├── data/                  # content models + shared metadata types
│   │   ├── site.gleam         # SiteMeta, Analytics, CommentsConfig types
│   │   ├── post.gleam         # Post type
│   │   ├── project.gleam      # Project type
│   │   ├── link.gleam         # Link type
│   │   ├── page.gleam         # Page type
│   │   └── markdown.gleam     # mork -> HTML wrapper with extension options
│   ├── effect/                # managed side effects (FFI)
│   ├── ffi/                   # JavaScript FFI
│   │── shortcodes/            # video, asciinema, echarts, typed (Markdown-expanded); note, character, image view helpers
│   ├── view/                  # page + component views
│   │   ├── aratafetch.gleam   # homepage ASCII summary component
│   └── └── ...                # remaining view components
├── static/                    # fonts, icons, images, vendored CSS
├── test/                      # unit tests
├── flake.nix                  # provide reproduceable development environment
├── gleam.toml                 # declare dependencies and metadata of project
└── package.json               # declare commands using in development
```

## Content authoring

All content lives under `content/` in four subdirectories. Each Markdown file uses **TOML frontmatter** delimited by `+++ ... +++`.

Only the required fields need to be present. Fields such as `description`, `tags`, `draft`, `pinned` and `tldr` are optional and may be omitted when they are not needed.

```toml
+++
title = "Hello, Arata"
date = "2026-06-21"
description = "Introducing Arata"
tags = ["gleam", "lustre"]
draft = false
pinned = false
tldr = "Arata rebuilds the apollo blog theme as a Gleam/Lustre single-page app with client-side routing and a hand-ported CSS design system."
+++

Body in Markdown — parsed by mork at build time.
```

| Directory               | Type    | Frontmatter                                                                                           |
| ----------------------- | ------- | ----------------------------------------------------------------------------------------------------- |
| `content/posts/*.md`    | Post    | `title`, `date`, `updated`, `description`, `tags`, `draft`, `pinned`, `tldr`                          |
| `content/pages/*.md`    | Page    | `title`, `subtitle`                                                                                   |
| `content/pages/**/*.html` | Raw HTML page | — (no frontmatter; route from path, title from `<title>`)                                       |
| `content/links/*.md`    | Link    | `title`, `url` or `[extra].link_to`, `description`, `image` or `[extra].remote_image`, `weight`       |
| `content/projects/*.md` | Project | `title`, `description`, `link_to`, `image`, `github`, `gitlab`, `codeberg`, `forgejo`, `demo`, `tags` |

The Markdown body is rendered to HTML by mork at build time and stored in `content_index.json`. The SPA fetches this JSON once at boot — there is no Markdown parsing in the browser.

Raw HTML pages live in the same `content/pages/` tree: `demo/index.html` owns `/demo`, `about.html` owns `/about`, nested files map to nested routes, and pages are emitted verbatim to `dist/<route>/index.html`. Route conflicts with Markdown pages or built-in SPA routes fail the build before any output is written. A page that includes a `<div data-arata-site-chrome></div>` mount point gets the site navigation (brand, menu, theme toggle) mounted there at runtime via a build-injected boot script; without the mount point the page is published exactly as written. See the Raw HTML pages section of the configuration guide.

See [content-authoring.md](content/posts/content-authoring.md) for the full content authoring guide.

### Markdown support

Arata enables mork's extended options for:

- GFM tables
- task list items
- emoji shortcodes
- autolinks
- footnotes

Heading IDs are handled by arata's own content loader instead of mork's built-in heading ID option. IDs are readable Unicode-aware slugs: whitespace becomes `-`, punctuation and symbols are removed, and letters and ideographs of any script (including CJK) are preserved. Duplicate or normalized-colliding headings receive numeric suffixes (`foo`, `foo-2`, ...) in document order, and headings with no usable slug (for example punctuation- or emoji-only titles) receive sequential `heading-N` fallbacks.

### Friend link ordering

Friend links support Zola-style `weight`:

```toml
+++
title = "Friend Blog"
url = "https://friend.example.com"
description = "A short description."
image = "https://friend.example.com/avatar.png"
weight = 10
+++
```

Lower weights appear earlier on `/links`. When two links have the same weight, arata falls back to lowercase title ordering for deterministic output. Links without `weight` default to `999`.

Arata also supports Zola-style fields:

```toml
+++
title = "A Friend's Blog"
description = "A short description."
weight = 6

[extra]
link_to = "https://friend.example.com"
remote_image = "https://friend.example.com/avatar.avif"
+++
```

### Homepage and aratafetch

The homepage is the special page at:

```txt
content/pages/home.md
```

It renders at `/`.

When `aratafetch` is enabled in `content/arata.toml`, arata renders a neofetch-style ASCII summary block below the homepage Markdown body.
The summary is computed from the loaded runtime content model and includes published post count, total word count, unique tag count, friend link count, project count, and an optional maintenance string.

## Configuration

Arata is configured through a single `arata.toml` file located in the `content/` directory. This file is the user-owned configuration entry point, read at build time to generate site metadata and runtime settings.

Both the SPA runtime and build pipeline read from this configuration so title, description, RSS settings, analytics, comments, and favicon configuration do not drift.

Here is a brief overview of the configuration sections in `content/arata.toml`:

- **`[site]`** — Basic site metadata:
  - `base_url`: Public canonical URL of the deployed site (supports root or subdirectory deployments).
  - `title` & `description`: Site title and description used for SEO and meta tags.
  - `logo`: Optional navigation logo path (use an empty string to render the site title as a text link).
  - `favicon`: Optional favicon path (falls back to Arata's default if empty).
  - `fediverse_creator`: Optional Fediverse creator attribution (e.g., `@user@example.social`).
- **`[[menu]]`** — Navigation items rendered in the declared order. Internal URLs must be root-relative.
- **`[[socials]]`** — Social links rendered in the header. `icon` maps to an SVG filename under `static/icons/social/`.
- **`[features]`** — Toggles for various runtime and build features:
  - `rss`: Generate `atom.xml`/`rss.xml` (plus `atom.xsl`/`rss.xsl`) in `full`/`summary` mode and add the managed RSS social link; `disabled` emits no feed files.
  - `search` (bool): Enable the in-page search modal and `Cmd/Ctrl+K` shortcut.
  - `navbar_fixed` (bool): Keep the navigation bar pinned while scrolling.
  - `mathjax` (bool): Enable MathJax rendering on post pages containing likely TeX delimiters.
  - `mermaid` (bool): Enable Mermaid rendering for native fenced Mermaid code blocks.
  - `syntax_highlight` (bool): Enable runtime syntax highlighting for fenced code blocks.
  - `sidebar` (bool): Render the right-hand Tags and table-of-contents sidebar on post pages.
  - `floating_buttons` (bool): Render the floating ToC/tags button and scroll-to-top control.
  - `aratafetch` (bool): Render the aratafetch site summary on the homepage.
  - `lightbox` (bool): Open Markdown body images in the built-in lightbox.
  - `latest_posts` (bool): Render the latest published posts section on the homepage.
- **`[latest_posts]`** — `count` (int): Maximum number of published posts shown in the homepage latest-posts section.
- **`[posts]`** — `per_page` (int): Number of posts rendered per page on the paginated posts index (1–1000, default 10).
- **`[aratafetch]`** — `maintained_for` (string): Optional display value for the `maintained` row.
- **`[fonts]`** — CSS `font-family` declarations for `text`, `header`, and `code`.
- **`[assets]`** — Runtime asset URLs for `mathjax_url`, `mermaid_url`, `syntax_highlight_url`, `artplayer_url`, `hls_url`, `asciinema_player_url`, `asciinema_player_css_url`, `echarts_url`, and `typed_url`. A URL is required when its corresponding feature is enabled.
- **`[syntax_highlight_grammars]`**: Optional language-to-URL mapping for Highlight.js grammars not included in the runtime bundle. Keys are language names; values are URLs or site-relative paths. `Gleam` is pre-configured and loaded on demand.
- **`[analytics]`** — Analytics provider configuration. Supported providers: `disabled`, `goatcounter`, `umami`, `liwan`. Provider-specific values belong in this table. (Google Analytics is intentionally not supported).
- **`[comments]`** — Comments provider configuration. Supported providers: `disabled`, `giscus`, `utterances`. Provider-specific values belong in this table.
- **Accent/Primary color** — edit `--primary-color` in `src/css/theme.css` to recolor accent surfaces. Arata defines separate light and dark accent values in `:root` and `:root.dark` for better contrast across themes.

See [configuration.md](content/posts/configuration.md) for the full configuration guide.

## CSS

Arata keeps its source CSS split into 22 modules under `src/css/`:

```txt
fonts.css
theme.css
globals.css
typography.css
home.css
aratafetch.css
layout.css
components.css
pagination.css
post.css
cards.css
links.css
search.css
toc.css
syntax.css
lightbox.css
video.css
asciinema.css
echarts.css
typed.css
youtube.css
accessibility.css
```

During the build, these modules are bundled into a single `dist/css/arata.css` by Bun's CSS bundler (Lightning CSS), which strips comments, normalises values, and merges redundant declarations. The `@import` entry file Bun consumes is generated from the same `css_modules` list, so the order below stays the only place cascade precedence is declared.

For runtime performance, the SPA shell does not reference the stylesheet through a render-blocking `<link rel="stylesheet">` tag. Instead, the build pipeline inlines the bundle into `index.html` and `404.html` inside a `<style>` block.

A CSS bundle failure aborts the build rather than warning, because a missing stylesheet would otherwise ship an unstyled site.

The CSS order is fixed and important:

```txt
fonts
theme
globals
typography
home
aratafetch
layout
components
pagination
post
cards
links
search
toc
syntax
lightbox
video
asciinema
echarts
typed
youtube
accessibility
```

`fonts.css` must come first because it declares bundled font faces.

`theme.css` must come before all other modules that use CSS variables.

`globals.css` sets document-level defaults and responsive root scaling.

`typography.css` defines global heading, link, selection, separator, time, deletion, and MathJax overflow behavior.

`home.css` comes after typography so homepage latest-post styles can override global link hover behavior.

`accessibility.css` should remain last because it contains focus-visible and accessibility overrides.

## Build output

`gleam run -m build/pipeline` produces a complete static site in `dist/`:

```txt
dist/
├── index.html              # SPA shell with inline CSS and feed <link> tags
├── 404.html                # identical SPA shell — served on deep links
├── app.mjs                 # bundled Lustre SPA
├── content_index.json      # content manifest fetched by the SPA
├── atom.xml                # Atom feed (when rss is enabled)
├── rss.xml                 # RSS 2.0 feed (when rss is enabled)
├── atom.xsl                # Atom feed stylesheet (when rss is enabled)
├── rss.xsl                 # RSS feed stylesheet (when rss is enabled)
├── sitemap.xml             # sitemap
├── robots.txt              # crawler policy with Sitemap directive
├── llms.txt                # Markdown site map for LLM/agent consumers
├── css/arata.css           # Bun-bundled, minified stylesheet (also inlined into the HTML shells)
├── fonts/
├── icons/
└── images/
```

`atom.xml`, `rss.xml`, and their `.xsl` stylesheets are only emitted when RSS is enabled.

`sitemap.xml`, `robots.txt`, and `llms.txt` are emitted independently of RSS.

## Local development

Hot reload is supported:

```sh
bun run dev
```

Then open:

```txt
http://localhost:3333/
```

Write or update some content, the dev site of arata would automatically send refresh signal to browser.

## Deployment

Serve `dist/` with any static file host (Cloudflare Pages, Deno Deploy, Netlify, Vercel etc.)

See [deployment.md](content/posts/deployment.md) for the full deployment guide.

## Testing

Run:

```sh
gleam test
```

The test suite covers routing, card behavior, feeds, data helpers, link weight ordering, aratafetch statistics, and other build/runtime invariants.

## Origin

Arata reproduces the design and feature set of the [apollo](https://github.com/not-matthias/apollo) Zola theme as a Gleam/Lustre SPA.

See [ROADMAP.md](content/posts/ROADMAP.md) for the full mapping from apollo's templates and SCSS to Lustre views and plain CSS.

BTW, you could trace latest version changes from [CHANGELOG.md](content/posts/CHANGELOG.md)

## License

This project is licensed under the **MIT license**. See [LICENSE](LICENSE) for more information.

## Acknowledgments

Thanks to original upstream [apollo](https://github.com/not-matthias/apollo) and its initial fork [archie-zola](https://github.com/XXXMrG/archie-zola/)

Thanks to [archie-zola](https://github.com/XXXMrG/archie-zola/) and its initial fork [archie](https://github.com/athul/archie)

Thanks to [archie](https://github.com/athul/archie) and its initial fork [ezhil](https://github.com/vividvilla/ezhil)

Thanks to [Gleam Lang](https://github.com/gleam-lang/) and shine ✨ community!

Arata can not born without these fantastic repositories and projects!

---

<div align="center">
  Developing with ♥️ and your support 🌟
</div>
