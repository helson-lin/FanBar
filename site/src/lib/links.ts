// Shared URLs and localized image assets. Text lives in src/lib/i18n.ts.
import type { Locale } from "./i18n";
import screenshotSnapshot from "../data/screenshots.json";
import screenshotWidths from "../data/screenshot-widths.json";

export const github = "https://github.com/helson-lin/FanBar";
export const releases = "https://github.com/helson-lin/FanBar/releases/latest";
const readmeFiles: Record<Locale, string> = {
  en: "README.md",
  zh: "README.zh-CN.md",
  "zh-tw": "README.zh-TW.md",
  ja: "README.ja.md",
  ru: "README.ru.md",
  fr: "README.fr.md",
  ko: "README.ko.md",
  de: "README.de.md",
};

export function readmeUrl(locale: Locale): string {
  return `${github}/blob/main/${readmeFiles[locale]}`;
}

export const contactEmail = "feedback@jarin.me";
export const authorName = "JarinHe";
export const authorSite = "https://jarin.me";
export const donate =
  "https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1";
export const githubIssues = `${github}/issues/new/choose`;

export const framechoSite = "https://getframecho.com";
export const framechoIcon = "/framecho-icon-96.webp";
const framechoLocalePaths: Record<Locale, string> = {
  en: "/en/",
  zh: "/",
  "zh-tw": "/zh-hant/",
  ja: "/ja/",
  ru: "/ru/",
  fr: "/en/",
  ko: "/en/",
  de: "/en/",
};

export function framechoUrl(locale: Locale, placement: "footer" | "download-toast"): string {
  const url = new URL(framechoLocalePaths[locale], framechoSite);
  url.searchParams.set("utm_source", "fanbar");
  url.searchParams.set("utm_medium", "site");
  url.searchParams.set("utm_campaign", "cross_promo");
  url.searchParams.set("utm_content", placement);
  return url.toString();
}

/** Media query for <source>/<link media> that picks the dark-mode capture. */
export const darkMedia = "(prefers-color-scheme: dark)";

/**
 * srcset for a screenshot: the resized copies scripts/optimize-assets.mjs
 * writes (src/data/screenshot-widths.json), then the full-size original.
 */
export function screenshotSrcSet(shot: ScreenshotKey, src: string, width: number, format: "webp" | "avif" = "webp") {
  const base = src.replace(/\.webp$/, "");
  const variants = screenshotWidths[shot].map((w) => `${base}-${w}.${format} ${w}w`);
  return [...variants, `${base}.${format} ${width}w`].join(", ");
}

export function getHeroScreenshot(locale: Locale) {
  const asset = getScreenshotAssets(locale).popover;
  const srcSets = (src: string) => ({
    avifSrcSet: screenshotSrcSet("popover", src, asset.width, "avif"),
    webpSrcSet: screenshotSrcSet("popover", src, asset.width),
    preloadSrc: `${src.replace(/\.webp$/, "")}.avif`,
  });
  return {
    ...asset,
    ...srcSets(asset.src),
    dark: srcSets(asset.dark.src),
    sizes: "(max-width: 639px) 300px, (max-width: 1023px) 360px, 410px",
  };
}

export const highlightKeys = [
  "status",
  "icons",
  "widget",
  "live",
  "resources",
  "modes",
  "curves",
  "source",
  "alerts",
  "automation",
  "log",
  "safe",
  "language",
] as const;

export type HighlightKey = (typeof highlightKeys)[number];

export const highlightIcons = {
  status: "activity",
  icons: "fan",
  widget: "layoutGrid",
  live: "activityChart",
  resources: "gauge",
  modes: "slidersHorizontal",
  curves: "waypoints",
  source: "thermometer",
  alerts: "bellRing",
  automation: "terminal",
  log: "fileSpreadsheet",
  safe: "shieldCheck",
  language: "languages",
} as const satisfies Record<HighlightKey, string>;

export const screenshotKeys = ["popover", "cooling", "menubar"] as const;

export type ScreenshotKey = (typeof screenshotKeys)[number];

export interface ScreenshotAsset {
  src: string;
  width: number;
  height: number;
  /** The same screen captured in dark mode, at the same size. */
  dark: { src: string };
}

export function getScreenshotAssets(locale: Locale): Record<ScreenshotKey, ScreenshotAsset> {
  // The German README also uses the English captures.
  return screenshotSnapshot.images[locale === "de" ? "en" : locale];
}
