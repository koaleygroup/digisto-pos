import { createFileRoute } from "@tanstack/react-router"

import { loadPosts } from "@/lib/blog.server"
import { site } from "@/lib/site"

export const Route = createFileRoute("/blog/rss.xml")({
  server: {
    handlers: {
      GET: async () => {
        const posts = await loadPosts()
        const blog = `${site.url}/blog`
        const items = posts.map((post) => {
          const url = `${site.url}/blog/${post.slug}`
          return [
            "<item>",
            `<title>${escape(post.title)}</title>`,
            `<link>${url}</link>`,
            `<guid isPermaLink="true">${url}</guid>`,
            `<description>${escape(post.description)}</description>`,
            `<category>${escape(post.category)}</category>`,
            `<pubDate>${new Date(`${post.date}T00:00:00Z`).toUTCString()}</pubDate>`,
            "</item>",
          ].join("")
        })
        const xml = [
          '<?xml version="1.0" encoding="UTF-8"?>',
          '<rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom"><channel>',
          "<title>Digisto blog</title>",
          `<link>${blog}</link>`,
          `<description>Product updates and release notes for Digisto.</description>`,
          "<language>en</language>",
          `<atom:link href="${blog}/rss.xml" rel="self" type="application/rss+xml"/>`,
          ...items,
          "</channel></rss>",
        ].join("\n")
        return new Response(xml, { headers: { "Content-Type": "application/rss+xml; charset=utf-8" } })
      },
    },
  },
})

function escape(text: string) {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
}