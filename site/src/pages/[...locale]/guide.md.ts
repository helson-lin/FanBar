import type { APIRoute } from "astro";
import { guideMarkdown } from "@/lib/guide";
import { locales, type Locale } from "@/lib/i18n";

export const prerender = true;

export function getStaticPaths() {
  return locales.map((locale) => ({
    params: { locale: locale === "en" ? undefined : locale },
    props: { locale },
  }));
}

export const GET: APIRoute = ({ props }) =>
  new Response(guideMarkdown(props.locale as Locale), {
    headers: { "Content-Type": "text/markdown; charset=utf-8" },
  });
