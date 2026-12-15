/* Home features bento: live mini-demos of the dictionary, command mode, snippets, paste last,
   learning from fixes, Hinglish and the accent colour (per-app styles live in demos.js).
   All client-side; nothing is sent anywhere. Motion drives the entrance, hover lift and the
   morphs; under reduced motion every state is shown at once. */
import { clean } from "./cleaner.js?v=202612151041";
import { $, $$, to, motion, reduced, SOFT } from "./util.js?v=202612151041";

const pop = (el) => to(el, { opacity: [0.2, 1], y: [6, 0] }, { type: "spring", stiffness: 380, damping: 28 });
const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const wait = (ms) => new Promise((r) => setTimeout(r, reduced() ? 0 : ms));
/** Run fn the first time el scrolls into view (at once without IntersectionObserver). */
function once(el, fn) {
  if (!("IntersectionObserver" in window)) return fn();
  const io = new IntersectionObserver((es) => { if (es.some((e) => e.isIntersecting)) { io.disconnect(); fn(); } }, { threshold: 0.35 });
  io.observe(el);
}

/* The last thing a demo "typed", for Paste last. */
let lastDictation = "So the launch is on Thursday, and tell Riya?";
const remember = (t) => { lastDictation = t; document.dispatchEvent(new CustomEvent("fx:dictated")); };

/* ---------- Dictionary: the misheard words morph into yours ---------- */
function initDict(root) {
  const list = $("[data-dict-list]", root), form = $("[data-dict-form]", root);
  const said = $("[data-dict-said]", root), out = $("[data-dict-out]", root);
  const chips = $$("[data-say]", root);
  const words = [{ w: "Zerodha", s: "zero dha" }, { w: "Kubernetes", s: "cuban eats" }];
  let say = chips[0].dataset.say, run = 0;

  const render = async (animate) => {
    const my = ++run, hits = [];
    let t = say;
    words.forEach(({ w, s }) => {
      t = t.replace(new RegExp(`\\b${esc(s).replace(/\s+/g, "\\s*")}\\b`, "gi"), (m) => { hits.push({ heard: m, w }); return ` xqz${hits.length - 1} `; });
    });
    const typed = clean(t);
    said.textContent = `“${say}”`;
    out.replaceChildren();
    const morphs = [];
    typed.split(/(xqz\d+)/i).forEach((part) => {
      const m = part.match(/^xqz(\d+)$/i);
      if (!m) { if (part) out.append(part); return; }
      const h = hits[+m[1]];
      const span = document.createElement("span"); span.className = "morph";
      const s = document.createElement("s"); s.textContent = h.heard;
      const mk = document.createElement("mark"); mk.textContent = h.w;
      span.append(s, mk); out.append(span); morphs.push(span);
    });
    const final = typed.replace(/xqz(\d+)/gi, (_, i) => hits[+i].w);
    if (!animate || !morphs.length || reduced()) { morphs.forEach((m) => m.classList.add("done")); return final; }
    out.setAttribute("aria-busy", "true");
    await wait(650);
    if (my !== run) return final;
    morphs.forEach((m) => m.classList.add("done"));
    const M = motion();
    if (M) M.animate($$("mark", out), { opacity: [0, 1], scale: [0.6, 1], y: [6, 0] }, { type: "spring", stiffness: 420, damping: 22, delay: M.stagger(0.08) });
    out.removeAttribute("aria-busy");
    return final;
  };
  const draw = () => {
    list.replaceChildren(...words.map((x, i) => {
      const li = document.createElement("li");
      const b = document.createElement("b"); b.textContent = x.w;
      const s = document.createElement("span"); s.textContent = `“${x.s}”`;
      const rm = document.createElement("button");
      rm.type = "button"; rm.className = "fx-x"; rm.textContent = "✕";
      rm.setAttribute("aria-label", `Remove ${x.w}`);
      rm.addEventListener("click", () => { words.splice(i, 1); draw(); render(true); form.elements.word.focus(); });
      li.append(b, s, rm);
      return li;
    }));
  };
  const pick = (c) => {
    chips.forEach((o) => o.setAttribute("aria-pressed", String(o === c)));
    say = c.dataset.say;
    render(true).then(remember);
  };
  form.addEventListener("submit", (e) => {
    e.preventDefault();
    const w = form.elements.word.value.trim().replace(/[^\p{L}\p{N} .'-]/gu, "");
    const s = form.elements.sounds.value.trim().toLowerCase().replace(/[^\p{L}\p{N} ']/gu, "");
    if (!w || !s) return;
    const at = words.findIndex((x) => x.w.toLowerCase() === w.toLowerCase());
    if (at >= 0) words.splice(at, 1);
    words.push({ w, s });
    chips[2].dataset.say = `ask ${s} to review the deck`;
    chips[2].textContent = w;
    form.reset();
    draw();
    pick(chips[2]);
  });
  chips.forEach((c) => c.addEventListener("click", () => pick(c)));
  draw();
  render(false);
  // Play the morph once when the tile comes into view (quietly: nothing was asked for yet).
  once(root, () => { out.setAttribute("aria-live", "off"); render(true).then(() => out.setAttribute("aria-live", "polite")); });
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
    box.replaceChildren();
    HEARD[n % HEARD.length].split(/(\s+)/).forEach((tok) => {
      if (/^\s+$/.test(tok)) { box.append(tok); return; }
      const [, word, punct] = tok.match(/^([\p{L}\p{N}'-]+)(.*)$/u) || [, tok, ""];
      const fixed = learned.get(word.toLowerCase());
      const b = document.createElement("button");
      b.type = "button"; b.className = "fx-word";
      b.textContent = fixed || word;
      if (fixed) b.classList.add("is-fixed");
      b.setAttribute("aria-label", `${fixed || word}${fixed ? ", fixed from what you taught Bolo" : ""}. Edit`);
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
        toast.textContent = `Learned “${v}”.`;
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
    toast.textContent = learned.size ? "Your fixes, applied as Bolo typed." : "";
    remember(show());
    const M = motion();
    if (M) M.animate($$(".is-fixed", box), { scale: [0.7, 1] }, { type: "spring", stiffness: 420, damping: 20 });
    pop(box);
  });
  show();
}

/* ---------- Snippets: the cue unfolds into the block ---------- */
const SNIPPET = "Standup, {day} {date}\nYesterday: finished the onboarding copy\nToday: review the pricing page\nBlockers: none";
function fillTokens(s) {
  const d = new Date();
  return s.replace(/\{\s*(date|time|day)\s*\}/gi, (_, k) => {
    k = k.toLowerCase();
    if (k === "date") return d.toLocaleDateString(undefined, { day: "numeric", month: "short", year: "numeric" });
    if (k === "time") return d.toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" });
    return d.toLocaleDateString(undefined, { weekday: "long" });
  });
}
function initSnip(root) {
  const say = $("[data-snip-say]", root), out = $("[data-snip-out]", root);
  const play = () => {
    const text = fillTokens(SNIPPET);
    out.replaceChildren(...text.split("\n").map((l) => { const s = document.createElement("span"); s.textContent = l; return s; }));
    const M = motion();
    if (M) M.animate($$("span", out), { opacity: [0, 1], x: [-10, 0] }, { ...SOFT, delay: M.stagger(0.09) });
    return text;
  };
  say.addEventListener("click", () => remember(play()));
  once(root, () => { out.setAttribute("aria-live", "off"); play(); setTimeout(() => out.setAttribute("aria-live", "polite"), 50); });
}

/* ---------- Hinglish: Roman text appears as it's spoken ---------- */
const HI = ["kya kar rahe ho bhai comma kal milte hain question mark", "kal ki sync 3 baje… nahi, 4 baje kar do", "deck ready hai comma bas review baaki hai yaar"];
function initHi(root) {
  const btn = $("[data-hi-play]", root), label = $("[data-hi-label]", root), out = $("[data-hi-out]", root);
  let n = 0, run = 0;
  const play = async () => {
    const my = ++run, raw = HI[n++ % HI.length];
    out.setAttribute("aria-busy", "true");
    out.classList.add("is-live"); out.replaceChildren();
    label.textContent = "Listening…";
    for (const w of raw.split(" ")) {
      if (my !== run) return;
      const s = document.createElement("span"); s.textContent = w + " ";
      out.append(s);
      to(s, { opacity: [0, 1], y: [8, 0] }, { type: "spring", stiffness: 500, damping: 30 });
      await wait(170);
    }
    await wait(250);
    if (my !== run) return;
    const text = clean(raw);
    out.classList.remove("is-live");
    out.textContent = text;
    out.removeAttribute("aria-busy");
    pop(out);
    label.textContent = "Speak another";
    remember(text);
  };
  btn.addEventListener("click", play);
  out.textContent = clean(HI[0]);
  once(root, () => { out.setAttribute("aria-live", "off"); play().then(() => out.setAttribute("aria-live", "polite")); });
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
    const opening = card.hidden;
    card.hidden = false; empty.hidden = true;
    live.textContent = `After: ${result}`;
    if (opening) to(card, { opacity: [0, 1], y: [14, 0], scale: [0.97, 1] }, { type: "spring", stiffness: 360, damping: 26 });
    else to(after, { opacity: [0.2, 1], x: [8, 0] }, { type: "spring", stiffness: 400, damping: 28 });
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
    pop(ta);
    remember(result);
  });
  $("[data-cmd-close]", root).addEventListener("click", () => {
    card.hidden = true; empty.hidden = false;
    ta.focus();
  });
}

/* ---------- Paste last (⌃⌘V): the keycaps press and the text types itself ---------- */
function initPaste(root) {
  const last = $("[data-paste-last]", root), field = $("[data-paste-field]", root);
  const btn = $("[data-paste-btn]", root), status = $("[data-paste-status]", root);
  let caret = field.value.length, typing = 0;
  const showLast = () => { last.textContent = lastDictation; status.replaceChildren("Last: “", last, "”"); };
  ["select", "keyup", "mouseup", "input", "focus"].forEach((e) => field.addEventListener(e, () => { if (!typing) caret = field.selectionEnd; }));
  const paste = async () => {
    const my = ++typing;
    const M = motion();
    if (M) M.animate($$("kbd", btn), { y: [0, 4, 0] }, { duration: 0.28, delay: M.stagger(0.05) });
    const v = field.value, at = Math.min(caret, v.length);
    const text = (at && !/\s$/.test(v.slice(0, at)) ? " " : "") + lastDictation;
    const head = v.slice(0, at), tail = v.slice(at);
    status.textContent = "Typing your last dictation again…";
    if (!reduced()) for (let i = 1; i < text.length; i += 2) {
      if (my !== typing) return;
      field.value = head + text.slice(0, i) + tail;
      await new Promise((r) => setTimeout(r, 12));
    }
    field.value = head + text + tail;
    caret = at + text.length;
    typing = 0;
    field.focus();
    field.setSelectionRange(caret, caret);
    status.textContent = "Typed your last dictation again.";
  };
  field.addEventListener("keydown", (e) => {
    if (e.ctrlKey && e.metaKey && (e.key === "v" || e.key === "V" || e.code === "KeyV")) { e.preventDefault(); paste(); }
  });
  btn.addEventListener("click", paste);
  document.addEventListener("fx:dictated", () => { if (!typing) showLast(); });
  showLast();
}

/* ---------- Accent: presets, any hex, or the Mac's own accent (like Settings › Appearance) ---------- */
function initAccent(root, grid) {
  const radios = $$('input[name="fx-acc"]', root), customRadio = $("[data-acc-custom-radio]", root);
  const color = $("[data-acc-color]", root), hex = $("[data-acc-hex]", root), sys = $("[data-acc-system]", root);
  const set = $("[data-acc-set]", root);
  // CSS's AccentColor is the system accent where the browser exposes it; otherwise macOS's default blue.
  const SYSTEM = CSS.supports("color", "AccentColor") ? "AccentColor" : "#0a84ff";
  let current = "#0a84ff";
  const apply = () => {
    grid.style.setProperty("--acc", sys.checked ? SYSTEM : current);
    set.classList.toggle("is-off", sys.checked);
    hex.closest(".hexfield").classList.toggle("is-off", sys.checked);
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

/* ---------- Bento entrance and hover lift ---------- */
function initBento(grid) {
  const M = motion();
  if (!M) return;
  const tiles = $$("[data-tile]", grid);
  grid.setAttribute("data-stagger", ""); // CSS hides the tiles until they animate in
  let shown = false;
  const reveal = () => { grid.removeAttribute("data-stagger"); };
  M.inView(grid, () => {
    if (shown) return; shown = true;
    const anim = M.animate(tiles, { opacity: [0, 1], y: [28, 0], scale: [0.97, 1] }, { ...SOFT, delay: M.stagger(0.06) });
    anim.then(reveal, reveal);
    // Safety net, as in fx.js: never leave a tile invisible if animation frames don't run.
    setTimeout(() => { reveal(); tiles.forEach((t) => { t.style.opacity = "1"; t.style.transform = "none"; }); }, 2400);
  }, { amount: 0.05 });
  const sp = { type: "spring", stiffness: 380, damping: 26 };
  M.hover(tiles, (el) => { M.animate(el, { y: -4 }, sp); return () => M.animate(el, { y: 0 }, sp); });
  M.press(".snip-cue, .keycaps", (el) => { M.animate(el, { scale: 0.95 }, sp); return () => M.animate(el, { scale: 1 }, sp); });
}

export function initFeatures() {
  const grid = $("[data-bento]");
  if (!grid) return;
  const parts = [["[data-fx-dict]", initDict], ["[data-fx-learn]", initLearn], ["[data-fx-snip]", initSnip],
    ["[data-fx-hi]", initHi], ["[data-fx-cmd]", initCmd], ["[data-fx-paste]", initPaste], ["[data-fx-accent]", (r) => initAccent(r, grid)]];
  for (const [sel, init] of parts) {
    const r = $(sel, grid);
    if (r) try { init(r); } catch (err) { console.error(err); }
  }
  try { initBento(grid); } catch (err) { console.error(err); grid.removeAttribute("data-stagger"); }
}
