/* Hero background: a hand-written WebGL2 field of domain-warped noise in the brand glows.
   It bends and brightens toward the pointer, ripples out from the "Hold to talk" button while it
   is held (driven by the same level as the pill's bars, via window.__boloVoice), calms on
   release, and fades and slows as the hero scrolls away. Follows the theme toggle live.
   No WebGL2: the CSS glows stay. Reduced motion: one static frame. Off-screen or hidden
   tab: paused. Renders at a capped, reduced resolution; the field is soft, so it upscales well. */

const VS = `#version 300 es
in vec2 p; void main() { gl_Position = vec4(p, 0.0, 1.0); }`;

const FS = `#version 300 es
precision highp float;
uniform vec2 uRes; uniform float uTime; uniform vec2 uPtr; uniform float uPtrOn;
uniform vec2 uSrc; uniform float uVoice; uniform float uDark; uniform float uFade;
uniform vec4 uSafe[2]; // text areas in pixels (x0, y0, x1, y1): the field is held back there for 4.5:1
out vec4 o;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) {
  vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f);
  return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + 1.0), u.x), u.y);
}
float fbm(vec2 p) {
  float v = 0.0, a = 0.5; mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 4; i++) { v += a * n(p); p = m * p; a *= 0.5; }
  return v;
}
void main() {
  vec2 uv = gl_FragCoord.xy / uRes;
  // Field space: one unit per ~min(width, height), so a tall phone canvas sees several blobs, not a slice of one.
  vec2 k2 = uRes / min(uRes.x, uRes.y);
  vec2 p = uv * k2, ptr = uPtr * k2, src = uSrc * k2;
  vec2 d = p - ptr; float pd = dot(d, d);
  p -= d * 0.22 * uPtrOn * exp(-pd * 5.0);                    // bend toward the pointer
  vec2 s = p - src; float sd = length(s);
  float wave = sin(sd * 15.0 - uTime * 7.0);
  float rip = wave * exp(-sd * 2.0) * uVoice;
  p += s / (sd + 1e-3) * rip * 0.03;                           // voice ripples
  float t = uTime * 0.045;
  vec2 q = vec2(fbm(p * 1.5 + t), fbm(p * 1.5 + vec2(5.2, 1.3) - t));
  vec2 r = vec2(fbm(p * 1.5 + 2.0 * q + vec2(1.7, 9.2) + 1.3 * t), fbm(p * 1.5 + 2.0 * q + vec2(8.3, 2.8) - t));
  float f = fbm(p * 1.3 + 2.2 * r);
  // Three brand glows, each its own warped blob, so the hues stay pure instead of averaging to grey.
  float wo = smoothstep(0.47, 0.8, fbm(p * 1.1 + 1.6 * r + vec2(0.0, t * 2.0)));
  float wt = smoothstep(0.46, 0.78, fbm(p * 1.4 + 1.6 * q + vec2(7.1, 3.3) + t));
  float wv = smoothstep(0.52, 0.85, fbm(p * 1.1 - 1.6 * r + vec2(3.7, 8.9) - t));
  float lift = 0.35 * uPtrOn * exp(-pd * 9.0) + uVoice * 0.45 * exp(-sd * 3.0);
  float ring = uVoice * pow(max(wave, 0.0), 5.0) * exp(-sd * 1.5);
  vec3 O = vec3(1.0, 0.541, 0.298), T = vec3(0.373, 0.839, 0.784), V = vec3(0.561, 0.42, 1.0);
  vec3 ground = mix(vec3(0.972, 0.968, 0.958), vec3(0.047, 0.047, 0.055), uDark);
  float g = mix(0.66, 0.52, uDark) * (0.75 + 0.5 * f);
  vec3 c = ground;
  c = mix(c, O, clamp(wo * g + lift * 0.6, 0.0, 0.9));
  c = mix(c, T, clamp(wt * g * mix(0.85, 0.6, uDark), 0.0, 0.9));
  c = mix(c, V, clamp(wv * g + lift * 0.4, 0.0, 0.9));
  c = mix(c, mix(O, vec3(1.0), 0.3), clamp(ring * 0.75, 0.0, 0.7));
  // Over text, keep the field to a share the WCAG maths allows for the text tokens used there
  // (dark 0.5, light 0.55 of full strength; see the README contrast note).
  // A rounded (superellipse) falloff around each text block with a feather wider than the block
  // itself, so there is no visible edge: full hold-back over the text, fading to nothing well outside.
  float safe = 0.0;
  for (int i = 0; i < 2; i++) {
    vec4 r = uSafe[i];
    vec2 half_ = max((r.zw - r.xy) * 0.5, vec2(1.0));
    vec2 q4 = abs(gl_FragCoord.xy - (r.xy + r.zw) * 0.5) / (half_ * 1.15);
    q4 *= q4; q4 *= q4;
    float d = pow(q4.x + q4.y, 0.25);
    safe = max(safe, 1.0 - smoothstep(0.95, 1.7, d));
  }
  c = mix(c, mix(ground, c, mix(0.55, 0.5, uDark)), safe);
  o = vec4(c * uFade, uFade);
}`;

export function initGL() {
  const canvas = document.querySelector("[data-gl]");
  if (!canvas) return;
  const hero = canvas.parentElement;
  const gl = canvas.getContext("webgl2", { alpha: true, premultipliedAlpha: true, antialias: false, powerPreference: "low-power" });
  if (!gl) return; // CSS glows remain

  const sh = (type, src) => {
    const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
    return s;
  };
  const prog = gl.createProgram();
  gl.attachShader(prog, sh(gl.VERTEX_SHADER, VS));
  gl.attachShader(prog, sh(gl.FRAGMENT_SHADER, FS));
  gl.linkProgram(prog);
  if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(prog));
  gl.useProgram(prog);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  const loc = gl.getAttribLocation(prog, "p");
  gl.enableVertexAttribArray(loc);
  gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);
  const U = {};
  for (const n of ["uRes", "uTime", "uPtr", "uPtrOn", "uSrc", "uVoice", "uDark", "uFade", "uSafe"]) U[n] = gl.getUniformLocation(prog, n);

  hero.classList.add("gl-on");
  const root = document.documentElement;
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  const src = document.querySelector("[data-hold]") || hero; // ripples spread from the Hold to talk button
  // Text blocks the field is held back behind. Measured from the text itself (a Range), not the
  // block boxes, so a full-width paragraph doesn't widen the zone.
  const safeGroups = [".hero-head > *", "[data-stage] .talk-controls > *:not(.visually-hidden)"];
  const range = document.createRange();
  const tight = (el) => { range.selectNodeContents(el); const r = range.getBoundingClientRect(); return r.width ? r : el.getBoundingClientRect(); };
  const S = { t: 7, ptr: [0.5, 0.6], ptrT: [0.5, 0.6], on: 0, onT: 0, voice: 0, dark: 0, fade: 1, w: 0, h: 0, raf: 0, visible: true, last: 0 };
  const isDark = () => root.dataset.theme === "dark";
  S.dark = isDark() ? 1 : 0;

  const resize = () => {
    // Capped DPR, and half resolution: the field is soft, so it upscales without visible loss.
    const scale = Math.min(devicePixelRatio || 1, 1.5) * 0.5;
    const w = Math.max(2, Math.round(canvas.clientWidth * scale)), h = Math.max(2, Math.round(canvas.clientHeight * scale));
    if (w !== S.w || h !== S.h) { canvas.width = S.w = w; canvas.height = S.h = h; gl.viewport(0, 0, w, h); }
  };

  // 0 at the top; 1 once the hero's bottom has risen to a quarter of the viewport.
  const scrolled = () => {
    const b = hero.getBoundingClientRect().bottom, vh = innerHeight;
    return Math.min(1, Math.max(0, (vh - b) / (vh * 0.75)));
  };
  const draw = () => {
    resize();
    S.fade = 1 - scrolled();
    canvas.style.opacity = S.fade.toFixed(3); // set through the CSSOM, which the self-only CSP allows
    // The canvas is fixed to the viewport, so everything is in viewport space.
    const W = canvas.clientWidth, H = canvas.clientHeight, sr = src.getBoundingClientRect();
    const sx = (sr.left + sr.width / 2) / W, sy = 1 - (sr.top + sr.height / 2) / H;
    gl.uniform2f(U.uRes, S.w, S.h);
    gl.uniform1f(U.uTime, S.t);
    gl.uniform2f(U.uPtr, S.ptr[0], S.ptr[1]);
    gl.uniform1f(U.uPtrOn, S.on);
    gl.uniform2f(U.uSrc, sx, sy);
    gl.uniform1f(U.uVoice, S.voice);
    gl.uniform1f(U.uDark, S.dark);
    gl.uniform1f(U.uFade, S.fade);
    // Safe rects in buffer pixels (y up).
    const sc = S.w / W, buf = [];
    for (const sel of safeGroups) {
      let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
      for (const el of document.querySelectorAll(sel)) {
        const r = tight(el);
        if (!r.width) continue;
        x0 = Math.min(x0, r.left); x1 = Math.max(x1, r.right); y0 = Math.min(y0, r.top); y1 = Math.max(y1, r.bottom);
      }
      if (x0 === Infinity) buf.push(-9, -9, -8, -8);
      else buf.push(x0 * sc, (H - y1) * sc, x1 * sc, (H - y0) * sc);
    }
    gl.uniform4fv(U.uSafe, buf);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  };

  const frame = (now) => {
    S.raf = 0;
    const dt = Math.min(0.05, S.last ? (now - S.last) / 1000 : 0.016);
    S.last = now;
    const v = window.__boloVoice || { listening: false, level: 0 };
    const vT = v.listening ? 0.35 + 0.65 * v.level : 0;
    const ease = (a, b, k) => a + (b - a) * (1 - Math.exp(-k * dt));
    S.voice = ease(S.voice, vT, v.listening ? 10 : 2.5);
    S.on = ease(S.on, S.onT, 3);
    S.ptr = [ease(S.ptr[0], S.ptrT[0], 4), ease(S.ptr[1], S.ptrT[1], 4)];
    S.dark = ease(S.dark, isDark() ? 1 : 0, 6);
    S.t += dt * (1 - 0.7 * scrolled()) * (1 + S.voice * 0.8);
    draw();
    if (S.visible && !document.hidden && !reduced.matches) S.raf = requestAnimationFrame(frame);
  };

  const play = () => {
    if (reduced.matches) { S.dark = isDark() ? 1 : 0; S.voice = 0; draw(); return; } // one static frame
    if (!S.raf && S.visible && !document.hidden) { S.last = 0; S.raf = requestAnimationFrame(frame); }
  };

  addEventListener("pointermove", (e) => {
    S.ptrT = [e.clientX / canvas.clientWidth, 1 - e.clientY / canvas.clientHeight];
    S.onT = e.pointerType === "mouse" ? 1 : 0.6;
  }, { passive: true });
  document.addEventListener("pointerleave", () => { S.onT = 0; });
  new IntersectionObserver(([e]) => { S.visible = e.isIntersecting; play(); }).observe(hero);
  document.addEventListener("visibilitychange", play);
  reduced.addEventListener("change", play);
  new MutationObserver(play).observe(root, { attributes: true, attributeFilter: ["data-theme"] });
  addEventListener("resize", () => { if (reduced.matches) draw(); }, { passive: true });
  addEventListener("scroll", () => { if (reduced.matches) draw(); }, { passive: true }); // keep the static frame's fade in step
  play();
}
