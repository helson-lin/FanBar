// Refreshes src/data/releases.json and src/data/github.json from GitHub.
// Runs before every build so a release or star-count change reaches the site
// on the next deploy (the release workflow triggers one). If GitHub is
// unreachable or rate-limits us, the committed snapshots are kept and the
// build continues.
import { readFile, writeFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";

const repository = process.env.FANBAR_REPOSITORY ?? "helson-lin/FanBar";
const releasesOutput = fileURLToPath(new URL("../src/data/releases.json", import.meta.url));
const githubOutput = fileURLToPath(new URL("../src/data/github.json", import.meta.url));
const strict = process.argv.includes("--strict");

async function githubGet(path) {
  const headers = { accept: "application/vnd.github+json", "x-github-api-version": "2022-11-28" };
  const token = process.env.GITHUB_TOKEN ?? process.env.GH_TOKEN;
  if (token) headers.authorization = `Bearer ${token}`;
  const response = await fetch(`https://api.github.com${path}`, {
    headers,
    signal: AbortSignal.timeout(15_000),
  });
  if (!response.ok) throw new Error(`GitHub API returned ${response.status} for ${path}`);
  return response.json();
}

async function writeIfChanged(path, next) {
  const previous = await readFile(path, "utf8").catch(() => "");
  if (next !== previous) await writeFile(path, next);
  return next === previous;
}

try {
  const releases = (await githubGet(`/repos/${repository}/releases?per_page=100`))
    .filter((release) => !release.draft && !release.prerelease && release.published_at)
    .map((release) => ({
      tag: release.tag_name,
      version: release.tag_name.replace(/^v/, ""),
      name: release.name || release.tag_name,
      publishedAt: release.published_at,
      url: release.html_url,
      body: (release.body ?? "").replace(/\r\n/g, "\n").trim(),
      assets: release.assets
        .filter((asset) => asset.name.endsWith(".dmg"))
        .map((asset) => ({ name: asset.name, size: asset.size, url: asset.browser_download_url })),
    }))
    .sort((a, b) => b.publishedAt.localeCompare(a.publishedAt));

  const unchanged = await writeIfChanged(
    releasesOutput,
    `${JSON.stringify({ repository, releases }, null, 2)}\n`,
  );
  console.log(`Release notes: ${releases.length} releases, latest ${releases[0]?.tag ?? "none"}${unchanged ? " (unchanged)" : ""}.`);
} catch (error) {
  if (strict) throw error;
  console.warn(`Release notes: keeping the committed snapshot (${error.message}).`);
}

try {
  const repo = await githubGet(`/repos/${repository}`);
  const snapshot = {
    repository: repo.full_name ?? repository,
    url: repo.html_url ?? `https://github.com/${repository}`,
    stargazers: repo.stargazers_count ?? 0,
  };
  const unchanged = await writeIfChanged(githubOutput, `${JSON.stringify(snapshot, null, 2)}\n`);
  console.log(`GitHub: ${snapshot.stargazers} stars${unchanged ? " (unchanged)" : ""}.`);
} catch (error) {
  if (strict) throw error;
  console.warn(`GitHub stars: keeping the committed snapshot (${error.message}).`);
}
