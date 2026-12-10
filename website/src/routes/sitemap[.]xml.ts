import { createFileRoute } from "@tanstack/react-router"

import { loadPosts } from "@/lib/blog.server"
import { docPaths } from "@/lib/docs.server"
import { site } from "@/lib/site"

export const Route = createFileRoute("/sitemap.xml")({
  server: {
    handlers: {
      GET: async () => {
        const [docs, posts] = await Promise.all([docPaths(), loadPosts()])
        const urls = [
          "",
          "/docs",
          ...docs.filter((p) => p !== "/docs"),
          "/blog",
          ...posts.map((p) => `/blog/${p.slug}`),
        ]
        const body = urls
          .map(
            (path) =>
              `<url><loc>${site.url}${path}</loc><changefreq>${path.startsWith("/blog/") ? "monthly" : "weekly"}</changefreq></url>`,
          )
          .join("")
        const xml = `<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${body}</urlset>`
        return new Response(xml, { headers: { "Content-Type": "application/xml; charset=utf-8" } })
      },
    },
  },
})
