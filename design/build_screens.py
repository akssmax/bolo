#!/usr/bin/env python3
"""Generate Bolo's Liquid Glass artboards (design/project/*.dc.html).

Every artboard shares the same wallpaper, menu bar, glass classes and one
`accent` tweak; this script keeps that chrome identical across screens.
Main.dc.html is hand-written and not generated here.
Run: python3 design/build_screens.py
"""
import json
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "project")
ACC = "@@ACC@@"  # replaced with {{accent}} on write
W = "rgba(255,255,255,0.75)"  # secondary text on dark glass (passes 4.5:1)

HELMET = """<helmet>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap" rel="stylesheet">
<style>
body{margin:0}
.glass{background:rgba(255,255,255,0.16);backdrop-filter:blur(28px) saturate(180%);-webkit-backdrop-filter:blur(28px) saturate(180%);border:1px solid rgba(255,255,255,0.42);box-shadow:inset 0 1px 0 rgba(255,255,255,0.65),inset 0 -1px 0 rgba(255,255,255,0.12),0 18px 50px rgba(8,14,40,0.35)}
.glass-dark{background:rgba(22,26,44,0.42);backdrop-filter:blur(30px) saturate(170%);-webkit-backdrop-filter:blur(30px) saturate(170%);border:1px solid rgba(255,255,255,0.28);box-shadow:inset 0 1px 0 rgba(255,255,255,0.35),0 24px 60px rgba(4,8,24,0.45)}
a{color:#cfe3ff}a:hover{color:#fff}
</style>
</helmet>"""

WALLPAPER = """  <div aria-hidden="true" style="position: absolute; inset: 0; background: linear-gradient(160deg, #13235e 0%, #1d4f8f 55%, #2a7fa8 100%)"></div>
  <div aria-hidden="true" style="position: absolute; width: 900px; height: 900px; left: -220px; top: 260px; border-radius: 50%; background: radial-gradient(circle at 40% 40%, #ff8a4c 0%, rgba(255,138,76,0) 62%)"></div>
  <div aria-hidden="true" style="position: absolute; width: 760px; height: 760px; right: -160px; top: -200px; border-radius: 50%; background: radial-gradient(circle at 50% 50%, #5fd6c8 0%, rgba(95,214,200,0) 60%)"></div>
  <div aria-hidden="true" style="position: absolute; width: 620px; height: 620px; left: 620px; top: 420px; border-radius: 50%; background: radial-gradient(circle at 50% 50%, #8f6bff 0%, rgba(143,107,255,0) 62%)"></div>"""

BOLO_MARK = '<svg width="{w}" height="{h}" viewBox="0 0 18 14" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" {a}><path d="M2 5v4M6 2v10M10 4v6M14 1v12"/></svg>'


def mark(w=18, h=14, label=None):
    a = f'role="img" aria-label="{label}"' if label else 'aria-hidden="true"'
    return BOLO_MARK.format(w=w, h=h, a=a)


def menubar(app="Bolo", menus=("Edit", "View", "Window", "Help"), time="10:42", hi=False):
    items = "".join(f"<span>{m}</span>" for m in menus)
    bg = "background: rgba(255,255,255,0.28); " if hi else ""
    return f"""  <div class="glass" style="position: absolute; left: 0; right: 0; top: 0; height: 34px; border-width: 0 0 1px 0; border-radius: 0; display: flex; align-items: center; justify-content: space-between; padding: 0 18px; box-sizing: border-box; font-size: 13.5px; box-shadow: none">
    <div style="display: flex; gap: 20px; align-items: center">
      <span style="font-weight: 700">{app}</span>{items}
    </div>
    <div style="display: flex; gap: 16px; align-items: center">
      <span style="display: flex; align-items: center; justify-content: center; width: 30px; height: 24px; border-radius: 7px; {bg}">{mark(label="Bolo")}</span>
      <svg width="16" height="12" viewBox="0 0 16 12" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" aria-hidden="true"><path d="M1 4.5a10 10 0 0 1 14 0M3.5 7a6.5 6.5 0 0 1 9 0M6 9.4a3 3 0 0 1 4 0"/></svg>
      <svg width="26" height="12" viewBox="0 0 26 12" fill="none" aria-hidden="true"><rect x="0.75" y="0.75" width="21" height="10.5" rx="3" stroke="#fff" stroke-width="1.3"/><rect x="2.5" y="2.5" width="14" height="7" rx="1.5" fill="#fff"/><path d="M24 4v4" stroke="#fff" stroke-width="1.6" stroke-linecap="round"/></svg>
      <span>Mon 14 Dec  {time}</span>
    </div>
  </div>"""


def page(title, body, **mb):
    html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
{HELMET}
<div style="width: 1440px; height: 900px; position: relative; overflow: hidden; font-family: -apple-system, 'SF Pro Text', Inter, system-ui, sans-serif; color: #fff; background: #0f1d4a">
{WALLPAPER}
{menubar(**mb)}
{body}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"accent":{{"editor":"color","default":"#0a84ff","options":["#0a84ff","#ff7a45","#30d158","#bf5af2"]}},"$preview":{{"width":1440,"height":900}}}}'>
class Component extends DCLogic {{
  renderVals() {{
    return {{ accent: this.props.accent ?? '#0a84ff' }};
  }}
}}
</script>
</body>
</html>
"""
    return html.replace(ACC, "{{accent}}")


# ---------- small parts ----------

def icon(d, size=18, stroke="#fff", sw=1.6, vb=18):
    return f'<svg width="{size}" height="{size}" viewBox="0 0 {vb} {vb}" fill="none" stroke="{stroke}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{d}"/></svg>'


I = {
    "general": "M9 11.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM9 1.5v2M9 14.5v2M1.5 9h2M14.5 9h2M3.7 3.7l1.4 1.4M12.9 12.9l1.4 1.4M3.7 14.3l1.4-1.4M12.9 5.1l1.4-1.4",
    "models": "M9 1.5l7 4-7 4-7-4 7-4zM2 9.5l7 4 7-4M2 13l7 4 7-4",
    "language": "M2.5 4h8M6.5 2.5V4M4 4c.7 2.7 2.7 5 5.5 6M9 4c-.7 2.7-2.7 5-5.5 6M9.5 16l3.2-7.5L16 16M10.7 13.5h4",
    "dictionary": "M3 2.5h9.5a2 2 0 0 1 2 2v11H5a2 2 0 0 1-2-2v-11zM3 13.5a2 2 0 0 1 2-2h9.5",
    "snippets": "M6 4.5L1.5 9 6 13.5M12 4.5L16.5 9 12 13.5",
    "history": "M9 16a7 7 0 1 0-7-7M2 4v5h5M9 5v4l3 2",
    "privacy": "M9 1.5l6 2.5v4.5c0 3.7-2.6 6.6-6 8-3.4-1.4-6-4.3-6-8V4l6-2.5z",
    "about": "M9 16.5a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15zM9 8v5M9 5.2v.1",
    "mic": "M6.5 2.5a2.5 2.5 0 0 1 5 0v5a2.5 2.5 0 0 1-5 0zM3.5 8a5.5 5.5 0 0 0 11 0M9 13.5V16",
    "keyboard": "M2 4.5h14v9H2zM5 7.5h1M8.5 7.5h1M12 7.5h1M5.5 10.5h7",
    "check": "M3.5 9.5l3.5 3.5 7.5-8",
    "lock": "M4 8h10v7.5H4zM6 8V5.5a3 3 0 0 1 6 0V8",
    "warn": "M9 2l7.5 13.5h-15zM9 7v4M9 13.2v.1",
    "clip": "M6 3H4.5v13h9V3H12M6.5 1.5h5V4h-5z",
    "spark": "M9 1.5l1.6 4.4 4.4 1.6-4.4 1.6L9 13.5l-1.6-4.4L3 7.5l4.4-1.6zM14.5 12.5l.7 1.8 1.8.7-1.8.7-.7 1.8-.7-1.8-1.8-.7 1.8-.7z",
    "x": "M4.5 4.5l9 9M13.5 4.5l-9 9",
    "down": "M9 2.5v10M4.5 8.5L9 13l4.5-4.5M3 15.5h12",
    "screen": "M2 3h14v9.5H2zM6.5 16h5M9 12.5V16",
    "globe": "M9 16.5a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15zM1.5 9h15M9 1.5c2.2 2.3 2.2 12.7 0 15M9 1.5c-2.2 2.3-2.2 12.7 0 15",
    "copy": "M6 6h9.5v9.5H6zM12 6V2.5H2.5V12H6",
    "redo": "M15.5 9a6.5 6.5 0 1 1-1.9-4.6M15.5 2.5v4h-4",
    "plus": "M9 3v12M3 9h12",
    "trash": "M3 5h12M7 5V3h4v2M4.5 5l.8 10.5h7.4L13.5 5",
    "search": "M8 13.5a5.5 5.5 0 1 0 0-11 5.5 5.5 0 0 0 0 11zM12 12l4 4",
    "updown": "M5.5 7L9 3.5 12.5 7M5.5 11L9 14.5l3.5-3.5",
}


def toggle(on, label):
    bg = ACC if on else "rgba(255,255,255,0.22)"
    pos = "right: 3px" if on else "left: 3px"
    return f'<button role="switch" aria-checked="{"true" if on else "false"}" aria-label="{label}" style="width: 42px; height: 26px; flex: none; border-radius: 13px; border: 0; padding: 0; background: {bg}; position: relative"><span style="position: absolute; {pos}; top: 3px; width: 20px; height: 20px; border-radius: 50%; background: #fff"></span></button>'


def seg(opts, sel, h=28):
    out = []
    for o in opts:
        if o == sel:
            out.append(f'<button aria-pressed="true" style="height: {h}px; padding: 0 12px; border: 0; border-radius: 8px; font: inherit; font-weight: 600; color: #0b1433; background: rgba(255,255,255,0.92); white-space: nowrap">{o}</button>')
        else:
            out.append(f'<button aria-pressed="false" style="height: {h}px; padding: 0 12px; border: 0; border-radius: 8px; font: inherit; color: #fff; background: transparent; white-space: nowrap">{o}</button>')
    return f'<div style="display: flex; gap: 2px; padding: 3px; border-radius: 11px; background: rgba(255,255,255,0.1); flex: none">{"".join(out)}</div>'


def popup(value, w=None):
    ws = f"width: {w}px; " if w else ""
    return f'<button style="{ws}height: 28px; padding: 0 8px 0 12px; border-radius: 8px; border: 1px solid rgba(255,255,255,0.22); background: rgba(255,255,255,0.12); color: #fff; font: inherit; display: inline-flex; align-items: center; justify-content: space-between; gap: 8px; flex: none; white-space: nowrap">{value}{icon(I["updown"], 12, "rgba(255,255,255,0.8)", 1.6)}</button>'


def btn(label, kind="primary", h=32):
    if kind == "primary":
        st = "border: 0; background: rgba(255,255,255,0.92); color: #0b1433; font-weight: 600"
    elif kind == "danger":
        st = "border: 1px solid rgba(255,105,97,0.6); background: rgba(255,69,58,0.16); color: #ffb4ae; font-weight: 600"
    else:
        st = "border: 1px solid rgba(255,255,255,0.35); background: transparent; color: #fff"
    return f'<button style="height: {h}px; padding: 0 14px; border-radius: 10px; font: inherit; flex: none; white-space: nowrap; {st}">{label}</button>'


def linkbtn(label, href, kind="primary", h=40):
    if kind == "primary":
        st = "background: rgba(255,255,255,0.94); color: #0b1433; font-weight: 600"
    else:
        st = "border: 1px solid rgba(255,255,255,0.35); color: #fff"
    return f'<a href="{href}" style="display: inline-flex; align-items: center; height: {h}px; padding: 0 20px; border-radius: 12px; text-decoration: none; box-sizing: border-box; {st}">{label}</a>'


def keycap(t, size=13, h=26):
    return f'<kbd style="font: inherit; font-size: {size}px; font-weight: 600; min-width: {h}px; height: {h}px; padding: 0 8px; box-sizing: border-box; display: inline-flex; align-items: center; justify-content: center; border-radius: 7px; background: rgba(255,255,255,0.2); border: 1px solid rgba(255,255,255,0.3); box-shadow: 0 1px 0 rgba(255,255,255,0.3)">{t}</kbd>'


def keys(*ks):
    return '<span style="display: inline-flex; gap: 4px; flex: none">' + "".join(keycap(k) for k in ks) + "</span>"


def badge(t, kind="plain"):
    st = {
        "green": "background: rgba(52,199,89,0.28); border: 1px solid rgba(52,199,89,0.6)",
        "orange": "background: rgba(255,159,10,0.3); border: 1px solid rgba(255,159,10,0.7)",
        "plain": "background: rgba(255,255,255,0.18); border: 1px solid transparent",
    }[kind]
    return f'<span style="font-size: 11px; font-weight: 600; padding: 2px 8px; border-radius: 999px; white-space: nowrap; {st}">{t}</span>'


def row(title, control="", sub=None, first=False):
    border = "" if first else "border-top: 1px solid rgba(255,255,255,0.12); "
    subh = f'<div style="color: {W}; font-size: 12.5px; margin-top: 2px; line-height: 1.4">{sub}</div>' if sub else ""
    return f"""<div style="{border}display: flex; align-items: center; justify-content: space-between; gap: 16px; padding: 10px 16px; min-height: 48px; box-sizing: border-box">
  <div style="min-width: 0"><div>{title}</div>{subh}</div>
  {control}
</div>"""


def group(*rows):
    rs = list(rows)
    return '<div style="border-radius: 16px; background: rgba(255,255,255,0.07); border: 1px solid rgba(255,255,255,0.16)">' + "\n".join(rs) + "</div>"


def h2(t, mt=4):
    return f'<h2 style="margin: {mt}px 0 -4px; font-size: 12.5px; font-weight: 600; letter-spacing: 0.04em; color: {W}; text-transform: uppercase">{t}</h2>'


def card_style(selected=False, dim=False):
    if selected:
        return f"border-radius: 16px; background: rgba(255,255,255,0.13); border-color: {ACC}; box-shadow: inset 0 1px 0 rgba(255,255,255,0.4), 0 0 0 1px {ACC}"
    return "border-radius: 16px; background: rgba(255,255,255,0.08); border-color: rgba(255,255,255,0.24); box-shadow: inset 0 1px 0 rgba(255,255,255,0.3)"


def tile(d, size=40, bg="rgba(255,255,255,0.16)", isz=20):
    return f'<span style="width: {size}px; height: {size}px; flex: none; border-radius: {size*0.3:.0f}px; background: {bg}; display: flex; align-items: center; justify-content: center">{icon(d, isz)}</span>'


def lights():
    return '<div style="display: flex; gap: 8px"><span style="width: 12px; height: 12px; border-radius: 50%; background: #ff5f57"></span><span style="width: 12px; height: 12px; border-radius: 50%; background: #febc2e"></span><span style="width: 12px; height: 12px; border-radius: 50%; background: #28c840"></span></div>'


def bars(hs, w=3, gap=3, h=26, dim_from=None):
    out = []
    for i, x in enumerate(hs):
        op = "; opacity: 0.45" if dim_from is not None and i >= dim_from else ""
        out.append(f'<span style="width: {w}px; border-radius: 2px; background: #fff; height: {x}px{op}"></span>')
    return f'<span aria-hidden="true" style="display: flex; align-items: center; gap: {gap}px; height: {h}px">{"".join(out)}</span>'


WAVE = [8, 14, 22, 30, 18, 26, 34, 20, 12, 24, 32, 28, 16, 10, 22, 30, 34, 24, 14, 20, 28, 18, 12, 8]


def progress(pct, h=8):
    return f'<div role="progressbar" aria-valuenow="{pct}" aria-valuemin="0" aria-valuemax="100" aria-label="Download progress" style="height: {h}px; border-radius: {h//2}px; background: rgba(255,255,255,0.16); overflow: hidden"><div style="width: {pct}%; height: 100%; border-radius: {h//2}px; background: {ACC}"></div></div>'


# ---------- Settings shell ----------

NAV = [
    ("General", "Settings.dc.html", "general"),
    ("Models", "Settings-Models.dc.html", "models"),
    ("Language & style", "Settings-Language.dc.html", "language"),
    ("Dictionary", "Settings-Dictionary.dc.html", "dictionary"),
    ("Snippets", "Settings-Snippets.dc.html", "snippets"),
    ("History", "History.dc.html", "history"),
    ("Privacy", "Settings-Privacy.dc.html", "privacy"),
    ("About", "Settings-About.dc.html", "about"),
]


def settings(on, h1, sub, right, body, time="10:44"):
    nav = []
    for label, href, ic in NAV:
        cur = label == on
        bg = "rgba(255,255,255,0.2)" if cur else "transparent"
        fw = 600 if cur else 400
        ac = ' aria-current="page"' if cur else ""
        nav.append(f'<a href="{href}"{ac} style="display: flex; align-items: center; gap: 10px; height: 36px; padding: 0 10px; border-radius: 10px; text-decoration: none; color: #fff; background: {bg}; font-weight: {fw}">{icon(I[ic])}{label}</a>')
    navh = "\n        ".join(nav)
    b = f"""  <div class="glass-dark" style="position: absolute; left: 150px; top: 62px; width: 1140px; height: 790px; border-radius: 28px; background: rgba(18,22,40,0.74); display: flex; padding: 10px; box-sizing: border-box; font-size: 13.5px">
    <nav aria-label="Settings sections" class="glass" style="width: 232px; flex: none; border-radius: 20px; background: rgba(255,255,255,0.08); border-color: rgba(255,255,255,0.22); box-shadow: inset 0 1px 0 rgba(255,255,255,0.3); padding: 16px 10px; box-sizing: border-box; display: flex; flex-direction: column; gap: 2px">
      <div style="padding: 0 8px; margin-bottom: 22px">{lights()}</div>
        {navh}
      <div style="flex: 1"></div>
      <div style="padding: 10px; border-radius: 12px; background: rgba(255,255,255,0.08); font-size: 12px; line-height: 1.45; color: rgba(255,255,255,0.8)">
        <div style="display: flex; align-items: center; gap: 6px; font-weight: 600; color: #fff; margin-bottom: 2px">{icon(I["lock"], 14)}Nothing leaves your Mac</div>
        Speech and cleanup run on this Mac.
      </div>
    </nav>
    <main style="flex: 1; min-width: 0; padding: 22px 30px 20px 34px; box-sizing: border-box; display: flex; flex-direction: column; gap: 14px">
      <div style="display: flex; justify-content: space-between; align-items: flex-end; gap: 16px">
        <div>
          <h1 style="margin: 0; font-size: 26px; line-height: 1.2; font-weight: 700">{h1}</h1>
          <p style="margin: 4px 0 0; color: {W}">{sub}</p>
        </div>
        <div style="color: {W}; font-size: 12.5px; flex: none">{right}</div>
      </div>
{body}
    </main>
  </div>"""
    return page(f"Settings – {on}", b, time=time)


# ---------- Settings panes ----------

def s_general():
    body = "\n".join([
        h2("Shortcuts"),
        group(
            row("Talk", keys("fn"), "Hold to dictate, let go to insert.", first=True),
            row("Hands-free", keys("fn", "Space"), "Press once to start, again to stop. No need to hold."),
            row("Fallback for other keyboards", keys("⌃", "⌥"), "For keyboards without an fn key."),
            row("Paste last dictation again", keys("⌃", "⌘", "V")),
            row("Talk key behaviour", seg(["Hold to talk", "Press to toggle"], "Hold to talk")),
        ),
        h2("Microphone and sound"),
        group(
            row("Microphone", popup("MacBook Pro Microphone"), first=True),
            row("Start and stop sounds", toggle(True, "Start and stop sounds")),
            row("Lower other audio while dictating", toggle(True, "Lower other audio while dictating")),
        ),
        h2("App"),
        group(
            row("Launch at login", toggle(True, "Launch at login"), first=True),
            row("Recording pill position", popup("Bottom centre")),
        ),
    ])
    return settings("General", "General", "Your shortcut, microphone and how Bolo starts.", "", body)


def model_card(ic, name, badges, desc, size, speed_n, speed_label, button, selected=False, dashed=False):
    seg_bars = "".join(
        f'<span style="width: 14px; height: 5px; border-radius: 3px; background: {"#fff" if i < speed_n else "rgba(255,255,255,0.25)"}"></span>'
        for i in range(5))
    speed = f'<span style="display: flex; gap: 3px" aria-hidden="true">{seg_bars}</span>' if speed_n else ""
    style = card_style(selected)
    cls = 'class="glass" ' if not dashed else ""
    if dashed:
        style = "border-radius: 16px; border: 1px dashed rgba(255,255,255,0.35); background: rgba(255,255,255,0.04)"
    tbg = ACC if selected else "rgba(255,255,255,0.16)"
    return f"""<div {cls}style="{style}; padding: 10px 14px; display: flex; align-items: center; gap: 14px">
  {tile(ic, 40, tbg)}
  <div style="flex: 1; min-width: 0">
    <div style="display: flex; align-items: center; gap: 8px; font-size: 15px; font-weight: 600">{name} {" ".join(badges)}</div>
    <div style="color: {W}; margin-top: 3px">{desc}</div>
  </div>
  <div style="width: 74px; flex: none; text-align: right; font-variant-numeric: tabular-nums">{size}</div>
  <div style="width: 100px; flex: none; display: flex; flex-direction: column; align-items: flex-end; gap: 4px">{speed}<span style="font-size: 12px; color: {W}">{speed_label}</span></div>
  <div style="width: 96px; flex: none; display: flex; justify-content: flex-end">{button}</div>
</div>"""


def s_models():
    cards = "\n".join([
        model_card(I["models"], "Parakeet v2", [badge("Installed", "green"), badge("English")],
                   "US, UK and Indian English. Fastest, with punctuation.", "480 MB", 5, "Fastest", btn("Delete", "ghost"), selected=True),
        model_card(I["mic"], "Apple Speech", [badge("Built in")],
                   "English (US, UK, India). Comes with macOS 26.", "System", 4, "Very fast", btn("Use", "ghost")),
        model_card(I["language"], "Whisper Hindi2Hinglish Apex", [badge("Installed", "green"), badge("Hinglish")],
                   "Types Hindi–English mix in Roman script.", "≈ 0.8 GB", 3, "Fast", btn("Delete", "ghost")),
        model_card(I["spark"], "Bolo Hinglish", [badge("Coming soon", "orange")],
                   "Our own Roman-script model: “kya scene hai”.", "—", 0, "In training", "", dashed=True),
        model_card(I["globe"], "Whisper small", [badge("Fallback")],
                   "Older Macs, or when the others can't load.", "216 MB", 3, "Fast", btn("Download")),
    ])
    which = group(
        row("English", f'<span style="display: flex; align-items: center; gap: 18px">{popup("Parakeet v2", 170)}<span>Hinglish</span>{popup("Whisper Hindi2Hinglish", 220)}</span>', first=True),
    )
    clean = group(
        row("English cleanup", popup("Apple Intelligence (built in)", 240), "Apple's on-device model. No download.", first=True),
        row(f'Hinglish cleanup {badge("Installed", "green")}', popup("Qwen3.5-2B · 1.1 GB", 240), "Local model via llama.cpp. Apple's model doesn't support Hindi or Hinglish."),
    )
    body = "\n".join([h2("Speech recognition"), f'<div style="display: flex; flex-direction: column; gap: 8px">{cards}</div>',
                      h2("Which model runs when · Auto picks per app"), which, h2("Cleanup"), clean])
    return settings("Models", "Models", "What turns your voice into text, and what tidies it up.", "Using 2.4 GB on disk", body)


def app_tile(letter, color):
    return f'<span aria-hidden="true" style="width: 28px; height: 28px; flex: none; border-radius: 8px; background: {color}; display: flex; align-items: center; justify-content: center; font-weight: 700; font-size: 13px; color: #fff">{letter}</span>'


def s_language():
    apps = [("Mail", "M", "#2f6fdb", "English", "Formal"), ("Slack", "S", "#7a3e8f", "English", "Casual"),
            ("WhatsApp", "W", "#1f8f5a", "Hinglish", "Casual"), ("Cursor", "C", "#3a3f4b", "English", "Code"),
            ("Notes", "N", "#a8790a", "Auto", "Casual")]
    rows_ = [f"""<div style="display: grid; grid-template-columns: minmax(0, 1fr) 150px 250px; gap: 16px; padding: 8px 16px; font-size: 12px; font-weight: 600; color: {W}"><span>App</span><span>Mode</span><span>Style</span></div>"""]
    for name, l, c, mode, style in apps:
        rows_.append(f"""<div style="border-top: 1px solid rgba(255,255,255,0.12); display: grid; grid-template-columns: minmax(0, 1fr) 150px 250px; gap: 16px; align-items: center; padding: 8px 16px">
  <span style="display: flex; align-items: center; gap: 10px">{app_tile(l, c)}{name}</span>
  {popup(mode, 130)}
  {seg(["Formal", "Casual", "Code"], style, 26)}
</div>""")
    rows_.append(f'<div style="border-top: 1px solid rgba(255,255,255,0.12); padding: 10px 16px; display: flex; align-items: center; gap: 8px; color: #cfe3ff">{icon(I["plus"], 14, "#cfe3ff", 1.8)}<span>Add an app</span></div>')
    body = "\n".join([
        h2("Your English"),
        group(row("Spelling and phrasing", seg(["US", "UK", "Indian"], "Indian"),
                  "Example: “We'll organise the colour review. Budget: ₹2 lakh.”", first=True)),
        h2("Hinglish"),
        group(
            row("Hinglish", toggle(True, "Hinglish"), "Typed in Roman script, the way you'd text it. Never translated.", first=True),
            row("Default mode", seg(["English", "Hinglish", "Auto"], "Auto"), "Auto picks per app, below."),
        ),
        h2("Per-app styles"),
        group(*rows_),
    ])
    return settings("Language & style", "Language &amp; style", "How your words should read once they're typed.", "", body)


def s_dictionary():
    words = [("Kubernetes", "“Kubernets”", "Learned from a correction", True), ("SwiftUI", "“swift you eye”", "Learned from a correction", True),
             ("Parakeet", "—", "Added by you", False), ("FluidAudio", "“fluid audio”", "Added by you", False),
             ("Zerodha", "“zero dha”", "Learned from a correction", True), ("Priya Raghunathan", "—", "Added by you", False),
             ("Bengaluru", "—", "Added by you", False), ("lakh", "“lack”", "Learned from a correction", True)]
    cols = "grid-template-columns: minmax(0, 1.1fr) minmax(0, 1fr) 210px 36px"
    rs = [f'<div style="display: grid; {cols}; gap: 16px; padding: 8px 16px; font-size: 12px; font-weight: 600; color: {W}"><span>Word</span><span>Bolo used to hear</span><span>Source</span><span></span></div>']
    for w, heard, src, learned in words:
        b = badge(src, "orange" if learned else "plain")
        rs.append(f"""<div style="border-top: 1px solid rgba(255,255,255,0.12); display: grid; {cols}; gap: 16px; align-items: center; padding: 0 16px; height: 42px">
  <span style="font-weight: 600">{w}</span><span style="color: {W}">{heard}</span><span>{b}</span>
  <button aria-label="Remove {w}" style="width: 32px; height: 32px; border: 0; border-radius: 8px; background: transparent; display: flex; align-items: center; justify-content: center">{icon(I["trash"], 15, "rgba(255,255,255,0.75)")}</button>
</div>""")
    add = f"""<div style="display: flex; gap: 10px; align-items: flex-end">
  <div style="flex: 1; display: flex; flex-direction: column; gap: 5px"><label for="nw" style="font-size: 12px; color: {W}">Word or name</label><input id="nw" placeholder="e.g. Raghunathan" style="height: 36px; border-radius: 10px; border: 1px solid rgba(255,255,255,0.25); background: rgba(255,255,255,0.08); color: #fff; font: inherit; padding: 0 12px"></div>
  <div style="flex: 1; display: flex; flex-direction: column; gap: 5px"><label for="sl" style="font-size: 12px; color: {W}">Sounds like (optional)</label><input id="sl" placeholder="e.g. rug-hoo-naa-tun" style="height: 36px; border-radius: 10px; border: 1px solid rgba(255,255,255,0.25); background: rgba(255,255,255,0.08); color: #fff; font: inherit; padding: 0 12px"></div>
  {btn("Add word", "primary", 36)}
</div>"""
    body = "\n".join([
        add,
        group(row("Learn from my corrections", toggle(True, "Learn from my corrections"), "When you fix a word in History, Bolo remembers it.", first=True)),
        f'<div style="display: flex; justify-content: space-between; align-items: center">{seg(["All", "Added by you", "Learned"], "All")}<span style="color: {W}; font-size: 12.5px">Words help both speech and cleanup.</span></div>',
        group(*rs),
    ])
    return settings("Dictionary", "Dictionary", "Names and words Bolo should always get right.", "", body)


def s_snippets():
    items = [("standup template", "Yesterday: … Today: … Blockers: …", True), ("my address", "[YOUR ADDRESS]", False),
             ("booking link", "[YOUR BOOKING LINK]", False), ("sign off", "Thanks, [YOUR NAME]", False),
             ("UPI id", "[YOUR UPI ID]", False), ("bug report", "Steps to reproduce: 1. … Expected: … Actual: …", False)]
    lst = []
    for cue, text, sel in items:
        st = card_style(sel) if sel else "border-radius: 14px; background: transparent; border-color: transparent; box-shadow: none"
        lst.append(f"""<div class="glass" style="{st}; padding: 10px 12px; display: flex; flex-direction: column; gap: 2px">
  <span style="font-weight: 600">“{cue}”</span><span style="color: {W}; font-size: 12.5px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{text}</span>
</div>""")
    left = f'<div style="width: 300px; flex: none; display: flex; flex-direction: column; gap: 4px">{"".join(lst)}<div style="padding: 10px 12px; display: flex; align-items: center; gap: 8px; color: #cfe3ff">{icon(I["plus"], 14, "#cfe3ff", 1.8)}New snippet</div></div>'
    right = f"""<div class="glass" style="{card_style()}; flex: 1; min-width: 0; padding: 18px; display: flex; flex-direction: column; gap: 14px">
  <div style="display: flex; flex-direction: column; gap: 5px"><label for="cue" style="font-size: 12px; color: {W}">When you say</label><input id="cue" value="standup template" style="height: 36px; border-radius: 10px; border: 1px solid {ACC}; background: rgba(255,255,255,0.12); color: #fff; font: inherit; font-weight: 600; padding: 0 12px"></div>
  <div style="display: flex; flex-direction: column; gap: 5px"><label for="exp" style="font-size: 12px; color: {W}">Bolo types</label><textarea id="exp" rows="6" style="border-radius: 10px; border: 1px solid rgba(255,255,255,0.25); background: rgba(255,255,255,0.08); color: #fff; font: inherit; line-height: 1.5; padding: 10px 12px; resize: none">Yesterday:
Today:
Blockers:</textarea></div>
  <div style="display: flex; justify-content: space-between; align-items: center"><span>Works in</span>{popup("All apps", 160)}</div>
  <div style="padding: 12px; border-radius: 12px; background: rgba(255,255,255,0.08); color: rgba(255,255,255,0.85); line-height: 1.45">Say “standup template” on its own, or inside a sentence: “start with my standup template”.</div>
  <div style="margin-top: auto; display: flex; justify-content: space-between">{btn("Delete", "danger")}{btn("Save")}</div>
</div>"""
    body = f'<div style="flex: 1; min-height: 0; display: flex; gap: 16px">{left}{right}</div>'
    return settings("Snippets", "Snippets", "Say a short cue, get the full text.", "", body)


def s_privacy():
    facts = "".join(
        f'<span style="display: inline-flex; align-items: center; gap: 6px; padding: 6px 10px; border-radius: 999px; background: rgba(255,255,255,0.12)">{icon(I["check"], 13, "#7ee2a0", 2)}{t}</span>'
        for t in ["Speech recognised on this Mac", "Cleanup on this Mac", "No account, no cloud", "Works offline"])
    hero = f"""<div class="glass" style="{card_style(True)}; padding: 18px 20px; display: flex; gap: 16px; align-items: center">
  {tile(I["privacy"], 52, ACC, 26)}
  <div style="display: flex; flex-direction: column; gap: 8px">
    <div style="font-size: 18px; font-weight: 700">Nothing leaves your Mac</div>
    <div style="display: flex; flex-wrap: wrap; gap: 8px; font-size: 12.5px">{facts}</div>
  </div>
</div>"""
    body = "\n".join([
        hero,
        h2("History"),
        group(
            row("Keep history for", popup("30 days", 140), first=True),
            row("Save audio recordings", toggle(False, "Save audio recordings"), "Off: only the text is kept."),
            row("Delete all history", btn("Delete all…", "danger"), "Removes every saved dictation. Can't be undone."),
        ),
        h2("Screen context"),
        group(row("Use screen context", toggle(False, "Use screen context"),
                  "Reads words near your cursor so names come out right. Read on this Mac, never saved.", first=True)),
        h2("Diagnostics"),
        group(row("Send crash reports", toggle(False, "Send crash reports"), "Off by default. Never includes what you said.", first=True)),
    ])
    return settings("Privacy", "Privacy", "What Bolo keeps, and for how long.", "", body)


def s_about():
    top = f"""<div style="display: flex; gap: 20px; align-items: center; padding: 6px 0">
  <span class="glass" style="width: 88px; height: 88px; flex: none; border-radius: 24px; display: flex; align-items: center; justify-content: center; background: {ACC}">{mark(40, 32)}</span>
  <div style="display: flex; flex-direction: column; gap: 6px">
    <div style="font-size: 24px; font-weight: 700">Bolo <span style="font-size: 14px; font-weight: 400; color: {W}">Version [0.1] preview</span></div>
    <div style="color: rgba(255,255,255,0.85)">Free, open-source dictation for Mac. Speech and cleanup run on your Mac.</div>
    <div style="display: flex; gap: 8px; margin-top: 4px">{btn("View on GitHub")}{btn("Report an issue", "ghost")}{btn("Check for updates", "ghost")}</div>
  </div>
</div>"""
    info = group(row("Licence", "<span>MIT</span>", first=True), row("Source", f'<a href="https://github.com" style="text-decoration: none">github.com/[org]/bolo</a>'))
    libs = [("FluidAudio", "Runs Parakeet on Core ML", "Apache 2.0"), ("WhisperKit", "Runs Whisper on Apple silicon", "MIT"),
            ("llama.cpp", "Runs the Hinglish cleanup model", "MIT"), ("NVIDIA Parakeet TDT 0.6B v2", "English speech model", "CC BY 4.0"),
            ("OpenAI Whisper", "Base of the Hinglish speech model", "MIT"), ("Apple Speech, Foundation Models", "Built into macOS 26", "Part of macOS")]
    lr = [row(f'{n} <span style="color: {W}">· {d}</span>', f'<span style="color: {W}">{l}</span>', first=(i == 0)) for i, (n, d, l) in enumerate(libs)]
    body = "\n".join([top, info, h2("Built with"), group(*lr)])
    return settings("About", "About", "Made in the open, for how India actually talks.", "", body)


# ---------- History window ----------

def history():
    items = [("10:42", "Notes", "Let's move tomorrow's sync to 4 pm", "Hinglish", False),
             ("10:38", "Terminal", "Deploy the Kubernets config to staging after lunch.", "Needs a fix", True),
             ("10:15", "Slack", "Sounds good, ship it Friday", None, False),
             ("09:58", "Cursor", "fix the null check in parser.ts", None, False),
             ("09:52", "WhatsApp", "haan bhai, kal 4 baje milte hain", "Hinglish", False),
             ("09:40", "Mail", "Hi Priya, I've attached the invoice for November.", None, False),
             ("09:12", "Notes", "Groceries: atta, paneer, two litres of milk", None, False)]
    lst = []
    for t, app, txt, tag, sel in items:
        st = card_style(True) if sel else "border-radius: 14px; background: transparent; border-color: transparent; box-shadow: none"
        tg = badge(tag, "orange" if tag == "Needs a fix" else "plain") if tag else ""
        lst.append(f"""<div class="glass" style="{st}; padding: 10px 12px; display: flex; flex-direction: column; gap: 3px">
  <div style="display: flex; justify-content: space-between; align-items: center; gap: 8px; font-size: 12.5px; color: {W}"><span>{t} · {app}</span>{tg}</div>
  <div style="white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{txt}</div>
</div>""")
    menu_items = [("Parakeet v2", "English", True), ("Apple Speech", "English (India)", False), ("Whisper Hindi2Hinglish", "Hinglish", False), ("Whisper small", "Fallback", False)]
    rerun = "".join(
        f'<button aria-pressed="{"true" if cur else "false"}" style="height: 32px; padding: 0 12px; border-radius: 10px; font: inherit; white-space: nowrap; display: inline-flex; align-items: center; gap: 6px; ' + ('border: 1px solid ' + ACC + '; background: rgba(255,255,255,0.14); color: #fff; font-weight: 600' if cur else 'border: 1px solid rgba(255,255,255,0.3); background: transparent; color: #fff') + f'">{icon(I["check"], 13, "#fff", 2) if cur else icon(I["redo"], 13)}{n}</button>'
        for n, s, cur in menu_items)
    mi = "".join(
        f'<div style="display: flex; align-items: center; gap: 8px; padding: 7px 10px; border-radius: 8px; {"background: " + ACC if i == 1 else ""}"><span style="width: 14px">{icon(I["check"], 13, "#fff", 2) if cur else ""}</span><span style="flex: 1">{n}</span><span style="color: rgba(255,255,255,0.8); font-size: 12px">{s}</span></div>'
        for i, (n, s, cur) in enumerate(menu_items))
    body = f"""  <div class="glass-dark" style="position: absolute; left: 120px; top: 62px; width: 1200px; height: 790px; border-radius: 28px; background: rgba(18,22,40,0.74); display: flex; padding: 10px; box-sizing: border-box; font-size: 13.5px">
    <div class="glass" style="width: 360px; flex: none; border-radius: 20px; background: rgba(255,255,255,0.08); border-color: rgba(255,255,255,0.22); box-shadow: inset 0 1px 0 rgba(255,255,255,0.3); padding: 16px 12px; box-sizing: border-box; display: flex; flex-direction: column; gap: 10px">
      <div style="padding: 0 4px; display: flex; justify-content: space-between; align-items: center">{lights()}<span style="font-weight: 600">History</span><span style="width: 52px"></span></div>
      <label for="hs" style="height: 36px; border-radius: 10px; background: rgba(255,255,255,0.1); border: 1px solid rgba(255,255,255,0.2); display: flex; align-items: center; gap: 8px; padding: 0 12px">{icon(I["search"], 14, "rgba(255,255,255,0.75)")}<input id="hs" type="search" placeholder="Search what you said" style="flex: 1; min-width: 0; border: 0; background: transparent; color: #fff; font: inherit; outline: none"></label>
      <div style="font-size: 12px; font-weight: 600; letter-spacing: 0.04em; text-transform: uppercase; color: {W}; padding: 4px 4px 0">Today</div>
      <div style="display: flex; flex-direction: column; gap: 2px">{"".join(lst)}</div>
    </div>
    <main style="flex: 1; min-width: 0; padding: 22px 28px 22px 32px; box-sizing: border-box; display: flex; flex-direction: column; gap: 16px">
      <div style="display: flex; justify-content: space-between; align-items: flex-start; gap: 16px">
        <div>
          <h1 style="margin: 0; font-size: 24px; line-height: 1.2; font-weight: 700">10:38 in Terminal</h1>
          <p style="margin: 4px 0 0; color: {W}">Parakeet v2 · Indian English · 6 seconds · cleaned by Apple Intelligence</p>
        </div>
        <div style="display: flex; gap: 8px">{btn('<span style="display: inline-flex; align-items: center; gap: 6px">' + icon(I["copy"], 14) + 'Copy</span>', "ghost")}</div>
      </div>
      <div style="position: relative; display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px">
        <div class="glass" style="{card_style()}; padding: 16px; display: flex; flex-direction: column; gap: 8px">
          <span style="font-size: 12px; font-weight: 600; color: {W}; text-transform: uppercase; letter-spacing: 0.04em">You said</span>
          <span style="font-size: 16px; line-height: 1.5; color: rgba(255,255,255,0.9)">“deploy the kubernets config to staging, uh, after lunch”</span>
        </div>
        <div class="glass" style="{card_style()}; padding: 16px; display: flex; flex-direction: column; gap: 8px">
          <span style="font-size: 12px; font-weight: 600; color: {W}; text-transform: uppercase; letter-spacing: 0.04em">Bolo typed</span>
          <span style="font-size: 16px; line-height: 1.5">Deploy the <span style="background: rgba(255,214,10,0.3); border-bottom: 2px solid #ffd60a; border-radius: 3px; padding: 0 2px">Kubernets</span> config to staging after lunch.</span>
        </div>
      </div>
      <div style="display: flex; align-items: center; gap: 8px; flex-wrap: wrap"><span style="color: {W}; margin-right: 4px">Re-run with</span>{rerun}</div>
      <div class="glass" style="{card_style(True)}; padding: 18px; display: flex; flex-direction: column; gap: 14px">
        <div style="display: flex; align-items: center; gap: 10px; font-size: 16px; font-weight: 600">{icon(I["spark"], 18)}Teach a correction</div>
        <div style="display: flex; align-items: flex-end; gap: 14px">
          <div style="display: flex; flex-direction: column; gap: 5px; width: 220px"><label for="heard" style="font-size: 12px; color: {W}">Bolo heard</label><input id="heard" value="Kubernets" style="height: 36px; border-radius: 10px; border: 1px solid rgba(255,255,255,0.25); background: rgba(255,255,255,0.08); color: #fff; font: inherit; padding: 0 12px"></div>
          <svg width="22" height="36" viewBox="0 0 22 36" fill="none" stroke="rgba(255,255,255,0.75)" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 18h17M14 13l5 5-5 5"/></svg>
          <div style="display: flex; flex-direction: column; gap: 5px; width: 220px"><label for="should" style="font-size: 12px; color: {W}">Always write</label><input id="should" value="Kubernetes" style="height: 36px; border-radius: 10px; border: 1px solid {ACC}; background: rgba(255,255,255,0.14); color: #fff; font: inherit; font-weight: 600; padding: 0 12px"></div>
        </div>
        <label style="display: flex; align-items: center; gap: 8px; color: rgba(255,255,255,0.85)"><input type="checkbox" checked style="width: 16px; height: 16px; margin: 0; accent-color: {ACC}">Also fix my past dictations</label>
        <div style="display: flex; justify-content: space-between; align-items: center">
          <span style="color: {W}">Saved to your Dictionary. Used by speech and cleanup.</span>
          {btn("Teach Bolo", "primary", 36)}
        </div>
      </div>
      <div style="margin-top: auto; display: flex; justify-content: space-between; color: {W}; font-size: 12.5px">
        <span>Kept on this Mac for 30 days. Change it in Privacy.</span>
        <span style="display: inline-flex; align-items: center; gap: 6px">Paste last dictation {keys("⌃", "⌘", "V")}</span>
      </div>
    </main>
  </div>"""
    return page("History", body, time="10:46")


# ---------- HUD states ----------

def pill(inner, w=None, extra=""):
    ws = f"width: {w}px; " if w else ""
    return f'<div class="glass" style="{ws}height: 64px; border-radius: 32px; display: flex; align-items: center; gap: 14px; padding: 0 10px 0 22px; box-sizing: border-box; {extra}">{inner}</div>'


def round_btn(d, label, bg="rgba(255,255,255,0.18)"):
    return f'<button aria-label="{label}" style="width: 44px; height: 44px; flex: none; border-radius: 50%; border: 0; background: {bg}; display: flex; align-items: center; justify-content: center">{icon(d, 16, "#fff", 2.2)}</button>'


def hud_states():
    rec = '<span style="width: 10px; height: 10px; border-radius: 50%; background: #ff453a; box-shadow: 0 0 0 5px rgba(255,69,58,0.25); flex: none"></span>'
    states = [
        ("Listening", "Holding fn. Nothing is typed until you let go.",
         pill(rec + f'<span style="flex: 1">{bars(WAVE[:22], 4, 3, 34)}</span><span style="font-variant-numeric: tabular-nums">0:07</span>' + round_btn(I["x"], "Cancel") + round_btn(I["check"], "Stop and insert", ACC), 440)),
        ("Cleaning up", "Speech is done; tidying into Indian English.",
         pill(f'<span style="display: flex; gap: 5px; flex: none" aria-hidden="true"><span style="width: 8px; height: 8px; border-radius: 50%; background: #fff"></span><span style="width: 8px; height: 8px; border-radius: 50%; background: rgba(255,255,255,0.6)"></span><span style="width: 8px; height: 8px; border-radius: 50%; background: rgba(255,255,255,0.3)"></span></span><span style="flex: 1; font-weight: 600">Cleaning up…</span><span style="color: rgba(255,255,255,0.85); padding-right: 12px">Indian English</span>', 440)),
        ("Inserted", "Flashes for a second, then fades.",
         pill(f'{tile(I["check"], 28, "#1f9d55", 16)}<span style="flex: 1"><span style="font-weight: 600">Inserted in Notes</span> <span style="color: rgba(255,255,255,0.85)">· 9 words</span></span>{btn("Undo", "ghost")}', 440, "padding-right: 14px")),
        ("Hands-free", "Started with fn + Space. Talk freely; press again to stop.",
         pill(f'{tile(I["lock"], 28, ACC, 16)}<span style="flex: 1">{bars(WAVE[4:20], 4, 3, 34)}</span><span style="font-variant-numeric: tabular-nums">1:24</span>{keys("fn", "Space")}' + round_btn(I["check"], "Stop and insert", ACC), 440)),
        ("No microphone", "Shown instead of recording.",
         pill(f'{tile(I["warn"], 28, "#c76a00", 16)}<span style="flex: 1; font-weight: 600">No microphone found</span>{btn("Choose mic")}', 440, "padding-right: 14px")),
        ("Secure field", "Password-style fields block typing from other apps.",
         pill(f'{tile(I["clip"], 28, "rgba(255,255,255,0.25)", 16)}<span style="flex: 1"><span style="font-weight: 600">Copied.</span> Press {keys("⌘", "V")} to paste.</span>', 440, "padding-right: 18px")),
    ]
    cells = []
    for title, sub, p in states:
        cells.append(f"""<div style="display: flex; flex-direction: column; align-items: center; gap: 18px">
  <div style="text-align: center"><div style="font-size: 17px; font-weight: 700">{title}</div><div style="color: rgba(255,255,255,0.85); margin-top: 4px">{sub}</div></div>
  {p}
</div>""")
    body = f"""  <div style="position: absolute; left: 80px; right: 80px; top: 84px; bottom: 60px; display: flex; flex-direction: column; gap: 26px; font-size: 14px">
    <div>
      <h1 style="margin: 0; font-size: 30px; font-weight: 700">Recording pill</h1>
      <p style="margin: 6px 0 0; font-size: 15px; color: rgba(255,255,255,0.85)">Bolo types once, after you stop. The pill carries all the feedback.</p>
    </div>
    <div style="flex: 1; display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); grid-template-rows: repeat(3, minmax(0, 1fr)); gap: 20px">
      {"".join(f'<div class="glass-dark" style="border-radius: 24px; display: flex; align-items: center; justify-content: center">{c}</div>' for c in cells)}
    </div>
  </div>"""
    return page("Recording pill states", body)


# ---------- Menu-bar variants ----------

def dropdown(header_chip, middle, x):
    return f"""  <div class="glass-dark" style="position: absolute; left: {x}px; top: 120px; width: 340px; border-radius: 22px; padding: 16px; box-sizing: border-box; display: flex; flex-direction: column; gap: 12px; font-size: 13.5px; background: rgba(18,22,40,0.6)">
    <div style="display: flex; justify-content: space-between; align-items: center">
      <div style="font-size: 16px; font-weight: 700">Bolo</div>
      {header_chip}
    </div>
{middle}
    <div style="display: flex; flex-direction: column; gap: 2px">
      <div style="color: {W}; font-size: 12px; padding: 0 4px">Mode</div>
      <div style="display: flex; gap: 6px; padding: 4px; border-radius: 12px; background: rgba(255,255,255,0.1)">
        <button style="flex: 1; height: 32px; border: 0; border-radius: 9px; font: inherit; color: #fff; background: transparent">English</button>
        <button style="flex: 1; height: 32px; border: 0; border-radius: 9px; font: inherit; color: #fff; background: transparent">Hinglish</button>
        <button aria-pressed="true" style="flex: 1; height: 32px; border: 0; border-radius: 9px; font: inherit; font-weight: 600; color: #0b1433; background: rgba(255,255,255,0.92)">Auto</button>
      </div>
    </div>
    <div style="height: 1px; background: rgba(255,255,255,0.18)"></div>
    <div style="display: flex; justify-content: space-between; padding: 2px 4px">
      <a href="Settings.dc.html" style="text-decoration: none">Settings…</a>
      <span style="color: {W}">Quit</span>
    </div>
  </div>"""


def menu_variants():
    chip_dl = f'<span style="display: inline-flex; align-items: center; gap: 6px; padding: 4px 10px; border-radius: 999px; background: rgba(10,132,255,0.28); border: 1px solid rgba(100,170,255,0.7); font-size: 12px">{icon(I["down"], 12, "#fff", 1.8)}Getting ready</span>'
    mid_dl = f"""    <div class="glass" style="border-radius: 14px; padding: 12px 14px; display: flex; flex-direction: column; gap: 8px; box-shadow: inset 0 1px 0 rgba(255,255,255,0.5)">
      <div style="display: flex; justify-content: space-between"><span style="font-weight: 600">Downloading Parakeet v2</span><span style="font-variant-numeric: tabular-nums">65%</span></div>
      {progress(65)}
      <div style="display: flex; justify-content: space-between; color: rgba(255,255,255,0.85); font-size: 12px; font-variant-numeric: tabular-nums"><span>312 of 480 MB</span><span>about 7 s left</span></div>
    </div>
    <div style="display: flex; justify-content: space-between; align-items: center; padding: 4px; color: rgba(255,255,255,0.85)">
      <span>Hold to talk</span><span>After the download</span>
    </div>"""
    chip_perm = f'<span style="display: inline-flex; align-items: center; gap: 6px; padding: 4px 10px; border-radius: 999px; background: rgba(255,159,10,0.3); border: 1px solid rgba(255,159,10,0.7); font-size: 12px">{icon(I["warn"], 12, "#fff", 1.8)}Needs permission</span>'
    mid_perm = f"""    <div class="glass" style="border-radius: 14px; padding: 12px 14px; display: flex; flex-direction: column; gap: 8px; box-shadow: inset 0 1px 0 rgba(255,255,255,0.5)">
      <div style="font-weight: 600">Bolo can't type into apps yet</div>
      <div style="color: rgba(255,255,255,0.85); line-height: 1.4">Accessibility is off, so text is copied to the clipboard instead.</div>
      <button style="height: 34px; border-radius: 10px; border: 0; background: rgba(255,255,255,0.92); color: #0b1433; font: inherit; font-weight: 600">Open System Settings</button>
    </div>
    <div style="display: flex; flex-direction: column; gap: 6px; padding: 0 4px">
      <div style="display: flex; justify-content: space-between"><span>Microphone</span><span style="color: #7ee2a0; font-weight: 600">Allowed</span></div>
      <div style="display: flex; justify-content: space-between"><span>Accessibility</span><span style="color: #ffd27a; font-weight: 600">Off</span></div>
    </div>"""
    labels = f"""  <div style="position: absolute; left: 260px; top: 70px; font-size: 15px; font-weight: 700">While the first model downloads</div>
  <div style="position: absolute; left: 840px; top: 70px; font-size: 15px; font-weight: 700">When a permission is missing</div>"""
    body = labels + "\n" + dropdown(chip_dl, mid_dl, 260) + "\n" + dropdown(chip_perm, mid_perm, 840)
    return page("Menu-bar dropdown variants", body, app="Finder", menus=("File", "Edit", "View", "Go", "Window", "Help"), hi=True)


# ---------- Command mode ----------

def command_mode():
    before = "I wanted to quickly follow up on what we discussed in yesterday's meeting about the launch timeline, because I think there might be a few things that we should probably revisit before we commit to the final date."
    after = "Following up on yesterday's launch timeline: a few things need revisiting before we lock the date."
    body = f"""  <div style="position: absolute; left: 100px; top: 84px; width: 780px; height: 600px; border-radius: 26px; background: rgba(252,252,253,0.95); box-shadow: 0 30px 80px rgba(5,10,30,0.45); overflow: hidden; color: #1d1d1f; font-size: 15px">
    <div style="height: 52px; display: flex; align-items: center; gap: 16px; padding: 0 20px; border-bottom: 1px solid #e3e3e8">{lights()}<span style="font-weight: 600">Q1 launch plan</span></div>
    <div style="padding: 0 28px">
      <div style="display: flex; gap: 10px; padding: 12px 0; border-bottom: 1px solid #ececf0"><span style="color: #6e6e73; width: 64px">To:</span>Priya</div>
      <div style="display: flex; gap: 10px; padding: 12px 0; border-bottom: 1px solid #ececf0"><span style="color: #6e6e73; width: 64px">Subject:</span>Q1 launch plan</div>
      <div style="padding: 22px 0; line-height: 1.65">
        <p style="margin: 0 0 14px">Hi Priya,</p>
        <p style="margin: 0 0 14px"><span style="background: rgba(10,132,255,0.24); border-radius: 3px">{before}</span></p>
        <p style="margin: 0 0 14px">Can we find 30 minutes on Thursday?</p>
        <p style="margin: 0">Thanks,<br>Arjun</p>
      </div>
    </div>
  </div>

  <div class="glass-dark" style="position: absolute; left: 930px; top: 84px; width: 430px; border-radius: 24px; padding: 20px; box-sizing: border-box; background: rgba(18,22,40,0.66); display: flex; flex-direction: column; gap: 14px; font-size: 14px">
    <div style="display: flex; align-items: center; gap: 10px">{tile(I["spark"], 32, ACC, 18)}<div><div style="font-weight: 700; font-size: 16px">Command</div><div style="color: rgba(255,255,255,0.85)">“make this shorter”</div></div></div>
    <div style="display: flex; flex-direction: column; gap: 6px">
      <span style="font-size: 12px; font-weight: 600; color: {W}; text-transform: uppercase; letter-spacing: 0.04em">Before · 38 words</span>
      <span style="line-height: 1.5; color: rgba(255,255,255,0.8)">{before}</span>
    </div>
    <div style="height: 1px; background: rgba(255,255,255,0.18)"></div>
    <div style="display: flex; flex-direction: column; gap: 6px">
      <span style="font-size: 12px; font-weight: 600; color: {W}; text-transform: uppercase; letter-spacing: 0.04em">After · 16 words</span>
      <span style="line-height: 1.5; font-size: 16px; font-weight: 500">{after}</span>
    </div>
    <div style="display: flex; gap: 8px; margin-top: 4px">{btn("Replace", "primary", 36)}{btn("Copy", "ghost", 36)}{btn("Try again", "ghost", 36)}</div>
    <div style="color: {W}; font-size: 12.5px; line-height: 1.45">Also try: “more formal”, “fix the grammar”, “turn into bullet points”.</div>
  </div>

  <div style="position: absolute; left: 0; right: 0; bottom: 56px; display: flex; flex-direction: column; align-items: center; gap: 12px">
    <div class="glass" style="padding: 8px 14px; border-radius: 14px; font-size: 13px; display: flex; align-items: center; gap: 8px">Text selected · hold {keycap("fn")} and say an edit</div>
    {pill('<span style="width: 10px; height: 10px; border-radius: 50%; background: #ff453a; box-shadow: 0 0 0 5px rgba(255,69,58,0.25); flex: none"></span>' + badge("Command") + f'<span style="flex: 1; font-size: 15px">“make this shorter”</span>' + round_btn(I["check"], "Apply", ACC), 440)}
  </div>"""
    return page("Command mode", body, app="Mail", menus=("File", "Edit", "View", "Message", "Format", "Window", "Help"), time="11:05")


# ---------- Onboarding ----------

STEPS = ["Welcome", "How you speak", "Microphone", "Accessibility", "Shortcut", "Download", "Try it", "All set"]


def onb_file(i):
    return f"Onboarding-{i}-{STEPS[i-1].replace(' ', '-')}.dc.html"


def onboarding(i, body, primary="Continue", back=True, note="", extra=""):
    dots = "".join(
        f'<span style="width: {22 if n == i else 8}px; height: 8px; border-radius: 4px; background: {ACC if n == i else ("#fff" if n < i else "rgba(255,255,255,0.28)")}"></span>'
        for n in range(1, 9))
    nxt = onb_file(i + 1) if i < 8 else "Main.dc.html"
    backh = linkbtn("Back", onb_file(i - 1), "ghost") if back and i > 1 else ""
    b = f"""{extra}
  <div class="glass-dark" style="position: absolute; left: 270px; top: 130px; width: 900px; height: 680px; border-radius: 30px; background: rgba(18,22,40,0.74); padding: 22px 36px 28px; box-sizing: border-box; display: flex; flex-direction: column; gap: 20px; font-size: 14px">
    <div style="display: flex; justify-content: space-between; align-items: center">
      {lights()}
      <div style="display: flex; align-items: center; gap: 6px" aria-label="Step {i} of 8">{dots}</div>
      <span style="width: 52px; text-align: right; color: {W}; font-size: 12.5px">{i} of 8</span>
    </div>
    <div style="flex: 1; min-height: 0; display: flex; flex-direction: column">
{body}
    </div>
    <div style="display: flex; justify-content: space-between; align-items: center; gap: 16px">
      <span style="color: {W}">{note}</span>
      <div style="display: flex; gap: 10px; flex: none">{backh}{linkbtn(primary, nxt)}</div>
    </div>
  </div>"""
    return page(f"Onboarding {i} – {STEPS[i-1]}", b, time=f"10:{20 + i:02d}")


def h1o(t, sub, center=False):
    al = "text-align: center; " if center else ""
    return f'<h1 style="{al}margin: 0; font-size: 32px; line-height: 1.15; font-weight: 700">{t}</h1>\n<p style="{al}margin: 8px 0 0; font-size: 16px; line-height: 1.45; color: rgba(255,255,255,0.82)">{sub}</p>'


def o1():
    tiles = [("lock", "Nothing leaves your Mac", "Your voice is turned into text right here. No audio, app names or words are sent anywhere."),
             ("screen", "Works offline", "On a plane or a bad network, Bolo still types."),
             ("spark", "Free and open source", "No account, no subscription. Read every line on GitHub.")]
    t = "".join(f"""<div class="glass" style="{card_style(n == 0)}; padding: 18px; display: flex; flex-direction: column; gap: 10px">
  {tile(I[ic], 40, ACC if n == 0 else "rgba(255,255,255,0.16)")}
  <div style="font-size: 16px; font-weight: 600">{h}</div>
  <div style="color: rgba(255,255,255,0.8); line-height: 1.45">{d}</div>
</div>""" for n, (ic, h, d) in enumerate(tiles))
    body = f"""<div style="flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 26px">
  <span class="glass" style="width: 92px; height: 92px; border-radius: 26px; display: flex; align-items: center; justify-content: center; background: {ACC}">{mark(44, 34)}</span>
  <div style="max-width: 640px">{h1o("Speak. Bolo types.", "Hold a key, talk the way you talk, and clean text appears in any app on your Mac.", True)}</div>
  <div style="align-self: stretch; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px">{t}</div>
</div>"""
    return onboarding(1, body, "Get started", back=False, note="Takes about a minute.")


def o2():
    opts = [("US English", "color · organize · apartment", False), ("UK English", "colour · organise · flat", False),
            ("Indian English", "colour · organise · ₹2 lakh", True)]
    cards = "".join(f"""<button role="radio" aria-checked="{"true" if s else "false"}" class="glass" style="{card_style(s)}; font: inherit; color: #fff; text-align: left; padding: 16px; display: flex; flex-direction: column; gap: 8px">
  <span style="display: flex; align-items: center; gap: 10px; font-size: 16px; font-weight: 600"><span style="width: 18px; height: 18px; flex: none; border-radius: 50%; box-sizing: border-box; {("border: 5px solid " + ACC + "; background: #fff") if s else "border: 1.5px solid rgba(255,255,255,0.6)"}"></span>{n}</span>
  <span style="color: rgba(255,255,255,0.8)">{ex}</span>
</button>""" for n, ex, s in opts)
    body = f"""{h1o("How do you speak?", "Bolo writes your English the way you'd spell it, and keeps Hinglish as Hinglish.")}
<div role="radiogroup" aria-label="English variant" style="margin-top: 26px; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px">{cards}</div>
<div class="glass" style="{card_style()}; margin-top: 16px; padding: 16px 18px; display: flex; flex-direction: column; gap: 12px">
  <div style="display: flex; justify-content: space-between; align-items: center; gap: 16px">
    <div><div style="font-size: 16px; font-weight: 600">I also speak Hinglish</div><div style="color: rgba(255,255,255,0.8); margin-top: 3px">Mixed Hindi and English, typed in Roman script. Never translated.</div></div>
    {toggle(True, "I also speak Hinglish")}
  </div>
  <div style="display: flex; align-items: center; gap: 10px; flex-wrap: wrap">
    <span style="padding: 6px 12px; border-radius: 10px; background: rgba(255,255,255,0.1)">“kal 4 baje call karte hain”</span>
    {icon("M2 9h13M11 5l4 4-4 4", 16, "rgba(255,255,255,0.75)", 1.8)}
    <span style="padding: 6px 12px; border-radius: 10px; background: rgba(255,255,255,0.92); color: #0b1433">Kal 4 baje call karte hain.</span>
  </div>
</div>"""
    return onboarding(2, body, note="Change this any time in Settings › Language &amp; style.")


def bullet(t):
    return f'<div style="display: flex; gap: 10px; align-items: flex-start; line-height: 1.45">{icon(I["check"], 16, "#7ee2a0", 2)}<span>{t}</span></div>'


def o3():
    body = f"""<div style="flex: 1; display: flex; gap: 40px; align-items: center">
  <div class="glass" style="width: 240px; height: 240px; flex: none; border-radius: 48px; display: flex; align-items: center; justify-content: center; background: rgba(255,255,255,0.14)">{icon(I["mic"], 96, "#fff", 1.3)}</div>
  <div style="flex: 1; display: flex; flex-direction: column; gap: 18px">
    {h1o("Bolo needs your microphone", "So it can hear you while you hold the key.")}
    <div style="display: flex; flex-direction: column; gap: 10px; font-size: 15px">
      {bullet("Only listens while you hold fn, or after fn + Space.")}
      {bullet("Audio is turned into text on this Mac, then thrown away.")}
      {bullet("No recordings are kept unless you switch that on.")}
    </div>
    <div style="display: flex; align-items: center; gap: 14px; margin-top: 6px">
      {btn("Allow microphone", "primary", 40)}
      <span style="display: inline-flex; align-items: center; gap: 6px; color: #ffd27a; font-weight: 600"><span style="width: 8px; height: 8px; border-radius: 50%; background: #ffd27a"></span>Not allowed yet</span>
    </div>
  </div>
</div>"""
    return onboarding(3, body, note="macOS will ask you to confirm.")


def o4():
    apps = [("Terminal", False, False), ("Bolo", False, True), ("Script Editor", True, False)]
    rows_ = "".join(f"""<div style="display: flex; align-items: center; justify-content: space-between; padding: 10px 12px; border-radius: 10px; {("box-shadow: 0 0 0 2px " + ACC + "; background: rgba(10,132,255,0.08)") if hl else ""}; border-top: {"0" if n == 0 else "1px solid #e6e6ea"}">
  <span style="display: flex; align-items: center; gap: 10px">{app_tile(nm[0], "#2f6fdb" if hl else "#8a8f9c")}{nm}</span>
  <span style="width: 38px; height: 22px; border-radius: 11px; background: {"#34c759" if on else "#d9d9de"}; position: relative"><span style="position: absolute; {"right" if on else "left"}: 2px; top: 2px; width: 18px; height: 18px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgba(0,0,0,0.25)"></span></span>
</div>""" for n, (nm, on, hl) in enumerate(apps))
    steps = [("Privacy &amp; Security › Accessibility is open", True), ("Switch on <b>Bolo</b> in the list", False), ("Come back here. We'll notice right away.", False)]
    st = "".join(f"""<div style="display: flex; gap: 12px; align-items: center">
  <span style="width: 26px; height: 26px; flex: none; border-radius: 50%; display: flex; align-items: center; justify-content: center; font-weight: 700; font-size: 13px; {"background: #1f9d55" if done else "background: rgba(255,255,255,0.16)"}">{icon(I["check"], 14, "#fff", 2.2) if done else n + 1}</span>
  <span style="line-height: 1.4">{t}</span>
</div>""" for n, (t, done) in enumerate(steps))
    body = f"""<div class="glass" style="border-radius: 14px; padding: 10px 14px; display: flex; align-items: center; gap: 10px; background: rgba(255,255,255,0.12); border-color: rgba(255,255,255,0.3); box-shadow: none">
  {icon(I["general"], 16)}<span><b>System Settings is open</b> in another window. Switch Bolo on there.</span>
</div>
<div style="margin-top: 22px; flex: 1; display: flex; gap: 32px">
  <div style="flex: 1; display: flex; flex-direction: column; gap: 18px">
    {h1o("Let Bolo type for you", "Accessibility lets Bolo put your words into the app you're using.")}
    <div style="display: flex; flex-direction: column; gap: 12px; font-size: 15px">{st}</div>
    <div style="display: flex; align-items: center; gap: 10px; padding: 12px 14px; border-radius: 12px; background: rgba(255,210,122,0.14); border: 1px solid rgba(255,210,122,0.45)">
      <span style="width: 9px; height: 9px; border-radius: 50%; background: #ffd27a; box-shadow: 0 0 0 5px rgba(255,210,122,0.25)"></span>
      <span><b>Checking…</b> Bolo isn't switched on yet.</span>
    </div>
  </div>
  <div style="width: 330px; flex: none; border-radius: 18px; background: rgba(250,250,252,0.96); color: #1d1d1f; box-shadow: 0 20px 50px rgba(0,0,0,0.35); padding: 16px; box-sizing: border-box; align-self: flex-start">
    <div style="display: flex; align-items: center; gap: 8px; margin-bottom: 4px"><span style="display: flex; gap: 6px"><span style="width: 10px; height: 10px; border-radius: 50%; background: #ff5f57"></span><span style="width: 10px; height: 10px; border-radius: 50%; background: #febc2e"></span><span style="width: 10px; height: 10px; border-radius: 50%; background: #28c840"></span></span></div>
    <div style="font-size: 17px; font-weight: 700; margin: 8px 0 4px">Accessibility</div>
    <div style="font-size: 12.5px; color: #55555c; margin-bottom: 12px; line-height: 1.4">Allow these apps to control your computer.</div>
    <div style="border-radius: 12px; background: #fff; border: 1px solid #e6e6ea; padding: 4px">{rows_}</div>
  </div>
</div>"""
    return onboarding(4, body, note="Without it, Bolo copies text and you press ⌘V.")


def o5():
    body = f"""{h1o("Pick your talk key", "Hold it to talk. Let go and your words appear.")}
<div role="radiogroup" aria-label="Talk key" style="margin-top: 24px; display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px">
  <button role="radio" aria-checked="true" class="glass" style="{card_style(True)}; font: inherit; color: #fff; text-align: left; padding: 18px; display: flex; flex-direction: column; gap: 14px">
    <span style="display: flex; justify-content: space-between; align-items: center; width: 100%"><span style="font-size: 16px; font-weight: 600">fn (Globe) key</span>{badge("Recommended")}</span>
    <kbd class="glass" style="width: 92px; height: 80px; border-radius: 16px; display: flex; flex-direction: column; justify-content: space-between; padding: 10px 12px; box-sizing: border-box; font: inherit; font-size: 20px; font-weight: 600; background: rgba(255,255,255,0.2)"><span style="align-self: flex-end">fn</span>{icon(I["globe"], 18, "#fff", 1.5)}</kbd>
    <span style="color: rgba(255,255,255,0.8)">On every Mac keyboard.</span>
  </button>
  <button role="radio" aria-checked="false" class="glass" style="{card_style()}; font: inherit; color: #fff; text-align: left; padding: 18px; display: flex; flex-direction: column; gap: 14px">
    <span style="font-size: 16px; font-weight: 600">Another keyboard</span>
    <span style="height: 80px; display: flex; align-items: center; gap: 8px">{keycap("⌃ control", 15, 56)}{keycap("⌥ option", 15, 56)}</span>
    <span style="color: rgba(255,255,255,0.8)">For keyboards without fn. Or record your own.</span>
  </button>
</div>
<div style="margin-top: 16px">{group(
    row("Hands-free", keys("fn", "Space"), "Press once to keep listening, again to stop.", first=True),
    row("Paste last dictation again", keys("⌃", "⌘", "V")),
)}</div>"""
    return onboarding(5, body, note="Change keys any time in Settings › General.")


def dl_row(ic, name, sub, right, pct=None, foot="", done=False, sel=False):
    pr = f'<div style="margin-top: 10px">{progress(pct)}</div>' if pct is not None else ""
    ft = f'<div style="display: flex; justify-content: space-between; margin-top: 8px; color: rgba(255,255,255,0.82); font-size: 13px; font-variant-numeric: tabular-nums">{foot}</div>' if foot else ""
    return f"""<div class="glass" style="{card_style(sel)}; padding: 14px 16px">
  <div style="display: flex; align-items: center; gap: 14px">
    {tile(ic, 40, "#1f9d55" if done else (ACC if sel else "rgba(255,255,255,0.16)"))}
    <div style="flex: 1; min-width: 0"><div style="font-size: 15px; font-weight: 600">{name}</div><div style="color: rgba(255,255,255,0.8); margin-top: 2px">{sub}</div></div>
    <div style="flex: none; text-align: right; font-weight: 600; font-variant-numeric: tabular-nums">{right}</div>
  </div>{pr}{ft}
</div>"""


def o6():
    body = f"""{h1o("Getting your speech models", "They download once, then everything runs on this Mac.")}
<div style="margin-top: 22px; display: flex; flex-direction: column; gap: 10px">
  {dl_row(I["check"], "Parakeet v2 · English", "480 MB · done in 21 s", '<span style="color: #7ee2a0">Ready</span>', done=True)}
  {dl_row(I["down"], "Whisper Hindi2Hinglish · Hinglish", "≈ 0.8 GB", "44%", 44, "<span>0.35 of 0.8 GB · 31 MB/s</span><span>about 15 s left</span>", sel=True)}
  {dl_row(I["spark"], "Qwen3.5-2B · Hinglish cleanup", "≈ 1.1 GB · starts next", '<span style="color: rgba(255,255,255,0.8)">Waiting</span>')}
</div>
<div style="margin-top: 14px; display: flex; align-items: center; gap: 10px; padding: 12px 14px; border-radius: 12px; background: rgba(255,255,255,0.08); line-height: 1.4">
  {icon(I["check"], 16, "#7ee2a0", 2)}<span>English cleanup uses Apple Intelligence, already on your Mac. Nothing to download.</span>
</div>"""
    return onboarding(6, body, note="English works now. Hinglish is ready in about a minute.")


def o7():
    body = f"""{h1o("Try it: hold fn and say “hello”", "Let go when you're done. Your words land in the box below.")}
<div style="margin-top: 24px; display: flex; align-items: center; justify-content: center; gap: 20px">
  <kbd class="glass" style="width: 96px; height: 84px; border-radius: 18px; display: flex; flex-direction: column; justify-content: space-between; padding: 10px 12px; box-sizing: border-box; font: inherit; font-size: 22px; font-weight: 600; background: {ACC}; box-shadow: 0 0 0 4px rgba(255,255,255,0.25), 0 10px 30px rgba(0,0,0,0.3)"><span style="align-self: flex-end">fn</span>{icon(I["globe"], 18, "#fff", 1.5)}</kbd>
  {icon("M2 9h13M11 5l4 4-4 4", 22, "rgba(255,255,255,0.75)", 1.8)}
  {pill('<span style="width: 10px; height: 10px; border-radius: 50%; background: #ff453a; box-shadow: 0 0 0 5px rgba(255,69,58,0.25); flex: none"></span>' + bars(WAVE[:16], 4, 3, 34) + '<span style="font-variant-numeric: tabular-nums; padding-right: 12px">0:02</span>')}
</div>
<div style="margin-top: 24px; display: flex; flex-direction: column; gap: 6px">
  <span id="tl" style="font-size: 12.5px; color: {W}">Test box</span>
  <div role="textbox" aria-labelledby="tl" style="height: 96px; border-radius: 16px; padding: 16px 18px; box-sizing: border-box; background: rgba(255,255,255,0.95); color: #1d1d1f; font-size: 20px">Hello!<span style="display: inline-block; width: 2px; height: 24px; background: {ACC}; margin-left: 2px; vertical-align: -4px"></span></div>
</div>
<div style="margin-top: 16px; display: flex; justify-content: space-between; align-items: center; gap: 16px">
  <span style="display: inline-flex; align-items: center; gap: 8px; color: #7ee2a0; font-weight: 600; font-size: 15px">{icon(I["check"], 16, "#7ee2a0", 2)}Bolo heard you.</span>
  <span style="color: rgba(255,255,255,0.82)">Now try Hinglish: “kal milte hain”</span>
</div>"""
    return onboarding(7, body)


def o8():
    callout = f"""  <div class="glass" style="position: absolute; right: 150px; top: 46px; width: 300px; border-radius: 16px; padding: 12px 14px; box-sizing: border-box; font-size: 13.5px; line-height: 1.4">
    <div aria-hidden="true" style="position: absolute; right: 87px; top: -7px; width: 12px; height: 12px; transform: rotate(45deg); background: rgba(255,255,255,0.3); border-left: 1px solid rgba(255,255,255,0.42); border-top: 1px solid rgba(255,255,255,0.42)"></div>
    <b>Bolo lives here.</b> Click it for mode, models and history.
  </div>"""
    tips = [(keys("fn"), "Hold to dictate", "In any app, any text box."),
            (keys("fn", "Space"), "Hands-free", "For long thoughts. Press again to stop."),
            (keys("⌃", "⌘", "V"), "Paste again", "Your last dictation, anywhere."),
            (icon(I["spark"], 20), "Edit by voice", "Select text, hold fn, say “make this shorter”.")]
    t = "".join(f"""<div class="glass" style="{card_style()}; padding: 16px; display: flex; flex-direction: column; gap: 10px">
  <div style="height: 28px; display: flex; align-items: center">{k}</div>
  <div style="font-size: 15px; font-weight: 600">{h}</div><div style="color: rgba(255,255,255,0.8); line-height: 1.4">{d}</div>
</div>""" for k, h, d in tips)
    body = f"""<div style="flex: 1; display: flex; flex-direction: column; justify-content: center; gap: 28px">
  <div style="display: flex; align-items: center; gap: 20px">
    <span style="width: 72px; height: 72px; flex: none; border-radius: 22px; background: #1f9d55; display: flex; align-items: center; justify-content: center">{icon(I["check"], 36, "#fff", 2.2)}</span>
    <div>{h1o("You're all set", "Bolo is in your menu bar, at the top right. Hold fn anywhere to talk.")}</div>
  </div>
  <div style="display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 12px">{t}</div>
</div>"""
    html = onboarding(8, body, "Start dictating", note="Nothing you say leaves this Mac.", extra=callout)
    return html.replace('<span style="display: flex; align-items: center; justify-content: center; width: 30px; height: 24px; border-radius: 7px; ">',
                        '<span style="display: flex; align-items: center; justify-content: center; width: 30px; height: 24px; border-radius: 7px; background: rgba(255,255,255,0.32); box-shadow: 0 0 0 2px #fff">')


FILES = {
    "Command-Mode.dc.html": command_mode, "HUD-States.dc.html": hud_states, "Menu-Variants.dc.html": menu_variants,
    "History.dc.html": history,
    onb_file(1): o1, onb_file(2): o2, onb_file(3): o3, onb_file(4): o4,
    onb_file(5): o5, onb_file(6): o6, onb_file(7): o7, onb_file(8): o8,
    "Settings.dc.html": s_general, "Settings-Models.dc.html": s_models, "Settings-Language.dc.html": s_language,
    "Settings-Dictionary.dc.html": s_dictionary, "Settings-Snippets.dc.html": s_snippets,
    "Settings-Privacy.dc.html": s_privacy, "Settings-About.dc.html": s_about,
}

if __name__ == "__main__":
    import sys
    only = set(sys.argv[1:])
    for name, fn in FILES.items():
        if only and name not in only:
            continue
        with open(os.path.join(OUT, name), "w") as f:
            f.write(fn())
        print("wrote", name)
