import type { Locale } from "./i18n";
import snapshot from "../data/github.json";

export const githubStargazers = snapshot.stargazers;

export function formatStarCount(count: number, locale: Locale): string {
  const lang = locale === "zh" ? "zh-Hans" : locale === "zh-tw" ? "zh-Hant" : locale;
  return new Intl.NumberFormat(lang).format(count);
}
