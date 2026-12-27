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
  if (!ART[name] && D[name.slice(2)]) n = composed(name);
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
  trigo: ['Trigo', 0, 'à horta'], morango: ['Morango', 0, 'à horta'], mirtilo: ['Mirtilo', 0, 'à horta'], hortela: ['Hortelã', 0, 'à mata'],
  banana: ['Banana', 0, 'ao pomar'], melancia: ['Melancia', 2, 'à horta'], leite: ['Leite', 2, 'ao curral'],
};
const BASE = ['papinha', 'petisco', 'sopinha', 'biscoito', 'mingau'], KIND = { bolo: 'Bolo', picole: 'Picolé', suco: 'Suco', papinha: 'Papinha', petisco: 'Petisco', sopinha: 'Sopinha', biscoito: 'Biscoito', mingau: 'Mingau' };
// Só para mostrar como o livro cresce: três tipos e quatro ingredientes que ainda não existem no jogo.
const MORE = { bolo: ['trigo', 'ovo', 'leite', 'cenoura', 'maca', 'banana', 'morango'], picole: ['leite', 'melancia', 'banana', 'morango', 'mirtilo', 'hortela'], suco: ['cenoura', 'maca', 'melancia', 'banana', 'morango', 'hortela'] };
const NEWS = ['trigo', 'morango', 'mirtilo', 'hortela'];
let KINDS = BASE;
const TASTE = { favorite: 'É o favorito!', liked: 'O Tiro adorou!', odd: 'Achou estranho', grimace: 'Fez careta!' };
const TOLD = { papinha_cenoura_batata: 'favorite', biscoito_de_aveia: 'favorite', palitinho_da_horta: 'odd', bolinho_peixe: 'odd', biscoito_de_arroz: 'grimace' };
let D = {}, all = [], mode = 1;
// Cada tipo de prato é um caminho até mestre: contam todos os pratos diferentes que a pessoa já fez, inventados ou não.
const TITLES = ['Aprendiz', 'Ajudante', 'Cozinheiro', 'Chef', 'Mestre'];
const MASTER = {
  papinha: { name: 'Papinhas', of: 'das papinhas', goals: [1, 5, 15, 30, 60] }, petisco: { name: 'Petiscos', of: 'dos petiscos', goals: [1, 5, 12, 25, 50] },
  sopinha: { name: 'Sopinhas', of: 'das sopinhas', goals: [1, 5, 12, 25, 50] }, biscoito: { name: 'Biscoitos', of: 'dos biscoitos', goals: [1, 4, 10, 18, 30] },
  mingau: { name: 'Mingaus', of: 'dos mingaus', goals: [1, 4, 10, 18, 30] },
  bolo: { name: 'Bolos', of: 'dos bolos', goals: [1, 4, 8, 14, 20] }, picole: { name: 'Picolés', of: 'dos picolés', goals: [1, 4, 8, 11, 15] }, suco: { name: 'Sucos', of: 'dos sucos', goals: [1, 4, 8, 11, 15] },
};
// Todas as combinações que o jogo aceita. Repetir um ingrediente dá o mesmo prato no livro.
function everyDish() {
  const out = [], cat = RULES.category;
  for (const type of BASE) {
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
const MIDDLE = { papinha: 29, petisco: 26, sopinha: 13, biscoito: 5, mingau: 2 };
function load(how) { // 0 = começo, 1 = meio do caminho, 2 = tudo o que dá para cozinhar, 3 = o meio do caminho com tipos novos
  mode = how; D = {}; KINDS = how === 3 ? [...BASE, ...Object.keys(MORE)] : BASE;
  const middle = how === 1 || how === 3;
  CATALOG.forEach(d => { D[d.id] = { ...d }; });
  const key = d => d.type + ':' + d.items.join('+'), own = new Set(CATALOG.map(key));
  everyDish().filter(d => !own.has(key(d))).forEach((d, i) => {
    const w = d.items.map(lower), id = 'x_' + d.type + '_' + d.items.join('_');
    D[id] = { ...d, id, name: `${KIND[d.type]} de ${w.length > 1 ? w.slice(0, -1).join(', ') + ' e ' + w[w.length - 1] : w[0]}`, stars: 0, known: false, auto: true, taste: i % 11 === 3 ? 'odd' : 'liked', mix: (i * 7919 + 13) % 1009 };
  });
  if (how === 3) for (const type in MORE) MORE[type].forEach((a, k) => MORE[type].slice(k + 1).forEach((b, j) => {
    const id = `y_${type}_${a}_${b}`;
    D[id] = { id, type, items: [a, b], name: `${KIND[type]} de ${lower(a)} e ${lower(b)}`, stars: 0, known: false, auto: true, look: type, taste: 'liked', mix: (k * 37 + j * 11) % 23 };
    ART['d_' + id] = ART['z_' + type]; ART['p_' + id] = ART['q_' + type];
  }));
  all = Object.values(D);
  for (const k of KINDS) {
    const m = MASTER[k]; m.id = k; m.dishes = all.filter(d => d.type === k); m.secrets = m.dishes.filter(d => d.secret);
    if (how === 2) m.dishes.forEach(d => { d.known = true; });
    if (middle && BASE.includes(k)) { let n = have(m); m.dishes.filter(d => d.auto).sort((a, b) => a.mix - b.mix).forEach(d => { if (n < MIDDLE[k]) { d.known = true; n++; } }); m.dishes.filter(d => d.known && !d.auto).forEach((d, i) => { if (n > MIDDLE[k] && i) { d.known = false; n--; } }); }
    m.dishes.filter(d => d.known).forEach((d, i) => { d.stars = d.stars || 1 + (i * 7 + 2) % 3; d.when = (i * 389 + 71) % 997; });
    for (let s = 0; s < level(have(m), m); s++) if (prize(m, s)) prize(m, s).open = true;
  }
  for (const d of all) { d.taste = d.taste || TOLD[d.id] || 'liked'; d.made = [0, 1, 3, 7][d.stars]; }
}
const have = m => m.dishes.filter(d => d.known).length;
const level = (n, m) => m.goals.filter(g => n >= g).length; // quantos títulos já tem (0 a 5)
const prize = (m, s) => m.secrets[s - (5 - m.secrets.length)]; // a receita secreta que vem com o título s
// Quanto falta para o próximo título, de 0 a 1. Depois de mestre, vale até ter feito todos.
function toNext(n, m) { const s = level(n, m), a = s ? m.goals[s - 1] : 0, b = s < 5 ? m.goals[s] : m.dishes.length; return n >= b ? 1 : (n - a) / (b - a); }
const left = (n, m) => (level(n, m) < 5 ? m.goals[level(n, m)] : m.dishes.length) - n;
const closed = d => d.secret && !d.open && !d.known; // receita secreta que ainda não veio
const newest = m => m.dishes.filter(d => d.known).sort((a, b) => b.when - a.when);
const ideas = m => m.dishes.filter(d => !d.known && !closed(d)).sort((a, b) => !a.secret - !b.secret || !!a.auto - !!b.auto || a.items.length - b.items.length || (a.mix || 0) - (b.mix || 0));
const withAll = (list, items) => list.filter(d => items.every(i => d.items.includes(i)));
// Os ingredientes que um tipo aceita. Com dez pratos daquele ingrediente (ou todos, se forem menos), o desenho fica cheio.
function used(m, i) { const list = m.dishes.filter(d => d.items.includes(i)); return { n: list.filter(d => d.known).length, goal: Math.min(10, list.length) || 1 }; }
const shelfOf = m => [...PARTS.order, ...NEWS].filter(i => m.dishes.some(d => d.items.includes(i)) || (mode === 3 && NEWS.includes(i) && !MORE[m.id]));


// --- O prato montado por peças -----------------------------------------------------------------------------------------
// A mesma conta de compose() em pratos.py: a tigela tem sempre a mesma largura e fica apoiada na mesma linha.
const partBank = {}, dishBank = new Map();
function compose(d) {
  let c = dishBank.get(d.id);
  if (!c) { c = draw(d.type, d.items); dishBank.set(d.id, c); if (dishBank.size > 90) dishBank.delete(dishBank.keys().next().value); }
  const n = document.createElement('canvas'); n.width = c.width; n.height = c.height; n.getContext('2d').drawImage(c, 0, 0);
  return n;
}
// Um prato montado por peças também tem o desenho a lápis e a marca de onde está cada ingrediente, feitos na hora.
function composed(name) {
  const d = D[name.slice(2)];
  if (name[0] === 'd') return compose(d);
  const c = draw(d.type, d.items, name[0] === 'm');
  if (name[0] === 'm') return c;
  const x = c.getContext('2d'), w = c.width, h = c.height, img = x.getImageData(0, 0, w, h), a = img.data, gray = new Float32Array(w * h), alpha = new Float32Array(w * h);
  for (let p = 0, i = 0; p < gray.length; p++, i += 4) { const o = alpha[p] = a[i + 3] / 255; gray[p] = (a[i] * .299 + a[i + 1] * .587 + a[i + 2] * .114) / 255 * o + 1 - o; }
  const near = blur(gray, w, h, 1), far = blur(gray, w, h, Math.round(w * .034)), soft = blur(alpha, w, h, 2);
  for (let p = 0, i = 0; p < gray.length; p++, i += 4) {
    const line = (1 - Math.min(near[p] / Math.max(far[p], .004), 1)) * 2.3 - .05, shade = Math.max(0, .659 - gray[p]) * .34, rim = clamp(alpha[p] - soft[p], 0, 1) * 1.5;
    a[i] = 134; a[i + 1] = 84; a[i + 2] = 46; a[i + 3] = clamp(Math.max(Math.max(line, shade) * .9, rim), 0, 1) * alpha[p] * 255;
  }
  x.putImageData(img, 0, 0);
  return c;
}
function blur(m, w, h, r) { // média em volta, na horizontal e depois na vertical
  const pass = (src, n, k, step, jump) => { const out = new Float32Array(src.length); for (let j = 0; j < k; j++) { let sum = 0; const at = i => src[j * jump + clamp(i, 0, n - 1) * step]; for (let i = -r; i <= r; i++) sum += at(i); for (let i = 0; i < n; i++) { out[j * jump + i * step] = sum / (r * 2 + 1); sum += at(i + r + 1) - at(i - r); } } return out; };
  return pass(pass(m, w, h, 1, w), h, w, w, 1);
}
function draw(type, items, marks) {
  const [fw, fh] = PARTS.frame, wet = PARTS.wet_types.includes(type), base = partBank['base_' + type], mask = partBank['mask_' + type], y0 = fh - base.height;
  let sum = 0, rgb = [0, 0, 0];
  for (const i of items) { const p = PARTS.ingredients[i]; sum += p.weight; rgb = rgb.map((v, k) => v + p.color[k] * p.weight); }
  rgb = rgb.map(v => v / sum);
  if (PARTS.baked.types.includes(type)) rgb = rgb.map((v, k) => lerp(v, PARTS.baked.color[k], PARTS.baked.mix));
  const c = document.createElement('canvas'), x = c.getContext('2d'); c.width = fw; c.height = fh;
  if (!marks) { x.drawImage(mask, 0, y0); x.globalCompositeOperation = 'source-in'; x.fillStyle = `rgb(${rgb.map(Math.round)})`; x.fillRect(0, 0, fw, fh); x.globalCompositeOperation = 'source-over';
  x.drawImage(base, 0, y0); }
  const [l, t, r, b] = PARTS.food_rects[type], spots = PARTS.spots[wet ? 'wet' : 'dry'][items.length];
  items.forEach((i, k) => {
    let p = partBank[`ing_${i}_${wet ? 'wet' : 'dry'}`], [sx, sy, sw] = spots[k], s = sw * (PARTS.bigger[i] || 1) * (r - l) / Math.max(p.width, p.height * PARTS.tall), w = p.width * s, h = p.height * s;
    if (marks) { const t = document.createElement('canvas'); t.width = p.width; t.height = p.height; const y = t.getContext('2d'); y.drawImage(p, 0, 0); y.globalCompositeOperation = 'source-in'; y.fillStyle = ['#f00', '#0f0', '#00f'][k]; y.fillRect(0, 0, t.width, t.height); p = t; }
    x.imageSmoothingQuality = 'high'; x.drawImage(p, l + sx * (r - l) - w / 2, y0 + t + sy * (b - t) - h + (wet ? h * PARTS.sink : 0), w, h);
  });
  return c;
}

// --- Lápis que ganha cor ---------------------------------------------------------------------------------------------
const loaded = {};
function image(name) { if (!ART[name] && D[name.slice(2)]) return Promise.resolve(composed(name)); return loaded[name] || (loaded[name] = new Promise(ok => { const i = new Image(); i.onload = () => ok(i); i.src = ART[name]; })); }
const pixelBank = new Map();
function pixels(img) { if (pixelBank.size > 60) pixelBank.clear(); if (!pixelBank.has(img)) pixelBank.set(img, readPixels(img)); return pixelBank.get(img); }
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
    this.names = names;
    if (whole > 0 || wet.some(v => v > 0)) this.wake();
  }
  wake() { // só lê os pixels quando vai pintar
    if (this.awake) return;
    this.awake = true; const names = this.names;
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
    this.wake();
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
const names = d => d.look ? ['d_' + d.id, 'p_' + d.id] : ['d_' + d.id, 'p_' + d.id, 'm_' + d.id];
const bowl = (id, s) => s > 4 ? ['s_medalha', 'u_medalha'] : MORE[id] ? ['z_' + id, 'q_' + id] : [`e_${id}_${s}`, `v_${id}_${s}`];
// Com ingredientes escolhidos embaixo, eles já aparecem pintados nos pratos que faltam.
const wetOf = d => d.items.map(i => place.items.includes(i) || d.secret ? 1 : 0);

// --- Onde o livro está aberto --------------------------------------------------------------------------------------------
// kind: o tipo de prato. items: só os que levam estes ingredientes. at: a folha dupla. dish: o prato aberto. path: a folha dos cinco títulos.
let place = { kind: 'papinha', items: [], at: 0, dish: null, path: false };
let shown = null; // a conta que ainda está na tela enquanto o prato novo entra
// As folhas de um tipo: a primeira mostra o título, o próximo e os últimos feitos; as outras, todos os que já fez.
// As fileiras atravessam as duas páginas: quatro pratos por fileira, todos do mesmo tamanho.
function pagesOf() {
  const m = MASTER[place.kind], out = [], both = (list, a, b) => out.push({ ...a, list: list.filter((d, k) => k % 4 < 2) }, { ...b, list: list.filter((d, k) => k % 4 > 1) });
  const whole = (list, more) => list.push(...more.slice(0, ROWS * 4 - list.length % (ROWS * 4))); // o resto da folha mostra os que faltam
  if (place.items.length) {
    const list = withAll(newest(m), place.items); whole(list, withAll(ideas(m), place.items));
    for (let i = 0; i < list.length; i += ROWS * 4) both(list.slice(i, i + ROWS * 4), { com: 1 }, { com: 2 });
    return out;
  }
  const list = newest(m), size = (ROWS - 1) * 4, some = ideas(m), n = Math.min(some.length, Math.max(2, size - list.length)), first = list.slice(0, size - n), rest = list.slice(first.length);
  both(first.concat(some.slice(0, n)), { head: 1 }, { head: 2 });
  if (rest.length) whole(rest, some.slice(n));
  for (let i = 0; i < rest.length; i += ROWS * 4) both(rest.slice(i, i + ROWS * 4), { title: m.name }, {});
  return out;
}
const spreads = () => pagesOf().length / 2;
const dishesOf = () => { const p = pagesOf(), out = []; for (let i = 0; i < p.length; i += 2) for (let r = 0; r < ROWS; r++) out.push(...p[i].list.slice(r * 2, r * 2 + 2), ...p[i + 1].list.slice(r * 2, r * 2 + 2)); return out.filter(d => d !== '+'); };
const spreadOf = d => Math.max(0, Math.floor(pagesOf().findIndex(p => p.list.includes(d)) / 2));

// --- Montagem --------------------------------------------------------------------------------------------------------
let shelf = {}, tiles = {}, rack, kinds, goods, dots, nextBox, prevBox, book, pageL, pageR, flipBox, box, fx, over, backBtn, prev, nextB, queued = 0, busy = false, view = {}, tabFaces = {}, boxY = 0, bookH = 0;
const RACK_H = 90, BOX_H = 276; // a prateleira dos tipos em cima, a caixa dos ingredientes embaixo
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
  el(stage, 0, 0, W, boxY + 4).style.background = 'linear-gradient(rgba(70,32,10,.42),rgba(70,32,10,.2) 40%,rgba(60,24,6,.42))';
  buildRack();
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
  backBtn = tap(el(book, 0, 8, 48, 48), () => back());
  pic(backBtn, 'tab', 1, 1, 46, 46); chevron(backBtn, 12, 12, -1);
  book._swipe = dir => step(dir);
  fill(pageL, pageR, view = {});
  arrows();
}
const chevron = (p, x, y, dir) => el(p, x, y, 24, 24, '', `<svg width="24" height="24" viewBox="0 0 24 24" style="left:0;top:0"><path d="${dir < 0 ? 'M15 4 L7 12 L15 20' : 'M9 4 L17 12 L9 20'}" fill="none" stroke="#6a3214" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/></svg>`);
function arrow(dir) { const b = tap(el(book, dir < 0 ? 2 : 314, bookH - 45, 46, 46), () => step(dir)); b.style.willChange = 'transform,opacity'; pic(b, 'tab', 3, 3, 40, 40); chevron(b, 11, 11, dir); return b; }
function arrows() { // só aparece a seta de quem tem para onde ir
  const list = place.dish ? dishesOf() : null, i = list ? list.indexOf(place.dish) : place.at, n = place.path ? 1 : list ? list.length : spreads();
  [[prev, i > 0], [nextB, i < n - 1], [backBtn, !!(place.dish || place.path || place.items.length)]].forEach(([b, on]) => { if (!!b._on === on && '_on' in b) return; if (!('_on' in b) && !on) b.style.opacity = 0; const was = b._on; b._on = on; b.style.pointerEvents = on ? 'auto' : 'none'; if (on || was) run(200, p => { b.style.opacity = on ? p : 1 - p; }); });
}
function fill(l, r, v) {
  l.innerHTML = ''; r.innerHTML = '';
  v.l = l; v.r = r; v.h = bookH - 88; v.live = []; v.cells = new Map();
  if (place.dish) { plate(l, place.dish, v); return right(r, place.dish, v); }
  if (place.path) return titles(l, r, v);
  const p = pagesOf();
  sheet(l, p[place.at * 2], v); sheet(r, p[place.at * 2 + 1], v);
}
const TOP = 25;
const cellH = v => Math.min(104, (v.h - TOP) / ROWS);
// Uma página do livro: os pratos desenhados direto no papel, todos no mesmo tamanho e na mesma grade.
function sheet(page, p, v) {
  const h = cellH(v), w = PAGE.w / 2;
  if (p.title) text(page, p.title, 0, 0, PAGE.w, 18.5, 't', 'color:#8a3f1a;');
  if (p.com === 1) text(page, amount(withAll(newest(MASTER[place.kind]), place.items).length, MASTER[place.kind]), 0, 0, PAGE.w, 18.5, 't', 'color:#8a3f1a;');
  if (p.com === 2) { const x = PAGE.w / 2 - 21 - place.items.length * 16; text(page, 'com', x, 0, 42, 18.5, 't', 'color:#8a3f1a;'); place.items.forEach((i, k) => pic(page, 'i_' + i, x + 44 + k * 32, -6, 30, 30)); }
  if (p.head) head(page, p.head, v, TOP + h);
  p.list.forEach((d, i) => dishCell(page, d, (i % 2) * w, TOP + (p.head ? h : 0) + Math.floor(i / 2) * h, w, h, v));
}
// O alto da primeira folha: a tigela de agora à esquerda e a próxima, a lápis, ganhando cor à direita, na mesma linha.
function head(page, side, v, h) {
  const m = MASTER[place.kind], n = shown === null ? have(m) : shown, s = level(n, m), a = h - 41, w = Math.min(130, a * 1.32), x = (PAGE.w - w) / 2;
  const b = tap(el(page, 0, 0, PAGE.w, h - 2), () => openTitles());
  if (side === 1) {
    if (s === 5) { const r = pic(b, 'rays', PAGE.w / 2 - a * .72, 20 + a / 2 - a * .72, a * 1.44, a * 1.44); keep(v, 'rays', r); }
    v.title = text(b, s ? TITLES[s - 1] : 'Comece!', 0, 0, PAGE.w, 18.5, 't', 'color:#8a3f1a;');
    v.now = new Drawing(b, bowl(m.id, Math.max(0, s - 1)), x, 20, w, a, s ? 1 : 0); keep(v, 'boil', v.now);
    v.count = text(b, amount(n, m), 0, h - 21, PAGE.w, 15.5, 't');
    return;
  }
  const all = s === 5 && !left(n, m);
  v.goal = text(b, s < 5 ? TITLES[s] : 'Todos', 0, 0, PAGE.w, 18.5, 't', 'color:#b98a5c;');
  v.next = new Drawing(b, bowl(m.id, s), x, 20, w, a, toNext(n, m)); keep(v, 'boil', v.next);
  if (s < 5 && prize(m, s)) keep(v, 'nod', v.note = pic(b, 'note_page', PAGE.w - 29, h - 58, 30, 34));
  v.left = text(b, all ? 'Fez todos!' : missing(left(n, m)), 0, h - 21, PAGE.w, 15.5, 't', 'color:#c2621a;');
}
const amount = (n, m) => `${n} ${(n === 1 ? KIND[m.id] : m.name).toLowerCase()}`;
const missing = n => n === 1 ? 'Falta só 1!' : `Faltam ${n}`;
// Os cinco títulos de um tipo: quatro à esquerda e o mestre, grande, à direita.
function titles(l, r, v) {
  const m = MASTER[place.kind], n = have(m), s = level(n, m), w = PAGE.w / 2, h = Math.min(122, (v.h - TOP) / 2), y0 = TOP + (v.h - TOP - h * 2) / 2;
  text(l, m.name, 0, 0, PAGE.w, 18.5, 't', 'color:#8a3f1a;');
  const one = (page, i, x, y, w, a, px) => {
    const d = new Drawing(page, bowl(m.id, i), x, y, w, a, i < s ? 1 : i === s ? toNext(n, m) : 0); keep(v, 'boil', d);
    text(page, TITLES[i], x - 6, y + a + 3, w + 12, px, 't', i < s ? '' : 'color:#a3703f;');
    text(page, i < s ? '' : m.goals[i], x, y + a + 4 + px * 1.1, w, px, 't', 'color:#c2621a;');
    if (i < s) pic(page, 'star', x + w / 2 - 8, y + a + 4 + px * 1.1, 16, 16);
    if (prize(m, i) && i >= s) keep(v, 'nod', pic(page, 'note_page', x + w - 21, y + a - 19, 23, 26));
  };
  for (let i = 0; i < 4; i++) one(l, i, (i % 2) * w + 3, y0 + Math.floor(i / 2) * h, w - 6, Math.min(h - 44, 60), 13.5);
  const a = Math.min(150, v.h - 90), y = TOP + (v.h - TOP - a - 46) / 2;
  keep(v, 'rays', pic(r, 'rays', PAGE.w / 2 - 86, y + a / 2 - 86, 172, 172));
  one(r, 4, 2, y, PAGE.w - 4, a, 20);
}
const FOOT = 37;
function dishCell(page, d, x, y, w, h, v) {
  const a = h - FOOT - 3, aw = w - 4, b = el(page, x, y, w, h);
  const label = (s, css = '') => text(b, s, 0, a + 3, w, 12.2, 't w', `height:27px;display:flex;align-items:center;justify-content:center;line-height:1.05;${css}`);
  if (d === '+') { tap(b, () => leave()); keep(v, 'bob', pic(b, 't_invent', 2, 2, aw, a - 2)); label('Invente!', 'color:#a3703f;'); return; }
  v.cells.set(d, b); tap(b, () => openDish(d));
  if (d.fresh && !d.known) keep(v, 'bloom', pic(b, 'bloom', w - 24, 0, 26, 26));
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
// A receita: à esquerda o prato grande, o nome, as estrelas e o que o Tiro achou.
function plate(l, d, v) {
  const more = d.known ? 128 : 78, h = v.h, artH = Math.min(140, h - more), top = Math.max(0, (h - artH - more) / 2);
  const tag = v.tag = text(l, d.known ? made(d) : d.secret ? 'Receita secreta' : 'Falta descobrir', 0, top, PAGE.w, 14, 't', 'color:#a3703f;');
  v.artY = top + 20;
  if (d.known) { const n = pic(null, 'rays', PAGE.w / 2 - 82, v.artY + artH / 2 - 82, 164, 164); l.insertBefore(n, tag); keep(v, 'rays', n); }
  { v.art = new Drawing(l, names(d), 2, v.artY, 141, artH, d.known ? 1 : 0, wetOf(d)); if (!d.known) keep(v, 'boil', v.art); }
  if (d.known && !/biscoito|petisco/.test(d.type)) keep(v, 'steam', steam(l, PAGE.w / 2, v.artY + 24));
  const y = v.artY + artH + 6;
  v.name = text(l, d.known ? d.name : 'Que prato é esse?', 1, y, PAGE.w - 2, 15.5, 't w', 'height:36px;display:flex;align-items:center;justify-content:center;line-height:1.08;');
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

// O que se mexe sozinho numa página. Cada peça tem a própria camada: mexer nela não redesenha o resto do livro.
// O que se mexe sozinho numa página. Cada peça tem a própria camada: mexer nela não redesenha o resto do livro.
function keep(v, kind, n) {
  const list = kind === 'steam' ? n : [kind === 'boil' ? n.box : n];
  for (const x of list) x.style.willChange = 'transform,rotate,opacity';
  v.live.push([kind, n]);
}
// Embaixo passa uma onda: um desenho balança de cada vez e os outros descansam.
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
  if (nextBox && pressed !== nextBox) nextBox.style.transform = `translateX(${Math.max(0, Math.sin(t * 3)) * 2.5}px)`;
  if (pressed !== nextB) nextB.style.transform = `translateX(${Math.max(0, Math.sin(t * 3)) * 2.5}px)`;
  let k = 0;
  for (const id in tiles) if (!tiles[id].c._grow) tiles[id].art.sway(wave(t, k++));
  for (const id in shelf) shelf[id].art.sway(wave(t, k++));
}
function steam(parent, x, y, s = 1) {
  const holder = el(parent, x, y, 0, 0); holder.style.transform = `scale(${s})`;
  return [-20, 2, 22].map(dx => { const n = el(holder, dx - 8, -34, 16, 40, '', '<svg width="16" height="40" style="left:0;top:0"><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"/><path d="M8 38 C1 29 15 23 8 14 C3 8 8 4 9 1" fill="none" stroke="#d9bd94" stroke-width="1.6" stroke-linecap="round" opacity=".8"/></svg>'); n.style.opacity = 0; return n; });
}
// A receita secreta é o desenho rasgado em três: cada pedaço achado aparece no lugar dele.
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
function go(to, dir, end) { place = { ...place, dish: null, path: false, ...to }; mark(); if (place.dish) place.dish.fresh = false; turn(dir, end); arrows(); }
function openAt(kind, at = 0, end) { // abre um tipo de prato
  if (busy) return;
  const same = kind === place.kind && !place.items.length, closing = place.dish || place.path;
  if (same && at === place.at && !closing) { if (end) end(); else pop(tiles[kind].c, 1.08); return; }
  const dir = kind !== place.kind ? (KINDS.indexOf(kind) > KINDS.indexOf(place.kind) ? 1 : -1) : closing || at < place.at ? -1 : 1, change = kind !== place.kind;
  if (change) place.kind = kind;
  if (change) buildShelf(true);
  go({ kind, items: [], at }, dir, end);
}
function back() {
  if (busy) return;
  if (place.dish || place.path) return go({ at: place.dish ? spreadOf(place.dish) : 0 }, -1);
  place.items = []; place.at = 0; mark(); refill();
}
function openTitles() { if (!busy) go({ path: true }, 1); }
function openDish(d) { if (!busy) go({ dish: d }, 1); }
function step(dir) {
  if (busy) return;
  if (place.path) return shake(book);
  if (place.dish) { const l = dishesOf(), d = l[l.indexOf(place.dish) + dir]; return d ? go({ dish: d }, dir) : shake(book); }
  const at = place.at + dir;
  if (at < 0 || at >= spreads()) return shake(book);
  go({ at }, dir);
}
function refill() { // a mesma folha com outros pratos: eles pulam para o lugar
  fill(pageL, pageR, view = {}); arrows();
  let i = 0; for (const b of view.cells.values()) { const w = 1 + i++ * 22; b.style.transform = 'scale(.5)'; run(260, p => { b.style.transform = `scale(${.5 + .5 * p})`; }, E.back, w); }
}

// --- Faixa que corre com o dedo -----------------------------------------------------------------------------------------------
// Serve à prateleira dos tipos e à caixa dos ingredientes: cabe tudo, fica parada; não cabe, o dedo leva e ela encaixa.
class Slide {
  constructor(parent, x, y, w, h, stops, gap, moved) {
    this.view = el(parent, x, y, w, h); this.view.style.clipPath = 'inset(-40px 0)';
    this.body = el(this.view, 0, 0, w, h); this.body.style.willChange = 'transform';
    this.stops = stops; this.gap = gap; this.moved = moved; this.x = 0;
    this.view._slide = this; this.at = 0;
  }
  put(x) { this.x = x; this.body.style.transform = `translateX(${-x}px)`; }
  hold() { cut(this.tween); this.from = this.x; }
  drag(dx) { const end = this.stops * this.gap, x = this.from - dx; this.put(x < 0 ? x * .3 : x > end ? end + (x - end) * .3 : x); }
  release(v) { this.to(Math.abs(v) > .25 && this.gap > 200 ? this.at - Math.sign(v) : Math.round((this.x - v * 190) / this.gap)); }
  to(i, ms = 340) {
    this.at = clamp(i, 0, this.stops); cut(this.tween);
    const a = this.x, b = this.at * this.gap;
    if (a !== b) this.tween = run(ms, p => this.put(lerp(a, b, p)));
    if (this.moved) this.moved(this.at);
  }
}

// --- Prateleira: os tipos de prato, cada um com a tigela que já ganhou --------------------------------------------------------------
// Até cinco, todos à vista. Com mais, a prateleira corre para o lado e o próximo já aparece pela metade.
function buildRack() {
  rack = el(stage, 0, boxY, W, RACK_H);
  const many = KINDS.length > 5, gap = many ? W / 5.45 : (W - 12) / 5, stops = many ? Math.ceil(KINDS.length - W / gap + .15) : 0;
  el(rack, -6, -34, W + 12, 78).style.background = 'linear-gradient(rgba(58,22,6,0),rgba(58,22,6,.62) 45%,rgba(48,17,4,.8))'; // o fundo da prateleira, na sombra
  const wood = el(rack, -6, 38, W + 12, 50); wood.style.cssText += `background:url(${ART.rack}) 0 0/216px 50px repeat-x;filter:drop-shadow(0 4px 3px rgba(50,18,2,.45))`;
  kinds = new Slide(rack, 0, 0, W, RACK_H, stops, gap); kinds.edge = many ? 4 : 6;
  tiles = {};
  KINDS.forEach((id, i) => {
    const c = tap(el(kinds.body, kinds.edge + i * gap, 0, gap, RACK_H), () => openAt(id)), f = tiles[id] = { c, i };
    f.light = el(c, gap / 2 - 44, -22, 88, 88); f.light.style.background = 'radial-gradient(circle,rgba(255,240,170,.95),rgba(255,214,90,.5) 45%,rgba(255,214,90,0) 70%)';
    f.paper = el(c, 3, 50, gap - 6, 34); f.paper.style.borderRadius = '11px';
    f.gap = gap; tile(id);
  });
}
function tile(id) { // a tigela do título de agora, o nome e quantos já fez
  const f = tiles[id], m = MASTER[id], n = have(m), s = level(n, m), g = f.gap;
  if (f.in) f.in.remove();
  f.in = el(f.c, 0, 0, g, RACK_H);
  if (!s) el(f.in, g / 2 - 27, 1, 54, 46).style.cssText += 'border-radius:50%;background:radial-gradient(closest-side,#fff4dc 62%,rgba(255,240,210,0))'; // a lápis, com o papel por trás para aparecer
  f.art = new Drawing(f.in, bowl(id, Math.max(0, s - 1)), g / 2 - 30, 1, 60, 46, s ? 1 : 0); f.art.box.style.cssText += 'will-change:rotate;transform-origin:50% 95%';
  f.name = text(f.in, m.name, 0, 53, g, 13.4); f.n = text(f.in, n || '', 0, 68, g, 13);
}

// --- Caixa: os ingredientes que o tipo escolhido aceita -------------------------------------------------------------------------------
// O ingrediente começa a lápis e ganha cor com os pratos feitos com ele; tocar deixa no livro só os que levam aquilo.
// Cabem quinze por página; os próximos vão para a página do lado.
const GRID = { cols: 5, rows: 3, h: 50 };
function buildBox(cx) {
  box = el(stage, cx - 178, boxY + RACK_H + 6, 356, BOX_H - RACK_H + 8);
  pic(box, 'box', 0, 0, 356, BOX_H - RACK_H + 8, 'fill');
  buildShelf();
  mark();
}
function buildShelf(arrive) {
  const m = MASTER[place.kind], list = shelfOf(m), per = GRID.cols * GRID.rows, pages = Math.ceil(list.length / per), gap = pages > 1 ? 61.6 : 66.4, wide = gap - 2.4; // com setas, os cartões dão lugar a elas
  if (goods) goods.view.remove(); if (nextBox) nextBox.remove(); if (prevBox) prevBox.remove(); if (dots) dots.remove(); nextBox = prevBox = dots = null;
  shelf = {};
  goods = new Slide(box, 11, 0, 334, 178, pages - 1, 334, turned);
  list.forEach((i, k) => {
    const page = Math.floor(k / per), n = Math.min(per, list.length - page * per), at = k % per, row = Math.floor(at / GRID.cols), inRow = Math.min(GRID.cols, n - row * GRID.cols);
    const x = page * 334 + (334 - gap * GRID.cols + 2.4) / 2 + (at % GRID.cols + (GRID.cols - inRow) / 2) * gap, high = Math.ceil(n / GRID.cols), y = (pages > 1 ? 13 : 18) + (GRID.rows - high) * GRID.h / 2 + row * GRID.h;
    const c = tap(el(goods.body, x, y, wide, 48), () => pick(i)), f = shelf[i] = { c, page }, u = used(m, i);
    f.paper = el(c, 0, 0, wide, 47, 'card');
    f.art = new Drawing(c, ['i_' + i, 'u_' + i], wide / 2 - 18, 1, 36, 30, Math.min(1, u.n / u.goal)); f.art.box.style.cssText += 'will-change:rotate;transform-origin:50% 90%';
    text(c, ING[i][0], -2, 32, wide + 4, (i === 'peixe_grande' ? 10.4 : i === 'batata_doce' ? 10.6 : 12) * Math.min(1, gap / 65));
    if (arrive && !page) { c.style.transform = 'scale(.5)'; run(260, p => { c.style.transform = `scale(${.5 + .5 * p})`; }, E.back, 1 + (at % 5 + row) * 24); }
  });
  if (pages < 2) return;
  dots = el(box, 178 - pages * 8, 164, pages * 16, 10);
  for (let k = 0; k < pages; k++) el(dots, k * 16 + 3, 0, 10, 10).style.cssText += 'border-radius:50%;border:1.5px solid #5a2c12';
  const side = dir => { const b = tap(el(box, dir < 0 ? -10 : 322, 66, 44, 44), () => goods.to(goods.at + dir)); pic(b, 'tab', 5, 5, 34, 34); chevron(b, 10, 10, dir); return b; };
  prevBox = side(-1); nextBox = side(1); turned(0);
}
function turned(at) {
  if (!dots) return;
  [...dots.children].forEach((n, k) => { n.style.background = k === at ? '#ffd84f' : 'rgba(255,240,210,.45)'; });
  prevBox.style.display = at ? '' : 'none'; nextBox.style.display = at < goods.stops ? '' : 'none';
}
function pick(i) {
  if (busy) return;
  const on = place.items.includes(i), items = on ? place.items.filter(x => x !== i) : [...place.items, i];
  if (!on && !withAll(MASTER[place.kind].dishes, items).length) return shake(shelf[i].c);
  pop(shelf[i].c, 1.16, 320);
  place = { ...place, items, at: 0, dish: null, path: false }; mark(); refill();
}
function mark() {
  const m = MASTER[place.kind];
  for (const id in tiles) {
    const f = tiles[id], on = id === place.kind;
    f.paper.className = on ? 'card on' : ''; f.light.style.opacity = on ? 1 : 0;
    f.name.className = f.n.className = on ? 't' : 't out'; f.n.style.color = on ? '#a3602a' : '#ffe7a6';
    if (on && kinds.stops) { const x = f.i - kinds.at, seen = W / f.gap; if (x < .5) kinds.to(f.i - 1); else if (x > seen - 1.6) kinds.to(Math.ceil(f.i - seen + 2)); }
  }
  for (const i in shelf) {
    const f = shelf[i], on = place.items.includes(i), can = on || withAll(m.dishes, [...place.items, i]).length || (!MORE[m.id] && NEWS.includes(i));
    f.paper.className = 'card' + (on ? ' on' : ''); f.c.style.opacity = can ? 1 : .32;
  }
}


// --- Barra ------------------------------------------------------------------------------------------------------------------
function buildBar(cx) {
  bar = el(stage, 0, H - 78, W, 112);
  pic(bar, 'bar', 0, 0, W, 112, 'fill');
  const list = [['t_cook', 'Cozinhar', () => leave('cook')], ['t_invent', 'Inventar', () => leave()], ['t_book', 'Livro', () => openAt(place.kind)], ['t_skill', 'Habilidades', () => pop(tabFaces.Habilidades)], ['t_out', 'Sair', () => pop(tabFaces.Sair)]];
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

function ribbon([x, y], label, color = '#fff') {
  const w = 60 + label.length * 9.2, n = el(fx, clamp(x - w / 2, 4, W - w - 4), y, w, 46);
  pic(n, 'ribbon', 0, 0, w, 46, 'fill');
  text(n, label, 0, 10, w, 17, 't', `color:${color};-webkit-text-stroke:3.4px #8a1f12;paint-order:stroke fill;`);
  run(2100, p => { const a = Math.min(1, p * 9); n.style.transform = `scale(${E.back(a)})`; n.style.opacity = Math.min(1, (1 - p) * 9); }, E.lin, 0, () => n.remove());
}

// --- Prato novo -------------------------------------------------------------------------------------------------------------
// Quem inventou na cozinha volta ao livro: o desenho ganha cor, o prato entra na folha e a próxima tigela ganha mais cor.
function discover(d) {
  if (place.dish !== d) { go({ dish: d }, 1, () => discover(d)); return; }
  const v = view, to = center(v.art.box), m = MASTER[d.type], was = have(m); busy = true;
  run(200, p => { v.r.style.opacity = 1 - p; }, E.lin, 0, () => { v.r.innerHTML = ''; v.go = null; });
  const rays = pic(null, 'rays', PAGE.w / 2 - 100, v.artY + v.art.box.offsetHeight / 2 - 100, 200, 200);
  v.l.insertBefore(rays, v.l.firstChild); keep(v, 'rays', rays);
  v.art.brush('all', 1, 1150, () => {
    d.known = true; d.stars = 1; d.made = 1; d.when = 1e4 + now; spend(d);
    shown = was;
    const next = view = {}; fill(pageL, pageR, next); pageR.innerHTML = ''; next.go = null;
    run(520, p => { next.art.box.style.transform = `scale(${.86 + .14 * p})`; }, E.spring);
    sparkle(...to, 18, 105); ribbon([to[0], to[1] - 96], KIND[d.type] + (/a$/.test(KIND[d.type]) ? ' nova!' : ' novo!'));
    after(1500, () => { d.fresh = false; go({ items: [], at: 0 }, -1, () => { d.fresh = true; grow(m, was, d); }); });
  });
}
function spend(d) { d.items.forEach(i => { ING[i][1] = Math.max(0, ING[i][1] - 1); }); }
// A conta anda: o prato novo salta, os ingredientes dele e a próxima tigela ganham mais cor.
function grow(m, was, d) {
  const v = view, n = was + 1, cell = v.cells.get(d), up = level(n, m) > level(was, m);
  busy = true;
  keep(v, 'bloom', pic(cell, 'bloom', PAGE.w / 2 - 24, 0, 26, 26));
  pop(cell, 1.3, 520); sparkle(...center(cell), 10, 50);
  d.items.forEach((i, k) => after(260 + k * 200, () => {
    const f = shelf[i], u = used(m, i), a = f.art.whole; if (goods) goods.to(f.page); pop(f.c, 1.22, 480);
    run(480, p => { f.art.whole = lerp(a, Math.min(1, u.n / u.goal), p); f.art.paint(); });
    if (u.n === u.goal) sparkle(...center(f.c), 12, 50);
  }));
  const go = 420 + d.items.length * 200;
  after(go, () => {
    v.count.textContent = amount(n, m); pop(v.count, 1.35, 520); tiles[m.id].n.textContent = n; pop(tiles[m.id].c, 1.14, 480);
    v.next.brush('all', up ? 1 : toNext(n, m), up ? 1100 : 800, () => {
      if (up) return evolve(m, v);
      v.left.textContent = missing(left(n, m)); pop(v.left, 1.25, 480);
      shown = null; busy = false;
    });
    if (up) run(300, p => { v.left.style.opacity = 1 - p; });
  });
}
// Título novo: a tigela pintada salta para o lugar da antiga e a próxima aparece a lápis.
function evolve(m, v) {
  const s = level(have(m), m), a = v.now.box, b = v.next.box, gap = PAGE.x0 - PAGE.x1, mid = center(a);
  shown = null;
  v.live = v.live.filter(([, x]) => x !== v.next && x !== v.now);
  run(260, p => { b.style.transform = `scale(${1 + p * .22})`; if (v.note) v.note.style.opacity = 1 - p; }, E.out);
  run(420, p => { a.style.transform = `scale(${1 - p})`; a.style.opacity = 1 - p; v.title.style.opacity = v.goal.style.opacity = 1 - p; }, E.in, 220);
  run(620, p => { b.style.transform = `translate(${gap * p}px,${-Math.sin(p * Math.PI) * 26}px) scale(${1.22 + Math.sin(p * Math.PI) * .22})`; }, E.io, 330, () => {
    const rays = pic(null, 'rays', PAGE.w / 2 - 92, -28, 184, 184); v.l.insertBefore(rays, v.l.firstChild);
    run(3200, p => { rays.style.transform = `rotate(${p * 60}deg) scale(${Math.min(1, p * 8)})`; rays.style.opacity = Math.min(.8, (1 - p) * 4); }, E.lin, 0, () => rays.remove());
    v.title.textContent = TITLES[s - 1]; run(380, p => { v.title.style.opacity = 1; v.title.style.transform = `scale(${lerp(2, 1, p)})`; }, E.back);
    run(620, p => { b.style.transform = `translate(${gap}px,0) scale(${1.22 - .22 * p})`; }, E.spring);
    sparkle(...mid, 26, 130); after(160, () => sparkle(mid[0] + 60, mid[1] + 20, 14, 90));
    ribbon([W / 2, mid[1] + 62], `${TITLES[s - 1]} ${m.of}!`);
    tile(m.id); mark(); pop(tiles[m.id].c, 1.26, 620); sparkle(...center(tiles[m.id].c), 14, 60);
    after(1900, () => {
      const gift = prize(m, s - 1), had = gift && !gift.known && !gift.open; if (had) { gift.open = true; gift.fresh = true; }
      const next = view = {}; fill(pageL, pageR, next); arrows();
      run(520, p => { next.next.box.style.transform = `scale(${.4 + .6 * p})`; next.next.box.style.opacity = Math.min(1, p * 2); }, E.back);
      if (!had) { busy = false; return; }
      const c = next.cells.get(gift); c.style.opacity = 0;
      fly('note_page', mid, center(c), 46, 760, 120, () => { run(460, p => { c.style.opacity = Math.min(1, p * 2); c.style.transform = `scale(${lerp(1.6, 1, p)})`; }, E.back); sparkle(...center(c), 14, 60); say('Ganhou uma receita secreta!'); busy = false; }, 80);
    });
  });
}

// --- Cozinhar o que já conhece --------------------------------------------------------------------------------------------------
function cook(d) {
  if (busy) return; busy = true; queued++; d.made++; view.tag.textContent = made(d); pop(view.tag, 1.2);
  const from = center(view.art.box);
  spend(d);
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
  if (!d) d = withAll(ideas(MASTER[place.kind]), place.items)[0];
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
  run(460, p => { rack.style.transform = `translateY(${(1 - p) * 50}px)`; }, E.back);
  run(460, p => { box.style.transform = `translateY(${(1 - p) * 90}px)`; }, E.back);
  run(520, p => { book.style.transform = `translateY(${(1 - p) * 70}px) scale(${.86 + .14 * p})`; book.style.opacity = Math.min(1, p * 2.5); }, E.back, 60);
  Object.values(tiles).concat(Object.values(shelf)).forEach((f, i) => { run(260, p => { f.c.style.transform = `translateY(${(1 - p) * 16}px) scale(${.8 + .2 * p})`; }, E.back, 200 + i * 22); });
  let i = 0; for (const b of (view.cells || new Map()).values()) { const w = 330 + (i++) * 45; b.style.opacity = 0; run(300, p => { b.style.opacity = Math.min(1, p * 2); b.style.transform = `scale(${.6 + .4 * p})`; }, E.back, w); }
}

// --- Dedo ------------------------------------------------------------------------------------------------------------------------
let finger = null, pressed = null;
const at = e => { const s = stage.getBoundingClientRect(); return [(e.clientX - s.left) / zoom, (e.clientY - s.top) / zoom]; };
stage.addEventListener('pointerdown', e => {
  if (finger) return;
  const [x, y] = at(e); finger = { id: e.pointerId, x, y, moved: false };
  for (let n = e.target; n && n !== stage; n = n.parentNode) { if (n._tap && !finger.tap) finger.tap = n; if (n._swipe) finger.swipe = n._swipe; }
  for (let n = e.target; n && n !== stage; n = n.parentNode) if (n._slide) { finger.slide = n._slide; n._slide.hold(); }
  finger.t = performance.now(); finger.lx = x; finger.v = 0;
  if (finger.tap && finger.tap.id !== 'screen') { pressed = finger.tap; pressed.style.transform = 'scale(.94)'; }
});
addEventListener('pointermove', e => {
  if (!finger || e.pointerId !== finger.id) return;
  const [x, y] = at(e);
  if (!finger.moved && Math.hypot(x - finger.x, y - finger.y) > 9) { finger.moved = true; finger.x0 = x; if (pressed) pressed.style.transform = ''; pressed = null; }
  if (finger.moved && finger.slide) { const t = performance.now(), dt = Math.max(1, t - finger.t); finger.v = lerp(finger.v, (x - finger.lx) / dt, .5); finger.t = t; finger.lx = x; finger.slide.drag(x - finger.x0); }
});
function lift(e) {
  if (!finger || e.pointerId !== finger.id) return;
  const f = finger, [x] = at(e), dx = x - f.x; finger = null;
  if (pressed) pressed.style.transform = ''; pressed = null;
  if (f.slide && (f.moved || e.type === 'pointercancel')) return f.slide.release(performance.now() - f.t > 90 ? 0 : f.v);
  if (e.type === 'pointercancel') return;
  if (!f.moved) { if (f.tap && f.tap._tap) f.tap._tap(); return; }
  if (f.swipe && Math.abs(dx) > 34) f.swipe(dx < 0 ? 1 : -1);
}
addEventListener('pointerup', lift); addEventListener('pointercancel', lift);
addEventListener('contextmenu', e => e.preventDefault());

let size = '';
// Abre as figuras dos pratos uma por vez, com o livro já na tela, para nenhuma folha engasgar ao virar.
async function warm() { for (const n in ART) { const i = await image(n); if (i.decode) await i.decode().catch(() => {}); await new Promise(ok => setTimeout(ok, 12)); } }
// As figuras vêm dentro da página como texto; viram arquivos na memória uma vez só, para não serem relidas a cada folha.
for (const n in ART) { const [head, body] = ART[n].split(','), raw = atob(body), bytes = new Uint8Array(raw.length); for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i); ART[n] = URL.createObjectURL(new Blob([bytes], { type: head.slice(5, head.indexOf(';')) })); }
const sw = document.getElementById('switch');
sw.addEventListener('click', e => { const b = e.target.closest('button'); if (!b || busy) return; swap(+b.dataset.full); });
function swap(how) { for (const b of sw.children) b.className = +b.dataset.full === how ? 'on' : ''; load(how); dishBank.clear(); queued = 0; shown = null; place = { kind: 'papinha', items: [], at: 0, dish: null, path: false }; view = {}; build(); idle.add(alive); enter(); }
function start() { build(); idle.add(alive); enter(); size = innerWidth + 'x' + innerHeight; }
addEventListener('resize', () => { const s = innerWidth + 'x' + innerHeight; if (s !== size) { size = s; busy = false; build(); idle.add(alive); } });
Promise.all([document.fonts.ready, ...Object.keys(ART).filter(n => /^(base|mask|ing)_/.test(n)).map(n => image(n).then(i => { partBank[n] = i; }))]).then(() => {
  load(1);
  start();
  if (window.FILM) return;
  setTimeout(warm, 900);
  const loop = t => { tick(t); requestAnimationFrame(loop); };
  requestAnimationFrame(loop);
});
