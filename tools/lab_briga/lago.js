'use strict';
// Laboratório da pesca: a lagoa viva. Puro, passo fixo de 1/60 s, sorteio com semente.
// A isca é da pessoa o tempo todo: arrastou, ela anda (mola macia); soltou no embalo, ela escorrega e para. Não há mira,
// arremesso nem fase em que o dedo não responde. Os peixes nadam soltos e reagem. Perto de um que gosta da isca aparece
// a dança dele: um caminho na água com a patinha dourada. Seguiu até o fim com a isca, ele morde.
// Cores da briga: dourada = siga (com a isca) · vermelha = solte (ele virou de frente e está encarando) · azul = toque.
// Dois controles: 'stick' (joystick: empurrou para um lado, a isca vai para lá enquanto segurar) e 'drag' (a isca repete o dedo).
// Mundo em u: x de 0 a 360, y para baixo com 0 na superfície. A tela só lê o estado, chama press/move/release/tap e consome `events`.
{
const STEP = 1 / 60, HELPS = typeof require !== 'undefined' ? require('./ajudas.js') : self.Ajudas;

const BASE = {
  bands: { raso: [64, 330], meio: [388, 640], fundo: [700, 950] },
  line: { raso: 352, meio: 664, fundo: 972 },              // até onde a linha vai com cada isca
  floor: 1200,                                             // onde acaba o desenho da água
  margin: 26, rest: { x: 172, y: -74 },
  // a isca: ganho do dedo, mola (rad/s e amortecimento), escorregada depois de soltar, descida sozinha
  gain: 1.45, spring: 22, damp: 0.86, glide: 0.34, glideMax: 1250, sink: { raso: 130, meio: 215, fundo: 300 }, sinkUp: 420, tapDip: 300, reel: 1500,
  // joystick: velocidade máxima passeando e na dança (vezes a pressa do peixe), zona morta, resposta e parada
  stick: { free: 470, call: 1.7, callMin: 215, callMax: 430, dead: 0.14, curve: 1.2, ease: 0.055, stop: 0.09, warned: 0.15, waiting: 0.4 },          // a patinha parou: a isca freia junto, mesmo com o dedo empurrando
  // os peixes
  see: 156, near: 108, nearSpeed: 330, nearTime: 0.3, dodge: 60, dodgeSpeed: 520, apart: 74, again: 1.0,
  // a dança: folga para estar "na patinha", quando ela espera, quando ele desiste
  hang: 32,                                                // a isca fica em cima da patinha: a argola do anzol a 32 u do centro dela
  lead: 0.4, tolerance: 60, slowAt: 1.6, lostAt: 205, lostTime: 1.4, idleTime: 7, good: 0.72,
  warn: 0.6, look: [0.6, 0.9], redTolerance: 0.28, back: 0.24, patience: 2,
  bite: 1.8, perfect: 0.6, lunge: 0.16,
  prizes: 5, prizeReach: 30,
};

const DIFF = {
  calmo: { pace: 0.8, tolerance: 1.2, warn: 1.3, bite: 1.25, stares: 0, assist: 0.6 },              // assist: quanto a isca puxa para o caminho
  normal: { pace: 0.95, tolerance: 1, warn: 1, bite: 1, stares: 0, assist: 0.42 },
  bravo: { pace: 1.2, tolerance: 0.88, warn: 0.9, bite: 0.8, stares: 1, assist: 0.18 },
};

/** Dificuldade por nome ou por número: 0 = calmo, 1 = normal, 2 = bravo (o jogo manda o número do nível). */
function diffOf(v) {
  if (typeof v === 'string') return DIFF[v];
  const all = [DIFF.calmo, DIFF.normal, DIFF.bravo], i = v < 1 ? 0 : 1, k = Math.min(1, v - i), out = {};
  for (const key of Object.keys(DIFF.normal)) out[key] = all[i][key] + (all[i + 1][key] - all[i][key]) * k;
  return out;
}

// pace: u por segundo da patinha · stare: em que pedaço do caminho ele encara · cruise e swim: velocidade e jeito de nadar
// `extra`: só no jogo (o laboratório sorteia só os outros)
const FISH = {
  lambari: { band: 'raso', dance: 'pulinhos', pace: 158, cruise: 62, swim: 'dart', stare: [] },
  tilapia: { band: 'raso', dance: 'devagarinho', pace: 70, cruise: 34, swim: 'calm', stare: [] },
  carpa: { band: 'meio', dance: 'anda e para', pace: 104, cruise: 26, swim: 'calm', stare: [0.6] },
  pacu: { band: 'meio', dance: 'pulos altos', pace: 236, cruise: 48, swim: 'calm', stare: [] },
  tambaqui: { band: 'meio', dance: 'para e puxa', pace: 320, cruise: 30, swim: 'calm', stare: [] },
  cascudo: { band: 'meio', dance: 'volta na pedra', pace: 142, cruise: 20, swim: 'calm', stare: [0.6] },
  traira: { band: 'fundo', dance: 'curvas largas', pace: 246, cruise: 40, swim: 'lurk', stare: [] },
  pintado: { band: 'fundo', dance: 'ronda em 8', pace: 150, cruise: 30, swim: 'weave', stare: [0.5] },
  poraque: { band: 'fundo', dance: 'raio', pace: 240, cruise: 28, swim: 'snake', stare: [0.55] },
  barrigudinho: { band: 'raso', dance: 'rebolado', pace: 112, cruise: 40, swim: 'dart', stare: [], extra: true },
  cara: { band: 'raso', dance: 'vai e volta', pace: 128, cruise: 30, swim: 'calm', stare: [0.5], extra: true },
  piau: { band: 'raso', dance: 'beliscadas', pace: 176, cruise: 46, swim: 'dart', stare: [], extra: true },
  mandi: { band: 'raso', dance: 'lágrima', pace: 134, cruise: 26, swim: 'weave', stare: [0.5], extra: true },
  golden: { band: 'raso', dance: 'estrela', pace: 186, cruise: 44, swim: 'calm', stare: [0.42], extra: true },
  curimbata: { band: 'meio', dance: 'varrendo', pace: 196, cruise: 30, swim: 'calm', stare: [], extra: true },
  matrinxa: { band: 'meio', dance: 'corrida com laço', pace: 268, cruise: 54, swim: 'dart', stare: [], extra: true },
  tucunare: { band: 'fundo', dance: 'drible', pace: 292, cruise: 52, swim: 'lurk', stare: [], extra: true },
  aruana: { band: 'fundo', dance: 'caracol', pace: 210, cruise: 36, swim: 'weave', stare: [], extra: true },
  pirarara: { band: 'fundo', dance: 'cochila e dispara', pace: 330, cruise: 22, swim: 'calm', stare: [], extra: true },
  legend_barriguda: { band: 'meio', dance: 'ondas lentas', pace: 214, cruise: 26, swim: 'calm', stare: [0.55], extra: true },
  legend_relampago: { band: 'fundo', dance: 'raio comprido', pace: 330, cruise: 50, swim: 'lurk', stare: [0.5], extra: true },
  legend_vovo: { band: 'fundo', dance: 'ronda com cochilo', pace: 176, cruise: 24, swim: 'weave', stare: [0.72], extra: true },
};
const BAITS = { worm: 'raso', dough: 'meio', lure: 'fundo' };

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
function mulberry(seed) {
  let a = seed >>> 0;
  return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}

// ---------------------------------------------------------------- as danças

/** Desenho da dança a partir de (0, 0): pontos e paradas [índice do ponto, segundos]. `side` e `up` = para que lado vai. */
function danceShape(id, side, up) {
  const raw = [[0, 0]], stops = [], end = () => raw[raw.length - 1], stop = (wait) => stops.push([raw.length - 1, wait]);
  const curve = (n, f) => { for (let i = 1; i <= n; i++) raw.push(f(i / n)); };
  const line = (x, y) => { const a = end(); curve(Math.max(2, Math.round(Math.hypot(x, y) / 5)), (k) => [a[0] + x * k, a[1] + y * k]); };
  const hop = (w, h) => { const a = end(); curve(Math.round((w + 2 * h) / 6), (k) => [a[0] + side * w * k, a[1] - h * Math.sin(Math.PI * k)]); };
  if (id === 'lambari') for (let h = 0; h < 3; h++) hop(56, 46);                                                            // pulinhos
  else if (id === 'tilapia') curve(40, (k) => [side * 30 * Math.sin(k * Math.PI * 2), up * 156 * k]);                       // um S, devagar
  else if (id === 'carpa') for (let h = 0; h < 3; h++) { const a = end(); curve(18, (k) => [a[0] + side * 72 * k, a[1] + (h % 2 ? -1 : 1) * 22 * Math.sin(Math.PI * k)]); if (h < 2) stop(0.7); }
  else if (id === 'pacu') { hop(84, 108); stop(0.3); hop(84, 108); }                                                        // pulos altos
  else if (id === 'tambaqui') { stop(0.6); line(side * 96, up * 40); stop(0.6); line(side * -30, up * 86); stop(0.6); line(side * 96, up * 40); }   // para e puxa
  else if (id === 'traira') curve(110, (k) => [side * 62 * (1 - Math.cos(k * Math.PI * 4)), up * 176 * k]);                 // curvas largas, fugindo
  else if (id === 'poraque') for (let h = 0; h < 5; h++) { line(side * (h % 2 ? -50 : 88), up * 40); if (h < 4) stop(0.16); }                       // raio
  else if (id === 'barrigudinho') curve(56, (k) => [side * 168 * k, 15 * Math.sin(k * Math.PI * 6)]);                       // ondinhas
  else if (id === 'cara') { line(side * 78, up * 16); stop(0.5); line(side * -56, up * 34); stop(0.5); line(side * 96, up * 22); }                  // sai, volta para a planta, sai
  else if (id === 'piau') for (let h = 0; h < 5; h++) { const a = end(); curve(9, (k) => [a[0] + side * 40 * k, a[1] + (h % 2 ? 8 : -8) - 14 * Math.sin(Math.PI * k) - (h % 2 ? 8 : -8) * (1 - k)]); if (h < 4) stop(0.3); }
  else if (id === 'mandi') curve(76, (k) => { const a = k * Math.PI * 2; return [side * 82 * Math.sin(a) * Math.sin(a / 2), 66 * (1 - Math.cos(a))]; });                  // lágrima: desce, dá a volta e sobe
  else if (id === 'golden') { const r = 58, p = (i) => [side * r * Math.sin(i * Math.PI * 0.8), r - r * Math.cos(i * Math.PI * 0.8)]; for (let i = 1; i <= 5; i++) { const a = p(i - 1), b = p(i); line(b[0] - a[0], b[1] - a[1]); } }   // estrela
  else if (id === 'curimbata') { line(side * 128, 5); line(side * -88, 7); line(side * 118, 5); }                           // varre o chão
  else if (id === 'matrinxa') { line(side * 92, 0); const a = end(); curve(40, (k) => [a[0] + side * 40 * Math.sin(k * Math.PI * 2), a[1] - 40 * (1 - Math.cos(k * Math.PI * 2))]); line(side * 100, 0); }   // corrida com um laço no meio
  else if (id === 'tucunare') for (const [x, y] of [[70, 26], [-44, 30], [104, 26], [-58, 34], [84, 30]]) line(side * x, up * y);                   // drible
  else if (id === 'aruana') curve(120, (k) => { const a = k * Math.PI * 4.4, r = 6 + 66 * k; return [side * r * Math.sin(a), 6 - r * Math.cos(a)]; });                    // caracol
  else if (id === 'pirarara') { stop(0.9); line(side * 116, up * 34); stop(0.9); line(side * -84, up * 70); stop(0.9); line(side * 92, up * 34); }                         // cochila e dispara
  else if (id === 'legend_barriguda') { curve(46, (k) => [side * 132 * k, 26 * Math.sin(k * Math.PI * 2)]); stop(0.6); line(side * -96, up * 62); stop(0.6); line(side * 118, up * 24); }
  else if (id === 'legend_relampago') for (let h = 0; h < 7; h++) { line(side * (h % 2 ? -62 : 88), up * 28); if (h < 6) stop(0.14); }
  return { raw, stops };
}

const FLAT = ['lambari', 'pacu', 'carpa', 'barrigudinho', 'piau', 'mandi', 'golden', 'curimbata', 'matrinxa', 'aruana'];       // o desenho não muda virado para cima ou para baixo

/** Caminho da dança a partir da isca `o`. Cabe inteiro na faixa e vai para longe do peixe (`fish`), que assim vem atrás; se faltar água, chega um pouco para lá antes. */
function dancePath(id, o, box, rock, fish) {
  const x0 = 46, x1 = 314, y0 = box.top + 8, y1 = box.bottom - 6, side0 = o.x < 180 ? 1 : -1, away = fish && Math.abs(o.x - fish.x) > 14 ? Math.sign(o.x - fish.x) : side0;
  let best = null;
  if (id === 'cascudo' || id === 'pintado' || id === 'legend_vovo') {                                                      // voltas fechadas: entram pelo ponto mais perto
    const eight = id !== 'cascudo', rx = eight ? 96 : 84, ry = eight ? 44 : 64, c = rock || { x: clamp(eight ? o.x : o.x + side0 * 70, x0 + rx, x1 - rx), y: clamp(o.y, y0 + ry, y1 - ry) }, raw = [];
    const at = (a) => (eight ? [c.x + rx * Math.sin(a), c.y + ry * Math.sin(2 * a)] : [c.x + rx * Math.cos(a), c.y + ry * Math.sin(a)]);      // pedra: círculo; ronda: 8
    let from = 0, near = 1e9; for (let i = 0; i < 90; i++) { const a = i / 90 * Math.PI * 2, q = at(a), d = Math.hypot(q[0] - o.x, q[1] - o.y); if (d < near) { near = d; from = a; } }
    const p = at(from), q = at(from + 0.05), dir = fish ? ((q[0] - p[0]) * (o.x - fish.x) + (q[1] - p[1]) * (o.y - fish.y) >= 0 ? 1 : -1) : q[1] < p[1] ? 1 : -1;
    for (let i = 0; i <= 110; i++) { const q = at(from + dir * i / 110 * Math.PI * 2); raw.push([q[0] - o.x, q[1] - o.y]); }
    best = { raw, stops: id === 'legend_vovo' ? [[36, 0.9], [78, 0.9]] : [], dx: 0, dy: 0 };
  } else for (const side of [side0, -side0]) for (const up of FLAT.includes(id) ? [-1] : [-1, 1]) {
    const { raw, stops } = danceShape(id, side, up); let a = 0, b = 0, c = 0, d = 0;
    for (const [x, y] of raw) { a = Math.min(a, x); b = Math.max(b, x); c = Math.min(c, y); d = Math.max(d, y); }
    const dx = clamp(o.x, x0 - a, x1 - b) - o.x, dy = clamp(o.y, y0 - c, y1 - d) - o.y, cost = Math.hypot(dx, dy) + (side === away ? 0 : 44) + (side === side0 ? 0 : 8) + (up < 0 ? 0 : 6);
    if (!best || cost < best.cost) best = { raw, stops, dx, dy, cost };
  }
  const { raw, stops, dx, dy } = best, first = [o.x + dx + raw[0][0], o.y + dy + raw[0][1]], far = Math.hypot(first[0] - o.x, first[1] - o.y), pts = [], n = far > 6 ? Math.round(far / 5) : 0;
  for (let i = 0; i < n; i++) { const k = i / n; pts.push({ x: lerp(o.x, first[0], k), y: lerp(o.y, first[1], k) }); }
  for (const [x, y] of raw) pts.push({ x: o.x + dx + x, y: o.y + dy + y });
  const len = [0]; for (let i = 1; i < pts.length; i++) len.push(len[i - 1] + Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y));
  return { pts, len, total: len[len.length - 1], stops: stops.map(([i, wait]) => ({ at: Math.max(0.5, len[i + n]), wait })) };
}

// ---------------------------------------------------------------- a lagoa

class Lake {
  constructor(opts = {}) {
    this.diff = opts.diff ?? 'normal'; this.setHelp(opts.help); this.seed = opts.seed || 1; this.rng = mulberry(this.seed * 3571 + 17);
    this.control = opts.control === 'drag' ? 'drag' : 'stick'; this.push = { x: 0, y: 0, m: 0 }; this.stickV = { x: 0, y: 0 };
    this.want = opts.fish || ''; this.baitId = opts.bait || (this.want ? Object.keys(BAITS).find((b) => BAITS[b] === FISH[this.want].band) : 'worm');
    this.state = 'lake';                                   // 'lake' | 'hooked'
    this.phase = 'air';                                    // 'air' fora da água · 'water' passeando · 'call' dançando · 'bite' azul
    this.bait = { x: BASE.rest.x, y: BASE.rest.y, px: BASE.rest.x, py: BASE.rest.y }; this.vel = { x: 0, y: 0 };
    this.target = { x: this.bait.x, y: this.bait.y }; this.glide = { x: 0, y: 0 }; this.finger = { x: 0, y: 0 }; this.travel = 0;
    this.holding = false; this.time = 0; this.sinkV = 0; this.arrived = false; this.events = []; this.trail = [];
    this.call = null; this.hooked = null; this.nearFor = 0; this.nearId = -1; this.restCall = 0; this.biteAt = -9; this.phaseLeft = 0; this.phaseDur = 0;
    this.stats = { calls: 0, lost: 0, scares: 0, redOk: 0, redLate: 0, reactRed: [], reactBite: [], spat: 0, on: 0, dance: 0, prizes: 0, wetAt: null, bandAt: null, callAt: null, dodges: 0, held: 0 };
    this.queues = {}; for (const band of Object.keys(BASE.bands)) this.queues[band] = (opts.stock && opts.stock.queue[band] || []).slice();
    this.stock(opts.stock);
  }
  /** A ajuda da vez mexe só nos números dela (ajudas.js). */
  setHelp(id) {
    const h = HELPS[id] && HELPS[id].lake || {}, d = diffOf(this.diff); this.help = HELPS[id] ? id : '';
    this.d = { ...d, pace: d.pace * (h.pace || 1), tolerance: d.tolerance * (h.tolerance || 1), warn: d.warn * (h.warn || 1), bite: d.bite * (h.bite || 1), assist: d.assist + (h.assist || 0), lost: h.lost || 1, perfect: BASE.perfect * (h.perfect || 1) };
  }
  get band() { return BAITS[this.baitId]; }
  get box() { const b = BASE.bands[this.band]; return { top: b[0], bottom: b[1] }; }
  get danger() { return this.call ? this.call.danger : 0; }
  emit(type, extra) { this.events.push(Object.assign({ type }, extra)); }
  rnd(a, b) { return a + (b - a) * this.rng(); }

  // --- peixes
  add(id, x, y, front) {
    const f = { id, front, x, y, px: x, py: y, vx: 0, vy: 0, hx: x, hy: y, tx: x, ty: y, next: this.rnd(0.5, 3), face: this.rng() < 0.5 ? 1 : -1, mood: 'swim', moodLeft: 0, rest: 0, dodgeRest: 0, seed: this.rng() * 6 };
    this.fish.push(f); return f;
  }
  /** Põe de 1 a 3 peixes numa faixa, um de cada lado e bem separados. */
  place(band, pick, front) {
    const [top, bottom] = BASE.bands[band], rows = pick.length === 1 ? [0.45] : pick.length === 2 ? [0.3, 0.76] : [0.2, 0.52, 0.84], flip = this.rng() < 0.5;
    pick.forEach((who, i) => {
      const id = who.id, f = this.add(id, ((i % 2 === 0) !== flip ? 1 : -1) * this.rnd(52, 92) + 180, top + (bottom - top) * rows[i], front);
      f.plan = who.plan ?? -1; f.keep = !!who.keep; f.stay = this.queues[band].length ? this.rnd(14, 24) : 0;
      if (id === 'cascudo') { f.rock = { x: clamp(f.x, 130, 230), y: clamp(f.y + 34, top + 74, bottom - 72) }; f.hx = f.rock.x; f.hy = f.y = f.py = f.rock.y - 34; this.rocks.push(f.rock); }
    });
  }
  /** A lagoa tem sempre peixe nas três faixas. Quem gosta da isca fica na frente (`front`); os outros são vultos.
   *  `given` (o jogo): { fish: {faixa: [{id, plan, keep}]}, queue: {faixa: [{id, plan, keep}]}, prizes: [{x, y}] }; sem ele, sorteio. */
  stock(given) {
    this.fish = []; this.rocks = []; this.prizes = [];
    if (given) {
      for (const band of Object.keys(BASE.bands)) this.place(band, given.fish[band] || [], band === this.band);
      this.prizes = given.prizes.map((p) => ({ x: p.x, y: p.y, got: false }));
      return;
    }
    for (const band of Object.keys(BASE.bands)) {
      const all = Object.keys(FISH).filter((id) => FISH[id].band === band && !FISH[id].extra);
      for (let i = all.length - 1; i > 0; i--) { const j = Math.floor(this.rng() * (i + 1)); [all[i], all[j]] = [all[j], all[i]]; }
      const pick = this.want && band === this.band ? (this.want === 'cascudo' ? [this.want] : [this.want, this.want]) : [all[0], all[1], all[2] || all[Math.floor(this.rng() * all.length)]];   // treino: dois do escolhido (o cascudo tem a pedra dele, então um)
      this.place(band, pick.map((id) => ({ id })), band === this.band);
    }
    const first = this.rng() < 0.5 ? 0 : 1;                                                  // um de cada lado, nunca empilhados
    for (let i = 0; i < BASE.prizes; i++) this.prizes.push({ x: (i + first) % 2 ? this.rnd(236, 312) : this.rnd(48, 124), y: 100 + (i + 0.15 + this.rng() * 0.7) * 850 / BASE.prizes, got: false });
  }
  /** Troca a isca: a linha sobe se estiver na água e quem gosta da nova vem para a frente. */
  setBait(id) {
    this.holding = false;
    if (!BAITS[id] || id === this.baitId) return;
    this.baitId = id; this.want = ''; for (const f of this.fish) { f.front = FISH[f.id].band === this.band; f.mood = 'swim'; }
    if (this.phase !== 'air') this.reel(); this.emit('bait', { id });
  }
  /** Recolhe a linha, rápido e macio. Encostar o dedo no meio pega a isca de volta. */
  reel() { this.dropCall(); if (this.phase !== 'air') this.phase = 'water'; this.reeling = true; this.reelV = 0; this.arrived = false; this.sinkV = 0; this.glide.x = this.glide.y = 0; this.holding = false; this.emit('reel'); }
  /** Solta o dedo sem nenhum efeito (o toque era de outra coisa). */
  drop() { this.push.x = this.push.y = this.push.m = 0; this.holding = false; this.glide.x = this.glide.y = 0; }

  // --- entradas: press/move/release em qualquer lugar; no azul cada toque é tap
  press() {
    if (this.state !== 'lake') return false;
    if (this.phase === 'bite') { this.holding = true; return this.tap(); }
    if (this.holding) return false;
    this.holding = true; this.reeling = false; this.glide.x = this.glide.y = 0; this.finger.x = this.finger.y = 0; this.travel = 0; this.sinkV = 0;
    this.target.x = this.bait.x; this.target.y = this.bait.y; this.push.x = this.push.y = this.push.m = 0;
    return false;
  }
  /** Deslocamento do dedo em u de tela. */
  move(dx, dy) {
    if (!this.holding || this.phase === 'bite') return;
    this.travel += Math.hypot(dx, dy); this.moveX = (this.moveX || 0) + dx; this.moveY = (this.moveY || 0) + dy;
    if (this.call && this.call.danger === 2) return;
    this.target.x += dx * BASE.gain; this.target.y += dy * BASE.gain; this.bound();
  }
  /** Joystick: para onde e quanto (-1 a 1 em cada eixo; no máximo 1 de comprimento). */
  stick(x, y) {
    if (!this.holding || this.phase === 'bite') return;
    const m = Math.hypot(x, y), k = m > 1 ? 1 / m : 1; this.push.x = x * k; this.push.y = y * k; this.push.m = Math.min(1, m); this.travel = Math.max(this.travel, this.push.m * 40);
  }
  release() {
    if (!this.holding) return;
    this.holding = false; this.push.x = this.push.y = this.push.m = 0;
    const c = this.call;
    if (c && c.danger > 0) { if (c.armed) { c.armed = false; this.stats.redOk++; this.stats.reactRed.push(+(this.time - c.warnAt).toFixed(3)); this.emit('letgo'); } this.glide.x = this.glide.y = 0; return; }
    this.tapped = this.travel < 10;
    if (this.phase === 'air' && this.tapped) { this.glide.y = BASE.tapDip; this.dip = true; return; }        // só encostou: a isca desce sozinha
    if (this.control === 'stick') return;                                                                  // o embalo dele já para macio
    const k = this.call ? 0.25 : 1, v = Math.hypot(this.finger.x, this.finger.y) * BASE.gain, m = v > BASE.glideMax ? BASE.glideMax / v : 1;
    this.glide.x = this.finger.x * BASE.gain * m * k; this.glide.y = this.finger.y * BASE.gain * m * k;
  }
  tap() {
    if (this.state !== 'lake' || this.phase !== 'bite') return false;
    const late = this.time - this.biteAt; this.stats.reactBite.push(+late.toFixed(3));
    this.state = 'hooked'; this.hooked = this.fish[this.call.i].id;
    const on = this.stats.dance > 0 ? this.call.on / Math.max(0.1, this.call.moving) : 0;
    this.clean = this.call.scares === 0 && on >= BASE.good; this.perfectHook = late <= this.d.perfect;
    this.emit('hooked', { id: this.hooked, perfect: this.perfectHook, clean: this.clean });
    return true;
  }
  /** A linha tem fim: perto dele a isca vai ficando pesada. */
  bound() {
    const t = this.target, m = BASE.margin, deep = BASE.line[this.band];
    t.x = clamp(t.x, m, 360 - m); t.y = clamp(t.y, -110, deep + 14);
  }

  // --- um passo
  step() {
    if (this.state !== 'lake') return;
    this.time += STEP;
    // velocidade do dedo, macia (para a escorregada ao soltar)
    const fx = (this.moveX || 0) / STEP, fy = (this.moveY || 0) / STEP; this.moveX = this.moveY = 0;
    this.finger.x = lerp(this.finger.x, fx, 0.32); this.finger.y = lerp(this.finger.y, fy, 0.32);
    if (this.holding) this.stats.held += STEP;
    if (this.control === 'stick') this.steer();
    this.moveBait();
    this.swimAll();
    if (this.phase === 'call') this.dance();
    else if (this.phase === 'bite') { this.phaseLeft -= STEP; if (this.phaseLeft <= 0) this.spit(); }
    else if (this.phase === 'water') this.notice();
    for (const p of this.prizes) if (!p.got && Math.hypot(p.x - this.bait.x, p.y - this.bait.y - 18) < BASE.prizeReach) { p.got = true; this.stats.prizes++; this.emit('prize', { x: p.x, y: p.y }); }
  }

  /** O empurrão do joystick vira velocidade da isca. Na dança, quem empurra mais ou menos para a patinha é ajudado a ficar no caminho. */
  steer() {
    const p = this.push, v = this.stickV, cfg = BASE.stick, c = this.call, on = this.holding && p.m > cfg.dead && this.phase !== 'bite' && !(c && c.danger === 2);
    let wx = 0, wy = 0;
    if (on) {
      const k = Math.pow((p.m - cfg.dead) / (1 - cfg.dead), cfg.curve), top = c ? clamp(FISH[c.id].pace * this.d.pace * cfg.call, cfg.callMin, cfg.callMax) : cfg.free, brake = !c ? 1 : c.danger === 1 ? cfg.warned : c.wait > 0 ? cfg.waiting : 1, speed = top * k * brake;
      wx = p.x / p.m * speed; wy = p.y / p.m * speed;
      if (c && c.lead <= 0) {
        const q = this.point(Math.min(c.total, c.s + 14), 'ka'), ex = q.x - this.target.x, ey = q.y - BASE.hang - this.target.y, d = Math.hypot(ex, ey);
        if (d > 1) {
          const cos = (wx * ex + wy * ey) / (speed * d || 1), help = this.d.assist * clamp((cos - 0.1) / 0.5, 0, 1), go = Math.min(speed, d * 7);
          wx = lerp(wx, ex / d * go, help); wy = lerp(wy, ey / d * go, help);
        }
      }
    }
    const k = 1 - Math.exp(-STEP / (on ? cfg.ease : cfg.stop)); v.x += (wx - v.x) * k; v.y += (wy - v.y) * k;
    if (Math.abs(v.x) + Math.abs(v.y) > 0.5 && !(c && c.danger === 2)) { this.target.x += v.x * STEP; this.target.y += v.y * STEP; this.bound(); } else if (!on) v.x = v.y = 0;
  }

  moveBait() {
    const b = this.bait, v = this.vel, t = this.target, g = this.glide, frozen = this.danger === 2 || this.phase === 'bite';
    if (this.reeling) {
      const left = t.y - BASE.rest.y; this.reelV = Math.min(BASE.reel, this.reelV + 5200 * STEP);
      t.y -= Math.min(left, clamp(left * 8, 40, this.reelV) * STEP); t.x = lerp(t.x, BASE.rest.x, 0.07);
      if (left < 1) { this.reeling = false; t.x = BASE.rest.x; t.y = BASE.rest.y; }
    } else if (!this.holding && !frozen) {
      t.x += g.x * STEP; t.y += g.y * STEP;
      const fade = Math.exp(-STEP / (this.dip ? 0.6 : BASE.glide)); g.x *= fade; g.y *= fade;
      if (this.phase === 'air' && t.y < -4 && Math.abs(g.y) < 40) { t.x = lerp(t.x, BASE.rest.x, 0.1); t.y = lerp(t.y, BASE.rest.y, 0.1); }
      // na água, antes de chegar na faixa, a isca desce pelo próprio peso
      const goal = this.tapped ? (this.box.top + this.box.bottom) / 2 - 30 : this.box.top + 70, fall = BASE.sink[this.band];
      if (this.phase === 'water' && !this.arrived && t.y < goal && g.y < fall) {
        this.sinkV = Math.min(fall, Math.max(this.sinkV, g.y) + BASE.sinkUp * STEP);
        t.y += (this.sinkV * clamp((goal - t.y) / (fall * 0.42), 0.1, 1) - Math.max(0, g.y)) * STEP;
      }
      if (this.phase === 'water' && !this.arrived && goal - t.y < 6 && Math.abs(g.y) < 60) this.arrived = true;
    } else this.dip = false;
    if (t.y >= this.box.top + 8) { if (this.holding) this.arrived = true; if (this.stats.bandAt === null) this.stats.bandAt = +this.time.toFixed(2); }
    if (this.phase === 'water' && this.arrived && t.y < this.box.top - 90) this.arrived = false;
    this.bound();
    b.px = b.x; b.py = b.y;
    const w = BASE.spring, ax = w * w * (t.x - b.x) - 2 * BASE.damp * w * v.x, ay = w * w * (t.y - b.y) - 2 * BASE.damp * w * v.y;
    v.x += ax * STEP; v.y += ay * STEP; b.x += v.x * STEP; b.y += v.y * STEP;
    if (b.py < 0 && b.y >= 0) { this.phase = this.phase === 'air' ? 'water' : this.phase; if (this.stats.wetAt === null) this.stats.wetAt = +this.time.toFixed(2); this.dip = false; if (g.y > 160) g.y = Math.min(g.y, 520); this.emit('plop', { x: b.x, v: v.y }); }
    else if (b.py >= 0 && b.y < 0) { if (this.phase === 'water') this.phase = 'air'; this.arrived = false; this.emit('out', { x: b.x }); }
    this.trail.push(b.x, b.y); if (this.trail.length > 120) this.trail.splice(0, 2);
  }
  /** Onde a isca estava há `seconds`. */
  past(seconds) { const n = this.trail.length / 2, i = Math.max(0, n - 1 - Math.round(seconds / STEP)) * 2; return { x: this.trail[i] ?? this.bait.x, y: this.trail[i + 1] ?? this.bait.y }; }

  /** Com fila (só no jogo): quem está longe da isca há um tempo vai embora pela borda e o próximo entra pelo outro lado. */
  turnover(f, i, dist) {
    if (f.mood === 'exit') {
      if (f.x > -76 && f.x < 436) return;
      const next = this.queues[this.band].shift(), side = f.away, n = this.add(next.id, side < 0 ? 430 : -70, f.hy, true); this.fish.pop();
      n.hx = f.hx; n.plan = next.plan ?? -1; n.keep = !!next.keep; n.stay = this.rnd(14, 24); n.mood = 'enter'; n.face = side < 0 ? -1 : 1;
      this.fish[i] = n; this.emit('enter', { i, id: n.id }); return;
    }
    if (f.keep || f.rock || !this.queues[this.band].length || this.call || f.mood !== 'swim' || dist < 200) return;
    f.stay -= STEP;
    if (f.stay <= 0 && !this.fish.some((o) => o.mood === 'exit' || o.mood === 'enter')) { f.mood = 'exit'; f.away = f.x < 180 ? -1 : 1; }
  }

  // --- peixes nadando e reagindo
  swimAll() {
    const b = this.bait, fast = Math.hypot(this.vel.x, this.vel.y), c = this.call;
    this.fish.forEach((f, i) => {
      const def = FISH[f.id], wet = b.y > 0; f.px = f.x; f.py = f.y;
      f.moodLeft = Math.max(0, f.moodLeft - STEP); f.rest = Math.max(0, f.rest - STEP); f.dodgeRest = Math.max(0, f.dodgeRest - STEP);
      let gx = 0, gy = 0, speed = def.cruise * (f.front ? 1 : 0.7), pull = 2.4, faceTo = 0;
      const dx = b.x - f.x, dy = b.y + 14 - f.y, dist = Math.hypot(dx, dy);
      if (c && c.i === i) {
        // o que está dançando vem atrás da isca, cada vez mais perto
        const s = Math.sign(f.x - b.x) || 1, gap = lerp(88, 66, c.s / c.total), close = Math.hypot(b.x - f.x, b.y + 14 - f.y) < 46;
        if (!close) c.tail = Math.min(c.s - gap, c.tail + 420 * STEP); if (c.tail < c.s - gap - 60) c.tail = c.s - gap - 60;            // arco percorrido por ele: faz a mesma dança, um pouco atrás
        const p = c.tail > 0 ? this.point(c.tail, 'kt') : { x: c.pts[0].x - c.back.x * Math.min(0, c.tail), y: c.pts[0].y - c.back.y * Math.min(0, c.tail) };
        if (f.mood === 'scared') { gx = s * 320; gy = 30; speed = 320; pull = 9; if (f.moodLeft <= 0) f.mood = 'dance'; }
        else if (this.phase === 'bite') { gx = (b.x + s * 6 - f.x) * 9; gy = (b.y + 14 - f.y) * 9; speed = 420; pull = 14; faceTo = -s; }
        else { gx = (p.x - f.x) * 6; gy = (p.y - f.y) * 6; speed = 380; pull = 9; faceTo = Math.abs(b.x - f.x) > 10 ? Math.sign(b.x - f.x) : 0; if (c.danger === 2) { gx = gy = 0; pull = 12; } }
      } else if (f.mood === 'exit') { gx = f.away * 150; speed = 150; pull = 4; }
      else if (f.mood === 'enter') { gx = (f.hx - f.x) * 3; gy = (f.hy - f.y) * 2; speed = 130; pull = 5; if (Math.abs(f.hx - f.x) < 24) f.mood = 'swim'; }
      else if (f.front && wet && f.mood !== 'dodge' && fast > BASE.dodgeSpeed && dist < BASE.dodge && f.dodgeRest <= 0) {
        f.mood = 'dodge'; f.moodLeft = 0.36; f.dodgeRest = 1.4; f.away = Math.atan2(-dy, -dx); this.stats.dodges++; this.emit('dodge', { i });
      } else if (f.mood === 'dodge') {
        gx = Math.cos(f.away) * 250; gy = Math.sin(f.away) * 150; speed = 250; pull = 10;
        if (f.moodLeft <= 0) { if (this.rng() < 0.4) { f.mood = 'stare'; f.moodLeft = 0.8; this.emit('stare', { i }); } else f.mood = 'swim'; }
      } else if (f.mood === 'stare') { gx = gy = 0; pull = 8; if (f.moodLeft <= 0) f.mood = 'swim'; }
      else if (f.mood === 'leave') { gx = f.away * 210; gy = -20; speed = 210; pull = 4; if (f.moodLeft <= 0) f.mood = 'swim'; }
      else if (f.front && wet && dist < BASE.see && !c && f.rest <= 0) {
        // curioso: vira para a isca e chega mais perto, com respeito
        if (f.mood !== 'look') { f.mood = 'look'; this.emit('look', { i }); }
        const s = Math.sign(f.x - b.x) || 1; gx = (b.x + s * 82 - f.x) * 0.9; gy = (b.y + 14 - f.y) * 0.9; speed = def.cruise * 1.5; faceTo = Math.sign(dx);
      } else {
        if (f.mood === 'look') f.mood = 'swim';
        f.next -= STEP;
        if (f.next <= 0 || Math.hypot(f.tx - f.x, f.ty - f.y) < 14) {
          f.next = this.rnd(3, 6.5); const near = f.rock ? 46 : 130;
          f.tx = clamp(f.hx + this.rnd(-near, near) * (f.front ? 1 : 1.2), 46, 314); f.ty = f.hy + this.rnd(-26, 26);
          if (!f.rock && Math.abs(f.tx - f.x) < 60) f.tx = clamp(f.x + (f.x < 180 ? 1 : -1) * 120, 46, 314);
        }
        const tx = f.tx - f.x, ty = f.ty - f.y, l = Math.max(1, Math.hypot(tx, ty)), w = this.time + f.seed;
        if (def.swim === 'dart') { const b2 = Math.max(0, Math.sin(w * 2.6)); speed *= 0.45 + 1.7 * b2 * b2 * b2; pull = 5; }        // arranca e desliza
        else if (def.swim === 'lurk') { speed *= f.next > 2.4 ? 0.14 : 2.2; pull = f.next > 2.4 ? 2 : 6; }                           // fica de tocaia e dispara
        gx = tx / l * speed; gy = ty / l * speed * 0.7;
        if (def.swim === 'snake') gy += Math.cos(w * 2.1) * 26; else if (def.swim === 'weave') gy += Math.cos(w * 1.1) * 10;
        if (f.front && c) {                                                                  // abre espaço: ninguém fica em cima do caminho
          let near = 1e9, px = 0, py = 0; for (let k = 0; k < c.pts.length; k += 6) { const q = Math.hypot(c.pts[k].x - f.x, (c.pts[k].y - f.y) * 1.3); if (q < near) { near = q; px = c.pts[k].x; py = c.pts[k].y; } }
          if (near < 92) { const l2 = Math.max(12, Math.hypot(f.x - px, f.y - py)), out = f.y < (this.box.top + this.box.bottom) / 2 ? -1 : 1; gx += (f.x - px) / l2 * 80; gy += (f.y - py) / l2 * 70 + out * 40; speed = 120; pull = 4; }
        }
      }
      if (f.front && !(c && c.i === i)) for (const o of this.fish) if (o !== f && o.front) { const ox = f.x - o.x, oy = f.y - o.y, d = Math.hypot(ox, oy); if (d < BASE.apart && d > 0.01) { gx += ox / d * (BASE.apart - d) * 1.4; gy += oy / d * (BASE.apart - d) * 1.4; } }
      const l = Math.hypot(gx, gy), m = l > speed ? speed / l : 1, k = 1 - Math.exp(-pull * STEP);
      f.vx += (gx * m - f.vx) * k; f.vy += (gy * m - f.vy) * k;
      f.x += f.vx * STEP; f.y += f.vy * STEP;
      if (f.mood !== 'leave' && f.mood !== 'exit' && f.mood !== 'enter') f.x = clamp(f.x, 30, 330);
      const bandOf = BASE.bands[def.band]; f.y = clamp(f.y, bandOf[0] - 10, bandOf[1] + 14);
      const want = faceTo || (Math.abs(f.vx) > 7 ? Math.sign(f.vx) : 0);
      if (want && want !== f.face) { f.turn = (f.turn || 0) + STEP; if (f.turn > 0.09) { f.face = want; f.turn = 0; } } else f.turn = 0;
      if (f.front && (this.queues[this.band].length || f.mood === 'exit')) this.turnover(f, i, dist);
    });
  }
  /** Tocar num peixe (sem arrastar): ele vira e encara. */
  poke(x, y) {
    let best = -1, d0 = 52; this.fish.forEach((f, i) => { const d = Math.hypot(f.x - x, f.y - y); if (f.front && d < d0) { d0 = d; best = i; } });
    if (best < 0 || this.call && this.call.i === best) return false;
    const f = this.fish[best]; f.mood = 'stare'; f.moodLeft = 1.0; this.emit('stare', { i: best }); return true;
  }
  /** Quem está perto da isca com calma começa a dançar. */
  notice() {
    this.restCall = Math.max(0, this.restCall - STEP);
    const b = this.bait; if (this.restCall > 0 || this.reeling || b.y < this.box.top - 40 || Math.hypot(this.vel.x, this.vel.y) > BASE.nearSpeed) { this.nearFor = 0; return; }
    let best = -1, d0 = BASE.near;
    this.fish.forEach((f, i) => { if (!f.front || f.rest > 0 || f.mood === 'dodge' || f.mood === 'leave' || f.mood === 'exit' || f.mood === 'enter') return; const d = Math.hypot(f.x - b.x, f.y - b.y - 14); if (d < d0) { d0 = d; best = i; } });
    if (best < 0) { this.nearFor = 0; return; }
    if (best !== this.nearId) { this.nearId = best; this.nearFor = 0; }
    this.nearFor += STEP;
    if (this.nearFor >= BASE.nearTime) this.begin(best);
  }

  // --- a dança
  begin(i) {
    const f = this.fish[i], def = FISH[f.id], start = { x: clamp(this.bait.x, 30, 330), y: this.bait.y + BASE.hang }, path = dancePath(f.id, start, this.box, f.rock, f);
    const stare = def.stare.concat(this.d.stares >= 0.5 ? (def.stare.length ? [0.25] : [0.5]) : []).sort((a, b) => a - b).map((k) => k * path.total);
    this.call = Object.assign(path, { i, id: f.id, dance: def.dance, s: 0, paw: { ...path.pts[0], px: path.pts[0].x, py: path.pts[0].y }, wait: 0, waitDur: 0, lead: BASE.lead, danger: 0, phaseLeft: 0, phaseDur: 0, age: 0, warnAt: -9, armed: false, redHold: 0, onNow: false, on: 0, moving: 0, far: 0, idle: 0, scares: 0, stare, tail: -88 });
    const a = this.point(0), b = this.point(Math.min(36, path.total)), l = Math.max(1, Math.hypot(b.x - a.x, b.y - a.y)); this.call.back = { x: (a.x - b.x) / l, y: (a.y - b.y) / l * 0.6 }; this.call.k = 1;
    f.mood = 'dance'; f.moodLeft = 0; this.phase = 'call'; this.nearFor = 0; this.stats.calls++; if (this.stats.callAt === null) this.stats.callAt = +this.time.toFixed(2);
    this.emit('call', { i, id: f.id });
  }
  /** Ponto do caminho a `s` u do começo. */
  point(s, mark = 'k') {
    const c = this.call; let i = c[mark] || 1; if (c.len[i - 1] > s) i = 1;
    while (i < c.len.length - 1 && c.len[i] < s) i++;
    c[mark] = i; const a = c.len[i - 1], b = c.len[i], k = b > a ? clamp((s - a) / (b - a), 0, 1) : 0;
    return { x: lerp(c.pts[i - 1].x, c.pts[i].x, k), y: lerp(c.pts[i - 1].y, c.pts[i].y, k) };
  }
  dance() {
    const c = this.call, f = this.fish[c.i], tol = BASE.tolerance * this.d.tolerance, dist = Math.hypot(this.bait.x - c.paw.x, this.bait.y + BASE.hang - c.paw.y);
    c.age += STEP; c.paw.px = c.paw.x; c.paw.py = c.paw.y;
    if (c.danger > 0) {
      c.phaseLeft -= STEP;
      if (c.danger === 2 && this.holding) { c.redHold += STEP; if (c.redHold > BASE.redTolerance) { this.scare(); return; } }
      if (c.phaseLeft <= 0) {
        if (c.danger === 1) { c.danger = 2; c.age = 0; c.redHold = 0; c.phaseDur = c.phaseLeft = this.rnd(BASE.look[0], BASE.look[1]); this.emit('red'); }
        else { c.danger = 0; c.armed = false; this.emit('safe'); }
      }
      return;
    }
    if (f.mood === 'scared') return;
    c.onNow = dist < tol; c.nearNow = dist < tol * BASE.slowAt;
    if (c.lead > 0) { c.lead -= STEP; return; }                                                // o caminho aparece antes de a patinha andar
    this.stats.dance += STEP; if (c.nearNow) this.stats.on += STEP;
    if (c.wait > 0) { if (c.onNow) c.wait -= STEP; if (c.wait <= 0) this.emit('go'); }
    else {
      c.moving += STEP; if (c.nearNow) c.on += STEP;
      const k = c.onNow ? 1 : c.nearNow ? 0.4 : 0, before = c.s;
      c.s = Math.min(c.total, c.s + FISH[c.id].pace * this.d.pace * k * STEP);
      const stop = c.stops[0]; if (stop && c.s >= stop.at) { c.stops.shift(); c.s = Math.max(before, stop.at); c.wait = c.waitDur = stop.wait; this.emit('wait'); }
      if (c.stare.length && c.s >= c.stare[0]) { c.stare.shift(); c.danger = 1; c.warnAt = this.time; c.armed = this.holding; c.phaseDur = c.phaseLeft = BASE.warn * this.d.warn; this.emit('warn'); }
      const p = this.point(c.s); c.paw.x = p.x; c.paw.y = p.y;
      if (c.s >= c.total) { this.phase = 'bite'; this.biteAt = this.time; this.phaseDur = this.phaseLeft = BASE.bite * this.d.bite; this.holding = false; this.glide.x = this.glide.y = 0; this.emit('bite', { i: c.i, id: c.id }); return; }
    }
    // foi embora ou esqueceu dele
    c.far = dist > BASE.lostAt * this.d.lost ? c.far + STEP : 0; c.idle = this.holding ? 0 : c.idle + STEP;
    if (c.far > BASE.lostTime * this.d.lost || c.idle > BASE.idleTime) this.lose('far');
  }
  scare() {
    const c = this.call, f = this.fish[c.i]; c.scares++; this.stats.scares++; this.stats.redLate++; c.armed = false; c.danger = 0;
    this.holding = false; this.target.x = this.bait.x; this.target.y = this.bait.y;
    if (c.scares >= BASE.patience) { this.emit('scare', { i: c.i, gone: true }); this.lose('scare'); return; }
    f.mood = 'scared'; f.moodLeft = 0.5; c.s = Math.max(0, c.s - c.total * BASE.back); const p = this.point(c.s); c.paw.x = p.x; c.paw.y = p.y; this.emit('scare', { i: c.i });
  }
  spit() { this.stats.spat++; this.emit('spit', { i: this.call.i }); this.lose('spit'); }
  dropCall() { if (this.call) { const f = this.fish[this.call.i]; if (f && f.mood === 'dance') f.mood = 'swim'; } this.call = null; }
  lose(why) {
    const c = this.call, f = this.fish[c.i]; this.stats.lost++;
    if (why === 'scare') { f.mood = 'leave'; f.away = f.x < 180 ? -1 : 1; f.moodLeft = 0.9; f.rest = 5; } else { f.mood = 'swim'; f.rest = why === 'spit' ? 1.6 : 1.2; }
    this.call = null; this.phase = 'water'; this.restCall = BASE.again; this.emit('lost', { why, i: c.i });
  }

  report() {
    const s = this.stats;
    return { kind: 'lake', v: 2, control: this.control, help: this.help, bait: this.baitId, fish: this.hooked || (this.call && this.call.id) || this.want || '', diff: this.diff, seed: this.seed, hooked: this.state === 'hooked', seconds: +this.time.toFixed(1),
      wetAt: s.wetAt, bandAt: s.bandAt, callAt: s.callAt, calls: s.calls, lost: s.lost, scares: s.scares, redOk: s.redOk, redLate: s.redLate, reactRed: s.reactRed, reactBite: s.reactBite, spat: s.spat,
      on: s.dance > 0 ? +(s.on / s.dance).toFixed(2) : 0, dance: +s.dance.toFixed(1), prizes: s.prizes, clean: !!this.clean, perfectHook: !!this.perfectHook };
  }
}

// ---------------------------------------------------------------- só enfeite, mas é o que faz parecer fluido: a linha e a câmera

/** Linha de pesca: corda de Verlet da ponta da vara até a argola da isca. No ar cai; na água fica leve e atrasa. */
class Rope {
  constructor(n = 18) { this.p = Array.from({ length: n }, () => ({ x: 170, y: -100, ox: 170, oy: -100 })); this.fresh = true; }
  reset(tip, end) { const n = this.p.length - 1; this.p.forEach((q, i) => { q.x = q.ox = lerp(tip.x, end.x, i / n); q.y = q.oy = lerp(tip.y, end.y, i / n); }); this.fresh = false; }
  step(tip, end, slack = 1.035) {
    if (this.fresh) this.reset(tip, end);
    const p = this.p, n = p.length - 1, seg = Math.hypot(end.x - tip.x, end.y - tip.y) * slack / n + 0.4;
    for (let i = 1; i < n; i++) {
      const q = p[i], wet = q.y > 0, drag = wet ? 0.9 : 0.985, vx = (q.x - q.ox) * drag, vy = (q.y - q.oy) * drag;
      q.ox = q.x; q.oy = q.y; q.x += vx; q.y += vy + (wet ? 40 : 900) * STEP * STEP;
    }
    for (let k = 0; k < 14; k++) {
      p[0].x = tip.x; p[0].y = tip.y; p[n].x = end.x; p[n].y = end.y;
      for (let i = 0; i < n; i++) {
        const a = p[i], b = p[i + 1], dx = b.x - a.x, dy = b.y - a.y, d = Math.max(0.01, Math.hypot(dx, dy)); if (d <= seg) continue;
        const e = (d - seg) / d, wa = i === 0 ? 0 : i + 1 === n ? 1 : 0.5, wb = i + 1 === n ? 0 : i === 0 ? 1 : 0.5;
        a.x += dx * e * wa; a.y += dy * e * wa; b.x -= dx * e * wb; b.y -= dy * e * wb;
      }
    }
    p[0].x = tip.x; p[0].y = tip.y; p[n].x = end.x; p[n].y = end.y;
  }
}

/** Câmera na altura da isca. `y` = quantos u do mundo já subiram. `surface` = linha d'água na tela com a câmera em 0. `at` = altura da isca na tela (0 a 1). */
class Camera {
  constructor() { this.y = 0; this.py = 0; this.v = 0; }
  goal(bait, vel, H, surface, at) { return clamp(bait.y + clamp(vel.y * 0.14, -70, 90) + surface - H * at, 0, Math.max(0, BASE.floor - (H - surface))); }
  step(bait, vel, H, surface, at = 0.43) {
    this.py = this.y; const w = 7.5, g = this.goal(bait, vel, H, surface, at);
    this.v += (w * w * (g - this.y) - 2 * w * this.v) * STEP; this.y += this.v * STEP;
    const top = bait.y + surface - (H - 164), low = bait.y + surface - 120;      // a isca nunca sai da tela, por mais rápido que vá
    if (this.y < top) { this.y = top; this.v = Math.max(this.v, vel.y); } if (this.y > low && low > 0) { this.y = low; this.v = Math.min(this.v, vel.y); }
    this.y = Math.max(0, this.y);
  }
}

const api = { Lake, FISH, BAITS, BASE, DIFF, STEP, FLAT, Rope, Camera, dancePath, danceShape, diffOf };
if (typeof module !== 'undefined' && module.exports) module.exports = api;
if (typeof self !== 'undefined') self.Lago = api;
}
