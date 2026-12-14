/* Models page: "Which models will I download?" picker (language x macOS version). */
import { $, $$, initSeg } from "./util.js?v=202612150124";

// Sizes in MB. Hinglish on macOS 27: Apple Speech's Hindi model writes Roman-script Hinglish there,
// so Whisper Apex becomes optional. TODO(confirm) before launch, together with the app's defaults.
const M = {
  parakeet: ["Parakeet v2 (speech, English)", 480],
  apex: ["Whisper Hindi2Hinglish Apex (speech, Hinglish)", 800],
  appleHi: ["Apple Speech, Hindi (speech, Hinglish)", 0],
  fm: ["Apple Foundation Models (English cleanup)", 0],
  qwen: ["Qwen 2B 4-bit (Hinglish cleanup, in testing)", 1100],
};

function plan(lang, os) {
  const need = [], optional = [];
  if (lang !== "hi") need.push(M.parakeet, M.fm);
  if (lang === "hi" || lang === "both") {
    if (os === "27") { need.push(M.appleHi); optional.push(M.apex); }
    else need.push(M.apex);
    optional.push(M.qwen);
  }
  return { need, optional };
}

const fmt = (mb) => (mb === 0 ? "Built in" : mb >= 800 ? `about ${(mb / 1000).toFixed(1)} GB` : `about ${mb} MB`);
const total = (mb) => (mb === 0 ? "0 MB" : mb >= 1000 ? `${(mb / 1000).toFixed(1)} GB` : `${mb} MB`);

const root = $("[data-picker]");
if (root) {
  const state = { lang: "en", os: "26" };
  const render = () => {
    const { need, optional } = plan(state.lang, state.os);
    const sum = need.reduce((a, m) => a + m[1], 0);
    $("[data-pick-total]", root).textContent = total(sum);
    $("[data-pick-sub]", root).textContent = sum === 0 ? "to download: everything you need is built in" : "to download, once";
    const li = (m, opt) => `<li${opt ? ' class="optional"' : ""}><span>${m[0]}${opt ? " · optional" : ""}</span><span>${fmt(m[1])}</span></li>`;
    $("[data-pick-list]", root).innerHTML = need.map((m) => li(m)).join("") + optional.map((m) => li(m, true)).join("");
  };
  $$("[data-pick]", root).forEach((seg) => initSeg(seg, (b) => { state[seg.dataset.pick] = b.dataset.v; render(); }));
  render();
}
