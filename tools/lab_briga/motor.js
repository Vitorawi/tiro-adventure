'use strict';
// Laboratório da briga da pesca: o motor. Puro, passo fixo de 1/60 s, sorteio com semente (mulberry32).
// Regra: dourada = siga a patinha (enche o anel azul); azul = toque rápido; vermelha = tire o dedo.
// Coordenadas em u (360 = largura da tela), origem no centro do quadro da patinha, y para baixo.
// A tela (tela.js) só lê o estado, chama press/move/release/tapDog e consome `events`.
{
const STEP = 1 / 60, HELPS = typeof require !== 'undefined' ? require('./ajudas.js') : self.Ajudas;

// ---------------------------------------------------------------- números comuns

const BASE = {
  // a região: até onde a patinha anda (centro dela), para os lados e para cima e para baixo
  region: { x: 118, y: 58 },
  radius: 37, radiusOut: 45, gold: 16, goldOut: 21, goldMult: 1.6,
  ringX: 130, ringY: 96, pawX: 118,
  offGrace: 0.15, offHeat: 0.75, offFlee: 0.6, offDrain: 0.5,
  freeGrace: 0.75, freeFlee: 0.8, freeDrain: 0.4,
  coolOn: 0.05, coolGold: 0.12, coolFree: 0.3,
  // o vermelho avisa com tempo de gente (reação medida no celular: 0,6 s) e errar uma vez não tira um nó inteiro
  warn: 0.62, furyWarn: 0.68, red: [0.7, 1.1], redTolerance: 0.2, redHeat: 1.5, redTouch: 0.2, rest: 0.25,
  letGoPower: 0.2, letGoTire: 0.12, fullPower: 0.15, goldPower: 0.05,
  // azul: vale quantos toques couberem no tempo, sem limite (o Vitor batia no 10 e o seguinte caía no vermelho).
  // Cada toque puxa `pull` de um pedaço; depois de `many` toques, um pouco menos. Riscar o dedo também vale.
  // O tempo só corre depois do 1º toque. Acabou: `cheer` segundos neutros antes do aviso.
  taps: { seconds: 2.6, pull: 0.36, many: 14, less: 0.2, stroke: 46, wait: 0.9, bite: 0.1, cheer: 0.45, good: 14 },
  power: { seconds: 2.0, pumps: 2, slow: 0.35 },
  prize: { wait: [1.2, 2.4], speed: 52, reach: 34, from: 108, to: -96, chance: 0.75 },
  stageRound: 0.35, redSpan: [0.35, 0.7],
  // por rodada (1ª, 2ª, 3ª): a linha perdoa mais no começo e o aviso do vermelho encurta
  stageHeat: [0.7, 1, 1.2], stageWarn: [1, 0.92, 0.85],
  snapHeat: 0.25, snapGrace: 0.9, lineMax: 1.5, farSeconds: 8, maxSeconds: 120, knots: 3,
};

const DIFF = {
  calmo: { speed: 0.8, heat: 0.75, warn: 1.25, breath: 0.9, radius: 1.1, pull: 1.2 },
  normal: { speed: 1.07, heat: 1.1, warn: 1, breath: 1, radius: 1, pull: 1 },
  bravo: { speed: 1.25, heat: 1.25, warn: 0.88, breath: 1.08, radius: 0.94, pull: 0.9 },
};

/** Dificuldade por nome ou por número: 0 = calmo, 1 = normal, 2 = bravo (o jogo manda o número do nível). */
function diffOf(v) {
  if (typeof v === 'string') return DIFF[v];
  const all = [DIFF.calmo, DIFF.normal, DIFF.bravo], i = v < 1 ? 0 : 1, k = Math.min(1, Math.max(0, v - i)), out = {};
  for (const key of Object.keys(DIFF.normal)) out[key] = all[i][key] + (all[i + 1][key] - all[i][key]) * k;
  return out;
}

// ---------------------------------------------------------------- os peixes: jeito, rodadas e puxões
// Uma rodada pode ter jeito próprio (`trick`). `extra`: só no jogo (o laboratório mostra só os outros).

const FISH = {
  lambari: {
    name: 'Lambari', nick: 'o apressadinho', style: 'Pulinhos', trick: 'hops', pumps: 5, heat: 0.62,
    rounds: [{ breath: 4.2 }, { breath: 5.4, use: [0, 1, 2, 3, 4], stay: [0.32, 0.55], crouch: 0.26, hop: 0.3, chain: [2, 3], chainStay: 0.11 }],
  },
  tilapia: {
    name: 'Tilápia', nick: 'a professora', style: 'Vai e vem', trick: 'sweep', pumps: 5, heat: 0.72,
    rounds: [{ breath: 4.6 }, { breath: 5.8, speed: 206, accel: 1200, flip: 0.55, stop: 0.25, wave: 20 }],
  },
  carpa: {
    name: 'Carpa', nick: 'a sábia', style: 'Some no lodo', trick: 'mud', pumps: 5, heat: 0.85,
    rounds: [{ breath: 4.6 }, { breath: 5.4, clouds: [[-62, 50], [62, 50]], speed: 158 }, { breath: 5.8, clouds: [[-58, 58], [58, 58]], speed: 184, accel: 1000, flip: 0.45, clouddrift: 16 }],
  },
  pacu: {
    name: 'Pacu', nick: 'o saltitante', style: 'Salta: solte e encoste', trick: 'leap', pumps: 5, heat: 1.25,
    rounds: [{ breath: 3.2 }, { breath: 3.6, twice: 0.6, fly: 0.6, crouch: 0.54, sway: 58, swaySpeed: 0.62, wave: 18 }, { breath: 4.0, twice: 0.75, calm: [0.65, 1.05], fly: 0.52, crouch: 0.5, sway: 70, swaySpeed: 0.76, wave: 24 }],
  },
  tambaqui: {
    name: 'Tambaqui', nick: 'o fortão', style: 'Cabo de guerra', trick: 'tug', pumps: 5, heat: 1.5,
    rounds: [{ breath: 2.0 }, { breath: 2.3, goals: [-54, 54], force: [155, 250] }, { breath: 2.6, goals: [-72, 0, 72], goalRadius: 24, force: [180, 295], drift: 20, reds: 1 }],
  },
  cascudo: {
    name: 'Cascudo', nick: 'o teimoso', style: 'Gruda: sacuda', trick: 'stuck', pumps: 5, heat: 1.5,
    rounds: [{ shakes: 8 }, { shakes: 13, limit: 2.0 }, { shakes: 11, sticks: 3, limit: 1.6, reds: 1 }],
  },
  traira: {
    name: 'Traíra', nick: 'a malandra', style: 'Mente: o "?" é ao contrário', trick: 'fake', pumps: 5, heat: 1.1,
    rounds: [{ breath: 4.4 }, { breath: 5.0, fake: 0.6, crouch: 0.46, stay: [0.3, 0.55], hop: 0.33 }, { breath: 5.4, fake: 0.6, crouch: 0.38, stay: [0.2, 0.38], hop: 0.29, reds: 1 }],
  },
  pintado: {
    name: 'Pintado', nick: 'o silencioso', style: 'Roda', trick: 'orbit', pumps: 5, heat: 0.9,
    rounds: [{ breath: 4.8 }, { breath: 5.4, tps: 0.34, turns: [0.6, 1.0], reds: 1 }, { breath: 5.8, tps: 0.42, turns: [0.6, 1.0], brake: 0.28, wobble: [0.5, 1.08, 2.0], reds: 1 }],
  },
  poraque: {
    name: 'Poraquê', nick: 'o elétrico', style: 'Conta e dá choque', trick: 'shock', pumps: 5, heat: 1.3,
    rounds: [{ breath: 4.0 }, { breath: 4.8, beats: [2, 3], beat: 0.42, twice: 0.4, speed: 148, accel: 760, wave: 20 }, { breath: 5.4, beats: [2, 4], beat: 0.36, twice: 0.6, calm: [0.7, 1.1], speed: 184, accel: 1000, flip: 0.45, wave: 24 }],
  },
  barrigudinho: {
    name: 'Barrigudinho', nick: 'o comilão', style: 'Rebola', trick: 'sweep', pumps: 4, heat: 0.6, extra: true,
    rounds: [{ breath: 3.8, ends: 70, speed: 104, wave: 20 }, { breath: 5.0, ends: 96, speed: 168, accel: 1200, wave: 30, flip: 0.45 }],
  },
  cara: {
    name: 'Cará', nick: 'o tímido', style: 'Se esconde nas plantas', trick: 'mud', pumps: 5, heat: 0.8, extra: true,
    rounds: [{ breath: 4.4, clouds: [[-74, 42]], speed: 116 }, { breath: 5.8, clouds: [[-68, 50], [68, 50]], speed: 178, accel: 900, stop: 0.35, stopAt: [56, 84], wave: 24 }],
  },
  piau: {
    name: 'Piau', nick: 'o dentucinho', style: 'Pulinhos miúdos', trick: 'hops', pumps: 5, heat: 0.7, extra: true,
    rounds: [{ breath: 4.4, use: [1, 2, 3], stay: [0.4, 0.65], hop: 0.28, height: 24 }, { breath: 5.0, use: [0, 1, 2, 3, 4], stay: [0.42, 0.7], crouch: 0.28, hop: 0.29, height: 24, chain: [1, 3], chainStay: 0.13 }],
  },
  mandi: {
    name: 'Mandi', nick: 'o chorão', style: 'Para e chora', trick: 'sweep', pumps: 5, heat: 0.8, extra: true,
    rounds: [{ breath: 5.0, stop: 0.75, stopRest: [0.8, 1.2], cry: 1.5, speed: 150 }, { breath: 6.2, stop: 0.6, flip: 0.3, stopRest: [0.6, 1.0], cry: 1.5, speed: 212, accel: 1300, wave: 18 }],
  },
  golden: {
    name: 'Peixe Dourado', nick: 'a lenda da vovó', style: 'Faz de tudo um pouco', trick: 'hops', pumps: 5, heat: 0.7, extra: true,
    rounds: [{ breath: 4.8, use: [0, 1, 2, 3, 4], stay: [0.42, 0.7], chain: [1, 2] }, { trick: 'orbit', breath: 5.6, tps: 0.36, turns: [0.6, 1.1] }, { trick: 'leap', breath: 4.0, calm: [0.7, 1.1], twice: 0.6, fly: 0.58, crouch: 0.54, sway: 58, swaySpeed: 0.62 }],
  },
  curimbata: {
    name: 'Curimbatá', nick: 'o faxineiro', style: 'Levanta poeira', trick: 'mud', pumps: 5, heat: 0.9, extra: true,
    rounds: [{ breath: 4.6, clouds: [[0, 52]], clouddrift: 44, speed: 126 }, { breath: 5.4, clouds: [[-60, 48], [60, 48]], clouddrift: 34, speed: 162 }, { breath: 5.6, clouds: [[-60, 52], [60, 52]], clouddrift: 38, speed: 176, accel: 1000, flip: 0.35 }],
  },
  matrinxa: {
    name: 'Matrinxã', nick: 'a exibida', style: 'Corre e salta', trick: 'leap', pumps: 5, heat: 1.2, extra: true,
    rounds: [{ breath: 3.4, sway: 66, swaySpeed: 0.56 }, { breath: 3.9, sway: 84, swaySpeed: 0.6, fly: 0.58, wave: 20 }, { breath: 4.3, sway: 92, swaySpeed: 0.68, calm: [0.7, 1.15], twice: 0.4, fly: 0.52, crouch: 0.54, wave: 24 }],
  },
  tucunare: {
    name: 'Tucunaré', nick: 'o craque', style: 'Dribla e salta', trick: 'sweep', pumps: 5, heat: 1.05, extra: true,
    rounds: [{ breath: 4.6, speed: 186, accel: 1200, flip: 0.3 }, { trick: 'leap', breath: 3.8, twice: 0.7, fly: 0.56, crouch: 0.52, sway: 64, swaySpeed: 0.66, wave: 20 }, { breath: 5.0, speed: 206, accel: 1400, flip: 0.45, stop: 0.2, wave: 20, reds: 1 }],
  },
  aruana: {
    name: 'Aruanã', nick: 'a bailarina', style: 'Salta e rodopia', trick: 'leap', pumps: 5, heat: 1.1, extra: true,
    rounds: [{ breath: 3.4, height: 96, fly: 0.78, crouch: 0.62 }, { trick: 'orbit', breath: 5.4, tps: 0.36, turns: [0.8, 1.3] }, { breath: 4.0, height: 94, fly: 0.68, twice: 0.75, calm: [0.7, 1.1], sway: 64, swaySpeed: 0.7, wave: 22 }],
  },
  pirarara: {
    name: 'Pirarara', nick: 'a roncadora', style: 'Cochila e dispara', trick: 'tug', pumps: 5, heat: 1.5, extra: true,
    rounds: [{ breath: 2.2, nap: true, weak: 1.0, strong: 0.8, force: [24, 215] }, { breath: 2.5, nap: true, weak: 0.9, strong: 0.85, force: [24, 275], goals: [-54, 54] }, { breath: 2.5, nap: true, weak: 0.85, strong: 0.85, force: [30, 285], goals: [-64, 0, 64], goalRadius: 26, drift: 12, reds: 1 }],
  },
  legend_barriguda: {
    name: 'Dona Barriguda', nick: 'a rainha da lagoa', style: 'Força e lodo', trick: 'tug', pumps: 6, heat: 1.25, extra: true, legend: true,
    rounds: [{ breath: 2.5, goals: [-54, 54], force: [160, 260] }, { trick: 'mud', breath: 5.8, clouds: [[-58, 58], [58, 58]], speed: 182, accel: 1000, flip: 0.45, clouddrift: 18 }, { breath: 2.9, goals: [-72, 0, 72], goalRadius: 25, force: [180, 300], drift: 24, reds: 1 }],
  },
  legend_relampago: {
    name: 'Relâmpago', nick: 'piscou, perdeu', style: 'Dribla, salta e dá choque', trick: 'sweep', pumps: 6, heat: 1.05, extra: true, legend: true,
    rounds: [{ breath: 5.2, speed: 206, accel: 1400, flip: 0.5, stop: 0.2, wave: 18 }, { trick: 'leap', breath: 4.0, twice: 0.8, fly: 0.52, crouch: 0.5, sway: 72, swaySpeed: 0.76, wave: 24 }, { trick: 'shock', breath: 5.6, beats: [2, 4], beat: 0.36, twice: 0.6, calm: [0.7, 1.1], speed: 206, accel: 1200, flip: 0.45, wave: 24 }],
  },
  legend_vovo: {
    name: 'Vovô do Fundo', nick: 'o mais velho', style: 'Roda, cochila e some no escuro', trick: 'orbit', pumps: 6, heat: 1.05, extra: true, legend: true,
    rounds: [{ breath: 5.8, tps: 0.4, turns: [0.6, 1.0], brake: 0.28, wobble: [0.55, 1.08, 2.2] }, { trick: 'tug', breath: 2.7, nap: true, weak: 0.9, strong: 0.85, force: [26, 285], goals: [-58, 58] }, { trick: 'fake', breath: 5.6, fake: 0.6, crouch: 0.4, stay: [0.22, 0.4], hop: 0.3, dark: true, reds: 1 }],
  },
};

// ---------------------------------------------------------------- utilidades

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
const smooth = (k) => k * k * (3 - 2 * k);
const toward = (v, goal, step) => (v < goal ? Math.min(goal, v + step) : Math.max(goal, v - step));
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
function pointToward(p, goal, step) {
  const dx = goal.x - p.x, dy = goal.y - p.y, d = Math.hypot(dx, dy);
  if (d <= step || d === 0) { p.x = goal.x; p.y = goal.y; } else { p.x += dx / d * step; p.y += dy / d * step; }
}
function mulberry(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// ---------------------------------------------------------------- os jeitos
// Cada jeito tem `def` (números, com a rodada por cima), `begin(d)`, `step(d, dt, s)` (s = velocidade) e `calm(d)`
// (momento bom para o vermelho do meio). Ele move `d.paw` e pode ligar: `d.attached` (a argola vai presa na patinha),
// `d.good/d.gold` próprios, `d.tDanger` (0 nada, 1 aviso, 2 vermelho), `d.ghosts`, `d.clouds/d.hidden`, `d.charge`.

const TRICKS = {

  // Lambari: pula entre três lugares e mostra para onde vai; depois cinco lugares e pula-pula de 2 ou 3 seguidos.
  hops: {
    def: { spots: [[-112, 16], [-56, -44], [0, 16], [56, -44], [112, 16]], use: [0, 2, 4], reach: 116, stay: [0.55, 0.85], crouch: 0.28, hop: 0.36, height: 40, chain: [1, 1], chainStay: 0.12, reds: 0 },
    begin(d) { const [x, y] = d.t.spots[2]; d.m = { mode: 'stay', spot: 2, clock: 0, dur: d.rnd(d.t.stay), next: [], first: true, x0: x, y0: y, x1: x, y1: y, len: 1 }; d.places = d.t.use.map((i) => ({ x: d.t.spots[i][0], y: d.t.spots[i][1] })); },
    pick(d, at) {
      const t = d.t, near = t.use.filter((i) => i !== at && Math.abs(t.spots[i][0] - t.spots[at][0]) <= t.reach);
      return near[Math.floor(d.rng() * near.length)];
    },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * s;
      if (m.mode === 'stay') {
        d.pull = 0.3; d.crouch = 0;
        pointToward(d.paw, { x: t.spots[m.spot][0], y: t.spots[m.spot][1] }, 260 * dt);
        if (m.clock >= m.dur) {
          m.next = []; let at = m.spot;
          for (let i = d.rndInt(t.chain); i > 0; i--) { at = this.pick(d, at); m.next.push(at); }
          d.ghosts = m.next.map((i) => ({ x: t.spots[i][0], y: t.spots[i][1] }));
          m.mode = 'crouch'; m.clock = 0; m.first = true;
        }
      } else if (m.mode === 'crouch') {
        const need = m.first ? t.crouch : t.chainStay;
        d.crouch = clamp(m.clock / need, 0, 1); d.pull = 0.6;
        if (m.clock >= need) {
          m.x0 = d.paw.x; m.y0 = d.paw.y; m.spot = m.next.shift(); [m.x1, m.y1] = t.spots[m.spot];
          m.len = t.hop * clamp(Math.hypot(m.x1 - m.x0, m.y1 - m.y0) / 92, 0.8, 1.35);
          m.mode = 'hop'; m.clock = 0; d.crouch = 0; d.emit('hop', { to: m.x1 });
        }
      } else {
        const k = clamp(m.clock / m.len, 0, 1);
        d.paw.x = lerp(m.x0, m.x1, smooth(k));
        d.paw.y = lerp(m.y0, m.y1, smooth(k)) - t.height * Math.sin(Math.PI * k); d.pull = 1;
        if (k >= 1) {
          d.ghosts.shift(); m.clock = 0; d.emit('land');
          if (m.next.length) { m.mode = 'crouch'; m.first = false; } else { m.mode = 'stay'; m.dur = d.rnd(t.stay); }
        }
      }
    },
    calm: (d) => d.m.mode === 'stay' && d.m.clock > 0.15,
  },

  // Tilápia: desliza de um lado ao outro; depois vira no meio do caminho ou para de repente.
  sweep: {
    def: { ends: 112, speed: 146, accel: 1000, rest: [0.12, 0.3], flip: 0, stop: 0, stopAt: null, stopRest: [0.45, 0.8], cry: 0, wave: 0, reds: 0 },
    begin(d) { d.m = { v: 0, dir: d.rng() < 0.5 ? 1 : -1, pause: 0, flipAt: null, stopAt: null, halt: false }; this.plan(d); },
    plan(d) {
      const m = d.m, roll = d.rng();
      m.flipAt = roll < d.t.flip ? d.rnd([-46, 46]) : null;
      m.stopAt = m.flipAt !== null || roll >= d.t.flip + d.t.stop ? null : d.t.stopAt ? m.dir * d.rnd(d.t.stopAt) : d.rnd([-54, 54]);
    },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.pause -= dt * s; if (m.pause <= 0) m.halt = false;
      d.cry = t.cry > 0 && m.halt;
      m.v = toward(m.v, m.pause > 0 ? 0 : m.dir * t.speed * s, t.accel * dt);
      d.paw.x += m.v * dt;
      d.paw.y = toward(d.paw.y, t.wave * Math.sin(d.paw.x / 36), 260 * dt);
      d.pull = 0.55; d.spin = Math.sign(m.v);
      const near = m.flipAt !== null && m.dir * (m.flipAt - d.paw.x) < 24 && m.dir * (m.flipAt - d.paw.x) > 0;
      d.crouch = toward(d.crouch, near ? 1 : 0, dt / 0.12);
      if (m.dir * d.paw.x >= t.ends) {
        d.paw.x = m.dir * t.ends; m.v = 0; m.dir = -m.dir; m.pause = d.rnd(t.rest); this.plan(d);
      } else if (m.flipAt !== null && m.dir * (d.paw.x - m.flipAt) >= 0) {
        m.dir = -m.dir; m.flipAt = null; d.emit('turn', { spin: m.dir });
      } else if (m.stopAt !== null && m.dir * (d.paw.x - m.stopAt) >= 0) {
        m.pause = d.rnd(t.stopRest); m.stopAt = null; m.halt = true; d.emit('halt');
      }
    },
    calm: (d) => Math.abs(d.paw.x) < 96,
  },

  // Carpa: nada devagar e some dentro do lodo; só as bolhas contam onde ela está.
  mud: {
    def: { ends: 114, speed: 128, accel: 640, rest: [0.05, 0.2], flip: 0, stop: 0, stopAt: null, stopRest: [0.45, 0.8], cry: 0, wave: 16, clouds: [[0, 58]], clouddrift: 0, hiddenHeat: 0.55, reds: 0 },
    begin(d) { TRICKS.sweep.begin.call(TRICKS.sweep, d); d.m.clock = 0; this.place(d); },
    place(d) {
      const sway = d.t.clouddrift * Math.sin(d.m.clock * 1.1);
      d.clouds = d.t.clouds.map((c, i) => ({ x: c[0] + (i % 2 ? -sway : sway), y: 0, r: c[1] }));
      d.hidden = d.clouds.some((c) => Math.abs(d.paw.x - c.x) < c.r - 12);
    },
    step(d, dt, s) { d.m.clock += dt * s; TRICKS.sweep.step.call(TRICKS.sweep, d, dt, s); this.place(d); },
    calm: (d) => !d.hidden,
  },

  // Pacu: agacha, salta (solte!) e cai no lugar marcado (encoste na hora = bônus).
  leap: {
    def: { calm: [0.9, 1.4], sway: 46, swaySpeed: 0.5, wave: 14, crouch: 0.6, fly: 0.66, height: 88, land: [-104, -52, 0, 52, 104], twice: 0, tolerance: 0.18, heat: 1.5, bonus: 0.16, reds: 0 },
    begin(d) { d.m = { mode: 'swim', clock: 0, dur: d.rnd(d.t.calm), base: 0, phase: 0, from: 0, to: 0, again: false }; },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * (m.mode === 'crouch' ? Math.min(s, 1) : s);     // o aviso dura o mesmo em qualquer velocidade
      if (m.mode === 'swim') {
        m.phase += dt * s;
        d.pull = 0.4; d.crouch = 0;
        pointToward(d.paw, { x: clamp(m.base + t.sway * Math.sin(m.phase * t.swaySpeed * Math.PI * 2), -114, 114), y: t.wave * Math.sin(m.phase * t.swaySpeed * Math.PI * 3.1) }, 240 * dt);
        if (m.clock >= m.dur) {
          const far = t.land.filter((x) => Math.abs(x - d.paw.x) >= 74);
          m.to = far[Math.floor(d.rng() * far.length)]; m.mode = 'crouch'; m.clock = 0; d.ghosts = [{ x: m.to, y: 0 }];
          d.setDanger(1);
        }
      } else if (m.mode === 'crouch') {
        const need = t.crouch * d.d.warn;
        d.crouch = clamp(m.clock / need, 0, 1); d.pull = 0.8;
        if (m.clock >= need) { m.mode = 'fly'; m.clock = 0; m.from = d.paw.x; m.fromY = d.paw.y; d.crouch = 0; d.setDanger(2); d.emit('leap'); }
      } else {
        const k = clamp(m.clock / t.fly, 0, 1);
        d.paw.x = lerp(m.from, m.to, k); d.paw.y = m.fromY * (1 - k) - t.height * Math.sin(Math.PI * k); d.pull = 1; d.airborne = true;
        if (k >= 1) {
          d.airborne = false; d.ghosts = []; d.setDanger(0); d.emit('splash');
          m.base = m.to; m.phase = 0; m.clock = 0; m.mode = 'swim';
          m.again = !m.again && d.rng() < t.twice; m.dur = m.again ? 0.55 : d.rnd(t.calm);
        }
      }
    },
    calm: () => false,
  },

  // Tambaqui: a argola vai presa; o dedo puxa contra o peixe para a patinha ficar no verde.
  tug: {
    def: { goals: [0], goalRadius: 27, goalGold: 11, flip: 0.8, strong: 0.7, weak: 0.6, force: [110, 180], forceAccel: 460, pullSpeed: 330, kick: 420, reach: 60, accel: 720, edge: 110, edgeSeconds: 0.25, edgeHeat: 1.0, drift: 0, nap: false, reds: 0 },
    begin(d) {
      const at = d.t.goals[Math.floor(d.rng() * d.t.goals.length)];
      d.m = { side: d.rng() < 0.5 ? 1 : -1, vel: 0, force: 0, pulse: 0, strong: true, armed: false, inside: 0, edge: 0, goal: at, since: 0, clock: 0 };
      d.goal = { x: at, y: 0 }; d.goalR = d.t.goalRadius * d.d.radius; d.attached = true;
      this.kick(d);
    },
    kick(d) { d.m.vel = d.m.side * d.t.kick; d.m.armed = false; d.m.since = 0; },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.since += dt; m.clock += dt; m.pulse += dt * s;
      if (m.pulse >= (m.strong ? t.strong : t.weak)) { m.pulse = 0; m.strong = !m.strong; if (t.nap && m.strong) { m.vel = m.side * t.kick * 0.85; m.since = 0; d.emit('wake'); } }
      d.asleep = t.nap && !m.strong; d.crouch = d.asleep ? clamp((m.pulse - t.weak + 0.3) / 0.3, 0, 1) : 0;
      const ease = s < 0.6 ? s : 1 + (s - 1) * 0.5;      // com a "Força!" ele fica fraco de verdade
      m.force = toward(m.force, Math.min((m.strong ? t.force[1] : t.force[0]) * ease, t.pullSpeed * 0.9), t.forceAccel * dt);
      d.pull = clamp((m.force - t.force[0] * 0.5) / (t.force[1] - t.force[0] * 0.5), 0, 1);
      const finger = d.holding ? clamp((d.ring.x - d.paw.x) / t.reach, -1, 1) * t.pullSpeed : 0;
      m.vel = toward(m.vel, finger + m.side * m.force, t.accel * dt);
      d.paw.x += m.vel * dt; d.paw.y = toward(d.paw.y, 0, 120 * dt);
      if (Math.abs(d.paw.x) >= BASE.pawX) { d.paw.x = clamp(d.paw.x, -BASE.pawX, BASE.pawX); m.vel = 0; }
      d.goal.x = toward(d.goal.x, m.goal + t.drift * Math.sin(m.clock * 2.4), 320 * dt);
      const away = Math.abs(d.paw.x - d.goal.x), inside = d.holding && away <= d.goalR;
      if (!inside) m.armed = true;
      d.good = inside && m.armed; d.gold = d.good && away <= t.goalGold;
      if (d.good) {
        m.inside += dt;
        if (m.inside >= t.flip) {
          m.inside = 0; m.side = -m.side;
          const other = t.goals.filter((x) => x !== m.goal);
          if (other.length) m.goal = other[Math.floor(d.rng() * other.length)];
          d.emit('goal'); if (d.asleep) m.since = 0; else this.kick(d);
        }
      }
      m.edge = Math.abs(d.paw.x) >= t.edge ? m.edge + dt : 0;
      d.edge = m.edge >= t.edgeSeconds;
    },
    calm: (d) => !d.good && d.m.since > 0.3 && Math.abs(d.paw.x) < 100,
  },

  // Cascudo: gruda na pedra; só solta sacudindo a argola de um lado para o outro.
  stuck: {
    def: { spots: [[-100, 26], [-36, -34], [36, 34], [100, -26]], shakes: 8, sticks: 2, amp: 28, slide: 0.48, limit: 2.4, idle: 0.32, idleHeat: 1.0, dig: 0.14, fast: 0.18, reds: 0 },
    begin(d) { d.attached = true; d.places = d.t.spots.map(([x, y]) => ({ x, y })); d.m = { mode: 'slide', clock: 0, x0: 0, y0: 0, spot: -1, count: 0, left: d.t.sticks, lo: 0, hi: 0, dir: 0, idle: 0, last: 9, jig: 0 }; this.go(d); },
    go(d) {
      const m = d.m, other = d.t.spots.map((_, i) => i).filter((i) => i !== m.spot);
      m.spot = other[Math.floor(d.rng() * other.length)]; m.x0 = d.paw.x; m.y0 = d.paw.y; m.mode = 'slide'; m.clock = 0; d.rock = null;
    },
    step(d, dt, s) {
      const m = d.m, t = d.t, [sx, sy] = t.spots[m.spot];
      m.clock += dt; m.last += dt;
      if (m.mode === 'slide') {
        const k = clamp(m.clock * s / t.slide, 0, 1);
        d.paw.x = lerp(m.x0, sx, smooth(k)); d.paw.y = lerp(m.y0, sy, smooth(k)); d.pull = 0.5; d.good = false; d.gold = false; d.stuck = false;
        if (k >= 1) { m.mode = 'stuck'; m.clock = 0; m.count = 0; m.idle = 0; m.dir = 0; m.lo = m.hi = d.ring.x; d.stuck = true; d.rock = { x: sx, y: sy }; d.emit('stuck'); }
        return;
      }
      d.pull = 0.9; m.idle += dt;
      const x = d.ring.x;
      let swing = 0;
      if (d.holding) {
        m.lo = Math.min(m.lo, x); m.hi = Math.max(m.hi, x);
        const amp = t.amp / d.d.reach;                             // argola maior: sacudida mais curta já vale
        if (m.dir !== 1 && x - m.lo >= amp) swing = 1; else if (m.dir !== -1 && m.hi - x >= amp) swing = -1;
        if (swing) m.lo = m.hi = x;
      } else { m.lo = m.hi = x; m.dir = 0; }
      if (swing) {
        m.dir = swing; m.count++; m.idle = 0; d.gold = m.last <= t.fast; m.last = 0; m.jig = swing * 13;
        d.addTire(1 / (t.shakes * t.sticks) * (d.gold ? 1.15 : 1)); d.emit('shake', { n: m.count, of: t.shakes });
      }
      m.jig = toward(m.jig, 0, 90 * dt);
      d.paw.x = sx + m.jig; d.paw.y = sy;
      d.good = m.idle < 0.3; d.idle = m.idle > t.idle;
      if (m.count >= t.shakes) { d.emit('unstuck'); m.left--; d.stuck = false; this.go(d); }
      else if (m.clock > t.limit) { m.clock = 0; m.count = Math.max(0, m.count - 3); d.addTire(-t.dig); d.emit('dig'); }
    },
    calm: (d) => d.m.mode === 'stuck' && d.m.count >= 2,
  },

  // Traíra: mostra para onde vai pular; com "?" ela está mentindo (vai para o outro lado, ou nem vai).
  fake: {
    def: { spots: [-108, 0, 108], low: [16, -22, 16], stay: [0.5, 0.8], crouch: 0.52, hop: 0.38, height: 44, fake: 0.5, dark: false, reds: 0 },
    begin(d) { d.m = { mode: 'stay', spot: 1, from: 1, to: 1, clock: 0, dur: d.rnd(d.t.stay), lie: false, show: 1, run: 0 }; d.places = d.t.spots.map((x, i) => ({ x, y: d.t.low[i] })); },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * s; d.dark = t.dark;
      if (m.mode === 'stay') {
        d.pull = 0.3; d.crouch = 0; d.lean = 0;
        pointToward(d.paw, { x: t.spots[m.spot], y: t.low[m.spot] }, 260 * dt);
        if (m.clock >= m.dur) {
          m.lie = m.run >= 2 ? false : m.run <= -2 ? true : d.rng() < t.fake;
          m.run = m.lie ? Math.max(1, m.run + 1) : Math.min(-1, m.run - 1);
          if (m.spot === 1) { m.show = d.rng() < 0.5 ? 0 : 2; m.to = m.lie ? 2 - m.show : m.show; } else { m.show = 1; m.to = m.lie ? m.spot : 1; }
          d.ghosts = [{ x: t.spots[m.show], y: t.low[m.show], fake: m.lie }]; m.mode = 'crouch'; m.clock = 0;
        }
      } else if (m.mode === 'crouch') {
        const need = t.crouch * d.d.warn;
        d.crouch = clamp(m.clock / need, 0, 1); d.pull = 0.6; d.lean = Math.sign(t.spots[m.show] - t.spots[m.spot]) * d.crouch;
        if (m.clock >= need) {
          m.from = m.spot; m.clock = 0; d.crouch = 0; d.lean = 0; d.ghosts = [];
          if (m.to === m.spot) { m.mode = 'stay'; m.dur = d.rnd(t.stay) * 0.6; d.emit('hehe'); } else { m.mode = 'hop'; d.emit('hop', { to: t.spots[m.to], lie: m.lie }); }
        }
      } else {
        const k = clamp(m.clock / t.hop, 0, 1);
        d.paw.x = lerp(t.spots[m.from], t.spots[m.to], smooth(k)); d.paw.y = lerp(t.low[m.from], t.low[m.to], smooth(k)) - t.height * Math.sin(Math.PI * k); d.pull = 1;
        if (k >= 1) { m.spot = m.to; m.clock = 0; m.mode = 'stay'; m.dur = d.rnd(t.stay); d.emit('land'); }
      }
    },
    calm: (d) => d.m.mode === 'stay' && d.m.clock > 0.15,
  },

  // Pintado: nada em roda, freia e inverte; no fim a roda respira (redemoinho).
  orbit: {
    def: { rx: 102, ry: 60, tps: 0.26, turns: [0.8, 1.3], brake: 0.3, grow: 0.8, wobble: null, reds: 0 },
    begin(d) { d.m = { angle: -Math.PI / 2, size: 0, dir: d.rng() < 0.5 ? 1 : -1, vel: 0, turned: 0, next: d.rnd(d.t.turns), clock: 0 }; d.center = { x: 0, y: 0 }; },
    step(d, dt, s) {
      const m = d.m, t = d.t, omega = t.tps * Math.PI * 2 * s;
      m.clock += dt * s;
      m.vel = toward(m.vel, m.dir, 2 * dt / t.brake);
      m.angle += omega * m.vel * dt;
      const want = t.wobble ? lerp(t.wobble[1], t.wobble[0], 0.5 - 0.5 * Math.cos(m.clock * Math.PI * 2 / t.wobble[2])) : 1;
      m.size = toward(m.size, want, dt / t.grow);
      pointToward(d.paw, { x: Math.cos(m.angle) * t.rx * m.size, y: Math.sin(m.angle) * t.ry * m.size }, 520 * dt);
      d.rx = t.rx * m.size; d.ry = t.ry * m.size; d.spin = m.dir; d.pull = 0.6;
      m.turned += Math.abs(omega * m.vel * dt) / (Math.PI * 2);
      if (m.turned >= m.next) { m.turned = 0; m.next = d.rnd(t.turns); m.dir = -m.dir; d.emit('turn', { spin: m.dir }); }
    },
    calm: (d) => d.m.clock > 0.6,
  },

  // Poraquê: anda devagar, acende 1, 2 ou 3 faíscas no ritmo e dá o choque (solte na hora).
  shock: {
    def: { ends: 104, speed: 104, accel: 520, rest: [0.05, 0.2], flip: 0, stop: 0, stopAt: null, stopRest: [0.45, 0.8], cry: 0, wave: 16, calm: [0.8, 1.3], beats: [2, 3], beat: 0.48, shock: 0.45, twice: 0, gap: 0.5, tolerance: 0.18, heat: 1.5, bonus: 0.12, reds: 0 },
    begin(d) { TRICKS.sweep.begin.call(TRICKS.sweep, d); Object.assign(d.m, { mode: 'calm', clock: 0, dur: d.rnd(d.t.calm), again: false }); },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * (m.mode === 'charge' ? Math.min(s, 1) : s);     // as faíscas contam no mesmo ritmo em qualquer velocidade
      if (m.mode !== 'shock') TRICKS.sweep.step.call(TRICKS.sweep, d, dt, s);
      const beat = t.beat * d.d.warn;
      if (m.mode === 'calm') {
        if (m.clock >= m.dur) { m.mode = 'charge'; m.clock = 0; d.charge = { n: m.again ? 2 : d.rndInt(t.beats), lit: 1, k: 0 }; d.emit('spark', { n: 1 }); if (d.charge.n === 1) d.setDanger(1); }
      } else if (m.mode === 'charge') {
        d.charge.k = clamp(m.clock / beat, 0, 1); d.pull = 0.8;
        if (m.clock >= beat) {
          m.clock = 0;
          if (d.charge.lit < d.charge.n) { d.charge.lit++; d.emit('spark', { n: d.charge.lit }); if (d.charge.lit === d.charge.n) d.setDanger(1); } else { m.mode = 'shock'; d.setDanger(2); d.emit('shock'); }
        }
      } else {
        d.pull = 1;
        if (m.clock >= t.shock) {
          d.setDanger(0); d.charge = null; m.mode = 'calm'; m.clock = 0;
          m.again = !m.again && d.rng() < t.twice; m.dur = m.again ? t.gap : d.rnd(t.calm);
        }
      }
    },
    calm: () => false,
  },
};

// ---------------------------------------------------------------- a briga

class Duel {
  constructor(id, opts = {}) {
    const f = FISH[id];
    this.id = id; this.fish = f; this.diff = opts.diff ?? 'normal'; this.seed = opts.seed || 1; this.safe = !!opts.safe;      // safe: a aula, em que a linha não arrebenta
    // a ajuda da vez (ajudas.js): argola maior, aviso mais longo, mais tempo no azul ou um nó a mais
    const h = HELPS[opts.help] && HELPS[opts.help].duel || {}, base = diffOf(this.diff); this.help = HELPS[opts.help] ? opts.help : '';
    this.d = { ...base, radius: base.radius * (h.radius || 1), warn: base.warn * (h.warn || 1) * (opts.warn || 1), heat: base.heat * (h.heat || 1), blue: h.blue || 0, knots: (h.knots || 0) + (opts.knots || 0), reach: h.radius || 1 };
    this.rng = mulberry(this.seed * 7919 + 13);
    this.rounds = f.rounds.length; this.pumps = f.pumps;
    this.total = this.pumps * this.rounds; this.length = this.total;
    this.knotsMax = (f.knots || BASE.knots) + this.d.knots; this.knots = this.knotsMax;
    this.state = 'fight'; this.reason = ''; this.lastFail = '';
    this.phase = 'wait'; this.phaseLeft = 0; this.phaseDur = 0; this.stage = 0; this.fury = false;
    this.paw = { x: 0, y: 0 }; this.pawPrev = { x: 0, y: 0 }; this.ring = { x: 0, y: 0 }; this.ringPrev = { x: 0, y: 0 };
    this.holding = false; this.on = false; this.good = false; this.gold = false;
    this.tire = 0; this.heat = 0; this.grace = 0; this.power = opts.power || 0; this.powerLeft = 0;
    this.pumpCount = 0; this.lastTaps = 0; this.pumpAge = 9; this.pulling = false;
    this.prize = null; this.prizes = 0; this.time = 0; this.events = [];
    this.offTime = 0; this.freeTime = 0; this.redHold = 0; this.far = 0; this.chunk = 0; this.chunkRate = 0; this.landAt = -9;
    this.swing = 0; this.pullClock = 0; this.touchAt = -9; this.redSince = -9; this.burnt = false;
    this.stats = { on: 0, gold: 0, play: 0, err: 0, errN: 0, windows: [], redOk: 0, redLate: 0, reactRed: [], reactStop: [], reactGrab: [], reactPull: [], pullTime: 0, pullTaps: 0, perfect: 0, snaps: [] };
    this.dangerAt = -9; this.safeAt = -9; this.pullAt = -9; this.held = false; this.armed = false;
    this.clearTrick();
    this.t = this.merged(0);
  }

  // --- pequenas ajudas
  emit(type, extra) { this.events.push(Object.assign({ type }, extra)); }
  rnd(span) { return span[0] + (span[1] - span[0]) * this.rng(); }
  rndInt(span) { return span[0] + Math.floor(this.rng() * (span[1] - span[0] + 1)); }
  /** Números da rodada `i`, com o jeito dela por baixo. */
  merged(i) {
    const round = this.fish.rounds[Math.min(i, this.rounds - 1)]; this.style = round.trick || this.fish.trick; this.trick = TRICKS[this.style];
    return Object.assign({}, this.trick.def, round);
  }
  clearTrick() {
    this.m = {}; this.ghosts = []; this.goal = null; this.goalR = 0; this.center = null; this.rx = 0; this.ry = 0; this.places = []; this.spin = 0; this.crouch = 0; this.lean = 0; this.pull = 0;
    this.attached = false; this.stuck = false; this.rock = null; this.clouds = []; this.hidden = false; this.charge = null; this.airborne = false;
    this.tDanger = 0; this.edge = false; this.idle = false; this.cry = false; this.asleep = false; this.dark = false; this.good = false; this.gold = false;
  }
  /** 0 nada, 1 aviso (pisca), 2 vermelho. */
  get danger() { return this.phase === 'warn' ? 1 : this.phase === 'red' ? 2 : this.phase === 'play' ? this.tDanger : 0; }
  /** Onde a argola aparece: presa na patinha ou onde o dedo a leva. */
  get grip() { return this.attached || this.phase === 'pull' ? this.paw : this.ring; }
  addTire(v) { this.tire = clamp(this.tire + v, 0, 1); }

  setPhase(name, seconds) { this.phase = name; this.phaseDur = seconds; this.phaseLeft = seconds; }

  setDanger(v) {
    if (v > 0 && this.tDanger === 0) this.markDanger();
    if (v === 0 && this.tDanger > 0) this.markSafe();
    this.tDanger = v; if (v === 2) this.markRed();
  }
  markDanger() { this.dangerAt = this.time; this.armed = this.holding; this.redHold = 0; this.burnt = false; }
  markRed() { this.redSince = this.time; this.redHold = 0; }
  markSafe() { this.safeAt = this.time; this.landAt = this.time; this.freeTime = 0; this.offTime = 0; }
  /** Soltou na hora: força para o Tiro e um pedaço do anel de presente. */
  letGo() { this.stats.redOk++; this.power = Math.min(1, this.power + BASE.letGoPower); this.bonusNext = true; this.armed = false; this.emit('letgo'); }
  /** Mexeu no vermelho: conta uma vez por vermelho. */
  burn() { this.lastFail = 'red'; if (!this.burnt) { this.burnt = true; this.stats.redLate++; } }

  // --- entradas
  /** Encostou o dedo. No azul é um toque (devolve verdadeiro se contou). */
  press() {
    if (this.state !== 'fight') return false;
    this.touchAt = this.time;
    if (this.phase === 'pull') { this.holding = true; return this.tap(); }
    if (this.holding) return false;
    this.holding = true; this.offTime = 0; this.freeTime = 0; this.swing = 0;
    this.ring.x = this.paw.x; this.ring.y = this.paw.y; this.ringPrev.x = this.ring.x; this.ringPrev.y = this.ring.y;
    if (this.phase === 'wait') { this.beginRound(); this.setPhase('play', 0); return false; }
    if (this.danger === 2 && this.time - this.redSince > this.tolerance()) {
      this.burn(); this.emit('touch');
      if (this.grace <= 0 && this.powerLeft <= 0) this.heat += BASE.redTouch * this.heatScale();
    } else if (this.danger === 0 && this.safeAt >= 0 && this.phase === 'play') {
      const late = this.time - this.safeAt;
      if (late < 3) this.stats.reactGrab.push(+late.toFixed(3));
      if (this.t.bonus && late <= 0.35) { this.addTire(this.t.bonus); this.power = Math.min(1, this.power + 0.1); this.stats.perfect++; this.emit('perfect'); }
      this.safeAt = -9;
    }
    return false;
  }

  /** Um toque no azul (o segundo dedo também chama aqui). */
  tap() {
    if (this.state !== 'fight' || this.phase !== 'pull') return false;
    this.touchAt = this.time;
    if (!this.pulling) { this.pulling = true; this.stats.reactPull.push(+(this.time - this.pullAt).toFixed(3)); }
    this.pumpCount++; this.pumpAge = 0; this.stats.pullTaps++;
    this.chunk += this.pumpCount <= BASE.taps.many ? BASE.taps.pull : BASE.taps.less; this.chunkRate = this.chunk / BASE.taps.bite;
    this.emit('pump', { n: this.pumpCount });
    return true;
  }

  /** O dedo andou (u de argola). No azul, riscar também vale: devolve verdadeiro quando contou um toque. */
  move(dx, dy) {
    if (this.state !== 'fight' || !this.holding) return false;
    this.touchAt = this.time;
    if (this.phase === 'pull') {
      this.swing += Math.hypot(dx, dy);
      if (this.swing < BASE.taps.stroke) return false;
      this.swing = 0; return this.tap();
    }
    this.ring.x = clamp(this.ring.x + dx, -BASE.ringX, BASE.ringX);
    this.ring.y = clamp(this.ring.y + dy, -BASE.ringY, BASE.ringY);
    return false;
  }

  release() {
    if (this.state !== 'fight' || !this.holding) return;
    this.holding = false; this.offTime = 0; this.on = false; this.gold = false; this.touchAt = this.time;
    // depois do azul o dedo está batendo: ali só vale chegar ao fim do vermelho sem mexer (endRed)
    if (this.armed && this.danger > 0 && !this.fury) {
      this.stats.reactRed.push(+(this.time - this.dangerAt).toFixed(3));
      if (!this.burnt) this.letGo();
      this.armed = false;
    }
  }

  /** Patinha do Tiro cheia: puxa dois pedaços e deixa o peixe lento por um tempo. */
  tapDog() {
    if (this.state !== 'fight' || this.power < 1 || this.phase === 'wait') return false;
    this.power = 0; this.powerLeft = BASE.power.seconds; this.chunk += Math.min(BASE.power.pumps, Math.max(0, this.length - this.chunk));
    this.chunkRate = this.chunk / 0.5; this.emit('power'); return true;
  }

  heatScale() { return this.d.heat * this.fish.heat * BASE.stageHeat[Math.min(this.stage, 2)]; }
  tolerance() { return this.phase === 'play' ? this.t.tolerance || BASE.redTolerance : BASE.redTolerance; }

  // --- rodadas
  beginRound() {
    this.clearTrick(); this.t = this.merged(this.stage);
    this.tire = this.bonusNext && this.stage + this.stats.windows.length > 0 ? BASE.letGoTire : 0; this.bonusNext = false;
    this.redsLeft = this.t.reds || 0; this.redAt = this.rnd(BASE.redSpan);
    this.prizeWait = this.rnd(BASE.prize.wait); this.prizeOn = this.rng() < BASE.prize.chance;
    this.trick.begin(this); this.emit('round', { stage: this.stage });
  }

  beginPull() {
    this.clearTrick();
    this.setPhase('pull', BASE.taps.seconds * this.d.pull + this.d.blue); this.tire = 1; this.prize = null;
    this.pumpCount = 0; this.pulling = false; this.pullClock = 0; this.swing = 0; this.pullAt = this.time; this.emit('pull');
  }

  /** O tempo do azul acabou: um respiro em que tocar não faz nada, e só depois ele fica bravo. */
  endPull() {
    this.lastTaps = this.pumpCount; this.stats.windows.push(this.pumpCount);
    if (this.pumpCount >= BASE.taps.good) this.power = Math.min(1, this.power + BASE.fullPower);
    const next = clamp(Math.floor((this.total - this.length) / this.pumps + BASE.stageRound), 0, this.rounds - 1);
    this.stage = Math.max(this.stage, next); this.tire = 0;
    this.ring.x = this.ringPrev.x = this.paw.x; this.ring.y = this.ringPrev.y = this.paw.y;
    this.setPhase('cheer', BASE.taps.cheer); this.emit('stop', { n: this.pumpCount });
  }

  beginFury() { this.fury = true; this.warn(BASE.furyWarn); this.emit('fury', { stage: this.stage }); }

  /** Quanto dura o aviso: menor no Bravo e nas últimas rodadas. */
  get warnScale() { return this.d.warn * BASE.stageWarn[Math.min(this.stage, 2)]; }
  warn(seconds) { this.setPhase('warn', seconds * this.warnScale); this.markDanger(); this.emit('warn'); }

  // --- passo
  step() {
    if (this.state !== 'fight') return;
    const dt = STEP;
    this.time += dt; this.pumpAge += dt; this.grace = Math.max(0, this.grace - dt);
    this.pawPrev.x = this.paw.x; this.pawPrev.y = this.paw.y; this.ringPrev.x = this.ring.x; this.ringPrev.y = this.ring.y;
    const powered = this.powerLeft > 0; this.powerLeft = Math.max(0, this.powerLeft - dt);
    if (this.phase !== 'pull' || this.pulling || this.pullClock > BASE.taps.wait) this.phaseLeft = Math.max(0, this.phaseLeft - dt);

    if (this.phase === 'warn' && this.phaseLeft <= 0) { this.setPhase('red', this.rnd(BASE.red)); this.markRed(); this.emit('red'); }
    else if (this.phase === 'red' && this.phaseLeft <= 0) this.endRed();
    else if (this.phase === 'cheer' && this.phaseLeft <= 0) this.beginFury();
    else if (this.phase === 'rest' && this.phaseLeft <= 0) this.setPhase('play', 0);

    if (this.phase === 'play') {
      this.good = false; if (!this.attached) this.gold = false;
      this.trick.step(this, dt, this.d.speed * (powered ? BASE.power.slow : 1));
      this.contact(dt); this.stepPrize(dt);
    } else if (this.phase === 'pull') {
      pointToward(this.paw, { x: 0, y: 0 }, 420 * dt); this.pullClock += dt; this.stats.pullTime += this.pulling ? dt : 0; this.tire = this.phaseLeft / this.phaseDur; this.pull = 0;
      this.on = this.holding;
    } else if (this.phase !== 'wait') {
      if (this.fury) pointToward(this.paw, { x: 0, y: 0 }, 260 * dt);
      this.pull = this.phase === 'red' ? 1 : 0.4; this.good = this.on = this.gold = false;
      if (this.prize) this.stepPrize(dt);
    }
    this.accounts(dt, powered);
  }

  endRed() {
    const fury = this.fury; this.fury = false;
    if (fury) { if (this.touchAt > this.dangerAt) this.stats.reactStop.push(+(this.touchAt - this.dangerAt).toFixed(3)); if (!this.burnt) this.letGo(); }
    this.markSafe(); this.setPhase('rest', BASE.rest); this.emit('safe');
    if (fury) this.beginRound(); else if (this.bonusNext) { this.addTire(BASE.letGoTire); this.bonusNext = false; }
  }

  contact(dt) {
    if (!this.holding) { this.on = this.gold = false; return; }
    if (this.attached) { this.on = true; return; }
    const away = dist(this.paw, this.ring);
    this.stats.err += away; this.stats.errN++;
    const was = this.on;
    this.on = away <= (was ? BASE.radiusOut : BASE.radius) * this.d.radius;
    this.good = this.on && this.danger < 2;
    this.gold = this.good && away <= (this.wasGold ? BASE.goldOut : BASE.gold);
    if (this.on !== was) this.emit(this.on ? 'on' : 'off');
  }

  accounts(dt, powered) {
    const danger = this.danger, breath = (this.t.breath || 5) * this.d.breath;
    let flee = 0, heating = 0, cooling = 0;
    if (this.gold && !this.wasGold) this.emit('gold');
    this.wasGold = this.gold;
    if (this.phase === 'play' && danger < 2) {
      this.stats.play += dt;
      if (!this.holding) {
        cooling = BASE.coolFree;
        this.freeTime = danger > 0 ? 0 : this.freeTime + dt;
        if (this.freeTime > BASE.freeGrace) { flee = BASE.freeFlee; this.addTire(-BASE.freeDrain / breath * dt); this.lastFail = 'free'; }
      } else if (this.good) {
        this.stats.on += dt; if (this.gold) this.stats.gold += dt;
        if (this.style !== 'stuck') this.addTire(dt / breath * (this.gold ? BASE.goldMult : 1) * (this.cry ? this.t.cry : 1));
        cooling = this.gold ? BASE.coolGold : BASE.coolOn; this.offTime = 0;
        if (this.gold) this.power = Math.min(1, this.power + BASE.goldPower * dt);
      } else if (this.style === 'tug') {
        if (this.edge) { heating = this.t.edgeHeat; flee = BASE.offFlee; this.lastFail = 'edge'; } else cooling = BASE.coolOn;
      } else if (this.style === 'stuck') {
        if (this.idle) { heating = this.t.idleHeat; flee = BASE.offFlee; this.lastFail = 'idle'; }
      } else if (danger === 0) {
        this.offTime += dt;
        if (this.offTime > BASE.offGrace) {
          flee = BASE.offFlee; heating = BASE.offHeat * (this.hidden ? this.t.hiddenHeat || 1 : 1);
          this.addTire(-BASE.offDrain / breath * dt); this.lastFail = 'off';
        }
      }
    } else if (danger === 2) {
      if (this.holding) {
        this.redHold += dt;
        if (this.redHold > this.tolerance()) { heating = this.phase === 'red' ? BASE.redHeat : this.t.heat; this.burn(); }
      } else cooling = BASE.coolFree;
    } else if (!this.holding) cooling = BASE.coolFree;

    if (powered) { flee = 0; heating = 0; }
    if (this.chunk > 0) { const bite = Math.min(this.chunk, this.chunkRate * dt); this.chunk -= bite; this.length -= bite; if (this.chunk < 1e-6) this.chunk = 0; }
    this.length = Math.min(this.length + flee * dt, this.total * BASE.lineMax);
    if (heating > 0) { if (this.grace <= 0) this.heat += heating * this.heatScale() * dt; } else this.heat = Math.max(0, this.heat - cooling * dt);
    this.fleeing = flee > 0;

    if (this.length <= 0.02) { if (this.phase === 'pull') { this.lastTaps = this.pumpCount; this.stats.windows.push(this.pumpCount); } this.length = 0; this.state = 'won'; this.emit('won'); return; }
    if (this.heat >= 1) { this.snap(); if (this.state !== 'fight') return; }
    this.far = this.length >= this.total * BASE.lineMax - 0.05 && !this.safe ? this.far + dt : 0;
    if (this.far >= BASE.farSeconds) return this.lose('far');
    if (this.time >= BASE.maxSeconds && !this.safe) return this.lose('time');

    if (this.phase === 'pull') {
      if (this.phaseLeft <= 0) this.endPull();
    } else if (this.phase === 'play') {
      if (this.tire >= 1 && this.tDanger === 0) this.beginPull();
      else if (this.redsLeft > 0 && this.tire >= this.redAt && this.trick.calm(this)) { this.redsLeft--; this.warn(BASE.warn); }
    }
  }

  snap() {
    if (this.safe) { this.heat = 0.5; this.grace = BASE.snapGrace; return; }
    this.knots--; this.stats.snaps.push(this.lastFail); this.heat = BASE.snapHeat; this.grace = BASE.snapGrace; this.length = Math.min(this.total * BASE.lineMax, this.length + 1);
    this.emit('snap', { knots: this.knots, why: this.lastFail });
    if (this.knots <= 0) this.lose('line');
  }
  lose(why) { this.state = 'lost'; this.reason = why; this.emit('lost', { why, fail: this.lastFail }); }

  // --- bolha de prêmio: uma por rodada, sobe do outro lado
  stepPrize(dt) {
    const p = BASE.prize;
    if (!this.prize) {
      if (!this.prizeOn || this.phase !== 'play' || this.tDanger > 0) return;
      this.prizeWait -= dt;
      if (this.prizeWait > 0 || this.tire > 0.75) return;
      const side = this.paw.x > 0 ? -1 : 1, x = side * this.rnd(this.attached ? [50, 84] : [64, 110]);
      this.prize = { x, y: p.from, base: x, t: 0, prev: { x, y: p.from } }; this.prizeOn = false; this.emit('prize'); return;
    }
    const b = this.prize;
    b.prev = { x: b.x, y: b.y }; b.t += dt; b.y -= p.speed * dt; b.x = b.base + 6 * Math.sin(b.t * 3);
    if (this.holding && dist(b, this.grip) <= p.reach) { this.prizes++; this.emit('prizeGot', { x: b.x, y: b.y }); this.prize = null; } else if (b.y < p.to) { this.emit('prizeGone', { x: b.x, y: b.y }); this.prize = null; }
  }

  stars() { return this.state !== 'won' ? 0 : this.knots >= this.knotsMax ? 3 : this.knots >= this.knotsMax - 1 ? 2 : 1; }

  report() {
    const s = this.stats;
    return { v: 5, help: this.help, fish: this.id, diff: this.diff, seed: this.seed, won: this.state === 'won', reason: this.reason, lastFail: this.lastFail, seconds: +this.time.toFixed(1), stars: this.stars(),
      knots: this.knots, stage: this.stage, prizes: this.prizes, on: +(s.on / Math.max(0.1, s.play)).toFixed(2), gold: +(s.gold / Math.max(0.1, s.play)).toFixed(2), err: s.errN ? +(s.err / s.errN).toFixed(1) : null,
      windows: s.windows, redOk: s.redOk, redLate: s.redLate, reactRed: s.reactRed, reactStop: s.reactStop, reactGrab: s.reactGrab, reactPull: s.reactPull, tapRate: +(s.pullTaps / Math.max(0.1, s.pullTime)).toFixed(1), perfect: s.perfect, snaps: s.snaps };
  }
}

const api = { Duel, FISH, DIFF, BASE, STEP, TRICKS, diffOf };
if (typeof module !== 'undefined' && module.exports) module.exports = api; else self.Briga = api;
}
