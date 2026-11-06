// Run against `npm run preview:cloudflare`, or pass a deployed origin as argv[2].
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const origin = process.argv[2] ?? "http://localhost:8790";
const rules = JSON.parse(await readFile(new URL("../vercel.json", import.meta.url), "utf8"));
let checks = 0;
async function get(path, options = {}) {
  const response = await fetch(new URL(path, origin), { redirect: "manual", signal: AbortSignal.timeout(20_000), ...options });
  assert.equal(response.headers.get("Content-Signal"), "ai-train=no, search=yes, ai-input=yes", path);
  checks++;
  return response;
}

for (const { source, destination } of rules.rewrites) {
  const html = await get(source, { headers: { Accept: "text/html" } });
  assert.equal(html.status, 200, source);
  assert.match(html.headers.get("Content-Type"), /text\/html/, source);
  assert.match(await html.text(), /<!doctype html>/i, source);
  assert.match(html.headers.get("Vary"), /\bAccept\b/i, source);

  const markdown = await get(`${source}?migration=check`, { headers: { Accept: "text/markdown" } });
  assert.equal(markdown.status, 200, source);
  assert.match(markdown.headers.get("Content-Type"), /text\/markdown/, source);
  assert.match(markdown.headers.get("Vary"), /\bAccept\b/i, source);
  assert.equal(await markdown.text(), await readFile(new URL(`../dist${destination}`, import.meta.url), "utf8"), source);

  const head = await get(source, { method: "HEAD", headers: { Accept: "text/markdown" } });
  assert.equal(head.status, 200, source);
  assert.match(head.headers.get("Content-Type"), /text\/markdown/, source);
  assert.equal(await head.text(), "", source);
}

for (const path of ["/.well-known/api-catalog", "/openapi.json", "/api/product.json", "/api/health.json"]) {
  const response = await get(path);
  assert.equal(response.status, 200, path);
  assert.equal(response.headers.get("Access-Control-Allow-Origin"), "*", path);
  assert.match(response.headers.get("Content-Type"), /json/, path);
  await response.json();
}

for (const path of ["/llms.txt", "/llms-full.txt", "/sitemap.xml", "/releases", "/zh/releases", "/fanbar-icon.png"]) {
  const response = await get(path);
  assert.equal(response.status, 200, path);
  assert((await response.arrayBuffer()).byteLength > 0, path);
}

const redirect = await get("/en?ref=migration");
assert.equal(redirect.status, 308);
assert.equal(new URL(redirect.headers.get("Location")).pathname, "/");
assert.equal(new URL(redirect.headers.get("Location")).search, "?ref=migration");
const slash = await get("/zh/");
assert.equal(slash.status, 307);
assert.equal(new URL(slash.headers.get("Location"), origin).pathname, "/zh");
assert.equal((await get("/does-not-exist-migration-check")).status, 404);
console.log(`${checks} Cloudflare HTTP checks passed: ${origin}`);
