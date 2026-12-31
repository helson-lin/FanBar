# Landing page screenshots

The hero and gallery use native-language captures from [`204133d`](https://github.com/helson-lin/FanBar/tree/204133d27293716bdd78baf12f3cf03c81c441c6/docs/screenshots).
The original six locales retain the unchanged FanBar 0.6.3 captures from
`3e7d3a7`. Korean uses the single-fan popover with its native window shadow
and the Korean Cooling and Menu Bar settings. Those settings captures have
no outer margins, so the gallery uses their full width. The German page shares
the English captures shown in the German README. Its screenshot copy identifies
the interface shown.

Run `npm run assets:optimize` from `site/` to regenerate the published WebP images
and responsive AVIF/WebP hero variants. `src/data/screenshots.json` records the
source commit, Git blob hashes, original dimensions, and published paths. The
script reuses local PNGs only when their hashes match, otherwise it fetches the
originals at the pinned upstream commit. It preserves the transparent window
shadows and never alters interface text or sensor readings.

Published filenames include the source revision so browsers cannot reuse older
screenshots after an update. Generated assets live in `public/screenshots/`, so
deployment only needs the `site/` directory and does not fetch screenshots.

`src/lib/links.ts` shares the image paths and dimensions between the hero, gallery,
image preload, and search metadata. To update screenshots again, refresh the
manifest from the latest upstream `main` and regenerate the assets.
