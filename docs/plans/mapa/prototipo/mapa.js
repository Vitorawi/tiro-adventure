"use strict";
/* O mapa vivo. Tudo é medido em 360 de largura; H é a altura da tela nessa medida. */
const W = 360, K = 360 / 925, TAU = Math.PI * 2;
let H = 780, DY = 0, S = 1;
const cv = document.getElementById("c"), g = cv.getContext("2d");
const calmo = matchMedia("(prefers-reduced-motion: reduce)").matches;

/* ---------- arte ---------- */
const NOMES = ["terreno", "rotor", "lock_body", "lock_bow", "glint", "face_lais", "face_nina", "face_bloblo", "face_merchant", "leash",
  "carrot", "egg", "wood", "biscuit", "gift", "socket", "sign_back", "bfly0", "bfly1", "hud_top", "hud_abas", "faixa"];
for (let i = 0; i < 9; i++) NOMES.push("mini_" + i);
for (let i = 0; i < 8; i++) NOMES.push("nuvem_" + i);
for (const l of ["house", "farm", "park", "nature", "village"]) NOMES.push("lugar_" + l, "cena_" + l);
const A = {};
function carrega() {
  return Promise.all(NOMES.map(n => new Promise((ok, no) => {
    const i = new Image(); i.onload = () => { A[n] = i; ok(); }; i.onerror = () => no(new Error(n)); i.src = "art/" + n + ".webp";
  })).concat([document.fonts.load("600 16px Fredoka").catch(() => 0)]));
}

/* ---------- curvas ---------- */
const cl = (v, a = 0, b = 1) => v < a ? a : v > b ? b : v;
const mix = (a, b, t) => a + (b - a) * t;
const fatia = (t, a, b) => cl((t - a) / (b - a));
const sai = t => 1 - Math.pow(1 - t, 3);
const vai = t => t < .5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
const mola = t => t <= 0 ? 0 : t >= 1 ? 1 : 1 + 2.1 * Math.pow(t - 1, 3) + 1.1 * Math.pow(t - 1, 2);
const morro = t => Math.sin(cl(t) * Math.PI);
const semente = i => { const v = Math.sin(i * 127.1 + 311.7) * 43758.5453; return v - Math.floor(v); };

/* ---------- lugares ---------- */
const ESC = .3 * .95;
/* caixa: recorte na folha; é por ela que fumaça, moinho e água acham o lugar certo */
const L = {
  house: { nome: "Casa", c: [240, 1530], caixa: [30, 38, 993, 969], esc: 134 / 963, pe: 38 }, // o sobrado tem folha própria
  farm: { nome: "Sítio", c: [673, 1307], caixa: [510, 51, 1013, 486], pe: 140 },
  park: { nome: "Praça", c: [255, 1041], caixa: [1041, 70, 1528, 496], pe: 42, falta: ["Passeie com a", "Laís até lá"], icone: "leash", ir: true },
  nature: { nome: "Natureza", c: [677, 795], caixa: [9, 506, 501, 954], pe: 138, falta: ["Pela trilha do", "mirante da Praça"], icone: "leash" },
  village: { nome: "Vila", c: [277, 538], caixa: [523, 526, 1055, 947], pe: 44, falta: ["Quando o Tiro", "virar Aventureiro"], icone: "mini_4" },
};
const ORDEM = ["house", "farm", "park", "nature", "village"];
for (const id of ORDEM) {
  const p = L[id]; p.id = id; p.x = p.c[0] * K; p.y = p.c[1] * K;
  p.esc = p.esc || ESC; p.w = (p.caixa[2] - p.caixa[0]) * p.esc; p.h = (p.caixa[3] - p.caixa[1]) * p.esc; p.base = p.y + 33;
  p.toque = -9; p.abriu = -9; p.espia = -9;
}
const local = (p, fx, fy) => [(fx - (p.caixa[0] + p.caixa[2]) / 2) * p.esc, (fy - p.caixa[3]) * p.esc];

/* ---------- estrada: anel de cada clareira + pontes ---------- */
const RX = 66, RY = 37;
const noAnel = (p, g_) => [p.x + Math.cos(g_ * Math.PI / 180) * RX, p.y + 2 + Math.sin(g_ * Math.PI / 180) * RY];
const PONTES = [
  { de: 5, ate: 104, pts: [[410, 1528], [480, 1508], [545, 1480], [608, 1440], [648, 1398]] },
  { de: 245, ate: 54, pts: [[590, 1214], [530, 1186], [466, 1158], [400, 1142], [345, 1112]] },
  { de: -66, ate: 123, pts: [[325, 958], [390, 925], [455, 910], [512, 902], [562, 880], [612, 862]] },
  { de: 257, ate: 57, pts: [[640, 712], [600, 690], [542, 656], [470, 644], [405, 622], [362, 602]] },
];
function arco(p, a, b) {
  const n = Math.max(2, Math.ceil(Math.abs(b - a) / 9)), r = [];
  for (let i = 0; i <= n; i++) r.push(noAnel(p, mix(a, b, i / n)));
  return r;
}
function trecho(i) { // de ORDEM[i] até ORDEM[i+1], de pé a pé
  const a = L[ORDEM[i]], b = L[ORDEM[i + 1]], q = PONTES[i];
  return [...arco(a, a.pe, q.de), ...q.pts.map(v => [v[0] * K, v[1] * K]), ...arco(b, q.ate, b.pe)];
}
function rota(de, ate) {
  let i = ORDEM.indexOf(de), j = ORDEM.indexOf(ate), r = [];
  if (i < j) for (; i < j; i++) r = r.concat(trecho(i));
  else { for (; j < i; j++) r = r.concat(trecho(j)); r.reverse(); }
  const p = [r[0]]; let d = 0; const dist = [0];
  for (const v of r.slice(1)) {
    const u = p[p.length - 1], q = Math.hypot(v[0] - u[0], v[1] - u[1]);
    if (q < .5) continue; d += q; p.push(v); dist.push(d);
  }
  return { p, dist, total: d };
}
function naRota(r, d) {
  d = cl(d, 0, r.total); let i = 1; while (i < r.dist.length - 1 && r.dist[i] < d) i++;
  const t = cl((d - r.dist[i - 1]) / (r.dist[i] - r.dist[i - 1]));
  return [mix(r.p[i - 1][0], r.p[i][0], t), mix(r.p[i - 1][1], r.p[i][1], t), r.p[i][0] - r.p[i - 1][0]];
}

/* ---------- rio ---------- */
const RIO = [[925, 440], [780, 520], [640, 600], [530, 690], [448, 770], [470, 850], [532, 930], [545, 1000], [500, 1080], [445, 1180],
  [432, 1280], [470, 1370], [540, 1450], [610, 1545], [730, 1602], [925, 1650]].map(v => [v[0] * K, v[1] * K]);
const rio = (() => { let d = 0; const dist = [0]; for (let i = 1; i < RIO.length; i++) { d += Math.hypot(RIO[i][0] - RIO[i - 1][0], RIO[i][1] - RIO[i - 1][1]); dist.push(d); } return { p: RIO, dist, total: d }; })();

/* ---------- estado ---------- */
const E = {
  t: 0, fase: 1, cur: "house", modo: "cena", o: 0, alvo: null, tw: null,
  tiro: { rota: null, t0: 0, dur: 0, lado: 1 }, balao: null, balaoT: -9, puxa: 0, puxaV: 0, dedo: null,
  revela: null, botaoT: 0, abriuT: -9, poeira: [], brilho: [], faixaIr: false, mar: -9, marX: 0, marY: 0,
};
const FASES = [
  { aberto: ["house", "farm"], conhecido: [], pedido: { lugar: "farm", face: "face_lais", txt: ["Colher as", "cenouras"] },
    avisos: { farm: { pronto: ["carrot"], verbo: "Colher", missao: "face_bloblo" } } },
  { aberto: ["house", "farm"], conhecido: ["park", "nature", "village"], pedido: { lugar: "park", face: "face_lais", txt: ["Passear até", "a Praça"] },
    avisos: { farm: { pronto: ["carrot", "egg"], verbo: "Pegar" }, house: { missao: "face_lais" } } },
  { aberto: ORDEM.slice(), conhecido: [], pedido: { lugar: "park", face: "face_lais", txt: ["Brincar com", "a Pipoca"] },
    avisos: { house: { pronto: ["biscuit"], verbo: "Pegar" }, farm: { pronto: ["carrot", "egg"], verbo: "Pegar", missao: "face_bloblo" }, park: { missao: "face_nina" }, nature: { pronto: ["wood"], verbo: "Pegar" }, village: { missao: "face_merchant" } } },
];
let F = FASES[1];
const aberto = id => F.aberto.includes(id);
const conhecido = id => F.conhecido.includes(id);

function anda(dur, passo, fim) { E.tw = { t: 0, dur: calmo ? Math.min(dur, .2) : dur, passo, fim }; }
function pos(p) { return [p.x, p.y + DY + E.puxa]; }

/* ---------- ações ---------- */
function abrir(depois) {
  if (E.modo !== "cena") return;
  E.modo = "abrindo"; E.alvo = E.cur; E.abriuT = E.t; E.balao = null; E.tiro.rota = null;
  anda(.78, t => { E.o = t; }, () => { E.o = 1; E.modo = "mapa"; if (depois) depois(); });
}
function fechar(id) {
  E.modo = "entrando"; E.alvo = id; E.balao = null;
  anda(.66, t => { E.o = 1 - t; }, () => { E.o = 0; E.modo = "cena"; E.cur = id; E.botaoT = E.t; E.tiro.rota = null; });
}
function irPara(id) {
  if (E.modo !== "mapa") return;
  L[id].toque = E.t; E.balao = null;
  if (id === E.cur) { fechar(id); return; }
  const r = rota(E.cur, id), dur = cl(r.total / 330, .6, 1.35);
  E.modo = "andando"; E.tiro.rota = r; E.tiro.t0 = E.t; E.tiro.dur = dur;
  anda(dur * .8, () => 0, () => fechar(id));
}
function mostraBalao(id) { L[id].toque = E.t; L[id].espia = E.t; E.balao = id; E.balaoT = E.t; }
function abreLugar(id) {
  if (!conhecido(id)) return;
  E.balao = null; E.modo = "festa"; const p = L[id]; p.abriu = E.t;
  anda(2.1, t => {
    if (t > .5 && !p.festa) {
      p.festa = true;
      F = { aberto: F.aberto.concat(id), conhecido: F.conhecido.filter(v => v !== id), pedido: { lugar: id, face: "face_lais", txt: ["Falar com", "a Nina"] }, avisos: Object.assign({}, F.avisos, id === "park" ? { park: { missao: "face_nina" } } : {}) };
      for (let i = 0; i < 26; i++) { const a = semente(i) * TAU, v = 60 + semente(i + 40) * 95; E.brilho.push({ x: p.x, y: p.y - 34, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 60, t: E.t, d: .7 + semente(i + 9) * .7, k: i % 3 }); }
    }
  }, () => { p.festa = false; E.modo = "mapa"; });
}

/* ---------- toque ---------- */
const BOT = { x: 54, y: 214, w: 92, h: 100 };
const dentro = (x, y, r) => x >= r[0] && y >= r[1] && x <= r[0] + r[2] && y <= r[1] + r[3];
const botaoIr = () => { const b = caixaBalao(E.balao); return [b.x + b.w - 78, b.y + b.h / 2 - 22, 66, 44]; };
function tocar(x, y) {
  if (E.modo === "cena") {
    if (dentro(x, y, [BOT.x - 48, BOT.y - 52, 96, 104])) abrir();
    else if (dentro(x, y, [268, 90, 80, 48])) abrir(() => { const d = F.pedido.lugar; aberto(d) ? irPara(d) : mostraBalao(d); });
    else if (y > H - 100 && x > 95 && x < 180) abrir();
    return;
  }
  if (E.modo !== "mapa") return;
  if (dentro(x, y, [0, 8, 122, 62]) || y > H - 92) { fechar(E.cur); return; }
  if (E.balao && L[E.balao].ir && dentro(x, y, botaoIr())) { const id = E.balao; abreLugar(id); return; }
  let melhor = ORDEM.find(id => aberto(id) && F.avisos[id] && L[id].zona && dentro(x, y, L[id].zona)) || null, dm = melhor ? 0 : 1e9;
  for (const id of ORDEM) {
    const p = L[id], [px, py] = pos(p);
    if (Math.abs(x - px) < 74 && y > py - 86 && y < py + 58) { const d = Math.hypot(x - px, y - py + 15); if (d < dm) { dm = d; melhor = id; } }
  }
  if (melhor && aberto(melhor)) irPara(melhor);
  else if (melhor && conhecido(melhor)) { if (E.balao === melhor) E.balao = null; else mostraBalao(melhor); }
  else { E.balao = null; if (F.conhecido.length === 0 && F.aberto.length < 5 && y < 470 + DY) { E.mar = E.t; E.marX = x; E.marY = y - DY; } }
}
const ponto = ev => { const r = cv.getBoundingClientRect(); return [(ev.clientX - r.left) / S, (ev.clientY - r.top) / S]; };
cv.addEventListener("pointerdown", ev => { const p = ponto(ev); E.dedo = { x: p[0], y: p[1], y0: p[1], id: ev.pointerId, mexeu: false }; fechaMenu(); });
addEventListener("pointermove", ev => {
  if (!E.dedo) return; const p = ponto(ev);
  if (Math.abs(p[1] - E.dedo.y0) > 9) E.dedo.mexeu = true;
  if (E.dedo.mexeu && E.modo === "mapa") { const d = p[1] - E.dedo.y0; E.puxa = Math.sign(d) * 34 * (1 - Math.exp(-Math.abs(d) / 90)); }
});
addEventListener("pointerup", () => { const d = E.dedo; E.dedo = null; if (d && !d.mexeu) tocar(d.x, d.y); });
addEventListener("pointercancel", () => { E.dedo = null; });

/* ---------- desenho: peças ---------- */
function im(n, x, y, w, h) { g.drawImage(A[n], x, y, w, h); }
function sombra(x, y, rx, ry, a) {
  const s = g.createRadialGradient(0, 0, 0, 0, 0, 1); s.addColorStop(0, `rgba(48,34,20,${a})`); s.addColorStop(.6, `rgba(48,34,20,${a * .6})`); s.addColorStop(1, "rgba(48,34,20,0)");
  g.save(); g.translate(x, y); g.scale(rx, ry); g.fillStyle = s; g.fillRect(-1, -1, 2, 2); g.restore();
}
function pilula(x, y, w, h, r) { g.beginPath(); g.roundRect(x, y, w, h, r); }
function texto(t, x, y, px, cor, borda, al = "center") {
  g.font = `600 ${px}px Fredoka, sans-serif`; g.textAlign = al; g.textBaseline = "middle"; g.lineJoin = "round";
  if (borda) { g.strokeStyle = borda; g.lineWidth = px * .22; g.strokeText(t, x, y); }
  g.fillStyle = cor; g.fillText(t, x, y);
}
const larg = {};
function mede(t, px) { const k = t + px; if (!larg[k]) { g.font = `600 ${px}px Fredoka, sans-serif`; larg[k] = g.measureText(t).width; } return larg[k]; }
/* etiqueta creme com o nome: a mesma linguagem dos botões do Caderninho e do Álbum */
function etiqueta(t, x, y, px, dourada, a = 1) {
  const w = mede(t, px) + px * 1.5, h = px * 1.62;
  g.save(); g.globalAlpha *= a;
  g.fillStyle = "rgba(60,34,14,.28)"; pilula(x - w / 2, y - h / 2 + 2.4, w, h, h / 2); g.fill();
  const f = g.createLinearGradient(0, y - h / 2, 0, y + h / 2);
  if (dourada) { f.addColorStop(0, "#fff0b0"); f.addColorStop(1, "#ffc94a"); } else { f.addColorStop(0, "#fffaf0"); f.addColorStop(1, "#fbe7c9"); }
  g.fillStyle = f; pilula(x - w / 2, y - h / 2, w, h, h / 2); g.fill();
  g.strokeStyle = "#6b3a18"; g.lineWidth = 1.9; g.stroke();
  texto(t, x, y + px * .05, px, "#5a3418"); g.restore();
}
/* cópias prontas: lugar na névoa (pálido) e adesivo do botão (contorno creme) */
const PALIDO = {}, ADESIVO = {}, TIRINHO = [];
function contorno(i, m, aneis) {
  const e = document.createElement("canvas"); e.width = i.width + m * 2; e.height = i.height + m * 2; const z = e.getContext("2d");
  for (const [r, cor] of aneis) {
    const o = document.createElement("canvas"); o.width = e.width; o.height = e.height; const y = o.getContext("2d");
    for (let a = 0; a < 28; a++) y.drawImage(i, m + Math.cos(a / 28 * TAU) * r, m + Math.sin(a / 28 * TAU) * r);
    y.globalCompositeOperation = "source-in"; y.fillStyle = cor; y.fillRect(0, 0, o.width, o.height); z.drawImage(o, 0, 0);
  }
  z.drawImage(i, m, m); return { c: e, m };
}
function prepara() {
  for (let i = 0; i < 9; i++) TIRINHO.push(contorno(A["mini_" + i], 8, [[6.5, "#6b3a18"], [4, "#fff6e2"]]));
  for (const id of ORDEM) {
    const i = A["lugar_" + id], c = document.createElement("canvas"); c.width = i.width; c.height = i.height;
    const q = c.getContext("2d"); q.drawImage(i, 0, 0);
    q.globalCompositeOperation = "saturation"; q.globalAlpha = .62; q.fillStyle = "#888"; q.fillRect(0, 0, c.width, c.height);
    q.globalAlpha = 1; q.globalCompositeOperation = "source-over"; q.fillStyle = "rgba(222,200,246,.46)"; q.fillRect(0, 0, c.width, c.height);
    q.globalCompositeOperation = "destination-in"; q.drawImage(i, 0, 0); PALIDO[id] = c;
    ADESIVO[id] = contorno(i, 16, [[14, "#6b3a18"], [9.5, "#fff6e2"]]);
  }
}

/* ---------- vida de cada lugar (coordenadas da folha) ---------- */
function fumaca(p, fx, fy, k, tam) {
  const [x, y] = local(p, fx, fy);
  for (let i = 0; i < 3; i++) {
    const u = ((E.t * .3 + i / 3 + k) % 1), s = mix(5, 17, u) * tam;
    g.globalAlpha = morro(Math.min(1, u * 1.02)) * .85;
    im("nuvem_" + (5 + (i + (k * 10 | 0)) % 3), x + Math.sin(u * 5 + k * 9) * 3 * u + u * 7 - s / 2, y - u * 25 - s * .7, s, s * .73);
  }
  g.globalAlpha = 1;
}
const VIDA = {
  house(p) { fumaca(p, 614, 58, .1, 1); fumaca(p, 205, 308, .5, .6); },
  farm(p) {
    fumaca(p, 722, 64, .4, .85);
    const [x, y] = local(p, 888, 229), s = 58; g.save(); g.translate(x, y); g.rotate(E.t * .85 + (E.t - p.toque < .9 ? sai((E.t - p.toque) / .9) * 5 : 0));
    im("rotor", -s / 2, -s / 2, s, s * .98); g.restore();
  },
  park(p) {
    const [x, y] = local(p, 1268, 288);
    for (let i = 0; i < 16; i++) {
      const u = (E.t * 1.15 + i / 16) % 1, a = i / 16 * TAU * 5, vx = Math.cos(a) * 11;
      g.globalAlpha = (1 - u * .55); g.fillStyle = i % 3 ? "#bfeaff" : "#ffffff";
      g.beginPath(); g.arc(x + vx * u, y - 26 * u * (1 - u) * 1.5 + u * 14, 1.25, 0, TAU); g.fill();
    }
    const folhas = [[1100, 190], [1200, 210], [1400, 240], [1470, 235], [1150, 170]];
    folhas.forEach((f, i) => { const u = (E.t * .19 + i * .23) % 1, [a, b] = local(p, f[0], f[1]); g.globalAlpha = morro(u) * .95; g.fillStyle = "#ffd23c"; g.save(); g.translate(a + Math.sin(u * 9 + i) * 5, b + u * 46); g.rotate(u * 8 + i); g.beginPath(); g.ellipse(0, 0, 2.1, 1.2, 0, 0, TAU); g.fill(); g.restore(); });
    g.globalAlpha = 1;
  },
  nature(p) {
    const queda = (x0, y0, x1, y1, larg_, n) => {
      const [a, b] = local(p, x0, y0), [c, d] = local(p, x1, y1); g.lineCap = "round";
      for (let i = 0; i < n; i++) {
        const u = (E.t * 1.25 + semente(i + x0)) % 1, dx = (semente(i * 3 + 1 + x0) - .5) * larg_;
        g.globalAlpha = morro(u) * .8; g.strokeStyle = "#ffffff"; g.lineWidth = .9;
        g.beginPath(); g.moveTo(mix(a, c, u) + dx, mix(b, d, u)); g.lineTo(mix(a, c, u) + dx, mix(b, d, u) + 4.5); g.stroke();
      }
      for (let i = 0; i < 5; i++) { const u = (E.t * .9 + i / 5) % 1; g.globalAlpha = (1 - u) * .7; g.fillStyle = "#eefbff"; g.beginPath(); g.arc(c + (semente(i + 5) - .5) * larg_ * 1.5, d + 3 - u * 4, 1.2 + u * 1.9, 0, TAU); g.fill(); }
      g.globalAlpha = 1;
    };
    queda(280, 662, 272, 738, 9, 9); queda(412, 690, 406, 742, 4, 4);
  },
  village(p) { fumaca(p, 628, 636, .25, .8); fumaca(p, 921, 604, .6, .75); fumaca(p, 977, 712, .9, .7); },
};

/* ---------- um lugar ---------- */
function brota(id) { // cada um pula ao abrir o mapa, do mais perto para o mais longe
  if (calmo || E.modo === "entrando" || E.modo === "cena") return 1;
  if (id === E.alvo && E.modo === "abrindo") return 1;
  const d = Math.abs(ORDEM.indexOf(id) - ORDEM.indexOf(E.cur));
  return mola(fatia(E.t - E.abriuT, .22 + d * .075, .62 + d * .075));
}
function lugar(p) {
  const [x] = pos(p), id = p.id, ab = aberto(id), co = conhecido(id);
  if (!ab && !co) return;
  const dt = E.t - p.toque, u = E.t - p.abriu, k = brota(id);
  let sx = 1, sy = 1, dy = 0;
  if (dt < .5) { const q = morro(dt / .5) * (1 - dt / .5); if (ab) { sx = 1 + .1 * q; sy = 1 - .13 * q + .1 * morro(fatia(dt, .15, .5)); dy = -9 * morro(fatia(dt, .1, .42)); } }
  if (u > 1 && u < 1.7) { const q = fatia(u, 1, 1.7); sy = 1 + Math.sin(q * 13) * .13 * (1 - q); sx = 1 - Math.sin(q * 13) * .1 * (1 - q); }
  if (id === E.cur && ab && E.modo === "mapa") { sy *= 1 + Math.sin(E.t * 2.3) * .008; }
  const b = p.base + DY + E.puxa;
  sombra(x, b - 21, p.w * .53 * k, 25 * k, .3);
  g.save(); g.translate(x, b + dy); g.scale(sx * k, sy * k);
  const cor = ab ? (u < 1.6 ? fatia(u, 1, 1.35) : 1) : 0;
  if (cor > 0) { im("lugar_" + id, -p.w / 2, -p.h, p.w, p.h); VIDA[id](p); }
  if (cor < 1) { g.globalAlpha = 1 - cor; g.drawImage(PALIDO[id], -p.w / 2, -p.h, p.w, p.h); g.globalAlpha = 1; }
  g.restore();
}
function nome(p) {
  const id = p.id; if (!aberto(id) && !conhecido(id)) return;
  const [x] = pos(p), b = p.base + DY + E.puxa, k = brota(id); if (k <= 0) return;
  const sou = id === E.cur && E.modo !== "abrindo";
  g.save(); g.translate(x, b + 5); g.scale(k, k);
  etiqueta(p.nome, 0, 0, 15.5, sou, aberto(id) ? 1 : .94); g.restore();
}

/* ---------- nuvens ---------- */
const VOLTA = [ // em volta de um lugar trancado: [x, y, largura, desenho, na frente]
  [-52, -58, 92, 3, 0], [50, -66, 88, 1, 0], [-60, 12, 98, 0, 1], [60, 10, 96, 4, 1], [2, 27, 104, 2, 1], [-34, -22, 58, 5, 1], [38, -26, 54, 6, 1],
];
function nuvensDe(p, frente) {
  if (!conhecido(p.id) && E.t - p.abriu > 2.1) return;
  const [x, y] = pos(p), k = brota(p.id), esp = E.t - p.espia, u = E.t - p.abriu;
  const abre = esp < 2.6 ? sai(fatia(esp, 0, .35)) * (1 - vai(fatia(esp, 1.9, 2.6))) : 0;
  const foge = u < 2.2 ? fatia(u, .72, 1.5) : 0;
  if (!frente && k > 0) { // a névoa
    const f = g.createRadialGradient(0, 0, 0, 0, 0, 1), a = .62 * (1 - foge) * (1 - abre * .5);
    f.addColorStop(0, `rgba(255,246,240,${a})`); f.addColorStop(.7, `rgba(240,228,244,${a * .75})`); f.addColorStop(1, "rgba(240,228,244,0)");
    g.save(); g.translate(x, y - 8); g.scale(104 * k, 74 * k); g.fillStyle = f; g.fillRect(-1, -1, 2, 2); g.restore();
  }
  VOLTA.forEach((n, i) => {
    if (n[4] !== frente) return;
    const lado = n[0] < 0 ? -1 : 1, bal = calmo ? 0 : Math.sin(E.t * .7 + i * 1.9 + p.x) * 3.4;
    const f = vai(foge), w = n[2] * k * (1 + .06 * Math.sin(E.t * .9 + i)) * (1 + f * .5);
    const cx = x + n[0] * k + bal + lado * (abre * 21 + f * 190), cy = y + n[1] * k * (1) + (n[4] ? abre * 5 : -abre * 4) - f * 36;
    const q = A["nuvem_" + n[3]], h = w * q.height / q.width;
    g.globalAlpha = (1 - fatia(foge, .55, 1)) * cl(k); g.drawImage(q, cx - w / 2, cy - h / 2, w, h);
  });
  g.globalAlpha = 1;
}
/* no começo, o que ainda não existe na história é um mar de nuvens: sem nome e sem cadeado */
const MAR = [];
for (let r = 0; r < 9; r++) for (let c = 0; c < 4; c++) {
  const i = r * 4 + c; MAR.push({ x: -10 + c * 122 + (r % 2 ? 58 : 0) + (semente(i) - .5) * 26, y: 196 + r * 29 + (semente(i + 50) - .5) * 14, w: 132 + semente(i + 90) * 50, n: Math.floor(semente(i + 7) * 5), f: semente(i + 21) * 6 });
}
function mar() {
  if (F.aberto.length > 2 || F.conhecido.length) return;
  const dt = E.t - E.mar, k = calmo ? 1 : sai(fatia(E.t - E.abriuT, .1, .6));
  for (const id of ["village", "nature", "park"]) { const p = L[id]; g.globalAlpha = k * .8; g.drawImage(PALIDO[id], p.x - p.w / 2, p.base + DY + E.puxa * 1.1 - p.h - (id === "village" ? 14 : 0), p.w, p.h); }
  for (const n of MAR) {
    if (n.x > 170 && n.y > 372) continue; // o Sítio fica livre
    if (n.y > 440) continue;
    let ox = 0, oy = 0;
    if (dt < 1.1) { const dx = n.x - E.marX, dy = n.y - E.marY, d = Math.hypot(dx, dy) + 1, q = Math.exp(-d / 110) * sai(fatia(dt, 0, .22)) * (1 - vai(fatia(dt, .45, 1.1))) * (1 + .12 * Math.sin(dt * 22)); ox = dx / d * 82 * q; oy = dy / d * 46 * q - 12 * q; }
    const q = A["nuvem_" + n.n], w = n.w, h = w * q.height / q.width;
    g.globalAlpha = k; g.drawImage(q, n.x + ox + Math.sin(E.t * .35 + n.f) * 7 - w / 2, n.y + oy + DY + E.puxa * 1.25 + (1 - k) * 40 + Math.sin(E.t * .8 + n.f) * 2.2 - h / 2, w, h);
  }
  g.globalAlpha = 1;
}

/* ---------- cadeado ---------- */
function cadeado(p) {
  const u = E.t - p.abriu; if (!conhecido(p.id) && u > 1.6) return;
  const [x, y] = pos(p), k = brota(p.id), dt = E.t - p.toque;
  let gir = Math.sin(E.t * 1.7 + p.x) * .035, arcoY = 0, arcoG = 0, cai = 0, al = 1, z = 1;
  if (dt < .6 && conhecido(p.id)) gir += Math.sin(dt * 34) * .26 * (1 - dt / .6);
  if (u < 1.7) {
    gir = Math.sin(u * 40) * .16 * (1 - fatia(u, .1, .42)) * (u < .42 ? 1 : 0);
    z = 1 + .22 * sai(fatia(u, 0, .4)); arcoY = -9 * mola(fatia(u, .42, .62)); arcoG = .5 * sai(fatia(u, .42, .66));
    cai = Math.pow(fatia(u, .74, 1.3), 2) * 90 - morro(fatia(u, .66, .95)) * 12; al = 1 - fatia(u, 1.05, 1.3); gir += fatia(u, .7, 1.3) * .5;
  }
  if (al <= 0 || k <= 0) return;
  const w = 41 * k * z, h = w * 216 / 168;
  sombra(x, y - 1 + h * .33, w * .5, w * .16, .34 * al);
  g.save(); g.globalAlpha = al; g.translate(x, y - 34 + Math.sin(E.t * 1.4 + p.x) * 1.6 + cai); g.rotate(gir); g.translate(0, h * .28);
  g.save(); g.translate(w * .27, arcoY - h * .28); g.rotate(arcoG); im("lock_bow", -w / 2 - w * .27, -h / 2, w, h); g.restore();
  im("lock_body", -w / 2, -h / 2 - h * .28, w, h);
  const c = (E.t * .3 + p.x * .013) % 1; if (c < .16 && u > 2) { const q = morro(c / .16), s = 22 * q; im("glint", -w * .33 - s / 2, -h * .28 - s / 2, s, s); }
  g.restore();
}

/* ---------- avisos: verde com o que está pronto, dourado com o rosto de quem tem missão ---------- */
function visto(x, y, r) { // selinho verde de pronto
  g.fillStyle = "#6b3a18"; g.beginPath(); g.arc(x, y, r + 1.7, 0, TAU); g.fill(); g.fillStyle = "#2b9946"; g.beginPath(); g.arc(x, y, r, 0, TAU); g.fill();
  g.strokeStyle = "#fff"; g.lineWidth = r * .32; g.lineCap = g.lineJoin = "round"; g.beginPath(); g.moveTo(x - r * .46, y + r * .04); g.lineTo(x - r * .1, y + r * .4); g.lineTo(x + r * .5, y - r * .34); g.stroke();
}
function exclama(x, y, r) { // selinho vermelho de quem chama
  g.fillStyle = "#6b3a18"; g.beginPath(); g.arc(x, y, r + 1.7, 0, TAU); g.fill(); g.fillStyle = "#e5483c"; g.beginPath(); g.arc(x, y, r, 0, TAU); g.fill();
  g.strokeStyle = g.fillStyle = "#fff"; g.lineWidth = r * .34; g.lineCap = "round"; g.beginPath(); g.moveTo(x, y - r * .52); g.lineTo(x, y + r * .1); g.stroke(); g.beginPath(); g.arc(x, y + r * .53, r * .2, 0, TAU); g.fill();
}
const AR = 22; // meia altura do balão
const largAviso = v => v.face ? 50 : AR * 2 + (v.itens.length - 1) * 31;
function aviso(v, x, y, k, fase_) { // o rosto pede um balão mais alto que o das coisas
  const w = largAviso(v) / 2, verde = !v.face, AL = v.face ? 25 : AR, topo = AR - AL * 2, cor = verde ? ["#6fcf5a", "#2b9946"] : ["#ffe07a", "#ffb01f"];
  const pul = calmo ? 0 : Math.max(0, Math.sin(E.t * 3.1 + fase_)) * (v.chama ? 6 : 3.5);
  g.save(); g.translate(x, y + AR + 16); g.scale(k, k); g.translate(0, -AR - 16 - pul);
  if (v.chama && !calmo) { // o pedido da vez: um brilho que respira atrás
    const q = 1 + Math.sin(E.t * 3.1) * .08, f = g.createRadialGradient(0, 0, 0, 0, 0, 1); f.addColorStop(0, "rgba(255,226,120,.95)"); f.addColorStop(.55, "rgba(255,214,90,.5)"); f.addColorStop(1, "rgba(255,210,80,0)");
    g.save(); g.scale(47 * q, 47 * q); g.fillStyle = f; g.fillRect(-1, -1, 2, 2); g.restore();
  }
  const forma = r => { g.beginPath(); g.roundRect(-w - r, topo - r, (w + r) * 2, (AL + r) * 2, AL + r); };
  const bico = (r, c) => { g.beginPath(); g.moveTo(-9 - r, AR); g.lineTo(0, AR + 20 + r * 1.5); g.lineTo(9 + r, AR); g.closePath(); g.fillStyle = c; g.fill(); };
  g.save(); g.translate(0, 3); forma(2); g.fillStyle = "rgba(50,30,12,.32)"; g.fill(); g.restore();
  bico(2, "#6b3a18"); forma(2); g.fillStyle = "#6b3a18"; g.fill();
  const f = g.createLinearGradient(0, -AR, 0, AR); f.addColorStop(0, cor[0]); f.addColorStop(1, cor[1]);
  bico(0, cor[1]); forma(0); g.fillStyle = f; g.fill(); forma(-3.6); g.fillStyle = "#fff8ea"; g.fill();
  if (v.face) {
    const q = A[v.face], z = 45; g.save(); forma(-3.6); g.clip(); g.drawImage(q, -z / 2, topo + 3, z, z * q.height / q.width); g.restore();
  } else v.itens.forEach((n, i) => { // cada coisa pronta dá o seu pulinho
    const q = A[n], e = Math.min(33 / q.width, 32 / q.height), c = (E.t * .8 + i * .22 + fase_) % 1.6, h = calmo ? 0 : morro(fatia(c, 0, .32)) * 5;
    g.save(); g.translate((i - (v.itens.length - 1) / 2) * 31, -1.5 - h); g.rotate(Math.sin(c * 12) * .1 * (c < .5 ? 1 : 0)); g.drawImage(q, -q.width * e / 2, -q.height * e / 2, q.width * e, q.height * e); g.restore();
  });
  // a palavra, na mesma cor do balão
  const px = 13, lw = mede(v.txt, px) + 15, ty = AR + 4;
  g.fillStyle = "#6b3a18"; pilula(-lw / 2 - 1.8, ty - 9.8, lw + 3.6, 19.6, 10); g.fill(); g.fillStyle = verde ? "#2b9946" : "#ffc23c"; pilula(-lw / 2, ty - 8, lw, 16, 8); g.fill();
  texto(v.txt, 0, ty + .6, px, verde ? "#fff" : "#5a3418");
  if (verde) visto(w - 4, topo + 5, 8); else exclama(w - 5, topo + 6, 8.5);
  g.restore();
}
function avisosDe(p) {
  const a = F.avisos[p.id]; if (!a || !aberto(p.id)) return;
  const k = mola(fatia(E.t - Math.max(E.abriuT + .62 + Math.abs(ORDEM.indexOf(p.id) - ORDEM.indexOf(E.cur)) * .08, p.abriu + 1.75), 0, .4)); if (k <= 0) return;
  const l = []; if (a.missao) l.push({ face: a.missao, txt: "Missão", chama: F.pedido.lugar === p.id }); if (a.pronto) l.push({ itens: a.pronto, txt: a.verbo });
  const total = l.reduce((s, v) => s + largAviso(v), 0) + (l.length - 1) * 12, y = Math.max(p.base + DY + E.puxa - p.h - 11, 104); let x = cl(p.x - total / 2, 12, W - 12 - total);
  p.zona = [x - 6, y - 32, total + 12, 74]; // tocar no aviso também leva ao lugar
  let some = 1; // com o balão do cadeado aberto, o aviso que ficaria atrás dele dá licença
  if (E.balao && conhecido(E.balao)) { const b = caixaBalao(E.balao); if (x < b.x + b.w && x + total > b.x && y + 45 > b.y - 12 && y - 32 < b.y + b.h) some = 1 - sai(fatia(E.t - E.balaoT, 0, .2)); }
  if (some <= 0) return;
  l.forEach((v, i) => { const w = largAviso(v); aviso(v, x + w / 2, y, k * some, p.x + i * 1.6); x += w + 12; });
}
/* no botão fechado: só o que está pronto em outro lugar */
function selinho() {
  const id = ORDEM.find(v => v !== E.cur && aberto(v) && F.avisos[v] && F.avisos[v].pronto); if (!id) return;
  const q = A[F.avisos[id].pronto[0]], r = 15, e = Math.min(23 / q.width, 22 / q.height), h = calmo ? 0 : Math.max(0, Math.sin(E.t * 3.1)) * 3;
  g.save(); g.translate(38, -66 - h); g.fillStyle = "rgba(50,30,12,.3)"; g.beginPath(); g.arc(0, 2.4, r + 2, 0, TAU); g.fill();
  for (const [c, z] of [["#6b3a18", r + 2], ["#3fae4c", r], ["#fff8ea", r - 3]]) { g.fillStyle = c; g.beginPath(); g.arc(0, 0, z, 0, TAU); g.fill(); }
  g.drawImage(q, -q.width * e / 2, -q.height * e / 2, q.width * e, q.height * e); visto(11, 10, 6); g.restore();
}

/* ---------- Tirinho ---------- */
function tiro() {
  let x, y, lado = E.tiro.lado, quadro = 2, anda_ = false;
  const r = E.tiro.rota;
  if (r) {
    const u = cl((E.t - E.tiro.t0) / E.tiro.dur), e = u < .15 ? u * u / .3 : u - .075, d = cl(e / .925) * r.total, v = naRota(r, d), w = naRota(r, Math.min(r.total, d + 7));
    x = v[0]; y = v[1]; if (Math.abs(w[0] - v[0]) > .8) lado = E.tiro.lado = w[0] < v[0] ? -1 : 1; anda_ = u < 1; quadro = anda_ ? 3 + Math.floor(d / 6.4) % 6 : 2;
    if (anda_ && E.t - (E.ultPo || 0) > .07) { E.ultPo = E.t; E.poeira.push({ x: x - lado * 11, y: y - 1, t: E.t }); }
  } else { const p = L[E.cur]; [x, y] = noAnel(p, p.pe); lado = E.tiro.lado; const c = E.t % 5.2; quadro = c > 3.7 && !calmo ? Math.floor(c * 7) % 2 : 2; }
  return { base: y + DY + E.puxa + 3, faz() {
    const k = brota(E.cur), b = y + DY + E.puxa + 3, w = 49, h = w * 111 / 130, pulo = anda_ ? Math.abs(Math.sin(quadro / 6 * TAU)) * 2.2 : 0, res = anda_ ? 0 : Math.sin(E.t * 3) * .018;
    sombra(x, b, 21, 6, .45); g.save(); g.translate(x, b - pulo); g.scale(lado * k, k * (1 + res)); { const q = TIRINHO[quadro], e = w / 130, m = q.m * e; g.drawImage(q.c, -w / 2 - m, -h + 2 - m, w + m * 2, h + m * 2); } g.restore();
  } };
}
function poeira() {
  E.poeira = E.poeira.filter(p => E.t - p.t < .45);
  for (const p of E.poeira) { const u = (E.t - p.t) / .45, s = mix(5, 13, u); g.globalAlpha = (1 - u) * .7; im("nuvem_6", p.x - s / 2, p.y + DY + E.puxa - s * .5 - u * 5, s, s * .73); }
  g.globalAlpha = 1;
}
function brilhos() {
  E.brilho = E.brilho.filter(b => E.t - b.t < b.d);
  for (const b of E.brilho) {
    const s = E.t - b.t, u = s / b.d, x = b.x + b.vx * s, y = b.y + DY + b.vy * s + 120 * s * s, q = 9 * (1 - u);
    if (b.k === 2) { const z = 26 * (1 - u); im("glint", x - z / 2, y - z / 2, z, z); }
    else { g.fillStyle = b.k ? "#ffd23c" : "#fff4c2"; g.save(); g.translate(x, y); g.rotate(s * 7); g.beginPath(); for (let i = 0; i < 10; i++) { const a = i / 10 * TAU, r = i % 2 ? q * .45 : q; g.lineTo(Math.cos(a) * r, Math.sin(a) * r); } g.closePath(); g.fill(); g.strokeStyle = "#c98717"; g.lineWidth = .7; g.stroke(); g.restore(); }
  }
}

/* ---------- balão do lugar trancado ---------- */
function caixaBalao(id) {
  const p = L[id], w = p.ir ? 274 : 236, h = 78, [px, py] = pos(p);
  return { x: cl(px - w / 2, 10, W - w - 10), y: py + 65, w, h, px, py };
}
function balao() {
  if (!E.balao || !conhecido(E.balao)) return;
  const p = L[E.balao], b = caixaBalao(E.balao), k = mola(fatia(E.t - E.balaoT, .08, .3)); if (k <= 0) return;
  g.save(); g.translate(b.px, b.y - 8); g.scale(k, k); g.translate(-b.px, -(b.y - 8));
  const forma = () => {
    const r = 20, x = b.x, y = b.y, m = cl(b.px, x + 34, x + b.w - 34); g.beginPath(); g.moveTo(x + r, y); g.lineTo(m - 11, y); g.lineTo(cl(b.px, m - 6, m + 6), y - 12); g.lineTo(m + 11, y); g.lineTo(x + b.w - r, y);
    g.arcTo(x + b.w, y, x + b.w, y + r, r); g.lineTo(x + b.w, y + b.h - r); g.arcTo(x + b.w, y + b.h, x + b.w - r, y + b.h, r); g.lineTo(x + r, y + b.h); g.arcTo(x, y + b.h, x, y + b.h - r, r); g.lineTo(x, y + r); g.arcTo(x, y, x + r, y, r); g.closePath();
  };
  g.save(); g.translate(0, 4); forma(); g.fillStyle = "rgba(50,30,12,.3)"; g.fill(); g.restore();
  const f = g.createLinearGradient(0, b.y, 0, b.y + b.h); f.addColorStop(0, "#fffdf8"); f.addColorStop(1, "#fdebd0"); forma(); g.fillStyle = f; g.fill(); g.strokeStyle = "#6b3a18"; g.lineWidth = 2.2; g.lineJoin = "round"; g.stroke();
  const cy = b.y + b.h / 2, cx = b.x + 40; g.fillStyle = "#f3dfbd"; g.beginPath(); g.arc(cx, cy, 27, 0, TAU); g.fill();
  const q = A[p.icone], w = 45, h = w * q.height / q.width; g.save(); g.translate(cx, cy); g.rotate(Math.sin(E.t * 3) * .06); g.drawImage(q, -w / 2, -h / 2, w, h); g.restore();
  texto(p.falta[0], b.x + 76, cy - 10, 16, "#5a3418", null, "left"); texto(p.falta[1], b.x + 76, cy + 11, 16, "#5a3418", null, "left");
  if (p.ir) {
    const r = botaoIr(), pu = 1 + (calmo ? 0 : Math.max(0, Math.sin(E.t * 3.4)) * .035); g.save(); g.translate(r[0] + r[2] / 2, r[1] + r[3] / 2); g.scale(pu, pu);
    g.fillStyle = "#1c6a12"; pilula(-33, -18, 66, 40, 13); g.fill(); const v = g.createLinearGradient(0, -20, 0, 18); v.addColorStop(0, "#a4e43a"); v.addColorStop(.5, "#5cc22a"); v.addColorStop(1, "#3ba21d"); g.fillStyle = v; pilula(-33, -20, 66, 38, 13); g.fill(); g.strokeStyle = "#17500d"; g.lineWidth = 1.8; g.stroke();
    texto("Ir", 0, 0, 21, "#fff", "#1f5b0e"); g.restore();
  }
  g.restore();
}

/* tocou nas nuvens do começo: um recado curto, que some sozinho */
function recado() {
  const dt = E.t - E.mar; if (dt > 2.4 || E.mar < 0) return;
  const k = mola(fatia(dt, .12, .42)) * (1 - fatia(dt, 2.2, 2.4)), w = 172, h = 54, x = cl(E.marX, w / 2 + 12, W - w / 2 - 12), y = E.marY + DY - 34; if (k <= 0) return;
  g.save(); g.translate(x, y); g.scale(k, k); g.fillStyle = "rgba(50,30,12,.28)"; pilula(-w / 2, -h / 2 + 3.5, w, h, 18); g.fill();
  g.fillStyle = "#fffaf0"; pilula(-w / 2, -h / 2, w, h, 18); g.fill(); g.strokeStyle = "#6b3a18"; g.lineWidth = 2.2; g.stroke();
  texto("Continue a história", 0, -10, 15.5, "#5a3418"); texto("para chegar lá", 0, 11, 15.5, "#5a3418"); g.restore();
}

/* ---------- a paisagem ---------- */
const TH = 360 * 2352 / 1088;
function paisagem() {
  // desenho no tamanho certo: as clareiras batem com as posições dos lugares
  g.drawImage(A.terreno, 0, DY + E.puxa, 360, TH);
  if (E.puxa > 0 || DY > 0) { g.save(); g.translate(0, DY + E.puxa + .6); g.scale(1, -1); g.drawImage(A.terreno, 0, 0, 1088, 200, 0, 0, 360, 200 * 360 / 1088); g.restore(); }
  if (DY + E.puxa + TH < H) g.drawImage(A.terreno, 0, 2300, 1088, 52, 0, DY + E.puxa + TH - 1, 360, H - DY - E.puxa - TH + 2);
  // sol
  const s = 1 + Math.sin(E.t * .9) * .06, f = g.createRadialGradient(0, 0, 0, 0, 0, 1); f.addColorStop(0, "rgba(255,238,170,.62)"); f.addColorStop(.35, "rgba(255,206,120,.24)"); f.addColorStop(1, "rgba(255,190,110,0)");
  g.save(); g.translate(48, 50 + DY + E.puxa * .7); g.scale(92 * s, 92 * s); g.fillStyle = f; g.fillRect(-1, -1, 2, 2); g.restore();
  // brilhos correndo no rio
  g.lineCap = "round"; g.strokeStyle = "#e9fbff";
  for (let i = 0; i < 30; i++) {
    const u = (E.t * .035 + semente(i)) % 1, d = u * rio.total, a = naRota(rio, d), b = naRota(rio, d + 6), dx = b[0] - a[0], dy = b[1] - a[1], n = Math.hypot(dx, dy) || 1, q = (semente(i + 30) - .5) * 15;
    const x = a[0] - dy / n * q, y = a[1] + dx / n * q; let perto = false; for (const v of [[542, 658], [512, 903], [466, 1160], [545, 1480]]) if (Math.hypot(x - v[0] * K, y - v[1] * K) < 23) perto = true; if (perto) continue;
    g.globalAlpha = Math.pow(Math.max(0, Math.sin(E.t * 2.1 + i * 2.4)), 2) * .85; g.lineWidth = 1.1; g.beginPath(); g.moveTo(x, y + DY + E.puxa); g.lineTo(x + dx / n * 5, y + dy / n * 5 + DY + E.puxa); g.stroke();
  }
  g.globalAlpha = 1;
  // sombras de nuvem passando no gramado
  for (let i = 0; i < 2; i++) { const u = (E.t * .016 + i * .5) % 1; sombra(-120 + u * 600, 250 + i * 270 + DY + E.puxa, 105, 34, .17); }
}
function ceu() {
  const y0 = DY + E.puxa * .6;
  // passarinhos
  const u = (E.t * .04) % 1; g.strokeStyle = "#5b3b52"; g.lineWidth = 1.3; g.lineCap = "round";
  [[0, 0], [-13, 7], [-15, -6]].forEach((b, i) => { const x = -30 + u * 440 + b[0], y = y0 + 104 - u * 34 + b[1] + Math.sin(E.t * 1.4 + i) * 2, a = Math.sin(E.t * 9 + i * 1.3) * 3; g.beginPath(); g.moveTo(x - 5, y - a); g.quadraticCurveTo(x - 2, y - 1.5, x, y); g.quadraticCurveTo(x + 2, y - 1.5, x + 5, y - a); g.stroke(); });
  g.globalAlpha = 1;
  for (let i = 0; i < 3; i++) { const u = (E.t * (.007 + i * .002) + .13 + i * .37) % 1, w = 62 + i * 16, q = A["nuvem_" + (i * 2)], h = w * q.height / q.width; g.globalAlpha = .82; g.drawImage(q, -90 + u * 540, y0 + 58 + i * 13 - h / 2, w, h); }
  g.globalAlpha = 1;
}
function borboletas() {
  [[185, 545, 0], [150, 300, 2.2]].forEach((b, i) => {
    if (i && F.aberto.length < 3) return;
    const t = E.t * .55 + b[2], x = b[0] + Math.sin(t) * 46 + Math.sin(t * 2.7) * 11, y = b[1] + DY + E.puxa + Math.cos(t * 1.3) * 24, ab = Math.abs(Math.sin(E.t * 11 + i));
    g.save(); g.translate(x, y); g.rotate(Math.sin(t * 2) * .25); g.scale(.35 + ab * .65, 1); im("bfly0", -7, -6, 14, 12.4); g.restore();
  });
}
function mapa() {
  paisagem(); ceu();
  const itens = ORDEM.map(id => { const p = L[id]; return { base: p.base - 28 + DY + E.puxa, faz() { nuvensDe(p, 0); lugar(p); nuvensDe(p, 1); cadeado(p); } }; });
  itens.sort((a, b) => a.base - b.base);
  mar(); for (const i of itens) i.faz();
  for (const id of ORDEM) nome(L[id]);
  poeira();
  if (E.modo !== "cena") tiro().faz();
  borboletas(); for (const id of ORDEM) avisosDe(L[id]);
  brilhos();
}

/* ---------- o jogo em volta ---------- */
function cobreCirculo(n, zoom, x, y, r) {
  const e0 = Math.max(0, x - r), e1 = Math.min(W, x + r), c0 = Math.max(0, y - r), c1 = Math.min(H, y + r);
  const z = Math.max(zoom, (e1 - e0) / W, (c1 - c0) / H);
  cobre(n, z, cl(x, e1 - W / 2 * z, e0 + W / 2 * z), cl(y, c1 - H / 2 * z, c0 + H / 2 * z));
}
function cobre(n, zoom, x, y) { // foto do lugar cobrindo a tela, com o centro em (x, y)
  const q = A["cena_" + n], e = Math.max(W / q.width, H / q.height) * zoom; g.drawImage(q, x - q.width * e / 2, y - q.height * e / 2, q.width * e, q.height * e);
}
function botao(k) { // k: 0 escondido, 1 no lugar
  if (k <= 0) return;
  const id = E.cur, p = L[id], a = ADESIVO[id], dt = E.t - E.botaoT, m = mola(fatia(dt, 0, .42)), z = 84 / A["lugar_" + id].width * m;
  const res = calmo ? 0 : Math.sin(E.t * 2) * .012, ap = E.dedo && E.modo === "cena" && dentro(E.dedo.x, E.dedo.y, [BOT.x - 48, BOT.y - 52, 96, 104]) ? .94 : 1;
  g.save(); g.globalAlpha = cl(k * 1.4); g.translate(BOT.x, BOT.y + 34); g.scale(ap, ap);
  sombra(0, -3, 44, 12, .42 * m);
  g.save(); g.scale(1 - res, 1 + res); g.drawImage(a.c, -a.c.width * z / 2, -a.c.height * z + a.m * z, a.c.width * z, a.c.height * z); 
  const s = 84 / p.w * m; g.save(); g.scale(s, s); if (m > .9) VIDA[id](p); g.restore(); g.restore();
  g.save(); g.translate(0, 8); g.scale(m, m); etiqueta(p.nome, 0, 0, 16, false); g.restore(); if (m > .9) selinho(); g.restore();
}
function interface_() {
  const o = E.o, cena = 1 - vai(fatia(o, 0, .38));
  // pessoas do lugar
  const faces = { house: ["face_lais"], farm: ["face_bloblo"], park: ["face_nina"], nature: [], village: [] }[E.modo === "entrando" ? E.alvo : E.cur];
  faces.forEach((f, i) => { const x = 330 + (1 - cena) * 60, y = 192 + i * 56; im("socket", x - 25, y - 25, 50, 50); g.save(); g.beginPath(); g.arc(x, y, 19.5, 0, TAU); g.clip(); im(f, x - 20, y - 18, 40, 41); g.restore(); });
  // faixa do pedido
  if (cena > 0) {
    g.save(); g.globalAlpha = cl(cena * 1.5); g.translate(0, -(1 - cena) * 70); im("faixa", 0, 15, 360, 145);
    texto(F.pedido.txt[0], 118, 104, 16.5, "#5a3418", null, "left"); texto(F.pedido.txt[1], 118, 125, 16.5, "#5a3418", null, "left"); texto("Ir", 307, 113, 21, "#fff", "#1f5b0e"); g.restore();
  }
  im("hud_top", 150, 0, 210, 80);
  // voltar
  const v = E.modo === "cena" ? 0 : E.modo === "entrando" ? cl(E.o * 2 - 1) : mola(fatia(E.t - E.abriuT, .55, .9));
  if (v > 0) { const y = 40, x = -110 * (1 - v); g.save(); g.translate(x + 8, y - 25); im("sign_back", 0, 0, 108, 51); { const a = ADESIVO[E.modo === "entrando" ? E.alvo : E.cur].c, w = 44, h = w * a.height / a.width; g.drawImage(a, 35 - w / 2, 25 - h / 2, w, h); } texto("Voltar", 75, 25, 13.5, "#5a3418"); g.restore(); }
  im("hud_abas", 0, H - 130, 360, 130);
}

/* ---------- quadro ---------- */
function quadro() {
  g.setTransform(S * dpr, 0, 0, S * dpr, 0, 0); g.imageSmoothingEnabled = true; g.imageSmoothingQuality = "high";
  g.clearRect(0, 0, W, H);
  const o = E.o;
  if (o <= 0) cobre(E.cur, 1, W / 2, H / 2);
  else if (o >= 1) mapa();
  else {
    // a câmera sobe: a foto do lugar vira um círculo de nuvem que encolhe até a miniatura
    const e = vai(o), p = L[E.alvo], fx = p.x, fy = p.y + DY - 14, x = mix(W / 2, fx, e), y = mix(H / 2, fy, e), z = mix(2.5, 1, e), rr = Math.hypot(W, H) / 2 + 90;
    const r = mix(rr, 30, sai(e) * .55 + e * .45), al = 1 - fatia(o, .8, 1);
    g.save(); g.translate(x, y); g.scale(z, z); g.translate(-fx, -fy); mapa(); g.restore();
    if (al > 0) {
      g.save(); g.globalAlpha = al; g.beginPath(); g.arc(x, y, r, 0, TAU); g.clip(); cobreCirculo(E.alvo, mix(1, .22, e), x, y, r); g.restore();
      const n = 16, ta = cl(o * 7) * al; for (let i = 0; i < n; i++) { const a = i / n * TAU + e * .7, w = (r * .62 + 22) * (1 + .25 * semente(i)), q = A["nuvem_" + (i % 5)], h = w * q.height / q.width; g.globalAlpha = ta; g.drawImage(q, x + Math.cos(a) * (r + w * .1) - w / 2, y + Math.sin(a) * (r + h * .2) - h / 2, w, h); }
      g.globalAlpha = 1;
    }
  }
  interface_();
  // o botão: ao abrir, a miniatura voa para o lugar dela
  if (o <= 0) botao(1);
  else if (E.modo === "abrindo") {
    const q = fatia(o, 0, .86), e = vai(q), p = L[E.cur], a = ADESIVO[E.cur], z0 = 84 / A["lugar_" + E.cur].width, z1 = p.w / A["lugar_" + E.cur].width, z = mix(z0, z1, e) * (1 + morro(q) * .35), x = mix(BOT.x, p.x, e), y = mix(BOT.y + 34, p.base + DY, e) - morro(q) * 40;
    if (o < .97) { g.save(); g.globalAlpha = 1 - fatia(o, .88, .97); g.drawImage(a.c, x - a.c.width * z / 2, y - a.c.height * z + a.m * z, a.c.width * z, a.c.height * z); g.restore(); }
  }
  if (E.modo === "mapa") { balao(); recado(); }
}
function passo(dt) {
  E.t += dt;
  if (E.tw) { const w = E.tw; w.t += dt; const u = cl(w.t / w.dur); w.passo(u); if (u >= 1 && E.tw === w) { E.tw = null; w.fim(); } }
  if (!E.dedo) { E.puxaV += (-E.puxa * 170 - E.puxaV * 18) * dt; E.puxa += E.puxaV * dt; if (Math.abs(E.puxa) < .05 && Math.abs(E.puxaV) < .5) E.puxa = E.puxaV = 0; }
  if (E.modo !== "mapa" && E.modo !== "festa") E.puxa *= Math.exp(-dt * 14);
}

/* ---------- tela e botões do teste ---------- */
let dpr = 1;
const palco = document.getElementById("palco"), menu = document.getElementById("menu"), abre = document.getElementById("abre");
function mede_() {
  const vw = innerWidth, vh = innerHeight; H = cl(360 * vh / vw, 706, 790); S = Math.min(vw / W, vh / H); DY = Math.min(0, (H - 778) * .92);
  if (H > 778) DY = (H - 778) * .5;
  palco.style.width = W * S + "px"; palco.style.height = H * S + "px"; dpr = Math.min(devicePixelRatio || 1, 3, 1170 / (W * S));
  cv.width = Math.round(W * S * dpr); cv.height = Math.round(H * S * dpr);
  abre.style.right = 8 * S + "px"; abre.style.bottom = 112 * S + "px"; menu.style.right = 8 * S + "px"; menu.style.bottom = 112 * S + 52 + "px";
}
function fechaMenu() { menu.style.display = "none"; }
abre.addEventListener("click", () => { menu.style.display = menu.style.display === "flex" ? "none" : "flex"; });
function fase(f) {
  E.tw = null; E.balao = null; E.brilho = []; E.tiro.rota = null; for (const id of ORDEM) L[id].abriu = L[id].espia = L[id].toque = -9;
  F = FASES[f]; E.fase = f; E.mar = -9; E.modo = E.o >= 1 ? "mapa" : "cena"; if (E.o < 1) E.o = 0; if (!aberto(E.cur)) E.cur = "farm";
}
menu.addEventListener("click", ev => {
  const f = ev.target.dataset && ev.target.dataset.f; if (!f) return; fechaMenu();
  if (f === "u") { fase(1); const faz = () => abreLugar("park"); if (E.o >= 1) { E.modo = "mapa"; faz(); } else { E.o = 0; E.modo = "cena"; abrir(faz); } return; }
  fase(+f); if (E.o > 0) { E.o = 1; E.modo = "mapa"; E.abriuT = E.t; } else { E.modo = "cena"; abrir(); }
});
addEventListener("resize", mede_);
window.MAPA = { E, L, passo, quadro, tocar, fase, abrir, abreLugar, get F() { return F; }, get H() { return H; }, manual: /manual/.test(location.hash) };
carrega().then(() => {
  document.getElementById("espera").remove(); mede_(); prepara(); fase(0); E.t = 20; E.botaoT = 19.6; let ult = 0;
  const laco = ts => { const dt = cl((ts - ult) / 1000, 0, .05); ult = ts; passo(dt); quadro(); requestAnimationFrame(laco); };
  window.MAPA.pronto = true; if (window.MAPA.manual) quadro(); else requestAnimationFrame(laco);
}).catch(e => { document.body.insertAdjacentHTML("beforeend", `<p style="color:#fff;padding:20px">Não deu para carregar: ${e.message}. Recarregue a página.</p>`); });
