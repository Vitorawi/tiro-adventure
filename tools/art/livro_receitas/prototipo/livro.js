'use strict';
// Livro de receitas: protótipo tocável. Tudo anda por um relógio só (tick), para a página poder ser filmada passo a passo.
// CATALOG e PARTS vêm de pratos.py; ART traz os desenhos: d_ cor, p_ lápis, m_ onde está cada ingrediente do prato.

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
  n.src = ART[name] || name;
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

// --- Dados ---------------------------------------------------------------------------------------------------------
const ING = { // nome, quantos tem, aonde ir buscar, família, gênero
  cenoura: ['Cenoura', 12, 'à horta', 'legume', 'a'], batata: ['Batata', 9, 'à horta', 'legume', 'a'], abobora: ['Abóbora', 4, 'à horta', 'legume', 'a'],
  abobrinha: ['Abobrinha', 3, 'à horta', 'legume', 'a'], batata_doce: ['Batata-doce', 2, 'à horta', 'legume', 'a'], aveia: ['Aveia', 9, 'à banca', 'grao', 'a'],
  milho: ['Milho', 5, 'à horta', 'grao', 'o'], arroz: ['Arroz', 4, 'à banca', 'grao', 'o'], ovo: ['Ovo', 5, 'ao galinheiro', 'proteina', 'o'],
  peixe: ['Peixe', 3, 'à lagoa', 'proteina', 'o'], peixe_grande: ['Peixe grande', 1, 'à lagoa', 'proteina', 'o'], maca: ['Maçã', 7, 'ao pomar', 'fruta', 'a'],
  banana: ['Banana', 0, 'ao pomar', 'fruta', 'a'], melancia: ['Melancia', 2, 'à horta', 'fruta', 'a'], leite: ['Leite', 2, 'ao curral', 'leite', 'o'],
};
const TYPE = { papinha: 'Papinha', petisco: 'Petisco', sopinha: 'Sopinha', biscoito: 'Biscoito', mingau: 'Mingau' };
const D = {};
CATALOG.forEach(d => { D[d.id] = Object.assign({ sure: [], tried: [] }, d); });
const all = Object.values(D), plain = d => !d.secret && !d.mine;
const withItem = (...items) => d => plain(d) && d.items.some(i => items.includes(i));
const ofType = t => d => plain(d) && d.type === t;
// Os desafios: cada um é uma coleção de pratos para fechar. Um prato conta em todos os que servem para ele.
const CH = {};
[
  ['cenoura', 'Cenoura', 'Tudo com cenoura', withItem('cenoura'), 'cenoura'], ['biscoito', 'Biscoitos', 'Todos os biscoitos', ofType('biscoito')],
  ['sopinha', 'Sopinhas', 'Todas as sopinhas', ofType('sopinha')], ['peixe', 'Peixe', 'Tudo com peixe', withItem('peixe', 'peixe_grande')],
  ['papinha', 'Papinhas', 'Todas as papinhas', ofType('papinha')], ['frutas', 'Frutas', 'Tudo com fruta', withItem('maca', 'banana', 'melancia')],
  ['ovo', 'Ovo', 'Tudo com ovo', withItem('ovo'), 'ovo'], ['abobora', 'Abóbora', 'Tudo com abóbora', withItem('abobora'), 'abobora'],
  ['petisco', 'Petiscos', 'Todos os petiscos', ofType('petisco')], ['mingau', 'Mingaus', 'Todos os mingaus', ofType('mingau')],
  ['invencao', 'Invenções', 'Invente 10 pratos', d => d.mine], ['secreta', 'Secretas', 'Receitas secretas', d => d.secret],
].forEach(([id, name, title, fits, item]) => {
  const c = CH[id] = { id, name, title, fits, item, dishes: all.filter(fits) };
  c.total = id === 'invencao' ? 10 : c.dishes.length;
  c.gotHalf = have(c) >= half(c); c.done = have(c) >= c.total;
});
function have(c) { return c.dishes.filter(d => d.known).length; }
function half(c) { return Math.ceil(c.total / 2); }
const part = c => clamp(have(c) / c.total, 0, 1);
const secretOf = c => all.find(d => d.secret === c.id);
const closed = d => d.secret && !d.open && !d.known; // receita secreta ainda rasgada
// O que o Tiro achou de cada prato, e quantas vezes a pessoa já fez.
const TASTE = { favorite: 'É o favorito!', liked: 'O Tiro adorou!', odd: 'Achou estranho', grimace: 'Fez careta!' };
Object.entries({ papinha_cenoura_batata: 'favorite', biscoito_de_aveia: 'favorite', palitinho_da_horta: 'odd', bolinho_peixe: 'odd', biscoito_de_arroz: 'grimace' }).forEach(([id, t]) => { D[id].taste = t; });
all.forEach(d => { d.taste = d.taste || 'liked'; d.made = [0, 1, 3, 7][d.stars]; });
// As dicas: cartinhas de quem mora no jogo. Cada uma fala de um prato a lápis e já pinta um ingrediente dele.
const WHO = { lais: 'Laís', bloblo: 'Vovó', merchant: 'Feirante', nina: 'Nina' };
const TIP = {}, TIPS = [];
function letter(id, who, dish, item, words, state = 'closed') { const t = TIP[id] = { id, who, dish: D[dish], item, words, state }; TIPS.push(t); return t; }
letter('hoje', 'lais', 'papinha_cenoura_ovo', 'ovo', 'Hoje dá para fazer esta! Tem ovo e uma coisa da horta.');
letter('cremosa', 'bloblo', 'papinha_cremosa', 'leite', 'Duas coisas da horta e um tiquinho de leite. Fica uma nuvem!');
letter('gelado', 'nina', 'espetinho_gelado', 'maca', 'A Pipoca ama! É maçã com outra fruta bem vermelhinha.');
letter('rosa', 'merchant', 'mingau_rosa', 'arroz', 'Levei arroz e uma fruta. O mingau saiu cor-de-rosa!', 'open');
letter('aveia', 'bloblo', 'biscoito_aveia_abobora', 'aveia', 'Biscoito de aveia pede uma coisa laranja da horta.', 'done');
letter('milho', 'nina', 'broinha_de_milho', 'milho', 'O Fred comeu três! Leva milho e ovo.', 'done');
const tipOf = d => TIPS.find(t => t.dish === d && t.state !== 'done');
function newTip(c) { // meio desafio: alguém escreve sobre um prato que ainda falta nele
  const d = c.dishes.find(x => !x.known && !closed(x) && !tipOf(x)); if (!d) return null;
  const free = d.items.filter(i => !d.sure.includes(i)), item = free[free.length - 1] || d.items[0], who = Object.keys(WHO)[(TIPS.length + 3) % 4];
  const t = letter('n' + TIPS.length, who, d.id, item, `Lembrei de um! Leva ${ING[item][0].toLowerCase()}. O resto está no desenho.`);
  TIPS.splice(1, 0, TIPS.pop()); t.fresh = true;
  return t;
}

// --- Lápis que ganha cor ---------------------------------------------------------------------------------------------
const loaded = {};
function image(name) { return loaded[name] || (loaded[name] = new Promise(ok => { const i = new Image(); i.onload = () => ok(i); i.src = ART[name]; })); }
function pixels(img) { const c = document.createElement('canvas'); c.width = img.width; c.height = img.height; const x = c.getContext('2d', { willReadFrequently: true }); x.drawImage(img, 0, 0); return x.getImageData(0, 0, c.width, c.height); }
// A ordem em que o pincel passa dentro de uma caixa: faixas em vai e vem, com a borda tremida.
function brushOrder(w, h, box, rows) {
  const out = new Float32Array(w * h), [bx, by, bw, bh] = box;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const v = clamp((y - by + Math.sin(x * .045) * 7 + Math.sin(x * .19 + y * .1) * 3) / bh, 0, .999) * rows, row = Math.floor(v);
    const side = clamp((x - bx) / bw + Math.sin(y * .33) * .02 + Math.sin(y * .11) * .02, 0, 1);
    out[y * w + x] = (row + (row % 2 ? 1 - side : side)) / rows;
  }
  return out;
}
// Um desenho a lápis. `whole` (0 a 1) pinta tudo; `wet[i]` pinta só o ingrediente i, onde a máscara diz que ele está.
class Drawing {
  constructor(parent, names, x, y, w, h, whole, wet = []) {
    this.box = el(parent, x, y, w, h);
    this.whole = whole; this.wet = wet.slice();
    if (whole >= 1) { pic(this.box, names[0], 0, 0, w, h); return; }
    this.pencil = pic(this.box, names[1], 0, 0, w, h);
    this.canvas = document.createElement('canvas');
    this.canvas.style.cssText = `left:0;top:0;width:${w}px;height:${h}px;object-fit:contain`;
    this.box.appendChild(this.canvas);
    if (!names[2] && !whole && !parent) return;
    Promise.all([image(names[0]), names[2] ? image(names[2]) : null]).then(([img, mask]) => {
      const W = this.canvas.width = img.width, H = this.canvas.height = img.height;
      this.c = this.canvas.getContext('2d');
      this.full = pixels(img); this.out = this.c.createImageData(W, H); this.size = [W, H];
      if (mask) this.mask = pixels(mask).data;
      this.boxes = [];
      if (mask) for (let k = 0; k < 3; k++) {
        let a = W, b = H, c = 0, d = 0;
        for (let y = 0; y < H; y += 2) for (let x = 0; x < W; x += 2) if (this.mask[(y * W + x) * 4 + k] > 128) { a = Math.min(a, x); b = Math.min(b, y); c = Math.max(c, x); d = Math.max(d, y); }
        this.boxes[k] = [a, b, Math.max(1, c - a), Math.max(1, d - b)];
      }
      this.orders = {};
      this.paint();
    });
  }
  order(k) { const [w, h] = this.size; return this.orders[k] || (this.orders[k] = k === 'all' ? brushOrder(w, h, [0, 0, w, h], 5) : brushOrder(w, h, this.boxes[k], 3)); }
  paint() {
    if (!this.c) return;
    const a = this.full.data, b = this.out.data, n = a.length / 4, all = this.whole > 0 ? this.order('all') : null, edge = this.whole * 1.05;
    const parts = this.mask ? this.wet.map((v, k) => v > 0 ? [k, v * 1.08, v >= 1 ? null : this.order(k)] : null).filter(Boolean) : [];
    for (let i = 0, p = 0; p < n; p++, i += 4) {
      let wet = all ? clamp((edge - all[p]) * 22, 0, 1) : 0;
      for (const [k, v, o] of parts) { const m = this.mask[i + k] / 255; if (m > .02) wet = Math.max(wet, m * (o ? clamp((v - o[p]) * 14, 0, 1) : 1)); }
      b[i] = a[i]; b[i + 1] = a[i + 1]; b[i + 2] = a[i + 2]; b[i + 3] = a[i + 3] * wet;
    }
    this.c.putImageData(this.out, 0, 0);
    this.pencil.style.opacity = this.whole > .92 ? Math.max(0, 1 - this.whole) / .08 : 1;
  }
  tip(k, v) { // onde está a ponta do pincel, em pixels da caixa
    const [w, h] = this.size || [1, 1], b = k === 'all' ? [0, 0, w, h] : this.boxes[k], rows = k === 'all' ? 5 : 3, r = clamp(v, 0, .999) * rows, row = Math.floor(r), f = r - row;
    const bw = this.box.offsetWidth, bh = this.box.offsetHeight, s = Math.min(bw / w, bh / h);
    return [(bw - w * s) / 2 + (b[0] + (row % 2 ? 1 - f : f) * b[2]) * s, (bh - h * s) / 2 + (b[1] + (row + .55) / rows * b[3]) * s];
  }
  brush(k, to, ms, done) { // passa o pincel no desenho todo ('all') ou num ingrediente
    const from = k === 'all' ? this.whole : this.wet[k] || 0, n = pic(this.box, 'brush', 0, 0, 58, 68);
    run(ms, p => {
      const v = lerp(from, to, p), [x, y] = this.tip(k, v);
      if (k === 'all') this.whole = v; else this.wet[k] = v;
      this.paint();
      n.style.left = x - 10 + 'px'; n.style.top = y - 62 + 'px'; n.style.transform = `rotate(${Math.sin(v * 31) * 9}deg)`;
    }, E.lin, 0, () => { run(180, p => { n.style.opacity = 1 - p; }, E.lin, 0, () => n.remove()); if (done) done(); });
  }
  boil(t) { // o traço a lápis treme de leve, como desenho feito à mão
    if (!this.pencil) return;
    const k = Math.floor(t * 4) % 3;
    this.pencil.style.transform = `translate(${[0, .5, -.4][k]}px,${[0, -.4, .4][k]}px) rotate(${[0, .5, -.45][k]}deg)`;
  }
}
const names = d => ['d_' + d.id, 'p_' + d.id, 'm_' + d.id];
const cover = c => ['c_' + c.id, 'u_' + c.id];
// O que já se sabe do prato: o que acertou, e o ingrediente do desafio que está aberto.
const sure = d => d.items.filter(i => d.sure.includes(i) || (tab === 'desafios' && mode !== 'wall' && CH[ch].item === i));
const wetOf = d => d.items.map(i => sure(d).includes(i) ? 1 : 0);

// Um prato qualquer montado na hora, pela mesma conta do jogo (dish_art.gd): é o que sai de um palpite errado.
async function compose(type, items) {
  const base = await image('q_base_' + type), mask = await image('q_mask_' + type), wet = PARTS.wet_types.includes(type);
  const pad = Math.floor(base.height * PARTS.pad), c = document.createElement('canvas'); c.width = base.width; c.height = base.height + pad;
  const x = c.getContext('2d'), tint = document.createElement('canvas'); tint.width = base.width; tint.height = base.height;
  const t = tint.getContext('2d'); t.drawImage(mask, 0, 0); t.globalCompositeOperation = 'source-in';
  let rgb = [0, 0, 0], sum = 0;
  items.forEach(i => { const s = PARTS.ingredients[i]; sum += s.weight; s.color.forEach((v, k) => { rgb[k] += v * s.weight; }); });
  rgb = type === 'gororoba' ? PARTS.gororoba.color : rgb.map((v, k) => lerp(v / sum, PARTS.baked.color[k], PARTS.baked.types.includes(type) ? PARTS.baked.mix : 0));
  t.fillStyle = `rgb(${rgb.map(Math.round)})`; t.fillRect(0, 0, 999, 999);
  x.drawImage(tint, 0, pad); x.drawImage(base, 0, pad);
  const [x0, y0, x1, y1] = PARTS.food_rects[type], spots = PARTS.spots[wet ? 'wet' : 'dry'][Math.min(items.length, wet ? 3 : 2)] || [];
  for (let k = 0; k < Math.min(items.length, spots.length); k++) {
    const i = await image(`q_ing_${items[k]}_${wet ? 'wet' : 'dry'}`), [fx, fy, fw] = spots[k], s = fw * (PARTS.bigger[items[k]] || 1) * (x1 - x0) / Math.max(i.width, i.height * PARTS.tall);
    x.drawImage(i, x0 + fx * (x1 - x0) - i.width * s / 2, pad + y0 + fy * (y1 - y0) - i.height * s * (wet ? 1 - PARTS.sink : 1), i.width * s, i.height * s);
  }
  return c.toDataURL();
}
function outcome(type, items) { // o que sai da panela: um prato do livro, um prato qualquer ou uma gororoba
  const same = d => d.type === type && d.items.length === items.length && d.items.every(i => items.includes(i));
  const found = all.find(d => same(d) && !closed(d));
  if (found) return { dish: found, name: found.name, type };
  const kin = k => items.filter(i => ING[i][3] === k).length, fruit = kin('fruta'), veg = kin('legume'), grain = kin('grao');
  const ok = { papinha: veg >= 1 && !fruit, sopinha: veg >= 2 && !fruit && !kin('leite'), mingau: grain >= 1 && fruit >= 1 && !kin('proteina'), biscoito: grain >= 1, petisco: true }[type];
  const list = items.map(i => ING[i][0].toLowerCase()), last = list.pop();
  return ok ? { name: `${TYPE[type]} de ${list.length ? list.join(', ') + ' e ' : ''}${last}`, type } : { name: 'Gororoba', type: 'gororoba' };
}

// --- Montagem --------------------------------------------------------------------------------------------------------
let book, pageL, pageR, flipBox, box, head, grid, dots, bar, fx, over, queued = 0;
let tab = 'pratos', last = { pratos: 'papinha_cenoura_batata', desafios: '#cenoura', dicas: '@hoje' }, fitas = {};
let mode = 'wall', ch = 'cenoura', chosen = last.pratos, cardPage = 0, gridX = 0, busy = false, view = {}, faces = {}, tabFaces = {};
let boxY = 0, bookH = 0;
const BOX_H = 309, AREA = 218;
let CW = 79, CH_ = 68, COLS = 4, ROWS = 3; // poucas coisas = cartões maiores, com o nome
function gridSize() {
  const n = cells().length;
  if (tab === 'pratos' && mode === 'wall') { COLS = 3; ROWS = 2; CW = 107; CH_ = 88; return; }
  COLS = mode === 'items' ? 5 : mode === 'wall' || n <= 6 ? 3 : 4; ROWS = mode === 'items' ? 3 : mode === 'wall' || n <= 8 ? 2 : 3;
  CW = [107, 79, 62][COLS - 3]; CH_ = ROWS === 2 ? 104 : 68;
}
function cells() {
  if (mode === 'wall' && tab === 'pratos') return shelf();
  if (mode === 'wall' && tab === 'dicas') return TIPS.map(t => '@' + t.id);
  if (mode === 'wall') return Object.keys(CH).map(id => '#' + id);
  if (mode === 'items') return Object.keys(ING).map(id => '=' + id);
  return CH[ch].dishes.map(d => d.id).concat(ch === 'invencao' ? ['+'] : []);
}
// Tudo o que a pessoa já criou, por tipo. Cada tipo começa numa página da caixa; sobrando lugar, a última carta leva aos que faltam.
const KINDS = Object.keys(TYPE);
function shelf() {
  const out = [];
  for (const k of KINDS) {
    const mine = all.filter(d => d.known && d.type === k).sort((a, b) => (b.fresh || 0) - (a.fresh || 0));
    mine.forEach(d => out.push(d.id));
    if (out.length % 6 || !mine.length) out.push('~' + k);
    while (out.length % 6) out.push(null);
  }
  return out;
}
const kindAt = page => { const id = cells()[page * 6]; return id[0] === '~' ? id.slice(1) : D[id].type; };
const spread = () => tab !== 'desafios' && mode === 'wall' ? cells().filter(id => id && id[0] !== '~') : mode === 'wall' ? cells() : ['#' + ch].concat(CH[ch].dishes.map(d => d.id), ch === 'invencao' ? ['+'] : []);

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
  const bg = pic(stage, 'bg', 0, 0, 0, 0, 'fill'), bw = Math.max(W, 360), bh = bw * 1755 / 808;
  bg.style.cssText = `left:${(W - bw) / 2}px;top:${boxY - 6 - 106 - 334 * bw / 360 + 28}px;width:${bw}px;height:${bh}px`;
  el(stage, 0, 0, W, boxY + 60).style.background = 'linear-gradient(rgba(70,32,10,.42),rgba(70,32,10,.2) 40%,rgba(60,24,6,.42))';
  buildBox(cx);
  buildFitas(cx);
  buildBook(cx);
  buildBar(cx);
  fx = el(stage, 0, 0, W, H); fx.style.pointerEvents = 'none';
  over = el(stage, 0, 0, W, H); over.style.pointerEvents = 'none';
}

// --- Livro -----------------------------------------------------------------------------------------------------------
const PAGE = { w: 145, x0: 34, x1: 183, top: 41 };
function buildBook(cx) {
  const top = H > 740 ? 26 : 16;
  bookH = boxY - top + 14;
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
  v.l = l; v.r = r; v.h = bookH - 88;
  if (id[0] === '#') return fillCover(l, r, CH[id.slice(1)], v);
  if (id === '+') return fillInvent(l, r, v);
  if (id[0] === '@') return fillTip(l, r, TIP[id.slice(1)], v);
  const d = v.d = D[id];
  plate(l, d, v);
  right(r, d, v);
}
// A folha da esquerda: o prato grande, o nome e as estrelas (ou a pista, enquanto ele é um mistério).
function plate(l, d, v) {
  const more = d.known ? 128 : 92, h = v.h, artH = Math.min(122, h - more), top = Math.max(0, (h - artH - more) / 2);
  const tag = v.tag = text(l, d.known ? made(d) : TYPE[d.type], 0, top, PAGE.w, 14, 't', 'color:#a3703f;');
  v.artY = top + 20;
  if (d.known) { v.rays = pic(l, 'rays', PAGE.w / 2 - 78, v.artY + artH / 2 - 78, 156, 156); v.rays.style.opacity = .5; l.insertBefore(v.rays, tag); }
  if (closed(d)) { tag.textContent = 'Receita secreta'; v.art = torn(l, d, 4, v.artY, 137, artH); }
  else v.art = new Drawing(l, names(d), 2, v.artY, 141, artH, d.known ? 1 : 0, wetOf(d));
  if (d.known && !/biscoito|petisco/.test(d.type)) v.steam = steam(l, PAGE.w / 2, v.artY + 24);
  const y = v.artY + artH + 6;
  v.name = text(l, d.known ? d.name : closed(d) ? `${d.pieces || 0} de 3 pedaços` : 'Que prato é esse?', 1, y, PAGE.w - 2, 15, 't w', 'height:36px;display:flex;align-items:center;justify-content:center;line-height:1.08;');
  if (!d.known) v.name.style.color = '#a3703f';
  v.stars = [0, 1, 2].map(i => { const s = pic(l, 'star', PAGE.w / 2 - 36 + i * 25, y + 40, 22, 22); s.style.cssText += i < d.stars ? '' : 'filter:grayscale(1) brightness(1.25);opacity:.38'; if (!d.known) s.style.opacity = 0; return s; });
  if (d.known) v.taste = reaction(l, d, y + 67);
  const t = !d.known && tab === 'desafios' && tipOf(d);
  if (t) v.clue = button(l, 'way', 'Dica da ' + WHO[t.who], 6, y + 38, PAGE.w - 12, 34, () => goTab('dicas', '@' + t.id), null, 14.5);
  if (t && t.who === 'merchant') v.clue.lastChild.textContent = 'Dica do Feirante';
}
const made = d => d.made > 1 ? `Feito ${d.made} vezes` : 'Feito 1 vez';
function reaction(l, d, y) { // o Tiro diz o que achou
  const b = el(l, 0, y, PAGE.w, 30), w = 32 + TASTE[d.taste].length * 7.1, x = (PAGE.w - w) / 2;
  b._face = pic(b, 'taste_' + d.taste, x, 0, 30, 30);
  text(b, TASTE[d.taste], x + 34, 7, w - 32, 13.5, 't', 'text-align:left;color:#8a4f24;');
  return b;
}
// A folha da direita: linhas grandes (desenho, nome e uma palavra embaixo) e UMA ação.
function row(r, v, i, n, icon, title, note, css = '') {
  const gap = 6, room = v.h - v.foot - 4, hh = Math.min(58, (room - gap * (n - 1)) / n), y = 4 + (room - n * hh - (n - 1) * gap) / 2 + i * (hh + gap), px = hh - 12;
  const b = el(r, 1, y, PAGE.w - 2, hh, 'cell');
  b._h = hh; b._px = px; b._icon = el(b, 5, 4, px, px);
  if (typeof icon === 'string') b._pic = pic(b._icon, icon, 0, 0, px, px);
  b._title = text(b, title, px + 9, hh / 2 - 18, PAGE.w - px - 18, 13.5, 't w', 'text-align:left;height:18px;display:flex;align-items:center;line-height:1;');
  b._note = text(b, note, px + 9, hh / 2 + 1, PAGE.w - px - 18, 12, 't', 'text-align:left;' + css);
  return b;
}
function right(r, d, v) {
  if (closed(d)) return fillTorn(r, d, v);
  if (d.known) return fillKnown(r, d, v);
  fillPuzzle(r, d, v);
}
function fillKnown(r, d, v) {
  const miss = d.items.find(i => ING[i][1] < 1);
  v.foot = miss ? 50 : 82; v.rows = {};
  d.items.forEach((i, k) => { v.rows[i] = row(r, v, k, d.items.length, 'i_' + i, ING[i][0], ING[i][1] ? 'tem ' + ING[i][1] : 'falta', `color:${ING[i][1] ? '#4c7d17' : '#c23b22'};`); if (!ING[i][1]) v.rows[i].classList.add('miss'); });
  if (miss) v.go = button(r, 'way', 'Ir ' + ING[miss][2], 1, v.h - 45, PAGE.w - 2, 42, () => fetch(miss), null, 15);
  else {
    v.go = button(r, 'go', 'Cozinhar', 1, v.h - 79, PAGE.w - 2, 40, () => cook(d), null, 17);
    button(r, 'way', 'Junto', 1, v.h - 34, PAGE.w - 2, 32, () => together(d), 'heart', 14.5);
  }
}
// O mistério: tantos lugares quantos ingredientes o prato leva. Quem põe é a pessoa, olhando o desenho.
function fillPuzzle(r, d, v) {
  const known = sure(d);
  if (!d.picks) d.picks = [];
  d.picks = d.picks.filter(i => !known.includes(i));
  v.foot = 54; v.slots = [];
  const filled = known.concat(d.picks), n = d.items.length;
  for (let k = 0; k < n; k++) {
    const i = filled[k], fixed = k < known.length;
    const b = row(r, v, k, n, i ? 'i_' + i : null, i ? ING[i][0] : '', i ? fixed ? 'certo!' : 'tem ' + ING[i][1] : '', fixed ? 'color:#4c7d17;' : 'color:#8a4f24;');
    b._item = i; v.slots.push(b);
    if (fixed) { b.classList.add('ok'); continue; }
    if (i) tap(b, () => { if (busy) return; d.picks = d.picks.filter(x => x !== i); setRight(d); if (mode === 'items') repaint(); });
    else { b.className = 'cell hole'; text(b, '?', 0, b._h / 2 - 17, PAGE.w - 6, 28, 't', 'color:#c08a4c;'); tap(b, () => pantry(d)); }
  }
  const full = filled.length === n;
  if (full) v.go = button(r, 'go', 'Cozinhar!', 1, v.h - 49, PAGE.w - 2, 46, () => attempt(d), null, 18);
  else if (mode === 'items') { v.tip = text(r, d.say || 'Olhe o desenho!', 0, v.h - 42, PAGE.w, 15, 't w', `height:34px;display:flex;align-items:center;justify-content:center;color:${d.say ? '#4c7d17' : '#a3703f'};`); }
  else v.go = button(r, 'way', 'Montar', 1, v.h - 49, PAGE.w - 2, 46, () => pantry(d), null, 18);
}
function fillTorn(r, d, v) {
  const c = CH[d.secret]; v.foot = 50;
  const b = row(r, v, 0, 2, null, 'Feche', c.name, 'color:#8a4f24;'), px = b._px;
  v.icons = [new Drawing(b._icon, cover(c), 0, 0, px, px, part(c))];
  row(r, v, 1, 2, 'note_page', 'ou ache', d.pieces === 2 ? '1 pedaço' : `${3 - (d.pieces || 0)} pedaços`, 'color:#8a4f24;');
  v.go = button(r, 'way', 'Ver desafio', 1, v.h - 45, PAGE.w - 2, 42, () => open(c.id), null, 16);
}
// A capa do desafio: o desenho dele ganha cor com os pratos, e o que se ganha na metade e no fim.
function fillCover(l, r, c, v) {
  const h = v.h, art = Math.min(122, h - 100), top = Math.max(0, (h - art - 92) / 2), left = c.total - have(c);
  v.c = c; v.artY = top + 4;
  if (c.done) { v.rays = pic(l, 'rays', PAGE.w / 2 - 82, v.artY + art / 2 - 82, 164, 164); v.rays.style.opacity = .6; }
  v.art = new Drawing(l, cover(c), (PAGE.w - art) / 2, v.artY, art, art, c.done ? 1 : part(c));
  if (c.done) v.medal = pic(l, 's_medalha', PAGE.w / 2 + 14, v.artY + art - 48, 56, 56);
  const y = v.artY + art + 10;
  text(l, c.title, 0, y, PAGE.w, 16, 't w', 'height:38px;display:flex;align-items:center;justify-content:center;line-height:1.08;');
  text(l, `${have(c)} de ${c.total}`, 0, y + 42, PAGE.w, 19, 't', c.done ? 'color:#4c7d17;' : 'color:#a3703f;');
  v.foot = 54;
  if (c.id === 'secreta') {
    row(r, v, 0, 2, 's_medalha', 'Feche', 'um desafio', 'color:#8a4f24;'); row(r, v, 1, 2, 'note_page', 'Ganhe', 'uma receita', 'color:#8a4f24;');
  } else if (c.done) {
    const gold = c.dishes.filter(d => d.stars === 3).length;
    row(r, v, 0, 2, 's_medalha', 'Completo!', 'Que chef!', 'color:#4c7d17;');
    v.prize = c.fresh ? row(r, v, 1, 2, 'note_page', 'Ganhou', 'uma secreta', 'color:#4c7d17;') : row(r, v, 1, 2, 'star', '3 estrelas', `${gold} de ${c.total}`, 'color:#8a4f24;');
  } else {
    const a = row(r, v, 0, 2, 'env', c.gotHalf ? 'Dica' : `Faltam ${half(c) - have(c)}`, c.gotHalf ? 'já ganhou!' : 'uma dica', c.gotHalf ? 'color:#4c7d17;' : 'color:#8a4f24;');
    if (c.gotHalf) a.classList.add('ok');
    if (half(c) - have(c) === 1 && !c.gotHalf) a._title.textContent = 'Falta 1';
    row(r, v, 1, 2, 'note_page', left === 1 ? 'Falta 1' : `Faltam ${left}`, 'uma secreta', 'color:#8a4f24;');
  }
  const next = c.dishes.find(d => !d.known && !closed(d) && d.items.every(i => ING[i][1] > 0)) || c.dishes.find(d => !d.known && !closed(d)) || c.dishes.find(d => !d.known) || c.dishes[0];
  if (c.fresh) v.go = button(r, 'go', 'Abrir!', 1, v.h - 49, PAGE.w - 2, 46, () => { const s = c.fresh; c.fresh = null; reveal(s); }, null, 19);
  else if (c.id === 'invencao') v.go = button(r, 'way', 'Inventar', 1, v.h - 49, PAGE.w - 2, 46, () => leave('invent'), null, 18);
  else v.go = button(r, 'way', c.done ? 'Ver pratos' : 'Descobrir', 1, v.h - 49, PAGE.w - 2, 46, () => open(c.id, next.id), null, 17);
}
// Uma cartinha: quem escreveu à esquerda, com a frase; à direita o envelope, que se abre e mostra o desenho a lápis.
function fillTip(l, r, t, v) {
  const h = v.h, ph = Math.min(150, h * .56), panel = ph * .66, pw = ph * .81;
  v.tipOn = t;
  const p = el(l, 6, h - panel - 4, PAGE.w - 12, panel); p.style.cssText += 'background:linear-gradient(#ffe3a3,#f7bf62);border:2.5px solid #a8662c;border-radius:16px;box-shadow:inset 0 0 0 2px rgba(255,255,255,.55)';
  const cut = el(l, 8, h - ph - 6, PAGE.w - 16, ph - 0.5); cut.style.cssText += 'overflow:hidden;border-radius:0 0 13px 13px';
  v.person = pic(cut, 'person_' + t.who, (PAGE.w - 16 - pw) / 2, 0, pw, ph); v.person.style.transformOrigin = '50% 100%';
  const open = t.state !== 'closed', by = Math.max(0, (h - ph - 6 - 116) / 2), bh = Math.min(108, h - ph - 16);
  v.words = el(l, 0, by, PAGE.w, bh, 'talk', `<span>${open ? t.words : t.id === 'hoje' ? 'Bom dia! Olha a dica de hoje.' : ['Escrevi para você!', 'Tenho um segredo de cozinha!', 'Abre, abre!', 'Psiu! Lê isto aqui.'][Object.keys(WHO).indexOf(t.who)]}</span>`);
  v.foot = 54;
  const room = h - v.foot - 4;
  if (!open) {
    v.env = pic(r, 'env', 8, room / 2 - 52, PAGE.w - 16, 100);
    v.go = button(r, 'go', 'Abrir!', 1, h - 49, PAGE.w - 2, 46, () => openTip(t), null, 19);
    return;
  }
  sheet(r, t, v, room);
  if (t.state === 'done') v.go = button(r, 'way', 'Ver prato', 1, h - 49, PAGE.w - 2, 46, () => goTab('pratos', t.dish.id), null, 17);
  else v.go = button(r, 'way', 'Descobrir', 1, h - 49, PAGE.w - 2, 46, () => solve(t), null, 17);
}
function sheet(r, t, v, room) { // a folha que vem no envelope, com o desenho do prato
  const d = t.dish, hh = Math.min(room, 200), y = (room - hh) / 2, b = v.sheet = el(r, 2, y, PAGE.w - 4, hh), a = hh * .5;
  pic(b, 'letter', 0, 0, PAGE.w - 4, hh, 'fill');
  v.art = new Drawing(b, names(d), 9, hh * .19, PAGE.w - 22, a, d.known ? 1 : 0, wetOf(d));
  text(b, d.known ? d.name : TYPE[d.type], 10, hh * .19 + a + 3, PAGE.w - 28, d.known ? 13 : 15, 't w', `height:32px;display:flex;align-items:center;justify-content:center;line-height:1.05;color:${d.known ? '#5a2c12' : '#a3703f'};`);
  if (t.state === 'done') { v.stamp = pic(b, 'stamp', PAGE.w - 62, hh * .19 + a * .42, 52, 52); v.stamp.style.transform = 'rotate(-12deg)'; }
}
function openTip(t) { // o envelope abre, a folha sobe de dentro dele e o pincel pinta o ingrediente da dica
  if (busy) return; busy = true;
  const v = view, h = v.h, room = h - v.foot - 4, r = v.r, d = t.dish;
  v.go.remove(); v.go = null;
  const y = room / 2 - 52;
  run(420, p => { v.env.style.transform = `rotate(${Math.sin(p * 26) * 7 * (1 - p)}deg) scale(${1 + .08 * p})`; }, E.lin, 0, () => {
    v.env.remove();
    const back = pic(r, 'env_open', 8, y - 48, PAGE.w - 16, 148);
    sparkle(...center(back), 12, 70);
    t.state = 'open'; t.fresh = false; sheet(r, t, v, room);
    const hh = v.sheet._h || parseFloat(v.sheet.style.height), top = parseFloat(v.sheet.style.top), front = el(r, 8, y - 48, PAGE.w - 16, 148);
    front.style.cssText += 'clip-path:polygon(0 40%,46% 68%,50% 66%,54% 68%,100% 40%,100% 100%,0 100%)'; pic(front, 'env_open', 0, 0, PAGE.w - 16, 148);
    const s = v.sheet; s.style.clipPath = 'inset(0 0 0 0)';
    const mid = y + 40 - (top + hh / 2);
    run(620, p => { s.style.transform = `translateY(${lerp(mid + 26, mid - 70, p)}px) scale(${lerp(.5, .62, p)})`; }, E.out, 0, () => {
      r.appendChild(s);
      run(420, p => { s.style.transform = `translateY(${(mid - 70) * (1 - p)}px) scale(${lerp(.62, 1, p)})`; [back, front].forEach(n => { n.style.opacity = Math.max(0, 1 - p * 1.8); n.style.transform = `translateY(${p * 60}px)`; }); }, E.back, 0, () => {
        back.remove(); front.remove();
        v.words.firstChild.textContent = t.words; pop(v.words, 1.08); pop(v.person, 1.04);
        const k = d.items.indexOf(t.item);
        v.art.brush(k, 1, 900, () => {
          if (!d.sure.includes(t.item)) d.sure.push(t.item);
          v.go = button(r, 'way', 'Descobrir', 1, h - 49, PAGE.w - 2, 46, () => solve(t), null, 17); pop(v.go, 1.1); busy = false; repaint();
        });
      });
    });
  });
}
function fillInvent(l, r, v) {
  const h = v.h;
  pic(l, 't_invent', 14, h / 2 - 78, 118, 96); text(l, 'Página em branco', 0, h / 2 + 30, PAGE.w, 15);
  text(r, 'Misture o que quiser. O que você inventar entra no livro!', 4, h / 2 - 78, PAGE.w - 8, 15, 't w', 'line-height:1.25;color:#8a4f24;');
  v.go = button(r, 'way', 'Inventar', 1, h - 49, PAGE.w - 2, 46, () => leave('invent'), null, 18);
}
// Depois de descobrir: os desafios em que este prato contou, com o desenho de cada um ganhando mais cor.
function fillScore(r, d, v, score) {
  v.foot = 54; v.icons = [];
  score.forEach((s, k) => {
    const c = s.c, b = row(r, v, k, score.length, null, c.name, `${s.was} de ${c.total}`, 'color:#8a4f24;'), px = b._px, art = new Drawing(b._icon, cover(c), 0, 0, px, px, Math.max(.001, s.was / c.total));
    v.icons.push(art);
    after(260 + k * 420, () => {
      run(520, p => { art.whole = lerp(s.was, s.now, p) / c.total; art.paint(); });
      pop(b, 1.09); sparkle(...center(b._icon), 7, 34);
      b._note.textContent = s.done ? 'Fechou!' : `${s.now} de ${c.total}`; b._note.style.color = '#4c7d17'; b.classList.add('ok');
      if (s.half) after(420, () => { b._note.textContent = '+1 dica!'; pop(b, 1.12); sparkle(...center(b._icon), 9, 42); fly('env', center(b._icon), [W / 2 + 118, boxY + 20], 46, 800, 200, () => { bloom('dicas'); say('Chegou uma cartinha!'); }, 70); });
    });
  });
  const shut = score.find(s => s.done), here = tab === 'dicas';
  after(300 + score.length * 420, () => {
    if (view !== v) return;
    v.go = shut ? button(r, 'go', 'Medalha!', 1, v.h - 49, PAGE.w - 2, 46, () => medal(shut.c), null, 19) : button(r, 'way', here ? 'Guardar' : 'Próximo', 1, v.h - 49, PAGE.w - 2, 46, () => here ? stampTip(d) : next(d), null, 18);
    run(260, p => { v.go.style.opacity = p; });
    busy = false;
  });
}

idle.add(() => {});
function alive(t) {
  if (view.art && view.art.boil) view.art.boil(t);
  if (view.rays) view.rays.style.transform = `rotate(${t * 9}deg)`;
  if (view.steam) view.steam.forEach((n, i) => { const p = (t * .42 + i * .37) % 1; n.style.opacity = Math.sin(p * Math.PI) * .75; n.style.transform = `translateY(${12 - p * 20}px) scaleX(${1 + Math.sin(t * 2 + i) * .2})`; });
  if (view.env) view.env.style.transform = busy ? view.env.style.transform : `rotate(${Math.sin(t * 9) * 3 * Math.max(0, Math.sin(t * 1.5))}deg)`;
  if (view.person && !busy) view.person.style.transform = `rotate(${Math.sin(t * 1.7) * 1.2}deg) scaleY(${1 + Math.sin(t * 2.4) * .008})`;
  if (view.taste) view.taste._face.style.transform = `rotate(${Math.sin(t * 3) * 6}deg) scale(${1 + Math.max(0, Math.sin(t * 2)) * .06})`;
  for (const id in fitas) { const f = fitas[id]; f.cloth.style.transform = `perspective(300px) rotateX(${Math.sin(t * 1.5 + f.i) * 5}deg) skewX(${Math.sin(t * 1.1 + f.i * 1.4) * .9}deg)`; if (f.bloom) f.bloom.style.transform = `rotate(${t * 40}deg) scale(${1 + Math.sin(t * 4) * .08})`; }
  if (view.slots && !busy && !pressed) { const s = view.slots.find(b => !b._item); if (s) s.style.transform = `scale(${1 + Math.sin(t * 4) * .02})`; }
  if (view.go && !busy && !pressed) view.go.style.transform = `scale(${1 + Math.max(0, Math.sin(t * 2.6)) * .025})`;
  for (const id in faces) { const f = faces[id], k = [0, 1.2, -1][(Math.floor(t * 4) + f.i) % 3]; if (f.wiggle) f.wiggle.style.transform = `rotate(${k}deg)`; if (f.bloom) f.bloom.style.transform = `rotate(${t * 40}deg)`; if (f.medal) f.medal.style.transform = `rotate(${Math.sin(t * 1.6 + f.i) * 5}deg)`; }
}

function steam(parent, x, y) {
  return [-20, 2, 22].map(dx => { const n = el(parent, x + dx - 8, y - 34, 16, 40, '', '<svg width="16" height="40" style="left:0;top:0"><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"/><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#d9bd94" stroke-width="1.6" stroke-linecap="round" opacity=".8"/></svg>'); n.style.opacity = 0; return n; });
}
// A receita secreta é o desenho rasgado em três: cada pedaço achado aparece no lugar dele.
const CUTS = ['polygon(0 0,46% 0,38% 22%,47% 40%,34% 62%,0 70%)', 'polygon(46% 0,100% 0,100% 66%,72% 58%,58% 68%,47% 40%,38% 22%)', 'polygon(0 70%,34% 62%,47% 40%,58% 68%,72% 58%,100% 66%,100% 100%,0 100%)'];
function torn(l, d, x, y, w, h) {
  const b = el(l, x, y, w, h);
  b._parts = CUTS.map((c, i) => {
    const s = el(b, 0, 0, w, h), off = [[-5, -4], [5, -3], [0, 6]][i], have = i < (d.pieces || 0);
    const paper = el(s, 0, 0, w, h); paper.style.cssText += `clip-path:${c};background:${have ? '#fffaf0' : 'rgba(150,100,50,.13)'}`;
    if (have) { const i2 = pic(paper, 'p_' + d.id, 8, 6, w - 16, h - 12); i2.style.opacity = 1; }
    else text(s, '?', [0, w * .52, w * .33][i], [h * .2, h * .16, h * .68][i], w * .34, 22, 't', 'color:#c49a66;');
    if (have) s.style.filter = 'drop-shadow(0 2px 2px rgba(90,44,18,.45))';
    move(s, off[0], off[1], 1, [-3, 3, 1][i]);
    return s;
  });
  return { box: b, boil() {} };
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
function choose(id, done) { // vira o livro até a página pedida
  if (busy || id === chosen) { if (!busy && done) done(); return; }
  const list = spread(), dir = list.indexOf(id) >= list.indexOf(chosen) ? 1 : -1;
  if (mode === 'items') show('dishes');
  chosen = id;
  if (tab === 'desafios' && mode === 'wall') ch = id.slice(1);
  seen(id);
  mark();
  const at = cells().indexOf(id), page = Math.floor(at / (COLS * ROWS));
  if (at >= 0 && page !== cardPage) toPage(page);
  turn(id, dir, done);
}
function step(dir) {
  if (busy) return;
  if (mode === 'items' && tab === 'dicas') return shake(book);
  const list = spread(), i = list.indexOf(chosen) + dir;
  if (i >= 0 && i < list.length) return choose(list[i]);
  shake(book);
}
function open(id, dish) { // entra num desafio: a caixa vira os pratos dele e o livro abre na capa (ou no prato)
  if (busy) return;
  ch = id; const to = dish || '#' + id, same = to === chosen;
  chosen = to; show('dishes');
  if (same) return refresh();
  turn(to, 1);
}
// As três fitas do livro: o que já criei, os desafios e as dicas.
const TABS = ['pratos', 'desafios', 'dicas'];
function goTab(to, id, done) {
  if (busy) return;
  if (to === tab && mode === 'wall' && !id) return pop(fitas[to].face, 1.1);
  if (mode === 'wall') last[tab] = chosen;
  const dir = TABS.indexOf(to) >= TABS.indexOf(tab) ? 1 : -1;
  tab = to; chosen = id || last[to];
  if (to === 'desafios') { if (chosen[0] !== '#') chosen = '#' + ch; ch = chosen.slice(1); }
  fitas[to].fresh = false;
  show('wall'); seen(chosen);
  turn(chosen, dir, done);
}
function seen(id) { const d = D[id], t = id[0] === '@' ? TIP[id.slice(1)] : null, x = d && d.known ? d : t; if (x && x.fresh) { x.fresh = 0; const f = faces[id]; if (f && f.bloom) { f.bloom.remove(); f.bloom = null; } } }
function bloom(to) { fitas[to].fresh = true; placeFitas(); pop(fitas[to].face, 1.2); }
function wall() { // volta para o alto da parte em que a pessoa está
  if (busy) return;
  if (mode === 'wall') return tab === 'pratos' ? pop(fitas.pratos.face, 1.1) : goTab('pratos');
  if (tab === 'dicas') { const t = TIPS.find(x => x.dish.id === chosen); chosen = '@' + t.id; show('wall'); return turn(chosen, -1); }
  const same = chosen === '#' + ch;
  chosen = '#' + ch; show('wall');
  if (same) refresh(); else turn(chosen, -1);
}
function pantry(d) { if (busy) return; show('items'); setRight(d); }
function solve(t) { if (busy) return; chosen = t.dish.id; show('items'); turn(chosen, 1); } // da cartinha para o prato
function stampTip(d) { // o prato descoberto volta para a cartinha, que ganha o carimbo
  const t = TIPS.find(x => x.dish === d); chosen = '@' + t.id;
  turn(chosen, -1, () => { const s = view.stamp, to = center(s); s.style.opacity = 0; busy = true; run(340, p => { s.style.opacity = Math.min(1, p * 3); s.style.transform = `scale(${lerp(3, 1, p)}) rotate(-12deg)`; }, E.in, 120, () => { shake(book); sparkle(...to, 12, 60); busy = false; repaint(); pop(faces[chosen].c, 1.14); }); });
}
function next(d) { // o próximo mistério do mesmo desafio
  const list = CH[ch].dishes, i = list.indexOf(d), rest = list.slice(i + 1).concat(list.slice(0, i + 1)).filter(x => !x.known && !closed(x));
  if (rest.length) choose((rest.find(x => x.items.every(k => ING[k][1] > 0)) || rest[0]).id); else wall();
}
function show(to) { // troca o que está na caixa
  const list = to === mode;
  mode = to; gridSize();
  cardPage = Math.max(0, Math.floor(cells().indexOf(chosen) / (COLS * ROWS)));
  placeFitas(true);
  gridX = -cardPage * 344; grid.style.transform = `translateX(${gridX}px)`;
  buildHead(); buildGrid();
  if (!list || to !== 'items') cascade();
}
function cascade(wait = 0) {
  let k = 0;
  for (const f of Object.values(faces)) if (Math.floor(f.i / (COLS * ROWS)) === cardPage) { const c = f.c, w = wait + (k++) * 16; c.style.opacity = 0; run(260, p => { c.style.opacity = Math.min(1, p * 2); c.style.transform = `translateY(${(1 - p) * 16}px) scale(${.8 + .2 * p})`; }, E.back, w + 1); }
}
function refresh() { const v = {}; view = v; fill(pageL, pageR, chosen, v); }
function setRight(d) { const v = view; v.r.innerHTML = ''; v.go = v.tip = v.icons = null; right(v.r, d, v); }
function repaint() { buildGrid(); grid.style.transform = `translateX(${gridX}px)`; }

// --- Caixa ---------------------------------------------------------------------------------------------------------------
function buildBox(cx) {
  box = el(stage, cx - 178, boxY, 356, BOX_H + 14);
  pic(box, 'box', 0, 0, 356, BOX_H + 14, 'fill');
  head = el(box, 0, 8, 356, 56);
  const holder = el(box, 9, 66, 338, AREA + 4); holder.style.overflow = 'hidden';
  grid = el(holder, 0, 0, 338, 230);
  dots = el(box, 0, BOX_H - 24, 356, 16);
  gridSize(); buildHead(); buildGrid();
  dragPages(holder);
}
// As fitas saem de baixo do livro. A da parte aberta fica mais comprida; dentro de um desafio elas se recolhem.
function buildFitas(cx) {
  const layer = el(stage, cx - 178, boxY - 13, 356, 0);
  [['pratos', 'Pratos', 'c_papinha', 29], ['desafios', 'Desafios', 's_medalha', 27], ['dicas', 'Dicas', 'env', 31]].forEach(([id, name, icon, px], i) => {
    const slide = el(layer, 7 + i * 115.5, 0, 111, 64), face = tap(el(slide, 0, 0, 111, 64), () => goTab(id)), cloth = el(face, 0, 0, 111, 64);
    cloth.style.transformOrigin = '50% 0';
    pic(cloth, 'fita_' + id, 0, 0, 111, 64, 'fill');
    const w = px + 4 + name.length * 8.3, x = (111 - w) / 2;
    pic(cloth, icon, x, 19 + (29 - px) / 2, px, px); text(cloth, name, x + px + 4, 25, w - px, 15.5, 't out', 'text-align:left;');
    const old = fitas[id] || {};
    fitas[id] = { slide, face, cloth, i, y: -70, fresh: old.fresh };
  });
  placeFitas();
}
function placeFitas(soft) {
  for (const id in fitas) {
    const f = fitas[id], on = id === tab, to = mode === 'wall' ? on ? 0 : -7 : -72, from = f.y;
    f.y = to; f.cloth.style.filter = on ? '' : 'brightness(.8) saturate(.9)';
    if (soft && from !== to) run(320, p => { f.slide.style.transform = `translateY(${lerp(from, to, p)}px)`; }, E.back, f.i * 40 + 1); else f.slide.style.transform = `translateY(${to}px)`;
    if (f.fresh && !on && !f.bloom) f.bloom = pic(f.cloth, 'bloom', 84, 4, 27, 27);
    if ((!f.fresh || on) && f.bloom) { f.bloom.remove(); f.bloom = null; }
  }
}
function buildHead() {
  head.innerHTML = '';
  const c = CH[ch];
  if (mode === 'wall') return;
  const back = tap(el(head, 8, 2, 52, 52), () => { if (busy) return; if (mode === 'items' && tab === 'desafios') { show('dishes'); setRight(D[chosen]); } else wall(); });
  pic(back, 'tab', 3, 2, 46, 46);
  el(back, 14, 13, 24, 24, '', '<svg width="24" height="24" viewBox="0 0 24 24" style="left:0;top:0"><path d="M15 4 L7 12 L15 20" fill="none" stroke="#6a3214" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/></svg>');
  if (mode === 'items') { head._t = text(head, 'O que tem nele?', 58, 16, 240, 20, 't out'); return; }
  head._t = text(head, c.name, 58, 15, 240, 22, 't out');
  head._n = text(head, `${have(c)}/${c.total}`, 290, 17, 58, 17, 't out');
}
function buildGrid() {
  grid.innerHTML = ''; faces = {};
  const per = COLS * ROWS, gap = COLS === 5 ? 4.6 : 4.6;
  cells().forEach((id, i) => {
    if (!id) return;
    const page = Math.floor(i / per), c = i % COLS, r = Math.floor((i % per) / COLS);
    faces[id] = face(id, i, page * 344 + 4 + c * (CW + gap), 3 + r * (CH_ + 5));
  });
  mark(); drawDots();
}
function face(id, i, x, y) {
  const c = tap(el(grid, x, y, CW, CH_), () => id[0] === '=' ? pick(id.slice(1)) : id[0] === '#' ? open(id.slice(1)) : id[0] === '~' ? missing(id.slice(1)) : choose(id)), f = { c, i }, tall = CH_ > 80, mid = CW / 2;
  f.paper = el(c, 1, 1, CW - 2, CH_ - 4, 'card');
  if (id[0] === '#') { // um desafio
    const k = CH[id.slice(1)];
    f.base = k.done ? 'card gold' : 'card';
    f.art = new Drawing(c, cover(k), mid - 29, 7, 58, 50, k.done ? 1 : part(k)); f.wiggle = k.done ? null : f.art.pencil;
    text(c, k.name, 0, 60, CW, 14.5);
    text(c, k.done ? 'Fechado!' : `${have(k)} de ${k.total}`, 0, 79, CW, 13, 't', `color:${k.done ? '#4c7d17' : '#a3703f'};`);
    if (k.done) f.medal = pic(c, 's_medalha', CW - 35, 2, 32, 32);
    return f;
  }
  if (id[0] === '=') { // um ingrediente
    const item = id.slice(1), d = D[chosen], n = ING[item][1], no = d.tried.includes(item), used = (view.slots || []).some(s => s._item === item);
    pic(c, (n ? 'i_' : 'k_') + item, mid - 21, 5, 42, 36).style.opacity = no ? .3 : n ? 1 : .55;
    text(c, no ? 'não é' : n ? n : 'falta', 0, 45, CW, 13.5, 't', `color:${no || !n ? '#c23b22' : '#8a4f24'};`);
    if (used) f.base = 'card on';
    return f;
  }
  if (id[0] === '~') { // os que ainda faltam deste tipo
    const k = CH[id.slice(1)], n = k.total - have(k);
    f.paper.style.opacity = .8;
    pic(c, 'u_' + k.id, mid - 28, 8, 56, 42); text(c, n === 1 ? 'Falta 1' : `Faltam ${n}`, 0, 58, CW, 14, 't', 'color:#a3703f;');
    return f;
  }
  if (id[0] === '@') { // uma cartinha
    const t = TIP[id.slice(1)], day = t.id === 'hoje';
    f.base = day && t.state !== 'done' ? 'card gold' : 'card';
    if (t.state === 'closed') f.wiggle = pic(c, 'env', mid - 36, 13, 72, 54);
    else if (t.state === 'open') f.wiggle = new Drawing(c, names(t.dish), mid - 36, 8, 72, 60, 0, wetOf(t.dish)).pencil;
    else { pic(c, 'd_' + t.dish.id, mid - 36, 8, 72, 60); pic(c, 'stamp', CW - 41, 36, 36, 36).style.transform = 'rotate(-12deg)'; }
    portrait(c, t.who, 4, 4, 36);
    text(c, day ? 'Dica de hoje' : WHO[t.who], 0, 78, CW, 14.5);
    if (t.fresh) f.bloom = pic(c, 'bloom', CW - 28, 2, 27, 27);
    return f;
  }
  if (id === '+') { pic(c, 't_invent', mid - 26, tall ? 14 : 4, 52, 46); text(c, 'Invente!', 0, tall ? 68 : 46, CW, tall ? 14 : 12.5); return f; }
  const d = D[id];
  if (closed(d)) {
    f.art = pic(c, 'note_page', mid - 18, 4, 36, 42).style.opacity = .8;
    text(c, '?', 0, 13, CW, 20); text(c, CH[d.secret].name, 0, 49, CW, 11.5, 't', 'color:#8a4f24;');
  } else if (d.known && mode === 'wall') { // na minha coleção: o prato grande e o nome; três estrelas = cartão dourado
    f.base = d.stars === 3 ? 'card gold' : 'card';
    pic(c, 'd_' + id, mid - 35, 4, 70, 50);
    text(c, shortName(d), 5, 56, CW - 10, 13, 't w', 'height:27px;display:flex;align-items:center;justify-content:center;line-height:1.02;');
    if (d.fresh) f.bloom = pic(c, 'bloom', CW - 28, 2, 27, 27);
  } else if (d.known) {
    pic(c, 'd_' + id, mid - (tall ? 32 : 28), 5, tall ? 64 : 56, tall ? 50 : 43);
    if (tall) text(c, shortName(d), 4, 56, CW - 8, CW > 90 ? 13 : 12, 't w', 'height:26px;display:flex;align-items:center;justify-content:center;line-height:1.02;');
    for (let k = 0; k < 3; k++) { const s = pic(c, 'star', mid - 19.5 + k * 13.5, tall ? 84 : 49, 12, 12); if (k >= d.stars) s.style.cssText += 'filter:grayscale(1) brightness(1.25);opacity:.4'; }
  } else {
    const a = new Drawing(c, names(d), mid - (tall ? 38 : 32), tall ? 18 : 6, tall ? 76 : 64, tall ? 62 : 52, 0, wetOf(d)); f.wiggle = a.pencil;
  }
  return f;
}
function portrait(parent, who, x, y, px) { const n = el(parent, x, y, px, px); n.style.cssText += `border-radius:50%;border:2.5px solid #6a3214;overflow:hidden;background:#ffe2a6;box-shadow:0 0 0 1.5px #fff6e2`; pic(n, 'face_' + who, 0, 0, px - 5, px - 5, 'cover'); return n; }
function missing(k) { if (busy) return; goTab('desafios', '#' + k, () => open(k)); }
// na caixa o tipo já está claro, então o cartão diz só o resto do nome
function shortName(d) { const n = d.name.replace(/^(Papinha|Petisco|Sopinha|Biscoito|Mingau) (de |do |da )?/, ''); return n[0].toUpperCase() + n.slice(1); }
function mark() { const pick = mode === 'dishes' || (mode === 'wall' && tab !== 'desafios'); for (const id in faces) faces[id].paper.className = (faces[id].base || 'card') + (id === chosen && pick ? ' on' : ''); }
const pages = () => Math.ceil(cells().length / (COLS * ROWS));
function drawDots() {
  dots.innerHTML = '';
  if (tab === 'pratos' && mode === 'wall') return drawKinds();
  const n = pages(); if (n < 2) return;
  for (let i = 0; i < n; i++) { const on = i === cardPage, d = el(dots, 178 - n * 12 + i * 24 + (on ? 0 : 5), 3, on ? 24 : 11, 11); d.style.cssText += `border-radius:6px;border:2px solid #4a200a;background:${on ? '#ffd84f' : '#4a200a'}`; }
}
// Embaixo dos meus pratos, os cinco tipos: o da página aberta mostra o nome. Tocar pula para ele.
function drawKinds() {
  const now = kindAt(cardPage), wide = 132, w = 42, x0 = 178 - (wide + 4 * w + 4 * 5) / 2;
  let x = x0;
  KINDS.forEach(k => {
    const on = k === now, b = tap(el(dots, x, -27, on ? wide : w, 42), () => { const i = cells().findIndex(id => id && (id === '~' + k || (D[id] && D[id].type === k))); toPage(Math.floor(i / 6)); });
    el(b, 0, 0, on ? wide : w, 40, on ? 'kind on' : 'kind'); pic(b, 'c_' + k, on ? 7 : 5, on ? 5 : 6, 32, 29);
    if (on) { text(b, CH[k].name, 42, 12, 82, 15.5, 't', 'text-align:left;'); run(240, p => { b.style.transform = `scale(${.9 + .1 * p})`; }, E.back); }
    x += (on ? wide : w) + 5;
  });
}
function toPage(p) { cardPage = clamp(p, 0, pages() - 1); const a = gridX, b = -cardPage * 344; run(300, q => { gridX = lerp(a, b, q); grid.style.transform = `translateX(${gridX}px)`; }); drawDots(); }

// --- Barra ------------------------------------------------------------------------------------------------------------------
function buildBar(cx) {
  bar = el(stage, 0, H - 78, W, 112);
  pic(bar, 'bar', 0, 0, W, 112, 'fill');
  const list = [['t_cook', 'Cozinhar', () => leave('cook')], ['t_invent', 'Inventar', () => leave('invent')], ['t_book', 'Livro', () => wall()], ['t_skill', 'Habilidades', () => pop(tabFaces.Habilidades)], ['t_out', 'Sair', () => pop(tabFaces.Sair)]];
  list.forEach(([icon, name, fn], i) => {
    const b = tap(el(bar, cx + (i - 2) * 70.4 - 35, 3, 70, 74), fn), on = name === 'Livro';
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
function say(s) {
  if (say.n) { say.n.remove(); cut(say.t); }
  const n = say.n = el(over, W / 2 - 120, boxY - 24, 240, 36, '', `<div class="t" style="position:static;font-size:15px;color:#5a2c12">${s}</div>`);
  n.style.cssText += 'background:#fff7e8;border:3px solid #6a3214;border-radius:18px;display:flex;align-items:center;justify-content:center;box-shadow:0 3px 6px rgba(50,18,2,.4)';
  say.t = run(1700, p => { n.style.opacity = Math.min(1, p * 12, (1 - p) * 8); n.style.transform = `translateY(${Math.max(0, 1 - p * 9) * 14}px)`; }, E.lin, 0, () => { n.remove(); say.n = null; });
}

function ribbon([x, y]) {
  const n = el(fx, x - 76, y - 92, 152, 44);
  pic(n, 'ribbon', 0, 0, 152, 44, 'fill');
  text(n, 'Prato novo!', 0, 9, 152, 17, 't', 'color:#fff;-webkit-text-stroke:3.4px #8a1f12;paint-order:stroke fill;');
  run(2100, p => { const a = Math.min(1, p * 9); n.style.transform = `scale(${E.back(a)}) rotate(${Math.sin(p * 12) * 2}deg)`; n.style.opacity = Math.min(1, (1 - p) * 9); }, E.lin, 0, () => n.remove());
}

// --- Descobrir ---------------------------------------------------------------------------------------------------------------
function pick(item) { // da caixa para o primeiro lugar vazio
  if (busy) return;
  const d = D[chosen], v = view, card = faces['=' + item].c;
  if (sure(d).includes(item)) return shake(card);
  if (d.picks.includes(item)) { d.picks = d.picks.filter(x => x !== item); setRight(d); return repaint(); }
  if (ING[item][1] < 1) { shake(card); d.say = null; if (v.tip || v.go) { const old = v.go || v.tip; old.remove(); v.tip = null; v.go = button(v.r, 'way', 'Ir ' + ING[item][2], 1, v.h - 49, PAGE.w - 2, 46, () => fetch(item, true), null, 15); } return; }
  const slot = v.slots.find(s => !s._item);
  if (!slot) return shake(v.r);
  busy = true;
  fly('i_' + item, center(card), center(slot), 46, 300, 0, () => { d.picks.push(item); d.say = null; busy = false; setRight(d); repaint(); const s = v.slots.find(x => x._item === item); pop(s, 1.1, 260); }, 40);
}
function pour(d, items) { // os ingredientes vão das linhas para o desenho
  const v = view, to = center(v.art.box);
  if (v.go) run(160, p => { if (v.go) v.go.style.opacity = 1 - p; });
  items.forEach((item, i) => {
    ING[item][1]--;
    const s = v.slots.find(b => b._item === item), from = center(s._icon);
    after(80 + i * 130, () => { s._icon.style.opacity = .15; });
    fly('i_' + item, from, to, 44, 440, 80 + i * 130, () => { pop(v.art.box, 1.1, 260); sparkle(to[0], to[1], 5, 34); });
  });
  return 80 + items.length * 130 + 380;
}
async function attempt(d) {
  if (busy) return;
  busy = true;
  const known = sure(d), items = known.concat(d.picks), right = items.filter(i => d.items.includes(i)), wrong = items.filter(i => !d.items.includes(i));
  const out = wrong.length ? outcome(d.type, items) : null;
  const url = out ? await compose(out.type, out.type === 'gororoba' ? [] : items.slice().sort((a, b) => Object.keys(ING).indexOf(a) - Object.keys(ING).indexOf(b))) : null;
  const wait = pour(d, items), v = view, to = center(v.art.box);
  if (!out) return after(wait, () => discover(d));
  // Errou: sai outro prato (nada se perde) e o desenho fica com a cor do que estava certo.
  after(wait, () => {
    const extra = out.dish && !out.dish.known && !out.dish.secret ? out.dish : null, news = right.filter(i => !known.includes(i));
    serve(url, out.name, to);
    if (extra) { extra.known = true; extra.stars = extra.made = extra.fresh = 1; TIPS.forEach(t => { if (t.dish === extra) t.state = 'done'; }); fitas.pratos.fresh = true; count(extra); }
    d.tried = d.tried.concat(wrong.filter(i => !d.tried.includes(i)));
    d.picks = [];
    d.say = news.length ? (news.length > 1 ? 'Dois certos!' : `${ING[news[0]][0]}: ${ING[news[0]][4] === 'a' ? 'certa' : 'certo'}!`) : 'Olhe de novo!';
    const end = () => { d.sure = d.sure.concat(news); busy = false; if (view !== v) return; setRight(d); repaint(); v.slots.slice(known.length, known.length + news.length).forEach(s => pop(s, 1.12)); if (v.tip) pop(v.tip, 1.2); if (extra) say('Achou outro: ' + extra.name + '!'); };
    after(1500, () => { let k = 0; const more = () => k < news.length ? v.art.brush(d.items.indexOf(news[k++]), 1, 700, more) : end(); more(); });
  });
}
function serve(url, name, [x, y]) { // o prato que saiu aparece, diz o nome e vai para o fogão
  const n = el(fx, x - 60, y - 70, 120, 120), l = text(n, name, -40, 104, 200, 14, 't w', 'line-height:1.1;color:#5a2c12;background:#fff7e8;border:2.5px solid #6a3214;border-radius:12px;padding:4px 8px;height:auto;width:auto;left:50%;transform:translateX(-50%);max-width:170px;');
  l.style.width = 'max-content';
  pic(n, url, 6, 0, 108, 100);
  const go = center(tabFaces.Cozinhar);
  run(420, p => { n.style.transform = `scale(${.3 + .7 * p})`; n.style.opacity = Math.min(1, p * 3); }, E.back);
  run(620, p => { n.style.transform = `translate(${(go[0] - x) * p}px,${(go[1] - y) * p - Math.sin(p * Math.PI) * 60}px) scale(${1 - .65 * p})`; l.style.opacity = 1 - p * 3; }, E.io, 1350, () => { n.remove(); badge(); });
  queued++;
}
function count(d) { // em que desafios o prato conta, e o que cada um passou a dar
  return Object.values(CH).filter(c => c.dishes.includes(d)).map(c => {
    const now = have(c), s = { c, was: now - 1, now, half: !c.gotHalf && now >= half(c), done: !c.done && now >= c.total };
    if (s.half) { c.gotHalf = true; s.tip = newTip(c); }
    if (s.done) { c.done = true; const x = secretOf(c); if (x) { x.open = true; c.fresh = x; } }
    return s;
  }).sort((a, b) => (b.done - a.done) || (b.half - a.half) || ((b.c.id === ch) - (a.c.id === ch))).slice(0, 3);
}
function discover(d) {
  const v = view, to = center(v.art.box);
  const rays = pic(null, 'rays', PAGE.w / 2 - 100, v.artY + v.art.box.offsetHeight / 2 - 100, 200, 200);
  pageL.insertBefore(rays, pageL.firstChild); rays.style.opacity = 0; v.rays = rays;
  if (v.clue) v.clue.remove();
  run(900, p => { rays.style.opacity = p * .9; });
  v.art.brush('all', 1, 1150, () => {
    d.known = true; d.stars = 1; d.made = 1; d.fresh = 1; queued++;
    TIPS.forEach(t => { if (t.dish === d) { t.state = 'done'; t.fresh = false; } });
    if (v.art.pencil) v.art.pencil.style.opacity = 0;
    run(520, p => { v.art.box.style.transform = `scale(${.86 + .14 * p})`; }, E.spring);
    sparkle(to[0], to[1], 18, 105);
    ribbon(to);
    v.name.textContent = d.name; v.name.style.color = ''; run(420, p => { v.name.style.transform = `scale(${p})`; }, E.back);
    v.stars.forEach((s, i) => { run(360, p => { s.style.opacity = i ? .38 * p : p; s.style.filter = i ? 'grayscale(1) brightness(1.25)' : ''; s.style.transform = `scale(${i ? 1 : lerp(2.4, 1, p)})`; }, E.back, 260 + i * 90); });
    if (!/biscoito|petisco/.test(d.type)) v.steam = steam(pageL, PAGE.w / 2, v.artY + 24);
    fly('d_' + d.id, to, center(tabFaces.Cozinhar), 54, 760, 900, badge, 120);
    show(tab === 'desafios' ? 'dishes' : 'wall'); colorCard(d); fitas.pratos.fresh = true; placeFitas(true);
    const score = count(d);
    after(1150, () => { run(130, p => { v.r.style.opacity = 1 - p; }, E.lin, 0, () => { v.r.innerHTML = ''; v.go = v.slots = null; fillScore(v.r, d, v, score); buildHead(); if (head._n) pop(head._n, 1.3); run(200, p => { v.r.style.opacity = p; }); }); });
  });
}
function colorCard(d) { const f = faces[d.id] || faces['@' + (TIPS.find(t => t.dish === d) || {}).id]; if (!f) return; f.c.style.zIndex = 3; run(620, p => { f.c.style.transform = `scale(${lerp(1.35, 1, p)})`; }, E.spring, 300); after(300, () => sparkle(...center(f.c), 8, 46)); }
function medal(c) { // fechou: volta para a capa, e a medalha cai em cima do desenho
  if (busy) return;
  goTab('desafios', '#' + c.id, () => {
    const v = view; busy = true;
    v.go.style.opacity = 0; v.prize.style.opacity = 0;
    const [x, y] = center(v.medal);
    run(420, p => { v.medal.style.transform = `scale(${lerp(3.4, 1, p)}) rotate(${(1 - p) * -40}deg)`; v.medal.style.opacity = Math.min(1, p * 3); }, E.in, 0, () => {
      sparkle(x, y, 22, 120); pop(v.art.box, 1.12); shake(book);
      const f = faces[chosen]; if (f) { pop(f.c, 1.18); sparkle(...center(f.c), 10, 60); }
    });
    v.medal.style.opacity = 0;
    after(900, () => run(420, p => { v.prize.style.opacity = Math.min(1, p * 2); v.prize.style.transform = `scale(${p})`; }, E.back));
    after(1400, () => { busy = false; run(260, p => { v.go.style.opacity = p; }); });
  });
}
function reveal(d) { // a receita secreta que se ganha: os três pedaços se juntam e viram um desenho a lápis
  if (busy) return;
  d.open = false; d.pieces = 3; tab = 'desafios'; ch = 'secreta'; chosen = d.id; show('dishes');
  turn(d.id, 1, () => {
    busy = true;
    const v = view, parts = v.art.box._parts, [x, y] = center(v.art.box);
    v.r.style.opacity = 0;
    parts.forEach((s, i) => { const a = [[-60, -50, -30], [70, -40, 34], [0, 80, 14]][i]; run(640, p => { move(s, lerp(a[0], 0, p), lerp(a[1], 0, p), 1, lerp(a[2], 0, p)); s.style.opacity = Math.min(1, p * 2); }, E.back, i * 170 + 1); });
    after(1080, () => { d.open = true; sparkle(x, y, 18, 100); refresh(); repaint(); pop(view.art.box, 1.15); run(260, p => { view.r.style.opacity = p; }); busy = false; });
  });
}

// --- Cozinhar o que já conhece --------------------------------------------------------------------------------------------------
function cook(d) {
  if (busy) return; busy = true; queued++; d.made++; view.tag.textContent = made(d); pop(view.tag, 1.2);
  const from = center(view.art.box);
  d.items.forEach(i => { ING[i][1]--; });
  pop(view.art.box, 1.12, 300);
  fly('d_' + d.id, from, center(tabFaces.Cozinhar), 60, 700, 80, badge, 120);
  after(500, () => { busy = false; setRight(d); say('Foi para o fogão!'); });
}
function together(d) { // no jogo abre o Cozinhar junto; aqui mostra só o resultado: as três estrelas
  if (busy) return; busy = true;
  say('No jogo: Cozinhar junto');
  const was = d.stars; d.stars = 3;
  for (let i = was; i < 3; i++) { const s = view.stars[i]; after(300 + (i - was) * 260, () => { s.style.filter = ''; sparkle(...center(s), 6, 30); run(380, p => { s.style.opacity = 1; s.style.transform = `scale(${lerp(2.4, 1, p)})`; }, E.back); }); }
  after(1100, () => { busy = false; repaint(); });
}
function fetch(item, inBox) { // no jogo leva ao lugar; aqui o ingrediente chega na hora
  if (busy) return; busy = true;
  say('No jogo: leva ' + ING[item][2]);
  const to = inBox ? center(faces['=' + item].c) : center(view.rows[item]._icon);
  for (let i = 0; i < 3; i++) fly('i_' + item, [W + 20, to[1] - 40 + i * 30], to, 40, 520, i * 110, i === 2 ? () => { ING[item][1] += 3; busy = false; repaint(); setRight(D[chosen]); } : null, 50);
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
  run(460, p => { box.style.transform = `translateY(${(1 - p) * 90}px)`; }, E.back);
  run(520, p => { book.style.transform = `translateY(${(1 - p) * 70}px) scale(${.86 + .14 * p})`; book.style.opacity = Math.min(1, p * 2.5); }, E.back, 60);
  cascade(200);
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
