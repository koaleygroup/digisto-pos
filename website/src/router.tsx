import { createRouter } from "@tanstack/react-router"

import { routeTree } from "./routeTree.gen"

export function getRouter() {
  const notFound = typeof window === "undefined" ? undefined : window.__notFoundPath
  const page = notFound ? "/404" : undefined
  return createRouter({
    routeTree,
    scrollRestoration: true,
    defaultPreload: "intent",
    rewrite: notFound
      ? {
          input: ({ url }) => {
            if (url.pathname === notFound) url.pathname = page!
            return url
          },
          output: ({ url }) => {
            if (url.pathname === page) url.pathname = notFound
            return url
          },
        }
      : undefined,
  })
}

declare module "@tanstack/react-router" {
  interface Register {
    router: ReturnType<typeof getRouter>
  }
}