/* Shared helpers: Motion access, reduced motion, segmented controls. */
export const $ = (sel, root = document) => root.querySelector(sel);
export const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];
const rm = window.matchMedia("(prefers-reduced-motion: reduce)");
export const reduced = () => rm.matches;
/** Motion's API (window.Motion from the vendored bundle), or null when unavailable or reduced. */
export const motion = () => (!reduced() && window.Motion ? window.Motion : null);
export const SPRING = { type: "spring", stiffness: 420, damping: 32 };
export const SOFT = { type: "spring", stiffness: 160, damping: 22 };

/** Animate with Motion when allowed; otherwise jump to the end state. Transform/opacity only. */
export function to(el, props, opts = SPRING) {
  const M = motion();
  if (M) return M.animate(el, props, opts);
  const last = (v) => (Array.isArray(v) ? v[v.length - 1] : v);
  const els = el instanceof Element ? [el] : [...el];
  for (const e of els) {
    if ("opacity" in props) e.style.opacity = last(props.opacity);
    const t = [];
    if ("x" in props) t.push(`translateX(${last(props.x)}px)`);
    if ("y" in props) t.push(`translateY(${last(props.y)}px)`);
    if ("scale" in props) t.push(`scale(${last(props.scale)})`);
    if ("scaleY" in props) t.push(`scaleY(${last(props.scaleY)})`);
    if (t.length) e.style.transform = t.join(" ");
  }
  return null;
}

/**
 * Segmented control (role=tab or role=radio buttons) with a sliding indicator.
 * Arrow keys move the selection (roving tabindex). onChange(button) runs on select.
 */
export function initSeg(seg, onChange) {
  const btns = $$("button", seg);
  const ind = $("[data-seg-ind]", seg);
  const attr = btns[0].getAttribute("role") === "radio" ? "aria-checked" : "aria-selected";
  let current = btns.find((b) => b.getAttribute(attr) === "true") || btns[0];
  if (ind) seg.classList.add("has-ind");

  const place = (animate) => {
    if (!ind) return;
    ind.style.width = current.offsetWidth + "px";
    ind.style.height = current.offsetHeight + "px";
    const x = current.offsetLeft, y = current.offsetTop;
    if (animate) to(ind, { x, y }, { type: "spring", stiffness: 500, damping: 38 });
    else ind.style.transform = `translateX(${x}px) translateY(${y}px)`;
  };
  const select = (b, focus) => {
    current = b;
    for (const o of btns) {
      const on = o === b;
      o.setAttribute(attr, String(on));
      o.tabIndex = on ? 0 : -1;
    }
    if (focus) b.focus();
    place(true);
    onChange(b);
  };
  btns.forEach((b, i) => {
    b.addEventListener("click", () => select(b));
    b.addEventListener("keydown", (e) => {
      const d = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
      if (e.key === "Home" || e.key === "End" || d) {
        e.preventDefault();
        const n = e.key === "Home" ? 0 : e.key === "End" ? btns.length - 1 : (i + d + btns.length) % btns.length;
        select(btns[n], true);
      }
    });
  });
  place(false);
  new ResizeObserver(() => place(false)).observe(seg);
  return { select };
}
