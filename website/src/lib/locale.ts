/** English only. */
export const languages = [{ id: "en", name: "English", tag: "en" }] as const

export type Language = (typeof languages)[number]["id"]

export const languageOf = (_lang: string | undefined): Language => "en"

export const tagOf = (_lang: Language) => "en"

export function langOf(_pathname: string): Language {
  return "en"
}

export function langOfMatches(_matches: { pathname: string }[]): Language {
  return "en"
}

export function stripLang(pathname: string) {
  return pathname
}

export function localePath(_lang: Language, pathname: string) {
  return pathname
}

export const localeScript = ""