// llms-full.txt: the full English site content in one plain-text file, for
// agents that want everything in a single fetch. Built from the same sources
// as the site (public/*.md, the blog collection, release notes), so it never
// drifts from the pages it summarizes.

import type { APIRoute } from "astro";
import { getCollection } from "astro:content";
import { guideMarkdown } from "@/lib/guide";
import { getReleases, releasePath } from "@/lib/releases";
import { siteUrl } from "@/lib/seo";

export const prerender = true;

const RELEASE_LIMIT = 5;

// Markdown twins of the English pages, in reading order.
const pages = [
  { path: "index.md", url: `${siteUrl}/` },
  { path: "is-fanbar-safe.md", url: `${siteUrl}/is-fanbar-safe` },
  { path: "compatibility.md", url: `${siteUrl}/compatibility` },
  { path: "compare/macs-fan-control.md", url: `${siteUrl}/compare/macs-fan-control` },
  { path: "api.md", url: `${siteUrl}/api` },
];

const publicFiles = import.meta.glob<string>(["../../public/**/*.md", "../../public/llms.txt"], {
  query: "?raw",
  import: "default",
  eager: true,
});

const readPublic = (path: string) => {
  const text = publicFiles[`../../public/${path}`];
  if (text === undefined) throw new Error(`llms-full.txt: missing public/${path}`);
  return text.trim();
};

// Push every heading one level down so each document nests under its section heading.
const demote = (markdown: string) => {
  let inFence = false;
  return markdown
    .split("\n")
    .map((line) => {
      if (line.startsWith("```")) inFence = !inFence;
      return !inFence && /^#{1,5} /.test(line) ? `#${line}` : line;
    })
    .join("\n");
};

// Release notes end with a "Support" (donation) section; it repeats on every
// release and tells an agent nothing about the product, so drop it here only.
const stripSupport = (markdown: string) => {
  const lines = markdown.split("\n");
  const kept: string[] = [];
  let skipLevel = 0;
  for (const line of lines) {
    const heading = /^(#{1,6}) +(.*?)\s*$/.exec(line);
    if (heading) {
      const level = heading[1].length;
      if (skipLevel && level <= skipLevel) skipLevel = 0;
      if (!skipLevel && /^support$/i.test(heading[2])) {
        skipLevel = level;
        continue;
      }
    }
    if (!skipLevel) kept.push(line);
  }
  return kept.join("\n").trim();
};

const section = (title: string, url: string, body: string) =>
  `## ${title}\n\nSource: ${url}\n\n${demote(body)}`;

export const GET: APIRoute = async () => {
  // The llms.txt summary (everything before its link lists) opens this file.
  const llms = readPublic("llms.txt");
  const intro = llms.slice(0, llms.indexOf("\n## ")).trim();

  const pageSections = pages.map(({ path, url }) => {
    const markdown = readPublic(path);
    const [first, ...rest] = markdown.split("\n");
    const title = first.replace(/^#\s+/, "");
    return section(title, url, rest.join("\n").trim());
  });

  const [guideFirst, ...guideRest] = guideMarkdown("en").trim().split("\n");
  pageSections.splice(
    1,
    0,
    section(guideFirst.replace(/^#\s+/, ""), `${siteUrl}/guide`, guideRest.join("\n").trim()),
  );

  const posts = (await getCollection("blog")).sort((a, b) => b.data.publishedOn.localeCompare(a.data.publishedOn));
  const postSections = posts.map((post) =>
    section(
      post.data.title,
      `${siteUrl}/blog/${post.id}`,
      `Published ${post.data.publishedOn}, updated ${post.data.updatedOn}.\n\n**Short answer:** ${post.data.answer}\n\n${(post.body ?? "").trim()}`,
    ),
  );

  const releases = (await getReleases("en")).slice(0, RELEASE_LIMIT);
  const releaseSections = releases.map((release) =>
    section(
      `FanBar ${release.data.version} release notes`,
      `${siteUrl}${releasePath("en", release.data.version)}`,
      `Released ${release.data.publishedAt.slice(0, 10)}.\n\n${stripSupport(release.body ?? "")}`,
    ),
  );

  const divider = "\n\n---\n\n";
  const group = (heading: string, sections: string[]) => `# ${heading}\n\n${sections.join(divider)}`;

  const body = [
    `${intro}\n\nThis file contains the full English text of the FanBar website: product facts, safety, compatibility, the Macs Fan Control comparison, the API guide, every blog post, and the ${RELEASE_LIMIT} most recent release notes. For the index of links, including other languages, see ${siteUrl}/llms.txt. Older release notes: ${siteUrl}/releases.`,
    group("Product and documentation", pageSections),
    group("Guides", postSections),
    group("Recent releases", releaseSections),
  ].join(divider);

  return new Response(`${body}\n`, {
    headers: { "Content-Type": "text/plain; charset=utf-8" },
  });
};
