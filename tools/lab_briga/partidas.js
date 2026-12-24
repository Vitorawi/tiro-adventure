'use strict';
// Lê as partidas que o Vitor jogou no laboratório (uma por linha, em JSON: coleções `brigas` e `chamadas`) e resume.
// node tools/lab_briga/partidas.js partidas.jsonl
const fs = require('fs');
const rows = fs.readFileSync(process.argv[2], 'utf8').split(/\r?\n/).filter((l) => l.trim().startsWith('{')).map((l) => { try { const o = JSON.parse(l); return o.data || o; } catch { return null; } }).filter((r) => r && r.fish);
const avg = (a) => (a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN), f = (v, n = 2) => (Number.isFinite(v) ? v.toFixed(n) : '-');
const count = (list) => { const o = {}; for (const k of list) if (k) o[k] = (o[k] || 0) + 1; return JSON.stringify(o); };
const group = (list) => { const o = {}; for (const r of list) (o[`v${r.v || 1} ${r.diff} ${r.fish}`] ||= []).push(r); return Object.entries(o); };
const line = (list, key) => { const a = list.flatMap((r) => r[key] || []).filter(Number.isFinite).sort((x, y) => x - y), q = (p) => a[Math.floor(p * (a.length - 1))]; if (a.length) console.log(`  ${key.padEnd(10)} n ${a.length}  mediana ${f(q(0.5))}  ${f(q(0.1))} a ${f(q(0.9))}`); };
const calls = rows.filter((r) => r.kind === 'lake'), fights = rows.filter((r) => !r.kind || r.kind === 'fight');

console.log(`${fights.length} brigas`);
for (const [k, l] of group(fights)) {
  const won = l.filter((r) => r.won), taps = l.flatMap((r) => r.windows || []).map((w) => (Array.isArray(w) ? w[0] : w));
  console.log(`${k.padEnd(20)} ${l.length}x  ganhou ${won.length}  estrelas ${f(avg(won.map((r) => r.stars)), 1)}  ${f(avg(l.map((r) => r.seconds)), 0)}s  na patinha ${f(avg(l.map((r) => r.on)) * 100, 0)}%  toques ${f(avg(taps), 0)} (${f(avg(l.map((r) => r.tapRate).filter(Number.isFinite)), 1)}/s)  tarde ${avg(l.map((r) => r.redLate || 0)).toFixed(1)}  nós ${count(l.flatMap((r) => r.snaps || []))}  fim ${count(l.map((r) => r.reason))}  voto ${count(l.map((r) => r.vote))}  gostou ${l.filter((r) => r.liked).length}`);
}
for (const key of ['reactRed', 'reactGrab', 'reactPull']) line(fights, key);

console.log(`\n${calls.length} idas à lagoa`);
for (const [k, l] of group(calls)) console.log(`${k.padEnd(20)} ${l.length}x  mordeu ${l.filter((r) => r.hooked).length}  sem susto ${l.filter((r) => r.clean).length}  ${f(avg(l.map((r) => r.seconds)), 0)}s  molhou em ${f(avg(l.map((r) => r.wetAt).filter(Number.isFinite)), 1)}s  chamou em ${f(avg(l.map((r) => r.callAt).filter(Number.isFinite)), 1)}s  danças ${f(avg(l.map((r) => r.calls)), 1)}  perdeu ${f(avg(l.map((r) => r.lost)), 1)}  na patinha ${f(avg(l.map((r) => r.on)) * 100, 0)}%  sustos ${f(avg(l.map((r) => r.scares)), 1)}  moedas ${f(avg(l.map((r) => r.prizes)), 1)}  voto ${count(l.map((r) => r.vote))}`);
for (const key of ['reactRed', 'reactBite']) line(calls, key);
