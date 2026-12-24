'use strict';
// Laboratório da pesca: a lagoa viva (tudo o que vem antes da briga). Desenho: LAGOA.md.
// A regra mora no lago.js; aqui o dedo vai até ele e a cena é desenhada. tela.js empresta as peças (T).
// Mundo em u (y = 0 na superfície); na tela: sy = geo.S + y − cam.
{
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
const smooth = (a, b, v) => { const k = clamp((v - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
const toward = (v, goal, step) => (v < goal ? Math.min(goal, v + step) : Math.max(goal, v - step));
const backOut = (k) => 1 + 2.7 * Math.pow(k - 1, 3) + 1.7 * Math.pow(k - 1, 2);

const BAITS = {
  worm: { name: 'Minhoca', deep: 'Raso', art: 'bait_worm', rod: ['#c99a35', '#f6dd85'] },
  dough: { name: 'Massa', deep: 'Meio', art: 'bait_dough', rod: ['#b4452c', '#f08f6c'] },
  lure: { name: 'Isquinha', deep: 'Fundo', art: 'bait_lure', rod: ['#3a6fb4', '#93c6f0'] },
};
// quanto cada peixe mede na lagoa, sobre o tamanho da arte
const SIZE = { lambari: 0.64, tilapia: 0.7, carpa: 0.7, pacu: 0.68, tambaqui: 0.72, cascudo: 0.64, traira: 0.7, pintado: 0.72, poraque: 0.72 };
// joystick: curso do dedo, raio do prato e raio do botão (u)
const JOY = { reach: 40, base: 56, knob: 32 };
const DOT_STEP = 13, SLICES = 10, FACE = 0.88;           // FACE: tamanho da cara quando ele encara de verdade (dança)

self.Lagoa = function (T) {
  const { Lake, Rope, Camera, STEP, BASE } = self.Lago, HELPS = self.Ajudas;
  const { ctx, ARTE, IMG, ready, piece, glow, circle, ring, path, stroke, add, sparks, drops, chips, geo, view, store, hand, INK, CREAM, GOOD, BAD, SKY, SUN, FONT } = T;
  let lake = null, rope = null, cam = null, flow = 'lagoa';
  let clock = 0, acc = 0, alpha = 1;
  const S = {};                                        // tudo o que é só desta tela
  const fishView = new Map();                          // enfeite de cada peixe: onda, virada, cara de frente
  let dots = [], falling = [], coins = [];

  // ---------------------------------------------------------------- começo

  function begin(opts) {
    lake = new Lake(opts); rope = new Rope(18); cam = new Camera();
    fishView.clear(); dots = []; falling = []; coins = [];
    Object.assign(S, {
      stage: 'lake', t: 0, age: 0, freeze: null, record: null, hit: 0,
      word: '', color: CREAM, wordAge: 0, scareT: 0, lostT: 0, lostWord: '', plopT: 0, hop: 9, shakeRod: 0,
      bend: 0, bendV: 0, baitRot: 0, baitRotV: 0, cardsDrop: 0, veil: 0, red: 0, idleAir: 0, idleWater: 0, far: 0,
      pressedOn: null, travel: 0, x: 0, y: 0, holding: false, callAge: 9, blueAge: -1, pawFrom: null, tapAt: -9, pawBorn: 9, pawHop: 9, waitSeen: false,
      bubbleWait: 0, flashEye: 0, rise: null, score: 0, demo: null,
      joy: { x: 180, y: 0, kx: 0, ky: 0, on: false, press: 0, a: 0, placed: false },
    });
    const tip = tipWorld();
    rope.reset(tip, lake.bait);
  }
  function open(bait, seed) {
    flow = 'lagoa';
    const b = BAITS[bait] ? bait : store.get('lab.v3.isca', 'worm');
    begin({ diff: T.diff(), help: T.help(), seed: seed || 1 + Math.floor(Math.random() * 100000), bait: BAITS[b] ? b : 'worm' });
  }
  function train(fish, seed) {
    flow = 'treino';
    begin({ diff: T.diff(), help: T.help(), seed: seed || 1 + Math.floor(Math.random() * 100000), fish });
  }

  // ---------------------------------------------------------------- lugares na tela

  const sy = (y) => geo.S + y - cam.drawY;
  const pawHome = () => ({ x: 180, y: view.H - 104 - geo.safeBottom });
  const cardsTop = () => view.H - geo.safeBottom - 102;
  /** O joystick mora embaixo, onde o polegar alcança; com os cartões na tela, em cima deles. */
  const joyHome = () => ({ x: 180, y: lake.phase === 'air' && !lake.reeling ? cardsTop() - 74 : pawHome().y });
  const tipBase = () => [170, Math.max(geo.S - 172, geo.top + 56)];
  const tipPoint = () => { const t = tipBase(); return [t[0] + S.bend * 0.4, t[1] + S.bend + Math.sin(clock * 34) * S.shakeRod * 5]; };
  const tipWorld = () => { const t = tipBase(); return { x: t[0] + (S.bend || 0) * 0.4, y: t[1] + (S.bend || 0) - geo.S }; };
  const swayNow = () => (lake.phase === 'air' && !T.reduced() ? Math.sin(clock * 1.8) * 5 * (S.holding ? 0.3 : 1) : 0);
  /** A isca entre um passo e outro do motor. */
  const baitNow = () => ({ x: lerp(lake.bait.px, lake.bait.x, alpha) + swayNow(), y: lerp(lake.bait.py, lake.bait.y, alpha) });

  function viewOf(f) {
    let v = fishView.get(f);
    if (!v) { v = { k: f.front ? 1 : 0, faceS: f.face, rot: 0, phase: Math.random() * 7, mood: f.mood, age: 9, front: -1, back: 9, hop: 9 }; fishView.set(f, v); }
    return v;
  }

  // ---------------------------------------------------------------- eventos do motor

  function events() {
    const list = lake.events.splice(0);
    for (const e of list) {
      const b = lake.bait, bx = b.x, byS = sy(b.y);
      switch (e.type) {
        case 'plop': {
          const size = lerp(56, 104, clamp(Math.abs(e.v) / 900, 0, 1)), y = sy(0);
          add({ kind: 'splash', x: e.x, y, r: size, life: 0.55 }); add({ kind: 'ring', x: e.x, y, life: 0.45 });
          if (!T.reduced()) for (let i = 0; i < 9; i++) add({ kind: 'dot', x: e.x + (Math.random() - 0.5) * 30, y, vx: (Math.random() - 0.5) * 190, vy: -90 - Math.random() * 130, g: 620, color: '#eafcff', r: 2.4 + Math.random() * 2.6, life: 0.5 });
          drops(e.x, y + 34, 8, 36);
          S.plopT = 0.7; S.hop = 0; S.shakeRod = 1;
          store.set('lab.v5.desceu', true);
          break;
        }
        case 'out': drops(e.x, sy(0) + 8, 6, 30); if (!T.reduced()) for (let i = 0; i < 5; i++) add({ kind: 'dot', x: e.x + (Math.random() - 0.5) * 20, y: sy(0) - 4, vx: (Math.random() - 0.5) * 60, vy: -40 - Math.random() * 80, g: 700, color: '#eafcff', r: 2.4, life: 0.45 }); break;
        case 'bait': store.set('lab.v3.isca', e.id); break;
        case 'prize': burstPrize(e.x, sy(e.y)); break;
        case 'call': startPath(); break;
        case 'wait': if (lake.call.waitDur < 0.3) break; S.stopWord = store.get('lab.v4.paradas', 0) < 3; store.set('lab.v4.paradas', store.get('lab.v4.paradas', 0) + 1); break;
        case 'go': S.pawHop = 0; S.stopWord = false; break;
        case 'warn': break;
        case 'red': T.shake(0.12); break;
        case 'letgo': if (lake.call) sparks(lake.call.paw.x, sy(lake.call.paw.y), SUN, 9, 34, 90); break;
        case 'scare': S.scareT = 0.9; T.shake(0.28); drops(bx, byS, 12, 90); break;
        case 'lost':
          if (e.why !== 'scare') { S.lostT = 1.4; S.lostWord = e.why === 'spit' ? 'Demorou!' : 'Foi embora!'; }
          dropPath();
          break;
        case 'bite':
          S.blueAge = 0; S.tapAt = -9;
          S.pawFrom = lake.call ? { x: lake.call.paw.x, y: sy(lake.call.paw.y) } : { x: bx, y: byS };
          add({ kind: 'splash', x: bx, y: byS + 8, r: 58, life: 0.35 }); drops(bx, byS, 8, 60); T.shake(0.18);
          dropPath();
          break;
        case 'hooked': hooked(e); break;
        default: break;
      }
    }
  }

  function burstPrize(x, y) {
    add({ kind: 'ring', x, y, life: 0.3 });
    drops(x, y, 7, 30);
    sparks(x, y, SUN, 6, 14, 90);
    coins.push({ x, y, t: 0 });
    S.score++;
  }

  // ---------------------------------------------------------------- o caminho dourado

  function startPath() {
    const c = lake.call;
    S.callAge = 0; S.far = 0; S.pawBorn = 0; S.stopWord = false;
    S.calls = store.get('lab.v5.chamadas', 0); store.set('lab.v5.chamadas', S.calls + 1);
    store.set('lab.v5.chamou', true);
    dots = [];
    const n = Math.max(2, Math.floor(c.total / DOT_STEP));
    for (let i = 1; i <= n; i++) {
      const s = i === n ? c.total : i * c.total / n, p = pointAt(c, s);
      dots.push({ s, x: p.x, y: p.y, pop: false, small: 0, last: i === n });
    }
  }
  /** Ponto do caminho a `s` u do começo (só leitura, sem mexer no motor). */
  function pointAt(c, s) {
    let i = 1;
    while (i < c.len.length - 1 && c.len[i] < s) i++;
    const a = c.len[i - 1], b = c.len[i], k = b > a ? clamp((s - a) / (b - a), 0, 1) : 0;
    return { x: lerp(c.pts[i - 1].x, c.pts[i].x, k), y: lerp(c.pts[i - 1].y, c.pts[i].y, k) };
  }
  function dropPath() {
    for (const d of dots) if (!d.pop) falling.push({ x: d.x, y: d.y, t: 0, v: 20 + Math.random() * 30, r: d.last ? 8 : 4.6 });
    dots = [];
  }

  // as bolinhas são desenhadas uma vez só
  const dot = document.createElement('canvas');
  dot.width = dot.height = 64;
  {
    const g = dot.getContext('2d');
    g.beginPath(); g.arc(32, 32, 24, 0, Math.PI * 2); g.fillStyle = '#ffd640'; g.fill(); g.lineWidth = 8; g.strokeStyle = '#4a2408'; g.stroke();
    g.beginPath(); g.arc(25, 24, 7, 0, Math.PI * 2); g.fillStyle = '#fff8cf'; g.fill();
  }
  const drawDot = (x, y, r, a = 1) => { const s = r * 64 / 24; ctx.globalAlpha = a; ctx.drawImage(dot, x - s / 2, y - s / 2, s, s); ctx.globalAlpha = 1; };

  function drawPath(dt) {
    for (let i = falling.length - 1; i >= 0; i--) {
      const f = falling[i];
      f.t += dt; f.y += f.v * dt;
      if (f.t >= 0.3) { falling.splice(i, 1); continue; }
      drawDot(f.x, sy(f.y), f.r, 1 - f.t / 0.3);
    }
    const c = lake.call;
    if (!c || lake.phase !== 'call') return;
    const n = dots.length, b = lake.bait, wave = (clock % 0.9) * 180;
    // a faixa por onde a isca passa (com a Boinha, bem mais larga)
    const lane = lake.help === 'float' ? 58 : 30, far = Math.max(2, Math.floor(c.pts.length * clamp(S.callAge / 0.4, 0, 1)));
    ctx.lineCap = 'round'; ctx.lineJoin = 'round'; ctx.beginPath();
    for (let i = 0; i < far; i++) { const q = c.pts[i]; if (i) ctx.lineTo(q.x, sy(q.y)); else ctx.moveTo(q.x, sy(q.y)); }
    ctx.lineWidth = lane + 5; ctx.strokeStyle = 'rgba(255,232,140,.16)'; ctx.stroke(); ctx.lineWidth = lane; ctx.strokeStyle = 'rgba(255,214,64,.2)'; ctx.stroke();
    dots.forEach((d, i) => {
      if (d.pop) return;
      const born = clamp((S.callAge - 0.4 * i / n) / 0.16, 0, 1);
      if (born <= 0) return;
      const passed = d.s <= c.s + 0.5;
      if (passed && Math.hypot(b.x - d.x, b.y + BASE.hang - d.y) < 34) {
        d.pop = true;
        add({ kind: 'gold', x: d.x, y: sy(d.y), life: 0.25 });
        sparks(d.x, sy(d.y), SUN, 2, 5, 80);
        return;
      }
      d.small = toward(d.small, passed ? 1 : 0, dt * 6);
      let grow = 1;
      if (!T.reduced() && !passed) {
        const gap = ((d.s - wave) % 162 + 162) % 162, near = Math.min(gap, 162 - gap);
        grow = 1 + 0.35 * clamp(1 - near / 22, 0, 1);
      }
      const r = (d.last ? 8 : 4.6) * (born < 1 && !T.reduced() ? backOut(born) : born) * grow * (1 - 0.45 * d.small);
      if (grow > 1.12) glow('gold', d.x, sy(d.y), r * 3, 0.5);
      drawDot(d.x, sy(d.y), Math.max(0.1, r), 1 - 0.6 * d.small);
    });
    // onde ele vai parar
    for (const stop of c.stops) {
      if (stop.wait < 0.3) continue;                       // as paradinhas do poraquê não aparecem
      const p = pointAt(c, stop.at);
      ctx.globalAlpha = clamp(S.callAge / 0.4, 0, 1);
      ring(p.x, sy(p.y), 11, 6, INK); ring(p.x, sy(p.y), 11, 3, SUN);
      ctx.globalAlpha = 1;
    }
  }

  /** `under`: só o brilho, desenhado antes do peixe para não lavar a cor dele. */
  function drawPaw(under) {
    const c = lake.call;
    if (!c || lake.phase !== 'call') return;
    let x = lerp(c.paw.px, c.paw.x, alpha), y = sy(lerp(c.paw.py, c.paw.y, alpha)) - 0;
    const born = clamp(S.pawBorn / 0.22, 0, 1), far = !c.onNow && c.lead <= 0;
    let wide = 56 * (T.reduced() ? 1 : backOut(born));
    let id = 'hold';
    const danger = c.danger;
    if (danger > 0) {
      if (danger === 2 || S.freeze === 'solte' || T.reduced() || Math.floor(clock * 16) % 2 === 0) id = 'duel_paw_red';
      if (under) glow('red', x, y, 66, danger === 2 ? 0.9 : 0.6);
      if (danger === 2 && !T.reduced()) x += Math.sin(clock * 55) * 1.6;
    } else {
      if (far) { wide = 56 + 10 * clamp(S.far / 0.4, 0, 1) + (T.reduced() ? 0 : Math.sin(clock * 9) * 3); }
      if (c.wait > 0 && c.waitDur >= 0.3 && !T.reduced()) wide *= 1 + 0.07 * Math.sin(clock * 10);
      if (S.pawHop < 0.25 && !T.reduced()) y -= Math.sin(Math.PI * S.pawHop / 0.25) * 12;
      if (under) glow('gold', x, y, wide * (c.onNow ? 1.05 : 0.82), c.onNow ? 0.95 : 0.6);
      if (!under && c.onNow && S.holding && !T.reduced() && Math.random() < 0.3) {
        const a = Math.random() * 7;
        add({ kind: 'star', x: x + Math.cos(a) * 30, y: y + Math.sin(a) * 30, vx: Math.cos(a) * 30, vy: Math.sin(a) * 30, color: '#fff2a8', r: 1.8, life: 0.35, spin: 4 });
      }
    }
    if (under) return;
    piece(id, x, y, Math.max(1, wide));
    if (c.wait > 0 && c.waitDur >= 0.3 && danger === 0) {                    // o anel enche até a hora de andar
      const k = clamp(1 - c.wait / c.waitDur, 0, 1);
      ring(x, y, 39, 9, 'rgba(5,28,55,.5)');
      ctx.lineCap = 'round';
      if (k > 0.01) { ring(x, y, 39, 8, INK, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * k); ring(x, y, 39, 4.6, SUN, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * k); }
    }
  }

  // ---------------------------------------------------------------- peixes

  /** Corpo em fatias emendadas: a cauda ondula e a cabeça fica firme. */
  function swim(name, size, phase, amp) {
    const a = ARTE[name], img = IMG[name], px = img.naturalWidth / a.w, cx = a.center[0], cy = a.center[1];
    if (T.reduced() || amp <= 0) { ctx.drawImage(img, -cx, -cy, a.w, a.h); return; }
    const w = a.w / SLICES, dyAt = (x) => { const u = clamp(1 - x / a.w, 0, 1); return amp / size * Math.pow(u, 1.7) * Math.sin(phase - 3.2 * u); };
    let left = dyAt(0);
    for (let i = 0; i < SLICES; i++) {
      const right = dyAt((i + 1) * w), over = i < SLICES - 1 ? 0.4 : 0;
      ctx.save();
      ctx.transform(1, (right - left) / w, 0, 1, i * w - cx, left);
      ctx.drawImage(img, i * w * px, 0, (w + over) * px, img.naturalHeight, 0, -cy, w + over, a.h);
      ctx.restore();
      left = right;
    }
  }

  const shades = new Map();                             // o vulto de cada espécie, macio e azul
  function shade(id) {
    let c = shades.get(id);
    if (c) return c;
    const name = `peixe_${id}`;
    if (!ready(name)) return null;
    const a = ARTE[name];
    c = document.createElement('canvas'); c.width = Math.ceil(a.w * 0.55); c.height = Math.ceil(a.h * 0.55);
    const g = c.getContext('2d');
    g.drawImage(IMG[name], 0, 0, c.width, c.height);
    g.globalCompositeOperation = 'source-in'; g.fillStyle = '#0c4678'; g.fillRect(0, 0, c.width, c.height);
    shades.set(id, c);
    return c;
  }

  /** Onde o peixe está agora, na tela, e para onde fica a boca dele. */
  function fishAt(f) {
    const v = viewOf(f), half = ARTE[`peixe_${f.id}`].w * SIZE[f.id] * 0.5, x = clamp(lerp(f.px, f.x, alpha), half + 2, 358 - half), y = sy(lerp(f.py, f.y, alpha)), a = ARTE[`peixe_${f.id}`], size = SIZE[f.id];
    const dir = v.faceS >= 0 ? 1 : -1;
    return { x, y, size, mx: x + (a.mouth[0] - a.center[0]) * size * dir, my: y + (a.mouth[1] - a.center[1]) * size + Math.sin(v.rot) * (a.mouth[0] - a.center[0]) * size };
  }

  const isFront = (f, i) => f.mood === 'stare' || (lake.call && lake.call.i === i && lake.call.danger === 2);

  function updateFish(dt) {
    lake.fish.forEach((f, i) => {
      const v = viewOf(f), speed = Math.hypot(f.vx, f.vy), dancing = lake.call && lake.call.i === i;
      v.k = toward(v.k, f.front ? 1 : 0, dt / 0.35);
      v.phase += dt * (3 + speed * 0.075);
      v.amp = 2.2 + Math.min(5, speed * 0.03);
      v.faceS = T.reduced() ? f.face : toward(v.faceS, f.face, dt * 12.5);
      v.age += dt; v.back += dt; v.hop += dt;
      let want = clamp(f.vy / (Math.abs(f.vx) + 60), -0.45, 0.45);
      if ((f.mood === 'look' || dancing) && lake.phase !== 'air') want = clamp(Math.atan2(lake.bait.y + 14 - f.y, Math.abs(lake.bait.x - f.x) + 30), -0.45, 0.45);
      v.rot += (want - v.rot) * Math.min(1, dt * 8);
      const mood = f.mood;
      if (mood !== v.mood) {
        const y = sy(f.y);
        if (mood === 'look' && f.front) { v.hop = 0; drops(f.x + f.face * 36, y - 14, 2, 12); }
        if (mood === 'dodge') drops(f.x, y, 6, 50);
        v.mood = mood; v.age = 0;
      }
      if (mood === 'leave' && Math.random() < dt * 24) drops(f.x - f.face * 40, sy(f.y), 1, 16);
      const front = isFront(f, i);
      if (front) { v.front = v.front < 0 ? 0 : v.front + dt; }
      else if (v.front >= 0) { v.front = -1; v.back = 0; }
    });
  }

  function drawFront(f, x, y, age, size) {
    const name = `frente_${f.id}`, a = ARTE[name];
    if (!ready(name)) return;
    let pop = 1, wx = 1, wy = 1, tilt = 0;
    if (!T.reduced()) {
      pop = age < 0.09 ? 1 : age < 0.19 ? lerp(0.5, 1.14, (age - 0.09) / 0.1) : age < 0.27 ? lerp(1.14, 1, (age - 0.19) / 0.08) : 1;
      const jelly = Math.sin(age * 34) * Math.exp(-age * 9) * 0.16;          // gelatina depois do estouro
      wx = 1 + jelly; wy = 1 - jelly;
      tilt = Math.sin(age * 3.2) * 0.12 * smooth(0.25, 0.5, age);
    }
    const scale = size * pop, deep = f.id === 'pintado';
    const fx = clamp(x, a.w * scale / 2 + 4, 356 - a.w * scale / 2);
    ctx.save(); ctx.translate(fx, y); ctx.rotate(tilt); ctx.scale(scale * wx, scale * wy);
    ctx.drawImage(IMG[name], -a.center[0], -a.center[1], a.w, a.h);
    ctx.restore();
    if (deep) {                                           // no fundo os olhos brilham
      const ex = fx, ey = y - a.h * scale * 0.08;
      glow('gold', ex, ey, 46 * pop, 0.4);
      piece('olhos_abertos', ex, ey, 66 * pop, 0.9, wx, wy, tilt);
    }
  }

  function drawOneFish(f, i, a) {
    const v = viewOf(f), p = fishAt(f);
    let { x, y } = p;
    if (y < -90 || y > view.H + 90) return;
    const size = p.size, dancing = lake.call && lake.call.i === i;
    if (v.k < 1) {                                       // vulto: não liga para esta isca
      const c = shade(f.id);
      if (c) {
        const s = size * 0.9 * (1 + 0.1 * v.k), art = ARTE[`peixe_${f.id}`], dir = v.faceS >= 0 ? Math.max(0.12, v.faceS) : Math.min(-0.12, v.faceS);
        ctx.save(); ctx.globalAlpha = 0.34 * (1 - v.k); ctx.translate(x, y); ctx.rotate(v.rot * (dir > 0 ? 1 : -1)); ctx.scale(dir * s, s);
        ctx.drawImage(c, -art.center[0], -art.center[1], art.w, art.h);
        ctx.restore(); ctx.globalAlpha = 1;
      }
      if (v.k <= 0) return;
    }
    const front = v.front >= 0;
    if (front && (v.front >= 0.09 || T.reduced())) {
      const c = dancing && lake.call;
      v.ox = v.oy = 0;
      if (c) {                                            // a cara cresce e abre lugar: nunca atrás da patinha nem da isca
        const px = c.paw.x, py = sy(c.paw.y), half = ARTE[`frente_${f.id}`].w * FACE / 2, room = half + 34, fits = (q) => px + q * (room + half) <= 356 && px + q * (room + half) >= 4;
        let side = x >= px ? 1 : -1;
        if (!fits(side) && fits(-side)) side = -side;
        const tx = clamp(px + side * room, half + 4, 356 - half), far = Math.abs(tx - px), ty = far < room ? py + (y > py ? 1 : -1) * Math.sqrt(room * room - far * far) * 0.8 : lerp(y, py, 0.5);
        const k = smooth(0.06, 0.2, v.front);
        v.ox = (tx - x) * k; v.oy = (ty - y) * k; x += v.ox; y += v.oy;
      }
      ctx.globalAlpha = a * v.k; drawFront(f, x, y, v.front, c ? FACE : SIZE[f.id] * 1.15); ctx.globalAlpha = 1; return;
    }
    if (!front && v.back < 0.3 && v.ox) { const k = 1 - smooth(0, 0.3, v.back); x += v.ox * k; y += v.oy * k; }          // volta macio para o lugar dele
    let sx = 1, syy = 1, shake = 0;
    if (f.mood === 'look' && f.front) { sx = syy = 1.04; if (v.hop < 0.25 && !T.reduced()) y -= Math.sin(Math.PI * v.hop / 0.25) * 5; }
    if (f.mood === 'dodge') { sx = 1.12; syy = 0.9; }
    if (front) sx = lerp(1, 0.15, clamp(v.front / 0.09, 0, 1));
    else if (dancing && lake.call.danger === 1) sx = lerp(0.2, 1, clamp(lake.call.phaseLeft / lake.call.phaseDur, 0, 1));   // freia e vai girando
    else if (v.back < 0.16 && !T.reduced()) sx = lerp(0.15, 1, backOut(v.back / 0.16));
    if (f.mood === 'scared' && !T.reduced()) shake = Math.sin(clock * 70) * 3;
    const hard = lake.state === 'hooked' && S.rise && f === S.rise.f;
    const name = `peixe_${f.id}${hard ? '_forca' : ''}`;
    if (!ready(name)) return;
    const dir = v.faceS >= 0 ? Math.max(0.12, v.faceS) : Math.min(-0.12, v.faceS);
    ctx.save();
    ctx.globalAlpha = a * v.k;
    ctx.translate(x + shake, y); ctx.rotate(v.rot * (dir > 0 ? 1 : -1)); ctx.scale(dir * size * sx, size * syy);
    swim(name, size, v.phase, v.amp);
    ctx.restore(); ctx.globalAlpha = 1;
    if (f.mood === 'scared') piece('raiva', x + 20 * dir, y - ARTE[name].h * size * 0.45 - 8, 26 * (T.reduced() ? 1 : 1 + 0.1 * Math.sin(clock * 12)));
  }

  // ---------------------------------------------------------------- água, margem, Tiro, vara, linha e isca

  function drawWater() {
    const top = geo.S - cam.drawY;
    if (ready('agua')) {
      const img = IMG.agua, k = img.naturalHeight / 1200, y0 = Math.max(0, top), y1 = Math.min(view.H, top + 1200);
      if (y1 > y0) ctx.drawImage(img, 0, (y0 - top) * k, img.naturalWidth, (y1 - y0) * k, 0, y0, 360, y1 - y0);
    }
    const deep = (cam.drawY + view.H / 2 - geo.S) / 1000, dark = clamp((deep - 0.5) * 0.6, 0, 0.42);
    if (dark > 0.005) {
      ctx.fillStyle = `rgba(3,14,44,${dark.toFixed(3)})`; ctx.fillRect(0, Math.max(0, top), 360, view.H);
      if (dark > 0.05) { const b = baitNow(); glow('gold', b.x, sy(b.y) + 14, 130, dark * 0.7); }
    }
  }

  function drawShore(mouthOut) {
    if (cam.drawY >= geo.S + 70) return;
    ctx.save();
    ctx.translate(0, -cam.drawY);
    if (ready('margem')) ctx.drawImage(IMG.margem, 0, geo.S - 330, 360, 330);
    // linha d'água
    const wave = (x, amp, speed) => geo.S + (T.reduced() ? 0 : Math.sin(x / 23 + clock * speed) * amp + Math.sin(x / 9 - clock * speed * 1.7) * amp * 0.35);
    for (const [shift, lift, speed, width, a] of [[0, 0, 2.4, 2.2, 0.9], [40, 7, -1.8, 1.4, 0.4]]) {
      ctx.globalAlpha = a; ctx.beginPath(); ctx.moveTo(0, wave(shift, 1.6, speed) + lift);
      for (let x = 12; x <= 360; x += 12) ctx.lineTo(x, wave(x + shift, 1.6, speed) + lift);
      stroke(width, '#f4fdff');
    }
    ctx.globalAlpha = 1;
    if (ready('pier')) ctx.drawImage(IMG.pier, 122 - ARTE.pier.end[0], geo.S - 62 - ARTE.pier.end[1], ARTE.pier.w, ARTE.pier.h);
    if (ready('bucket')) { const b = ARTE.bucket; ctx.drawImage(IMG.bucket, 4, geo.S - 62 - b.h * 0.82 + 2, b.w * 0.82, b.h * 0.82); }
    let pose = 'tiro_watch', sq = 1;
    if (lake.state === 'hooked') pose = Math.floor(clock * 7) % 2 ? 'tiro_pull_1' : 'tiro_pull_2';
    else if (S.plopT > 0) pose = 'tiro_alert';
    else if (lake.phase === 'air' && S.holding) pose = 'tiro_reach_0';
    else if (lake.phase !== 'air') pose = 'tiro_curious';
    else if (!T.reduced()) sq = 1 + Math.sin(clock * 2.6) * 0.012;
    ctx.save();
    if (S.hop < 0.3 && !T.reduced()) ctx.translate(0, -Math.sin(Math.PI * S.hop / 0.3) * 12);
    const mouth = T.drawTiro(pose, 1, sq);
    ctx.restore();
    const tip = tipPoint(), [main, light] = BAITS[lake.baitId].rod;
    const hopY = S.hop < 0.3 && !T.reduced() ? -Math.sin(Math.PI * S.hop / 0.3) * 12 : 0;
    const from = [mouth[0] - 9, mouth[1] + 5 + hopY];
    const ctrl = [lerp(mouth[0], tip[0], 0.45) - 4, Math.min(mouth[1], tip[1]) - 22 + S.bend * 0.25];
    const rod = () => { ctx.beginPath(); ctx.moveTo(from[0], from[1]); ctx.quadraticCurveTo(ctrl[0], ctrl[1], tip[0], tip[1]); };
    ctx.lineCap = 'round';
    rod(); stroke(7, INK); rod(); stroke(3.8, main); rod(); stroke(1.1, light);
    ctx.restore();
    void mouthOut;
  }

  /** A linha: uma curva contínua pelos pontos da corda. */
  function drawLine(end) {
    const p = rope.p, n = p.length - 1, tip = tipPoint();
    const at = (i) => (i === 0 ? [tip[0], tip[1] - cam.drawY] : i === n ? end : [lerp(p[i].ox, p[i].x, alpha), sy(lerp(p[i].oy, p[i].y, alpha))]);
    const line = () => {
      ctx.beginPath();
      let prev = at(0);
      ctx.moveTo(prev[0], prev[1]);
      for (let i = 1; i < n; i++) {
        const q = at(i), r = at(i + 1);
        ctx.quadraticCurveTo(q[0], q[1], (q[0] + r[0]) / 2, (q[1] + r[1]) / 2);
      }
      const last = at(n); ctx.lineTo(last[0], last[1]);
    };
    ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    ctx.globalAlpha = 0.55; line(); stroke(3.6, INK); ctx.globalAlpha = 1;
    line(); stroke(1.9, lake.phase === 'bite' || lake.state === 'hooked' ? '#ffd93b' : '#fff3d6');
    if (cam.drawY < tip[1] + 8) { circle(tip[0], tip[1] - cam.drawY, 3.4, INK); circle(tip[0], tip[1] - cam.drawY, 1.8, SUN); }
  }

  function drawBait(x, y, k = 1) {
    const name = BAITS[lake.baitId].art, a = ARTE[name];
    if (!ready(name)) return;
    ctx.save(); ctx.translate(x, y); ctx.rotate(S.baitRot); ctx.scale(k, k);
    ctx.drawImage(IMG[name], -a.ring[0], -a.ring[1], a.w, a.h);
    ctx.restore();
  }
  /** A ajuda da vez vai presa na linha, logo acima da isca. */
  function drawHelp(x, y) {
    const h = HELPS[lake.help];
    if (!h || !ready(h.art)) return;
    const a = ARTE[h.art], k = 22 / Math.max(a.w, a.h * 0.8), sway = T.reduced() ? 0 : Math.sin(clock * 2.2) * 0.12;
    if (lake.help === 'glow') glow('gold', x, y - 24, 40 + (T.reduced() ? 0 : 5 * Math.sin(clock * 5)), 0.7);
    ctx.save(); ctx.translate(x, y - 24); ctx.rotate(sway + S.baitRot * 0.6); ctx.scale(k, k); ctx.drawImage(IMG[h.art], -a.w / 2, -a.h / 2, a.w, a.h); ctx.restore();
  }

  function drawPrizes(a) {
    lake.prizes.forEach((p, i) => {
      if (p.got) return;
      const y = sy(p.y) + (T.reduced() ? 0 : Math.sin(clock * 2 + i * 1.7) * 4);
      if (y < -30 || y > view.H + 30) return;
      glow('gold', p.x, y, 30, 0.32 * a);
      piece('moeda', p.x, y, 20, a);
      piece('bubble', p.x, y, 40, a);
    });
  }

  function drawCoins(dt) {
    for (let i = coins.length - 1; i >= 0; i--) {
      const c = coins[i];
      c.t += dt;
      if (c.t > 0.75) { coins.splice(i, 1); continue; }
      const k = c.t / 0.75, y = c.y - 64 * (1 - (1 - k) * (1 - k));
      ctx.globalAlpha = 1 - smooth(0.65, 1, k);
      piece('moeda', c.x, y, 24, ctx.globalAlpha);
      ctx.font = `700 17px ${FONT}`; ctx.textAlign = 'left'; ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
      ctx.globalAlpha = 1 - smooth(0.65, 1, k);
      ctx.lineWidth = 4; ctx.strokeStyle = INK; ctx.strokeText('+1', c.x + 14, y);
      ctx.fillStyle = CREAM; ctx.fillText('+1', c.x + 14, y);
      ctx.globalAlpha = 1;
    }
  }

  // ---------------------------------------------------------------- embaixo: cartões, trocar, patinha azul

  const cards = () => ['worm', 'dough', 'lure', 'help'].map((id, i) => ({ id, x: 7 + i * 87.3, y: cardsTop() - (id === lake.baitId ? 5 : 0) + S.cardsDrop, w: 84, h: 94 }));
  const cardAt = (x, y) => (S.cardsDrop < 40 && lake.phase === 'air' ? cards().find((c) => x >= c.x - 4 && x <= c.x + c.w + 4 && y >= c.y - 6 && y <= c.y + c.h + 10)?.id : null);
  const swapBox = () => ({ x: 8, y: view.H - geo.safeBottom - 74, w: 66, h: 66 });
  const swapShown = () => lake.state === 'lake' && lake.phase === 'water' && !lake.call && !lake.reeling && S.wetFor > 0.6;
  const onSwap = (x, y) => { const b = swapBox(); return swapShown() && x >= b.x - 4 && x <= b.x + b.w + 6 && y >= b.y - 6 && y <= b.y + b.h + 8; };

  /** Cartão de madeira esticado só no meio (as bordas ficam no tamanho natural). */
  function slice(name, x, y, w, h) {
    if (!ready(name)) return;
    const a = ARTE[name], img = IMG[name], px = img.naturalWidth / a.w, m = a.margins[0];
    const xs = [0, m, a.w - m, a.w], ys = [0, m, a.h - m, a.h], dx = [x, x + m, x + w - m, x + w], dy = [y, y + m, y + h - m, y + h];
    for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) {
      ctx.drawImage(img, xs[i] * px, ys[j] * px, (xs[i + 1] - xs[i]) * px, (ys[j + 1] - ys[j]) * px, dx[i], dy[j], dx[i + 1] - dx[i] + 0.4, dy[j + 1] - dy[j] + 0.4);
    }
  }

  function text(t, x, y, px, weight, color) { ctx.font = `${weight} ${px}px ${FONT}`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillStyle = color; ctx.fillText(t, x, y); }

  function drawCards() {
    if (S.cardsDrop > 140) return;
    for (const c of cards()) {
      const help = c.id === 'help' ? HELPS[lake.help] : null, b = c.id === 'help' ? { name: help ? help.name : 'Ajuda', deep: 'Ajuda', art: help ? help.art : 'ajuda_mais' } : BAITS[c.id];
      const on = c.id === lake.baitId, mid = c.x + c.w / 2;
      if (on) glow('gold', mid, c.y + 47, 62, 0.4);
      slice(on ? 'card_gold' : 'card', c.x, c.y, c.w, c.h);
      if (b.art === 'ajuda_mais') { circle(mid, c.y + 34, 17, INK); circle(mid, c.y + 34, 14.4, SUN); ctx.lineCap = 'round'; path([[mid - 7, c.y + 34], [mid + 7, c.y + 34]]); stroke(4, INK); path([[mid, c.y + 27], [mid, c.y + 41]]); stroke(4, INK); }
      else if (ready(b.art)) { const a = ARTE[b.art], k = Math.min(46 / a.h, 52 / a.w); ctx.drawImage(IMG[b.art], mid - a.w * k / 2, c.y + 32 - a.h * k / 2, a.w * k, a.h * k); }
      text(b.name, mid, c.y + 65, b.name.length > 11 ? 12.6 : 14, 700, INK);
      text(c.id === 'help' && !help ? 'nenhuma' : b.deep, mid, c.y + 80, 12.6, 600, '#7a4a1c');
    }
  }

  function drawSwap() {
    if (!swapShown()) return;
    const b = swapBox(), art = BAITS[lake.baitId].art, a = ARTE[art], k = T.reduced() ? 1 : backOut(clamp((S.wetFor - 0.6) / 0.22, 0, 1));
    ctx.save(); ctx.translate(b.x + 33, b.y + 33); ctx.scale(k, k);
    slice('card', -33, -33, 66, 66);
    if (ready(art)) ctx.drawImage(IMG[art], -a.w * 0.38, -30, a.w * 0.76, a.h * 0.76);
    text('Trocar', 0, 19, 14, 700, INK);
    ctx.restore();
  }

  /** Mordeu: a patinha voa até embaixo, cresce e vira o botão azul. */
  function drawButton() {
    if (S.blueAge < 0) return;
    const home = pawHome(), k = T.reduced() ? 1 : clamp(S.blueAge / 0.18, 0, 1), e = smooth(0, 1, k);
    const from = S.pawFrom || home;
    const x = lerp(from.x, home.x, e), y = lerp(from.y, home.y, e) - Math.sin(Math.PI * k) * 24;
    const hooked = lake.state === 'hooked', wide = lerp(56, 124, e);
    const age = clock - S.tapAt;
    let down = hooked && age < 0.08 ? 1 : clamp(1 - (age - 0.06) / 0.12, 0, 1);
    const beat = T.reduced() ? 0.5 : (clock % 0.3) / 0.3, beating = !hooked && k >= 1;
    if (beating && Math.abs(Math.cos(Math.PI * beat)) < 0.35) down = 1;
    const a = hooked ? 1 - smooth(0.12, 0.3, S.t) : 1;
    if (a <= 0.01) return;
    ctx.globalAlpha = a;
    if (k >= 1) {
      glow('blue', x, y, 116 + (T.reduced() ? 0 : 6 * Math.sin(clock * 8)), 0.55 * a);
      glow('shade', x, y + 34, 92, 0.8 * a);
      ctx.globalAlpha = a;
      if (!hooked) T.timeRing(x, y + 4, 86, clamp(lake.phaseLeft / lake.phaseDur, 0, 1), lake.phaseLeft < 0.6);
      T.buttonBase(x, y + 5, wide / 132);
    } else glow('blue', x, y, wide * 0.9, 0.7);
    piece(k > 0.4 ? 'duel_paw_tired' : 'hold', x, y - 8 * e + 10 * down, wide, a, 1 + 0.02 * down, 1 - 0.06 * down);
    ctx.globalAlpha = 1;
    if (beating) {
      if (S.freeze === 'toque') tapHand(x + 18, y + 8, 1.4, 20);
      else {
        const lift = T.reduced() ? 0 : Math.abs(Math.cos(Math.PI * beat));
        if (beat > 0.5 && !T.reduced()) { const rip = (beat - 0.5) * 2; ctx.globalAlpha = 1 - rip; ring(x + 18, y + 8, 12 + rip * 34, 4, '#fff'); ctx.globalAlpha = 1; }
        hand(x + 18 + lift * 12, y + 8 + lift * 18, 1, 1.25);
      }
    }
  }

  // ---------------------------------------------------------------- a mãozinha e a palavra

  function tapHand(x, y, k = 1.4, travel = 28) {
    const t = T.reduced() ? 0.45 : (clock % 1) / 1, down = smooth(0, 0.3, t) - smooth(0.6, 0.95, t);
    if (down > 0.9) { const rip = clamp((t - 0.3) / 0.3, 0, 1); ctx.globalAlpha = 1 - rip; ring(x, y, 12 + rip * 30, 4, '#fff'); ctx.globalAlpha = 1; }
    hand(x + travel * 0.6 * (1 - down), y + travel * (1 - down), 1, k);
  }

  /** A isca-fantasma mostra por onde a ISCA vai (`at(k)` = ponto da argola na tela); o joystick é empurrado para o mesmo lado e a mão fica só nele. */
  function demo(at, seconds = 1.1) {
    const t = T.reduced() ? 0.6 : (clock % (seconds + 0.55)) / seconds, k = smooth(0.08, 0.95, t);
    const a = clamp(t / 0.1, 0, 1) * (1 - smooth(1.12, 1.4, t));
    for (let i = 1; i <= 7; i++) {
      const j = k - i * 0.07;
      if (j <= 0) continue;
      const p = at(j);
      ctx.globalAlpha = a * (0.9 - i / 9);
      circle(p[0], p[1] + 14, 5 - i * 0.4, '#fff');
    }
    ctx.globalAlpha = 1;
    const p = at(k), q = at(Math.min(1, k + 0.05)), r = at(Math.max(0, k - 0.05)), dx = q[0] - r[0], dy = q[1] - r[1], d = Math.hypot(dx, dy) || 1, m = smooth(0.02, 0.2, t) * (1 - smooth(0.98, 1.15, t));
    glow('white', p[0], p[1] + 16, 34, 0.5 * a);
    ctx.globalAlpha = 0.62 * a; drawBait(p[0], p[1], 1.06); ctx.globalAlpha = 1;
    S.demo = { x: dx / d * m, y: dy / d * m, a };
  }

  /** O joystick: prato de madeira com a isca desenhada no botão. Vermelho e com X quando é para soltar; a luz dourada na borda diz para que lado ir. */
  function drawJoy() {
    const j = S.joy, a = j.a;
    if (a <= 0.01) return;
    const c = lake.phase === 'call' ? lake.call : null, danger = c ? c.danger : 0, show = !j.on ? S.demo : null;
    const px = show ? show.x : j.kx, py = show ? show.y : j.ky, kx = j.x + px * JOY.reach, ky = j.y + py * JOY.reach;
    const bad = danger === 2 || S.freeze === 'solte' || (danger === 1 && (T.reduced() || Math.floor(clock * 16) % 2 === 0));
    if (danger) glow('red', j.x, j.y, 104, 0.75 * a); else glow('shade', j.x, j.y + 8, 82, 0.55 * a);
    ctx.globalAlpha = 0.58 * a; circle(j.x, j.y, JOY.base, bad ? '#5c120e' : '#0a2a4c');
    ctx.globalAlpha = a; ring(j.x, j.y, JOY.base, 9, INK); ring(j.x, j.y, JOY.base, 5, bad ? '#e8553f' : '#c98a45'); ring(j.x, j.y, JOY.base + 1.2, 1.3, bad ? '#ffb3a4' : '#f2c98a');
    for (let i = 0; i < 4; i++) { const w = i * Math.PI / 2; ctx.globalAlpha = 0.6 * a; circle(j.x + Math.cos(w) * 44, j.y + Math.sin(w) * 44, 2.6, '#fff3d6'); }
    // para que lado empurrar agora
    if (c && !danger && c.wait <= 0 && lake.state === 'lake') {
      const q = pointAt(c, Math.min(c.total, c.s + 26)), dx = q.x - lake.bait.x, dy = q.y - lake.bait.y - BASE.hang, d = Math.hypot(dx, dy);
      j.aim = d > 8 ? Math.atan2(dy, dx) : j.aim; j.aimA = toward(j.aimA || 0, d > 8 ? 1 : 0.3, 0.06);
      if (j.aim !== undefined) { ctx.lineCap = 'round'; ctx.globalAlpha = a * j.aimA; const w = j.aim; glow('gold', j.x + Math.cos(w) * JOY.base, j.y + Math.sin(w) * JOY.base, 30, 0.8 * a * j.aimA); ctx.globalAlpha = a * j.aimA; ring(j.x, j.y, JOY.base, 10.5, INK, w - 0.42, w + 0.42); ring(j.x, j.y, JOY.base, 6.6, SUN, w - 0.42, w + 0.42); }
    } else j.aimA = 0;
    ctx.globalAlpha = a;
    const r = JOY.knob * (1 + 0.05 * j.press), live = j.on || (show && Math.hypot(px, py) > 0.2);
    circle(kx, ky + 4.5, r, INK); circle(kx, ky, r, INK); circle(kx, ky, r - 3.2, bad ? '#ff6b52' : live ? '#ffd95e' : '#ffe9bd'); ring(kx, ky, r - 5.6, 1.8, 'rgba(255,255,255,.75)');
    const name = BAITS[lake.baitId].art, art = ARTE[name], k = 40 / art.h;
    if (ready(name)) { ctx.globalAlpha = a * (bad ? 0.35 : 1); ctx.drawImage(IMG[name], kx - art.w * k / 2, ky - art.h * k / 2, art.w * k, art.h * k); }
    ctx.globalAlpha = 1;
    if (danger) piece('mark_x', kx, ky, 34 * (T.reduced() ? 1 : 1 + 0.08 * Math.sin(clock * 16)), a);
    if (show && show.a > 0.02 && !danger) hand(kx + 12, ky + 12, show.a * a, 1.35);
  }

  function updateJoy(dt) {
    const j = S.joy, home = joyHome(), k = 1 - Math.exp(-dt * 13);
    if (!j.placed) { j.x = home.x; j.y = home.y; j.placed = true; }
    if (!j.on) { j.x += (home.x - j.x) * k; j.y += (home.y - j.y) * k; j.kx *= 1 - k; j.ky *= 1 - k; }
    j.press = toward(j.press, j.on ? 1 : 0, dt / 0.1);
    j.a = toward(j.a, lake.phase === 'bite' || lake.state === 'hooked' ? 0 : lake.reeling ? 0.4 : 1, dt / 0.14);
  }

  function drawHandHint() {
    S.demo = null;
    if (lake.state !== 'lake' || S.freeze) return;
    const b = baitNow(), y = sy(b.y);
    if (lake.phase === 'air') {
      if (!S.holding && !lake.reeling && (!store.get('lab.v5.desceu', false) || S.idleAir > 2.5)) demo((k) => [b.x, y + 150 * k]);
    } else if (lake.phase === 'water') {
      if (lake.reeling || S.holding || (store.get('lab.v5.chamou', false) && S.idleWater <= 3.5)) return;
      let best = null, d0 = 1e9;
      for (const f of lake.fish) { if (!f.front) continue; const d = Math.hypot(f.x - lake.bait.x, f.y - lake.bait.y - 14); if (d < d0 && sy(f.y) > 20 && sy(f.y) < view.H - 40) { d0 = d; best = f; } }
      if (!best) return;
      const p = fishAt(best);
      glow('gold', p.x, p.y, 62 + (T.reduced() ? 0 : 6 * Math.sin(clock * 4)), 0.4);
      const dx = p.x - b.x, dy = p.y - (y + 14), d = Math.max(1, Math.hypot(dx, dy)), stop = Math.max(0, d - 58) / d;
      demo((k) => [b.x + dx * stop * k, y + dy * stop * k]);
    } else if (lake.phase === 'call' && lake.call) {
      const c = lake.call;
      if (c.danger > 0 || c.wait > 0 || c.lead > 0 || (c.nearNow && S.holding)) return;
      if (store.get('lab.v5.seguiu', false) && S.far < 0.6) return;
      // da isca até a patinha e dali pelo caminho
      const gap = Math.hypot(c.paw.x - b.x, c.paw.y - BASE.hang - b.y), part = clamp(gap / (gap + 130), 0, 0.6);
      demo((k) => { if (k < part) { const e = k / part; return [lerp(b.x, c.paw.x, e), sy(lerp(b.y, c.paw.y - BASE.hang, e))]; } const p = pointAt(c, Math.min(c.total, c.s + 130 * (k - part) / (1 - part))); return [p.x, sy(p.y - BASE.hang)]; }, 1.2);
    }
  }

  function chooseWord(dt) {
    let word = '', color = CREAM;
    const c = lake.call;
    if (lake.state === 'hooked') { word = S.perfect ? 'Perfeito!' : 'Fisgou!'; color = SUN; }
    else if (c && c.danger > 0 && lake.phase === 'call') { word = S.holding ? 'Solte!' : 'Não toque!'; color = BAD; }
    else if (S.scareT > 0) { word = 'Assustou!'; color = BAD; }
    else if (lake.phase === 'bite') { word = 'Toque!'; color = SKY; }
    else if (S.lostT > 0) { word = S.lostWord; color = BAD; }
    else if (lake.phase === 'call' && c) {
      if (c.wait > 0 && S.stopWord) { word = 'Espere!'; color = GOOD; }
      else if ((S.callAge < 1.6 && S.calls < 3) || S.far > 0.6) { word = 'Leve a isca!'; color = GOOD; }
    } else if (lake.phase === 'water') {
      if (!lake.reeling && lake.arrived && (store.get('lab.v5.chamadas', 0) < 2 || S.idleWater > 3.5)) { word = 'Leve até um peixe!'; color = GOOD; }
    } else if (!S.holding && !lake.reeling && S.lostT <= 0) { word = 'Desça a isca!'; color = GOOD; }
    if (word !== S.word) { S.word = word; S.color = color; S.wordAge = 0; }
    S.wordAge += dt;
  }

  function wordPlace() {
    if (lake.phase === 'bite') return pawHome().y - 96;
    return (S.joy.on ? S.joy.y : joyHome().y) > view.H * 0.55 ? Math.min(joyHome().y, S.joy.on ? S.joy.y : 1e9) - 92 : view.H - 62 - geo.safeBottom;      // sempre em cima do joystick
  }

  function drawWord() {
    if (!S.word || (S.word === 'Toque!' && S.blueAge < 0.18)) return;          // a patinha azul ainda está passando
    let pop = 1;
    if (!T.reduced()) {
      const age = S.wordAge;
      pop = age < 0.14 ? 0.6 + 0.62 * (age / 0.14) : 1 + 0.22 * Math.max(0, 1 - (age - 0.14) / 0.1);
      if (S.word === 'Solte!' || S.word === 'Não toque!') pop *= 1 + 0.06 * Math.sin(clock * 16);
    }
    T.drawWordAt(S.word, S.color, wordPlace(), pop, 340);
  }

  // ---------------------------------------------------------------- fisgou: sobe e vira briga

  function hooked(e) {
    const f = lake.fish[lake.call.i];
    S.perfect = e.perfect; S.clean = e.clean; S.t = 0; S.tapAt = clock;
    S.rise = { f, cam: cam.y, x: f.x, y: f.y, dur: cam.y > 20 && !T.reduced() ? 0.5 : 0.2 };
    store.set('lab.v5.seguiu', true);
    sparks(pawHome().x, pawHome().y, SUN, 16, 58, 150);
    const p = fishAt(f);
    sparks(p.x, p.y, '#fff', 8, 30, 90);
    S.record = T.saveCall(lake, flow);
    S.holding = false;
  }

  function updateRise(dt) {
    S.t += dt;
    const r = S.rise, f = r.f, v = viewOf(f);
    const k = clamp((S.t - 0.1) / r.dur, 0, 1), e = k * k * (3 - 2 * k);
    cam.y = cam.py = lerp(r.cam, 0, e);
    const tx = 206, ty = 112;
    f.px = f.x = lerp(r.x, tx, e) + (T.reduced() || k <= 0 ? 0 : Math.sin(S.t * 30) * 4);
    f.py = f.y = lerp(r.y, ty, e);
    f.vx = (tx - r.x) * 2; f.vy = -300 * (1 - e);
    f.face = -1;
    v.faceS = toward(v.faceS, -1, dt * 12);
    v.phase += dt * 26; v.amp = 6; v.front = -1; v.back = 9;
    v.rot += (0.25 - v.rot) * Math.min(1, dt * 8);
    cam.drawY = cam.y;
    if (k > 0 && k < 1 && Math.random() < dt * 40) drops(f.x + 40, sy(f.y) + 10, 1, 24);
    const p = fishAt(f);
    rope.step(tipWorld(), { x: p.mx, y: p.my - geo.S + cam.y }, 1.0);
    if (k >= 1 && S.stage !== 'gone') {
      S.stage = 'gone';                                   // daqui em diante é a briga
      T.enterFight({ id: lake.hooked, diff: lake.diff }, { x: p.x, y: p.y, size: p.size, face: -1, perfect: S.perfect, clean: S.clean, flow, rod: BAITS[lake.baitId].rod, record: S.record });
    }
  }

  // ---------------------------------------------------------------- um quadro

  function stepOnce() {
    lake.step();
    const b = lake.bait;
    rope.step(tipWorld(), lake.phase === 'bite' && lake.call ? mouthWorld() : { x: b.x + swayNow(), y: b.y }, lake.phase === 'bite' ? 1.0 : 1.035);
    cam.step(b, lake.vel, view.H, geo.S, lake.phase === 'bite' ? 0.36 : 0.43);
    events();
  }
  function mouthWorld() {
    const f = lake.fish[lake.call.i], v = viewOf(f), a = ARTE[`peixe_${f.id}`], s = SIZE[f.id], dir = v.faceS >= 0 ? 1 : -1;
    return { x: f.x + (a.mouth[0] - a.center[0]) * s * dir, y: f.y + (a.mouth[1] - a.center[1]) * s };
  }

  function update(dt) {
    if (!lake) return;
    clock += dt;
    if (lake.state === 'hooked') { updateRise(dt); if (S.stage !== 'gone') chooseWord(dt); return; }
    // vermelho e azul congelam na primeira vez
    const c = lake.call;
    if (S.freeze === 'toque' && lake.phase !== 'bite') { S.freeze = null; store.set('lab.v3.toque', true); }
    if (!S.freeze) {
      acc += Math.abs(dt - STEP) < 0.003 ? STEP : dt;    // quadro de 60: um passo certinho, sem tremedeira
      while (acc >= STEP - 1e-6 && lake.state === 'lake' && !S.freeze) {
        acc -= STEP; stepOnce();
        const k = lake.call;
        if (k && lake.phase === 'call' && k.danger === 1 && S.holding && k.phaseLeft <= 0.1 && !store.get('lab.v3.solte', false)) S.freeze = 'solte';
        else if (lake.phase === 'bite' && lake.phaseDur - lake.phaseLeft >= 0.18 && !store.get('lab.v3.toque', false)) S.freeze = 'toque';
      }
      if (acc < 0 || S.freeze) acc = 0;
    } else acc = 0;
    alpha = S.freeze ? 1 : clamp(acc / STEP, 0, 1);
    if (lake.state === 'hooked') return;
    const was = cam.drawY ?? cam.y;
    cam.drawY = lerp(cam.py, cam.y, alpha);
    if (cam.drawY !== was) T.shiftParts(was - cam.drawY);
    const b = lake.bait, slow = S.freeze ? 0 : dt;
    S.age += dt;
    S.callAge += slow; S.pawBorn += slow; S.pawHop += slow;
    S.scareT = Math.max(0, S.scareT - slow); S.lostT = Math.max(0, S.lostT - slow); S.plopT = Math.max(0, S.plopT - slow);
    S.hop += dt; S.shakeRod = Math.max(0, S.shakeRod - dt / 0.4);
    if (S.blueAge >= 0) { S.blueAge += dt; if (lake.phase !== 'bite') S.blueAge = -1; }
    if (lake.phase === 'bite') S.joy.on = false;
    updateJoy(dt);
    S.wetFor = lake.phase === 'water' && !lake.call && !lake.reeling ? (S.wetFor || 0) + slow : 0;
    S.idleAir = lake.phase === 'air' && !S.holding ? S.idleAir + slow : 0;
    S.idleWater = lake.phase === 'water' && !lake.call ? S.idleWater + slow : 0;
    S.far = lake.phase === 'call' && c && c.lead <= 0 && c.danger === 0 && !c.nearNow ? S.far + slow : 0;
    // vara, isca e cartões em mola
    const bendTo = clamp(lake.vel.y * 0.035, -10, 30);
    S.bendV += (bendTo - S.bend) * 160 * Math.min(dt, 0.03); S.bendV *= Math.exp(-11 * dt); S.bend += S.bendV * Math.min(dt, 0.03);
    const rotTo = lake.phase === 'bite' ? 0 : clamp(lake.vel.x * 0.0011, -0.6, 0.6) + (T.reduced() ? 0 : Math.sin(clock * 1.8) * 0.06);
    S.baitRotV += (rotTo - S.baitRot) * 130 * Math.min(dt, 0.03); S.baitRotV *= Math.exp(-9 * dt); S.baitRot += S.baitRotV * Math.min(dt, 0.03);
    const hide = lake.phase !== 'air' || lake.reeling || (S.holding && S.travel > 10);
    S.cardsDrop = toward(S.cardsDrop, hide ? 150 : 0, dt * 750);
    S.veil = toward(S.veil, lake.phase === 'call' ? 1 : 0, dt / 0.25);
    const red = lake.phase === 'call' && c && c.danger === 2;
    S.red = toward(S.red, red ? 1 : 0, dt / (red ? 0.14 : 0.22));
    updateFish(slow);
    // bolhas saindo da isca quando ela corre dentro d'água
    const speed = Math.hypot(lake.vel.x, lake.vel.y);
    if (b.y > 10 && speed > 160 && Math.random() < dt * Math.min(26, speed * 0.05)) drops(b.x, sy(b.y) + 6, 1, 10);
    chooseWord(dt);
  }

  function draw(dt) {
    if (!lake) return;
    if (cam.drawY === undefined) cam.drawY = cam.y;
    drawWater();
    drawShore();
    lake.fish.forEach((f, i) => { if (!f.front) drawOneFish(f, i, 1); });
    drawPrizes(1 - 0.8 * S.veil);       // na chamada só o peixe e a isca importam
    for (const r of lake.rocks) { const y = sy(r.y); if (y > -60 && y < view.H + 60) piece('pedra', r.x, y, 104); }
    if (S.veil > 0.01) { const top = Math.max(0, geo.S - cam.drawY); ctx.fillStyle = `rgba(4,26,64,${(0.22 * S.veil).toFixed(3)})`; ctx.fillRect(0, top, 360, view.H - top); }
    drawPath(dt);
    const dancer = lake.call ? lake.call.i : -1;
    lake.fish.forEach((f, i) => { if (f.front && i !== dancer) drawOneFish(f, i, 1 - 0.5 * S.veil); });
    if (lake.phase !== 'bite') drawPaw(true);
    if (dancer >= 0) drawOneFish(lake.fish[dancer], dancer, 1);
    if (lake.phase !== 'bite') drawPaw();
    const b = baitNow(), bite = lake.phase === 'bite' || lake.state === 'hooked';
    let end = [b.x, sy(b.y)];
    if (bite) {
      const p = fishAt(lake.state === 'hooked' ? S.rise.f : lake.fish[dancer]);
      end = [p.mx, p.my];
    }
    drawLine(end);
    if (!bite) { drawHelp(end[0], end[1]); drawBait(end[0], end[1]); }
    drawCoins(dt);
    if (S.red > 0.01) T.redBath(S.red);
    drawCards();
    drawSwap();
    drawHandHint();
    drawJoy();
    drawButton();
    if (S.freeze === 'solte') releaseHand();
    T.drawParts();
    drawWord();
  }

  /** A mãozinha que sai da tela (primeira vez no vermelho). */
  function releaseHand() {
    const t = T.reduced() ? 0.4 : (clock % 0.9) / 0.9, rise = smooth(0.1, 0.65, t);
    const x = clamp(S.joy.x + 62 + rise * 22, 46, 318), y = clamp(S.joy.y + 4 - rise * 60, 80, view.H - 90);
    ctx.globalAlpha = 1 - smooth(0.75, 1, t);
    for (let i = 0; i < 3; i++) ring(x - 14, y + 34, 16 + i * 9, 3.4, '#fff', Math.PI * 0.6, Math.PI * 1.15);
    ctx.globalAlpha = 1;
    hand(x, y, 1 - smooth(0.82, 1, t), 1.4);
  }

  // ---------------------------------------------------------------- dedo

  function down(x, y, primary) {
    if (!lake || lake.state !== 'lake') return;
    if (!primary) { if (lake.phase === 'bite') { lake.tap(); events(); } return; }
    S.x = x; S.y = y; S.travel = 0;
    if (lake.phase === 'bite') { S.holding = true; S.tapAt = clock; lake.press(); events(); return; }
    if (onSwap(x, y)) { S.pressedOn = 'swap'; S.holding = false; return; }
    S.pressedOn = cardAt(x, y);
    S.holding = true;
    if (!S.pressedOn) grabJoy(x, y);
    lake.press(); events();
  }

  /** O joystick nasce embaixo do dedo, onde quer que ele encoste. */
  function grabJoy(x, y) { Object.assign(S.joy, { x, y, kx: 0, ky: 0, on: true, placed: true }); }

  function move(dx, dy) {
    if (!lake || lake.state !== 'lake') return;
    S.x += dx; S.y += dy;
    if (S.pressedOn === 'swap') return;
    S.travel += Math.hypot(dx, dy);
    const j = S.joy;
    if (!j.on && S.holding && S.travel > 10 && lake.phase !== 'bite') grabJoy(S.x, S.y);       // começou em cima de um cartão e arrastou
    if (!j.on) return;
    if (!lake.holding && lake.danger === 0 && S.scareT < 0.4 && lake.phase !== 'bite') lake.press();       // assustou e o dedo continuou na tela: volta a mandar
    let vx = S.x - j.x, vy = S.y - j.y; const l = Math.hypot(vx, vy);
    if (l > JOY.reach) { const k = (l - JOY.reach) / l; j.x += vx * k; j.y += vy * k; vx -= vx * k; vy -= vy * k; }          // passou do curso: o prato vem junto, e virar responde na hora
    j.kx = vx / JOY.reach; j.ky = vy / JOY.reach;
    lake.stick(j.kx, j.ky);
  }

  function up() {
    if (S.joy) S.joy.on = false;
    if (!lake || lake.state !== 'lake') { S.holding = false; return; }
    const on = S.pressedOn;
    S.pressedOn = null; S.holding = false;
    if (on === 'swap') { if (S.travel < 10) { lake.reel(); add({ kind: 'ring', x: swapBox().x + 33, y: swapBox().y + 33, life: 0.3 }); } events(); return; }
    if (S.travel < 10 && on === 'help') { lake.drop(); T.openHelps(); }
    else if (S.travel < 10 && on) { lake.drop(); lake.setBait(on); bubblesUp(); }
    else if (S.travel < 10 && lake.phase !== 'bite' && lake.poke(S.x, S.y - geo.S + cam.drawY)) lake.drop();
    else lake.release();
    if (S.freeze === 'solte') { S.freeze = null; store.set('lab.v3.solte', true); }
    events();
  }

  function bubblesUp() {
    for (let i = 0; i < 12; i++) add({ kind: 'bub', x: 20 + Math.random() * 320, y: geo.S + 60 + Math.random() * (view.H - geo.S - 180), vy: -70 - Math.random() * 90, r: 2 + Math.random() * 5, life: 0.8 });
  }

  return {
    open, train, down, move, up, update, draw,
    /** Saiu no meio: a pescaria que passou de 4 s também é guardada. */
    quit() {
      if (lake && lake.state === 'lake' && lake.time > 4) T.saveCall(lake, flow);
      lake = null;
    },
    /** Para os testes: anda n quadros de 1/60. */
    stepLake(n, before) {
      for (let i = 0; i < n && lake && S.stage !== 'gone' && !S.freeze; i++) { before?.(lake); update(STEP); draw(STEP); }
    },
    get lake() { return lake; },
    get cam() { return cam ? cam.y : 0; },
    get word() { return S.word; },
    get freeze() { return S.freeze; },
    get baitId() { return lake ? lake.baitId : store.get('lab.v3.isca', 'worm'); },
    get joy() { return S.joy; },
    setHelp(id) { if (lake && lake.state === 'lake') lake.setHelp(id); },
    screenY: (y) => sy(y),
  };
};
}
