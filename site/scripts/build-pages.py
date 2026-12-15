#!/usr/bin/env python3
"""Builds every HTML page in public/ from src/pages/*.html.

Each source file is just the inside of <main>, after a front-matter block:

    <!--page
    {"path": "/models", "title": "...", "description": "...", "nav": "models", "js": ["motion", "models"]}
    -->

The shared <head>, header (nav + theme switch), footer and sitemap.xml come from this script,
so a nav or footer change is made once here. Run it after editing anything in src/:

    python3 scripts/build-pages.py

It also stamps ?v= on asset URLs (the same stamp scripts/bump-assets.sh uses).
To add a page: copy a file in src/pages/, change the front matter, run the script.
To add a changelog entry: edit src/pages/changelog.html (newest release first), run the script.
"""
import datetime
import html
import json
import pathlib
import re
import subprocess

SITE = pathlib.Path(__file__).resolve().parent.parent
SRC = SITE / "src" / "pages"
PUB = SITE / "public"
DOMAIN = "https://bolo.akshaysaini.xyz"  # the production domain (also in robots.txt and wrangler.jsonc)
GITHUB = "https://github.com/akssmax/bolo"  # TODO(launch): keep in sync with assets/js/config.js
TODAY = datetime.date.today().isoformat()
V = "?v=000000000000"  # replaced by bump-assets.sh at the end

# Main nav: four pages. Everything else lives in the footer.
NAV = [("models", "/models", "Models"), ("privacy", "/privacy", "Privacy"),
       ("hinglish", "/hinglish", "Hinglish"), ("help", "/help", "Help")]

FOOTER = [
    ("Get Bolo", [("/download", "Download for Mac"), ("/install", "Install guide"),
                  ("/changelog", "Changelog"), ("/roadmap", "Roadmap")]),
    ("Learn", [("/models", "Models"), ("/hinglish", "Hinglish"), ("/vs/wispr-flow", "Bolo vs Wispr Flow"),
               ("/vs/wispr-flow#hex", "Bolo vs Hex"),
               ("/help", "Help"), ("/#faq", "FAQ")]),
    ("Project", [("/privacy", "Privacy"), ("/credits", "Credits"), ("/press", "Press kit"),
                 ("/build", "Build it yourself"), (GITHUB, "GitHub"), (GITHUB + "/blob/main/LICENSE", "MIT licence")]),
]

ICON_GH = ('<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 2C6.48 2 2 6.58 2 12.25c0 '
           '4.53 2.87 8.37 6.84 9.73.5.1.68-.22.68-.49l-.01-1.9c-2.78.62-3.37-1.21-3.37-1.21-.46-1.18-1.11-1.5-1.11-1.5'
           '-.91-.64.07-.62.07-.62 1 .07 1.53 1.06 1.53 1.06.9 1.57 2.35 1.12 2.92.85.09-.66.35-1.12.64-1.37-2.22-.26-4.55'
           '-1.14-4.55-5.06 0-1.12.39-2.03 1.03-2.75-.1-.26-.45-1.3.1-2.7 0 0 .84-.28 2.75 1.05a9.3 9.3 0 0 1 5 0c1.91-1.33 '
           '2.75-1.05 2.75-1.05.55 1.4.2 2.44.1 2.7.64.72 1.03 1.63 1.03 2.75 0 3.93-2.34 4.8-4.57 5.05.36.32.68.94.68 '
           '1.9l-.01 2.81c0 .27.18.6.69.49A10.13 10.13 0 0 0 22 12.25C22 6.58 17.52 2 12 2z"/></svg>')


def head(p):
    url = DOMAIN + (p["path"] if p["path"] != "/" else "/")
    title = p["title"]
    desc = p["description"]
    og_title = p.get("og_title", title.split(" | ")[0])
    robots = '<meta name="robots" content="noindex">\n' if p.get("noindex") else ""
    canonical = "" if p.get("noindex") else f'<link rel="canonical" href="{url}">\n'
    js = p.get("js", [])
    scripts = ""
    if "motion" in js:
        scripts += f'<script src="/assets/vendor/motion/motion.js{V}" type="module"></script>\n'
    scripts += f'<script src="/assets/js/site.js{V}" type="module"></script>\n'
    for name in js:
        if name != "motion":
            scripts += f'<script src="/assets/js/{name}.js{V}" type="module"></script>\n'
    e = html.escape
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(title)}</title>
<meta name="description" content="{e(desc)}">
{canonical}{robots}<meta name="color-scheme" content="light dark">
<meta name="theme-color" media="(prefers-color-scheme: light)" content="#f6f5f2">
<meta name="theme-color" media="(prefers-color-scheme: dark)" content="#0c0c0e">

<meta property="og:type" content="website">
<meta property="og:site_name" content="Bolo">
<meta property="og:title" content="{e(og_title)}">
<meta property="og:description" content="{e(desc)}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{DOMAIN}/assets/social-preview.png{V}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="The Bolo logo: three voice bars and an orange text cursor.">
<meta property="og:locale" content="en_US">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{e(og_title)}">
<meta name="twitter:description" content="{e(desc)}">
<meta name="twitter:image" content="{DOMAIN}/assets/social-preview.png{V}">
<meta name="twitter:image:alt" content="The Bolo logo: three voice bars and an orange text cursor.">

<link rel="icon" href="/assets/icons/favicon.svg{V}" type="image/svg+xml">
<link rel="icon" href="/assets/icons/favicon-32.png{V}" sizes="32x32" type="image/png">
<link rel="apple-touch-icon" href="/assets/icons/apple-touch-icon-180.png{V}">
<link rel="manifest" href="/site.webmanifest">
<link rel="preload" href="/assets/fonts/Manrope-Variable-latin.woff2{V}" as="font" type="font/woff2" crossorigin>
<script src="/assets/js/theme-init.js{V}"></script>
<link rel="stylesheet" href="/assets/css/site.css{V}">
<script src="/assets/js/config.js{V}" defer></script>
{scripts}</head>"""


def header(active):
    def link(key, href, label):
        cur = ' aria-current="page"' if key == active else ""
        return f'<li><a href="{href}"{cur}>{label}</a></li>'
    items = "\n        ".join(link(*n) for n in NAV)
    menu = "".join(f'<a href="{h}"{" aria-current=\"page\"" if k == active else ""}>{l}</a>'
                   for k, h, l in [("home", "/", "Home")] + NAV + [("install", "/install", "Install guide")])
    return f"""<body>
<a class="skip-link" href="#main">Skip to content</a>
<div class="ambient" aria-hidden="true"><div class="ambient-inner"><i class="glow g1"></i><i class="glow g2"></i><i class="glow g3"></i></div></div>

<header class="site-header">
  <div class="nav-capsule glass">
    <a class="brand" href="/" aria-label="Bolo home">
      <img class="only-light" src="/assets/logo/bolo-lockup-light.svg{V}" alt="" width="83" height="32">
      <img class="only-dark" src="/assets/logo/bolo-lockup-dark.svg{V}" alt="" width="83" height="32">
    </a>
    <nav class="nav" aria-label="Main">
      <ul>
        {items}
      </ul>
    </nav>
    <div class="nav-tools">
      <fieldset class="theme-switch">
        <legend>Theme</legend>
        <label title="Match system">
          <input type="radio" name="theme" value="system" checked aria-label="Match system theme">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/></svg>
        </label>
        <label title="Light">
          <input type="radio" name="theme" value="light" aria-label="Light theme">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/></svg>
        </label>
        <label title="Dark">
          <input type="radio" name="theme" value="dark" aria-label="Dark theme">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5z"/></svg>
        </label>
      </fieldset>
      <a class="btn btn-glass nav-gh" href="{GITHUB}" data-github aria-label="Bolo on GitHub">
        {ICON_GH}
        <span class="nav-gh-label">GitHub</span>
      </a>
      <details class="nav-menu">
        <summary class="btn btn-glass" aria-label="Menu"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M4 8h16M4 16h16"/></svg></summary>
        <nav class="nav-menu-panel glass" aria-label="Menu">{menu}</nav>
      </details>
    </div>
  </div>
</header>
"""


def footer():
    cols = []
    for heading, links in FOOTER:
        lis = []
        for href, label in links:
            attr = " data-github" if href == GITHUB else ""
            lis.append(f'<li><a href="{href}"{attr}>{label}</a></li>')
        cols.append(f'<div class="footer-col"><h2>{heading}</h2><ul class="footer-links">{"".join(lis)}</ul></div>')
    return f"""<footer class="site-footer">
  <div class="wrap">
    <div class="footer-grid">
      <div class="footer-brand">
        <img class="only-light" src="/assets/logo/bolo-lockup-light.svg{V}" alt="Bolo" width="78" height="30">
        <img class="only-dark" src="/assets/logo/bolo-lockup-dark.svg{V}" alt="Bolo" width="78" height="30">
        <p class="hindi"><span lang="hi">बोलो</span> — Hindi for “speak”.</p>
        <p>Free, private voice dictation for Mac. Requires macOS 26 and Apple silicon.</p>
      </div>
      <nav class="footer-nav" aria-label="Footer">
        {"".join(cols)}
      </nav>
    </div>
    <div class="footer-bottom">
      <p class="footer-small">No cookies, no analytics, nothing loaded from third parties. Manrope under the SIL Open Font License; animations by Motion (MIT). <a href="/credits">Credits</a>.</p>
      <p class="footer-made">Made for Mac · Open source</p>
    </div>
  </div>
</footer>
</body>
</html>
"""


# The setup prompt for coding agents (the home page's copy button and the /build page).
# agent-prompt.txt has a {{MINE}} line for step 5; agent-prompt-mine.txt is its default text (the agent
# asks what to change). /build's builder (assets/js/build.js) swaps in a step 5 written from the form.
# Pages use {{AGENT_PROMPT}} (assembled), {{AGENT_PROMPT_TEMPLATE}} and {{AGENT_PROMPT_MINE}} (the parts).
PROMPT_TEMPLATE = (SITE / "src" / "agent-prompt.txt").read_text().rstrip("\n")
PROMPT_MINE = (SITE / "src" / "agent-prompt-mine.txt").read_text().rstrip("\n")
AGENT_PROMPT = PROMPT_TEMPLATE.replace("{{MINE}}", PROMPT_MINE)


def parse(path):
    text = path.read_text()
    for key, val in (("{{AGENT_PROMPT_TEMPLATE}}", PROMPT_TEMPLATE), ("{{AGENT_PROMPT_MINE}}", PROMPT_MINE),
                     ("{{AGENT_PROMPT}}", AGENT_PROMPT)):
        text = text.replace(key, html.escape(val, quote=False))
    m = re.match(r"<!--page\n(.*?)\n-->\n", text, re.S)
    if not m:
        raise SystemExit(f"{path.name}: missing <!--page ... --> front matter")
    meta = json.loads(m.group(1))
    return meta, text[m.end():]


def out_file(page_path):
    if page_path == "/":
        return PUB / "index.html"
    if page_path == "/404":
        return PUB / "404.html"
    return PUB / page_path.strip("/") / "index.html"


def main():
    pages = []
    for src in sorted(SRC.glob("*.html")):
        meta, body = parse(src)
        doc = head(meta) + "\n" + header(meta.get("nav", "")) + '\n<main id="main">\n' + body.rstrip() + "\n</main>\n\n" + footer()
        dest = out_file(meta["path"])
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(doc)
        pages.append(meta)
        print(f"  {src.name} -> {dest.relative_to(SITE)}")

    urls = sorted((p for p in pages if not p.get("noindex")), key=lambda p: (p["path"] != "/", p["path"]))
    sitemap = ['<?xml version="1.0" encoding="UTF-8"?>',
               '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">']
    for p in urls:
        loc = DOMAIN + (p["path"] if p["path"] != "/" else "/")
        sitemap.append(f"  <url>\n    <loc>{loc}</loc>\n    <lastmod>{p.get('updated', TODAY)}</lastmod>\n  </url>")
    sitemap.append("</urlset>\n")
    (PUB / "sitemap.xml").write_text("\n".join(sitemap))
    print(f"  sitemap.xml: {len(urls)} URLs")

    subprocess.run([str(SITE / "scripts" / "bump-assets.sh")], check=True)


if __name__ == "__main__":
    main()
