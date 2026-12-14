#!/usr/bin/env python3
"""Generate the "Speaking widget" page of Bolo's design canvas (design/project/Widget-*.dc.html).

One cover, one faithful board of the recording pill as built in Bolo 0.1.0
(app/Bolo/Views/Pill.swift), and seven other directions. Every widget board
shows the same five states on a light and a dark window, plus a spec card a
fork can build from. Shared chrome comes from build_screens.py.
Run: python3 design/build_widgets.py [file ...]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_screens import HELMET, WALLPAPER, I, icon  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "project")
ACC = "@@ACC@@"   # -> {{accent}}
ONA = "@@ONA@@"   # -> {{onAccent}}: white, or black when white is under 3:1 (as Color.readableGlyph)
SOFT = f"color-mix(in srgb, {ACC} 22%, transparent)"
BW, BH = 1840, 1080
ACCENTS = ["#0a84ff", "#ff8a4c", "#5fd6c8", "#8f6bff", "#ff453a", "#30d158"]
ACCENT_NAMES = ["Blue", "Orange", "Teal", "Violet", "Red", "Green"]

I = dict(I)
I["wand"] = "M3 15L12.5 5.5M11 4l3 3M14.5 1.5v2M17 4h-2M15.8 2.2l-1.4 1.4M6.5 2v2M5.5 3h2"
I["chev"] = "M5 7l4 4 4-4"

LIGHT = {
    "name": "light",
    "glass": "background: rgba(255,255,255,0.68); backdrop-filter: blur(24px) saturate(180%); -webkit-backdrop-filter: blur(24px) saturate(180%); border: 1px solid rgba(255,255,255,0.95); box-shadow: inset 0 1px 0 #fff, 0 10px 28px rgba(30,40,80,0.2)",
    "fg": "#1d1d1f", "fg2": "#55565c", "btn": "rgba(0,0,0,0.07)", "ghost": "rgba(29,29,31,0.4)",
    "bg": "background: radial-gradient(circle at 18% 30%, #ffd8c2 0, rgba(255,216,194,0) 45%), radial-gradient(circle at 85% 80%, #cfe0ff 0, rgba(207,224,255,0) 50%), #eef0f5",
    "solid": "#ffffff", "edge": "rgba(255,255,255,0.75)",
}
DARK = {
    "name": "dark",
    "glass": "background: rgba(36,40,56,0.55); backdrop-filter: blur(24px) saturate(170%); -webkit-backdrop-filter: blur(24px) saturate(170%); border: 1px solid rgba(255,255,255,0.22); box-shadow: inset 0 1px 0 rgba(255,255,255,0.28), 0 12px 32px rgba(0,0,0,0.5)",
    "fg": "#ffffff", "fg2": "rgba(255,255,255,0.74)", "btn": "rgba(255,255,255,0.16)", "ghost": "rgba(255,255,255,0.4)",
    "bg": "background: radial-gradient(circle at 20% 30%, #4a3a8a 0, rgba(74,58,138,0) 45%), radial-gradient(circle at 85% 75%, #1f5a7a 0, rgba(31,90,122,0) 50%), #161a26",
    "solid": "#0d0f14", "edge": "rgba(20,22,30,0.85)",
}
ISLAND = "background: rgba(8,9,12,0.86); backdrop-filter: blur(20px); -webkit-backdrop-filter: blur(20px); box-shadow: inset 0 -1px 0 rgba(255,255,255,0.14), 0 10px 26px rgba(0,0,0,0.35)"

STATES = [("listen", "Listening"), ("clean", "Cleaning up"), ("done", "Done"), ("cancel", "Cancelled"), ("command", "Command mode")]

# 28 levels, as AppModel.levels; newest on the right
LV = [0.12, 0.2, 0.34, 0.5, 0.28, 0.62, 0.8, 0.46, 0.3, 0.55, 0.9, 0.7, 0.42, 0.25, 0.6, 0.85, 0.95, 0.66, 0.38, 0.52, 0.74, 0.48, 0.3, 0.58, 0.82, 0.6, 0.36, 0.22]


# ---------- page ----------

def page(title, body):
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
<div style="width: {BW}px; height: {BH}px; position: relative; overflow: hidden; font-family: -apple-system, 'SF Pro Text', Inter, system-ui, sans-serif; color: #fff; background: #0f1d4a">
{WALLPAPER}
{body}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"accent":{{"editor":"color","default":"#0a84ff","options":{str(ACCENTS).replace("'", '"')}}},"$preview":{{"width":{BW},"height":{BH}}}}}'>
class Component extends DCLogic {{
  renderVals() {{
    const accent = this.props.accent ?? '#0a84ff';
    const hex = accent.replace('#', '');
    const ch = [0, 2, 4].map(i => parseInt(hex.substr(i, 2), 16) / 255)
      .map(v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4));
    const lum = 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
    return {{ accent, onAccent: 1.05 / (lum + 0.05) >= 3 ? '#ffffff' : '#000000' }};
  }}
}}
</script>
</body>
</html>
"""
    return html.replace(ACC, "{{accent}}").replace(ONA, "{{onAccent}}")


# ---------- parts ----------

def dot(size=10):
    return f'<span role="img" aria-label="Recording" style="width: {size}px; height: {size}px; flex: none; border-radius: 50%; background: #ff453a; box-shadow: 0 0 0 {size // 2}px rgba(255,69,58,0.25)"></span>'


def wave(n=28, w=4, gap=3, lo=4, span=26, color=ACC, start=0, fade=False, vertical=False):
    out = []
    for i in range(n):
        lv = LV[(start + i) % len(LV)]
        op = f"; opacity: {0.35 + 0.65 * (i + 1) / n:.2f}" if fade else ""
        size = lo + lv * span
        if vertical:
            out.append(f'<span style="height: {w}px; width: {size:.0f}px; border-radius: {w / 2}px; background: {color}{op}"></span>')
        else:
            out.append(f'<span style="width: {w}px; height: {size:.0f}px; border-radius: {w / 2}px; background: {color}{op}"></span>')
    if vertical:
        return f'<span aria-hidden="true" style="display: flex; flex-direction: column; align-items: flex-end; gap: {gap}px">{"".join(out)}</span>'
    return f'<span aria-hidden="true" style="display: flex; align-items: center; gap: {gap}px; height: {lo + span}px">{"".join(out)}</span>'


def rbtn(d, label, t, size=44, isz=15, accent=False):
    bg = ACC if accent else t["btn"]
    fg = ONA if accent else t["fg"]
    return f'<button aria-label="{label}" style="width: {size}px; height: {size}px; flex: none; border-radius: 50%; border: 0; padding: 0; background: {bg}; display: flex; align-items: center; justify-content: center">{icon(I[d], isz, fg, 2.3)}</button>'


def dots3(fg, size=6):
    ops = [0.95, 0.55, 0.3]
    return '<span role="img" aria-label="Working" style="display: flex; gap: 4px; flex: none">' + "".join(
        f'<span style="width: {size}px; height: {size}px; border-radius: 50%; background: {fg}; opacity: {o}"></span>' for o in ops) + "</span>"


def timer(t, fg, size=14, w=44):
    return f'<span style="width: {w}px; flex: none; text-align: right; font-size: {size}px; font-weight: 500; font-variant-numeric: tabular-nums; color: {fg}">{t}</span>'


def kc(k, t, size=12):
    return f'<kbd style="font: inherit; font-size: {size}px; font-weight: 600; min-width: 24px; height: 22px; padding: 0 6px; box-sizing: border-box; display: inline-flex; align-items: center; justify-content: center; border-radius: 6px; background: {t["btn"]}; color: {t["fg"]}; border: 1px solid {t["ghost"]}">{k}</kbd>'


def check_tile(size=26, isz=14):
    return f'<span aria-hidden="true" style="width: {size}px; height: {size}px; flex: none; border-radius: 50%; background: {ACC}; display: flex; align-items: center; justify-content: center">{icon(I["check"], isz, ONA, 2.4)}</span>'


def glyph_tile(d, t, size=28, isz=15, bg=None):
    return f'<span aria-hidden="true" style="width: {size}px; height: {size}px; flex: none; border-radius: {size * 0.28:.0f}px; background: {bg or t["btn"]}; display: flex; align-items: center; justify-content: center">{icon(I[d], isz, t["fg"], 1.9)}</span>'


def capsule(inner, t, w=None, h=64, pad="0 10px 0 22px", gap=12, radius=None, extra=""):
    ws = f"width: {w}px; " if w else ""
    r = radius if radius is not None else h / 2
    return f'<div style="{ws}height: {h}px; box-sizing: border-box; border-radius: {r}px; display: flex; align-items: center; gap: {gap}px; padding: {pad}; color: {t["fg"]}; {t["glass"]}; {extra}">{inner}</div>'


def ghost(t, w=520, h=64, text="Pill closes. Nothing is typed.", r=None):
    r = r if r is not None else h / 2
    return f'<div style="width: {w}px; height: {h}px; box-sizing: border-box; border-radius: {r}px; border: 1.5px dashed {t["ghost"]}; display: flex; align-items: center; justify-content: center; gap: 10px; font-size: 13.5px; color: {t["fg2"]}">{kc("Esc", t)}<span>{text}</span></div>'


def typed_line(t, before, ins, after_caret=""):
    return f'<div style="font-size: 16px; color: {t["fg"]}; display: flex; align-items: center; gap: 0; white-space: nowrap">{before}<mark style="background: {SOFT}; color: inherit; border-radius: 4px; padding: 1px 3px; margin-left: 4px">{ins}</mark><span aria-hidden="true" style="width: 2px; height: 20px; margin-left: 2px; background: {t["fg"]}"></span>{after_caret}</div>'


def col(*items, gap=10, align="center"):
    return f'<div style="display: flex; flex-direction: column; align-items: {align}; gap: {gap}px">{"".join(items)}</div>'


def small(text, t, size=12.5):
    return f'<span style="font-size: {size}px; color: {t["fg2"]}">{text}</span>'


# ---------- 0.1.0: the recording pill ----------

def built(state, t):
    if state == "listen":
        inner = (dot() + f'<span style="flex: 1; display: flex; justify-content: center">{wave()}</span>'
                 + timer("0:07", t["fg"]) + rbtn("x", "Cancel", t, isz=14) + rbtn("check", "Stop and insert", t, accent=True))
        return capsule(inner, t, 520), "center"
    if state == "clean":
        inner = dots3(t["fg"]) + f'<span style="font-size: 14px; font-weight: 600">Cleaning up…</span><span style="flex: 1; min-width: 24px"></span><span style="font-size: 13.5px; color: {t["fg2"]}">Hinglish</span>'
        return capsule(inner, t, 340, 52, "0 22px", 10), "center"
    if state == "done":
        return col(typed_line(t, "Kal 5 baje milte hain,", "main slides bhej dunga."),
                   small("Pill closes; text is typed once. “Typed as …” waits in the menu.", t)), "center"
    if state == "cancel":
        return ghost(t), "center"
    card = f'''<div style="width: 360px; box-sizing: border-box; padding: 14px 16px; border-radius: 22px; color: {t["fg"]}; {t["glass"]}; display: flex; flex-direction: column; gap: 10px">
<div style="display: flex; align-items: center; gap: 10px">{glyph_tile("wand", t)}<div><div style="font-size: 14px; font-weight: 600">Command</div><div style="font-size: 12px; color: {t["fg2"]}">“make this shorter”</div></div><span style="flex: 1"></span>{icon(I["x"], 12, t["fg2"], 2.2)}</div>
<div style="display: flex; align-items: center; gap: 8px; font-size: 13px; color: {t["fg2"]}">{dots3(t["fg2"], 5)}Rewriting on this Mac…</div>
</div>'''
    return col(card, small("A 360 pt card at the top right, not the pill", t), gap=8), "center"


# ---------- 1. Caret orb ----------

def orb_el(t, kind):
    base = f"width: 30px; height: 30px; flex: none; box-sizing: border-box; border-radius: 50%; display: flex; align-items: center; justify-content: center; {t['glass']}"
    if kind == "listen":
        bars = wave(3, 3, 2, 4, 10, start=5)
        return f'<span role="img" aria-label="Bolo, recording" style="{base}; box-shadow: 0 0 0 5px {SOFT}, 0 0 0 1.5px {ACC}">{bars}</span>'
    if kind == "clean":
        return f'<span role="img" aria-label="Bolo, working" style="{base}; border: 2.5px solid {t["ghost"]}; border-top-color: {ACC}"></span>'
    if kind == "done":
        return f'<span role="img" aria-label="Inserted" style="{base}; background: {ACC}; border: 0">{icon(I["check"], 14, ONA, 2.4)}</span>'
    if kind == "cancel":
        return f'<span role="img" aria-label="Cancelled" style="{base}; opacity: 0.7">{icon(I["x"], 12, t["fg2"], 2.2)}</span>'
    return f'<span role="img" aria-label="Bolo, command" style="{base}; box-shadow: 0 0 0 5px {SOFT}, 0 0 0 1.5px {ACC}">{icon(I["wand"], 14, t["fg"], 1.8)}</span>'


def orb(state, t):
    caret = f'<span aria-hidden="true" style="width: 2px; height: 20px; background: {ACC}; margin: 0 10px 0 2px"></span>'
    txt = f'font-size: 16px; color: {t["fg"]}; display: flex; align-items: center; white-space: nowrap'
    if state == "listen":
        return f'<div style="{txt}">Meeting moved to{caret}{orb_el(t, "listen")}</div>', "center"
    if state == "clean":
        return f'<div style="{txt}">Meeting moved to{caret}{orb_el(t, "clean")}</div>', "center"
    if state == "done":
        return f'<div style="{txt}">Meeting moved to<mark style="background: {SOFT}; color: inherit; border-radius: 4px; padding: 1px 3px; margin-left: 4px">Thursday, 4 pm.</mark>{caret}{orb_el(t, "done")}</div>', "center"
    if state == "cancel":
        return f'<div style="{txt}">Meeting moved to{caret}{orb_el(t, "cancel")}</div>', "center"
    chip = f'<span style="margin-left: 8px; height: 30px; padding: 0 12px; border-radius: 15px; display: inline-flex; align-items: center; font-size: 13px; {t["glass"]}; color: {t["fg"]}">“make this shorter”</span>'
    return f'<div style="{txt}"><span style="background: {SOFT}; border-radius: 3px; padding: 1px 2px">We should probably move the meeting</span><span style="margin-left: 10px"></span>{orb_el(t, "command")}{chip}</div>', "center"


# ---------- 2. Top island ----------

def island(state, t):
    def isl(inner, w):
        return f'<div style="position: absolute; top: 0; left: 50%; transform: translateX(-50%); width: {w}px; height: 38px; box-sizing: border-box; border-radius: 0 0 20px 20px; padding: 0 16px; display: flex; align-items: center; gap: 10px; color: #fff; font-size: 13px; {ISLAND}">{inner}</div>'
    bar = f'<div aria-hidden="true" style="position: absolute; left: 0; right: 0; top: 0; height: 26px; background: {t["edge"]}; border-bottom: 1px solid {t["ghost"]}"></div>'
    if state == "listen":
        el = isl(dot(8) + f'<span style="flex: 1; display: flex; justify-content: center">{wave(16, 3, 2, 2, 16)}</span>' + timer("0:07", "#fff", 13, 36), 320)
    elif state == "clean":
        el = isl(dots3("#fff", 5) + '<span style="font-weight: 600">Cleaning up…</span><span style="flex: 1"></span><span style="color: rgba(255,255,255,0.75)">Hinglish</span>', 280)
    elif state == "done":
        el = isl(check_tile(20, 11) + '<span style="font-weight: 600">Typed in Notes</span><span style="color: rgba(255,255,255,0.75)">· 9 words</span>', 260)
    elif state == "cancel":
        el = isl(icon(I["x"], 11, "rgba(255,255,255,0.75)", 2.2) + '<span style="color: rgba(255,255,255,0.85)">Cancelled · nothing typed</span>', 240)
    else:
        el = isl(icon(I["wand"], 14, "#fff", 1.8) + '<span style="font-weight: 600">Command</span><span style="color: rgba(255,255,255,0.75)">“make this shorter”</span><span style="flex: 1"></span>' + wave(6, 3, 2, 2, 14, start=8), 380)
    return bar + el, "top"


# ---------- 3. Wave chip ----------

def chip(state, t):
    def c(inner, w, label):
        return f'<div role="img" aria-label="{label}" style="width: {w}px; height: 36px; box-sizing: border-box; border-radius: 18px; display: flex; align-items: center; justify-content: center; gap: 8px; color: {t["fg"]}; {t["glass"]}">{inner}</div>'
    mirrored = [0.25, 0.45, 0.7, 0.9, 1.0, 0.9, 0.7, 0.45, 0.25]
    bars = '<span aria-hidden="true" style="display: flex; align-items: center; gap: 4px">' + "".join(
        f'<span style="width: 4px; height: {6 + m * 18:.0f}px; border-radius: 2px; background: {ACC}"></span>' for m in mirrored) + "</span>"
    if state == "listen":
        return c(bars, 112, "Bolo listening"), "center"
    if state == "clean":
        return c(dots3(t["fg"]), 64, "Bolo working"), "center"
    if state == "done":
        return col(c(check_tile(22, 12), 64, "Inserted"), small("Shows for 0.6 s, then fades", t), gap=8), "center"
    if state == "cancel":
        return col(c(icon(I["x"], 12, t["fg2"], 2.3), 64, "Cancelled"), small("Shrinks away; nothing typed", t), gap=8), "center"
    small_bars = '<span aria-hidden="true" style="display: flex; align-items: center; gap: 4px">' + "".join(
        f'<span style="width: 4px; height: {6 + m * 18:.0f}px; border-radius: 2px; background: {ACC}"></span>' for m in mirrored[2:7]) + "</span>"
    return c(icon(I["wand"], 14, t["fg"], 1.8) + small_bars, 112, "Bolo listening for a command"), "center"


# ---------- 4. Edge tab ----------

def edge(state, t):
    def tab(inner, label):
        return f'<div role="img" aria-label="{label}" style="width: 52px; height: 140px; box-sizing: border-box; border-radius: 26px 0 0 26px; border-right-width: 0; padding: 14px 0; display: flex; flex-direction: column; align-items: center; justify-content: space-between; color: {t["fg"]}; {t["glass"]}; border-right: 0">{inner}</div>'
    screen = f'<div aria-hidden="true" style="position: absolute; top: 0; bottom: 0; right: 0; width: 3px; background: {t["ghost"]}"></div>'
    lbl = lambda s: f'<span style="font-size: 11px; font-weight: 600; color: {t["fg2"]}">{s}</span>'
    if state == "listen":
        inner = dot(8) + wave(9, 3, 4, 6, 22, vertical=True, start=3) + f'<span style="font-size: 11.5px; font-weight: 600; font-variant-numeric: tabular-nums">0:07</span>'
        el = tab(inner, "Bolo, recording, 7 seconds")
    elif state == "clean":
        vdots = "".join(f'<span style="width: 6px; height: 6px; border-radius: 50%; background: {t["fg"]}; opacity: {o}"></span>' for o in (0.95, 0.55, 0.3))
        el = tab('<span></span>' + f'<span style="display: flex; flex-direction: column; gap: 4px">{vdots}</span>' + lbl("HI"), "Bolo, cleaning up")
    elif state == "done":
        el = tab('<span></span>' + check_tile(26, 14) + lbl("Typed"), "Inserted")
    elif state == "cancel":
        el = tab('<span></span>' + f'<span style="opacity: 0.8">{icon(I["x"], 14, t["fg2"], 2.2)}</span>' + lbl("Esc"), "Cancelled")
    else:
        el = tab(icon(I["wand"], 15, t["fg"], 1.8) + wave(7, 3, 4, 6, 22, vertical=True, start=9) + lbl("Cmd"), "Bolo, command, listening")
    return screen + f'<div style="position: absolute; right: 3px; top: 50%; transform: translateY(-50%)">{el}</div>', "right"


# ---------- 5. Live caption ----------

def caption(state, t):
    def cap(head, line, extra=""):
        return f'''<div style="width: 520px; height: 80px; box-sizing: border-box; border-radius: 24px; padding: 10px 20px; display: flex; flex-direction: column; justify-content: center; gap: 6px; color: {t["fg"]}; {t["glass"]}; {extra}">
<div style="display: flex; align-items: center; gap: 8px; font-size: 12px; color: {t["fg2"]}">{head}</div>
<div style="font-size: 16px; white-space: nowrap; overflow: hidden; -webkit-mask-image: linear-gradient(90deg, transparent 0, #000 14%); mask-image: linear-gradient(90deg, transparent 0, #000 14%); display: flex; justify-content: flex-end">{line}</div>
</div>'''
    sp = '<span style="flex: 1"></span>'
    dim = f'style="color: {t["fg2"]}"'
    if state == "listen":
        return cap(dot(8) + "<span>Listening · Hinglish</span>" + sp + wave(7, 3, 2, 2, 12, start=12) + timer("0:07", t["fg"], 12, 34),
                   f'<span>toh kal ki meeting ko thoda&nbsp;</span><span {dim}>aage shift karte</span>'), "center"
    if state == "clean":
        return cap(dots3(t["fg2"], 5) + "<span>Cleaning up · Roman script, not translated</span>",
                   '<span>toh kal ki meeting ko thoda aage shift karte hain</span>'), "center"
    if state == "done":
        return cap(check_tile(16, 9) + f'<span style="color: {t["fg"]}; font-weight: 600">Typed in Slack</span><span>· 9 words</span>',
                   '<span>Kal ki meeting thoda aage shift karte hain.</span>'), "center"
    if state == "cancel":
        return cap(icon(I["x"], 10, t["fg2"], 2.4) + "<span>Cancelled · nothing typed</span>" + sp + kc("Esc", t, 11),
                   f'<span style="color: {t["fg2"]}; text-decoration: line-through">toh kal ki meeting ko thoda aage</span>', "opacity: 0.85"), "center"
    return cap(icon(I["wand"], 12, t["fg2"], 1.8) + "<span>Command · on your selection</span>" + sp + wave(7, 3, 2, 2, 12, start=2),
               f'<span>make this&nbsp;</span><span {dim}>shorter</span>'), "center"


# ---------- 6. Language badge ----------

def lang_badge(text, t, icon_d=None, rec=True):
    lead = dot(8) if rec else (icon(I[icon_d], 13, t["fg"], 1.9) if icon_d else "")
    return f'<button aria-label="Language: {text}. Click to change." style="height: 30px; flex: none; padding: 0 8px 0 10px; border-radius: 15px; border: 1px solid {ACC}; background: {SOFT}; color: {t["fg"]}; font: inherit; font-size: 13px; font-weight: 600; display: flex; align-items: center; gap: 7px; white-space: nowrap">{lead}{text}{icon(I["chev"], 11, t["fg2"], 2)}</button>'


def language(state, t):
    if state == "listen":
        inner = (lang_badge("Auto · Hinglish", t) + f'<span style="flex: 1; display: flex; justify-content: center">{wave(18, start=6)}</span>'
                 + timer("0:07", t["fg"]) + rbtn("x", "Cancel", t, isz=14) + rbtn("check", "Stop and insert", t, accent=True))
        return capsule(inner, t, 520, pad="0 10px 0 14px"), "center"
    if state == "clean":
        inner = dots3(t["fg"]) + '<span style="font-size: 14px; font-weight: 600">Cleaning up…</span><span style="flex: 1"></span>' + lang_badge("Hinglish", t, "globe", rec=False)
        return capsule(inner, t, 380, 52, "0 11px 0 22px", 10), "center"
    if state == "done":
        inner = check_tile() + f'<span style="font-size: 14px; font-weight: 600">Typed in Hinglish</span><span style="font-size: 13.5px; color: {t["fg2"]}">· Roman script</span><span style="flex: 1"></span>'
        inner += f'<button style="height: 30px; padding: 0 12px; border-radius: 15px; border: 1px solid {t["ghost"]}; background: transparent; color: {t["fg"]}; font: inherit; font-size: 13px; white-space: nowrap">Redo as English</button>'
        return capsule(inner, t, 470, 52, "0 11px 0 14px", 10), "center"
    if state == "cancel":
        return ghost(t), "center"
    inner = (lang_badge("Command", t, "wand", rec=False) + f'<span style="flex: 1; display: flex; justify-content: center">{wave(20, start=14)}</span>'
             + timer("0:03", t["fg"]) + rbtn("x", "Cancel", t, isz=14) + rbtn("check", "Run command", t, accent=True))
    return capsule(inner, t, 520, pad="0 10px 0 14px"), "center"


# ---------- 7. High contrast ----------

def hc(state, t):
    fg, bg = t["fg"], t["solid"]
    inv_fg = bg

    def box(inner, w, pad="0 12px 0 20px"):
        return f'<div style="width: {w}px; height: 72px; box-sizing: border-box; border-radius: 36px; border: 2px solid {fg}; background: {bg}; color: {fg}; display: flex; align-items: center; gap: 12px; padding: {pad}; font-size: 17px; font-weight: 600">{inner}</div>'

    def tbtn(label, filled=False, focus=False):
        st = f"background: {fg}; color: {inv_fg}; border: 2px solid {fg}" if filled else f"background: transparent; color: {fg}; border: 2px solid {fg}"
        ring = f"; outline: 3px solid {ACC}; outline-offset: 2px" if focus else ""
        return f'<button style="height: 48px; padding: 0 14px; border-radius: 24px; font: inherit; font-size: 15px; font-weight: 700; flex: none; white-space: nowrap; {st}{ring}">{label}</button>'
    if state == "listen":
        inner = (f'<span style="display: flex; align-items: center; gap: 8px; flex: none">{dot(10)}Recording</span>'
                 f'<span style="flex: 1; display: flex; justify-content: center">{wave(10, 4, 3, 4, 24, color=fg, start=10)}</span>'
                 + timer("0:07", fg, 17, 44) + tbtn("Cancel") + tbtn("Done", True, True))
        return box(inner, 520), "center"
    if state == "clean":
        return box(f'{dots3(fg, 8)}<span>Cleaning up…</span><span style="flex: 1"></span><span style="font-weight: 500">Hinglish</span>', 380, "0 24px"), "center"
    if state == "done":
        return box(f'{icon(I["check"], 20, fg, 3)}<span>Typed in Notes</span><span style="font-weight: 500">· 9 words</span>', 360, "0 24px"), "center"
    if state == "cancel":
        return box(f'{icon(I["x"], 18, fg, 3)}<span>Cancelled.</span><span style="font-weight: 500">Nothing typed.</span>', 360, "0 24px"), "center"
    inner = (f'<span style="display: flex; align-items: center; gap: 8px; flex: none">{icon(I["wand"], 18, fg, 2.2)}Command</span>'
             f'<span style="flex: 1; font-weight: 500; white-space: nowrap; overflow: hidden">“make this shorter”</span>'
             + tbtn("Cancel") + tbtn("Done", True, True))
    return box(inner, 520), "center"


# ---------- variation board ----------

WIDGETS = [
    # file, title, one-liner, render, spec
    ("Widget-Built.dc.html", "Recording pill", "Built in Bolo 0.1.0. A glass capsule at the bottom centre with a level meter, timer, cancel and done.", built, [
        ("Size", "520 × 64 pt capsule (never wider than the screen minus 120). Cleaning up: 52 pt tall, at least 340 pt, hugs its text. Buttons 44 pt."),
        ("Placement", "Bottom centre, 28 pt above the Dock. A non-activating panel at status-bar level, so the app you dictate into keeps focus and its caret."),
        ("States", "Listening · Hands-free (a lock replaces the dot) · Live words (meter shrinks to 7 bars, words scroll in) · Cleaning up… + language · Message (“Copied. Press ⌘V”) · Hidden. Done and Cancelled just close it. Command mode uses a 360 pt card at the top right."),
        ("Waveform", "28 bars in the accent colour, 4 pt wide, 3 pt apart, 4–30 pt tall. Newest level enters on the right; 80 ms linear."),
        ("Keyboard", "Hold fn to talk, let go to insert. fn + Space for hands-free. Esc cancels. The buttons never take focus."),
        ("VoiceOver", "Dot: “Recording”. Buttons: “Cancel”, “Stop and insert”. Meter hidden. Dots: “Working”."),
        ("Accent", "The done button. Its glyph turns black where white is under 3:1 (orange, teal, green)."),
        ("Source", "app/Bolo/Views/Pill.swift · CommandModeCard.swift"),
    ]),
    ("Widget-Orb.dc.html", "Caret orb", "A 30 pt glass orb right next to the text caret. Your eyes never leave the line you're writing.", orb, [
        ("Size", "30 pt orb, 44 pt click target. A level halo grows 0–8 pt around it."),
        ("Placement", "8 pt right of the text caret, from the focused element's accessibility caret bounds. Falls back to the mouse pointer where an app reports no caret."),
        ("States", "Listening: accent ring + 3 bars · Cleaning up: arc spins · Done: accent check, fades in 600 ms · Cancelled: grey ×, shrinks out · Command: wand + the spoken instruction in a chip."),
        ("Waveform", "No meter line. The halo's width follows the input level (smoothed 120 ms); 3 inner bars hint at speech."),
        ("Keyboard", "fn to talk, Esc to cancel. No buttons: click the orb to stop a hands-free take."),
        ("VoiceOver", "One element: “Bolo, recording, 7 seconds”. Polite announcements for “Inserted” and “Cancelled”. Never moves VoiceOver focus."),
        ("Accent", "Ring and check. The orb sits on glass, so any accent reads on light and dark."),
        ("Watch out", "Some Electron apps report no caret: use the pointer fallback."),
    ]),
    ("Widget-Island.dc.html", "Top island", "A black capsule that grows out of the menu bar, or the notch on MacBooks, at the top centre.", island, [
        ("Size", "38 pt tall; width grows 240–380 pt with the state. Square top, 20 pt bottom corners."),
        ("Placement", "Top centre of the screen with the pointer, attached to the menu bar. On notched MacBooks it grows out of the notch, so the camera housing disappears into it."),
        ("States", "Listening: dot, meter, timer · Cleaning up + language · Done: “Typed in Notes · 9 words” · Cancelled · Command: the instruction and a small meter."),
        ("Waveform", "16 accent bars, 3 pt wide, 2 pt apart, 2–18 pt tall, centred between dot and timer."),
        ("Keyboard", "fn to talk, Esc to cancel. In hands-free, Return stops and inserts."),
        ("VoiceOver", "One element, “Bolo: listening, 0:07”, with custom actions “Stop and insert” and “Cancel”. State changes are announced."),
        ("Accent", "Near-black glass in both modes so it reads as hardware; the accent is only on the bars and the check."),
        ("Watch out", "Full-screen apps hide the menu bar: the island still shows at status-bar level."),
    ]),
    ("Widget-Chip.dc.html", "Wave chip", "The least on screen: a 112 pt chip that is only a waveform. No timer, no buttons.", chip, [
        ("Size", "112 × 36 pt while listening; 64 × 36 for every other state."),
        ("Placement", "Bottom centre, 28 pt above the Dock: the pill's spot, so muscle memory holds. Optional: follow the pointer."),
        ("States", "Listening: 9 bars · Cleaning up: 3 dots · Done: accent check for 0.6 s · Cancelled: grey ×, shrinks away · Command: wand + 5 bars."),
        ("Waveform", "9 bars, 4 pt wide, 4 pt apart, 6–24 pt, mirrored from the centre so loudness reads as width as well as height."),
        ("Keyboard", "Let go of fn to insert, Esc to cancel. In hands-free, click the chip to stop."),
        ("VoiceOver", "One element: “Bolo listening”, hint “Release fn to insert, Escape to cancel”. Done and Cancelled are announced."),
        ("Accent", "Bars and check. Glyph on the check flips to black for light accents."),
        ("Trade-off", "No timer and no visible cancel. For people who know the keys; the pill stays the default."),
    ]),
    ("Widget-Edge-Tab.dc.html", "Edge tab", "A vertical tab on the right edge of the screen. Keeps the bottom clear for the Dock, captions and video.", edge, [
        ("Size", "52 × 140 pt, flush with the screen edge; 26 pt corners on the inner side."),
        ("Placement", "Right edge, vertically centred on the window you dictate into (else the screen). Left edge in Settings. Never over the middle of the screen."),
        ("States", "Listening: dot, meter, timer · Cleaning up: dots + language code · Done: check + “Typed” · Cancelled: × + “Esc” · Command: wand + meter."),
        ("Waveform", "9 horizontal bars stacked, 3 pt tall, 6–28 pt long, growing from the screen edge inwards."),
        ("Keyboard", "fn to talk, Esc to cancel. Click the tab to stop hands-free."),
        ("VoiceOver", "One element, “Bolo, recording, 7 seconds”, with custom actions “Stop and insert” and “Cancel”."),
        ("Accent", "Bars and check."),
        ("Good for", "Ultrawide and stacked displays, and anyone who keeps the bottom of the screen for the Dock or subtitles."),
    ]),
    ("Widget-Caption.dc.html", "Live caption", "A text-first pill: your words appear as you speak, so you can see Bolo heard you right.", caption, [
        ("Size", "520 × 80 pt, 24 pt corners. One 16 pt line; older words slide off the left under a fade."),
        ("Placement", "Bottom centre, like the pill."),
        ("States", "Listening: header + live words, unsure words dimmed · Cleaning up: “Roman script, not translated” · Done: the cleaned text and where it went · Cancelled: struck through · Command: the instruction as you say it."),
        ("Waveform", "A 7-bar meter in the header. The words are the main feedback."),
        ("Typing", "Live words are a preview. Bolo still types once, after you stop, from the final transcript. Hinglish stays in Roman script."),
        ("Keyboard", "fn to talk, Esc to cancel."),
        ("VoiceOver", "Partial words are not announced (too chatty). On done it reads “Typed: …” once."),
        ("Needs", "A model with streaming partials (Apple Speech). With Parakeet or Whisper it falls back to the pill."),
    ]),
    ("Widget-Language.dc.html", "Language badge", "The pill with a language badge up front: see, and change, English / Hinglish / Auto mid-sentence.", language, [
        ("Size", "520 × 64 pt like the pill. The badge is 30 pt tall, up to 150 pt wide."),
        ("Placement", "Bottom centre, like the pill."),
        ("States", "Listening: “Auto · Hinglish” or the fixed mode · Cleaning up + mode · Done: “Typed in Hinglish · Roman script” with “Redo as English” · Cancelled · Command: the badge says “Command”."),
        ("Waveform", "18 accent bars, as the pill's."),
        ("Language", "English (IN, UK or US), Hinglish or Auto. Hinglish is never translated. A change applies to this take only; the next one uses your default."),
        ("Keyboard", "fn to talk, Esc to cancel. Proposed: fn + L cycles the mode while recording."),
        ("VoiceOver", "Badge is a button: “Language: Hinglish, detected. Double-tap to change.”"),
        ("Accent", "Badge fill at 22% with a 1 pt accent outline. Its text stays in the label colour, so every accent passes."),
    ]),
    ("Widget-High-Contrast.dc.html", "High contrast", "Accessibility first: opaque, bigger, every state in words, and buttons that say what they do.", hc, [
        ("Size", "520 × 72 pt, 2 pt border, 17 pt semibold text, 48 pt buttons."),
        ("Material", "How the glass renders with Reduce Transparency or Increase Contrast on: an opaque surface. Turns on with those settings, or from Settings."),
        ("States", "In words, not only icons: “Recording”, “Cleaning up…”, “Typed in Notes”, “Cancelled. Nothing typed.” (shown 1.5 s), “Command”."),
        ("Waveform", "10 bars in the text colour. A level never carries meaning alone: “Too quiet” appears after 3 s of silence. With Reduce Motion the bars hold still."),
        ("Keyboard", "fn to talk, Esc to cancel. Done carries a 3 pt focus ring in your accent."),
        ("VoiceOver", "Announces every state. Buttons: “Cancel, Escape” and “Done, insert text”."),
        ("Contrast", "Text and borders over 7:1 on both backgrounds. The accent is only the focus ring, so any accent works."),
        ("Good for", "Low vision, bright rooms, projectors and screen recordings."),
    ]),
]


def cell(render, state, label, t):
    html, align = render(state, t)
    if align == "top":
        pos = "align-items: flex-start; justify-content: center"
    elif align == "right":
        pos = "align-items: center; justify-content: flex-end"
    else:
        pos = "align-items: center; justify-content: center"
    return f'''<div style="position: relative; border-radius: 18px; overflow: hidden; {t["bg"]}; display: flex; {pos}; border: 1px solid rgba(255,255,255,0.22)">
{html}
<span style="position: absolute; left: 14px; bottom: 10px; font-size: 12px; font-weight: 600; color: {t["fg2"]}">{label}</span>
</div>'''


def spec_card(rows, src_note=""):
    items = "".join(
        f'<div><dt style="font-size: 12px; font-weight: 700; letter-spacing: 0.05em; text-transform: uppercase; color: rgba(255,255,255,0.75)">{k}</dt><dd style="margin: 4px 0 0; font-size: 13.5px; line-height: 1.45">{v}</dd></div>'
        for k, v in rows)
    return f'''<aside class="glass-dark" aria-label="Spec" style="width: 420px; flex: none; box-sizing: border-box; border-radius: 26px; padding: 24px 24px; display: flex; flex-direction: column; gap: 16px">
<div style="display: flex; align-items: baseline; justify-content: space-between"><h2 style="margin: 0; font-size: 20px; font-weight: 700">Spec</h2><span style="font-size: 12.5px; color: rgba(255,255,255,0.75)">For anyone building it</span></div>
<dl style="margin: 0; display: flex; flex-direction: column; gap: 14px">{items}</dl>
</aside>'''


def board(spec):
    fname, title, line, render, rows = spec
    built_tag = '<span style="font-size: 12px; font-weight: 700; padding: 3px 10px; border-radius: 999px; background: rgba(52,199,89,0.3); border: 1px solid rgba(52,199,89,0.7)">Built in 0.1.0</span>' if render is built else '<span style="font-size: 12px; font-weight: 700; padding: 3px 10px; border-radius: 999px; background: rgba(255,159,10,0.3); border: 1px solid rgba(255,159,10,0.7)">Proposal</span>'
    grid = []
    for key, label in STATES:
        for t in (LIGHT, DARK):
            grid.append(cell(render, key, label, t))
    body = f'''  <div style="position: absolute; left: 56px; right: 56px; top: 44px; bottom: 44px; display: flex; gap: 40px; font-size: 14px">
    <div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 14px">
      <div style="display: flex; align-items: flex-end; justify-content: space-between; gap: 24px">
        <div>
          <div style="display: flex; align-items: center; gap: 12px"><h1 style="margin: 0; font-size: 34px; font-weight: 700">{title}</h1>{built_tag}</div>
          <p style="margin: 6px 0 0; font-size: 15.5px; color: rgba(255,255,255,0.88)">{line}</p>
        </div>
        <a href="Widget-Cover.dc.html" style="font-size: 13.5px; white-space: nowrap">All speaking widgets</a>
      </div>
      <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 12px; font-size: 12.5px; font-weight: 700; letter-spacing: 0.05em; text-transform: uppercase; color: rgba(255,255,255,0.8)"><span>On a light window</span><span>On a dark window</span></div>
      <div style="flex: 1; display: grid; grid-template-columns: 1fr 1fr; grid-template-rows: repeat(5, minmax(0, 1fr)); gap: 12px">
{"".join(grid)}
      </div>
    </div>
    {spec_card(rows)}
  </div>'''
    return page(f"Speaking widget – {title}", body)


# ---------- cover ----------

def cover():
    tiles = []
    for fname, title, line, render, _ in WIDGETS:
        html, align = render("listen", DARK)
        pos = {"top": "align-items: flex-start; justify-content: center", "right": "align-items: center; justify-content: flex-end"}.get(align, "align-items: center; justify-content: center")
        tag = "Built" if render is built else "Proposal"
        tiles.append(f'''<a href="{fname}" class="glass-dark" style="border-radius: 22px; overflow: hidden; display: flex; flex-direction: column; text-decoration: none; color: #fff">
<div inert="" aria-hidden="true" style="position: relative; height: 128px; flex: none; display: flex; {pos}; {DARK["bg"]}; overflow: hidden"><div style="zoom: 0.78; display: flex; {pos}; position: relative; width: 652px; flex: none; height: 164px">{html}</div></div>
<div style="padding: 12px 16px 14px"><div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="font-size: 16px; font-weight: 700">{title}</span><span style="font-size: 11.5px; font-weight: 600; color: rgba(255,255,255,0.78)">{tag}</span></div>
<div style="margin-top: 4px; font-size: 12.5px; line-height: 1.4; color: rgba(255,255,255,0.8)">{line}</div></div>
</a>''')
    rules = [
        "Never takes focus: the app you dictate into keeps the caret.",
        "Types once, after you stop. Nothing is typed while you talk.",
        "Five states: Listening, Cleaning up, Done, Cancelled, Command mode.",
        "Reads on light and dark windows, with all six accent colours.",
        "Hold fn to talk, let go to insert, Esc to cancel.",
        "VoiceOver hears every state change; the meter is decoration.",
        "Nothing you say leaves the Mac.",
    ]
    steps = [
        ("Duplicate", "a widget artboard on this page and rename it."),
        ("Draw", "all five states, on the light and the dark window."),
        ("Fill in", "the spec card: size, placement, states, waveform, keyboard, VoiceOver."),
        ("Share", "the artboard link in an issue on the Bolo repo, labelled “widget”."),
    ]
    swatches = "".join(
        f'<span style="display: flex; flex-direction: column; align-items: center; gap: 6px; font-size: 12px; color: rgba(255,255,255,0.85)"><span style="width: 34px; height: 34px; border-radius: 50%; background: {c}; box-shadow: inset 0 0 0 1px rgba(255,255,255,0.5)"></span>{n}</span>'
        for c, n in zip(ACCENTS, ACCENT_NAMES))
    rule_li = "".join(f'<li style="display: flex; gap: 10px; align-items: flex-start"><span style="flex: none; margin-top: 2px">{icon(I["check"], 15, "#fff", 2.4)}</span><span>{r}</span></li>' for r in rules)
    step_li = "".join(f'<li style="display: flex; gap: 12px; align-items: baseline"><span style="flex: none; width: 24px; height: 24px; border-radius: 50%; background: rgba(255,255,255,0.2); display: inline-flex; align-items: center; justify-content: center; font-size: 12.5px; font-weight: 700">{i}</span><span><b>{a}</b> {b}</span></li>' for i, (a, b) in enumerate(steps, 1))
    body = f'''  <div style="position: absolute; left: 64px; right: 56px; top: 56px; bottom: 48px; display: flex; gap: 48px">
    <div style="width: 640px; flex: none; display: flex; flex-direction: column; gap: 26px">
      <div>
        <div style="font-size: 14px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: rgba(255,255,255,0.8)">Bolo for Mac · design file</div>
        <h1 style="margin: 10px 0 0; font-size: 64px; line-height: 1.05; font-weight: 700">Speaking widget</h1>
        <p style="margin: 14px 0 0; font-size: 18px; line-height: 1.5; color: rgba(255,255,255,0.9)">What you see on screen while you talk to Bolo. This page shows the pill built in Bolo 0.1.0 and seven other directions. The file is open to share: fork Bolo and build any of these, or propose your own.</p>
      </div>
      <section class="glass-dark" style="border-radius: 24px; padding: 22px 24px">
        <h2 style="margin: 0 0 12px; font-size: 18px; font-weight: 700">Every widget keeps these rules</h2>
        <ul style="margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: 9px; font-size: 14.5px; line-height: 1.4">{rule_li}</ul>
      </section>
      <section class="glass-dark" style="border-radius: 24px; padding: 22px 24px">
        <h2 style="margin: 0 0 12px; font-size: 18px; font-weight: 700">Propose a widget</h2>
        <ol style="margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: 10px; font-size: 14.5px; line-height: 1.4">{step_li}</ol>
      </section>
      <div>
        <div style="font-size: 13px; font-weight: 600; letter-spacing: 0.05em; text-transform: uppercase; color: rgba(255,255,255,0.8); margin-bottom: 10px">Accent colours · switch with the accent tweak</div>
        <div style="display: flex; gap: 22px">{swatches}</div>
      </div>
    </div>
    <div style="flex: 1; min-width: 0; display: grid; grid-template-columns: 1fr 1fr; grid-template-rows: repeat(4, minmax(0, 1fr)); gap: 16px">
{"".join(tiles)}
    </div>
  </div>'''
    return page("Speaking widget – cover", body)


FILES = {"Widget-Cover.dc.html": cover}
for _spec in WIDGETS:
    FILES[_spec[0]] = (lambda s: (lambda: board(s)))(_spec)

if __name__ == "__main__":
    only = set(sys.argv[1:])
    for name, fn in FILES.items():
        if only and name not in only:
            continue
        with open(os.path.join(OUT, name), "w") as f:
            f.write(fn())
        print("wrote", name)
