'use strict';
// Leva os números do laboratório para o jogo: node tools/lab_briga/exportar.js [--tracos]
// Escreve as seções `call` (lagoa), `duel` (briga) e `helps` (ajudas) de game/data/lake_fishing.json e, com --tracos, as
// partidas de conferência em game/tests/data/lake_traces.json (o teste lake_port_test refaz cada uma no motor do jogo).
const fs = require('fs'), path = require('path');
const lago = require('./lago.js'), briga = require('./motor.js'), HELPS = require('./ajudas.js');
const LakeBot = require('./robo_lago.js').Bot, DuelBot = require('./robo.js').Bot;
const ROOT = path.join(__dirname, '..', '..'), DATA = path.join(ROOT, 'game/data/lake_fishing.json'), TRACES = path.join(ROOT, 'game/tests/data/lake_traces.json');

const NAMES = { carpa: 'carp' }, gameId = (id) => (id.startsWith('legend_') ? id : `fish_${NAMES[id] || id}`);
const snake = (k) => k.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`);
const deep = (v) => (Array.isArray(v) ? v.map(deep) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [snake(k), deep(x)])) : v);
const without = (o, keys) => Object.fromEntries(Object.entries(o).filter(([k]) => !keys.includes(k)));

/** JSON com uma linha por entrada até a profundidade `open`, e o resto compacto (padrão dos dados do jogo). */
function text(v, open, pad = '  ') {
  if (open <= 0 || !v || typeof v !== 'object' || Array.isArray(v)) return JSON.stringify(v).replace(/,(?=\S)/g, ', ').replace(/":(?=\S)/g, '": ');
  return `{\n${Object.entries(v).map(([k, x]) => `${pad}  ${JSON.stringify(k)}: ${text(x, open - 1, `${pad}  `)}`).join(',\n')}\n${pad}}`;
}

const sections = {
  call: { base: deep(lago.BASE), diff: Object.values(deep(lago.DIFF)), flat: lago.FLAT.map(gameId), fish: Object.fromEntries(Object.entries(lago.FISH).map(([id, f]) => [gameId(id), deep(without(f, ['extra']))])) },
  duel: { base: deep(briga.BASE), diff: Object.values(deep(briga.DIFF)), tricks: Object.fromEntries(Object.entries(briga.TRICKS).map(([id, t]) => [id, deep(t.def)])),
    fish: Object.fromEntries(Object.entries(briga.FISH).map(([id, f]) => [gameId(id), deep(without(f, ['name', 'nick', 'extra', 'legend']))])) },
  helps: Object.fromEntries(Object.entries(HELPS).map(([id, h]) => [id, deep(without(h, ['art']))])),
};

/** Troca (ou acrescenta no fim) as seções no texto do arquivo, sem mexer no resto. */
function write() {
  let src = fs.readFileSync(DATA, 'utf8');
  for (const [name, value] of Object.entries(sections)) {
    const body = `  "${name}": ${text(value, name === 'helps' ? 1 : 2)}`, at = src.indexOf(`\n  "${name}": {`);
    if (at < 0) { src = src.replace(/\n}\s*$/, `,\n${body}\n}\n`); continue; }
    let i = src.indexOf('{', at), depth = 0, quoted = false;
    for (; i < src.length; i++) {
      const c = src[i];
      if (quoted) { if (c === '\\') i++; else if (c === '"') quoted = false; } else if (c === '"') quoted = true; else if (c === '{') depth++; else if (c === '}' && --depth === 0) break;
    }
    src = src.slice(0, at + 1) + body + src.slice(i + 1);
  }
  JSON.parse(src); fs.writeFileSync(DATA, src); console.log('números gravados em', path.relative(ROOT, DATA));
}

// ---------------------------------------------------------------- partidas de conferência

const round = (v) => Math.round(v * 1e2) / 1e2, fine = (v) => Math.round(v * 1e4) / 1e4;
/** Grava as entradas do robô (com o passo em que aconteceram) e uma foto do estado a cada 60 passos. */
function record(engine, bot, limit, live, shot) {
  const log = [], shots = []; let n = 0;
  const spy = new Proxy(engine, { get(t, k) { const v = t[k]; return typeof v !== 'function' ? v : (...a) => { if (['press', 'move', 'stick', 'release', 'tapDog'].includes(k)) log.push([n, k, ...a.map(round)]); return v.apply(t, a.map ? a.map((x) => (typeof x === 'number' ? round(x) : x)) : a); }; }, set(t, k, v) { t[k] = v; return true; } });
  while (live(engine) && n < limit) { bot.think(spy); if (engine.power >= 1 && n % 2) spy.tapDog(); engine.step(); engine.events.length = 0; n++; if (n % 60 === 0) shots.push(shot(engine)); }
  shots.push(shot(engine)); return { log, steps: n, shots };
}
function traces() {
  const out = { lake: [], duel: [] };
  const BAIT = { raso: 'worm', meio: 'dough', fundo: 'lure' }, helps = ['', 'float', 'sinker', 'tiny_hook', 'glow', 'swivel', 'steel_line'];
  Object.keys(lago.FISH).forEach((id, i) => {
    const diff = [0, 0.6, 1, 1.45, 2][i % 5], help = helps[i % 7], seed = 40 + i, bait = BAIT[lago.FISH[id].band], extra = i % 3 === 0;
    const band = lago.FISH[id].band, same = Object.keys(lago.FISH).filter((k) => lago.FISH[k].band === band && k !== id && k !== 'cascudo');
    const stock = { fish: Object.fromEntries(['raso', 'meio', 'fundo'].map((b) => [b, b === band ? [{ id, plan: 0, keep: true }, { id: same[i % same.length], plan: 1 }] : [{ id: Object.keys(lago.FISH).find((k) => lago.FISH[k].band === b), plan: 9 }]])),
      queue: extra ? { [band]: [{ id: same[(i + 1) % same.length], plan: 2 }, { id: same[(i + 2) % same.length], plan: 3 }] } : {}, prizes: [{ x: 90, y: 160 }, { x: 260, y: 300 }] };
    const d = new lago.Lake({ bait, diff, help, seed, stock }), r = record(d, new LakeBot(['vitor', 'perdido', 'medio'][i % 3], seed), 60 * 40, (e) => e.state === 'lake',
      (e) => [e.bait.x, e.bait.y, e.fish.reduce((a, f) => a + f.x * 1.7 + f.y, 0), e.call ? e.call.s : -1, e.phase.length, e.stats.calls].map(fine));
    const names = (bands) => Object.fromEntries(Object.entries(bands).map(([b, list]) => [b, list.map((f) => ({ ...f, id: gameId(f.id) }))]));
    out.lake.push({ fish: gameId(id), bait, diff, help, seed, stock: { fish: names(stock.fish), queue: names(stock.queue), prizes: stock.prizes }, state: d.state, hooked: d.hooked ? gameId(d.hooked) : '', clean: !!d.clean, ...r });
  });
  Object.keys(briga.FISH).forEach((id, i) => {
    const diff = [0, 0.6, 1, 1.45, 2][(i + 2) % 5], help = helps[(i + 3) % 7], seed = 70 + i, power = i % 2 ? 0.5 : 0, knots = i % 4 === 0 ? 1 : 0, warn = i % 5 === 0 ? 1.2 : 1;
    const d = new briga.Duel(id, { diff, help, seed, power, knots, warn }), r = record(d, new DuelBot(['vitor', 'medio', 'bom'][i % 3], seed), 60 * 130, (e) => e.state === 'fight',
      (e) => [e.paw.x, e.paw.y, e.ring.x, e.ring.y, e.tire, e.heat, e.length, e.power, e.stage, e.knots].map(fine));
    out.duel.push({ fish: gameId(id), diff, help, seed, power, knots, warn, state: d.state, reason: d.reason, fail: d.lastFail, stars: d.stars(), prizes: d.prizes, ...r });
  });
  fs.mkdirSync(path.dirname(TRACES), { recursive: true });
  fs.writeFileSync(TRACES, `{\n"lake": [\n${out.lake.map((t) => JSON.stringify(t)).join(',\n')}\n],\n"duel": [\n${out.duel.map((t) => JSON.stringify(t)).join(',\n')}\n]\n}\n`);
  console.log('partidas:', out.lake.length, 'da lagoa (', out.lake.filter((t) => t.hooked).length, 'fisgaram ),', out.duel.length, 'da briga (', out.duel.filter((t) => t.state === 'won').length, 'ganhas ),', Math.round(fs.statSync(TRACES).size / 1024), 'KB');
}

if (process.argv.includes('--tracos')) traces(); else write();
