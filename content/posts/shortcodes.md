+++
title = "Shortcode Reference"
date = "2026-06-22"
description = "Reference for the note, character, image, video, asciinema, echarts, typed, and youtube shortcodes available in arata posts."
tags = ["docs", "shortcodes"]
+++

# Shortcode Reference

Arata supports the `note`, `character`, and `image` shortcodes mirroring selected apollo `templates/shortcodes/` behavior, plus the generic `video`, `asciinema`, `echarts`, `typed`, and `youtube` shortcodes for declarative media embeds. The first three are Gleam functions in `src/shortcodes/` that return HTML strings; `video`, `asciinema`, `echarts`, `typed`, and `youtube` are written directly in Markdown as `{{ video(...) }}` / `{{ asciinema(...) }}` / `{{ echarts(...) }}` / `{{ typed(...) }}` / `{{ youtube(...) }}` and expanded at build time.

Mermaid diagrams are no longer implemented as a shortcode. Use native Markdown fenced code blocks instead:

```mermaid
flowchart TD
  A --> B
```

## note

A note box with a header and content. Can be static (always visible) or dynamic (toggle button).

```gleam
import shortcodes/note

// Static note
note.view("Tip", "<p>This is always visible.</p>", False, False, False)

// Dynamic note (clickable, hidden by default, centered)
note.view("Click to expand", "<p>Hidden content.</p>", True, True, True)
```

**Parameters:**

| Param       | Type   | Description                                                   |
| ----------- | ------ | ------------------------------------------------------------- |
| `header`    | String | The header text.                                              |
| `body`      | String | The body HTML.                                                |
| `clickable` | Bool   | When `True`, the header becomes a toggle button.              |
| `hidden`    | Bool   | When `True` and clickable, the body starts hidden.            |
| `center`    | Bool   | When `True`, the header is centered instead of using an icon. |

## character

An avatar with a speech bubble.

```gleam
import shortcodes/character

character.view("hooded", "<p>The hooded figure speaks.</p>", "right", "")
```

**Parameters:**

| Param      | Type   | Description                                                                  |
| ---------- | ------ | ---------------------------------------------------------------------------- |
| `name`     | String | Character name, used for CSS classes and the default image.                  |
| `body`     | String | The speech text HTML.                                                        |
| `position` | String | `"left"` or `"right"`, which flips the row direction.                        |
| `image`    | String | Optional image filename. Defaults to `hooded.png` when `name` is `"hooded"`. |

## image

An image with lazy loading and an aspect-ratio attribute.

```gleam
import shortcodes/image

image.view("/images/photo.png", "Alt text", 800, 600, "lazy", "async")
```

**Parameters:**

| Param      | Type   | Description                            |
| ---------- | ------ | -------------------------------------- |
| `path`     | String | The image src URL.                     |
| `alt`      | String | The alt text.                          |
| `width`    | Int    | Used for the `aspect-ratio` attribute. |
| `height`   | Int    | Used for the `aspect-ratio` attribute. |
| `loading`  | String | `"lazy"` or `"eager"`.                 |
| `decoding` | String | `"async"` or `"sync"`.                 |

Image resizing, such as AVIF/WebP derivatives, is deferred to the build pipeline.
## video

A declarative, reusable video embed. Only `src` is required; everything else is optional.

The contract is renderer-neutral: authors describe video content and basic playback intent only. The current default player is an internal detail and is not a required content dependency — authored Markdown never mentions a player library, never needs a CDN `<script>` tag, and must not contain renderer-specific options, callbacks, or plugin configuration. The native `<video>` markup is the baseline; runtime enhancement is progressive.

Minimal example (only `src`):

```markdown
{{ video(src="/videos/demo.mp4") }}
```

With poster, title, caption, and playback flags:

```markdown
{{ video(src="/videos/demo.mp4", poster="/images/poster.jpg", title="Demo", caption="A demo video.", autoplay=true, muted=true, loop=true) }}
```

Explicit media type (useful when the URL has no recognizable extension, such as a signed URL or API endpoint):

```markdown
{{ video(src="https://example.com/media/stream", type="video/mp4") }}
```

An explicit `type` is authoritative; it takes precedence over extension-based detection. When no explicit type is given, the type is inferred from the extension: `mp4`/`m4v` → `video/mp4`, `webm` → `video/webm`, `ogg`/`ogv` → `video/ogg`, `mov` → `video/quicktime`, `m3u8` → `application/vnd.apple.mpegurl`.

HLS source:

```markdown
{{ video(src="https://example.com/stream.m3u8") }}
```

The same form works when the HLS URL has no `.m3u8` extension:

```markdown
{{ video(src="https://example.com/stream", type="application/vnd.apple.mpegurl") }}
```

**Parameters:**

| Param     | Type          | Required | Default | Description                                                                |
| --------- | ------------- | -------- | ------- | -------------------------------------------------------------------------- |
| `src`     | String        | Yes      | —       | Video source URL or root-relative asset path. `http`/`https` URLs and root-relative/relative paths are accepted; unsafe protocols are rejected. |
| `type`    | String        | No       | inferred from `src` | Media MIME type when it cannot be inferred reliably from the source URL. Explicit value takes precedence. |
| `poster`  | String        | No       | —       | Poster image URL or root-relative asset path.                              |
| `title`   | String        | No       | —       | Accessible and user-visible title (used as the video label and caption title). |
| `caption` | String        | No       | —       | Caption text rendered with the video figure.                               |
| `autoplay`| `true`/`false`| No       | `false` | Whether the video should autoplay. |
| `muted`   | `true`/`false`| No       | `false` | Whether the video starts muted. |
| `loop`    | `true`/`false`| No       | `false` | Whether playback loops. |

Validation is strict: a missing `src`, an unknown parameter, an invalid boolean value, and an unsafe source protocol each fail the build with a clear error naming the source file. Values may be double-quoted, single-quoted, or bare; boolean parameters also accept the bare flag form (`autoplay` means `autoplay=true`). Example: `{{ video(src="/v.mp4", autoplay) }}`.

### Playback behavior

- The shortcode renders a semantic `<figure>` with a native `<video controls>` element. Standard browser-compatible sources (MP4, WebM, Ogg) play without any runtime enhancement.
- HLS sources use native browser playback where available (for example Safari). When native HLS is unavailable, an HLS provider is loaded on demand only for those sources. Regular non-HLS videos never load the HLS provider, and pages without video shortcodes never load the player or the HLS provider.
- Multiple video shortcodes on one page initialize as independent players. Re-running enhancement for the same container never creates a second player.
- `autoplay` defaults to disabled and is always subject to browser policy. Browsers commonly block autoplay with sound, so `autoplay=true` with `muted=false` may still be blocked; the player remains usable and the user can press play.
- Player containers are responsive with a stable 16/9 aspect ratio and reserve layout space before enhancement, so content does not jump when the player loads.
- Browser requirements: a modern browser with HTML5 video support. HLS playback additionally requires either native HLS support or JavaScript with the on-demand HLS provider; if both are unavailable the native video and direct source link below remain.

### Fallback and CORS

- The generated content always includes a direct source link (`Video source`) plus an in-video fallback link. If the runtime player or an optional media provider cannot be initialized, the native video element and the direct source link remain available — enhancement failure never removes the baseline.
- HLS manifests, segments, subtitles, and encryption keys may require compatible CORS headers on the media host. Build-time validation checks syntax and protocols only; it cannot verify that a remote manifest, segment, subtitle, or key is reachable, CORS-compatible, or codec-supported. An `autoplay=true` and `muted=false` combination may also be blocked by the browser policy.

## asciinema

A declarative terminal-recording embed powered by [asciinema player](https://docs.asciinema.org/manual/player/quick-start/). Only `src` is required; everything else is optional. The shortcode plays [asciicast](https://docs.asciinema.org/manual/asciicast/v3/) (`.cast`) recordings produced by the asciinema CLI or served by an asciinema server instance.

Minimal example (only `src`):

```markdown
{{ asciinema(src="/casts/demo.cast") }}
```

With dimensions, theme, and playback options:

```markdown
{{ asciinema(src="/casts/demo.cast", cols=80, rows=24, theme="dracula", autoplay=true, loop=true, speed=2, idle_time_limit=2, start_at="0:25", poster="npt:1:17", title="Demo", caption="A terminal session.") }}
```

Recordings hosted on asciinema.org (or any self-hosted asciinema server) can be embedded by pointing `src` at the recording's `.cast` file, which those servers provide with CORS headers:

```markdown
{{ asciinema(src="https://asciinema.org/a/AbCdEf123456.cast") }}
```

Live example — this recording is hosted on asciinema.org and embedded with the shortcode above:

{{ asciinema(src="https://asciinema.org/a/bJMOlPe5F4mFLY0Rl6fiJSOp3.cast", title="Asciinema demo", caption="Hosted on asciinema.org, embedded via the asciinema shortcode.") }}

**Parameters:**

| Param          | Type          | Required | Default | Description                                                                |
| -------------- | ------------- | -------- | ------- | -------------------------------------------------------------------------- |
| `src`          | String        | Yes      | —       | Recording (`.cast`) URL or root-relative asset path. `http`/`https` URLs and root-relative/relative paths are accepted; unsafe protocols are rejected. |
| `cols`         | Number        | No       | from recording | Terminal width in columns (positive integer). |
| `rows`         | Number        | No       | from recording | Terminal height in rows (positive integer). |
| `speed`        | Number        | No       | `1`       | Playback speed multiplier (positive number). |
| `idle_time_limit` | Number     | No       | from recording | Maximum idle time between frames, in seconds (positive number). |
| `start_at`     | String        | No       | `0`       | Start playback at a time: seconds (`125`), `mm:ss` (`2:03`), or `hh:mm:ss` (`1:02:03`). |
| `poster`       | String        | No       | —       | Preview frame shown before playback: NPT notation (`npt:1:23`) or `data:text/plain,...` poster text. |
| `theme`        | String        | No       | from recording | Built-in terminal theme: `asciinema`, `dracula`, `gruvbox-dark`, `monokai`, `nord`, `solarized-dark`, `solarized-light`, or `tango`. |
| `autoplay`     | `true`/`false`| No       | `false` | Whether playback starts automatically (subject to browser policy). |
| `preload`      | `true`/`false`| No       | `false` | Whether the recording is fetched on page load, before playback starts. Implied by a `poster`. |
| `loop`         | `true`/`false`| No       | `false` | Whether playback loops. |
| `title`        | String        | No       | —       | Accessible and user-visible title (caption title). |
| `caption`      | String        | No       | —       | Caption text rendered with the embed. |

Validation is strict: a missing `src`, an unknown parameter, an invalid boolean or number, an unsupported theme, poster, or start time, and an unsafe source protocol each fail the build with a clear error naming the source file. Values may be double-quoted, single-quoted, or bare; boolean parameters also accept the bare flag form (`autoplay` means `autoplay=true`). Example: `{{ asciinema(src="/casts/demo.cast", autoplay) }}`.

### Playback behavior

- The shortcode renders a semantic `<figure>` with an empty player holder and a direct recording-source link. The asciinema player script and stylesheet are loaded on demand only when a mounted page actually contains an asciinema embed, and they are configurable via `asciinema_player_url` / `asciinema_player_css_url` in `[assets]` (see the configuration guide).
- Multiple embeds on one page initialize as independent players, and re-running enhancement for the same container never creates a second player. Players are disposed when the SPA navigates to another route.
- Options the author omits are left unset, so the player's own defaults — including the dimensions and theme recorded in the `.cast` file — apply.
- If the player assets or the recording cannot be loaded, the direct recording-source link remains available; enhancement failure never removes that baseline.
- The recording host must serve the `.cast` file with CORS headers when it is on another origin. asciinema.org and self-hosted asciinema servers already do; files vendored under `static/` are same-origin. Build-time validation checks syntax and protocols only; it cannot verify that a remote recording is reachable or CORS-compatible.
- Live terminal streams are not covered by this shortcode; use the asciinema server embed snippet or a direct iframe for streams (see the [asciinema embedding documentation](https://docs.asciinema.org/manual/server/embedding/)).

## echarts

A declarative [ECharts](https://echarts.apache.org/) chart embed. The chart option is a JSON document loaded from `src` at runtime; chart configuration itself (series, axes, tooltip, ...) lives in that JSON file, not in the shortcode. Only `src` is required; everything else is optional.

Minimal example (only `src`):

```markdown
{{ echarts(src="/charts/line-chart.json") }}
```

With height, theme, title, and caption:

```markdown
{{ echarts(src="/charts/line-chart.json", height="420px", theme="dark", title="Weekly visits", caption="Traffic by week.") }}
```

Live example — the option JSON below is vendored with this site under `static/charts/`:

{{ echarts(src="/charts/line-chart.json", height="360px", title="Weekly visits", caption="Sample chart vendored under static/charts/.") }}

**Parameters:**

| Param     | Type   | Required | Default | Description                                                                |
| --------- | ------ | -------- | ------- | -------------------------------------------------------------------------- |
| `src`     | String | Yes      | —       | ECharts option JSON URL or root-relative asset path. `http`/`https` URLs and root-relative/relative paths are accepted; unsafe protocols are rejected. |
| `height`  | String | No       | `400px` (CSS) | Chart height as a CSS length with a `px`, `rem`, `em`, `vh`, or `svh` unit (e.g. `"420px"`). |
| `theme`   | String | No       | `auto`  | Chart theme: `light`, `dark`, or `auto`. `auto` (and an omitted theme) follows the site light/dark mode and is re-applied when the theme toggles. |
| `title`   | String | No       | —       | Caption title rendered with the figure.                                    |
| `caption` | String | No       | —       | Caption text rendered with the figure.                                     |

Validation is strict: a missing `src`, an unknown parameter, an invalid `height` or `theme` value, and an unsafe source protocol each fail the build with a clear error naming the source file. Values may be double-quoted, single-quoted, or bare.

### Playback behavior

- The shortcode renders a semantic `<figure>` with an empty chart holder and a direct option-source link. The ECharts runtime is loaded on demand only when a mounted page actually contains an echarts embed, and its URL is configurable via `echarts_url` in `[assets]` (see the configuration guide). Pages without embeds never load it.
- At enhancement time the option JSON is fetched from `src` and passed to `echarts.init(...).setOption(...)`. Charts resize automatically with their container, are disposed when the SPA navigates away, and `auto`-themed charts are re-created when the site theme toggles.
- If the runtime, the option fetch, or the JSON itself fails, the direct option-source link remains available; enhancement failure never removes that baseline. Build-time validation checks the shortcode syntax and protocols only; it cannot verify that a remote JSON document exists, is valid ECharts option JSON, or is CORS-compatible.
- A cross-origin `src` needs CORS headers from the JSON host. Vendoring the JSON under `static/` (as in the live example) is same-origin and works on any deployment, including subdirectory ones.
- The generated content always includes a direct source link (`Chart source (JSON)`), so the underlying option document stays inspectable even when enhancement is unavailable.

## typed

A declarative [Typed.js](https://github.com/mattboldt/typed.js) typing-animation embed. Authors supply the plain-text strings to type and basic playback intent only; Typed.js callbacks, `stringsElement` overrides, attribute typing, and HTML markup inside strings are deliberately not part of the contract. Only `strings` is required; everything else is optional.

Minimal example (only `strings`):

```markdown
{{ typed(strings="Hello, world.") }}
```

With multiple strings, speeds, and looping:

```markdown
{{ typed(strings="First sentence.|Second sentence.", type_speed=50, back_speed=20, loop=true) }}
```

Typed.js's native `^1000` pause escape works inside a string (it waits 1000ms mid-sentence):

```markdown
{{ typed(strings="First ^1000 sentence.|Second sentence.", type_speed=50, loop=true) }}
```

Live example — the strings below are typed, erased, and looped inline:

{{ typed(strings="Typed.js types here.|也可以打中文。", type_speed=60, loop=true) }}

**Parameters:**

| Param             | Type          | Required | Default         | Description                                                                                   |
| ----------------- | ------------- | -------- | --------------- | --------------------------------------------------------------------------------------------- |
| `strings`         | String        | Yes      | —               | Strings to type, separated by `\|`. Each segment is trimmed and empty segments are dropped, so a single string cannot itself contain `\|`. Strings are plain text: markup such as `<i>` is typed literally, never parsed as HTML. |
| `type_speed`      | Int           | No       | `50`            | Milliseconds per character typed (non-negative integer). Arata's runtime default is `50`, not upstream Typed.js's instant `0`. |
| `back_speed`      | Int           | No       | `0`             | Milliseconds per character erased (non-negative integer); `0` erases instantly.               |
| `start_delay`     | Int           | No       | `0`             | Milliseconds to wait before typing starts.                                                    |
| `back_delay`      | Int           | No       | `700`           | Milliseconds to pause after a string completes, before erasing or moving to the next string.  |
| `loop`            | `true`/`false`| No       | `false`         | Whether to loop through the strings.                                                          |
| `loop_count`      | Int           | No       | unlimited       | Number of loops when `loop=true` (non-negative integer).                                      |
| `smart_backspace` | `true`/`false`| No       | `true`          | Only erase the part of the current string that differs from the next string.                  |
| `shuffle`         | `true`/`false`| No       | `false`         | Shuffle the string order before typing.                                                       |
| `show_cursor`     | `true`/`false`| No       | `true`          | Whether to show the blinking cursor after the typed text.                                     |
| `cursor_char`     | String        | No       | `\|`            | Cursor character rendered after the typed text.                                               |
| `fade_out`        | `true`/`false`| No       | `false`         | Fade the completed string out instead of backspacing it.                                      |
| `fade_out_delay`  | Int           | No       | `500`           | Milliseconds the fade-out takes before the next string is typed (only matters with `fade_out=true`). |

Validation is strict: a missing or empty `strings`, an unknown parameter, and an invalid integer or boolean value each fail the build with a clear error naming the source file. Values may be double-quoted, single-quoted, or bare; boolean parameters also accept the bare flag form (`loop` means `loop=true`). Example: `{{ typed(strings="Hi.", loop) }}`.

### Playback behavior

- The shortcode renders an inline `<span>` whose target holds the first string as fallback text. The Typed.js runtime is loaded on demand only when a mounted page actually contains a typed embed, and its URL is configurable via `typed_url` in `[assets]` (see the configuration guide). Pages without embeds never load it.
- Strings are typed as plain text (`contentType: "null"`): the generated fallback is escaped and string content is never parsed as HTML, so `<` and `&` in a string are typed literally.
- Multiple embeds on one page initialize as independent animations, and re-running enhancement for the same container never creates a second instance. Instances are destroyed — and their fallback text restored — when the SPA navigates to another route.
- Options the author omits stay unset so Typed.js defaults apply, with one exception: an omitted `type_speed` defaults to 50ms at runtime rather than upstream's instant `0`, so a bare `{{ typed(strings="...") }}` still animates.
- Users with `prefers-reduced-motion` get no animation and no runtime download: the first string simply remains as static text.
- For assistive technology, the animating target is `aria-hidden` (it changes character by character) and the full string list is exposed through `aria-label` on the outer span; the cursor is also `aria-hidden`.
- If the runtime cannot be loaded, the first string remains as readable plain text; enhancement failure never removes that baseline.

## youtube

A declarative [YouTube](https://www.youtube.com/) video embed, following Hugo's `youtube` shortcode. Only `id` is required; everything else is optional. The embed always uses the privacy-enhanced `www.youtube-nocookie.com` host (Hugo makes this opt-in via its `privacyEnhanced` setting; arata always enables it) and needs no runtime assets or JavaScript: it is a plain responsive iframe.

Minimal example (only `id`, an 11-character video ID):

```markdown
{{ youtube(id="0RKpf3rK57I") }}
```

With title, caption, loading, and start/end times:

```markdown
{{ youtube(id="0RKpf3rK57I", title="Demo", caption="A demo video.", loading="lazy", start=30, end=60) }}
```

With playback flags (the bare flag form works too):

```markdown
{{ youtube(id="0RKpf3rK57I", autoplay=true, loop=true) }}
```

Live example — embedded from `youtube-nocookie.com` with the shortcode above:

{{ youtube(id="0RKpf3rK57I", title="YouTube embed demo", caption="Embedded via the youtube shortcode.") }}

**Parameters:**

| Param             | Type          | Required | Default         | Description                                                                                   |
| ----------------- | ------------- | -------- | --------------- | --------------------------------------------------------------------------------------------- |
| `id`              | String        | Yes      | —               | YouTube video ID: exactly 11 characters from `A-Z`, `a-z`, `0-9`, `-`, `_`. Validated strictly before it enters the embed URL. |
| `title`           | String        | No       | `"YouTube video"` | The `title` attribute of the iframe (accessible name for the embed).                        |
| `caption`         | String        | No       | —               | Caption text rendered with the figure.                                                        |
| `loading`         | String        | No       | `"lazy"`        | Iframe loading behavior: `"lazy"` or `"eager"`.                                               |
| `start`           | Int           | No       | —               | Seconds from the start of the video when playback should begin (non-negative integer).        |
| `end`             | Int           | No       | —               | Seconds from the start when playback should stop; must be after `start` when both are set.    |
| `autoplay`        | `true`/`false`| No       | `false`         | Whether to autoplay. Forces `mute` on, matching Hugo and browser autoplay policies.          |
| `mute`            | `true`/`false`| No       | `false`         | Whether the video starts muted.                                                               |
| `loop`            | `true`/`false`| No       | `false`         | Whether to loop the video (also sets `playlist=<id>`, which the YouTube embed API requires for single-video loops). |
| `controls`        | `true`/`false`| No       | `true`          | Whether to display the player controls; `false` hides them.                                   |
| `allow_fullscreen`| `true`/`false`| No       | `true`          | Whether the iframe may enter fullscreen (`allowfullscreen` attribute).                        |

Validation is strict: a missing or malformed `id`, an unknown parameter, an invalid integer, boolean, or `loading` value, and an `end` that is not after `start` each fail the build with a clear error naming the source file. Values may be double-quoted, single-quoted, or bare; boolean parameters also accept the bare flag form (`autoplay` means `autoplay=true`). Example: `{{ youtube(id="0RKpf3rK57I", autoplay) }}`.

### Playback behavior

- The shortcode renders a semantic `<figure>` with a responsive 16/9 holder containing the iframe, loaded from `https://www.youtube-nocookie.com/embed/<id>`. There is no runtime enhancement and no initialization script: the iframe is the baseline and works without JavaScript (it still needs network access to YouTube when it loads), and pages without embeds never contact YouTube.
- Parameters the author omits stay unset: an all-defaults embed has no query string at all. `autoplay=true` additionally forces `mute=1` in the embed URL.
- `loading` defaults to `"lazy"` (Hugo defaults to `"eager"`), so off-screen embeds do not load until scrolled near.
- Deliberate differences from Hugo's shortcode: snake_case parameter names (`allow_fullscreen`, not `allowFullScreen`), the nocookie host always on, no `class` passthrough for the wrapper (styling lives in `src/css/youtube.css`), and no positional form — `id` must be named, as with every arata shortcode.
