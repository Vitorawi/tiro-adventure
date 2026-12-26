// Base do protótipo: tela de 360 unidades de largura, imagens, texto, toque, molas e voos.
"use strict";

const LARG = 360;
let ALT = 780;          // altura da tela nas mesmas unidades
let ESC = 1;            // pixels do canvas por unidade
let T = 0;              // relógio do protótipo, em segundos
const calmo = matchMedia("(prefers-reduced-motion: reduce)").matches;

const tela = document.getElementById("tela");
const g = tela.getContext("2d", { alpha: false });

const COR = {
  papel: "#fff8ee", creme: "#fff3dc", tinta: "#3a2a1f", tintaLeve: "#745e4d", madeira: "#5a3418",
  verde: "#2b9946", verdeEscuro: "#1f7a37", mel: "#ffc83d", melTinta: "#8c5800", alerta: "#b0322a",
};

// ---------- contas ----------
const prende = (v, a, b) => Math.max(a, Math.min(b, v));
const mistura = (a, b, t) => a + (b - a) * t;
const suave = t => { t = prende(t, 0, 1); return t * t * (3 - 2 * t); };
const saiMacio = t => 1 - Math.pow(1 - prende(t, 0, 1), 3);
const entraMacio = t => Math.pow(prende(t, 0, 1), 2.4);
const pula = t => { t = prende(t, 0, 1); const c = 1.9; return 1 + (c + 1) * Math.pow(t - 1, 3) + c * Math.pow(t - 1, 2); };
const sorteio = (a, b) => a + Math.random() * (b - a);
// aproxima um valor do alvo sem depender do número de quadros
const segue = (v, alvo, rapidez, dt) => alvo + (v - alvo) * Math.exp(-rapidez * dt);

// ---------- imagens ----------
const IMG = {};
function abre(src) {
  return new Promise(ok => { const i = new Image(); i.onload = () => ok(i); i.onerror = () => { console.warn("faltou", src); ok(null); }; i.src = src; });
}
// Na página publicada as imagens pequenas vêm juntas em poucas folhas (pacote.py); aqui na pasta, uma por uma.
async function carrega(nomes) {
  const folhas = window.FOLHAS || {};
  const juntas = new Set(Object.values(folhas).flatMap(f => Object.keys(f)));
  await Promise.all(Object.entries(folhas).map(async ([src, itens]) => {
    const folha = await abre(src);
    if (!folha) return;
    for (const [n, [x, y, w, h]] of Object.entries(itens)) {
      const c = document.createElement("canvas"); c.width = w; c.height = h;
      c.getContext("2d").drawImage(folha, x, y, w, h, 0, 0, w, h);
      IMG[n] = c;
    }
  }).concat(nomes.filter(n => !juntas.has(n)).map(async n => { const i = await abre("img/" + n + ".webp"); if (i) IMG[n] = i; })));
}
const tem = n => !!IMG[n];

// desenha com o centro em (x, y); `h` manda no tamanho
function centro(n, x, y, h, o) {
  const i = IMG[n];
  if (!i) return;
  desenha(i, x, y, h * i.width / i.height, h, 0.5, 0.5, o);
}
// cabe num quadrado de lado `lado`, com o centro em (x, y)
function cabe(n, x, y, lado, o) {
  const i = IMG[n];
  if (!i) return;
  const e = lado / Math.max(i.width, i.height);
  desenha(i, x, y, i.width * e, i.height * e, 0.5, 0.5, o);
}
// desenha com o pé (meio da base) em (x, y)
function pe(n, x, y, h, o) {
  const i = IMG[n];
  if (!i) return;
  desenha(i, x, y, h * i.width / i.height, h, 0.5, 1, o);
}
function desenha(i, x, y, w, h, ax, ay, o) {
  if (!o) { g.drawImage(i, x - w * ax, y - h * ay, w, h); return; }
  g.save();
  if (o.alfa !== undefined) g.globalAlpha *= o.alfa;
  if (o.filtro) g.filter = o.filtro;
  g.translate(x, y);
  if (o.gira) g.rotate(o.gira);
  g.scale((o.vira ? -1 : 1) * (o.sx ?? o.s ?? 1), o.sy ?? o.s ?? 1);
  g.drawImage(i, -w * ax, -h * ay, w, h);
  g.restore();
}

// ---------- formas ----------
function caixa(x, y, w, h, r) { g.beginPath(); g.roundRect(x, y, w, h, r); }
function pilula(x, y, w, h, cor, borda, larguraBorda) {
  caixa(x, y, w, h, Math.min(h / 2, 16));
  g.fillStyle = cor; g.fill();
  if (borda) { g.lineWidth = larguraBorda || 1.6; g.strokeStyle = borda; g.stroke(); }
}
function sombraChao(x, y, w, h, alfa) {
  g.save();
  g.globalAlpha *= alfa ?? 0.26;
  g.fillStyle = "#2a1a08";
  g.beginPath(); g.ellipse(x, y, w / 2, h / 2, 0, 0, 7); g.fill();
  g.restore();
}

// ---------- texto ----------
function fonte(px, peso, familia) { return `${peso || 600} ${px}px ${familia || "Fredoka"}, sans-serif`; }
function texto(s, x, y, px, o) {
  o = o || {};
  g.font = fonte(px, o.peso, o.familia);
  g.textAlign = o.lado || "center";
  g.textBaseline = "middle";
  if (o.contorno) {
    g.lineJoin = "round"; g.lineWidth = o.grosso || px * 0.26; g.strokeStyle = o.contorno;
    g.strokeText(s, x, y);
  }
  g.fillStyle = o.cor || COR.tinta;
  g.fillText(s, x, y);
}
function mede(s, px, peso, familia) { g.font = fonte(px, peso, familia); return g.measureText(s).width; }
// quebra em até `maximo` linhas que cabem em `larg`
function linhas(s, larg, px, peso, maximo, familia) {
  g.font = fonte(px, peso, familia);
  const out = []; let atual = "";
  for (const p of s.split(" ")) {
    const junto = atual ? atual + " " + p : p;
    if (g.measureText(junto).width > larg && atual) { out.push(atual); atual = p; } else atual = junto;
  }
  out.push(atual);
  return out.slice(0, maximo || 2);
}
function paragrafo(s, x, y, larg, px, o) {
  o = o || {};
  const l = linhas(s, larg, px, o.peso, o.maximo, o.familia), alto = o.alto || px * 1.12;
  l.forEach((t, i) => texto(t, x, y + (i - (l.length - 1) / 2) * alto, px, o));
  return l.length;
}

// ---------- toque ----------
// Cada quadro registra de novo onde dá para tocar; a última zona registrada fica por cima.
let zonas = [], dedo = null, ultimoToque = 0;
const press = {};       // id -> quanto o botão está afundado (0 a 1)
function zona(id, x, y, w, h, toca, o) { zonas.push(Object.assign({ id, x, y, w, h, toca }, o)); }
function achaZona(x, y, teste) {
  for (let i = zonas.length - 1; i >= 0; i--) {
    const z = zonas[i];
    if (x >= z.x && x <= z.x + z.w && y >= z.y && y <= z.y + z.h && (!teste || teste(z))) return z;
  }
  return null;
}
function ponto(e) {
  const r = tela.getBoundingClientRect();
  return { x: (e.clientX - r.left) / r.width * LARG, y: (e.clientY - r.top) / r.height * ALT };
}
function desce(x, y) {
  const z = achaZona(x, y);
  dedo = { x, y, x0: x, y0: y, z, t: T, andou: false, repetiu: 0 };
  ultimoToque = T;
  if (z && z.desce) z.desce(x, y);
}
function anda(x, y) {
  if (!dedo) return;
  const dx = x - dedo.x, dy = y - dedo.y;
  dedo.x = x; dedo.y = y;
  if (!dedo.andou && Math.hypot(x - dedo.x0, y - dedo.y0) > 8) {
    dedo.andou = true;
    if (dedo.z && dedo.z.pega) dedo.z.pega(x, y);
  }
  if (dedo.andou && dedo.z && dedo.z.arrasta) dedo.z.arrasta(x, y, dx, dy);
  if (dedo.andou && cenas[cena].passaDedo) cenas[cena].passaDedo(x, y);
}
function sobe() {
  if (!dedo) return;
  const d = dedo; dedo = null; ultimoToque = T;
  if (d.andou) { if (d.z && d.z.solta) d.z.solta(d.x, d.y); return; }
  if (!d.z) return;
  if (d.repetiu) return;
  const ainda = achaZona(d.x, d.y, z => z.id === d.z.id);
  if (ainda && ainda.toca) ainda.toca();
}
tela.addEventListener("pointerdown", e => { e.preventDefault(); if (dedo) return; tela.setPointerCapture(e.pointerId); const p = ponto(e); desce(p.x, p.y); });
tela.addEventListener("pointermove", e => { if (!dedo) return; const p = ponto(e); anda(p.x, p.y); });
tela.addEventListener("pointerup", () => sobe());
tela.addEventListener("pointercancel", () => sobe());
document.addEventListener("touchmove", e => e.preventDefault(), { passive: false });

function passaToques(dt) {
  for (const z of zonas) {
    const alvo = dedo && !dedo.andou && dedo.z && dedo.z.id === z.id ? 1 : 0;
    const v = press[z.id] || 0;
    press[z.id] = segue(v, alvo, alvo ? 40 : 14, dt);
    if (press[z.id] < 0.002 && !alvo) delete press[z.id];
  }
  // segurar o botão repete a ação
  if (dedo && !dedo.andou && dedo.z && dedo.z.segura && T - dedo.t > 0.42 + dedo.repetiu * 0.45) {
    const z = achaZona(dedo.x, dedo.y, q => q.id === dedo.z.id);
    if (z && z.toca && z.segura) { dedo.repetiu++; z.toca(); }
  }
}
const afunda = id => 1 - 0.07 * (press[id] || 0);

// ---------- botões ----------
function nove(n, x, y, w, h) {
  const i = IMG[n];
  if (!i) { pilula(x, y, w, h, "#7a7"); return; }
  const e = h / i.height, c = Math.min(46, i.width / 2 - 2), cw = c * e, m = i.width - 2 * c;
  g.drawImage(i, 0, 0, c, i.height, x, y, cw, h);
  g.drawImage(i, c, 0, m, i.height, x + cw - 0.3, y, w - 2 * cw + 0.6, h);
  g.drawImage(i, i.width - c, 0, c, i.height, x + w - cw, y, cw, h);
}
// botão verde ou laranja; `o.icone` entra antes da palavra
function botao(id, x, y, w, h, rotulo, tipo, toca, o) {
  o = o || {};
  const e = afunda(id) * (o.s ?? 1);
  g.save();
  g.translate(x + w / 2, y + h / 2); g.scale(e, e);
  if (o.alfa !== undefined) g.globalAlpha *= o.alfa;
  nove(tipo === "laranja" ? "b_laranja" : "b_verde", -w / 2, -h / 2, w, h);
  let px = o.px || Math.min(20, h * 0.46);
  const lado = o.icone ? h * 0.62 : 0, vao = o.icone ? 5 : 0;
  while (px > 13 && mede(rotulo, px, 600) + lado + vao > w - 20) px -= 0.5;
  const l = mede(rotulo, px, 600), x0 = -(l + lado + vao) / 2;
  if (o.icone) cabe(o.icone, x0 + lado / 2, -h * 0.03, lado);
  texto(rotulo, x0 + lado + vao + l / 2, -h * 0.03, px, { cor: "#fff", contorno: tipo === "laranja" ? "#8a4300" : "#1c6a26", grosso: px * 0.2 });
  g.restore();
  if (toca) zona(id, x, y - 2, w, h + 4, toca, o);
}
// disco das réguas do jogo: creme, e com aro dourado aceso quando é o escolhido
function disco(x, y, r, n, o) {
  o = o || {};
  g.save();
  g.translate(x, y); g.scale(o.s ?? 1, o.s ?? 1);
  if (o.aceso) g.drawImage(IMG.disco_on, -r * 1.24, -r * 1.22, r * 2.48, r * 2.44);
  else g.drawImage(IMG.disco, -r, -r, r * 2, r * 2);
  if (n) cabe(n, 0, -r * 0.02, r * (o.cheio || 1.36), { alfa: o.alfaIcone ?? 1 });
  g.restore();
}
// a régua de madeira de baixo, a mesma de todas as telas
const REGUA = 78;
function regua() { g.drawImage(IMG.barra, 0, ALT - REGUA, LARG, 112); }
// itens da régua de um menu: [{id, nome, img, aceso, toca, selo, anel}]
function itensRegua(lista) {
  const passo = Math.min(104, (LARG - 8) / lista.length);
  lista.forEach((q, i) => {
    const x = 180 + (i - (lista.length - 1) / 2) * passo, y = ALT - REGUA + 30, id = "regua_" + q.id;
    disco(x, y, 27, q.img, { aceso: q.aceso, s: afunda(id), cheio: 1.42, alfaIcone: q.tranca ? 0.55 : 1 });
    if (q.anel) { g.strokeStyle = "#49b85a"; g.lineWidth = 3.6; g.lineCap = "round"; g.beginPath(); g.arc(x, y, 27, -1.57, -1.57 + 6.28 * prende(q.anel, 0.02, 1)); g.stroke(); }
    texto(q.nome, x, ALT - REGUA + 63.5, 14, { cor: "#fff3dc", contorno: "#2c0f02", grosso: 4.5 });
    if (q.selo) selo(x + 21, y - 19, String(q.selo), COR.verde);
    if (q.tranca) cadeado(x + 18, y - 14, 23, { treme: q.treme });
    zona(id, x - passo / 2, ALT - REGUA, passo, REGUA, q.toca);
  });
}
// moldura que estica: os cantos ficam inteiros
function nove9(n, x, y, w, h, mx, my, e) {
  const i = IMG[n], W = i.width, H = i.height, a = mx * e, b = my * e;
  const X = [[0, mx, x, a], [mx, W - 2 * mx, x + a, w - 2 * a], [W - mx, mx, x + w - a, a]];
  const Y = [[0, my, y, b], [my, H - 2 * my, y + b, h - 2 * b], [H - my, my, y + h - b, b]];
  for (const [sx, sw, px, pw] of X) for (const [sy, sh, py, ph] of Y) g.drawImage(i, sx, sy, sw, sh, px - 0.2, py - 0.2, pw + 0.4, ph + 0.4);
}
// cartão das caixas novas (o papel com a sombra embaixo); `ouro` é o escolhido ou pedido
function cartao(w, h, o) {
  o = o || {};
  if (o.brilha) { g.save(); g.lineWidth = 3; g.strokeStyle = "#ffd23e"; caixa(-3, -3, w + 6, h + 6, 17); g.stroke(); g.restore(); }
  nove9(o.ouro ? "cartao_ouro" : "cartao", -8, -8, w + 16, h + 16, 100, 110, 1 / 3);
}
// quadro de papel com borda de madeira (a ficha do alto e os quadradinhos)
function quadro(x, y, w, h, r, cor, borda, grosso, sombra) {
  if (sombra) { g.fillStyle = "rgba(69,28,5,.28)"; caixa(x + 1, y + 4, w - 2, h, r); g.fill(); }
  caixa(x, y, w, h, r); g.fillStyle = cor; g.fill(); g.lineWidth = grosso; g.strokeStyle = borda; g.stroke();
}
// etiqueta redonda com um número
function selo(x, y, s, cor, corTexto) {
  const w = Math.max(19, mede(s, 12.5, 600) + 11);
  pilula(x - w / 2, y - 9.5, w, 19, cor || COR.madeira, "#fff6e2", 1.6);
  texto(s, x, y + 0.5, 12.5, { cor: corTexto || "#fff" });
}
// pílula escura com um tempo
function relogio(x, y, s, o) {
  o = o || {};
  const px = o.px || 13, l = mede(s, px, 600), w = l + 30;
  g.save(); g.translate(x, y); g.scale(o.s ?? 1, o.s ?? 1);
  pilula(-w / 2, -11, w, 22, o.claro ? "#fff8ea" : "rgba(58,32,14,.93)", o.claro ? "#c99b5c" : "#f7dfae", 1.5);
  const cor = o.claro ? COR.madeira : "#ffe9bd";
  g.strokeStyle = cor; g.lineWidth = 1.7; g.lineCap = "round";
  const cx = -w / 2 + 13;
  g.beginPath(); g.arc(cx, 0, 5.6, 0, 7); g.stroke();
  g.beginPath(); g.moveTo(cx, -3.2); g.lineTo(cx, 0); g.lineTo(cx + 2.6, 1.4); g.stroke();
  texto(s, -w / 2 + 23 + l / 2, 0.6, px, { cor });
  g.restore();
}
function moedas(x, y, n, o) {
  o = o || {};
  const s = String(n), w = Math.max(74, mede(s, 15, 600) + 48);
  g.save(); g.translate(x, y); g.scale(1 + 0.16 * (o.pulo || 0), 1 + 0.16 * (o.pulo || 0));
  pilula(-w / 2 + 8, -11, w - 8, 22, "#fff8ea", "#c08a48", 1.8);
  texto(s, w / 2 - 12, 1, 15, { lado: "right", cor: COR.madeira });
  cabe("moeda", -w / 2 + 10, 0, 28);
  g.restore();
}

// ---------- cadeado vivo ----------
// `abre` vai de 0 (fechado) a 1 (a argola estalou e ele caiu)
function cadeado(x, y, h, o) {
  o = o || {};
  const abre = o.abre || 0;
  const vivo = calmo ? 0 : Math.max(0, Math.sin((T + x) * 1.85) - 0.82) * 1.3;
  const treme = (o.treme || 0) * Math.sin(T * 46) * 0.24;
  g.save();
  g.translate(x, y + entraMacio(prende((abre - 0.45) / 0.55, 0, 1)) * 60);
  g.rotate(treme + vivo * Math.sin(T * 17) * 0.5 + abre * 0.25);
  g.globalAlpha *= 1 - prende((abre - 0.7) / 0.3, 0, 1);
  const i = IMG.cad_corpo;
  if (i) {
    const w = h * i.width / i.height;
    g.save();
    g.translate(w * 0.18, -h * 0.06 - pula(prende(abre / 0.35, 0, 1)) * h * 0.14 * (abre > 0 ? 1 : 0));
    g.rotate(abre > 0 ? 0.5 * pula(prende(abre / 0.35, 0, 1)) : 0);
    g.drawImage(IMG.cad_arco, -w / 2 - w * 0.18, -h / 2 + h * 0.06, w, h);
    g.restore();
    g.drawImage(i, -w / 2, -h / 2, w, h);
  }
  g.restore();
}

// ---------- mãozinha que mostra o gesto ----------
function maozinha(x, y, o) {
  o = o || {};
  const c = (T * 0.85) % 1, bate = c < 0.5 ? Math.sin(c * Math.PI * 2) : 0;
  g.save();
  g.globalAlpha *= o.alfa ?? 1;
  if (bate > 0.72) {
    g.strokeStyle = "rgba(255,255,255,.9)"; g.lineWidth = 2.4;
    g.beginPath(); g.arc(x, y, 9 + (bate - 0.72) * 38, 0, 7); g.stroke();
  }
  desenha(IMG.mao, x + 2 + (1 - bate) * 7, y - 2 + (1 - bate) * 13, 30, 49, 0.5, 0.02, { gira: -0.32, s: 1 - bate * 0.07 });
  g.restore();
}

// ---------- balão branco com rabinho ----------
function balao(cx, y, w, h, rabo, o) {
  o = o || {};
  const x = prende(cx - w / 2, 8, LARG - 8 - w);
  g.save();
  const ax = prende(rabo, x + 24, x + w - 24), ay = o.embaixo ? y : y + h;
  g.translate(ax, ay); g.scale(o.s ?? 1, o.s ?? 1); g.translate(-ax, -ay);
  g.shadowColor = "rgba(60,30,8,.32)"; g.shadowBlur = 9 * ESC; g.shadowOffsetY = 3 * ESC;
  g.beginPath();
  g.roundRect(x, y, w, h, 17);
  if (o.embaixo) { g.moveTo(ax - 11, y + 1); g.lineTo(ax, y - 13); g.lineTo(ax + 11, y + 1); }
  else { g.moveTo(ax - 11, y + h - 1); g.lineTo(ax, y + h + 13); g.lineTo(ax + 11, y + h - 1); }
  g.fillStyle = "#fffaf0"; g.fill();
  g.shadowColor = "transparent";
  g.lineWidth = 2.6; g.strokeStyle = "#6b3f20"; g.lineJoin = "round";
  // contorno único, sem a linha entre o balão e o rabinho
  g.beginPath();
  const r = 17, yb = y + h, xd = x + w;
  g.moveTo(x + r, y);
  if (o.embaixo) { g.lineTo(ax - 11, y); g.lineTo(ax, y - 13); g.lineTo(ax + 11, y); }
  g.lineTo(xd - r, y); g.arcTo(xd, y, xd, y + r, r); g.lineTo(xd, yb - r); g.arcTo(xd, yb, xd - r, yb, r);
  if (!o.embaixo) { g.lineTo(ax + 11, yb); g.lineTo(ax, yb + 13); g.lineTo(ax - 11, yb); }
  g.lineTo(x + r, yb); g.arcTo(x, yb, x, yb - r, r); g.lineTo(x, y + r); g.arcTo(x, y, x + r, y, r);
  g.closePath(); g.stroke();
  if (o.dentro) o.dentro(x, y, w, h);
  g.restore();
}

// ---------- coisas que voam ----------
let voos = [], brilhos = [], letras = [];
function voa(o) { voos.push(Object.assign({ t: -(o.espera || 0), dura: 0.6, lado0: 40, lado1: 24, arco: 60, gira: 0 }, o)); }
function solta(x, y, quantos, o) {
  o = o || {};
  if (calmo) quantos = Math.ceil(quantos / 3);
  for (let i = 0; i < quantos; i++) {
    const a = o.angulo !== undefined ? o.angulo + sorteio(-(o.abre ?? 0.7), o.abre ?? 0.7) : sorteio(0, 6.28);
    const v = sorteio(0.45, 1) * (o.forca || 120);
    brilhos.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v, peso: o.peso ?? 240, t: 0, dura: sorteio(0.4, 0.8) * (o.dura || 1),
      lado: sorteio(0.6, 1.2) * (o.lado || 6), tipo: o.tipo || "lasca", cor: (o.cores || ["#e9b46a", "#c98a45", "#f6d79a"])[i % (o.cores ? o.cores.length : 3)], gira: sorteio(0, 6), vg: sorteio(-9, 9) });
  }
}
function letra(s, x, y, cor) { letras.push({ s, x, y, cor: cor || "#fff", t: 0 }); }
function passaVoos(dt) {
  for (const v of voos) {
    v.t += dt;
    if (v.t >= v.dura && !v.fim) { v.fim = true; if (v.chega) v.chega(); }
  }
  voos = voos.filter(v => !v.fim);
  for (const b of brilhos) { b.t += dt; b.vy += b.peso * dt; b.x += b.vx * dt; b.y += b.vy * dt; b.gira += b.vg * dt; }
  brilhos = brilhos.filter(b => b.t < b.dura);
  for (const l of letras) l.t += dt;
  letras = letras.filter(l => l.t < 1.1);
}
function pintaVoos() {
  for (const b of brilhos) {
    const a = 1 - b.t / b.dura;
    g.save(); g.globalAlpha = Math.min(1, a * 1.8); g.translate(b.x, b.y); g.rotate(b.gira);
    if (b.tipo === "estrela") { const l = b.lado * 2 * (0.5 + a * 0.5); g.drawImage(IMG.estrela, -l / 2, -l / 2, l, l); }
    else if (b.tipo === "folha") { const l = b.lado * 2.2; g.drawImage(IMG.folha1, -l / 2, -l * 0.35, l, l * 0.7); }
    else if (b.tipo === "po") { g.fillStyle = b.cor; g.beginPath(); g.arc(0, 0, b.lado * (1.4 - a * 0.6), 0, 7); g.globalAlpha *= 0.55; g.fill(); }
    else { g.fillStyle = b.cor; g.strokeStyle = "rgba(90,52,24,.7)"; g.lineWidth = 0.8; caixa(-b.lado / 2, -b.lado / 5, b.lado, b.lado / 2.5, 1.2); g.fill(); g.stroke(); }
    g.restore();
  }
  for (const v of voos) {
    if (v.t < 0) { if (v.parado) cabe(v.img, v.de.x, v.de.y, v.lado0); continue; }
    const p = v.t / v.dura, q = v.curva ? v.curva(p) : suave(p), para = typeof v.para === "function" ? v.para() : v.para;
    const x = mistura(v.de.x, para.x, q), y = mistura(v.de.y, para.y, q) - Math.sin(Math.PI * p) * v.arco;
    const lado = mistura(v.lado0, v.lado1, q) * (1 + 0.18 * Math.sin(Math.PI * p));
    cabe(v.img, x, y, lado, { gira: v.gira * p });
  }
  for (const l of letras) {
    const e = pula(l.t / 0.22), a = 1 - prende((l.t - 0.75) / 0.35, 0, 1);
    g.save(); g.globalAlpha = a; g.translate(l.x, l.y - saiMacio(l.t / 1.1) * 30); g.scale(e, e);
    texto(l.s, 0, 0, 19, { cor: l.cor, contorno: "#4a2510", grosso: 5 });
    g.restore();
  }
}

// ---------- tamanho ----------
function mudaTamanho() {
  const w = innerWidth, h = innerHeight;
  let lw = w, lh = h;
  if (w / h > 0.6) lw = Math.round(h * 0.485);      // no computador vira um celular no meio da tela
  if (h / w > 2.4) lh = Math.round(w * 2.4);
  tela.style.width = lw + "px"; tela.style.height = lh + "px";
  const dpr = Math.min(window.devicePixelRatio || 1, nitidez);
  tela.width = Math.round(lw * dpr); tela.height = Math.round(lh * dpr);
  ESC = tela.width / LARG; ALT = tela.height / ESC;
}
let nitidez = 3;
addEventListener("resize", mudaTamanho);
