"use strict";
/* Caderno do Tiro, versão 3: um cantinho de leitura numa tela só.
   Uma regra: a lápis = ainda não conheceu; colorido = já teve. Toque numa coisa e a folha do livro vira para ela. */
const D = window.D, L = 360, BARRA = 74;
const $ = id => document.getElementById(id);
const palco = $("palco"), sala = $("sala"), varal = $("varal"), mesa = $("mesa"), livro = $("livro"), tiro = $("tiro"), balao = $("balao"), bandeja = $("caixa"), barra = $("barra"), ar = $("ar");
const calmo = matchMedia("(prefers-reduced-motion:reduce)").matches;
let H = 700, esc = 1;
const G = {};

/* ------------------------------------------------ base */
function medir() {
  esc = Math.min(innerWidth / L, innerHeight / 560);
  H = Math.min(innerHeight / esc, 820);
  palco.style.height = H + "px";
  palco.style.transform = `translate(${(innerWidth - L * esc) / 2}px,${(innerHeight - H * esc) / 2}px) scale(${esc})`;
  G.lin = H >= 752 ? 3 : 2;
  G.carta = H < 600 ? 66 : H < 630 ? 71 : 76;
  G.bandeja = 76 + G.lin * G.carta + (G.lin - 1) * 7 + 30;
  G.yB = H - BARRA - G.bandeja + 3;
  G.tiro = Math.min(124, 100 + Math.max(0, H - 560) * .2);
  G.hc = Math.max(170, Math.min(228, G.yB - G.tiro * .73 + 5));
  G.yL = G.yB - G.hc + 1;
  G.hp = G.hc - 33;
  G.yM = G.yL + Math.min(46, G.hc * .22);
  G.longe = Math.max(0, Math.min(322 - G.yM, (H - G.hc - G.tiro * .73 - 70) / 2));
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
const amassa = (e, ms = 420) => anim(e, [{ transform: "none" }, { transform: "scale(1.14,.84)", offset: .22 }, { transform: "scale(.93,1.1)", offset: .5 }, { transform: "scale(1.03,.98)", offset: .76 }, { transform: "none" }], ms, { easing: "ease-out", fill: "none" });
let ocupado = false, arrastou = false;
function toque(e, fn) {
  e.addEventListener("pointerdown", () => e.classList.add("aperta"));
  for (const n of ["pointerup", "pointerleave", "pointercancel"]) e.addEventListener(n, () => e.classList.remove("aperta"));
  e.addEventListener("click", ev => { ev.stopPropagation(); if (!arrastou && !ocupado) fn(ev); });
  return e;
}
function caixaDe(e) {
  const a = e.getBoundingClientRect(), b = palco.getBoundingClientRect();
  return { x: (a.left - b.left) / esc, y: (a.top - b.top) / esc, w: a.width / esc, h: a.height / esc };
}
const imagens = {};
function imagem(src) {
  if (!imagens[src]) imagens[src] = new Promise(r => { const i = new Image(); i.onload = () => r(i); i.onerror = () => r(null); i.src = "arte/" + src + ".webp"; });
  return imagens[src];
}
const nitido = () => Math.min(3, (window.devicePixelRatio || 1) * esc);
/* a moldura estica só o miolo: os cantos redondos ficam como no desenho */
async function moldura(tela, src, w, h, b, e, ate = [0, 0, 1, 1]) {
  const i = await imagem(src), k = nitido(), c = tela.getContext("2d");
  tela.width = Math.round(w * k); tela.height = Math.round(h * k);
  c.scale(k, k); c.imageSmoothingQuality = "high";
  const sx = i.width * ate[0], sy = i.height * ate[1], sw = i.width * (ate[2] - ate[0]), sh = i.height * (ate[3] - ate[1]);
  const X = [0, b[0], sw - b[2], sw], Y = [0, b[1], sh - b[3], sh], x = [0, b[0] * e, w - b[2] * e, w], y = [0, b[1] * e, h - b[3] * e, h];
  for (let l = 0; l < 3; l++) for (let n = 0; n < 3; n++)
    if (X[n + 1] > X[n] && Y[l + 1] > Y[l]) c.drawImage(i, sx + X[n], sy + Y[l], X[n + 1] - X[n], Y[l + 1] - Y[l], x[n] - .2, y[l] - .2, x[n + 1] - x[n] + .4, y[l + 1] - y[l] + .4);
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
  const pincel = el("abs", e, { width: lado * .55, zIndex: 3 }, "img");
  pincel.src = "arte/p_pincel.webp";
  await rola(980, t => {
    pinta(tela, img, (k % D.atlas.col) * 168, ((k / D.atlas.col) | 0) * 168, 168, 168, 3, t);
    const f = Math.min(3.999, t * 4), n = f | 0, u = f - n;
    pincel.style.transform = `translate(${(n % 2 ? 1 - u : u) * lado * .8 - lado * .08}px,${(f / 4) * lado * .8 - lado * .42}px) rotate(${n % 2 ? -8 : 6}deg)`;
  });
  anim(pincel, [{ opacity: 1 }, { opacity: 0 }], 160).then(() => pincel.remove());
  vesteFig(e, id, lado, true); tela.remove();
  respinga(e, lado / 2, lado / 2, lado);
  return anim(e, [{ transform: "scale(1)" }, { transform: "scale(1.24)" }, { transform: "scale(1)" }], 420, { easing: mola, fill: "none" });
}
function respinga(pai, x, y, lado, brilha = false) {
  const cores = ["#f3b335", "#55b53a", "#4aa3d8", "#e8502f"];
  for (let i = 0; i < 9; i++) {
    const a = (i / 9) * 6.28 + .3, d = lado * (.62 + (i % 3) * .12), t = brilha ? 11 + (i % 3) * 4 : 5 + (i % 3) * 2;
    const g = el("abs", pai, { left: x - t / 2, top: y - t / 2, width: t, height: t, borderRadius: brilha ? 0 : "50%", background: brilha ? "url(arte/u_brilho.webp) 50%/contain no-repeat" : cores[i % 4], pointerEvents: "none", zIndex: 4 });
    anim(g, [{ transform: "translate(0,0) scale(.4)", opacity: 1 }, { transform: `translate(${Math.cos(a) * d}px,${Math.sin(a) * d}px) scale(1) rotate(40deg)`, opacity: 1, offset: .6 }, { transform: `translate(${Math.cos(a) * d * 1.1}px,${Math.sin(a) * d * 1.1 + 8}px) scale(0) rotate(90deg)`, opacity: 0 }], 620, { delay: brilha ? (i % 3) * 50 : 0 }).then(() => g.remove());
  }
}
/* a figura sai de um lugar da tela e cai em outro, em arco */
async function voa(id, de, ate, ms = 460, cor = conhece(id)) {
  const lado = ate.w, e = el("abs", ar, { left: ate.x, top: ate.y, width: lado, height: lado }), f = fig(e, id, lado / 2, lado / 2, lado, cor);
  const dx = de.x + de.w / 2 - ate.x - lado / 2, dy = de.y + de.h / 2 - ate.y - lado / 2, k = de.w / lado;
  anim(f, [{ transform: "rotate(0)" }, { transform: `rotate(${dx > 0 ? -14 : 14}deg)`, offset: .45 }, { transform: "rotate(0)" }], ms);
  await anim(e, [{ transform: `translate(${dx}px,${dy}px) scale(${k})`, easing: "cubic-bezier(.3,0,.6,1)" }, { transform: `translate(${dx * .42}px,${dy * .4 - 54}px) scale(${(k + 1) / 2 + .16})`, offset: .55, easing: "cubic-bezier(.4,0,.8,.7)" }, { transform: "none" }], ms, { easing: "linear" });
  e.remove();
}
const paginas = ["horta", "criacoes", "lagoa", "bancada", "natureza", "passeios", "vila", "feira", "tesouros", "presentes", "amigos"];
const ICONES = { horta: "@sprout", criacoes: "@coop", lagoa: "@pond", bancada: "@workbench", natureza: "@bosque", passeios: "@leash", vila: "@mill", feira: "@stall", tesouros: "@mound", presentes: "*presente", amigos: "!pipoca" };
const doLugar = p => [...new Set(D.paginas[p].f.flatMap(f => f[1]))];
const conta = p => { const t = doLugar(p); return [t.filter(conhece).length, t.length]; };
const fracao = p => { const [a, b] = conta(p); return a === b ? 1 : a ? .14 + .8 * a / b : 0; };
function cena(pai, p, x, y, w, h, quanto = fracao(p)) {
  const e = el("cena", pai, { left: x, top: y, width: w, height: h }), lw = Math.max(w, h * 720 / 468), hi = lw * 468 / 720, d = (h - hi) * .55, ex = (w - lw) / 2;
  const risco = el("abs", e, { left: ex, top: d, width: lw, height: hi }, "img"), tela = el("", e, { inset: "auto", left: ex, top: d, width: lw, height: hi }, "canvas");
  risco.src = `arte/${p}_l.webp`;
  tela.width = Math.min(720, Math.round(lw * 2.6)); tela.height = Math.round(tela.width * 468 / 720);
  const semente = Object.keys(D.paginas).indexOf(p) + 1;
  e.pintar = q => { quanto = q; return imagem(p).then(i => pinta(tela, i, 0, 0, 720, 468, semente, quanto)); };
  e.crescer = async (de, ate, ms = 700) => { const i = await imagem(p); quanto = ate; await rola(ms, t => pinta(tela, i, 0, 0, 720, 468, semente, de + (ate - de) * t)); };
  e.pintar(quanto);
  return e;
}
function laranja(pai, texto, x, y, w, fn, grande = false) {
  const b = el("laranja" + (grande ? " g" : ""), pai, { left: x, top: y, width: w }, "button");
  b.textContent = texto;
  return toque(b, fn);
}
const ESQ = "M15 4 7 12l8 8", DIR = "M9 4l8 8-8 8";

/* ------------------------------------------------ o Tiro que lê junto */
const POSE = { olha: 0, pisca: 1, le: 2, feliz: 3, opa: 4, pensa: 5, ri: 6, aponta: 7 };
let poseBase = "olha", poseVez = 0;
function pose(n) { tiro.firstChild.style.backgroundPosition = `${POSE[n] / 7 * 100}% 0`; }
async function reage(n, ms = 1500, pulo = true) {
  const vez = ++poseVez;
  pose(n);
  if (pulo) anim(tiro, [{ transform: "none" }, { transform: "scale(1.07,.9)", offset: .18 }, { transform: "translateY(-9px) scale(.97,1.05)", offset: .48 }, { transform: "scale(1.04,.95)", offset: .78 }, { transform: "none" }], 460, { easing: "ease-out", fill: "none" });
  await espera(ms);
  if (vez === poseVez) pose(poseBase);
}
(async () => { for (;;) { await espera(2600 + Math.random() * 2600); const vez = poseVez; if (tiro.firstChild.style.backgroundPosition.startsWith("0%")) { pose("pisca"); await espera(150); if (vez === poseVez) pose(poseBase); } if (calmo) return; } })();
let falaVez = 0;
async function fala(texto, ms = 2600) {
  const vez = ++falaVez, tinha = balao.classList.contains("on");
  balao.style.width = ""; balao.textContent = texto;
  const largo = 360 - G.xBalao - 8;
  balao.style.maxWidth = largo + "px"; balao.style.fontSize = texto.length > 25 ? "14px" : "";
  balao.classList.add("on");
  varal.classList.toggle("sobe", G.aperta);
  balao.getAnimations().forEach(a => a.cancel());
  anim(balao, tinha ? [{ transform: "scale(.94)", opacity: 1 }, { transform: "none", opacity: 1 }] : [{ transform: "scale(.2)", opacity: 0 }, { opacity: 1, offset: .4 }, { transform: "none", opacity: 1 }], tinha ? 220 : 340, { easing: mola });
  await espera(calmo ? 60 : ms); if (calmo) await new Promise(r => setTimeout(r, ms));
  if (vez === falaVez) calaBoca();
}
function calaBoca() {
  falaVez++;
  if (!balao.classList.contains("on")) return;
  balao.classList.remove("on"); varal.classList.remove("sobe");
  anim(balao, [{ transform: "none", opacity: 1 }, { transform: "scale(.6)", opacity: 0 }], 180);
}

/* ------------------------------------------------ o livro */
const CAPA = { esq: 22, topo: 9, larg: 308 };
let folhas = null, vivo = null, vista = null, giro = null;
const VISTAS = {};
/* a dupla de páginas inteira; a mesma vista escrita duas vezes sai igual, e é isso que deixa a folha virar */
function dupla(v, op = {}) {
  const e = el("par", null, { left: 0, width: CAPA.larg });
  el("meia e", e, { left: 0, width: CAPA.larg / 2 }); el("meia d", e, { left: CAPA.larg / 2, width: CAPA.larg / 2 });
  e.entra = []; e.op = op; e.v = v;
  VISTAS[v.t](e, v, G.hp);
  el("lombada", e, { left: CAPA.larg / 2 - 18 });
  return e;
}
function metade(lado, par) {
  const m = el("par", null, { left: lado === "d" ? CAPA.larg / 2 : 0, width: CAPA.larg / 2, overflow: "hidden" });
  par.style.left = lado === "d" ? -CAPA.larg / 2 + "px" : "0"; m.appendChild(par);
  return m;
}
function comecaGiro(v, dir, op = {}) {
  terminaGiro();
  const g = { v, dir, velho: vivo, velha: vista, novo: dupla(v, op) };
  folhas.insertBefore(g.novo, vivo);
  g.resto = metade(dir > 0 ? "e" : "d", vivo); folhas.appendChild(g.resto);
  g.folha = el("folha", folhas, { left: CAPA.larg / 2, width: CAPA.larg / 2, transformOrigin: "0 50%" });
  const lado = (qual, par) => { const m = metade(qual, par); m.className = "meia"; m.style.left = "0"; g.folha.appendChild(m); m.som = el("sombra", m); return m; };
  g.frente = lado("d", dupla(dir > 0 ? g.velha : v, { ...op, copia: true }));
  g.costas = lado("e", dupla(dir > 0 ? v : g.velha, { ...op, copia: true })); g.costas.classList.add("costas");
  g.chao = el("sombra", g.resto);
  g.poe = p => {
    g.p = p;
    const a = dir > 0 ? p : 1 - p, s = Math.sin(a * Math.PI);
    g.folha.style.transform = `rotateY(${-180 * a}deg) skewY(${-5 * s}deg) scaleX(${1 - .05 * s})`;
    g.frente.som.style.opacity = s * .34; g.costas.som.style.opacity = s * .3; g.chao.style.opacity = s * .16;
  };
  g.fim = passou => {
    if (giro !== g) return;
    giro = null; g.vez = -1;
    g.folha.remove(); g.resto.remove();
    if (passou) { vivo = g.novo; vista = v; vivo.entra.forEach(f => f()); }
    else { g.velho.style.left = "0"; folhas.appendChild(g.velho); g.novo.remove(); vivo = g.velho; }
  };
  g.poe(0);
  giro = g;
  return g;
}
function terminaGiro() { if (giro) giro.fim(true); }
const suave = t => t < .5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2;
async function correGiro(g, ate, ms) {
  const de = g.p, vez = g.vez = (g.vez || 0) + 1;
  await rola(ms * Math.max(.3, Math.abs(ate - de)), t => { if (g.vez === vez) g.poe(de + (ate - de) * suave(t)); });
  if (g.vez === vez) g.fim(ate === 1);
}
/* a ordem do caderno: cada lugar e, em seguida, as coisas dele */
const ORDEM = paginas.flatMap(p => [{ t: "lugar", p }, ...doLugar(p).map(id => ({ t: "item", id, p }))]);
const ondeFica = v => v.t === "lugar" ? ORDEM.findIndex(o => o.t === "lugar" && o.p === v.p) : ORDEM.findIndex(o => o.id === v.id && (!v.p || o.p === v.p));
const vezDe = v => v.t === "roupa" ? 1000 + D.roupas.indexOf(v.id) : v.t === "truque" ? 900 + v.k : v.t === "dia" ? 1100 + v.k : v.t === "demo" ? 2000 + v.k : ondeFica(v);
const mesma = (a, b) => a && b && a.t === b.t && a.id === b.id && a.k === b.k && (a.t !== "lugar" || a.p === b.p) && (a.m || 0) === (b.m || 0) && (a.g || 0) === (b.g || 0);
async function mostra(v, op = {}) {
  if (mesma(v, vista) && !giro) { op.igual && op.igual(); return; }
  if (giro) terminaGiro();
  const dir = op.dir || (vezDe(v) >= vezDe(vista) ? 1 : -1);
  const temVoo = op.de && v.id && casa[v.id] !== undefined;
  const g = comecaGiro(v, dir, { voa: temVoo });
  marca(v);
  const correr = correGiro(g, 1, op.ms || 470);
  if (temVoo) {
    const n = g.novo, a = n.alvo;
    const chao = { x: livroX() + CAPA.esq + a.x - a.lado / 2, y: G.yL + CAPA.topo + a.y - a.lado / 2, w: a.lado, h: a.lado };
    await Promise.all([voa(v.id, op.de, chao, 520, conhece(v.id) && !porPintar.has(v.id)), correr]);
    if (vivo === n && n.isConnected) { a.e.style.visibility = ""; amassa(a.e); respinga(n, a.x, a.y, a.lado * .8, conhece(v.id)); n.pousou && n.pousou(); }
  } else await correr;
}
/* a mesma página de novo, sem virar a folha */
function refaz() { if (giro) terminaGiro(); const n = dupla(vista, { pronto: true }); folhas.replaceChild(n, vivo); vivo = n; n.entra.forEach(f => f()); }
const livroX = () => 1;

/* ------------------------------------------------ lugar: a cena inteira nas duas páginas */
const porPintar = new Set();
const FALAS = {
  garden: "Dá para plantar!", orchard: "Cresce no pomar!", greenhouse: "Nasce na estufa!", workbench: "Dá para fazer na bancada!", atelier: "Faz no ateliê!", blender: "Faz no liquidificador!", stove: "Faz no fogão!",
  chicken_coop: "Mora com as galinhas!", cow_barn: "Vem do curral!", mill: "O moinho faz!", dairy: "Vem da queijaria!", sewing: "Dá para costurar!", pond: "Mora na lagoa!", stall: "Vende na banca!", cart: "O Feirante vende!",
  bosque: "Tem no Bosque!", caverna: "Tem na Caverna!", prado: "Tem no Prado!", leash: "A gente acha passeando!", mound: "Eu acho farejando!", praca: "Mora na Praça!"
};
VISTAS.lugar = (c, v, h) => {
  const s = cena(c, v.p, 2, 1, 304, h - 2, c.op.copia || c.op.pronto ? undefined : 0), [a, b] = conta(v.p), pg = D.paginas[v.p];
  s.classList.add("borrada");
  if (c.op.copia) s.pintar(0);
  c.cena = s;
  if (!c.op.copia) c.entra.push(() => s.crescer(0, fracao(v.p), 760));
  const t = el("letra contorno", c, { left: 12, top: h - 58, fontSize: 24 }); t.textContent = pg.t;
  const f = c.ficha = el("ficha" + (a === b ? " mel" : ""), c, { left: 11, top: h - 31 }); f.textContent = `${a} de ${b}`;
  const w = Math.min(140, 34 + pg.ir.length * 8.4);
  laranja(c, pg.ir, 298 - w, h - 42, w, () => parte(v.p));
};

/* ------------------------------------------------ uma coisa: à esquerda ela, à direita de onde vem e para que serve */
const tempo = s => !s ? "" : s < 60 ? s + " s" : s < 3600 ? Math.round(s / 60) + " min" : (s / 3600).toLocaleString("pt-BR", { maximumFractionDigits: 1 }) + " h";
const GENTE = { "@face_lais": ["Casa", "@house", "Cuida do Tiro com você", "presentes"], "@face_bloblo": ["Sítio", "@coop", "Ensina a plantar e a pescar", "horta"], "@face_merchant": ["Sítio", "@cart", "Compra pratos na carroça", "feira"], "@face_nina": ["Praça", "@leash", "Ensina truques", "amigos"], "@talk_guide": ["Bosque", "@bosque", "Mostra as trilhas", "natureza"], "@face_artisan": ["Vila", "@sewing", "Costura as roupas", "vila"] };
VISTAS.item = VISTAS.roupa = (c, v, h) => {
  const id = v.id, no = D.nos[id], m = v.m || 0, modo = no.de[m], nova = porPintar.has(id), cor = conhece(id) && !nova, tem = D.tem[id];
  const longo = no.n.length > 14, lado = Math.min(128, h - (tem ? 56 : 38) - (longo ? 20 : 0)), y = lado / 2 + (tem ? 4 : 10);
  el("abs", c, { left: 77 - lado * .72, top: y - lado * .62, width: lado * 1.44, height: lado * 1.24, borderRadius: "50%", background: `radial-gradient(closest-side,rgba(255,199,84,${cor ? .62 : .2}),rgba(255,199,84,0))` });
  const e = fig(c, id, 77, y, lado, cor);
  if (GENTE[id]) e.classList.add("rosto");
  c.alvo = { e, x: 77, y, lado };
  if (c.op.voa) e.style.visibility = "hidden";
  const base = y + lado / 2 + 1, n = el("letra", c, { left: 5, width: 144, top: base, textAlign: "center", fontSize: longo ? 16 : 19 }); n.textContent = no.n;
  if (tem) { const f = el("ficha", c, { left: 77, top: h - 27, transform: "translateX(-50%)" }); f.textContent = id[0] === "#" ? "é do Tiro" : "tem " + tem; }
  if (!c.op.copia) {
    const pintar = () => { porPintar.delete(id); pintaFig(e, id, lado, 160).then(() => chegouCor(id)); };
    if (nova) c.op.voa ? (c.pousou = pintar) : c.entra.push(pintar);
    e.style.pointerEvents = "auto";
    toque(e, () => { amassa(e); respinga(c, 77, y, lado * .7, true); });
  }
  /* a página da direita: um cartão para cada resposta */
  const linhas = [];
  let pag = no.p && no.p[0], texto = pag && D.paginas[pag] ? D.paginas[pag].ir : "";
  const roupa = id[0] === "#", nota = t => (y0, a) => { el("letra", c, { left: 164, width: 132, top: y0, height: a, display: "flex", alignItems: "center", fontSize: 14, lineHeight: "16px" }).textContent = t; };
  if (modo) {
    const quem = modo[0][0] === "=" ? modo[0].slice(1) : "", lu = D.lugares[modo[0]] || ["Presente", "", ""];
    if (lu[2]) { pag = lu[2]; texto = D.paginas[pag].ir; }
    linhas.push([42, (y0, a) => origem(c, y0, a, quem ? "" : lu[1], quem, quem ? "Presente" : lu[0], quem ? "de " + ({ lais: "Laís", bloblo: "vovó", merchant: "Feirante", nina: "Nina" })[quem] : [tempo(modo[2]), modo[3] > 1 && no.de.length < 2 ? "dá " + modo[3] : "", modo[4]].filter(Boolean).join(" · "), no.de.length > 1 ? () => mostra({ ...v, m: (m + 1) % no.de.length }, { dir: 1 }) : null)]);
    const itens = Object.entries(modo[1]);
    if (itens.length && !(roupa && tem)) linhas.push([41, (y0, a) => fila(c, y0, a, "Precisa", itens.map(([i, q]) => [i, `${D.tem[i] || 0}/${q}`, (D.tem[i] || 0) >= q]))]);
  } else if (GENTE[id]) {
    const g = GENTE[id]; pag = g[3]; texto = g[0] === "Praça" ? "Ir à Praça" : "";
    linhas.push([42, (y0, a) => origem(c, y0, a, casa[g[1]] === undefined ? "@coop" : g[1], "", g[0], "é onde mora")], [40, nota(g[2])]);
  }
  if (roupa) { linhas.push([40, nota(vestido === id ? "Ele está usando!" : conhece(id) ? "Já é do Tiro. Quer ver nele?" : modo ? "Ele vai ficar lindo!" : "Ganhe nas missões e na Vila.")]); if (conhece(id)) texto = vestido === id ? "Tirar" : "Vestir"; else if (!modo) texto = ""; }
  const usos = [...(no.vira || []), ...(no.come ? ["*tiro"] : [])];
  if (usos.length) {
    const por = usos.length > 3 ? 2 : 3, g = (v.g || 0) % Math.ceil(usos.length / por);
    linhas.push([36, (y0, a) => fila(c, y0, a, "Serve", usos.slice(g * por, g * por + por).map(i => [i]), usos.length > por ? () => mostra({ ...v, g: g + 1 }, { dir: 1 }) : null, usos.length - por)]);
  }
  const vao = 4, sobra = () => h - 6 - (texto ? 44 : 4) - vao * (linhas.length - 1), total = () => linhas.reduce((t, l) => t + l[0], 0);
  if (linhas.length > 2 && sobra() < total() * .84) linhas.pop();
  const cabe = Math.min(1, sobra() / total()); linhas.forEach(l => (l[0] *= cabe));
  const livre = sobra(), soma = total(), mais = Math.max(0, Math.min(18, (livre - soma) / linhas.length));
  let yy = 5 + Math.max(0, livre - soma - mais * linhas.length) / 2;
  linhas.forEach(([alt, fn]) => { el("papelzinho", c, { left: 158, top: yy, width: 144, height: alt + mais }); fn(yy, alt + mais); yy += alt + mais + vao; });
  if (texto) laranja(c, texto, 160, h - 42, 140, () => roupa && conhece(id) ? veste(id) : parte(pag));
};
function origem(c, y, a, ic, quem, nome, nota, outra) {
  const l = Math.min(outra ? 38 : 48, a - 2), x = 161, tx = x + l + 4, w = (outra ? 268 : 301) - tx, d = el("disco", c, { left: x, top: y + (a - l) / 2, width: l, height: l });
  if (quem) { const r = el("", d, {}, "img"); r.src = `arte/r_${quem}.webp`; } else fig(d, ic, l / 2, l / 2, l * .84, true);
  const t = el("abs", c, { left: tx, width: w, top: y, height: a, display: "flex", flexDirection: "column", justifyContent: "center", gap: 3, pointerEvents: "none" });
  const n = el("letra", t, { position: "static", fontSize: nome.length > 9 || outra ? 14 : 16 }); n.textContent = nome;
  if (nota) el("miudo", t, { position: "static" }).textContent = nota;
  if (outra) { const b = el("outra", c, { left: 269, top: y + a / 2 - 15 }, "button"); b.innerHTML = `<svg viewBox="0 0 24 24"><path d="${DIR}"/></svg>`; toque(b, outra); }
}
function fila(c, y, a, nome, itens, mais, quantos) {
  const x = nome === "Serve" ? 197 : 206, passo = Math.min(nome === "Serve" ? 42 : 44, (299 - x - (mais ? 32 : 0)) / itens.length);
  el("miudo", c, { left: 164, top: y, height: a, display: "flex", alignItems: "center" }).textContent = nome;
  itens.forEach(([i, cont, ok], k) => {
    const bt = el("toque", c, { left: x + k * passo, top: y, width: passo, height: a }, "button"), meio = passo / 2, l = Math.min(passo, cont ? a - 10 : a - 3, 42), my = cont ? l / 2 + 1 : a / 2;
    if (i === "*tiro") { const r = el("abs", bt, { left: meio - l * .43, top: my - l * .43, width: l * .86 }, "img"); r.src = "arte/g_liked.webp"; toque(bt, () => { anim(r, [{ transform: "none" }, { transform: "scale(1.35) rotate(-10deg)" }, { transform: "scale(1.2) rotate(9deg)" }, { transform: "none" }], 620, { fill: "none" }); fala("Eu como tudinho!"); reage("ri", 1700); }); return; }
    if (i === "*cozinhar") { fig(bt, "@stove", meio, my, l, true); toque(bt, () => parte("cozinha")); return; }
    const f = fig(bt, i, meio, my, l, i === "@coin" || conhece(i));
    if (cont) el("conta" + (ok ? "" : " nao"), bt, { top: Math.min(my + l / 2 - 3, a - 13) }).textContent = i === "@coin" ? cont.split("/")[1] : cont;
    toque(bt, () => i === "@coin" ? fala("Moedinhas da banca!") : abreItem(i, caixaDe(f)));
  });
  /* uma coisa só: cabe o nome ao lado */
  if (itens.length === 1 && !mais) el("letra", c, { left: x + passo + 3, width: 298 - x - passo, top: y, height: a, display: "flex", alignItems: "center", fontSize: 13, lineHeight: "14px" }).textContent = { "*tiro": "O Tiro come", "*cozinhar": "Cozinhar", "@coin": "Moedas" }[itens[0][0]] || nomeDe(itens[0][0]);
  if (mais) { const b = el("outra", c, { left: 269, top: y + a / 2 - 15, font: "600 13px/1 Fredoka" }, "button"); b.textContent = "+" + quantos; toque(b, mais); }
}
/* a roupa sai da página, voa até ele e fica; tocar de novo tira */
let vestido = null;
function poeRoupa() {
  tiro.querySelectorAll(".fig").forEach(e => e.remove());
  if (!vestido) return null;
  const e = fig(tiro, vestido, G.tiro * .3, G.tiro * .235, G.tiro * .31, true); e.style.rotate = "-20deg"; e.style.pointerEvents = "none"; e.style.filter = "drop-shadow(0 2px 1px rgba(60,25,8,.45))";
  return e;
}
async function veste(id) {
  if (ocupado) return;
  if (vestido === id) { vestido = null; poeRoupa(); fala("Depois eu uso de novo!"); reage("pisca", 1200); return refaz(); }
  ocupado = true; vestido = id;
  const e = poeRoupa(), para = caixaDe(e); e.style.visibility = "hidden"; pose("opa");
  await voa(id, caixaDe(vivo.alvo.e), para, 560, true);
  e.style.visibility = ""; pula(e); respinga(ar, para.x + para.w / 2, para.y + para.h / 2, 60, true); ocupado = false;
  fala("Fiquei lindo?"); reage("feliz", 1900); refaz();
}

/* ------------------------------------------------ o que o Tiro sabe, veste e viveu */
const TRUQUES = [["sit", "Senta", 1], ["paw", "Dá a pata", 1], ["lie_down", "Deita", 1], ["roll", "Rola", 0], ["spin", "Gira", 0], ["talk", "Fala", 0]];
const DIARIO = [["fish_tilapia", "Pescou a primeira tilápia", "Hoje"], ["@face_merchant", "Conheceu o Feirante", "Hoje"], ["bed_gift", "Dormiu na caminha nova", "Ontem"], ["carrot", "Colheu a primeira cenoura", "Domingo"], ["milk_tooth", "Virou Filhotinho", "Domingo"]];
function cachorro(pai, x, pe, alt) {
  const e = el("cao", pai); let laco = 0;
  const poe = (t, q) => { const w = D.truques[t] * alt / 300; e.style.width = w + "px"; e.style.height = alt + "px"; e.style.left = x - w / 2 + "px"; e.style.top = pe - alt + "px"; e.style.backgroundImage = `url(arte/t_${t}.webp)`; e.style.backgroundSize = `${w * 6}px ${alt}px`; e.style.backgroundPosition = `${-q * w}px 0`; };
  e.faz = async t => { const meu = ++laco; for (const q of [0, 1, 2, 3, 4, 5, 4, 5, 4, 5]) { if (meu !== laco || !e.isConnected) return; poe(t, q); await espera(q > 3 ? 190 : 100); } if (t === "lie_down" || t === "roll") for (const q of [3, 2, 1]) { if (meu !== laco) return; poe(t, q); await espera(90); } poe("paw", 0); };
  e.poe = poe;
  poe("paw", 0);
  if (!calmo) e.animate([{ transform: "scale(1)" }, { transform: "scale(1.012,.985)" }, { transform: "scale(1)" }], { duration: 2400, iterations: Infinity, easing: "ease-in-out" });
  return e;
}
VISTAS.truque = (c, v, h) => {
  const [t, nome, sabe] = TRUQUES[v.k], alt = Math.min(140, h - 18);
  if (sabe) el("abs", c, { left: 4, top: 8, width: 146, height: h - 14, background: "radial-gradient(closest-side,rgba(142,208,90,.6),rgba(255,214,110,.35) 60%,rgba(255,214,110,0))" });
  el("abs", c, { left: 77 - alt * .3, top: h - 21, width: alt * .6, height: 13, borderRadius: "50%", background: "rgba(90,50,20,.2)" });
  const cao = cachorro(c, 77, h - 13, alt);
  if (!sabe) { cao.poe(t, 5); cao.style.filter = "sepia(1) saturate(.6) brightness(1.5) opacity(.4)"; }
  el("letra", c, { left: 160, width: 142, top: h * .12, fontSize: 23, textAlign: "center" }).textContent = nome;
  if (sabe) {
    const y = h * .12 + 30, a = h - 54 - y; el("papelzinho", c, { left: 160, top: y, width: 142, height: a }); gesto(c, t, 160, y, 142, a);
    if (!c.op.copia) c.entra.push(() => cao.faz(t));
    laranja(c, "Fazer de novo", 162, h - 48, 138, () => { cao.faz(t); reage("feliz", 1600); });
  } else {
    el("papelzinho", c, { left: 160, top: h * .12 + 28, width: 142, height: 50 }); origem(c, h * .12 + 28, 50, "", "nina", "Nina", "ensina na Praça");
    laranja(c, "Ir à Praça", 166, h - 48, 130, () => parte("amigos"));
  }
};
/* o gesto do truque, desenhado sem parar com a mãozinha em cima */
const GESTOS = { sit: "M71 54V10", lie_down: "M71 8V50", paw: "M56 8V34a15 15 0 0 0 30 0V27" };
function gesto(pai, t, x, y, w, h) {
  const d = GESTOS[t], anda = (n, v) => calmo ? "" : `<animate attributeName="${n}" values="${v}" keyTimes="0;.15;.62;.9;1" dur="2.2s" repeatCount="indefinite"/>`;
  const q = el("abs", pai, { left: x, top: y, width: w, height: h });
  q.innerHTML = `<svg viewBox="0 0 142 66" width="100%" height="100%"><path d="${d}" fill="none" stroke="#e3c79a" stroke-width="13" stroke-linecap="round"/><path d="${d}" pathLength="100" fill="none" stroke="#f6a21c" stroke-width="13" stroke-linecap="round" stroke-dasharray="100 200" stroke-dashoffset="0">${anda("stroke-dashoffset", "100;100;0;0;100")}${anda("opacity", "0;1;1;1;0")}</path>${calmo ? "" : `<g><image href="arte/mao.webp" x="-9" y="-4" width="30" height="34"/><animateMotion path="${d}" keyPoints="0;0;1;1;1" keyTimes="0;.15;.62;.9;1" calcMode="linear" dur="2.2s" repeatCount="indefinite"/>${anda("opacity", "0;1;1;1;0")}</g>`}</svg>`;
}
VISTAS.dia = (c, v, h) => {
  const [id, t, quando] = DIARIO[v.k], lado = Math.min(96, h - 60);
  const f = el("abs", c, { left: 77 - lado / 2 - 9, top: 13, width: lado + 18, height: lado + 34, background: "#fffdf6", border: "2px solid #c99a63", borderRadius: "7px", boxShadow: "0 4px 6px rgba(90,45,15,.3)", transform: "rotate(-4deg)" });
  el("abs", f, { left: 7, top: 7, right: 7, height: lado, borderRadius: "4px", background: "linear-gradient(#cfeaf3,#d8edb4)" });
  fig(f, id, lado / 2 + 7, lado / 2 + 7, lado * .82, true);
  el("miudo", f, { left: 0, right: 0, bottom: 6, textAlign: "center", fontSize: 13 }).textContent = quando;
  el("letra", c, { left: 166, width: 134, top: 0, height: h - 6, display: "flex", alignItems: "center", textAlign: "center", justifyContent: "center", fontSize: 20, lineHeight: "24px" }).textContent = t;
};

/* ------------------------------------------------ Ajuda: vê o gesto, não lê */
const AJUDAS = [["plantar", "Plantar", "horta", "Puxe a semente até a terra!"], ["cozinhar", "Cozinhar", "cozinha", "Jogue tudo na panela!"], ["pescar", "Pescar", "lagoa", "Leve a isca até o peixe!"], ["farejar", "Farejar", "tesouros", "Viu um montinho? Toque nele!"], ["passear", "Passear", "passeios", "Toque para pular!"], ["truque", "Truques", "amigos", "Desenhe com o dedo e eu faço!"]];
VISTAS.demo = (c, v, h) => {
  const q = el("abs", c, { left: 2, top: 2, width: 304, height: h - 4, overflow: "hidden", borderRadius: "8px" }), k = 304 / 320, d = el("abs", q, { left: 0, top: 0, width: 320, height: (h - 4) / k, transform: `scale(${k})`, transformOrigin: "0 0" });
  const fundo = cena(q, AJUDAS[v.k][2], 0, 0, 304, h - 4, 1); fundo.classList.add("borrada"); fundo.style.opacity = .3; q.insertBefore(fundo, d);
  if (!c.op.copia) c.entra.push(async () => { while (vivo === c && c.isConnected) { d.textContent = ""; await DEMOS[AJUDAS[v.k][0]](d, (h - 4) / k); await espera(800); if (calmo) await new Promise(r => setTimeout(r, 2500)); } });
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
    const o = el("abs", q, { borderRadius: "50%", left: 236 - 52, top: h * .66 - 52, width: 104, height: 104, background: "none", border: "7px solid #f6b62c" }); pula(o);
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


/* ------------------------------------------------ a caixa de baixo: lugares e cartões */
let aba = "mundo", escolhidoLugar = "horta", grupo = "truques", cartas = null, discos = null;
const flor = (pai, x, y, l = 24) => { const f = el("flor", pai, { left: x, top: y, width: l, height: l * .97 }); return f; };
const temFlor = p => doLugar(p).some(i => porPintar.has(i));
function anel(b, q) { const c = b.querySelector(".anel"); if (c) c.style.strokeDashoffset = 141.4 * (1 - q); }
function disco(pai, x, id, nome, ic, q) {
  const b = el("lugar", pai, { left: x }, "button"); b.dataset.p = id;
  b.innerHTML = `${q === undefined ? "" : `<svg viewBox="0 0 50 50"><circle class="fundo" cx="25" cy="25" r="22.5"/><circle class="anel" cx="25" cy="25" r="22.5" stroke-dasharray="141.4" stroke-dashoffset="${141.4 * (1 - q)}"/></svg>`}<i></i><b>${nome}</b>`;
  const i = b.querySelector("i");
  if (ic[0] === "*" || ic.startsWith("arte")) { const m = el("abs", i, { left: 7, top: 6, width: 32, height: 32, objectFit: "contain" }, "img"); m.src = ic === "*presente" ? "arte/u_presente.webp" : ic; }
  else fig(i, ic, 23, 22, 37, true);
  return b;
}
function enche(rapido) {
  bandeja.querySelectorAll(".rola,#pontos,.seta,.laranja,.solta").forEach(e => e.remove());
  cartas = null; discos = null;
  if (aba === "ajuda") return encheAjuda(rapido);
  discos = el("rola", bandeja); discos.id = "discos";
  if (aba === "mundo") {
    paginas.forEach((p, k) => {
      const [a, b] = conta(p), bt = disco(discos, 3 + k * 61, p, D.paginas[p].t, ICONES[p], a / b);
      if (temFlor(p)) bt.flor = flor(bt, 40, 1);
      toque(bt, () => abreLugar(p));
    });
    el("abs", discos, { left: 3 + paginas.length * 61 + 6, top: 0, width: 1, height: 1 });
  } else [["truques", "Truques", "arte/p_tiro.webp"], ["roupas", "Roupas", "#yellow_bow"], ["diario", "Diário", "arte/p_caderno.webp"]].forEach(([g, t, ic], k) => toque(disco(discos, 47 + k * 90, g, t, ic), () => abreGrupo(g)));
  if (!rapido) [...discos.children].forEach((e, k) => k < 7 && pula(e, 60 + k * 45));
  arrastavel(discos);
  distribui(rapido);
}
function listaAtual() {
  if (aba === "mundo") return doLugar(escolhidoLugar).map(id => ({ v: { t: "item", id, p: escolhidoLugar }, n: nomeDe(id), id }));
  if (grupo === "roupas") return [...D.roupas].sort((a, b) => conhece(b) - conhece(a)).map(id => ({ v: { t: "roupa", id }, n: nomeDe(id), id }));
  if (grupo === "diario") return DIARIO.map(([id, , q], k) => ({ v: { t: "dia", k }, n: ["Pescaria", "Amigo novo", "Caminha", "Colheita", "Cresceu!"][k], id, cor: true }));
  return TRUQUES.map(([t, n, sabe], k) => ({ v: { t: "truque", k }, n, truque: t, cor: sabe }));
}
function distribui(rapido, dir = 1) {
  const velhas = cartas; bandeja.querySelectorAll("#pontos,.seta").forEach(e => e.remove());
  if (velhas) { velhas.id = ""; velhas.style.pointerEvents = "none"; velhas.remove(); }
  const lista = listaAtual(), col = aba === "tiro" && grupo !== "roupas" ? 3 : 4, por = col * G.lin, w = (332 - (col - 1) * 7) / col, lin = lista.length > por ? G.lin : Math.max(2, Math.ceil(lista.length / col)), hc = Math.min(108, (G.lin * G.carta + (G.lin - 1) * 7 - (lin - 1) * 7) / lin);
  cartas = el("rola", bandeja, { top: 71, height: lin * hc + (lin - 1) * 7 + 10 }); cartas.id = "cartas";
  const nPg = Math.ceil(lista.length / por);
  for (let p = 0; p < nPg; p++) {
    const pg = el("pg", cartas, { left: p * 332 });
    lista.slice(p * por, (p + 1) * por).forEach((it, k) => {
      const b = el("carta" + (it.id && !it.cor && !conhece(it.id) ? " falta" : ""), pg, { left: (k % col) * (w + 7), top: 4 + ((k / col) | 0) * (hc + 7), width: w, height: hc }, "button");
      b.v = it.v; const lado = Math.min(w - 10, hc - 30);
      if (it.truque) { const a = lado + 4, wt = D.truques[it.truque] * a / 300; el("abs", b, { left: (w - 5) / 2 - wt / 2, top: 0, width: wt, height: a, background: `url(arte/t_${it.truque}.webp) ${-5 * wt}px 0/${wt * 6}px ${a}px no-repeat`, filter: it.cor ? "" : "sepia(1) saturate(.6) brightness(1.5) opacity(.45)" }); if (!it.cor) b.classList.add("falta"); }
      else b.fig = fig(b, it.id, (w - 5) / 2, (hc - 28) / 2 + 1, lado, it.cor || (conhece(it.id) && !porPintar.has(it.id)));
      const n = el("", b, {}, "b"); n.textContent = it.n; if (it.n.split(" ").some(p => p.length > 10) && col === 4) n.style.letterSpacing = "-.55px";
      if (porPintar.has(it.id) && it.v.t === "item") b.flor = flor(b, w - 24, -6);
      if (!rapido && p === 0) anim(b, [{ transform: `translate(${dir * 30}px,14px) scale(.7)`, opacity: 0 }, { opacity: 1, offset: .5 }, { transform: "none", opacity: 1 }], 330, { delay: 30 + (dir > 0 ? k % col : col - 1 - k % col) * 32 + ((k / col) | 0) * 40, easing: mola, fill: "backwards" });
      toque(b, () => tocaCarta(b, it));
    });
  }
  arrastavel(cartas);
  if (nPg > 1) {
    const p = el("", bandeja, { bottom: 13 }); p.id = "pontos"; for (let i = 0; i < nPg; i++) el(i ? "" : "on", p, {}, "i");
    const s = [-1, 1].map(d => { const b = el("seta" + (d < 0 ? " some" : ""), bandeja, { bottom: 6, left: d < 0 ? 22 : 276 }, "button"); b.innerHTML = `<svg viewBox="0 0 24 24"><path d="${d < 0 ? ESQ : DIR}"/></svg>`; toque(b, () => vaiPagina(Math.round(cartas.scrollLeft / 332) + d)); return b; });
    const minhas = cartas;
    cartas.addEventListener("scroll", () => { if (cartas !== minhas) return; const n = Math.round(cartas.scrollLeft / 332); [...p.children].forEach((e, i) => (e.className = i === n ? "on" : "")); s[0].classList.toggle("some", n === 0); s[1].classList.toggle("some", n === nPg - 1); }, { passive: true });
  }
  marca(giro ? giro.v : vista, true);
}
const vaiPagina = n => cartas.scrollTo({ left: Math.max(0, n) * 332, behavior: calmo ? "auto" : "smooth" });
/* no computador, arrastar com o mouse também rola */
function arrastavel(e) {
  let d = null;
  e.addEventListener("pointerdown", ev => { if (ev.pointerType === "mouse") d = { x: ev.clientX, s: e.scrollLeft }; });
  addEventListener("pointermove", ev => { if (!d || !e.isConnected) return; const dx = (ev.clientX - d.x) / esc; if (Math.abs(dx) > 5) { arrastou = true; e.style.scrollSnapType = "none"; } if (arrastou) e.scrollLeft = d.s - dx; });
  addEventListener("pointerup", () => { if (!d) return; d = null; if (!arrastou) return; e.style.scrollSnapType = ""; setTimeout(() => (arrastou = false), 40); });
}
function marca(v, parado) {
  if (discos) [...discos.children].forEach(b => { const on = b.dataset.p === (aba === "mundo" ? escolhidoLugar : grupo); if (b.dataset.p) b.classList.toggle("on", on); if (on && !b.jaVisto) { const x = b.offsetLeft - 137; discos.scrollTo({ left: x, behavior: calmo || parado ? "auto" : "smooth" }); } });
  if (!cartas) return;
  cartas.querySelectorAll(".carta").forEach(b => {
    const on = b.v && v && b.v.t === v.t && b.v.id === v.id && b.v.k === v.k; b.classList.toggle("on", on);
    if (on) { const pg = b.parentNode.offsetLeft / 332; if (pg !== Math.round(cartas.scrollLeft / 332)) parado ? (cartas.scrollLeft = pg * 332) : vaiPagina(pg); }
  });
}
function tocaCarta(b, it) {
  if (it.id && it.v.t !== "dia") return abreItem(it.id, caixaDe(b.fig), it.v.t, b);
  amassa(b, 300);
  if (it.v.t === "dia") { reage("ri", 1600); fala(["Fisguei sozinho!", "Ele comprou minha sopa!", "Que soneca boa!", "Eu ajudei a regar!", "Olha meu dentinho!"][it.v.k]); }
  else if (it.cor) { reage("feliz", 1700); fala("Esse eu já sei!"); } else { reage("pensa", 1700); fala("Esse a Nina me ensina!"); }
  mostra(it.v);
}
function frase(id) {
  const no = D.nos[id], m = no.de[0];
  if (porPintar.has(id)) return "Olha, coisa nova!";
  if (GENTE[id]) return conhece(id) ? "Eu gosto dessa pessoa!" : "Quem será?";
  if (id[0] === "#") return conhece(id) ? "Esse é meu!" : "Quero usar um dia!";
  if (!m) return "Que gostoso!";
  if (m[0][0] === "=") return conhece(id) ? "Foi presente!" : "Um dia vão me dar!";
  return FALAS[m[0]] || "Eu sei onde tem!";
}
function abreItem(id, de, tipo = "item", carta) {
  if (vista && vista.id === id && !giro) { amassa(vivo.alvo.e); respinga(vivo, vivo.alvo.x, vivo.alvo.y, vivo.alvo.lado * .7, true); reage("ri", 1200); return; }
  const p = tipo === "item" ? D.nos[id].p[0] : "";
  if (carta) amassa(carta, 300);
  if (tipo === "item" && (aba !== "mundo" || p !== escolhidoLugar)) { const outraAba = aba !== "mundo"; aba = "mundo"; const d = paginas.indexOf(p) > paginas.indexOf(escolhidoLugar) ? 1 : -1; escolhidoLugar = p; outraAba ? enche() : distribui(false, d); marcaBarra(); }
  fala(frase(id), 3000);
  if (porPintar.has(id)) reage("opa", 2400); else { poseVez++; pose("le"); espera(620).then(() => reage(conhece(id) ? "feliz" : "pensa", 1500)); }
  mostra({ t: tipo, id, p }, { de });
}
/* a tinta secou: a flor some, o anel cresce e o cartão fica colorido */
function chegouCor(id) {
  const p = D.nos[id].p[0];
  if (cartas) cartas.querySelectorAll(".carta").forEach(b => { if (b.v && b.v.id === id) { vesteFig(b.fig, id, parseFloat(b.fig.style.width), true); b.classList.remove("falta"); amassa(b); if (b.flor) { const f = b.flor; b.flor = null; anim(f, [{ transform: "none", opacity: 1 }, { transform: "scale(1.5) rotate(60deg)", opacity: 1, offset: .4 }, { transform: "scale(0) rotate(160deg)", opacity: 0 }], 460).then(() => f.remove()); } } });
  if (discos) [...discos.children].forEach(b => { if (b.dataset.p === p && b.flor && !temFlor(p)) { b.flor.remove(); b.flor = null; } });
  const [a, b] = conta(p); reage("ri", 1900); fala(`Agora são ${a} de ${b}!`, 2600);
}
function abreLugar(p) {
  const d = paginas.indexOf(p) >= paginas.indexOf(escolhidoLugar) ? 1 : -1, muda = p !== escolhidoLugar, [a, b] = conta(p);
  escolhidoLugar = p;
  if (muda) distribui(false, d);
  reage(a ? "feliz" : "pensa", 1400);
  fala(temFlor(p) ? "Tem coisa nova aqui!" : a === b ? "Já vi tudo daqui!" : a ? `Faltam ${b - a} para colorir!` : "Aqui eu ainda não fui!");
  mostra({ t: "lugar", p }, { igual: () => vivo.cena && vivo.cena.crescer(0, fracao(p), 760) });
}
function abreGrupo(g) {
  const ordem = ["truques", "roupas", "diario"], d = ordem.indexOf(g) >= ordem.indexOf(grupo) ? 1 : -1; grupo = g;
  const v = g === "truques" ? { t: "truque", k: 1 } : g === "roupas" ? { t: "roupa", id: "#yellow_bow" } : { t: "dia", k: 0 };
  reage("feliz", 1400); fala(g === "truques" ? "Olha o que eu sei fazer!" : g === "roupas" ? "Minhas roupinhas!" : "Lembra desse dia?");
  mostra(v, { dir: d }); distribui(false, d);
}
function encheAjuda(rapido) {
  const topo = 13, alto = G.bandeja - 13 - 14 - 54, w = 105.5, hc = (alto - 7) / 2;
  AJUDAS.forEach(([, t, p], k) => {
    const b = el("carta solta", bandeja, { left: 11 + (k % 3) * (w + 7), top: topo + ((k / 3) | 0) * (hc + 7), width: w, height: hc }, "button"); b.v = { t: "demo", k };
    const s = cena(b, p, 0, 0, w - 13, hc - 31, 1); s.style.left = s.style.right = s.style.top = "4px"; s.style.width = w - 13 + "px";
    el("", b, { fontSize: 14, height: 22, bottom: 4 }, "b").textContent = t;
    if (!rapido) pula(b, 30 + k * 40);
    toque(b, () => { amassa(b, 300); ajuda(k); });
  });
  const bt = laranja(bandeja, "Quero fazer!", 88, G.bandeja - 64, 176, () => parte(AJUDAS[vista.k][2]), true); if (!rapido) pula(bt, 320);
}
function marcaAjuda(k) { bandeja.querySelectorAll(".solta").forEach(b => b.classList.toggle("on", b.v.k === k)); }
function ajuda(k) { marcaAjuda(k); reage("feliz", 1500); fala(AJUDAS[k][3], 6000); mostra({ t: "demo", k }); }

/* ------------------------------------------------ barra de baixo */
const DISCOS = [["mundo", "Mundo", "p_caderno"], ["tiro", "Tiro", "p_tiro"], ["ajuda", "Ajuda", "p_ajuda"], ["sair", "Sair", "u_sair"]];
DISCOS.forEach(([id, t, p]) => {
  const b = el("", barra, {}, "button"); b.id = "b_" + id;
  b.innerHTML = `<i><img src="arte/${p}.webp"></i><span>${t}</span>`;
  toque(b, () => trocaAba(id));
});
function marcaBarra() { DISCOS.forEach(([id]) => $("b_" + id).classList.toggle("on", id === aba)); }
function trocaAba(id) {
  if (id === "sair") return fecha();
  if (id === aba) return id === "mundo" ? abreLugar(escolhidoLugar) : 0;
  const ordem = ["mundo", "tiro", "ajuda"], dir = ordem.indexOf(id) > ordem.indexOf(aba) ? 1 : -1;
  aba = id; marcaBarra();
  const v = id === "mundo" ? { t: "lugar", p: escolhidoLugar } : id === "tiro" ? { t: "truque", k: 1 } : { t: "demo", k: 0 };
  if (id === "tiro") grupo = "truques";
  mostra(v, { dir }); enche();
  if (id === "ajuda") { marcaAjuda(0); fala(AJUDAS[0][3], 6000); reage("feliz", 1500); }
  else if (id === "tiro") { fala("Olha o que eu sei fazer!"); reage("ri", 1500); } else { reage("feliz", 1200); calaBoca(); }
}

/* ------------------------------------------------ bilhetes de quem está pedindo */
const PEDEM = [["crate", "merchant", "O Feirante quer um caixote!"], ["soft_brush", "lais", "A Laís quer uma escova!"], ["corn", "bloblo", "A vovó pediu milho!"]];
function fazVaral() {
  varal.textContent = "";
  const cabe = G.yL - 8 > 82, w = Math.min(56, 46 + (H - 560) * .1), h = w * 1.42;
  G.aperta = G.yL - 50 < 14 + h;
  [[86, 17], [152, 20], [205, 26]].forEach(([x, y], k) => {
    const [id, quem, texto] = PEDEM[k];
    const b = el("toque", varal, { left: x - w / 2, top: y - 8, width: w, height: h }, "button"), s = el("balanca", b, { animationDelay: -k * 1.1 + "s" });
    const n = el("bilhete", s, { left: 0, top: 0, width: w, height: h });
    const f = fig(n, id, w * .5, h * .57, w * .7); const r = el("", n, {}, "img"); r.src = `arte/r_${quem}.webp`;
    toque(b, () => { abreItem(id, caixaDe(f)); fala(texto, 3200); });
  });
}

/* ------------------------------------------------ montar a sala */
function monta(rapido) {
  medir();
  G.xTiro = 6; G.xBalao = G.xTiro + G.tiro + 5;
  sala.textContent = "";
  [[62, 22], [87, 29], [101, 20], [127, 14], [184, 11], [212, 23], [241, 29], [268, 22], [286, 13], [310, 32]].forEach(([x, y], k) => el("luz", sala, { left: x, top: y, animationDelay: -(k * .73) % 3.2 + "s", animationDuration: 2.4 + (k % 4) * .6 + "s" }));
  for (let k = 0; k < 9; k++) el("po", sala, { left: 90 + (k * 47) % 190, top: 90 + (k * 31) % 120, width: 2 + k % 3, height: 2 + k % 3, animationDuration: 6 + k % 4 + "s", animationDelay: -k * 1.3 + "s" });
  mesa.style.top = G.yM + "px";
  livro.style.top = G.yL + "px"; livro.style.height = G.hc + "px";
  livro.textContent = "";
  const base = el("base", livro, { height: G.hc + 18 }, "canvas"); moldura(base, "livro", 358, G.hc + 18, [0, 120, 0, 160], 358 / 1080);
  G.base = base;
  folhas = el("", livro, { left: CAPA.esq, top: CAPA.topo, width: CAPA.larg, height: G.hp }); folhas.id = "folhas";
  bandeja.style.top = G.yB + "px"; bandeja.style.height = G.bandeja + "px"; bandeja.textContent = "";
  moldura(el("", bandeja, {}, "canvas"), "u_caixa", 352, G.bandeja, [90, 90, 90, 90], 1 / 3);
  tiro.style.width = G.tiro + "px"; tiro.style.height = G.tiro * 273 / 330 + "px"; tiro.style.top = G.yL + 9 - G.tiro * 273 / 330 + "px"; tiro.style.left = G.xTiro + "px";
  if (!tiro.firstChild) { el("", tiro, {}, "i"); toque(tiro, () => { reage(["ri", "feliz", "pisca"][(Math.random() * 3) | 0], 1300); respinga(ar, G.xTiro + G.tiro * .5, G.yL - G.tiro * .45, 54, true); if (aberto) fala(["Au au!", "Lê comigo?", "Gosto de você!", "Que cheirinho de livro!"][(Math.random() * 4) | 0], 1800); }); }
  poeRoupa();
  balao.style.left = G.xBalao + "px"; balao.style.top = G.yL - 46 + "px";
  fazVaral();
}

/* ------------------------------------------------ abrir e fechar */
let aberto = false, capa = null, recado = null, conheceu = false;
const desloca = 179 / 2;
function poeCapa() {
  capa = el("folha", livro, { left: 179, width: 179, height: G.hc, transformOrigin: "0 50%", perspective: "none" });
  const f = el("capa", capa); moldura(el("", f, {}, "canvas"), "u_caixa", 179, G.hc, [90, 90, 90, 90], 1 / 3); el("", f, {}, "i");
  const c = el("capa", capa, { transform: "rotateY(180deg)" }); moldura(el("", c, {}, "canvas"), "livro", 179, G.hc + 18, [0, 120, 0, 160], 358 / 1080, [0, 0, .5, 1]);
  c.firstChild.style.height = G.hc + 18 + "px";
  el("dobra", f); el("titulo", f).innerHTML = "Caderno<br>do Tiro";
  G.miolo = el("miolo", null, { left: 179, width: 179, height: G.hc }); livro.insertBefore(G.miolo, G.base);
  livro.style.perspective = "1500px";
}
const movel = $("movel");
const poeAbertura = p => {
  movel.style.transform = p === 1 ? "" : `translateY(${G.longe * (1 - p)}px)`;
  capa.style.transform = `rotateY(${-180 * p}deg)`;
  livro.style.transform = `translateX(${-desloca * (1 - p)}px)`;
  G.base.style.clipPath = p === 1 ? "" : `inset(0 0 0 ${p < .04 ? 64 : 50}%)`;
  const falta = Math.max(0, 1 - p * 5); G.miolo.style.transform = `translate(${6 * falta}px,${8 * falta}px)`; G.miolo.style.opacity = falta ? 1 : 0;
  tiro.style.transform = `translateX(${(180 - G.xTiro - G.tiro / 2) * (1 - p)}px)`;
};
function fechado() { if (!capa) poeCapa(); poeAbertura(0); [bandeja, barra].forEach(e => (e.style.transform = "translateY(420px)")); varal.style.opacity = 0; }
async function abre() {
  if (ocupado || !capa) return;
  ocupado = true;
  if (recado) { const r = recado; recado = null; anim(r, [{ opacity: 1 }, { opacity: 0, transform: "scale(.8)" }], 160).then(() => r.remove()); }
  if (foto) { const f = foto; foto = null; await anim(f, [{ transform: "none", opacity: 1 }, { transform: "translateY(16px) scale(.5)", opacity: 0 }], 200, { easing: "ease-in" }); f.remove(); anim(livro, [{ opacity: 0 }, { opacity: 1 }], 140); }
  poseBase = "olha"; pose("opa");
  vista = vista || { t: "lugar", p: escolhidoLugar };
  const v = vista;
  vivo = null; folhas.textContent = "";
  await rola(860, t => poeAbertura(suave(t)));
  capa.remove(); capa = null; G.miolo.remove(); livro.style.transform = tiro.style.transform = ""; livro.style.perspective = "";
  vivo = dupla(v); folhas.appendChild(vivo); anim(vivo, [{ opacity: 0 }, { opacity: 1 }], 200);
  enche(); marcaBarra(); if (aba === "ajuda") marcaAjuda(v.k);
  anim(bandeja, [{ transform: "translateY(420px)" }, { transform: "none" }], 520, { easing: "cubic-bezier(.25,1.25,.45,1)" }).then(a => { bandeja.style.transform = ""; a.cancel(); });
  anim(barra, [{ transform: "translateY(120px)" }, { transform: "none" }], 460, { delay: 80, easing: "cubic-bezier(.25,1.25,.45,1)" }).then(a => { barra.style.transform = ""; a.cancel(); });
  varal.style.opacity = 1; [...varal.children].forEach((e, k) => anim(e, [{ transform: "translateY(-120px)" }, { transform: "none" }], 620, { delay: 200 + k * 120, easing: "cubic-bezier(.3,1.5,.5,1)", fill: "backwards" }));
  reage("feliz", 1200, false);
  vivo.entra.forEach(f => f());
  aberto = true;
  await espera(560);
  ocupado = false;
  if (novidades.length) chegaram();
}
async function fecha(levar) {
  if (ocupado || !aberto) return;
  ocupado = true; aberto = false; terminaGiro(); calaBoca();
  anim(bandeja, [{ transform: "none" }, { transform: "translateY(420px)" }], 320, { easing: "ease-in", fill: "none" }).then(() => 0); bandeja.style.transform = "translateY(420px)";
  anim(barra, [{ transform: "none" }, { transform: "translateY(120px)" }], 260, { easing: "ease-in", fill: "none" }); barra.style.transform = "translateY(420px)";
  varal.style.opacity = 0;
  pose("pisca");
  const velho = vivo; vivo = null; if (velho) velho.remove();
  poeCapa(); poeAbertura(1);
  await rola(640, t => poeAbertura(1 - suave(t)));
  amassa(tiro, 380);
  poseBase = "olha"; pose(poseBase);
  ocupado = false;
  if (levar) levar(); else convida();
}
let foto = null;
function convida(texto = "Abrir o caderno", y = G.yL + G.longe + G.hc + 14) {
  recado = el("abs", ar, { left: 0, right: 0, top: Math.min(y, H - 58), height: 50, pointerEvents: "none" });
  const b = laranja(recado, texto, 74, 0, 212, abre, true); b.style.pointerEvents = "auto"; pula(b);
  if (!foto) toque(capa, abre);
}
/* o botão laranja: no jogo o caderno fecha e a pessoa cai no lugar. Aqui o livro vira a foto de onde ela chegaria */
function parte(p) {
  fecha(async () => {
    const h = 186;
    foto = el("foto", movel, { left: 26, top: G.yL, width: 308, height: h + 56 }); movel.insertBefore(foto, tiro);
    cena(foto, p, 6, 6, 290, h - 6, 1);
    const n = el("letra", foto, { left: 10, right: 10, bottom: 9, height: 42, display: "flex", alignItems: "center", justifyContent: "center", textAlign: "center", fontSize: 17, lineHeight: "20px" }); n.textContent = p === "cozinha" ? "No jogo, aqui abre o Livro de receitas." : "No jogo, você cai direto aqui!";
    anim(livro, [{ opacity: 1 }, { opacity: 0 }], 200);
    respinga(ar, 180, G.yL + G.longe + 90, 110, true); reage("ri", 2600);
    await anim(foto, [{ transform: "translateY(20px) scale(.5)", opacity: 0 }, { opacity: 1, offset: .3 }, { transform: "none", opacity: 1 }], 480, { easing: mola });
    if (foto) convida("Voltar ao caderno", G.yL + G.longe + h + 68);
  });
}

/* ------------------------------------------------ o que chegou desde a última vez */
let novidades = Object.keys(D.novos);
async function chegaram() {
  const lista = novidades; novidades = [];
  await imagem("itens");
  fala("Achei coisa nova!", 2600); reage("opa", 2300);
  await espera(420);
  await Promise.all(lista.map(async (id, k) => {
    await espera(k * 330);
    const p = D.nos[id].p[0], b = discos && [...discos.children].find(e => e.dataset.p === p); if (!b) { D.tem[id] = D.novos[id]; porPintar.add(id); return; }
    const alvo = caixaDe(b.querySelector("i")), de = { x: 150 + k * 34, y: G.yL + G.hc * .4, w: 20, h: 20 }, meio = { x: 122 + k * 76 - 6, y: G.yL + G.hc * .34, w: 66, h: 66 };
    await voa(id, de, meio, 420, true);
    const pausa = el("abs", ar, { left: meio.x, top: meio.y, width: 66, height: 66 }); fig(pausa, id, 33, 33, 66, true); amassa(pausa);
    respinga(ar, meio.x + 33, meio.y + 33, 50, true);
    await espera(620); pausa.remove();
    await voa(id, meio, { x: alvo.x + 5, y: alvo.y + 5, w: 36, h: 36 }, 480, true);
    D.tem[id] = D.novos[id]; porPintar.add(id);
    if (!b.isConnected) return;
    amassa(b); const [a, t] = conta(p); anel(b, a / t);
    if (!b.flor) { b.flor = flor(b, 40, 1); anim(b.flor, [{ transform: "scale(0) rotate(-140deg)" }, { transform: "none" }], 520, { easing: mola }); }
  }));
  if (aba === "mundo") { if (vista.t === "lugar" && !giro) { distribui(true); const s = vivo.cena, [a, b] = conta(vista.p); if (s) { s.crescer(fracao(vista.p) - .06, fracao(vista.p), 600); vivo.ficha.textContent = `${a} de ${b}`; amassa(vivo.ficha); } } else distribui(true); }
  if (!conheceu) { conheceu = true; await espera(500); if (aberto) { reage("feliz", 2600); fala("O que está a lápis falta!", 4200); } }
}

/* ------------------------------------------------ passar a página com o dedo */
let dedo = null;
livro.addEventListener("pointerdown", e => { arrastou = false; dedo = aberto && !ocupado && vista && (vista.t === "lugar" || vista.t === "item") ? { x: e.clientX, y: e.clientY, t: performance.now(), id: e.pointerId } : null; });
addEventListener("pointermove", e => {
  if (!dedo || e.pointerId !== dedo.id) return;
  const dx = (e.clientX - dedo.x) / esc, dy = (e.clientY - dedo.y) / esc;
  if (!dedo.g) {
    if (Math.abs(dx) < 10 || Math.abs(dx) < Math.abs(dy)) return;
    terminaGiro();
    const dir = dx < 0 ? 1 : -1, v = ORDEM[ondeFica(vista) + dir];
    arrastou = true;
    if (!v) { dedo = null; return; }
    dedo.dir = dir; dedo.g = comecaGiro(v, dir);
  }
  dedo.p = Math.max(0, Math.min(1, -dx * dedo.dir / 250));
  if (giro === dedo.g) dedo.g.poe(dedo.p);
});
async function soltaDedo() {
  const d = dedo; dedo = null;
  setTimeout(() => (arrastou = false), 40);
  if (!d || !d.g || giro !== d.g) return;
  const passa = d.p > .3 || (d.p > .04 && performance.now() - d.t < 280), v = d.g.v;
  if (passa) {
    const p = v.p, muda = p !== escolhidoLugar;
    escolhidoLugar = p; if (muda) distribui(false, d.dir); marca(v);
    if (v.t === "item") { fala(frase(v.id)); reage(porPintar.has(v.id) ? "opa" : conhece(v.id) ? "feliz" : "pensa", 1500); } else { reage("feliz", 1300); fala("Página da " + D.paginas[p].t + "!"); }
  }
  await correGiro(d.g, passa ? 1 : 0, 420);
}
addEventListener("pointerup", soltaDedo);
addEventListener("pointercancel", soltaDedo);

/* ------------------------------------------------ vida: de vez em quando uma coisa da caixa dá um pulinho */
setInterval(() => {
  if (calmo || !aberto || !cartas || document.hidden) return;
  const pg = cartas.children[Math.round(cartas.scrollLeft / 332)], vivas = pg ? [...pg.children].filter(b => b.fig && !b.classList.contains("falta") && !b.classList.contains("on")) : [];
  const b = vivas[(Math.random() * vivas.length) | 0];
  if (b) anim(b.fig, [{ transform: "none" }, { transform: "scale(1.12,.86)", offset: .2 }, { transform: "translateY(-7px) rotate(-7deg)", offset: .5 }, { transform: "scale(1.08,.92)", offset: .8 }, { transform: "none" }], 620, { easing: "ease-in-out", fill: "none" });
}, 1700);

/* ------------------------------------------------ começo */
monta(); fechado();
addEventListener("resize", () => {
  const h = H, w = esc; medir(); if (Math.abs(h - H) < 4 && Math.abs(w - esc) < .01) return;
  const v = vista, estava = aberto; giro = null; if (foto) { foto.remove(); foto = null; livro.getAnimations().forEach(a => a.cancel()); } monta(); capa = null;
  if (!estava) { fechado(); if (recado) { recado.remove(); recado = null; convida(); } return; }
  vivo = dupla(v, { pronto: true }); folhas.appendChild(vivo); vivo.entra.forEach(f => f()); enche(true); marca(v, true); if (aba === "ajuda") marcaAjuda(v.k);
});
anim(livro, [{ opacity: 0 }, { opacity: 1 }], 300, { fill: "none" });
Promise.all([...["itens", "itens_l", "livro", "u_caixa", "leitor", "papel_e", "papel_d", "horta", "horta_l", "u_disco", "u_barra", "sala", "mesa"].map(imagem), document.fonts.ready]).then(() => espera(850)).then(() => { if (capa && !recado) abre(); });
paginas.forEach(p => { imagem(p); imagem(p + "_l"); });
["g0", "g1", "g2", "u_disco_on", "u_brilho", "flor", "t_paw", "t_sit"].forEach(imagem);
