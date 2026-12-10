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
npx vite preview     # local static preview of dist/client
```

GitHub Actions (`.github/workflows/website.yml`) builds on pushes to `master`/`main` that touch `website/` or `docs/`, then publishes `dist/client` to **GitHub Pages** with CNAME `digisto.koaleygroup.dev` (`public/CNAME`).

In the repo: **Settings → Pages → Source: GitHub Actions**, then point the custom domain at Pages (A/ALIAS or CNAME as GitHub shows).

`__APP_VERSION__` is injected at build time from the latest GitHub release (including pre-releases), with a fallback to `DIGISTO_VERSION` in `../src/config.hpp`.
