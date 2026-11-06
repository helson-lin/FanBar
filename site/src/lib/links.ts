// Shared URLs and localized image assets. Text lives in src/lib/i18n.ts.
import type { Locale } from "./i18n";
import screenshotSnapshot from "../data/screenshots.json";
import screenshotWidths from "../data/screenshot-widths.json";

export const github = "https://github.com/helson-lin/FanBar";
export const releases = "https://github.com/helson-lin/FanBar/releases/latest";
export const contactEmail = "jarinhe@proton.me";
export const githubIssues = `${github}/issues/new/choose`;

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
  return screenshotSnapshot.images[locale];
}
