// The docs of the repository (../docs), read and rendered on the server. The
// site is prerendered, so this runs at build time only.

import fs from "node:fs/promises"
import path from "node:path"
import type { List, Root } from "mdast"
import { toString } from "mdast-util-to-string"
import remarkParse from "remark-parse"
import { unified } from "unified"

import type { Doc, NavItem, NavSection, SearchEntry } from "@/lib/docs"
import { renderMarkdown, slugOf, type RenderedMarkdown } from "@/lib/markdown.server"
import { rewriteAppVersion } from "@/lib/markdown-source"
import { site } from "@/lib/site"

// Vite runs in website/, next to the repository's docs.
const repoDir = path.resolve(process.cwd(), "..")
const docsDir = path.join(repoDir, "docs")

/** The files a page may be: x.md, else x/README.md. */
function filesOf(slug: string) {
  if (slug === "") return ["README.md"]
  if (!/^[a-z0-9-]+(\/[a-z0-9-]+)*$/.test(slug)) return []
  return [`${slug}.md`, `${slug}/README.md`]
}

async function fileOf(slug: string) {
  for (const file of filesOf(slug)) {
    if (await fs.stat(path.join(docsDir, file)).then((s) => s.isFile(), () => false)) return file
  }
  return undefined
}

// Pages are rendered once per build; in development, on every request.
const cache = new Map<string, Promise<RenderedMarkdown | undefined>>()

function render(slug: string) {
  let page = cache.get(slug)
  if (!page) {
    page = fileOf(slug).then((file) => {
      if (!file) return undefined
      const abs = path.join(docsDir, file)
      return fs.readFile(abs, "utf8").then(
        (text) => renderMarkdown(rewriteAppVersion(text, __APP_VERSION__), abs, { docsDir, repoDir, repoUrl: site.repo, basePath: "/docs" }),
        () => undefined
      )
    })
    if (!import.meta.env.DEV) cache.set(slug, page)
  }
  return page
}

/**
 * The sidebar: the lists of README.md, in their order, under their headings,
 * then the pages it leaves out, under "More".
 */
export async function loadNav(): Promise<NavSection[]> {
  const readme = await fs.readFile(path.join(docsDir, "README.md"), "utf8")
  const parsed = unified().use(remarkParse).parse(readme) as Root
  const sections: NavSection[] = [{ title: "Overview", items: [{ slug: "", title: "Introduction" }] }]
  let heading = ""
  for (const node of parsed.children) {
    if (node.type === "heading" && node.depth === 2) heading = toString(node)
    if (node.type !== "list" || !heading) continue
    const items = navItems(node)
    if (items.length) sections.push({ title: heading, items })
  }

  const listed = new Set(sections.flatMap((s) => s.items.map((i) => i.slug)))
  const files = (await fs.readdir(docsDir, { recursive: true })).filter((f) => f.endsWith(".md")).sort()
  const rest: NavItem[] = []
  for (const file of files) {
    const slug = slugOf(file)
    if (listed.has(slug)) continue
    const page = await render(slug)
    rest.push({ slug, title: page?.title || slug })
  }
  if (rest.length) sections.push({ title: "More", items: rest })
  return sections
}

function navItems(list: List): NavItem[] {
  return list.children.flatMap((item): NavItem[] => {
    const paragraph = item.children[0]
    if (paragraph?.type !== "paragraph") return []
    const [first, ...rest] = paragraph.children
    if (first?.type !== "link" || !first.url.endsWith(".md") || /^[a-z]+:/.test(first.url)) return []
    const description = sentence(rest.map((n) => toString(n)).join(""))
    return [{ slug: slugOf(first.url), title: toString(first), description }]
  })
}

/** ": install the AppImage, then …" → "Install the AppImage, then …". */
function sentence(text: string) {
  const s = text.replace(/^[\s:]+/, "").replace(/\s+/g, " ").trim()
  return s.charAt(0).toUpperCase() + s.slice(1)
}

export async function loadDoc(slug: string): Promise<Doc | undefined> {
  const [page, nav, file] = await Promise.all([render(slug), loadNav(), fileOf(slug)])
  if (!page || !file) return undefined
  const order = nav.flatMap((s) => s.items).filter((i) => i.slug !== undefined)
  const index = order.findIndex((i) => i.slug === slug)
  const item = order[index]
  const link = (i: NavItem | undefined) => (i?.slug === undefined ? undefined : { slug: i.slug, title: i.title })
  return {
    slug,
    title: page.title,
    description: item?.description || page.lead,
    summary: item?.description,
    section: nav.find((s) => item && s.items.includes(item))?.title,
    html: page.html,
    toc: page.toc,
    prev: index > 0 ? link(order[index - 1]) : undefined,
    next: index >= 0 ? link(order[index + 1]) : undefined,
    markdown: `/docs${slug ? `/${slug}` : ""}.md`,
    editUrl: `${site.repo}/edit/main/docs/${file}`,
  }
}

/** Every heading of every page, with its text, for the search of the site. */
export async function loadSearchIndex(): Promise<SearchEntry[]> {
  const nav = await loadNav()
  const entries: SearchEntry[] = []
  for (const item of nav.flatMap((s) => s.items)) {
    if (item.slug === undefined) continue
    const page = await render(item.slug)
    if (!page) continue
    for (const section of page.sections) {
      entries.push({ slug: item.slug, page: page.title, id: section.id, heading: section.heading, text: section.text })
    }
  }
  return entries
}

/** The path of every page of the docs, for the sitemap. */
export async function docPaths(): Promise<string[]> {
  const files = (await fs.readdir(docsDir, { recursive: true })).filter((f) => f.endsWith(".md")).sort()
  return files.map((file) => {
    const slug = slugOf(file)
    return slug ? `/docs/${slug}` : "/docs"
  })
}
