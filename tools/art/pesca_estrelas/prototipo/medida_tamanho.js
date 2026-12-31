'use strict';
// node medida_tamanho.js [n]: quanto cada tipo de jogador faz o peixe crescer, peixe por peixe.
const path = require('path'), L = path.join(__dirname, '../../../lab_briga');
const { Duel, FISH } = require(L + '/motor.js'), { Bot } = require(L + '/robo.js'), { Growth, starsOf } = require('./tamanho.js');
const n = +(process.argv[2] || 40), diff = process.argv[3] || 'normal', lv = +(process.argv[4] || 0);   // lv 1 = já tem a 2ª estrela
for (const b of ['iniciante', 'vitor', 'medio', 'bom']) {
  let all = [0, 0, 0, 0], ks = [], tp = [], parts = { follow: 0, taps: 0, red: 0 }; const line = [];
  for (const id of Object.keys(FISH)) {
    const s = [0, 0, 0, 0];
    for (let i = 1; i <= n; i++) {
      const d = new Duel(id, { diff, seed: i * 31 }), bot = new Bot(b, i * 31), g = new Growth(d);
      while (d.state === 'fight') { bot.think(d); d.step(); g.look(d); d.events.length = 0; }
      const st = d.state === 'won' ? starsOf(g.k, lv).reduce((x, y) => x + y) : 0; s[st]++; all[st]++; if (st) { ks.push(g.k); for (const p in parts) parts[p] += g.parts[p]; } tp.push(...d.stats.windows);
    }
    line.push(id.slice(0, 7) + ':' + s.map((x) => Math.round(100 * x / n)).join('/'));
  }
  ks.sort((x, y) => x - y); tp.sort((x, y) => x - y); const q = (a, f) => a[Math.floor(f * (a.length - 1))];
  const t = all.reduce((x, y) => x + y);
  console.log(b, 'perde/1/2/3', all.map((x) => Math.round(100 * x / t)).join('/'), 'k', [.1, .25, .5, .75, .9].map((f) => q(ks, f).toFixed(2)).join(' '), 'toques', q(tp, .5), q(tp, .9), JSON.stringify(Object.fromEntries(Object.entries(parts).map(([k, v]) => [k, +(v / ks.length).toFixed(2)]))));
  console.log('  ' + line.join(' '));
}
