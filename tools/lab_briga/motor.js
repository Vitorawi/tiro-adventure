'use strict';
// Laboratório da briga da pesca: o motor. Puro, passo fixo de 1/60 s, sorteio com semente (mulberry32).
// Regra: dourada = vá junto (enche o anel azul); azul = puxe para cima; vermelha = tire o dedo.
// Coordenadas em u (360 = largura da tela), origem no centro do quadro da patinha, y para baixo.
// A tela (tela.js) só lê o estado, chama press/move/release/tapDog e consome `events`.
{
const STEP = 1 / 60;

// ---------------------------------------------------------------- números comuns

const BASE = {
  radius: 34, radiusOut: 42, gold: 15, goldOut: 19, goldMult: 1.6,
  ringX: 110, ringY: 82, pawX: 95,
  offGrace: 0.15, offHeat: 0.75, offFlee: 0.6, offDrain: 0.5,
  freeGrace: 0.55, freeFlee: 0.8, freeDrain: 0.4,
  coolOn: 0.05, coolGold: 0.12, coolFree: 0.3,
  warn: 0.42, furyWarn: 0.46, red: [0.7, 1.2], redTolerance: 0.15, redHeat: 2.6, rest: 0.3,
  letGoPower: 0.2, letGoTire: 0.12, fullPower: 0.15, goldPower: 0.05,
  pull: { rise: 24, back: 12, gap: 0.16, seconds: 0.16 },
  power: { seconds: 2.0, pumps: 2, slow: 0.35 },
  prize: { wait: [1.2, 2.4], speed: 52, reach: 34, from: 92, to: -82, chance: 0.75 },
  stageRound: 0.35, redSpan: [0.35, 0.7],
  // por rodada (1ª, 2ª, 3ª): a linha perdoa mais no começo e o aviso do vermelho encurta
  stageHeat: [0.7, 1, 1.2], stageWarn: [1, 0.86, 0.74],
  snapHeat: 0.25, snapGrace: 0.9, lineMax: 1.5, farSeconds: 8, maxSeconds: 120, knots: 3,
};

const DIFF = {
  calmo: { speed: 0.8, heat: 0.75, warn: 1.25, breath: 0.9, radius: 1.1 },
  normal: { speed: 1.07, heat: 1.1, warn: 0.95, breath: 1, radius: 1 },
  bravo: { speed: 1.25, heat: 1.25, warn: 0.85, breath: 1.08, radius: 0.94 },
};

// ---------------------------------------------------------------- os peixes: jeito, rodadas e puxões

const FISH = {
  lambari: {
    name: 'Lambari', nick: 'o apressadinho', style: 'Pulinhos', trick: 'hops', pumps: 4, pullSeconds: 2.3, heat: 0.62,
    rounds: [{ breath: 4.2 }, { breath: 5.4, stay: [0.32, 0.55], crouch: 0.25, hop: 0.27, chain: [2, 3], chainStay: 0.1 }],
  },
  tilapia: {
    name: 'Tilápia', nick: 'a professora', style: 'Vai e vem', trick: 'sweep', pumps: 4, pullSeconds: 2.3, heat: 0.72,
    rounds: [{ breath: 4.6 }, { breath: 6.0, speed: 215, accel: 1200, flip: 0.55, stop: 0.25 }],
  },
  carpa: {
    name: 'Carpa', nick: 'a sábia', style: 'Some no lodo', trick: 'mud', pumps: 5, pullSeconds: 2.2, heat: 0.85,
    rounds: [{ breath: 4.6 }, { breath: 5.4, clouds: [[-48, 40], [48, 40]], speed: 150 }, { breath: 5.8, clouds: [[-36, 46], [36, 46]], speed: 195, accel: 1000, flip: 0.5, clouddrift: 16 }],
  },
  pacu: {
    name: 'Pacu', nick: 'o saltitante', style: 'Salta: solte e encoste', trick: 'leap', pumps: 5, pullSeconds: 2.2, heat: 0.85,
    rounds: [{ breath: 4.0 }, { breath: 4.8, twice: 0.6, fly: 0.56, crouch: 0.35, sway: 42, swaySpeed: 0.75 }, { breath: 5.4, twice: 0.75, calm: [0.6, 1.0], fly: 0.46, crouch: 0.32, sway: 56, swaySpeed: 1.0 }],
  },
  tambaqui: {
    name: 'Tambaqui', nick: 'o fortão', style: 'Cabo de guerra', trick: 'tug', pumps: 5, pullSeconds: 2.2, heat: 1,
    rounds: [{ breath: 2.0 }, { breath: 2.3, goals: [-36, 36], force: [140, 225] }, { breath: 2.6, goals: [-46, 0, 46], goalRadius: 21, force: [165, 268], drift: 18, reds: 1 }],
  },
  cascudo: {
    name: 'Cascudo', nick: 'o teimoso', style: 'Gruda: sacuda', trick: 'stuck', pumps: 5, pullSeconds: 2.2, heat: 1,
    rounds: [{ shakes: 8 }, { shakes: 12, limit: 2.1 }, { shakes: 10, sticks: 3, limit: 1.7, reds: 1 }],
  },
  traira: {
    name: 'Traíra', nick: 'a malandra', style: 'Mente: o "?" é ao contrário', trick: 'fake', pumps: 5, pullSeconds: 2.2, heat: 1.1,
    rounds: [{ breath: 4.4 }, { breath: 5.0, fake: 0.6, crouch: 0.42, stay: [0.3, 0.55], hop: 0.27 }, { breath: 5.4, fake: 0.6, crouch: 0.33, stay: [0.2, 0.38], hop: 0.23, reds: 1 }],
  },
  pintado: {
    name: 'Pintado', nick: 'o silencioso', style: 'Roda', trick: 'orbit', pumps: 5, pullSeconds: 2.1, heat: 0.9,
    rounds: [{ breath: 5.0 }, { breath: 5.8, tps: 0.4, turns: [0.6, 1.0], reds: 1 }, { breath: 6.4, tps: 0.52, turns: [0.6, 1.0], brake: 0.26, wobble: [34, 72, 1.9], reds: 1 }],
  },
  poraque: {
    name: 'Poraquê', nick: 'o elétrico', style: 'Conta e dá choque', trick: 'shock', pumps: 5, pullSeconds: 2.1, heat: 0.95,
    rounds: [{ breath: 4.0 }, { breath: 4.8, beats: [1, 3], beat: 0.36, twice: 0.4, speed: 125 }, { breath: 5.4, beats: [1, 3], beat: 0.28, twice: 0.6, calm: [0.65, 1.05], speed: 165, accel: 900, flip: 0.35 }],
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

  // Lambari: pula entre três lugares e mostra para onde vai; depois, pula-pula de 2 ou 3 seguidos.
  hops: {
    def: { spots: [-78, 0, 78], stay: [0.55, 0.85], crouch: 0.28, hop: 0.33, height: 34, chain: [1, 1], chainStay: 0.12, leap: false, reds: 0 },
    begin(d) { d.m = { mode: 'stay', spot: 1, from: 1, to: 1, clock: 0, dur: d.rnd(d.t.stay), next: [], first: true, far: false }; },
    pick(d, s) {
      if (s === 1) return d.rng() < 0.5 ? 0 : 2;
      return d.t.leap && d.rng() < 0.5 ? 2 - s : 1;
    },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * s;
      if (m.mode === 'stay') {
        d.pull = 0.3; d.crouch = 0;
        pointToward(d.paw, { x: t.spots[m.spot], y: 0 }, 260 * dt);
        if (m.clock >= m.dur) {
          m.next = []; let at = m.spot;
          for (let i = d.rndInt(t.chain); i > 0; i--) { at = this.pick(d, at); m.next.push(at); }
          d.ghosts = m.next.map((i) => ({ x: t.spots[i], y: 0 }));
          m.mode = 'crouch'; m.clock = 0; m.first = true;
        }
      } else if (m.mode === 'crouch') {
        const need = m.first ? t.crouch : t.chainStay;
        d.crouch = clamp(m.clock / need, 0, 1); d.pull = 0.6;
        if (m.clock >= need) {
          m.from = m.spot; m.to = m.next.shift(); m.far = Math.abs(m.to - m.from) > 1;
          m.mode = 'hop'; m.clock = 0; d.crouch = 0; d.emit('hop', { to: t.spots[m.to] });
        }
      } else {
        const k = clamp(m.clock / (t.hop * (m.far ? 1.35 : 1)), 0, 1);
        d.paw.x = lerp(t.spots[m.from], t.spots[m.to], smooth(k));
        d.paw.y = -t.height * (m.far ? 1.4 : 1) * Math.sin(Math.PI * k); d.pull = 1;
        if (k >= 1) {
          m.spot = m.to; d.ghosts.shift(); m.clock = 0; d.emit('land');
          if (m.next.length) { m.mode = 'crouch'; m.first = false; } else { m.mode = 'stay'; m.dur = d.rnd(t.stay); }
        }
      }
    },
    calm: (d) => d.m.mode === 'stay' && d.m.clock > 0.15,
  },

  // Tilápia: desliza de um lado ao outro; depois vira no meio do caminho ou para de repente.
  sweep: {
    def: { ends: 82, speed: 132, accel: 900, rest: [0.12, 0.3], flip: 0, stop: 0, wave: 0, reds: 0 },
    begin(d) { d.m = { v: 0, dir: d.rng() < 0.5 ? 1 : -1, pause: 0, flipAt: null, stopAt: null }; this.plan(d); },
    plan(d) {
      const m = d.m, roll = d.rng();
      m.flipAt = roll < d.t.flip ? d.rnd([-34, 34]) : null;
      m.stopAt = m.flipAt === null && roll < d.t.flip + d.t.stop ? d.rnd([-40, 40]) : null;
    },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.pause -= dt * s;
      m.v = toward(m.v, m.pause > 0 ? 0 : m.dir * t.speed * s, t.accel * dt);
      d.paw.x += m.v * dt;
      d.paw.y = t.wave ? t.wave * Math.sin(d.paw.x / 34) : toward(d.paw.y, 0, 120 * dt);
      d.pull = 0.55; d.spin = Math.sign(m.v);
      const near = m.flipAt !== null && m.dir * (m.flipAt - d.paw.x) < 24 && m.dir * (m.flipAt - d.paw.x) > 0;
      d.crouch = toward(d.crouch, near ? 1 : 0, dt / 0.12);
      if (m.dir * d.paw.x >= t.ends) {
        d.paw.x = m.dir * t.ends; m.v = 0; m.dir = -m.dir; m.pause = d.rnd(t.rest); this.plan(d);
      } else if (m.flipAt !== null && m.dir * (d.paw.x - m.flipAt) >= 0) {
        m.dir = -m.dir; m.flipAt = null; d.emit('turn', { spin: m.dir });
      } else if (m.stopAt !== null && m.dir * (d.paw.x - m.stopAt) >= 0) {
        m.pause = d.rnd([0.45, 0.8]); m.stopAt = null; d.emit('stop');
      }
    },
    calm: (d) => Math.abs(d.paw.x) < 70,
  },

  // Carpa: nada devagar e some dentro do lodo; só as bolhas contam onde ela está.
  mud: {
    def: { ends: 86, speed: 106, accel: 560, rest: [0.05, 0.2], flip: 0, stop: 0, wave: 12, clouds: [[0, 48]], clouddrift: 0, hiddenHeat: 0.55, reds: 0 },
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
    def: { calm: [0.9, 1.4], sway: 30, swaySpeed: 0.55, crouch: 0.38, fly: 0.62, height: 78, land: [-64, 0, 64], twice: 0, tolerance: 0.13, heat: 2.4, bonus: 0.16, reds: 0 },
    begin(d) { d.m = { mode: 'swim', clock: 0, dur: d.rnd(d.t.calm), base: 0, phase: 0, from: 0, to: 0, again: false }; },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * s;
      if (m.mode === 'swim') {
        m.phase += dt * s;
        d.pull = 0.4; d.crouch = 0;
        pointToward(d.paw, { x: clamp(m.base + t.sway * Math.sin(m.phase * t.swaySpeed * Math.PI * 2), -84, 84), y: 0 }, 150 * dt);
        if (m.clock >= m.dur) {
          const far = t.land.filter((x) => Math.abs(x - d.paw.x) >= 46);
          m.to = far[Math.floor(d.rng() * far.length)]; m.mode = 'crouch'; m.clock = 0; d.ghosts = [{ x: m.to, y: 0 }];
          d.setDanger(1);
        }
      } else if (m.mode === 'crouch') {
        const need = t.crouch * d.d.warn;
        d.crouch = clamp(m.clock / need, 0, 1); d.pull = 0.8;
        if (m.clock >= need) { m.mode = 'fly'; m.clock = 0; m.from = d.paw.x; d.crouch = 0; d.setDanger(2); d.emit('leap'); }
      } else {
        const k = clamp(m.clock / t.fly, 0, 1);
        d.paw.x = lerp(m.from, m.to, k); d.paw.y = -t.height * Math.sin(Math.PI * k); d.pull = 1; d.airborne = true;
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
    def: { goals: [0], goalRadius: 25, goalGold: 10, flip: 0.8, strong: 0.7, weak: 0.6, force: [100, 165], forceAccel: 420, pullSpeed: 290, kick: 360, reach: 60, accel: 620, edge: 86, edgeSeconds: 0.25, edgeHeat: 1.0, drift: 0, reds: 0 },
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
      if (m.pulse >= (m.strong ? t.strong : t.weak)) { m.pulse = 0; m.strong = !m.strong; }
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
          d.emit('goal'); this.kick(d);
        }
      }
      m.edge = Math.abs(d.paw.x) >= t.edge ? m.edge + dt : 0;
      d.edge = m.edge >= t.edgeSeconds;
    },
    calm: (d) => !d.good && d.m.since > 0.3 && Math.abs(d.paw.x) < 80,
  },

  // Cascudo: gruda na pedra; só solta sacudindo a argola de um lado para o outro.
  stuck: {
    def: { spots: [-66, 0, 66], shakes: 8, sticks: 2, amp: 28, slide: 0.4, limit: 2.4, idle: 0.32, idleHeat: 1.0, dig: 0.14, fast: 0.18, reds: 0 },
    begin(d) { d.attached = true; d.m = { mode: 'slide', clock: 0, from: 0, spot: 1, count: 0, left: d.t.sticks, lo: 0, hi: 0, dir: 0, idle: 0, last: 9, jig: 0 }; this.go(d); },
    go(d) {
      const m = d.m, t = d.t, other = [0, 1, 2].filter((i) => i !== m.spot);
      m.spot = other[Math.floor(d.rng() * other.length)]; m.from = d.paw.x; m.mode = 'slide'; m.clock = 0; d.rock = null;
    },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt; m.last += dt;
      if (m.mode === 'slide') {
        const k = clamp(m.clock * s / t.slide, 0, 1);
        d.paw.x = lerp(m.from, t.spots[m.spot], smooth(k)); d.paw.y = 0; d.pull = 0.5; d.good = false; d.gold = false; d.stuck = false;
        if (k >= 1) { m.mode = 'stuck'; m.clock = 0; m.count = 0; m.idle = 0; m.dir = 0; m.lo = m.hi = d.ring.x; d.stuck = true; d.rock = { x: t.spots[m.spot], y: 0 }; d.emit('stuck'); }
        return;
      }
      d.pull = 0.9; m.idle += dt;
      const x = d.ring.x;
      let swing = 0;
      if (d.holding) {
        m.lo = Math.min(m.lo, x); m.hi = Math.max(m.hi, x);
        if (m.dir !== 1 && x - m.lo >= t.amp) swing = 1; else if (m.dir !== -1 && m.hi - x >= t.amp) swing = -1;
        if (swing) m.lo = m.hi = x;
      } else { m.lo = m.hi = x; m.dir = 0; }
      if (swing) {
        m.dir = swing; m.count++; m.idle = 0; d.gold = m.last <= t.fast; m.last = 0; m.jig = swing * 13;
        d.addTire(1 / (t.shakes * t.sticks) * (d.gold ? 1.15 : 1)); d.emit('shake', { n: m.count, of: t.shakes });
      }
      m.jig = toward(m.jig, 0, 90 * dt);
      d.paw.x = t.spots[m.spot] + m.jig;
      d.good = m.idle < 0.3; d.idle = m.idle > t.idle;
      if (m.count >= t.shakes) { d.emit('unstuck'); m.left--; d.stuck = false; this.go(d); }
      else if (m.clock > t.limit) { m.clock = 0; m.count = Math.max(0, m.count - 3); d.addTire(-t.dig); d.emit('dig'); }
    },
    calm: (d) => d.m.mode === 'stuck' && d.m.count >= 2,
  },

  // Traíra: mostra para onde vai pular; com "?" ela está mentindo (vai para o outro lado, ou nem vai).
  fake: {
    def: { spots: [-78, 0, 78], stay: [0.5, 0.8], crouch: 0.5, hop: 0.3, height: 34, fake: 0.5, reds: 0 },
    begin(d) { d.m = { mode: 'stay', spot: 1, from: 1, to: 1, clock: 0, dur: d.rnd(d.t.stay), lie: false, show: 1, run: 0 }; },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * s;
      if (m.mode === 'stay') {
        d.pull = 0.3; d.crouch = 0; d.lean = 0;
        pointToward(d.paw, { x: t.spots[m.spot], y: 0 }, 260 * dt);
        if (m.clock >= m.dur) {
          m.lie = m.run >= 2 ? false : m.run <= -2 ? true : d.rng() < t.fake;
          m.run = m.lie ? Math.max(1, m.run + 1) : Math.min(-1, m.run - 1);
          if (m.spot === 1) { m.show = d.rng() < 0.5 ? 0 : 2; m.to = m.lie ? 2 - m.show : m.show; } else { m.show = 1; m.to = m.lie ? m.spot : 1; }
          d.ghosts = [{ x: t.spots[m.show], y: 0, fake: m.lie }]; m.mode = 'crouch'; m.clock = 0;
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
        d.paw.x = lerp(t.spots[m.from], t.spots[m.to], smooth(k)); d.paw.y = -t.height * Math.sin(Math.PI * k); d.pull = 1;
        if (k >= 1) { m.spot = m.to; m.clock = 0; m.mode = 'stay'; m.dur = d.rnd(t.stay); d.emit('land'); }
      }
    },
    calm: (d) => d.m.mode === 'stay' && d.m.clock > 0.15,
  },

  // Pintado: nada em roda, freia e inverte; no fim a roda respira (redemoinho).
  orbit: {
    def: { radius: 66, tps: 0.3, turns: [0.8, 1.3], brake: 0.3, grow: 0.7, wobble: null, reds: 0 },
    begin(d) { d.m = { angle: -Math.PI / 2, radius: 0, dir: d.rng() < 0.5 ? 1 : -1, vel: 0, turned: 0, next: d.rnd(d.t.turns), clock: 0 }; d.center = { x: 0, y: 0 }; },
    step(d, dt, s) {
      const m = d.m, t = d.t, omega = t.tps * Math.PI * 2 * s;
      m.clock += dt * s;
      m.vel = toward(m.vel, m.dir, 2 * dt / t.brake);
      m.angle += omega * m.vel * dt;
      const want = t.wobble ? lerp(t.wobble[1], t.wobble[0], 0.5 - 0.5 * Math.cos(m.clock * Math.PI * 2 / t.wobble[2])) : t.radius;
      m.radius = toward(m.radius, want, Math.max(t.radius / t.grow, 120) * dt);
      pointToward(d.paw, { x: Math.cos(m.angle) * m.radius, y: Math.sin(m.angle) * m.radius }, 420 * dt);
      d.radius = m.radius; d.spin = m.dir; d.pull = 0.6;
      m.turned += Math.abs(omega * m.vel * dt) / (Math.PI * 2);
      if (m.turned >= m.next) { m.turned = 0; m.next = d.rnd(t.turns); m.dir = -m.dir; d.emit('turn', { spin: m.dir }); }
    },
    calm: (d) => d.m.clock > 0.6,
  },

  // Poraquê: anda devagar, acende 1, 2 ou 3 faíscas no ritmo e dá o choque (solte na hora).
  shock: {
    def: { ends: 72, speed: 84, accel: 460, rest: [0.05, 0.2], flip: 0, stop: 0, wave: 0, calm: [0.8, 1.3], beats: [2, 3], beat: 0.4, shock: 0.45, twice: 0, gap: 0.5, tolerance: 0.12, heat: 2.4, bonus: 0.12, reds: 0 },
    begin(d) { TRICKS.sweep.begin.call(TRICKS.sweep, d); Object.assign(d.m, { mode: 'calm', clock: 0, dur: d.rnd(d.t.calm), again: false }); },
    step(d, dt, s) {
      const m = d.m, t = d.t;
      m.clock += dt * s;
      if (m.mode !== 'shock') TRICKS.sweep.step.call(TRICKS.sweep, d, dt, s);
      const beat = t.beat * d.d.warn;
      if (m.mode === 'calm') {
        if (m.clock >= m.dur) { m.mode = 'charge'; m.clock = 0; d.charge = { n: m.again ? 1 : d.rndInt(t.beats), lit: 1, k: 0 }; d.emit('spark', { n: 1 }); if (d.charge.n === 1) d.setDanger(1); }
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
    this.id = id; this.fish = f; this.diff = opts.diff || 'normal'; this.d = DIFF[this.diff]; this.seed = opts.seed || 1;
    this.rng = mulberry(this.seed * 7919 + 13);
    this.trick = TRICKS[f.trick]; this.rounds = f.rounds.length; this.pumps = f.pumps;
    this.total = this.pumps * this.rounds; this.length = this.total;
    this.knotsMax = f.knots || BASE.knots; this.knots = this.knotsMax;
    this.state = 'fight'; this.reason = ''; this.lastFail = '';
    this.phase = 'wait'; this.phaseLeft = 0; this.phaseDur = 0; this.stage = 0; this.fury = false;
    this.paw = { x: 0, y: 0 }; this.pawPrev = { x: 0, y: 0 }; this.ring = { x: 0, y: 0 }; this.ringPrev = { x: 0, y: 0 };
    this.holding = false; this.on = false; this.good = false; this.gold = false;
    this.tire = 0; this.heat = 0; this.grace = 0; this.power = 0; this.powerLeft = 0;
    this.pumpNeed = this.pumps; this.pumpCount = 0; this.pumpAge = 9; this.pumpLift = 0;
    this.prize = null; this.prizes = 0; this.time = 0; this.events = [];
    this.offTime = 0; this.freeTime = 0; this.redHold = 0; this.far = 0; this.chunk = 0; this.chunkRate = 0; this.landAt = -9;
    this.swing = 0; this.low = 0; this.high = 0; this.armedUp = true; this.pullClock = 0; this.lastPump = -9;
    this.stats = { on: 0, gold: 0, play: 0, err: 0, errN: 0, windows: [], redOk: 0, redLate: 0, reactRed: [], reactGrab: [], reactPull: [], perfect: 0, snaps: [] };
    this.dangerAt = -9; this.safeAt = -9; this.pullAt = -9; this.held = false; this.armed = false;
    this.clearTrick();
    this.t = this.merged(0);
  }

  // --- pequenas ajudas
  emit(type, extra) { this.events.push(Object.assign({ type }, extra)); }
  rnd(span) { return span[0] + (span[1] - span[0]) * this.rng(); }
  rndInt(span) { return span[0] + Math.floor(this.rng() * (span[1] - span[0] + 1)); }
  merged(i) { return Object.assign({}, this.trick.def, this.fish.rounds[Math.min(i, this.rounds - 1)]); }
  clearTrick() {
    this.m = {}; this.ghosts = []; this.goal = null; this.goalR = 0; this.center = null; this.radius = 0; this.spin = 0; this.crouch = 0; this.lean = 0; this.pull = 0;
    this.attached = false; this.stuck = false; this.rock = null; this.clouds = []; this.hidden = false; this.charge = null; this.airborne = false;
    this.tDanger = 0; this.edge = false; this.idle = false; this.good = false; this.gold = false;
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
    this.tDanger = v; if (v === 2) this.redHold = 0;
  }
  markDanger() { this.dangerAt = this.time; this.armed = this.holding; this.redHold = 0; }
  markSafe() { this.safeAt = this.time; this.landAt = this.time; this.freeTime = 0; this.offTime = 0; }

  // --- entradas
  press() {
    if (this.state !== 'fight' || this.holding) return;
    this.holding = true; this.offTime = 0; this.freeTime = 0;
    this.ring.x = this.paw.x; this.ring.y = this.paw.y; this.ringPrev.x = this.ring.x; this.ringPrev.y = this.ring.y;
    this.swing = 0; this.low = 0; this.armedUp = true;
    if (this.phase === 'wait') { this.beginRound(); this.setPhase('play', 0); return; }
    if (this.danger === 0 && this.safeAt >= 0 && this.phase === 'play') {
      const late = this.time - this.safeAt;
      if (late < 3) this.stats.reactGrab.push(+late.toFixed(3));
      if (this.t.bonus && late <= 0.35) { this.addTire(this.t.bonus); this.power = Math.min(1, this.power + 0.1); this.stats.perfect++; this.emit('perfect'); }
      this.safeAt = -9;
    }
  }

  /** O dedo andou (u de argola). Devolve verdadeiro quando completou um puxão. */
  move(dx, dy) {
    if (this.state !== 'fight' || !this.holding) return false;
    if (this.phase !== 'pull') {
      this.ring.x = clamp(this.ring.x + dx, -BASE.ringX, BASE.ringX);
      this.ring.y = clamp(this.ring.y + dy, -BASE.ringY, BASE.ringY);
      return false;
    }
    const p = BASE.pull;
    this.swing += dy;
    if (this.armedUp) {
      this.low = Math.max(this.low, this.swing);
      this.pumpLift = clamp((this.low - this.swing) / p.rise, 0, 1);
      if (this.low - this.swing >= p.rise && this.pullClock - this.lastPump >= p.gap && this.pumpCount < this.pumpNeed) {
        this.armedUp = false; this.high = this.swing; this.lastPump = this.pullClock;
        if (this.pumpCount === 0) this.stats.reactPull.push(+(this.time - this.pullAt).toFixed(3));
        this.pumpCount++; this.pumpAge = 0; this.chunk += 1; this.chunkRate = this.chunk / p.seconds;
        this.emit('pump', { n: this.pumpCount, of: this.pumpNeed });
        return true;
      }
    } else {
      this.high = Math.min(this.high, this.swing);
      if (this.swing - this.high >= p.back) { this.armedUp = true; this.low = this.swing; }
    }
    return false;
  }

  release() {
    if (this.state !== 'fight' || !this.holding) return;
    this.holding = false; this.offTime = 0; this.on = false; this.gold = false;
    if (this.armed && this.danger > 0) {
      this.stats.reactRed.push(+(this.time - this.dangerAt).toFixed(3));
      if (this.redHold <= this.tolerance()) {
        this.stats.redOk++; this.power = Math.min(1, this.power + BASE.letGoPower); this.bonusNext = true; this.emit('letgo');
      }
      this.armed = false;
    }
  }

  /** Patinha do Tiro cheia: puxa dois pedaços e deixa o peixe lento por um tempo. */
  tapDog() {
    if (this.state !== 'fight' || this.power < 1 || this.phase === 'wait') return false;
    this.power = 0; this.powerLeft = BASE.power.seconds; this.chunk += Math.min(BASE.power.pumps, Math.max(0, this.length - this.chunk));
    this.chunkRate = this.chunk / 0.5; this.emit('power'); return true;
  }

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
    this.setPhase('pull', this.fish.pullSeconds); this.tire = 1; this.prize = null;
    this.pumpCount = 0; this.pumpNeed = Math.min(this.pumps, Math.ceil(this.length - 0.02)); this.pullClock = 0; this.lastPump = -9;
    this.swing = 0; this.low = 0; this.armedUp = true; this.pullAt = this.time; this.emit('pull', { of: this.pumpNeed });
  }

  endPull() {
    const full = this.pumpCount >= this.pumpNeed;
    this.stats.windows.push([this.pumpCount, this.pumpNeed]);
    if (full) this.power = Math.min(1, this.power + BASE.fullPower);
    const next = clamp(Math.floor((this.total - this.length) / this.pumps + BASE.stageRound), 0, this.rounds - 1);
    this.stage = Math.max(this.stage, next); this.tire = 0; this.fury = true;
    this.ring.x = this.ringPrev.x = this.paw.x; this.ring.y = this.ringPrev.y = this.paw.y;
    this.warn(BASE.furyWarn); this.emit('fury', { stage: this.stage, full });
  }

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
    if (!this.armedUp || this.phase !== 'pull') this.pumpLift = toward(this.pumpLift, 0, dt / 0.12);
    this.phaseLeft = Math.max(0, this.phaseLeft - dt);

    if (this.phase === 'warn' && this.phaseLeft <= 0) { this.setPhase('red', this.rnd(BASE.red)); this.redHold = 0; this.emit('red'); }
    else if (this.phase === 'red' && this.phaseLeft <= 0) this.endRed();
    else if (this.phase === 'rest' && this.phaseLeft <= 0) this.setPhase('play', 0);

    if (this.phase === 'play') {
      this.good = false; if (!this.attached) this.gold = false;
      this.trick.step(this, dt, this.d.speed * (powered ? BASE.power.slow : 1));
      this.contact(dt); this.stepPrize(dt);
    } else if (this.phase === 'pull') {
      pointToward(this.paw, { x: 0, y: 0 }, 420 * dt); this.pullClock += dt; this.tire = this.phaseLeft / this.phaseDur; this.pull = 0;
      this.on = this.holding;
    } else if (this.phase !== 'wait') {
      if (this.fury) pointToward(this.paw, { x: 0, y: 0 }, 260 * dt);
      this.pull = this.phase === 'red' ? 1 : 0.4; this.good = this.on = this.gold = false;
      if (this.prize) this.stepPrize(dt);
    }
    this.accounts(dt, powered);
  }

  endRed() {
    const fury = this.fury; this.fury = false; this.markSafe(); this.setPhase('rest', BASE.rest); this.emit('safe');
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
        if (this.fish.trick !== 'stuck') this.addTire(dt / breath * (this.gold ? BASE.goldMult : 1));
        cooling = this.gold ? BASE.coolGold : BASE.coolOn; this.offTime = 0;
        if (this.gold) this.power = Math.min(1, this.power + BASE.goldPower * dt);
      } else if (this.fish.trick === 'tug') {
        if (this.edge) { heating = this.t.edgeHeat; flee = BASE.offFlee; this.lastFail = 'edge'; } else cooling = BASE.coolOn;
      } else if (this.fish.trick === 'stuck') {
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
        if (this.redHold > this.tolerance()) { heating = this.phase === 'red' ? BASE.redHeat : this.t.heat; this.lastFail = 'red'; if (!this.lateCounted) { this.lateCounted = true; this.stats.redLate++; } }
      } else cooling = BASE.coolFree;
    } else if (!this.holding) cooling = BASE.coolFree;
    if (danger !== 2) this.lateCounted = false;

    if (powered) { flee = 0; heating = 0; }
    if (this.chunk > 0) { const bite = Math.min(this.chunk, this.chunkRate * dt); this.chunk -= bite; this.length -= bite; if (this.chunk < 1e-6) this.chunk = 0; }
    this.length = Math.min(this.length + flee * dt, this.total * BASE.lineMax);
    if (heating > 0) { if (this.grace <= 0) this.heat += heating * this.d.heat * this.fish.heat * BASE.stageHeat[Math.min(this.stage, 2)] * dt; } else this.heat = Math.max(0, this.heat - cooling * dt);
    this.fleeing = flee > 0;

    if (this.length <= 0.02) { if (this.phase === 'pull') this.stats.windows.push([this.pumpCount, this.pumpNeed]); this.length = 0; this.state = 'won'; this.emit('won'); return; }
    if (this.heat >= 1) { this.snap(); if (this.state !== 'fight') return; }
    this.far = this.length >= this.total * BASE.lineMax - 0.05 ? this.far + dt : 0;
    if (this.far >= BASE.farSeconds) return this.lose('far');
    if (this.time >= BASE.maxSeconds) return this.lose('time');

    if (this.phase === 'pull') {
      if (this.chunk <= 0 && (this.pumpCount >= this.pumpNeed || this.phaseLeft <= 0)) this.endPull();
    } else if (this.phase === 'play') {
      if (this.tire >= 1 && this.tDanger === 0) this.beginPull();
      else if (this.redsLeft > 0 && this.tire >= this.redAt && this.trick.calm(this)) { this.redsLeft--; this.warn(BASE.warn); }
    }
  }

  snap() {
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
      const side = this.paw.x > 0 ? -1 : 1, x = side * this.rnd(this.attached ? [44, 62] : [52, 84]);
      this.prize = { x, y: p.from, base: x, t: 0, prev: { x, y: p.from } }; this.prizeOn = false; this.emit('prize'); return;
    }
    const b = this.prize;
    b.prev = { x: b.x, y: b.y }; b.t += dt; b.y -= p.speed * dt; b.x = b.base + 6 * Math.sin(b.t * 3);
    if (this.holding && dist(b, this.grip) <= p.reach) { this.prizes++; this.emit('prizeGot', { x: b.x, y: b.y }); this.prize = null; } else if (b.y < p.to) { this.emit('prizeGone', { x: b.x, y: b.y }); this.prize = null; }
  }

  stars() { return this.state !== 'won' ? 0 : this.knots >= this.knotsMax ? 3 : this.knots >= this.knotsMax - 1 ? 2 : 1; }

  report() {
    const s = this.stats;
    return { fish: this.id, diff: this.diff, seed: this.seed, won: this.state === 'won', reason: this.reason, lastFail: this.lastFail, seconds: +this.time.toFixed(1), stars: this.stars(),
      knots: this.knots, stage: this.stage, prizes: this.prizes, on: +(s.on / Math.max(0.1, s.play)).toFixed(2), gold: +(s.gold / Math.max(0.1, s.play)).toFixed(2), err: s.errN ? +(s.err / s.errN).toFixed(1) : null,
      windows: s.windows, redOk: s.redOk, redLate: s.redLate, reactRed: s.reactRed, reactGrab: s.reactGrab, reactPull: s.reactPull, perfect: s.perfect, snaps: s.snaps };
  }
}

const api = { Duel, FISH, DIFF, BASE, STEP, TRICKS };
if (typeof module !== 'undefined' && module.exports) module.exports = api; else self.Briga = api;
}
