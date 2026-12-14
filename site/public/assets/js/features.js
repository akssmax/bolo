/* Home features: tabbed mini-demos of the dictionary, learning from fixes, snippets, command
   mode, paste last and the accent colour. All client-side; nothing is sent anywhere. */
import { clean } from "./cleaner.js?v=202612150201";
import { $, $$, to, reduced } from "./util.js?v=202612150201";

const pop = (el) => to(el, { opacity: [0.2, 1], y: [6, 0] }, { type: "spring", stiffness: 380, damping: 28 });
const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
/** Append text to el, wrapping every case-insensitive hit of `words` in <mark>. */
function marked(el, text, words) {
  el.replaceChildren();
  const list = words.filter(Boolean);
  if (!list.length) { el.textContent = text; return; }
  const re = new RegExp(`(${list.map(esc).sort((a, b) => b.length - a.length).join("|")})`, "gi");
  text.split(re).forEach((part, i) => {
    if (i % 2) { const m = document.createElement("mark"); m.textContent = part; el.append(m); }
    else if (part) el.append(part);
  });
}

/* The last thing a demo "typed", for Paste last. */
let lastDictation = "So the launch is on Thursday, and tell Riya?";
const remember = (t) => { lastDictation = t; document.dispatchEvent(new CustomEvent("fx:dictated")); };

/* ---------- Tabs ---------- */
function initTabs(root) {
  const tabs = $$('[role="tab"]', $(".fx-tabs", root));
  const select = (t, focus) => {
    for (const o of tabs) {
      const on = o === t;
      o.setAttribute("aria-selected", String(on));
      o.tabIndex = on ? 0 : -1;
      document.getElementById(o.getAttribute("aria-controls")).hidden = !on;
    }
    if (focus) t.focus({ preventScroll: true });
    // Keep the chosen tab in view when the strip scrolls sideways (narrow screens).
    const strip = t.parentElement, a = strip.getBoundingClientRect(), b = t.getBoundingClientRect();
    if (b.left < a.left || b.right > a.right)
      strip.scrollBy({ left: b.left - a.left - (a.width - b.width) / 2, behavior: reduced() ? "auto" : "smooth" });
    pop(document.getElementById(t.getAttribute("aria-controls")));
  };
  tabs.forEach((t, i) => {
    t.addEventListener("click", () => select(t));
    t.addEventListener("keydown", (e) => {
      const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
      if (!d && e.key !== "Home" && e.key !== "End") return;
      e.preventDefault();
      const n = e.key === "Home" ? 0 : e.key === "End" ? tabs.length - 1 : (i + d + tabs.length) % tabs.length;
      select(tabs[n], true);
    });
  });
}

/* ---------- Dictionary ---------- */
function initDict(root) {
  const list = $("[data-dict-list]", root), form = $("[data-dict-form]", root);
  const said = $("[data-dict-said]", root), out = $("[data-dict-out]", root);
  const chips = $$("[data-say]", root);
  const words = [{ w: "Zerodha", s: "zero dha" }, { w: "Kubernetes", s: "cuban eats" }];
  let say = chips[0].dataset.say;

  const render = () => {
    let t = say;
    for (const { w, s } of words) t = t.replace(new RegExp(`\\b${esc(s).replace(/\s+/g, "\\s*")}\\b`, "gi"), w);
    const typed = clean(t);
    said.textContent = `“${say}”`;
    marked(out, typed, words.map((x) => x.w));
    return typed;
  };
  const draw = () => {
    list.replaceChildren(...words.map((x, i) => {
      const li = document.createElement("li");
      const b = document.createElement("b"); b.textContent = x.w;
      const s = document.createElement("span"); s.textContent = `sounds like “${x.s}”`;
      const rm = document.createElement("button");
      rm.type = "button"; rm.className = "fx-x"; rm.textContent = "✕";
      rm.setAttribute("aria-label", `Remove ${x.w}`);
      rm.addEventListener("click", () => { words.splice(i, 1); draw(); render(); form.elements.word.focus(); });
      li.append(b, s, rm);
      return li;
    }));
  };
  form.addEventListener("submit", (e) => {
    e.preventDefault();
    const w = form.elements.word.value.trim().replace(/[^\p{L}\p{N} .'-]/gu, "");
    const s = form.elements.sounds.value.trim().toLowerCase().replace(/[^\p{L}\p{N} ']/gu, "");
    if (!w || !s) return;
    const at = words.findIndex((x) => x.w.toLowerCase() === w.toLowerCase());
    if (at >= 0) words.splice(at, 1);
    words.push({ w, s });
    // The third chip says whatever the newest word sounds like.
    chips[2].dataset.say = `ask ${s} to review the deck`;
    chips[2].textContent = w;
    form.reset();
    draw();
    chips.forEach((c) => c.setAttribute("aria-pressed", String(c === chips[2])));
    say = chips[2].dataset.say;
    remember(render());
    pop(out);
  });
  chips.forEach((c) => c.addEventListener("click", () => {
    chips.forEach((o) => o.setAttribute("aria-pressed", String(o === c)));
    say = c.dataset.say;
    remember(render());
    pop(out);
  }));
  // Until a word is added, the third chip shows what happens without a dictionary entry.
  draw();
  render();
}

/* ---------- Learns from your fixes ---------- */
const HEARD = [
  "Our staging cluster runs on Kubernets now.",
  "Share the Grafanna dashboard with Priyanka.",
  "The Kubernets upgrade and the Grafanna alerts are done.",
];
function initLearn(root) {
  const box = $("[data-learn-words]", root), next = $("[data-learn-next]", root);
  const toast = $("[data-learn-toast]", root), hint = $("[data-learn-hint]", root);
  const learned = new Map(); // heard (lower case) -> written
  let n = 0;

  const show = () => {
    const raw = HEARD[n % HEARD.length];
    box.replaceChildren();
    raw.split(/(\s+)/).forEach((tok) => {
      if (/^\s+$/.test(tok)) { box.append(tok); return; }
      const [, word, punct] = tok.match(/^([\p{L}\p{N}'-]+)(.*)$/u) || [, tok, ""];
      const fixed = learned.get(word.toLowerCase());
      const b = document.createElement("button");
      b.type = "button"; b.className = "fx-word";
      b.textContent = fixed || word;
      if (fixed) b.classList.add("is-fixed");
      b.setAttribute("aria-label", `${fixed || word}${fixed ? ", fixed by your dictionary" : ""}. Edit`);
      b.addEventListener("click", () => edit(b, word));
      box.append(b);
      if (punct) box.append(punct);
    });
    return box.textContent;
  };
  const edit = (b, heard) => {
    const input = document.createElement("input");
    input.className = "fx-word-edit"; input.value = b.textContent; input.spellcheck = false;
    input.setAttribute("aria-label", `Correct “${b.textContent}”, then press Return`);
    input.size = Math.max(4, b.textContent.length + 2);
    b.replaceWith(input);
    input.focus(); input.select();
    let done = false;
    const commit = (keep) => {
      if (done) return; done = true;
      const v = input.value.trim().replace(/[^\p{L}\p{N}'-]/gu, "");
      if (keep && v && v !== b.textContent) {
        learned.set(heard.toLowerCase(), v);
        toast.textContent = `Learned “${v}”. Bolo will write it this way from now on.`;
        hint.textContent = "Now dictate the next one";
        pop(toast);
      }
      show();
      const again = $$(".fx-word", box).find((x) => x.textContent === (keep && v ? v : b.textContent));
      (again || next).focus();
    };
    input.addEventListener("keydown", (e) => {
      if (e.key === "Enter") { e.preventDefault(); commit(true); }
      if (e.key === "Escape") { e.preventDefault(); commit(false); }
    });
    input.addEventListener("blur", () => commit(true));
  };
  next.addEventListener("click", () => {
    n++;
    toast.textContent = learned.size ? "Your fixes were applied as Bolo typed." : "";
    remember(show());
    pop(box);
  });
  show();
}

/* ---------- Snippets ---------- */
function initSnip(root) {
  const cue = $("[data-snip-cue]", root), text = $("[data-snip-text]", root);
  const say = $("[data-snip-say]", root), echo = $("[data-snip-cue-echo]", root), out = $("[data-snip-out]", root);
  const fill = (s) => {
    const d = new Date();
    return s.replace(/\{\s*(date|time|day)\s*\}/gi, (_, k) => {
      k = k.toLowerCase();
      if (k === "date") return d.toLocaleDateString(undefined, { day: "numeric", month: "short", year: "numeric" });
      if (k === "time") return d.toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" });
      return d.toLocaleDateString(undefined, { weekday: "long" });
    });
  };
  cue.addEventListener("input", () => { echo.textContent = cue.value.trim() || "…"; });
  say.addEventListener("click", () => {
    const typed = fill(text.value);
    out.textContent = typed || "(The snippet is empty.)";
    remember(typed);
    pop(out);
  });
}

/* ---------- Command mode ---------- */
const sentences = (t) => t.replace(/\s+/g, " ").trim().split(/(?<=[.!?])\s+/).filter(Boolean);
const FILLER = /\b(so|basically|just|really|actually|i think|i just wanted to say that|you know|kind of|sort of)\b,?\s*/gi;
const REWRITE = {
  shorter: (t) => clean(t.replace(/^\s*(hey|hi)\b,?\s*/i, "").replace(FILLER, "").replace(/\bis going to\b/gi, "will")
    .replace(/\bbecause\b/gi, "as").replace(/\bthe (\w+) thing is not ready( yet)?/gi, "the $1 work isn’t ready").replace(/\bnot ready yet\b/gi, "not ready").replace(/\balso can you\b/gi, "please")),
  bullets: (t) => sentences(REWRITE.shorter(t))
    .flatMap((s) => s.replace(/[.!?]$/, "").split(/,?\s+(?:and|as|but|so)\s+(?=\p{L}+\s+\p{L})/u))
    .map((s) => "• " + s.charAt(0).toUpperCase() + s.slice(1)).join("\n"),
  formal: (t) => {
    let s = t.replace(/^\s*hey\b,?\s*(so\s+)?/i, "Hello, ").replace(FILLER, "")
      .replace(/\bcan you\b/gi, "could you please").replace(/\bthe payments thing\b/gi, "the payments work")
      .replace(/\bgonna\b/gi, "going to").replace(/\bwanna\b/gi, "want to").replace(/\byeah\b/gi, "yes")
      .replace(/\bcan't\b/gi, "cannot").replace(/\bdon't\b/gi, "do not").replace(/\bwon't\b/gi, "will not")
      .replace(/\bit's\b/gi, "it is").replace(/\bthanks\b/gi, "thank you").replace(/\bstuff\b/gi, "items");
    s = clean(s);
    return /\bcould you please\b[^.?!]*\.$/i.test(s) ? s.replace(/\.$/, "?") : s;
  },
  fix: (t) => clean(t),
};
const SAID = { shorter: "make this shorter", bullets: "turn this into bullet points", formal: "make it more formal", fix: "fix the grammar" };

function initCmd(root) {
  const ta = $("[data-cmd-text]", root), card = $("[data-cmd-card]", root), empty = $("[data-cmd-empty]", root);
  const said = $("[data-cmd-said]", root), before = $("[data-cmd-before]", root), after = $("[data-cmd-after]", root);
  const live = $("[data-cmd-live]", root);
  let range = [0, 0], result = "";
  // Keep the last selection: clicking a chip moves focus out of the textarea.
  const keep = () => { range = [ta.selectionStart, ta.selectionEnd]; };
  ["select", "keyup", "mouseup", "input"].forEach((e) => ta.addEventListener(e, keep));

  $$("[data-cmd]", root).forEach((c) => c.addEventListener("click", () => {
    let [a, b] = range;
    if (a === b) { a = 0; b = ta.value.length; }
    range = [a, b];
    const sel = ta.value.slice(a, b);
    result = REWRITE[c.dataset.cmd](sel) || sel;
    said.textContent = SAID[c.dataset.cmd];
    before.textContent = sel.trim();
    after.textContent = result;
    card.hidden = false; empty.hidden = true;
    live.textContent = `After: ${result}`;
    pop(card);
  }));
  $("[data-cmd-replace]", root).addEventListener("click", () => {
    const [a, b] = range;
    ta.value = ta.value.slice(0, a) + result + ta.value.slice(b);
    ta.focus();
    ta.setSelectionRange(a, a + result.length);
    keep();
    card.hidden = true; empty.hidden = false;
    empty.textContent = "Replaced. Select some text and try another edit.";
    live.textContent = "Replaced the selection.";
    remember(result);
  });
  $("[data-cmd-close]", root).addEventListener("click", () => {
    card.hidden = true; empty.hidden = false;
    ta.focus();
  });
}

/* ---------- Paste last (⌃⌘V) ---------- */
function initPaste(root) {
  const last = $("[data-paste-last]", root), field = $("[data-paste-field]", root);
  const btn = $("[data-paste-btn]", root), status = $("[data-paste-status]", root);
  let caret = field.value.length;
  const sync = () => { last.textContent = lastDictation; };
  ["select", "keyup", "mouseup", "input", "focus"].forEach((e) => field.addEventListener(e, () => { caret = field.selectionEnd; }));
  const paste = () => {
    const v = field.value, at = Math.min(caret, v.length);
    const pad = at && !/\s$/.test(v.slice(0, at)) ? " " : "";
    field.value = v.slice(0, at) + pad + lastDictation + v.slice(at);
    caret = at + pad.length + lastDictation.length;
    field.focus();
    field.setSelectionRange(caret, caret);
    status.textContent = "Typed your last dictation again.";
    pop(field);
  };
  field.addEventListener("keydown", (e) => {
    if (e.ctrlKey && e.metaKey && (e.key === "v" || e.key === "V" || e.code === "KeyV")) { e.preventDefault(); paste(); }
  });
  btn.addEventListener("click", paste);
  document.addEventListener("fx:dictated", sync);
  sync();
}

/* ---------- Accent: presets, any hex, or the Mac's own accent (like Settings › Appearance) ---------- */
function initAccent(root, fx) {
  const radios = $$('input[name="fx-acc"]', root), customRadio = $("[data-acc-custom-radio]", root);
  const color = $("[data-acc-color]", root), hex = $("[data-acc-hex]", root), sys = $("[data-acc-system]", root);
  const set = $("[data-acc-set]", root);
  // CSS's AccentColor is the system accent where the browser exposes it; otherwise macOS's default blue.
  const SYSTEM = CSS.supports("color", "AccentColor") ? "AccentColor" : "#0a84ff";
  let current = "#0a84ff";
  const apply = () => {
    fx.style.setProperty("--acc", sys.checked ? SYSTEM : current);
    set.classList.toggle("is-off", sys.checked);
    if (document.activeElement !== hex) { hex.value = current; hex.removeAttribute("aria-invalid"); }
    color.value = current;
  };
  const choose = (v) => { current = v; sys.checked = false; apply(); };
  radios.forEach((r) => r.addEventListener("change", () => {
    if (r.checked) choose(r === customRadio ? color.value : r.value);
  }));
  color.addEventListener("input", () => { customRadio.checked = true; choose(color.value); });
  hex.addEventListener("input", () => {
    const m = hex.value.trim().match(/^#?([0-9a-f]{6}|[0-9a-f]{3})$/i);
    hex.setAttribute("aria-invalid", String(!m));
    if (!m) return;
    const h = "#" + (m[1].length === 3 ? [...m[1]].map((x) => x + x).join("") : m[1]).toLowerCase();
    const preset = radios.find((r) => r.value === h);
    (preset || customRadio).checked = true;
    choose(h);
  });
  hex.addEventListener("blur", () => { hex.value = current; hex.removeAttribute("aria-invalid"); });
  sys.addEventListener("change", apply);
  apply();
}

export function initFeatures() {
  const fx = $("[data-fx]");
  if (!fx) return;
  initTabs(fx);
  const parts = [["[data-fx-dict]", initDict], ["[data-fx-learn]", initLearn], ["[data-fx-snip]", initSnip],
    ["[data-fx-cmd]", initCmd], ["[data-fx-paste]", initPaste], ["[data-fx-accent]", (r) => initAccent(r, fx)]];
  for (const [sel, init] of parts) {
    const r = $(sel, fx);
    if (r) try { init(r); } catch (err) { console.error(err); }
  }
}
