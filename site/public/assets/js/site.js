/* Shared by every page (ES module): theme switch, config links, mobile menu, reveals.
   Pages with demos also load Motion (before this file) and their own module after it.
   Pages without Motion get the same scroll reveals from a few lines of
   IntersectionObserver + CSS, so text pages load almost no JavaScript. */
import { reduced } from "./util.js?v=202612151153";
import { initFx } from "./fx.js?v=202612151153";

const root = document.documentElement;
const media = window.matchMedia("(prefers-color-scheme: dark)");
const THEME_COLORS = { light: "#f6f5f2", dark: "#0c0c0e" };

/* ---------- Theme ---------- */
const resolve = (pref) => (pref === "dark" || (pref === "system" && media.matches) ? "dark" : "light");

function apply(pref) {
  const theme = resolve(pref);
  root.setAttribute("data-theme-pref", pref);
  root.setAttribute("data-theme", theme);
  document.querySelectorAll('meta[name="theme-color"]').forEach((m) => {
    const forMedia = (m.getAttribute("media") || "").includes("dark") ? "dark" : "light";
    m.setAttribute("content", THEME_COLORS[pref === "system" ? forMedia : theme]);
  });
}

function setPref(pref) {
  try {
    if (pref === "system") localStorage.removeItem("bolo-theme");
    else localStorage.setItem("bolo-theme", pref);
  } catch (e) { /* storage blocked: still apply for this page */ }
  // Cross-fade between themes where the View Transitions API exists.
  if (document.startViewTransition && !reduced()) document.startViewTransition(() => apply(pref));
  else apply(pref);
}

const current = root.getAttribute("data-theme-pref") || "system";
apply(current);
document.querySelectorAll('input[name="theme"]').forEach((input) => {
  input.checked = input.value === current;
  input.addEventListener("change", () => { if (input.checked) setPref(input.value); });
});
media.addEventListener("change", () => apply(root.getAttribute("data-theme-pref") || "system"));

/* ---------- Config links (assets/js/config.js) ---------- */
const cfg = window.BOLO_CONFIG || {};
if (cfg.githubUrl) document.querySelectorAll("[data-github]").forEach((a) => { a.href = cfg.githubUrl; });
// Download links point at /download (a redirect in public/_redirects). downloadUrl overrides it.
if (cfg.downloadUrl) document.querySelectorAll("[data-download]").forEach((a) => { a.href = cfg.downloadUrl; });
if (cfg.dmgSize) document.querySelectorAll("[data-dmg-size]").forEach((el) => { el.textContent = cfg.dmgSize; });

// Nav pill compacts once the page scrolls.
{
  const header = document.querySelector(".site-header");
  let compact = false, ticking = false;
  const check = () => { ticking = false; const c = scrollY > 24; if (c !== compact) { compact = c; header.classList.toggle("is-compact", c); } };
  if (header) { addEventListener("scroll", () => { if (!ticking) { ticking = true; requestAnimationFrame(check); } }, { passive: true }); check(); }
}

/* ---------- Mobile menu: close on link, outside click or Esc ---------- */
const menu = document.querySelector(".nav-menu");
if (menu) {
  const close = () => { menu.open = false; };
  menu.querySelectorAll("a").forEach((a) => a.addEventListener("click", close));
  document.addEventListener("click", (e) => { if (menu.open && !menu.contains(e.target)) close(); });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && menu.open) { close(); menu.querySelector("summary").focus(); }
  });
}

/* ---------- Reveals ---------- */
if (window.Motion && !reduced()) {
  try { initFx(); } catch (err) { console.error(err); root.classList.remove("js-motion"); }
} else if (root.classList.contains("js-motion") && "IntersectionObserver" in window) {
  // Lightweight path: CSS transitions, triggered once per element.
  window.__boloMotionStarted = true;
  root.classList.add("fx-lite");
  const io = new IntersectionObserver((entries) => {
    for (const e of entries) if (e.isIntersecting) { e.target.classList.add("is-in"); io.unobserve(e.target); }
  }, { threshold: 0, rootMargin: "0px 0px -10% 0px" });
  document.querySelectorAll("[data-enter], [data-reveal]").forEach((el) => io.observe(el));
} else {
  root.classList.remove("js-motion");
}
