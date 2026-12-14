/* Section demos: cleanup playground, per-app styles, Hinglish comparison,
   privacy network panel, model picker. All client-side; nothing is sent anywhere. */
import { clean, diffWords } from "./cleaner.js?v=202612150153";
import { $, $$, motion, reduced, to, initSeg } from "./util.js?v=202612150153";

const pop = (el) => to(el, { opacity: [0.2, 1], y: [6, 0] }, { type: "spring", stiffness: 380, damping: 28 });

/* ---------- Cleanup playground ---------- */
export function initPlayground() {
  const root = $("[data-playground]");
  if (!root) return;
  const input = $("[data-pg-input]", root), output = $("[data-pg-output]", root), diff = $("[data-pg-diff]", root);
  let timer = 0;
  const render = () => {
    const out = clean(input.value);
    output.textContent = out || "…";
    diff.replaceChildren();
    for (const part of diffWords(input.value, out)) {
      if (part.t === "ins") continue; // the output shows additions; the diff marks what you said
      const node = part.t === "same" ? document.createTextNode(part.w) : document.createElement(part.t === "del" ? "del" : "ins");
      if (part.t !== "same") node.textContent = part.w;
      diff.append(node, " ");
    }
  };
  input.addEventListener("input", () => { clearTimeout(timer); timer = setTimeout(render, 80); });
  $$("[data-example]", root).forEach((chip) => chip.addEventListener("click", () => {
    input.value = chip.dataset.example;
    render();
    pop(output);
  }));
  render();
}

/* ---------- Per-app styles + spelling ---------- */
const STYLE_RAW = "hey can you send me the colour palette and the 150000 budget by friday question mark i want to organise the launch deck";
const SPELL = { us: [[/colour/g, "color"], [/organise/g, "organize"]], uk: [], in: [] };

function styled(style, variant) {
  let s = clean(STYLE_RAW);
  for (const [a, b] of SPELL[variant]) s = s.replace(a, b);
  if (style === "code") return s.toLowerCase().replace(/^hey /, "").replace(/[?.,]/g, "");
  s = s.replace("150000", new Intl.NumberFormat(variant === "in" ? "en-IN" : "en-US").format(150000));
  if (style === "mail") return s.replace(/^Hey /, "Hi, ");
  if (style === "slack") return s.replace(/^Hey /, "Hey, ").replace(/\.$/, "");
  return s.replace(/^Hey /, "hey ").replace(/\? I /, "? i ").replace(/\.$/, ""); // WhatsApp
}

export function initStyles() {
  const root = $("[data-styles]");
  if (!root) return;
  const out = $("[data-style-out]", root);
  let style = "mail", variant = "uk";
  const render = () => {
    out.textContent = styled(style, variant);
    out.classList.toggle("code", style === "code");
    pop(out);
  };
  initSeg($(".seg", root), (b) => { style = b.dataset.style; render(); });
  const chips = $$("[data-variant]", root);
  chips.forEach((c) => c.addEventListener("click", () => {
    variant = c.dataset.variant;
    chips.forEach((o) => o.setAttribute("aria-pressed", String(o === c)));
    render();
  }));
  out.textContent = styled(style, variant);
}

/* ---------- Hinglish illustration ---------- */
const ENGINE = {
  en: "Kya car a hey, ho bye. Cal mill tea hen.",
  hi: "Kya kar rahe ho bhai, kal milte hain?",
};
export function initHinglish() {
  const root = $("[data-hinglish]");
  if (!root) return;
  const out = $("[data-engine-out]", root);
  initSeg($(".seg", root), (b) => {
    out.textContent = ENGINE[b.dataset.engine];
    out.classList.toggle("garbled", b.dataset.engine === "en");
    pop(out);
  });
}

/* ---------- Privacy: network panel ---------- */
export function initNet() {
  const root = $("[data-net]");
  if (!root) return;
  const run = $("[data-net-run]", root), bytes = $("[data-net-bytes]", root), status = $("[data-net-status]", root);
  const local = $("[data-net-local]", root), wire = $("[data-net-wire]", root), dots = $$("i", wire);
  run.addEventListener("click", () => {
    run.disabled = true;
    const before = performance.getEntriesByType("resource").length;
    local.classList.add("on");
    local.textContent = "Recognising and cleaning up on device…";
    status.textContent = "Running…";
    const M = motion();
    const w = Math.max(0, wire.offsetWidth - 10);
    dots.forEach((d, i) => {
      if (M) M.animate(d, { x: [0, w], opacity: [0, 1, 1, 0] }, { duration: 1.1, delay: i * 0.28, repeat: 1, ease: "linear" });
      else if (!reduced() && d.animate) d.animate(
        [{ transform: "translateX(0)", opacity: 0 }, { opacity: 1, offset: 0.2 }, { opacity: 1, offset: 0.8 }, { transform: `translateX(${w}px)`, opacity: 0 }],
        { duration: 1100, delay: i * 280, iterations: 2 });
    });
    setTimeout(() => {
      const made = performance.getEntriesByType("resource").length - before;
      bytes.textContent = "0";
      local.textContent = "Done on device";
      status.textContent = made === 0
        ? "Finished. This page made 0 network requests during the demo, and Bolo’s lane sent 0 bytes."
        : `Finished. This page loaded ${made} of its own files during the demo; Bolo’s lane sent 0 bytes.`;
      run.disabled = false;
    }, reduced() ? 0 : 2700);
  });
}

/* ---------- Model picker ---------- */
const SUMMARY = {
  en: "For English, Bolo runs Parakeet v2 (about 480 MB) or Apple’s built-in speech.",
  in: "For Indian English, Bolo runs Parakeet v2 (about 480 MB) or Apple’s built-in speech.",
  hi: "For Hinglish, Bolo uses Apple’s built-in speech recognition, so there’s nothing to download. A dedicated Bolo Hinglish model is planned.",
};
export function initModels() {
  const root = $("[data-models]");
  if (!root) return;
  const rows = $$("[data-langs]", root), sum = $("[data-models-summary]", root);
  const apply = (lang) => {
    rows.forEach((r) => r.classList.toggle("dim", !r.dataset.langs.split(" ").includes(lang)));
    sum.textContent = SUMMARY[lang];
  };
  initSeg($(".seg", root), (b) => { apply(b.dataset.lang); pop(sum); });
  apply("en");
}
