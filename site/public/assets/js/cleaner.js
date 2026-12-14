/* Bolo cleanup rules, ported to JS for the website demos.
   Based on app/Bolo/Engine/TextCleaner.swift (order: spoken commands → backtracking →
   fillers → stutters → punctuation → capitals), plus a few demo-only extras: spoken
   punctuation, "first… second…" lists, spoken times and "actually" before a number.
   Simplified: the app also uses Apple's on-device AI for English. */

const re = (p, f = "gim") => new RegExp(p, f);
const rep = (s, p, t) => s.replace(re(p), t);
const collapse = (s) => s.replace(/[ \t]{2,}/g, " ");
const BREAK = ".!?\n";

const NUM = { one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, eleven: 11, twelve: 12 };
const MIN = { "oh five": "05", fifteen: "15", thirty: "30", "forty five": "45", "forty-five": "45", ten: "10", twenty: "20", fifty: "50" };
const NUMWORD = Object.keys(NUM).join("|");

/* ---------- Spoken commands ---------- */
function spokenCommands(s) {
  s = rep(s, "[ \\t]*\\bnew paragraph\\b[,.;!?]?[ \\t]*", "\n\n");
  s = rep(s, "[ \\t]*\\bnew line\\b[,.;!?]?[ \\t]*", "\n");
  // Spoken punctuation (demo extra).
  s = rep(s, "[ \\t,]*\\bquestion mark\\b", "?");
  s = rep(s, "[ \\t,]*\\bexclamation (?:mark|point)\\b", "!");
  s = rep(s, "[ \\t,]*\\b(?:full stop|period)\\b", ".");
  s = rep(s, "[ \\t]*\\bcomma\\b", ",");
  s = rep(s, "[ \\t]*\\bcolon\\b", ":");
  return s;
}

/* ---------- Times: "four thirty pm" → "4:30 pm", "3 baje" stays ---------- */
function spokenTimes(s) {
  const mins = Object.keys(MIN).join("|");
  s = s.replace(re(`\\b(${NUMWORD})(?:[ \\t]+(${mins}))?[ \\t]*(a\\.?m\\.?|p\\.?m\\.?|o'clock|baje)(?![\\w])`), (m, h, mm, suf) => {
    const hour = NUM[h.toLowerCase()];
    const t = mm ? `${hour}:${MIN[mm.toLowerCase()]}` : String(hour);
    const sx = suf.toLowerCase().replace(/\./g, "");
    return sx === "o'clock" ? `${t} o'clock` : `${t} ${sx}`;
  });
  return s.replace(/\b(\d{1,2})(?::(\d\d))?[ \t]*(am|pm)\b/gi, (m, h, mm, x) => `${h}${mm ? ":" + mm : ""} ${x.toLowerCase()}`);
}

/* ---------- Backtracking ---------- */
function scratchThat(s) {
  const marker = /\b(?:scratch that|delete that|strike that)\b[.,!;]*[ \t]*/i;
  let m;
  while ((m = marker.exec(s))) {
    let before = s.slice(0, m.index).replace(/[ ,.!?;…]+$/, "");
    const after = s.slice(m.index + m[0].length);
    let cut = -1;
    for (let i = before.length - 1; i >= 0; i--) if (BREAK.includes(before[i])) { cut = i; break; }
    before = cut >= 0 ? before.slice(0, cut + 1) : "";
    s = before === "" || before.endsWith("\n") ? before + after : before + " " + after;
  }
  return s;
}

const CORRECTION = new RegExp(
  "[ \\t]*[,.…]*[ \\t]*\\b(?:no,?[ \\t]+(?:sorry,?[ \\t]+)?i meant(?: to say)?|sorry,?[ \\t]+i meant(?: to say)?|oops,?[ \\t]+i meant|no,?[ \\t]+no|nahi,?[ \\t]+nahi|nahi(?=,)|actually(?=,?[ \\t]+(?:\\d|" + NUMWORD + ")\\b))\\b[,.…]*[ \\t]*",
  "i"
);
const key = (w) => w.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "");

function alignmentStart(oldW, newW) {
  const oldK = oldW.map(key);
  const newK = newW.map(key);
  for (let j = 0; j < newK.length; j++) {
    if (!newK[j]) continue;
    const i = oldK.lastIndexOf(newK[j]);
    if (i >= 0 && i - j >= 0) return i - j;
  }
  return Math.max(oldW.length - newW.length, 0);
}

function corrections(s) {
  let from = 0;
  for (;;) {
    const sub = s.slice(from);
    const m = CORRECTION.exec(sub);
    if (!m) break;
    const start = from + m.index, end = start + m[0].length;
    const before = s.slice(0, start), after = s.slice(end);
    let ss = 0;
    for (let i = before.length - 1; i >= 0; i--) if (BREAK.includes(before[i])) { ss = i + 1; break; }
    const head = before.slice(0, ss), sentence = before.slice(ss);
    const words = sentence.split(" ").filter(Boolean);
    let re_ = after.length;
    for (let i = 0; i < after.length; i++) if (BREAK.includes(after[i])) { re_ = i; break; }
    const replacement = after.slice(0, re_).trim();
    const rest = after.slice(re_);
    const newW = replacement.split(" ").filter(Boolean);
    if (!words.length || !newW.length) { from = end; continue; }
    words.splice(alignmentStart(words, newW));
    const rebuilt = head + (sentence.startsWith(" ") ? " " : "") + words.concat(newW).join(" ");
    s = rebuilt + rest;
    from = rebuilt.length;
  }
  return s;
}

/* ---------- Fillers ---------- */
const SOUND = "u+m+|u+h+m*|uhm|e+r+m+|hmm+|mm+|a+h+|e+h|er";
const PHRASE = "you know|i mean|like|matlab|yaani|yaar|basically";

function removeFillers(s) {
  s = rep(s, `,[ \\t]*(?:${SOUND}|${PHRASE})[ \\t]*,`, "");
  s = rep(s, `(?<![\\w'])(?:${SOUND})(?![\\w'])[,…]*`, "");
  s = rep(s, `,[ \\t]*(?:${PHRASE})(?=[ \\t]*(?:[.!?;]|$))`, "");
  s = rep(s, `(?:(?<=^)|(?<=[.!?\\n])|(?<=[.!?][ \\t]))[ \\t]*(?:${PHRASE})[ \\t]*,[ \\t]*`, "");
  s = rep(s, "(?:(?<=^)|(?<=[.!?\\n][ \\t]))(?:matlab|yaani)[ \\t]+", "");
  // Demo extra: a Hinglish tag at the very end ("…kar do yaar").
  s = rep(s, "[ \\t]+(?:yaar|matlab)(?=[ \\t]*[.!?]?[ \\t]*$)", "");
  return s;
}

/* ---------- Stutters ---------- */
const EMPHASIS = new Set(["very", "so", "really", "bye", "ha", "no", "yes", "more", "many", "slowly", "fast", "little",
  "haan", "na", "nahi", "chalo", "jaldi", "bas", "that", "had", "is", "ok", "okay"]);

function removeStutters(s) {
  s = s.replace(/\b((?:[\w'’]+[ \t]+){1,3}[\w'’]+)[,…]?[ \t]+\1\b/gi, "$1");
  return s.replace(/\b(\w+)(?:[ \t]+\1\b)+/gi, (m, w) => (EMPHASIS.has(w.toLowerCase()) || /^\d+$/.test(w) ? m : w));
}

/* ---------- Lists: "first X second Y third Z" ---------- */
const ORD = ["first", "second", "third", "fourth", "fifth"];
function spokenList(s) {
  const marks = [...s.matchAll(/\b(first(?:ly)?|second(?:ly)?|third(?:ly)?|fourth|fifth)\b[,:]?[ \t]*/gi)];
  if (marks.length < 2) return s;
  const order = marks.map((m) => ORD.findIndex((o) => m[1].toLowerCase().startsWith(o)));
  if (order.some((n, i) => n !== i)) return s;
  const intro = s.slice(0, marks[0].index).replace(/[ \t,:.]+$/, "");
  const items = marks.map((m, i) => s.slice(m.index + m[0].length, i + 1 < marks.length ? marks[i + 1].index : undefined)
    .replace(/(?:[ \t,]*\band\b)?[ \t,.]*$/i, "").trim());
  const list = items.map((t, i) => `${i + 1}. ${t}`).join("\n");
  return intro ? `${intro}:\n${list}` : list;
}

/* ---------- Punctuation and capitals ---------- */
function fixPunctuation(s) {
  s = collapse(s);
  s = rep(s, "[ \\t]+([,.!?;:…])", "$1");
  s = rep(s, "([,;:])(?:[ \\t]*[,;:])+", "$1");
  s = rep(s, "[,;:][ \\t]*([.!?…])", "$1");
  s = rep(s, "([.!?])[ \\t]*[,;:]", "$1");
  s = rep(s, "(?<!\\.)\\.\\.(?!\\.)", ".");
  s = rep(s, "(^|\\n)[ \\t]*[,;:.…]+[ \\t]*", "$1");
  s = rep(s, "([,;!?])(?=[A-Za-z])", "$1 ");
  s = rep(s, "[ \\t]*\\n[ \\t]*", "\n");
  return collapse(s).trim();
}

const PROPER = /\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday|january|february|april|june|july|august|september|october|november|december)\b/gi;

function fixCapitals(s) {
  s = s.replace(/(?<![\w'’])i(?=(?:['’](?:m|ve|ll|d|s))?(?![\w'’]))/g, "I");
  s = s.replace(PROPER, (w) => w[0].toUpperCase() + w.slice(1).toLowerCase());
  const c = [...s];
  let next = true;
  for (let i = 0; i < c.length; i++) {
    const ch = c[i];
    const isLetter = /\p{L}/u.test(ch);
    if (next && isLetter) {
      const n = c[i + 1] || " ";
      if (!(ch === ch.toLowerCase() && n !== n.toLowerCase())) c[i] = ch.toUpperCase();
      next = false;
    } else if (".!?\n".includes(ch)) {
      const n = c[i + 1] || " ";
      if (ch === "\n" || n === " " || n === "\n") next = true;
    } else if (isLetter || /\d/.test(ch)) {
      next = false;
    }
  }
  return c.join("");
}

function addFinalStop(s) {
  const t = s.trim();
  if (!t || !/[\p{L}\p{N}]$/u.test(t)) return t;
  const lines = t.split("\n");
  const last = lines[lines.length - 1];
  if (/^\d+\.\s/.test(last)) return t; // list item
  return last.split(/\s+/).filter(Boolean).length >= 4 ? t + "." : t;
}

/** Clean dictated text. opts: { fillers, corrections, finalStop } (all default true). */
export function clean(input, opts = {}) {
  const o = { fillers: true, corrections: true, finalStop: true, ...opts };
  let s = collapse(String(input).replace(/\r\n/g, "\n"));
  s = spokenCommands(s);
  s = spokenTimes(s);
  if (o.corrections) { s = scratchThat(s); s = corrections(s); }
  if (o.fillers) s = removeFillers(s);
  s = removeStutters(s);
  s = spokenList(s);
  s = fixPunctuation(s);
  s = fixCapitals(s);
  if (o.finalStop) s = addFinalStop(s);
  return s.trim();
}

/** Word-level diff (LCS) for the playground's highlight. Returns tokens tagged same/del/ins. */
export function diffWords(a, b) {
  const A = a.split(/(\s+)/).filter((t) => t.trim());
  const B = b.split(/(\s+)/).filter((t) => t.trim());
  const k = (w) => w.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "");
  const n = A.length, m = B.length;
  if (n * m > 250000) return [{ t: "same", w: b }];
  const dp = Array.from({ length: n + 1 }, () => new Uint16Array(m + 1));
  for (let i = n - 1; i >= 0; i--) for (let j = m - 1; j >= 0; j--)
    dp[i][j] = k(A[i]) && k(A[i]) === k(B[j]) ? dp[i + 1][j + 1] + 1 : Math.max(dp[i + 1][j], dp[i][j + 1]);
  const out = [];
  let i = 0, j = 0;
  while (i < n && j < m) {
    if (k(A[i]) && k(A[i]) === k(B[j])) { out.push({ t: A[i] === B[j] ? "same" : "chg", w: B[j] }); i++; j++; }
    else if (dp[i + 1][j] >= dp[i][j + 1]) out.push({ t: "del", w: A[i++] });
    else out.push({ t: "ins", w: B[j++] });
  }
  while (i < n) out.push({ t: "del", w: A[i++] });
  while (j < m) out.push({ t: "ins", w: B[j++] });
  return out;
}
