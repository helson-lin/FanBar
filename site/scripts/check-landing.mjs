// Run after `npm run build`. Checks the actual generated download links.
import assert from "node:assert/strict";
import { access, readFile } from "node:fs/promises";

const { releases } = JSON.parse(await readFile(new URL("../src/data/releases.json", import.meta.url), "utf8"));
const latest = [...releases].sort((a, b) => b.publishedAt.localeCompare(a.publishedAt))[0];
const latestDownloadUrls = {
  universal: "https://download.getfanbar.com/latest.dmg",
  arm64: "https://download.getfanbar.com/latest-arm64.dmg",
  x86_64: "https://download.getfanbar.com/latest-x86_64.dmg",
};
const assets = Object.fromEntries(latest.assets.map((asset) => [
  asset.name.includes("arm64") ? "arm64" : asset.name.includes("x86_64") ? "x86_64" : "universal",
  asset,
]));

const sitemap = await readFile(new URL("../dist/sitemap.xml", import.meta.url), "utf8");
const product = JSON.parse(await readFile(new URL("../dist/api/product.json", import.meta.url), "utf8"));
const newLocales = {
  ko: { language: "Korean", og: "ko_KR", title: /[가-힣]/, chipLabel: "Mac 칩 선택" },
  de: { language: "German", og: "de_DE", title: /Lüfter/, chipLabel: "Mac-Chip wählen" },
};
for (const [locale, { language }] of Object.entries(newLocales)) {
  const url = `https://getfanbar.com/${locale}`;
  assert(sitemap.includes(`<loc>${url}</loc>`));
  assert.equal(product.localizedPages[locale], url);
  assert(product.languages.includes(language));
  const markdown = await readFile(new URL(`../dist/${locale}/index.md`, import.meta.url), "utf8");
  assert(markdown.includes(`/README.${locale}.md`));
}

const locales = ["en", "zh", "zh-tw", "ja", "ru", "fr", "ko", "de"];
const guidePath = (locale) => locale === "en" ? "/guide" : `/${locale}/guide`;

async function checkGuide(locale, anchors) {
  const path = guidePath(locale);
  assert(anchors.filter((link) => link.href === path).length >= 3, `${locale}: guide missing from navigation, quick start or footer`);
  const url = `https://getfanbar.com${path}`;
  assert(sitemap.includes(`<loc>${url}</loc>`));
  const html = await readFile(new URL(`../dist${path}/index.html`, import.meta.url), "utf8");
  const markdown = await readFile(new URL(`../dist${path}.md`, import.meta.url), "utf8");
  assert(html.includes(`rel="canonical" href="${url}"`));
  assert(html.includes(`type="text/markdown" href="${url}.md"`));
  for (const target of locales) {
    assert(html.includes(`href="${guidePath(target)}" hreflang=`), `${locale}: guide menu lost ${target}`);
  }
  for (const id of ["general", "display", "cooling", "alerts", "troubleshooting"]) {
    assert(html.includes(`href="#${id}"`) && html.includes(`id="${id}"`), `${locale}: missing guide section ${id}`);
  }
  const questions = [...markdown.matchAll(/^### (.+)$/gm)].map((match) => match[1]);
  assert.equal(questions.length, 12);
  for (const question of questions) assert(html.includes(question), `${locale}: missing ${question}`);
  for (const term of ["0 RPM", "CSV", "15", "30"]) assert(markdown.includes(term));
  if (locale === "zh") {
    for (const term of ["登录时启动", "手动模式持续", "显示在菜单", "温度过高时通知我", "本机能力与兼容性"]) assert(markdown.includes(term));
  }
}

for (const locale of locales) {
  const path = locale === "en" ? "index.html" : `${locale}/index.html`;
  const html = await readFile(new URL(`../dist/${path}`, import.meta.url), "utf8");
  const anchors = [...html.matchAll(/<a\b[^>]*>/g)].map(([tag]) => Object.fromEntries(
    [...tag.matchAll(/([\w-]+)="([^"]*)"/g)].map(([, name, value]) => [name, value]),
  ));
  await checkGuide(locale, anchors);
  for (const target of Object.keys(newLocales)) {
    const languageLink = anchors.find((link) => link["data-track-language"] === target && link["data-track-location"] === "nav");
    assert.equal(languageLink?.href, `/${target}`, `${locale}: missing ${target} home link`);
    assert.equal(languageLink.hreflang, target);
    assert.equal(languageLink["aria-current"], locale === target ? "true" : undefined);
    assert(html.includes(`hreflang="${target}" href="https://getfanbar.com/${target}"`));
  }
  const localized = newLocales[locale];
  if (localized) {
    assert(html.includes(`<html lang="${locale}"`));
    assert(html.includes(`rel="canonical" href="https://getfanbar.com/${locale}"`));
    assert(html.includes(`property="og:locale" content="${localized.og}"`));
    assert.match(html.match(/<h1\b[^>]*>(.*?)<\/h1>/s)?.[1] ?? "", localized.title);
    assert(html.includes(`aria-label="${localized.chipLabel}"`));
    const readme = anchors.find((link) => link["data-track-event"] === "view-source" && link["data-track-location"] === "footer");
    assert.equal(readme?.href, `https://github.com/helson-lin/FanBar/blob/main/README.${locale}.md`);
  }
  if (locale === "ko") {
    const captures = new Set(html.match(/\/screenshots\/[\w-]+-ko-[\w-]+\.(?:webp|avif)/g));
    for (const src of captures) await access(new URL(`../dist${src}`, import.meta.url));
    for (const theme of ["light", "dark"]) {
      for (const shot of ["menu", "settings-cooling", "settings-appearance"]) {
        assert(html.includes(`/screenshots/fanbar-${shot}-${theme}-ko-`), `Missing Korean ${shot} in ${theme}`);
      }
    }
  }
  const downloads = anchors.filter((anchor) => anchor["data-track-event"] === "download-dmg");
  assert.equal(downloads.length, 12, `${locale}: expected three download pickers`);
  for (const location of ["nav", "hero", "final-cta"]) {
    const links = downloads.filter((anchor) => anchor["data-track-location"] === location);
    assert.deepEqual(links.map((anchor) => anchor["data-track-architecture"]), ["universal", "arm64", "x86_64", "universal"]);
    for (const link of links) {
      const asset = assets[link["data-track-architecture"]];
      assert.equal(link.href, latestDownloadUrls[link["data-track-architecture"]]);
      assert.equal(link.download, asset.name);
      assert.equal(link["data-track-locale"], locale);
      assert.equal(link["data-track-version"], latest.version);
      assert.equal(link.target, undefined);
    }
  }
  for (const name of ["view-source", "view-release-notes", "change-language", "star-github"]) {
    assert(anchors.some((anchor) => anchor["data-track-event"] === name), `${locale}: missing ${name}`);
  }
  const starLinks = [...html.matchAll(/<a\b[^>]*data-track-event="star-github"[^>]*>(.*?)<\/a>/gs)];
  assert.equal(starLinks.length, 3);
  for (const [, content] of starLinks) {
    assert.match(content, /<svg viewBox="0 0 16 16"[^>]*aria-hidden="true">\s*<path d="M8 0C3\.58/);
  }
  for (const location of ["nav", "hero", "final-cta"]) {
    const star = anchors.find((anchor) => anchor["data-track-event"] === "star-github" && anchor["data-track-location"] === location);
    assert(star, `${locale}: missing ${location} GitHub star prompt`);
    assert.equal(star.href, "https://github.com/helson-lin/FanBar");
    assert.equal(star.target, "_blank");
  }
  const notesPath = locale === "zh" ? "/zh/releases" : "/releases";
  for (const location of ["nav", "hero", "footer"]) {
    assert(anchors.some((anchor) => anchor.href === notesPath && anchor["data-track-event"] === "view-release-notes" && anchor["data-track-location"] === location), `${locale}: missing ${location} release notes entry`);
  }
  const mail = anchors.find((anchor) => anchor["data-track-event"] === "contact-email");
  assert.equal(mail?.href, "mailto:feedback@jarin.me", `${locale}: missing feedback address`);
  assert(anchors.some((anchor) => anchor.href === "https://jarin.me"), `${locale}: missing author site`);
  const support = anchors.find((anchor) => anchor["data-track-event"] === "donate");
  assert.equal(support?.href, "https://checkout.dodopayments.com/buy/pdt_0NqThcy5f4slzzZQspCty?quantity=1", `${locale}: missing support checkout`);
  assert.match(support?.rel ?? "", /\bnofollow\b/, `${locale}: support checkout should be nofollow`);
  assert.equal(support?.["data-track-location"], "footer");
  for (const location of ["footer", "download-toast"]) {
    const framecho = anchors.find((anchor) => anchor["data-track-event"] === "visit-framecho" && anchor["data-track-location"] === location);
    assert(framecho, `${locale}: missing ${location} Framecho promo`);
    assert(framecho.href.startsWith("https://getframecho.com/"), `${locale}: unexpected Framecho URL`);
    assert(framecho.href.includes("utm_source=fanbar"), `${locale}: missing Framecho utm_source`);
    assert(framecho.href.includes("utm_medium=site"), `${locale}: missing Framecho utm_medium`);
    assert(framecho.href.includes(`utm_content=${location}`), `${locale}: missing Framecho utm_content=${location}`);
    assert.equal(framecho["data-track-locale"], locale);
    assert.equal(framecho.target, "_blank");
  }
  assert(html.includes('data-track-view="framecho"'), `${locale}: missing Framecho footer impression marker`);
  assert(html.includes("data-download-toast"), `${locale}: missing post-download Framecho toast`);
  assert(!html.includes("jarinhe@proton.me"), `${locale}: old feedback address still present`);
  assert(html.includes('data-track-view="footer"'), `${locale}: missing footer impression marker`);
  assert(html.includes('data-domains="getfanbar.com,www.getfanbar.com"'));
  assert(!html.includes("data-umami-event"), "Avoid duplicate automatic and manual events");
  console.log(`${locale}: direct DMGs, architecture choices, and event metadata passed (${latest.version}).`);
}

for (const locale of ["en", "zh"]) {
  const prefix = locale === "zh" ? "zh/" : "";
  const index = await readFile(new URL(`../dist/${prefix}releases/index.html`, import.meta.url), "utf8");
  assert(index.includes("<h1") && index.includes("<ol"), `${locale}: missing release history`);
  for (const release of releases) {
    const path = `/${prefix}releases/${release.version}`;
    assert(index.includes(`href="${path}"`), `${locale}: release missing from history`);
    const detail = await readFile(new URL(`../dist/${prefix}releases/${release.version}/index.html`, import.meta.url), "utf8");
    assert(detail.includes(`https://getfanbar.com${path}`));
    assert(detail.includes(`<time datetime="${release.publishedAt}">`), `${locale}: missing release date`);
    for (const asset of release.assets) {
      assert(detail.includes(`href="${asset.url}" download="${asset.name}"`), `${locale}: incorrect version download`);
    }
  }
  console.log(`${locale}: release index and ${releases.length} standalone version pages passed.`);
}

// Review regressions for the Korean/German launch: counts, anchors, docs, and HTTP header rules.
{
  const stripTags = (html) => html.replace(/<[^>]*>/g, " ").replace(/\s+/g, " ");
  const compareEn = stripTags(await readFile(new URL("../dist/compare/macs-fan-control/index.html", import.meta.url), "utf8"));
  const compareZh = stripTags(await readFile(new URL("../dist/zh/compare/macs-fan-control/index.html", import.meta.url), "utf8"));
  assert(compareEn.includes("FanBar currently supports eight."), "English comparison page must say eight languages");
  assert(compareZh.includes("FanBar 当前提供八种语言。"), "Chinese comparison page must say eight languages");
  assert.equal(product.languages.length, 8);

  const enHome = await readFile(new URL("../dist/index.html", import.meta.url), "utf8");
  const enHomeHrefs = [...enHome.matchAll(/<a\b[^>]*>/g)].map(([tag]) => tag.match(/href="([^"]*)"/)?.[1]);
  for (const id of ["highlights", "how", "faq"]) {
    assert(enHomeHrefs.includes(`#${id}`), `English home nav must keep #${id} as an in-page anchor`);
    assert(!enHomeHrefs.includes(`/#${id}`), `English home nav must not rewrite #${id} to /#${id}`);
  }

  const apiDoc = await readFile(new URL("../dist/api.md", import.meta.url), "utf8");
  for (const tag of ["en", "zh-Hans", "zh-Hant", "ja", "ru", "fr", "ko", "de"]) {
    assert(apiDoc.includes(`\`${tag}\``), `api.md must list the ${tag} language tag`);
    assert.equal(typeof product.localizedPages[tag], "string", `product.json must list ${tag}`);
  }

  const koGuide = await readFile(new URL("../dist/ko/guide.md", import.meta.url), "utf8");
  assert(koGuide.includes("설정 → 패널 → 메뉴 막대 패널"), "Korean guide must give the full Panels path");

  const headerRules = JSON.parse(await readFile(new URL("../vercel.json", import.meta.url), "utf8")).headers;
  for (const locale of ["ko", "de"]) {
    const source = `/${locale}`;
    const html = headerRules.find((rule) => rule.source === source && !rule.has && rule.headers.some((header) => header.key === "Vary"));
    assert(html, `${source}: missing Vary/Link header rule for HTML`);
    assert.equal(html.headers.find((header) => header.key === "Vary").value, "Accept");
    assert(html.headers.find((header) => header.key === "Link").value.includes(`<${source}/index.md>; rel="alternate"; type="text/markdown"`));
    const markdown = headerRules.find((rule) => rule.source === source && rule.has?.some((has) => has.key === "accept"));
    assert(markdown?.headers.some((header) => header.key === "Content-Type" && header.value.startsWith("text/markdown")), `${source}: missing markdown Content-Type rule`);
  }
  console.log("Review regressions (language count, nav anchors, api.md, ko panel path, vercel headers) passed.");
}
