// Publish the same docs as plain Markdown, without a server in production.
import fs from "node:fs/promises"
import path from "node:path"
import type { Root } from "mdast"
import { toString } from "mdast-util-to-string"
import remarkGfm from "remark-gfm"
import remarkParse from "remark-parse"
import remarkStringify from "remark-stringify"
import { unified } from "unified"
import { visit } from "unist-util-visit"
import type { Plugin } from "vite"

import { omitRepositoryOnly, rewriteAppVersion, rewriteHref, slugOf, type LinkOptions } from "./src/lib/markdown-source.ts"
import { site } from "./src/lib/site.ts"

/** All downloads, keyed by their site path, for the build and dev server. */
export async function docsAssets(repoDir: string, version?: string): Promise<Map<string, string>> {
  const docsDir = path.join(repoDir, "docs")
  const assets = new Map<string, string>()
  const listed: string[] = []
  const full: string[] = [`# ${site.name} documentation`, site.description]
  await markdownAssets(repoDir, docsDir, "/docs", assets, listed, full, version)
  assets.set(
    "/llms.txt",
    [
      `# ${site.name}`,
      `> ${site.description}`,
      `Individual Markdown pages are listed below. All documentation is also available at ${site.url}/llms-full.txt.`,
      "## Documentation\n\n" + listed.join("\n"),
    ].join("\n\n") + "\n"
  )
  assets.set("/llms-full.txt", full.join("\n\n") + "\n")
  return assets
}

async function markdownAssets(
  repoDir: string,
  docsDir: string,
  basePath: string,
  assets: Map<string, string>,
  listed: string[],
  full: string[],
  version?: string
) {
  const processor = unified().use(remarkParse).use(remarkGfm).use(remarkStringify, { fences: true })
  const links: LinkOptions = { docsDir, repoDir, repoUrl: site.repo, basePath }
  const files = (await fs.readdir(docsDir, { recursive: true }))
    .filter((file) => file.endsWith(".md"))
    .sort((a, b) => {
      const key = (file: string) => file.replace(/(^|[\\/])README\.md$/, "$1")
      return key(a).localeCompare(key(b), "en")
    })
  for (const file of files) {
    const abs = path.join(docsDir, file)
    const tree = processor.parse(rewriteAppVersion(await fs.readFile(abs, "utf8"), version)) as Root
    omitRepositoryOnly(tree)
    visit(tree, (node) => {
      if (node.type !== "link" && node.type !== "definition" && node.type !== "image") return
      const href = rewriteHref(node.url, abs, links, true)
      node.url = href.startsWith("/") && !href.startsWith("//") ? new URL(href, site.url).href : href
    })
    const slug = slugOf(file)
    const pathname = basePath + (slug ? `/${slug}` : "") + ".md"
    if (assets.has(pathname)) throw new Error(`Duplicate Markdown page: ${pathname}`)
    const url = site.url + pathname
    const title = tree.children.find((node) => node.type === "heading" && node.depth === 1)
    const lead = tree.children.find((node) => node.type === "paragraph")
    const name = title ? toString(title) : slug
    const description = lead ? toString(lead).replace(/\s+/g, " ") : ""
    const source = processor.stringify(tree)
    assets.set(pathname, source)
    const label = name.replace(/[\[\]\\]/g, "\\$&")
    listed.push(`- [${label}](${url})${description ? `: ${description}` : ""}`)
    full.push(`---\n\nSource: ${url}\n\n${source.trimEnd()}`)
  }
}

export function llmsDocs(repoDir: string, version?: string): Plugin {
  return {
    name: "digisto-markdown-docs",
    applyToEnvironment: (environment) => environment.name === "client",
    async generateBundle() {
      for (const [pathname, source] of await docsAssets(repoDir, version)) {
        this.emitFile({ type: "asset", fileName: pathname.slice(1), source })
      }
    },
    configureServer(server) {
      server.middlewares.use(async (req, res, next) => {
        const pathname = req.url?.split("?", 1)[0] ?? ""
        if (pathname !== "/llms.txt" && pathname !== "/llms-full.txt" && !/^\/docs(?:\/.*)?\.md$/.test(pathname)) return next()
        try {
          const source = (await docsAssets(repoDir, version)).get(pathname)
          if (source === undefined) return next()
          res.setHeader("Content-Type", `${pathname.endsWith(".md") ? "text/markdown" : "text/plain"}; charset=utf-8`)
          res.end(source)
        } catch (error) {
          next(error)
        }
      })
    },
  }
}