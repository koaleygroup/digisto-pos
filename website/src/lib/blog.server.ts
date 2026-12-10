import fs from "node:fs/promises"
import path from "node:path"
import { parse as parseYaml } from "yaml"

import type { Post, PostSummary } from "@/lib/blog"
import { renderMarkdown } from "@/lib/markdown.server"
import { site } from "@/lib/site"

const blogDir = path.resolve(process.cwd(), "blog")
const repoDir = path.resolve(process.cwd(), "..")

interface FrontMatter {
  title: string
  description: string
  date: string
  category: string
  cover?: string
  author: { name: string; github?: string }
}

const frontMatter = /^---\n([\s\S]*?)\n---\n/

async function slugs() {
  const files = await fs.readdir(blogDir).catch(() => [] as string[])
  return files.filter((f) => f.endsWith(".md")).map((f) => f.slice(0, -3))
}

async function fileOf(slug: string) {
  if (!/^[a-z0-9-]+$/.test(slug)) return undefined
  const file = path.join(blogDir, `${slug}.md`)
  if (await fs.stat(file).then((s) => s.isFile(), () => false)) return file
  return undefined
}

const cache = new Map<string, Promise<Post | undefined>>()

export function loadPost(slug: string): Promise<Post | undefined> {
  let post = cache.get(slug)
  if (!post) {
    post = render(slug)
    if (!import.meta.env.DEV) cache.set(slug, post)
  }
  return post
}

async function render(slug: string): Promise<Post | undefined> {
  const file = await fileOf(slug)
  if (!file) return undefined
  const text = await fs.readFile(file, "utf8")
  const m = frontMatter.exec(text)
  if (!m) throw new Error(`blog/${slug}.md: no front matter`)
  const meta = parseYaml(m[1]!) as FrontMatter
  for (const field of ["title", "description", "date", "category", "author"] as const) {
    if (!meta[field]) throw new Error(`blog/${slug}.md: no ${field} in its front matter`)
  }
  const body = text.slice(m[0].length)
  const page = await renderMarkdown(body, file, {
    docsDir: path.join(repoDir, "docs"),
    repoDir,
    repoUrl: site.repo,
    basePath: "/docs",
  })
  const name = path.basename(file)
  return {
    slug,
    title: meta.title,
    description: meta.description,
    date: new Date(meta.date).toISOString().slice(0, 10),
    category: meta.category,
    cover: meta.cover === undefined ? undefined : String(meta.cover),
    author: {
      name: meta.author.name,
      url: meta.author.github ? `https://github.com/${meta.author.github}` : undefined,
      avatar: meta.author.github ? `https://github.com/${meta.author.github}.png?size=96` : undefined,
    },
    minutes: readingMinutes(body),
    html: page.html,
    toc: page.toc.filter((h) => h.depth === 2),
    editUrl: `${site.repo}/edit/main/website/blog/${name}`,
  }
}

function readingMinutes(markdown: string) {
  const text = markdown.replace(/<!--[\s\S]*?-->/g, "")
  const words = text.split(/\s+/).filter(Boolean).length
  return Math.max(1, Math.round(words / 230))
}

export async function loadPosts(): Promise<PostSummary[]> {
  const posts = await Promise.all((await slugs()).map((slug) => loadPost(slug)))
  return posts
    .filter((p): p is Post => p !== undefined)
    .map(({ html: _html, toc: _toc, editUrl: _edit, ...summary }) => summary)
    .sort((a, b) => b.date.localeCompare(a.date) || a.title.localeCompare(b.title))
}