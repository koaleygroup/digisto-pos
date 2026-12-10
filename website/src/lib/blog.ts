import { createServerFn } from "@tanstack/react-start"
import { staticFunctionMiddleware } from "@tanstack/start-static-server-functions"

import { loadPost, loadPosts } from "@/lib/blog.server"
import type { TocItem } from "@/lib/docs"

export interface PostSummary {
  slug: string
  title: string
  description: string
  date: string
  category: string
  cover?: string
  author: { name: string; url?: string; avatar?: string }
  minutes: number
}

export interface Post extends PostSummary {
  html: string
  toc: TocItem[]
  editUrl: string
}

export function formatDate(date: string) {
  return new Intl.DateTimeFormat("en-US", { year: "numeric", month: "short", day: "numeric", timeZone: "UTC" }).format(
    new Date(`${date}T00:00:00Z`)
  )
}

export const getPosts = createServerFn({ method: "GET" })
  .middleware([staticFunctionMiddleware])
  .handler(async () => loadPosts())

export const getPost = createServerFn({ method: "GET" })
  .middleware([staticFunctionMiddleware])
  .validator((data: { slug: string }) => data)
  .handler(async ({ data }) => (await loadPost(data.slug)) ?? null)