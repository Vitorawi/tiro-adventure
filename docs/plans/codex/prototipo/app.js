"use strict";
/* Caderno do Tiro: protótipo de tocar. Uma regra só: a lápis = ainda não conheceu; colorido = já teve. */
const D = window.D, L = 360, BARRA = 74;
const palco = document.getElementById("palco"), livro = document.getElementById("livro"), barra = document.getElementById("barra"), ar = document.getElementById("ar");
const calmo = matchMedia("(prefers-reduced-motion:reduce)").matches;
let H = 700, esc = 1;

/* ------------------------------------------------ base */
function medir() {
  esc = Math.min(innerWidth / L, innerHeight / 560);
  H = Math.min(innerHeight / esc, 820);
  palco.style.height = H + "px";
  palco.style.transform = `translate(${(innerWidth - L * esc) / 2}px,${(innerHeight - H * esc) / 2}px) scale(${esc})`;
}
function el(classe, pai, css = {}, tag = "div") {
  const e = document.createElement(tag);
  if (classe) e.className = classe;
  for (const k in css) e.style[k] = typeof css[k] === "number" && k !== "opacity" && k !== "zIndex" ? css[k] + "px" : css[k];
  if (pai) pai.appendChild(e);
  return e;
}
const espera = ms => new Promise(r => setTimeout(r, calmo ? Math.min(ms, 60) : ms));
function anim(e, quadros, ms = 300, op = {}) {
  const a = e.animate(quadros, { duration: calmo ? 1 : ms, easing: "cubic-bezier(.22,.8,.3,1)", fill: "both", ...op, delay: calmo ? 0 : op.delay || 0 });
  return a.finished.catch(() => 0).then(() => a);
}
const mola = "cubic-bezier(.34,1.56,.64,1)";
const pula = (e, atraso = 0, ms = 380) => anim(e, [{ transform: "scale(0)", opacity: 0 }, { opacity: 1, offset: .4 }, { transform: "none", opacity: 1 }], ms, { delay: atraso, easing: mola, fill: "backwards" });
let arrastou = false;
function toque(e, fn) {
  e.addEventListener("pointerdown", () => e.classList.add("aperta"));
  for (const n of ["pointerup", "pointerleave", "pointercancel"]) e.addEventListener(n, () => e.classList.remove("aperta"));
  e.addEventListener("click", ev => { ev.stopPropagation(); if (!arrastou && !ocupado) fn(ev); });
  return e;
}
function caixa(e) {
  const a = e.getBoundingClientRect(), b = palco.getBoundingClientRect();
  return { x: (a.left - b.left) / esc, y: (a.top - b.top) / esc, w: a.width / esc, h: a.height / esc };
}
const imagens = {};
function imagem(src) {
  if (!imagens[src]) imagens[src] = new Promise(r => { const i = new Image(); i.onload = () => r(i); i.onerror = () => r(null); i.src = "arte/" + src + ".webp"; });
  return imagens[src];
}

/* ------------------------------------------------ tinta: o pincel vai e volta, com a beirada torta da aquarela */
const MW = 72, MH = 47, mapas = {};
function mapaTinta(semente) {
  if (mapas[semente]) return mapas[semente];
  let s = semente * 7919 + 13;
  const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
  const grade = [5, 11, 22].map(n => ({ n, v: Array.from({ length: (n + 2) * (n + 2) }, r) }));
  const ruido = (x, y) => grade.reduce((t, g, k) => {
    const gx = x * g.n, gy = y * g.n, i = gx | 0, j = gy | 0, fx = gx - i, fy = gy - j, w = g.n + 2, v = g.v;
    const m = (a, b, f) => a + (b - a) * f * f * (3 - 2 * f);
    return t + m(m(v[j * w + i], v[j * w + i + 1], fx), m(v[(j + 1) * w + i], v[(j + 1) * w + i + 1], fx), fy) / (1 << k);
  }, 0) / 1.75;
  const v = new Float32Array(MW * MH), faixas = 4;
  for (let y = 0; y < MH; y++) for (let x = 0; x < MW; x++) {
    const u = x / MW, w = y / MH + (ruido(u, y / MH) - .5) * .34 + u * .1, f = Math.max(0, Math.min(faixas - .001, w * faixas)), n = f | 0;
    v[y * MW + x] = (n + (n % 2 ? 1 - u : u)) / faixas + (ruido(u, y / MH) - .5) * .3;
  }
  const ordem = Array.from(v.keys()).sort((a, b) => v[a] - v[b]), m = new Float32Array(v.length);
  ordem.forEach((i, k) => (m[i] = k / v.length));
  return (mapas[semente] = m);
}
const pote = document.createElement("canvas");
pote.width = MW; pote.height = MH;
const pctx = pote.getContext("2d"), pdados = pctx.createImageData(MW, MH);
function pinta(tela, img, sx, sy, sw, sh, semente, p) {
  const c = tela.getContext("2d");
  c.globalCompositeOperation = "source-over";
  c.clearRect(0, 0, tela.width, tela.height);
  if (p <= 0 || !img) return;
  if (p < 1) {
    const m = mapaTinta(semente), d = pdados.data;
    for (let i = 0; i < m.length; i++) d[i * 4 + 3] = Math.max(0, Math.min(1, (p * 1.09 - m[i]) / .09)) * 255;
    pctx.putImageData(pdados, 0, 0);
    c.imageSmoothingEnabled = true;
    c.drawImage(pote, 0, 0, tela.width, tela.height);
    c.globalCompositeOperation = "source-in";
  }
  c.drawImage(img, sx, sy, sw, sh, 0, 0, tela.width, tela.height);
}
function rola(ms, fn) {
  if (calmo) { fn(1); return Promise.resolve(); }
  return new Promise(r => {
    const t0 = performance.now();
    (function passo() { const t = Math.min(1, (performance.now() - t0) / ms); fn(t); t < 1 ? requestAnimationFrame(passo) : r(); })();
  });
}

/* ------------------------------------------------ figuras */
const casa = {};
D.atlas.ids.forEach((id, k) => (casa[id] = k));
const conhece = id => id in D.tem;
const nomeDe = id => (D.nos[id] ? D.nos[id].n : "");
function vesteFig(e, id, lado, cor) {
  const k = casa[id], c = k % D.atlas.col, l = (k / D.atlas.col) | 0;
  const fundo = [[`arte/itens${cor ? "" : "_l"}.webp`, c, l, D.atlas.col, D.atlas.lin]];
  if (cor && lado > 90) { const g = k % 64, n = Math.min(64, D.atlas.ids.length - (k - g)); fundo.unshift([`arte/g${(k / 64) | 0}.webp`, g % 8, (g / 8) | 0, 8, Math.ceil(n / 8)]); }
  e.style.backgroundImage = fundo.map(f => `url(${f[0]})`).join(",");
  e.style.backgroundSize = fundo.map(f => `${f[3] * lado}px ${f[4] * lado}px`).join(",");
  e.style.backgroundPosition = fundo.map(f => `${-f[1] * lado}px ${-f[2] * lado}px`).join(",");
}
function fig(pai, id, x, y, lado, cor = conhece(id)) {
  const e = el("fig", pai, { left: x - lado / 2, top: y - lado / 2, width: lado, height: lado });
  vesteFig(e, id, lado, cor);
  return e;
}
async function pintaFig(e, id, lado, atraso = 0) {
  vesteFig(e, id, lado, false);
  const img = await imagem("itens"), tela = el("", e, {}, "canvas"), k = casa[id];
  tela.width = tela.height = 168;
  await espera(atraso);
  const pincel = el("abs", e, { width: lado * .5, zIndex: 3 }, "img");
  pincel.src = "arte/p_pincel.webp";
  await rola(820, t => {
    pinta(tela, img, (k % D.atlas.col) * 168, ((k / D.atlas.col) | 0) * 168, 168, 168, 3, t);
    const f = Math.min(3.999, t * 4), n = f | 0, u = f - n;
    pincel.style.transform = `translate(${(n % 2 ? 1 - u : u) * lado * .8 - lado * .08}px,${(f / 4) * lado * .8 - lado * .42}px) rotate(${n % 2 ? -8 : 6}deg)`;
  });
  anim(pincel, [{ opacity: 1 }, { opacity: 0 }], 160).then(() => pincel.remove());
  vesteFig(e, id, lado, true); tela.remove();
  respinga(e, lado / 2, lado / 2, lado);
  return anim(e, [{ transform: "scale(1)" }, { transform: "scale(1.22)" }, { transform: "scale(1)" }], 380, { easing: mola, fill: "none" });
}
function respinga(pai, x, y, lado) {
  const cores = ["#f3b335", "#55b53a", "#4aa3d8", "#e8502f"];
  for (let i = 0; i < 9; i++) {
    const a = (i / 9) * 6.28 + .3, d = lado * (.62 + (i % 3) * .12), t = 5 + (i % 3) * 2;
    const g = el("abs", pai, { left: x - t / 2, top: y - t / 2, width: t, height: t, borderRadius: "50%", background: cores[i % 4], pointerEvents: "none" });
    anim(g, [{ transform: "translate(0,0) scale(.4)", opacity: 1 }, { transform: `translate(${Math.cos(a) * d}px,${Math.sin(a) * d}px) scale(1)`, opacity: 1, offset: .6 }, { transform: `translate(${Math.cos(a) * d * 1.1}px,${Math.sin(a) * d * 1.1 + 8}px) scale(0)`, opacity: 0 }], 620).then(() => g.remove());
  }
}
const paginas = Object.keys(D.paginas);
const doLugar = p => [...new Set(D.paginas[p].f.flatMap(f => f[1]))];
const conta = p => { const t = doLugar(p); return [t.filter(conhece).length, t.length]; };
const fracao = p => { const [a, b] = conta(p); return a === b ? 1 : a ? .14 + .8 * a / b : 0; };
function cena(pai, p, x, y, w, h, quanto = fracao(p)) {
  const e = el("cena", pai, { left: x, top: y, width: w, height: h });
  const risco = el("", e, {}, "img"), tela = el("", e, {}, "canvas");
  risco.src = `arte/${p}_l.webp`;
  tela.width = Math.min(720, Math.round(w * 2.6)); tela.height = Math.round(tela.width * 468 / 720);
  const semente = paginas.indexOf(p) + 1;
  e.pintar = q => { quanto = q; return imagem(p).then(i => pinta(tela, i, 0, 0, 720, 468, semente, quanto)); };
  e.crescer = async (de, ate, ms = 700) => { const i = await imagem(p); quanto = ate; await rola(ms, t => pinta(tela, i, 0, 0, 720, 468, semente, de + (ate - de) * t)); };
  e.pintar(quanto);
  return e;
}
function botao(pai, texto, x, y, w, fn, classe = "verde") {
  const b = el(classe, pai, { left: x, top: y, width: w }, "button");
  b.textContent = texto;
  return toque(b, fn);
}
function redondo(pai, x, y, d, fn) {
  const b = el("redondo", pai, { left: x, top: y, zIndex: 8 }, "button");
  b.innerHTML = `<svg viewBox="0 0 24 24"><path d="${d}"/></svg>`;
  return toque(b, fn);
}
const ESQ = "M15 4 7 12l8 8", DIR = "M9 4l8 8-8 8", GRADE = "M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z";

/* ------------------------------------------------ navegação: folha que vira ou figura que voa */
let ocupado = false, atual = null, pilha = [], folhaAtual = null, visita = 0;
const VISTAS = {};
function criaFolha(vista) {
  const f = el("folha", null), c = el("conteudo", f);
  f.som = el("sombra", f);
  f.vista = vista; f.c = c; f.entra = [];
  VISTAS[vista.t](c, vista, f);
  return f;
}
const chaves = f => { const m = {}; f.querySelectorAll("[data-k]").forEach(e => (m[e.dataset.k] = m[e.dataset.k] || e)); return m; };
async function mostra(vista, modo = "voa") {
  if (ocupado) return;
  ocupado = true; visita++;
  const velha = folhaAtual, nova = criaFolha(vista);
  atual = vista; folhaAtual = nova;
  marcaBarra();
  if (!velha) livro.appendChild(nova);
  else if (modo === "vira") {
    livro.insertBefore(nova, velha);
    await gira(velha, 0, 1);
    velha.remove();
  } else if (modo === "volta") {
    nova.style.transform = "rotateY(-100deg)";
    livro.appendChild(nova);
    await gira(nova, 1, 0);
    velha.remove();
  } else {
    livro.appendChild(nova);
    const antes = chaves(velha), depois = chaves(nova);
    anim(nova, [{ opacity: 0 }, { opacity: 1 }], 170);
    for (const k in depois) if (antes[k]) {
      const a = caixa(antes[k]), b = caixa(depois[k]);
      antes[k].style.visibility = "hidden";
      depois[k].style.transformOrigin = "0 0"; depois[k].voou = true;
      anim(depois[k], [{ transform: `translate(${a.x - b.x}px,${a.y - b.y}px) scale(${a.w / b.w},${a.h / b.h})`, zIndex: 9 }, { transform: "none", zIndex: 9 }], 440, { easing: "cubic-bezier(.3,1.25,.5,1)", fill: "backwards" })
        .then(() => (depois[k].style.transformOrigin = ""));
    }
    nova.querySelectorAll("[data-e]").forEach(e => { if (!e.voou) pula(e, 120 + 34 * +e.dataset.e); });
    setTimeout(() => velha.remove(), calmo ? 0 : 420);
    await espera(230);
  }
  ocupado = false;
  nova.entra.forEach(fn => fn());
}
const suave = t => t < .5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2;
function poeGiro(f, p) { f.style.transform = `rotateY(${-100 * p}deg)`; f.som.style.opacity = Math.sin(Math.min(1, p) * Math.PI / 2) * .75; }
function gira(f, de, ate, ms = 520) {
  return rola(ms * Math.max(.35, Math.abs(ate - de)), t => poeGiro(f, de + (ate - de) * suave(t))).then(() => { f.som.style.opacity = 0; });
}
function vai(vista, modo) { if (ocupado) return; pilha.push(atual); mostra(vista, modo); }
function volta() { if (ocupado) return; const v = pilha.pop() || { t: "mundo" }; mostra(v, "voa"); }
const seq = paginas.flatMap(p => D.paginas[p].f.map((_, i) => ({ t: "pag", p, i })));
const lugarNaSeq = v => v.t === "mundo" ? -1 : seq.findIndex(s => s.p === v.p && s.i === v.i);
const naSeq = n => n < 0 ? { t: "mundo" } : seq[n];
function vira(lado) {
  const n = lugarNaSeq(atual) + lado;
  if (n < -1 || n >= seq.length || ocupado) return;
  pilha = n < 0 ? [] : [{ t: "mundo" }];
  mostra(naSeq(n), lado > 0 ? "vira" : "volta");
}
/* a folha acompanha o dedo */
let dedo = null;
livro.addEventListener("pointerdown", e => { arrastou = false; dedo = !ocupado && atual && (atual.t === "pag" || atual.t === "mundo") ? { x: e.clientX, y: e.clientY, t: performance.now(), id: e.pointerId } : null; });
addEventListener("pointermove", e => {
  if (!dedo || e.pointerId !== dedo.id) return;
  const dx = (e.clientX - dedo.x) / esc, dy = (e.clientY - dedo.y) / esc;
  if (!dedo.lado) {
    if (Math.abs(dx) < 11 || Math.abs(dx) < Math.abs(dy) * 1.3) return;
    const lado = dx < 0 ? 1 : -1, n = lugarNaSeq(atual) + lado;
    arrastou = true;
    if (n < -1 || n >= seq.length || ocupado) { dedo = null; return; }
    ocupado = true; visita++;
    dedo.lado = lado; dedo.nova = criaFolha(naSeq(n)); dedo.velha = folhaAtual;
    if (lado > 0) livro.insertBefore(dedo.nova, dedo.velha);
    else { poeGiro(dedo.nova, 1); livro.appendChild(dedo.nova); }
  }
  dedo.p = Math.max(0, Math.min(1, (dedo.lado > 0 ? -dx : dx) / 290));
  poeGiro(dedo.lado > 0 ? dedo.velha : dedo.nova, dedo.lado > 0 ? dedo.p : 1 - dedo.p);
});
async function soltaDedo() {
  const d = dedo; dedo = null;
  setTimeout(() => (arrastou = false), 30);
  if (!d || !d.lado) return;
  const passa = d.p > .32 || (d.p > .06 && performance.now() - d.t < 260), f = d.lado > 0 ? d.velha : d.nova, de = d.lado > 0 ? d.p : 1 - d.p;
  await gira(f, de, d.lado > 0 ? (passa ? 1 : 0) : (passa ? 0 : 1), 420);
  if (passa) { d.velha.remove(); folhaAtual = d.nova; atual = d.nova.vista; pilha = atual.t === "mundo" ? [] : [{ t: "mundo" }]; marcaBarra(); }
  else d.nova.remove();
  ocupado = false;
  if (passa) d.nova.entra.forEach(fn => fn());
}
addEventListener("pointerup", soltaDedo);
addEventListener("pointercancel", soltaDedo);

/* ------------------------------------------------ Mundo */
const PEDEM = [["vegetable_soup", "merchant"], ["fish_mash", "lais"], ["bait_dough", "bloblo"]];
const porPintar = new Set();
let novidades = Object.keys(D.novos), explicou = false;
VISTAS.mundo = (c, v, f) => {
  const u = H - BARRA, folga = Math.max(0, u - 486), topo = 10 + folga * .12;
  el("lbl", c, { top: topo + 1 }).textContent = "Estão pedindo";
  PEDEM.forEach(([id, quem], k) => {
    const b = el("toque pede", c, { left: 23 + k * 109, top: topo + 20, width: 103 }, "button");
    b.dataset.e = k;
    fig(b, id, 32, 26, 50).dataset.k = "fig:" + id;
    const r = el("", b, {}, "img"); r.src = `arte/r_${quem}.webp`;
    toque(b, () => vai({ t: "caminho", id }));
  });
  const y0 = topo + 84, passo = (u - y0 - 6) / 4, w = Math.min(106, (passo - 22) * 720 / 468), h = w * 468 / 720;
  paginas.forEach((p, k) => {
    const [a, b] = conta(p), x = 23 + (k % 3) * 109, y = y0 + ((k / 3) | 0) * passo + (passo - h - 20) / 2;
    const bt = el("toque", c, { left: x, top: y, width: 104, height: h + 20 }, "button");
    bt.dataset.e = k + 2;
    const antes = f.antes = f.antes || {};
    const ce = cena(bt, p, (104 - w) / 2, 0, w, h);
    ce.dataset.k = "cena:" + p; antes[p] = ce;
    const n = el("nome", bt, { top: h + 1, fontSize: 14 });
    n.innerHTML = `${D.paginas[p].t} <span class="falta">${a}/${b}</span>`;
    ce.conta = n.querySelector("span");
    if (a === b) { const s = el("selo", bt, { right: 0, top: h - 24, width: 30 }, "img"); s.src = "arte/p_selo.webp"; }
    const novas = doLugar(p).filter(i => porPintar.has(i)).length;
    if (novas) bolha(bt, novas);
    toque(bt, () => vai({ t: "pag", p, i: Math.max(0, D.paginas[p].f.findIndex(x => x[1].some(i => porPintar.has(i)))) }));
  });
  if (novidades.length) f.entra.push(() => chegaram(f));
};
function bolha(pai, n) { const b = el("bolha", pai, { right: 0, top: -5 }); b.textContent = n; pula(b); return b; }
function fala(pai, quem, texto, y) {
  const b = el("fala", pai, { left: 26, width: 318, top: y, height: 56 });
  b.innerHTML = `<img src="arte/r_${quem}.webp"><span>${texto}</span>`;
  anim(b, [{ transform: "translateY(-70px)", opacity: 0 }, { transform: "none", opacity: 1 }], 420, { easing: mola });
  return b;
}
/* o que chegou desde a última vez cai na folha, voa para o lugar dele e o desenho ganha mais tinta */
async function chegaram(f) {
  const lista = novidades; novidades = [];
  await imagem("itens");
  ocupado = true;
  const u = H - BARRA, veu = el("abs", f.c, { left: 0, top: 0, width: L, height: u, background: "radial-gradient(circle at 52% 46%,rgba(249,237,212,.97) 42%,rgba(249,237,212,.55))", zIndex: 6 });
  let pressa = false;
  veu.addEventListener("pointerdown", () => (pressa = true));
  anim(veu, [{ opacity: 0 }, { opacity: 1 }], 180);
  const t = el("titulo", veu, { top: u * .5 - 118, fontSize: 30 }); t.textContent = "Coisa nova!"; pula(t, 60);
  const ad = lista.map((id, k) => {
    const lado = 98, e = el("abs", f.c, { left: 187 + (k - 1) * 104 - lado / 2, top: u * .5 - lado / 2, width: lado, height: lado, zIndex: 7, pointerEvents: "none" });
    const pap = el("", e, { width: lado, height: lado, position: "absolute" }, "img"); pap.src = "arte/p_adesivo.webp";
    fig(e, id, lado / 2, lado / 2, 74, true);
    const n = el("nome", e, { top: lado + 5, fontSize: 14 }); n.textContent = nomeDe(id); e.n = n;
    anim(e, [{ transform: `translateY(-${u * .6}px) rotate(${k * 30 - 50}deg) scale(1.3)` }, { transform: `rotate(${[-6, 3, 7][k]}deg)` }], 520, { delay: 160 + k * 130, easing: "cubic-bezier(.3,1.4,.5,1)" });
    return e;
  });
  for (let i = 0; i < 17 && !pressa; i++) await espera(100);
  anim(veu, [{ opacity: 1 }, { opacity: 0 }], 300).then(() => veu.remove());
  await Promise.all(ad.map(async (e, k) => {
    const id = lista[k], p = D.nos[id].p[0], alvo = f.antes[p];
    await espera(k * 190);
    e.n.remove();
    const a = caixa(e), b = caixa(alvo), dx = b.x + b.w / 2 - a.x - a.w / 2, dy = b.y + b.h / 2 - a.y - a.h / 2;
    await anim(e, [{ transform: "none" }, { transform: `translate(${dx * .45}px,${dy * .45 - 46}px) scale(.8) rotate(-12deg)`, offset: .5 }, { transform: `translate(${dx}px,${dy}px) scale(.24)` }], 540, { easing: "ease-in" });
    e.remove();
    const de = fracao(p);
    D.tem[id] = D.novos[id]; porPintar.add(id);
    respinga(alvo, b.w / 2, b.h / 2, 70);
    anim(alvo, [{ transform: "scale(1)" }, { transform: "scale(1.14)" }, { transform: "scale(1)" }], 420, { easing: mola, fill: "none" });
    alvo.conta.textContent = conta(p).join("/");
    bolha(alvo.parentNode, doLugar(p).filter(i => porPintar.has(i)).length);
    await alvo.crescer(de, fracao(p));
  }));
  ocupado = false;
  if (!explicou && f.isConnected) {
    explicou = true;
    const b = fala(f.c, "lais", "O que vocês já conhecem ganha cor. O resto fica a lápis!", 10 + Math.max(0, u - 486) * .12);
    await espera(4600);
    anim(b, [{ opacity: 1 }, { opacity: 0, transform: "translateY(-50px)" }], 260).then(() => b.remove());
  }
}

/* ------------------------------------------------ uma página de lugar */
VISTAS.pag = (c, v, f) => {
  const pg = D.paginas[v.p], [sub, itens] = pg.f[v.i], u = H - BARRA;
  const col = itens.length > 9 ? 4 : 3, lin = Math.ceil(itens.length / col), passo = lin > 2 ? 90 : 104, larg = 326 / col;
  const hc = Math.max(92, Math.min(214, u - lin * passo - 112)), wc = hc * 720 / 468;
  const ce = cena(c, v.p, 187 - wc / 2, 6, wc, hc);
  ce.dataset.k = "cena:" + v.p;
  const [a, b] = conta(v.p), yT = hc - 12;
  el("titulo", c, { top: yT }).textContent = pg.t;
  el("sub", c, { top: yT + 30 }).innerHTML = `${pg.f.length > 1 ? sub + " · " : ""}<span style="color:#3f8a2c">${a} de ${b}</span>`;
  const y0 = yT + 52, sobra = u - 58 - y0 - lin * passo, desce = Math.max(0, sobra / 2);
  itens.forEach((id, k) => {
    const l = (k / col) | 0, naLinha = Math.min(col, itens.length - l * col), x = 187 + (k % col - (naLinha - 1) / 2) * larg, y = y0 + desce + l * passo;
    const bt = el("toque", c, { left: x - larg / 2, top: y, width: larg, height: passo }, "button");
    bt.dataset.e = k;
    const lado = Math.min(66, larg - 8, passo - 29), novo = porPintar.has(id), e = fig(bt, id, larg / 2, lado / 2, lado, conhece(id) && !novo);
    e.dataset.k = "fig:" + id;
    const n = el("nome" + (conhece(id) ? "" : " falta"), bt, { top: lado + 1, padding: "0 2px" }); n.textContent = nomeDe(id);
    if (novo) f.entra.push(async () => { porPintar.delete(id); await pintaFig(e, id, lado, 250); if (e.isConnected) { const s = bolha(bt, "Novo!"); s.style.right = larg / 2 - 46 + "px"; } });
    toque(bt, () => vai({ t: "caminho", id }));
  });
  const n = lugarNaSeq(v), yB = u - 54;
  redondo(c, 22, 8, GRADE, () => trocaAba("mundo")).classList.add("cheio");
  redondo(c, 24, yB, ESQ, () => vira(-1));
  botao(c, pg.ir, 79, yB, 216, () => parte(v.p, pg));
  if (n < seq.length - 1) redondo(c, 306, yB, DIR, () => vira(1));
  if (pg.f.length > 1) { const p = el("pontinhos", c, { top: yB - 13 }); pg.f.forEach((_, i) => el(i === v.i ? "on" : "", p, {}, "i")); }
};

/* ------------------------------------------------ o caminho: de onde vem, o que é, no que vira */
const tempo = s => !s ? "" : s < 60 ? s + " s" : s < 3600 ? Math.round(s / 60) + " min" : (s / 3600).toLocaleString("pt-BR", { maximumFractionDigits: 1 }) + " h";
const espalha = (n, passo) => Array.from({ length: n }, (_, i) => 187 + (i - (n - 1) / 2) * passo);
VISTAS.caminho = (c, v, f) => {
  const id = v.id, no = D.nos[id], u = H - BARRA, m = v.m || 0, modo = no.de[m];
  const itens = modo ? Object.entries(modo[1]) : [], temI = itens.length > 0;
  const usos = [...(no.vira || []), ...(no.come ? ["*tiro"] : [])], pg = v.u || 0, porVez = usos.length > 4 ? 3 : 4, vistos = usos.slice(pg * porVez, pg * porVez + porVez);
  const mais = usos.length > porVez;
  const baixa = u < 560;
  const y = { i: u * .085, e: u * (temI ? (baixa ? .272 : .283) : .18), c: u * (baixa ? .508 : .53), n: u * (baixa ? .616 : .642), u: Math.min(u * .812, u - 117), b: u - 53 };
  if (!modo) y.c = u * .4, y.n = u * .53;
  const linhas = [], svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("class", "trilha"); svg.setAttribute("viewBox", `0 0 ${L} ${H}`); c.appendChild(svg);
  const lado = Math.min(138, u * (baixa ? .198 : .215));
  const xs = espalha(itens.length, itens.length > 3 ? 72 : 88);
  if (temI) itens.forEach(([i, q], k) => {
    const tem = D.tem[i] || 0, d = 52, bt = el("toque", c, { left: xs[k] - 42, top: y.i - d / 2, width: 84, height: 88 }, "button");
    bt.dataset.e = 3 + k;
    fig(bt, i, 42, d / 2, d).dataset.k = "fig:" + i;
    const e = el("etq", bt, { left: 0, width: 84, top: d - 1 });
    e.innerHTML = `${i === "@coin" ? "Moedas" : nomeDe(i)}<em class="${tem >= q ? "" : "nao"}">${tem}/${q}</em>`;
    if (i !== "@coin") toque(bt, () => vai({ t: "caminho", id: i }));
    linhas.push([xs[k], y.i + 59, 187, y.e - 32]);
  });
  const xe = espalha(no.de.length, 104);
  no.de.forEach((mo, k) => {
    const aqui = k === m, quem = mo[0][0] === "=" ? mo[0].slice(1) : "", lu = D.lugares[mo[0]] || [nomeDe("@face_" + quem), "", ""], d = aqui ? 58 : 46;
    const bt = el("toque", c, { left: xe[k] - 52, top: y.e - d / 2, width: 104, height: d + 32, opacity: aqui ? 1 : .8 }, "button");
    bt.dataset.e = 2;
    el("disco" + (aqui ? " sim" : ""), bt, { left: 52 - d / 2, top: 0, width: d, height: d });
    if (quem) { const r = el("abs", bt, { left: 52 - d / 2 + 3, top: 3, width: d - 6 }, "img"); r.src = `arte/r_${quem}.webp`; }
    else fig(bt, lu[1], 52, d / 2, d - 10, true);
    const t = [tempo(mo[2]), mo[3] > 1 ? "rende " + mo[3] : "", mo[4]].filter(Boolean).join(" · ");
    el("etq", bt, { left: -8, width: 120, top: d + 4 }).innerHTML = `${quem ? "Presente: " : ""}${lu[0]}${t ? `<em style="color:#a5642a">${t}</em>` : ""}`;
    toque(bt, () => aqui ? (lu[2] && vai({ t: "pag", p: lu[2], i: 0 })) : mostra({ ...v, m: k }));
    if (aqui) linhas.push([xe[k], y.e + d / 2 + 35, 187, y.c - lado / 2 + 2]);
  });
  /* a mancha de tinta atrás da estrela da página */
  const halo = el("abs", c, { left: 187 - lado * .82, top: y.c - lado * .74, width: lado * 1.64, height: lado * 1.48, background: `radial-gradient(closest-side,rgba(243,190,80,${conhece(id) ? .5 : .16}),rgba(243,190,80,0))` });
  halo.dataset.e = 0;
  const e = fig(c, id, 187, y.c, lado, conhece(id) && !porPintar.has(id));
  e.dataset.k = "fig:" + id;
  if (porPintar.has(id)) f.entra.push(() => { porPintar.delete(id); pintaFig(e, id, lado, 200); });
  else f.entra.push(() => anim(e, [{ transform: "none" }, { transform: "translateY(-5px)" }, { transform: "none" }], 2600, { easing: "ease-in-out", iterations: calmo ? 1 : Infinity }));
  const t = el("titulo", c, { top: y.n - 4, fontSize: nomeDe(id).length > 17 ? 22 : 26 }); t.textContent = nomeDe(id); t.dataset.e = 1;
  const q = D.tem[id], s = el("sub", c, { top: y.n + 25 }); s.dataset.e = 1;
  s.textContent = id[0] === "@" || id[0] === "!" ? (conhece(id) ? "Já se conhecem" : "Ainda não se conhecem") : q ? "Você tem " + q : conhece(id) ? "Você já conhece" : "Ainda está a lápis";
  if (vistos.length) {
    const larg = mais ? 72 : 78, xu = espalha(vistos.length + (mais ? 1 : 0), larg);
    const lb = el("lbl", c, { top: y.u - 42 }); lb.textContent = id[0] === "&" ? "" : "Serve para"; lb.dataset.e = 4;
    vistos.forEach((i, k) => {
      const d = 50, bt = el("toque", c, { left: xu[k] - larg / 2, top: y.u - d / 2, width: larg, height: d + 28 }, "button");
      bt.dataset.e = 5 + k;
      if (i === "*tiro") {
        const r = el("abs", bt, { left: larg / 2 - 24, top: 1, width: 48 }, "img"); r.src = "arte/g_liked.webp";
        el("etq", bt, { left: 0, width: larg, top: d + 1 }).textContent = "O Tiro come";
        toque(bt, () => { anim(r, [{ transform: "none" }, { transform: "scale(1.3) rotate(-10deg)" }, { transform: "scale(1.2) rotate(9deg)" }, { transform: "none" }], 620); respinga(bt, larg / 2, 25, 50); });
      } else {
        fig(bt, i, larg / 2, d / 2, d).dataset.k = "fig:" + i;
        el("etq" + (conhece(i) ? "" : " falta"), bt, { left: 0, width: larg, top: d + 1 }).textContent = nomeDe(i);
        toque(bt, () => vai({ t: "caminho", id: i }));
      }
    });
    if (mais) {
      const b = redondo(c, xu[vistos.length] - 22, y.u - 19, DIR, () => mostra({ ...v, u: (pg + 1) * porVez >= usos.length ? 0 : pg + 1 }));
      b.dataset.e = 9;
    }
  }
  linhas.forEach(([x1, y1, x2, y2], k) => {
    if (y2 - y1 < 6) return;
    const p = document.createElementNS("http://www.w3.org/2000/svg", "path"), my = (y1 + y2) / 2;
    p.setAttribute("d", `M${x1} ${y1}C${x1} ${my} ${x2} ${my} ${x2} ${y2}`);
    svg.appendChild(p);
    f.entra.push(() => { if (!calmo) p.animate([{ strokeDashoffset: 0 }, { strokeDashoffset: -20.2 }], { duration: 1100, iterations: Infinity }); });
    anim(p, [{ opacity: 0 }, { opacity: 1 }], 300, { delay: 240 + k * 60 });
  });
  redondo(c, 22, 8, ESQ, volta);
  const lug = modo && D.lugares[modo[0]], pag = lug ? lug[2] : no.p && no.p[0];
  if (pag) botao(c, D.paginas[pag].ir, 77, y.b, 220, () => parte(pag, D.paginas[pag]));
  else botao(c, "Ver o Tiro", 77, y.b, 220, () => trocaAba("tiro"));
};

/* ------------------------------------------------ o Tiro */
const GOSTA = [["puppy_mash", "favorite"], ["oat_biscuit", "liked"], ["carrot_snack", "liked"], ["egg_mash", "liked"], ["corn_crunch", "odd"], ["gororoba", "grimace"], ["banana_mash", ""], ["fish_mash", ""]];
const TRUQUES = [["sit", "Senta", 1], ["paw", "Dá a pata", 1], ["lie_down", "Deita", 1], ["roll", "Rola", 0], ["spin", "Gira", 0], ["talk", "Fala", 0]];
const DIARIO = [["fish_tilapia", "Pescou a primeira tilápia", "Hoje"], ["@face_merchant", "Conheceu o Feirante", "Hoje"], ["bed_gift", "Dormiu na caminha nova", "Ontem"], ["puppy_mash", "Provou a primeira papinha", "Domingo"], ["milk_tooth", "Virou Filhotinho", "Domingo"]];
const ABAS = [["gosta", "Gosta de"], ["truques", "Truques"], ["roupas", "Roupas"], ["diario", "Diário"]];
function cachorro(pai, x, pe, alt) {
  const e = el("cao", pai); let laco = 0;
  const poe = (t, q) => { const w = D.truques[t] * alt / 300; e.style.width = w + "px"; e.style.height = alt + "px"; e.style.left = x - w / 2 + "px"; e.style.top = pe - alt + "px"; e.style.backgroundImage = `url(arte/t_${t}.webp)`; e.style.backgroundSize = `${w * 6}px ${alt}px`; e.style.backgroundPosition = `${-q * w}px 0`; };
  e.faz = async t => { const meu = ++laco; for (const q of [0, 1, 2, 3, 4, 5, 4, 5, 4, 5]) { if (meu !== laco || !e.isConnected) return; poe(t, q); await espera(q > 3 ? 190 : 100); } if (t === "lie_down" || t === "roll") for (const q of [3, 2, 1]) { if (meu !== laco) return; poe(t, q); await espera(90); } poe("paw", 0); };
  e.alegra = () => anim(e, [{ transform: "none" }, { transform: "scale(1.08,.88)" }, { transform: "translateY(-26px) scale(.96,1.06)" }, { transform: "scale(1.05,.94)" }, { transform: "none" }], 620, { fill: "none" });
  poe("paw", 0);
  if (!calmo) e.animate([{ transform: "scale(1)" }, { transform: "scale(1.012,.985)" }, { transform: "scale(1)" }], { duration: 2400, iterations: Infinity, easing: "ease-in-out" });
  return e;
}
VISTAS.tiro = (c, v, f) => {
  const u = H - BARRA, aba = v.a || "gosta", alt = Math.max(150, Math.min(250, u - 330)), pe = alt + 14;
  el("abs", c, { left: 187 - 140, top: pe - alt * .82, width: 280, height: alt * .95, background: "radial-gradient(closest-side,rgba(120,190,90,.42),rgba(243,190,80,.24) 65%,rgba(243,190,80,0))" });
  el("abs", c, { left: 187 - alt * .3, top: pe - 11, width: alt * .6, height: 18, borderRadius: "50%", background: "rgba(90,50,20,.22)" });
  const cao = cachorro(c, 187, pe, alt); cao.dataset.k = "cao";
  const rosto = el("abs", c, { left: 187 + alt * .36, top: pe - alt * .98, width: 52, opacity: 0, zIndex: 5 }, "img");
  const reage = g => { rosto.src = `arte/g_${g}.webp`; anim(rosto, [{ transform: "scale(0)", opacity: 0 }, { transform: "scale(1.15)", opacity: 1, offset: .2 }, { transform: "scale(1)", opacity: 1, offset: .8 }, { transform: "scale(.6)", opacity: 0 }], 1500); };
  toque(el("abs", c, { left: 187 - alt * .4, top: pe - alt, width: alt * .8, height: alt }, "button"), () => { cao.alegra(); reage("favorite"); });
  ABAS.forEach(([a, t], k) => toque(Object.assign(el("aba" + (a === aba ? " on" : ""), c, { left: 21 + k * 82.5, top: pe + 14, width: 80 }, "button"), { textContent: t }), () => a !== aba && mostra({ t: "tiro", a })));
  const y0 = pe + 70, resto = u - y0 - 6;
  if (aba === "gosta") GOSTA.forEach(([id, g], k) => {
    const x = 64 + (k % 4) * 82, y = y0 + ((k / 4) | 0) * Math.min(112, resto / 2) + 4, bt = el("toque", c, { left: x - 41, top: y, width: 82, height: 94 }, "button");
    bt.dataset.e = k;
    const e = fig(bt, id, 41, 31, 62, !!g); e.dataset.k = "fig:" + id;
    if (g) { const r = el("abs", bt, { left: 54, top: -6, width: 28 }, "img"); r.src = `arte/g_${g}.webp`; }
    const n = el("nome" + (g ? "" : " falta"), bt, { top: 64 }); n.textContent = g ? nomeDe(id) : "Falta provar";
    toque(bt, async () => {
      if (!g) return vai({ t: "caminho", id });
      const a = caixa(e), voa = fig(f.c, id, a.x + a.w / 2, a.y + a.h / 2, 62, true); voa.style.zIndex = 9;
      await anim(voa, [{ transform: "none" }, { transform: `translate(${(187 - a.x - 31) * .5}px,${(pe - alt * .55 - a.y - 31) * .6 - 50}px) scale(1.1)`, offset: .5 }, { transform: `translate(${187 - a.x - 31}px,${pe - alt * .55 - a.y - 31}px) scale(.35)` }], 460, { easing: "ease-in" });
      voa.remove(); reage(g); cao.alegra();
    });
  });
  if (aba === "truques") TRUQUES.forEach(([t, nome, sabe], k) => {
    const x = 78 + (k % 3) * 109, y = y0 + ((k / 3) | 0) * Math.min(112, resto / 2) + 2, bt = el("toque", c, { left: x - 52, top: y, width: 104, height: 98 }, "button"), alt2 = 70, w = D.truques[t] * alt2 / 300;
    bt.dataset.e = k;
    el("abs", bt, { left: 52 - w / 2, top: 2, width: w, height: alt2, background: `url(arte/t_${t}.webp) ${-5 * w}px 0/${w * 6}px ${alt2}px no-repeat`, filter: sabe ? "" : "sepia(1) saturate(.6) brightness(1.5) opacity(.38)" });
    el("nome" + (sabe ? "" : " falta"), bt, { top: 75, fontSize: 14 }).textContent = nome;
    toque(bt, () => { if (sabe) { cao.faz(t); reage("liked"); } else { const b = fala(f.c, "nina", "Esse eu ensino para vocês na Praça!", 10); setTimeout(() => b.remove(), 2600); } });
  });
  if (aba === "roupas") {
    const pg = v.g || 0, lin = resto > 270 ? 3 : 2, por = lin * 4, lista = [...D.roupas].sort((a, b) => conhece(b) - conhece(a)), nPg = Math.ceil(lista.length / por);
    lista.slice(pg * por, (pg + 1) * por).forEach((id, k) => {
      const x = 64 + (k % 4) * 82, y = y0 + ((k / 4) | 0) * ((resto - 48) / lin), bt = el("toque", c, { left: x - 41, top: y, width: 82, height: 82 }, "button");
      bt.dataset.e = k;
      fig(bt, id, 41, 27, 54).dataset.k = "fig:" + id;
      el("nome" + (conhece(id) ? "" : " falta"), bt, { top: 55, fontSize: 12 }).textContent = nomeDe(id);
      toque(bt, () => vai({ t: "caminho", id }));
    });
    const p = el("pontinhos", c, { top: u - 34 }); for (let i = 0; i < nPg; i++) el(i === pg ? "on" : "", p, {}, "i");
    if (pg) redondo(c, 24, u - 52, ESQ, () => mostra({ ...v, g: pg - 1 }));
    if (pg < nPg - 1) redondo(c, 306, u - 52, DIR, () => mostra({ ...v, g: pg + 1 }));
  }
  if (aba === "diario") DIARIO.slice(0, Math.floor(resto / 47)).forEach(([id, t, quando], k) => {
    const l = el("linha", c, { top: y0 - 4 + k * 47 }); l.dataset.e = k;
    const s = el("", l, { width: 38, height: 38, position: "relative", flex: "none" }); fig(s, id, 19, 19, 40, true);
    l.insertAdjacentHTML("beforeend", `<span>${t}</span><b>${quando}</b>`);
  });
};

/* ------------------------------------------------ Ajuda: vê o gesto, não lê */
const AJUDAS = [["plantar", "Plantar", "horta", "Puxe a semente e passe por cima da terra."], ["cozinhar", "Cozinhar", "cozinha", "Jogue as comidas na panela e toque no botão."], ["pescar", "Pescar", "lagoa", "Leve a isca até o peixe e siga a cor."], ["farejar", "Farejar", "tesouros", "Viu um montinho? Toque que o Tiro cava."], ["passear", "Passear", "passeios", "Toque para pular. Segure para agachar."], ["truque", "Truques", "amigos", "Desenhe com o dedo e o Tiro obedece."]];
VISTAS.ajuda = (c) => {
  const u = H - BARRA, w = 150, h = w * 468 / 720, y0 = 58, passo = (u - y0 - 4) / 3;
  el("titulo", c, { top: 18 }).textContent = "Como faz?";
  AJUDAS.forEach(([id, t, p], k) => {
    const bt = el("toque", c, { left: 28 + (k % 2) * 162, top: y0 + ((k / 2) | 0) * passo + (passo - h - 26) / 2, width: w, height: h + 26 }, "button");
    bt.dataset.e = k;
    cena(bt, p, 0, 0, w, h, 1).dataset.k = "aj:" + id;
    el("nome", bt, { top: h + 1, fontSize: 17, fontFamily: "Fredoka", fontWeight: 600 }).textContent = t;
    toque(bt, () => vai({ t: "demo", id }));
  });
};
VISTAS.demo = (c, v, f) => {
  const [id, t, p, texto] = AJUDAS.find(a => a[0] === v.id), u = H - BARRA, hc = Math.min(200, u - 384), wc = hc * 720 / 468;
  cena(c, p, 187 - wc / 2, 6, wc, hc, 1).dataset.k = "aj:" + id;
  el("titulo", c, { top: hc - 12 }).textContent = t;
  const y0 = hc + 26, hp = u - y0 - 134, q = el("abs", c, { left: 27, top: y0, width: 320, height: hp, borderRadius: "24px", background: "rgba(255,252,240,.8)", border: "2.5px solid #d9b987", overflow: "hidden" });
  const b = el("fala", c, { left: 27, width: 320, top: u - 122, height: 56 });
  b.innerHTML = `<img src="arte/r_lais.webp"><span>${texto}</span>`;
  redondo(c, 22, 8, ESQ, volta);
  botao(c, "Quero fazer!", 77, u - 54, 220, () => parte(p, D.paginas[p]));
  f.entra.push(async () => { const meu = visita; while (visita === meu && f.isConnected) { q.textContent = ""; await DEMOS[id](q, hp); await espera(700); if (calmo) await new Promise(r => setTimeout(r, 2500)); } });
};
function mao(q, x, y) {
  const m = el("mao", q, { left: -22, top: -4 }); let em = [x, y];
  const tr = (a, k = 1) => `translate(${a[0]}px,${a[1]}px) scale(${k})`;
  m.style.transform = tr(em);
  return { e: m, vai: (nx, ny, ms = 500) => { const de = em; em = [nx, ny]; return anim(m, [{ transform: tr(de, m.k || 1) }, { transform: tr(em, m.k || 1) }], ms, { easing: "ease-in-out" }); }, aperta: k => { const de = m.k || 1; m.k = k; return anim(m, [{ transform: tr(em, de) }, { transform: tr(em, k) }], 160); } };
}
const DEMOS = {
  async plantar(q, h) {
    const y = h * .68, xs = [84, 160, 236], terras = xs.map(x => fig(q, "@sprout", x, y, 66, false)), s = fig(q, "carrot_seed", 52, h * .24, 54, true), m = mao(q, 200, h * .4);
    await m.vai(52, h * .24); await m.aperta(.85);
    const leva = (x, yy, ms) => { const d = s.d || [0, 0]; s.d = [x - 52, yy - h * .24]; anim(s, [{ transform: `translate(${d[0]}px,${d[1]}px)` }, { transform: `translate(${s.d[0]}px,${s.d[1]}px)` }], ms, { easing: "ease-in-out" }); return m.vai(x, yy, ms); };
    for (let i = 0; i < 3; i++) { await leva(xs[i], y - 26, 420); terras[i].remove(); const b = fig(q, "@sprout", xs[i], y, 66, true); q.insertBefore(b, s); pula(b); respinga(q, xs[i], y, 46); }
    await m.aperta(1);
  },
  async cozinhar(q, h) {
    const pan = fig(q, "@stove", 160, h * .62, 92, true), a = fig(q, "carrot", 62, h * .26, 54, true), b = fig(q, "potato", 258, h * .26, 54, true), m = mao(q, 160, h * .85);
    for (const [e, x] of [[a, 62], [b, 258]]) {
      await m.vai(x, h * .28, 380); await m.aperta(.85); m.aperta(1);
      await anim(e, [{ transform: "none" }, { transform: `translate(${(160 - x) * .5}px,-26px) scale(1.1)` }, { transform: `translate(${160 - x}px,${h * .24}px) scale(.3)`, opacity: .4 }], 460, { easing: "ease-in" });
      e.remove(); anim(pan, [{ transform: "none" }, { transform: "scale(1.12,.92)" }, { transform: "none" }], 260, { fill: "none" });
    }
    await m.vai(262, h * .8, 300); respinga(q, 160, h * .4, 60);
    const s = fig(q, "vegetable_soup", 160, h * .32, 74, true); await pula(s, 0, 460); await espera(500);
  },
  async pescar(q, h) {
    el("abs", q, { left: 0, top: h * .2, width: 320, height: h, background: "linear-gradient(rgba(96,182,222,.45),rgba(40,120,180,.55))" });
    const px = fig(q, "fish_tilapia", 236, h * .66, 74, true), i = fig(q, "bait_worm", 70, h * .3, 38, true), m = mao(q, 70, h * .42);
    if (!calmo) px.animate([{ transform: "none" }, { transform: "translate(-12px,5px)" }, { transform: "none" }], { duration: 1500, iterations: Infinity });
    await m.aperta(.85); anim(i, [{ transform: "none" }, { transform: `translate(118px,${h * .34}px)` }], 1100, { easing: "ease-in-out" }); await m.vai(188, h * .74, 1100);
    i.remove(); respinga(q, 200, h * .64, 60);
    const o = el("disco", q, { left: 236 - 52, top: h * .66 - 52, width: 104, height: 104, background: "none", border: "7px solid #f6b62c" }); pula(o);
    await m.vai(262, h * .8, 340); await m.vai(212, h * .82, 340); await m.vai(240, h * .74, 300); await espera(200);
  },
  async farejar(q, h) {
    const mo = fig(q, "@mound", 180, h * .62, 92, true), d = el("mini", q, { left: 20, top: h * .62 - 4, transform: "scale(1.7)" }), m = mao(q, 280, h * .9);
    await m.vai(190, h * .64, 500); await m.aperta(.82); await m.aperta(1); m.vai(280, h * .86, 400);
    await anim(d, [{ left: "20px" }, { left: "108px" }], 800, { easing: "linear" });
    for (let i = 0; i < 3; i++) { respinga(q, 180, h * .6, 46); await anim(mo, [{ transform: "none" }, { transform: "scale(1.1,.86)" }, { transform: "none" }], 210, { fill: "none" }); }
    mo.style.opacity = .35; const s = fig(q, "old_coin", 180, h * .34, 62, true); await pula(s, 0, 500); await espera(500);
  },
  async passear(q, h) {
    const chao = h * .78; el("abs", q, { left: 0, top: chao, width: 320, height: h, background: "#a9cf72", borderTop: "4px solid #7fae4c" });
    const d = el("mini", q, { left: 0, top: chao - 45, transformOrigin: "50% 100%", scale: "1.6" }), pe = fig(q, "stone", 150, chao - 12, 40, true), m = mao(q, 262, h * .5);
    anim(d, [{ left: "0px" }, { left: "105px" }], 900, { easing: "linear" }); await espera(780); m.aperta(.82);
    await anim(d, [{ left: "105px", transform: "none" }, { left: "152px", transform: `translateY(-${h * .4}px)`, easing: "ease-in" }, { left: "200px", transform: "none" }], 720, { easing: "ease-out" }); m.aperta(1);
    await anim(d, [{ left: "200px" }, { left: "330px" }], 800, { easing: "linear" }); pe.remove();
  },
  async truque(q, h) {
    const cao = cachorro(q, 86, h * .92, h * .74), m = mao(q, 236, h * .74), s = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    s.setAttribute("class", "abs"); s.setAttribute("style", "position:absolute;inset:0;width:100%;height:100%"); q.insertBefore(s, m.e);
    const p = document.createElementNS("http://www.w3.org/2000/svg", "path"), c = h * .4;
    p.setAttribute("d", `M236 ${h * .74}V${h * .2}`); p.setAttribute("style", `stroke:#f6b62c;stroke-width:13;stroke-linecap:round;fill:none;stroke-dasharray:${h};stroke-dashoffset:${h}`); s.appendChild(p);
    await m.aperta(.85); p.animate([{ strokeDashoffset: h }, { strokeDashoffset: h * .46 }], { duration: calmo ? 1 : 620, fill: "both", easing: "ease-in-out" }); await m.vai(236, h * .2, 620); await m.aperta(1);
    respinga(q, 236, c, 60); await cao.faz("sit"); await espera(200);
  }
};

/* ------------------------------------------------ capa, barra e saída */
const DISCOS = [["mundo", "Mundo", "caderno"], ["tiro", "Tiro", "tiro"], ["ajuda", "Ajuda", "ajuda"], ["sair", "Sair", "sair"]];
DISCOS.forEach(([id, t, p]) => {
  const b = el("", barra, {}, "button"); b.id = "b_" + id;
  b.innerHTML = `<i><img src="arte/p_${p}.webp"></i><span>${t}</span>`;
  toque(b, () => trocaAba(id));
});
const raiz = v => v.t === "tiro" ? "tiro" : v.t === "ajuda" || v.t === "demo" ? "ajuda" : "mundo";
function marcaBarra() { const r = raiz(atual); DISCOS.forEach(([id]) => document.getElementById("b_" + id).classList.toggle("on", id === r)); }
function trocaAba(id) {
  if (ocupado) return;
  if (id === "sair") return fecha();
  if (atual.t === id) return;
  const ordem = ["mundo", "tiro", "ajuda"], de = ordem.indexOf(raiz(atual)), para = ordem.indexOf(id);
  pilha = [];
  mostra({ t: id }, para > de ? "vira" : para < de ? "volta" : "voa");
}
let capa = null, recado = null;
const poeBarra = (sim, ms = 380) => anim(barra, sim ? [{ transform: "translateY(110px)" }, { transform: "none" }] : [{ transform: "none" }, { transform: "translateY(110px)" }], ms);
function fazCapa() {
  capa = el("capa", null); capa.innerHTML = `<div style="height:${Math.max(720, H)}px"><b>Caderno<br>do Tiro</b></div>`;
  capa.addEventListener("click", abre); livro.appendChild(capa);
}
async function abre() {
  if (ocupado || !capa) return;
  ocupado = true;
  if (recado) { recado.remove(); recado = null; }
  if (!folhaAtual) { atual = { t: "mundo" }; folhaAtual = criaFolha(atual); livro.insertBefore(folhaAtual, capa); marcaBarra(); }
  livro.getAnimations().forEach(a => a.cancel());
  anim(livro, [{ transform: "scale(.86) translateY(-10px)" }, { transform: "none" }], 620, { easing: "ease-in-out", fill: "none" });
  await rola(640, t => (capa.style.transform = `rotateY(${-105 * suave(t)}deg)`));
  capa.remove(); capa = null;
  poeBarra(true);
  ocupado = false;
  folhaAtual.entra.forEach(fn => fn());
}
async function fecha(levar) {
  ocupado = true; visita++;
  poeBarra(false, 240);
  fazCapa();
  capa.style.transform = "rotateY(-105deg)";
  anim(livro, [{ transform: "none" }, { transform: "scale(.86) translateY(-10px)" }], 560, { easing: "ease-in-out" });
  await rola(560, t => (capa.style.transform = `rotateY(${-105 * (1 - suave(t))}deg)`));
  folhaAtual.remove(); folhaAtual = null; atual = null; pilha = [];
  if (levar) await levar();
  else convida();
  ocupado = false;
}
function convida() {
  recado = el("abs", ar, { left: 0, right: 0, bottom: 26, height: 50, pointerEvents: "none" });
  const b = botao(recado, "Toque para abrir", 80, 0, 200, abre); b.style.pointerEvents = "auto"; pula(b);
}
/* o botão verde: no jogo o caderno fecha e a pessoa chega no lugar */
function parte(p, pg) {
  fecha(async () => {
    await anim(livro, [{ transform: "scale(.86) translateY(-10px)", opacity: 1 }, { transform: `scale(.2) translateY(${H * 2}px)`, opacity: 0 }], 380, { easing: "ease-in" });
    recado = el("abs", ar, { inset: "0" });
    const y = H * .5 - 190, ce = cena(recado, p, 12, y, 336, 218, 1); pula(ce, 0, 480);
    const d = el("mini", recado, { left: -40, top: y + 186, scale: "1.9", transformOrigin: "50% 100%" }); anim(d, [{ left: "-40px" }, { left: "158px" }], 1100, { easing: "linear" }).then(() => (d.style.animationPlayState = "paused"));
    const b = el("fala", recado, { left: 24, width: 312, top: y + 236, height: 62 });
    b.innerHTML = `<img src="arte/r_lais.webp"><span>No jogo, o caderno fecha e vocês chegam aqui: ${pg.t}.</span>`; pula(b, 260);
    const v = botao(recado, "Abrir o caderno", 70, y + 316, 220, () => { livro.getAnimations().forEach(a => a.cancel()); abre(); }); v.style.pointerEvents = "auto"; pula(v, 420);
  });
}
medir();
addEventListener("resize", () => { const h = H; medir(); if (Math.abs(h - H) > 6 && atual && !ocupado) { folhaAtual.remove(); folhaAtual = criaFolha(atual); livro.appendChild(folhaAtual); folhaAtual.entra.forEach(fn => fn()); } });
barra.style.transform = "translateY(110px)";
fazCapa();
anim(livro, [{ transform: "scale(.6) translateY(120px)", opacity: 0 }, { transform: "scale(.86) translateY(-10px)", opacity: 1 }], 520, { easing: mola });
Promise.all([imagem("itens"), imagem("itens_l"), imagem("folha"), document.fonts.ready]).then(() => espera(900)).then(() => { if (capa && !recado) abre(); });
paginas.forEach(p => { imagem(p); imagem(p + "_l"); });
