/* Build page: the two tabs (agent / by hand) and a copy button on every code block. */
import { $, $$, initSeg } from "./util.js?v=202612150413";

/* ---------- Tabs. Without JS both panels show, one after the other. ---------- */
const bar = $("[data-build-switch]");
const panels = $$("[data-build-panel]");
if (bar && panels.length === 2) {
  bar.hidden = false;
  const tabs = $$('[role="tab"]', bar);
  const showPanel = (tab) => {
    const id = tab.getAttribute("aria-controls");
    panels.forEach((p) => { p.hidden = p.id !== id; });
  };
  const seg = initSeg($(".seg", bar), showPanel);
  // The address picks the tab: #by-hand or any #step-N opens "By hand".
  const fromHash = () => {
    const h = location.hash.slice(1);
    const hand = h === "by-hand" || /^step-\d+$/.test(h);
    seg.select(hand ? tabs[1] : tabs[0]);
    if (hand && h !== "by-hand") document.getElementById(h)?.scrollIntoView();
  };
  fromHash();
  addEventListener("hashchange", fromHash);
  $$("[data-show-hand]").forEach((a) => a.addEventListener("click", (e) => {
    e.preventDefault();
    seg.select(tabs[1], true);
    bar.scrollIntoView({ block: "start" });
  }));
}

/* ---------- Builder: the form rewrites step 5 of the prompt ---------- */
const form = $("[data-builder]");
const tpl = $("[data-prompt-template]"), mineTpl = $("[data-prompt-mine]"), out = $("[data-prompt-out]");
if (form && tpl && mineTpl && out) {
  form.hidden = false;
  const TEMPLATE = tpl.content.textContent.replace(/\s+$/, "");
  const MINE = mineTpl.content.textContent.replace(/\s+$/, "");
  const DEF = { name: "Bolo", bundle: "app.bolo.Bolo", accent: "#0a84ff", key: "fn", sign: "ask", model: "ask" };
  const KEYS = { fn: "fn (🌐)", rightOption: "Right Option", rightCommand: "Right Command", controlOption: "Control + Option" };
  // The labels the app's Settings show (HotkeyChoice.label).
  const KEY_LABELS = { fn: "fn / 🌐", rightOption: "Right ⌥ Option", rightCommand: "Right ⌘ Command", controlOption: "⌃ Control + ⌥ Option" };
  const ID_RE = /^[A-Za-z][A-Za-z0-9-]*(\.[A-Za-z0-9-]+)+$/;
  const status = $("[data-builder-status]", form), label = $("[data-prompt-label]");
  const custom = $("[data-accent-custom]", form), customRadio = $("[data-accent-custom-radio]", form);
  const hexOut = $("[data-accent-hex]", form), idHint = $("[data-id-hint]", form), idInput = $("#b-id", form);
  const preview = $("[data-preview]", form), previewName = $("[data-preview-name]", form), previewKey = $("[data-preview-key]", form);

  const read = () => {
    const f = new FormData(form);
    // Plain words only: the name goes into a Swift/plist value, so drop quotes, slashes and the like.
    const name = String(f.get("name") || "").replace(/[^\p{L}\p{N} ._-]/gu, "").replace(/\s+/g, " ").trim() || DEF.name;
    const rawId = String(f.get("bundle") || "").trim();
    const idOk = !rawId || ID_RE.test(rawId);
    let accent = String(f.get("accent") || DEF.accent);
    if (accent === "custom") accent = custom.value.toLowerCase();
    return { name, bundle: rawId && idOk ? rawId : DEF.bundle, idOk, accent, key: f.get("key"), sign: f.get("sign"), model: f.get("model") };
  };

  const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

  const mineFor = (c) => {
    const L = [];
    if (c.name !== DEF.name) L.push(`   - App name: ${c.name}. Set CFBundleDisplayName in app/project.yml. Keep the target and scheme\n     named Bolo, so the build commands still work.`);
    if (c.bundle !== DEF.bundle) L.push(`   - Bundle ID: ${c.bundle}. Set PRODUCT_BUNDLE_IDENTIFIER for the Bolo target in app/project.yml,\n     and ${c.bundle}.tests for BoloTests.`);
    if (c.accent !== DEF.accent) {
      const [r, g, b] = rgb(c.accent);
      L.push(`   - Default accent colour: ${c.accent}. In app/Bolo/Views/Components/BoloTheme.swift, in enum AccentTheme, set\n     static let defaultHex = "${c.accent}"\n     It becomes "Default" in Settings › General › Appearance › Accent colour; people can still pick another.`);
    }
    if (c.key !== DEF.key) L.push(`   - Default dictation key: ${KEYS[c.key]}. In app/Bolo/App/AppModel.swift change the \`?? .fn\`\n     fallback to \`?? .${c.key}\`. Skip the 🌐 key setting in step 9.`);
    const code = L.length > 0;
    if (c.sign === "apple") L.push("   - Signing: I have an Apple ID in Xcode. In step 7, use Apple Development and ask me for my Team ID.");
    if (c.sign === "self") L.push("   - Signing: no Apple account. In step 7, use the self-signed identity if the script is present;\n     otherwise keep ad-hoc signing and tell me.");
    if (c.sign === "adhoc") L.push("   - Signing: keep ad-hoc. Skip step 7; I'll re-allow Accessibility after each rebuild.");
    if (c.model === "yes") L.push("   - Parakeet: yes. In step 9, walk me through downloading it.");
    if (c.model === "no") L.push("   - Parakeet: no. Apple Speech is fine; skip that part of step 9.");
    if (!L.length) return null;
    return ["5. Make it mine with these choices. Don't ask me about them again, and keep every other default:", ...L,
      code ? "   Commit these changes on a new branch named my-bolo, then build (step 6)." : "   There are no code changes to make."].join("\n");
  };

  const render = () => {
    const c = read();
    const mine = mineFor(c);
    out.textContent = TEMPLATE.replace("{{MINE}}", mine || MINE) + "\n";
    // The chip and the hex field always show the colour in use; leave the field alone while it's typed in.
    custom.value = c.accent;
    if (document.activeElement !== hexOut) { hexOut.value = c.accent; hexOut.removeAttribute("aria-invalid"); }
    preview.style.setProperty("--acc", c.accent); // CSSOM, allowed by the CSP
    previewName.textContent = c.name;
    previewKey.textContent = KEY_LABELS[c.key] || KEY_LABELS.fn;
    idInput.setAttribute("aria-invalid", String(!c.idOk));
    idHint.textContent = c.idOk ? "Reverse-DNS, like com.yourname.dictation." : "That doesn’t look like a bundle ID, so the prompt keeps app.bolo.Bolo.";
    idHint.classList.toggle("is-error", !c.idOk);
    const msg = mine ? "Step 5 now uses your choices." : "Step 5 asks you what to change.";
    if (status.textContent !== msg) status.textContent = msg;
    if (label) label.textContent = mine ? "Prompt · plain text · with your choices" : "Prompt · plain text";
  };

  const HEX_RE = /^#?([0-9a-f]{6}|[0-9a-f]{3})$/i;
  const toHex = (v) => {
    const m = String(v).trim().match(HEX_RE);
    if (!m) return null;
    const h = m[1].length === 3 ? [...m[1]].map((x) => x + x).join("") : m[1];
    return "#" + h.toLowerCase();
  };
  form.addEventListener("input", (e) => {
    if (e.target === hexOut) {
      const hex = toHex(hexOut.value);
      hexOut.setAttribute("aria-invalid", String(!hex));
      if (!hex) return;
      custom.value = hex;
      customRadio.checked = true;
    } else if (e.target === custom) customRadio.checked = true;
    render();
  });
  hexOut.addEventListener("blur", () => { hexOut.value = read().accent; hexOut.removeAttribute("aria-invalid"); });
  form.addEventListener("change", render);
  form.addEventListener("submit", (e) => e.preventDefault());
  form.addEventListener("reset", () => setTimeout(() => { custom.value = DEF.accent; render(); }));
  render();
}

/* ---------- Copy buttons ---------- */
const live = document.createElement("p");
live.className = "visually-hidden";
live.setAttribute("aria-live", "polite");
document.body.append(live);

$$("[data-copy-code]").forEach((btn) => {
  const label = btn.textContent;
  let timer = 0;
  btn.addEventListener("click", async () => {
    const code = btn.closest(".code").querySelector("pre");
    const text = code.textContent.replace(/\s+$/, "") + "\n";
    let ok = false;
    try {
      if (!navigator.clipboard || !window.isSecureContext) throw new Error("no clipboard");
      await navigator.clipboard.writeText(text);
      ok = true;
    } catch {
      // Clipboard blocked: select the text so ⌘C copies it.
      const r = document.createRange();
      r.selectNodeContents(code);
      const sel = getSelection();
      sel.removeAllRanges();
      sel.addRange(r);
    }
    btn.textContent = ok ? "Copied" : "Press ⌘C";
    btn.classList.toggle("is-done", ok);
    live.textContent = "";
    setTimeout(() => { live.textContent = ok ? "Copied to the clipboard." : "Selected. Press Command C to copy."; }, 60);
    clearTimeout(timer);
    timer = setTimeout(() => { btn.textContent = label; btn.classList.remove("is-done"); }, 2000);
  });
});
