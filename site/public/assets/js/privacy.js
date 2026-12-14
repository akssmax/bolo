/* Privacy page: the clickable data-flow diagram. */
import { $, $$, to } from "./util.js?v=202612150431";

const STEPS = {
  "fs-mic": ["Microphone", "Bolo listens only while you hold fn, or in hands-free mode until you stop it. macOS shows its orange microphone dot whenever Bolo is listening, so you can always see it."],
  "fs-mem": ["Memory", "The audio goes into your Mac’s memory for the length of one dictation. It is never written to a file, and it’s gone as soon as the text is ready."],
  "fs-model": ["On-device model", "A speech model on your Mac turns the audio into words: Parakeet runs inside Bolo, mostly on the Neural Engine, and Apple Speech runs in a macOS service on the same Mac. No audio is uploaded."],
  "fs-text": ["Clean text", "Bolo’s cleanup rules remove fillers, apply corrections like “scratch that” and fix punctuation, on your Mac. For English it can also use Apple’s on-device Foundation Models. The text is saved to your local history, which you can clear."],
  "fs-paste": ["Paste", "Bolo puts the text on the clipboard for a moment, marked as temporary so clipboard managers skip it, presses paste for you, then restores what was on your clipboard before."],
};

const flow = $("[data-flow]");
if (flow) {
  const tabs = $$('[role="tab"]', flow);
  const detail = $("[data-flow-detail]", flow);
  let i = 0;
  const show = (n, focus) => {
    i = (n + tabs.length) % tabs.length;
    tabs.forEach((t, k) => { t.setAttribute("aria-selected", String(k === i)); t.tabIndex = k === i ? 0 : -1; });
    const [title, text] = STEPS[tabs[i].id];
    detail.setAttribute("aria-labelledby", tabs[i].id);
    $("h3", detail).textContent = title;
    $("p", detail).textContent = text;
    to(detail, { opacity: [0.4, 1], y: [6, 0] }, { type: "spring", stiffness: 380, damping: 30 });
    if (focus) tabs[i].focus();
  };
  tabs.forEach((t, k) => {
    t.addEventListener("click", () => show(k));
    t.addEventListener("keydown", (e) => {
      const move = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
      if (move) { e.preventDefault(); show(i + move, true); }
      else if (e.key === "Home") { e.preventDefault(); show(0, true); }
      else if (e.key === "End") { e.preventDefault(); show(tabs.length - 1, true); }
    });
  });
  detail.setAttribute("aria-labelledby", tabs[0].id);
}
