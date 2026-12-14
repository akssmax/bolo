# Bolo website

The website for Bolo: a landing page with interactive demos, and pages for privacy, models, Hinglish, help, install, credits, changelog, roadmap, a Wispr Flow comparison and a press kit. Plain static HTML, CSS and vanilla JS, with no framework and no third-party requests. It is hosted on **Cloudflare Workers with static assets**: there is no Worker script, so Cloudflare serves `public/` directly.

```
site/
├── wrangler.jsonc            Workers config: name, compatibility date, assets dir, HTML and 404 handling
├── package.json              npm scripts (wrangler is a devDependency, motion a dependency)
├── src/pages/*.html          page bodies (the inside of <main>) with a small JSON front matter
├── scripts/
│   ├── build-pages.py        builds public/**/index.html + sitemap.xml from src/pages (shared head, nav, footer)
│   ├── sync-brand.sh         copies logo, icons, font, social card and press-kit files from ../brand
│   ├── vendor.sh             copies Motion from node_modules into public/assets/vendor/motion/
│   └── bump-assets.sh        updates the ?v= cache-busting stamp on every asset reference
└── public/                   everything here is deployed (HTML here is generated: edit src/pages instead)
    ├── index.html            /            home, with the demos
    ├── privacy/ models/ hinglish/ help/ install/ credits/ changelog/ roadmap/ press/ vs/wispr-flow/
    ├── 404.html              served for unknown paths (404 status)
    ├── _headers              security headers, caching, appcast.xml content type (not served itself)
    ├── _redirects            /download → latest GitHub release's Bolo.dmg (not served itself)
    ├── robots.txt, sitemap.xml, site.webmanifest, favicon.ico
    └── assets/
        ├── css/site.css
        ├── js/theme-init.js  theme before first paint; opts into entrance animations
        ├── js/config.js      GitHub URL (and an optional download override)
        ├── js/site.js        every page: theme switch, config links, menu, reveals
        ├── js/home.js        home demos: talk.js, demos.js, cleaner.js, gl.js
        ├── js/gl.js          hand-written WebGL2 hero field (no library); CSS glows if WebGL2 is missing
        ├── js/privacy.js, models.js, hinglish.js, help.js, install.js   one small module per interactive page
        ├── js/fx.js, util.js shared Motion effects and helpers
        ├── vendor/motion/    Motion (MIT), self-hosted, with its licence
        ├── fonts/            Manrope (SIL OFL 1.1, licence included)
        ├── press/            press-kit downloads, copied from ../brand
        └── logo/, icons/, social-preview.png   copied from ../brand, do not edit
```

## Editing pages

HTML in `public/` is generated. Edit `src/pages/<page>.html`, then:

```sh
python3 scripts/build-pages.py
```

That writes every page with the shared `<head>`, nav and footer (defined at the top of `build-pages.py`), regenerates `sitemap.xml`, and bumps the asset stamp. To add a page, copy a file in `src/pages/`, change its front matter (`path`, `title`, `description`, `nav`, `js`), add it to the nav or footer list in the script, and build.

**Changelog:** add a new `<article class="card release">` at the top of `src/pages/changelog.html` (the comment there shows where) and build.

**JavaScript per page:** the front matter's `js` list decides what loads. `"motion"` adds the Motion bundle (about 70 KB gzipped); pages without demos leave it out and get the same scroll reveals from a few lines of IntersectionObserver and CSS in `site.js`, so text pages load only a few KB of JS.

## Preview locally

No install needed:

```sh
cd ~/bolo/site
python3 -m http.server 8788 -d public     # or: npm run preview
# open http://localhost:8788
```

The Python server doesn't apply `_headers`, `_redirects`, the 404 page or clean URLs exactly as Cloudflare does (it redirects `/privacy` to `/privacy/`, and `/download` is a 404). To preview with Cloudflare's real behaviour, use Wrangler:

```sh
npm install          # once; installs wrangler and motion locally
npm run dev          # wrangler dev, http://localhost:8787
```

## Deploy to Cloudflare

```sh
cd ~/bolo/site
npm install                # once
npx wrangler login         # once; opens the browser to authorise Wrangler
npm run deploy             # wrangler deploy
```

The first deploy creates the Worker `bolo-site` and prints its URL, `https://bolo-site.<your-subdomain>.workers.dev`. That URL is sent with `X-Robots-Tag: noindex` (see `_headers`), so only the custom domain is indexed.

### Connect a custom domain

The domain must be a zone on the same Cloudflare account.

- **Dashboard:** Workers & Pages → `bolo-site` → Settings → Domains & Routes → Add → Custom domain → enter the domain. Cloudflare creates the DNS record and the certificate.
- **Or in config:** uncomment the `routes` line in `wrangler.jsonc`, set the domain, and run `npm run deploy` again:

  ```jsonc
  "routes": [{ "pattern": "example.com", "custom_domain": true }]
  ```

  To serve `www` as well, add a second custom domain and a redirect rule from `www` to the apex (or the other way round) in the zone's Rules.

## Downloads, install page and updates

- **Download button:** every "Download for Mac" links to `/download`, which `public/_redirects` sends (302) to `https://github.com/akssmax/bolo/releases/latest/download/Bolo.dmg`. **Each GitHub release must upload an asset named exactly `Bolo.dmg`** (as well as any versioned file name), or the link breaks.
- **`/install`:** the app is self-signed and not notarised, so this page walks through the one-time Gatekeeper confirmation, with drawn (not screenshotted) dialogs, the `xattr` one-liner and the two permissions.
- **Sparkle feed:** the app's release script produces `appcast.xml`. Copy it to `public/appcast.xml` and deploy; `_headers` serves it as `application/xml` with a one-minute cache and without the page CSP. This repo doesn't contain an appcast yet.

## Before launch: TODO list

`grep -rn "TODO" src public/_headers public/_redirects public/assets/js scripts wrangler.jsonc` lists every marker.

| What | Where | How |
|---|---|---|
| Domain | `DOMAIN` in `scripts/build-pages.py`, `robots.txt`, the commented `routes` in `wrangler.jsonc` | Set it, then `python3 scripts/build-pages.py` (rewrites every page and the sitemap). |
| Release asset | GitHub releases | Upload a stable-named `Bolo.dmg` with every release (see above). |
| DMG size | `dmgSize: "~18 MB"` in `public/assets/js/config.js` (also the no-JS text in `src/pages/home.html` and `install.html`) | About 18 MB; confirm the figure from the release build. |
| Privacy | `src/pages/privacy.html`: hosting paragraph, update-feed host, contact, model folder, `nettop` check | Confirm each, update “Last updated”. |
| Models | `src/pages/models.html`, `public/assets/js/models.js` | Confirm the macOS 27 Hinglish behaviour (Apple Speech writes Roman script there) against the app’s defaults. |
| Credits | `src/pages/credits.html` | Name and link the Core ML Parakeet conversion FluidAudio downloads. |
| Help | `src/pages/help.html` | Add the folders where downloaded model files live to the uninstall steps. |
| Changelog | `src/pages/changelog.html` | Set the 0.1.0 release date. |
| Wispr Flow facts | `src/pages/vs-wispr-flow.html`, home comparison table | Re-check pricing and limits before launch. |
| Compatibility date | `wrangler.jsonc` | Any past date works. |

After replacing the domain, check the Open Graph card with a link-preview debugger.

Done: the repository is public at https://github.com/akssmax/bolo under the MIT licence. Its URL is in `GITHUB` in `scripts/build-pages.py`, `githubUrl` in `public/assets/js/config.js`, `public/_redirects` and the links in `src/pages/*.html`; if it ever moves, update those and rebuild.

## Hero background (WebGL)

`public/assets/js/gl.js` is a hand-written WebGL2 shader (no library), loaded on the home page only. The canvas is fixed behind the hero and fades out as the hero scrolls away. It reacts to the pointer and to the hold-to-talk demo (`talk.js` publishes the fake voice level on `window.__boloVoice`). It follows the theme, pauses when off-screen or in a hidden tab, draws one still frame under reduced motion, and leaves the CSS glows in place when WebGL2 is missing.

Contrast note: text sits on top of the field, so the shader holds the field back inside two "safe" rectangles (the hero text block and the controls under the demo): 50% of full strength in dark, 55% in light. The text tokens there (`--muted`/`--faint` overrides at the end of `site.css`) were chosen so that they stay at 4.5:1 or better against the most saturated colour that can remain. If you change the brand colours or those percentages, recheck that maths.

## Motion (animations)

Motion (motion.dev, MIT) is installed with npm and **self-hosted**; nothing loads from a CDN.

```sh
npm install          # installs motion (and wrangler)
npm run vendor       # copies node_modules/motion/dist/motion.js + LICENSE.md into public/assets/vendor/motion/
```

Re-run `npm run vendor` after updating the package. Content never depends on it: `theme-init.js` only hides entrance states when JS runs and motion is allowed, and removes that again after 2.5 s if nothing started. Under `prefers-reduced-motion` everything is static.

## Brand assets

The brand (in `../brand`) is still changing. Never hand-edit the copies in `public/assets/`. After any brand update, rerun:

```sh
./scripts/sync-brand.sh      # or: npm run sync-brand
```

It copies the logo SVGs, favicons, app icons, social card, Manrope font and the press-kit files (every lockup and mark as SVG and PNG, and the 1024 px app icon) into `public/assets/`, then bumps the asset stamp.

## Caching

`_headers` gives HTML a 5-minute cache and `/assets/*` a one-year immutable cache. That is safe because every reference to an asset carries `?v=<stamp>`, including the `import` lines inside the JS modules. **After changing any file under `public/assets/`**, run `./scripts/bump-assets.sh` (`build-pages.py` and `sync-brand.sh` run it for you).

## Testing with the real CSP

The Python server sends no headers. To catch CSP problems (for example a `style=""` attribute, which the CSP blocks), serve `public/` with the `/*` headers from `_headers` and watch the browser console. Any small static server that adds those headers will do.

## Notes

- **Theme:** colours use CSS `light-dark()`, so with JS off the page follows the system. `theme-init.js` applies the saved choice (`localStorage["bolo-theme"]`) before first paint. It is an external file so the CSP stays `script-src 'self'`.
- **CSP:** no inline scripts and no `style=""` attributes anywhere. Use a class in `site.css` instead.
- **Glass:** live backdrop blur is kept to a few large surfaces per screen (nav, demo panels). Grids of cards use `.card`, the same look without blur.
- **Facts:** the copy only states confirmed facts. No testimonials, user counts, star counts or accuracy and speed numbers until real ones exist; uncertain points are marked `TODO(confirm)` in comments.
- **Screenshots:** `screenshots/` holds the design review captures and `screenshots/responsive/` the final responsive pass.
