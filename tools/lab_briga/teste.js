'use strict';
// Conferências rápidas do motor: node tools/lab_briga/teste.js
const { Duel, FISH, STEP } = require('./motor.js');
const { Bot } = require('./robo.js');
let bad = 0;
const ok = (c, m) => { if (!c) { bad++; if (bad < 30) console.log('FALHA', m); } };
const fin = (o, m) => ok(Number.isFinite(o.x) && Number.isFinite(o.y), m + ' número');

for (const id of Object.keys(FISH)) for (const diff of ['calmo', 'normal', 'bravo']) for (let s = 1; s <= 12; s++) {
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
    ok(Math.abs(d.paw.x) <= 96 && Math.abs(d.paw.y) <= 90, `${id} patinha fora ${d.paw.x.toFixed(0)},${d.paw.y.toFixed(0)}`);
    ok(d.tire >= 0 && d.tire <= 1 && d.heat >= 0 && d.power >= 0 && d.power <= 1, id + ' medidas');
    ok(d.pumpCount <= d.pumpNeed && d.length <= d.total * 1.5 + 0.01, id + ' puxões');
    ok(d.stage >= stage, id + ' rodada não volta'); stage = d.stage;
    if (d.phase === 'pull') { seenPull++; ok(d.danger === 0, id + ' azul sem perigo'); } if (d.danger === 2) seenRed++;
  }
  ok(seenPull > 0 || d.state === 'lost', id + ' nunca ficou azul'); ok(seenRed > 0, id + ' nunca ficou vermelho');
  const r = new Duel(id, { diff, seed: s }); let k = 0;
  for (let i = 0; i < n; i++) { while (k < log.length && log[k][0] === i) { r[log[k][1]](...log[k][2]); k++; } r.step(); r.events.length = 0; }
  ok(r.state === d.state && Math.abs(r.time - d.time) < 1e-9 && r.knots === d.knots, `${id} ${diff} refeita igual (${r.state}/${d.state}, ${r.time.toFixed(2)}/${d.time.toFixed(2)})`);
}
// no azul só o dedo para cima conta
{
  const d = new Duel('lambari', { seed: 3 }); d.press(); d.beginPull();
  for (let i = 0; i < 20; i++) { d.move(8, 0); d.step(); } ok(d.pumpCount === 0, 'de lado não puxa');
  for (let i = 0; i < 20; i++) { d.move(0, 3); d.step(); } ok(d.pumpCount === 0, 'para baixo não puxa');
  for (let i = 0; i < 12; i++) { d.move(0, -4); d.step(); } ok(d.pumpCount === 1, 'subir uma vez puxa uma (' + d.pumpCount + ')');
  d.release(); d.step(); d.press(); for (let i = 0; i < 12; i++) { d.move(0, -4); d.step(); } ok(d.pumpCount === 2, 'levantar e encostar puxa de novo (' + d.pumpCount + ')');
}
console.log(bad ? bad + ' FALHAS' : 'MOTOR: PASS');
process.exit(bad ? 1 : 0);
