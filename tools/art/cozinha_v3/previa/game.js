/* Cozinhar junto v3 (prévia jogável). Mundo virtual com 360 u de largura; lógica em passo fixo. */
'use strict';

/* ====================================================================== CONFIG (todos os números) */
const CONFIG = {
  step: 1 / 120,
  points: { weak: 4, good: 10, perfect: 15 },
  combos: [[14, 3], [8, 2], [4, 1.5]],          // [sequência mínima, multiplicador]
  stars: { first: 0.20, second: [0.50, 0.62], third: [0.86, 0.92] },   // [nível 1, nível 9]
  goldWeight: 2,
  trans: 0.5, word: 0.7,
  chop: {
    ring: [0.85, 0.55], tol: [26, 18],          // [nível 1, nível 9]
    perfectFrom: 0.65, grace: 0.20,
    swipeMin: 35, longSwipe: 70, eggDrag: 40,
    cornDist: 180, calm: 1.8,                  // gestos sem anel (puxar, esfregar, sementes): folga em voltas do anel
    swap: 0.35, firstDelay: 0.15,
  },
  oat: { speed: 0.42, target: 0.66, perfect: 0.055, band: 0.12 },
  stir: {
    time: 10.5, window: 1.5, perfectFrac: 0.65, goodFrac: 0.35,
    green: [[2.6, 10.5], [3.4, 9.0]], meterMax: 13,
    turnWindow: 0.7, rise: 0.3, fall: 0.8, coastHold: 0.7, coast: 1.8,   // embalo: soltar segura o ponteiro e só depois ele cai devagar
    switches: { 1: 2, 5: 2, 9: 3 }, soon: 0.9,             // trocas; aviso antes de cada uma
    turnNeed: 0.55, turnFast: 1.9,                                      // voltas para valer a troca; até quantos s é Perfeito
  },
  plate: {
    pourSpeed: 0.42, pourTarget: 0.72, pourPerfect: 0.055, pourBand: 0.12,
    swing: [2.4, 1.5], swingAmp: 112, perfect: 9, good: 22, fall: 0.28, afterLast: 0.45,
    load: 0.3, lead: [0.4, 0.62],                              // pinça buscando a peça; folga até a 1ª passagem pelo lugar
    squash: 0.6, pieceSquash: 0.88,                            // perspectiva: posições e peças
    fingerRoom: 76,                                            // madeira livre embaixo da tábua
    cream: {
      gain: 1, width: 9.5, done: 0.95, capture: 30, ahead: 12, idle: 6, smooth: 18,
      perfect: [6, 4.5], good: [13, 10],                       // desvio médio em u [nível 1, nível 9]
    },
    present: { down: 0.35, hold: 0.3, up: 0.4, end: 0.15 },
  },
};

const DISHES = [
  { name: 'Papinha de cenoura e ovo', ings: ['carrot', 'egg'], color: '#ff9419', dark: '#d96a05' },
  { name: 'Papinha da roça', ings: ['pumpkin', 'corn', 'egg'], color: '#ffa51f', dark: '#dd7a06' },
  { name: 'Mingau de aveia e banana', ings: ['oat', 'banana'], color: '#f6dca0', dark: '#d8b266' },
];
const HITS = { carrot: 6, banana: 5, egg: 3, pumpkin: 3, corn: 4, oat: 2 };
const ICON = { carrot: 'carrot', egg: 'egg', pumpkin: 'pumpkin', corn: 'corn', oat: 'oat', banana: 'banana' };
const STAGE_NAMES = ['Picar', 'Mexer', 'Montar'];
const PRIZE = { 1: 'Pronto 25% mais rápido', 2: 'Pronto na metade do tempo', 3: 'Pronto em 1/4 do tempo' };

/* ====================================================================== utilidades */
const $ = id => document.getElementById(id);
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const lerp = (a, b, t) => a + (b - a) * t;
const byLevel = (pair, lvl) => lerp(pair[0], pair[1], (lvl - 1) / 8);
const tier = (table, lvl) => table[lvl >= 9 ? 9 : lvl >= 5 ? 5 : 1];
const TAU = Math.PI * 2;
const rnd = (a, b) => a + Math.random() * (b - a);
const gauss = () => (Math.random() + Math.random() + Math.random() - 1.5) * 1.15;
const REDUCED = !!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
const store = {
  get(k, d) { try { const v = localStorage.getItem('cozinha3:' + k); return v === null ? d : JSON.parse(v); } catch (e) { return d; } },
  set(k, v) { try { localStorage.setItem('cozinha3:' + k, JSON.stringify(v)); } catch (e) { /* sem armazenamento */ } },
};

/* ====================================================================== imagens */
const IMG = {};
const NAMES = ['bg', 'tiro_happy', 'tiro_sniff', 'tiro_wow', 'tiro_oops', 'pumpkin', 'pumpkin_open', 'egg', 'egg_crack', 'egg_open',
  'corn', 'corn_bare', 'banana', 'carrot', 'oat', 'pot', 'bowl', 'spoon', 'cup', 'board', 'slice_1', 'slice_2', 'slice_3',
  'cube_1', 'cube_2', 'cube_3', 'hand', 'steam', 'drop', 'sparkle', 'puree',
  'g_ear', 'g_eyes', 'g_egg', 'g_flower', 'g_petal', 'g_corn', 'g_parsley', 'g_leaf', 'g_banana', 'g_cookie', 'g_tongue', 'g_flakes', 'g_bone', 'g_paw', 'tongs', 'bottle', 'cloche', 'tray'];
const loadAll = Promise.all(NAMES.map(n => new Promise(res => {
  const im = new Image();
  let tries = 0;
  im.onload = () => res();
  im.onerror = () => { if (++tries > 4) { console.error('imagem ausente: ' + n); res(); } else setTimeout(() => { im.src = 'img/' + n + '.webp?r=' + tries; }, 400 * tries); };
  im.src = 'img/' + n + '.webp';
  IMG[n] = im;
})));

/* Banana endireitada e perfil (topo/altura por coluna) da cenoura e da banana. */
const STRIP = {};
function buildStrip(name, straighten) {
  const im = IMG[name], w = im.width, h = im.height;
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  const g = c.getContext('2d'); g.drawImage(im, 0, 0);
  const prof = [];
  try {
    const d = g.getImageData(0, 0, w, h).data;
    for (let x = 0; x < w; x++) {
      let a = -1, b = -1;
      for (let y = 0; y < h; y++) if (d[(y * w + x) * 4 + 3] > 120) { if (a < 0) a = y; b = y; }
      prof.push(a < 0 ? [h / 2, 0] : [a, b - a + 1]);
    }
  } catch (e) { for (let x = 0; x < w; x++) prof.push([h * 0.2, h * 0.6]); }
  if (straighten) {
    const out = document.createElement('canvas'); out.width = w; out.height = h;
    const o = out.getContext('2d');
    for (let x = 0; x < w; x++) {
      const mid = prof[x][0] + prof[x][1] / 2;
      if (prof[x][1] > 0) o.drawImage(c, x, 0, 1, h, x, Math.round(h / 2 - mid), 1, h);
      prof[x] = [h / 2 - prof[x][1] / 2, prof[x][1]];
    }
    STRIP[name] = { cv: out, prof };
  } else STRIP[name] = { cv: c, prof };
}
const thick = (name, fx) => { const p = STRIP[name].prof; return p[clamp(Math.floor(fx * p.length), 0, p.length - 1)][1]; };

/* ====================================================================== palco e layout */
const cv = $('cv'), ctx = cv.getContext('2d'), phone = $('phone'), ui = $('ui');
const V = { W: 360, H: 780, counter: 332, bgS: 1, bgY: 0, tiroW: 185, scale: 1, dpr: 1 };

function layout() {
  const ww = window.innerWidth || 360, wh = window.innerHeight || 640;
  let w = ww, h = wh;
  const ratio = wh / ww;
  if (ratio < 560 / 360) { w = Math.min(ww, ww > wh * 0.8 && wh >= 600 ? wh * 9 / 19 : wh * 360 / 560); h = wh; }
  else if (ratio > 820 / 360) { h = ww * 820 / 360; }
  V.H = clamp(360 * h / w, 560, 820);
  h = w * V.H / 360;
  V.scale = w / 360;
  V.counter = V.H <= 780 ? 332 - (780 - V.H) * 0.6 : 332 + (V.H - 780) * 0.3;
  V.tiroW = clamp(188 - Math.max(0, 780 - V.H) * 0.22, 140, 188);
  V.bgS = Math.max(1, (V.H - V.counter) / (782 - 332));
  V.bgY = V.counter - 332 * V.bgS;
  phone.style.width = w + 'px'; phone.style.height = h + 'px';
  phone.style.left = Math.round((ww - w) / 2) + 'px'; phone.style.top = Math.round((wh - h) / 2) + 'px';
  V.dpr = Math.min(window.devicePixelRatio || 1, 2.5);
  cv.width = Math.round(w * V.dpr); cv.height = Math.round(h * V.dpr);
  ui.style.height = V.H + 'px'; ui.style.transform = 'scale(' + V.scale + ')';
  ui.classList.toggle('short', V.H < 700);
  ui.classList.toggle('tiny', V.H < 600);
  if (menuBody) menuBody.style.top = (V.counter + (V.H < 600 ? 6 : V.H < 700 ? 8 : 16)) + 'px';
}

/* ====================================================================== som e vibração */
const Snd = {
  ac: null, on: store.get('sound', true),
  unlock() {
    try {
      if (!this.ac) { const A = window.AudioContext || window.webkitAudioContext; if (A) this.ac = new A(); }
      if (this.ac && this.ac.state === 'suspended') this.ac.resume();
    } catch (e) { /* sem som */ }
  },
  tone(f, dur, type, vol, when, to) {
    if (!this.on || !this.ac || sim) return;
    try {
      const t = this.ac.currentTime + (when || 0), o = this.ac.createOscillator(), g = this.ac.createGain();
      o.type = type || 'sine'; o.frequency.setValueAtTime(f, t);
      if (to) o.frequency.exponentialRampToValueAtTime(to, t + dur);
      g.gain.setValueAtTime(vol || 0.08, t); g.gain.exponentialRampToValueAtTime(0.001, t + dur);
      o.connect(g); g.connect(this.ac.destination); o.start(t); o.stop(t + dur + 0.02);
    } catch (e) { /* sem som */ }
  },
  cut() { this.tone(210, 0.07, 'triangle', 0.14, 0, 90); },
  plim(n) { const f = 660 * Math.pow(1.0595, Math.min(n, 18)); this.tone(f, 0.16, 'sine', 0.09); this.tone(f * 1.5, 0.2, 'sine', 0.05, 0.05); },
  good() { this.tone(520, 0.11, 'sine', 0.08); },
  weak() { this.tone(160, 0.16, 'sawtooth', 0.05, 0, 110); },
  pop() { this.tone(380, 0.09, 'sine', 0.13, 0, 900); },
  star() { [523, 659, 784, 1047].forEach((f, i) => this.tone(f, 0.22, 'triangle', 0.07, i * 0.07)); },
};
const buzz = ms => { if (!sim && navigator.vibrate) { try { navigator.vibrate(ms); } catch (e) { /* ignorado */ } } };

/* ====================================================================== estado */
let G = null;                 // partida
let phase = 'menu';           // menu | play | card | feed
let paused = false;
let sim = false;              // simulação sem desenho (robô)
let clock = 0;                // relógio de enfeites
let dishSel = 0, levelSel = 1;
const seen = store.get('seen', {});
const fx = [], texts = [], trail = [];
let shake = 0;
const tiro = { pose: 'happy', prev: 'happy', blend: 1, hold: 0, hop: 0, base: 'happy' };
let feed = null;
let bot = null;

function see(k) { if (!seen[k]) { seen[k] = 1; if (!sim) store.set('seen', seen); } }

/* ---------------------------------------------------------------- pontos */
const comboMult = n => { for (const [min, m] of CONFIG.combos) if (n >= min) return m; return 1; };
const comboDrop = n => { const mins = CONFIG.combos.map(c => c[0]), i = mins.findIndex(m => n >= m); return i < 0 ? 0 : (mins[i + 1] || 0); };
const gain = (q, weight, combo) => [CONFIG.points.weak, CONFIG.points.good, CONFIG.points.perfect][q] * comboMult(combo) * weight;

/* Lista de acertos possíveis da partida (etapa, peso): base do máximo do prato. */
function planHits(dish, lvl) {
  const list = [];
  for (const id of DISHES[dish].ings) for (let i = 0; i < HITS[id]; i++) list.push([0, 1]);
  const s = CONFIG.stir;
  const n = Math.round(s.time / s.window);
  for (let i = 0; i < n + tier(s.switches, lvl); i++) list.push([1, 1]);
  const pieces = DESIGNS[dish].slots(lvl);
  list.push([2, 1], [2, 1], [2, 1]);                        // despejo e as duas metades do creme
  pieces.forEach((p, i) => list.push([2, i === pieces.length - 1 ? CONFIG.goldWeight : 1]));
  return list;
}
function maxScore(list) {
  let combo = 0, total = 0; const by = [0, 0, 0];
  for (const [st, w] of list) { combo++; const p = gain(2, w, combo); total += p; by[st] += p; }
  return { total, by };
}
const starCuts = () => { const s = CONFIG.stars, l = G ? G.lvl : 1; return { first: s.first, second: byLevel(s.second, l), third: byLevel(s.third, l) }; };
const starsFor = f => 1 + (f >= starCuts().second - 1e-9) + (f >= starCuts().third - 1e-9);
const barPos = f => {
  const s = starCuts(), k = [0, s.first, s.second, s.third];
  for (let i = 0; i < 3; i++) if (f < k[i + 1]) return (i + (f - k[i]) / (k[i + 1] - k[i])) / 3;
  return 1;
};
const frac = () => G ? G.score / G.max.total : 0;

/* Registra um acerto. q: 0 fraco, 1 bom, 2 perfeito. */
function judge(q, x, y, word, weight) {
  weight = weight || 1;
  const f0 = frac();
  G.combo = q > 0 ? G.combo + 1 : comboDrop(G.combo);   // o erro desce um degrau, não zera
  const pts = gain(q, weight, G.combo);
  G.score = Math.min(G.max.total, G.score + pts);
  G.by[G.stage] += pts;
  G.counts[q] += 1;
  const f1 = frac();
  [starCuts().first, starCuts().second, starCuts().third].forEach((t, i) => {
    if (f0 < t && f1 >= t - 1e-9) { G.starPop[i] = 1; Snd.star(); tiroDo('wow', 1.0); if (!sim) burst(36 + 264 * (i + 1) / 3 - 14, 34, 10, '#ffd84a', 'spark'); }
  });
  const label = word || ['Quase!', 'Boa!', 'Perfeito!'][q];
  if (!sim) texts.length = 0;
  if (!sim) texts.push({ x: clamp(x, 78, 282), y: clamp(y, 92, V.H - 30), t: 0, q, s: label });
  if (q === 2) { Snd.plim(G.combo); buzz(15); tiro.hop = 1; tiroDo(G.combo >= 4 ? 'wow' : 'happy', 0.7); }
  else if (q === 1) { Snd.good(); buzz(8); }
  else { Snd.weak(); buzz(40); tiroDo('oops', 0.8); if (!REDUCED) shake = 0.18; }
  const m = comboMult(G.combo);
  if (m > G.mult) { G.badgePop = 1; tiroDo('wow', 0.9); }
  G.mult = m;
}

function tiroDo(p, t) { setPose(p); tiro.hold = t; }
function setPose(p) { if (p !== tiro.pose) { tiro.prev = tiro.pose; tiro.pose = p; tiro.blend = 0; } }

/* ---------------------------------------------------------------- partículas */
function burst(x, y, n, color, kind) {
  if (sim) return;
  if (fx.length > 220) fx.splice(0, fx.length - 220);
  for (let i = 0; i < n; i++) {
    const a = rnd(0, TAU), v = rnd(40, 170);
    fx.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 60, g: kind === 'spark' ? 90 : 420, t: 0, life: rnd(0.4, 0.8), r: rnd(2.5, 5.5), color, kind: kind || 'dot', rot: rnd(0, TAU), vr: rnd(-8, 8) });
  }
}
/* pedaço que pula para fora (imagem ou desenho) */
function fling(x, y, vx, vy, draw) { if (!sim) fx.push({ x, y, vx, vy, g: 700, t: 0, life: 0.7, kind: 'obj', draw, rot: 0, vr: rnd(-7, 7) }); }

/* ====================================================================== partida */
function startMatch(dish, lvl) {
  const list = planHits(dish, lvl);
  G = { dish, lvl, stage: 0, score: 0, combo: 0, mult: 1, max: maxScore(list), by: [0, 0, 0], counts: [0, 0, 0], time: 0,
    starPop: [0, 0, 0], badgePop: 0, s: null, trans: 0, word: 0, from: null, art: null, skipped: false, done: false };
  fx.length = texts.length = trail.length = 0; feed = null; shake = 0;
  phase = 'play'; paused = false; finger.down = false;
  setPose('happy'); tiro.hold = 0;
  enterStage(0);
  syncUi();
}
function enterStage(i) { texts.length = 0;
  G.from = G.s; G.stage = i;
  G.s = i === 0 ? makeChop() : i === 1 ? makeStir() : makePlate();
  G.trans = CONFIG.trans; G.word = CONFIG.word;
  finger.down = false; trail.length = 0;
}
function finishMatch() {
  G.done = true;
  if (sim) return;
  phase = 'card'; showCard();
}
function skipMatch() {
  if (!G) startMatch(dishSel, levelSel);
  G.skipped = true; paused = false; G.art = null;
  phase = 'card'; showCard();
}

/* ====================================================================== etapa 1: picar */
function makeChop() {
  const S = { kind: 'chop', ings: DISHES[G.dish].ings.slice(), i: 0, hit: 0, t: 0, out: 0, inn: 1, run: null, anim: 0, level: 0, pouring: false, scrub: 0, cleared: [false, false], openAnim: 0 };
  S.id = () => S.ings[S.i];
  const T = () => byLevel(CONFIG.chop.ring, G.lvl);
  const tol = () => byLevel(CONFIG.chop.tol, G.lvl);
  const bx = () => 180;
  S.by = () => V.counter + Math.min(168, (V.H - V.counter) * 0.43);
  const gesture = () => { const id = S.id(); return id === 'carrot' || id === 'banana' ? 'slice' : id === 'egg' && S.hit === 2 ? 'pull' : id === 'pumpkin' && S.hit ? 'seeds' : id; };
  const frozen = () => !seen[gesture()];
  S.frozen = frozen;
  const calm = () => frozen() || S.t <= T() * CONFIG.chop.calm ? 2 : 1;      // gesto sem anel: só não pode dormir
  S.timed = () => { const k = gesture(); return k === 'slice' || k === 'egg' || k === 'pumpkin'; };
  S.ready = () => S.timed() && !frozen() && S.t >= T() * CONFIG.chop.perfectFrom;   // quem demora continua vendo "Toque!"
  const quality = () => {                                 // acerto pelo anel
    if (frozen()) return 2;
    const p = S.t / T();
    return p >= CONFIG.chop.perfectFrom && S.t <= T() + CONFIG.chop.grace ? 2 : 1;
  };
  const geo = id => id === 'carrot' ? { x0: 26, w: 308, h: 104, cuts: [0.17, 0.27, 0.37, 0.47, 0.57, 0.67] } : { x0: 46, w: 268, h: 112, cuts: [0.18, 0.32, 0.46, 0.60, 0.74] };
  S.geo = geo;
  S.lineX = k => { const g = geo(S.id()); return g.x0 + g.w * g.cuts[k]; };

  function hit(q, x, y, word) {
    see(gesture());
    judge(q, x, y, word);
    S.hit++; S.t = 0; S.anim = 1;
    const need = S.id() === 'oat' ? 1 : HITS[S.id()];
    if (S.hit >= need) S.out = 0.0001;
  }
  function next() {
    const id = S.id(), y = S.by();
    if (id === 'carrot' || id === 'banana') { for (let k = 0; k < 8; k++) fling(rnd(80, 280), y, rnd(-160, 160), rnd(-340, -160), id === 'carrot' ? drawSlice : drawBananaCoin); }
    else burst(180, y, 14, '#ffd45c', 'spark');
    S.i++;
    if (S.i >= S.ings.length) { S.i = S.ings.length - 1; S.ended = true; enterStage(1); return; }
    S.hit = 0; S.t = 0; S.out = 0; S.inn = 1; S.run = null; S.level = 0; S.scrub = 0; S.cleared = [false, false]; S.openAnim = 0; S.pouring = false; finger.down = false;
  }

  S.update = dt => {
    S.anim = Math.max(0, S.anim - dt * 3.2);
    S.openAnim = Math.max(0, S.openAnim - dt * 2.5);
    if (S.inn > 0) { S.inn = Math.max(0, S.inn - dt / CONFIG.chop.swap); return; }
    if (S.out > 0) { S.out += dt; if (S.out > (S.id() === 'egg' ? 0.8 : 0.45)) next(); return; }
    if (!frozen()) S.t += dt;
    if (S.id() === 'oat' && S.pouring) {
      S.level = Math.min(1, S.level + CONFIG.oat.speed * dt);
      if (Math.random() < 0.6) burst(cupGeo().x + rnd(-8, 8), cupGeo().y - 40 + rnd(-6, 10), 1, '#e9c077', 'dot');
      if (S.level >= 1) releaseOat();
    }
  };
  const busy = () => S.inn > 0 || S.out > 0;
  function cupGeo() { const y = S.by(); return { x: 196, y: y + 14, w: 178, h: 146 }; }
  S.cupGeo = cupGeo;
  function releaseOat() {
    if (!S.pouring) return;
    S.pouring = false;
    const o = CONFIG.oat, d = S.level - o.target;
    if (d < -o.band) return;                                // cedo demais: pode segurar de novo
    const q = Math.abs(d) <= o.perfect ? 2 : Math.abs(d) <= o.band ? 1 : 0;
    see('oat');
    judge(q, 180, S.by() - 112, q ? null : 'Passou!'); judge(q, 180, S.by() - 112, q ? null : 'Passou!');
    S.hit = 2; S.out = 0.0001;
  }

  S.down = p => {
    if (busy() || p.y < V.counter - 30) return;
    S.run = { ax: p.x, ay: p.y, lx: p.x, ly: p.y, dir: 0, used: false };
    const id = S.id(), cy = S.by();
    if (id === 'oat') { S.pouring = true; return; }
    if (id === 'egg') {
      if (S.hit < 2) { const q = quality(); S.wob = 1; Snd.cut(); burst(180, cy, 5, '#fff6e0'); hit(q, 180, cy - 108); }
      else S.run.egg = { x: p.x, y: p.y };
    }
    if (id === 'pumpkin' && S.hit > 0) seed(p);
  };
  function seed(p) {
    const cy = S.by();
    for (let k = 0; k < 2; k++) {
      const x = k ? 259 : 100;
      if (!S.cleared[k] && Math.hypot(p.x - x, p.y - cy - 8) < 46) {
        S.cleared[k] = true; Snd.pop();
        for (let j = 0; j < 9; j++) fling(x + rnd(-18, 18), cy + rnd(-20, 20), rnd(-130, 130), rnd(-300, -100), drawSeed);
        const q = calm();
        hit(q, x, cy - 100);
        return;
      }
    }
  }
  S.move = p => {
    if (busy() || !S.run) return;
    const r = S.run, id = S.id(), cy = S.by(), px = r.lx, py = r.ly;
    r.lx = p.x; r.ly = p.y;
    if (id === 'egg') {
      if (S.hit === 2 && r.egg) S.pull = clamp(Math.max(Math.abs(p.x - r.egg.x), p.y - r.egg.y) / CONFIG.chop.eggDrag, 0, 1);
      if (S.hit === 2 && r.egg && (Math.abs(p.x - r.egg.x) >= CONFIG.chop.eggDrag || p.y - r.egg.y >= CONFIG.chop.eggDrag)) {
        r.egg = null; S.openAnim = 1; burst(180, cy, 14, '#ffcf3d'); Snd.pop(); hit(calm(), 180, cy - 108);
      }
      return;
    }
    if (id === 'corn') { scrubCorn(p, p.x - px); return; }
    if (id === 'oat') return;
    if (id === 'pumpkin' && S.hit > 0) { seed(p); return; }
    /* cortes: cada trecho vertical contínuo conta uma vez */
    const dy = p.y - py;
    if (dy !== 0) {
      const d = dy > 0 ? 1 : -1;
      if (r.dir && d !== r.dir) { r.ax = px; r.ay = py; r.used = false; }
      r.dir = d;
    }
    if (r.used) return;
    const need = id === 'pumpkin' ? CONFIG.chop.longSwipe : CONFIG.chop.swipeMin;
    const top = Math.min(r.ay, p.y), bot = Math.max(r.ay, p.y);
    if (bot - top < need || top > cy - 4 || bot < cy + 4) return;
    const k = (cy - r.ay) / (p.y - r.ay), x = r.ax + (p.x - r.ax) * k;
    if (id === 'pumpkin') {
      if (Math.abs(x - 180) > 80) return;
      r.used = true;
      const good = Math.abs(x - 180) <= tol() + 12;
      S.openAnim = 1; Snd.cut(); burst(180, cy, 16, '#ffb02e');
      hit(good ? quality() : 0, 180, cy - 108, good ? null : 'Torto!');
      return;
    }
    const g = geo(id), lx = S.lineX(S.hit);
    if (x < g.x0 - 10 || x > g.x0 + g.w + 10) return;
    r.used = true;
    const good = Math.abs(x - lx) <= tol();
    Snd.cut(); burst(lx, cy, 7, id === 'carrot' ? '#ff8a1e' : '#fbe7a8');
    hit(good ? quality() : 0, lx + 20, cy - 92, good ? null : 'Torto!');
  };
  function scrubCorn(p, dx) {
    const cy = S.by();
    if (Math.abs(p.y - cy) > 72 || p.x < 40 || p.x > 340 || S.hit >= 4) return;
    S.scrub += Math.min(40, Math.abs(dx));
    if (Math.random() < 0.45) fling(p.x, cy + rnd(-20, 20), rnd(-120, 120), rnd(-320, -120), drawKernel);
    if (S.scrub >= CONFIG.chop.cornDist) {
      S.scrub = 0; Snd.pop();
      const q = calm();
      hit(q, p.x, cy - 100);
    }
  }
  S.up = () => { if (S.id() === 'oat') releaseOat(); S.run = null; S.pull = 0; };

  S.draw = g => {
    const cy = S.by(), id = S.id();
    /* próximos ingredientes esperando atrás da tábua */
    const rest = S.ings.slice(S.i + 1);
    rest.forEach((n, k) => {
      const x = 324 - (rest.length - 1 - k) * 66, y = Math.max(V.counter + 26, cy - 132);
      shadow(g, x, y + 24, 30, 8);
      drawFit(g, IMG[ICON[n]], x, y, 64, 58);
    });
    const bh = 344 * IMG.board.height / IMG.board.width;
    shadow(g, 180, cy + bh / 2 - 8, 168, 16);
    g.drawImage(IMG.board, 8, cy - bh / 2, 344, bh);
    g.save();
    if (S.inn > 0) g.translate(S.inn * S.inn * 340, -Math.sin(S.inn * Math.PI) * 60);
    if (S.out > 0 && id !== 'carrot' && id !== 'banana') { const k = id === 'egg' ? Math.max(0, S.out - 0.4) / 0.4 : S.out / 0.45; g.translate(-k * k * 380, -Math.sin(k * Math.PI) * 50); }
    if (id === 'carrot' || id === 'banana') drawStrip(g, id, cy);
    else if (id === 'egg') drawEgg(g, cy);
    else if (id === 'pumpkin') drawPumpkin(g, cy);
    else if (id === 'corn') drawCorn(g, cy);
    else drawOat(g, cy);
    g.restore();
    if (!busy()) { drawGuides(g, cy, id); if (G.trans <= 0 && !frozen() && id !== 'oat') drawCue(g, cy); }
    if (id === 'oat' && !busy()) drawHold(g, { level: S.level, target: CONFIG.oat.target, band: CONFIG.oat.band, on: S.pouring, top: cy - 62, bot: cy + 84, wordX: 190, wordY: cy - 108, empty: 'Encha o copo!' });
  };
  /* o que fazer agora, sempre escrito no mesmo lugar; fica verde na hora certa */
  function drawCue(g, cy) {
    const k = gesture(), on = S.ready(), y = V.H >= 700 ? V.H - 80 : V.H - 24;
    const words = { slice: ['Espere o anel...', 'Corte!'], egg: ['Espere o anel...', 'Toque!'], pumpkin: ['Espere o anel...', 'Corte!'], pull: ['Puxe para o lado!'], seeds: ['Toque nas sementes!'], corn: ['Esfregue!'] }[k];
    const go = on || !S.timed();
    pill(g, words[on ? 1 : 0], 180, y, go ? '#57b53c' : '#fff3dc', go ? '#fff' : '#4a2410', go ? 21 : 16);
    if (k === 'pull' && !finger.down) { const t = (clock * 0.9) % 1, e = t < 0.7 ? t / 0.7 : 1, im = IMG.hand; g.globalAlpha = 0.95; g.drawImage(im, 184 + e * 84, cy + 20, 44, 44 * im.height / im.width); g.globalAlpha = 1; }
  }
  function drawStrip(g, id, cy) {
    const q = geo(id), st = STRIP[id], n = S.hit, sw = st.cv.width, sh = st.cv.height;
    if (S.out > 0.12) return;
    const from = n ? q.cuts[n - 1] : 0;
    const top = cy - q.h / 2;
    shadow(g, q.x0 + q.w * (from + 1) / 2, cy + (id === 'carrot' ? 34 : 30), q.w * (1 - from) / 2, 9);
    g.drawImage(st.cv, from * sw, 0, (1 - from) * sw, sh, q.x0 + from * q.w, top, (1 - from) * q.w, q.h);
    const kY = q.h / sh;
    if (n) {                                              // face do corte
      const h = thick(id, from + 0.004) * kY;
      cutFace(g, q.x0 + from * q.w + 1, cy + (id === 'carrot' ? offMid(st, from) * kY : 0), h * 0.19, h / 2, id);
    }
    for (let i = 0; i < n; i++) {                          // fatias deitadas à esquerda
      const h = Math.max(id === 'carrot' ? 54 : 46, thick(id, q.cuts[i] - 0.005) * kY);
      const last = i === n - 1 ? S.anim : 0;
      const x = q.x0 + 16 + i * (id === 'carrot' ? 27 : 33) - last * 4;
      const tx = lerp(x, q.x0 + q.w * q.cuts[i] - 20, last);
      g.save(); g.translate(tx, cy + 6 - Math.sin(last * Math.PI) * 34); g.rotate(-0.16 - last * 0.5);
      if (id === 'carrot') g.drawImage(IMG['slice_' + (1 + i % 3)], -h * 0.33, -h * 0.55, h * 0.66, h * 1.1);
      else coin(g, h * 0.34, h * 0.52);
      g.restore();
    }
  }
  const offMid = (st, fx_) => { const p = st.prof[clamp(Math.floor(fx_ * st.prof.length) + 2, 0, st.prof.length - 1)]; return p[0] + p[1] / 2 - st.cv.height / 2; };
  function drawEgg(g, cy) {
    shadow(g, 180, cy + 62, 58, 12);
    const wob = (S.wob || 0) > 0 ? Math.sin(clock * 34) * 0.16 * S.anim : 0;
    if (S.hit >= 3) {
      const k = 1 + Math.sin(S.openAnim * Math.PI) * 0.1;
      g.drawImage(IMG.egg_open, 180 - 100 * k, cy - 90 * k, 200 * k, 200 * k * IMG.egg_open.height / IMG.egg_open.width);
      return;
    }
    if (S.hit === 2) {                                      // casca em duas metades: balançam sozinhas pedindo e abrem com o dedo
      const im = IMG.egg_crack, k = 128 / im.height, nudge = REDUCED ? 0.15 : Math.max(0, Math.sin(clock * 5)) * 0.18;
      const o = Math.max(S.pull || 0, nudge) * 30;
      if (o > 1) {                                          // clara e gema aparecendo no vão
        g.fillStyle = '#fbe9b4'; g.strokeStyle = '#c99a4a'; g.lineWidth = 2.5; g.beginPath(); g.ellipse(180, cy + 8, 6 + o * 0.9, 36, 0, 0, TAU); g.stroke(); g.fill();
        g.save(); g.beginPath(); g.ellipse(180, cy + 8, 6 + o * 0.9, 36, 0, 0, TAU); g.clip();
        g.fillStyle = '#ffae17'; g.beginPath(); g.arc(180, cy + 10, 19, 0, TAU); g.fill(); shine(g, 173, cy + 3, 5, 7); g.restore();
      }
      /* deitado: a rachadura da imagem vira vertical e cada metade vai para um lado */
      const crack = [[-20, 200], [30, 192], [50, 207], [85, 194], [118, 215], [163, 165], [207, 190], [245, 178], [300, 140]];
      for (const d of [-1, 1]) {
        g.save(); g.translate(180 + d * o, cy + 8); g.rotate(-Math.PI / 2 + d * o * 0.008); g.scale(k, k); g.translate(-im.width / 2, -198);
        g.beginPath(); crack.forEach((c, n) => n ? g.lineTo(c[0], c[1]) : g.moveTo(c[0], c[1]));
        g.lineTo(300, d < 0 ? -20 : 400); g.lineTo(-20, d < 0 ? -20 : 400); g.closePath(); g.clip();
        g.drawImage(im, 0, 0); g.restore();
      }
      return;
    }
    const im = IMG.egg, pop = S.ready() ? 1.06 : 1;
    g.save(); g.translate(180, cy + 62); g.rotate(wob); g.scale(pop, pop);
    g.drawImage(im, -52, -132, 104, 104 * im.height / im.width);
    if (S.hit === 1) {                                     // primeira rachadinha
      g.strokeStyle = '#7a4420'; g.lineWidth = 3; g.lineJoin = 'round'; g.beginPath(); g.moveTo(-14, -104); g.lineTo(-4, -92); g.lineTo(-12, -80); g.lineTo(2, -68); g.stroke();
    }
    g.restore();
  }
  function drawPumpkin(g, cy) {
    shadow(g, 180, cy + 72, S.hit ? 150 : 80, 13);
    if (!S.hit) { g.drawImage(IMG.pumpkin, 108, cy - 70, 144, 144); return; }
    const w = 290, h = w * IMG.pumpkin_open.height / IMG.pumpkin_open.width, sp = 1 + Math.sin(S.openAnim * Math.PI) * 0.08;
    g.drawImage(IMG.pumpkin_open, 180 - w * sp / 2, cy - h / 2, w * sp, h);
    for (let k = 0; k < 2; k++) if (S.cleared[k]) {
      const x = 180 - w / 2 + w * (k ? 0.745 : 0.255), y = cy - h / 2 + h * 0.56;
      g.save(); g.translate(x, y); g.rotate(k ? 0.35 : -0.35);
      g.beginPath(); g.ellipse(0, 0, w * 0.092, h * 0.27, 0, 0, TAU);
      g.fillStyle = '#f08b0c'; g.fill(); g.lineWidth = 3; g.strokeStyle = '#c95f05'; g.stroke();
      g.beginPath(); g.ellipse(0, 4, w * 0.055, h * 0.17, 0, 0, TAU); g.fillStyle = '#ffa418'; g.fill();
      g.restore();
    }
  }
  function drawCorn(g, cy) {
    const w = 290, h = w * IMG.corn.height / IMG.corn.width, x = 34, y = cy - h / 2;
    shadow(g, 182, cy + h * 0.36, 130, 11);
    g.drawImage(IMG.corn_bare, x, y, w, h);
    const prog = Math.min(1, (S.hit + S.scrub / CONFIG.chop.cornDist) / 4);
    if (prog >= 1) return;
    const cut = prog <= 0 ? 0 : 0.27 + 0.73 * prog;
    const sw = IMG.corn.width;
    g.drawImage(IMG.corn, cut * sw, 0, (1 - cut) * sw, IMG.corn.height, x + cut * w, y, (1 - cut) * w, h);
    if (prog > 0) g.drawImage(IMG.corn, 0, 0, 0.27 * sw, IMG.corn.height, x, y, 0.27 * w, h);
  }
  function drawOat(g, cy) {
    const c = cupGeo(), x = c.x - c.w / 2, y = c.y - c.h / 2;
    const P = (fx_, fy) => [x + fx_ * c.w, y + fy * c.h];
    shadow(g, c.x - 12, y + c.h - 4, 78, 11);
    g.drawImage(IMG.cup, x, y, c.w, c.h);
    const bot = 0.875, topF = 0.12, lv = f => bot - (bot - topF) * f;
    const inside = () => { g.beginPath(); g.moveTo(...P(0.11, 0.1)); g.lineTo(...P(0.74, 0.1)); g.lineTo(...P(0.695, 0.87)); g.quadraticCurveTo(...P(0.43, 0.94), ...P(0.17, 0.87)); g.closePath(); };
    g.save(); inside(); g.clip();
    if (S.level > 0) {
      const ly = y + lv(S.level) * c.h;
      g.fillStyle = '#d99f45'; g.beginPath(); g.moveTo(x, ly + 4);
      for (let i = 0; i <= 10; i++) g.lineTo(x + c.w * i / 10, ly + Math.sin(i * 2.1) * 3);
      g.lineTo(x + c.w, y + c.h); g.lineTo(x, y + c.h); g.fill();
      for (let i = 0; i < 90; i++) {
        const ox = x + ((i * 47) % 101) / 101 * c.w, oy = y + c.h * 0.9 - ((i * 29) % 83) / 83 * c.h * 0.8;
        if (oy < ly + 5) continue;
        g.save(); g.translate(ox, oy); g.rotate(i); g.fillStyle = i % 3 ? '#f6d48c' : '#e9b65f'; g.strokeStyle = '#8f5716'; g.lineWidth = 1.6;
        g.beginPath(); g.ellipse(0, 0, 7, 4.3, 0, 0, TAU); g.stroke(); g.fill(); g.restore();
      }
    }
    const o = CONFIG.oat;
    g.fillStyle = 'rgba(92,200,80,.3)';
    g.fillRect(x, y + lv(o.target + o.band) * c.h, c.w, (lv(o.target - o.band) - lv(o.target + o.band)) * c.h);
    g.restore();
    g.globalAlpha = 0.12; g.drawImage(IMG.cup, x, y, c.w, c.h); g.globalAlpha = 1;
    const ty = y + lv(o.target) * c.h;
    g.lineCap = 'round';
    g.strokeStyle = '#8a4b05'; g.lineWidth = 7; line(g, x + c.w * 0.08, ty, x + c.w * 0.77, ty);
    g.strokeStyle = '#ffd23a'; g.lineWidth = 3.5; line(g, x + c.w * 0.08, ty, x + c.w * 0.77, ty);
    arrowHead(g, x + c.w * 0.04, ty, 0, '#ffd23a');
    /* saco despejando */
    g.save(); g.translate(78, y - 2); g.rotate(S.pouring ? 0.42 : 0.06);
    g.drawImage(IMG.oat, -62, -54, 124, 124 * IMG.oat.height / IMG.oat.width); g.restore();
    if (S.pouring) for (let i = 0; i < 16; i++) {
      const k = (clock * 2.2 + i / 16) % 1;
      const fx_ = lerp(128, c.x - 10, k), fy = lerp(y + 18, y + lv(S.level) * c.h, k * k);
      g.fillStyle = i % 2 ? '#f7dca0' : '#d3a15a'; g.beginPath(); g.ellipse(fx_ + Math.sin(i * 5) * 5, fy, 5, 3, i, 0, TAU); g.fill();
    }
  }
  function drawGuides(g, cy, id) {
    const p = frozen() ? 0.82 : S.t / T();
    if (id === 'carrot' || id === 'banana') {
      const q = geo(id);
      for (let k = q.cuts.length - 1; k >= S.hit; k--) {
        const x = S.lineX(k), cur = k === S.hit;
        g.lineCap = 'round'; g.setLineDash([14, 9]);
        if (cur) { g.shadowColor = '#ffcf2a'; g.shadowBlur = 16; }
        g.strokeStyle = cur ? '#ffd83d' : 'rgba(255,255,255,.85)'; g.lineWidth = cur ? 7 : 3;
        line(g, x, cy - 64, x, cy + 64);
        g.shadowBlur = 0; g.setLineDash([]);
        if (cur) ring(g, x, cy, p);
      }
    } else if (id === 'egg') {
      if (S.hit < 2) ring(g, 180, cy - 2, p);
      else { const m = REDUCED ? 6 : Math.max(0, Math.sin(clock * 5)) * 12; arrow(g, 108 - m, cy, 56 - m, cy); arrow(g, 252 + m, cy, 304 + m, cy); }
    } else if (id === 'pumpkin') {
      if (!S.hit) {
        g.setLineDash([14, 9]); g.lineCap = 'round'; g.shadowColor = '#ffcf2a'; g.shadowBlur = 14; g.strokeStyle = '#fff1a8'; g.lineWidth = 6;
        line(g, 180, cy - 96, 180, cy + 90); g.shadowBlur = 0; g.setLineDash([]); ring(g, 180, cy, p);
      } else {
        for (let k = 0; k < 2; k++) if (!S.cleared[k]) {      // as duas brilham: qualquer ordem vale
          g.strokeStyle = '#ffe14a'; g.lineWidth = 5; g.shadowColor = '#ffcf2a'; g.shadowBlur = 14;
          g.beginPath(); g.ellipse(k ? 251 : 109, cy + 8, 30 + Math.sin(clock * 7) * 3, 40 + Math.sin(clock * 7) * 3, 0, 0, TAU); g.stroke(); g.shadowBlur = 0;
        }
      }
    } else if (id === 'corn') {
      arrow(g, 150, cy + 66, 92, cy + 66); arrow(g, 214, cy + 66, 272, cy + 66);
    }
  }
  S.hint = () => {
    const cy = S.by(), id = S.id(), k = (clock * 0.9) % 1, e = k < 0.75 ? k / 0.75 : 1;
    if (frozen() === false || busy()) return null;
    if (id === 'carrot' || id === 'banana') return { x: S.lineX(S.hit), y: cy - 58 + e * 112, s: 'Deslize cortando na linha brilhante' };
    if (id === 'egg') return S.hit < 2 ? { x: 196, y: cy + (k < 0.5 ? 0 : 22), s: 'Toque quando o anel ficar verde' } : { x: 180 + e * 90, y: cy, s: 'Puxe para o lado' };
    if (id === 'pumpkin') return S.hit ? { x: S.cleared[0] ? 259 : 100, y: cy + 8 + (k < 0.5 ? 0 : 20), s: 'Toque nas sementes' } : { x: 180, y: cy - 75 + e * 150, s: 'Um corte longo de cima a baixo' };
    if (id === 'corn') return { x: 190 + Math.sin(clock * 6) * 80, y: cy, s: 'Esfregue de um lado para o outro' };
    return null;                                           // aveia: o botão "Segure" já ensina
  };
  return S;
}

/* ====================================================================== etapa 2: mexer */
function makeStir() {
  const C = CONFIG.stir;
  const S = { kind: 'stir', t: 0, w: 0, swirl: 0, ang: -0.6, rad: 0.55, n: 0, sgn: 1, turns: [], lastP: null, lastH: null, clk: 0, idle: 0, free: 0, win: 0, winGreen: 0, winSum: 0, winN: 0, nwin: 0, dir: 0, switches: [], turn: null, started: !!seen.stir, warm: 0, ended: false, chunks: [] };
  const lvl = G.lvl;
  const ns = tier(C.switches, lvl);
  for (let i = 0; i < ns; i++) S.switches.push((C.time - 1) * (i + 1) / (ns + 1) + rnd(-0.6, 0.6));
  const ingCubes = DISHES[G.dish].ings;
  for (let i = 0; i < 17; i++) S.chunks.push({ a: i / 17 * TAU + rnd(-0.2, 0.2), r: rnd(0.28, 0.85), s: rnd(19, 25), kind: ingCubes[i % ingCubes.length], rot: rnd(-0.4, 0.4) });

  S.geo = () => {
    const avail = V.H - V.counter, w = Math.min(344, avail * 0.98);
    const h = w * IMG.pot.height / IMG.pot.width;
    const top = V.counter + Math.min(84, Math.max(56, (avail - h) * 0.5));
    return { x: 180 - w / 2, y: top, w, h, cx: 180, cy: top + h * 0.425, rx: w * 0.367, ry: h * 0.315 };
  };
  const green = () => [byLevel([C.green[0][0], C.green[1][0]], lvl), byLevel([C.green[0][1], C.green[1][1]], lvl)];
  S.green = green;
  S.speed = () => S.n;
  S.down = () => { S.lastP = null; S.lastH = null; };
  S.move = () => {};
  S.up = () => { S.lastP = null; S.lastH = null; };
  S.spoon = () => { const q = S.geo(); return { x: q.cx + Math.cos(S.ang) * q.rx * S.rad, y: q.cy + Math.sin(S.ang) * q.ry * S.rad }; };
  S.update = dt => {
    const q = S.geo();
    /* Giro = quanto a DIREÇÃO do dedo virou por segundo: não depende de onde está o centro do círculo que a pessoa faz. */
    S.clk += dt;
    const active = finger.down && finger.y > V.counter - 20;
    if (active) {
      S.idle = 0;
      if (!S.lastP) S.lastP = { x: finger.x, y: finger.y };
      const mx = finger.x - S.lastP.x, my = finger.y - S.lastP.y;
      if (Math.hypot(mx, my) >= 5) {
        const h = Math.atan2(my, mx);
        if (S.lastH !== null) { let d = h - S.lastH; while (d > Math.PI) d -= TAU; while (d < -Math.PI) d += TAU; if (Math.abs(d) < 2.2) S.turns.push([S.clk, d]); }
        S.lastH = h; S.lastP = { x: finger.x, y: finger.y };
      }
    } else S.idle += dt;
    while (S.turns.length && S.clk - S.turns[0][0] > C.turnWindow) S.turns.shift();
    let raw = 0; for (const t of S.turns) raw += t[1];
    raw /= S.turns.length ? clamp(S.clk - S.turns[0][0], 0.35, C.turnWindow) : 1;
    if (S.dir) S.sgn = S.dir; else if (Math.abs(raw) > 1.5) S.sgn = Math.sign(raw);
    S.wrong = active && S.dir && !S.turn && raw * S.dir < -2 ? (S.wrong || 0) + dt : 0;
    const want = S.dir ? Math.max(0, raw * S.dir) : Math.abs(raw);
    if (S.turn) { /* troca de lado: o ponteiro espera */ }
    else if (active) S.n += (Math.min(want, 20) - S.n) * (1 - Math.exp(-dt / (want > S.n ? C.rise : C.fall)));
    else if (S.idle > C.coastHold) S.n *= Math.exp(-dt / C.coast);
    S.w = S.turn ? S.w + ((active ? clamp(raw, -9, 9) : 0) - S.w) * Math.min(1, dt * 6) : S.n * S.sgn;
    /* colher: segue o dedo dentro da panela; no embalo continua girando sozinha */
    const fx_ = (finger.x - q.cx) / q.rx, fy_ = (finger.y - q.cy) / q.ry, fr = Math.hypot(fx_, fy_);
    if (active && fr < 1.25) { S.ang = Math.atan2(fy_, fx_); S.rad = Math.min(fr, 0.9); }
    else { S.ang += S.w * dt; S.rad += (0.55 - S.rad) * Math.min(1, dt * 4); }
    S.swirl += clamp(S.w, -12, 12) * dt * 0.55;
    if (S.ended) { S.endT += dt; if (S.endT > 0.7) { S.ended = false; S.endT = -99; enterStage(2); } return; }
    if (S.endT === -99) return;
    const [lo, hi] = green(), sp = S.speed(), ok = sp >= lo && sp <= hi;
    if (!S.started) {                                  // demonstração: relógio parado até mexer de verdade
      if (sp > 2) S.warm += dt; if (S.warm > 0.45) { S.started = true; see('stir'); }
      return;
    }
    if (S.turn) {                                      // relógio parado até a pessoa girar mesmo para o outro lado
      const u = S.turn; u.t += dt;
      if (active) u.p += Math.max(0, Math.min(raw * S.dir, 9)) * dt / (TAU * C.turnNeed);
      if (u.p >= 1) {
        const fast = u.t <= C.turnFast;
        S.turn = null; S.n = clamp(raw * S.dir, lo + 0.8, hi - 1.5); see('turn');
        for (let i = 0; i < 10; i++) { const a = i / 10 * TAU; burst(q.cx + Math.cos(a) * q.rx, q.cy + Math.sin(a) * q.ry, 1, '#fff1a0', 'spark'); }
        judge(fast ? 2 : 1, 180, q.cy - q.ry * 0.45, fast ? 'Virou!' : null);
      }
      return;
    }
    tiro.base = ok ? 'sniff' : 'happy';
    S.t += dt; S.win += dt; if (ok) S.winGreen += dt; S.winSum += sp; S.winN++;
    if (S.switches.length && S.t >= S.switches[0]) {
      S.switches.shift(); S.dir = -S.sgn; S.turn = { t: 0, p: 0 }; S.turns.length = 0; S.lastH = null; tiroDo('wow', 0.9);
      Snd.tone(720, 0.2, 'square', 0.04, 0, 360); buzz(30);
      return;
    }
    if (S.win >= C.window - 1e-6 && S.nwin < Math.round(C.time / C.window)) {
      const f = S.winGreen / C.window, avg = S.winSum / Math.max(1, S.winN);
      const r = f >= C.perfectFrac ? 2 : f >= C.goodFrac ? 1 : 0;
      judge(r, 180, q.cy - q.ry * 0.45, r ? null : avg < (lo + hi) / 2 ? 'Mais rápido!' : 'Devagar!');
      S.nwin++; S.win -= C.window; S.winGreen = 0; S.winSum = 0; S.winN = 0;
    }
    if (S.nwin >= Math.round(C.time / C.window)) { S.ended = true; S.endT = 0; tiro.base = 'happy'; }
  };
  S.draw = g => {
    const q = S.geo(), D = DISHES[G.dish];
    /* boca do fogão e chamas: grelha atrás, fogo por baixo da panela */
    const by = q.y + q.h;
    const sg = g.createLinearGradient(0, q.y + q.h * 0.5, 0, by + 30); sg.addColorStop(0, '#6a5650'); sg.addColorStop(1, '#35251f');
    g.fillStyle = sg; roundRect(g, q.x - 6, q.y + q.h * 0.52, q.w + 12, q.h * 0.54, 24); g.fill();
    g.strokeStyle = '#2b1710'; g.lineWidth = 5; g.stroke();
    g.strokeStyle = '#a58c80'; g.lineWidth = 2; roundRect(g, q.x, q.y + q.h * 0.55, q.w, q.h * 0.48, 19); g.stroke();
    g.save(); g.globalAlpha = 0.85; glow(g, 180, by - 16, q.w * 0.42); g.restore();
    for (let i = 0; i < 9; i++) {
      const k = (i - 4) / 4, x = 180 + k * q.w * 0.33, y = by + 9 - k * k * 30;
      flame(g, x, y, 14, 34 + Math.sin(clock * 11 + i * 2.3) * 6);
    }
    g.drawImage(IMG.pot, q.x, q.y, q.w, q.h);
    g.lineCap = 'round';
    for (const d of [-1, 1]) { g.strokeStyle = '#1f120c'; g.lineWidth = 11; line(g, 180 + d * q.w * 0.43, by + 6, 180 + d * q.w * 0.25, by - 12); }
    /* sopa */
    g.save(); g.beginPath(); g.ellipse(q.cx, q.cy, q.rx, q.ry, 0, 0, TAU); g.clip();
    const gr = g.createRadialGradient(q.cx, q.cy - 10, 8, q.cx, q.cy, q.rx);
    gr.addColorStop(0, mix(D.color, '#ffffff', 0.28)); gr.addColorStop(0.65, D.color); gr.addColorStop(1, D.dark);
    g.fillStyle = gr; g.fillRect(q.cx - q.rx, q.cy - q.ry, q.rx * 2, q.ry * 2);
    g.translate(q.cx, q.cy); g.scale(1, q.ry / q.rx);
    g.lineCap = 'round';
    for (let i = 0; i < 3; i++) {
      g.strokeStyle = 'rgba(255,255,255,' + (0.18 + Math.min(0.25, Math.abs(S.w) * 0.025)) + ')'; g.lineWidth = 7 - i;
      g.beginPath();
      for (let k = 0; k <= 30; k++) {
        const a = S.swirl * 1.7 + i * 2.1 + k / 30 * 3.6, r = q.rx * (0.12 + k / 30 * 0.6 + i * 0.07);
        if (k) g.lineTo(Math.cos(a) * r, Math.sin(a) * r); else g.moveTo(Math.cos(a) * r, Math.sin(a) * r);
      }
      g.stroke();
    }
    g.restore();
    for (const c of S.chunks) {
      const a = c.a + S.swirl * (1.25 - c.r * 0.5);
      chunk(g, q.cx + Math.cos(a) * q.rx * c.r, q.cy + Math.sin(a) * q.ry * c.r + Math.sin(clock * 3 + c.a * 3) * 1.5, c.s, c.kind, c.rot + a * 0.3);
    }
    /* colher */
    const sx = S.spoon().x, sy = S.spoon().y;
    g.strokeStyle = 'rgba(255,255,255,.55)'; g.lineWidth = 3; g.beginPath(); g.ellipse(sx, sy + 4, 30, 11, 0, 0, TAU); g.stroke();
    const sw = q.w * 0.54;
    g.drawImage(IMG.spoon, sx - sw * 0.2, sy - sw * IMG.spoon.height / IMG.spoon.width * 0.8, sw, sw * IMG.spoon.height / IMG.spoon.width);
    g.save(); g.beginPath(); g.ellipse(sx, sy + 12, 36, 15, 0, 0, TAU); g.globalAlpha = 0.55; g.fillStyle = D.color; g.fill(); g.restore();
    for (let i = 0; i < 3; i++) {
      const k = (clock * 0.35 + i / 3) % 1;
      g.globalAlpha = Math.sin(k * Math.PI) * 0.55;
      g.drawImage(IMG.steam, q.cx - 80 + i * 66 + Math.sin(clock + i) * 8, q.cy - 30 - k * 90, 34, 41);
    }
    g.globalAlpha = 1;
    const soon = !S.turn && S.switches.length && S.switches[0] - S.t < C.soon;
    drawFlow(g, q, S.turn ? S.dir : S.sgn, S.turn, soon);
    if (S.turn) { const k = 1 + Math.sin(clock * 9) * (REDUCED ? 0 : 0.04); bigWord(g, 'Gire ao contrário!', 180, q.y - 6, 31 * k, 1); }
    else drawMeter(g, q);
    if (soon) pill(g, 'Vai trocar de lado...', 180, V.H - 48, '#ffd23a', '#5b3013', 17);
    if (S.wrong > 0.5 && !S.turn && !soon) pill(g, 'Gire para o outro lado', 180, V.H - 48, '#fff8e6', '#4a2410', 16);
  };
  /* setas que correm pela beirada da panela no sentido do giro; na troca ficam grandes e se pintam de verde */
  function drawFlow(g, q, dir, turn, soon) {
    if (!S.started) return;
    if (turn) {                                             // sopa mais apagada, anel que enche e duas setas grandes girando
      g.save(); g.translate(q.cx, q.cy);
      g.fillStyle = 'rgba(90,34,4,.42)'; g.beginPath(); g.ellipse(0, 0, q.rx, q.ry, 0, 0, TAU); g.fill();
      g.scale(dir, q.ry / q.rx); g.lineCap = 'round';
      const R = q.rx * 0.93, a0 = -Math.PI / 2;
      arcStroke(g, 0, 0, R, 0, TAU, 'rgba(255,243,196,.45)', 9);
      if (turn.p > 0.01) arcStroke(g, 0, 0, R, a0, a0 + TAU * Math.min(1, turn.p), '#6be03f', 12);
      g.rotate(clock * 2.6);
      for (const off of [0, Math.PI]) curvedArrow(g, q.rx * 0.66, off, off + 2.1, 15);
      g.restore();
      return;
    }
    const n = 10, run = clock * 1.5 * dir;
    g.save(); g.globalAlpha = soon ? 0.55 + 0.45 * Math.sin(clock * 16) : 0.7;
    for (let i = 0; i < n; i++) {
      const a = i / n * TAU + run, r = 0.93, x = q.cx + Math.cos(a) * q.rx * r, y = q.cy + Math.sin(a) * q.ry * r;
      const h = Math.atan2(Math.cos(a) * q.ry * dir, -Math.sin(a) * q.rx * dir);
      g.save(); g.translate(x, y); g.rotate(h);
      g.lineCap = g.lineJoin = 'round';
      for (const [c, w] of [['#4a2410', 9], [soon ? '#ff9a2e' : '#fff3c4', 4.5]]) {
        g.strokeStyle = c; g.lineWidth = w; g.beginPath(); g.moveTo(-5, -8); g.lineTo(4, 0); g.lineTo(-5, 8); g.stroke();
      }
      g.restore();
    }
    g.restore();
  }
  function drawMeter(g, q) {
    const cx = 180, R = q.w * 0.62, cy = q.y - 12 + R, a0 = -Math.PI / 2 - 0.66, a1 = -Math.PI / 2 + 0.66;
    const at = v => a0 + (a1 - a0) * clamp(v / C.meterMax, 0, 1);
    const [lo, hi] = green();
    g.lineCap = 'round';
    arcStroke(g, cx, cy, R, a0, a1, '#5b3013', 24);
    arcStroke(g, cx, cy, R, a0, a1, '#fff3dc', 19);
    g.lineCap = 'butt';
    arcStroke(g, cx, cy, R, at(0), at(lo), '#8fb0cc', 13);
    arcStroke(g, cx, cy, R, at(hi), at(C.meterMax), '#ff6f55', 13);
    const sp = S.speed(), ok = sp >= lo && sp <= hi;
    if (ok) { g.shadowColor = '#8dff4a'; g.shadowBlur = 16; }
    arcStroke(g, cx, cy, R, at(lo), at(hi), '#57cf3a', 13); g.shadowBlur = 0;
    const a = at(sp);
    g.save(); g.translate(cx + Math.cos(a) * R, cy + Math.sin(a) * R); g.rotate(a + Math.PI / 2);
    g.beginPath(); g.moveTo(-13, -22); g.lineTo(13, -22); g.lineTo(0, 7); g.closePath();
    g.fillStyle = '#ffc93a'; g.strokeStyle = '#6b3508'; g.lineWidth = 3.5; g.lineJoin = 'round'; g.stroke(); g.fill(); g.restore();
    /* tempo da etapa */
    const k = clamp(S.t / C.time, 0, 1);
    const ty = Math.min(V.H - 20, q.y + q.h + 26);
    g.fillStyle = '#5b3013'; roundRect(g, 108, ty - 7, 144, 14, 7); g.fill();
    g.fillStyle = '#fff3dc'; roundRect(g, 111, ty - 4, 138 * (1 - k) + 0.1, 8, 4); g.fill();
  }
  S.hint = () => {
    if (S.started && !(S.turn && S.turn.p < 0.3)) return null;
    const q = S.geo(), a = clock * 5 * (S.turn ? S.dir : 1);
    if (S.turn) return { x: q.cx + Math.cos(a) * q.rx * 0.5, y: q.cy + Math.sin(a) * q.ry * 0.5, s: 'Gire o dedo para o outro lado', press: true };
    return { x: q.cx + Math.cos(a) * q.rx * 0.6, y: q.cy + Math.sin(a) * q.ry * 0.6, s: 'Gire o dedo e segure o ponteiro no verde', press: true };
  };
  return S;
}

/* ====================================================================== etapa 3: montar (empratamento) */
/* Unidades "de desenho": tigela com 344 u de largura; superfície = elipse 126 x 75 em volta do centro.
   Coordenadas "planas" (fx, fy) = vistas de cima; na tela y = fy * squash. */
const SURF = { rx: 126, ry: 75 };
const curve = (p0, list) => {                    // encadeia Béziers cúbicas: [c1x,c1y,c2x,c2y,x,y]
  const out = [p0]; let [x, y] = p0;
  for (const c of list) {
    for (let i = 1; i <= 40; i++) {
      const t = i / 40, u = 1 - t;
      out.push([u * u * u * x + 3 * u * u * t * c[0] + 3 * u * t * t * c[2] + t * t * t * c[4], u * u * u * y + 3 * u * u * t * c[1] + 3 * u * t * t * c[3] + t * t * t * c[5]]);
    }
    x = c[4]; y = c[5];
  }
  return out;
};
/* pontos a cada "step" u de arco (já na tela) */
function resample(pts, step) {
  const out = [pts[0]]; let acc = 0;
  for (let i = 1; i < pts.length; i++) {
    let [ax, ay] = pts[i - 1]; const [bx, by] = pts[i];
    let d = Math.hypot(bx - ax, by - ay);
    while (acc + d >= step) { const k = (step - acc) / d; ax += (bx - ax) * k; ay += (by - ay) * k; out.push([ax, ay]); d = Math.hypot(bx - ax, by - ay); acc = 0; }
    acc += d;
  }
  return out;
}
const slot = (img, x, y, h, o) => Object.assign({ img, x, y, h, rot: 0, flip: false, z: 2 }, o);
const DESIGNS = [
  { name: 'Carinha do Tiro',
    path: () => curve([0, -43], [[18, -60, 63, -50, 63, -6], [63, 32, 34, 61, 0, 61], [-34, 61, -63, 32, -63, -6], [-63, -50, -18, -60, 0, -43]]),
    slots(lvl) {
      const l = [slot('g_ear', -90, -5, 90, { z: 0 }), slot('g_ear', 90, -5, 90, { z: 0, flip: true }), slot('g_eyes', 0, -13, 35)];
      if (lvl >= 5) l.push(slot('g_tongue', 0, 46, 33, { rot: -0.12, z: 1 }));
      if (lvl >= 9) l.push(slot('g_flower', -63, 47, 36), slot('g_flower', 63, 47, 36));
      l.push(slot('g_egg', 0, 19, 54, { rot: 1.02, z: 3 }));
      return l;
    },
    extras: () => [slot('g_parsley', 0, -59, 28, { z: 1 })],
  },
  { name: 'Ossinho',
    path: () => curve([0, -28], [[16, -28, 32, -28, 44, -29], [40, -54, 74, -62, 82, -38], [106, -34, 106, -8, 88, 0], [106, 8, 106, 34, 82, 38], [74, 62, 40, 54, 44, 29], [30, 28, -30, 28, -44, 29],
      [-40, 54, -74, 62, -82, 38], [-106, 34, -106, 8, -88, 0], [-106, -8, -106, -34, -82, -38], [-74, -62, -40, -54, -44, -29], [-32, -28, -16, -28, 0, -28]]).map(p => [p[0] * 0.92, p[1]]),
    slots(lvl) {
      const l = [slot('g_corn', -112, 0, 25)];
      if (lvl >= 9) l.push(slot('g_paw', -17, -52, 29, { rot: -0.15 }), slot('g_paw', 17, -52, 29, { rot: 0.15 }), slot('g_paw', -17, 53, 29, { rot: -0.15 }), slot('g_paw', 17, 53, 29, { rot: 0.15 }));
      else l.push(slot('g_paw', 0, -52, 35), slot('g_paw', 0, 53, 35));
      l.push(slot('g_corn', 112, 0, 25), slot('g_bone', 0, 0, 62, { z: 3 }));
      return l;
    },
    extras: () => [],
  },
  { name: 'Patinha',
    path: () => curve([0, -10], [[24, -10, 33, 4, 46, 18], [68, 36, 62, 62, 38, 63], [24, 64, 14, 55, 0, 55], [-14, 55, -24, 64, -38, 63], [-62, 62, -68, 36, -46, 18], [-33, 4, -24, -10, 0, -10]]),
    slots(lvl) {
      const l = [slot('g_banana', -78, -9, 52, { rot: -0.4 }), slot('g_banana', -31, -41, 55, { rot: -0.14 }), slot('g_banana', 31, -41, 55, { rot: 0.14 }), slot('g_banana', 78, -9, 52, { rot: 0.4 })];
      if (lvl >= 9) l.push(slot('g_flakes', -92, 33, 36), slot('g_flakes', 92, 33, 36, { flip: true }));
      l.push(slot('g_cookie', 0, 26, 60, { z: 3 }));
      return l;
    },
    extras: () => [],
  },
];
const pieceSize = s => { const im = IMG[s.img]; return { w: s.h * im.width / im.height, h: s.h }; };

/* silhuetas das peças: sombra e contorno (branco e dourado) */
const SIL = {};
function buildSil(name) {
  const im = IMG[name], pad = 14;
  const make = (color, grow) => {
    const c = document.createElement('canvas'); c.width = im.width + pad * 2; c.height = im.height + pad * 2;
    const g = c.getContext('2d');
    if (grow) for (let i = 0; i < 16; i++) g.drawImage(im, pad + Math.cos(i / 16 * TAU) * grow, pad + Math.sin(i / 16 * TAU) * grow); else g.drawImage(im, pad, pad);
    g.globalCompositeOperation = 'source-in'; g.fillStyle = color; g.fillRect(0, 0, c.width, c.height);
    if (grow) { g.globalCompositeOperation = 'destination-out'; g.drawImage(im, pad, pad); }
    return c;
  };
  SIL[name] = { dark: make('#5a2604', 0), white: make('#ffffff', 9), gold: make('#ffe14a', 12), fill: make('#fff6d0', 0), pad };
}
/* desenha a imagem (ou uma silhueta dela) no lugar de uma peça já transformada */
function silDraw(g, s, cv_, dx, dy) {
  const im = IMG[s.img], d = pieceSize(s), k = d.h / im.height, pad = SIL[s.img].pad * k;
  g.drawImage(cv_, -d.w / 2 - pad + dx, -d.h / 2 - pad + dy, d.w + pad * 2, d.h + pad * 2);
}
/* transforma para o lugar da peça; (x, y) na tela, k = escala da tigela */
function pieceTf(g, s, x, y, k, rot) {
  g.translate(x, y); g.scale(k, k);
  g.scale(1, s.ang !== undefined ? 0.76 : CONFIG.plate.pieceSquash);
  g.rotate(rot); if (s.flip) g.scale(-1, 1);
}
/* rotação base: peças radiais apontam para fora (pétala: ponta para cima; folha: ponta a ~40°) */
const baseRot = s => s.rot;
function drawPiece(g, s, x, y, k, rot, shade) {
  const im = IMG[s.img], d = pieceSize(s);
  g.save(); pieceTf(g, s, x, y, k, rot);
  if (shade) {                                              // sombra para baixo, na tela
    for (const [off, a] of [[3, 0.22], [6, 0.12]]) {
      const c = Math.cos(-rot), n = Math.sin(-rot), fx_ = s.flip ? -1 : 1;
      g.globalAlpha = a; silDraw(g, s, SIL[s.img].dark, (c * 1 - n * off) * fx_, n * 1 + c * off);
    }
    g.globalAlpha = 1;
  }
  g.drawImage(im, -d.w / 2, -d.h / 2, d.w, d.h);
  g.restore();
}
const turnPos = (fx_, fy, a) => ({ x: fx_ * Math.cos(a) - fy * Math.sin(a), y: (fx_ * Math.sin(a) + fy * Math.cos(a)) * CONFIG.plate.squash });

/* creme: traços com largura variável, em coordenadas planas */
function drawCream(g, q, art) {
  /* alisa o traço (só no desenho) para o creme não ter quinas */
  const soft = s => {                                       // tira o tremor da mão: média repetida em listas simples
    const n = s.length, x = s.map(p => p.x), y = s.map(p => p.y);
    for (let k = 0; k < CONFIG.plate.cream.smooth; k++) {
      let px = x[0], py = y[0];
      for (let i = 1; i < n - 1; i++) { const cx = x[i], cy = y[i]; x[i] = (px + 2 * cx + x[i + 1]) / 4; y[i] = (py + 2 * cy + y[i + 1]) / 4; px = cx; py = cy; }
    }
    return s.map((p, i) => ({ x: x[i], y: y[i], w: p.w }));
  };
  const paths = art.cream.map(s => soft(s).map(p => { const t = turnPos(p.x, p.y, art.rot); return { x: q.cx + t.x * q.k, y: q.cy + t.y * q.k, w: p.w * q.k }; }));
  g.save(); g.lineCap = 'round'; g.lineJoin = 'round';
  const pass = (color, width, dx, dy) => {
    g.strokeStyle = color;
    for (const s of paths) {
      if (s.length === 1) { g.lineWidth = width(s[0].w); line(g, s[0].x + dx * s[0].w, s[0].y + dy * s[0].w, s[0].x + dx * s[0].w + 0.1, s[0].y + dy * s[0].w); }
      for (let i = 1; i < s.length; i++) { g.lineWidth = width(s[i].w); line(g, s[i - 1].x + dx * s[i].w, s[i - 1].y + dy * s[i].w, s[i].x + dx * s[i].w, s[i].y + dy * s[i].w); }
    }
  };
  pass(art.dish === 2 ? '#a86a2c' : '#b8701f', w => w + 3.2 * q.k, 0, 0.16);
  pass('#f6e2b8', w => w, 0, 0);
  pass('#fff6de', w => w * 0.74, 0, -0.08);
  pass('#ffffff', w => w * 0.22, 0, -0.22);
  g.restore();
}
/* creme + peças, na ordem certa de sobreposição */
function drawDecor(g, q, art) {
  drawCream(g, q, art);
  const list = art.pieces.concat(art.extras).map(p => { const t = turnPos(p.fx, p.fy, art.rot); return { p, x: q.cx + t.x * q.k, y: q.cy + t.y * q.k }; });
  list.sort((a, b) => a.p.s.z - b.p.s.z || a.y - b.y);
  for (const e of list) {
    const p = e.p, k = clamp(1 - (clock - p.at) * 4, 0, 1);
    if (clock < p.at) continue;
    if (p.gold && clock - p.at < 1.2) glow(g, e.x, e.y, p.s.h * 0.75 * q.k);
    g.save(); g.translate(e.x, e.y); g.scale(1 + k * 0.22, 1 - k * 0.24); g.translate(-e.x, -e.y);
    drawPiece(g, p.s, e.x, e.y, q.k, baseRot(p.s, art.rot) + p.tilt, true);
    g.restore();
  }
}
/* o prato desenhado sem erro nenhum (modelo do cartãozinho e testes) */
function perfectArt(dish, lvl) {
  const D = DESIGNS[dish], sq = CONFIG.plate.squash, slots = D.slots(lvl);
  const art = { dish, rot: 0, cream: [D.path().map(p => ({ x: p[0], y: p[1] / sq, w: CONFIG.plate.cream.width }))], pieces: [], extras: [] };
  const put = s => ({ s, fx: s.x, fy: s.y / sq, tilt: 0, at: -9, gold: false });
  art.pieces = slots.map(put); art.extras = D.extras(lvl).map(put);
  return art;
}
function modelCanvas(dish, lvl) {
  const c = document.createElement('canvas'), k = 2; c.width = 264 * k; c.height = 164 * k;
  const g = c.getContext('2d'); g.scale(k, k); g.imageSmoothingQuality = 'high';
  const D = DISHES[dish], art = perfectArt(dish, lvl);
  g.beginPath(); g.ellipse(132, 82, 130, 79, 0, 0, TAU); g.fillStyle = '#fff8ea'; g.fill(); g.lineWidth = 5; g.strokeStyle = '#7a4320'; g.stroke();
  g.beginPath(); g.ellipse(132, 82, 122, 72, 0, 0, TAU); g.fillStyle = D.color; g.fill();
  drawDecor(g, { cx: 132, cy: 82, k: 1 }, art);
  return c;
}

function makePlate() {
  const C = CONFIG.plate, K = C.cream, D = DESIGNS[G.dish], sq = C.squash;
  const slots = D.slots(G.lvl), path = resample(D.path(), 2), N = path.length;
  const S = { kind: 'plate', step: 'pour', level: 0, pouring: false, i: 0, fall: null, wait: 0, swingT: 0, dim: 0, list: slots, path,
    art: { dish: G.dish, rot: 0, cream: [], pieces: [], extras: [] }, model: modelCanvas(G.dish, G.lvl), age: 0,
    noz: { x: path[0][0], y: path[0][1] }, p: 0, dev: [[0, 0], [0, 0]], halves: 0, touch: null, idle: 0, width: K.width, lastAt: 0,
    load: 0, rotTo: 0, open: 0, openPos: null, pres: 0 };
  G.art = S.art;
  S.geo = () => {
    const avail = V.H - V.counter, w = clamp((avail - 40 - C.fingerRoom) / (0.806 * 1.1), 230, 320), h = w * IMG.bowl.height / IMG.bowl.width;
    const y = V.counter + clamp((avail - h * 1.1 - 90) * 0.5, 40, 80);
    return { x: 180 - w / 2, y, w, h, k: w / 344, cx: 180 + w * 0.008, cy: y + h * 0.385, trayBottom: y + h * 1.1 };
  };
  S.swingP = () => byLevel(C.swing, G.lvl);
  S.pinchX = () => 180 + Math.cos(S.swingT * TAU / S.swingP()) * C.swingAmp;
  S.pinchY = () => Math.max(V.counter + 22, S.geo().y - 36);
  /* lugar da peça atual (na tela), já com o giro de destino ou o do momento */
  S.target = (turn) => {
    const q = S.geo(), s = S.list[Math.min(S.i, S.list.length - 1)], t = turnPos(s.x, s.y / sq, turn === undefined ? S.rotTo : turn);
    return { x: q.cx + t.x * q.k, y: q.cy + t.y * q.k };
  };
  S.pourZone = () => S.level < C.pourTarget - C.pourBand ? 0 : S.level <= C.pourTarget + C.pourBand ? 1 : 2;
  S.gold = () => S.step === 'drop' && S.i === S.list.length - 1;
  S.ready = () => S.step === 'drop' && !S.fall && S.load <= 0;
  S.aligned = () => S.ready() && Math.abs(S.pinchX() - S.target().x) / S.geo().k <= C.perfect;
  /* bico do creme, na tela */
  S.nozzle = () => { const q = S.geo(); return { x: q.cx + S.noz.x * q.k, y: q.cy + S.noz.y * q.k }; };
  S.pathAt = i => { const q = S.geo(), p = path[clamp(Math.round(i), 0, N - 1)]; return { x: q.cx + p[0] * q.k, y: q.cy + p[1] * q.k }; };
  S.progress = () => S.p / (N - 1);

  function loadPiece() {
    S.step = 'drop'; S.load = C.load;
    const s = S.list[S.i];
    /* fase do balanço: a primeira passagem pelo lugar vem um pouco depois que a peça chega */
    const t = turnPos(s.x, s.y / sq, S.rotTo), th = Math.acos(clamp(t.x / C.swingAmp, -0.98, 0.98));
    S.swingT = th * S.swingP() / TAU - C.load - rnd(C.lead[0], C.lead[1]);
  }
  function endPour() {
    if (!S.pouring) return;
    S.pouring = false;
    const d = S.level - C.pourTarget;
    if (d < -C.pourBand) return;
    const q = Math.abs(d) <= C.pourPerfect ? 2 : Math.abs(d) <= C.pourBand ? 1 : 0;
    if (q) see('pour'); judge(q, 180, S.geo().y - 10, q ? null : 'Encheu demais!');
    if (!q) for (let i = 0; i < 16; i++) { const a = rnd(0, TAU), b = S.geo(); fling(b.cx + Math.cos(a) * b.w * 0.38, b.cy + Math.sin(a) * b.h * 0.2, Math.cos(a) * 120, rnd(-190, -60), g => { g.beginPath(); g.arc(0, 0, 6, 0, TAU); inkFill(g, DISHES[G.dish].color, 2.5); }); }
    S.step = 'pause'; S.wait = 0.4;
  }
  /* meia linha de creme pronta: nota pelo desvio médio */
  function judgeHalf() {
    const h = S.halves++, [sum, n] = S.dev[h], d = n ? sum / n : 99;
    const q = d <= byLevel(K.perfect, G.lvl) ? 2 : d <= byLevel(K.good, G.lvl) ? 1 : 0;
    const at = S.nozzle();
    judge(q, at.x, at.y - 46, q ? null : 'Torto!');
    (S.avg || (S.avg = [])).push(+d.toFixed(2));
    if (q) see('cream');
  }
  function moveNozzle(dx, dy) {                              // dx, dy na tela
    const q = S.geo(), n = Math.max(1, Math.ceil(Math.hypot(dx, dy) / 3));
    for (let step = 0; step < n && S.step === 'cream'; step++) {
      let nx = S.noz.x + dx / n / q.k, ny = S.noz.y + dy / n / q.k;
      const e = Math.hypot(nx / (SURF.rx - 4), ny / (SURF.ry - 3));
      if (e > 1) { nx /= e; ny /= e; }
      const moved = Math.hypot(nx - S.noz.x, ny - S.noz.y);
      S.noz.x = nx; S.noz.y = ny;
      /* avanço pelo ponto mais próximo à frente (só um pedaço curto) */
      let best = 1e9, bj = S.p;
      for (let j = S.p; j <= Math.min(N - 1, S.p + K.ahead); j++) { const d = Math.hypot(path[j][0] - nx, path[j][1] - ny); if (d < best) { best = d; bj = j; } }
      if (moved > 0) {                                     // desvio de todo o traço, pesado pela distância andada
        let near = best;
        for (let j = Math.max(0, S.p - 20); j < S.p; j++) near = Math.min(near, Math.hypot(path[j][0] - nx, path[j][1] - ny));
        const dv = S.dev[S.p < N / 2 ? 0 : 1];
        dv[0] += Math.min(30, near * q.k) * moved; dv[1] += moved;
      }
      if (best <= K.capture && bj > S.p) { S.p = bj; S.idle = 0; }
      const stroke = S.art.cream[S.art.cream.length - 1], lp = stroke && stroke[stroke.length - 1];
      if (moved > 0 && lp && Math.hypot(nx - lp.x, ny / sq - lp.y) >= 2.4 && S.art.cream.reduce((a, s) => a + s.length, 0) < 1400) {
        const dist = Math.hypot(nx - lp.x, ny - lp.y * sq), v = dist / Math.max(1 / 60, clock - S.lastAt);
        S.lastAt = clock;
        S.width += (clamp(K.width * 1.24 - v * 0.022, K.width * 0.8, K.width * 1.2) - S.width) * 0.25;
        stroke.push({ x: nx, y: ny / sq, w: S.width });
      }
      if (S.halves === 0 && S.p >= N / 2) judgeHalf();
      if (S.p >= (N - 1) * K.done) finishCream();
    }
  }
  function finishCream() {
    while (S.halves < 2) judgeHalf();
    /* o chef arremata: o finzinho que falta encosta no desenho */
    const last = S.art.cream[S.art.cream.length - 1], ox = S.noz.x - path[S.p][0], oy = S.noz.y - path[S.p][1];
    if (last) for (let j = S.p + 2; j < N; j += 2) { const k = 1 - (j - S.p) / (N - S.p); last.push({ x: path[j][0] + ox * k, y: (path[j][1] + oy * k) / sq, w: S.width }); }
    S.step = 'pause'; S.wait = 0.3; S.touch = null; S.afterCream = true;
    for (let i = 0; i < N; i += 12) { const p = S.pathAt(i); burst(p.x, p.y, 1, '#fff1a0', 'spark'); }
    Snd.plim(10); tiroDo('wow', 0.8);
  }
  function drop() {
    if (!S.ready()) return;
    see('drop');
    S.fall = { x: S.pinchX(), y: S.pinchY(), t: 0 };
    Snd.tone(500, 0.12, 'sine', 0.05, 0, 250);
  }
  function land() {
    const s = S.list[S.i], tg = S.target(), q = S.geo(), err = Math.abs(S.fall.x - tg.x) / q.k;
    const r = err <= C.perfect ? 2 : err <= C.good ? 1 : 0, last = S.i === S.list.length - 1;
    /* fica onde caiu, mas dentro da tigela */
    let dx = (S.fall.x - q.cx) / q.k;
    const dy = (tg.y - q.cy) / q.k, tx = (tg.x - q.cx) / q.k;
    const lim = Math.max(Math.abs(tx), SURF.rx * Math.sqrt(Math.max(0, 1 - (dy / SURF.ry) ** 2)) - pieceSize(s).w * 0.34);
    dx = r === 2 && err < 2 ? tx : clamp(dx, -lim, lim);
    const fx_ = dx, fy = dy / sq, a = -S.art.rot;
    S.art.pieces.push({ s, fx: fx_ * Math.cos(a) - fy * Math.sin(a), fy: fx_ * Math.sin(a) + fy * Math.cos(a), tilt: r ? (dx - tx) * 0.008 : (dx < tx ? -0.42 : 0.42), at: clock, gold: last });
    burst(q.cx + dx * q.k, tg.y, r === 2 ? 14 : 6, r === 2 ? '#fff1a0' : DISHES[G.dish].dark, r === 2 ? 'spark' : 'dot');
    Snd.pop();
    judge(r, S.fall.x, tg.y - 62, r ? null : 'Torto!', last ? CONFIG.goldWeight : 1);
    S.open = 0.22; S.openPos = { x: S.fall.x, y: tg.y - 6 };
    S.fall = null; S.i++;
    if (S.i >= S.list.length) {
      S.step = 'end'; S.wait = C.afterLast;
      D.extras(G.lvl).forEach((e, i) => S.art.extras.push({ s: e, fx: e.x, fy: e.y / sq, tilt: 0, at: clock + 0.15 + i * 0.05, gold: false }));
      if (r === 2) burst(180, q.cy, 30, '#ffd84a', 'spark');
    } else loadPiece();
  }
  const presentTime = () => REDUCED ? 0.6 : C.present.down + C.present.hold + C.present.up + C.present.end;
  function endPresent() { S.step = 'done'; finishMatch(); }
  S.down = p => {
    if (S.step === 'present') { endPresent(); return; }
    if (S.step === 'cream') {                              // arrasto relativo: encostar não move nada
      S.touch = { x: p.x, y: p.y }; S.lastAt = clock;
      S.art.cream.push([{ x: S.noz.x, y: S.noz.y / sq, w: S.width }]);
      return;
    }
    if (S.step === 'pour') { if (p.y >= V.counter - 40) S.pouring = true; return; }
    if (S.step === 'drop') drop();
  };
  S.move = p => {
    if (S.step !== 'cream' || !S.touch) return;
    const dx = (p.x - S.touch.x) * K.gain, dy = (p.y - S.touch.y) * K.gain;
    S.touch = { x: p.x, y: p.y };
    if (dx || dy) moveNozzle(dx, dy);
  };
  S.up = () => { if (S.step === 'pour') endPour(); S.touch = null; };
  S.update = dt => {
    S.age += dt;
    S.dim = clamp(S.dim + (S.gold() ? dt : -dt) * 3, 0, 1);
    S.open = Math.max(0, S.open - dt);
    if (S.pouring) {
      S.level = Math.min(1, S.level + C.pourSpeed * dt);
      if (S.level >= 1) endPour();
      return;
    }
    if (S.step === 'cream') { if (!finger.down) S.touch = null; S.idle += dt; return; }
    if (S.step === 'pause') {
      if (!S.afterCream) S.level += (C.pourTarget - S.level) * Math.min(1, dt * 9);      // o chef acerta a altura: o desenho sempre cabe
      S.wait -= dt;
      if (S.wait <= 0) { if (S.afterCream) loadPiece(); else { S.step = 'cream'; S.idle = 0; } }
    } else if (S.step === 'drop') {
      if (S.fall) { S.fall.t += dt; if (S.fall.t >= C.fall) land(); }
      else { S.load = Math.max(0, S.load - dt); S.swingT += dt; }
    } else if (S.step === 'end') {
      S.wait -= dt;
      if (S.wait <= 0) { S.step = 'present'; S.pres = 0; }
    } else if (S.step === 'present') {
      const a = S.pres, P = C.present, q = S.geo(); S.pres += dt;
      const at = t => a < t && S.pres >= t;
      if (!REDUCED) {
        if (at(P.down)) { Snd.tone(1320, 0.5, 'sine', 0.08); Snd.tone(1980, 0.4, 'sine', 0.04, 0.03); buzz(20); }
        if (at(P.down + P.hold)) { burst(q.cx, q.cy, 26, '#ffd84a', 'spark'); Snd.star(); }
        if (at(P.down + P.hold + P.up * 0.7)) tiroDo('wow', 1.6);
      } else if (at(0.05)) { burst(q.cx, q.cy, 18, '#ffd84a', 'spark'); Snd.plim(12); tiroDo('wow', 1.4); }
      if (S.pres >= presentTime()) endPresent();
    }
  };
  S.draw = g => {
    const q = S.geo(), Ds = DISHES[G.dish];
    if (S.dim > 0) { g.fillStyle = 'rgba(40,14,4,' + 0.38 * S.dim + ')'; g.fillRect(-20, -20, 400, V.H + 40); }
    if (S.step === 'present') rays(g, q);
    drawTray(g, q);
    drawBowl(g, q, Ds, S.level);
    drawDecor(g, q, S.art);
    if (S.step === 'pour') drawPour(g, q, Ds);
    if (S.step === 'cream' || (S.step === 'pause' && !S.afterCream)) drawPiping(g, q);
    if (S.step === 'drop') drawDrop(g, q);
    else if (S.open > 0) tongs(g, S.openPos.x, S.openPos.y, 1, S.list[S.list.length - 1], q.k, Math.min(1, S.open * 8));
    if (S.step === 'present' && !REDUCED) drawCloche(g, q);
    if (S.step !== 'present' && S.step !== 'done') drawModel(g);
  };
  function drawModel(g) {
    const k = clamp((S.age - 0.15) / 0.25, 0, 1); if (!k) return;
    const x = 8, y = V.counter - 108, w = 84, h = 82, s = 0.6 + 0.4 * k + Math.sin(k * Math.PI) * 0.1;
    g.save(); g.translate(x + w / 2, y + h / 2); g.scale(s, s); g.rotate(-0.05); g.globalAlpha = k;
    roundRect(g, -w / 2, -h / 2, w, h, 12); inkFill(g, '#fff3dc', 3);
    g.drawImage(S.model, -39, -38, 78, 78 * S.model.height / S.model.width);
    g.fillStyle = '#4a2410'; g.textAlign = 'center'; g.textBaseline = 'middle';
    const two = D.name.length > 9;
    g.font = '600 ' + (two ? 11 : 13) + 'px ' + FONT;
    g.fillText(D.name, 0, h / 2 - 14, w - 8);
    g.restore();
  }
  function drawPour(g, q, Ds) {
    const lo = fillEllipse(q, C.pourTarget - C.pourBand), hi = fillEllipse(q, Math.min(1, C.pourTarget + C.pourBand)), z = S.pourZone();
    /* faixa verde dentro da tigela: o molho tem que parar nela */
    g.save(); g.beginPath(); g.ellipse(hi.x, hi.y, hi.rx, hi.ry, 0, 0, TAU); g.ellipse(lo.x, lo.y, lo.rx, lo.ry, 0, 0, TAU, true);
    g.fillStyle = z === 1 ? 'rgba(96,214,60,.75)' : 'rgba(96,214,60,.42)'; g.fill('evenodd');
    g.setLineDash([11, 8]); g.lineWidth = 3.5; g.strokeStyle = z === 1 ? '#fff' : '#3f9a2b';
    for (const e of [lo, hi]) { g.beginPath(); g.ellipse(e.x, e.y, e.rx, e.ry, 0, 0, TAU); g.stroke(); }
    g.restore();
    /* jarra de purê despejando */
    const jx = 62, jy = Math.max(V.counter + 30, q.y - 26);
    g.save(); g.translate(jx, jy); g.rotate(S.pouring ? 0.75 : 0.1);
    g.drawImage(IMG.puree, -44, -42, 88, 83); g.restore();
    if (S.pouring) {
      const e = fillEllipse(q, S.level);
      g.lineCap = 'round'; g.strokeStyle = Ds.dark; g.lineWidth = 17;
      g.beginPath(); g.moveTo(jx + 34, jy + 8); g.quadraticCurveTo(q.cx - 6, jy + 4, q.cx, e.y); g.stroke();
      g.strokeStyle = Ds.color; g.lineWidth = 12; g.stroke();
    }
    drawHold(g, { level: S.level, target: C.pourTarget, band: C.pourBand, on: S.pouring, top: V.counter + 34, bot: Math.min(V.H - 86, q.trayBottom - 6), wordY: Math.max(V.counter + 22, q.y - 14), wordX: 212, empty: 'Encha a tigela!' });
  }
  /* caminho pontilhado que ainda falta */
  function guide(g, from, to, alpha) {
    g.save(); g.lineCap = 'round';
    for (let i = from - (from % 6) + 6; i <= to; i += 6) {
      const p = S.pathAt(i), tw = 0.5 + 0.5 * Math.sin(clock * 5 - i * 0.12);
      g.globalAlpha = alpha; g.fillStyle = '#7a3c05'; g.beginPath(); g.arc(p.x, p.y, 3.6, 0, TAU); g.fill();
      g.fillStyle = tw > 0.8 ? '#ffffff' : '#ffe27a'; g.beginPath(); g.arc(p.x, p.y, 2.2 + tw * 0.5, 0, TAU); g.fill();
    }
    g.restore();
  }
  function drawPiping(g, q) {
    /* trilho claro do desenho inteiro, pontinhos e uma luz que corre mostrando o sentido */
    g.save(); g.lineCap = g.lineJoin = 'round'; g.beginPath();
    for (let i = S.p; i < N; i += 2) { const p = S.pathAt(i); if (i === S.p) g.moveTo(p.x, p.y); else g.lineTo(p.x, p.y); }
    g.strokeStyle = 'rgba(110,48,4,.30)'; g.lineWidth = 15 * q.k; g.stroke(); g.strokeStyle = 'rgba(255,255,255,.38)'; g.lineWidth = 10 * q.k; g.stroke(); g.restore();
    guide(g, S.p, N - 1, 1);
    if (!S.touch) for (let i = 0; i < 9; i++) {
      const p = S.pathAt(S.p + ((clock * 0.55) % 1) * (N - 1 - S.p) - i * 3);
      g.globalAlpha = 1 - i / 9; g.fillStyle = '#fff'; g.beginPath(); g.arc(p.x, p.y, 6 - i * 0.5, 0, TAU); g.fill(); g.globalAlpha = 1;
    }
    if (S.p < 4) {                                          // o começo, sem dúvida
      const a = S.pathAt(0), b = S.pathAt(20), r = 10 + Math.sin(clock * 6) * 2;
      g.globalAlpha = 1 - (clock * 1.2) % 1; g.strokeStyle = '#6be03f'; g.lineWidth = 5; g.beginPath(); g.arc(a.x, a.y, 10 + ((clock * 1.2) % 1) * 24, 0, TAU); g.stroke(); g.globalAlpha = 1;
      g.beginPath(); g.arc(a.x, a.y, r, 0, TAU); inkFill(g, '#6be03f', 3);
      arrowHead(g, b.x, b.y, Math.atan2(b.y - a.y, b.x - a.x), '#6be03f');
    }
    if (S.idle > 1.5 && S.p >= 4) {                         // perdido: o próximo ponto pulsa
      const a = S.pathAt(S.p + 5);
      g.beginPath(); g.arc(a.x, a.y, 7 + Math.sin(clock * 7) * 2, 0, TAU); inkFill(g, '#ffc92b', 2.5);
    }
    const n = S.nozzle(), up = S.touch ? 0 : 6 + Math.sin(clock * 3) * 2;
    g.fillStyle = 'rgba(70,28,4,.3)'; g.beginPath(); g.ellipse(n.x + 3, n.y + 2, 7, 3.5, 0, 0, TAU); g.fill();
    const w = 82, s = w / IMG.bottle.width;
    g.save(); g.translate(n.x, n.y - up); if (S.touch) g.rotate(-0.04);
    g.drawImage(IMG.bottle, -6 * s, -396 * s, w, IMG.bottle.height * s);
    g.restore();
    guide(g, S.p, Math.min(N - 1, S.p + 24), 0.75);        // o próximo trecho fica visível por cima da bisnaga
    if (S.p < 4) {                                          // etiqueta apontando o ponto verde
      const a = S.pathAt(0), hop = REDUCED ? 0 : Math.abs(Math.sin(clock * 4)) * 6, x = a.x - 78 - hop, y = a.y - 42 * q.k - hop;
      arrow(g, x + 34, y + 12, a.x - 15 - hop, a.y - 9 - hop);
      pill(g, 'Comece aqui', x, y, '#57b53c', '#fff', 17);
    } else if (seen.cream && !S.touch) pill(g, 'Continue a linha', 180, V.H - 24, '#fff3dc', '#4a2410', 16);
    if (S.p < 4 && seen.cream && S.idle <= K.idle) pill(g, 'Siga a linha com o dedo', 180, V.H - 24, '#fff3dc', '#4a2410', 16);
  }
  function heldPos() {
    let x = S.fall ? S.fall.x : S.pinchX(), y = S.pinchY();
    if (S.load > 0) { const k = 1 - S.load / C.load, e = k * (2 - k); x = lerp(410, x, e); y = lerp(y - 90, y, e); }
    return { x, y };
  }
  function drawDrop(g, q) {
    const s = S.list[S.i], gold = S.gold(), h = heldPos(), tg = S.target(S.art.rot), lit = S.aligned() || (S.fall && Math.abs(S.fall.x - tg.x) / q.k <= C.perfect);
    ghost(g, s, tg.x, tg.y, q.k, baseRot(s, S.art.rot), lit, gold);
    let y = h.y;
    if (S.fall) { const k = S.fall.t / C.fall; y = lerp(h.y, tg.y, k * k); }
    else if (S.load <= 0) {
      const top = h.y + pieceSize(s).h * q.k * 0.42, bot = tg.y - pieceSize(s).h * q.k * 0.3 - 4;
      if (bot > top + 8) {
        g.save(); g.setLineDash([9, 7]); g.lineCap = 'round'; g.lineWidth = 3; g.strokeStyle = lit ? '#ffe14a' : 'rgba(255,255,255,.95)';
        line(g, h.x, top, h.x, bot); g.restore();
        arrowHead(g, h.x, bot + 4, Math.PI / 2, lit ? '#ffe14a' : '#fff');
      }
    }
    if (S.open > 0) tongs(g, S.openPos.x, S.openPos.y, 1, s, q.k, Math.min(1, S.open * 8));
    if (gold) glow(g, h.x, y, pieceSize(s).h * q.k * 0.8 + Math.sin(clock * 9) * 6);
    const sway = S.fall ? 0 : Math.sin(S.swingT * TAU / S.swingP()) * 0.1;
    drawPiece(g, s, h.x, y, q.k, baseRot(s, S.art.rot) + sway, false);
    if (gold) { g.drawImage(IMG.sparkle, h.x + 20, y - 40, 15, 18); g.drawImage(IMG.sparkle, h.x - 38, y + 6, 11, 13); }
    if (!S.fall) tongs(g, h.x, h.y, 0, s, q.k, 1);
    if (gold && !S.fall) pill(g, 'Peça dourada: vale o dobro!', 180, 76, '#ffd23a', '#5b3013', 15);
  }
  function drawCloche(g, q) {
    const P = C.present, t = S.pres, w = q.w * 0.93, h = w * IMG.cloche.height / IMG.cloche.width, rest = q.cy + q.h * 0.25 - h;
    let y, side = 0;
    if (t < P.down) { const k = t / P.down; y = lerp(-h - 20, rest, k * k); }
    else if (t < P.down + P.hold) { const k = (t - P.down) / 0.14; y = rest - (k < 1 ? Math.sin(k * Math.PI) * 9 : 0); }
    else { const k = clamp((t - P.down - P.hold) / P.up, 0, 1); y = lerp(rest, rest - q.h * 0.9, Math.sin(k * Math.PI / 2)); side = k * k; }
    g.save(); g.translate(q.cx + side * 380, y + h); g.rotate(side * 0.5); g.drawImage(IMG.cloche, -w / 2, -h, w, h); g.restore();
    if (t > P.down && t < P.down + P.hold) { g.drawImage(IMG.sparkle, q.cx + w * 0.22, y + h * 0.2, 20, 24); g.drawImage(IMG.sparkle, q.cx - w * 0.34, y + h * 0.5, 13, 16); }
  }
  function rays(g, q) {
    const P = C.present, a = REDUCED ? 0 : clamp((S.pres - P.down - P.hold) / 0.2, 0, 1);
    if (!a) return;
    g.save(); g.translate(q.cx, q.cy); g.scale(1, 0.85); g.rotate(clock * 0.35);
    const gr = g.createRadialGradient(0, 0, 40, 0, 0, 290);
    gr.addColorStop(0, 'rgba(255,240,140,' + 0.85 * a + ')'); gr.addColorStop(1, 'rgba(255,220,60,0)');
    g.fillStyle = gr;
    for (let i = 0; i < 12; i++) { const r = i / 12 * TAU; g.beginPath(); g.moveTo(0, 0); g.arc(0, 0, 290, r, r + 0.22); g.closePath(); g.fill(); }
    g.restore();
  }
  S.hint = () => {
    if (finger.down) return null;
    const q = S.geo(), fy = Math.min(V.H - 114, q.trayBottom - 8);
    if (S.step === 'pour') return null;                    // o botão "Segure" já ensina
    if (S.step === 'cream' && (!seen.cream || S.idle > K.idle)) {
      const t = (clock % 3) / 3, e = clamp((t - 0.18) / 0.7, 0, 1), p = S.pathAt(S.p + (N - 1 - S.p) * 0.6 * e);
      return { x: p.x + 8, y: p.y + 4, s: 'Siga a linha. Pode arrastar aqui embaixo!', press: true };
    }
    if (S.step === 'drop' && S.ready() && !seen.drop) return { x: 280, y: fy + ((clock % 1) < 0.5 ? 0 : 14), s: 'Toque para soltar' };
    return null;
  };
  return S;
}

/* ====================================================================== desenhos */
/* "segure e solte" (aveia e tigela): botão grande, mãozinha apertando, medidor azul/verde/vermelho e palavra em cima */
function drawHold(g, o) {
  const a = o.target - o.band, b = o.target + o.band, z = o.level < a ? 0 : o.level <= b ? 1 : 2, x = 338, at = v => o.bot - (o.bot - o.top) * v;
  g.lineCap = 'round'; g.strokeStyle = '#5b3013'; g.lineWidth = 26; line(g, x, o.top, x, o.bot); g.strokeStyle = '#fff3dc'; g.lineWidth = 21; line(g, x, o.top, x, o.bot);
  g.lineCap = 'butt'; g.lineWidth = 14;
  for (const [v0, v1, c] of [[0, a, '#8fb0cc'], [a, b, '#57cf3a'], [b, 1, '#ff6f55']]) {
    g.save(); if (c === '#57cf3a') { g.shadowColor = '#8dff4a'; g.shadowBlur = z === 1 ? 18 : 6; } g.strokeStyle = c; line(g, x, at(v0), x, at(v1)); g.restore();
  }
  g.save(); g.translate(x - 14, at(o.level)); g.beginPath(); g.moveTo(-20, -12); g.lineTo(-20, 12); g.lineTo(8, 0); g.closePath();
  g.fillStyle = '#ffc93a'; g.strokeStyle = '#6b3508'; g.lineWidth = 3.5; g.lineJoin = 'round'; g.stroke(); g.fill(); g.restore();
  const w = 200, h = 50, bx = 180 - w / 2, by = V.H - h - 16, dn = o.on ? 5 : 0, pulse = o.on || REDUCED ? 1 : 1 + Math.max(0, Math.sin(clock * 5)) * 0.04;
  g.save(); g.translate(180, by + h / 2); g.scale(pulse, pulse); g.translate(-180, -by - h / 2);
  roundRect(g, bx, by + 6, w, h, 25); inkFill(g, z === 1 && o.on ? '#a3271a' : '#2f7d24', 4);
  roundRect(g, bx, by + dn, w, h, 25); inkFill(g, z === 1 && o.on ? '#f0553f' : '#5cc040', 4);
  g.fillStyle = 'rgba(255,255,255,.28)'; roundRect(g, bx + 14, by + dn + 6, w - 28, 12, 6); g.fill();
  g.font = '700 24px ' + FONT; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillStyle = '#fff';
  g.fillText(o.on ? (z ? 'SOLTE!' : 'Segurando...') : 'SEGURE', o.on ? 180 : 170, by + dn + h / 2 + 1);
  g.restore();
  if (!o.on) {                                             // mãozinha aperta o botão, sempre
    const im = IMG.hand, k = REDUCED ? 0 : Math.max(0, Math.sin(clock * 5)) * 9;
    g.drawImage(im, 236, by + 8 + k, 46, 46 * im.height / im.width);
  }
  const word = o.on ? ['Até o verde...', 'Solte agora!', 'Demais! Solte!'][z] : o.level > 0 ? 'Falta! Segure mais' : o.empty;
  if (G.word <= 0 && G.trans <= 0) bigWord(g, word, o.wordX || 176, o.wordY, z === 1 && o.on ? 30 + Math.sin(clock * 16) * 1.5 : 25, 1);
}
function line(g, x1, y1, x2, y2) { g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke(); }
function roundRect(g, x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2); g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r);
  g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath();
}
function shadow(g, x, y, rx, ry) { g.fillStyle = 'rgba(70,28,4,.28)'; g.beginPath(); g.ellipse(x, y, Math.max(1, rx), ry, 0, 0, TAU); g.fill(); }
function drawFit(g, im, x, y, w, h) { const k = Math.min(w / im.width, h / im.height); g.drawImage(im, x - im.width * k / 2, y - im.height * k / 2, im.width * k, im.height * k); }
function mix(a, b, t) {
  const p = s => [1, 3, 5].map(i => parseInt(s.substr(i, 2), 16));
  const x = p(a), y = p(b);
  return 'rgb(' + x.map((v, i) => Math.round(lerp(v, y[i], t))).join(',') + ')';
}
function inkFill(g, fill, lw) { g.lineWidth = lw || 3; g.strokeStyle = '#4a2410'; g.lineJoin = 'round'; g.stroke(); g.fillStyle = fill; g.fill(); }
function shine(g, x, y, rx, ry, rot) { g.fillStyle = 'rgba(255,255,255,.55)'; g.beginPath(); g.ellipse(x, y, rx, ry, rot || -0.6, 0, TAU); g.fill(); }
function cutFace(g, x, y, rx, ry, id) {
  if (ry < 3) return;
  g.beginPath(); g.ellipse(x, y, Math.max(3, rx), ry, 0, 0, TAU); inkFill(g, id === 'carrot' ? '#ff9a2b' : '#fbeab0', 3);
  g.beginPath(); g.ellipse(x, y, Math.max(2, rx * 0.5), ry * 0.5, 0, 0, TAU); g.fillStyle = id === 'carrot' ? '#ffc25c' : '#f0d488'; g.fill();
}
function coin(g, rx, ry) {
  g.beginPath(); g.ellipse(0, 0, rx, ry, 0, 0, TAU); inkFill(g, '#fbe9ad', 3.5);
  g.beginPath(); g.ellipse(0, 0, rx * 0.68, ry * 0.68, 0, 0, TAU); g.fillStyle = '#fff5cf'; g.fill();
  g.fillStyle = '#b98b3a'; for (let i = 0; i < 3; i++) { const a = i * TAU / 3 - 1.57; g.beginPath(); g.ellipse(Math.cos(a) * rx * 0.26, Math.sin(a) * ry * 0.26, 1.8, 2.6, a, 0, TAU); g.fill(); }
}
function drawSlice(g) { g.drawImage(IMG.slice_1, -20, -21, 40, 42); }
function drawBananaCoin(g) { coin(g, 17, 20); }
function drawSeed(g) { g.beginPath(); g.ellipse(0, 0, 5, 8, 0, 0, TAU); inkFill(g, '#fff0c0', 2.5); }
function drawKernel(g) { g.beginPath(); g.ellipse(0, 0, 7, 8, 0, 0, TAU); inkFill(g, '#ffd023', 3); shine(g, -2, -3, 2, 3); }
function flame(g, x, y, w, h) {
  const f = (w2, h2, c) => { g.fillStyle = c; g.beginPath(); g.moveTo(x, y - h2); g.quadraticCurveTo(x + w2, y - h2 * 0.35, x + w2 * 0.7, y); g.quadraticCurveTo(x, y + 5, x - w2 * 0.7, y); g.quadraticCurveTo(x - w2, y - h2 * 0.35, x, y - h2); g.fill(); };
  f(w, h, '#ff8b1f'); f(w * 0.55, h * 0.62, '#ffe05a');
}
function chunk(g, x, y, s, kind, rot) {
  g.save(); g.translate(x, y); g.rotate(rot);
  if (kind === 'carrot') g.drawImage(IMG['cube_' + (1 + (Math.round(s) % 3))], -s / 2, -s / 2, s, s * 1.08);
  else if (kind === 'pumpkin') { roundRect(g, -s / 2, -s / 2, s, s * 0.85, 5); inkFill(g, '#ffb52b', 2.5); shine(g, -s * 0.18, -s * 0.2, 4, 2.5); }
  else if (kind === 'egg') { roundRect(g, -s / 2, -s / 2, s, s * 0.85, 7); inkFill(g, '#fff6dd', 2.5); g.fillStyle = '#ffc328'; g.beginPath(); g.arc(1, -1, s * 0.18, 0, TAU); g.fill(); }
  else if (kind === 'corn') { g.beginPath(); g.ellipse(0, 0, s * 0.36, s * 0.42, 0, 0, TAU); inkFill(g, '#ffd32b', 2.5); shine(g, -2, -3, 2, 3); }
  else if (kind === 'banana') coin(g, s * 0.52, s * 0.42);
  else { g.beginPath(); g.ellipse(0, 0, s * 0.45, s * 0.3, 0, 0, TAU); inkFill(g, '#e6bd72', 2.5); line(g, -s * 0.25, 0, s * 0.25, 0); }
  g.restore();
}
/* tigela e purê */
function fillEllipse(q, f) {
  const k = clamp(f / CONFIG.plate.pourTarget, 0, 1.3);
  return { x: q.cx, y: q.y + q.h * lerp(0.47, 0.385, k), rx: q.w * lerp(0.27, 0.368, k), ry: q.h * lerp(0.17, 0.272, k) };
}
function drawTray(g, q) {
  const w = Math.min(356, q.w * 1.1), h = w * IMG.tray.height / IMG.tray.width, y = q.trayBottom - h;
  shadow(g, 180, q.trayBottom - 10, w * 0.47, 18);
  g.drawImage(IMG.tray, 180 - w / 2, y, w, h);
}
function drawBowl(g, q, D, level) {
  shadow(g, 180, q.y + q.h * 0.93, q.w * 0.47, q.h * 0.09);
  g.drawImage(IMG.bowl, q.x, q.y, q.w, q.h);
  if (level > 0.01) {
    const e = fillEllipse(q, level);
    g.save(); g.beginPath(); g.ellipse(q.cx, q.y + q.h * 0.358, q.w * 0.386, q.h * 0.322, 0, 0, TAU); g.clip();
    g.beginPath(); g.ellipse(e.x, e.y, e.rx, e.ry, 0, 0, TAU);
    const gr = g.createRadialGradient(e.x, e.y - 8, 6, e.x, e.y, e.rx);
    gr.addColorStop(0, mix(D.color, '#ffffff', 0.22)); gr.addColorStop(0.7, D.color); gr.addColorStop(1, D.dark);
    g.fillStyle = gr; g.fill();
    g.lineWidth = 5; g.lineCap = 'round'; g.strokeStyle = 'rgba(255,255,255,.16)';
    for (const [r, a, b] of [[0.86, 0.4, 2.6], [0.8, 3.6, 5.2]]) { g.beginPath(); g.ellipse(e.x, e.y, e.rx * r, e.ry * r, 0, a, b); g.stroke(); }
    g.restore();
  }
}
function glow(g, x, y, r) {
  const gr = g.createRadialGradient(x, y, 2, x, y, r);
  gr.addColorStop(0, 'rgba(255,236,120,.95)'); gr.addColorStop(1, 'rgba(255,200,40,0)');
  g.fillStyle = gr; g.beginPath(); g.arc(x, y, r, 0, TAU); g.fill();
}
/* contorno do lugar da peça; "lit" = alinhado na faixa Perfeita */
function ghost(g, s, x, y, k, rot, lit, gold) {
  g.save(); pieceTf(g, s, x, y, k, rot);
  const sil = SIL[s.img];
  g.globalAlpha = lit ? 0.5 : 0.22; silDraw(g, s, sil.fill, 0, 0);
  g.globalAlpha = lit || gold ? 1 : 0.75 + Math.sin(clock * 6) * 0.25;
  if (lit || gold) { g.shadowColor = '#ffd020'; g.shadowBlur = lit ? 18 : 10; }
  silDraw(g, s, lit || gold ? sil.gold : sil.white, 0, 0);
  if (lit) silDraw(g, s, sil.gold, 0, 0);
  g.restore();
}
/* pinça de latão: (x, y) é o centro da peça; "open" separa as duas hastes em volta da dobradiça */
function tongs(g, x, y, open, s, k, alpha) {
  const im = IMG.tongs, w = 124, f = w / im.width, d = pieceSize(s);
  const gx = x + Math.min(34, d.w * k * 0.3), gy = y - Math.min(10, d.h * k * 0.12);
  const hinge = [436, 40], tip = [70, 450];
  g.save(); g.globalAlpha = alpha; g.translate(gx - 82 * f, gy - 420 * f); g.scale(f, f);
  if (!open) g.drawImage(im, 0, 0);
  else for (const side of [-1, 1]) {
    g.save(); g.translate(hinge[0], hinge[1]); g.rotate(side * 0.1); g.translate(-hinge[0], -hinge[1]);
    g.beginPath(); g.moveTo(tip[0] - 40, tip[1] + 40); g.lineTo(hinge[0] + 40, hinge[1] - 40);
    if (side > 0) { g.lineTo(-40, -60); } else { g.lineTo(im.width + 40, im.height + 40); }
    g.closePath(); g.clip(); g.drawImage(im, 0, 0); g.restore();
  }
  g.restore();
}
function ring(g, x, y, p) {
  const k = clamp(p, 0, 1), R = lerp(56, 22, k), ready = p >= CONFIG.chop.perfectFrom;
  if (ready) { g.fillStyle = 'rgba(110,225,70,.38)'; g.beginPath(); g.arc(x, y, R, 0, TAU); g.fill(); }
  g.lineWidth = ready ? 12 : 8; g.strokeStyle = 'rgba(74,36,16,.75)'; g.beginPath(); g.arc(x, y, R, 0, TAU); g.stroke();
  g.lineWidth = ready ? 8 : 4.5; g.strokeStyle = ready ? '#6be03f' : '#fff'; g.beginPath(); g.arc(x, y, R, 0, TAU); g.stroke();
  g.lineWidth = 2.5; g.setLineDash([5, 5]); g.strokeStyle = 'rgba(255,215,60,.95)'; g.beginPath(); g.arc(x, y, 22, 0, TAU); g.stroke(); g.setLineDash([]);
}
function arrowHead(g, x, y, a, color) {
  g.save(); g.translate(x, y); g.rotate(a); g.beginPath(); g.moveTo(9, 0); g.lineTo(-7, -9); g.lineTo(-7, 9); g.closePath();
  g.lineWidth = 3; g.strokeStyle = '#4a2410'; g.stroke(); g.fillStyle = color; g.fill(); g.restore();
}
function arrow(g, x1, y1, x2, y2) {
  g.lineCap = 'round'; g.strokeStyle = '#4a2410'; g.lineWidth = 9; line(g, x1, y1, x2, y2);
  g.strokeStyle = '#ffe9a0'; g.lineWidth = 5; line(g, x1, y1, x2, y2);
  arrowHead(g, x2, y2, Math.atan2(y2 - y1, x2 - x1), '#ffe9a0');
}
function curvedArrow(g, R, a0, a1, w) {
  g.lineCap = 'round'; arcStroke(g, 0, 0, R, a0, a1, '#4a2410', w + 5); arcStroke(g, 0, 0, R, a0, a1, '#ffe58a', w);
  arrowHead(g, Math.cos(a1 + 0.08) * R, Math.sin(a1 + 0.08) * R, a1 + 1.65, '#ffe58a');
}
function arcStroke(g, x, y, r, a0, a1, c, w) { if (a1 <= a0) return; g.strokeStyle = c; g.lineWidth = w; g.beginPath(); g.arc(x, y, r, a0, a1); g.stroke(); }
const FONT = 'Fredoka, Nunito, system-ui, sans-serif';
function bigWord(g, s, x, y, size, alpha) {
  g.save(); g.globalAlpha = alpha; g.font = '700 ' + size + 'px ' + FONT; g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineJoin = 'round';
  g.lineWidth = size * 0.26; g.strokeStyle = '#5b2a08'; g.strokeText(s, x, y);
  g.fillStyle = '#fff3c4'; g.fillText(s, x, y); g.restore();
}
function pill(g, s, x, y, bg, fg, size) {
  g.font = '600 ' + size + 'px ' + FONT; g.textAlign = 'center'; g.textBaseline = 'middle';
  const w = Math.min(344, g.measureText(s).width + 26);
  roundRect(g, x - w / 2, y - size * 0.95, w, size * 1.9, size); inkFill(g, bg, 3);
  g.fillStyle = fg; g.fillText(s, x, y + 1, 326);
}
function starPath(g, x, y, r) {
  g.beginPath();
  for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + i * Math.PI / 5, rr = i % 2 ? r * 0.52 : r; g.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr); }
  g.closePath();
}

/* ---------------------------------------------------------------- topo, Tiro, textos */
function drawHud(g) {
  const x = 12, y = 12, w = 288, h = 42;
  g.fillStyle = 'rgba(70,28,4,.35)'; roundRect(g, x, y + 4, w, h, 21); g.fill();
  roundRect(g, x, y, w, h, 21); inkFill(g, '#fff3dc', 3);
  const bx = x + 16, bw = 248, by = y + 14, bh = 14;
  roundRect(g, bx, by, bw, bh, 7); g.fillStyle = '#e3c9a0'; g.fill();
  const f = barPos(frac()); G.shown = G.shown === undefined ? f : G.shown + (f - G.shown) * 0.14;
  if (G.shown > 0.005) {
    const gr = g.createLinearGradient(0, by, 0, by + bh); gr.addColorStop(0, '#ffe36a'); gr.addColorStop(1, '#ffa91c');
    roundRect(g, bx, by, Math.max(bh, bw * G.shown), bh, 7); g.fillStyle = gr; g.fill();
  }
  const S = G.s;
  const next = frac() < starCuts().second ? starCuts().second : frac() < starCuts().third ? starCuts().third : 0;
  const blink = S && S.kind === 'plate' && S.gold() && next && (G.score + gain(2, CONFIG.goldWeight, G.combo + 1)) / G.max.total >= next;
  if (blink && Math.sin(clock * 10) > 0) { g.lineWidth = 5; g.strokeStyle = '#ff5a36'; roundRect(g, x, y, w, h, 21); g.stroke(); }
  const lit = [starCuts().first, starCuts().second, starCuts().third];
  for (let i = 0; i < 3; i++) {
    const on = frac() >= lit[i] - 1e-9, sx = bx + bw * (i + 1) / 3 - 14, k = G.starPop[i];
    const r = (on ? 18 : 16) * (1 + Math.sin(k * Math.PI) * 0.6) * (blink && lit[i] === next ? 1 + Math.sin(clock * 10) * 0.12 : 1);
    starPath(g, sx, y + 20, r); inkFill(g, on ? '#ffcc2b' : '#b9b2ac', 4);
    g.fillStyle = 'rgba(255,255,255,.5)'; starPath(g, sx - 2, y + 17, r * 0.42); g.fill();
  }
}
function drawBadge(g) {
  if (G.mult <= 1) return;
  const x = 310, y = V.counter - 96, k = 1 + Math.sin(G.badgePop * Math.PI) * 0.45;
  g.save(); g.translate(x, y); g.scale(k, k);
  g.strokeStyle = '#ffe36a'; g.lineWidth = 4; g.lineCap = 'round';
  for (let i = 0; i < 8; i++) { const a = i / 8 * TAU + clock * 0.8; line(g, Math.cos(a) * 36, Math.sin(a) * 36, Math.cos(a) * 43, Math.sin(a) * 43); }
  g.beginPath(); g.arc(0, 0, 30, 0, TAU); inkFill(g, '#ff8a1f', 4);
  g.beginPath(); g.arc(0, 0, 25, 0, TAU); g.lineWidth = 2.5; g.strokeStyle = '#ffd08a'; g.stroke();
  bigWord(g, '×' + String(G.mult).replace('.', ','), 0, 1, G.mult === 1.5 ? 22 : 26, 1);
  g.restore();
}
function drawTiro(g) {
  const h = V.tiroW * 560 / 547, base = V.counter + 6;
  const hop = REDUCED ? 0 : Math.sin(tiro.hop * Math.PI) * 14;
  const br = REDUCED ? 1 : 1 + Math.sin(clock * 2.6) * 0.012;
  /* troca de expressão: achata, troca o desenho no meio e estica (sem misturar dois rostos) */
  const k = clamp(tiro.blend, 0, 1), sq = REDUCED ? 0 : Math.sin(k * Math.PI) * 0.06;
  const im = IMG['tiro_' + (k < 0.5 ? tiro.prev : tiro.pose)], w = h * im.width / im.height * (1 + sq), hh = h * br * (1 - sq);
  g.drawImage(im, 180 - w / 2, base - hh - hop, w, hh);
}
function drawTexts(g) {
  for (const t of texts) {
    const k = clamp(t.t / 0.14, 0, 1), s = 0.5 + k * 0.5 + Math.sin(k * Math.PI) * 0.18;
    g.save(); g.translate(t.x, t.y - t.t * 22); g.rotate(-0.09); g.scale(s, s); g.globalAlpha = clamp((0.8 - t.t) / 0.22, 0, 1);
    g.font = '700 22px ' + FONT; g.textAlign = 'center'; g.textBaseline = 'middle';
    const w = g.measureText(t.s).width + 30;
    roundRect(g, -w / 2, -20, w, 40, 20); inkFill(g, '#fff', 3);
    roundRect(g, -w / 2 + 3.5, -16.5, w - 7, 33, 17); g.fillStyle = ['#e2584a', '#e99a12', '#3f8c33'][t.q]; g.fill();
    g.fillStyle = '#fff'; g.fillText(t.s, 0, 1);
    if (t.q === 2) { g.drawImage(IMG.sparkle, w / 2 - 4, -32, 17, 21); g.drawImage(IMG.sparkle, -w / 2 - 14, 6, 13, 16); }
    g.restore();
  }
}
function drawFx(g) {
  for (const p of fx) {
    const a = clamp((p.life - p.t) / 0.2, 0, 1);
    g.save(); g.globalAlpha = a; g.translate(p.x, p.y); g.rotate(p.rot);
    if (p.kind === 'obj') p.draw(g);
    else if (p.kind === 'spark') g.drawImage(IMG.sparkle, -p.r * 1.6, -p.r * 2, p.r * 3.2, p.r * 4);
    else if (p.kind === 'conf') { g.fillStyle = p.color; g.fillRect(-4, -6, 8, 12); }
    else if (p.kind === 'heart') heart(g, 0, 0, p.r);
    else { g.fillStyle = p.color; g.beginPath(); g.arc(0, 0, p.r, 0, TAU); g.fill(); }
    g.restore();
  }
}
function heart(g, x, y, r) {
  g.beginPath(); g.moveTo(x, y + r); g.bezierCurveTo(x - r * 1.7, y - r * 0.1, x - r * 0.8, y - r * 1.4, x, y - r * 0.45);
  g.bezierCurveTo(x + r * 0.8, y - r * 1.4, x + r * 1.7, y - r * 0.1, x, y + r); inkFill(g, '#ff5f7e', 3);
}
function drawTrail(g) {
  if (trail.length < 2) return;
  g.lineCap = 'round';
  for (let i = 1; i < trail.length; i++) {
    const a = trail[i - 1], b = trail[i], k = i / trail.length;
    g.strokeStyle = 'rgba(255,205,60,' + k * 0.7 + ')'; g.lineWidth = 11 * k; line(g, a.x, a.y, b.x, b.y);
    g.strokeStyle = 'rgba(255,255,255,' + k + ')'; g.lineWidth = 4.5 * k; line(g, a.x, a.y, b.x, b.y);
  }
}
function drawHint(g, h) {
  const im = IMG.hand, w = 46, hh = w * im.height / im.width, q = h.press ? 1 - Math.abs(Math.sin(clock * 3)) * 0.04 : 1;
  g.globalAlpha = 0.95; g.drawImage(im, h.x - w * 0.62, h.y - 2, w * q, hh * q); g.globalAlpha = 1;
  const y = G.s.kind === 'chop' && V.H >= 700 ? V.H - 80 : G.s.kind === 'plate' ? V.H - 19 : V.H - 24;
  pill(g, h.s, 180, y, '#fff3dc', '#4a2410', 15);
}

function render() {
  const k = cv.width / 360;
  ctx.setTransform(k, 0, 0, k, 0, 0);
  ctx.imageSmoothingQuality = 'high';
  ctx.fillStyle = '#c06a22'; ctx.fillRect(0, 0, 360, V.H);
  if (shake > 0) ctx.translate(Math.sin(clock * 90) * shake * 26, 0);
  const bw = 360 * V.bgS;
  ctx.drawImage(IMG.bg, 180 - bw / 2, V.bgY, bw, IMG.bg.height * bw / IMG.bg.width);
  const S = G && G.s;
  if (phase === 'menu') { drawTiro(ctx); drawFx(ctx); return; }
  drawTiro(ctx);
  if (phase === 'feed') { drawFeed(ctx); drawFx(ctx); return; }
  if (!S) return;
  if (G.trans > 0 && G.from) {
    const t = 1 - G.trans / CONFIG.trans, e = t * t * (3 - 2 * t);
    ctx.save(); ctx.translate(-e * 380, 0); G.from.draw(ctx); ctx.restore();
    ctx.save(); ctx.translate((1 - e) * 380, 0); S.draw(ctx); ctx.restore();
  } else S.draw(ctx);
  drawTrail(ctx);
  drawFx(ctx);
  drawBadge(ctx);
  drawTexts(ctx);
  drawHud(ctx);
  if (phase === 'play' && G.trans <= 0 && G.word <= 0) { const h = S.hint(); if (h) drawHint(ctx, h); }
  if (G.word > 0 && phase === 'play') {
    const t = 1 - G.word / CONFIG.word, s = t < 0.25 ? 0.4 + t * 3.2 : 1.2 - Math.min(0.2, (t - 0.25));
    ctx.save(); ctx.translate(180, V.counter + 30); ctx.scale(s, s);
    bigWord(ctx, ['Pique!', 'Mexa!', 'Monte!'][G.stage], 0, 0, 52, clamp((1 - t) * 4, 0, 1)); ctx.restore();
  }
}
function drawFeed(g) {
  const k = clamp(feed.t / 0.6, 0, 1), eat = clamp((feed.t - 0.6) / 1.3, 0, 1);
  const w = lerp(230, 130, k), y = lerp(V.counter + 190, V.counter - 20, k);
  g.save(); g.globalAlpha = 1 - clamp((eat - 0.75) * 4, 0, 1);
  g.drawImage(feed.shot, 180 - w / 2, y - w * 0.3, w * (1 - eat * 0.05), w * feed.shot.height / feed.shot.width);
  g.restore();
  if (k >= 1 && eat < 0.8 && Math.random() < 0.12) burst(180 + rnd(-30, 30), V.counter - 10, 4, DISHES[G.dish].color);
  if (feed.t > 0.9) pill(g, 'Nham! O Tiro adorou!', 180, V.counter + 70, '#fff3dc', '#4a2410', 20);
}

/* ====================================================================== lógica por passo */
function tick(dt) {
  clock += dt;
  tiro.blend = Math.min(1, tiro.blend + dt / 0.12);
  tiro.hop = Math.max(0, tiro.hop - dt * 2.8);
  if (tiro.hold > 0) { tiro.hold -= dt; } else setPose(phase === 'play' && G && G.stage === 1 ? tiro.base : 'happy');
  shake = Math.max(0, shake - dt);
  for (let i = fx.length - 1; i >= 0; i--) {
    const p = fx[i]; p.t += dt; p.vy += p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.rot += p.vr * dt;
    if (p.t > p.life) fx.splice(i, 1);
  }
  for (let i = texts.length - 1; i >= 0; i--) { texts[i].t += dt; if (texts[i].t > 0.8) texts.splice(i, 1); }
  while (trail.length && clock - trail[0].t > 0.14) trail.shift();
  if (phase === 'feed') { feed.t += dt; if (feed.t > 0.7 && feed.t - dt <= 0.7 || feed.t > 1.2 && feed.t - dt <= 1.2) { tiroDo('wow', 1); tiro.hop = 1; for (let i = 0; i < 6; i++) if (!sim) fx.push({ x: 180 + rnd(-90, 90), y: V.counter - 100, vx: rnd(-20, 20), vy: rnd(-90, -40), g: 0, t: 0, life: 1.2, r: rnd(8, 13), kind: 'heart', rot: 0, vr: 0 }); Snd.plim(8); } if (feed.t > 2.6) toMenu(); return; }
  if (phase !== 'play' || !G) return;
  G.time += dt;
  for (let i = 0; i < 3; i++) G.starPop[i] = Math.max(0, G.starPop[i] - dt * 1.8);
  G.badgePop = Math.max(0, G.badgePop - dt * 2.4);
  if (G.word > 0) G.word -= dt;
  if (bot) botTick(dt);
  if (G.trans > 0) { G.trans -= dt; return; }
  G.s.update(dt);
}

/* ====================================================================== ponteiro */
const finger = { id: null, down: false, x: 0, y: 0 };
function pDown(x, y) {
  finger.down = true; finger.x = x; finger.y = y;
  if (phase !== 'play' || paused || G.trans > 0) return;
  trail.length = 0; if (G.stage === 0) trail.push({ x, y, t: clock });
  G.s.down({ x, y });
}
function pMove(x, y) {
  if (!finger.down) return;
  finger.x = x; finger.y = y;
  if (phase !== 'play' || paused || G.trans > 0) return;
  if (G.stage === 0 && !sim) { trail.push({ x, y, t: clock }); if (trail.length > 14) trail.shift(); }
  G.s.move({ x, y });
}
function pUp() {
  if (!finger.down) return;
  finger.down = false;
  if (phase !== 'play' || paused || G.trans > 0) return;
  G.s.up();
}
const toWorld = e => { const r = cv.getBoundingClientRect(); return [(e.clientX - r.left) * 360 / r.width, (e.clientY - r.top) * V.H / r.height]; };
cv.addEventListener('pointerdown', e => {
  e.preventDefault(); Snd.unlock();
  if (finger.id !== null) return;                         // o jogo todo é de um dedo
  finger.id = e.pointerId; bot = null;
  try { cv.setPointerCapture(e.pointerId); } catch (err) { /* ignorado */ }
  pDown(...toWorld(e));
});
cv.addEventListener('pointermove', e => {
  if (e.pointerId !== finger.id) return;
  const list = e.getCoalescedEvents ? e.getCoalescedEvents() : null;
  if (list && list.length) for (const c of list) pMove(...toWorld(c)); else pMove(...toWorld(e));
});
for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) cv.addEventListener(type, e => {
  if (e.pointerId !== finger.id) return;
  finger.id = null; pUp();
});
document.addEventListener('contextmenu', e => e.preventDefault());
document.addEventListener('dblclick', e => e.preventDefault());
document.addEventListener('touchmove', e => e.preventDefault(), { passive: false });

/* ====================================================================== telas em HTML */
const menuBody = $('menuBody');
const best = store.get('best', {});
const starSvg = (on, cls) => '<svg class="' + (cls || '') + (on ? ' on' : '') + '" viewBox="0 0 24 24"><path d="M12 1.8l3 6.4 7 .8-5.2 4.8 1.4 6.9-6.2-3.5-6.2 3.5 1.4-6.9L2 9l7-.8z" fill="' + (on ? '#ffc82b' : '#cbc0b4') + '" stroke="#6b3508" stroke-width="1.7" stroke-linejoin="round"/></svg>';
const sndSvg = on => '<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#4a2410" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M4 9h3l5-4v14l-5-4H4z" fill="#4a2410"/>' + (on ? '<path d="M16 9q2 3 0 6M19 6q4 6 0 12"/>' : '<path d="M16 9l6 6M22 9l-6 6"/>') + '</svg>';

function buildMenu() {
  $('dishes').innerHTML = DISHES.map((d, i) => '<button class="dish plate' + (i === dishSel ? ' on' : '') + '" data-i="' + i + '" aria-pressed="' + (i === dishSel) + '"><div class="ings">' +
    d.ings.map(n => '<img alt="" src="img/' + ICON[n] + '.webp" style="max-width:' + Math.floor(96 / d.ings.length) + 'px">').join('') + '</div><span class="nm">' + d.name + '</span><span class="mini">' +
    [1, 2, 3].map(s => starSvg((best[i] || 0) >= s).replace('<svg ', '<svg width="17" height="17" ')).join('') + '</span></button>').join('');
  $('chefs').innerHTML = [[1, 'Ajudante'], [5, 'Cozinheiro'], [9, 'Chef']].map(([l, n]) => '<button data-l="' + l + '" class="' + (l === levelSel ? 'on' : '') + '" aria-pressed="' + (l === levelSel) + '">' + n + '<small>nível ' + l + '</small></button>').join('');
  $('snd').innerHTML = sndSvg(Snd.on);
}
$('dishes').addEventListener('click', e => { const b = e.target.closest('button'); if (b) { dishSel = +b.dataset.i; Snd.unlock(); Snd.good(); buildMenu(); } });
$('chefs').addEventListener('click', e => { const b = e.target.closest('button'); if (b) { levelSel = +b.dataset.l; Snd.unlock(); Snd.good(); buildMenu(); } });
$('snd').addEventListener('click', () => { Snd.on = !Snd.on; store.set('sound', Snd.on); Snd.unlock(); Snd.good(); buildMenu(); });
$('go').addEventListener('click', () => { Snd.unlock(); bot = null; startMatch(dishSel, levelSel); });
$('skip').addEventListener('click', () => { Snd.unlock(); startMatch(dishSel, levelSel); skipMatch(); });
$('xbtn').addEventListener('click', () => setPaused(true));
$('resume').addEventListener('click', () => setPaused(false));
$('pskip').addEventListener('click', () => skipMatch());
$('quit').addEventListener('click', () => toMenu());

function syncUi() {
  $('menu').classList.toggle('hidden', phase !== 'menu');
  $('xbtn').classList.toggle('hidden', phase !== 'play');
  $('pause').classList.toggle('hidden', !(phase === 'play' && paused));
  $('result').classList.toggle('hidden', phase !== 'card');
}
function setPaused(v) { if (phase !== 'play') return; if (v) { pUp(); finger.id = null; } paused = v; syncUi(); }
function toMenu() { phase = 'menu'; paused = false; G = null; bot = null; fx.length = texts.length = trail.length = 0; shake = 0; setPose('happy'); tiro.hold = 0; buildMenu(); syncUi(); }

function bowlShot() {
  const w = 328, h = Math.round(w * IMG.bowl.height / IMG.bowl.width), c = document.createElement('canvas');
  c.width = 376 * 2; c.height = 305 * 2;
  const g = c.getContext('2d'); g.scale(2, 2); g.imageSmoothingQuality = 'high';
  const x = 188 - w / 2, y = 6, q = { x, y, w, h, k: w / 344, cx: 188 + w * 0.008, cy: y + h * 0.385, trayBottom: y + h * 1.1 };
  g.save(); g.translate(8, 0); drawTray(g, q); g.restore();
  drawBowl(g, q, DISHES[G.dish], G.art && !G.skipped ? G.sLevel : CONFIG.plate.pourTarget);
  if (G.art && !G.skipped) {
    const still = list => list.map(p => Object.assign({}, p, { at: -9 }));
    drawDecor(g, q, Object.assign({}, G.art, { pieces: still(G.art.pieces), extras: still(G.art.extras) }));
  }
  return c;
}

function tipFor(stage) {
  return ['Dica: corte quando o anel fechar em cima da linha.', 'Dica: segure o ponteiro no verde.', 'Dica: siga o pontilhado com calma e solte quando o contorno acender.'][stage];
}
function result() {
  const f = G.skipped ? 0 : frac(), stars = G.skipped ? 1 : starsFor(f);
  const parts = [0, 1, 2].map(i => clamp(G.by[i] / Math.max(1, G.max.by[i]), 0, 1));
  const worst = parts.indexOf(Math.min(...parts));
  return { f, stars, parts, worst, crown: !G.skipped && G.counts[0] === 0 && G.counts[1] === 0 };
}
let starTimers = [];
function showCard() {
  G.sLevel = G.s && G.s.kind === 'plate' ? G.s.level : CONFIG.plate.pourTarget;
  const r = result(), card = $('card');
  starTimers.forEach(clearTimeout); starTimers = [];
  if (r.stars > (best[G.dish] || 0)) { best[G.dish] = r.stars; store.set('best', best); }
  let html = '';
  if (r.crown) html += '<svg class="crown" width="54" height="34" viewBox="0 0 54 34"><path d="M5 30L2 7l14 10L27 3l11 14 14-10-3 23z" fill="#ffc82b" stroke="#6b3508" stroke-width="3" stroke-linejoin="round"/></svg>';
  html += '<h1>' + (r.crown ? 'Prato perfeito!' : 'Prato pronto!') + '</h1><div id="shotBox"></div><div class="nm">' + DISHES[G.dish].name + (G.skipped ? '' : '<small>' + DESIGNS[G.dish].name + '</small>') + '</div>' +
    '<div id="stars" aria-label="' + r.stars + ' de 3 estrelas">' + [0, 1, 2].map(i => starSvg(false, 'st')).join('') + '</div>' +
    '<div class="chip">' + PRIZE[r.stars] + '</div>';
  if (!G.skipped) {
    html += '<div id="bars">' + r.parts.map((p, i) => '<div class="bar' + (r.stars < 3 && i === r.worst ? ' worst' : '') + '"><span>' + STAGE_NAMES[i] + '</span><i><em style="width:' + Math.round(p * 100) + '%"></em></i></div>').join('') + '</div>';
    if (r.stars < 3) {
      const next = r.stars === 1 ? starCuts().second : starCuts().third;
      html += '<div class="tip">' + (next - r.f <= 0.12 ? 'Faltou pouco! Capriche em ' + STAGE_NAMES[r.worst] + '.' : tipFor(r.worst)) + '</div>';
    }
  }
  const retry = G.skipped ? 'Cozinhar junto' : 'Tentar de novo';
  html += '<div id="btns"><button id="again" class="btn ' + (r.stars < 3 ? 'green' : 'creamb') + '">' + retry + '</button><button id="give" class="btn ' + (r.stars < 3 ? 'yellow' : 'green') + '">Dar ao Tiro</button></div>';
  card.innerHTML = html;
  card.style.animation = 'none'; void card.offsetWidth; card.style.animation = '';
  const shot = bowlShot(); shot.id = 'bowlShot'; $('shotBox').appendChild(shot);
  $('again').addEventListener('click', () => startMatch(G.dish, G.lvl));
  $('give').addEventListener('click', () => { feed = { t: 0, shot }; phase = 'feed'; fx.length = 0; syncUi(); });
  syncUi();
  tiroDo(r.stars === 1 ? 'happy' : 'wow', 3);
  const els = card.querySelectorAll('.st');
  for (let i = 0; i < r.stars; i++) starTimers.push(setTimeout(() => { if (els[i].isConnected) { els[i].outerHTML = starSvg(true, 'st'); Snd.star(); buzz(30); } }, 380 + i * 420));
  if (r.stars === 3 && !REDUCED) for (let i = 0; i < 110; i++) fx.push({ x: rnd(0, 360), y: rnd(-320, -10), vx: rnd(-30, 30), vy: rnd(70, 220), g: 70, t: 0, life: 3.6, kind: 'conf', color: ['#ff5f7e', '#ffc82b', '#57cf3a', '#4bb3ff', '#ff8a1f'][i % 5], rot: rnd(0, TAU), vr: rnd(-7, 7) });
}
/* confete por cima do cartão: canvas próprio */
const conf = document.createElement('canvas'), cg = conf.getContext('2d');
conf.style.cssText = 'position:absolute;left:0;top:0;width:100%;height:100%;pointer-events:none';
phone.appendChild(conf);
let confDirty = false;
function drawConfetti() {
  const on = phase === 'card' && fx.length > 0;
  if (!on && !confDirty) return;
  if (conf.width !== cv.width || conf.height !== cv.height) { conf.width = cv.width; conf.height = cv.height; }
  cg.setTransform(1, 0, 0, 1, 0, 0); cg.clearRect(0, 0, conf.width, conf.height);
  confDirty = on;
  if (!on) return;
  const k = cv.width / 360; cg.setTransform(k, 0, 0, k, 0, 0);
  for (const p of fx) if (p.kind === 'conf') { cg.save(); cg.translate(p.x, p.y); cg.rotate(p.rot); cg.fillStyle = p.color; cg.fillRect(-4, -6 * Math.abs(Math.cos(p.t * 6)), 8, 12 * Math.abs(Math.cos(p.t * 6))); cg.restore(); }
}

/* ====================================================================== robô (usa os mesmos manipuladores) */
const BOT = [
  { ring: [1.5, 0.3], xErr: 17, speed: [0.85, 0.5], pour: 0.10, drop: 25, stroke: 0.16, rest: 0.5, pipe: 100, wob: [7, 24] },
  { ring: [0.80, 0.15], xErr: 10, speed: [1.0, 0.33], pour: 0.055, drop: 13, stroke: 0.10, rest: 0.22, pipe: 140, wob: [4, 16] },
  { ring: [0.84, 0], xErr: 0, speed: [1.0, 0], pour: 0, drop: 0, stroke: 0.07, rest: 0.06, pipe: 170, wob: [0, 0] },
];
function makeBot(q) { return { q, p: BOT[q], key: '', plan: null, act: null, cool: 0, ang: 0, sp: 6, spT: 0 }; }
/* gesto: lista de pontos percorridos em "dur" segundos */
function gesture(pts, dur) { bot.act = { pts, dur, t: 0 }; pDown(pts[0][0], pts[0][1]); }
function botTick(dt) {
  const S = G.s, P = bot.p;
  if (G.trans > 0) { bot.act = null; return; }
  if (bot.act) {
    const a = bot.act; a.t += dt;
    const k = clamp(a.t / a.dur, 0, 1), n = a.pts.length - 1, i = Math.min(n - 1, Math.floor(k * n)), f = k * n - i;
    if (n > 0) pMove(lerp(a.pts[i][0], a.pts[i + 1][0], f), lerp(a.pts[i][1], a.pts[i + 1][1], f));
    if (k >= 1) { pUp(); bot.act = null; bot.cool = P.rest * rnd(0.6, 1.4); }
    return;
  }
  bot.cool -= dt;
  if (S.kind === 'chop') {
    if (S.inn > 0 || S.out > 0 || bot.cool > 0) return;
    const id = S.id(), cy = S.by(), key = S.i + ':' + S.hit + ':' + id;
    if (key !== bot.key) { bot.key = key; const T = byLevel(CONFIG.chop.ring, G.lvl); bot.plan = { at: Math.max(0.05, P.ring[0] * T + gauss() * P.ring[1]), x: gauss() * P.xErr, pour: CONFIG.oat.target + gauss() * P.pour }; }
    const frozenNow = S.frozen();
    if (id === 'oat') { if (!finger.down) { pDown(300, cy + 100); } else if (S.level >= bot.plan.pour) { pUp(); bot.cool = 0.4; bot.plan.pour = CONFIG.oat.target; } return; }
    const lead = id === 'corn' ? 0 : P.stroke * 0.5;
    if (!frozenNow && S.t < bot.plan.at - lead) return;
    const x = bot.plan.x;
    if (id === 'carrot' || id === 'banana') { const lx = S.lineX(S.hit) + x; gesture([[lx, cy - 50], [lx, cy + 50]], P.stroke); }
    else if (id === 'egg') { if (S.hit < 2) gesture([[180, cy], [181, cy]], 0.05); else gesture([[180, cy], [262, cy]], P.stroke * 1.5); }
    else if (id === 'pumpkin') { if (!S.hit) gesture([[180 + x, cy - 75], [180 + x, cy + 75]], P.stroke * 1.4); else { const sx = S.cleared[0] ? 259 : 100; gesture([[sx, cy + 8], [sx + 2, cy + 8]], 0.05); } }
    else gesture([[90, cy], [270, cy]], P.stroke * 1.8 + P.rest * 0.4);
  } else if (S.kind === 'stir') {
    const q = S.geo(), [lo, hi] = S.green(), mid = (lo + hi) / 2;
    bot.spT -= dt;
    if (bot.spT <= 0) { bot.spT = rnd(0.5, 1.2); bot.sp = Math.max(0.5, mid * (P.speed[0] + gauss() * P.speed[1])); }
    const wantD = S.dir || 1; if (bot.dir !== wantD) { bot.late = (bot.late || 0) + dt; if (!bot.dir || bot.late > 0.2 + P.rest * 1.8) { bot.dir = wantD; bot.late = 0; } }
    const dir = bot.dir || 1;
    bot.ang += dir * bot.sp * dt;
    const x = q.cx + Math.cos(bot.ang) * q.rx, y = q.cy + Math.sin(bot.ang) * q.ry;
    if (!finger.down) pDown(x, y); else pMove(x, y);
  } else {
    if (S.step === 'pour') {
      if (bot.key !== 'pour') { bot.key = 'pour'; bot.plan = CONFIG.plate.pourTarget + gauss() * P.pour; }
      if (!finger.down) pDown(300, S.geo().y + 100); else if (S.level >= bot.plan) { pUp(); bot.plan = CONFIG.plate.pourTarget; }
      return;
    }
    if (S.step === 'cream') {                                // segue o caminho pelo arrasto relativo, com erro
      const K = CONFIG.plate.cream, g = S.geo(), path = S.path, N = path.length;
      const home = [180, Math.min(V.H - 34, g.trayBottom + 24)];
      if (!bot.pipe) bot.pipe = { s: S.p, ph: rnd(0, TAU), amp: [0, 1].map(() => rnd(P.wob[0], P.wob[1])) };
      const c = bot.pipe;
      if (finger.down && (finger.x < 12 || finger.x > 348 || finger.y < V.counter + 10 || finger.y > V.H - 6)) { pUp(); bot.cool = 0.15; return; }   // acabou o espaço: levanta e continua
      if (!finger.down) { if (bot.cool > 0) return; pDown(home[0], home[1]); return; }
      c.s = Math.min(N - 1, c.s + P.pipe * dt / 2, S.p + 7);
      const i = Math.floor(c.s), a = path[Math.max(0, i - 1)], b = path[Math.min(N - 1, i + 1)], len = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
      const off = c.amp[i < N / 2 ? 0 : 1] * Math.sin(i * 0.11 + c.ph) * Math.max(0, 1 - S.idle * 1.5);   // parado: volta para a linha
      const tx = path[i][0] - (b[1] - a[1]) / len * off, ty = path[i][1] + (b[0] - a[0]) / len * off;
      pMove(finger.x + (tx - S.noz.x) * g.k / K.gain, finger.y + (ty - S.noz.y) * g.k / K.gain);
      return;
    }
    if (finger.down) { pUp(); return; }
    if (!S.ready()) return;
    const key = 'd' + S.i;
    if (key !== bot.key) { bot.key = key; bot.plan = { err: gauss() * P.drop * S.geo().k, prev: null, wait: 0.12 + (2 - bot.q) * 0.14 }; }
    bot.plan.wait -= dt;
    if (bot.plan.wait > 0) return;
    const d = S.pinchX() - clamp(S.target().x + bot.plan.err, 180 - CONFIG.plate.swingAmp + 2, 180 + CONFIG.plate.swingAmp - 2);
    if (Math.abs(d) < 0.8 || (bot.plan.prev !== null && Math.sign(d) !== Math.sign(bot.plan.prev))) { pDown(280, V.H - 40); pUp(); }
    else bot.plan.prev = d;
  }
}

/* ====================================================================== laço */
let last = 0, acc = 0, speed = 1;
function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.1, last ? (now - last) / 1000 : 0); last = now;
  if (!paused && !document.hidden) {
    acc += dt * speed;
    let n = 0;
    while (acc >= CONFIG.step && n++ < 120) { tick(CONFIG.step); acc -= CONFIG.step; }
    if (n > 120) acc = 0;
  }
  render(); drawConfetti();
}
document.addEventListener('visibilitychange', () => { last = 0; acc = 0; if (document.hidden && phase === 'play') setPaused(true); });
window.addEventListener('resize', () => { layout(); pUp(); finger.id = null; });

/* ====================================================================== testes */
window.__cook = {
  ready: false,
  state() {
    const S = G && G.s;
    return { phase, paused, H: V.H, scale: V.scale, counter: V.counter, stage: S ? S.kind : null, trans: G ? G.trans : 0, time: G ? G.time : 0,
      score: G ? G.score : 0, max: G ? G.max.total : 0, frac: frac(), stars: G ? (G.skipped ? 1 : starsFor(frac())) : 0, combo: G ? G.combo : 0, counts: G ? G.counts.slice() : null,
      chop: S && S.kind === 'chop' ? { id: S.id(), hit: S.hit, y: S.by(), inn: S.inn, out: S.out, t: S.t, level: S.level, lineX: S.id() === 'carrot' || S.id() === 'banana' ? S.lineX(Math.min(S.hit, 4)) : 180 } : null,
      stir: S && S.kind === 'stir' ? { t: S.t, w: S.w, geo: S.geo(), dir: S.dir, turn: S.turn && { t: S.turn.t, p: S.turn.p } } : null,
      plate: S && S.kind === 'plate' ? { step: S.step, level: S.level, i: S.i, n: S.list.length, pinchX: S.pinchX(), target: S.step === 'drop' && S.i < S.list.length ? S.target() : null, gold: S.gold(), ready: S.ready(), aligned: S.aligned(),
        progress: S.progress(), nozzle: S.nozzle(), halves: S.halves, dev: S.avg || [], rot: S.art.rot, strokes: S.art.cream.length, age: S.age, pres: S.pres, trayBottom: S.geo().trayBottom } : null };
  },
  start(dishIndex, level) { dishSel = dishIndex; levelSel = level; bot = null; startMatch(dishIndex, level); },
  autoplay(quality) { bot = quality === null || quality === undefined ? null : makeBot(quality); },
  speed(v) { speed = v; },
  pause(v) { setPaused(v); },
  freeze(v) { speed = v ? 0 : 1; },
  /* mostra o prato desenhado sem erro na tela do Montar (conferência da composição) */
  perfect(dish, level) {
    startMatch(dish, level); bot = null; enterStage(2); G.trans = 0; G.word = 0; speed = 0;
    const S = G.s; S.level = CONFIG.plate.pourTarget; S.step = 'shown'; S.age = 9;
    Object.assign(S.art, perfectArt(dish, level));
  },
  /* partida inteira sem desenhar, para medir o equilíbrio */
  simulate(dish, level, quality) {
    const keep = Object.assign({}, seen);
    ['slice', 'egg', 'pull', 'pumpkin', 'seeds', 'corn', 'oat', 'stir', 'turn', 'pour', 'cream', 'drop'].forEach(k => { seen[k] = 1; });
    sim = true; startMatch(dish, level); bot = makeBot(quality);
    const marks = [0, 0, 0]; let n = 0, last = null;
    while (!G.done && n++ < 120 * 200) { const st = G.stage; tick(CONFIG.step); marks[st] += CONFIG.step; last = G.s; }
    const r = { done: G.done, time: G.time, stages: marks, frac: frac(), stars: starsFor(frac()), counts: G.counts.slice(), parts: G.by.map((v, i) => v / G.max.by[i]), cream: (last && last.avg) || [] };
    sim = false; Object.keys(seen).forEach(k => delete seen[k]); Object.assign(seen, keep); toMenu();
    return r;
  },
};

loadAll.then(() => {
  buildStrip('carrot', false); buildStrip('banana', true);
  NAMES.filter(n => n.startsWith('g_')).forEach(buildSil);
  layout(); buildMenu(); syncUi();
  window.__cook.ready = true;
  requestAnimationFrame(frame);
});
if (document.fonts && document.fonts.load) { document.fonts.load('700 20px Fredoka'); document.fonts.load('600 20px Fredoka'); }
