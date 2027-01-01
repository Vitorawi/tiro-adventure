// O popup do pomar. Regra: colorido = pegue, verdinho = crescendo, pálido com cadeado = ainda não.
const cv = document.getElementById("c"), W = 360, PIC = {}, HOUR = 3600, CYCLE = 2 * HOUR;
let g = cv.getContext("2d"), K = 1, OX = 0, OY = 0, H = 704, DPR = 1, T = 0, open = 1, openT = -9, parts = [], flies = [], bagPop = -9, bagN = 0, bagT = -9, lastTouch = 0, down = null, press = "", B = {};
const TREES = [ // at: onde cada fruta fica na copa (fração do desenho); s: tamanho da fruta
  { n: 0, at: [[.3, .42], [.68, .5]], s: 38, left: 0 }, { n: 1, at: [[.36, .53], [.65, .52]], s: 46, left: 80 * 60 },
  { n: 2, at: [[.27, .33], [.72, .36]], s: 40, lock: "Capítulo 12" }, { n: 3, at: [[.27, .36], [.72, .33]], s: 40, lock: "Capítulo 15" }];
TREES.forEach((t, i) => Object.assign(t, { shake: -9, born: -9, done: -9, pop: -9, i }));
const clamp = (v, a, b) => Math.max(a, Math.min(b, v)), mix = (a, b, t) => a + (b - a) * t, ease = t => t < .5 ? 2 * t * t : 1 - (2 - 2 * t) ** 2 / 2, back = t => (t = clamp(t, 0, 1), 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2);
const ready = t => !t.lock && t.left <= 0, ripe = () => TREES.filter(ready);
const clock = s => { const m = Math.max(1, Math.ceil(s / 60)); return m < 60 ? m + " min" : Math.floor(m / 60) + "h" + (m % 60 ? " " + String(m % 60).padStart(2, "0") : ""); };
function fit() {
  DPR = Math.min(3, devicePixelRatio || 1); cv.width = innerWidth * DPR; cv.height = innerHeight * DPR;
  K = Math.min(innerWidth / W, innerHeight / 620); H = Math.min(800, innerHeight / K); OX = (innerWidth / K - W) / 2; OY = (innerHeight / K - H) / 2;
  const top = 170, free = H - 118 - top, h = Math.min(432, free - 6); B = { x: 8, y: top + (free - h) * .4, w: 344, h }; const m = 13; B.ix = B.x + m; B.iy = B.y + m; B.iw = B.w - 2 * m; B.ih = h - 2 * m - 3;
  TREES.forEach((t, i) => { t.w = Math.min(138, B.ih * .345); t.x = B.ix + B.iw * (i % 2 ? .745 : .255); t.y = B.iy + B.ih * (i < 2 ? .425 : .885); }); paint();
}
function draw(n, x, y, w, o) { o = o || {}; const i = PIC[n]; if (!i) return; const h = o.h || w * i.height / i.width; g.save(); g.translate(x, y); if (o.a) g.rotate(o.a); if (o.k) g.transform(1, 0, o.k, 1, 0, 0); g.scale(o.sx ?? 1, o.sy ?? 1); if (o.alpha !== undefined) g.globalAlpha *= clamp(o.alpha, 0, 1); g.drawImage(i, -w * (o.ax ?? .5), -h * (o.ay ?? .5), w, h); g.restore(); }
function word(s, x, y, size, color, line, align) { g.font = `600 ${size}px Fredoka`; g.textAlign = align || "center"; g.textBaseline = "middle"; g.lineJoin = "round"; if (line) { g.lineWidth = size * .22; g.strokeStyle = line; g.strokeText(s, x, y); } g.fillStyle = color; g.fillText(s, x, y); }
function round(x, y, w, h, r) { g.beginPath(); g.roundRect(x, y, w, h, r); }
function nine(n, x, y, w, h, s, d) { const i = PIC[n], W0 = i.width, H0 = i.height, X = [0, s, W0 - s, W0], Y = [0, s, H0 - s, H0], x1 = [x, x + d, x + w - d, x + w], y1 = [y, y + d, y + h - d, y + h]; for (let a = 0; a < 3; a++) for (let b = 0; b < 3; b++) g.drawImage(i, X[a], Y[b], X[a + 1] - X[a], Y[b + 1] - Y[b], x1[a], y1[b], x1[a + 1] - x1[a] + .4, y1[b + 1] - y1[b] + .4); }
function button(s, x, y, w, h, size, on, k) { g.save(); g.translate(x, y + (on ? 2 : 0)); g.scale(k || 1, k || 1); round(-w / 2, -h / 2 + 3, w, h, h * .42); g.fillStyle = "#3f6d12"; g.fill(); round(-w / 2, -h / 2, w, h, h * .42); const c = g.createLinearGradient(0, -h / 2, 0, h / 2); c.addColorStop(0, "#a8e04f"); c.addColorStop(.55, "#72be29"); c.addColorStop(1, "#5ba71d"); g.fillStyle = c; g.fill(); g.lineWidth = 2; g.strokeStyle = "#3b6210"; g.stroke(); round(-w / 2 + 6, -h / 2 + 3, w - 12, h * .26, h * .13); g.fillStyle = "rgba(255,255,255,.3)"; g.fill(); word(s, 0, 1, size, "#fff", "#2f6a08"); g.restore(); }
function pill(t) {
  const y = t.y + 15, pop = 1 + .14 * Math.sin(clamp((T - t.shake) * 7, 0, 3.14));
  if (ready(t)) { const k = back((T - t.done) * 3); button("Pegar", t.x, y, 84, 30, 17, press === "t" + t.i, k * (1 + .025 * Math.sin(T * 3.4 + t.i))); return; }
  const s = t.lock || clock(t.left); g.font = "600 15px Fredoka"; const ic = t.lock ? 0 : 20, w = g.measureText(s).width + 26 + ic;
  g.save(); g.translate(t.x, y); g.scale(pop, pop); round(-w / 2, -14, w, 28, 14); g.fillStyle = t.lock ? "rgba(92,66,44,.86)" : "#55321b"; g.fill();
  if (!t.lock) { g.save(); g.clip(); g.fillStyle = "#7c9c2c"; g.fillRect(-w / 2, -14, w * (1 - t.left / CYCLE), 28); g.restore(); round(-w / 2, -14, w, 28, 14); g.lineWidth = 2; g.strokeStyle = "#55321b"; g.stroke(); draw("clock", -w / 2 + 19, 0, 18); }
  word(s, ic / 2, 1, 15, "#fff6e2"); g.restore();
}
const spot = (t, j) => { const i = PIC["tree" + t.n], h = t.w * i.height / i.width; return [t.x + (t.at[j][0] - .5) * t.w, t.y - h * (1 - t.at[j][1])]; };
function tree(t) {
  const s = T - t.shake, sh = s < .6 ? Math.sin(s * 34) * (1 - s / .6) * .07 : 0, k = Math.sin(T * 1.1 + t.i * 1.9) * .014 + sh, br = 1 + Math.sin(T * 1.7 + t.i) * .006;
  g.fillStyle = "rgba(50,64,0,.24)"; g.beginPath(); g.ellipse(t.x, t.y - 3, t.w * .36, t.w * .075, 0, 0, 7); g.fill();
  draw((t.lock ? "pale" : "tree") + t.n, t.x, t.y, t.w, { ay: 1, k: -k, sy: br });
  const on = ready(t), grown = 1 - clamp(t.left / CYCLE, 0, 1);
  t.at.forEach((_, j) => { let [x, y] = spot(t, j); x += (t.y - y) * k; const own = Math.sin(T * 2.1 + j * 2 + t.i) * .05 + sh * 1.6;
    if (t.lock) { draw("ripe" + t.n, x, y, t.s * .8, { ay: .1, a: own * .4, alpha: .72 }); return; }
    const z = on ? .55 + .45 * back((T - t.done) * 2.6 - j * .15) : mix(.56, .84, grown) * back((T - t.born) * 1.8 - j * .2);
    if (on) { const q = (T * .42 + j * .5 + t.i * .3) % 1; if (q < .35) { const a = Math.sin(q / .35 * 3.14); draw("spark", x + t.s * .3, y - t.s * .02, 17 * a, { a: q * 3 }); } }
    draw((on ? "ripe" : "green") + t.n, x, y, t.s * z, { ay: .08, a: own + (on ? Math.sin(Math.max(0, (T * .5 + j * .5 + t.i * .25) % 1 - .8) * 31.4) * .12 : 0) });
  });
  if (t.lock) { const h = t.w * .96, l = T - t.shake, idle = (T + t.i * 1.7) % 3.6, r = l < .7 ? Math.sin(l * 32) * (1 - l / .7) * .22 : idle < .5 ? Math.sin(idle * 25) * (1 - idle * 2) * .09 : 0; g.save(); g.translate(t.x, t.y - h * .36); g.rotate(r); const w = 40 * (1 + Math.sin(T * 2 + t.i) * .02); draw("bow", 0, l < .7 ? -Math.abs(r) * 14 : 0, w); draw("body", 0, 0, w); g.restore(); }
}
let still, far;
function paint() { // moldura, sombra, gramado e Sítio de trás: desenhados uma vez só
  const s = K * DPR, q = (still = document.createElement("canvas")).getContext("2d"); still.width = (B.w + 60) * s; still.height = (B.h + 60) * s; q.setTransform(s, 0, 0, s, (30 - B.x) * s, (30 - B.y) * s); const old = g; g = q; {
  g.save(); g.shadowColor = "rgba(50,26,4,.5)"; g.shadowBlur = 20 * K * DPR; g.shadowOffsetY = 7 * K * DPR; round(B.x + 2, B.y + 2, B.w - 4, B.h - 4, 24); g.fillStyle = "#6a3214"; g.fill(); g.restore();
  nine("box", B.x, B.y, B.w, B.h, 84, 28);
  g.save(); round(B.ix, B.iy, B.iw, B.ih, 17); g.clip(); const i = PIC.lawn, s = B.iw / i.width, sh = Math.min(i.height, B.ih / s); g.drawImage(i, 0, 0, i.width, sh, B.ix, B.iy, B.iw, sh * s + 1);
  g.restore(); } g = old;
  const i2 = PIC.world, vw = innerWidth / K, vh = innerHeight / K, w = Math.max(vw, vh * i2.width / i2.height), f = (far = document.createElement("canvas")).getContext("2d"); far.width = cv.width; far.height = cv.height; f.scale(s, s); f.drawImage(i2, (vw - w) / 2, 0, w, w * i2.height / i2.width);
}
function popup() {
  const e = T - openT, k = open ? back(e * 3.2) : 1 - clamp(e * 5.5, 0, 1); if (!open && k <= 0) return; g.save(); const cx = B.x + B.w / 2, cy = B.y + B.h; g.translate(cx, cy + (1 - k) * 46); g.scale(mix(.86, 1, k), mix(.8, 1, k)); g.translate(-cx, -cy); g.globalAlpha = clamp(open ? e * 7 : k, 0, 1);
  g.drawImage(still, B.x - 30, B.y - 30, B.w + 60, B.h + 60); g.save(); round(B.ix, B.iy, B.iw, B.ih, 17); g.clip();
  TREES.forEach(tree); particles(p => !p.over); g.restore();
  round(B.ix, B.iy, B.iw, B.ih, 17); g.lineWidth = 2.5; g.strokeStyle = "#6a3214"; g.stroke(); TREES.forEach(pill);
  draw("close", B.x + B.w - 15, B.y + 13, 42 * (press === "x" ? .92 : 1)); g.restore();
  const all = ripe().length > 1; if (all && open) button("Pegar tudo", cx, B.y + B.h - 3, 158, 44, 21, press === "all", back((T - Math.max(...ripe().map(t => t.done))) * 3 - .5));
}
function pick(t, wait) {
  if (!ready(t)) { t.shake = T; return; }
  const bag = [305, H - 66]; t.at.forEach((_, j) => { const [x, y] = spot(t, j); flies.push({ n: "ripe" + t.n, x, y: y + 12, tx: bag[0], ty: bag[1], s: t.s, t: T + (wait || 0) + j * .1, d: .72 }); });
  t.shake = T; t.left = CYCLE; t.born = T + .35; t.done = -9; for (let i = 0; i < 9; i++) parts.push({ n: i % 2 ? "leaf" : "leaf1", x: t.x + (Math.random() - .5) * t.w * .8, y: t.y - t.w * (.4 + Math.random() * .5), vx: (Math.random() - .5) * 50, vy: 15 + Math.random() * 40, g: 50, a: Math.random() * 6, va: (Math.random() - .5) * 5, s: 9 + Math.random() * 7, t: T, d: 1.3 });
  navigator.vibrate && navigator.vibrate(12);
}
function flying() { flies = flies.filter(f => { const t = (T - f.t) / f.d; if (t >= 1) { bagPop = T; bagN = T - bagT > 1.4 ? 1 : bagN + 1; bagT = T; for (let i = 0; i < 6; i++) parts.push({ over: 1, n: "spark", x: f.tx, y: f.ty - 10, vx: Math.cos(i * 1.05) * 70, vy: Math.sin(i * 1.05) * 70, s: 14, t: T, d: .5, g: 0, a: 0, va: 3 }); return false; } const u = clamp(t, 0, 1), e = ease(u); draw(f.n, mix(f.x, f.tx, e), mix(f.y, f.ty, e) - Math.sin(u * 3.14) * 62, f.s * mix(1, .75, e) * (1 + Math.sin(u * 3.14) * .35), { a: Math.sin(u * 6) * .5 }); return true; }); }
function particles(want) { parts = parts.filter(p => { if (!want(p)) return true; const t = (T - p.t) / p.d; if (t >= 1) return false; draw(p.n, p.x, p.y, p.s * (p.over ? Math.sin(t * 3.14) * 1.4 : 1), { a: p.a, alpha: Math.min(1, (1 - t) * 3) }); return true; }); }
const demo = { x: 6, y: 6, w: 118, h: 24 };
function render() {
  const s = K * DPR; g.setTransform(s, 0, 0, s, OX * s, OY * s); g.drawImage(far, -OX, -OY, innerWidth / K, innerHeight / K);
  if (!open) { const k = 1 + Math.sin(T * 4) * .04; button("Abrir o pomar", 180, H * .6, 170, 44, 20, press === "open", k * back((T - openT) * 3 - .5)); }
  popup(); draw("top", 180, 0, 360, { ay: 0 }); draw("tabs", 180, H, 360, { ay: 1 });
  const b = T - bagPop; if (b < .35) { draw("bag", 305, H - 66, 46 * (1 + .28 * Math.sin(b / .35 * 3.14))); }
  const c = T - bagT; if (c < 1.3 && bagN) { const k = back(c * 6) * clamp((1.3 - c) * 6, 0, 1); g.save(); g.translate(330, H - 96); g.scale(k, k); g.beginPath(); g.arc(0, 0, 15, 0, 7); g.fillStyle = "#63b021"; g.fill(); g.lineWidth = 2.5; g.strokeStyle = "#fff8e4"; g.stroke(); word("+" + bagN, 0, 1, 15, "#fff"); g.restore(); }
  flying(); particles(p => p.over);
  if (ripe().length && open && T - lastTouch > 5) { const t = ripe()[0], k = (T % 1.3) / 1.3, d = Math.sin(clamp(k * 2, 0, 1) * 3.14); draw("hand", t.x + 24, t.y + 34 - d * 7, 44, { ay: .1, a: -.2, alpha: clamp((T - lastTouch - 5) * 3, 0, 1) }); }
  round(demo.x, demo.y, demo.w, demo.h, 12); g.fillStyle = press === "demo" ? "rgba(40,20,4,.85)" : "rgba(40,20,4,.6)"; g.fill(); word("teste: +40 min", demo.x + demo.w / 2, demo.y + 12.5, 13, "#fff3dc");
}
function hit(x, y) { // o que está embaixo do dedo
  if (x < demo.x + demo.w + 6 && y < demo.y + demo.h + 10) return "demo";
  if (!open) return y > 170 && y < H - 120 ? "open" : ""; if (Math.hypot(x - (B.x + B.w - 15), y - B.y - 13) < 27) return "x";
  if (ripe().length > 1 && Math.abs(x - 180) < 82 && Math.abs(y - (B.y + B.h - 3)) < 25) return "all";
  const t = TREES.find(t => Math.abs(x - t.x) < t.w * .56 && y > t.y - t.w * 1.02 && y < t.y + 33); return t ? "t" + t.i : "";
}
const at = e => [e.clientX / K - OX, e.clientY / K - OY];
cv.addEventListener("pointerdown", e => { if (down !== null) return; down = e.pointerId; try { cv.setPointerCapture(down); } catch (_) { } lastTouch = T; press = hit(...at(e)); if (press[0] === "t") pick(TREES[+press[1]]); });
cv.addEventListener("pointermove", e => { if (e.pointerId !== down) return; lastTouch = T; const h = hit(...at(e)); if (press[0] === "t" && h[0] === "t" && h !== press) { press = h; if (ready(TREES[+h[1]])) pick(TREES[+h[1]]); } });
const up = e => { if (e.pointerId !== down) return; down = null; const h = hit(...at(e)), p = press; press = ""; if (h !== p) return; if (p === "x") { open = 0; openT = T; } else if (p === "open") { open = 1; openT = T; } else if (p === "all") ripe().forEach((t, i) => pick(t, i * .12)); else if (p === "demo") pass(2400); };
cv.addEventListener("pointerup", up); cv.addEventListener("pointercancel", e => { if (e.pointerId === down) { down = null; press = ""; } });
function pass(s) { TREES.forEach(t => { if (!t.lock && t.left > 0) { t.left -= s; if (t.left <= 0) { t.left = 0; t.done = T; } } }); }
let last = 0; function tick(dt) { T += dt; pass(dt); parts.forEach(p => { p.vy += p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.a += p.va * dt; }); if (open && Math.random() < dt * .35) parts.push({ n: "leaf1", x: B.ix + Math.random() * B.iw, y: B.iy + 20, vx: -14, vy: 24, g: 4, a: 0, va: 1.2, s: 9, t: T, d: 5 }); }
function loop(t) { const dt = Math.min(.05, (t - last) / 1000 || .016); last = t; tick(dt); render(); requestAnimationFrame(loop); }
addEventListener("resize", () => { if (far) fit(); });
Promise.all([document.fonts.load("600 20px Fredoka"), ...Object.keys(ART).map(n => new Promise(r => { const i = new Image(); i.onload = () => { PIC[n] = i; r(); }; i.src = ART[n]; }))]).then(() => { fit(); openT = .25; requestAnimationFrame(loop); });
