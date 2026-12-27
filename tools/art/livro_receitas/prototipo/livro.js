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
let last = null;
function tick(t) { // um quadro atrasado nunca faz a animação pular: o relógio anda no máximo 50 ms por quadro
  now += last === null ? 0 : Math.min(50, t - last); last = t;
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
  let n;
  if (!ART[name] && D[name.slice(2)]) n = compose(D[name.slice(2)]);
  else { n = new Image(); n.src = ART[name] || name; n.draggable = false; }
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
  b.style.willChange = 'transform';
  return tap(b, fn);
}
function center(n) { const r = n.getBoundingClientRect(), s = stage.getBoundingClientRect(); return [(r.left + r.width / 2 - s.left) / zoom, (r.top + r.height / 2 - s.top) / zoom, r.width / zoom]; }

// --- Dados ---------------------------------------------------------------------------------------------------------
const ING = { // nome, quantos tem, aonde ir buscar
  cenoura: ['Cenoura', 12, 'à horta'], batata: ['Batata', 9, 'à horta'], abobora: ['Abóbora', 4, 'à horta'], abobrinha: ['Abobrinha', 3, 'à horta'],
  batata_doce: ['Batata-doce', 2, 'à horta'], aveia: ['Aveia', 9, 'à banca'], milho: ['Milho', 5, 'à horta'], arroz: ['Arroz', 4, 'à banca'],
  ovo: ['Ovo', 5, 'ao galinheiro'], peixe: ['Peixe', 3, 'à lagoa'], peixe_grande: ['Peixe grande', 1, 'à lagoa'], maca: ['Maçã', 7, 'ao pomar'],
  banana: ['Banana', 0, 'ao pomar'], melancia: ['Melancia', 2, 'à horta'], leite: ['Leite', 2, 'ao curral'],
};
const KINDS = ['papinha', 'petisco', 'sopinha', 'biscoito', 'mingau'], KIND = { papinha: 'Papinha', petisco: 'Petisco', sopinha: 'Sopinha', biscoito: 'Biscoito', mingau: 'Mingau' };
const TASTE = { favorite: 'É o favorito!', liked: 'O Tiro adorou!', odd: 'Achou estranho', grimace: 'Fez careta!' };
const TOLD = { papinha_cenoura_batata: 'favorite', biscoito_de_aveia: 'favorite', palitinho_da_horta: 'odd', bolinho_peixe: 'odd', biscoito_de_arroz: 'grimace' };
let D = {}, all = [], full = false;
const plain = d => !d.secret && !d.mine;
const withItem = (...items) => d => plain(d) && d.items.some(i => items.includes(i));
const ofType = t => d => plain(d) && d.type === t;
// As coleções: um prato conta em todas as que servem para ele. Elas são só das receitas do livro, então nunca crescem.
const C = {}, SETS = [
  ['papinha', 'Papinhas', ofType('papinha')], ['petisco', 'Petiscos', ofType('petisco')], ['sopinha', 'Sopinhas', ofType('sopinha')], ['biscoito', 'Biscoitos', ofType('biscoito')],
  ['mingau', 'Mingaus', ofType('mingau')], ['cenoura', 'Cenoura', withItem('cenoura'), 'cenoura'], ['abobora', 'Abóbora', withItem('abobora'), 'abobora'], ['ovo', 'Ovo', withItem('ovo'), 'ovo'],
  ['peixe', 'Peixe', withItem('peixe', 'peixe_grande')], ['frutas', 'Frutas', withItem('maca', 'banana', 'melancia')], ['invencao', 'Invenções', d => d.mine], ['secreta', 'Secretas', d => d.secret],
];
// Todas as combinações que o jogo aceita. Repetir um ingrediente dá o mesmo prato no livro.
function everyDish() {
  const out = [], cat = RULES.category;
  for (const type of KINDS) {
    const t = RULES.types[type], fits = r => i => r.any || r.category === cat[i] || r.ingredient === i, pool = PARTS.order.filter(i => t.allow.some(r => fits(r)(i))), seen = new Set();
    const walk = (from, list) => {
      if (list.length >= t.min && t.need.every(r => list.filter(fits(r)).length >= r.min)) {
        const items = [...new Set(list)], key = items.join('+');
        if (!seen.has(key)) { seen.add(key); out.push({ type, items }); }
      }
      if (list.length < t.max) for (let i = from; i < pool.length; i++) if (pool[i] !== 'leite' || !list.includes('leite')) walk(i, [...list, pool[i]]);
    };
    walk(0, []);
  }
  return out;
}
const lower = i => ING[i][0].toLowerCase();
function load(everything) { // o livro de hoje, ou o livro com tudo o que dá para cozinhar
  full = everything; D = {};
  CATALOG.forEach(d => { D[d.id] = { ...d }; });
  if (full) {
    const key = d => d.type + ':' + d.items.join('+'), own = new Set(CATALOG.map(key));
    Object.values(D).forEach((d, i) => { d.known = true; d.stars = d.stars || 1 + i % 3; });
    everyDish().filter(d => !own.has(key(d))).forEach((d, i) => {
      const w = d.items.map(lower), id = 'x_' + d.type + '_' + d.items.join('_');
      D[id] = { ...d, id, name: `${KIND[d.type]} de ${w.length > 1 ? w.slice(0, -1).join(', ') + ' e ' + w[w.length - 1] : w[0]}`, stars: 1 + (i * 7 + 2) % 3, known: true, mine: true, auto: true, taste: i % 11 === 3 ? 'odd' : 'liked' };
    });
  }
  all = Object.values(D);
  for (const d of all) { d.taste = d.taste || TOLD[d.id] || 'liked'; d.made = [0, 1, 3, 7][d.stars]; }
  if (!full) D.mingau_aveia_banana.fresh = true;
  SETS.forEach(([id, name, fits, item]) => { const c = C[id] = { id, name, item, dishes: all.filter(fits) }; c.total = id === 'invencao' ? 10 : c.dishes.length; });
}
load(false);
const have = c => c.dishes.filter(d => d.known).length, part = c => clamp(have(c) / c.total, 0, 1), done = c => have(c) >= c.total;
const closed = d => d.secret && !d.open && !d.known; // receita secreta ainda rasgada

// --- O prato montado por peças -----------------------------------------------------------------------------------------
// A mesma conta de compose() em pratos.py: a tigela tem sempre a mesma largura e fica apoiada na mesma linha.
const partBank = {}, dishBank = new Map();
function compose(d) {
  let c = dishBank.get(d.id);
  if (!c) { c = draw(d.type, d.items); dishBank.set(d.id, c); if (dishBank.size > 90) dishBank.delete(dishBank.keys().next().value); }
  const n = document.createElement('canvas'); n.width = c.width; n.height = c.height; n.getContext('2d').drawImage(c, 0, 0);
  return n;
}
function draw(type, items) {
  const [fw, fh] = PARTS.frame, wet = PARTS.wet_types.includes(type), base = partBank['base_' + type], mask = partBank['mask_' + type], y0 = fh - base.height;
  let sum = 0, rgb = [0, 0, 0];
  for (const i of items) { const p = PARTS.ingredients[i]; sum += p.weight; rgb = rgb.map((v, k) => v + p.color[k] * p.weight); }
  rgb = rgb.map(v => v / sum);
  if (PARTS.baked.types.includes(type)) rgb = rgb.map((v, k) => lerp(v, PARTS.baked.color[k], PARTS.baked.mix));
  const c = document.createElement('canvas'), x = c.getContext('2d'); c.width = fw; c.height = fh;
  x.drawImage(mask, 0, y0); x.globalCompositeOperation = 'source-in'; x.fillStyle = `rgb(${rgb.map(Math.round)})`; x.fillRect(0, 0, fw, fh); x.globalCompositeOperation = 'source-over';
  x.drawImage(base, 0, y0);
  const [l, t, r, b] = PARTS.food_rects[type], spots = PARTS.spots[wet ? 'wet' : 'dry'][items.length];
  items.forEach((i, k) => {
    const p = partBank[`ing_${i}_${wet ? 'wet' : 'dry'}`], [sx, sy, sw] = spots[k], s = sw * (PARTS.bigger[i] || 1) * (r - l) / Math.max(p.width, p.height * PARTS.tall), w = p.width * s, h = p.height * s;
    x.imageSmoothingQuality = 'high'; x.drawImage(p, l + sx * (r - l) - w / 2, y0 + t + sy * (b - t) - h + (wet ? h * PARTS.sink : 0), w, h);
  });
  return c;
}

// --- Lápis que ganha cor ---------------------------------------------------------------------------------------------
const loaded = {};
function image(name) { return loaded[name] || (loaded[name] = new Promise(ok => { const i = new Image(); i.onload = () => ok(i); i.src = ART[name]; })); }
const pixelBank = new Map();
function pixels(img) { if (!pixelBank.has(img)) pixelBank.set(img, readPixels(img)); return pixelBank.get(img); }
function readPixels(img) { const c = document.createElement('canvas'); c.width = img.width; c.height = img.height; const x = c.getContext('2d', { willReadFrequently: true }); x.drawImage(img, 0, 0); return x.getImageData(0, 0, c.width, c.height); }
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
  sway(deg) { this.box.style.rotate = deg.toFixed(3) + 'deg'; } // o desenho inteiro balança junto, traço e tinta
}
const names = d => ['d_' + d.id, 'p_' + d.id, 'm_' + d.id];
const cover = c => ['c_' + c.id, 'u_' + c.id];
// Numa coleção de um ingrediente, ele já aparece pintado nos pratos que faltam.
const wetOf = d => d.items.map(i => (C[place.col] || {}).item === i ? 1 : 0);

// --- Onde o livro está aberto --------------------------------------------------------------------------------------------
// col: a coleção aberta (null = todos os meus pratos). at: a folha dupla. dish: o prato aberto, ou null.
let place = { col: null, at: 0, dish: null };
// O que a pessoa escolheu para achar um prato: um tipo e até três ingredientes.
let find = null;
const fitsFind = (d, f = find) => d.known && (!f.type || d.type === f.type) && f.items.every(i => d.items.includes(i));
const finding = () => find && (find.type || find.items.length);
const ordered = c => c.dishes.filter(d => d.known).concat(c.dishes.filter(d => !d.known));
// As páginas de cada lugar. Os meus pratos têm um capítulo por tipo, com as invenções e as secretas no fim; a coleção mostra os feitos e os que faltam.
function pagesOf(col) {
  const out = [], size = ROWS * 2, cut = (list, title) => { for (let i = 0; i < list.length; i += size) out.push({ title: i && out.length % 2 ? null : title, list: list.slice(i, i + size) }); };
  // Numa folha dupla de um assunto só, as fileiras atravessam as duas páginas: com poucos pratos, nenhuma página fica vazia.
  const both = (list, title, right) => { for (let i = 0; i < list.length; i += size * 2) { const some = list.slice(i, i + size * 2); out.push({ title, list: some.filter((d, k) => k % 4 < 2) }, { ...right, list: some.filter((d, k) => k % 4 > 1) }); } };
  if (col === 'find') { both(all.filter(d => fitsFind(d)), find.type ? C[find.type].name : 'Pratos', { items: find.items }); return out; }
  if (!col) {
    const mine = all.filter(d => d.known);
    if (mine.length > size * 4) both(LATEST.map(k => mine[k % mine.length]).slice(0, size * 2), 'Últimos feitos', {}); // livro grande abre no que a pessoa acabou de fazer
    for (const k of KINDS) cut(mine.filter(d => d.type === k), C[k].name);
    return out;
  }
  const c = C[col];
  both(ordered(c).concat(col === 'invencao' && !done(c) ? ['+'] : []), c.name, { count: c });
  return out;
}
const LATEST = [31, 402, 5, 260, 118, 333, 77, 498, 12, 205, 540, 160];
const spreads = col => Math.ceil(pagesOf(col).length / 2);
const dishesOf = col => pagesOf(col).flatMap(p => p.list).filter(d => d !== '+');
const spreadOf = (col, d) => Math.max(0, Math.floor(pagesOf(col).findIndex(p => p.list.includes(d)) / 2));

// --- Montagem --------------------------------------------------------------------------------------------------------
let findBtn, tray, discs = {}, book, pageL, pageR, flipBox, box, mineBtn, fx, over, backBtn, prev, nextB, queued = 0, busy = false, view = {}, cards = {}, tabFaces = {}, boxY = 0, bookH = 0;
const BOX_H = 292;
let ROWS = 3; // três fileiras de dois por página; em tela muito baixa, duas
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
  buildBook(cx);
  buildBar(cx);
  fx = el(stage, 0, 0, W, H); fx.style.pointerEvents = 'none';
  over = el(stage, 0, 0, W, H); over.style.pointerEvents = 'none';
}

// --- Livro -----------------------------------------------------------------------------------------------------------
const PAGE = { w: 145, x0: 34, x1: 183, top: 41 };
function buildBook(cx) {
  const top = H > 740 ? 22 : 12;
  bookH = boxY - top + 8;
  book = el(stage, cx - 181, top, 362, bookH);
  el(book, 10, 16, 342, bookH - 24).style.cssText += 'border-radius:22px;box-shadow:0 8px 9px rgba(50,18,2,.5)';
  const slice = (n, y, h) => { pic(book, n, 0, y, 362, h, 'fill'); };
  slice('book_b', 69, bookH - 69 - 93); slice('book_a', 0, 70); slice('book_c', bookH - 94, 94);
  ROWS = bookH - 88 > 262 ? 3 : 2;
  pageL = el(book, PAGE.x0, PAGE.top, PAGE.w, bookH - 88);
  pageR = el(book, PAGE.x1, PAGE.top, PAGE.w, bookH - 88);
  flipBox = el(book, 0, 0, 362, bookH);
  flipBox.style.cssText += 'perspective:900px;pointer-events:none';
  prev = arrow(-1); nextB = arrow(1);
  backBtn = tap(el(book, 0, 8, 48, 48), () => openAt(place.col, spreadOf(place.col, place.dish)));
  pic(backBtn, 'tab', 1, 1, 46, 46); chevron(backBtn, 12, 12, -1);
  book._swipe = dir => step(dir);
  fill(pageL, pageR, view = {});
  arrows();
}
const chevron = (p, x, y, dir) => el(p, x, y, 24, 24, '', `<svg width="24" height="24" viewBox="0 0 24 24" style="left:0;top:0"><path d="${dir < 0 ? 'M15 4 L7 12 L15 20' : 'M9 4 L17 12 L9 20'}" fill="none" stroke="#6a3214" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/></svg>`);
function arrow(dir) { const b = tap(el(book, dir < 0 ? 2 : 314, bookH - 45, 46, 46), () => step(dir)); b.style.willChange = 'transform,opacity'; pic(b, 'tab', 3, 3, 40, 40); chevron(b, 11, 11, dir); return b; }
function arrows() { // só aparece a seta de quem tem para onde ir
  const list = place.dish ? dishesOf(place.col) : null, i = list ? list.indexOf(place.dish) : place.at, n = list ? list.length : spreads(place.col);
  [[prev, i > 0], [nextB, i < n - 1], [backBtn, !!place.dish]].forEach(([b, on]) => { if (b._on === on) return; b._on = on; b.style.pointerEvents = on ? 'auto' : 'none'; run(200, p => { b.style.opacity = on ? p : 1 - p; }); });
}
function fill(l, r, v) {
  l.innerHTML = ''; r.innerHTML = '';
  v.l = l; v.r = r; v.h = bookH - 88; v.live = []; v.cells = new Map();
  if (place.dish) { plate(l, place.dish, v); return right(r, place.dish, v); }
  const p = pagesOf(place.col);
  sheet(l, p[place.at * 2], v); sheet(r, p[place.at * 2 + 1], v);
}
// Uma página do livro: o título e os pratos desenhados direto no papel. Poucos pratos = desenhos maiores.
function sheet(page, p, v) {
  if (!p) { const s = Math.min(120, v.h * .5); pic(page, 't_book', (PAGE.w - s * .8) / 2, (v.h - s * .8) / 2, s * .8, s * .8).style.opacity = .16; return; }
  if (p.title) text(page, p.title, 0, 0, PAGE.w, 18.5, 't', 'color:#8a3f1a;');
  if (p.count) {
    const c = p.count, m = pic(page, 's_medalha', 14, -5, 32, 32); if (!done(c)) m.style.cssText += 'filter:grayscale(1) brightness(1.2);opacity:.4';
    v.count = text(page, `${have(c)} de ${c.total}`, 48, 1, 84, 17.5, 't', `text-align:left;color:${done(c) ? '#4c7d17' : '#a3703f'};`);
    v.medal = m;
  }
  if (p.items) p.items.forEach((i, k, l) => pic(page, 'i_' + i, PAGE.w / 2 - l.length * 15 + k * 30, -4, 28, 28));
  // O padrão do livro: todo prato no mesmo tamanho e na mesma grade, em qualquer página.
  const top = 25, h = Math.min(104, (v.h - top) / ROWS), w = PAGE.w / 2, y0 = top;
  p.list.forEach((d, i) => dishCell(page, d, (i % 2) * w, y0 + Math.floor(i / 2) * h, w, h, v));
}
const FOOT = 37;
function dishCell(page, d, x, y, w, h, v) {
  const a = h - FOOT - 3, aw = w - 4, b = el(page, x, y, w, h);
  const label = (s, css = '') => text(b, s, 0, a + 3, w, 12.2, 't w', `height:27px;display:flex;align-items:center;justify-content:center;line-height:1.05;${css}`);
  if (d === '+') { tap(b, () => leave()); keep(v, 'bob', pic(b, 't_invent', 2, 2, aw, a - 2)); label('Invente!', 'color:#a3703f;'); return; }
  v.cells.set(d, b); tap(b, () => openDish(d));
  if (closed(d)) { const f = Math.min(1, (a - 4) / 104), o = el(b, w / 2 - 60 * f, 3, 120, 100); o.style.cssText += `transform:scale(${f});transform-origin:0 0`; b._art = torn(o, d, 0, 0, 120, 100).box; label(d.pieces ? `${d.pieces} de 3` : 'Secreta', 'color:#a3703f;'); return; }
  if (!d.known) { const art = new Drawing(b, names(d), 2, 1, aw, a, 0, wetOf(d)); keep(v, 'boil', art); b._art = art.box; bits(b, d.items.map((i, k) => wetOf(d)[k] ? i : null).sort((p, q) => !p - !q), w / 2, a + 3); return; }
  if (d.stars === 3) pic(b, 'rays', w / 2 - a * .62, a / 2 - a * .62, a * 1.24, a * 1.24); // parado: girando, borrava o prato por cima dele
  b._art = pic(b, 'd_' + d.id, 2, 1, aw, a);
  if (!/biscoito|petisco/.test(d.type)) keep(v, 'steam', steam(b, w / 2, a * .28, .52));
  bits(b, d.items, w / 2, a + 3);
  for (let k = 0; k < 3; k++) { const s = pic(b, 'star', w / 2 - 20 + k * 14, a + 25, 12.5, 12.5); if (k >= d.stars) s.style.cssText += 'filter:grayscale(1) brightness(1.25);opacity:.4'; }
  if (d.fresh) keep(v, 'bloom', pic(b, 'bloom', w - 24, 0, 26, 26));
}
// O que o prato leva, em desenhos pequenos. O que ainda não se sabe é um buraquinho.
function bits(b, items, cx, y) {
  items.forEach((i, k) => { const x = cx - items.length * 11 + k * 22; if (i) pic(b, 'i_' + i, x, y, 22, 22); else { const o = el(b, x + 2.5, y + 2.5, 17, 17); o.style.cssText += 'border:2px dashed #cfa877;border-radius:50%'; } });
}
// A tigela já diz se é papinha ou sopinha: no desenho pequeno vai só o resto do nome.
function shortName(d) { const n = d.name.replace(/^(Papinha|Petisco|Sopinha|Biscoito|Mingau) (de |do |da )?/, ''); return n[0].toUpperCase() + n.slice(1); }
// A receita: à esquerda o prato grande, o nome, as estrelas e o que o Tiro achou.
function plate(l, d, v) {
  const more = d.known ? 128 : 78, h = v.h, artH = Math.min(140, h - more), top = Math.max(0, (h - artH - more) / 2);
  const tag = v.tag = text(l, d.known ? made(d) : closed(d) ? 'Receita secreta' : 'Falta descobrir', 0, top, PAGE.w, 14, 't', 'color:#a3703f;');
  v.artY = top + 20;
  if (d.known) { const n = pic(null, 'rays', PAGE.w / 2 - 82, v.artY + artH / 2 - 82, 164, 164); l.insertBefore(n, tag); keep(v, 'rays', n); }
  if (closed(d)) v.art = torn(l, d, 4, v.artY, 137, artH);
  else { v.art = new Drawing(l, names(d), 2, v.artY, 141, artH, d.known ? 1 : 0, wetOf(d)); if (!d.known) keep(v, 'boil', v.art); }
  if (d.known && !/biscoito|petisco/.test(d.type)) keep(v, 'steam', steam(l, PAGE.w / 2, v.artY + 24));
  const y = v.artY + artH + 6;
  v.name = text(l, d.known ? d.name : closed(d) ? `${d.pieces || 0} de 3 pedaços` : 'Que prato é esse?', 1, y, PAGE.w - 2, 15.5, 't w', 'height:36px;display:flex;align-items:center;justify-content:center;line-height:1.08;');
  if (d.known && d.name.length > 32) v.name.style.fontSize = '12.4px';
  if (!d.known) { v.name.style.color = '#8a4f24'; return; }
  v.stars = [0, 1, 2].map(i => { const s = pic(l, 'star', PAGE.w / 2 - 36 + i * 25, y + 40, 22, 22); s.style.cssText += i < d.stars ? '' : 'filter:grayscale(1) brightness(1.25);opacity:.38'; return s; });
  const say = TASTE[d.taste], w = 32 + say.length * 7.1, b = v.taste = el(l, (PAGE.w - w) / 2, y + 67, w, 30);
  keep(v, 'nod', pic(b, 'taste_' + d.taste, 0, 0, 30, 30)); text(b, say, 34, 7, w - 32, 13.5, 't', 'text-align:left;color:#8a4f24;');
}
const made = d => d.made > 1 ? `Feito ${d.made} vezes` : 'Feito 1 vez';
// A folha da direita: os ingredientes e a ação.
function row(r, v, i, n, icon, title, note, css = '') {
  const gap = 6, room = v.h - v.foot - 4, hh = Math.min(62, (room - gap * (n - 1)) / n), y = 4 + (room - n * hh - (n - 1) * gap) / 2 + i * (hh + gap), px = Math.min(46, hh - 12);
  const b = el(r, 1, y, PAGE.w - 2, hh, 'cell');
  b._icon = el(b, 5, (hh - px) / 2 - 2, px, px);
  if (icon) pic(b._icon, icon, 0, 0, px, px);
  text(b, title, px + 9, hh / 2 - 19, PAGE.w - px - 18, 14, 't w', 'text-align:left;height:18px;display:flex;align-items:center;line-height:1;');
  text(b, note, px + 9, hh / 2 + 1, PAGE.w - px - 18, 12.5, 't', 'text-align:left;' + css);
  return b;
}
function right(r, d, v) {
  r.innerHTML = ''; v.go = null; v.rows = {};
  const brown = 'color:#8a4f24;';
  if (closed(d)) {
    const c = C[d.secret]; v.foot = 54;
    const a = row(r, v, 0, 2, null, 'Feche', c.name, brown); new Drawing(a._icon, cover(c), 0, 0, 46, 46, part(c));
    row(r, v, 1, 2, 'note_page', 'ou ache', d.pieces === 2 ? '1 pedaço' : `${3 - (d.pieces || 0)} pedaços`, brown);
    v.go = button(r, 'way', 'Ver coleção', 1, v.h - 49, PAGE.w - 2, 44, () => openAt(c.id), null, 16);
    return;
  }
  if (!d.known) { // falta descobrir: quantas coisas ele leva; descobrir é inventar na cozinha
    v.foot = 54; const wet = wetOf(d), list = d.items.filter((_, k) => wet[k]).concat(d.items.filter((_, k) => !wet[k]).map(() => null));
    list.forEach((i, k) => { const b = i ? row(r, v, k, list.length, 'i_' + i, ING[i][0], 'leva este', 'color:#4c7d17;') : row(r, v, k, list.length, null, '', ''); if (!i) { b.className = 'cell hole'; text(b, '?', 0, parseFloat(b.style.height) / 2 - 18, PAGE.w - 6, 28, 't', 'color:#c08a4c;'); } });
    v.go = button(r, 'way', 'Inventar', 1, v.h - 49, PAGE.w - 2, 46, () => leave(d), null, 18);
    return;
  }
  const miss = d.items.find(i => ING[i][1] < 1);
  v.foot = miss ? 52 : 86;
  d.items.forEach((i, k) => { const b = v.rows[i] = row(r, v, k, d.items.length, 'i_' + i, ING[i][0], ING[i][1] ? 'tem ' + ING[i][1] : 'falta', `color:${ING[i][1] ? '#4c7d17' : '#c23b22'};`); if (!ING[i][1]) b.classList.add('miss'); });
  if (miss) v.go = button(r, 'way', 'Ir ' + ING[miss][2], 1, v.h - 47, PAGE.w - 2, 44, () => fetch(miss), null, 15);
  else {
    v.go = button(r, 'go', 'Cozinhar', 1, v.h - 82, PAGE.w - 2, 42, () => cook(d), null, 17.5);
    button(r, 'way', 'Junto', 1, v.h - 35, PAGE.w - 2, 33, () => together(d), 'heart', 14.5);
  }
}
idle.add(() => {});
// O que se mexe sozinho numa página. Cada peça tem a própria camada: mexer nela não redesenha o resto do livro.
function keep(v, kind, n) {
  const list = kind === 'steam' ? n : [kind === 'boil' ? n.box : n];
  for (const x of list) x.style.willChange = 'transform,rotate,opacity';
  v.live.push([kind, n]);
}
// Nas coleções passa uma onda: um desenho balança de cada vez e os outros descansam.
function wave(t, k) { const u = ((t * .15 - k * .06) % 1 + 1) % 1; return u < .3 ? Math.sin(u / .3 * Math.PI * 2) * Math.sin(u / .3 * Math.PI) ** 2 * 5 : 0; }
function alive(t) {
  (view.live || []).forEach(([kind, n], i) => {
    if (kind === 'boil') n.sway(Math.sin(t * 1.5 + i * .8) * 1.5);
    else if (kind === 'rays') { n.style.transform = `rotate(${t * 9}deg)`; n.style.opacity = .5; }
    else if (kind === 'bloom') n.style.transform = `rotate(${t * 40}deg) scale(${1 + Math.sin(t * 4) * .08})`;
    else if (kind === 'nod') n.style.transform = `rotate(${Math.sin(t * 3) * 6}deg) scale(${1 + Math.max(0, Math.sin(t * 2)) * .06})`;
    else if (kind === 'bob') n.style.transform = `translateY(${Math.sin(t * 2.4) * 2}px)`;
    else n.forEach((s, k) => { const p = (t * .42 + k * .37 + i * .21) % 1; s.style.opacity = Math.sin(p * Math.PI) * .75; s.style.transform = `translateY(${12 - p * 20}px) scaleX(${1 + Math.sin(t * 2 + k) * .2})`; });
  });
  if (view.go && !busy && !pressed) view.go.style.transform = `scale(${1 + Math.max(0, Math.sin(t * 2.6)) * .025})`;
  if (pressed !== nextB) nextB.style.transform = `translateX(${Math.max(0, Math.sin(t * 3)) * 2.5}px)`;
  let k = 0;
  for (const id in cards) { const f = cards[id]; k++; if (f.medal) f.medal.style.transform = `rotate(${Math.sin(t * 1.6 + k) * 5}deg)`; f.art.sway(wave(t, k)); if (f.bloom) f.bloom.style.transform = `rotate(${t * 40}deg)`; }
}
function steam(parent, x, y, s = 1) {
  const holder = el(parent, x, y, 0, 0); holder.style.transform = `scale(${s})`;
  return [-20, 2, 22].map(dx => { const n = el(holder, dx - 8, -34, 16, 40, '', '<svg width="16" height="40" style="left:0;top:0"><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"/><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#d9bd94" stroke-width="1.6" stroke-linecap="round" opacity=".8"/></svg>'); n.style.opacity = 0; return n; });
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
  return { box: b };
}

// --- Virar a folha -----------------------------------------------------------------------------------------------------
function turn(dir, done) {
  const old = { l: pageL, r: pageR };
  const nl = el(null, PAGE.x0, PAGE.top, PAGE.w, bookH - 88), nr = el(null, PAGE.x1, PAGE.top, PAGE.w, bookH - 88);
  const v = {};
  view = v; busy = true;
  fill(nl, nr, v);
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
function go(to, dir, end) { place = to; mark(); if (place.dish) place.dish.fresh = false; turn(dir, end); arrows(); }
function openAt(col, at = 0, end) { // abre os meus pratos ou uma coleção
  if (busy) return;
  if (col === place.col && at === place.at && !place.dish) { if (end) end(); else pop(col ? cards[col].c : mineBtn, 1.08); return; }
  const ids = [null].concat(Object.keys(C)), dir = place.dish && col === place.col ? -1 : col === place.col ? (at > place.at ? 1 : -1) : ids.indexOf(col) > ids.indexOf(place.col) ? 1 : -1;
  if (col && cards[col].bloom) { cards[col].bloom.remove(); cards[col].bloom = null; }
  go({ col, at, dish: null }, dir, end);
}
function openDish(d) { if (!busy) go({ col: place.col, at: place.at, dish: d }, 1); }
function step(dir) {
  if (busy) return;
  if (place.dish) { const l = dishesOf(place.col), d = l[l.indexOf(place.dish) + dir]; return d ? go({ col: place.col, at: place.at, dish: d }, dir) : shake(book); }
  const at = place.at + dir;
  if (at < 0 || at >= spreads(place.col)) return shake(book);
  go({ col: place.col, at, dish: null }, dir);
}

// --- Caixa: todos os meus pratos e, embaixo, como está cada coleção -------------------------------------------------------
const CW = 80, CH = 66;
function buildBox(cx) {
  box = el(stage, cx - 178, boxY, 356, BOX_H + 14);
  pic(box, 'box', 0, 0, 356, BOX_H + 14, 'fill');
  mineBtn = tap(el(box, 13, 14, 246, 50), () => { if (find) search(false); else openAt(null); });
  mineBtn._paper = el(mineBtn, 0, 0, 246, 46, 'card');
  pic(mineBtn, 't_book', 12, 4, 40, 38); mineBtn._l = text(mineBtn, '', 58, 13, 140, 17.5, 't', 'text-align:left;');
  mineBtn._n = text(mineBtn, '', 180, 13, 54, 17.5, 't', 'text-align:right;color:#a3703f;');
  findBtn = tap(el(box, 263, 14, 80, 50), () => search(!find));
  findBtn._paper = el(findBtn, 0, 0, 80, 46, 'card');
  el(findBtn, 6, 10, 24, 24, '', '<svg width="24" height="24" viewBox="0 0 24 24" style="left:0;top:0"><circle cx="10" cy="10" r="6.6" fill="#dff1fb" stroke="#6a3214" stroke-width="3"/><path d="M15.2 15.2 L21 21" stroke="#6a3214" stroke-width="4.4" stroke-linecap="round"/></svg>');
  text(findBtn, 'Achar', 30, 14, 46, 14.5);
  tray = el(box, 0, 0, 356, BOX_H); tray.style.display = 'none'; discs = {};
  [...KINDS, ...PARTS.order].forEach((k, i) => {
    const c = tap(el(tray, 13 + (i % 5) * 66.4, 69 + Math.floor(i / 5) * 52, 64, 50), () => pick(k)), paper = el(c, 1, 1, 62, 46, 'card');
    pic(c, i < 5 ? 'c_' + k : 'i_' + k, 11, 4, 42, 38); discs[k] = { c, paper };
  });
  cards = {};
  Object.values(C).forEach((c, i) => card(c, 13 + (i % 4) * (CW + 3.4), 69 + Math.floor(i / 4) * (CH + 3)));
  mark();
}
function card(c, x, y) {
  const b = tap(el(box, x, y, CW, CH), () => openAt(c.id)), f = cards[c.id] = { c: b };
  f.paper = el(b, 1, 1, CW - 2, CH - 3, 'card');
  f.art = new Drawing(b, cover(c), CW / 2 - 21, 3, 42, 31, done(c) ? 1 : part(c)); f.art.box.style.cssText += 'will-change:rotate;transform-origin:50% 90%';
  text(b, c.name, 0, 34, CW, 13);
  f.n = text(b, '', 0, 48, CW, 12.5, 't');
  note(c);
}
// --- Achar um prato ---------------------------------------------------------------------------------------------------------
// As coleções dão lugar aos tipos e ingredientes. Cada toque deixa no livro só o que serve; o que não daria nada fica apagado.
const wish = k => KINDS.includes(k) ? { type: k, items: find.items } : { type: find.type, items: [...find.items, k] };
function search(on) {
  if (busy) return;
  find = on ? { type: null, items: [] } : null;
  tray.style.display = on ? '' : 'none';
  const list = on ? Object.values(discs) : Object.values(cards);
  Object.values(cards).forEach(f => { f.c.style.display = on ? 'none' : ''; });
  list.forEach((f, i) => { const o = f.can === false ? .32 : 1; run(240, p => { f.c.style.transform = `translateY(${(1 - p) * 14}px) scale(${.82 + .18 * p})`; }, E.back, 1 + (i % 5 + Math.floor(i / 5)) * 26); });
  pop(findBtn, 1.08, 300);
  if (place.col || place.dish) openAt(null); else mark();
}
function pick(k) {
  if (busy) return;
  const o = discs[k], kind = KINDS.includes(k), on = kind ? find.type === k : find.items.includes(k);
  if (!on && !o.can) return shake(o.c);
  if (kind) find.type = on ? null : k; else find.items = on ? find.items.filter(i => i !== k) : [...find.items, k];
  pop(o.c, 1.16, 320);
  place = { col: finding() ? 'find' : null, at: 0, dish: null }; mark();
  fill(pageL, pageR, view = {}); arrows();
  let i = 0; for (const b of view.cells.values()) { const w = 1 + i++ * 22; b.style.transform = 'scale(.5)'; run(260, p => { b.style.transform = `scale(${.5 + .5 * p})`; }, E.back, w); }
}
function note(c) {
  const f = cards[c.id], ok = done(c);
  f.n.textContent = ok && c.id === 'invencao' ? have(c) : `${have(c)} de ${c.total}`; f.n.style.color = ok ? '#4c7d17' : '#a3703f';
  if (ok && !f.medal) { f.medal = pic(f.c, 's_medalha', CW - 29, 0, 28, 28); f.medal.style.willChange = 'transform'; }
}
function mark() {
  mineBtn._paper.className = 'card' + (place.col && place.col !== 'find' ? '' : ' on'); mineBtn._n.textContent = all.filter(d => finding() ? fitsFind(d) : d.known).length;
  mineBtn._l.textContent = find ? 'O que ele leva?' : 'Meus pratos'; findBtn._paper.className = 'card' + (find ? ' on' : '');
  for (const k in discs) { const o = discs[k], on = find && (find.type === k || find.items.includes(k)), can = find && (on || all.some(d => fitsFind(d, wish(k)))); o.can = can; o.paper.className = 'card' + (on ? ' on' : ''); o.c.style.opacity = can ? 1 : .32; }
  for (const id in cards) cards[id].paper.className = 'card' + (done(C[id]) ? ' gold' : '') + (id === place.col ? ' on' : '');
}

// --- Barra ------------------------------------------------------------------------------------------------------------------
function buildBar(cx) {
  bar = el(stage, 0, H - 78, W, 112);
  pic(bar, 'bar', 0, 0, W, 112, 'fill');
  const list = [['t_cook', 'Cozinhar', () => leave('cook')], ['t_invent', 'Inventar', () => leave()], ['t_book', 'Livro', () => { if (find) search(false); else openAt(null); }], ['t_skill', 'Habilidades', () => pop(tabFaces.Habilidades)], ['t_out', 'Sair', () => pop(tabFaces.Sair)]];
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

// --- Prato novo -------------------------------------------------------------------------------------------------------------
// Quem inventou na cozinha volta ao livro: o desenho ganha cor e as coleções dele andam.
function discover(d) {
  const v = view, to = center(v.art.box); busy = true;
  run(200, p => { v.r.style.opacity = 1 - p; }, E.lin, 0, () => { v.r.innerHTML = ''; v.go = null; });
  const rays = pic(null, 'rays', PAGE.w / 2 - 100, v.artY + v.art.box.offsetHeight / 2 - 100, 200, 200);
  v.l.insertBefore(rays, v.l.firstChild); keep(v, 'rays', rays);
  v.art.brush('all', 1, 1250, () => {
    const was = new Map(Object.values(C).map(c => [c, have(c)]));
    d.known = true; d.stars = 1; d.made = 1; d.fresh = true; queued++;
    const keep = view = {}; fill(pageL, pageR, keep); pageR.style.opacity = 0;
    run(520, p => { keep.art.box.style.transform = `scale(${.86 + .14 * p})`; }, E.spring);
    sparkle(...to, 18, 105); ribbon(to);
    run(420, p => { keep.name.style.transform = `scale(${p})`; }, E.back);
    fly('d_' + d.id, to, center(tabFaces.Cozinhar), 54, 760, 900, badge, 120);
    run(260, p => { pageR.style.opacity = p; }, E.out, 700);
    mark(); pop(mineBtn, 1.06);
    const moved = Object.values(C).filter(c => have(c) > was.get(c));
    moved.forEach((c, i) => after(900 + i * 480, () => grow(c, was.get(c))));
    after(900 + moved.length * 480 + 200, () => { busy = false; });
  });
}
function grow(c, was) { // o cartão da coleção salta, o desenho dele ganha mais cor e a conta anda
  const f = cards[c.id]; f.c.style.zIndex = 3;
  run(520, p => { f.art.whole = lerp(was, have(c), p) / c.total; f.art.paint(); });
  pop(f.c, 1.24, 520); sparkle(...center(f.c), 9, 48);
  if (!done(c)) return note(c);
  note(c); mark();
  const m = f.medal, [x, y] = center(m); f.medal = null;
  run(460, p => { m.style.transform = `scale(${lerp(4.5, 1, p)}) rotate(${(1 - p) * -50}deg)`; m.style.opacity = Math.min(1, p * 3); }, E.in, 0, () => {
    f.medal = m; sparkle(x, y, 24, 110); shake(box); say('Coleção completa!');
    const s = all.find(d => d.secret === c.id && !d.open && !d.known); if (!s) return;
    s.open = true;
    after(1500, () => fly('note_page', [x, y], center(cards.secreta.c), 44, 800, 0, () => { const g = cards.secreta; pop(g.c, 1.24); sparkle(...center(g.c), 10, 50); g.bloom = g.bloom || pic(g.c, 'bloom', CW - 27, 0, 26, 26); say('Ganhou uma receita secreta!'); }, 70));
  });
}

// --- Cozinhar o que já conhece --------------------------------------------------------------------------------------------------
function cook(d) {
  if (busy) return; busy = true; queued++; d.made++; view.tag.textContent = made(d); pop(view.tag, 1.2);
  const from = center(view.art.box);
  d.items.forEach(i => { ING[i][1]--; });
  pop(view.art.box, 1.12, 300);
  fly('d_' + d.id, from, center(tabFaces.Cozinhar), 60, 700, 80, badge, 120);
  after(500, () => { busy = false; right(view.r, d, view); say('Foi para o fogão!'); });
}
function together(d) { // no jogo abre o Cozinhar junto; aqui mostra só o resultado: as três estrelas
  if (busy) return; busy = true;
  say('No jogo: Cozinhar junto');
  const was = d.stars; d.stars = 3;
  for (let i = was; i < 3; i++) { const s = view.stars[i]; after(300 + (i - was) * 260, () => { s.style.filter = ''; sparkle(...center(s), 6, 30); run(380, p => { s.style.opacity = 1; s.style.transform = `scale(${lerp(2.4, 1, p)})`; }, E.back); }); }
  after(1100, () => { busy = false; });
}
function fetch(item) { // no jogo leva ao lugar; aqui o ingrediente chega na hora
  if (busy) return; busy = true;
  say('No jogo: leva ' + ING[item][2]);
  const to = center(view.rows[item]._icon);
  for (let i = 0; i < 3; i++) fly('i_' + item, [W + 20, to[1] - 40 + i * 30], to, 40, 520, i * 110, i === 2 ? () => { ING[item][1] += 3; busy = false; right(view.r, place.dish, view); } : null, 50);
}
function leave(d) { // a cozinha de hoje: é lá que se inventa. Na volta, o prato entra no livro
  if (busy) return;
  const s = el(over, 0, 0, W, H); s.id = 'screen'; s.style.pointerEvents = 'auto';
  s.style.backgroundImage = `url(${ART[d === 'cook' ? 'tela_cozinhar' : 'tela_inventar']})`;
  s.style.transformOrigin = '50% 100%';
  tap(s, () => { s._tap = null; run(260, p => { s.style.opacity = 1 - p; }, E.out, 0, () => s.remove()); enter(); if (d && d.items && !d.known) after(700, () => discover(d)); });
  run(300, p => { s.style.opacity = Math.min(1, p * 1.6); s.style.transform = `translateY(${(1 - p) * 40}px)`; });
  const h = el(s, W / 2 - 124, H - 128, 248, 34, 't'); h.style.cssText += 'background:#fff7e8;border:3px solid #6a3214;border-radius:17px;font-size:14px;line-height:28px';
  h.textContent = d && d.items ? 'Toque: volte com o prato pronto' : 'Toque para voltar ao livro'; h.style.pointerEvents = 'none';
}

// --- Chegada -------------------------------------------------------------------------------------------------------------------
function enter() {
  run(460, p => { box.style.transform = `translateY(${(1 - p) * 90}px)`; }, E.back);
  run(520, p => { book.style.transform = `translateY(${(1 - p) * 70}px) scale(${.86 + .14 * p})`; book.style.opacity = Math.min(1, p * 2.5); }, E.back, 60);
  Object.values(cards).forEach((f, i) => { f.c.style.opacity = 0; run(260, p => { f.c.style.opacity = Math.min(1, p * 2); f.c.style.transform = `translateY(${(1 - p) * 16}px) scale(${.8 + .2 * p})`; }, E.back, 200 + i * 22); });
  let i = 0; for (const b of (view.cells || new Map()).values()) { const w = 330 + (i++) * 45; b.style.opacity = 0; run(300, p => { b.style.opacity = Math.min(1, p * 2); b.style.transform = `scale(${.6 + .4 * p})`; }, E.back, w); }
}

// --- Dedo ------------------------------------------------------------------------------------------------------------------------
let finger = null, pressed = null;
const at = e => { const s = stage.getBoundingClientRect(); return [(e.clientX - s.left) / zoom, (e.clientY - s.top) / zoom]; };
stage.addEventListener('pointerdown', e => {
  if (finger) return;
  const [x, y] = at(e); finger = { id: e.pointerId, x, y, moved: false };
  for (let n = e.target; n && n !== stage; n = n.parentNode) { if (n._tap && !finger.tap) finger.tap = n; if (n._swipe) finger.swipe = n._swipe; }
  if (finger.tap && finger.tap.id !== 'screen') { pressed = finger.tap; pressed.style.transform = 'scale(.94)'; }
});
addEventListener('pointermove', e => {
  if (!finger || e.pointerId !== finger.id) return;
  const [x, y] = at(e);
  if (!finger.moved && Math.hypot(x - finger.x, y - finger.y) > 9) { finger.moved = true; if (pressed) pressed.style.transform = ''; pressed = null; }
});
function lift(e) {
  if (!finger || e.pointerId !== finger.id) return;
  const f = finger, [x] = at(e), dx = x - f.x; finger = null;
  if (pressed) pressed.style.transform = ''; pressed = null;
  if (e.type === 'pointercancel') return;
  if (!f.moved) { if (f.tap && f.tap._tap) f.tap._tap(); return; }
  if (f.swipe && Math.abs(dx) > 34) f.swipe(dx < 0 ? 1 : -1);
}
addEventListener('pointerup', lift); addEventListener('pointercancel', lift);
addEventListener('contextmenu', e => e.preventDefault());

let size = '';
// Abre as figuras dos pratos uma por vez, com o livro já na tela, para nenhuma folha engasgar ao virar.
async function warm() { for (const n in ART) { const i = await image(n); if (i.decode) await i.decode().catch(() => {}); if (/^[dm]_/.test(n)) pixels(i); await new Promise(ok => setTimeout(ok, 12)); } }
// As figuras vêm dentro da página como texto; viram arquivos na memória uma vez só, para não serem relidas a cada folha.
for (const n in ART) { const [head, body] = ART[n].split(','), raw = atob(body), bytes = new Uint8Array(raw.length); for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i); ART[n] = URL.createObjectURL(new Blob([bytes], { type: head.slice(5, head.indexOf(';')) })); }
const sw = document.getElementById('switch');
sw.addEventListener('click', e => { const b = e.target.closest('button'); if (!b || busy) return; swap(b.dataset.full === '1'); });
function swap(on) { for (const b of sw.children) b.className = (b.dataset.full === '1') === on ? 'on' : ''; load(on); dishBank.clear(); find = null; queued = 0; place = { col: null, at: 0, dish: null }; view = {}; build(); idle.add(alive); enter(); }
function start() { build(); idle.add(alive); enter(); size = innerWidth + 'x' + innerHeight; }
addEventListener('resize', () => { const s = innerWidth + 'x' + innerHeight; if (s !== size) { size = s; busy = false; build(); idle.add(alive); } });
Promise.all([document.fonts.ready, ...Object.keys(ART).filter(n => /^(base|mask|ing)_/.test(n)).map(n => image(n).then(i => { partBank[n] = i; }))]).then(() => {
  load(true);
  start();
  if (window.FILM) return;
  setTimeout(warm, 900);
  const loop = t => { tick(t); requestAnimationFrame(loop); };
  requestAnimationFrame(loop);
});

