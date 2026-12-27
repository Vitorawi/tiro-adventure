'use strict';
// Livro de receitas: protótipo tocável. Tudo anda por um relógio só (tick), para a página poder ser filmada passo a passo.

// --- Dados ---------------------------------------------------------------------------------------------------------
const ING = {
  cenoura: ['Cenoura', 'crocante', 12, 'à horta'], batata: ['Batata', 'cremoso', 6, 'à horta'], abobora: ['Abóbora', 'docinho', 4, 'à horta'],
  abobrinha: ['Abobrinha', 'fresquinho', 3, 'à horta'], batata_doce: ['Batata-doce', 'docinho', 2, 'à horta'], aveia: ['Aveia', 'cremoso', 9, 'à banca'],
  milho: ['Milho', 'docinho', 5, 'à horta'], arroz: ['Arroz', 'cremoso', 4, 'à banca'], ovo: ['Ovo', 'cremoso', 5, 'ao galinheiro'],
  peixe: ['Peixe', 'mar', 3, 'à lagoa'], maca: ['Maçã', 'fresquinho', 7, 'ao pomar'], banana: ['Banana', 'docinho', 0, 'ao pomar'],
  melancia: ['Melancia', 'fresquinho', 2, 'à horta'], peixe_grande: ['Peixe grande', 'mar', 1, 'à lagoa'], leite: ['Leite', 'cremoso', 0, 'ao curral'],
};
const TYPES = [['papinha', 'Papinha'], ['petisco', 'Petisco'], ['sopinha', 'Sopinha'], ['biscoito', 'Biscoito'], ['mingau', 'Mingau'], ['secreta', 'Secretas']];
const D = {};
const dish = (id, type, name, items, extra) => { D[id] = Object.assign({ id, type, name, items: items.split(' '), stars: 0, known: false }, extra); };
const known = stars => ({ known: true, stars });
const later = { later: 'leite' };
dish('papinha_cenoura_batata', 'papinha', 'Papinha de cenoura e batata', 'cenoura batata', known(3));
dish('papinha_batata_ovo', 'papinha', 'Papinha de batata e ovo', 'batata ovo', known(2));
dish('papinha_abobora_batata', 'papinha', 'Papinha de abóbora e batata', 'batata abobora', known(1));
dish('papinha_cenoura_ovo', 'papinha', 'Papinha de cenoura e ovo', 'cenoura ovo');
dish('papinha_batata', 'papinha', 'Papinha de batata', 'batata', known(1));
dish('papinha_de_peixe', 'papinha', 'Papinha de peixe', 'batata peixe', known(2));
dish('papinha_cenoura_peixe', 'papinha', 'Papinha de cenoura e peixe', 'cenoura peixe');
dish('papinha_abobora_aveia', 'papinha', 'Papinha de abóbora com aveia', 'aveia abobora');
dish('papinha_roca', 'papinha', 'Papinha da roça', 'abobora ovo milho');
dish('papinha_cenoura_abobora', 'papinha', 'Papinha de cenoura e abóbora', 'cenoura abobora');
dish('papinha_cenoura_ovo_peixe', 'papinha', 'Papinha de cenoura, ovo e peixe', 'cenoura ovo peixe');
dish('papinha_do_lago', 'papinha', 'Papinha do lago', 'abobora peixe_grande');
dish('papinha_cremosa', 'papinha', 'Papinha cremosa', 'batata abobora leite', later);
dish('inv_papinha_abobrinha_ovo', 'papinha', 'Papinha da fazenda', 'abobrinha ovo', Object.assign({ mine: true }, known(2)));
dish('inv_papinha_batata_doce_milho', 'papinha', 'Papinha docinha', 'batata_doce milho', Object.assign({ mine: true }, known(1)));
dish('petisco_cenoura', 'petisco', 'Petisco de cenoura', 'cenoura', known(3));
dish('ovinho_cozido', 'petisco', 'Ovinho cozido', 'ovo', known(1));
dish('sweet_potato_chips', 'petisco', 'Chips de batata-doce', 'batata_doce', known(2));
dish('salada_de_fruta', 'petisco', 'Salada de fruta', 'maca banana');
dish('corn_crunch', 'petisco', 'Milho crocante', 'milho');
dish('picole_banana_leite', 'petisco', 'Picolé de banana com leite', 'banana leite', later);
dish('inv_petisco_maca_melancia', 'petisco', 'Petisco fresquinho', 'maca melancia', Object.assign({ mine: true }, known(1)));
dish('sopinha_de_legumes', 'sopinha', 'Sopinha de legumes', 'cenoura batata abobora', known(2));
dish('sopinha_cenoura_abobora_ovo', 'sopinha', 'Sopinha de cenoura, abóbora e ovo', 'cenoura ovo abobora');
dish('sopinha_peixe_grande', 'sopinha', 'Sopinha de peixe grande', 'cenoura batata_doce peixe_grande');
dish('inv_sopinha_milho_ovo_abobrinha', 'sopinha', 'Sopinha amarela', 'milho ovo abobrinha', Object.assign({ mine: true }, known(1)));
dish('biscoito_de_aveia', 'biscoito', 'Biscoito de aveia', 'aveia', known(3));
dish('biscoito_aveia_abobora', 'biscoito', 'Biscoito de aveia e abóbora', 'aveia abobora', known(2));
dish('biscoito_aveia_maca', 'biscoito', 'Biscoito de aveia e maçã', 'aveia maca');
dish('bolinho_peixe', 'biscoito', 'Bolinho de peixe', 'aveia peixe_grande', known(1));
dish('inv_biscoito_aveia_banana', 'biscoito', 'Biscoito docinho', 'aveia banana', Object.assign({ mine: true }, known(1)));
dish('mingau_aveia_banana', 'mingau', 'Mingau de aveia e banana', 'aveia banana', known(2));
dish('mingau_aveia_maca', 'mingau', 'Mingau de aveia e maçã', 'aveia maca');
dish('mingau_aveia_leite', 'mingau', 'Mingau de aveia com leite', 'aveia banana leite', later);
dish('arroz_doce', 'mingau', 'Arroz-doce do Tiro', 'arroz maca leite', later);
dish('inv_mingau_arroz_banana', 'mingau', 'Mingau branquinho', 'arroz banana', Object.assign({ mine: true }, known(1)));
dish('sopinha_do_pescador', 'secreta', 'Sopinha do pescador', 'cenoura batata peixe', { pieces: 2, next: ['pond', 'Pescando na lagoa', 'à lagoa'] });
dish('risotinho_do_lago', 'secreta', 'Risotinho do lago', 'abobrinha arroz peixe', { pieces: 1, next: ['pond', 'Pescando na lagoa', 'à lagoa'] });
dish('curau_do_tiro', 'secreta', 'Curau do Tiro', 'milho banana', Object.assign({ pieces: 3 }, known(2)));
dish('doce_de_roca_do_tiro', 'secreta', 'Doce de roça do Tiro', 'batata_doce aveia banana', { pieces: 0, next: ['cart', 'Com o Feirante', 'ao Feirante'] });

const HAS = item => d => d.items.includes(item);
const NOTES = [
  { icon: 'i_peixe', text: 'Prato novo<br>com peixe', coins: 15, need: 1, fits: d => HAS('peixe')(d) || HAS('peixe_grande')(d) },
  { icon: 'd_papinha_cenoura_batata', text: 'Dois pratos<br>novos', coins: 20, need: 2, fits: () => true },
  { icon: 's_docinho', text: 'Algo bem<br>docinho', coins: 10, need: 1, fits: d => d.items.some(i => ING[i][1] === 'docinho') },
  { icon: 's_medalha', text: 'Mingau<br>3 estrelas', coins: 15, need: 1, stars: 'mingau', fits: d => d.type === 'mingau' && d.known && d.stars < 3 },
];
const MORE_NOTES = [
  { icon: 's_crocante', text: 'Algo<br>crocante', coins: 10, need: 1, fits: d => d.items.some(i => ING[i][1] === 'crocante') },
  { icon: 'i_ovo', text: 'Prato novo<br>com ovo', coins: 10, need: 1, fits: HAS('ovo') },
  { icon: 'i_maca', text: 'Prato novo<br>com maçã', coins: 10, need: 1, fits: HAS('maca') },
];

// --- Relógio -------------------------------------------------------------------------------------------------------
const lerp = (a, b, p) => a + (b - a) * p, clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const E = {
  lin: p => p, out: p => 1 - (1 - p) ** 3, in: p => p ** 3, io: p => p < .5 ? 4 * p ** 3 : 1 - (-2 * p + 2) ** 3 / 2,
  back: p => 1 + 2.4 * (p - 1) ** 3 + 1.4 * (p - 1) ** 2,
  spring: p => p >= 1 ? 1 : 1 - Math.exp(-6 * p) * Math.cos(p * 13),
};
let now = 0, tweens = [];
function run(ms, fn, ease = E.out, delay = 0, done) {
  const t = { at: now + delay, ms, fn, ease, done };
  tweens.push(t);
  if (!delay) fn(ease(0));
  return t;
}
const after = (ms, fn) => run(0, () => {}, E.lin, ms, fn);
function cut(t) { tweens = tweens.filter(x => x !== t); }
const idle = new Set();
function tick(t) {
  now = t;
  for (const w of tweens.slice()) {
    if (!tweens.includes(w) || now < w.at) continue;
    const p = w.ms ? Math.min(1, (now - w.at) / w.ms) : 1;
    w.fn(w.ease(p));
    if (p >= 1) { tweens = tweens.filter(x => x !== w); if (w.done) w.done(); }
  }
  for (const f of idle) f(now / 1000);
}

// --- Peças ---------------------------------------------------------------------------------------------------------
const stage = document.getElementById('stage');
let W = 360, H = 780, zoom = 1;
function el(parent, x, y, w, h, cls = '', html) {
  const n = document.createElement('div');
  n.className = cls;
  n.style.cssText = `left:${x}px;top:${y}px;width:${w}px;height:${h}px`;
  if (html !== undefined) n.innerHTML = html;
  if (parent) parent.appendChild(n);
  return n;
}
function pic(parent, name, x, y, w, h, fit = 'contain') {
  const n = new Image();
  n.src = ART[name];
  n.draggable = false;
  n.style.cssText = `left:${x}px;top:${y}px;width:${w}px;height:${h}px;object-fit:${fit}`;
  if (parent) parent.appendChild(n);
  return n;
}
const text = (parent, s, x, y, w, px, cls = 't', css = '') => { const n = el(parent, x, y, w, px * 1.15, cls, s); n.style.fontSize = px + 'px'; n.style.cssText += css; return n; };
const move = (n, x, y, s = 1, r = 0) => { n.style.transform = `translate(${x}px,${y}px) rotate(${r}deg) scale(${s})`; };
function tap(n, fn) { n._tap = fn; n.style.cursor = 'pointer'; return n; }
function pop(n, big = 1.14, ms = 420) { run(ms, p => { n.style.transform = `scale(${1 + (big - 1) * Math.sin(p * Math.PI)})`; }, E.lin); }
function shake(n) { run(380, p => { n.style.transform = `translateX(${Math.sin(p * 22) * 6 * (1 - p)}px)`; }, E.lin); }
function button(parent, kind, label, x, y, w, h, fn, icon, px = 17) {
  const b = el(parent, x, y, w, h, 'btn ' + kind, (icon ? `<img src="${ART[icon]}" style="width:${h * .5}px;height:${h * .5}px;object-fit:contain">` : '') + `<span class="l" style="font-size:${px}px">${label}</span>`);
  return tap(b, fn);
}
function center(n) { const r = n.getBoundingClientRect(), s = stage.getBoundingClientRect(); return [(r.left + r.width / 2 - s.left) / zoom, (r.top + r.height / 2 - s.top) / zoom, r.width / zoom]; }

// --- Lápis que ganha cor ---------------------------------------------------------------------------------------------
const shades = {};
const loaded = {};
function image(name) { return loaded[name] || (loaded[name] = new Promise(ok => { const i = new Image(); i.onload = () => ok(i); i.src = ART[name]; })); }
// A ordem em que o pincel passa: cinco faixas em vai e vem, com a borda tremida.
function brushOrder(w, h) {
  const key = w + 'x' + h;
  if (shades[key]) return shades[key];
  const out = new Float32Array(w * h), rows = 5;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const v = (y + Math.sin(x * .045) * 7 + Math.sin(x * .19 + y * .1) * 3) / h * rows;
    const row = clamp(Math.floor(v), 0, rows - 1);
    const side = x / w + Math.sin(y * .33) * .02 + Math.sin(y * .11) * .02;
    out[y * w + x] = (row + clamp(row % 2 ? 1 - side : side, 0, 1)) / rows;
  }
  return (shades[key] = out);
}
class Drawing {
  constructor(parent, d, x, y, w, h, part) {
    this.box = el(parent, x, y, w, h);
    this.d = d;
    this.part = part;
    if (part >= 1) { this.pic = pic(this.box, 'd_' + d.id, 0, 0, w, h); return; }
    this.pencil = pic(this.box, 'p_' + d.id, 0, 0, w, h);
    this.canvas = document.createElement('canvas');
    this.canvas.style.cssText = `left:0;top:0;width:${w}px;height:${h}px;object-fit:contain`;
    this.box.appendChild(this.canvas);
    image('d_' + d.id).then(i => {
      this.canvas.width = i.width; this.canvas.height = i.height;
      this.c = this.canvas.getContext('2d', { willReadFrequently: true });
      this.c.drawImage(i, 0, 0);
      this.full = this.c.getImageData(0, 0, i.width, i.height);
      this.out = this.c.createImageData(i.width, i.height);
      this.order = brushOrder(i.width, i.height);
      this.paint(this.part);
    });
  }
  paint(part) {
    this.part = part;
    if (!this.c) return;
    const a = this.full.data, b = this.out.data, o = this.order, edge = part * 1.05;
    for (let i = 0, k = 0; k < o.length; k++, i += 4) {
      const wet = clamp((edge - o[k]) * 22, 0, 1);
      b[i] = a[i]; b[i + 1] = a[i + 1]; b[i + 2] = a[i + 2]; b[i + 3] = a[i + 3] * wet;
    }
    this.c.putImageData(this.out, 0, 0);
    this.pencil.style.opacity = part > .92 ? (1 - part) / .08 : 1;
  }
  tip(part) { // onde está a ponta do pincel, de 0 a 1 no desenho
    const v = clamp(part, 0, .999) * 5, row = Math.floor(v), f = v - row;
    return [row % 2 ? 1 - f : f, (row + .55) / 5];
  }
  boil(t) { // o traço a lápis treme de leve, como desenho feito à mão
    if (!this.pencil) return;
    const k = Math.floor(t * 4) % 3;
    this.pencil.style.transform = `translate(${[0, .5, -.4][k]}px,${[0, -.4, .4][k]}px) rotate(${[0, .5, -.45][k]}deg)`;
  }
}

// --- Montagem --------------------------------------------------------------------------------------------------------
let bg, rail, book, pageL, pageR, flipBox, box, chips, grid, dots, bar, fx, over, purse, coins = 320, queued = 0;
let type = 'papinha', chosen = 'papinha_cenoura_ovo', cardPage = 0, busy = false, view = {}, faces = {}, notes = [], tabFaces = {}, opened = {};
let boxY = 0, bookH = 0;
const BOX_H = 309, AREA = 218;
let CW = 79, CH = 68, COLS = 4, ROWS = 3; // poucos pratos = cartões maiores, com o nome
function gridSize() {
  const n = cellsOf(type).length;
  COLS = n <= 6 ? 3 : 4; ROWS = n <= 8 ? 2 : 3;
  CW = COLS === 3 ? 107 : 79; CH = ROWS === 2 ? 104 : 68;
}

const ofType = t => Object.values(D).filter(d => d.type === t);
const owned = d => d.items.every(i => ING[i][2] > 0);
const total = t => ofType(t).filter(d => !d.mine);
const left = t => total(t).filter(d => !d.known).length;
function cellsOf(t) {
  const list = ofType(t).map(d => d.id);
  if (t !== 'secreta') list.push('+invente');
  list.push('+presente');
  return list;
}

function layout() {
  const vw = innerWidth, vh = innerHeight;
  zoom = Math.min(vh / 700, Math.min(vw, vh * .6) / 360);
  W = Math.min(vw / zoom, 430); H = Math.min(vh / zoom, 860);
  stage.style.width = W + 'px'; stage.style.height = H + 'px';
  stage.style.transform = `scale(${zoom}) translateX(-50%)`;
  stage.style.top = Math.max(0, (vh - H * zoom) / 2) + 'px';
}

function build() {
  layout();
  stage.innerHTML = '';
  idle.clear(); tweens = [];
  const cx = W / 2;
  boxY = H - 78 - BOX_H;
  bg = pic(stage, 'bg', 0, 0, 0, 0, 'fill');
  const bw = Math.max(W, 360), bh = bw * 1755 / 808;
  bg.style.cssText = `left:${(W - bw) / 2}px;top:${boxY - 6 - 106 - 334 * bw / 360 + 28}px;width:${bw}px;height:${bh}px`;
  el(stage, 0, 0, W, boxY + 60).style.background = 'linear-gradient(rgba(70,32,10,.30),rgba(70,32,10,.12) 40%,rgba(60,24,6,.42))';
  buildBook(cx);
  buildRail();
  buildBox(cx);
  buildBar(cx);
  fx = el(stage, 0, 0, W, H); fx.style.pointerEvents = 'none';
  purse = el(fx, W - 92, -40, 82, 30);
  purse.style.cssText += 'background:#fff3dc;border:3px solid #6a3214;border-radius:15px';
  pic(purse, 'coin', 4, 1, 22, 22);
  purse._n = text(purse, coins, 26, 3, 48, 16);
  over = el(stage, 0, 0, W, H); over.style.pointerEvents = 'none';
}

// --- Livro -----------------------------------------------------------------------------------------------------------
const PAGE = { w: 145, x0: 34, x1: 183, top: 41 };
function buildBook(cx) {
  const top = 88;
  bookH = boxY - top + 8;
  book = el(stage, cx - 181, top, 362, bookH);
  book.style.filter = 'drop-shadow(0 7px 7px rgba(50,18,2,.45))';
  const slice = (n, y, h) => { pic(book, n, 0, y, 362, h, 'fill'); };
  slice('book_b', 69, bookH - 69 - 93); slice('book_a', 0, 70); slice('book_c', bookH - 94, 94);
  pageL = el(book, PAGE.x0, PAGE.top, PAGE.w, bookH - 88);
  pageR = el(book, PAGE.x1, PAGE.top, PAGE.w, bookH - 88);
  flipBox = el(book, 0, 0, 362, bookH);
  flipBox.style.cssText += 'perspective:900px;pointer-events:none';
  swipe(book, dir => step(dir));
  fill(pageL, pageR, chosen, view = {});
}

function fill(l, r, id, v) {
  l.innerHTML = ''; r.innerHTML = '';
  if (id === '+invente') return fillInvent(l, r);
  if (id === '+presente') return fillGift(l, r, v);
  const d = D[id], h = bookH - 88;
  v.d = d; v.l = l; v.r = r;
  // Folha da esquerda: o prato.
  const artH = Math.min(114, h - 62), artY = 5 + Math.max(0, (h - 62 - artH) * .45), under = Math.max(0, (h - 62 - artH) * .3);
  if (d.known) { const s = pic(l, 'rays', PAGE.w / 2 - 72, artY + artH / 2 - 72, 144, 144); s.style.opacity = .5; v.rays = s; }
  if (d.known && d.type !== 'biscoito' && d.type !== 'petisco') v.steam = steam(l, PAGE.w / 2, artY + 14);
  if (d.pieces !== undefined && !d.known) v.art = torn(l, d, 8, artY, 129, artH);
  else { v.art = new Drawing(l, d, 8, artY, 129, artH, d.known ? 1 : d.solved ? .4 : 0); if (d.later) v.art.box.style.opacity = .5; }
  v.name = text(l, d.known ? d.name : d.pieces !== undefined ? 'Receita secreta' : 'Que prato é esse?', 2, h - 52 - under, PAGE.w - 4, 14.5, 't w', 'height:34px;display:flex;align-items:center;justify-content:center;line-height:1.08;');
  if (!d.known) v.name.style.color = '#a3703f';
  v.stars = [0, 1, 2].map(i => { const s = pic(l, 'star', PAGE.w / 2 - 33 + i * 23, h - 17 - under, 20, 20); s.style.cssText += i < d.stars ? '' : 'filter:grayscale(1) brightness(1.25);opacity:.38'; if (!d.known) s.style.opacity = 0; return s; });
  // Folha da direita: o que leva e UM próximo passo.
  if (d.later) return fillLater(r, h);
  if (d.pieces !== undefined && !d.known) return fillSecret(r, d, h, v);
  if (!d.known && !d.solved && d.items.length > 1) return fillGuess(r, d, h, v);
  fillKnown(r, d, h, v);
}

// na caixa o tipo já está escolhido em cima, então o cartão diz só o resto do nome
function shortName(d) {
  const n = d.name.replace(/^(Papinha|Petisco|Sopinha|Biscoito|Mingau) (de |do |da )?/, '');
  return n[0].toUpperCase() + n.slice(1);
}
function steam(parent, x, y) {
  return [-20, 2, 22].map(dx => { const n = el(parent, x + dx - 8, y - 34, 16, 40, '', '<svg width="16" height="40" style="left:0;top:0"><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"/><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#d9bd94" stroke-width="1.6" stroke-linecap="round" opacity=".8"/></svg>'); n.style.opacity = 0; return n; });
}
function cells(r, d, y, v, hideLast) {
  const n = d.items.length, w = n === 3 ? 45 : 54, gap = n === 3 ? 4 : 8, x = (PAGE.w - n * w - (n - 1) * gap) / 2;
  v.cells = {};
  d.items.forEach((item, i) => {
    const hole = hideLast && i === n - 1, has = ING[item][2] > 0;
    const c = el(r, x + i * (w + gap), y, w, 58, 'cell' + (hole ? ' hole' : has ? '' : ' miss'));
    if (hole) { v.hole = c; text(c, '?', 0, 10, w - 5, 30, 't', 'color:#c08a4c;'); return; }
    c._pic = pic(c, 'i_' + item, (w - 4 - 38) / 2, 2, 38, 36);
    c._t = text(c, has ? 'tem ' + ING[item][2] : 'falta', 0, 38, w - 4, 11.5, 't', `color:${has ? '#4c7d17' : '#c23b22'};`);
    v.cells[item] = c;
  });
}

function fillKnown(r, d, h, v) {
  const miss = d.items.find(i => ING[i][2] < 1), pad = Math.max(0, (h - 158) / 2);
  text(r, d.known ? (d.mine ? 'Você inventou!' : 'Leva') : 'Descobriu!', 0, 4 + pad * .6, PAGE.w, 15, 't', d.known ? '' : 'color:#4c7d17;');
  cells(r, d, 25 + pad * .8, v);
  const y = 92 + pad * 1.2;
  if (miss) {
    text(r, 'Falta ' + ING[miss][0].toLowerCase(), 0, y - 1, PAGE.w, 13.5, 't', 'color:#c23b22;');
    v.go = button(r, 'way', 'Ir ' + ING[miss][3], 1, y + 18, PAGE.w - 2, 42, () => fetch(miss), null, 15);
  } else if (d.known) {
    v.go = button(r, 'go', 'Cozinhar', 1, y - 3, PAGE.w - 2, 38, () => cook(d), null, 17);
    button(r, 'way', d.stars < 3 ? 'Junto' : 'Junto', 1, y + 40, PAGE.w - 2, 32, () => together(d), 'heart', 14.5);
  } else v.go = button(r, 'go', 'Cozinhar!', 1, y + 8, PAGE.w - 2, 48, () => discover(d), null, 19);
}

function fillGuess(r, d, h, v) {
  const pad = Math.max(0, (h - 158) / 2), answer = d.items[d.items.length - 1];
  if (!d.choices) {
    const pool = Object.keys(ING).filter(i => !d.items.includes(i) && i !== 'leite' && !(answer === 'peixe' && i === 'peixe_grande') && !(answer === 'peixe_grande' && i === 'peixe'));
    let seed = d.id.length * 7 + d.items.length;
    const other = [];
    while (other.length < 2) { const i = pool.splice((seed = seed * 31 + 11) % pool.length, 1)[0]; other.push(i); }
    d.choices = [answer, ...other].sort((a, b) => (a.length * 13 + d.id.length * a.charCodeAt(1)) % 17 - (b.length * 13 + d.id.length * b.charCodeAt(1)) % 17);
    d.wrong = [];
  }
  cells(r, d, 8 + pad * .6, v, true);
  text(r, 'Qual falta?', 0, 73 + pad, PAGE.w, 15.5);
  v.picks = d.choices.map((item, i) => {
    const p = tap(el(r, i * 47 + 2, 95 + pad * 1.2, 44, 54, 'pick'), () => guess(d, item, p));
    pic(p, 'i_' + item, 2.5, 5, 35, 38);
    if (d.wrong.includes(item)) { p.style.opacity = .3; p._tap = null; }
    return p;
  });
}

function fillLater(r, h) {
  const pad = Math.max(0, (h - 150) / 2);
  pic(r, 'cow', 32, 6 + pad, 80, 72);
  text(r, 'Precisa de leite.<br>Mais para a frente!', 0, 90 + pad, PAGE.w, 14.5, 't w', 'line-height:1.25;color:#8a4f24;');
}

function fillSecret(r, d, h, v) {
  const pad = Math.max(0, (h - 158) / 2), missing = 3 - d.pieces;
  text(r, missing === 1 ? 'Falta 1 pedaço!' : `Faltam ${missing} pedaços`, 0, 4 + pad * .6, PAGE.w, 15);
  pic(r, d.next[0], 38, 24 + pad * .8, 69, 56);
  text(r, d.next[1], 0, 84 + pad, PAGE.w, 12.5, 't', 'color:#8a4f24;');
  v.go = button(r, 'way', 'Ir ' + d.next[2], 1, 106 + pad * 1.2, PAGE.w - 2, 42, () => piece(d), null, 15);
}

// A receita secreta é o desenho rasgado em três: cada pedaço achado aparece no lugar dele.
const CUTS = ['polygon(0 0,46% 0,38% 22%,47% 40%,34% 62%,0 70%)', 'polygon(46% 0,100% 0,100% 66%,72% 58%,58% 68%,47% 40%,38% 22%)', 'polygon(0 70%,34% 62%,47% 40%,58% 68%,72% 58%,100% 66%,100% 100%,0 100%)'];
function torn(l, d, x, y, w, h) {
  const b = el(l, x, y, w, h);
  b._parts = CUTS.map((c, i) => {
    const s = el(b, 0, 0, w, h), off = [[-5, -4], [5, -3], [0, 6]][i], have = i < d.pieces;
    const paper = el(s, 0, 0, w, h); paper.style.cssText += `clip-path:${c};background:${have ? '#fffaf0' : 'rgba(150,100,50,.13)'}`;
    if (have) { const i2 = pic(paper, 'p_' + d.id, 8, 6, w - 16, h - 12); i2.style.opacity = 1; }
    else text(s, '?', [0, w * .52, w * .33][i], [h * .2, h * .16, h * .68][i], w * .34, 22, 't', 'color:#c49a66;');
    if (have) s.style.filter = 'drop-shadow(0 2px 2px rgba(90,44,18,.45))';
    move(s, off[0], off[1], 1, [-3, 3, 1][i]);
    return s;
  });
  return { box: b, boil() {} };
}

function fillInvent(l, r) {
  const h = bookH - 88, pad = Math.max(0, (h - 150) / 2);
  pic(l, 't_invent', 14, 14 + pad * .7, 118, 90);
  text(l, 'Página em branco', 0, h - 44, PAGE.w, 14.5);
  text(r, 'Misture o que quiser. O que você inventar entra no livro!', 4, 16 + pad, PAGE.w - 8, 14.5, 't w', 'line-height:1.22;color:#8a4f24;');
  view.go = button(r, 'way', 'Inventar', 1, 92 + pad * 1.3, PAGE.w - 2, 46, () => leave('invent'), null, 18);
}

function fillGift(l, r, v) {
  const h = bookH - 88, pad = Math.max(0, (h - 150) / 2), n = left(type), done = !n;
  v.lidBox = el(l, 14, 8 + pad * .6, 118, 108);
  pic(v.lidBox, 'box_open', 0, 0, 118, 108);
  v.lid = opened[type] ? null : pic(v.lidBox, 'box_lid', 0, 0, 118, 108);
  text(l, opened[type] ? 'Página completa!' : 'Presente da página', 0, h - 40, PAGE.w, 14);
  if (opened[type]) return void text(r, 'Tudo colorido.<br>Que chef!', 0, 50 + pad, PAGE.w, 17, 't w', 'line-height:1.25;color:#4c7d17;');
  if (done) {
    text(r, 'Página toda<br>colorida!', 0, 14 + pad, PAGE.w, 17, 't w', 'line-height:1.2;color:#4c7d17;');
    v.go = button(r, 'go', 'Abrir!', 1, 84 + pad * 1.3, PAGE.w - 2, 50, () => openGift(), null, 20);
  } else {
    text(r, n === 1 ? 'Falta 1 prato' : `Faltam ${n} pratos`, 0, 18 + pad, PAGE.w, 16.5);
    text(r, 'Pinte a página toda e a caixinha abre.', 4, 46 + pad, PAGE.w - 8, 14, 't w', 'line-height:1.25;color:#8a4f24;');
    const next = total(type).find(d => !d.known && !d.later) ;
    if (next) v.go = button(r, 'way', 'Ver um', 1, 94 + pad * 1.3, PAGE.w - 2, 44, () => choose(next.id), null, 17);
  }
}

idle.add(() => {});
function alive(t) {
  if (view.art && view.art.boil) view.art.boil(t);
  if (view.rays) view.rays.style.transform = `rotate(${t * 9}deg)`;
  if (view.steam) view.steam.forEach((n, i) => { const p = (t * .42 + i * .37) % 1; n.style.opacity = Math.sin(p * Math.PI) * .75; n.style.transform = `translateY(${12 - p * 20}px) scaleX(${1 + Math.sin(t * 2 + i) * .2})`; });
  if (view.hole && !busy) view.hole.style.transform = `scale(${1 + Math.sin(t * 4) * .035})`;
  if (view.go && !busy && !pressed) view.go.style.transform = `scale(${1 + Math.max(0, Math.sin(t * 2.6)) * .025})`;
  notes.forEach((n, i) => { if (n.box && !n.busy) n.box.style.transform = `rotate(${Math.sin(t * 1.5 + i * 1.7) * 1.8 + [-2, 1.4, -1, 2][i % 4]}deg)`; });
  for (const id in faces) { const f = faces[id]; if (f.glow) f.glow.style.opacity = .35 + .35 * Math.sin(t * 2.4 + f.i); if (f.art && f.art.wiggle) f.art.style.transform = `rotate(${[0, 1.2, -1][(Math.floor(t * 4) + f.i) % 3]}deg)`; if (f.gift) f.gift.style.transform = `rotate(${Math.max(0, Math.sin(t * 1.3)) * Math.sin(t * 22) * 5}deg)`; }
}

// --- Virar a folha -----------------------------------------------------------------------------------------------------
function turn(id, dir, done) {
  const old = { l: pageL, r: pageR };
  const nl = el(null, PAGE.x0, PAGE.top, PAGE.w, bookH - 88), nr = el(null, PAGE.x1, PAGE.top, PAGE.w, bookH - 88);
  const v = {};
  view = v; busy = true;
  fill(nl, nr, id, v);
  const half = 151, y = 33, h = bookH - 77, x = dir > 0 ? 181 : 30;
  const leaf = el(flipBox, x, y, half, h);
  leaf.style.cssText += `transform-style:preserve-3d;transform-origin:${dir > 0 ? 0 : 100}% 50%`;
  const face = (bgName, page, px, back) => {
    const f = el(leaf, 0, 0, half, h);
    f.style.cssText += `backface-visibility:hidden;-webkit-backface-visibility:hidden;background:url(${ART[bgName]}) 0 0/100% 100%;border-radius:9px;${back ? 'transform:rotateY(180deg)' : ''}`;
    page.style.left = px + 'px'; page.style.top = PAGE.top - y + 'px';
    f.appendChild(page);
    const s = el(f, 0, 0, half, h); s.style.cssText += 'background:#4a200a;opacity:0;border-radius:9px';
    return s;
  };
  let s1, s2;
  if (dir > 0) { // a folha da direita passa para a esquerda
    book.insertBefore(nr, flipBox);
    s1 = face('leaf', old.r, PAGE.x1 - 181, false); s2 = face('leaf_l', nl, PAGE.x0 - 30, true);
  } else {
    book.insertBefore(nl, flipBox);
    s1 = face('leaf_l', old.l, PAGE.x0 - 30, false); s2 = face('leaf', nr, PAGE.x1 - 181, true);
  }
  run(430, p => {
    leaf.style.transform = `rotateY(${(dir > 0 ? -180 : 180) * p}deg)`;
    s1.style.opacity = Math.min(.45, p * .9); s2.style.opacity = Math.max(0, (1 - p) * .7);
  }, E.io, 0, () => {
    const page = dir > 0 ? nl : nr;
    page.style.left = (dir > 0 ? PAGE.x0 : PAGE.x1) + 'px'; page.style.top = PAGE.top + 'px';
    book.insertBefore(page, flipBox);
    leaf.remove();
    (dir > 0 ? old.l : old.r).remove();
    pageL = nl; pageR = nr;
    busy = false;
    if (done) done();
  });
}
function choose(id, done) {
  if (busy || id === chosen) { if (!busy && done) done(); return; }
  const list = cellsOf(type), dir = list.indexOf(id) >= list.indexOf(chosen) ? 1 : -1;
  chosen = id;
  mark();
  const page = Math.floor(list.indexOf(id) / (COLS * ROWS));
  if (page !== cardPage) toPage(page);
  turn(id, dir, done);
}
function step(dir) {
  if (busy) return;
  const list = cellsOf(type), i = list.indexOf(chosen) + dir;
  if (i >= 0 && i < list.length) return choose(list[i]);
  const t = TYPES.findIndex(x => x[0] === type) + dir;
  if (t < 0 || t >= TYPES.length) return shake(book);
  openType(TYPES[t][0], dir < 0 ? cellsOf(TYPES[t][0]).slice(-1)[0] : undefined, dir);
}
function refill() { const v = {}; view = v; fill(pageL, pageR, chosen, v); }

// --- Caixa de pratos -----------------------------------------------------------------------------------------------------
function buildBox(cx) {
  box = el(stage, cx - 178, boxY, 356, BOX_H + 14);
  pic(box, 'box', 0, 0, 356, BOX_H + 14, 'fill');
  chips = {};
  TYPES.forEach(([id, name], i) => {
    const c = tap(el(box, 9 + i * 56.6, 10, 55, 54), () => openType(id));
    c._off = pic(c, 'tab', 8, 0, 39, 39); c._on = pic(c, 'tab_on', 4, -4, 47, 47);
    if (id === 'secreta') { const p = pic(c, 'note_page', 15, 6, 25, 27); text(c, '?', 15, 10, 25, 16); }
    else pic(c, 'b_' + id, 13, 6, 29, 27);
    text(c, name, -4, 38, 63, 12, 't out');
    chips[id] = c;
  });
  const holder = el(box, 9, 66, 338, AREA + 4); holder.style.overflow = 'hidden';
  grid = el(holder, 0, 0, 338, 230);
  dots = el(box, 0, BOX_H - 24, 356, 16);
  buildGrid();
  dragPages(holder);
}
function buildGrid() {
  gridSize(); grid.innerHTML = ''; faces = {};
  const list = cellsOf(type), per = COLS * ROWS;
  list.forEach((id, i) => {
    const page = Math.floor(i / per), c = i % COLS, r = Math.floor((i % per) / COLS);
    faces[id] = face(id, i, page * 344 + 4 + c * (CW + 4.6), 3 + r * (CH + 5));
  });
  for (const id in chips) { chips[id]._on.style.opacity = id === type ? 1 : 0; chips[id]._off.style.opacity = id === type ? 0 : 1; }
  mark(); drawDots();
}
function face(id, i, x, y) {
  const c = tap(el(grid, x, y, CW, CH), () => choose(id)), f = { c, i };
  f.paper = el(c, 1, 1, CW - 2, CH - 4, 'card');
  const d = D[id], tall = CH > 80, mid = CW / 2;
  if (!d) {
    if (id === '+invente') { pic(c, 't_invent', mid - 24, tall ? 16 : 4, 48, 42); text(c, 'Invente!', 0, tall ? 68 : 46, CW, tall ? 14 : 12.5); return f; }
    const n = left(type);
    f.gift = pic(c, opened[type] ? 's_medalha' : 'gift', mid - 22, tall ? 13 : 3, 44, 42);
    f.label = text(c, opened[type] ? 'Completa!' : n ? (n === 1 ? 'Falta 1' : `Faltam ${n}`) : 'Abrir!', 0, tall ? 68 : 46, CW, tall ? 14 : 12.5, 't', n ? '' : 'color:#4c7d17;');
    return f;
  }
  const secret = d.pieces !== undefined && !d.known;
  if (d.known) {
    f.art = pic(c, 'd_' + id, mid - (tall ? 32 : 28), 5, tall ? 64 : 56, tall ? 50 : 43);
    if (tall) text(c, shortName(d), 4, 56, CW - 8, CW > 90 ? 13 : 12, 't w', 'height:26px;display:flex;align-items:center;justify-content:center;line-height:1.02;');
    const y = tall ? 84 : 49;
    for (let k = 0; k < 3; k++) { const s = pic(c, 'star', mid - 19.5 + k * 13.5, y, 12, 12); if (k >= d.stars) s.style.cssText += 'filter:grayscale(1) brightness(1.25);opacity:.4'; }
  } else if (secret) {
    f.art = pic(c, 'note_page', mid - (tall ? 26 : 18), tall ? 10 : 4, tall ? 52 : 36, tall ? 60 : 42);
    text(c, '?', 0, tall ? 24 : 13, CW, tall ? 30 : 20);
    text(c, `${d.pieces} de 3`, 0, tall ? 76 : 49, CW, tall ? 14 : 11.5, 't', 'color:#8a4f24;');
  } else {
    f.art = pic(c, 'p_' + id, mid - (tall ? 38 : 30), tall ? 18 : 6, tall ? 76 : 60, tall ? 62 : 50); f.art.wiggle = true;
    if (d.later) f.art.style.opacity = .35;
    else if (owned(d)) { f.glow = el(c, 1, 1, CW - 2, CH - 4); f.glow.style.cssText += 'border-radius:14px;box-shadow:inset 0 0 0 2.5px #ffc83c,inset 0 0 14px #ffd76a'; }
  }
  return f;
}
function mark() { for (const id in faces) { faces[id].paper.className = id === chosen ? 'card on' : 'card'; } }
const pages = () => Math.ceil(cellsOf(type).length / (COLS * ROWS));
function drawDots() {
  dots.innerHTML = '';
  const n = pages(); if (n < 2) return;
  for (let i = 0; i < n; i++) { const on = i === cardPage, d = el(dots, 178 - n * 12 + i * 24 + (on ? 0 : 5), 3, on ? 24 : 11, 11); d.style.cssText += `border-radius:6px;border:2px solid #4a200a;background:${on ? '#ffd84f' : '#4a200a'}`; }
}
let gridX = 0;
function toPage(p) { cardPage = clamp(p, 0, pages() - 1); const a = gridX, b = -cardPage * 344; run(300, q => { gridX = lerp(a, b, q); grid.style.transform = `translateX(${gridX}px)`; }); drawDots(); }
function openType(id, card, dir) {
  if (busy) return;
  if (id === type && !card) return pop(chips[id]);
  const a = TYPES.findIndex(x => x[0] === type), b = TYPES.findIndex(x => x[0] === id);
  type = id;
  gridSize();
  const list = cellsOf(id);
  chosen = card || (ofType(id).find(d => !d.known && !d.later && (d.pieces === undefined ? owned(d) : true)) || ofType(id)[0]).id;
  cardPage = Math.floor(list.indexOf(chosen) / (COLS * ROWS));
  gridX = -cardPage * 344; grid.style.transform = `translateX(${gridX}px)`;
  buildGrid(); pop(chips[id], 1.15, 300);
  let k = 0;
  for (const f of Object.values(faces)) if (Math.floor(f.i / (COLS * ROWS)) === cardPage) { const c = f.c, w = (k++) * 18; c.style.opacity = 0; run(260, p => { c.style.opacity = Math.min(1, p * 2); c.style.transform = `translateY(${(1 - p) * 16}px) scale(${.8 + .2 * p})`; }, E.back, w + 1); }
  turn(chosen, dir || (b > a ? 1 : -1));
}

// --- Desafios no varal -------------------------------------------------------------------------------------------------------
function buildRail() {
  rail = el(stage, 0, 0, W, 100);
  rail.innerHTML = `<svg width="${W}" height="60" style="left:0;top:0;overflow:visible"><path d="M-6 6 Q${W / 2} 26 ${W + 6} 6" fill="none" stroke="#5b2c10" stroke-width="5"/><path d="M-6 5 Q${W / 2} 25 ${W + 6} 5" fill="none" stroke="#c98f52" stroke-width="2.4"/></svg>`;
  notes = NOTES.map(n => Object.assign({ have: 0 }, n));
  notes.forEach((n, i) => drawNote(n, i));
}
const noteX = i => W / 2 + (i - 1.5) * 88 - 41;
function drawNote(n, i) {
  if (n.box) n.box.remove();
  const done = n.have >= n.need;
  n.box = tap(el(rail, noteX(i), -3 + [0, 6, 6, 0][i], 84, 106), () => done ? pay(n, i) : follow(n));
  n.box.style.transformOrigin = '50% 4px';
  pic(n.box, done ? 'note_gold' : 'note', 0, 0, 84, 106, 'fill').style.filter = 'drop-shadow(0 3px 2px rgba(50,18,2,.4))';
  pic(n.box, n.icon, 25, 23, 34, 29);
  if (done) {
    text(n.box, 'Pronto!', 0, 53, 84, 13, 't', 'color:#4c7d17;');
    const b = el(n.box, 12, 70, 60, 24, 'btn go', '<span class="l" style="font-size:13px">Pegar</span>'); b.style.borderWidth = '2.5px'; b.style.borderRadius = '11px';
  } else {
    text(n.box, n.text, 6, 53, 72, 12, 't w', 'line-height:1.04;height:26px;display:flex;align-items:center;justify-content:center;');
    pic(n.box, 'coin', 22, 81, 16, 16); text(n.box, '+' + n.coins, 40, 82, 30, 12.5, 't', 'text-align:left;');
    if (n.need > 1) { const c = el(n.box, 57, 19, 25, 17); c.style.cssText += 'background:#5a2c12;border-radius:9px'; text(c, `${n.have}/${n.need}`, 0, 2, 25, 11, 't', 'color:#fff3dc;'); }
  }
}
function hop(n) { n.busy = true; run(620, p => { n.box.style.transform = `translateY(${-Math.abs(Math.sin(p * Math.PI * 2)) * 9 * (1 - p)}px) scale(${1 + Math.sin(p * Math.PI) * .12})`; }, E.lin, 0, () => { n.busy = false; }); }
function follow(n) { // leva o livro a um prato que serve
  if (busy) return;
  hop(n);
  const list = Object.values(D).filter(d => n.fits(d) && (n.stars ? d.known : !d.known) && !d.later && d.pieces === undefined);
  const d = list.find(x => x.type === type && owned(x)) || list.find(owned) || list[0];
  if (!d) return leave('invent');
  if (d.type !== type) openType(d.type, d.id); else choose(d.id);
}
function count(d, wait) {
  let k = 0;
  notes.forEach((n, i) => { if (n.stars || n.have >= n.need || !n.fits(d)) return; after(wait + (k++) * 220, () => { n.have++; drawNote(n, i); hop(n); if (n.have >= n.need) sparkle(...center(n.box), 8); }); });
}
function pay(n, i) {
  if (n.paid) return; n.paid = true;
  const [x, y] = center(n.box);
  fall(x, y, n.coins);
  n.busy = true;
  run(380, p => { n.box.style.transform = `translateY(${-p * 130}px) rotate(${p * 14}deg)`; }, E.in, 160, () => {
    n.box.remove();
    const next = MORE_NOTES.shift(); if (!next) { notes = notes.filter(x => x !== n); return; }
    const m = Object.assign({ have: 0 }, next); notes[i] = m; drawNote(m, i); m.busy = true;
    run(700, p => { m.box.style.transform = `translateY(${(1 - p) * -120}px) rotate(${(1 - p) * -10}deg)`; }, E.spring, 1, () => { m.busy = false; });
  });
}

// --- Barra ------------------------------------------------------------------------------------------------------------------
function buildBar(cx) {
  bar = el(stage, 0, H - 78, W, 112);
  pic(bar, 'bar', 0, 0, W, 112, 'fill');
  const list = [['t_cook', 'Cozinhar', () => leave('cook')], ['t_invent', 'Inventar', () => leave('invent')], ['t_book', 'Livro', null], ['t_skill', 'Habilidades', () => pop(tabFaces.Habilidades)], ['t_out', 'Sair', () => pop(tabFaces.Sair)]];
  list.forEach(([icon, name, fn], i) => {
    const b = tap(el(bar, cx + (i - 2) * 70.4 - 35, 3, 70, 74), fn || (() => pop(tabFaces.Livro))), on = name === 'Livro';
    const f = tabFaces[name] = el(b, 8, on ? 0 : 3, 54, 54);
    pic(f, on ? 'tab_on' : 'tab', on ? -6 : 0, on ? -7 : 0, on ? 66 : 54, on ? 66 : 54);
    pic(f, icon, 9, 9, 36, 34);
    text(b, name, -6, 58, 82, 12.5, 't out');
  });
}
function badge() {
  const f = tabFaces.Cozinhar;
  if (f._b) f._b.remove();
  f._b = el(f, 36, -4, 22, 22); f._b.style.cssText += 'background:#e5482f;border:2px solid #fff;border-radius:11px';
  text(f._b, queued, 0, 2, 18, 13, 't', 'color:#fff;');
  pop(f, 1.22);
}

// --- Efeitos -----------------------------------------------------------------------------------------------------------------
function fly(name, from, to, size, ms, delay, done, arc = 60) {
  const n = pic(fx, name, -size / 2, -size / 2, size, size); n.style.opacity = 0;
  run(ms, p => { n.style.opacity = 1; move(n, lerp(from[0], to[0], p), lerp(from[1], to[1], p) - Math.sin(p * Math.PI) * arc, 1 + Math.sin(p * Math.PI) * .35 - p * .3, p * 40); }, E.io, delay + 1, () => { n.remove(); if (done) done(); });
}
function sparkle(x, y, n = 10, far = 60) {
  for (let i = 0; i < n; i++) {
    const s = pic(fx, i % 2 ? 'star' : 'steam', -9, -9, 18, 18), a = i / n * 6.283 + .3, r = far * (.65 + (i * 37 % 10) / 22);
    run(620 + i * 17, p => { move(s, x + Math.cos(a) * r * p, y + Math.sin(a) * r * p + p * p * 26, 1.1 - p * .8, p * 200); s.style.opacity = 1 - p ** 3; }, E.out, 1, () => s.remove());
  }
}
function fall(x, y, gain) {
  const to = [W - 77, 25];
  run(260, p => { purse.style.transform = `translateY(${p * 50}px)`; }, E.back);
  for (let i = 0; i < 7; i++) fly('coin', [x + (i % 3 - 1) * 12, y + (i % 2) * 10], to, 24, 520, 180 + i * 60, i === 0 ? () => { const a = coins; coins += gain; run(420, p => { purse._n.textContent = Math.round(lerp(a, a + gain, p)); }); pop(purse._n, 1.3); } : null, -30);
  after(2300, () => run(240, p => { purse.style.transform = `translateY(${50 - p * 50}px)`; }, E.in));
}
function say(s) {
  if (say.n) { say.n.remove(); cut(say.t); }
  const n = say.n = el(over, W / 2 - 120, boxY - 24, 240, 36, '', `<div class="t" style="position:static;font-size:15px;color:#5a2c12">${s}</div>`);
  n.style.cssText += 'background:#fff7e8;border:3px solid #6a3214;border-radius:18px;display:flex;align-items:center;justify-content:center;box-shadow:0 3px 6px rgba(50,18,2,.4)';
  say.t = run(1700, p => { n.style.opacity = Math.min(1, p * 12, (1 - p) * 8); n.style.transform = `translateY(${Math.max(0, 1 - p * 9) * 14}px)`; }, E.lin, 0, () => { n.remove(); say.n = null; });
}

// --- Ações -------------------------------------------------------------------------------------------------------------------
function guess(d, item, p) {
  if (busy) return;
  const answer = d.items[d.items.length - 1];
  if (item !== answer) { // sem castigo: apaga e tenta outra
    shake(p); d.wrong.push(item); p._tap = null; run(300, q => { p.style.opacity = 1 - .7 * q; }, E.out, 260); say('Quase! Tente outro.');
    return;
  }
  busy = true;
  const from = center(p), to = center(view.hole);
  p.firstChild.style.opacity = 0;
  fly('i_' + item, from, to, 40, 420, 0, () => {
    d.solved = true;
    const art = view.art, [x, y] = to;
    view.hole.className = 'cell'; view.hole.innerHTML = ''; pic(view.hole, 'i_' + item, 4, 4, view.hole.offsetWidth - 12, 44); pop(view.hole, 1.25);
    sparkle(x, y, 10, 44);
    brush(art, 0, .4, 760, () => { busy = false; swapRight(); });
  });
}
function swapRight() { // só a folha da direita muda: some e volta com o próximo passo
  const art = view.art, was = view.steam, name = view.name, stars = view.stars, hold = el(null, 0, 0, 0, 0), v = {};
  busy = true;
  run(130, p => { pageR.style.opacity = 1 - p; }, E.lin, 0, () => {
    fill(hold, pageR, chosen, v);
    v.art = art; v.name = name; v.stars = stars; v.rays = null; v.steam = was; view = v; if (!v.steam && D[chosen] && D[chosen].known && !/biscoito|petisco/.test(D[chosen].type)) v.steam = steam(pageL, PAGE.w / 2, art.box.offsetTop + 14);
    run(220, p => { pageR.style.opacity = p; pageR.style.transform = `translateY(${(1 - p) * 8}px)`; }, E.out, 0, () => { busy = false; });
  });
}
function brush(art, a, b, ms, done) {
  const n = pic(art.box, 'brush', 0, 0, 58, 68), w = art.box.offsetWidth, h = art.box.offsetHeight;
  run(ms, p => {
    const part = lerp(a, b, p), [x, y] = art.tip(part);
    art.paint(part);
    n.style.left = x * w - 10 + 'px'; n.style.top = y * h - 62 + 'px'; n.style.transform = `rotate(${Math.sin(part * 31) * 9}deg)`;
  }, E.lin, 0, () => { run(180, p => { n.style.opacity = 1 - p; }, E.lin, 0, () => n.remove()); done(); });
}
function discover(d) {
  if (busy) return;
  busy = true;
  const v = view, to = center(v.art.box), go = v.go;
  run(160, p => { go.style.opacity = 1 - p; });
  const rays = pic(null, 'rays', PAGE.w / 2 - 95, v.art.box.offsetTop + v.art.box.offsetHeight / 2 - 95, 190, 190);
  pageL.insertBefore(rays, pageL.firstChild); rays.style.opacity = 0; v.rays = rays;
  d.items.forEach((item, i) => {
    const c = v.cells[item]; ING[item][2]--;
    const from = center(c._pic); after(120 + i * 140, () => { c._pic.style.opacity = .15; c._t.textContent = 'tem ' + ING[item][2]; });
    fly('i_' + item, from, to, 44, 460, 120 + i * 140, () => { pop(v.art.box, 1.12, 260); sparkle(to[0], to[1], 5, 34); });
  });
  after(260 + d.items.length * 140 + 380, () => {
    run(900, p => { rays.style.opacity = p * .9; });
    brush(v.art, v.art.part, 1, 1150, () => {
      d.known = true; d.stars = 1; queued++;
      v.art.pencil.style.opacity = 0;
      run(520, p => { v.art.box.style.transform = `scale(${.86 + .14 * p})`; }, E.spring);
      sparkle(to[0], to[1], 18, 105);
      ribbon(to);
      v.name.textContent = d.name; v.name.style.color = ''; run(420, p => { v.name.style.transform = `scale(${p})`; }, E.back);
      v.stars.forEach((s, i) => { run(360, p => { s.style.filter = i ? 'grayscale(1) brightness(1.25)' : ''; s.style.opacity = i ? .38 * p : p; s.style.transform = `scale(${i ? 1 : lerp(2.4, 1, p)})`; }, E.back, 260 + i * 90); });
      colorCard(d);
      fly('d_' + d.id, to, center(tabFaces.Cozinhar), 54, 760, 900, badge, 120);
      count(d, 1000);
      after(1250, () => { busy = false; swapRight(); view.rays = rays; });
      after(1900, () => { run(600, p => { rays.style.opacity = .9 - p * .4; }); if (!left(type)) complete(); });
    });
  });
}
function ribbon([x, y]) {
  const n = el(fx, x - 76, y - 80, 152, 44);
  pic(n, 'ribbon', 0, 0, 152, 44, 'fill');
  text(n, 'Prato novo!', 0, 9, 152, 17, 't', 'color:#fff;-webkit-text-stroke:3.4px #8a1f12;paint-order:stroke fill;');
  run(2100, p => { const a = Math.min(1, p * 9); n.style.transform = `scale(${E.back(a)}) rotate(${Math.sin(p * 12) * 2}deg)`; n.style.opacity = Math.min(1, (1 - p) * 9); }, E.lin, 0, () => n.remove());
}
function colorCard(d) { // o cartão da caixa ganha cor
  const f = faces[d.id]; if (!f) return;
  const old = f.c, n = face(d.id, f.i, old.offsetLeft, old.offsetTop);
  faces[d.id] = n; old.remove(); mark();
  run(620, p => { n.c.style.transform = `scale(${lerp(1.35, 1, p)})`; n.c.style.zIndex = p < 1 ? 3 : 0; }, E.spring, 1);
  sparkle(...center(n.c), 8, 46);
  const g = faces['+presente'], k = left(type); g.label.textContent = k ? (k === 1 ? 'Falta 1' : `Faltam ${k}`) : 'Abrir!'; pop(g.c, 1.14);
}
function complete() { say('Página toda colorida!'); after(500, () => choose('+presente')); }
function openGift() {
  if (busy) return; busy = true;
  const v = view, at = center(v.lidBox);
  run(420, p => { v.lidBox.style.transform = `rotate(${Math.sin(p * 26) * 6}deg) scale(${1 + p * .08})`; }, E.lin, 0, () => {
    run(620, p => { v.lid.style.transform = `translate(${p * 46}px,${-Math.sin(p * 2.2) * 90}px) rotate(${p * 70}deg)`; v.lid.style.opacity = 1 - p ** 4; }, E.out);
    sparkle(at[0], at[1], 22, 120); fall(at[0], at[1], 40);
    ['i_banana', 'i_leite', 'i_maca'].forEach((n, i) => fly(n, at, [W / 2 + (i - 1) * 74, boxY - 70], 46, 700, 300 + i * 120, () => {}, 90));
    ING.banana[2] += 3;
    opened[type] = true;
    after(1300, () => { busy = false; buildGrid(); swapRight2(); });
  });
}
function swapRight2() { run(160, p => { pageL.style.opacity = pageR.style.opacity = 1 - p; }, E.lin, 0, () => { refill(); run(240, p => { pageL.style.opacity = pageR.style.opacity = p; }); }); }
function cook(d) {
  if (busy) return; busy = true; queued++;
  const from = center(view.art.box);
  d.items.forEach(i => { ING[i][2]--; });
  pop(view.art.box, 1.12, 300);
  fly('d_' + d.id, from, center(tabFaces.Cozinhar), 60, 700, 80, badge, 120);
  after(500, () => { busy = false; swapRight(); say('Foi para o fogão!'); });
}
function together(d) { // no jogo abre o Cozinhar junto; aqui mostra só o resultado: as três estrelas
  if (busy) return; busy = true;
  say('No jogo: Cozinhar junto');
  const was = d.stars; d.stars = 3;
  for (let i = was; i < 3; i++) { const s = view.stars[i]; after(300 + (i - was) * 260, () => { s.style.filter = ''; sparkle(...center(s), 6, 30); run(380, p => { s.style.opacity = 1; s.style.transform = `scale(${lerp(2.4, 1, p)})`; }, E.back); }); }
  after(1100, () => {
    busy = false;
    const f = faces[d.id]; if (f) { const n = face(d.id, f.i, f.c.offsetLeft, f.c.offsetTop); faces[d.id] = n; f.c.remove(); mark(); pop(n.c); }
    if (was < 3) notes.forEach((n, i) => { if (n.stars === d.type && n.have < n.need) { n.have = n.need; drawNote(n, i); hop(n); } });
  });
}
function fetch(item) { // no jogo leva ao lugar; aqui o ingrediente chega na hora
  if (busy) return; busy = true;
  say('No jogo: leva ' + ING[item][3]);
  const to = center(view.cells[item]);
  for (let i = 0; i < 3; i++) fly('i_' + item, [W + 20, to[1] - 40 + i * 30], to, 40, 520, i * 110, i === 2 ? () => { ING[item][2] += 3; busy = false; buildGridKeep(); swapRight(); } : null, 50);
}
function buildGridKeep() { buildGrid(); grid.style.transform = `translateX(${gridX}px)`; }
function piece(d) {
  if (busy) return; busy = true;
  say('No jogo: leva ' + d.next[2]);
  const at = center(view.art.box);
  fly('note_page', [W + 30, at[1] + 40], at, 56, 640, 0, () => {
    d.pieces++; sparkle(at[0], at[1], 12, 70);
    if (d.pieces >= 3) { delete d.pieces; d.solved = true; d.items.forEach(i => { ING[i][2] = Math.max(1, ING[i][2]); }); d.pieces = undefined; }
    busy = false; buildGridKeep(); refill(); pop(view.art.box, 1.1);
  }, 80);
}
function leave(where) { // a cozinha de hoje, para sentir a passagem
  if (busy) return;
  const s = el(over, 0, 0, W, H); s.id = 'screen'; s.style.pointerEvents = 'auto';
  s.style.backgroundImage = `url(${ART[where === 'cook' ? 'tela_cozinhar' : 'tela_inventar']})`;
  s.style.transformOrigin = '50% 100%';
  const back = () => { run(260, p => { s.style.opacity = 1 - p; }, E.out, 0, () => s.remove()); enter(); };
  tap(s, back);
  run(300, p => { s.style.opacity = Math.min(1, p * 1.6); s.style.transform = `translateY(${(1 - p) * 40}px)`; });
  const h = el(s, W / 2 - 118, H - 128, 236, 34, 't'); h.style.cssText += 'background:#fff7e8;border:3px solid #6a3214;border-radius:17px;font-size:14px;line-height:28px';
  h.textContent = 'Toque para voltar ao livro'; h.style.pointerEvents = 'none';
}

// --- Chegada -------------------------------------------------------------------------------------------------------------------
function enter() {
  const bh = boxY;
  run(460, p => { box.style.transform = `translateY(${(1 - p) * 90}px)`; }, E.back);
  run(520, p => { book.style.transform = `translateY(${(1 - p) * 70}px) scale(${.86 + .14 * p})`; book.style.opacity = Math.min(1, p * 2.5); }, E.back, 60);
  notes.forEach((n, i) => { if (!n.box) return; n.busy = true; n.box.style.transform = 'translateY(-130px)'; run(760, p => { n.box.style.transform = `translateY(${(1 - p) * -130}px) rotate(${(1 - p) * 12}deg)`; }, E.spring, 200 + i * 80, () => { n.busy = false; }); });
  let k = 0;
  for (const f of Object.values(faces)) if (Math.floor(f.i / (COLS * ROWS)) === cardPage) { const c = f.c; c.style.opacity = 0; run(280, p => { c.style.opacity = Math.min(1, p * 2); c.style.transform = `scale(${.7 + .3 * p})`; }, E.back, 200 + (k++) * 26); }
}

// --- Dedo ------------------------------------------------------------------------------------------------------------------------
let finger = null, pressed = null;
const at = e => { const s = stage.getBoundingClientRect(); return [(e.clientX - s.left) / zoom, (e.clientY - s.top) / zoom]; };
function swipe(n, fn) { n._swipe = fn; }
function dragPages(n) { n._drag = true; }
stage.addEventListener('pointerdown', e => {
  if (finger) return;
  const [x, y] = at(e); finger = { id: e.pointerId, x, y, mode: '' };
  for (let n = e.target; n && n !== stage; n = n.parentNode) { if (n._tap && !finger.tap) { finger.tap = n; } if (n._swipe) finger.swipe = n._swipe; if (n._drag) finger.drag = gridX; }
  if (finger.tap && finger.tap.id !== 'screen') { pressed = finger.tap; pressed.style.transform = 'scale(.94)'; }
});
addEventListener('pointermove', e => {
  if (!finger || e.pointerId !== finger.id) return;
  const [x, y] = at(e), dx = x - finger.x;
  if (!finger.mode && Math.hypot(dx, y - finger.y) > 9) { finger.mode = 'move'; if (pressed) pressed.style.transform = ''; pressed = null; }
  if (finger.mode && finger.drag !== undefined) { const min = -(pages() - 1) * 344; let g = finger.drag + dx; if (g > 0) g *= .3; if (g < min) g = min + (g - min) * .3; gridX = g; grid.style.transform = `translateX(${g}px)`; }
});
function lift(e) {
  if (!finger || e.pointerId !== finger.id) return;
  const f = finger, [x] = at(e), dx = x - f.x; finger = null;
  if (pressed) pressed.style.transform = ''; pressed = null;
  if (e.type === 'pointercancel') { if (f.drag !== undefined) toPage(cardPage); return; }
  if (!f.mode) { if (f.tap && f.tap._tap) f.tap._tap(); return; }
  if (f.drag !== undefined) return toPage(cardPage + (dx < -50 ? 1 : dx > 50 ? -1 : 0));
  if (f.swipe && Math.abs(dx) > 34) f.swipe(dx < 0 ? 1 : -1);
}
addEventListener('pointerup', lift); addEventListener('pointercancel', lift);
addEventListener('contextmenu', e => e.preventDefault());

let size = '';
function start() { build(); idle.add(alive); enter(); size = innerWidth + 'x' + innerHeight; }
addEventListener('resize', () => { const s = innerWidth + 'x' + innerHeight; if (s !== size) { size = s; busy = false; build(); idle.add(alive); } });
document.fonts.ready.then(() => {
  start();
  if (window.FILM) return;
  const loop = t => { tick(t); requestAnimationFrame(loop); };
  requestAnimationFrame(loop);
});
