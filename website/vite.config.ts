import fs from "node:fs"
import path from "node:path"
import tailwindcss from "@tailwindcss/vite"
import { tanstackStart } from "@tanstack/react-start/plugin/vite"
import viteReact from "@vitejs/plugin-react"
import { defineConfig, type UserConfig } from "vite"
import { llmsDocs } from "./llms.ts"
import { fetchLatestDigistoVersion, readLocalDigistoVersion } from "./version.ts"

const root = path.resolve(import.meta.dirname, "..")
const repo = (file: string) => new URL(`../${file}`, import.meta.url)

const docPages = fs
  .readdirSync(repo("docs"), { recursive: true, encoding: "utf8" })
  .filter((file) => file.endsWith(".md") && file !== "README.md")
  .map((file) => `/docs/${file.slice(0, -3).split(path.sep).join("/").replace(/\/README$/, "")}`)

const fallbackVersion = readLocalDigistoVersion(root)
const versionCache = globalThis as { [key: symbol]: Promise<string> | undefined }
const versionCacheKey = Symbol.for("digisto.website.latestVersion")

export default defineConfig(async (): Promise<UserConfig> => {
  const version = await (versionCache[versionCacheKey] ??= fetchLatestDigistoVersion({ fallback: fallbackVersion }))
  return {
    define: {
      __APP_VERSION__: JSON.stringify(version),
    },
    resolve: { tsconfigPaths: true },
    // Force IPv4 so TanStack prerender's fetch(127.0.0.1) matches the preview listener.
    preview: { host: "127.0.0.1", open: false },
    plugins: [
      llmsDocs(root, version),
      tailwindcss(),
      tanstackStart({
        prerender: {
          enabled: true,
          crawlLinks: true,
          concurrency: 4,
          retryCount: 5,
          retryDelay: 400,
          filter: ({ path }) => !path.includes("#"),
        },
        pages: [
          ...docPages.map((path) => ({ path })),
          { path: "/docs/search.json" },
          { path: "/blog/rss.xml" },
          { path: "/sitemap.xml" },
          { path: "/404", prerender: { enabled: true, outputPath: "/404.html" } },
        ],
      }),
      viteReact(),
    ],
  }
})