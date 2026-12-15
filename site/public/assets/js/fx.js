/* Motion effects: hero entrance, scroll reveals, glow parallax, button springs, FAQ.
   Transform and opacity only; nothing animates blur. Skipped entirely under reduced motion. */
import { $, $$, motion, SOFT } from "./util.js?v=202612151153";

export function initFx() {
  const M = motion();
  if (!M) { document.documentElement.classList.remove("js-motion"); return; }
  window.__boloMotionStarted = true;
  const { animate, inView, scroll, stagger, hover, press } = M;

  // Safety net: if the browser never runs the animation frames (some GPU-less or throttled
  // setups), an entrance can stall at opacity 0. Whatever hasn't finished in time is shown as is.
  const settle = (els, anim, ms) => {
    let done = false;
    anim.then(() => { done = true; }, () => {});
    setTimeout(() => {
      if (done) return;
      try { anim.stop(); } catch (e) {}
      for (const el of [].concat(els)) { el.style.opacity = "1"; el.style.transform = "none"; }
    }, ms);
  };

  // Hero entrance: staggered springs.
  const enter = $$("[data-enter]");
  settle(enter, animate(enter, { opacity: [0, 1], y: [24, 0] }, { ...SOFT, delay: stagger(0.08, { startDelay: 0.05 }) }), 2500);

  // Scroll reveals, once each.
  const seen = new WeakSet();
  inView("[data-reveal]", (el) => {
    if (seen.has(el)) return;
    seen.add(el);
    settle(el, animate(el, { opacity: [0, 1], y: [20, 0] }, SOFT), 2000);
  }, { amount: 0, margin: "0px 0px -10% 0px" }); // any part in view: tall blocks (phone tables) would never reach a fraction

  // The glows drift with scroll (parallax on the wrapper; they also drift slowly in CSS).
  const amb = $(".ambient-inner");
  if (amb) scroll(animate(amb, { y: [0, -160] }, { ease: "linear" }));

  // Springy buttons on hover and press.
  const sel = "a.btn, button.btn, .chip, .hold, .seg button, .theme-switch label";
  const sp = { type: "spring", stiffness: 500, damping: 24 };
  hover(sel, (el) => { animate(el, { scale: 1.03 }, sp); return () => animate(el, { scale: 1 }, sp); });
  press(sel, (el) => { animate(el, { scale: 0.96 }, sp); return () => animate(el, { scale: 1 }, sp); });

  // FAQ: fade the answer in and out instead of a hard jump.
  $$(".faq details").forEach((d) => {
    const sum = $("summary", d), ans = $(".answer", d);
    sum.addEventListener("click", (e) => {
      e.preventDefault();
      if (d.open) {
        animate(ans, { opacity: 0, y: -6 }, { duration: 0.16 }).then(() => { d.open = false; });
      } else {
        d.open = true;
        animate(ans, { opacity: [0, 1], y: [-8, 0] }, { type: "spring", stiffness: 380, damping: 30 });
      }
    });
  });
}
