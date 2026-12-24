'use strict';
// Laboratório da briga: a tela. Desenha o que o motor (self.Briga) diz e leva o dedo até ele.
// Unidades em u: 360 u = largura do palco. O mapeamento do dedo copia o lake_duel_view.gd do jogo.
{
const { Duel, FISH, BASE, STEP } = self.Briga;
const ARTE = self.ARTE;

const INK = '#4a2408', CREAM = '#fff3d6', GOOD = '#9dff86', BAD = '#ffb6a6', SKY = '#aee6ff', SUN = '#ffd93b';
const FONT = 'Fredoka, system-ui, sans-serif';
const WATER = { lambari: 'raso', tilapia: 'raso', carpa: 'meio', pacu: 'meio', tambaqui: 'meio', cascudo: 'meio', traira: 'fundo', pintado: 'fundo', poraque: 'fundo' };
const DEEP = '#0b2c57';
const FRAME_UP = 215;                                  // centro do quadro: altura - isto
const SIZES = { tug: [76, 102], orbit: [66, 97] };     // [patinha, argola]; os outros usam 80 e 118
const GAIN = 1.2, MAX_GAIN = 10, EDGE = 24, BOTTOM = 45;

const reducedQuery = matchMedia('(prefers-reduced-motion: reduce)');
let reduced = reducedQuery.matches;
reducedQuery.addEventListener?.('change', (e) => { reduced = e.matches; });

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, k) => a + (b - a) * k;
const toward = (v, goal, step) => (v < goal ? Math.min(goal, v + step) : Math.max(goal, v - step));
const backOut = (k) => 1 + 2.7 * Math.pow(k - 1, 3) + 1.7 * Math.pow(k - 1, 2);
const smooth = (a, b, v) => { const k = clamp((v - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
const mixColor = (a, b, k) => {
  const x = parseInt(a.slice(1), 16), y = parseInt(b.slice(1), 16);
  const c = (s) => Math.round(lerp((x >> s) & 255, (y >> s) & 255, k));
  return `rgb(${c(16)},${c(8)},${c(0)})`;
};
const store = {
  get(key, fallback) { try { const v = localStorage.getItem(key); return v === null ? fallback : JSON.parse(v); } catch { return fallback; } },
  set(key, value) { try { localStorage.setItem(key, JSON.stringify(value)); } catch { /* sem armazenamento */ } },
};

// ---------------------------------------------------------------- imagens

// Rede de celular falha: cada imagem tem até 4 tentativas antes de desistir.
const IMG = {};
const WAITS = [400, 1000, 2000];
let loaded = false, pending = null;                    // pending: briga pedida antes de a arte chegar

function fetchImage(name, attempt = 0) {
  return new Promise((resolve) => {
    const img = new Image();
    let done = false;
    const end = (ok) => {
      if (done) return;
      done = true; clearTimeout(timer);
      if (ok) {
        IMG[name] = img;
        for (const el of document.querySelectorAll(`img[data-art="${name}"]`)) if (el.src !== img.src) el.src = img.src;
        resolve();
      } else if (attempt < WAITS.length) {
        img.src = '';
        setTimeout(() => fetchImage(name, attempt + 1).then(resolve), WAITS[attempt]);
      } else resolve();                                // desistiu: o jogo segue sem ela
    };
    const timer = setTimeout(() => end(false), 15000);
    img.onload = () => end(true);
    img.onerror = () => end(false);
    img.src = `art/${name}.webp${attempt ? `?r=${attempt}` : ''}`;
  });
}
const loading = Promise.all(Object.keys(ARTE).filter((n) => !n.startsWith('seta')).map((name) => { IMG[name] = new Image(); return fetchImage(name); }));
const ready = (name) => IMG[name].complete && IMG[name].naturalWidth > 0;
const artSrc = (name) => IMG[name].src || `art/${name}.webp`;

// ---------------------------------------------------------------- palco

const canvas = document.getElementById('tela');
const ctx = canvas.getContext('2d', { alpha: false });
const safeProbe = document.getElementById('safe');
const view = { w: 0, h: 0, k: 1, H: 780, ox: 0, oy: 0, dpr: 1, safeTop: 0, safeBottom: 0 };
const geo = {};                                        // posições em u que só mudam com o tamanho
const backdrops = {};                                  // água, margem e deque prontos, um por profundidade

function resize() {
  view.w = innerWidth; view.h = innerHeight;
  view.dpr = Math.min(3, devicePixelRatio || 1);
  view.k = Math.min(view.w, view.h * 0.54) / 360;
  view.H = clamp(view.h / view.k, 560, 860);
  view.ox = (view.w - 360 * view.k) / 2;
  view.oy = Math.max(0, (view.h - view.H * view.k) / 2);
  const style = getComputedStyle(safeProbe);
  view.safeTop = parseFloat(style.paddingTop) || 0;
  view.safeBottom = parseFloat(style.paddingBottom) || 0;
  canvas.width = Math.round(view.w * view.dpr); canvas.height = Math.round(view.h * view.dpr);
  canvas.style.width = `${view.w}px`; canvas.style.height = `${view.h}px`;

  geo.safeTop = Math.max(0, view.safeTop - view.oy) / view.k;
  geo.safeBottom = view.safeBottom / view.k;
  geo.S = clamp(Math.min(view.H * 0.3 + 24, view.H * 0.42 - 72), 220, 322);
  geo.mid = view.H - FRAME_UP - geo.safeBottom;
  geo.top = geo.safeTop + 8;                           // topo do placar
  geo.back = 44 / view.k;                              // largura do botão de voltar, em u

  const back = document.getElementById('voltar').style;
  back.left = `${view.ox + 8 * view.k}px`;
  back.top = `${view.oy + geo.top * view.k + 2}px`;
  document.documentElement.style.setProperty('--palco', `${Math.max(320, Math.round(360 * view.k))}px`);
  clearBackdrops(); pup.resize();
  if (finger.id !== null) anchorFinger();
}

/** Água, margem, deque e balde: não mexem, então ficam prontos num canvas fora da tela. */
function paintBackdrop(water) {
  const scale = view.k * view.dpr;
  const key = `${water}:${canvas.width}x${canvas.height}`;
  const names = [`agua_${water}`, 'margem', 'pier'];
  const slot = backdrops[water] || (backdrops[water] = { canvas: null, key: '' });
  if (key === slot.key) return slot.canvas;
  const backdrop = slot.canvas = slot.canvas || document.createElement('canvas');
  backdrop.width = Math.round(360 * scale); backdrop.height = Math.round(view.H * scale);
  const g = backdrop.getContext('2d', { alpha: false });
  g.scale(scale, scale);
  g.fillStyle = DEEP; g.fillRect(0, 0, 360, view.H);
  if (ready('margem')) g.drawImage(IMG.margem, 0, geo.S - 330, 360, 330);
  const name = `agua_${water}`;
  if (ready(name)) g.drawImage(IMG[name], 0, geo.S, 360, Math.max(ARTE[name].h, view.H - geo.S));
  if (ready('pier')) g.drawImage(IMG.pier, 122 - ARTE.pier.end[0], geo.S - 62 - ARTE.pier.end[1], ARTE.pier.w, ARTE.pier.h);
  if (names.every(ready)) slot.key = key;
  return backdrop;
}
function clearBackdrops() { for (const k in backdrops) backdrops[k].key = ''; }

// Brilhos prontos (nada de shadowBlur nem filtro durante o desenho).
function makeGlow(r, g, b, core = 0.25) {
  const c = document.createElement('canvas'); c.width = c.height = 128;
  const x = c.getContext('2d');
  const grad = x.createRadialGradient(64, 64, 0, 64, 64, 64);
  grad.addColorStop(0, `rgba(${r},${g},${b},1)`);
  grad.addColorStop(core, `rgba(${r},${g},${b},.85)`);
  grad.addColorStop(1, `rgba(${r},${g},${b},0)`);
  x.fillStyle = grad; x.fillRect(0, 0, 128, 128);
  return c;
}
const GLOW = { white: makeGlow(255, 250, 215), blue: makeGlow(120, 215, 255, 0.45), gold: makeGlow(255, 210, 60, 0.45),
  green: makeGlow(150, 255, 110, 0.45), red: makeGlow(255, 70, 50, 0.45), shade: makeGlow(0, 12, 40, 0.55) };

function glow(kind, x, y, r, alpha) {
  if (alpha <= 0.01) return;
  ctx.globalAlpha = Math.min(1, alpha);
  ctx.drawImage(GLOW[kind], x - r, y - r, r * 2, r * 2);
  ctx.globalAlpha = 1;
}

const redBath = document.createElement('canvas');
redBath.width = 4; redBath.height = 128;
{
  const g = redBath.getContext('2d');
  const grad = g.createLinearGradient(0, 0, 0, 128);
  grad.addColorStop(0, 'rgba(237,41,31,0)');
  grad.addColorStop(0.4, 'rgba(237,41,31,.5)');
  grad.addColorStop(1, 'rgba(196,18,18,.76)');
  g.fillStyle = grad; g.fillRect(0, 0, 4, 128);
}

/** Peça centrada em (x, y) com a largura em u. */
function piece(name, x, y, wide, alpha = 1, sx = 1, sy = 1, rot = 0) {
  if (alpha <= 0.01 || !ready(name)) return;
  const w = wide, h = wide * ARTE[name].h / ARTE[name].w;
  ctx.globalAlpha = Math.min(1, alpha);
  if (rot === 0 && sx === 1 && sy === 1) ctx.drawImage(IMG[name], x - w / 2, y - h / 2, w, h);
  else {
    ctx.save(); ctx.translate(x, y); if (rot) ctx.rotate(rot); ctx.scale(sx, sy);
    ctx.drawImage(IMG[name], -w / 2, -h / 2, w, h); ctx.restore();
  }
  ctx.globalAlpha = 1;
}

function circle(x, y, r, color) { ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fillStyle = color; ctx.fill(); }
function ring(x, y, r, width, color, from = 0, to = Math.PI * 2) {
  ctx.beginPath(); ctx.arc(x, y, r, from, to); ctx.lineWidth = width; ctx.strokeStyle = color; ctx.stroke();
}
function box(x, y, w, h, r) {
  ctx.beginPath(); ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath();
}
function path(points) { ctx.beginPath(); ctx.moveTo(points[0][0], points[0][1]); for (let i = 1; i < points.length; i++) ctx.lineTo(points[i][0], points[i][1]); }
function stroke(width, color) { ctx.lineWidth = width; ctx.strokeStyle = color; ctx.stroke(); }

// As palavras grandes são desenhadas uma vez e guardadas.
const words = new Map();
function wordSprite(text, color) {
  const px = text.length < 12 ? 40 : 31;
  const scale = view.k * view.dpr * 1.15;
  const key = `${text}|${color}|${scale.toFixed(2)}`;
  let s = words.get(key);
  if (!s) {
    const c = document.createElement('canvas'), g = c.getContext('2d');
    g.font = `700 ${px}px ${FONT}`;
    const w = g.measureText(text).width + 22, h = px * 1.5 + 10;
    c.width = Math.ceil(w * scale); c.height = Math.ceil(h * scale);
    g.scale(scale, scale);
    g.font = `700 ${px}px ${FONT}`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineJoin = 'round';
    g.lineWidth = 9; g.strokeStyle = INK;
    g.strokeText(text, w / 2, h / 2 + 3); g.strokeText(text, w / 2, h / 2);
    g.fillStyle = color; g.fillText(text, w / 2, h / 2);
    s = { c, w, h };
    words.set(key, s);
  }
  return s;
}
document.fonts?.addEventListener?.('loadingdone', () => words.clear());
document.fonts?.load?.(`700 40px Fredoka`).catch(() => {});

const bench = self.Banca({ ctx, ARTE, IMG, ready, piece, glow, circle, path, stroke, view, geo, INK, CREAM, SUN, FONT, reduced: () => reduced });
const demos = self.Demos({ ARTE, IMG, ready, FONT });
const pup = self.Tiro({ ctx, ARTE, IMG, ready, geo, circle, INK, SUN, reduced: () => reduced });

// ---------------------------------------------------------------- estado da tela

let duel = null, mode = 'menu';            // 'menu' | 'lake' (a lagoa viva) | 'fight' | 'over'
let flow = 'treino', called = null;        // de onde veio a briga e a chamada que veio antes (registro)
let chosen = { fish: 'lambari', diff: store.get('lab.dif', 'normal'), help: store.get('lab.v5.ajuda', '') };
const HELPS = self.Ajudas;
if (!HELPS[chosen.help]) chosen.help = '';
let practice = store.get('lab.v3.treino', 'chamar') === 'brigar' ? 'brigar' : 'chamar';
if (!['calmo', 'normal', 'bravo'].includes(chosen.diff)) chosen.diff = 'normal';
let clock = 0, last = 0, acc = 0, alpha = 1, paused = false, frames = 0, fightTime = 0;
let freeze = null;                         // 'toque' | 'solte': a primeira vez congela
let toqueWant = false;                     // a aula do toque espera o botão chegar ao meio
let lessonSteps = 0;                       // passos que o motor anda a cada toque da aula
let tapSpot = null;                        // onde o dedo bateu por último
let hitstop = 0, overLeft = 0, record = null, writes = null;
const finger = { id: null, x: 0, y: 0, ax: 0, ay: 0, rx: 0, ry: 0, gl: GAIN, gr: GAIN, gd: GAIN, gu: GAIN, phase: '' };
const fx = {};                             // tudo que é só enfeite
let parts = [];
const bubbles = Array.from({ length: 16 }, (_, i) => ({ x: (i * 97) % 350 + 5, y: (i * 53) % 420, r: 1.6 + (i % 4) * 0.8, v: 12 + (i % 5) * 5 }));

function resetFx() {
  Object.assign(fx, {
    squash: 0, squashV: 0, btn: 0, wide: 0, wideV: 0, tapAt: -9, jolt: 0, record: false, white: 0, touchPop: 0, why: '', moves: 0, playFor: 0,
    first: false, begunAt: -1, ok: 0, gold: 0, ringPop: 0, ringShow: 0, red: 0, redA: 0, shake: 0, flash: 0,
    word: '', wordColor: CREAM, wordAge: 0, knot: 0, perfect: 0, power: 0, offFor: 0, turned: 0, learned: {}, lies: 0, lieOn: false,
    fishX: 180, fishY: 0, fishV: 0, face: 1, faceS: 1, pull: 0, rage: 0, rageAge: 9, bend: 0, bendV: 0, pose: '', joy: 0,
    super: 0, heave: 0, calm: 0, dust: 0, enter: null, dissolve: 0, hooked: 0, hookWord: '', rod: null, burstAt: -9, bubbleWait: 0, rockShake: 0, rockStill: 0, shown: 0, coins: 0, falls: [], lastPaw: { x: 0, y: 0 }, flow: 0, spin: 1, endX: 0, endY: 0,
  });
  parts = [];
}

// ---------------------------------------------------------------- partículas

function add(p) { if (parts.length < 80) parts.push(Object.assign({ t: 0, life: 0.5, vx: 0, vy: 0, g: 0, r: 4, spin: 0, rot: 0 }, p)); }
function sparks(x, y, color, n, from = 36, speed = 110) {
  if (reduced) return;
  for (let i = 0; i < n; i++) {
    const a = Math.PI * 2 * i / n + Math.random() * 0.5, v = speed * (0.55 + Math.random() * 0.8);
    add({ kind: i % 3 === 0 ? 'star' : 'dot', x: x + Math.cos(a) * from, y: y + Math.sin(a) * from, vx: Math.cos(a) * v, vy: Math.sin(a) * v, color, r: 2.6 + Math.random() * 2.4, rot: a, spin: 4, life: 0.4 });
  }
}
/** Acerto na patinha: poucas faíscas, da borda de fora do anel para fora. No azul saem de fora do anel do tempo. */
function burst(color, n = 8, x = 180 + duel.paw.x, y = geo.mid + duel.paw.y) {
  if (reduced || clock - fx.burstAt < 0.36) return;
  fx.burstAt = clock;
  const from = duel.phase === 'pull' ? 100 : (SIZES[duel.fish.trick] || [80, 118])[1] * duel.d.reach / 2 + 16;
  for (let i = 0; i < n; i++) {
    const a = Math.PI * 2 * i / n + Math.random() * 0.4;
    const v = 80 + Math.random() * 40;
    add({ kind: i % 3 === 0 ? 'star' : 'dot', x: x + Math.cos(a) * from, y: y + Math.sin(a) * from, vx: Math.cos(a) * v, vy: Math.sin(a) * v, color, r: 2.4 + Math.random() * 1.8, rot: a, spin: 4, life: 0.35 });
  }
}
function drops(x, y, n, spread = 30) {
  if (reduced) return;
  for (let i = 0; i < n; i++) add({ kind: 'bub', x: x + (Math.random() - 0.5) * spread, y: y + (Math.random() - 0.5) * spread * 0.5, vy: -25 - Math.random() * 45, vx: (Math.random() - 0.5) * 20, r: 2 + Math.random() * 4, life: 0.8 });
}
function chips(x, y, n) {
  if (reduced) return;
  for (let i = 0; i < n; i++) add({ kind: 'chip', x: x + (Math.random() - 0.5) * 80, y: y + Math.random() * 12, vx: (Math.random() - 0.5) * 170, vy: -90 - Math.random() * 90, g: 520, r: 2.5 + Math.random() * 3.5, color: i % 2 ? '#8d8a80' : '#c4bfae', spin: 9, life: 0.6 });
}

function drawParts(dt) {
  for (let i = parts.length - 1; i >= 0; i--) {
    const p = parts[i];
    p.t += dt;
    if (p.t >= p.life) { parts.splice(i, 1); continue; }
    p.x += p.vx * dt; p.y += p.vy * dt; p.vy += p.g * dt; p.rot += p.spin * dt;
    if (p.kind !== 'chip') { p.vx *= 1 - dt * 2.5; p.vy *= 1 - dt * 2.5; }
    const k = p.t / p.life;
    if (p.kind === 'ring') { ctx.globalAlpha = 1 - k; ring(p.x, p.y, 14 + 34 * k, 4.5 * (1 - k) + 1, '#fff'); ctx.globalAlpha = 1; continue; }
    if (p.kind === 'gold') {                               // bolinha do caminho estourando
      ctx.globalAlpha = 1 - k; ring(p.x, p.y, 5 + 15 * k, 3 * (1 - k) + 0.6, '#ffe680'); ctx.globalAlpha = 1; continue;
    }
    if (p.kind === 'bolt') { piece('spark', p.x, p.y, p.r, 1 - k * k); continue; }
    if (p.kind === 'fly') {                                // faísca dourada voando do peixe até a patinha do placar
      if (p.sx === undefined) { p.sx = p.x; p.sy = p.y; }
      const e = k * k;
      p.x = lerp(p.sx, 332, e) + Math.sin(Math.PI * k) * (p.ax - p.sx); p.y = lerp(p.sy, geo.top + 24, e); p.vx = p.vy = 0;
      glow('gold', p.x, p.y, 16, 0.9); circle(p.x, p.y, p.r * (1 - 0.4 * k), '#fff3a0'); continue;
    }
    if (p.kind === 'splash') { piece('splash', p.x, p.y - 14 * k, p.r * (0.6 + 0.6 * smooth(0, 0.4, k)), 1 - k * k); continue; }
    ctx.globalAlpha = 1 - k * k;
    if (p.kind === 'bub') { ring(p.x, p.y, p.r, 1.4, '#e8fbff'); circle(p.x - p.r * 0.35, p.y - p.r * 0.35, p.r * 0.28, '#fff'); }
    else if (p.kind === 'star') {
      const r = p.r * 1.9 * (1 - k * 0.5);
      ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.rot);
      ctx.beginPath();
      for (let j = 0; j < 8; j++) { const rr = j % 2 ? r * 0.36 : r, a = j * Math.PI / 4; ctx.lineTo(Math.cos(a) * rr, Math.sin(a) * rr); }
      ctx.closePath(); ctx.fillStyle = p.color; ctx.fill(); ctx.restore();
    } else if (p.kind === 'chip') { ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.rot); ctx.fillStyle = p.color; ctx.fillRect(-p.r, -p.r * 0.7, p.r * 2, p.r * 1.4); ctx.restore(); }
    else circle(p.x, p.y, p.r * (1 - k * 0.6), p.color);
    ctx.globalAlpha = 1;
  }
}

// ---------------------------------------------------------------- briga: começo, eventos, fim

const view$ = (id) => document.getElementById(id);

const RODS = { raso: 'worm', meio: 'dough', fundo: 'lure' };
function start(fish, diff, seed, going) {
  if (!FISH[fish]) return;
  if (!loaded) { pending = { fish, diff: diff || chosen.diff, seed }; markPending(); return; }
  chosen = { fish, diff: diff || chosen.diff, help: chosen.help };
  flow = 'treino'; called = null;
  duel = new Duel(fish, { diff: chosen.diff, help: chosen.help, seed: seed || 1 + Math.floor(Math.random() * 100000) });
  mode = 'fight'; freeze = null; toqueWant = false; lessonSteps = 0; hitstop = 0; acc = 0; alpha = 1; fightTime = 0; frames = 0; record = null;
  resetFx();
  fx.rod = RODS[WATER[fish]];
  if (!going) pup.reset('mouth', 'pull_3');
  fx.fishY = fishDepth();
  fx.wide = (SIZES[duel.fish.trick] || [80])[0];
  fx.first = !store.get('lab.v2.lutou', false);
  dropFinger(false);
  view$('comeco').hidden = true; view$('resultado').hidden = true; view$('voltar').hidden = false;
  document.activeElement?.blur?.();
}

/** Fisgou: a briga começa na mesma cena, com o mesmo peixe saindo da isca para o lugar dele. */
function enterFight(call, from) {
  const clean = from.clean;
  start(call.id, call.diff, undefined, true);
  flow = from.flow; called = from.record; fx.rod = from.rod;
  fx.fishX = from.x; fx.fishY = from.y; fx.face = fx.faceS = -1;
  fx.enter = { t: reduced ? 1 : 0, y: view.H - 104 - geo.safeBottom, size: from.size };
  fx.dissolve = reduced ? 0.2 : 0.25;                      // a água da lagoa vira a água da briga
  fx.hooked = 0.5; fx.hookWord = from.perfect ? 'Perfeito!' : 'Fisgou!';
  if (clean) {                                             // chamou sem susto: a força do Tiro já começa na metade
    duel.power = 0.5;
    if (!reduced) for (let i = 0; i < 9; i++) add({ kind: 'fly', x: from.x, y: from.y, ax: from.x + (i - 4) * 16, life: 0.55 + i * 0.03, r: 5 });
  }
  drops(from.x, from.y, 10, 80);
}

const styleOf = (id) => (practice === 'chamar' ? self.Lago.FISH[id].dance : FISH[id].style);

function markPending() {
  for (const card of view$('grade').children) {
    const waiting = !!pending && card.dataset.fish === pending.fish;
    card.querySelector('small').textContent = waiting ? 'Carregando...' : styleOf(card.dataset.fish);
    card.setAttribute('aria-busy', String(waiting));
  }
}

loading.then(() => {
  loaded = true; clearBackdrops();
  const p = pending; pending = null;
  if (p && mode === 'menu') { if (p.lake) toLake(null); else if (p.call) toLake(p.fish, p.seed); else start(p.fish, p.diff, p.seed); }
});

function menu() {
  // desistiu no meio da luta: também vale para calibrar
  if (mode === 'fight' && duel && fx.begunAt >= 0 && duel.time - fx.begunAt >= 3) keep({ reason: 'quit' });
  pending = null;
  if (mode === 'lake') lagoa.quit();
  called = null;
  duel = null; mode = 'menu'; freeze = null; resetFx(); dropFinger(false); pup.reset('holder', 'wag');
  view$('resultado').hidden = true; view$('voltar').hidden = true; closeHelps();
  buildCards();
  view$('ir').textContent = 'Ir para a lagoa';
  view$('comeco').hidden = false;
}

function events() {
  const d = duel;
  if (!d || !d.events.length) return;
  const list = d.events.splice(0);
  const mid = geo.mid, px = 180 + d.paw.x, py = mid + d.paw.y;
  for (const e of list) {
    switch (e.type) {
      case 'round': fx.ringPop = 1; pup.kick(6); pup.hop(9); if (fx.begunAt < 0) { fx.begunAt = d.time; store.set('lab.v2.lutou', true); } break;
      case 'on': if (d.fish.trick !== 'tug') { burst(GOOD, 8); fx.ringPop = 1; fx.squashV += 3; } break;
      case 'gold': fx.ringPop = 0.8; break;
      case 'hop': fx.squashV -= 7; fx.moves++; break;
      case 'land': fx.squashV += 7; if (!reduced) for (let i = 0; i < 6; i++) add({ kind: 'dot', x: px + (i < 3 ? -48 : 48), y: py + 34, vx: (i < 3 ? -1 : 1) * (30 + i % 3 * 28), vy: -10, color: 'rgba(235,250,255,.8)', r: 4, life: 0.35 }); break;
      case 'turn': burst(CREAM, 6); fx.moves++; break;
      case 'stop':
        if (e.n === undefined) { fx.squashV += 4; break; }       // parada de um truque do peixe
        {                                                        // o azul acabou: comemora o total
          const best = store.get('lab.toques', 0);
          fx.record = e.n >= 8 && e.n > best;
          if (e.n > best) store.set('lab.toques', e.n);
          freeze = null; toqueWant = false; lessonSteps = 0;
          hopWord(); fx.burstAt = -9; pup.hop(15);
          burst(SUN, 10, 180, mid + 8); drops(fx.fishX, fx.fishY, 4, 70);
        }
        break;
      case 'warn': fx.squashV += 4; break;
      case 'red': fx.squashV += 6; pup.kick(6, 1.5); break;
      case 'letgo': burst(SUN, 10); fx.squashV -= 4; pup.kick(-7, 1.6); break;
      case 'perfect': fx.perfect = 0.6; burst(SUN, 10); break;
      case 'pull':
        fx.tapAt = -9; fx.ringPop = 0; hopWord();
        parts = parts.filter((p) => p.kind === 'coin');          // no azul some tudo
        toqueWant = !store.get('lab.v2.toque', false);
        break;
      case 'pump': {
        fx.tapAt = clock; fx.bendV += 7; pup.kick(7, -1.6); fx.super = 0.3; fx.fishV -= 260; fx.jolt = 1; fx.squashV = 0;
        burst(SKY, 4, 180, mid + 8);
        drops(fx.fishX, fx.fishY, 4, 70);
        const at = tapSpot || { x: 180, y: mid };
        add({ kind: 'ring', x: at.x, y: at.y, life: 0.3 });
        if (freeze === 'toque' || toqueWant) {
          if (e.n >= 3) { freeze = null; toqueWant = false; lessonSteps = 0; store.set('lab.v2.toque', true); }
          else if (freeze === 'toque') lessonSteps += 6;
        }
        break;
      }
      case 'touch': fx.shake = 0.2; fx.touchPop = 0.25; fx.white = 0.22; break;
      case 'fury': fx.shake = 0.3; fx.squashV += 5; break;
      case 'power': fx.power = 1; fx.super = 0.6; pup.kick(9); pup.hop(12); sparks(pup.x + 6, geo.S - 98, SUN, 18, 30, 170); break;
      case 'snap':
        fx.knot = 1.2; fx.why = e.why; fx.shake = 0.4; pup.kick(-10, 2.4);
        fx.falls.push({ x: knotX(e.knots), y: geo.top + 24, vx: 30, vy: -90, t: 0 });
        break;
      case 'goal': burst(GOOD, 10); fx.squashV -= 4; fx.learned.tug = true; break;
      case 'stuck': fx.rockShake = 0.2; chips(px, mid + 54, 5); break;
      case 'shake': fx.rockShake = 0.16; fx.wordAge = 0.14; chips(px, mid + 52, 2); break;
      case 'unstuck': chips(px, mid + 54, 9); burst(GOOD, 8); break;
      case 'dig': fx.rockShake = 0.3; fx.shake = 0.15; chips(px, mid + 54, 7); break;
      case 'hehe': burst('#d9a8ff', 6); break;
      case 'leap': fx.moves++; fx.squashV -= 8; add({ kind: 'splash', x: px, y: mid + 48, r: 56, life: 0.35 }); break;
      case 'splash': fx.squashV += 9; add({ kind: 'splash', x: px, y: mid + 48, r: 80, life: 0.35 }); drops(px, mid + 60, 6, 120); break;
      case 'spark': fx.squashV += 2.5; break;
      case 'shock':
        fx.flash = 0.22; fx.shake = 0.25;
        if (!reduced) for (let i = 0; i < 5; i++) {
          const a = i * 1.26 - 0.3;
          add({ kind: 'bolt', x: px + Math.cos(a) * 92, y: py + Math.sin(a) * 82, r: 30, life: 0.3 });
        }
        break;
      case 'prizeGot':
        sparks(180 + e.x, mid + e.y, SUN, 6, 24, 80);
        add({ kind: 'coin', x: 180 + e.x, y: mid + e.y, life: 0.6 });
        break;
      case 'prizeGone': drops(180 + e.x, mid + e.y, 5); break;
      case 'won': finish(); sparks(180, geo.S, SUN, 20, 20, 190); add({ kind: 'splash', x: fx.fishX, y: geo.S, r: 110, life: 0.6 }); break;
      case 'lost': finish(); break;
      default: break;
    }
  }
}

/** Guarda o registro da partida (também quando desiste no meio). */
const newId = () => Date.now().toString(36) + Array.from({ length: 4 }, () => 'abcdefghijklmnopqrstuvwxyz'[Math.floor(Math.random() * 26)]).join('');
function keep(extra) {
  const id = newId();
  record = { id, data: Object.assign(duel.report(), { vote: null, liked: false, flow, callId: called ? called.id : null, at: Date.now(), w: innerWidth, h: innerHeight, fps: fightTime > 0.5 ? Math.round(frames / fightTime) : null }, extra) };
  save();
}

/** Acabou a briga: deixa a festa passar antes da folha. */
function finish() {
  if (mode !== 'fight') return;
  mode = 'over'; freeze = null; overLeft = 1.3; fx.endX = fx.fishX; fx.endY = fx.fishY;
  const stars = duel.stars();
  if (stars > bestStars(duel.id, duel.diff)) store.set(`lab.estrelas.${duel.diff}.${duel.id}`, stars);
  keep();
}

const bestStars = (fish, diff) => store.get(`lab.estrelas.${diff}.${fish}`, 0);

// Banco da hospedagem, se existir. Uma gravação por vez e erros calados.
const database = self.claude?.use ? Promise.resolve().then(() => self.claude.use('db')).catch(() => null) : Promise.resolve(null);
function write(path, data) {
  const copy = JSON.parse(JSON.stringify(data));
  writes = (writes || Promise.resolve()).then(() => database).then((db) => db && db.doc(path).set(copy)).catch(() => {});
}
function save() { if (record) write(`brigas/${record.id}`, record.data); }
function saveCall(call, from) {
  const rec = { id: newId(), data: Object.assign(call.report(), { vote: null, flow: from, at: Date.now(), w: innerWidth, h: innerHeight, fps: null }) };
  write(`chamadas/${rec.id}`, rec.data);
  return rec;
}

// ---------------------------------------------------------------- telas em HTML

const STAR = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m12 2.6 2.8 5.9 6.4.8-4.7 4.4 1.2 6.3L12 16.9 6.3 20l1.2-6.3-4.7-4.4 6.4-.8Z"/></svg>';
function starsInto(el, n) {
  el.innerHTML = STAR + STAR + STAR;
  [...el.children].forEach((s, i) => s.classList.toggle('on', i < n));
  el.setAttribute('role', 'img'); el.setAttribute('aria-label', `${n} de 3 estrelas`);
}

function buildCards() {
  const grid = view$('grade');
  grid.textContent = '';
  for (const [id, f] of Object.entries(FISH)) {
    const b = document.createElement('button');
    b.type = 'button'; b.className = 'cartao'; b.dataset.fish = id;
    b.innerHTML = `<span class="foto"><img data-art="peixe_${id}" src="${artSrc(`peixe_${id}`)}" alt=""></span><b></b><small></small><span class="estrelas"></span>`;
    b.querySelector('b').textContent = f.name;
    b.querySelector('small').textContent = styleOf(id);
    starsInto(b.querySelector('.estrelas'), bestStars(id, chosen.diff));
    b.addEventListener('click', () => {
      if (practice === 'brigar') start(id, chosen.diff);
      else if (loaded) toLake(id);
      else { pending = { fish: id, call: true }; markPending(); }
    });
    grid.appendChild(b);
  }
  for (const b of view$('dificuldade').querySelectorAll('[data-d]')) b.setAttribute('aria-pressed', String(b.dataset.d === chosen.diff));
  for (const b of view$('treino').querySelectorAll('button')) b.setAttribute('aria-pressed', String(b.dataset.t === practice));
  markPending(); showHelp();
}

for (const b of view$('dificuldade').querySelectorAll('[data-d]')) {
  b.addEventListener('click', () => { chosen.diff = b.dataset.d; store.set('lab.dif', chosen.diff); buildCards(); });
}

/** Escolher a ajuda (vazio tira). */
function setHelp(id, from) {
  chosen.help = HELPS[id] ? id : ''; store.set('lab.v5.ajuda', chosen.help);
  lagoa.setHelp(chosen.help, from); showHelp();
}
function showHelp() {
  const h = HELPS[chosen.help], b = view$('ajuda');
  b.querySelector('img').hidden = !h; if (h) { b.querySelector('img').dataset.art = h.art; b.querySelector('img').src = artSrc(h.art); }
  b.querySelector('span').textContent = h ? h.name : 'Ajuda';
}
/** A folha das ajudas: cada cartão mostra, em desenho animado, o que ela faz. */
const DEMO = { w: 156, h: 74 };
let demoOn = false;
function openHelps() {
  const grid = view$('a-grade'); grid.textContent = '';
  for (const [id, h] of Object.entries(HELPS)) {
    const b = document.createElement('button'); b.type = 'button'; b.className = 'ajuda'; b.dataset.h = id; b.setAttribute('aria-pressed', String(chosen.help === id));
    b.innerHTML = `<canvas aria-hidden="true"></canvas><span class="linha"><img data-art="${h.art}" src="${artSrc(h.art)}" alt=""><b></b></span><small></small><i class="certo"><img data-art="certo" src="${artSrc('certo')}" alt=""></i>`;
    b.querySelector('b').textContent = h.name; b.querySelector('small').textContent = h.text;
    b.addEventListener('click', () => pickHelp(id, b));
    grid.appendChild(b);
  }
  view$('a-tirar').hidden = !chosen.help;
  view$('ajudas').hidden = false;
  if (!demoOn) { demoOn = true; requestAnimationFrame(drawDemos); }
}
/** Escolheu: o cartão fica dourado, a folha desce e a ajuda voa até a linha. */
function pickHelp(id, card) {
  const same = chosen.help === id, r = card.querySelector('.linha img').getBoundingClientRect(), from = [(r.left + r.width / 2 - view.ox) / view.k, (r.top + r.height / 2 - view.oy) / view.k];
  for (const o of view$('a-grade').children) o.setAttribute('aria-pressed', String(o === card));
  setTimeout(() => { closeHelps(); if (!same) setHelp(id, from); }, reduced ? 0 : 160);
}
function closeHelps() { view$('ajudas').hidden = true; demoOn = false; }
function drawDemos(now) {
  if (!demoOn || view$('ajudas').hidden) { demoOn = false; return; }
  requestAnimationFrame(drawDemos);
  const list = view$('a-grade').querySelectorAll('canvas');
  list.forEach((c, i) => {
    const wide = c.clientWidth, dpr = Math.min(3, devicePixelRatio || 1), k = wide / DEMO.w, W = Math.round(wide * dpr), H = Math.round(DEMO.h * k * dpr);
    if (!W) return;
    if (c.width !== W || c.height !== H) { c.width = W; c.height = H; }
    const id = c.parentElement.dataset.h, g = c.getContext('2d'); g.setTransform(k * dpr, 0, 0, k * dpr, 0, 0);
    demos.draw(g, id, now / 1000 + i * 0.55, DEMO.w, DEMO.h, HELPS[id].art, reduced);
  });
}
view$('ajuda').addEventListener('click', openHelps);
view$('a-fechar').addEventListener('click', closeHelps);
view$('a-tirar').addEventListener('click', () => { closeHelps(); setHelp(''); });
view$('ajudas').addEventListener('click', (e) => { if (e.target === view$('ajudas')) closeHelps(); });

/** Depois de perder (ou ganhar apertado): a ajuda que resolve o que deu errado. */
function suggestHelp() {
  const d = duel, last = d.stats.snaps[d.stats.snaps.length - 1], c = called ? called.data : null;
  const order = [];
  if (d.state !== 'won' || d.stars() < 3) for (const [id, h] of Object.entries(HELPS)) if (h.fixes.includes(d.state === 'won' ? last : d.lastFail)) order.push(id);
  if (c && c.lost >= 2) order.push('float'); if (c && c.scares >= 2) order.push('glow');
  if (d.state !== 'won') order.push('swivel', 'steel_line');
  return order.find((id) => id !== chosen.help) || '';
}
view$('r-ajuda').addEventListener('click', () => { setHelp(view$('r-ajuda').dataset.h); again(duel.id, duel.diff); });

for (const b of view$('treino').querySelectorAll('button')) {
  b.addEventListener('click', () => { practice = b.dataset.t; store.set('lab.v3.treino', practice); buildCards(); });
}
view$('ir').addEventListener('click', () => {
  if (loaded) toLake(null);
  else { pending = { lake: true }; view$('ir').textContent = 'Carregando...'; }
});

const TIPS = { off: 'Siga a patinha com o dedo', edge: 'Não deixe ele chegar na ponta', red: 'Ficou vermelha? Tire o dedo',
  free: 'Dourada? Segure e siga', idle: 'Grudou? Sacuda sem parar' };

function showResult() {
  const d = duel, won = d.state === 'won', sheet = view$('resultado');
  sheet.inert = true;                                      // quem ainda está batendo não vota sem querer
  setTimeout(() => { sheet.inert = false; }, 700);
  sheet.classList.toggle('perdeu', !won);
  view$('r-titulo').textContent = won ? 'Pegou!' : 'Escapou!';
  view$('r-peixe').dataset.art = `peixe_${d.id}`;
  view$('r-peixe').src = artSrc(`peixe_${d.id}`);
  view$('r-peixe').alt = d.fish.name;
  starsInto(view$('r-estrelas'), d.stars());
  view$('r-tempo').textContent = `${d.fish.name}, ${Math.round(d.time)} segundos`;
  const tip = !won && TIPS[d.lastFail];
  view$('r-dica').textContent = tip || '';
  view$('r-dica').hidden = !tip;
  const help = suggestHelp(), tryIt = view$('r-ajuda');
  tryIt.hidden = !help;
  if (help) {
    tryIt.dataset.h = help; tryIt.querySelector('img').dataset.art = HELPS[help].art; tryIt.querySelector('img').src = artSrc(HELPS[help].art);
    tryIt.querySelector('b').textContent = `Tente com: ${HELPS[help].name}`; tryIt.querySelector('small').textContent = HELPS[help].text;
  }
  const scares = called ? called.data.scares : 0;
  view$('r-chamada').textContent = !called ? '' : scares === 0 ? 'Chamou sem susto!' : scares === 1 ? '1 susto' : `${scares} sustos`;
  view$('r-chamada').hidden = !called;
  view$('voto-chamar').hidden = !called;
  view$('r-denovo').textContent = flow === 'lagoa' ? 'Pescar de novo' : 'De novo';
  for (const b of sheet.querySelectorAll('[data-v]')) b.setAttribute('aria-pressed', 'false');
  view$('r-gostei').setAttribute('aria-pressed', 'false');
  view$('r-mais').hidden = !(won && d.stars() === 3 && d.diff !== 'bravo');
  view$('r-outro').textContent = flow === 'lagoa' ? 'Sair' : 'Outro peixe';
  view$('voltar').hidden = true;
  sheet.hidden = false;
  sheet.scrollTop = sheet.scrollHeight;
}

function votes(id, target, send) {
  for (const b of view$(id).children) {
    b.addEventListener('click', () => {
      const rec = target();
      if (!rec) return;
      rec.data.vote = b.dataset.v;
      for (const o of view$(id).children) o.setAttribute('aria-pressed', String(o === b));
      send(rec);
    });
  }
}
votes('r-voto', () => record, save);
votes('r-voto-chamar', () => called, (rec) => write(`chamadas/${rec.id}`, rec.data));
view$('r-gostei').addEventListener('click', () => {
  if (!record) return;
  record.data.liked = !record.data.liked;
  view$('r-gostei').setAttribute('aria-pressed', String(record.data.liked));
  save();
});
/** Repete o mesmo começo: a lagoa com a mesma isca, ou o mesmo treino. */
function again(fish, diff) {
  if (flow === 'lagoa') toLake(null, 0, lagoa.baitId);
  else if (called) toLake(fish);
  else start(fish, diff);
}
view$('r-denovo').addEventListener('click', () => again(duel.id, duel.diff));
view$('r-outro').addEventListener('click', menu);
view$('r-mais').addEventListener('click', () => {
  chosen.diff = duel.diff === 'calmo' ? 'normal' : 'bravo';
  store.set('lab.dif', chosen.diff);
  again(duel.id, chosen.diff);
});
view$('voltar').addEventListener('click', menu);

// ---------------------------------------------------------------- dedo

const toU = (e) => ({ x: (e.clientX - view.ox) / view.k, y: (e.clientY - view.oy) / view.k });

/** 1:1 vezes 1,2; se não couber até a borda, sobe o necessário. */
function gain(need, room, hard) { return clamp(need / Math.max(room, hard * 0.6, 10), GAIN, MAX_GAIN); }

/** Ancora o dedo onde a argola está e mede quanto cabe até cada borda. Vale a cada troca de fase. */
function anchorFinger() {
  const d = duel;
  if (!d) return;
  finger.ax = finger.x; finger.ay = finger.y; finger.rx = d.ring.x; finger.ry = d.ring.y; finger.phase = d.phase;
  const wide = BASE.region.x + 6, deep = BASE.region.y + 6;   // o alcance que o dedo precisa ter
  finger.gr = gain(wide - d.ring.x, 360 - EDGE - finger.x, 360 - finger.x);
  finger.gl = gain(wide + d.ring.x, finger.x - EDGE, finger.x);
  finger.gd = gain(deep - d.ring.y, view.H - BOTTOM - geo.safeBottom - finger.y, 0);
  finger.gu = gain(deep + d.ring.y, finger.y - 80, finger.y);
}

function fingerDown(x, y) {
  finger.x = x; finger.y = y; tapSpot = { x, y };
  if (mode === 'lake') { lagoa.down(x, y, true); return; }
  if (!duel || mode !== 'fight') return;
  duel.press();
  anchorFinger();
  events();
}

function fingerMove(x, y) {
  const d = duel, dx = x - finger.x, dy = y - finger.y;
  finger.x = x; finger.y = y;
  if (mode === 'lake') { lagoa.move(dx, dy); return; }     // na lagoa a isca anda no mesmo quadro
  if (!d || mode !== 'fight' || !d.holding) return;
  if (d.phase !== finger.phase) { finger.x -= dx; finger.y -= dy; anchorFinger(); finger.x = x; finger.y = y; }
  if (d.phase === 'pull') {
    tapSpot = { x, y };
    d.move(dx * GAIN, dy * GAIN);
  } else {
    const ox = x - finger.ax, oy = y - finger.ay;
    const gx = ox >= 0 ? finger.gr : finger.gl, gy = oy >= 0 ? finger.gd : finger.gu;
    const wx = finger.rx + ox * gx, wy = finger.ry + oy * gy;
    const hx = clamp(wx, -BASE.ringX, BASE.ringX), hy = clamp(wy, -BASE.ringY, BASE.ringY);
    // Passou do fim do curso: o ponto de partida vai junto, e voltar responde na hora.
    if (hx !== wx) finger.ax = x - (hx - finger.rx) / gx;
    if (hy !== wy) finger.ay = y - (hy - finger.ry) / gy;
    d.move(hx - d.ring.x, hy - d.ring.y);
  }
  events();
}

function fingerUp() {
  if (mode === 'lake') { lagoa.up(); return; }
  if (!duel || mode !== 'fight') return;
  const wasHolding = duel.holding;
  duel.release();
  if (freeze === 'solte' && wasHolding) { freeze = null; store.set('lab.v2.solte', true); }
  events();
}

function dropFinger(release = true) {
  if (finger.id === null) return;
  finger.id = null;
  if (release) fingerUp();
}

/** O Tiro e a patinha do placar: com a força cheia, um toque chama a força. */
function onDog(x, y) {
  return Math.hypot(x - pup.x - 6, y - (geo.S - 98)) < 52 || Math.hypot(x - 332, y - (geo.top + 24)) < 30;
}

canvas.addEventListener('pointerdown', (e) => {
  e.preventDefault();
  if (e.button > 0 || (mode !== 'fight' && mode !== 'lake')) return;
  const p = toU(e);
  if (mode === 'lake' && finger.id !== null) { tapSpot = p; lagoa.down(p.x, p.y, false); return; }
  if (mode === 'fight' && duel.power >= 1 && onDog(p.x, p.y) && duel.tapDog()) { events(); return; }
  if (mode === 'fight' && finger.id !== null) {          // no azul todo dedo conta; fora dele, só o primeiro
    if (duel.phase === 'pull') { tapSpot = p; duel.tap(); events(); }
    return;
  }
  finger.id = e.pointerId;
  try { canvas.setPointerCapture(e.pointerId); } catch { /* evento sintético */ }
  fingerDown(p.x, p.y);
});
canvas.addEventListener('pointermove', (e) => {
  e.preventDefault();
  if (e.pointerId !== finger.id) return;
  if (e.clientX < 0 || e.clientY < 0 || e.clientX > innerWidth || e.clientY > innerHeight) { dropFinger(); return; }
  const p = toU(e);
  fingerMove(p.x, p.y);
});
for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) {
  canvas.addEventListener(type, (e) => { if (e.pointerId === finger.id) { e.preventDefault(); dropFinger(); } });
}
for (const type of ['touchstart', 'touchmove', 'touchend']) canvas.addEventListener(type, (e) => e.preventDefault(), { passive: false });
for (const type of ['gesturestart', 'contextmenu', 'dblclick']) document.addEventListener(type, (e) => e.preventDefault());
addEventListener('blur', () => dropFinger());
document.addEventListener('visibilitychange', () => { if (document.hidden) dropFinger(); });

// ---------------------------------------------------------------- simulação

function stepOnce() {
  duel.step();
  events();
  if (duel.holding && duel.phase !== finger.phase && finger.id !== null) anchorFinger();
  if (freeze || mode !== 'fight') return;
  if (toqueWant) {
    if (duel.phase !== 'pull') toqueWant = false;
    else if (duel.pullClock >= 0.25) { freeze = 'toque'; toqueWant = false; lessonSteps = 0; }
  }
  // o vermelho congela um instante depois (dentro da tolerância), já com a patinha e o "Solte!" na tela
  if (duel.holding && duel.danger === 2 && duel.redHold > 0.1 && !duel.hidden && !store.get('lab.v2.solte', false)) freeze = 'solte';
}

function advance(dt) {
  if (mode === 'lake') return;                              // a lagoa anda os próprios passos no update
  if (freeze === 'toque' && lessonSteps > 0 && !paused) {   // aula: cada toque anda um pouquinho
    for (acc += dt; acc >= STEP && lessonSteps > 0; acc -= STEP) { lessonSteps--; stepOnce(); }
    alpha = 1; return;
  }
  if (mode !== 'fight' || freeze || paused) { if (paused || freeze) alpha = 1; return; }
  fightTime += dt; frames++;
  if (hitstop > 0) { hitstop -= dt; return; }
  acc += dt;
  while (acc >= STEP && mode === 'fight' && !freeze && hitstop <= 0) { stepOnce(); acc -= STEP; }
  if (freeze || mode !== 'fight') acc = 0;
  alpha = freeze ? 1 : acc / STEP;
}

// ---------------------------------------------------------------- enfeites: molas, palavra, peixe

/** Em tela baixa o peixe encolhe um pouco para caber entre a água e a palavra. */
const fishScale = () => clamp((geo.mid - 166 - geo.S - 24) / 80, 0.75, 1);
const fishDepth = () => {
  const belly = (ARTE[`peixe_${duel.id}`].h - ARTE[`peixe_${duel.id}`].center[1]) * fishScale();
  const limit = geo.mid - 166 - belly;                     // a barriga nunca chega na palavra
  const bottom = Math.min(Math.max(view.H - 400, geo.S + 70), limit), top = Math.min(geo.S + 45, bottom - 24);
  return lerp(top, bottom, duel ? clamp(duel.length / duel.total, 0, 1) : 0.7);
};

const hopWord = () => { fx.wordAge = 0; };
const KNOT = { red: 'Solte mais cedo!', off: 'Fique na patinha!', free: 'Segure e siga!', edge: 'Leve para o verde!', idle: 'Sacuda mais!' };

function chooseWord(dt) {
  const d = duel;
  let word = '', color = CREAM;
  fx.knot -= dt; fx.perfect -= dt; fx.power -= dt;
  if (d.phase === 'play' && d.holding && !freeze) fx.playFor += dt;
  const on = d.holding && d.on;
  fx.offFor = d.holding && !d.on && d.phase === 'play' ? fx.offFor + dt : 0;
  const trick = d.fish.trick;
  if (d.phase === 'play') {
    if (trick === 'orbit' && on && !freeze) { fx.turned += dt; if (fx.turned > 1.6) fx.learned.orbit = true; }
    if (trick === 'tug' && d.good) fx.learned.tug = true;
    if (trick === 'mud') { if (d.hidden) fx.learned.hid = true; else if (fx.learned.hid) fx.learned.mud = true; }
    if (trick === 'fake') {
      const lie = d.ghosts.length > 0 && !!d.ghosts[0].fake;
      if (lie && !fx.lieOn) fx.lies++;
      fx.lieOn = lie;
    }
  }
  const gold = d.danger === 0 && (d.phase === 'play' || d.phase === 'rest');
  const follows = trick !== 'tug' && trick !== 'stuck';
  if (fx.hooked > 0) { word = fx.hookWord; color = SUN; }
  else if (d.danger > 0) { word = d.holding ? 'Solte!' : 'Não toque!'; color = BAD; }
  else if (d.phase === 'cheer') {
    const n = d.lastTaps;
    if (n > 0) { word = fx.record ? `Recorde! ${n}` : n === 1 ? '1 toque!' : `${n} toques!`; color = SUN; }
  }
  else if (d.phase === 'pull') { word = 'Toque rápido!'; color = SKY; }     // no azul só isto importa
  else if (fx.knot > 0) { word = KNOT[fx.why] || 'Fique na patinha!'; color = BAD; }
  else if (fx.perfect > 0) { word = 'Perfeito!'; color = SUN; }
  else if (fx.power > 0) { word = 'Força!'; color = SUN; }
  else if (d.phase === 'wait' || (gold && !d.holding)) { word = 'Segure!'; color = GOOD; }
  else if (gold) {
    if (trick === 'stuck' && d.stuck) { word = 'Sacuda!'; color = GOOD; }
    else if (follows && (fx.offFor > 0.5 || (fx.first && fx.moves < 2 && fx.playFor < 4 && d.stage === 0))) { word = 'Siga a patinha!'; color = GOOD; }
    else if (trick === 'orbit' && !fx.learned.orbit) { word = 'Gire junto!'; color = GOOD; }
    else if (trick === 'tug' && !fx.learned.tug) { word = 'Leve para o verde!'; color = GOOD; }
    else if (trick === 'fake' && fx.lieOn && fx.lies <= 2) { word = '? é mentira!'; color = '#e6c2ff'; }
    else if (trick === 'mud' && d.hidden && !fx.learned.mud) { word = 'Siga as bolhas!'; }
  }
  if (mode !== 'fight') word = '';
  if (word !== fx.word) { fx.word = word; fx.wordColor = color; fx.wordAge = 0; }
  fx.wordAge += dt;
}

/** Mola em passos curtos: anda igual a 60 ou a 30 quadros por segundo. */
function spring(value, velocity, target, stiff, damp, dt) {
  for (let left = Math.min(dt, 0.1); left > 1e-6; left -= 1 / 60) {
    const h = Math.min(left, 1 / 60);
    velocity += (target - value) * stiff * h;
    velocity *= Math.exp(-damp * h);
    value += velocity * h;
  }
  return [value, velocity];
}

function update(dt) {
  clock += dt;
  for (const b of bubbles) {
    b.y -= b.v * dt;
    if (b.y < 0) { b.y = view.H - geo.S; b.x = 5 + Math.random() * 350; }
  }
  fx.shake = Math.max(0, fx.shake - dt); fx.flash = Math.max(0, fx.flash - dt);
  if (mode === 'lake') { if (!paused) lagoa.update(dt); return; }
  const d = duel;
  if (!d) { if (!paused) pup.update(dt, tiroWant(dt)); return; }
  fx.dissolve = Math.max(0, fx.dissolve - dt);
  if (fx.enter) { fx.enter.t += dt / 0.5; if (fx.enter.t >= 1) fx.enter = null; }
  fx.hooked = Math.max(0, fx.hooked - dt);
  chooseWord(dt);
  const small = dt;
  [fx.squash, fx.squashV] = spring(fx.squash, fx.squashV, d.crouch, 260, 15, small);
  const cheer = d.phase === 'cheer';
  const blue = (d.phase === 'pull' || cheer) && mode === 'fight';
  fx.btn = reduced ? +blue : toward(fx.btn, blue ? 1 : 0, dt / 0.18);
  const wide = blue ? (cheer ? 96 : 132) : d.fury ? 96 : (SIZES[d.fish.trick] || [80])[0];
  [fx.wide, fx.wideV] = spring(fx.wide, fx.wideV, wide, 420, 22, small);
  if (reduced) fx.wide = wide;
  fx.jolt = Math.max(0, fx.jolt - dt / 0.18); fx.white = Math.max(0, fx.white - dt); fx.touchPop = Math.max(0, fx.touchPop - dt);
  [fx.bend, fx.bendV] = spring(fx.bend, fx.bendV, Math.max(d.pull * 0.5, d.heat), 160, 11, small);
  if (reduced) { fx.squash = 0; fx.squashV = 0; fx.bend = Math.max(d.pull * 0.5, d.heat); }
  fx.squash = clamp(fx.squash, -1, 1.2);
  const red = d.phase === 'red';
  if (red) fx.red = reduced ? 1 : toward(fx.red, 1, dt / 0.16);
  fx.redA = toward(fx.redA, red ? 1 : 0, dt / (red ? 0.08 : 0.2));
  if (fx.redA <= 0) fx.red = 0;
  const good = d.holding && d.good && d.danger === 0 && d.phase === 'play';
  const gold = d.holding && d.gold && d.danger === 0 && d.phase === 'play';
  fx.ok = toward(fx.ok, good ? 1 : 0, dt / 0.1);
  fx.gold = toward(fx.gold, gold ? 1 : 0, dt / 0.1);
  fx.ringShow = toward(fx.ringShow, d.holding && mode === 'fight' && d.phase !== 'pull' && d.phase !== 'cheer' && !d.fury ? 1 : 0, dt / 0.1);
  fx.ringPop = Math.max(0, fx.ringPop - dt / 0.22);
  if (d.spin) { fx.spin = d.spin; fx.flow += d.spin * dt * 0.7; }
  if (d.stage !== fx.rage) { fx.rage = d.stage; fx.rageAge = 0; }
  fx.rageAge += dt;
  fx.super = Math.max(0, fx.super - dt);
  fx.pull = toward(fx.pull, d.pull, dt * 6);
  if (!freeze && !paused) pup.update(dt, tiroWant(dt));
  if (d.danger > 0 && d.holding && mode === 'fight' && !reduced && (fx.dust -= dt) < 0) { fx.dust = 0.07; add({ kind: 'dot', x: pup.x + 14 - Math.random() * 46, y: geo.S - 61, vx: -30 - Math.random() * 40, vy: -14 - Math.random() * 20, color: 'rgba(255,246,222,.9)', r: 3 + Math.random() * 3, life: 0.4 }); }

  // peixe: atraso macio atrás da patinha
  const name = `peixe_${d.id}`, half = ARTE[name].w / 2 * fishScale();
  const tx = clamp(180 + d.paw.x, half - 4, 364 - half);
  const before = fx.fishX;
  fx.fishX += (tx - fx.fishX) * Math.min(1, dt * (reduced ? 40 : 6));
  const speed = (tx - before);
  if (Math.abs(speed) > 14) { fx.face = Math.sign(speed); fx.calm = 0; }
  else if ((fx.calm += dt) > 0.3 && Math.abs(pup.tip[0] - fx.fishX) > 24) fx.face = Math.sign(pup.tip[0] - fx.fishX);      // parado, ele vira para a linha
  fx.faceS = reduced ? fx.face : toward(fx.faceS, fx.face, dt * 10);
  [fx.fishY, fx.fishV] = spring(fx.fishY, fx.fishV, fishDepth(), 90, 13, small);
  fx.bubbleWait -= dt;
  if (fx.bubbleWait <= 0 && mode === 'fight') {
    if (d.phase === 'red') { fx.bubbleWait = 0.18; drops(fx.fishX, fx.fishY, 3, 80); }
    else if (d.hidden) { fx.bubbleWait = 0.25; drops(180 + d.paw.x, geo.mid + d.paw.y - 40, 2, 26); }
    else { fx.bubbleWait = 0.7; drops(fx.fishX + fx.face * half * 0.7, fx.fishY - 6, 1, 6); }
  }
  // pedra do cascudo
  fx.rockShake = Math.max(0, fx.rockShake - dt);

  if (mode === 'over') {
    overLeft -= dt;
    if (overLeft <= 0 && view$('resultado').hidden) showResult();
  }
}

// ---------------------------------------------------------------- desenho: lagoa, deque, Tiro, vara, peixe

function drawLake(water) {
  const S = geo.S;
  ctx.drawImage(paintBackdrop(water || (duel ? WATER[duel.id] : 'raso')), 0, 0, 360, view.H);
  // bolhinhas
  ctx.globalAlpha = 0.45;
  ctx.lineWidth = 1.2; ctx.strokeStyle = '#dff8ff';
  for (const b of bubbles) {
    if (b.y < 8 || S + b.y > view.H) continue;
    ctx.beginPath(); ctx.arc(b.x + (reduced ? 0 : Math.sin(clock * 1.7 + b.x) * 3), S + b.y, b.r, 0, Math.PI * 2); ctx.stroke();
  }
  // linha da superfície
  const wave = (x, amp, speed) => S + (reduced ? 0 : Math.sin(x / 23 + clock * speed) * amp + Math.sin(x / 9 - clock * speed * 1.7) * amp * 0.35);
  ctx.globalAlpha = 0.9;
  ctx.beginPath(); ctx.moveTo(0, wave(0, 1.6, 2.4));
  for (let x = 12; x <= 360; x += 12) ctx.lineTo(x, wave(x, 1.6, 2.4));
  stroke(2.2, '#f4fdff');
  ctx.globalAlpha = 0.4;
  ctx.beginPath(); ctx.moveTo(0, wave(40, 2, -1.8) + 7);
  for (let x = 12; x <= 360; x += 12) ctx.lineTo(x, wave(x + 40, 2, -1.8) + 7);
  stroke(1.4, '#f4fdff');
  ctx.globalAlpha = 1;
}

/** O que o Tiro faz agora: pose, carga da vara e jeito do corpo. Na briga a vara está sempre na boca dele. */
function tiroWant(dt) {
  const d = duel;
  if (!d) return Object.assign(pup.idle(dt), { rod: 'worm' });
  const w = { rod: fx.rod, hold: 'mouth', pose: 'pull_3', load: 0.05, tail: [5, 5, 4], swap: 0.1 };
  const pull = clamp(fx.bend, 0, 1.2);
  if (d.state === 'won') { if (pup.state.hopT > 0.36 && !reduced) { pup.hop(20); pup.kick(0, 2); } return Object.assign(w, { hold: 'holder', pose: 'joy', load: 0.7, tail: [19, 15, 0] }); }
  if (d.state === 'lost') return Object.assign(w, { hold: 'holder', pose: 'sad', load: 0, tail: [1.5, 3, -9] });
  if (d.phase === 'cheer') return Object.assign(w, { pose: 'pull_0', load: 0.12, tail: [20, 14, 8] });
  if (d.phase === 'pull') {                                // azul: cada toque é um tranco para trás
    const k = clamp(1 - (clock - fx.tapAt) / 0.24, 0, 1);
    return Object.assign(w, { pose: k > 0 ? (d.pumpCount % 2 ? 'super' : 'pull_2') : 'pull_1', swap: 0.05, dx: -7 * k, load: 0.5 + 0.55 * k, tail: [13, 8, 12] });
  }
  if (fx.super > 0) return Object.assign(w, { pose: 'super', dx: -6, load: 1, tail: [15, 7, 14] });
  if (d.danger > 0) return d.holding ? Object.assign(w, { pose: 'drag', x: 86, load: 0.95 + 0.3 * d.heat, shake: 0.7, tail: [17, 5, 12] }) : Object.assign(w, { lean: -0.05, load: 0.1, tail: [9, 6, 8] });
  if (d.phase === 'wait') return w;
  if (!d.holding) return Object.assign(w, { lean: 0.05, load: 0, tail: [4, 5, 0] });
  if (d.on) {                                              // puxa em ondas: a cabeça vai para trás e volta
    fx.heave += dt * (5 + 2 * d.pull);
    const p = 0.5 - 0.5 * Math.cos(fx.heave), hard = pull > 0.55;
    return Object.assign(w, { pose: p < 0.36 ? 'pull_0' : hard && p > 0.78 ? 'pull_2' : 'pull_1', dx: -3 * p, dy: hard ? 0 : 4 * p, load: 0.28 + 0.5 * pull + 0.2 * p, tail: [8, 7, 8] });
  }
  return Object.assign(w, { pose: 'pull_0', lean: 0.07, load: 0.25 + 0.6 * d.heat, tail: [6, 5, 4] });
}

function drawTiro() {
  if (duel && duel.power >= 1 && mode === 'fight') {       // força cheia: ele pede para ser tocado
    const x = pup.x + 6, y = geo.S - 98, beat = 0.5 + 0.5 * Math.sin(clock * 9);
    glow('gold', x, y, 66 + beat * 6, 0.75); ring(x, y, 50 + beat * 4, 6, INK); ring(x, y, 50 + beat * 4, 3.2, SUN);
  }
  pup.draw();
}

function fishName() {
  const d = duel;
  const strong = fx.pull > 0.55 || d.heat > 0.6 || d.danger > 0 || d.phase === 'pull';
  return `peixe_${d.id}${strong && d.state !== 'won' ? '_forca' : ''}`;
}

/** Onde o peixe está e para onde fica a boca dele. */
function fishPose() {
  const d = duel, name = fishName(), a = ARTE[name];
  let x = fx.fishX, y = fx.fishY, rot = 0, alphaF = 1;
  if (!reduced) { x += Math.sin(clock * 2.1) * 3; y += Math.sin(clock * 3.2) * 4; rot = Math.sin(clock * 4.2) * 0.045; }
  if (!reduced) { const j = Math.sin(fx.jolt * Math.PI * 3) * fx.jolt; x += j * 9; rot -= j * 0.12; }
  if ((d.phase === 'red' || d.danger === 2) && !reduced) { x += Math.sin(clock * 47) * 4; y += Math.sin(clock * 39) * 3; rot += Math.sin(clock * 31) * 0.18; }
  if (d.state === 'won') {                               // salta para o deque
    const k = smooth(0, 1, (1.3 - overLeft) / 0.9);
    x = lerp(fx.endX, 180, k); y = lerp(fx.endY, geo.S - 62, k) - Math.sin(Math.PI * k) * 80; rot = reduced ? 0 : (1 - k) * -0.5 + Math.sin(clock * 16) * 0.1;
  } else if (d.state === 'lost') {
    const k = clamp((1.3 - overLeft) / 1.1, 0, 1);
    x = fx.endX + fx.face * 260 * k * k; y = fx.endY + 40 * k; alphaF = 1 - k;
  }
  const face = fx.faceS >= 0 ? Math.max(0.12, fx.faceS) : Math.min(-0.12, fx.faceS);
  const size = fx.enter ? lerp(fx.enter.size, fishScale(), smooth(0, 1, fx.enter.t)) : fishScale();
  const mx = x + (a.mouth[0] - a.center[0]) * face * size, my = y + ((a.mouth[1] - a.center[1]) + rot * (a.mouth[0] - a.center[0]) * face) * size;
  return { name, a, size, x, y, rot, face, mx, my, alpha: alphaF };
}

function drawLine(fish) {
  const d = duel, tip = pup.tip;
  const heat = d.heat;
  const color = heat >= 0.86 ? '#ff4a36' : heat >= 0.62 ? mixColor('#ff9a2e', '#ff4a36', (heat - 0.62) / 0.24)
    : heat >= 0.34 ? mixColor('#ffd93b', '#ff9a2e', (heat - 0.34) / 0.28) : mixColor(d.help === 'steel_line' ? '#c9dcea' : '#fff3d6', '#ffd93b', heat / 0.34);
  const slack = !d.holding && d.phase !== 'pull' && mode === 'fight';
  const points = [];
  for (let i = 0; i <= 14; i++) {
    const k = i / 14, sag = Math.sin(Math.PI * k);
    let x = lerp(tip[0], fish.mx, k), y = lerp(tip[1], fish.my, k);
    if (slack) x += sag * (22 + (reduced ? 0 : Math.sin(clock * 3 + k * 4) * 3));
    else if (heat > 0.65 && !reduced) x += Math.sin(clock * 60 + k * 16) * 2.6 * sag;
    points.push([x, y]);
  }
  if (d.state !== 'lost') {
    ctx.globalAlpha = 0.55; path(points); stroke(3.6, INK); ctx.globalAlpha = 1;
    path(points); stroke(1.9, color);
  }
  pup.drawTip();
}

function drawFish(f) {
  const d = duel;
  if (!ready(f.name) || f.alpha <= 0) return;
  ctx.save();
  ctx.globalAlpha = f.alpha;
  ctx.translate(f.x, f.y); ctx.scale(f.face * f.size, f.size); ctx.rotate(f.rot);
  ctx.drawImage(IMG[f.name], -f.a.center[0], -f.a.center[1], f.a.w, f.a.h);
  if (d.phase === 'pull' && mode === 'fight') {           // tonto: mais claro
    ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 0.28 + (reduced ? 0 : 0.1 * Math.sin(clock * 9));
    ctx.drawImage(IMG[f.name], -f.a.center[0], -f.a.center[1], f.a.w, f.a.h);
    ctx.globalCompositeOperation = 'source-over';
  }
  ctx.restore();
  if (mode !== 'fight') return;
  const hx = f.x + (f.a.eye[0] - f.a.center[0]) * f.face, top = f.y - 34;
  if (d.phase === 'pull') {
    for (let i = 0; i < 2; i++) {
      const ang = (reduced ? 0 : clock * 5) + i * Math.PI;
      piece('spark', hx + Math.cos(ang) * 26, top - 6 + Math.sin(ang) * 8, 22, 1);
    }
  }
  for (let i = 0; i < fx.rage; i++) {
    const newest = i === fx.rage - 1;
    const pop = newest && !reduced && fx.rageAge < 0.4 ? 1 + 0.9 * Math.sin(Math.PI * clamp(fx.rageAge / 0.4, 0, 1)) : 1;
    piece('raiva', hx - f.face * i * 24, top - 8 - (i % 2) * 6, 24 * pop * (reduced ? 1 : 1 + 0.07 * Math.sin(clock * 8 + i)), 1);
  }
  if (d.fury) {
    const puff = reduced ? 0.5 : (clock * 2.6) % 1;
    for (const side of [-1, 1]) {
      piece('vapor', f.x + side * (f.a.w * 0.42 + puff * 14), f.y - 20 - puff * 12, 34 + puff * 10, 1 - puff * 0.7, side, 1);
    }
  }
}

// ---------------------------------------------------------------- desenho: o quadro da patinha

function drawRedBath() {
  if (fx.redA <= 0) return;
  const top = view.H - (170 + geo.safeBottom) * fx.red;
  ctx.globalAlpha = fx.redA;
  ctx.drawImage(redBath, 0, top, 360, view.H - top + 1);
  ctx.globalAlpha = 1;
}

function chevron(x, y, ang, size) {
  const c = Math.cos(ang), s = Math.sin(ang);
  const at = (a, b) => [x + c * a - s * b, y + s * a + c * b];
  path([at(-size * 0.6, size * 0.8), at(size * 0.6, 0), at(-size * 0.6, -size * 0.8)]);
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';
  stroke(9, INK); stroke(4.6, CREAM);
}

/** O cercado onde a patinha anda. Fica atrás de tudo; some quase todo no azul e acende no vermelho. */
function drawRegion() {
  const d = duel, mid = geo.mid, a = 1 - 0.75 * fx.btn;
  if (fx.red > 0.01) {                                     // brilho vermelho em volta
    const pulse = reduced ? 1 : 0.85 + 0.15 * Math.sin(clock * 14);
    ctx.lineJoin = 'round';
    for (const [w, k] of [[30, 0.16], [18, 0.26], [8, 0.5]]) {
      ctx.globalAlpha = k * fx.red * pulse; box(180 - 172, mid - 108, 344, 216, 50); ctx.lineWidth = w; ctx.strokeStyle = '#ff3b2e'; ctx.stroke();
    }
    ctx.globalAlpha = 1;
  }
  const open = fx.enter ? backOut(clamp(fx.enter.t, 0, 1)) : 1;
  if (ARTE.regiao && ready('regiao')) { piece('regiao', 180, mid, 348, a * Math.min(1, open), open, open); return; }
  ctx.globalAlpha = 0.1 * a; box(180 - 171, mid - 107, 342, 214, 50); ctx.fillStyle = '#fff'; ctx.fill();
  ctx.globalAlpha = 0.8 * a; ctx.lineWidth = 5; ctx.strokeStyle = '#c9954f'; ctx.stroke();
  ctx.globalAlpha = a;
  for (const [bx, by] of [[-150, -100], [0, -107], [150, -100], [-150, 100], [0, 107], [150, 100]]) {
    circle(180 + bx, mid + by, 8, INK); circle(180 + bx, mid + by, 6, '#e8553f'); circle(180 + bx - 2, mid + by - 2, 2, '#fff');
  }
  ctx.globalAlpha = 1;
}

/** Trilho do cabo de guerra: as pontas com a corda ficam no tamanho natural, só o meio estica. */
function drawRail(y, width, alpha) {
  if (!ready('duel_rail')) return;
  const m = ARTE.duel_rail, img = IMG.duel_rail, px = img.naturalWidth / m.w, end = 62, x = 180 - width / 2;
  ctx.globalAlpha = alpha;
  const part = (from, w, at, wide) => ctx.drawImage(img, from * px, 0, w * px, img.naturalHeight, at, y - m.h / 2, wide, m.h);
  part(0, end, x, end);
  part(end, m.w - end * 2, x + end - 0.3, width - end * 2 + 0.6);
  part(m.w - end, end, x + width - end, end);
  ctx.globalAlpha = 1;
}

function drawTrack() {
  const d = duel, mid = geo.mid, a = 1 - fx.btn;
  if (a <= 0) return;
  // lugares onde ele pode parar
  for (const p of d.places) {
    if (d.fish.trick === 'stuck') piece('pedra', 180 + p.x, mid + p.y + 42, 120, 0.35 * a);
    else { ctx.globalAlpha = 0.16 * a; circle(180 + p.x, mid + p.y, 29, '#fff'); ctx.globalAlpha = 1; }
  }
  if (d.fish.trick === 'tug') { drawRail(mid + 4, 300, a); return; }
  if (d.fish.trick !== 'orbit') return;
  const rx = d.rx > 8 ? d.rx : d.t.rx, ry = d.ry > 8 ? d.ry : d.t.ry;
  ctx.globalAlpha = 0.45 * a; ctx.beginPath(); ctx.ellipse(180, mid, rx, ry, 0, 0, Math.PI * 2); ctx.lineWidth = 13; ctx.strokeStyle = '#08243f'; ctx.stroke();
  ctx.globalAlpha = a;
  for (let i = 0; i < 30; i++) {
    const ang = Math.PI * 2 * i / 30 + fx.flow * 1.6;
    circle(180 + Math.cos(ang) * rx, mid + Math.sin(ang) * ry, 3.2, '#fff2d1');
  }
  ctx.globalAlpha = 1;
  piece('duel_stump', 180, mid, 36, a);
  if (d.phase === 'play' || d.phase === 'wait') {
    const base = Math.hypot(d.paw.x, d.paw.y) > 8 ? Math.atan2(d.paw.y / ry, d.paw.x / rx) : -Math.PI / 2;
    for (const side of [1.15, Math.PI + 0.6]) {
      const t = base + fx.spin * side;
      chevron(180 + Math.cos(t) * rx, mid + Math.sin(t) * ry, Math.atan2(ry * Math.cos(t) * fx.spin, -rx * Math.sin(t) * fx.spin), 12);
    }
  }
}

function drawGhosts() {
  const d = duel, mid = geo.mid;
  if (!d.ghosts.length || mode !== 'fight') return;
  const wide = (SIZES[d.fish.trick] || [80])[0];
  let from = [180 + d.paw.x, mid + d.paw.y];
  d.ghosts.forEach((g, i) => {
    const x = 180 + g.x, y = mid + g.y, a = [0.4, 0.26, 0.18][i] ?? 0.18;
    // arco pontilhado ligando
    if (i > 0) from = [180 + d.ghosts[i - 1].x, mid + d.ghosts[i - 1].y];
    const lift = 58;
    for (let j = 1; j < 9; j++) {
      const k = j / 9, qx = lerp(from[0], x, k), qy = lerp(from[1], y, k) - Math.sin(Math.PI * k) * lift;
      if (Math.abs(x - from[0]) > 30) { circle(qx, qy, 3.4, 'rgba(74,36,8,.6)'); circle(qx, qy, 2.1, '#fff'); }
    }
    if (g.fake) piece('fake', x, y, wide * 1.04, 0.85);
    else {
      piece('hold', x, y, wide, a);
      ctx.globalAlpha = Math.min(1, a * 2); ring(x, y, wide * 0.52, 2, '#fff'); ctx.globalAlpha = 1;
    }
  });
}

function drawGoal() {
  const d = duel;
  if (!d.goal || d.phase === 'pull' || d.phase === 'cheer' || mode !== 'fight') return;
  const x = 180 + d.goal.x, y = geo.mid + (d.goal.y || 0), beat = reduced ? 0 : Math.sin(clock * 5);
  const fade = d.phase === 'warn' || d.phase === 'red' ? 0.3 : 1;
  const fill = d.t.flip ? clamp((d.m.inside || 0) / d.t.flip, 0, 1) : 0;
  glow('green', x, y, 96 + beat * 3, (0.4 + 0.45 * fill) * fade);
  piece('duel_goal', x, y, 128 * d.d.reach * (1 + 0.04 * beat + 0.08 * fill), fade);
}

/** Onde a patinha está na tela agora (no azul ela vai para o meio; no vermelho treme). */
function pawSpot() {
  const d = duel;
  let x = 180 + lerp(d.pawPrev.x, d.paw.x, alpha), y = geo.mid + lerp(d.pawPrev.y, d.paw.y, alpha);
  x = lerp(x, 180, fx.btn); y = lerp(y, geo.mid, fx.btn);
  if (d.phase === 'red' && !reduced && d.phaseDur - d.phaseLeft < 0.18) x += Math.sin(clock * 90) * 5;
  if (d.phase === 'red' && !reduced) x += Math.sin(clock * 55) * 1.3;
  if (fx.enter) y = lerp(fx.enter.y, y, backOut(clamp(fx.enter.t, 0, 1)));
  return [x, y];
}

/** A face do botão: quanto está afundada (0..1). Desce na hora e volta em 0,12 s. */
function pressed() {
  if (duel.phase !== 'pull') return 0;
  const age = clock - fx.tapAt;
  let k = age < 0.06 ? 1 : clamp(1 - (age - 0.06) / 0.12, 0, 1);
  if (finger.id !== null) k = 1;
  if (beating() && Math.abs(Math.cos(Math.PI * beat())) < 0.35) k = 1;
  return k;
}
/** A mãozinha batendo: desde o começo até o primeiro toque, e de novo se parar. */
const beating = () => duel.phase === 'pull' && (duel.pumpCount === 0 || clock - fx.tapAt > 0.6);
const beat = () => (reduced ? 0.5 : (clock % 0.3) / 0.3);

/** O fim do tempo chegando: nos últimos 0,9 s o anel fica coral, pulsa e o botão treme. */
const ending = () => duel.phase === 'pull' && duel.phaseLeft < 0.9;
const shiver = () => (ending() && !reduced ? Math.sin(clock * 70) * (1 + 2 * (1 - duel.phaseLeft / 0.9)) : 0);
/** No fim o botão dá um salto enquanto encolhe. */
const jumped = () => (duel.phase !== 'cheer' || reduced ? 0 : -24 * Math.sin(Math.PI * clamp((duel.phaseDur - duel.phaseLeft) / 0.45, 0, 1)));

/** Base do botão (um cilindro, para parecer de apertar) e o anel do tempo. */
function drawButtonBase() {
  const d = duel, a = fx.btn, cheer = d.phase === 'cheer';
  if (a <= 0 || (d.phase !== 'pull' && !cheer)) return;
  const x = 180, y = geo.mid + 6;
  glow('blue', x, y, 126 + (reduced ? 0 : 6 * Math.sin(clock * 8)), 0.55 * a);
  glow('shade', x, y + 34, 100, 0.8 * a);
  ctx.globalAlpha = a;
  if (!cheer) timeRing(x, y + 4, 93, clamp(d.tire, 0, 1), ending());
  buttonBase(x + shiver(), y + jumped(), cheer ? fx.wide / 132 : 1);   // o cilindro treme, salta e encolhe junto da face
  ctx.globalAlpha = 1;
}

/** O cilindro do botão azul (usado na briga e na mordida). */
function buttonBase(cx, cy, s) {
  ctx.save();
  const x = cx, y = cy;
  ctx.translate(x, y); ctx.scale(s, s); ctx.translate(-x, -y);
  // lateral escura por baixo, tampo claro em cima
  circle(x, y + 16, 72, INK);
  circle(x, y + 15, 68, '#0c3f6b');
  ctx.fillStyle = '#0c3f6b'; ctx.fillRect(x - 70, y, 140, 15);
  path([[x - 70, y], [x - 70, y + 15]]); stroke(4, INK);
  path([[x + 70, y], [x + 70, y + 15]]); stroke(4, INK);
  circle(x, y, 72, INK); circle(x, y, 68, '#2b8fd6'); ring(x, y, 65, 3, '#7cc8f5');
  ctx.restore();
}

/** Anel do tempo do botão: branco, coral e pulsando no fim. */
function timeRing(x, y, radius, k, low) {
  const beat2 = low && !reduced ? 0.5 + 0.5 * Math.sin(clock * 20) : 0;
  const rr = radius + 5 * beat2, wd = 13 + 4 * beat2;
  ring(x, y, rr, wd + 7, INK);
  ring(x, y, rr, wd, '#123f63');
  if (k > 0.004) {
    ctx.lineCap = 'round';
    ring(x, y, rr, wd, low ? '#ff6b52' : '#fff', -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * k);
  }
}

function drawPaw(x, y) {
  const d = duel, mid = geo.mid;
  let wide = fx.wide;
  const danger = d.danger, blue = d.phase === 'pull' || d.phase === 'cheer';
  let id = 'hold';
  if (blue) id = 'duel_paw_tired';
  else if (danger === 2 || (danger === 1 && (reduced || Math.floor(clock * 16) % 2 === 0))) id = 'duel_paw_red';

  if (d.stuck || (d.fish.trick === 'stuck' && !blue && d.rock && mode === 'fight')) {
    const rx = 180 + d.rock.x, k = fx.rockShake > 0 && !reduced ? Math.sin(clock * 75) * 5 : 0;
    if (d.stuck) piece('pedra', rx + k, mid + d.rock.y + 42, 136);
  }
  if (d.airborne) {                                        // sombra no trilho
    const high = clamp(-d.paw.y / 112, 0, 1);
    glow('shade', x, mid + (d.ghosts[0] ? d.ghosts[0].y : 0) + 8, 44 - 12 * high, 0.8 - 0.25 * high);
    wide *= 1 + 0.12 * high;
  } else if (!blue) glow('shade', x, y + 9, wide * 0.66, 0.5);

  if (blue) { /* o brilho do botão vai por baixo da base */ }
  else if (danger === 2) glow('red', x, y, wide * 1.15, 0.9);
  else if (fx.gold > 0) glow('gold', x, y, wide * 0.9, 0.45 * fx.gold);
  else glow('white', x, y, wide * 0.8, 0.28);

  let sx = 1, sy = 1, tilt = 0, dy = 0;
  if (blue) {
    const k = pressed() * fx.btn;                          // a face fica alta e afunda na base
    dy = -8 * fx.btn + 11 * k + jumped(); x += shiver(); sx = 1 + 0.02 * k; sy = 1 - 0.06 * k;
  } else {
    const breathe = reduced ? 0 : 0.012 * Math.sin(clock * 3.4);
    sx = 1 + 0.17 * fx.squash + breathe; sy = 1 - 0.19 * fx.squash + breathe; dy = wide * 0.09 * fx.squash;
    tilt = d.lean * 0.28 + (d.airborne && !reduced ? Math.sign(d.paw.x) * 0.15 : 0) + (d.phase === 'play' && !reduced ? clamp((d.paw.x - d.pawPrev.x) * 0.05, -0.18, 0.18) : 0);
  }
  const alphaP = d.hidden ? 0 : 1;
  piece(id, x, y + dy, wide, alphaP, sx, sy, tilt);
  if (fx.white > 0) { ctx.globalCompositeOperation = 'lighter'; piece(id, x, y + dy, wide, Math.min(1, fx.white * 5) * 0.8, sx, sy, tilt); ctx.globalCompositeOperation = 'source-over'; }
}

/** Anel azul em volta da patinha: quanto falta para puxar (no azul, o tempo que resta). */
function drawTireRing(x, y) {
  const d = duel;
  if (d.danger === 2 || mode !== 'fight' || d.hidden || d.phase === 'pull' || d.phase === 'cheer') return;
  const r = (SIZES[d.fish.trick] || [80, 118])[1] * d.d.reach / 2 + 9;
  ring(x, y, r, 9, 'rgba(5,28,55,.42)');
  const k = clamp(d.tire, 0, 1);
  if (k <= 0.004) return;
  const from = -Math.PI / 2, to = from + Math.PI * 2 * k;
  ctx.lineCap = 'round';
  ring(x, y, r, 10, INK, from, to);
  ring(x, y, r, 6.4, '#5ccdff', from, to);
  ring(x, y, r - 1.4, 1.4, '#d6f4ff', from, to);
  if (k > 0.04) glow(d.gold ? 'gold' : 'white', x + Math.cos(to) * r, y + Math.sin(to) * r, (d.gold ? 19 : 10) + k * 4, d.gold ? 1 : 0.45 + 0.4 * k);
}

function drawMud() {
  const d = duel;
  if (mode !== 'fight') return;
  d.clouds.forEach((c, i) => {
    const s = reduced ? 1 : 1 + 0.04 * Math.sin(clock * 2 + i * 2);
    piece('mud', 180 + c.x, geo.mid + c.y, c.r * 2.3 * s, 1, i % 2 ? -1 : 1, 1);
  });
}

function drawCharge(x) {
  const c = duel.charge;
  if (!c || mode !== 'fight') return;
  const y = geo.mid - 80;
  for (let i = 0; i < c.n; i++) {
    const ox = x + (i - (c.n - 1) / 2) * 34;
    const lit = i < c.lit;
    if (lit) glow('gold', ox, y, 26, 0.8);
    const pop = lit && i === c.lit - 1 && !reduced ? 1 + 0.35 * Math.max(0, 1 - c.k * 4) : 1;
    piece(lit ? 'orbe' : 'orbe_off', ox, y, 28 * pop);
  }
}

function drawRope(from, to, taut, a) {
  const d = duel;
  const dx = to[0] - from[0], dy = to[1] - from[1], len = Math.hypot(dx, dy);
  const nx = len > 1 ? -dy / len : 1, ny = len > 1 ? dx / len : 0;
  const points = [];
  for (let i = 0; i < 15; i++) {
    const k = i / 14, sag = Math.sin(Math.PI * k);
    let x = lerp(from[0], to[0], k), y = lerp(from[1], to[1], k);
    if (taut) {
      if (!reduced) { const s = Math.sin(clock * 55 + k * 9) * 2.4 * Math.max(0.3, d.pull) * sag; x += nx * s; y += ny * s; }
    } else {
      x += clamp(-dx * 0.16, -16, 16) * sag; y += 9 * sag;
      if (d.heat > 0.65 && !reduced) x += Math.sin(clock * 62 + k * 14) * 2.4 * sag;
    }
    points.push([x, y]);
  }
  const color = d.heat > 0.62 ? mixColor('#ff9a2e', '#ff4a36', clamp((d.heat - 0.62) / 0.24, 0, 1)) : mixColor('#d9a760', '#ff9a2e', clamp(d.heat / 0.62, 0, 1));
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';
  ctx.globalAlpha = a;
  path(points); stroke(9.5, INK); stroke(5.8, color);
  ctx.beginPath();
  for (let i = 1; i < points.length - 1; i += 2) {
    let ux = points[i + 1][0] - points[i - 1][0], uy = points[i + 1][1] - points[i - 1][1];
    const l = Math.hypot(ux, uy) || 1; ux /= l; uy /= l;
    let ax = -uy + ux * 0.8, ay = ux + uy * 0.8; const al = Math.hypot(ax, ay); ax *= 2.9 / al; ay *= 2.9 / al;
    ctx.moveTo(points[i][0] - ax, points[i][1] - ay); ctx.lineTo(points[i][0] + ax, points[i][1] + ay);
  }
  stroke(1.8, '#ffe9b8');
  ctx.globalAlpha = 1;
}

function drawArgola(px, py) {
  const d = duel;
  if (fx.ringShow <= 0 || mode !== 'fight' || d.phase === 'pull' || d.phase === 'cheer') return;
  const attached = d.attached;
  const x = attached ? px : 180 + d.ring.x, y = attached ? py : geo.mid + d.ring.y;
  const across = (SIZES[d.fish.trick] || [80, 118])[1] * d.d.reach;
  const pop = reduced ? 0 : fx.ringPop * fx.ringPop;
  const scale = 1 + 0.15 * pop + (reduced ? 0 : (1 - fx.ringShow) * 0.25);
  const a = ARTE.duel_ring, unit = across / a.w * scale;
  const loop = [x + (a.loop[0] - a.center[0]) * unit, y + (a.loop[1] - a.center[1]) * unit];
  const hand = finger.id !== null ? [finger.x, finger.y] : [x, y + 112];
  drawRope(loop, hand, d.phase === 'play' && (d.fish.trick === 'tug' || d.stuck), fx.ringShow);
  if (fx.ok > 0) { ctx.globalAlpha = 0.36 * fx.ok * fx.ringShow; ring(x, y, across * 0.47 * scale, 15, '#a6ff66'); ctx.globalAlpha = 1; }
  if (fx.gold > 0) { ctx.globalAlpha = 0.28 * fx.gold * fx.ringShow; ring(x, y, across * 0.47 * scale, 13, '#ffe15a'); ctx.globalAlpha = 1; }
  const layer = (name, al) => {
    if (al <= 0.01 || !ready(name)) return;
    const m = ARTE[name];
    ctx.globalAlpha = al;
    ctx.drawImage(IMG[name], x - m.center[0] * unit, y - m.center[1] * unit, m.w * unit, m.h * unit);
    ctx.globalAlpha = 1;
  };
  if (fx.ok < 1 && fx.gold < 1) layer('duel_ring', fx.ringShow);
  layer('duel_ring_ok', fx.ringShow * fx.ok * (fx.gold < 1 ? 1 : 0));
  layer('duel_ring_gold', fx.ringShow * fx.gold);
  glow('white', hand[0], hand[1], 36, 0.42 * fx.ringShow);
  piece('duel_knob', hand[0], hand[1], 36, fx.ringShow);
}

function number(n, x, y, px) {
  ctx.font = `700 ${px}px ${FONT}`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
  ctx.lineWidth = 9; ctx.strokeStyle = INK; ctx.strokeText(`${n}`, x, y);
  ctx.fillStyle = SUN; ctx.fillText(`${n}`, x, y);
}

/** Número dourado saltando a cada toque e a mãozinha que bate no botão. */
function drawButtonTop() {
  const d = duel, mid = geo.mid;
  if (d.phase !== 'pull' || mode !== 'fight') return;
  if (d.pumpCount > 0) {                                   // fica na tela entre um toque e outro
    const age = clock - fx.tapAt, pop = reduced ? 1 : 1 + 0.35 * Math.max(0, 1 - age / 0.16);
    const px = Math.min(60, 40 + d.pumpCount * 1.4) * pop, x = 302, y = mid - 52 - (reduced ? 0 : 8 * Math.max(0, 1 - age / 0.16));
    number(d.pumpCount, x, y, px);
  }
  if (beating()) {
    const k = beat(), lift = reduced ? 0 : Math.abs(Math.cos(Math.PI * k));
    const x = 198, y = mid + 14;
    if (k > 0.5 && !reduced) { const rip = (k - 0.5) * 2; ctx.globalAlpha = 1 - rip; ring(x, y, 12 + rip * 34, 4, '#fff'); ctx.globalAlpha = 1; }
    hand(x + lift * 20, y + lift * 30, 1, 1.6);
  }
}

/** Vermelho: a mão com um X ao lado da patinha. */
function drawNoTouch(x, y) {
  const d = duel;
  if (d.danger === 0 || mode !== 'fight' || freeze === 'solte') return;   // na aula, só a mão que sai
  const far = Math.max(fx.wide / 2, fx.ringShow > 0.5 ? 60 : 0) + 30;
  const hx = x + far <= 332 ? x + far : x - far;
  const pop = fx.touchPop > 0 && !reduced ? 1 + fx.touchPop * 1.4 : 1;
  piece('hand', hx, y + 4, 46 * pop);
  piece('mark_x', hx + 9, y + 18, 30 * pop);
}

/** A mãozinha com o dedo apontando em (x, y). */
function hand(x, y, a = 1, k = 1.3) {
  if (!ready('hand') || a <= 0) return;
  const m = ARTE.hand;
  ctx.globalAlpha = a;
  ctx.drawImage(IMG.hand, x - m.finger[0] * k, y - m.finger[1] * k, m.w * k, m.h * k);
  ctx.globalAlpha = 1;
}

function drawHands(px, py) {
  const d = duel, mid = geo.mid;
  if (mode !== 'fight') return;
  const phase = (period) => (reduced ? 0.45 : (clock % period) / period);
  const waiting = d.phase === 'wait' || (!d.holding && d.danger === 0 && (d.phase === 'play' || d.phase === 'rest'));
  if (waiting) {
    const k = phase(1.3), down = smooth(0, 0.35, k) - smooth(0.7, 1, k);
    const x = px + 6 + 14 * (1 - down), y = py + 22 + 34 * (1 - down);
    if (down > 0.9) {
      const rip = clamp((k - 0.35) / 0.35, 0, 1);
      ctx.globalAlpha = 1 - rip; ring(x, y, 12 + rip * 26, 3, '#fff'); ctx.globalAlpha = 1;
    }
    hand(x, y);
  } else if (freeze === 'solte') {                       // o dedo sai da tela
    const k = phase(0.9), up = smooth(0.1, 0.65, k);
    const at = finger.id !== null ? [finger.x, finger.y] : [180 + d.ring.x, mid + d.ring.y + 112];
    const x = clamp(at[0] + 58 + up * 22, 40, 320), y = at[1] - 12 - up * 56;
    ctx.globalAlpha = 1 - smooth(0.75, 1, k);
    for (let i = 0; i < 3; i++) ring(x - 14, y + 34, 16 + i * 9, 3.4, '#fff', Math.PI * 0.6, Math.PI * 1.15);
    ctx.globalAlpha = 1;
    hand(x, y, 1 - smooth(0.82, 1, k));
  } else if (d.stuck && d.m.idle > 0.8) {
    const k = reduced ? 0.5 : 0.5 + 0.5 * Math.sin(clock * 9);
    const x = 180 + d.rock.x - 46 + 92 * k, y = mid + d.rock.y + 70;
    chevron(180 + d.rock.x - 66, y + 8, Math.PI, 11); chevron(180 + d.rock.x + 66, y + 8, 0, 11);
    hand(x, y);
  }
}

function drawPrize() {
  const d = duel, b = d.prize;
  if (!b || mode !== 'fight') return;
  const x = 180 + lerp(b.prev.x, b.x, alpha), y = geo.mid + lerp(b.prev.y, b.y, alpha);
  const s = reduced ? 1 : 1 + 0.05 * Math.sin(clock * 8);
  glow('gold', x, y, 36, 0.5);
  piece('moeda', x, y, 26 * s);
  piece('bubble', x, y, 50, 1, s, 2 - s);
}

function drawCoins(dt) {
  for (const p of parts) {
    if (p.kind !== 'coin') continue;
    const k = clamp(p.t / p.life, 0, 1), e = k * k;
    if (p.sx === undefined) { p.sx = p.x; p.sy = p.y; }
    piece('moeda', lerp(p.sx, 318, e), lerp(p.sy, geo.top + 64, e) - Math.sin(Math.PI * k) * 50, 30 - 10 * k);
    if (k + dt / p.life >= 1) fx.shown = duel.prizes;
  }
}

function drawWord() {
  if (!fx.word) return;
  const d = duel;
  const y = geo.mid - 128;
  let pop = 1;
  if (!reduced) {
    const age = fx.wordAge;
    pop = age < 0.14 ? 0.6 + 0.62 * (age / 0.14) : 1 + 0.22 * Math.max(0, 1 - (age - 0.14) / 0.1);
    if (fx.word === 'Solte!' || fx.word === 'Não toque!') pop *= 1 + 0.06 * Math.sin(clock * 16) + fx.touchPop * 1.6;
  }
  drawWordAt(fx.word, fx.wordColor, y, pop);
}
function drawWordAt(text, color, y, pop = 1, max = Infinity) {
  const s = wordSprite(text, color);
  pop = Math.min(pop, max / s.w);                          // palavra comprida diminui em vez de cortar
  ctx.drawImage(s.c, 180 - s.w * pop / 2, y - s.h * pop / 2, s.w * pop, s.h * pop);
}

// ---------------------------------------------------------------- placar e régua

const knotX = (i) => 262 + i * (duel.knotsMax > 3 ? 14 : 17);

function label(text, x, y, px, weight, color) {
  ctx.font = `${weight} ${px}px ${FONT}`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
  ctx.fillStyle = color; ctx.fillText(text, x, y);
}

function panel(x, y, w, h, r) {
  box(x, y + 3, w, h, r); ctx.fillStyle = 'rgba(74,36,8,.4)'; ctx.fill();
  box(x, y, w, h, r); ctx.fillStyle = CREAM; ctx.fill(); stroke(2.6, '#9a6430');
}

function drawScore(dt) {
  const d = duel, top = geo.top;
  // placa do nome, com uma bolinha por rodada
  panel(110, top, 140, 48, 13);
  label(d.fish.name, 180, top + 14, 18, 700, INK);
  label(d.fish.nick, 180, top + 32, 14, 500, '#7a4a1c');
  for (let i = 0; i < d.rounds; i++) {
    const x = 180 + (i - (d.rounds - 1) / 2) * 17, y = top + 56, now = i === d.stage;
    circle(x, y, now ? 6.6 : 5, INK); circle(x, y, now ? 4.4 : 3, i <= d.stage ? SUN : CREAM);
  }
  if (d.help && ready(HELPS[d.help].art)) {                // a ajuda da vez, ao lado do nome
    const a = ARTE[HELPS[d.help].art], k = 30 / Math.max(a.w, a.h), x = 84, y = top + 24;
    circle(x, y, 20, INK); circle(x, y, 17.6, CREAM); ctx.drawImage(IMG[HELPS[d.help].art], x - a.w * k / 2, y - a.h * k / 2, a.w * k, a.h * k);
  }
  // nós: contas douradas num cordão
  const n = d.knotsMax, y = top + 24;
  path([[knotX(0), y], [knotX(n - 1), y]]); stroke(4.4, INK); stroke(2.2, '#d9a760');
  for (let i = 0; i < n; i++) {
    const x = knotX(i);
    if (i < d.knots) { circle(x, y, 7.6, INK); circle(x, y, 5.6, '#ffc93c'); circle(x - 1.8, y - 1.8, 1.8, '#fff6c8'); }
    else { circle(x, y, 5.4, INK); circle(x, y, 3.4, '#b9a58a'); }
  }
  for (let i = fx.falls.length - 1; i >= 0; i--) {
    const k = fx.falls[i];
    k.t += dt; k.vy += 420 * dt; k.x += k.vx * dt; k.y += k.vy * dt;
    if (k.t > 0.9) { fx.falls.splice(i, 1); continue; }
    ctx.globalAlpha = 1 - k.t; circle(k.x, k.y, 7.6, INK); circle(k.x, k.y, 5.6, '#ffc93c'); ctx.globalAlpha = 1;
  }
  // patinha do Tiro, enchendo de baixo para cima
  const px = 332, full = d.power >= 1, size = 40 * (full && !reduced ? 1 + 0.09 * Math.sin(clock * 9) : 1);
  if (full) glow('gold', px, y, 36, 0.9);
  if (full) piece('paw_on', px, y, size);
  else {
    piece('paw_off', px, y, size);
    if (d.power > 0.02) {
      ctx.save(); ctx.beginPath(); ctx.rect(px - 22, y + 20 - 40 * d.power, 44, 44); ctx.clip();
      piece('paw_on', px, y, size);
      ctx.restore();
    }
  }
  if (fx.shown > 0) {
    piece('moeda', 318, top + 60, 20);
    ctx.lineJoin = 'round'; ctx.font = `700 17px ${FONT}`; ctx.textAlign = 'left'; ctx.textBaseline = 'middle';
    ctx.lineWidth = 4; ctx.strokeStyle = INK; ctx.strokeText(`${fx.shown}`, 332, top + 61);
    ctx.fillStyle = CREAM; ctx.fillText(`${fx.shown}`, 332, top + 61);
  }
}

function drawRuler() {
  const d = duel, x = 346;
  const y0 = geo.S + 18, y1 = Math.max(view.H - 400, geo.S + 118);
  path([[x, y0], [x, y1]]); ctx.lineCap = 'round'; stroke(6, INK); stroke(3, CREAM);
  for (let i = 1; i <= d.total; i++) {
    const y = lerp(y0, y1, i / d.total), big = i % d.pumps === 0;
    path([[x - (big ? 8 : 5), y], [x + (big ? 8 : 5), y]]); stroke(big ? 4.6 : 3.4, INK); stroke(big ? 2.2 : 1.4, CREAM);
  }
  circle(x, y0, 6.5, INK); circle(x, y0, 4.4, SUN);
  const y = lerp(y0, y1, clamp(d.length / d.total, 0, 1.06));
  circle(x, y, 14, INK); circle(x, y, 12, d.fleeing ? '#ffd0c6' : CREAM);
  piece(`peixe_${d.id}`, x, y, 29);
}

// ---------------------------------------------------------------- quadro inteiro

function drawMenuFish() {
  for (const [i, id] of ['lambari', 'tilapia'].entries()) {
    const speed = 22 + i * 9, span = 520;
    const x = ((clock * speed + i * 270) % span) - 80;
    const dir = i ? -1 : 1;
    piece(`peixe_${id}`, dir > 0 ? x : 360 - x, geo.S + 44 + i * 52 + Math.sin(clock * 1.6 + i) * 6, 80 + i * 8, 1, dir, 1);
  }
}

let drawDt = 0;
function draw(dt) {
  drawDt = dt;
  const scale = view.k * view.dpr;
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.fillStyle = DEEP; ctx.fillRect(0, 0, canvas.width, canvas.height);
  let sx = 0, sy = 0;
  if (fx.shake > 0 && !reduced) { const a = Math.min(5, fx.shake * 16); sx = Math.sin(clock * 83) * a; sy = Math.cos(clock * 71) * a * 0.7; }
  ctx.setTransform(scale, 0, 0, scale, (view.ox + sx * view.k) * view.dpr, (view.oy + sy * view.k) * view.dpr);
  ctx.save();
  ctx.beginPath(); ctx.rect(0, 0, 360, view.H); ctx.clip();
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';

  if (mode === 'lake') {
    lagoa.draw(dt);
    ctx.restore();
    return;
  }
  drawLake();
  if (!duel) {
    drawMenuFish();
    drawTiro(); pup.drawTip();
    drawParts(dt);
    ctx.restore();
    return;
  }
  if (fx.dissolve > 0 && ready('agua')) {                  // resto da água da lagoa, só abaixo da superfície
    const img = IMG.agua, k = img.naturalHeight / ARTE.agua.h, h = view.H - geo.S;
    ctx.globalAlpha = Math.min(1, fx.dissolve / 0.25);
    ctx.drawImage(img, 0, 0, img.naturalWidth, h * k, 0, geo.S, 360, h);
    ctx.globalAlpha = 1;
  }
  const fish = fishPose();
  drawTiro();
  if (duel.state === 'won') { drawLine(fish); drawFish(fish); }
  else { drawFish(fish); drawLine(fish); }
  drawRuler();
  drawRedBath();
  if (mode === 'fight') {
    const [px, py] = pawSpot();
    drawRegion();
    drawTrack();
    drawGoal();
    drawGhosts();
    drawButtonBase();
    drawPaw(px, py);
    drawMud();
    drawTireRing(px, py);
    drawCharge(px);
    drawArgola(px, py);
    drawPrize();
    drawNoTouch(px, py);
    drawButtonTop();
    drawHands(px, py);
  }
  drawScore(dt);
  drawCoins(dt);
  drawParts(dt);
  if (mode === 'fight') drawWord();
  if (fx.flash > 0 && !reduced) { ctx.globalAlpha = fx.flash * 2; ctx.fillStyle = '#fffbd0'; ctx.fillRect(0, 0, 360, view.H); ctx.globalAlpha = 1; }
  ctx.restore();
}

const times = [];                                        // ms gastos por quadro (para medir)
let byHand = false;                                      // testes: os quadros só andam por Lab.tick
function frame(now) {
  requestAnimationFrame(frame);
  if (byHand) return;
  const dt = last ? Math.min(0.1, (now - last) / 1000) : STEP;
  last = now;
  const t0 = performance.now();
  advance(dt);
  update(paused ? 0 : dt);
  draw(paused ? 0 : dt);
  times.push(performance.now() - t0);
  if (times.length > 600) times.shift();
}

// ---------------------------------------------------------------- a lagoa (antes da briga)

const lagoa = self.Lagoa({
  ctx, ARTE, IMG, geo, view, store, INK, CREAM, GOOD, BAD, SKY, SUN, FONT,
  ready, piece, glow, circle, ring, path, stroke, add, sparks, drops, chips, hand, buttonBase, timeRing, pup, bench, drawWordAt,
  reduced: () => reduced,
  diff: () => chosen.diff,
  help: () => chosen.help,
  openHelps: () => openHelps(),
  shake: (s) => { fx.shake = Math.max(fx.shake, s); },
  drawParts: () => drawParts(drawDt),
  shiftParts: (dy) => { for (const p of parts) p.y += dy; },     // as partículas acompanham a câmera da lagoa
  saveCall, enterFight,
  redBath(k) {
    const top = view.H - (230 + geo.safeBottom) * k;
    ctx.globalAlpha = k; ctx.drawImage(redBath, 0, top, 360, view.H - top + 1); ctx.globalAlpha = 1;
  },
});

/** Entra na lagoa. `fish`: treino, com aquele peixe nadando e a isca dele. */
function toLake(fish, seed, bait) {
  if (!loaded) return;
  duel = null; record = null; called = null; freeze = null; resetFx(); dropFinger(false);
  mode = 'lake';
  if (fish) { flow = 'treino'; chosen.fish = fish; lagoa.train(fish, seed); }
  else { flow = 'lagoa'; lagoa.open(bait, seed); }
  view$('comeco').hidden = true; view$('resultado').hidden = true; view$('voltar').hidden = false;
  document.activeElement?.blur?.();
}

// ---------------------------------------------------------------- começo

self.Lab = {
  start, menu, times, view,
  lake(bait, seed) { toLake(null, seed, bait); },
  callFish(id, diff, seed) { if (diff) chosen.diff = diff; toLake(id, seed); },
  get mode() { return mode; },
  get lago() { return lagoa.lake; },
  get cam() { return lagoa.cam; },
  get lagoa() { return lagoa; },
  /** Anda n quadros de 1/60 na lagoa (before recebe o motor). */
  stepLake(n = 1, before) { if (mode === 'lake') { drawDt = 1 / 60; lagoa.stepLake(n, before); } },
  get duel() { return duel; },
  get loaded() { return loaded; },
  get word() { return mode === 'lake' ? lagoa.word : fx.word; },
  get freeze() { return mode === 'lake' ? lagoa.freeze : freeze; },
  get fx() { return fx; },
  pup,
  get record() { return record; },
  /** Anda n passos do motor (before roda antes de cada um) e redesenha. */
  step(n = 1, before) {
    for (let i = 0; i < n && duel && mode === 'fight' && !freeze; i++) { before?.(duel); stepOnce(); update(STEP); }
    alpha = 1;
    draw(0);
  },
  pause(on) { paused = !!on; },
  /** Testes: anda n quadros inteiros de 1/60, na hora. `before` roda antes de cada um. */
  tick(n = 1, before) { byHand = true; for (let i = 0; i < n; i++) { before?.(); advance(STEP); update(STEP); draw(STEP); } },
  finger(type, x, y) {
    if (type === 'down') { finger.id = -1; fingerDown(x, y); }
    else if (type === 'move') { if (finger.id !== null) fingerMove(x, y); }
    else dropFinger();
  },
};

addEventListener('resize', resize);
addEventListener('orientationchange', resize);
self.visualViewport?.addEventListener('resize', resize);
resize();
resetFx();

function begin(data) {
  if (data && data.diff) chosen.diff = data.diff;
  if (data && FISH[data.fish]) chosen.fish = data.fish;
  menu();
  requestAnimationFrame(frame);
}
self.claude?.hot?.snapshot?.(() => ({ fish: chosen.fish, diff: chosen.diff }));
if (self.claude?.hot?.ready) self.claude.hot.ready(() => begin(self.claude.hot.data ?? {}));
else begin(self.claude?.hot?.data ?? {});
}
