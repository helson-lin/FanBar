// Small date/meta lines under a headline. Monospace with wide tracking reads
// as a tidy tag in Latin scripts but scatters Chinese characters apart, so
// Chinese pages get plain text instead.
const latinMeta = "font-mono text-xs uppercase tracking-[0.08em]";
const plainMeta = "text-sm";

export function metaLineClass(locale: string): string {
  return locale.startsWith("zh") || locale === "ja" || locale === "ko" ? plainMeta : latinMeta;
}
