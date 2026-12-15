/* Install page: the six-step stepper and the copy button. */
import { $, $$, to } from "./util.js?v=202612151032";

const stepper = $("[data-stepper]");
if (stepper) {
  const tabs = $$('[role="tab"]', stepper);
  const panels = tabs.map((t) => document.getElementById(t.getAttribute("aria-controls")));
  const prev = $("[data-step-prev]", stepper), next = $("[data-step-next]", stepper);
  const status = $("[data-step-status]", stepper);
  let i = 0;
  const show = (n, focus) => {
    i = Math.max(0, Math.min(tabs.length - 1, n));
    tabs.forEach((t, k) => {
      t.setAttribute("aria-selected", String(k === i));
      t.tabIndex = k === i ? 0 : -1;
      panels[k].hidden = k !== i;
    });
    to($(".mock > *", panels[i]), { opacity: [0, 1], y: [12, 0], scale: [0.97, 1] }, { type: "spring", stiffness: 300, damping: 26 });
    prev.disabled = i === 0;
    next.disabled = i === tabs.length - 1;
    status.textContent = "Step " + (i + 1) + " of " + tabs.length + ": " + $("h3", panels[i]).textContent.replace(/^\d+\.\s*/, "");
    if (focus) tabs[i].focus();
  };
  tabs.forEach((t, k) => {
    t.addEventListener("click", () => show(k));
    t.addEventListener("keydown", (e) => {
      const move = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
      if (move) { e.preventDefault(); show((i + move + tabs.length) % tabs.length, true); }
      else if (e.key === "Home") { e.preventDefault(); show(0, true); }
      else if (e.key === "End") { e.preventDefault(); show(tabs.length - 1, true); }
    });
  });
  prev.addEventListener("click", () => show(i - 1));
  next.addEventListener("click", () => show(i + 1));
  prev.disabled = true;
}

$$("[data-copy]").forEach((btn) => {
  btn.addEventListener("click", async () => {
    const target = $(btn.dataset.copy);
    const out = btn.closest(".card")?.querySelector("[data-copy-status]");
    try {
      await navigator.clipboard.writeText(target.textContent);
      btn.textContent = "Copied";
      if (out) out.textContent = "Copied to the clipboard.";
    } catch {
      // Clipboard blocked: select the text so it can be copied by hand.
      const r = document.createRange();
      r.selectNodeContents(target);
      const sel = getSelection();
      sel.removeAllRanges();
      sel.addRange(r);
      if (out) out.textContent = "Selected. Press ⌘C to copy.";
    }
    setTimeout(() => { btn.textContent = "Copy"; }, 2000);
  });
});
