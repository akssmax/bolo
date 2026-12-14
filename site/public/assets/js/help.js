/* Help page: filter the accordions as you type. Matching answers open; empty groups hide. */
const input = document.querySelector("[data-help-q]");
const root = document.querySelector("[data-help]");
if (input && root) {
  const items = [...root.querySelectorAll(".help-group details")];
  const groups = [...root.querySelectorAll(".help-group")];
  const empty = root.querySelector("[data-help-empty]");
  const count = document.querySelector("[data-help-count]");
  const text = new Map(items.map((d) => [d, d.textContent.toLowerCase()]));
  const run = () => {
    const words = input.value.toLowerCase().trim().split(/\s+/).filter(Boolean);
    let shown = 0;
    for (const d of items) {
      const hit = words.every((w) => text.get(d).includes(w));
      d.hidden = !hit;
      if (hit) shown++;
      if (words.length) d.open = hit;
    }
    for (const g of groups) g.hidden = g.querySelectorAll("details:not([hidden])").length === 0;
    empty.hidden = shown > 0;
    count.textContent = words.length ? `${shown} ${shown === 1 ? "answer" : "answers"} found` : "";
  };
  input.addEventListener("input", run);
  // Opening a link to an answer (#paste) opens that answer.
  const openHash = () => {
    const el = location.hash && document.getElementById(location.hash.slice(1));
    if (el && el.tagName === "DETAILS") el.open = true;
  };
  addEventListener("hashchange", openHash);
  openHash();
}
