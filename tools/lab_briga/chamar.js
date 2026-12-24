'use strict';
// Laboratório da pesca: chamar o peixe. "Batatinha frita 1, 2, 3": puro, passo fixo de 1/60 s, sorteio com semente.
// Regra, com as mesmas cores da briga: dourada = segure (o Tiro mexe a isca e o peixe vem); vermelha = solte (ele virou de
// frente e está olhando); azul = toque (ele mordeu, ou o cascudo grudou na pedra).
// `far` vai de 1 (longe) a 0 (na isca) e é o único medidor. O susto empurra o peixe para longe; no terceiro ele vai embora.
// A tela só lê o estado, chama press/release/tap e consome `events`.
{
const STEP = 1 / 60;

const BASE = {
  warn: 0.55, tolerance: 0.15, touch: 0.12,
  scare: 0.26, patience: 3, farMax: 1.2, dart: 0.6, // quanto volta num susto, quantos aguenta, quanto dura a corrida para trás
  idle: 2.4, drift: 0.06, driftTo: 1.05,       // parado demais ele perde o interesse e volta devagar
  ramp: 0.9, slow: 0.55, fast: 1.3, coast: 0.18, // embalo: quanto mais segura, mais rápido ele vem
  bite: 1.8, perfect: 0.6, spit: 0.24, bites: 3,
  taps: { seconds: 1.7, wait: 1.0, pull: 0.02, many: 10, less: 0.01 },
  maxSeconds: 90,
};

const DIFF = {
  calmo: { warn: 1.3, gap: 1.15, look: 0.9, speed: 1.1, scare: 0.8, bite: 1.25 },
  normal: { warn: 1, gap: 1, look: 1, speed: 1, scare: 1, bite: 1 },
  bravo: { warn: 0.88, gap: 0.86, look: 1.1, speed: 1, scare: 1.1, bite: 0.8 },
};

// time: segundos segurando, no embalo cheio, para vir de longe até a isca. gap: quanto anda até desconfiar. look: quanto olha.
const CALLS = {
  lambari: { style: 'Vem correndo', way: 'dash', time: 2.5, gap: [0.65, 1.05], look: [0.45, 0.7] },
  tilapia: { style: 'Conta até três', way: 'count', time: 4.2, beat: 0.36, look: [0.8, 0.8] },
  carpa: { style: 'Olha duas vezes', way: 'double', time: 3.2, gap: [0.85, 1.35], look: [0.65, 1.0], again: 0.6, soon: [0.3, 0.42] },
  pacu: { style: 'Vem aos pulos', way: 'hop', time: 3.9, hop: 0.42, high: 0.6, hops: [1, 3], look: [0.6, 0.9] },
  tambaqui: { style: 'Vem embalado', way: 'heavy', time: 3.9, gap: [0.95, 1.6], look: [0.7, 1.0], ramp: 1.5, slow: 0.25, fast: 1.8, coast: 0.6 },
  cascudo: { style: 'Gruda na pedra', way: 'rock', time: 3.3, gap: [0.4, 0.62], look: [0.6, 0.9], rocks: [0.8, 0.4] },
  traira: { style: 'Finge que vai olhar', way: 'fake', time: 3.4, gap: [0.7, 1.15], look: [0.6, 0.9], fake: 0.45, soon: [0.35, 0.6] },
  pintado: { style: 'Só os olhos no escuro', way: 'dark', time: 3.5, gap: [0.6, 1.4], look: [0.5, 1.1] },
  poraque: { style: 'Pisca antes do choque', way: 'shock', time: 3.4, gap: [0.8, 1.3], look: [0.4, 0.4], blinks: 2, dim: 0.36 },
};

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
function mulberry(seed) {
  let a = seed >>> 0;
  return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}

class Call {
  constructor(id, opts = {}) {
    this.id = id; this.def = CALLS[id]; this.diff = opts.diff || 'normal'; this.d = DIFF[this.diff]; this.seed = opts.seed || 1;
    this.rng = mulberry(this.seed * 6151 + 29);
    this.state = 'call';                       // 'call' | 'hooked' | 'fled'
    // 'wait' espera o 1º toque · 'go' dourada · 'warn' vai olhar · 'look' olhando · 'scared' correu para trás · 'rock' azul · 'bite' azul
    this.phase = 'wait'; this.phaseLeft = 0; this.phaseDur = 0;
    this.far = 1; this.speed = 0; this.embalo = 0;
    this.holding = false; this.time = 0; this.moved = 0; this.idleFor = 0; this.lookHold = 0; this.lied = false;
    this.beatNow = 0; this.beatClock = 0; this.hopClock = 0; this.hopDur = 0; this.hopsLeft = 0; this.high = false;
    this.blinksLeft = 0; this.again = false; this.taps = 0; this.lastTaps = 0; this.tapping = false; this.pullClock = 0; this.chunk = 0;
    this.rocks = (this.def.rocks || []).slice(); this.bites = 0; this.events = []; this.perfectHook = false;
    this.redAt = -9; this.warnAt = -9; this.armed = false; this.safeAt = -9; this.biteAt = -9;
    this.stats = { scares: 0, looks: 0, fakes: 0, redOk: 0, redLate: 0, reactRed: [], reactGrab: [], reactBite: [], held: 0, spat: 0, taps: [] };
    this.next();
  }
  emit(type, extra) { this.events.push(Object.assign({ type }, extra)); }
  rnd(span) { return span[0] + (span[1] - span[0]) * this.rng(); }
  setPhase(name, seconds) { this.phase = name; this.phaseDur = seconds; this.phaseLeft = seconds; }

  /** 0 pode, 1 vai olhar, 2 está olhando. */
  get danger() { return this.phase === 'warn' ? 1 : this.phase === 'look' || (this.phase === 'scared' && this.holding) ? 2 : 0; }
  get blue() { return this.phase === 'rock' || this.phase === 'bite'; }
  /** Altura do pulo (0 a 1), só no pacu. */
  get lift() { return this.hopDur > 0 ? Math.sin(Math.PI * clamp(this.hopClock / this.hopDur, 0, 1)) * (this.high ? 1 : 0.55) : 0; }

  /** Sorteia quando ele desconfia de novo. */
  next(span) {
    const f = this.def;
    this.moved = 0; this.beatNow = 0; this.beatClock = 0;
    if (f.way === 'hop') this.hopsLeft = Math.round(this.rnd(f.hops) * (this.d.gap < 1 ? 0.8 : 1));
    else if (f.way === 'count') this.gapNow = 9;
    else this.gapNow = this.rnd(span || f.gap) * this.d.gap;
  }

  // --- entradas
  press() {
    if (this.state !== 'call') return false;
    if (this.blue) { this.holding = true; return this.tap(); }
    if (this.holding) return false;
    this.holding = true; this.idleFor = 0;
    if (this.phase === 'wait') { this.setPhase('go', 0); this.emit('go'); }
    else if (this.phase === 'look' && this.time - this.redAt > this.d.warn * BASE.touch) this.scare('touch');
    else if (this.phase === 'go' && this.safeAt >= 0) { const late = this.time - this.safeAt; if (late < 4) this.stats.reactGrab.push(+late.toFixed(3)); this.safeAt = -9; }
    return false;
  }
  release() {
    if (!this.holding) return;
    this.holding = false;
    if (this.armed && (this.phase === 'warn' || this.phase === 'look')) {
      this.armed = false; this.stats.reactRed.push(+(this.time - this.warnAt).toFixed(3));
      if (!this.lied) { this.stats.redOk++; this.emit('letgo'); }
    }
  }
  tap() {
    if (this.state !== 'call') return false;
    if (this.phase === 'bite') {
      const late = this.time - this.biteAt;
      this.stats.reactBite.push(+late.toFixed(3)); this.perfectHook = late <= BASE.perfect;
      this.state = 'hooked'; this.emit('hooked', { perfect: this.perfectHook, clean: this.stats.scares === 0 });
      return true;
    }
    if (this.phase === 'rock') {
      this.tapping = true; this.taps++;
      this.chunk += this.taps <= BASE.taps.many ? BASE.taps.pull : BASE.taps.less;
      this.emit('knock', { n: this.taps });
      return true;
    }
    return false;
  }

  // --- o olhar
  warn() {
    const f = this.def;
    this.lied = f.way === 'fake' && !this.wasLie && this.rng() < f.fake; this.wasLie = this.lied;
    this.armed = this.holding; this.warnAt = this.time; this.lookHold = 0; this.burnt = false;
    this.setPhase('warn', (f.way === 'hop' ? f.high : BASE.warn) * this.d.warn);
    if (f.way === 'hop') { this.high = true; this.hopDur = this.phaseDur; this.hopClock = 0; }
    this.blinksLeft = f.blinks || 1;
    this.emit('warn');
  }
  look() {
    if (this.lied) { this.lied = false; this.armed = false; this.stats.fakes++; this.setPhase('go', 0); this.next(this.def.soon); this.safeAt = this.time; this.emit('hehe'); return; }
    if (this.warnAt > this.redAt) this.stats.looks++;
    this.redAt = this.time; this.hopDur = 0; this.high = false; this.blinksLeft--;
    this.setPhase('look', this.rnd(this.def.look) * this.d.look); this.emit('look');
  }
  calm() {
    const f = this.def;
    this.armed = false; this.setPhase('go', 0); this.safeAt = this.time; this.idleFor = 0; this.embalo = 0;
    const twice = f.way === 'double' && !this.again && this.rng() < f.again;
    this.again = twice; this.next(twice ? f.soon : undefined);
    this.emit('calm', { again: twice });
  }
  scare(why) {
    this.stats.scares++; if (!this.burnt) { this.burnt = true; this.stats.redLate++; }
    this.armed = false; this.embalo = 0; this.speed = 0; this.hopDur = 0; this.high = false; this.blinksLeft = 0;
    this.from = this.far; this.to = Math.min(BASE.farMax, this.far + BASE.scare * this.d.scare);
    this.setPhase('scared', BASE.dart); this.emit('scare', { why });
  }
  flee() { this.state = 'fled'; this.emit('fled'); }

  // --- um passo
  step() {
    if (this.state !== 'call') return;
    const f = this.def;
    this.time += STEP;
    if (this.time > BASE.maxSeconds) { this.flee(); return; }
    if (this.phase === 'wait') return;
    if (this.holding) this.stats.held += STEP;

    if (this.phase === 'go') this.walk();
    else if (this.phase === 'warn') {
      // no aviso ele freia; o pacu ainda está no ar e o tambaqui escorrega
      if (f.way === 'hop') { this.hopClock += STEP; this.far -= STEP / f.time * this.d.speed * 0.7; }
      else { this.speed *= Math.exp(-STEP / (f.way === 'heavy' ? 0.35 : 0.12)); this.far -= this.speed * STEP; }
      this.phaseLeft -= STEP;
      if (this.phaseLeft <= 0) this.look();
    } else if (this.phase === 'look') {
      this.phaseLeft -= STEP;
      if (this.holding) { this.lookHold += STEP; if (this.lookHold > BASE.tolerance) { this.scare('hold'); return; } }
      if (this.phaseLeft <= 0) {
        if (this.blinksLeft > 0) { this.warnAt = this.time; this.armed = this.holding; this.lookHold = 0; this.setPhase('warn', f.dim * this.d.warn); this.emit('blink'); }
        else this.calm();
      }
    } else if (this.phase === 'scared') {
      this.phaseLeft = Math.max(0, this.phaseLeft - STEP);
      const k = 1 - this.phaseLeft / this.phaseDur;
      this.far = this.from + (this.to - this.from) * (1 - (1 - k) * (1 - k));
      if (this.phaseLeft <= 0.2 && this.stats.scares >= BASE.patience) { this.flee(); return; }
      if (this.phaseLeft <= 0 && !this.holding) this.calm();
    } else if (this.phase === 'rock') {
      this.pullClock += STEP;
      const move = Math.min(this.chunk, STEP * 0.42); this.chunk -= move; this.far = Math.max(this.stopAt, this.far - move);
      if (this.tapping || this.pullClock > BASE.taps.wait) this.phaseLeft -= STEP;
      if (this.phaseLeft <= 0) { this.stats.taps.push(this.taps); this.lastTaps = this.taps; this.holding = false; this.calm(); this.emit('unstuck', { n: this.taps }); }
    } else if (this.phase === 'bite') {
      this.phaseLeft -= STEP;
      if (this.phaseLeft <= 0) {
        this.stats.spat++; this.bites++;
        if (this.bites >= BASE.bites) { this.flee(); return; }
        this.holding = false; this.from = this.far; this.to = this.far + BASE.spit; this.burnt = true;
        this.setPhase('scared', BASE.dart); this.emit('spit');
      }
      return;
    }
    if (this.far <= 0 && (this.phase === 'go' || this.phase === 'rock' || this.phase === 'warn')) {
      this.far = 0; this.hopDur = 0; this.high = false; this.biteAt = this.time; this.holding = false; this.armed = false;
      this.setPhase('bite', BASE.bite * this.d.bite); this.emit('bite');
    }
  }

  /** Dourada: segurando ele vem (com embalo); solto, para; esquecido, volta devagar. */
  walk() {
    const f = this.def, ramp = f.ramp || BASE.ramp;
    if (!this.holding) {
      this.embalo = Math.max(0, this.embalo - STEP / (f.coast || BASE.coast));
      this.speed *= Math.exp(-STEP / (f.coast || BASE.coast));
      this.far = Math.max(0, this.far - this.speed * STEP);
      this.idleFor += STEP;
      if (this.hopDur > 0) { this.hopClock += STEP; if (this.hopClock >= this.hopDur) { this.hopDur = 0; this.emit('land'); } }
      if (this.idleFor > BASE.idle && this.far < BASE.driftTo) { if (this.idleFor - STEP <= BASE.idle) this.emit('bored'); this.far += BASE.drift * STEP; }
      return;
    }
    this.idleFor = 0;
    this.embalo = Math.min(1, this.embalo + STEP / ramp);
    const slow = f.slow || BASE.slow, fast = f.fast || BASE.fast;
    let v = (slow + (fast - slow) * this.embalo) / f.time * this.d.speed;
    if (f.way === 'dash') v *= (this.moved % 0.5) < 0.3 ? 1.5 : 0.25;          // corridinhas
    if (f.way === 'hop') {
      if (this.hopDur <= 0) {
        if (this.hopsLeft <= 0) { this.warn(); return; }
        this.hopsLeft--; this.hopDur = f.hop; this.hopClock = 0; this.high = false; this.emit('jump');
      }
      this.hopClock += STEP;
      if (this.hopClock >= this.hopDur) { this.hopDur = 0; this.emit('land'); }
      v *= 1.15;
    }
    this.speed = v; this.far -= v * STEP; this.moved += STEP;
    // o cascudo gruda em cada pedra do caminho
    if (this.rocks.length && this.far <= this.rocks[0]) {
      const here = this.rocks.shift(); this.far = here; this.speed = 0; this.embalo = 0; this.taps = 0; this.chunk = 0; this.tapping = false; this.pullClock = 0; this.holding = false;
      this.stopAt = this.rocks.length ? this.rocks[0] + 0.04 : 0.02;
      this.setPhase('rock', BASE.taps.seconds); this.emit('stuck');
      return;
    }
    if (f.way === 'count') {
      this.beatClock += STEP;
      if (this.beatClock >= f.beat / (this.d.gap < 1 ? 1.15 : 1)) { this.beatClock = 0; this.beatNow++; if (this.beatNow > 3) { this.beatNow = 3; this.warn(); return; } this.emit('beat', { n: this.beatNow }); }
      return;
    }
    if (f.way !== 'hop' && this.moved >= this.gapNow && this.far > 0.06) this.warn();
  }

  report() {
    const s = this.stats;
    return { kind: 'call', v: 1, fish: this.id, diff: this.diff, seed: this.seed, hooked: this.state === 'hooked', seconds: +this.time.toFixed(1), held: +s.held.toFixed(1),
      scares: s.scares, looks: s.looks, fakes: s.fakes, redOk: s.redOk, redLate: s.redLate, reactRed: s.reactRed, reactGrab: s.reactGrab, reactBite: s.reactBite, spat: s.spat, taps: s.taps,
      far: +this.far.toFixed(2), perfectHook: this.perfectHook, clean: this.state === 'hooked' && s.scares === 0 };
  }
}

const api = { Call, CALLS, BASE, DIFF, STEP };
if (typeof module !== 'undefined' && module.exports) module.exports = api;
if (typeof self !== 'undefined') self.Chamar = api;
}
