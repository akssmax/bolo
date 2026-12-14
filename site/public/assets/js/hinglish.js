/* Hinglish page: before/after examples, cleaned live by the same JS cleaner as the home page. */
import { $, $$, to } from "./util.js?v=202612150410";
import { clean } from "./cleaner.js?v=202612150410";

const EXAMPLES = [
  "um kal ki sync 3 baje nahi nahi 4 baje kar do",
  "matlab uh client ko deck bhejna hai tuesday tak nahi, wednesday tak",
  "matlab we should launch on monday and team ko bata do yaar",
  "kya tum kal free ho question mark lunch karte hain",
];

const root = $("[data-ba]");
if (root) {
  const said = $("[data-ba-said]", root), out = $("[data-ba-clean]", root);
  const chips = $$("[data-ba-i]", root);
  const show = (i) => {
    chips.forEach((c, k) => c.setAttribute("aria-pressed", String(k === i)));
    said.textContent = EXAMPLES[i];
    out.textContent = clean(EXAMPLES[i]);
    to(out, { opacity: [0, 1], y: [8, 0] }, { type: "spring", stiffness: 300, damping: 26 });
  };
  chips.forEach((c, i) => c.addEventListener("click", () => show(i)));
}
