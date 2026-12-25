'use strict';
// O Tiro no deque e a vara dele. Um boneco só para a lagoa e para a briga, então a passagem de uma para a outra é contínua.
// Dois jeitos: 'holder' (a vara descansa na forquilha, atrás e acima dele) e 'mouth' (ele morde o cabo e a vara sai para a frente).
// Nada aqui decide regra: quem chama diz a pose, a carga da vara e dá os empurrões (kick, hop). Medidas em u; y para baixo.
{
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
const smooth = (a, b, v) => { const k = clamp((v - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
const toward = (v, goal, step) => (v < goal ? Math.min(goal, v + step) : Math.max(goal, v - step));
const RAD = Math.PI / 180;

// Borda de cima dos dentes (px da arte): dali para cima o focinho é desenhado por cima da vara, então ela fica mesmo dentro da boca.
const LIPS = {
  pull_0: [[295, 173], [300, 168], [310, 167], [320, 164], [330, 158.5], [337, 153], [342, 159]],
  pull_1: [[287, 176], [291, 172], [300, 169.5], [310, 166.5], [320, 162], [329, 157.5], [333, 162]],
  pull_2: [[292, 207], [300, 200.5], [310, 202], [320, 202.5], [330, 201], [338, 198], [342, 203]],
  pull_3: [[295, 168], [300, 163], [310, 161], [320, 157.5], [330, 153], [337, 151], [341, 157]],
  super: [[304, 221], [312, 213], [322, 215], [333, 215], [343, 214], [350, 212], [355, 216]],
  drag: [[209, 208], [215, 199], [225, 198], [235, 198.5], [245, 195], [250, 194], [255, 197]],
};
const FEET_X = { drag: 47 };                             // o desenho dele arrastado está mais para a esquerda na folha
const SIT_X = 88, PULL_X = 74, DECK = -60;               // onde ele senta, onde ele briga e a altura do deque (sobre a água)
const POST = { x: 27, k: 0.62, notch: [15.3, 17.3] };    // a forquilha: lugar, tamanho e onde a vara encosta
const HOLD = { back: 21, a: -56, p: 1.05 };              // vara na forquilha: cabo para trás, ângulo de saída (graus) e jeito da curva
const BITE = { back: 13, len: 118, p: 1.5 };
const STEPS = 26;

self.Tiro = function (T) {
  const { ctx, ARTE, IMG, ready, geo, circle, INK, SUN } = T;
  const P = { tip: [170, 0] };
  const rest = { S: -1, len: 170, bend: 50 };

  function reset(hold = 'holder', pose = 'watch') {
    const n = natural(pose);
    Object.assign(P, {
      pose, prev: '', mix: 1, swap: 0.09, ax: n[0], ay: n[1], avx: 0, avy: 0, x: hold === 'mouth' ? PULL_X : SIT_X, xv: 0,
      hopT: 9, hopH: 10, sq: 0, sqV: 0, lean: 0, leanV: 0, tail: 0, tailA: 6, tailUp: 0, hold, grab: hold === 'mouth' ? 1 : 0, load: 0, loadV: 0, breath: 0, shake: 0, rod: 'worm',
    });
    curve();
  }

  /** A boca de cada pose, a partir dos pés. */
  function natural(pose) { const a = ARTE[`tiro_${pose}`]; return [a.mouth[0] - (FEET_X[pose] ?? a.feet[0]), a.mouth[1] - a.feet[1]]; }

  function spring(v, vel, goal, stiff, damp, dt) {
    for (let left = Math.min(dt, 0.1); left > 1e-6; left -= 1 / 60) {
      const h = Math.min(left, 1 / 60);
      vel += (goal - v) * stiff * h; vel *= Math.exp(-damp * h); v += vel * h;
    }
    return [v, vel];
  }

  // ---------------------------------------------------------------- movimento

  /** Um quadro. w: { pose, hold, rod, load, lean, x, dx, dy, tail: [ritmo, graus, erguido], shake, swap } */
  function update(dt, w) {
    if (T.reduced()) {
      const n = natural(w.pose); P.hold = w.hold; P.rod = w.rod || P.rod;
      Object.assign(P, { pose: w.pose, prev: '', mix: 1, ax: n[0], ay: n[1], x: w.x ?? (w.hold === 'mouth' ? PULL_X : SIT_X), grab: w.hold === 'mouth' ? 1 : 0, load: w.load || 0, sq: 0, lean: 0, hopT: 9, tail: 0, shake: 0, breath: 0 });
      curve(); return;
    }
    if (w.pose !== P.pose) {                             // troca de pose: some por baixo da nova, com um aperto de mola
      P.prev = P.pose; P.pose = w.pose; P.mix = 0; P.swap = w.swap || 0.05; P.sqV -= w.soft ? 0.5 : 1.7;
    }
    P.mix = Math.min(1, P.mix + dt / P.swap);
    if (P.mix >= 1) P.prev = '';
    if (w.hold !== P.hold) { P.hold = w.hold; hop(w.hold === 'mouth' ? 13 : 9); }
    P.rod = w.rod || P.rod;
    P.grab = toward(P.grab, P.hold === 'mouth' ? 1 : 0, dt / 0.24);
    const n = natural(P.pose);
    [P.ax, P.avx] = spring(P.ax, P.avx, n[0] + (w.dx || 0), 430, 26, dt);
    [P.ay, P.avy] = spring(P.ay, P.avy, n[1] + (w.dy || 0), 430, 26, dt);
    [P.x, P.xv] = spring(P.x, P.xv, w.x ?? (P.hold === 'mouth' ? PULL_X : SIT_X), 190, 22, dt);
    [P.sq, P.sqV] = spring(P.sq, P.sqV, 0, 330, 17, dt);
    [P.lean, P.leanV] = spring(P.lean, P.leanV, w.lean || 0, 150, 17, dt);
    [P.load, P.loadV] = spring(P.load, P.loadV, w.load || 0, 260, 12, dt);
    P.sq = clamp(P.sq, -0.2, 0.2); P.load = clamp(P.load, -0.35, 1.5);
    P.hopT += dt; P.breath += dt; P.shake = w.shake || 0;
    const [pace, deg, up] = w.tail || [4, 6, 0];
    P.tail += dt * pace; P.tailA += (deg - P.tailA) * Math.min(1, dt * 7); P.tailUp += ((up || 0) - P.tailUp) * Math.min(1, dt * 9);
    curve();
  }
  // Parado ele não congela: olha para nós, olha a água, olha para cima, cada hora uma coisa.
  const IDLE = [{ pose: 'wag', tail: [10, 11, 2], time: 3 }, { pose: 'watch', tail: [3.4, 6, 0], time: 2.6 }, { pose: 'curious', tail: [5, 7, 0], time: 2 }];
  function idle(dt, only) {
    P.idleLeft = (P.idleLeft ?? 2) - dt;
    if (P.idleLeft <= 0) { P.idleAt = ((P.idleAt ?? 0) + 1 + Math.floor(Math.random() * 2)) % IDLE.length; P.idleLeft = IDLE[P.idleAt].time * (0.75 + Math.random() * 0.6); }
    const i = only === undefined ? P.idleAt ?? 0 : only;
    return { hold: 'holder', pose: IDLE[i].pose, tail: IDLE[i].tail, soft: true, swap: 0.13 };
  }
  /** Empurrões: o puxão dele (vara chicoteia), o pulinho, o aperto. */
  function kick(load = 5, squash = -1.6) { P.loadV += load; P.sqV += squash; }
  function hop(h = 10) { if (P.hopT > 0.2) { P.hopT = 0; P.hopH = h; P.sqV += 1.2; } }

  const HOP = 0.3;
  const hopY = () => (P.hopT < HOP ? -Math.sin(Math.PI * P.hopT / HOP) * P.hopH : 0);

  /** O desenho da pose, torto o bastante para a boca cair onde a mola está. Presa nos pés. */
  function warp(pose) {
    const n = natural(pose), breath = T.reduced() ? 0 : Math.sin(P.breath * 2.7) * 0.011;
    const sy = clamp(P.ay / n[1], 0.87, 1.15) * (1 + P.sq + breath), sx = 1 + (1 - sy) * 0.55;
    const k = clamp((P.ax - sx * n[0]) / n[1], -0.3, 0.3) - P.lean;
    const x = P.x + (P.shake ? Math.sin(P.breath * 58) * P.shake : 0), y = geo.S + DECK + hopY();
    return { sx, sy, k, x, y, mouth: [x + sx * n[0] + k * n[1], y + sy * n[1]] };
  }

  // ---------------------------------------------------------------- a vara

  /** Soma os pedacinhos da curva: ângulo de saída a, abertura b (graus), comprimento len. */
  function tipFrom(x, y, a, b, len, p) {
    for (let i = 0; i < STEPS; i++) { const t = (a + b * Math.pow((i + 0.5) / STEPS, p)) * RAD; x += Math.cos(t) * len / STEPS; y += Math.sin(t) * len / STEPS; }
    return [x, y];
  }
  const restTip = () => [170, Math.max(geo.S - 172, geo.safeTop + 14)];
  const fork = () => [POST.x, geo.S + DECK - (ARTE.rod_holder.h - POST.notch[1]) * POST.k + 1];
  /** A curva de descanso que sai da forquilha e termina em cima da isca. */
  function solveRest() {
    rest.S = geo.S;
    const f = fork(), t = restTip(), want = Math.atan2(t[1] - f[1], t[0] - f[0]) / RAD, far = Math.hypot(t[0] - f[0], t[1] - f[1]);
    let lo = 0, hi = 160;
    for (let i = 0; i < 24; i++) { const b = (lo + hi) / 2, q = tipFrom(0, 0, HOLD.a, b, 1, HOLD.p); if (Math.atan2(q[1], q[0]) / RAD < want) lo = b; else hi = b; }
    const q = tipFrom(0, 0, HOLD.a, lo, 1, HOLD.p);
    rest.bend = lo; rest.len = far / Math.hypot(q[0], q[1]);
  }

  /** Onde a vara está agora: pontos do cabo à ponta. Entre a forquilha e a boca ela voa num arco curto. */
  function curve() {
    if (rest.S !== geo.S) solveRest();
    const g = P.grab, e = g * g * (3 - 2 * g), f = fork(), w = warp(P.pose), m = w.mouth, load = P.load;
    const hold = { x: f[0], y: f[1], a: HOLD.a + Math.max(0, load) * 4, b: rest.bend + load * 27, len: rest.len, back: HOLD.back, p: HOLD.p };
    const bite = { x: m[0], y: m[1], a: -19 - 13 * clamp(load, 0, 1.1) + P.avy * 0.05, b: 10 + 66 * Math.max(0, load) - 30 * Math.max(0, -load), len: BITE.len, back: BITE.back, p: BITE.p };
    const c = {};
    for (const key in hold) c[key] = lerp(hold[key], bite[key], e);
    c.y -= Math.sin(Math.PI * e) * 26;
    const pts = [], a0 = c.a * RAD, n = 5;
    for (let i = 0; i < n; i++) { const d = c.back * (1 - i / n); pts.push([c.x - Math.cos(a0) * d, c.y - Math.sin(a0) * d]); }
    let x = c.x, y = c.y; pts.push([x, y]);
    for (let i = 0; i < STEPS; i++) { const t = (c.a + c.b * Math.pow((i + 0.5) / STEPS, c.p)) * RAD; x += Math.cos(t) * c.len / STEPS; y += Math.sin(t) * c.len / STEPS; pts.push([x, y]); }
    P.pts = pts; P.tip = [x, y]; P.butt = n; P.back = c.back; P.len = c.len; P.thick = lerp(0.5, 0.42, e); P.thin = lerp(0.66, 0.72, e);
  }

  function drawRod() {
    const name = `vara_${P.rod}`;
    if (!ready(name)) return;
    const a = ARTE[name], img = IMG[name], px = img.naturalWidth / a.w, whole = P.back + P.len, u = a.tip[0] / whole, pts = P.pts;
    let done = 0;
    for (let i = 0; i < pts.length - 1; i++) {
      const [x0, y0] = pts[i], [x1, y1] = pts[i + 1], d = Math.hypot(x1 - x0, y1 - y0), over = i < pts.length - 2 ? 0.7 : 0.4;
      const from = done * u, thick = lerp(P.thick, P.thin, done / whole) * 368 / a.w, wide = Math.min((d + over) * u, a.w - from);
      ctx.save(); ctx.translate(x0, y0); ctx.rotate(Math.atan2(y1 - y0, x1 - x0));
      ctx.drawImage(img, from * px, 0, wide * px, img.naturalHeight, 0, -a.tip[1] * thick, d + over, a.h * thick);
      ctx.restore();
      done += d;
    }
  }

  function drawPost() {
    if (!ready('rod_holder')) return;
    const a = ARTE.rod_holder, k = POST.k;
    ctx.drawImage(IMG.rod_holder, POST.x - POST.notch[0] * k, geo.S + DECK + 1 - a.h * k, a.w * k, a.h * k);
  }

  // ---------------------------------------------------------------- o Tiro

  function drawPose(pose, alpha) {
    const name = `tiro_${pose}`, a = ARTE[name], r = ARTE[`rabo_${pose}`], w = warp(pose), fx = FEET_X[pose] ?? a.feet[0];
    if (!ready(name)) return;
    ctx.save(); ctx.globalAlpha = alpha; ctx.transform(w.sx, 0, w.k, w.sy, w.x, w.y); ctx.translate(-fx, -a.feet[1]);
    if (ready(`rabo_${pose}`)) {
      ctx.save(); ctx.translate(a.pivot[0], a.pivot[1]); ctx.rotate((Math.sin(P.tail) * P.tailA - P.tailUp) * RAD);
      ctx.drawImage(IMG[`rabo_${pose}`], -r.pivot[0], -r.pivot[1], r.w, r.h); ctx.restore();
    }
    ctx.drawImage(IMG[name], 0, 0, a.w, a.h);
    ctx.restore();
  }
  /** O focinho de novo, por cima da vara. */
  function drawLip() {
    const pose = P.mix < 0.5 && LIPS[P.prev] ? P.prev : P.pose, lip = LIPS[pose], name = `tiro_${pose}`;
    if (!lip || !ready(name)) return;
    const a = ARTE[name], w = warp(pose), fx = FEET_X[pose] ?? a.feet[0], end = lip[lip.length - 1];
    ctx.save(); ctx.transform(w.sx, 0, w.k, w.sy, w.x, w.y); ctx.translate(-fx, -a.feet[1]);
    ctx.beginPath(); lip.forEach((p, i) => { if (i) ctx.lineTo(p[0] / 3, p[1] / 3); else ctx.moveTo(p[0] / 3, p[1] / 3); });
    ctx.lineTo(end[0] / 3 + 12, end[1] / 3); ctx.lineTo(end[0] / 3 + 12, end[1] / 3 - 16); ctx.lineTo(lip[0][0] / 3, end[1] / 3 - 16); ctx.closePath(); ctx.clip();
    ctx.drawImage(IMG[name], 0, 0, a.w, a.h);
    ctx.restore();
  }

  function draw() {
    const front = P.grab > 0.8, up = -hopY();
    ctx.globalAlpha = 0.24 * (1 - up / 60); ctx.fillStyle = '#2b1405'; ctx.beginPath(); ctx.ellipse(P.x + 2, geo.S + DECK, 36 - up * 0.5, 4.6 - up * 0.08, 0, 0, Math.PI * 2); ctx.fill(); ctx.globalAlpha = 1;
    drawPost();
    if (!front) drawRod();
    if (P.prev && P.mix < 1) drawPose(P.prev, 1);
    drawPose(P.pose, P.prev ? P.mix : 1);
    if (front) { drawRod(); drawLip(); }
  }
  /** A argolinha da ponta, por cima da linha. */
  function drawTip(dy = 0) { circle(P.tip[0], P.tip[1] - dy, 3.2, INK); circle(P.tip[0], P.tip[1] - dy, 1.7, SUN); }

  return { reset, update, draw, drawTip, idle, kick, hop, resize: () => { rest.S = -1; if (P.pose) curve(); else reset(); }, get tip() { return P.tip; }, get x() { return P.x; }, get state() { return P; } };
};
}
