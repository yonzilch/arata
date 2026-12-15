+++
title = "Put HTML Back in the Content Tree"
date = "2026-12-15"
description = "Arata v2 introduces Raw HTML Pages: Markdown remains the default, HTML becomes a legitimate first-class page source, and optional Site Chrome lets standalone pages reconnect to the site."
tags = ["arata", "raw-html"]
+++

# Put HTML Back in the Content Tree

Ask an AI model to build a campaign landing page. Within seconds, it returns a complete HTML document: structure, styling, animation, everything in place.

Then comes the awkward question: **where does it live?**

Force it into a blog layout and the design breaks immediately. Break it into shortcodes and partials, and the page the model produced disappears into the machinery of the generator. Drop it into `static/`, and perhaps it gets a URL—but no route ownership, no place in the sitemap, and no meaningful relationship to the rest of the site. It becomes an orphaned enclave outside the publication’s actual geography.

The page is fine. The system simply does not know where to put it.

That is the problem Arata v2 is designed to solve.

## Creating content is easy. Placing it is the hard part.

Modern tools are remarkably good at producing content. Markdown can be written directly. Entire HTML pages can be generated in one pass. The missing piece is not generation; it is **placement**—where content belongs, which logical neighborhood it lives in, what URL it owns, and what happens when two sources claim the same place.

Many systems mistake editing for content management. But editing is only an input method. Organization is the core semantics. Until a system can answer where something belongs, who owns its route, and how it is published, even the strongest editor is only a pleasant front end.

Traditional CMSs answered these questions with an admin interface, a database, and dynamic rendering. That was a historically understandable implementation, not the essence of the problem. The underlying needs were online editing, dynamic storage, dynamic rendering, and online administration. Over time, those implementation choices became mistaken for the concept itself.

Today, source material may be Markdown or AI-generated HTML. The destination is still a static site. What matters is no longer whether content passes through a control panel. What matters is:

> organization, ownership, determinism, publication

In other words, “managing content” can be redefined as the ability to organize content and administer pages. Done well, that ability can be extremely thin. It does not require a database, a login system, or a template empire. Arata instead uses one filesystem-routing model to manage both Markdown pages and Raw HTML pages.

## Decide who owns the route before deciding how to render it

In Arata, `content/pages/` is more than a folder. It is a page graph.

```txt
content/pages/
├── home.md             → /
├── about.md            → /about
└── demo/
    └── index.html      → /demo
```

Every `.html` file under that tree is a first-class page. It needs no frontmatter, it is not forced through a layout, and apart from the optional Site Chrome bootstrap described below, it is published as authored. Its path determines its route.

That ordering matters. Page administration comes before rendering mechanics: first establish who owns a route, then decide how that route is produced. If two sources claim the same route, collide with a Markdown page, use a reserved prefix, or try to replace the homepage, the build fails and names the offending files.

The result is a site whose addresses have clear owners. There is no mystery about why one page suddenly uses a different layout, or why an HTML file was treated merely as a static asset. The route is known before rendering begins.

## Three page sources, three degrees of freedom

Under that unified routing model, Arata has three kinds of pages:

| Page source | Role | Best suited for |
| --- | --- | --- |
| Markdown pages | The default mode | Articles and documentation—lightweight and stable |
| Raw HTML pages | The advanced mode | Landing pages, demos, and experiments—maximum page-level freedom |
| SPA enhancement | An on-demand capability | Search, themes, and interactive components—precise client-side control |

The mental model can be stated in one sentence:

> Markdown is not the primitive mode; it is the default mode. Raw HTML is not an escape hatch; it is the advanced mode. The SPA is not the universal paradigm; it is an enhancement capability.

This serves three audiences at once:

- **Ordinary authors** can keep writing Markdown. A home page and an about page are enough to begin.
- **Advanced authors** can receive or hand-write HTML and control the page directly, without fighting a template system.
- **AI-assisted authors** can generate a complete HTML page and place it directly in the content tree—no need to decompose it into templates, rewrite it as shortcodes, or reassemble it from layouts.

The third case is especially important. AI systems are exceptionally good at producing single-page HTML, while many static generators are much better at administering Markdown than at giving a generated page a legitimate home. Arata v2 defines a placement model for those generated artifacts.

## Site Chrome: connect by invitation, not by force

Freedom does not have to mean exile. Arata does not wrap every raw page in a shell. Instead, it provides a deliberately small, explicit, optional host capability that a page can accept.

If an author wants the page to participate in the site, they add one mount point anywhere in the HTML:

```html
<div data-arata-site-chrome></div>
```

During the build, Arata detects that mount point and injects a small boot script. At runtime, the script finds the mount, loads the site manifest, and mounts the brand, navigation menu, and theme toggle into it.

This is not an iframe. It is not template inheritance. It is a site-level DOM contract—an opt-in page-shell bridge through which a Raw HTML page actively receives Arata rather than being forcibly wrapped by it.

The governing principle is simple:

> Default to continuity. Allow autonomy. Never let visitors lose the site.

A visitor should not need to know whether they are inside an SPA-rendered region or on a standalone HTML page. They should know that they are still in the same site, how to return to its main navigation, and where they are. If the mount point is removed, the page becomes a fully independent exception—not because the system broke, but because the author deliberately chose autonomy.

You can see the mechanism at [`/demo`](/demo). That page is genuine raw HTML with its own inline CSS and JavaScript. The navigation at the top is there because the page explicitly accepted the Site Chrome mount.

## Sophistication comes from coherence, not feature count

The implementation remains intentionally thin: discovery and validation of another page source, emission to deterministic files, and a small boot script. No admin panel. No database. No login system. No dynamic template hierarchy.

That restraint is the point. A sophisticated system should feel almost obvious from the outside. Its routing rules should be few. Its exceptions should be intelligible. A visitor should never have to wonder why a page suddenly escaped the site’s identity, or why an HTML document was demoted to an unclassified static file.

Arata has therefore grown beyond a blog theme into a **static-first page system**: Markdown pages provide the stable mainline, Raw HTML pages provide legitimate page-level escape, and optional Site Chrome preserves site continuity where authors want it.

## Conclusion: the question changed before the feature list did

The significance of this change is not simply that Arata gained another bullet on a feature checklist. Static generators have been able to copy an HTML file into an output directory for years. Feature parity was never the interesting problem.

The deeper shift is a change in the question Arata asks. The old question was: *How should Markdown be rendered elegantly?* The new question is harder and more timely: *In a world where AI can generate a complete page in seconds, how can structured content written by humans and freely formed pages produced by AI or designers share one coherent site identity?*

That is the reality Raw HTML Pages is built for. A generated landing page is no longer an orphan attached to the side of a blog, nor is it forced to masquerade as a post. It receives an address through the same route graph, appears in the same sitemap, and can choose—explicitly—whether to reconnect to the site’s navigation and theme. Human authorship keeps its stable mainline; machine-generated or handcrafted pages gain citizenship without surrendering their form.

Established generators are unlikely to make this turn casually. Their histories, ecosystems, and user expectations are built around publishing Markdown elegantly. Arata is not rejecting that foundation; it is widening the definition of what belongs in the content tree. Placement comes before rendering, ownership before decoration, and continuity without uniformity.

That is why this release matters. It does not merely make Arata a stronger static generator. It changes what Arata believes a site is made of.

> Markdown by default. Raw HTML when needed. Modern page capabilities when it matters.

### Further reading

- [Configuration guide: Raw HTML pages](/posts/configuration) — the operational reference: discovery, route derivation, conflict rules, Site Chrome, and hosting requirements.
- [`/demo`](/demo) — a living specimen on this site: a standalone HTML document that chooses to reconnect through the Site Chrome mount.
- [Shortcode reference](/posts/shortcodes) — the Markdown-native counterpart for embeds inside structured content.
