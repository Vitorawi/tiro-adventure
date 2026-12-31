'use strict';
// A lagoa das estrelas: o mapa que desce pela água, os três desafios de cada peixe, os cantos que abrem e os raros.
// A pescaria é a do laboratório, sem mudança. Regras e textos: estrelas.json (PLANO).
{
const P = self.PLANO, Lab = self.Lab, W = 360, MAR = 250;           // MAR: onde começa a água, no mundo do mapa
const FISH = Object.fromEntries(P.fish.map((f) => [f.id, f]));
const RARO = 2, TOTAL = P.fish.length * (3 + RARO), ENTRE = 2850, FOCO = 0.4, PERTO = 128;
const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const rnd = (a, b) => a + Math.random() * (b - a), clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const wait = (ms) => new Promise((r) => setTimeout(r, still ? ms * 0.4 : ms));
const art = (n) => `art/${n}.webp`;
const KEY = 'pesca.cresce.v1';

const novo = () => ({ stars: {}, best: {}, count: {}, pearl: {}, open: 0, coins: 0, tries: 0, luck: 0, visit: null, crown: false, small: 0, night: 'auto', skip: false, hand: true, rod: 0, iscas: null, bestK: {}, bestQ: {}, seen: {}, pronto: false });
let st = novo();
try { st = Object.assign(novo(), JSON.parse(localStorage.getItem(KEY) || '{}')); } catch { /* sem armazenamento */ }
const save = () => { try { localStorage.setItem(KEY, JSON.stringify(st)); } catch { /* sem armazenamento */ } };
const T = self.Tamanho, QUINTAL = 8, META = 25;                   // as 8 do quintal são só um exemplo
const cmAt = (id, k) => Math.round(FISH[id].cm[0] + (FISH[id].cm[1] - FISH[id].cm[0]) * k);
const tiro = () => QUINTAL + total();
const starsOf = (id) => st.stars[id] || [0, 0, 0];
const total = () => P.fish.reduce((n, f) => n + starsOf(f.id).reduce((a, b) => a + b, 0) + (st.pearl[f.id] ? RARO : 0), 0);
const nivel = (id) => starsOf(id)[1] ? 1 : 0;       // quem já pescou bem um peixe passa a encontrar os grandes
const caught = (id) => (st.count[id] || 0) > 0;
const night = () => { if (st.night !== 'auto') return st.night === 'sim'; const h = new Date().getHours(); return h >= 18 || h < 5; };

// ---------------------------------------------------------------- peças

const root = document.getElementById('lagoa-mapa');
function el(tag, cls, parent, html, css) { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; if (css) Object.assign(e.style, css); (parent || root).appendChild(e); return e; }
function pic(name, parent, css, cls) { const e = el('img', cls, parent, undefined, css); e.src = art(name); e.alt = ''; return e; }
function button(cls, parent, html, fn, label) { const b = el('button', cls, parent, html); b.type = 'button'; if (label) b.setAttribute('aria-label', label); b.addEventListener('click', fn); return b; }
const pop = (e, ms = 360, from = 0.3) => e.animate([{ transform: `scale(${from})`, opacity: 0 }, { transform: 'scale(1.12)', opacity: 1, offset: 0.6 }, { transform: 'scale(1)', opacity: 1 }], { duration: still ? 1 : ms, easing: 'ease-out' });
let K = 1, H = 737, top = 0, low = 0;
function fit() {
  const v = Lab.view; K = v.k || Math.min(innerWidth, innerHeight * 0.54) / 360; H = innerHeight / K;
  top = (v.safeTop || 0) / K + 8; low = (v.safeBottom || 0) / K;
  Object.assign(root.style, { height: `${H}px`, transform: `scale(${K}) translateX(-50%)` });
  if (tray) tray.style.setProperty('--baixo', `${low + 10}px`);
  if (bar) bar.style.top = `${top}px`;
}
const place = (e) => { const a = root.getBoundingClientRect(), r = e.getBoundingClientRect(); return [(r.left + r.width / 2 - a.left) / K, (r.top + r.height / 2 - a.top) / K]; };
function fly(name, from, to, size = 30, ms = 640) {
  const e = pic(name, root, { position: 'absolute', left: `${from[0] - size / 2}px`, top: `${from[1] - size / 2}px`, width: `${size}px`, zIndex: 60 });
  const dx = to[0] - from[0], dy = to[1] - from[1];
  return new Promise((r) => { e.animate([{ transform: 'scale(.4)', opacity: 0 }, { transform: `translate(${dx * 0.12}px,${dy * 0.12 + 26}px) scale(1.5) rotate(-14deg)`, opacity: 1, offset: 0.32 }, { transform: `translate(${dx}px,${dy}px) scale(.75) rotate(20deg)`, opacity: 1 }], { duration: still ? 1 : ms, easing: 'cubic-bezier(.5,0,.6,1)' }).onfinish = () => { e.remove(); r(); }; });
}
function sparks(x, y, n = 12, colors = ['#ffe27a', '#fff6c8', '#ffc93c'], parent = root, far = 70) {
  for (let i = 0; i < n; i++) {
    const a = i / n * 6.28 + rnd(-0.2, 0.2), d = rnd(far * 0.5, far), s = rnd(5, 10);
    const e = el('i', 'fx', parent, '', { left: `${x}px`, top: `${y}px`, width: `${s}px`, height: `${s}px`, borderRadius: i % 3 ? '50%' : '3px', background: colors[i % colors.length], zIndex: 61 });
    e.animate([{ transform: 'translate(-50%,-50%) scale(1.2)' }, { transform: `translate(${Math.cos(a) * d}px,${Math.sin(a) * d + 18}px) scale(0) rotate(200deg)` }], { duration: rnd(520, 860), easing: 'cubic-bezier(.2,.7,.4,1)' }).onfinish = () => e.remove();
  }
}
/** As três estrelas do peixe, cada uma com a sua barrinha: pegou, pescou bem, gigante. Barra cheia = estrela. */
function trio(id, parent, on = [0, 0, 0], q = 0, k = 0) {
  const e = el('div', 'trio', parent), cols = ['Pegou', 'Pescou bem', `Gigante ${cmAt(id, T.GIANT)} cm`].map((text, i) => {
    const c = el('div', `col${on[i] ? ' tem' : ''}`, e), star = pic(on[i] ? 'e_star_on' : 'e_star_off', c), fill = el('i', '', el('div', 'fio', c)); el('b', '', c).textContent = text; return { c, star, fill };
  });
  const set = (a, b, c) => [a, b, c].forEach((v, i) => { cols[i].fill.style.width = `${clamp(v, 0, 1) * 100}%`; });
  set(on[0], on[1] ? 1 : q / T.WELL, on[2] ? 1 : k / T.GIANT); return { e, set, cols, stars: cols.map((c) => c.star) };
}
/** O raro do peixe: outra cor e mais duas estrelas. */
function rareRow(id, parent, on = !!st.pearl[id]) {
  const known = caught(id), e = el('div', `raro${on ? ' tem' : ''}${known ? '' : ' nunca'}`, parent, `<img class="p" src="${art('e_rare_3')}" alt=""><img class="f" src="${art(`brilho_${id}`)}" alt=""><b>Raro</b>`);
  const stars = [0, 1].map(() => pic(on ? 'e_star_on' : 'e_star_off', e, undefined, 's')); return { e, stars };
}
// ---------------------------------------------------------------- o mapa

let bar, scroller, world, nodes = {}, gates = [], card = null, busy = false, raf = 0, last = 0, clock = 0;
function build() {
  root.textContent = ''; nodes = {}; gates = []; card = null;
  scroller = el('div', 'rolo'); world = el('div', 'mundo', scroller);
  world.style.height = `${ENTRE}px`;
  pic('margem', world, { left: 0, top: `${MAR - 330}px`, width: '360px', height: '330px' });
  water();
  pic('pier', world, { left: '-8px', top: `${MAR - 86}px`, width: '160px' });
  const pup = el('div', '', world, '', { left: '34px', top: `${MAR - 129}px`, width: '104px', transformOrigin: '50% 100%' });
  const tail = pic('rabo_wag', pup, { position: 'absolute', transformOrigin: '90% 80%' }), dog = pic('tiro_wag', pup, { width: '104px' });
  const A = self.ARTE.tiro_wag, R = self.ARTE.rabo_wag, k = 104 / A.w;
  Object.assign(tail.style, { width: `${R.w * k}px`, left: `${(A.pivot[0] - R.pivot[0]) * k}px`, top: `${(A.pivot[1] - R.pivot[1]) * k}px`, transformOrigin: `${R.pivot[0] * k}px ${R.pivot[1] * k}px` });
  if (!still) { tail.animate([{ transform: 'rotate(-9deg)' }, { transform: 'rotate(15deg)' }], { duration: 260, direction: 'alternate', iterations: Infinity, easing: 'ease-in-out' }); dog.animate([{ transform: 'scale(1,1)' }, { transform: 'scale(1.012,.985)' }], { duration: 900, direction: 'alternate', iterations: Infinity, easing: 'ease-in-out' }); dog.style.transformOrigin = '50% 100%'; }
  world.appendChild(pup);
  // raios de luz, vitórias-régias, pedras: poucos e só nas beiradas
  if (!still) for (const [x, w, d] of [[60, 60, 0], [170, 90, 1.4], [285, 50, 0.7]]) el('i', '', world, '', { left: `${x}px`, top: `${MAR}px`, width: `${w}px`, height: '420px', background: 'linear-gradient(rgba(255,255,220,.45),rgba(255,255,220,0))', transform: 'skewX(-14deg)', transformOrigin: '0 0', animation: `raio 5s ${d}s ease-in-out infinite`, pointerEvents: 'none' });
  pic('e_lily', world, { left: '292px', top: `${MAR - 6}px`, width: '66px', transformOrigin: '50% 0', animation: 'balanca 5s ease-in-out infinite' });
  pic('e_rocks', world, { left: '-34px', top: '506px', width: '112px' });
  pic('e_rocks', world, { left: '276px', top: '828px', width: '118px', transform: 'scaleX(-1)' });
  pic('e_rock_cave', world, { left: '226px', top: '1000px', width: '150px' });
  if (!still) for (let i = 0; i < 9; i++) { const s = rnd(6, 14); el('i', 'bolha', world, '', { left: `${rnd(12, 340)}px`, top: `${380 + i * 105}px`, width: `${s}px`, height: `${s}px`, animationDuration: `${rnd(5, 9)}s`, animationDelay: `${-rnd(0, 8)}s` }); }
  for (const [n, x, y, w, d] of [['e_rock_cave', -40, 1440, 150, 1], ['e_rocks', 268, 1590, 124, -1], ['e_rocks', -40, 1950, 130, 1], ['e_rock_cave', 250, 2230, 150, -1], ['e_rocks', 262, 2400, 128, -1], ['e_rock_cave', -46, 2690, 160, 1]]) pic(n, world, { left: `${x}px`, top: `${y}px`, width: `${w}px`, transform: `scaleX(${d})`, filter: 'brightness(.8)' });
  lineNode();
  for (const f of P.fish) fishNode(f);
  secretNode();
  P.places.forEach((p, i) => { if (i && st.open < i) gateNode(p, i); });
  bar = el('div', 'topo2');
  const m = button('medida', bar, `<img src="${art('e_star_on')}" alt="" style="width:31px"><span class="n"></span><span class="t"><i></i></span><img class="bau" src="${art('e_chest_closed')}" alt="" style="width:35px">`, () => { const g = gates[0]; closeCard(); if (g) shakeGate(g.i); else scrollTo(ENTRE); }, 'Estrelas');
  bar.star = m.firstElementChild;
  bar.dente = button('dente', bar, `<img src="${art('tiro_rosto')}" alt=""><span></span>`, () => { const f = META - tiro(); hint(f > 0 ? `Faltam ${f} para o Tiro crescer` : 'O Tiro pode crescer!', 'e_star_on'); }, 'Estrelas para crescer');
  button('livrinho', bar, `<img src="${art('e_book')}" alt="">`, () => { if (!busy) openBook(); }, 'Almanaque');
  shelf(); paint(); fit(); visitNode();
}
function nextNeed() { const p = P.places[st.open + 1]; return p ? p.need : TOTAL; }
function paint() {
  const n = total(), from = P.places[st.open].need, need = nextNeed();
  bar.querySelector('.n').textContent = `${n}/${need}`;
  bar.querySelector('.t i').style.width = `${clamp((n - from) / (need - from), 0, 1) * 100}%`;
  bar.querySelector('.bau').src = art(st.crown ? 'e_trophy' : st.open + 1 < P.places.length ? 'e_chest_closed' : 'e_trophy');
  const q = Math.min(META, tiro()); bar.dente.querySelector('span').textContent = `${q}/${META}`; bar.dente.style.setProperty('--q', `${q / META * 360}deg`); bar.dente.classList.toggle('pronto', q >= META);
  for (const id in nodes) if (nodes[id].paint) nodes[id].paint();
  for (const g of gates) g.count.textContent = `${Math.min(n, g.need)}/${g.need}`;
  paintShelf();
}
/** A água inteira, do sol ao escuro: o mesmo desenho, com o miolo espelhado para emendar. */
function water() {
  let y = MAR;
  const slice = (from, tall, flip) => { const e = el('div', '', world, '', { left: 0, top: `${y}px`, width: '360px', height: `${tall + 1}px`, overflow: 'hidden', transform: flip ? 'scaleY(-1)' : '' }); pic('agua', e, { position: 'absolute', left: 0, top: `${-from}px`, width: '360px', height: '1200px' }); y += tall; };
  slice(0, 940); for (let i = 0; i < 4; i++) slice(590, 350, i % 2 === 0); slice(940, 260);
  el('div', '', world, '', { left: 0, top: `${MAR + 700}px`, width: '360px', height: `${ENTRE - MAR - 700}px`, background: 'linear-gradient(rgba(3,14,44,0),rgba(3,14,44,.34) 45%,rgba(3,12,40,.6))', pointerEvents: 'none' });
}

// ---------------------------------------------------------------- a vara e até onde a linha desce

let tray = null, line = null, anzol = null, vara = null, hookY = 340, deep = 340, near = [];
const owns = (i) => !P.rods[i].place || st.open >= P.rods[i].place;
/** Até onde a linha desta vara vai hoje: o fim da água dela ou o começo da parte fechada. */
const limit = (i) => Math.min(P.rods[i].to, ...gates.filter((g) => g.y > P.rods[i].from - 100).map((g) => g.y - 34));
const TIP = [214, MAR - 118];
function lineNode() {
  line = el('i', 'linha', world, '', { left: `${TIP[0] - 1}px`, top: `${TIP[1]}px` });
  vara = pic(`vara_${P.rods[st.rod].id}`, world, { left: '104px', top: `${MAR - 77}px`, width: '118px', transformOrigin: '0 50%', transform: 'rotate(-22deg)', zIndex: 2 });
  anzol = el('div', 'anzol', world, '<b class="luz"></b><img alt=""><span></span>', {});
}
function shelf() {
  tray = el('div', 'caixa2');
  P.rods.forEach((r, i) => { const b = button('vara', tray, `<img src="${art(r.icon)}" alt=""><b></b>`, () => pickRod(i), r.name); b.tag = b.querySelector('b'); r.b = b; });
  tray.go = button('verde pesca', tray, '<img alt=""><span class="l">Pescar</span>', castHere, 'Pescar aqui');
}
function paintShelf() {
  if (!tray) return;
  P.rods.forEach((r, i) => { const has = owns(i); r.b.classList.toggle('sem', !has); r.b.classList.toggle('usa', i === st.rod); r.b.tag.innerHTML = has ? r.deep : `<img src="${art('e_star_on')}" alt="">${P.places[r.place].need}`; r.b.setAttribute('aria-label', has ? `${r.name}, ${r.deep}` : `${r.name}, abre com ${P.places[r.place].need} estrelas`); });
  const r = P.rods[st.rod]; tray.go.querySelector('img').src = art(r.bait === 'bait_worm' ? 'e_bait_worm' : r.bait);
  anzol.querySelector('img').src = art(r.bait === 'bait_worm' ? 'e_bait_worm' : r.bait); vara.src = art(`vara_${r.id}`);
}
function useRod(i) { if (st.rod === i) return; st.rod = i; save(); paintShelf(); if (!still) { P.rods[i].b.animate([{ transform: 'translateY(0)' }, { transform: 'translateY(-13px) scale(1.06)' }, { transform: 'translateY(-6px)' }], { duration: 300, easing: 'ease-out' }); vara.animate([{ transform: 'rotate(-60deg)' }, { transform: 'rotate(-16deg)', offset: 0.7 }, { transform: 'rotate(-22deg)' }], { duration: 420, easing: 'ease-out' }); } }
function pickRod(i) {
  if (busy) return; const r = P.rods[i];
  if (!owns(i)) return shakeGate(r.place);
  closeCard(); useRod(i); hand(false);
  const to = deep >= r.from && deep <= limit(i) ? deep : r.from + 40; deep = to; return scrollTo(to - H * FOCO, 760);
}
/** Quem está perto da isca agora (é quem vai aparecer). */
function around() {
  const r = P.rods[st.rod], list = P.fish.filter((f) => f.place <= st.open && nodes[f.id].cy >= r.from - 40 && nodes[f.id].cy <= r.to + 40);
  const hit = list.filter((f) => Math.abs(nodes[f.id].cy - hookY) < PERTO);
  return hit.length ? hit : list.sort((a, b) => Math.abs(nodes[a.id].cy - hookY) - Math.abs(nodes[b.id].cy - hookY)).slice(0, 1);
}
function castHere() {
  if (busy || !near.length) return;
  const bag = near.flatMap((f) => Array(1 + 2 * (3 - starsOf(f.id).reduce((a, b) => a + b, 0))).fill(f.id));   // quem ainda tem estrela vem mais
  cast(bag[Math.floor(Math.random() * bag.length)]);
}
function moveHook(dt) {
  const eye = scroller.scrollTop + H * FOCO;
  if (!busy) for (let i = P.rods.length - 1; i >= 0; i--) if (owns(i) && (i === 0 || eye > P.rods[i].from - 60)) { if (i !== st.rod && !gliding) useRod(i); break; }
  const r = P.rods[st.rod]; deep = clamp(eye, r.from, limit(st.rod));
  hookY += (deep - hookY) * (still ? 1 : 1 - Math.exp(-dt * 9));
  const sway = still ? 0 : Math.sin(clock * 1.7) * 2.5, x = TIP[0];
  line.style.transform = `scaleY(${Math.max(1, hookY - TIP[1] - 6) / 1000})`;
  anzol.style.transform = `translate(${x + sway * 0.4}px,${hookY.toFixed(1)}px)`;
  anzol.querySelector('img').style.transform = `rotate(${sway * 2}deg)`;
  const m = `${Math.max(1, Math.round((hookY - MAR) / 100))} m`; if (anzol.m !== m) { anzol.m = m; anzol.lastChild.textContent = m; }
  const now = around(); if (now.length !== near.length || now.some((f, i) => f !== near[i])) { near = now; for (const id in nodes) nodes[id].e.classList.toggle('perto', near.some((f) => f.id === id)); }
}
function fishNode(f) {
  const e = el('div', 'peixe', world), half = f.size / 2, a = self.ARTE[`peixe_${f.id}`], tall = f.size * a.h / a.w;
  const body = el('div', 'corpo', e, '', { width: `${f.size}px`, left: `${-half}px`, top: `${-tall / 2}px` }), img = pic(`peixe_${f.id}`, body);
  const pips = el('div', 'pips', e, '', { top: `${tall / 2 + 3}px` });
  const hit = button('alvo', e, '', () => tapFish(f.id), f.name);
  const node = { f, e, body, img, pips, hit, x: f.at[0], y: f.at[1], cx: f.at[0], cy: f.at[1], tall, ph: rnd(0, 6), sp: rnd(0.32, 0.46), dir: 1, face: 1, span: Math.min(46, f.at[0] - half - 8, W - 8 - half - f.at[0]) };
  node.paint = () => {
    const open = st.open >= f.place, s = starsOf(f.id);
    e.classList.toggle('sombra', !caught(f.id)); e.classList.toggle('longe', !open);
    pips.innerHTML = s.map((on) => `<img src="${art(on ? 'e_star_on' : 'e_star_off')}" alt="">`).join('') + (caught(f.id) ? `<img class="perola${st.pearl[f.id] ? '' : ' falta'}" src="${art('e_rare_3')}" alt="">` : '');
    hit.setAttribute('aria-label', `${caught(f.id) ? f.name : f.nick}, ${s.reduce((x, y) => x + y, 0)} de 3 estrelas${st.pearl[f.id] ? ', raro pego' : ''}`);
  };
  nodes[f.id] = node;
}
/** O peixe dourado da vovó: só um brilho na toca. */
function secretNode() {
  const e = el('div', 'peixe sombra', world), body = el('div', 'corpo', e, '', { width: '104px', left: '-52px', top: '-33px' });
  pic('peixe_golden', body);
  button('alvo', e, '', () => { if (st.open < 2) return shakeGate(); hint('Segredo da vovó: só vem com a minhoca gorda', 'e_golden_worm'); }, 'Segredo da vovó');
  nodes.golden = { e, body, x: 262, y: 1108, cx: 262, cy: 1096, ph: 2, sp: 0.3, dir: 1, face: 1, span: 26, paint: () => e.classList.toggle('longe', st.open < 2) };
}
function gateNode(p, i) {
  const bottom = i + 1 < P.places.length ? P.places[i + 1].y + 30 : ENTRE;
  const dark = el('div', 'breu', world, '', { top: `${p.y + 34}px`, height: `${bottom - p.y}px` });
  const e = el('div', 'porta', world, '', { top: `${p.y}px` });
  const b = button('placa', e, `<img class="bau" src="${art(p.rod ? P.rods[p.rod].icon : 'e_chest_closed')}" alt=""><div><b>${p.name}</b><span class="conta"><img src="${art('e_star_on')}" alt=""><span></span></span></div>`, () => shakeGate(i), `${p.name}, abre com ${p.need} estrelas`);
  gates.push({ i, p, y: p.y, need: p.need, e, b, dark, count: b.querySelector('.conta span') });
}
function shakeGate(i) {
  const g = gates.find((q) => q.i === i) || gates[0]; if (!g || busy) return;
  closeCard(); scrollTo(g.y - H * 0.42);
  g.b.animate([{ transform: 'translateX(-50%) rotate(0)' }, { transform: 'translateX(-50%) rotate(-5deg)' }, { transform: 'translateX(-50%) rotate(5deg)' }, { transform: 'translateX(-50%) rotate(-3deg)' }, { transform: 'translateX(-50%)' }], { duration: 420 });
  const left = g.need - total();
  hint(left === 1 ? 'Falta só 1 estrela!' : `Faltam ${left} estrelas`, 'e_star_on');
}
let hintNode = null, hintTimer = 0;
function hint(text, icon) {
  hintNode?.remove(); clearTimeout(hintTimer);
  hintNode = el('div', 'dica2', root, `<img src="${art(icon)}" alt="" style="height:26px;display:inline-block;vertical-align:-7px;margin-right:6px">`, { top: `${top + 62}px`, maxWidth: '330px', whiteSpace: 'normal', width: 'max-content', textAlign: 'center' });
  hintNode.append(text); const me = hintNode;
  me.animate([{ opacity: 0, transform: 'translate(-50%,-14px)' }, { opacity: 1, transform: 'translate(-50%,0)' }], { duration: 220 });
  hintTimer = setTimeout(() => me.remove(), 2600);
}
let glide = 0, gliding = false;
function scrollTo(y, ms = 520) {
  const from = scroller.scrollTop, to = clamp(y, 0, ENTRE - H), t0 = performance.now(), me = ++glide; gliding = true;
  if (still || Math.abs(to - from) < 2) { scroller.scrollTop = to; gliding = false; return Promise.resolve(); }
  return new Promise((r) => { const step = (t) => { if (me !== glide) return r(); const k = clamp((t - t0) / ms, 0, 1), e = k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2; scroller.scrollTop = from + (to - from) * e; if (k < 1) requestAnimationFrame(step); else { gliding = false; r(); } }; requestAnimationFrame(step); });
}
function move(t) {
  raf = requestAnimationFrame(move);
  const dt = last ? Math.min(0.05, (t - last) / 1000) : 0; last = t; if (!still) clock += dt;
  moveHook(dt);
  const y0 = scroller.scrollTop - 120, y1 = y0 + H + 240;
  for (const id in nodes) {
    const n = nodes[id]; if (n.cy < y0 || n.cy > y1) continue;
    const held = card && card.id === id, a = clock * n.sp + n.ph;
    if (!held) { n.x = n.cx + Math.sin(a) * n.span; n.y = n.cy + Math.sin(a * 2.3) * 7; const v = Math.cos(a); if (near.length && near.includes(n.f)) n.dir = n.x < TIP[0] ? 1 : -1; else if (Math.abs(v) > 0.12) n.dir = Math.sign(v); }
    n.face += clamp(n.dir - n.face, -dt * 7, dt * 7);
    const s = Math.abs(n.face) < 0.12 ? 0.12 * (n.dir || 1) : n.face;
    n.e.style.transform = `translate(${n.x.toFixed(1)}px,${(n.y + (held ? Math.sin(clock * 2.4) * 3 : 0)).toFixed(1)}px)`;
    n.body.style.transform = `scaleX(${s.toFixed(3)}) rotate(${(Math.sin(clock * 3 + n.ph) * 2.4).toFixed(2)}deg)`;
    n.body.style.setProperty('--s', s < 0 ? -1 : 1);
  }
}

// ---------------------------------------------------------------- o cartão do peixe

function closeCard() { tests.hidden = root.hidden; tray?.classList.remove('some'); if (!card) return; const c = card; card = null; c.e.animate([{ opacity: 1, transform: 'scale(1)' }, { opacity: 0, transform: 'scale(.8)' }], { duration: 140 }).onfinish = () => c.e.remove(); }
async function tapFish(id, shiny) {
  if (busy) return;
  const f = FISH[id], n = nodes[shiny ? 'visit' : id];
  if (st.open < f.place) return shakeGate(f.place);
  if (card && card.id === (shiny ? 'visit' : id)) return;
  closeCard(); tests.hidden = true; hand(false); aviso?.remove(); hintNode?.remove(); tray.classList.add('some');
  const y = clamp(n.y - Math.max(top + 118, H * 0.27), 0, ENTRE - H), sy = n.y - y, e = el('div', `cartao2${shiny ? ' ouro' : ''}`, root, '', { top: `${sy + n.tall / 2 + 40}px` });
  e.style.setProperty('--bx', `${clamp(n.x - 14, 34, 300)}px`);
  card = { id: shiny ? 'visit' : id, e };
  const known = caught(id), best = st.best[id];
  el('h2', '', e).textContent = shiny ? `${f.name} raro!` : known ? f.name : 'Quem será?';
  el('div', 'sub', e).textContent = shiny ? 'Só uma chance hoje!' : known ? `Seu maior: ${best} cm` : f.nick;
  if (shiny) { const b = el('div', 'premio', e, `<img src="${art('e_rare_3')}" alt="">`); for (let i = 0; i < RARO; i++) pic('e_star_on', b); el('b', '', b).textContent = `+${RARO} estrelas`; button('verde', e, `<img src="${art(BAIT[WATER_OF(f)])}" alt=""><span class="l">Pescar</span>`, () => cast(id, true), 'Pescar'); }
  else {
    trio(id, e, starsOf(id), st.bestQ[id] || 0, st.bestK[id] || 0); if (known) rareRow(id, e);
    const d = el('div', 'dupla', e); button('creme', d, `<img src="${art('e_book')}" alt="">Ver mais`, () => openBook(id), `Ver ${known ? f.name : 'o peixe'} no almanaque`);
    button('verde', d, `<img src="${art(BAIT[WATER_OF(f)])}" alt=""><span class="l">Pescar</span>`, () => cast(id), 'Pescar');
  }
  button('fechar', e, `<img src="${art('fechar')}" alt="">`, closeCard, 'Fechar');
  e.animate([{ opacity: 0, transform: 'scale(.72)' }, { opacity: 1, transform: 'scale(1.03)', offset: 0.7 }, { opacity: 1, transform: 'scale(1)' }], { duration: still ? 1 : 260, easing: 'ease-out' });
  scrollTo(y, 380);
}
let handNode = null;
const WATER_OF = (f) => f.place >= 5 ? 2 : f.place >= 3 ? 1 : 0, BAIT = ['e_bait_worm', 'bait_dough', 'bait_lure'];
function hand(on) {
  handNode?.remove(); handNode = null;
  if (!on) return;
  handNode = pic('hand', tray, { position: 'absolute', right: '16px', top: '18px', width: '50px', zIndex: 5 });
  if (!still) handNode.animate([{ transform: 'translate(12px,14px) scale(1.12)' }, { transform: 'translate(0,0) scale(1)' }], { duration: 620, direction: 'alternate', iterations: Infinity, easing: 'ease-in-out' });
}

// ---------------------------------------------------------------- o raro que passa

const VISITA = [398, 716, 930, 1425, 1795, 2200, 2550];
function visitNode() {
  nodes.visit?.e.remove(); delete nodes.visit;
  if (!st.visit) return;
  const f = FISH[st.visit], e = el('div', 'peixe brilho', world), a = self.ARTE[`peixe_${f.id}`], size = f.size * 1.08, tall = size * a.h / a.w;
  const body = el('div', 'corpo', e, '', { width: `${size}px`, left: `${-size / 2}px`, top: `${-tall / 2}px` }); pic(`brilho_${f.id}`, body);
  button('alvo', e, '', () => tapFish(f.id, true), `${f.name} raro`);
  el('div', 'selo', e, `<img src="${art('e_rare_3')}" alt="">Raro +${RARO}<img src="${art('e_star_on')}" alt="">`, { top: `${-tall / 2 - 36}px` });
  const cy = VISITA[f.place];
  nodes.visit = { f, e, body, tall, x: 180, y: cy, cx: 180, cy, ph: 0, sp: 0.62, dir: 1, face: 1, span: 118 };
  if (!still) nodes.visit.timer = setInterval(() => { if (!e.isConnected) return; const s = el('i', 'fx cintila', e, '', { left: `${rnd(-58, 44)}px`, top: `${rnd(-38, 26)}px` }); s.animate([{ transform: 'scale(0)' }, { transform: 'scale(1.1) rotate(60deg)', offset: 0.5 }, { transform: 'scale(0) rotate(120deg)' }], { duration: 800 }).onfinish = () => s.remove(); }, 260);
}
function maybeVisit() {
  if (st.visit) return false;
  st.luck++;
  const pool = P.fish.filter((f) => f.place <= st.open && caught(f.id) && !st.pearl[f.id]); if (!pool.length) return false;
  const never = !Object.keys(st.pearl).length;
  if (never ? st.luck >= P.shiny.first : Math.random() < P.shiny.chance || st.luck >= 8) { st.visit = pool[Math.floor(Math.random() * pool.length)].id; st.luck = 0; return true; }
  return false;
}

// ---------------------------------------------------------------- pescar de verdade

let run = null, swap = [];
function paintShiny(id, on) {
  for (const s of swap) Lab.IMG[s[0]] = s[1]; swap = [];
  if (on) for (const t of ['', '_forca']) { const n = `peixe_${id}${t}`; swap.push([n, Lab.IMG[n]]); Lab.IMG[n] = Lab.IMG[`brilho_${id}${t}`]; }
}
async function cast(id, shiny) {
  if (busy) return;
  closeCard(); run = { id, shiny: !!shiny, night: night() };
  if (shiny) { st.visit = null; }
  save();
  if (st.skip) return fake(id);
  root.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 200 }).onfinish = () => { show(false); toWater(id); };
}
function toWater(id) {
  paintShiny(run.id, run.shiny);
  aviso?.remove(); const f = FISH[id], n = starsOf(id).reduce((a, b) => a + b, 0), w = WATER_OF(f), band = ['raso', 'meio', 'fundo'], open = P.fish.filter((q) => q.place <= st.open && q.id !== id && WATER_OF(q) === w).map((q) => q.id);
  self.ISCAS[0] = P.rods[w].id; useRod(w);
  Lab.callFish(id, n === 0 && f.place === 0 ? 'calmo' : 'normal');
  const other = open[Math.floor(Math.random() * open.length)] || id, mix = (run.shiny || id === 'cascudo' || other === 'cascudo' ? [id] : [id, other]).map((q) => ({ id: q }));
  const [y0, y1] = [[118, 300], [430, 610], [745, 920]][w], fish = { raso: [{ id: 'lambari' }], meio: [{ id: 'carpa' }, { id: 'pacu' }], fundo: [{ id: 'pintado' }] }; fish[band[w]] = mix;
  Lab.lago.stock({ fish, prizes: [[70, 0], [292, 0.18], [80, 0.62], [286, 0.82], [180, 1]].map(([x, k]) => ({ x, y: y0 + (y1 - y0) * k })) });
}
/** Para conferir a progressão sem pescar: resultado sorteado. */
function fake(id) {
  const win = Math.random() < 0.9;
  finish({ id, won: win, knots: Math.random() < 0.55 ? 3 : 2, lost: 0, quick: Math.random() < 0.6, calm: Math.random() < 0.6, bubbles: Math.floor(rnd(0, 4)), q: win ? rnd(0.35, 1) : rnd(0.1, 0.5) });
}
let feito = null;
function fim(duel, called) {
  if (feito === duel) return; feito = duel;
  const r = called ? called.data : {}, s = duel.stars();
  finish({ id: duel.id, won: duel.state === 'won', knots: s, quick: !!r.perfectHook, calm: (r.scares || 0) === 0 && (r.spat || 0) === 0, bubbles: (r.prizes || 0) + (duel.prizes || 0), q: Lab.grow.k, weak: Lab.grow.weak, why: duel.lastFail });
}
const DICA = { red: 'Vermelha? Tire o dedo mais rápido', taps: 'No azul, bata mais rápido', follow: 'Na dourada, siga a patinha' };
const WHY = { off: 'Siga a patinha com o dedo', edge: 'Leve ele de volta para o verde', red: 'Ficou vermelha? Tire o dedo', free: 'Dourada? Segure e siga', idle: 'Grudou? Sacuda sem parar' };
function finish(r) {
  const f = FISH[r.id]; st.tries++;
  if (!f) { show(true); return; }
  const lv = nivel(r.id); r.q = clamp(r.q ?? r.k ?? 0, 0, 1); r.k = clamp(T.sizeOf(r.q, lv), 0.02, 1); r.lv = lv;
  if (r.won) {
    r.cm = cmAt(r.id, r.k); r.prevK = st.bestK[r.id];
    const had = starsOf(r.id).slice(); r.had = had; r.got = T.starsOf(r.q, lv); r.now = r.got.map((g, i) => had[i] || g);
    r.first = !caught(r.id); r.prev = st.best[r.id] || 0; r.shiny = run.shiny && r.id === run.id;
    st.stars[r.id] = r.now; st.count[r.id] = (st.count[r.id] || 0) + 1; st.best[r.id] = Math.max(r.prev, r.cm); st.bestK[r.id] = Math.max(r.prevK || 0, r.k); st.bestQ[r.id] = Math.max(st.bestQ[r.id] || 0, r.q);
    if (r.shiny) st.pearl[r.id] = 1;
  }
  paintShiny('', false); save(); show(true); party(r);
}

// ---------------------------------------------------------------- peguei!

function party(r) {
  const f = FISH[r.id], e = el('div', 'festa'), won = r.won; busy = true; tests.hidden = true; hand(false);
  pic('agua_raso', e, {}, 'fundo');
  const mid = clamp(H * 0.27, 160, 214) + top * 0.4, a = self.ARTE[`peixe_${r.id}`], w = Math.min(224, 150 * a.w / a.h), h = w * a.h / a.w;
  if (won) pic('e_rays', e, { top: `${mid - 210}px` }, 'raios');
  const title = el('div', 'contorno', e, '', { position: 'absolute', left: 0, right: 0, top: `${top + 8}px`, textAlign: 'center', fontSize: '34px', fontWeight: 700 });
  title.textContent = !won ? 'Escapou!' : r.shiny ? `${f.name} raro!` : r.first ? `${f.name}!` : f.name;
  const fish = pic(`${r.shiny ? 'brilho' : 'peixe'}_${r.id}`, e, { left: `${180 - w / 2}px`, top: `${mid - h / 2}px`, width: `${w}px` }, 'bicho');
  if (!still) fish.animate(won ? [{ transform: 'translateY(160px) scale(.4) rotate(-40deg)', opacity: 0 }, { transform: 'translateY(-26px) scale(1.12) rotate(9deg)', opacity: 1, offset: 0.55 }, { transform: 'scale(1) rotate(0)', opacity: 1 }] : [{ transform: 'none' }, { transform: 'translateX(-30px) rotate(6deg)', offset: 0.3 }, { transform: 'translate(330px,-40px) rotate(-14deg)' }], { duration: won ? 620 : 1300, easing: 'ease-out', fill: 'forwards' }).onfinish = () => { if (won) fish.animate([{ transform: 'rotate(-3deg)' }, { transform: 'rotate(3deg) translateY(-5px)' }], { duration: 900, direction: 'alternate', iterations: Infinity, easing: 'ease-in-out' }); };
  const sheet = el('div', 'folha2', e, '', { bottom: `${low + 14}px` });
  if (!still) sheet.animate([{ transform: 'translateY(110%)' }, { transform: 'translateY(-8px)', offset: 0.75 }, { transform: 'none' }], { duration: 420, delay: won ? 240 : 0, fill: 'backwards', easing: 'ease-out' });
  const go = () => { e.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 200 }).onfinish = () => { e.remove(); busy = false; tests.hidden = false; back(r); }; };
  const again = () => { e.remove(); busy = false; if (r.won && (r.shiny || r.now.some((n, i) => n && !r.had[i]))) { back(r).then(() => { if (!card && !root.hidden) cast(r.id, false); }); return; } cast(r.id, false); };
  if (!won) {
    pic('tiro_sad', e, { position: 'absolute', left: '72px', top: `${mid - 20}px`, width: '216px' });
    el('div', '', sheet, '', { fontSize: '19px', textAlign: 'center', margin: '6px 0 14px' }).textContent = run.shiny ? `${WHY[r.why] || 'Foi por pouco!'}. Ele volta outro dia!` : `Já estava com ${cmAt(r.id, r.k)} cm! ${WHY[r.why] || ''}`;
    const d = el('div', 'dupla', sheet);
    button('creme', d, 'Lagoa', go); button('verde', d, '<span class="l">De novo</span>', again);
    if (run.shiny) d.querySelector('.verde').remove(), d.style.gridTemplateColumns = '1fr';
    return;
  }
  if (r.first) { const s = el('div', 'diz', e, '', { left: '18px', top: `${mid + h / 2 + 6}px` }); s.textContent = f.says; s.style.display = H < 660 ? 'none' : ''; s.style.left = 'auto'; s.style.right = '16px'; s.style.top = `${mid - h / 2 - 48}px`; pop(s, 380); }
  const val = el('div', 'grande', sheet), box = trio(r.id, sheet), rare = r.shiny ? rareRow(r.id, sheet, false) : null, fala = el('div', 'falta', sheet);
  const fresh = r.now.map((n, i) => n && !r.had[i]), novo = fresh.some(Boolean) || r.shiny; box.set(0, 0, 0);
  const d = el('div', 'dupla', sheet); d.style.visibility = 'hidden';
  if (r.shiny || (novo && r.now[2])) { d.style.gridTemplateColumns = '1fr'; button('verde', d, '<span class="l">Oba!</span>', go); }
  else { button('creme', d, 'Lagoa', go); button('verde', d, '<span class="l">De novo</span>', again); }
  (async () => {
    await wait(620);
    const t0 = performance.now(), dur = still ? 1 : 500 + 800 * r.k, lit = [0, 0, 0], full = [1, T.WELL, T.GIANT];
    const light = (s, on) => { s.src = art('e_star_on'); s.animate([{ transform: 'scale(3) rotate(-50deg)', opacity: 0 }, { transform: 'scale(1.3)', opacity: 1, offset: 0.7 }, { transform: 'scale(1)' }], { duration: still ? 1 : 340 }); on.classList.add('tem'); const [x, y] = place(s); sparks(x, y, 12); };
    val.textContent = `${cmAt(r.id, 0)} cm`;
    await new Promise((ok) => { const step = (t) => {
      const p = clamp((t - t0) / dur, 0, 1), m = 1 - Math.pow(1 - p, 2), now = [1, r.q * m, r.k * m]; box.set(Math.min(1, p * 4), now[1] / T.WELL, now[2] / T.GIANT); val.textContent = `${cmAt(r.id, now[2])} cm`;
      if (!still) fish.style.scale = 0.72 + 0.4 * now[2];
      for (let i = 0; i < 3; i++) if (!lit[i] && r.got[i] && now[i] >= full[i] - 0.001 && p > 0.2) { lit[i] = 1; light(box.stars[i], box.cols[i].c); }
      p < 1 ? requestAnimationFrame(step) : ok(); }; requestAnimationFrame(step); });
    if (rare) for (const s of rare.stars) { await wait(260); light(s, rare.e); }
    const miss = Math.max(1, cmAt(r.id, T.GIANT) - r.cm), perto = r.q > T.WELL - 0.07;
    fala.textContent = r.shiny ? `O raro vale +${RARO} estrelas!` : r.got[2] ? (r.prev && r.cm > r.prev ? 'Gigante! Recorde novo!' : 'Gigante!') : fresh[1] ? 'Agora vêm os grandões!' : r.got[1] ? `${miss === 1 ? 'Faltou' : 'Faltaram'} ${miss} cm para o Gigante!` : perto ? 'Quase pescou bem!' : DICA[r.weak] || DICA.follow;
    pop(fala, 300, 0.7); await wait(r.got[2] || r.shiny ? 700 : 350);
    d.style.visibility = ''; if (!still) pop(d, 260, 0.7);
  })();
}

// ---------------------------------------------------------------- de volta ao mapa: as estrelas contam e o canto abre

async function back(r) {
  if (!r || !r.won) { if (maybeVisit()) await arrive(); save(); return; }
  busy = true;
  const n = nodes[r.id], before = r.had;
  st.stars[r.id] = before; if (r.first) st.count[r.id] = 0; const pearl = st.pearl[r.id]; if (r.shiny) delete st.pearl[r.id];
  paint(); st.stars[r.id] = r.now; if (r.first) st.count[r.id] = 1; if (r.shiny) st.pearl[r.id] = pearl;
  const y = clamp(n.y - H * 0.38, 0, ENTRE - H); await scrollTo(y, 420);
  if (r.first) { n.e.classList.remove('sombra'); sparks(n.x, n.y - scroller.scrollTop, 14, ['#fff', '#bdf0ff', '#ffe27a']); if (!still) n.img.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.35)' }, { transform: 'scale(1)' }], { duration: 480 }); await wait(420); }
  for (let i = 0; i < 3; i++) if (r.now[i] && !before[i]) {
    const p = n.pips.children[i]; p.src = art('e_star_on'); pop(p, 260); const at = place(p);
    fly('e_star_on', at, place(bar.star), 34, 700).then(() => { bump(bar.star); return fly('e_star_on', place(bar.star), place(bar.dente.firstElementChild), 24, 420); }).then(() => { bump(bar.dente); });
    await wait(260);
  }
  if (r.shiny) for (let i = 0; i < RARO; i++) {
    const p = n.pips.lastElementChild; p.classList.remove('falta'); pop(p, 260); const at = place(p);
    fly('e_star_on', at, place(bar.star), 34, 700).then(() => { bump(bar.star); return fly('e_star_on', place(bar.star), place(bar.dente.firstElementChild), 24, 420); }).then(() => { bump(bar.dente); });
    await wait(260);
  }
  await wait(1000); paint();
  let p = P.places[st.open + 1];
  if (p && total() >= p.need) while (p && total() >= p.need) { await openGate(p); p = P.places[st.open + 1]; }
  else if (!p && total() >= TOTAL && !st.crown) await crown();
  if (!st.pronto && tiro() >= META) await cresce();
  if (maybeVisit()) await arrive();
  save(); busy = false;
}
const bump = (e) => e.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.4) rotate(-10deg)' }, { transform: 'scale(1)' }], { duration: 300 });
async function openGate(p) {
  const g = gates.shift(); await wait(350);
  await scrollTo(g.y - H * 0.4, 800);
  const chest = g.b.querySelector('.bau'), at = place(chest);
  bump(g.b.querySelector('.conta')); await wait(320);
  const rod = p.rod ? P.rods[p.rod] : null, big = el('div', '', root, `<img src="${art(rod ? rod.icon : 'e_chest_closed')}" alt="" style="width:112px">`, { position: 'absolute', left: `${at[0] - 56}px`, top: `${at[1] - 56}px`, zIndex: 40, width: '112px' });
  chest.style.visibility = 'hidden';
  const cx = 180 - at[0], cy = H * 0.3 - at[1];
  g.e.classList.add('aberta'); g.dark.classList.add('some'); sparks(180, H * 0.44, 16, ['#fff', '#bdf0ff', '#8ee06a'], root, 130);
  await big.animate([{ transform: 'scale(.4)' }, { transform: `translate(${cx}px,${cy}px) scale(1.15)` }], { duration: still ? 1 : 620, easing: 'cubic-bezier(.3,1.3,.5,1)', fill: 'forwards' }).finished;
  await big.animate([0, -9, 9, -9, 9, 0].map((q) => ({ transform: `translate(${cx}px,${cy}px) scale(1.15) rotate(${q}deg)` })), { duration: still ? 1 : 520 }).finished;
  if (!rod) big.firstElementChild.src = art('e_chest_open'); const mid = [180, H * 0.3]; sparks(mid[0], mid[1], 20, undefined, root, 120);
  st.open++; st.coins += p.coins; save();
  const gift = el('div', 'contorno', root, `<img src="${art('e_coin')}" alt="" style="width:40px;display:inline-block;vertical-align:-9px"> +${p.coins} ${p.gift ? `&nbsp;<img src="${art(p.gift.icon)}" alt="" style="height:44px;display:inline-block;vertical-align:-12px"> ${p.gift.n > 1 ? `+${p.gift.n}` : p.gift.name}` : `<br><span style="font-size:30px">${rod.name}!</span>`}`, { position: 'absolute', left: 0, right: 0, textAlign: 'center', top: `${mid[1] + 66}px`, fontSize: '27px', fontWeight: 700, zIndex: 41 });
  pop(gift, 420); await wait(1500);
  if (rod) { const t = place(rod.b); await big.animate([{ transform: `translate(${cx}px,${cy}px) scale(1.15)` }, { transform: `translate(${t[0] - at[0]}px,${t[1] - at[1]}px) scale(.4)` }], { duration: still ? 1 : 620, easing: 'cubic-bezier(.5,0,.6,1)', fill: 'forwards' }).finished; useRod(p.rod); paintShelf(); sparks(t[0], t[1], 14); }
  for (const q of [gift, big]) q.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 260 }).onfinish = () => q.remove();
  const next = P.fish.filter((f) => f.place === st.open);
  await scrollTo((next[0].at[1] + next[next.length - 1].at[1]) / 2 - H * 0.42, 900);
  for (const f of next) { const n = nodes[f.id]; n.paint(); const y = n.y - scroller.scrollTop; sparks(n.x, y, 10, ['#fff', '#bdf0ff']); if (!still) n.img.animate([{ transform: 'scale(.3)' }, { transform: 'scale(1.2)', offset: 0.7 }, { transform: 'scale(1)' }], { duration: 460 }); await wait(280); }
  g.e.remove(); g.dark.remove(); paint();
  hint(next.length > 1 ? `${next.length} peixes novos!` : 'Um peixe raro!', 'bubbles');
}
/** Juntou as estrelas do crescer (quintal + lagoa). */
async function cresce() {
  st.pronto = true; save(); await wait(300);
  const t = el('div', 'veu', root, '', { position: 'absolute', inset: 0, zIndex: 40, display: 'grid', placeItems: 'center', alignContent: 'center' });
  pic('e_rays', t, { position: 'absolute', width: '460px', animation: 'gira 24s linear infinite', opacity: 0.9 }); const c = pic('tiro_inteiro', t, { width: '170px', position: 'relative' });
  el('div', 'contorno', t, 'Estrelas completas!', { position: 'relative', fontSize: '32px', fontWeight: 700, margin: '10px 0 2px' }); el('div', 'contorno', t, 'Mais perto do Dentinhos', { position: 'relative', fontSize: '20px' });
  pop(c, 600); for (let i = 0; i < 4; i++) { sparks(rnd(70, 290), rnd(H * 0.25, H * 0.6), 16, ['#ffe27a', '#ff9dab', '#9be15a', '#8edcff'], root, 100); await wait(420); }
  await wait(1100); t.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 300 }).onfinish = () => t.remove(); paint();
}
/** Aviso no começo da briga: o que vale estrela agora. Aparece pouco e some ao segurar. */
let aviso = null;
function apresenta(duel) {
  aviso?.remove(); aviso = null; const id = duel.id; if (!FISH[id] || st.skip) return;
  const rare = run?.shiny && run.id === id, lv = nivel(id), key = lv ? `${id}_g` : 'bem', times = st.seen[key] || 0;
  if (!rare && times >= (lv ? 1 : 2)) return;
  if (!rare) { st.seen[key] = times + 1; save(); }
  const [icon, big, small] = rare ? ['e_rare_3', 'Peixe raro!', `Vale +${RARO} estrelas`] : lv ? ['e_star_on', 'Ele pode vir gigante!', `${cmAt(id, T.GIANT)} cm vale a 3ª estrela`] : ['e_star_on', 'Pesque bem!', 'Encha a barra até a estrela'];
  const e = aviso = el('div', 'aviso', document.body, `<img src="${art(icon)}" alt=""><div><b>${big}</b><span>${small}</span></div>`, { transform: `translateX(-50%) scale(${K})` });
  const off = () => { if (aviso !== e) return; aviso = null; clearInterval(t); e.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 220 }).onfinish = () => e.remove(); };
  const t = setInterval(() => { if (Lab.mode !== 'fight' || Lab.duel !== duel || (duel.phase !== 'wait' && performance.now() - nasceu > 3400)) off(); }, 80), nasceu = performance.now();
}
async function crown() {
  st.crown = true; st.coins += P.crown.coins; save(); await wait(300);
  const t = el('div', '', root, '', { position: 'absolute', inset: 0, zIndex: 40, display: 'grid', placeItems: 'center', alignContent: 'center' });
  pic('e_rays', t, { position: 'absolute', width: '460px', animation: 'gira 24s linear infinite', opacity: 0.8 }); const c = pic('e_trophy', t, { width: '150px', position: 'relative' });
  el('div', 'contorno', t, 'Mestre da lagoa!', { position: 'relative', fontSize: '36px', fontWeight: 700, margin: '8px 0' });
  el('div', 'contorno', t, `<img src="${art('e_coin')}" alt="" style="width:36px;display:inline-block;vertical-align:-9px"> +${P.crown.coins} &nbsp;<img src="${art(P.crown.float)}" alt="" style="height:52px;display:inline-block;vertical-align:-16px"> ${P.crown.name}`, { position: 'relative', fontSize: '21px' });
  pop(c, 600); for (let i = 0; i < 4; i++) { sparks(rnd(70, 290), rnd(H * 0.25, H * 0.6), 16, ['#ffe27a', '#ff9dab', '#9be15a', '#8edcff'], root, 100); await wait(420); }
  await wait(900); t.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 300 }).onfinish = () => t.remove(); paint();
}
async function arrive() {
  visitNode(); const n = nodes.visit; await scrollTo(n.cy - H * 0.42, 700);
  if (!still) n.body.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 500 });
  sparks(n.x, n.y - scroller.scrollTop, 14); hint('Um raro apareceu!', 'e_rare_3');
}

// ---------------------------------------------------------------- o almanaque

let livro = null;
const AGUAS = [['Raso', 'agua_raso'], ['Meio', 'agua_meio'], ['Fundo', 'agua_fundo']];
const fish3 = (id, cls, parent) => { const i = pic(`peixe_${id}`, parent, undefined, `bx ${cls || ''}`); if (!caught(id)) i.classList.add('nunca'); return i; };
function closeBook(quiet) { if (!livro) return; const l = livro; livro = null; tests.hidden = root.hidden; if (quiet || still) return l.remove(); l.animate([{ transform: 'none' }, { transform: 'translateY(100%)' }], { duration: 220, easing: 'ease-in' }).onfinish = () => l.remove(); }
/** Sem peixe: a lista das três águas. Com peixe: a página dele. */
function openBook(id) {
  const from = !!livro; closeCard(); hintNode?.remove(); hand(false); tests.hidden = true;
  if (!livro) { livro = el('div', 'livro'); if (!still) livro.animate([{ transform: 'translateY(100%)' }, { transform: 'none' }], { duration: 300, easing: 'cubic-bezier(.2,.9,.3,1)' }); }
  livro.textContent = ''; livro.style.paddingTop = `${top}px`; id ? page(id, from) : index();
}
function index() {
  const h = el('div', 'cab', livro, `<img src="${art('e_book')}" alt=""><b>Almanaque</b><span>${P.fish.filter((f) => caught(f.id)).length} de ${P.fish.length}</span>`);
  button('sair', h, `<img src="${art('fechar')}" alt="">`, () => closeBook(), 'Fechar');
  const list = el('div', 'lista', livro);
  AGUAS.forEach(([name], w) => {
    const band = el('div', `faixa a${w}`, list, `<b>${name}</b>`), g = el('div', 'grade', band);
    for (const f of P.fish.filter((q) => WATER_OF(q) === w)) {
      const c = button(`cel${st.open < f.place ? ' longe' : ''}`, g, '', () => openBook(f.id), caught(f.id) ? f.name : f.nick); fish3(f.id, '', c);
      el('div', 'pips', c, st.open < f.place ? `<img src="${art('e_star_on')}" alt=""><b>${P.places[f.place].need}</b>` : starsOf(f.id).map((on) => `<img src="${art(on ? 'e_star_on' : 'e_star_off')}" alt="">`).join('') + `<img class="${st.pearl[f.id] ? '' : 'falta'}" src="${art('e_rare_3')}" alt="">`);
    }
  });
}
function page(id, turn) {
  const f = FISH[id], known = caught(id), open = st.open >= f.place, w = WATER_OF(f), i = P.fish.indexOf(f), go = (d) => openBook(P.fish[(i + d + P.fish.length) % P.fish.length].id);
  const win = el('div', `vidro a${w}`, livro, '', { height: `${clamp(H * 0.25, 150, 200)}px` }), big = fish3(id, 'grandao', win); if (!known) el('i', 'q', win, '?');
  if (!still) big.animate([{ translate: '0 -4px', rotate: '-2deg' }, { translate: '0 5px', rotate: '2deg' }], { duration: 1500, direction: 'alternate', iterations: Infinity, easing: 'ease-in-out' });
  button('volta', win, `<img src="${art('e_book')}" alt="">Todos`, () => openBook(), 'Todos os peixes'); button('sair', win, `<img src="${art('fechar')}" alt="">`, () => closeBook(), 'Fechar');
  button('seta e', win, '‹', () => go(-1), 'Peixe anterior'); button('seta d', win, '›', () => go(1), 'Próximo peixe');
  const b = el('div', 'corpo2', livro);
  el('div', 'nome', b, `<b>${known ? f.name : 'Quem será?'}</b><span>${known ? `Seu maior: ${st.best[id]} cm` : f.nick}</span>`);
  trio(id, b, starsOf(id), st.bestQ[id] || 0, st.bestK[id] || 0); rareRow(id, b);
  const onde = el('div', 'onde', b), r = P.rods[w]; for (const [icon, text] of [[r.icon, r.deep], [BAIT[w], ['Minhoca', 'Massinha', 'Isca artificial'][w]], ['e_float_stars', `${Math.round((f.at[1] - MAR) / 100)} m`]]) el('div', '', onde, `<img src="${art(icon)}" alt=""><b>${text}</b>`);
  const tips = el('div', 'dicas', b); for (const [k, text] of [['Para chamar', f.tip], ['Na briga', f.win]]) el('div', '', tips, `<b>${k}</b><span>${text}</span>`);
  if (known) el('p', '', b, f.fact);
  const d = el('div', 'dupla pe', livro, '', { paddingBottom: `${low + 14}px` });
  button('creme', d, 'Onde está', () => { closeBook(); open ? tapFish(id) : shakeGate(f.place); }, 'Ver na lagoa');
  if (open) button('verde', d, `<img src="${art(BAIT[w])}" alt=""><span class="l">Pescar</span>`, () => { closeBook(); cast(id); }, 'Pescar');
  else el('div', 'abre', d, `Abre com <img src="${art('e_star_on')}" alt=""> ${P.places[f.place].need}`);
  if (turn && !still) for (const q of [big, b]) q.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 200 });
}

// ---------------------------------------------------------------- entrar e sair

const tests = document.createElement('div'); tests.id = 'provas'; document.body.appendChild(tests);
function testBar() {
  tests.textContent = '';
  const b = (t, on, fn) => { const q = el('button', '', tests); q.type = 'button'; q.textContent = t; if (on !== null) q.setAttribute('aria-pressed', String(on)); q.addEventListener('click', fn); };
  b('Teste: pular a pescaria', st.skip, () => { st.skip = !st.skip; save(); testBar(); });
  b('Chamar um raro', null, async () => { if (busy || st.visit) return; const pool = P.fish.filter((f) => f.place <= st.open && !st.pearl[f.id]); if (!pool.length) return; closeCard(); st.visit = pool[Math.floor(Math.random() * pool.length)].id; save(); await arrive(); });
  b('Recomeçar', null, () => { if (busy) return; st = Object.assign(novo(), { skip: st.skip }); save(); build(); scroller.scrollTop = 0; hookY = 340; hand(true); testBar(); });
}
function show(on) {
  root.hidden = !on; tests.hidden = !on; api.aberto = on;
  if (on) { fit(); last = 0; cancelAnimationFrame(raf); raf = requestAnimationFrame(move); visitNode(); paint(); } else cancelAnimationFrame(raf);
}
const api = self.Estrelas = {
  aberto: false, fim, apresenta, nivel, openBook, get raro() { return !!run?.shiny && !api.aberto; }, faixa: (id) => FISH[id]?.cm,
  voltou() { if (!api.aberto && api.on) { paintShiny('', false); show(true); save(); } },
  get st() { return st; }, finish, tapFish, cast, get busy() { return busy; }, set run(v) { run = v; },
};
addEventListener('resize', () => requestAnimationFrame(fit));
api.on = true; build(); show(true); testBar(); if (!total()) hand(true);
}
