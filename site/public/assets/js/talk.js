/* Hero demo: hold to talk. The speech is simulated (no microphone, no Web Speech API);
   the cleanup is real (cleaner.js). Hold the button (mouse, touch, Space/Enter, or fn where
   the browser reports it); let go to insert; Esc or a hold under 0.3 s cancels. */
import { clean } from "./cleaner.js?v=202612150413";
import { $, $$, motion, reduced } from "./util.js?v=202612150413";

const SCRIPTS = [
  { app: "Messages", to: "Team", raw: "um can we move the sync to 3 pm, actually 4 pm, and uh send the deck to Riya question mark" },
  { app: "Slack", to: "#launch", raw: "basically, we'll prepone the review to monday, and I I will share the updated timeline by EOD" },
  { app: "WhatsApp", to: "Rohan", raw: "kal ki meeting 3 baje… nahi, 4 baje kar do yaar" },
  { app: "Notes", to: "Tonight", raw: "groceries for tonight colon first tomatoes second paneer and third um rice" },
  { app: "Mail", to: "Priya", raw: "sure, here's a time to talk colon insert my booking link",
    snippet: [/\binsert my booking link\b/i, "pick any 30 minutes that suit you at example.com/book"] },
];
const MIN_HOLD = 300;   // ms; shorter holds cancel, like a tap in the app
const WORD_MS = 150;    // pace of the simulated speech
const CLEAN_MS = 320;   // "Cleaning up…"
const TYPE_MS = 16;     // per character

export function initTalk() {
  const root = $("[data-talk]");
  if (!root) return;
  const el = {
    hold: $("[data-hold]", root), label: $("[data-hold-label]", root),
    app: $("[data-talk-app]", root), to: $("[data-talk-to]", root),
    out: $("[data-talk-out]", root), ph: $("[data-talk-ph]", root),
    said: $("[data-talk-said]", root), saidBox: $("[data-said-box]", root),
    pill: $("[data-pill]", root), status: $("[data-pill-status]", root),
    bars: $$("[data-bars] i", root), live: $("[data-talk-status]", root),
    chips: $$("[data-script]", root),
  };
  el.out.setAttribute("aria-live", "off"); // announce the final text once, via the status region
  const typed = document.createElement("span");
  el.out.insertBefore(typed, el.out.querySelector(".caret"));
  document.documentElement.classList.add("js-ready");

  let idx = 0, state = "idle", run = 0, t0 = 0, words = [], spoken = 0;
  let wordTimer = 0, levelTimer = 0, clockTimer = 0;

  // Shared with the hero's WebGL field (gl.js): it ripples while listening.
  const voice = (window.__boloVoice = { listening: false, level: 0 });
  const setState = (s) => { state = s; root.dataset.state = s; voice.listening = s === "listening"; };
  const announce = (msg) => { el.live.textContent = ""; setTimeout(() => (el.live.textContent = msg), 30); };

  function pickScript(i) {
    idx = i;
    el.chips.forEach((c, n) => c.setAttribute("aria-pressed", String(n === i)));
    el.app.textContent = SCRIPTS[i].app;
    el.to.textContent = SCRIPTS[i].to;
  }
  el.chips.forEach((c, i) => c.addEventListener("click", () => { if (state === "idle") pickScript(i); }));

  function hud(show) {
    const M = motion();
    if (!M) return; // CSS handles it from data-state
    if (show) {
      M.animate(el.saidBox, { opacity: [0, 1], scale: [0.9, 1], y: [8, 0] }, { type: "spring", stiffness: 520, damping: 26 });
      M.animate(el.pill, { scale: [0.94, 1.04, 1] }, { duration: 0.35 });
    } else {
      M.animate(el.saidBox, { opacity: 0, scale: 0.95 }, { duration: 0.18 });
    }
  }

  function bars(level) {
    voice.level = level;
    const M = motion();
    el.bars.forEach((b, i) => {
      const shape = 0.45 + 0.55 * Math.abs(Math.sin(i * 1.7 + performance.now() / 240));
      const v = Math.max(0.12, Math.min(1, level * shape * (0.7 + Math.random() * 0.5)));
      if (M) M.animate(b, { scaleY: v }, { type: "spring", stiffness: 700, damping: 20 });
      else b.style.transform = `scaleY(${reduced() ? 0.5 : v})`;
    });
  }

  function stopTimers() { clearInterval(wordTimer); clearInterval(levelTimer); clearInterval(clockTimer); }

  function start() {
    if (state === "typing") finishTyping();
    if (state !== "idle") return;
    run++;
    setState("listening");
    t0 = performance.now();
    // Spoken commands stream in as one unit, so "question mark" never arrives half-said.
    words = SCRIPTS[idx].raw.replace(/\b(question|exclamation) mark\b|\bnew (line|paragraph)\b|\bfull stop\b/gi, (m) => m.replace(" ", "\u00a0")).split(" ");
    spoken = reduced() ? words.length : 0;
    el.said.textContent = reduced() ? words.join(" ") : "";
    el.status.classList.remove("shimmer");
    el.status.textContent = "0:00";
    el.label.textContent = "Listening… let go to insert";
    hud(true);
    if (!reduced()) {
      wordTimer = setInterval(() => {
        if (spoken < words.length) el.said.textContent = words.slice(0, ++spoken).join(" ");
      }, WORD_MS);
    }
    levelTimer = setInterval(() => bars(spoken < words.length ? 0.55 + Math.random() * 0.45 : 0.14), 110);
    clockTimer = setInterval(() => {
      const s = Math.floor((performance.now() - t0) / 1000);
      el.status.textContent = `0:${String(s).padStart(2, "0")}`;
    }, 250);
    bars(0.6);
    announce("Listening. Release to insert.");
  }

  function cancel(msg) {
    if (state !== "listening" && state !== "cleaning") return;
    run++;
    stopTimers();
    bars(0.12);
    hud(false);
    setState("idle");
    el.status.classList.remove("shimmer");
    el.status.textContent = "Ready";
    el.label.textContent = "Hold to talk";
    announce(msg);
  }

  function stop() {
    if (state !== "listening") return;
    if (performance.now() - t0 < MIN_HOLD) return cancel("Cancelled. Hold the button while you speak.");
    const said = words.slice(0, spoken).join(" ").replace(/\u00a0/g, " ");
    if (!said) return cancel("Cancelled. Nothing was said.");
    stopTimers();
    bars(0.12);
    const my = run;
    setState("cleaning");
    el.status.textContent = "Cleaning up…";
    el.status.classList.add("shimmer");
    el.label.textContent = "Cleaning up…";
    const sc = SCRIPTS[idx];
    const raw = sc.snippet ? said.replace(sc.snippet[0], sc.snippet[1]) : said;
    const text = clean(raw, sc.snippet ? { finalStop: false } : {});
    setTimeout(() => {
      if (my !== run) return;
      hud(false);
      el.status.classList.remove("shimmer");
      el.status.textContent = "Inserted";
      typeOut(text, my);
    }, reduced() ? 0 : CLEAN_MS);
  }

  let pending = "";
  function typeOut(text, my) {
    setState("typing");
    el.label.textContent = "Hold to talk";
    if (el.ph) { el.ph.remove(); el.ph = null; }
    typed.textContent = "";
    pending = text;
    announce(`Bolo typed: ${text}`);
    if (reduced()) return finishTyping();
    let i = 0;
    const tick = () => {
      if (my !== run || state !== "typing") return;
      i += text.length > 80 ? 2 : 1;
      typed.textContent = text.slice(0, i);
      if (i < text.length) setTimeout(tick, TYPE_MS);
      else finishTyping();
    };
    tick();
  }
  function finishTyping() {
    typed.textContent = pending;
    el.status.textContent = "Ready";
    setState("idle");
    pickScript((idx + 1) % SCRIPTS.length);
  }

  // Pointer (mouse and touch)
  el.hold.addEventListener("pointerdown", (e) => {
    if (e.button !== 0) return;
    e.preventDefault();
    try { el.hold.setPointerCapture(e.pointerId); } catch (_) { /* synthetic or already released */ }
    start();
  });
  const up = () => stop();
  el.hold.addEventListener("pointerup", up);
  el.hold.addEventListener("pointercancel", () => cancel("Cancelled."));
  el.hold.addEventListener("contextmenu", (e) => e.preventDefault());

  // Keyboard: Space or Enter on the button; fn anywhere in the demo (where reported).
  const isTalkKey = (e, onButton) => (onButton && (e.key === " " || e.key === "Enter")) || e.key === "Fn";
  root.addEventListener("keydown", (e) => {
    if (e.key === "Escape") return cancel("Cancelled.");
    if (!isTalkKey(e, e.target === el.hold)) return;
    e.preventDefault();
    if (!e.repeat) start();
  });
  root.addEventListener("keyup", (e) => {
    if (!isTalkKey(e, e.target === el.hold)) return;
    e.preventDefault();
    stop();
  });
  document.addEventListener("keydown", (e) => { if (e.key === "Escape") cancel("Cancelled."); });
  el.hold.addEventListener("blur", () => { if (state === "listening") stop(); });

  pickScript(0);
  el.status.textContent = "Ready";
  bars(0.12);
}
