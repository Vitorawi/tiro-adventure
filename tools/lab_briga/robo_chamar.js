'use strict';
// Robôs de "chamar o peixe" e conferências do motor chamar.js.
// node tools/lab_briga/robo_chamar.js [--rounds=300] [--diff=normal] [--bot=vitor] [--fish=carpa] | --teste
const { Call, CALLS, BASE, STEP } = require('./chamar.js');

// red: reação ao "vai olhar" (média, desvio); lapse: chance de vacilar 0,45 s; early: solta antes quando dá para contar;
// grab: demora para voltar a segurar; bite: demora para tocar quando ele morde; rate: toques por segundo; rush: solta e já segura de novo.
const BOTS = {
  iniciante: { red: [0.62, 0.14], lapse: 0.12, early: 0.2, grab: 0.7, bite: [0.9, 0.2], rate: 4 },
  vitor: { red: [0.56, 0.12], lapse: 0.08, early: 0.45, grab: 0.45, bite: [0.62, 0.15], rate: 6.2 },
  medio: { red: [0.5, 0.1], lapse: 0.06, early: 0.6, grab: 0.4, bite: [0.6, 0.14], rate: 5.4 },
  bom: { red: [0.38, 0.07], lapse: 0.02, early: 0.85, grab: 0.28, bite: [0.42, 0.09], rate: 7 },
  so_segura: { hold: true }, nunca: { none: true }, picotado: { chop: true, bite: [0.6, 0.1], red: [0.5, 0.1] },
};
function rngOf(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

class Bot {
  constructor(name, seed) { this.c = BOTS[name]; this.r = rngOf(seed * 7907 + 3); this.pressAt = 0.7; this.releaseAt = -1; this.was = ''; this.beat = 0; }
  gauss() { return Math.sqrt(-2 * Math.log(1 - this.r())) * Math.cos(2 * Math.PI * this.r()); }
  think(d) {
    const c = this.c;
    if (c.none) return;
    if (c.hold) { if (!d.holding && !d.blue) d.press(); return; }
    const fresh = d.phase !== this.was; this.was = d.phase;
    if (fresh) {
      if (d.phase === 'warn') this.releaseAt = d.time + Math.max(0.14, c.red[0] + this.gauss() * c.red[1]) + (this.r() < (c.lapse || 0) ? 0.45 : 0);
      if (d.phase === 'go') this.pressAt = d.time + Math.max(0.1, (c.grab || 0.4) * (0.7 + 0.6 * this.r()));
      if (d.phase === 'bite') this.pressAt = d.time + Math.max(0.2, c.bite[0] + this.gauss() * c.bite[1]);
      if (d.phase === 'rock') this.pressAt = d.time + 0.45;
      if (d.phase === 'scared') this.releaseAt = d.time + 0.35;
    }
    if (d.phase === 'warn' || d.phase === 'look' || d.phase === 'scared') { if (d.holding && d.time >= this.releaseAt) d.release(); return; }
    if (d.phase === 'bite') { if (d.time >= this.pressAt) d.press(); return; }
    if (d.phase === 'rock') { if (d.time < this.pressAt) return; this.beat += STEP * c.rate; if (this.beat % 1 < 0.45) { if (!d.holding) d.press(); } else d.release(); return; }
    if (c.chop) { this.beat += STEP * 3; if (this.beat % 1 < 0.5) { if (!d.holding) d.press(); } else d.release(); return; }
    // a tilápia conta: quem joga solta no três
    if (d.def.way === 'count' && d.holding && d.beatNow === 3 && !this.three) { this.three = true; if (this.r() < c.early) { d.release(); this.pressAt = d.time + 9; this.waitLook = true; } }
    if (d.beatNow < 3) this.three = false;
    if (this.waitLook) { this.waitLook = false; this.pressAt = d.time + 0.5; }
    if (!d.holding && d.time >= this.pressAt) d.press();
  }
}
function play(id, bot, diff, seed) { const d = new Call(id, { diff, seed }), b = new Bot(bot, seed); while (d.state === 'call') { b.think(d); d.step(); d.events.length = 0; } return d; }

function measure(id, bot, diff, n) {
  let ok = 0, clean = 0, scares = 0, looks = 0, perfect = 0, held = 0; const secs = [];
  for (let s = 1; s <= n; s++) { const r = play(id, bot, diff, s * 17 + id.length).report(); if (r.hooked) { ok++; secs.push(r.seconds); } clean += r.clean; scares += r.scares; looks += r.looks; perfect += r.perfectHook; held += r.held; }
  secs.sort((a, b) => a - b); const q = (k) => (secs.length ? secs[Math.floor(k * (secs.length - 1))].toFixed(1) : '-');
  return `${diff.padEnd(6)} ${id.padEnd(9)} ${bot.padEnd(9)} morde ${String(Math.round(100 * ok / n)).padStart(3)}%  limpo ${String(Math.round(100 * clean / n)).padStart(3)}%  ${q(.5)}s (${q(.1)}-${q(.9)})  sustos ${(scares / n).toFixed(2)}  olhares ${(looks / n).toFixed(1)}  segurando ${(held / n).toFixed(1)}s  perfeito ${Math.round(100 * perfect / n)}%`;
}

function test() {
  const fails = [], check = (ok, text) => { if (!ok) fails.push(text); };
  for (const id of Object.keys(CALLS)) for (const diff of ['calmo', 'normal', 'bravo']) {
    let steady = 0, never = 0, chop = 0;
    for (let s = 1; s <= 40; s++) {
      const a = play(id, 'vitor', diff, s), b = play(id, 'vitor', diff, s);
      check(JSON.stringify(a.report()) === JSON.stringify(b.report()), `${id} ${diff}: mesma semente deu outra partida`);
      check(a.stats.looks + a.stats.fakes >= 1, `${id} ${diff} ${s}: nunca olhou`);
      steady += play(id, 'so_segura', diff, s).state === 'hooked'; never += play(id, 'nunca', diff, s).state === 'hooked';
    }
    check(steady === 0, `${id} ${diff}: só segurar pegou ${steady}`); check(never === 0, `${id} ${diff}: não tocar pegou ${never}`);
    // o aviso sempre vem antes do olhar, com tempo de gente
    const d = new Call(id, { diff, seed: 5 }); d.press(); let warnAt = -1;
    for (let i = 0; i < 4000 && d.state === 'call'; i++) { d.step(); for (const e of d.events.splice(0)) { if (e.type === 'warn') warnAt = d.time; if (e.type === 'look' && !d.def.blinks) check(d.time - warnAt >= 0.42, `${id} ${diff}: aviso curto ${(d.time - warnAt).toFixed(2)}`); } if (d.phase === 'warn' && d.holding) d.release(); if (d.phase === 'go' && !d.holding) d.press(); if (d.phase === 'rock') d.tap(); if (d.phase === 'bite') d.tap(); }
    check(d.state === 'hooked', `${id} ${diff}: jogador perfeito não pegou (${d.phase} ${d.far.toFixed(2)})`);
    check(d.stats.scares === 0, `${id} ${diff}: jogador perfeito assustou ${d.stats.scares}`);
  }
  console.log(fails.length ? `CHAMAR: ${fails.length} FALHAS\n${[...new Set(fails)].slice(0, 20).join('\n')}` : 'CHAMAR: PASS');
  process.exitCode = fails.length ? 1 : 0;
}

if (typeof require !== "undefined" && require.main === module) {
  const arg = (k, v) => { const a = process.argv.find((x) => x.startsWith(`--${k}=`)); return a ? a.split('=')[1] : v; };
  if (process.argv.includes('--teste')) test();
  else for (const diff of arg('diff', 'calmo,normal,bravo').split(',')) for (const id of arg('fish', Object.keys(CALLS).join(',')).split(',')) for (const bot of arg('bot', 'vitor').split(',')) console.log(measure(id, bot, diff, +arg('rounds', 300)));
}
module.exports = { Bot, play, measure };
