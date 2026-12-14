/* Models page: "Which models will I download?" picker (by language). */
import { $, $$, initSeg } from "./util.js?v=202612150153";

// [name, download MB, made by, source URL, memory while in use]. Memory is from bench/RESULTS.md
// (M5, 16 GB); Apple's models run in macOS services, so their memory is outside Bolo's process.
const M = {
  parakeet: ["Parakeet v2 (speech, English)", 480, "NVIDIA", "https://huggingface.co/nvidia/parakeet-tdt-0.6b-v2", "about 70–100 MB (up to 500 MB while it first loads)"],
  appleHi: ["Apple Speech (speech, Hinglish)", 0, "Apple", "https://developer.apple.com/documentation/speech", "in a macOS service: about 80–145 MB today, 370–420 MB with the Hindi recogniser coming next"],
  fm: ["Apple Foundation Models (English cleanup)", 0, "Apple", "https://developer.apple.com/documentation/foundationmodels", "managed by macOS, outside Bolo"],
};

function plan(lang) {
  const need = [];
  if (lang !== "hi") need.push(M.parakeet, M.fm);
  if (lang === "hi" || lang === "both") need.push(M.appleHi);
  return { need, optional: [] };
}

const fmt = (mb) => (mb === 0 ? "Built in" : mb >= 800 ? `about ${(mb / 1000).toFixed(1)} GB` : `about ${mb} MB`);
const total = (mb) => (mb === 0 ? "0 MB" : mb >= 1000 ? `${(mb / 1000).toFixed(1)} GB` : `${mb} MB`);

const root = $("[data-picker]");
if (root) {
  const state = { lang: "en" };
  const render = () => {
    const { need, optional } = plan(state.lang);
    const sum = need.reduce((a, m) => a + m[1], 0);
    $("[data-pick-total]", root).textContent = total(sum);
    $("[data-pick-sub]", root).textContent = sum === 0 ? "to download: everything you need is built in" : "to download, once";
    const li = (m, opt) => `<li${opt ? ' class="optional"' : ""}><span class="pick-name">${m[0]}${opt ? " · optional" : ""}</span><span class="pick-size">${fmt(m[1])}</span>` +
      `<span class="pick-meta">By ${m[2]} · <a href="${m[3]}" rel="noopener">Source<span class="visually-hidden"> for ${m[0]}</span> ↗</a><br>Memory: ${m[4]}</span></li>`;
    $("[data-pick-list]", root).innerHTML = need.map((m) => li(m)).join("") + optional.map((m) => li(m, true)).join("");
  };
  $$("[data-pick]", root).forEach((seg) => initSeg(seg, (b) => { state[seg.dataset.pick] = b.dataset.v; render(); }));
  render();
}
