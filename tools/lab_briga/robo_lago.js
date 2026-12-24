'use strict';
// Robôs da lagoa (lago.js) e conferências do motor.
// node tools/lab_briga/robo_lago.js [--rounds=200] [--diff=normal] [--bot=vitor] [--fish=carpa] | --teste [--parte=calmo|normal|bravo|fisica]
const { Lake, FISH, BAITS, BASE, STEP, Rope, Camera, dancePath } = require('./lago.js');

// O robô só mexe um dedo: vê a isca e a patinha com atraso (`eye`), corrige com velocidade máxima (`speed`, em u de tela por segundo),
// treme (`shake`), larga o dedo quando chega na beirada (`lift`), solta no vermelho (`red`) e toca no azul (`bite`).
const BOTS = {
  iniciante: { eye: 0.26, k: 5, speed: 420, shake: 9, lift: 0.3, red: [0.62, 0.14], lapse: 0.12, back: 0.6, bite: [0.9, 0.2], start: 1.6 },
  // primeira vez de verdade (partidas do Vitor em 24/12: na patinha 44 a 78%, uma a quatro fugas)
  perdido: { eye: 0.42, k: 4, speed: 200, shake: 30, lift: 0.4, red: [0.72, 0.16], lapse: 0.2, back: 0.8, bite: [1.2, 0.3], start: 1.8 },
  vitor: { eye: 0.18, k: 7, speed: 700, shake: 6, lift: 0.2, red: [0.52, 0.11], lapse: 0.06, back: 0.42, bite: [0.6, 0.14], start: 0.9 },
  medio: { eye: 0.2, k: 6.5, speed: 600, shake: 6, lift: 0.22, red: [0.5, 0.1], lapse: 0.06, back: 0.45, bite: [0.62, 0.14], start: 1 },
  bom: { eye: 0.13, k: 9, speed: 1000, shake: 3, lift: 0.14, red: [0.36, 0.07], lapse: 0.01, back: 0.28, bite: [0.42, 0.08], start: 0.6 },
  so_encosta: { tapOnly: true }, parado: { none: true }, afobado: { eye: 0.18, k: 7, speed: 700, shake: 6, lift: 0.2, neverLets: true, back: 0.3, bite: [0.5, 0.1], start: 0.6 },
};
const HELP = (process.argv.find((x) => x.startsWith('--ajuda=')) || '=').split('=')[1];
const CONTROL = (process.argv.find((x) => x.startsWith('--controle=')) || '=stick').split('=')[1];                  // stick | drag
function rngOf(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

class Bot {
  constructor(name, seed) { this.c = BOTS[name]; this.r = rngOf(seed * 7907 + 3); this.down = this.c.start || 1; this.up = -1; this.seen = []; this.spent = 0; this.wave = this.r() * 6; this.want = null; this.was = ''; }
  gauss() { return Math.sqrt(-2 * Math.log(1 - this.r())) * Math.cos(2 * Math.PI * this.r()); }
  think(d) {
    const c = this.c, t = d.time;
    if (c.none) return;
    if (c.tapOnly) { if (!this.once && t > 0.5) { this.once = true; d.press(); d.release(); } return; }
    if (d.phase === 'bite') { if (this.was !== 'bite') this.touchAt = t + Math.max(0.2, c.bite[0] + this.gauss() * c.bite[1]); this.was = 'bite'; if (t >= this.touchAt) d.press(); return; }
    this.was = d.phase;
    const call = d.call, danger = d.danger;
    if (danger > 0) {
      if (!this.alarm) { this.alarm = true; this.up = c.neverLets ? 1e9 : t + Math.max(0.14, c.red[0] + this.gauss() * c.red[1]) + (this.r() < c.lapse ? 0.45 : 0); }
      if (d.holding && t >= this.up) d.release();
      if (!d.holding) this.down = 1e9; return;
    }
    if (this.alarm) { this.alarm = false; this.down = t + c.back * (0.7 + 0.6 * this.r()); }
    // aonde levar a isca: a patinha (com atraso de olho) ou o peixe que quer
    let goal;
    if (call) goal = { x: call.paw.x, y: call.paw.y - BASE.hang };
    else {
      let best = null, d0 = 1e9;
      for (const f of d.fish) if (f.front && f.rest <= 0 && (!d.want || f.id === d.want)) { const q = Math.hypot(f.x - d.bait.x, f.y - d.bait.y); if (q < d0) { d0 = q; best = f; } }
      goal = best ? { x: best.x + (best.x < d.bait.x ? 70 : -70), y: best.y - 14 } : { x: 180, y: (d.box.top + d.box.bottom) / 2 };
    }
    this.seen.push([t, goal.x, goal.y]); while (this.seen.length > 2 && this.seen[1][0] <= t - c.eye) this.seen.shift();
    const g = this.seen[0];
    if (d.control === 'stick') return this.thumb(d, g, t);
    if (!d.holding) { if (t >= this.down) { d.press(); this.spent = 0; } return; }
    this.wave += STEP * 5;
    let vx = (g[1] + Math.sin(this.wave) * c.shake - d.target.x) * c.k / BASE.gain, vy = (g[2] + Math.cos(this.wave * 1.3) * c.shake - d.target.y) * c.k / BASE.gain;
    const l = Math.hypot(vx, vy); if (l > c.speed) { vx *= c.speed / l; vy *= c.speed / l; }
    d.move(vx * STEP, vy * STEP); this.spent += vy * STEP;
    if (Math.abs(this.spent) > 300) { d.release(); this.down = t + c.lift; }                 // acabou a tela: levanta o dedo e volta
  }
}
/** Polegar no joystick: aponta para onde quer ir (com o atraso do olho), mexe com velocidade limitada e treme no ângulo. */
Bot.prototype.thumb = function (d, g, t) {
  const c = this.c;
  if (!d.holding) { if (t >= this.down) { d.press(); this.tx = this.ty = 0; } return; }
  this.wave += STEP * 5;
  const ex = g[1] - d.bait.x, ey = g[2] - d.bait.y, dist = Math.hypot(ex, ey), ang = Math.atan2(ey, ex) + Math.sin(this.wave * 0.7) * c.shake * 0.028, m = Math.min(1, dist < 10 ? 0 : 0.25 + dist / 62);
  const wx = Math.cos(ang) * m, wy = Math.sin(ang) * m, mx = wx - this.tx, my = wy - this.ty, l = Math.hypot(mx, my), step = c.speed / 44 * STEP * 0.8;      // 44 u = raio do joystick
  this.tx += l > step ? mx / l * step : mx; this.ty += l > step ? my / l * step : my; d.stick(this.tx, this.ty);
};
function play(id, bot, diff, seed, limit = 90, control = CONTROL, help = HELP) { const d = new Lake({ fish: id, diff, seed, control, help }), b = new Bot(bot, seed); while (d.state === 'lake' && d.time < limit) { b.think(d); d.step(); d.events.length = 0; } return d; }

function measure(id, bot, diff, n) {
  let ok = 0, clean = 0, scares = 0, lost = 0, perfect = 0, on = 0, wrong = 0; const secs = [], call = [];
  for (let s = 1; s <= n; s++) { const r = play(id, bot, diff, s * 17 + id.length).report(); if (r.hooked) { ok++; secs.push(r.seconds); if (r.fish !== id) wrong++; } if (r.callAt) call.push(r.callAt); clean += r.clean; scares += r.scares; lost += r.lost; perfect += r.perfectHook; on += r.on; }
  const q = (a, k) => { a.sort((x, y) => x - y); return a.length ? a[Math.floor(k * (a.length - 1))].toFixed(1) : '-'; };
  return `${diff.padEnd(6)} ${id.padEnd(9)} ${bot.padEnd(9)} morde ${String(Math.round(100 * ok / n)).padStart(3)}%  limpo ${String(Math.round(100 * clean / n)).padStart(3)}%  ${q(secs, .5)}s (${q(secs, .1)}-${q(secs, .9)})  dança começa ${q(call, .5)}s  na patinha ${Math.round(100 * on / n)}%  desistiu ${(lost / n).toFixed(2)}  sustos ${(scares / n).toFixed(2)}  outro peixe ${Math.round(100 * wrong / Math.max(1, ok))}%  perfeito ${Math.round(100 * perfect / n)}%`;
}

/** `part`: 'calmo' | 'normal' | 'bravo' (robôs) | 'fisica'; vazio = tudo. */
function test(part) {
  const fails = [], check = (ok, text) => { if (!ok) fails.push(text); };
  for (const id of Object.keys(FISH)) for (const diff of ['calmo', 'normal', 'bravo'].filter((d) => !part || d === part)) {
    let got = 0, still = 0, lazy = 0;
    for (let s = 1; s <= 30; s++) {
      const a = play(id, 'vitor', diff, s), b = play(id, 'vitor', diff, s);
      check(JSON.stringify(a.report()) === JSON.stringify(b.report()), `${id} ${diff}: mesma semente deu outra partida`);
      got += a.state === 'hooked';
      still += play(id, 'parado', diff, s, 25).state === 'hooked'; lazy += play(id, 'so_encosta', diff, s, 40).state === 'hooked';
    }
    check(got >= 27, `${id} ${diff}: o robô Vitor só chamou ${got}/30`);
    check(still === 0, `${id} ${diff}: sem tocar pegou ${still}`); check(lazy === 0, `${id} ${diff}: só encostando pegou ${lazy}`);
  }
  if (part && part !== 'fisica') return end(part, fails);
  // caminhos sempre dentro da faixa e da tela, de qualquer lugar
  const rnd = rngOf(9);
  for (const id of Object.keys(FISH)) for (let i = 0; i < 300; i++) {
    const [top, bottom] = BASE.bands[FISH[id].band], o = { x: 30 + rnd() * 300, y: top - 20 + rnd() * (bottom - top + 30) }, rock = id === 'cascudo' ? { x: 130 + rnd() * 100, y: top + 74 + rnd() * (bottom - top - 146) } : null;
    const p = dancePath(id, o, { top, bottom }, rock);
    const inside = p.pts.filter((q) => q.x >= 44 && q.x <= 316 && q.y >= top && q.y <= bottom).length; check(inside > p.pts.length * 0.7, `${id}: só ${inside}/${p.pts.length} dentro`);
    for (const q of p.pts) { check(q.x >= 28 && q.x <= 332 && q.y >= top - 22 && q.y <= bottom + 12, `${id}: caminho fora ${q.x.toFixed(0)},${(q.y - top).toFixed(0)}`); check(Number.isFinite(q.x + q.y), `${id}: número ruim`); }
    let jump = 0; for (let k = 1; k < p.pts.length; k++) jump = Math.max(jump, Math.hypot(p.pts[k].x - p.pts[k - 1].x, p.pts[k].y - p.pts[k - 1].y)); check(jump < 30, `${id}: salto de ${jump.toFixed(0)}`);
    check(p.total > 90 && p.total < 700, `${id}: tamanho ${p.total.toFixed(0)}`);
  }
  // a mão manda: a isca responde no mesmo passo, com atraso pequeno e sem tranco
  {
    const d = new Lake({ bait: 'dough', seed: 4, control: 'drag' }); d.fish.length = 0; d.press(); let worst = 0, first = -1, y0 = d.bait.y;
    for (let i = 0; i < 40; i++) { d.move(0, 6); d.step(); if (first < 0 && d.bait.y > y0 + 0.5) first = i; if (i > 14) worst = Math.max(worst, d.target.y - d.bait.y); }
    check(first <= 2, `isca demorou ${first} quadros para responder`); check(worst < 6 * 60 * BASE.gain * 0.12, `isca atrasa ${worst.toFixed(0)} u`);
    const v0 = d.vel.y; d.release(); let acc = 0, v = v0, path = d.bait.y; for (let i = 0; i < 60; i++) { d.step(); acc = Math.max(acc, Math.abs(d.vel.y - v) / STEP); v = d.vel.y; } check(d.bait.y - path > 60, `soltou no embalo e só andou ${(d.bait.y - path).toFixed(0)}`); check(acc < 6500, `tranco ao soltar ${acc.toFixed(0)}`);
  }
  // joystick: responde na hora, desce direto até o fundo segurando, para macio ao soltar
  {
    const d = new Lake({ bait: 'lure', seed: 4 }); d.fish.length = 0; d.press(); let first = -1, acc = 0, v = 0, y0 = d.bait.y, bottom = 0;
    for (let i = 0; i < 60 * 5; i++) { d.stick(0, 1); d.step(); if (first < 0 && d.bait.y > y0 + 0.5) first = i; acc = Math.max(acc, Math.abs(d.vel.y - v) / STEP); v = d.vel.y; if (!bottom && d.bait.y > 940) bottom = d.time; }
    check(first <= 4, `joystick demorou ${first} quadros`); check(bottom > 0 && bottom < 3.2, `até o fundo em ${bottom.toFixed(1)} s`); check(acc < 9000, `tranco no joystick ${acc.toFixed(0)}`);
    const e = new Lake({ bait: 'dough', seed: 4 }); e.fish.length = 0; e.press(); for (let i = 0; i < 70; i++) { e.stick(0, 1); e.step(); } for (let i = 0; i < 12; i++) { e.stick(1, 0); e.step(); } const x = e.bait.x; e.release(); for (let i = 0; i < 30; i++) e.step(); check(e.bait.x - x > 8 && e.bait.x - x < 90, `soltou e andou ${(e.bait.x - x).toFixed(0)}`);
    console.log(`  joystick: responde em ${first + 1} quadros, fundo em ${bottom.toFixed(1)} s`);
  }
  // só encostar também desce, macio, até o meio da faixa de cada isca
  for (const bait of Object.keys(BAITS)) {
    const d = new Lake({ bait, seed: 3 }); d.fish.length = 0; d.press(); d.release(); let v = 0, acc = 0, back = 0, at = 0;
    for (let i = 0; i < 60 * 12; i++) { const y = d.bait.y; d.step(); if (d.bait.y < y - 0.4 && i > 8) back++; if (d.phase === "water" && d.bait.y > 12) acc = Math.max(acc, Math.abs(d.vel.y - v) / STEP); v = d.vel.y; if (!at && d.bait.y > d.box.top + 20) at = d.time; }
    const [top, bottom] = BASE.bands[BAITS[bait]]; check(d.bait.y > top && d.bait.y < bottom, `${bait}: parou em ${d.bait.y.toFixed(0)}`); check(back < 12, `${bait}: subiu de volta ${back}`); check(acc < 4200, `${bait}: descida com tranco ${acc.toFixed(0)}`);
    console.log(`  ${bait}: chega na faixa em ${at.toFixed(1)} s sozinha, para em ${d.bait.y.toFixed(0)}`);
  }
  // corda e câmera: sem número ruim, isca sempre na tela
  for (const H of [640, 694, 780, 860]) {
    const surface = Math.round(H * 0.317), d = new Lake({ bait: 'lure', seed: 2 }), r = new Rope(), c = new Camera(), b = new Bot('bom', 2);
    for (let i = 0; i < 60 * 30 && d.state === 'lake'; i++) { b.think(d); d.step(); d.events.length = 0; c.step(d.bait, d.vel, H, surface); r.step({ x: 170, y: -150 }, d.bait); const sy = d.bait.y + surface - c.y; check(sy > 40 && sy < H - 150, `isca fora da tela ${sy.toFixed(0)} de ${H}`); for (const q of r.p) check(Number.isFinite(q.x + q.y) && Math.abs(q.x) < 900, 'corda explodiu'); }
  }
  // trocar a isca lá do fundo: a linha sobe rápido e sem tranco, e só quem gosta dela fica na frente
  {
    const d = new Lake({ bait: 'lure', seed: 6 }); d.press(); d.release(); for (let i = 0; i < 60 * 5; i++) d.step(); const from = d.bait.y; check(from > 700, `não desceu: ${from.toFixed(0)}`);
    d.setBait('worm'); let t = 0; while (d.phase !== 'air' && t < 600) { d.step(); t++; } check(t < 90, `recolher demorou ${(t / 60).toFixed(1)} s`); for (let i = 0; i < 60; i++) d.step(); check(Math.abs(d.bait.y - BASE.rest.y) < 2, 'não voltou para a vara');
    check(d.fish.every((f) => f.front === (FISH[f.id].band === 'raso')), 'quem está na frente'); check(d.fish.filter((f) => f.front).length === 3, 'três na frente');
  }
  end(part, fails);
}
function end(part, fails) {
  console.log(fails.length ? `LAGO ${part || ''}: ${fails.length} FALHAS\n${[...new Set(fails)].slice(0, 24).join('\n')}` : `LAGO ${part || ''}: PASS`);
  process.exitCode = fails.length ? 1 : 0;
}

if (require.main === module) {
  const arg = (k, v) => { const a = process.argv.find((x) => x.startsWith(`--${k}=`)); return a ? a.split('=')[1] : v; };
  if (process.argv.includes('--teste')) test(arg('parte', ''));
  else for (const diff of arg('diff', 'calmo,normal,bravo').split(',')) for (const id of arg('fish', Object.keys(FISH).join(',')).split(',')) for (const bot of arg('bot', 'vitor').split(',')) console.log(measure(id, bot, diff, +arg('rounds', 200)));
}
module.exports = { Bot, play, measure };
