'use strict';
// Quanto melhor a pessoa pesca, maior o peixe fica. Só olha a briga (motor.js) a cada passo; não muda nada nela e não tem sorte.
// Cada rodada vale a mesma parte do crescimento: seguir na dourada, bater no azul e soltar no vermelho.
{
const PART = { follow: 0.45, taps: 0.35, red: 0.20 }, GOOD = 0.35, NEED = 22, BURN = 0.05, SNAP = 0.10, PRIZE = 0.03, HOOK = 0.04;
// 1ª estrela = pegou; 2ª = pescou bem, de qualquer tamanho; 3ª = gigante. Só vem gigante depois de já ter pescado bem aquele peixe.
const WELL = 0.58, GIANT = 0.76;
// cada peixe tem um jeito mais fácil ou mais difícil de seguir: isto deixa as três estrelas parecidas em todos (medida_tamanho.js)
const EVEN = {lambari: 0.95, tilapia: 0.96, carpa: 0.96, pacu: 1.1, tambaqui: 1.03, cascudo: 1.17, traira: 0.96, pintado: 1, poraque: 0.92, barrigudinho: 1.02, cara: 0.96, piau: 0.91, mandi: 0.94, golden: 1.02, curimbata: 0.97, matrinxa: 1.07, tucunare: 1.07, aruana: 1.06, pirarara: 1.03, legend_barriguda: 1.02, legend_relampago: 1.09, legend_vovo: 1.01};
// Enrolar não paga: passou deste tempo na mesma dourada, o peixe vai encolhendo até a pessoa encher o anel (segundos; o fôlego recomeça a cada azul).
const PATIENCE = { all: 7.5, pacu: 9, matrinxa: 9.5, tambaqui: 9, cascudo: 9, poraque: 8.5, aruana: 9, pirarara: 14, golden: 8.5 }, LATE = 0.035;
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

/** Tamanho do peixe (0 a 1) para uma pescaria de qualidade q. lv = 1 quando a pessoa já tem a 2ª estrela dele. */
const sizeOf = (q, lv) => lv ? 0.14 + 0.86 * q : 0.68 * q;
const GIANT_Q = (GIANT - 0.14) / 0.86;      // a qualidade que traz o gigante
const starsOf = (q, lv) => [1, q >= WELL ? 1 : 0, sizeOf(q, lv) >= GIANT ? 1 : 0];

class Growth {
  constructor(duel, hook = 0) {
    this.k = hook ? HOOK : 0; this.pops = []; this.rounds = duel.rounds; this.even = EVEN[duel.id] || 1; this.n = 0; this.seenWindows = 0;
    this.parts = { follow: 0, taps: 0, red: 0 }; this.misses = { off: 0, burn: 0, taps: 0, snap: 0, late: 0 };
    this.open(duel);
  }
  open(d) { this.top = d.tire; this.span = Math.max(0.2, 1 - d.tire); this.redLeft = PART.red; this.lastTaps = 0; this.wait = 0; this.late = false; }
  get share() { return this.n < this.rounds ? 1 / this.rounds : 0; }
  add(v, kind) {
    const gain = v * this.share * this.even; if (!gain) return;
    this.k = clamp(this.k + gain, 0, 1); if (kind) this.parts[kind] += gain;
  }
  drop(v) { this.k = Math.max(0, this.k - v); }

  /** Chamar logo depois de cada `duel.step()`, antes de esvaziar os eventos. */
  look(d) {
    if (d.phase === 'play' && d.danger === 0) {
      this.wait += 1 / 60; this.late = this.wait > (PATIENCE[d.id] || PATIENCE.all);
      if (this.late) { this.drop(LATE / 60); this.misses.late++; }
    } else if (d.phase === 'pull') { this.wait = 0; this.late = false; }
    if (d.phase === 'play' && d.tire > this.top) {
      if (d.holding && d.good) this.add(PART.follow * (d.tire - this.top) / this.span * (d.gold ? 1 : GOOD), 'follow');
      else if (d.style === 'stuck') this.add(PART.follow * (d.tire - this.top) / this.span, 'follow');
      this.top = d.tire;
    }
    if (d.phase === 'pull' && d.pumpCount > this.lastTaps) {
      const a = Math.min(1, this.lastTaps / NEED), b = Math.min(1, d.pumpCount / NEED); this.lastTaps = d.pumpCount;
      this.add(PART.taps * (b - a), 'taps');
    }
    for (const e of d.events) {
      if (e.type === 'letgo') { const v = Math.min(this.redLeft, PART.red / 2); this.redLeft -= v; this.add(v, 'red'); }
      else if (e.type === 'round') { if (d.stats.windows.length > this.seenWindows) { this.seenWindows = d.stats.windows.length; this.n++; } this.open(d); }
      else if (e.type === 'snap') { this.drop(SNAP); this.misses.snap++; }
      else if (e.type === 'prizeGot') this.k = clamp(this.k + PRIZE, 0, 1);
      else if (e.type === 'won') this.close(d);
    }
    if (d.burnt && !this.wasBurnt) { this.drop(BURN); this.misses.burn++; }
    this.wasBurnt = d.burnt;
  }
  /** Ganhou: o que faltou de rodada vale o mesmo que ele vinha fazendo. */
  close(d) {
    this.add(this.redLeft * (this.misses.burn ? 0.5 : 1), 'red');
    const done = Math.min(this.rounds, this.n + 1);
    if (done < this.rounds) this.k = clamp(this.k * this.rounds / done, 0, 1);
  }
  /** O que mais faltou para pescar bem: vira a dica do fim. */
  get weak() { if (this.misses.burn) return 'red'; if (this.misses.late > 180) return 'late'; const f = this.parts.follow / PART.follow, t = this.parts.taps / PART.taps; return t < f ? 'taps' : 'follow'; }
}
/** A barra da briga é a qualidade: as estrelas ficam bem separadas nela. */
const lugar = (q, lv) => { q = clamp(q, 0, 1); if (!lv) return q < WELL ? q / WELL * 0.84 : 0.84 + (q - WELL) / (1 - WELL) * 0.16; return q < WELL ? q / WELL * 0.48 : q < GIANT_Q ? 0.48 + (q - WELL) / (GIANT_Q - WELL) * 0.38 : 0.86 + (q - GIANT_Q) / (1 - GIANT_Q) * 0.14; };
const api = { Growth, WELL, GIANT, GIANT_Q, sizeOf, starsOf, lugar };
if (typeof module !== 'undefined' && module.exports) module.exports = api; else self.Tamanho = api;
}
