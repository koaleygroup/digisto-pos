---
name: unified-site-docs-blog
description: >-
  Build or extend a single prerendered website where the marketing homepage, the docs, and the blog all come from
  one codebase, one design system, and one Markdown renderer, with docs and posts living as plain .md files in the
  project repository. Modeled on the egoist/mygo website (TanStack Start, Vite, Tailwind 4, shadcn, Shiki, Cloudflare).
  Make sure to use this skill whenever the user wants a docs site, a blog, or a project website for MantisBase or any
  open-source project, wants docs and blog to look consistent with the homepage, wants docs rendered from the repo's
  Markdown, a sidebar built from a README, a table of contents, command-palette docs search, an RSS feed, llms.txt,
  a bilingual docs site, or asks to merge a separate docs site (Doxygen, mdBook, Docusaurus, static HTML) and a
  separate blog into the main site, even if they never say "pipeline".
---

# Unified site, docs and blog pipeline

One app renders everything: homepage, docs, blog, plus machine-readable outputs. The content stays as Markdown in
the repository, so GitHub, the website, `.md` downloads and `llms.txt` all show the same words.

The reference implementation is `github.com/egoist/mygo`, directory `website/` (about 9k lines). Everything here
is distilled from it, plus fixes for the gaps found when reviewing it (marked **Improvement over mygo**).

## 1. Confirm decisions first (ask at most one question per turn, and only about what is unknown)

| Decision | Default | Notes |
|---|---|---|
| Framework | TanStack Start + Vite + React 19 | Prerender-only (static). Don't swap to Next/Astro unless asked; the shared-component story is the point. |
| Host | Cloudflare Workers static assets | A static host with a `404.html` works too. Skip the Worker if no redirects/API are needed. |
| Where content lives | `docs/` and `website/blog/` in the project repo | Sibling of `website/`, so docs render on GitHub too. |
| Languages | English only | i18n is optional, see section 12. Don't add it speculatively. |
| Deploy cadence | Deploy from `main` | mygo deploys only on release tags, so docs fixes wait for a release. Pick deliberately. |
| Versions | Inject latest release at build time | See section 9 (pre-release caveat). |

If the user already has a docs site elsewhere, read its source layout before proposing a migration (section 15).

## 2. Architecture

```
repo/
├── docs/                    # Markdown, the single source of truth
│   ├── README.md            # intro page AND the sidebar definition
│   ├── getting-started.md
│   └── guides/README.md     # a directory's README is the directory's page
├── docs-<lang>/             # optional translations, same file names
├── website/
│   ├── blog/<slug>.md       # front matter + body (+ <slug>.<lang>.md)
│   ├── public/              # favicon, _headers, robots.txt, og image
│   ├── src/
│   │   ├── routes/          # __root, index, docs/route + docs/$ + docs/index, blog/index + blog/$slug
│   │   ├── components/      # ui/ (shadcn), docs/, home/, site-header, site-footer
│   │   ├── lib/             # docs.ts, docs.server.ts, blog*.ts, markdown.server.ts, markdown-source.ts, site.ts, theme.ts
│   │   └── styles.css       # design tokens + .prose-docs + .code-window (shared by every page type)
│   ├── llms.ts              # Vite plugin: .md downloads, llms.txt, llms-full.txt
│   ├── version.ts           # latest release lookup with fallback
│   ├── worker.js            # optional: redirects, API proxies
│   ├── vite.config.ts
│   └── wrangler.jsonc
```

Consistency comes from three shared things, never from copying:

1. **One stylesheet** with design tokens (`--background`, `--border`, accent color). Homepage, docs and blog all use it.
2. **One Markdown renderer** (`markdown.server.ts`). Docs and blog posts go through the same function. The homepage's
   code window reuses the same Shiki highlighter (`highlightCode`), so code looks identical everywhere.
3. **One layout** (`__root.tsx`: header, footer, theme toggle, search) wrapping every route.

## 3. Scaffold

```bash
bun create @tanstack/start website   # or copy the layout above
cd website && bun add @tanstack/react-router @tanstack/react-start @tanstack/start-static-server-functions \
  react react-dom yaml cmdk lucide-react class-variance-authority tw-animate-css @fontsource-variable/geist
bun add -d vite @vitejs/plugin-react tailwindcss @tailwindcss/vite typescript wrangler \
  unified remark-parse remark-gfm remark-rehype rehype-stringify remark-stringify \
  mdast-util-to-string hast-util-to-string unist-util-visit github-slugger shiki @types/hast @types/mdast
bunx shadcn@latest init              # then add: button dialog command sheet dropdown-menu popover kbd
```

`tsconfig.json`: `strict`, `moduleResolution: "bundler"`, `verbatimModuleSyntax`, path alias `@/* -> ./src/*`.
**Improvement over mygo**: also enable `noUncheckedIndexedAccess`.

## 4. `vite.config.ts`: prerender everything

Prerendering with `crawlLinks` finds pages reachable by links. List explicitly what no link reaches: every doc page
(so orphan pages still build), `search.json`, the RSS feed (linked only from `<head>`), `/404`.

```ts
const repo = (f: string) => new URL(`../${f}`, import.meta.url)
const docPages = fs
  .readdirSync(repo("docs"), { recursive: true, encoding: "utf8" })
  .filter((f) => f.endsWith(".md") && f !== "README.md")
  .map((f) => `/docs/${f.slice(0, -3).split(path.sep).join("/").replace(/\/README$/, "")}`)

// TanStack Start loads this config several times per build: share ONE version fetch across loads.
const cache = globalThis as { [k: symbol]: Promise<string> | undefined }
const key = Symbol.for("site.latestVersion")

export default defineConfig(async () => {
  const version = await (cache[key] ??= fetchLatestVersion({ fallback: readLocalVersion(root) }))
  return {
    define: { __APP_VERSION__: JSON.stringify(version) },
    resolve: { tsconfigPaths: true },
    plugins: [
      llmsDocs(root, version),                    // section 10
      tailwindcss(),
      tanstackStart({
        prerender: { enabled: true, crawlLinks: true, filter: ({ path }) => !path.includes("#") },
        pages: [
          ...docPages.map((path) => ({ path })),
          { path: "/docs/search.json" },
          { path: "/blog/rss.xml" },
          { path: "/sitemap.xml" },               // Improvement over mygo, section 11
          { path: "/404", prerender: { enabled: true, outputPath: "/404.html" } },
        ],
      }),
      viteReact(),
    ],
  }
})
```

Declare `declare const __APP_VERSION__: string` in `src/env.d.ts`. Order matters: `tanstackStart` before `viteReact`.

## 5. Docs content model

The README is the sidebar. No separate nav config to drift out of sync:

```md
# Project docs
Intro paragraph (becomes the meta description).

## Basics
- [Getting started](getting-started.md): install and run your first app
- [Configuration](configuration.md): every setting and its default

## Guides
- [Auth](guides/auth.md): users, tokens, OAuth
```

Rules, all implemented in `markdown-source.ts` + `docs.server.ts`:

- **slug**: `x.md` is `/docs/x`. `dir/README.md` is `/docs/dir`. Root `README.md` is `/docs`.
- **Sidebar**: each `## Heading` followed by a list becomes a section; each `- [Title](page.md): blurb` becomes an item.
  Blurbs also become the page subtitle and meta description (fall back to the first paragraph).
- **Unlisted pages** land in an auto "More" section so nothing is orphaned.
- **Prev/Next** is the flattened sidebar order.
- **Security**: validate slugs with `^[a-z0-9-]+(/[a-z0-9-]+)*$` before touching the filesystem.
- **Optional second book**: a subdirectory with its own README (mygo's `docs/ui`) gets its own sidebar. Add one only if
  the project has two distinct audiences, e.g. an embedding C++ API vs the REST API.

Core helpers (copy as is):

```ts
export function slugOf(file: string) {
  const name = file.replace(/\.md$/, "").split(path.sep).join("/")
  return name === "README" ? "" : name.replace(/\/README$/, "")
}

/** Maintainer-only blocks stay visible on GitHub and vanish from every published format. */
export function omitRepositoryOnly(tree: Root) {
  let hidden = false
  tree.children = tree.children.filter((node) => {
    if (node.type === "html") {
      const m = node.value.trim()
      if (m === "<!-- repository-only:start -->" || m === "<!-- repository-only:end -->") {
        hidden = m.endsWith("start -->")
        return false
      }
    }
    return !hidden
  })
}

/** Doc-to-doc links become site links; links to other repo files go to GitHub. */
export function rewriteHref(href: string, file: string, o: LinkOptions, markdown = false) {
  if (/^[a-z][a-z0-9+.-]*:|^\/\/|^#|^\//i.test(href)) return href
  const end = href.search(/[?#]/)
  const target = end < 0 ? href : href.slice(0, end)
  const suffix = end < 0 ? "" : href.slice(end)
  const abs = path.resolve(path.dirname(file), decodeURIComponent(target))
  const rel = path.relative(o.docsDir, abs)
  if (abs.endsWith(".md") && !rel.startsWith("..") && !path.isAbsolute(rel)) {
    const slug = slugOf(rel)
    return (o.basePath ?? "/docs") + (slug ? `/${slug}` : "") + (markdown ? ".md" : "") + suffix
  }
  const repoPath = path.relative(o.repoDir, abs).split(path.sep).join("/")
  return `${o.repoUrl}/${path.extname(abs) ? "blob" : "tree"}/main/${repoPath}${suffix}`
}
```

Authors write ordinary relative links (`[auth](../guides/auth.md#tokens)`), which work on GitHub and on the site.

## 6. The Markdown renderer (`markdown.server.ts`)

Build-time only. Pipeline:

```ts
unified()
  .use(remarkParse).use(remarkGfm)
  .use(() => omitRepositoryOnly)
  .use(() => directives)              // HTML comments to widgets, below
  .use(remarkRehype)                  // raw HTML is dropped: authors can't inject markup
  .use(() => (tree: Root) => transform(tree, out, shiki, file, links))
  .use(rehypeStringify)
```

Return `{ title, lead, html, toc, sections }`. `transform` does, in one pass over top-level nodes:

- **Title**: the first `h1` is removed from the body (the page template renders it) and recorded as `title`.
- **Anchors**: `new GithubSlugger()`; call `slugger.slug(title)` once so duplicate-heading suffixes match GitHub exactly.
  Wrap each `h2+` in `<a href="#id">` unless it already contains a link.
- **TOC**: `h2` and `h3` only. **Search sections**: text under each `h2/h3`, excluding `<pre>`.
- **Lead**: the first paragraph's text.
- **Links**: run `rewriteHref`; add `rel="noreferrer"` on external links.
- **Tables**: wrap in `<div class="table-wrap">` so wide tables scroll inside themselves.
- **Code blocks**: replace `<pre>` with a header (language label + copy button) and a Shiki body.
- **Card lists**: a list whose every item is `[Title](/docs/page): blurb` becomes a card grid. Use sparingly, on index pages.

Shiki, dual theme, one highlighter promise per process:

```ts
const themes = { light: "github-light-default", dark: "github-dark-default" } as const
highlighter ??= createHighlighter({ themes: Object.values(themes), langs: [/* only what docs use */] })
const root = shiki.codeToHast(code, { lang: known ? lang : "text", themes, defaultColor: false })
const pre = root.children[0] as Element
delete pre.properties.style      // otherwise Shiki's inline background beats your CSS
delete pre.properties.tabindex
```

```css
.shiki, .shiki span { color: var(--shiki-light); font-style: var(--shiki-light-font-style); font-weight: var(--shiki-light-font-weight); }
.dark .shiki, .dark .shiki span { color: var(--shiki-dark); font-style: var(--shiki-dark-font-style); font-weight: var(--shiki-dark-font-weight); }
```

Only load the languages the docs actually use; an unknown fence falls back to plain text rather than failing.
Line numbers: on for multi-line code, off for `sh`/`powershell`/`text` (they're commands, not source).

**Directives** are HTML comments, invisible on GitHub, so docs stay readable there:

- `<!-- viz name -->` becomes `<div data-viz="name">`, which `DocContent` swaps for a React component (charts, comparison tables).
- `<!-- preview name 400 -->` becomes an `<iframe>` in a window frame (title bar, "open in new tab" link). Use for live demos.

To emit a custom node, create an mdast node of your own type with `data: { hName, hProperties, hChildren }`;
`remark-rehype` turns it into that element. (Plain `html` nodes would be dropped.)

**Improvement over mygo**: `renderMarkdown` takes a `labels` argument (copy button text, "Open in new tab", iframe title)
so non-English builds don't ship hard-coded English aria-labels.

## 7. Routes and components

Routes (`createFileRoute`): `__root.tsx`, `index.tsx`, `docs/route.tsx` (layout, sidebar), `docs/index.tsx`, `docs/$.tsx`
(every other page, nested too), `docs/search[.]json.ts`, `blog/index.tsx`, `blog/$slug.tsx`, `blog/rss[.]xml.ts`, `404.tsx`.

**Server functions with the static middleware** are what make this fully static: results are computed during
prerender, saved as JSON, and client-side navigation fetches those files.

```ts
export const getDoc = createServerFn({ method: "GET" })
  .middleware([staticFunctionMiddleware])
  .validator((data: { slug: string }) => data)
  .handler(async ({ data }) => (await loadDoc(data.slug)) ?? null)
```

Pitfalls that cost mygo real time:

- **Unknown slugs**: return `null` from the loader and render `<NotFound />`; don't `throw notFound()`. Prerender
  renders routes as the 404 page does, not as errors. Cloudflare's `404-page` handling then serves `404.html` with status 404.
- **Docs layout** (`docs/route.tsx`) loads the nav once with `staleTime: Infinity`; child routes read it via
  `getRouteApi`. The sidebar is sticky (`top-14`) at `lg:`; below that, a "Menu" bar opens it in a `Sheet`.
- **DocContent** (client): one delegated click listener on the container handles (a) copy buttons, (b) same-origin
  links via `navigate()` so docs links are SPA navigations even though the HTML is injected. Respect
  modifier keys and `target`. `dangerouslySetInnerHTML` is safe here only because the HTML is your own build output.
- **Active TOC heading**: on scroll (rAF-throttled), the active item is the last heading whose top is above ~140px;
  at page bottom, force the last one.
- **Page template**: section label, `h1`, summary, content, prev/next grid, "Edit this page on GitHub" using
  `${repo}/edit/main/docs/<file>`.
- **Head**: per-page `title`, `description`, `og:*`, and `<link rel="alternate" type="text/markdown" href="/docs/x.md">`
  plus `<link rel="describedby" href="/llms.txt">`.

Theme without flash: an inline script in `<head>` toggles `.dark` before paint from `localStorage` or
`prefers-color-scheme`; the toggle disables transitions for one frame while switching. `<html suppressHydrationWarning>`.

## 8. Blog

One file per post: `website/blog/<slug>.md`.

```md
---
title: "MantisBase: Are We macOS Ready Yet?"
description: One sentence shown under the title and used for meta/RSS.
date: "2026-12-04"          # QUOTE IT: YAML parses a bare 2026-12-04 as a Date object
category: Release
author: { name: Allan Koech, github: allankoechke }   # github login gives the avatar
cover: M                    # optional: a few characters set large as a generated cover
---
Body in the same Markdown as the docs: same renderer, same code blocks, same directives.
```

`blog.server.ts`: read files, regex-match front matter (`/^---\n([\s\S]*?)\n---\n/`), parse with `yaml`, **throw at
build time** if `title/description/date/category/author` is missing, normalize the date with
`new Date(meta.date).toISOString().slice(0, 10)`, compute reading time (about 230 words/min; code counts as prose),
list newest first. Relative links to `../../docs/*.md` resolve to site docs pages via the same `rewriteHref`.

RSS 2.0 as a prerendered route handler (`server.handlers.GET` returning `application/rss+xml`): escape `& < > "`,
`<guid isPermaLink="true">`, `atom:link rel="self"`, `pubDate` as UTC. Link it from every blog page's `<head>`.

## 9. Version injection

The site shows the current release in install commands, the hero, and docs snippets. Do it at build time:

1. `GET https://api.github.com/repos/<owner>/<repo>/releases/latest` (use `GITHUB_TOKEN` if present, 5 s timeout).
2. Fallback: request `https://github.com/<owner>/<repo>/releases/latest` with `redirect: "manual"`, parse the tag from `Location`.
3. Fallback: read the version constant from the repo source. If that also fails, **fail the build** (never ship a blank version).

Docs can pin a version in a command (`.../cmd/tool@v0.0.0`); a build step rewrites the pinned semver with a regex
(`rewriteCliVersion`) so docs never go stale.

**Caveat for projects that ship pre-releases** (e.g. `v0.4.7-rc.1`, `v0.4.5-dev.2`): `/releases/latest` ignores
pre-releases. Decide whether the site advertises "latest stable" or "latest including pre-release", and if the latter, list
`/releases?per_page=1` instead. Accept `-rc.N`/`-dev.N` suffixes in the semver regex.

## 10. Machine-readable outputs (`llms.ts`, a Vite plugin)

From the same Markdown, emit at build time (`generateBundle` + `this.emitFile`), and serve the same files from a
dev-server middleware so dev matches production:

- `/docs/<slug>.md` for each page (links rewritten to absolute site URLs, repository-only blocks removed),
- `/llms.txt`: title, one-line description, then `- [Page title](url): lead paragraph` per page,
- `/llms-full.txt`: every page concatenated with `Source: <url>` separators.

Use `remark-stringify` with `fences: true` to re-emit Markdown from the parsed tree after rewriting link/definition/image URLs.
Serve `.md` as `text/markdown; charset=utf-8` via `public/_headers`.

## 11. Search, SEO and sharing

**Search**: `docs/search.json` is a prerendered array of `{ slug, page, id, heading, text }`, one per h2/h3 section.
Fetch it lazily the first time the dialog opens (also on button `pointerenter`). Open with `⌘K`/`Ctrl K` and `/`
(ignore when typing in inputs). Rank: heading startsWith 12, heading includes 8, page title 3, body 1; require every
term; add 2 for top-of-page entries; cap at 40; highlight matches with `<mark>`. Build the dialog from shadcn `Command`.
Upgrade to Pagefind or MiniSearch only when `search.json` gets large or typo tolerance matters.

**Improvement over mygo** (it had none of these; add them from day one):

- `<link rel="canonical">` on every page, absolute URL on the production origin.
- `hreflang` alternates (and `x-default`) if there is more than one language. Pages that fall back to English in a
  translated tree should canonicalize to the English URL.
- `sitemap.xml`, generated from the same page list the prerenderer uses, as a prerendered route handler.
- `public/robots.txt` pointing at the sitemap. If any page is internal (benchmarks scratch pages), `noindex` it.
- `og:image` (1200x630 default, per-post cover optional), `twitter:card=summary_large_image`, `og:url`.
- Optional JSON-LD `BlogPosting` on posts.

## 12. Optional: i18n

Only when the user wants it. mygo's approach:

- Routes under `src/routes/{-$lang}/...`; the optional segment is `zh` (or none). `beforeLoad` throws `notFound` for any other value.
- UI strings written in English in components, translated through `useT()` against a `Record<string,string>` dictionary
  (`zh.ts`); untranslated strings stay English. Docs translations in `docs-zh/` with identical filenames; missing pages
  fall back to English with links kept under `/zh`.
- Prerender `/zh` explicitly (nothing links to it). Language switch and a pre-paint script that redirects first-time visitors
  whose browser prefers the language; an explicit "English" choice in `localStorage` wins.
- The 404 page is one English HTML for all languages (a translated one would mismatch on hydration).

## 13. Hosting (Cloudflare Workers static assets)

`wrangler.jsonc`:

```jsonc
{
  "name": "site", "main": "./worker.js", "compatibility_date": "2026-09-01",
  "preview_urls": true,
  "routes": [{ "pattern": "example.com", "custom_domain": true }],
  "assets": {
    "directory": "./dist/client", "binding": "ASSETS",
    "run_worker_first": true,                    // so redirects beat static files
    "html_handling": "drop-trailing-slash",
    "not_found_handling": "404-page"
  },
  "observability": { "enabled": true }
}
```

`worker.js` stays tiny: redirect old hostnames with a 308 that preserves path and query, optionally serve a cached API
proxy, then `env.ASSETS.fetch(request)`. Test redirects (path, query, `http://`) in `worker.test.js`.

If proxying files from another repo (mygo's `/showcase`): cache in `caches.default` keyed by pathname only, keep a
long-lived "last good" copy for when GitHub fails, allow only `https://` URLs and a filename regex, and serve user
SVGs with `Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; sandbox` plus `nosniff`.

`public/_headers`:

```
/docs/*.md
  Content-Type: text/markdown; charset=utf-8
/llms.txt
  Content-Type: text/plain; charset=utf-8
```

(Add the same rule per language prefix. Don't rely on extension sniffing.) Hash large immutable assets and give them
`Cache-Control: public, max-age=31536000, immutable`.

**Embedded live demos** (WASM, etc.): compile in a Vite plugin, gzip, content-hash the file name, and fail the build if
one asset exceeds the host's per-file limit (Cloudflare: 25 MiB). Only add this if the project can run in the browser.

## 14. Quality gates (add before calling it done)

mygo's CI runs `bun run build`, `bun run test`, `bun run typecheck`. Keep those, and add what it lacked:

1. **Unit tests with fixtures** for `slugOf`, `rewriteHref` (relative, nested, `#anchor`, non-md files, URL-encoded),
   `omitRepositoryOnly`, `navItems` (list with and without links), and the card-list detector. These regex-heavy
   functions break silently when a README format changes.
2. **Broken-link check** on the prerendered `dist/client` (crawl internal hrefs and `#fragments`; fail on 404s).
3. **Docs build fails loudly**: missing front matter, duplicate `.md` output paths, a directive naming a missing demo.
4. **Accessibility**: `prefers-reduced-motion` for any custom animation; icon-only buttons need `aria-label`; decorative
   images `alt=""`; test keyboard flow through search, sidebar sheet and copy buttons.
5. **Dev ergonomics**: pages are cached in prod and re-rendered per request in dev; make sure `loadNav` doesn't render
   every unlisted page on each dev request (cache titles by file mtime).
6. Lighthouse on `/`, one docs page, one post.

## 15. Applying this to MantisBase

What is known about the project (verify against the repo before relying on it): open-source self-hostable BaaS in
C++20, repo `github.com/allankoechke/mantisbase`, site `mantisbase.com`, docs currently at `docs.mantisbase.com`
(static pages such as `docs_python.html`), and blog posts currently published on `codeart.co.ke`. Releases include
`-dev.N` and `-rc.N` pre-releases. Bindings and surfaces: C++ embedding, Python (`pip install mantisbase`), embedded
JS scripting (Duktape, ES5), REST API.

Recommended mapping:

- **Content**: `docs/` in the MantisBase repo (README-driven sidebar). Suggested sections: Getting started, Concepts
  (collections, auth, rules), REST API, Embedding in C++, Python, JavaScript scripting, Deployment, Releases.
- **Shiki languages**: `cpp`, `c`, `cmake`, `python`, `js`, `ts`, `json`, `sh`, `powershell`, `yaml`, `sql`, `dockerfile`, `ini`.
  Note `js` fences for Duktape snippets should state the ES5 constraint in prose.
- **Language switcher inside docs**: the same feature in C++/Python/JS is common. Add a `<!-- tabs -->` directive (or
  consecutive fences with a shared title) that renders as tabs and remembers the choice in `localStorage`; keep a
  plain stacked fallback on GitHub.
- **Install snippets per OS** (Linux needs `libpq-dev`/`uuid-dev`; Windows x86_64; macOS Intel and Apple Silicon): render
  as a `viz`/tabs component fed by the injected version so file names like `mantisbase_v<version>-linux-cpp-dev.zip` never go stale.
- **Pre-release policy**: pick stable vs pre-release for `__APP_VERSION__` (section 9) and show a small "pre-release" badge
  when the displayed version has a suffix.
- **API reference**: if C++ API docs come from Doxygen, keep generating them in CI and link out (`/api/`), or emit
  Markdown from Doxygen XML into `docs/reference/` so it gets the same chrome and search. Prefer the second only when
  the reference is a core part of the docs.
- **Blog migration**: copy MantisBase posts from `codeart.co.ke` into `website/blog/*.md` with their original dates,
  and add a canonical pointing at the new URL (or from the old posts to the new ones) so search ranking transfers.
  Cross-post teasers back on codeart.co.ke if desired.
- **Redirects**: in `worker.js`, 308 `docs.mantisbase.com/*` to `mantisbase.com/docs/*`. Old filenames (`docs_python.html`)
  need an explicit map to the new slugs; test every entry.
- **Homepage**: reuse `CodeWindow` with a real quick-start (route in C++ and Python side by side), version-aware install
  command, and links into docs cards. Keep stats (binary size, startup, memory) in a small typed array, and only claim numbers you can reproduce.
- **Hosting**: Cloudflare is the default; if the project is already on another static host, keep the same build output
  (`dist/client`, `404.html`) and move redirects to that host's config.

## 16. Build order (do these in sequence, verifying each step)

1. Scaffold the app, theme script, header/footer, shadcn primitives; ship a styled homepage.
2. Docs: `markdown-source.ts`, `markdown.server.ts`, `docs.server.ts`, routes, sidebar, TOC, prev/next. Build and click through.
3. Blog: loader with validation, index, post page, RSS.
4. Search dialog and `search.json`.
5. `llms.ts` outputs and `.md` downloads.
6. Version injection and docs-version rewriting.
7. SEO set from section 11, `_headers`, 404, worker redirects.
8. Tests and CI (section 14), then deploy cadence (section 1).

After each step run `bun run build` and open `dist/client` with `wrangler dev`; a green typecheck alone doesn't prove
the prerender found every page.

## Common failure modes

- Blank or duplicated anchors: forgot to `slugger.slug(title)` before the headings, so suffixes drift from GitHub's.
- Code blocks with the wrong background: Shiki's inline `style` wasn't deleted.
- Docs link 404s on the site but works on GitHub: target file isn't under `docsDir`, so it was routed to GitHub, or the slug regex rejected it.
- Prerender misses a page: nothing links to it and it wasn't in `pages`.
- Blog date shows a day early: parse with `new Date(...)` then slice the ISO string, and quote dates in front matter.
- Version flaps between environments: the config's version fetch wasn't memoized on `globalThis`.
- Hydration mismatch on the 404 page or language-dependent text: render one language in the prerendered HTML and switch after hydrate.