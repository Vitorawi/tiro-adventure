'use strict';
// Lê as partidas que o Vitor jogou no laboratório (uma por linha, em JSON) e resume por peixe e dificuldade.
// node tools/lab_briga/partidas.js partidas.jsonl
const fs = require('fs');
const rows = fs.readFileSync(process.argv[2], 'utf8').split(/\r?\n/).filter((l) => l.trim().startsWith('{')).map((l) => { try { const o = JSON.parse(l); return o.data || o; } catch { return null; } }).filter((r) => r && r.fish);
const avg = (a) => (a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN), f = (v, n = 2) => (Number.isFinite(v) ? v.toFixed(n) : '-');
const by = {};
for (const r of rows) (by[`${r.diff} ${r.fish}`] ||= []).push(r);
console.log(`${rows.length} partidas`);
for (const [k, l] of Object.entries(by)) {
  const why = {}; for (const r of l) for (const s of r.snaps || []) why[s] = (why[s] || 0) + 1;
  const votes = {}; for (const r of l) if (r.vote) votes[r.vote] = (votes[r.vote] || 0) + 1;
  console.log(`${k.padEnd(18)} ${l.length}x  ganhou ${l.filter((r) => r.won).length}  estrelas ${f(avg(l.filter((r) => r.won).map((r) => r.stars)), 1)}  ${f(avg(l.map((r) => r.seconds)), 0)}s  na patinha ${f(avg(l.map((r) => r.on)) * 100, 0)}%  no meio ${f(avg(l.map((r) => r.gold)) * 100, 0)}%  erro ${f(avg(l.map((r) => r.err).filter(Number.isFinite)), 0)}u  nós ${JSON.stringify(why)}  voto ${JSON.stringify(votes)}  gostou ${l.filter((r) => r.liked).length}`);
}
const all = (key) => rows.flatMap((r) => r[key] || []).filter(Number.isFinite).sort((a, b) => a - b), q = (a, p) => (a.length ? a[Math.floor(p * (a.length - 1))] : NaN);
for (const key of ['reactRed', 'reactGrab', 'reactPull']) { const a = all(key); console.log(`${key.padEnd(10)} n ${a.length}  mediana ${f(q(a, 0.5))}  ${f(q(a, 0.1))} a ${f(q(a, 0.9))}`); }
const pulls = rows.flatMap((r) => r.windows || []); console.log(`puxões por janela ${f(avg(pulls.map((w) => w[0])), 1)} de ${f(avg(pulls.map((w) => w[1])), 1)}, cheias ${f(100 * avg(pulls.map((w) => +(w[0] >= w[1]))), 0)}%`);
