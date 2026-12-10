declare global {
  interface Window {
    /** Set by 404.html for hydration: the path the user requested. */
    __notFoundPath?: string
  }
}

export const notFoundScript = 'window.__notFoundPath=location.pathname'