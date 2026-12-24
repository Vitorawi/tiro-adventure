'use strict';
// Robôs do laboratório da briga: jogam só com o que a tela mostra, com atraso, tremor e distração de gente.
// node tools/lab_briga/robo.js [--rounds=120] [--diff=normal] [--fish=pintado] [--bot=medio]
const { Duel, FISH, BASE, STEP } = require('./motor.js');

// delay/predict: atraso e o quanto ele prevê movimento liso; tremor (u); speed (u/s); noise: erro que cresce com a velocidade
// do dedo; blink: de quantos em quantos segundos se distrai por `gap` s; red: reação ao vermelho; lapse: chance de vacilar 0,45 s;
// rate: toques por segundo no azul; blue/grab: reação ao azul e a voltar a encostar; lieMiss: cai na mentira; shake: sacudidas/s.
const BOTS = {
  iniciante: { delay: 0.30, predict: 0.66, tremor: 12, speed: 330, noise: 0.16, blink: 4.5, gap: 0.4, red: [0.66, 0.14], lapse: 0.12, rate: 4.0, blue: 0.75, grab: 0.6, bubble: 0.2, early: 0.45, lieMiss: 0.35, shake: 4.4 },
  medio: { delay: 0.23, predict: 0.82, tremor: 8, speed: 460, noise: 0.11, blink: 8, gap: 0.32, red: [0.52, 0.10], lapse: 0.07, rate: 5.4, blue: 0.5, grab: 0.42, bubble: 0.5, early: 0.72, lieMiss: 0.15, shake: 5.8 },
  bom: { delay: 0.18, predict: 0.92, tremor: 5, speed: 620, noise: 0.07, blink: 16, gap: 0.25, red: [0.38, 0.07], lapse: 0.025, rate: 7.0, blue: 0.35, grab: 0.28, bubble: 0.8, early: 0.9, lieMiss: 0.05, shake: 7.4 },
  // ajustado às partidas reais do Vitor no laboratório (24/12): na patinha 46 a 61%, vermelho 0,6 s, 6 toques por segundo
  vitor: { delay: 0.28, predict: 0.68, tremor: 11, speed: 360, noise: 0.15, blink: 5, gap: 0.38, red: [0.6, 0.13], lapse: 0.08, rate: 6.2, blue: 0.35, grab: 0.45, bubble: 0.4, early: 0.5, lieMiss: 0.25, shake: 5.2 },
  so_segura: { hold: true }, nunca: { none: true },
};

function rngOf(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

class Bot {
  constructor(name, seed) {
    this.c = { ...BOTS[name] }; this.r = rngOf(seed * 104729 + 7);
    // cada partida é um dia: melhor ou pior que a média
    if (!this.c.hold && !this.c.none) {
      const day = 0.78 + 0.5 * this.r(), c = this.c;
      c.delay *= day; c.tremor *= day; c.noise *= day; c.gap *= day; c.blink /= day; c.lapse *= day; c.red = [c.red[0] * (0.7 + 0.3 * day), c.red[1]]; c.grab *= day; c.blue *= day; c.rate /= Math.sqrt(day); c.shake /= Math.sqrt(day);
    }
    this.hist = []; this.sync = false; this.hopKey = ''; this.fog = { x: 0, left: 0 }; this.mem = []; this.shake = { x: 0, y: 0 }; this.shakeTo = { x: 0, y: 0 }; this.shakeLeft = 0;
    this.blinkAt = 2 + this.r() * 6; this.blinkEnd = -1; this.bias = 0; this.releaseAt = -1; this.pressAt = 0.6; this.swipe = 0; this.pullFrom = -1; this.lie = null; this.wantPrize = null; this.wasDanger = 0; this.tapping = false;
  }
  gauss() { return Math.sqrt(-2 * Math.log(1 - this.r())) * Math.cos(2 * Math.PI * this.r()); }

  /** Bate o dedo na tela no ritmo dele. */
  beat(d) {
    this.swipe += STEP * this.c.rate;
    if (this.swipe % 1 < 0.45) { if (!d.holding) d.press(); } else if (d.holding) d.release();
  }

  think(d) {
    const c = this.c;
    if (c.none) return;
    if (c.hold) { if (!d.holding) d.press(); return; }
    // o que ele viu (com atraso)
    this.mem.push({ x: d.paw.x, y: d.paw.y, vx: (d.paw.x - d.pawPrev.x) / STEP, vy: (d.paw.y - d.pawPrev.y) / STEP, ghosts: d.ghosts.map((g) => ({ ...g })), hidden: d.hidden, goal: d.goal && d.goal.x, stuck: d.stuck, phase: d.phase, prize: d.prize && { x: d.prize.x, y: d.prize.y }, air: d.m.mode === 'hop' });
    const late = Math.round(c.delay / STEP);
    if (this.mem.length > late + 1) this.mem.shift();
    const seen = this.mem[0];
    this.shakeLeft -= STEP;
    if (this.shakeLeft <= 0) { this.shakeLeft = 0.12 + 0.18 * this.r(); const a = this.r() * 6.283, m = this.r() * c.tremor; this.shakeTo = { x: Math.cos(a) * m, y: Math.sin(a) * m }; }
    const k = Math.min(1, 90 * STEP / Math.max(1, Math.hypot(this.shakeTo.x - this.shake.x, this.shakeTo.y - this.shake.y)));
    this.shake.x += (this.shakeTo.x - this.shake.x) * k; this.shake.y += (this.shakeTo.y - this.shake.y) * k;

    const danger = d.danger;
    if (danger > 0 && this.wasDanger === 0) {
      const lapse = this.r() < c.lapse ? 0.45 : 0;
      // o aviso é claro; quem joga solta depois de reagir (no choque e no salto, sabe que vem e espera um pouco)
      // nas faíscas dá para contar e soltar no ritmo: quem joga adianta um terço da reação
      this.releaseAt = d.time + Math.max(0.12, c.red[0] * (d.charge ? 0.67 : 1) + this.gauss() * c.red[1]) + lapse;
      this.pressAt = -1;
    }
    if (danger === 0 && this.wasDanger > 0) this.pressAt = d.time + Math.max(0.08, c.grab * (0.7 + 0.6 * this.r()));
    this.wasDanger = danger;
    if (danger > 0) {
      // até perceber, quem batia continua batendo e quem segurava continua segurando
      if (d.time < this.releaseAt) { if (this.tapping) this.beat(d); return; }
      this.tapping = false; if (d.holding) d.release();
      return;
    }
    if (d.phase === 'pull') {
      if (this.pullFrom < 0) { this.pullFrom = d.time + c.blue * (0.8 + 0.5 * this.r()); this.tapping = false; }
      if (d.time >= this.pullFrom) { this.tapping = true; this.beat(d); }
      return;
    }
    this.pullFrom = -1;
    if (!d.holding) {
      if (this.pressAt < 0) this.pressAt = d.time + c.grab;
      if (d.time >= this.pressAt) { d.press(); this.pressAt = -1; }
      return;
    }
    if (d.phase !== 'play') return;

    // distração: o dedo para por um instante
    if (d.time > this.blinkAt) { this.blinkEnd = d.time + c.gap * (0.6 + 0.8 * this.r()); this.blinkAt = this.blinkEnd + c.blink * (0.5 + this.r()); }
    if (d.time < this.blinkEnd) return;
    let goal;
    if (d.style === 'stuck') {
      if (seen.stuck) { this.swipe += STEP * c.shake / 2; const s = Math.sin(this.swipe * Math.PI * 2); d.move(s * 30 * c.shake * STEP * 3.1, 0); } else d.move((0 - d.ring.x) * 0.1, 0);
      return;
    }
    if (d.style === 'tug') {
      // puxa contra a sobra: posição + velocidade + a força do peixe que ele foi sentindo
      const target = seen.goal || 0, off = seen.x + seen.vx * c.delay * c.predict - target;
      this.bias = Math.max(-46, Math.min(46, this.bias + off * STEP * 2.2));
      goal = { x: seen.x - Math.max(-70, Math.min(70, off * 1.1 + seen.vx * 0.1 + this.bias)), y: 0 };
    } else {
      goal = { x: seen.x + seen.vx * c.delay * c.predict, y: seen.y + seen.vy * c.delay * c.predict };
      this.hist.push({ x: d.paw.x, y: d.paw.y }); if (this.hist.length > 5) this.hist.shift();
      if (d.style === 'hops') {
        // viu o fantasma e pula junto (com um tiquinho de atraso), ou é pego de surpresa
        const air = d.m.mode === 'hop';
        if (air && !this.wasAir) this.sync = this.r() < c.early;
        this.wasAir = air;
        if (this.sync && (air || seen.air)) goal = { ...this.hist[0] };
      }
      if (d.style === 'fake' && seen.ghosts.length) {
        const g = seen.ghosts[0]; const key = g.x + ':' + g.fake;
        if (!this.lie || this.lie.key !== key) this.lie = { key, wrong: this.r() < c.lieMiss };
        const honest = g.fake === !!this.lie.wrong;     // o que ele acha que vai acontecer
        let to = honest ? g.x : (Math.abs(seen.x) < 28 ? -g.x : seen.x);
        this.lieTo = to;
        goal = { x: seen.x + Math.sign(to - seen.x) * 9, y: seen.y };
      } else if (d.style === 'fake' && this.lie && d.m.mode === 'hop') {
        // no ar: quem leu certo vai junto; quem caiu na mentira vai para o lado errado até perceber
        goal = !this.lie.wrong ? { ...this.hist[0] } : { x: this.lieTo, y: seen.y };
      } else if (!d.ghosts.length && d.m.mode !== 'hop') this.lie = null;
      if (d.hidden) {
        // no lodo só vê as bolhas: um pouco mais atrasado e com erro que passeia
        this.fog.left -= STEP; if (this.fog.left <= 0) { this.fog.left = 0.35; this.fog.x = (this.r() * 2 - 1) * (10 + c.tremor * 1.4); }
        goal.x += this.fog.x;
      }
      if (seen.prize && seen.prize.y < 34 && seen.prize.y > -50) {
        if (this.wantPrize === null) this.wantPrize = this.r() < c.bubble;
        if (this.wantPrize) goal = seen.prize;
      } else if (!seen.prize) this.wantPrize = null;
    }
    const dx = goal.x + this.shake.x - d.ring.x, dy = goal.y + this.shake.y - d.ring.y, len = Math.hypot(dx, dy), max = c.speed * STEP;
    const f = len > max ? max / len : 1;
    if (len * f >= 0.3) { const n = 1 + this.gauss() * c.noise * 2.2, w = this.gauss() * c.noise; d.move((dx * n - dy * w) * f, (dy * n + dx * w) * f); }
  }
}

const HELP = (process.argv.find((x) => x.startsWith('--ajuda=')) || '=').split('=')[1];
function play(id, bot, diff, seed, help = HELP) {
  const d = new Duel(id, { diff, seed, help }); const b = new Bot(bot, seed);
  while (d.state === 'fight') { b.think(d); d.step(); d.events.length = 0; }
  return d;
}

function measure(id, bot, diff, n) {
  let won = 0, knots = 0, three = 0, prizes = 0, late = 0, ok = 0, onSum = 0, goldSum = 0, err = 0, errN = 0; const secs = [], why = {}, lostAt = [0, 0, 0]; let pumps = 0, windows = 0, full = 0;
  for (let s = 1; s <= n; s++) {
    const d = play(id, bot, diff, s * 31 + id.length), r = d.report();
    if (r.won) { won++; secs.push(r.seconds); } else { lostAt[r.stage]++; why[r.reason + '/' + r.lastFail] = (why[r.reason + '/' + r.lastFail] || 0) + 1; }
    knots += d.knotsMax - r.knots; three += r.stars === 3; prizes += r.prizes; late += r.redLate; ok += r.redOk; onSum += r.on; goldSum += r.gold; if (r.err !== null) { err += r.err; errN++; }
    for (const a of r.windows) { pumps += a; windows++; full += a; }
  }
  secs.sort((a, b) => a - b);
  const q = (k) => (secs.length ? secs[Math.floor(k * (secs.length - 1))].toFixed(0) : '-');
  return `${id.padEnd(9)} ${bot.padEnd(9)} ganha ${String(Math.round(100 * won / n)).padStart(3)}%  3★ ${String(Math.round(100 * three / n)).padStart(3)}%  ${q(.5)}s (${q(.1)}-${q(.9)})  nós ${(knots / n).toFixed(2)}  janelas ${(windows / n).toFixed(1)} toques ${(full / Math.max(1, windows)).toFixed(0)}  contato ${Math.round(100 * onSum / n)}% ouro ${Math.round(100 * goldSum / n)}% erro ${errN ? (err / errN).toFixed(0) : '-'}u  tarde ${(late / n).toFixed(2)}/${((late + ok) / n).toFixed(1)}  bolhas ${(prizes / n).toFixed(1)}  perdeu na rodada ${lostAt.map((x) => Math.round(100 * x / n)).join('/')}%  ${JSON.stringify(why)}`;
}

if (require.main === module) {
  const arg = (k, v) => { const a = process.argv.find((x) => x.startsWith(`--${k}=`)); return a ? a.split('=')[1] : v; };
  const n = +arg('rounds', 120), named = arg('diff', 'normal'), diff = Number.isNaN(+named) ? named : +named;      // nome ou número (0 calmo a 2 bravo)
  for (const id of arg('fish', Object.keys(FISH).join(',')).split(',')) for (const bot of arg('bot', 'iniciante,medio,bom').split(',')) console.log(measure(id, bot, diff, n));
}
module.exports = { Bot, play, measure };
