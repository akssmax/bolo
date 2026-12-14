/* Home page: "Copy for your agent". Copies the setup prompt (from <template data-agent-prompt>,
   filled in by build-pages.py from src/agent-prompt.txt), then shows a glass toast.
   The toast is a popover, so it sits in the top layer (no ancestor transform can move it) while
   staying right after the button in the tab order. If the clipboard is blocked, a dialog shows
   the text already selected. */
const btn = document.querySelector("[data-agent-copy]");
const tpl = document.querySelector("[data-agent-prompt]");
const toast = document.querySelector("[data-agent-toast]");
const live = document.querySelector("[data-agent-live]");
const dialog = document.querySelector("[data-agent-dialog]");

if (btn && tpl) {
  const text = tpl.content.textContent.trim() + "\n";
  const popover = toast && typeof toast.showPopover === "function";
  if (toast && !popover) document.body.append(toast); // no popover support: fixed to the viewport instead
  let timer = 0;

  const hide = () => {
    clearTimeout(timer);
    if (!toast) return;
    if (popover) { if (toast.matches(":popover-open")) toast.hidePopover(); }
    else toast.classList.remove("is-open");
  };
  const arm = () => {
    clearTimeout(timer);
    // Stay while the pointer or focus is on it, so the link can be reached.
    timer = setTimeout(() => {
      if (toast.matches(":hover, :focus-within")) arm(); else hide();
    }, 7000);
  };
  const show = () => {
    if (!toast) return;
    if (popover) {
      if (toast.matches(":popover-open")) toast.hidePopover(); // replay the entrance
      toast.showPopover();
    } else toast.classList.add("is-open");
    arm();
  };
  const say = (msg) => {
    if (!live) return;
    live.textContent = "";
    setTimeout(() => { live.textContent = msg; }, 60); // re-announce on repeat clicks
  };

  const fallback = () => {
    if (!dialog || typeof dialog.showModal !== "function") {
      say("Copying isn't available in this browser. The steps are on the Build it yourself page.");
      location.href = "/build";
      return;
    }
    const area = dialog.querySelector("[data-agent-dialog-text]");
    dialog.showModal();
    area.focus();
    area.select();
    area.scrollTop = 0;
  };

  btn.addEventListener("click", async () => {
    try {
      if (!navigator.clipboard || !window.isSecureContext) throw new Error("no clipboard");
      await navigator.clipboard.writeText(text);
    } catch {
      fallback();
      return;
    }
    show();
    say("Copied. Paste it into your coding agent. Or follow the steps yourself on the Build it yourself page.");
  });

  toast?.querySelector("[data-agent-toast-close]")?.addEventListener("click", () => { hide(); btn.focus(); });
  toast?.addEventListener("keydown", (e) => { if (e.key === "Escape") { hide(); btn.focus(); } });
  dialog?.querySelector("[data-agent-dialog-close]")?.addEventListener("click", () => dialog.close());
  dialog?.addEventListener("click", (e) => { if (e.target === dialog) dialog.close(); }); // backdrop
  dialog?.addEventListener("close", () => btn.focus());
}
