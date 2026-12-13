+++
title = "README_zh-CN"
description = "Arata 中文版本 README（同时用于测试部分 HTML 与 CJK 渲染）； 此 README 可能无法反映项目最新变动情况"
date = "2026-07-05"
updated = "2026-08-16"
+++

<div align="center">
<br />

# Arata

**对 [apollo](https://github.com/not-matthias/apollo) 博客主题的忠实复刻，使用 [Gleam](https://gleam.run) 语言与 [Lustre](https://hexdocs.pm/lustre) 框架构建。**

[![License](https://img.shields.io/badge/LICENSE-MIT-blue.svg)](https://github.com/yonzilch/arata/blob/main/LICENSE)
[![Status](https://img.shields.io/badge/Status-Stable-green.svg)](https://github.com/yonzilch/arata/deployments)
[![Lastest Tag](https://img.shields.io/github/v/tag/yonzilch/arata)](https://github.com/yonzilch/arata/tags)
[![Gleam](https://img.shields.io/badge/Gleam-ffaff3?logo=gleam&labelColor=292d3e&color=ffaff3)](https://gleam.run)

</div>

Arata 以客户端单页应用（SPA）的形式，还原了 apollo 极简、以排版为核心的美学风格。

内容以 Markdown 编写，在构建时由 [MÖRK](https://hex.pm/packages/mork)（一个纯 Gleam 实现的 CommonMark + GFM 解析器）解析。

并以 [Lustre](https://github.com/lustre-labs/lustre) SPA 的形式提供服务，运行时只需拉取一次 `content_index.json` 文件。

> 只需加载一次，之后所有操作都在客户端浏览器中完成。
>
> 这样的技术架构带来了出色的性能体验。

![Arata Lighthouse Score](/images/perfect-lighthouse-score.svg)

```mermaid
flowchart TD
    subgraph Build["构建时（一次性）"]
        M["Markdown 内容"] --> P["MÖRK 解析"]
        P --> J["生成 content_index.json"]
    end

    U["用户浏览器访问站点"] --> S["加载 Lustre SPA"]
    S --> F["请求一次<br/>content_index.json"]
    J -.部署.-> F
    F --> R["浏览器端渲染<br/>（后续零请求）"]
```

## 技术栈

- **语言：** Gleam（编译为 JavaScript）
- **框架：** Lustre（Elm 架构，客户端 SPA）
- **路由：** modem（History API）
- **Markdown：** mork，并启用了 GFM 表格、任务列表、emoji 短代码、自动链接和脚注等可选扩展
- **HTTP：** rsvp（浏览器 `fetch`，用于获取 `content_index.json`）
- **Frontmatter / 文件：** tom（TOML 解析器）、simplifile（构建时文件 I/O）
- **JSON：** gleam_json
- **构建 / 开发：** `bun run build`（无需 Erlang/OTP）；`bun run dev`（开发模式）

## 功能特性

- **基于文件的内容模型** —— 文章、页面、友链和项目均为 `content/` 目录下带有 TOML frontmatter 的 `.md` 文件
- **Markdown 渲染** —— Markdown 正文在构建时解析，并以预渲染的 HTML 形式存储在 `content_index.json` 中
- **GFM Markdown 扩展** —— 通过 mork 的选项启用了表格、任务列表、emoji 短代码、自动链接和脚注
- **9 条路由**：`/`、`/posts`、`/posts/{slug}`、`/projects`、`/links`、`/tags`、`/tags/{name}`、`/{slug}`（独立页面）以及 404 页面
- **主题切换**（浅色 / 深色），通过 `localStorage` 持久化；首次加载时解析 `prefers-color-scheme` 系统偏好，之后每次点击在浅色与深色之间切换
- **Cmd/Ctrl+K 搜索**弹窗，支持键盘导航（可通过 `search` 开关控制）
- **目录** —— 基于滚动位置的 `IntersectionObserver` 高亮
- **悬浮式目录 + 标签按钮**，在**所有屏幕尺寸**下均可见 —— 打开一个包含目录树和标签列表的浮层，方便快速导航
- **精美代码块**，带有复制按钮和语言标签
- **视频短代码** —— `{{ video(...) }}` 在构建时展开；`note`、`character`、`image` 是 `src/shortcodes/` 中的 Gleam 视图辅助函数（不经 Markdown 展开）
- **MathJax 渲染**开关，通过 `mathjax` 控制
- **Mermaid 图表** — 使用原生 Markdown 带围栏的代码块，并采用 `mermaid` 语言进行客户端渲染
- **文章卡片** —— `/posts` 页面上每篇文章都包裹在带悬浮效果的边框卡片中，标题与正文之间是可点击的标签胶囊
- **页码跳转输入框** —— 在分页栏中输入页码并按下回车即可直接跳转到该页
- **CJK 友好**的 slugify（标点符号黑名单、连续编号的 ID 兜底方案）以及字数统计（多字节字符按单个词计算）
- **带权重的友链** —— `/links` 支持 Zola 风格的 `weight` 字段；数值越小越靠前显示，相同权重时按标题小写字母顺序作为确定性兜底排序
- **兼容 Zola 的友链字段** —— 友链支持使用 `[extra].link_to` 和 `[extra].remote_image`
- **多平台 Git 托管支持** —— `Project` 类型包含 `github`、`gitlab`、`codeberg` 和 `forgejo` 字段，因此托管在这些平台上的项目都能在卡片底部正确显示链接
- **SEO** 元数据、OpenGraph、Atom/RSS 订阅、站点地图、`robots.txt` 以及 `llms.txt`
- **统计分析**：GoatCounter、Umami、Liwan（有意不支持 Google Analytics）
- **评论系统**：Giscus、Utterances
- **内联 CSS 外壳** —— CSS 模块先由 Bun 打包压缩为单文件 `dist/css/arata.css`，再内联进 `index.html` 和 `404.html`，以消除阻塞渲染的样式表请求
- **配置开关** —— `sidebar`、`floating_buttons`、`search`、`rss`、`mathjax` 以及 `aratafetch` 等功能均可在 `content/arata.toml` 中开启或关闭，无需修改视图代码
- **可配置的 Logo 与 Favicon** —— 二者均在 `content/arata.toml` 中配置
- **构建流水线**：`gleam run -m build/pipeline` → 在 `dist/` 中生成完整的静态站点（无需 Erlang/OTP）

- **aratafetch** —— 可选的 neofetch 风格 ASCII 站点摘要，展示站点标题、已发布文章数、总字数、唯一标签数、友链数、项目数，以及可选的维护状态说明文字

- **主题感知的强调色** —— 一键切换浅色 <img src="https://placehold.co/15x15/2f4fa3/2f4fa3.png" width="15" height="15" alt="#2f4fa3"> `#2f4fa3`（皇家蔚蓝）与深色 <img src="https://placehold.co/15x15/5f7eea/5f7eea.png" width="15" height="15" alt="#5f7eea"> `#5f7eea`（矢车菊蓝）

### 依赖项

- [Bun](https://bun.com/)
- [Gleam](https://gleam.run/)

| 包名                      | 版本约束                | 用途                             |
| ------------------------- | ----------------------- | -------------------------------- |
| `gleam_stdlib`            | `>= 1.0.0 and < 2.0.0` | 标准库                           |
| `lustre`                  | `>= 5.7.0 and < 6.0.0`  | UI 框架（Elm 架构）              |
| `modem`                   | `>= 2.1.3 and < 3.0.0`  | 客户端路由                       |
| `gleam_json`              | `>= 3.1.0 and < 4.0.0`  | JSON 编解码                      |
| `simplifile`              | `>= 2.5.0 and < 3.0.0`  | 构建时文件 I/O                   |
| `mork`                    | `>= 1.12.1 and < 2.0.0` | CommonMark + GFM Markdown 解析器 |
| `mork_to_lustre`          | `>= 1.0.0 and < 2.0.0`  | mork → Lustre 元素桥接           |
| `tom`                     | `>= 2.1.0 and < 3.0.0`  | TOML frontmatter 解析器          |
| `rsvp`                    | `>= 2.0.0 and < 3.0.0`  | HTTP（内容索引获取）             |
| `gleeunit` _（开发依赖）_ | `>= 1.11.0 and < 2.0.0` | 单元测试                         |

## 快速开始

```sh
# 类型检查并编译项目
gleam build

# 运行测试套件
gleam test

# 构建完整静态站点到 dist/
gleam run -m build/pipeline

# 在本地提供 dist/ 目录服务
bun run dev

# 在浏览器中打开

http://localhost:3333/

```

构建流水线是自包含的：它读取 `content/` 目录下的 `.md` 文件，使用 `tom` 解析 TOML frontmatter，使用 `mork` 渲染 Markdown 正文，将所有内容序列化为 `dist/content_index.json`，生成订阅源、站点地图、`robots.txt` 以及 `llms.txt`，写入带有内联 CSS 的 `index.html` 和 `404.html`，将 `static/` 复制到 `dist/`，并通过 `bun run build` 将 SPA 打包为 `dist/app.mjs`。

在运行时，SPA 在启动时（通过 `rsvp`）一次性获取 `/content_index.json`，使用 `gleam/dynamic/decode` 解码，并将类型化的内容树交给 Lustre 视图层。浏览器完全不需要接触文件系统。

## 项目结构

```txt
arata/
├── content/                   # 基于文件的内容（作者编写的 Markdown）
│   ├── posts/*.md             # 博客文章
│   │   ├── CHANGELOG.md      # Arata 项目的 CHANGELOG（仅出现在演示站点中）
│   │   ├── ROADMAP.md         # Arata 项目 v1.0.0 的 ROADMAP（不包含未来计划）
│   │   └── ...                # 其他演示站点内容（markdown-test.md、deployment.md 等）
│   ├── pages/*.md             # 独立页面（包括 home.md、about.md）
│   ├── links/*.md             # 友情链接卡片
│   ├── projects/*.md          # 项目展示卡片
│   └── arata.toml             # 用户拥有的站点配置入口
├── src/
│   ├── arata.gleam            # 入口文件（启动 Lustre）
│   ├── config.gleam           # 顶层稳定配置 API 与向后兼容的默认访问器
│   ├── route.gleam            # URL <-> Route 映射 (modem)
│   ├── config/                # 配置模块
│   │   ├── defaults.gleam     # 默认配置值
│   │   ├── decoder.gleam      # 配置解码器
│   │   ├── encoder.gleam      # 配置编码器
│   │   ├── error.gleam        # 配置错误类型
│   │   ├── loader.gleam       # 配置加载器
│   │   ├── raw.gleam          # 原始配置类型
│   │   ├── resolve.gleam      # 配置解析器
│   │   ├── runtime.gleam      # 运行时配置类型
│   │   ├── url.gleam          # URL 规范化工具
│   │   └── validate.gleam     # 配置验证器
│   ├── build/                 # content -> dist/ 流水线 + 订阅源 + 爬虫文件
│   │   ├── pipeline.gleam     # 编排器
│   │   ├── feeds.gleam        # atom.xml、rss.xml、sitemap.xml
│   │   ├── robots.gleam       # robots.txt
│   │   └── llms.gleam         # llms.txt
│   ├── content/
│   │   ├── loader.gleam       # 构建时的 .md 文件读取器（simplifile + tom + mork）
│   │   └── runtime.gleam      # 浏览器端 content_index.json 获取逻辑（rsvp）
│   │── css/                   # 18 个 CSS 模块（由 Bun 打包并内联到 HTML 外壳中）
│   │   ├── fonts.css          # 内嵌字体声明
│   │   ├── theme.css          # 主题变量、html/body、标题、链接
│   │   ├── globals.css        # 文档级默认值、响应式根缩放
│   │   ├── typography.css     # 标题、链接、选中态、MathJax 溢出
│   │   ├── home.css           # 首页最新文章样式
│   │   ├── aratafetch.css     # 首页 neofetch 风格摘要
│   │   ├── layout.css         # .arata-shell、.content、导航、.logo
│   │   ├── components.css     # .page-header、.post-list、标签、图标按钮、侧边栏文章标签
│   │   ├── pagination.css     # 分页链接与页码跳转输入框
│   │   ├── post.css           # 引用块、.tldr、图片/图注、表格、代码、标签
│   │   ├── cards.css          # .cards、.card-*、项目卡片
│   │   ├── links.css          # 友情链接头像
│   │   ├── search.css         # 搜索按钮/弹窗/结果
│   │   ├── toc.css            # 目录
│   │   ├── syntax.css         # giallo 浅色/深色语法高亮
│   │   ├── lightbox.css       # Markdown 图片灯箱浮层
│   │   ├── video.css          # 视频短代码 / 播放器
│   │   └── accessibility.css  # :focus-visible 轮廓样式 + .skip-link
│   ├── data/                  # 内容模型 + 共享元数据类型
│   │   ├── site.gleam         # SiteMeta、Analytics、CommentsConfig 类型
│   │   ├── post.gleam         # Post 类型
│   │   ├── project.gleam      # Project 类型
│   │   ├── link.gleam         # Link 类型
│   │   ├── page.gleam         # Page 类型
│   │   └── markdown.gleam     # mork -> HTML 包装器，附带扩展选项
│   ├── effect/                # 受控的副作用（FFI）
│   ├── ffi/                   # JavaScript FFI
│   │── shortcodes/            # video（经 Markdown 展开）；note、character、image 视图辅助函数
│   ├── view/                  # 页面与组件视图
│   │   ├── aratafetch.gleam   # 首页 ASCII 摘要组件
│   └── └── ...                # 其余视图组件
├── static/                    # 字体、图标、图片、第三方 CSS
├── test/                      # 单元测试
├── flake.nix                  # 提供可复现的开发环境
├── gleam.toml                 # 声明项目依赖与元数据
└── package.json               # 声明了开发过程使用的命令
```

## 内容编写

所有内容都存放在 `content/` 目录下的四个子目录中。每个 Markdown 文件使用由 `+++ ... +++` 分隔的 **TOML frontmatter**。

只有必填字段才需要出现。像 `description`、`tags`、`draft`、`pinned` 和 `tldr` 这样的可选字段，在不需要时可以省略。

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

正文使用 Markdown 编写 —— 在构建时由 mork 解析。
```

| 目录                    | 类型    | Frontmatter 字段                                                                                      |
| ----------------------- | ------- | ----------------------------------------------------------------------------------------------------- |
| `content/posts/*.md`    | Post    | `title`、`date`、`updated`、`description`、`tags`、`draft`、`pinned`、`tldr`                          |
| `content/pages/*.md`    | Page    | `title`、`subtitle`                                                                                   |
| `content/links/*.md`    | Link    | `title`、`url` 或 `[extra].link_to`、`description`、`image` 或 `[extra].remote_image`、`weight`       |
| `content/projects/*.md` | Project | `title`、`description`、`link_to`、`image`、`github`、`gitlab`、`codeberg`、`forgejo`、`demo`、`tags` |

Markdown 正文在构建时由 mork 渲染为 HTML，并存储在 `content_index.json` 中。SPA 在启动时只获取一次此 JSON —— 浏览器中不会进行任何 Markdown 解析。

完整的内容编写指南请参见 [content-authoring.md](content-authoring.md)。

### Markdown 支持

Arata 启用了 mork 的以下扩展选项：

- GFM 表格
- 任务列表项
- emoji 短代码
- 自动链接
- 脚注

标题 ID 由 arata 自身的内容加载器处理，而非 mork 内置的标题 ID 选项。ID 是可读的 Unicode 感知 slug：空白转为 `-`，标点与符号被移除，任意脚本的字母与表意文字（包括 CJK）都会被保留。重复或规范化后冲突的标题会按文档顺序获得数字后缀（如 `foo`、`foo-2`、...），而没有可用 slug 的标题（例如只有标点或 emoji）则会获得连续的 `heading-N` 兜底 ID。

### 友链排序

友情链接支持 Zola 风格的 `weight` 字段：

```toml
+++
title = "Friend Blog"
url = "https://friend.example.com"
description = "A short description."
image = "https://friend.example.com/avatar.png"
weight = 10
+++
```

权重值越小，在 `/links` 页面上显示越靠前。当两个链接权重相同时，arata 会回退到标题小写字母顺序作为确定性排序方式。没有设置 `weight` 的链接默认值为 `999`。

Arata 同样支持 Zola 风格的字段：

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

### 首页与 aratafetch

首页是一个特殊页面，位于：

```txt
content/pages/home.md
```

它渲染在 `/` 路由上。

当 `aratafetch` 在 `content/arata.toml` 中启用时，arata 会在首页 Markdown 正文下方渲染一个 neofetch 风格的 ASCII 摘要区块。
该摘要由已加载的运行时内容模型计算得出，包含已发布文章数、总字数、唯一标签数、友链数、项目数，以及可选的维护状态说明文字。

## 配置

Arata 通过位于 `content/` 目录下的单个 `arata.toml` 文件进行配置。此文件为用户拥有的配置入口，在构建时读取，用于生成站点元数据和运行时设置。

SPA 运行时和构建流水线都从此处读取配置，因此标题、描述、RSS 设置、统计分析、评论以及 favicon 配置不会出现不一致。

以下是 `content/arata.toml` 中各配置部分的简要说明：

- **`[site]`** —— 基础站点元数据：
  - `base_url`： 部署站点的公开规范 URL（支持根路径或子目录部署）。
  - `title` & `description`： 用于 SEO 和 meta 标签的站点标题与描述。
  - `logo`： 可选的导航栏 Logo 路径（留空则将站点标题渲染为文本链接）。
  - `favicon`： 可选的 favicon 路径（留空则回退至 Arata 的默认 favicon）。
  - `fediverse_creator`： 可选的 Fediverse 创建者归属（例如 `@user@example.social`）。
- **`[[menu]]`** —— 按声明顺序渲染的导航项。内部 URL 必须是根相对路径。
- **`[[socials]]`** —— 在页头渲染的社交链接。`icon` 对应 `static/icons/social/` 下的 SVG 文件名。
- **`[features]`** —— 各种运行时与构建功能的开关：
  - `rss`： 在 `full`/`summary` 模式下生成 `atom.xml`/`rss.xml`（及 `atom.xsl`/`rss.xsl`）并添加托管的 RSS 社交链接；`disabled` 则不生成任何订阅文件。
  - `search` (bool)： 启用页面内搜索弹窗及 `Cmd/Ctrl+K` 快捷键。
  - `navbar_fixed` (bool)： 滚动时保持导航栏固定。
  - `mathjax` (bool)： 在包含可能 TeX 定界符的文章页启用 MathJax 渲染。
  - `mermaid` (bool)： 为原生 Mermaid 围栏代码块启用渲染。
  - `syntax_highlight` (bool)： 为围栏代码块启用运行时语法高亮。
  - `sidebar` (bool)： 在文章页渲染右侧标签和目录边栏。
  - `floating_buttons` (bool)： 渲染悬浮目录/标签按钮及滚动到顶部控件。
  - `aratafetch` (bool)： 在首页渲染 aratafetch 站点摘要。
  - `lightbox` (bool)： 在内置灯箱中打开 Markdown 正文图片。
  - `latest_posts` (bool)： 在首页渲染最新发布文章部分。
- **`[latest_posts]`** —— `count` (int)： 首页最新文章部分展示的最大已发布文章数。
- **`[aratafetch]`** —— `maintained_for` (string)： `maintained` 行的可选显示值。
- **`[fonts]`** —— `text`、`header` 和 `code` 的 CSS `font-family` 声明。
- **`[assets]`** —— `mathjax_url`、`mermaid_url`、`syntax_highlight_url`、`artplayer_url` 和 `hls_url` 的运行时资源 URL。当其对应功能启用时，必须提供 URL。
- **`[syntax_highlight_grammars]`**: 可选的 Highlight.js 语言语法映射配置，用于注册运行时默认包中未包含的语言。键为语言名称，值为对应语法文件的 URL 或站点内路径。`Gleam`已预先配置，并会在首次使用时按需加载。
- **`[analytics]`** —— 统计分析提供方配置。支持的提供方：`disabled`、`goatcounter`、`umami`、`liwan`。特定于提供方的值应放在此表中。（有意不支持 Google Analytics）。
- **`[comments]`** —— 评论提供方配置。支持的提供方：`disabled`、`giscus`、`utterances`。特定于提供方的值应放在此表中。
- **强调色/主色** —— 编辑 `src/css/theme.css` 中的 `--primary-color` 即可修改强调色表面。Arata 在 `:root` 与 `:root.dark` 中分别定义了浅色与深色的强调色值，以获得更好的主题对比度。

完整的配置指南请参见 [configuration.md](configuration.md)。

## CSS

Arata 将源 CSS 拆分为 `src/css/` 目录下的 18 个模块：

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
accessibility.css
```

在构建过程中，这些模块会由 Bun 的 CSS 打包器（Lightning CSS）合并为单文件 `dist/css/arata.css`：剥离注释、规范化字面量、合并冗余声明。供 Bun 消费的 `@import` 入口文件由同一份 `css_modules` 列表生成，因此下面的顺序仍是层叠优先级 的唯一声明处。

为了提升运行时性能，SPA 外壳不通过阻塞渲染的 `<link rel="stylesheet">` 标签引用样式表。取而代之的是，构建流水线会将打包结果内联到 `index.html` 和 `404.html` 的 `<style>` 块中。

CSS 打包失败会直接中断构建，而不会只打印一条警告——否则站点会在无人察觉的情况下
以无样式状态发布。

CSS 顺序是固定且重要的：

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
accessibility
```

`fonts.css` 必须排在最前面，因为它声明了内嵌字体。

`theme.css` 必须排在所有使用 CSS 变量的其他模块之前。

`globals.css` 设置文档级别的默认值以及响应式的根缩放。

`typography.css` 定义全局标题、链接、选中态、分隔符、时间、删除线以及 MathJax 溢出行为。

`home.css` 排在 typography 之后，以便首页最新文章样式可以覆盖全局链接悬浮行为。

`accessibility.css` 应保持在最后，因为它包含 focus-visible 与无障碍相关的覆盖样式。

## 构建产物

`gleam run -m build/pipeline` 会在 `dist/` 中生成一个完整的静态站点：

```txt
dist/
├── index.html              # 带有内联 CSS 与订阅源 <link> 标签的 SPA 外壳
├── 404.html                # 相同的 SPA 外壳 —— 用于处理深层链接
├── app.mjs                 # 打包后的 Lustre SPA
├── content_index.json      # SPA 获取的内容清单
├── atom.xml                # Atom 订阅源（当启用 rss 时）
├── rss.xml                 # RSS 2.0 订阅源（当启用 rss 时）
├── atom.xsl                # Atom 订阅源样式表（当启用 rss 时）
├── rss.xsl                 # RSS 订阅源样式表（当启用 rss 时）
├── sitemap.xml             # 站点地图
├── robots.txt              # 带有 Sitemap 指令的爬虫策略
├── llms.txt                # 供 LLM/智能体使用的 Markdown 站点地图
├── css/arata.css           # Bun 打包压缩后的样式表（同样内联进 HTML 外壳）
├── fonts/
├── icons/
└── images/
```

`atom.xml`、`rss.xml` 及其 `.xsl` 样式表仅在启用 RSS 时才会生成。

`sitemap.xml`、`robots.txt` 以及 `llms.txt` 的生成与 RSS 是否启用无关。

## 本地开发

支持热重载：

```sh
bun run dev
```

然后打开：

```txt
http://localhost:3333/
```

编写或更新内容后，arata 的开发站点会自动向浏览器发送刷新信号。

## 部署

使用任意静态文件托管服务提供 `dist/` 目录（Cloudflare Pages、Deno Deploy、Netlify、Vercel 等均可）

完整的部署指南请参见 [deployment.md](deployment.md)。

## 测试

运行：

```sh
gleam test
```

测试套件覆盖了路由、卡片行为、订阅源、数据辅助函数、友链权重排序、aratafetch 统计信息以及其他构建/运行时的不变量。

## 项目起源

Arata 以 Gleam/Lustre SPA 的形式，复刻了 [apollo](https://github.com/not-matthias/apollo) 这个 Zola 主题的设计与功能集。

从 apollo 的模板与 SCSS 到 Lustre 视图与纯 CSS 的完整映射关系，请参见 [ROADMAP.md](ROADMAP.md)。

顺便一提，你可以在 [CHANGELOG.md](CHANGELOG.md) 中追踪最新的版本变更。

## 许可协议

本项目基于 **MIT 协议**开源，详情请参见 [LICENSE](https://github.com/yonzilch/arata/blob/main/LICENSE)。

## 致谢

感谢原始上游 [apollo](https://github.com/not-matthias/apollo) 及其最初的 fork 分支 [archie-zola](https://github.com/XXXMrG/archie-zola/)

感谢 [archie-zola](https://github.com/XXXMrG/archie-zola/) 及其最初的 fork 分支 [archie](https://github.com/athul/archie)

感谢 [archie](https://github.com/athul/archie) 及其最初的 fork 分支 [ezhil](https://github.com/vividvilla/ezhil)

感谢 [Gleam Lang](https://github.com/gleam-lang/) 与闪耀 ✨ 的社区！

Arata 的诞生离不开这些出色的仓库与项目！

---

<div align="center">
  怀着热爱 ♥️ 和您的支持 🌟 进行开发
</div>
