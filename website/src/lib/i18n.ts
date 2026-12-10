import * as React from "react"

import type { Language } from "@/lib/locale"

export type Choice = Language | "auto"

/** Says text; `{name}` in it is replaced by the value of that name in values. */
export function translate(_lang: Language, text: string, values?: Record<string, string | number>) {
  let s = text
  if (values) s = s.replace(/\{(\w+)\}/g, (match, name: string) => (name in values ? String(values[name]) : match))
  return s
}

export function useLanguage(): Language {
  return "en"
}

export function useNotFoundLanguage(): Language {
  return "en"
}

export function useLangParams() {
  return {} as { lang?: undefined }
}

export function useT(_language?: Language | "auto") {
  return React.useCallback((text: string, values?: Record<string, string | number>) => translate("en", text, values), [])
}