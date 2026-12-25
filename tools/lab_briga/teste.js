'use strict';
// Conferências rápidas do motor: node tools/lab_briga/teste.js [--parte=1/3] (as partes dividem os peixes)
const { Duel, FISH, STEP } = require('./motor.js');
const { Bot } = require('./robo.js');
let bad = 0;
const [part, parts] = ((process.argv.find((x) => x.startsWith('--parte=')) || '=1/1').split('=')[1]).split('/').map(Number), IDS = Object.keys(FISH).filter((_, i) => i % parts === part - 1);
const ok = (c, m) => { if (!c) { bad++; if (bad < 30) console.log('FALHA', m); } };
const fin = (o, m) => ok(Number.isFinite(o.x) && Number.isFinite(o.y), m + ' número');

for (const id of IDS) for (const diff of ['calmo', 'normal', 'bravo']) for (let s = 1; s <= 12; s++) {
  // joga gravando as entradas e refaz: tem que dar igual
  const d = new Duel(id, { diff, seed: s }), b = new Bot(['iniciante', 'medio', 'bom'][s % 3], s), log = [];
  const rec = { get holding() { return d.holding; } };
  const spy = new Proxy(d, { get(t, k) { const v = t[k]; if (typeof v !== 'function') return v; return (...a) => { if (['press', 'move', 'release', 'tapDog'].includes(k)) log.push([n, k, a]); return v.apply(t, a); }; } });
  let n = 0, seenPull = 0, seenRed = 0, stage = 0; const types = {};
  while (d.state === 'fight') {
    b.think(spy); if (d.power >= 1 && s % 2) spy.tapDog();
    d.step(); n++;
    for (const e of d.events) types[e.type] = (types[e.type] || 0) + 1; d.events.length = 0;
    fin(d.paw, id + ' patinha'); fin(d.ring, id + ' argola'); fin(d.grip, id + ' presa');
    ok(Math.abs(d.paw.x) <= 120 && d.paw.y >= -112 && d.paw.y <= 70, `${id} patinha fora ${d.paw.x.toFixed(0)},${d.paw.y.toFixed(0)}`);
    ok(d.tire >= 0 && d.tire <= 1 && d.heat >= 0 && d.power >= 0 && d.power <= 1, id + ' medidas');
    ok(d.length <= d.total * 1.5 + 0.01, id + ' linha');
    ok(d.stage >= stage, id + ' rodada não volta'); stage = d.stage;
    if (d.phase === 'pull') { seenPull++; ok(d.danger === 0, id + ' azul sem perigo'); } if (d.danger === 2) seenRed++;
  }
  ok(seenPull > 0 || d.state === 'lost', id + ' nunca ficou azul'); ok(seenRed > 0 || d.state === 'lost', id + ' nunca ficou vermelho');
  const r = new Duel(id, { diff, seed: s }); let k = 0;
  for (let i = 0; i < n; i++) { while (k < log.length && log[k][0] === i) { r[log[k][1]](...log[k][2]); k++; } r.step(); r.events.length = 0; }
  ok(r.state === d.state && Math.abs(r.time - d.time) < 1e-9 && r.knots === d.knots, `${id} ${diff} refeita igual (${r.state}/${d.state}, ${r.time.toFixed(2)}/${d.time.toFixed(2)})`);
}
// azul: cada toque conta; riscar em qualquer direção também; o tempo espera o primeiro toque
{
  const blue = () => { const d = new Duel('lambari', { seed: 3 }); d.press(); for (let i = 0; i < 30; i++) d.step(); d.release(); d.beginPull(); return d; };
  let d = blue(); const left = d.phaseLeft;
  for (let i = 0; i < 40; i++) d.step(); ok(d.phaseLeft === left && !d.pulling, 'o tempo espera o primeiro toque');
  ok(d.press() === true && d.pumpCount === 1, 'encostar é um toque'); ok(d.tap() === true && d.pumpCount === 2, 'segundo dedo conta');
  const from = d.length; for (let i = 0; i < 12; i++) d.step(); ok(Math.abs(from - d.length - 0.72) < 0.05, 'dois toques puxam 0,72 (' + (from - d.length).toFixed(2) + ')'); ok(d.phaseLeft < left, 'depois do toque o tempo corre');
  for (const [dx, dy] of [[0, 5], [0, -5], [5, 0], [-5, 0]]) { const n = d.pumpCount; for (let i = 0; i < 10; i++) d.move(dx, dy); ok(d.pumpCount === n + 1, `riscar ${dx},${dy} conta um`); }
  // sem limite: enquanto houver tempo, todo toque conta; o tempo é que acaba
  d = blue(); let n = 0; while (d.phase === 'pull') { if (n < 40 && Math.floor(d.pullClock * 9) > n) { ok(d.tap() === true, 'toque ' + n + ' conta'); n++; } d.step(); }
  ok(n > 14 && d.lastTaps === n && d.phase === 'cheer' && d.danger === 0, `acabou no tempo com ${n} toques`);
  d.release(); d.press(); d.release(); ok(d.heat === 0 && d.stats.redLate === 0, 'tocar no respiro não é erro'); while (d.phase === 'cheer') d.step(); ok(d.phase === 'warn', 'depois vem o aviso');
  d.press(); d.release(); d.step(); ok(d.heat === 0 && d.stats.redLate === 0, 'tocar no aviso não é erro');
}
// vermelho: quem para de bater ganha a força; quem toca no vermelho esquenta a linha, sem perder um nó de uma vez
{
  const red = (touches) => { const d = new Duel('lambari', { seed: 3 }); d.press(); for (let i = 0; i < 30; i++) d.step(); d.release(); d.beginPull(); for (let i = 0; i < 8; i++) d.tap(); while (d.phase !== 'red') d.step(); for (let i = 0; i < 16; i++) d.step(); for (let i = 0; i < touches; i++) { d.press(); d.step(); d.release(); d.step(); } const hot = d.heat; while (d.phase === 'red') d.step(); return [d, hot]; };
  const [calm, cool] = red(0), [bad1, h1] = red(1), [, h3] = red(3);
  ok(cool === 0 && calm.stats.redOk === 1 && calm.stats.redLate === 0, 'parar na hora vale'); ok(h1 > 0.05 && h1 < 0.5 && bad1.stats.redLate === 1 && bad1.stats.redOk === 0, 'um toque esquenta um pouco (' + h1.toFixed(2) + ')'); ok(h3 > h1 * 2, 'três toques esquentam mais (' + h3.toFixed(2) + ')');
}
console.log(bad ? bad + ' FALHAS' : 'MOTOR: PASS');
process.exit(bad ? 1 : 0);
