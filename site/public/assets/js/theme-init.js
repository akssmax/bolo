/* Runs in <head>, before first paint.
   1. Applies the saved theme so there is no flash ("light" | "dark" | absent = system).
   2. Adds .js-motion so Motion can start elements from their hidden entrance state.
      Skipped under reduced motion, and removed again if Motion hasn't started within
      2.5 s, so content is never left hidden when a script fails. */
(function () {
  var root = document.documentElement;
  var pref = null;
  try { pref = localStorage.getItem("bolo-theme"); } catch (e) {}
  if (pref !== "light" && pref !== "dark") pref = "system";
  var dark = pref === "dark" || (pref === "system" && window.matchMedia("(prefers-color-scheme: dark)").matches);
  root.setAttribute("data-theme-pref", pref);
  root.setAttribute("data-theme", dark ? "dark" : "light");

  if (!window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    root.classList.add("js-motion");
    setTimeout(function () {
      if (!window.__boloMotionStarted) root.classList.remove("js-motion");
    }, 2500);
  }
})();
