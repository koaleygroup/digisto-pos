# Digisto website

Unified marketing site, docs, and blog for Digisto. Modeled on the [mygo](https://github.com/egoist/mygo) pipeline (TanStack Start, Vite, Tailwind 4): one app, one design system, Markdown in the repo.

## Develop

```sh
npm install
npm run dev          # http://localhost:3000
```

Docs are read from `../docs/` (README-driven sidebar). Blog posts live in `blog/*.md`.

## Build & deploy

```sh
npm run build        # prerenders HTML into dist/client
npm run preview      # wrangler dev against the build
npm run deploy       # Cloudflare Workers (digisto.koaleygroup.dev)
```

`__APP_VERSION__` is injected at build time from the latest GitHub release (including pre-releases), with a fallback to `DIGISTO_VERSION` in `../src/config.hpp`.
