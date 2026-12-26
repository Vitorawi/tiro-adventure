// A Natureza: um mapa com três lugares. Tocar num lugar abre o menu dele, no mesmo molde da cozinha e da bancada:
// quantos castores estão livres e o que eles podem buscar. Um toque em "Buscar" e o castor vai.
// Posições em pixels do cenário (1024 por 1536), sempre no pé da coisa.
"use strict";

const NIVEIS = [0, 24, 120, 360];
const LUGARES = {
  bosque: { nome: "Bosque", img: "tronco", x: 706, y: 742, topo: 300, larg: 420, xp: 12, itens: ["wood", "stone"], buscas: [
    { da: { wood: 2 }, seg: 120, xp: 2, nivel: 1, x: 880, y: 770, lado: -1, longe: 104, jeito: "cata" },
    { da: { wood: 8 }, seg: 900, xp: 12, nivel: 1, x: 706, y: 745, lado: -1, longe: 122, jeito: "corta" },
    { da: { stone: 2 }, seg: 120, xp: 2, nivel: 1, x: 500, y: 752, lado: 1, longe: 118, jeito: "agua" },
    { da: { wood: 8, hardwood: 3 }, seg: 3600, xp: 35, nivel: 3, x: 800, y: 612, lado: -1, longe: 104, jeito: "corta" } ] },
  caverna: { nome: "Caverna", img: "gruta", x: 262, y: 992, topo: 610, larg: 400, xp: 40, itens: ["stone", "copper", "crystal"], direita: true, buscas: [
    { da: { stone: 6 }, seg: 600, xp: 8, nivel: 1, x: 400, y: 1000, lado: 1, longe: 116, jeito: "pedra" },
    { da: { wood: 4, stone: 3 }, seg: 600, xp: 8, nivel: 1, x: 226, y: 946, lado: 1, longe: 78, jeito: "pedra" },
    { da: { stone: 3, copper: 3 }, seg: 1200, xp: 16, nivel: 2, x: 226, y: 946, lado: 1, longe: 78, jeito: "pedra" },
    { da: { stone: 8, copper: 5 }, seg: 3600, xp: 35, nivel: 2, x: 400, y: 1000, lado: 1, longe: 116, jeito: "pedra" },
    { da: { crystal: 2, copper: 2 }, seg: 2400, xp: 26, nivel: 3, x: 226, y: 946, lado: 1, longe: 78, jeito: "pedra" },
    { da: { crystal: 5, copper: 4 }, seg: 7200, xp: 60, nivel: 3, x: 226, y: 946, lado: 1, longe: 78, jeito: "pedra" } ] },
  prado: { nome: "Prado", img: "capim", x: 730, y: 1196, topo: 1010, larg: 400, xp: 4, itens: ["fiber", "wood"], buscas: [
    { da: { fiber: 4, wood: 2 }, seg: 600, xp: 8, nivel: 1, x: 690, y: 1200, lado: -1, longe: 96, jeito: "cata" },
    { da: { fiber: 10, wood: 3 }, seg: 3600, xp: 35, nivel: 2, x: 840, y: 1190, lado: -1, longe: 96, jeito: "cata" } ] },
};
const COISAS = [
  ["arvore_verde", 556, 560, 300, 1], ["carvalho", 800, 612, 345, 1], ["riacho", 490, 756, 156], ["tronco", 712, 750, 168], ["galhos", 890, 776, 128],
  ["gruta", 216, 944, 330], ["pedreira", 402, 1006, 150], ["pedra_grande", 78, 1024, 96],
  ["buxo_grande", 940, 1050, 100], ["capim", 640, 1120, 118, 2], ["capim", 780, 1108, 128, 2], ["capim", 900, 1150, 116, 2], ["margaridas", 560, 1180, 74], ["capim", 700, 1196, 134, 2], ["capim", 838, 1212, 128, 2], ["margaridas", 930, 1236, 80],
  ["toca", 356, 1330, 176],
];
const nivelDe = xp => NIVEIS.filter(n => xp >= n).length;
const nivel = l => nivelDe(LUGARES[l].xp);
const castores = [["bosque", 1, 560, 872], ["bosque", 2, 884, 890], ["caverna", 1, 440, 1130], ["caverna", 2, 96, 1140], ["prado", 1, 570, 1318], ["prado", 2, 900, 1330]].map(([lugar, nv, x, y], i) =>
  ({ lugar, nivel: nv, casa: { x, y }, x, y, faz: nivel(lugar) >= nv ? "espera" : "dorme", t: i * 0.7, vira: false, fase: i * 1.7 }));
const time = l => castores.filter(c => c.lugar === l);
const livres = l => time(l).filter(c => c.faz === "espera");

const nat = { x: 512, y: 700, z: 1, f: 390, arrasto: 0, puxa: false, vel: 0, lugar: null, ultimo: "bosque", q: 0, pag: 0, rola: 0, puxaCartao: false, treme: {}, chegou: {}, abreAo: null, nasceu: 0, fala: null };
const kB = () => Math.max(LARG / 1024, (ALT - 52) / 1536);
const naTela = (x, y) => { const k = kB() * nat.z; return { x: (x - nat.x) * k + 180, y: (y - nat.y) * k + nat.f }; };
const noMundo = (x, y) => { const k = kB() * nat.z; return { x: (x - 180) / k + nat.x, y: (y - nat.f) / k + nat.y }; };
const topoFaixa = 88;

function medidasMenu(l) {
  const paginas = Math.ceil(LUGARES[l].buscas.length / 4), carta = prende(ALT * 0.178, 126, 146), h = carta + 28 + (paginas > 1 ? 14 : 0);
  const caixaY = ALT - REGUA - h + 4, filaY = caixaY - 63;
  return { paginas, carta, h, caixaY, filaY };
}
function alvoCamera() {
  const k = kB();
  if (nat.lugar) {
    const L = LUGARES[nat.lugar], z = 1.24, m = medidasMenu(nat.lugar), f = m.filaY - (ALT > 700 ? 78 : 54), kz = k * z;
    return { x: prende(L.x - (L.direita ? -30 : 42) / kz, 180 / kz, 1024 - 180 / kz), y: Math.max(L.y, f / kz), z, f };
  }
  return { x: prende(nat.x, 180 / k, 1024 - 180 / k), y: (ALT / 2) / k, z: 1, f: ALT / 2 };
}
function encaixaCamera() { const a = alvoCamera(); Object.assign(nat, a); }

function abreMenu(l) {
  nat.lugar = l; nat.ultimo = l; nat.pag = 0; nat.rola = 0; nat.nasceu = T; nat.vel = 0;
  const c = livres(l)[0];
  nat.fala = { s: c ? "O que eu busco?" : "Já estamos indo!", t: -0.35, dura: 3.2, c: c || time(l)[0] };
}
function fechaMenu() { nat.lugar = null; nat.fala = null; }

// ---------- quanta madeira o projeto ainda pede, contando as peças do meio do caminho ----------
function contaMateria(id, vezes, soma, sobra) {
  for (const [m, q] of Object.entries(RECEITA[id].pede)) {
    let quer = q * vezes;
    const usa = Math.min(quer, sobra[m] ?? quanto(m));
    sobra[m] = (sobra[m] ?? quanto(m)) - usa; quer -= usa;
    if (!quer) continue;
    if (estacaoDe(m)) {
      const fazendo = trabalhos[estacaoDe(m)].filter(t => t.id === m).length * (RECEITA[m].rende || 1);
      const falta = quer - fazendo;
      if (falta > 0) contaMateria(m, Math.ceil(falta / (RECEITA[m].rende || 1)), soma, sobra);
    } else soma[m] = (soma[m] || 0) + quer;
  }
  return soma;
}
function precisa() {
  const id = ofi.volta || ofi.proj;
  if (RECEITA[id].tranca) return {};
  return contaMateria(id, 1, {}, {});
}


// ---------- mandar, trabalhar, trazer ----------
function manda(l, b) {
  if (nivel(l) < b.nivel) return false;
  const c = livres(l)[0];
  if (!c) { nat.treme.fila = 1; return false; }
  c.busca = b; c.faz = "vai"; c.t = 0;
  const outros = time(l).filter(o => o !== c && o.busca === b).length;
  c.para = { x: b.x + b.lado * (b.longe + outros * 70), y: b.y + 10 + outros * 16 };
  nat.fala = { s: "Já volto!", t: 0, dura: 1.1, c };
  return true;
}
// com o menu aberto, os livres esperam em fila bem na frente
function lugarDeEsperar(c) {
  if (nat.lugar !== c.lugar) return c.casa;
  const i = time(c.lugar).filter(o => o.faz !== "dorme").indexOf(c), m = medidasMenu(c.lugar), k = kB() * nat.z;
  const p = noMundo(LUGARES[c.lugar].direita ? 306 - i * 74 : 54 + i * 74, m.filaY + 1);
  return { x: p.x, y: p.y };
}
function passaCastores(dt) {
  for (const c of castores) {
    c.t += dt;
    const livre = c.faz === "espera" || c.faz === "pronto";
    if (livre) {
      const a = lugarDeEsperar(c), d = Math.hypot(a.x - c.x, a.y - c.y);
      c.andando = d > 7;
      if (c.andando) { const v = Math.min(d, 620 * dt); c.vira = a.x < c.x; c.x += (a.x - c.x) / d * v; c.y += (a.y - c.y) / d * v; if (d - v < 7) { c.x = a.x; c.y = a.y; c.vira = !!LUGARES[c.lugar].direita && nat.lugar === c.lugar; } }
      else { c.x = a.x; c.y = a.y; }
    } else if (c.faz === "vai" || c.faz === "traz") {
      const alvo = c.faz === "vai" ? c.para : lugarDeEsperar(c), dx = alvo.x - c.x, dy = alvo.y - c.y, d = Math.hypot(dx, dy), v = 470 * dt;
      if (Math.abs(dx) > 6) c.vira = dx < 0;
      if (d <= v) {
        c.x = alvo.x; c.y = alvo.y; c.t = 0;
        if (c.faz === "vai") { c.faz = "busca"; c.vira = c.busca.lado > 0; c.dur = tempoRapido(c.busca.seg); c.bateu = 0; }
        else { c.faz = "pronto"; c.vira = false; if (cena === "natureza" && !viagem) { const p = naTela(c.x, c.y - 130); solta(p.x, p.y, 10, { tipo: "estrela", forca: 130, lado: 6 }); } }
      } else { c.x += dx / d * v; c.y += dy / d * v; }
    } else if (c.faz === "busca") { if (c.t >= c.dur) { c.faz = "traz"; c.t = 0; } }
    else if (c.faz === "dorme" && nivel(c.lugar) >= c.nivel) { c.faz = "acorda"; c.t = 0; }
    else if (c.faz === "acorda" && c.t > 1.5) c.faz = "espera";
  }
}
function recebe(c) {
  if (c.faz !== "pronto") return;
  const L = LUGARES[c.lugar], b = c.busca, p = naTela(c.x, c.y - 110), antes = nivel(c.lugar);
  let i = 0;
  for (const [m, n] of Object.entries(b.da)) for (let q = 0; q < n; q++) {
    guarda(m, 1);
    voa({ img: "i_" + m, de: { x: p.x + sorteio(-14, 14), y: p.y + sorteio(-10, 10) }, para: () => posTem(m), lado0: 34, lado1: 24, arco: 60, dura: 0.55, espera: i++ * 0.055, gira: q % 2 ? 1.2 : -1.2,
      chega: () => { nat.chegou[m] = 1; bolsaVista[m] = (bolsaVista[m] || 0) + 1; } });
  }
  L.xp += b.xp;
  if (nivel(c.lugar) > antes) setTimeoutJogo(0.9, () => avisa(nivel(c.lugar) <= 2 ? "Acordou mais um castor!" : L.nome + " no nível " + nivel(c.lugar) + "!"));
  c.busca = null; c.faz = "espera"; c.t = 0;
  if (nat.lugar === c.lugar) nat.fala = { s: "E agora?", t: -0.8, dura: 1.6, c };
}
const bolsaVista = {};
const lugarDe = m => Object.keys(LUGARES).find(l => LUGARES[l].itens.includes(m));
const mostrados = () => nat.lugar ? LUGARES[nat.lugar].itens : ["wood", "stone"];
function posTem(m) { const l = mostrados(), i = Math.max(0, l.indexOf(m)); return { x: 326 - (l.length - 1 - i) * 62, y: 168 }; }
// a busca que melhor serve ao que o projeto pede
function melhorBusca() {
  const f = precisa(), m = Object.keys(f).find(q => lugarDe(q));
  if (!m) return null;
  const l = lugarDe(m), abertas = LUGARES[l].buscas.filter(b => b.da[m] && nivel(l) >= b.nivel);
  return { l, m, b: abertas.find(b => b.da[m] >= f[m]) || abertas.sort((a, b) => b.da[m] - a.da[m])[0] };
}

// ---------- a cena ----------
const arrastaChao = {
  pega() { nat.puxa = true; if (nat.lugar) fechaMenu(); },
  arrasta(_x, _y, dx) { nat.x -= dx / kB(); nat.vel = -dx * 60 / kB(); },
  solta() { nat.puxa = false; },
};
cenas.natureza = {
  entra() { for (const m in bolsa) bolsaVista[m] = quanto(m); nat.lugar = null; nat.x = nat.abreAo ? LUGARES[nat.abreAo].x : 500; encaixaCamera(); },
  chega() { if (nat.abreAo) { abreMenu(nat.abreAo); nat.abreAo = null; } },
  passa(dt) {
    const a = alvoCamera(), r = 6.5;
    if (nat.puxa) nat.x = prende(nat.x, 100 / kB(), 1024 - 100 / kB());
    else {
      if (!nat.lugar && Math.abs(nat.vel) > 4) { nat.x += nat.vel * dt; nat.vel = segue(nat.vel, 0, 5, dt); a.x = prende(nat.x, 180 / kB(), 1024 - 180 / kB()); }
      nat.x = segue(nat.x, a.x, r, dt);
    }
    nat.z = segue(nat.z, a.z, r, dt); nat.f = segue(nat.f, a.f, r, dt); nat.y = segue(nat.y, a.y, r, dt);
    nat.q = segue(nat.q, nat.lugar ? 1 : 0, 9, dt);
    if (!nat.puxaCartao) nat.rola = segue(nat.rola, nat.pag, 13, dt);
    for (const k in nat.treme) nat.treme[k] = segue(nat.treme[k], 0, 6, dt);
    for (const k in nat.chegou) nat.chegou[k] = segue(nat.chegou[k], 0, 7, dt);
    if (nat.fala) { nat.fala.t += dt; if (nat.fala.t > nat.fala.dura + 0.2) nat.fala = null; }
  },
  pinta(ui) {
    const k = kB() * nat.z, i = IMG.bosque, o = naTela(0, 0);
    g.fillStyle = "#5f8f2c"; g.fillRect(0, 0, LARG, ALT);
    g.drawImage(i, o.x, o.y, 1024 * k, 1536 * k);
    // a folhagem continua, espelhada, por trás da régua
    g.save(); g.translate(0, o.y + 3072 * k); g.scale(1, -1); g.drawImage(i, 0, 1356, 1024, 180, o.x, 1356 * k, 1024 * k, 180 * k + 0.5); g.restore();
    luzes(k);
    zona("chao", 0, 0, LARG, ALT, () => { if (nat.lugar) fechaMenu(); }, arrastaChao);
    const ordem = COISAS.map(([n, x, y, h, jeito], j) => ({ y, pinta: () => {
      const p = naTela(x, y), im = IMG[n], w = h * im.width / im.height * k;
      sombraChao(p.x, p.y - 5 * k, w * 0.84, h * k * 0.17, 0.2);
      const golpe = castores.find(c => c.golpe && c.busca && Math.hypot(c.busca.x - x, c.busca.y - y) < 60), t = golpe ? prende(1 - (T - golpe.golpe) / 0.2, 0, 1) : 0;
      pe(n, p.x + Math.sin(T * 50) * t * 2, p.y, h * k, { gira: jeito && !calmo ? Math.sin(T * (jeito === 1 ? 0.8 : 1.5) + j) * (jeito === 1 ? 0.007 : 0.035) : 0 });
    } }));
    for (const c of castores) ordem.push({ y: c.y + (nat.lugar === c.lugar && (c.faz === "espera" || c.faz === "pronto") ? 2000 : 2), pinta: () => castor(c, k) });
    ordem.sort((a, b) => a.y - b.y).forEach(q => q.pinta());
    // os três lugares: tocar em qualquer parte abre o menu dele
    if (!nat.lugar) for (const [l, L] of Object.entries(LUGARES)) marcaLugar(l, L, k, ui);
    else for (const c of castores) if (c.lugar === nat.lugar) zonaCastor(c, k);
    if (ui <= 0.001) return;
    const menu = nat.q > 0.01 ? nat.ultimo : null;
    alto(ui, menu);
    if (menu) menuBusca(menu, nat.q * ui);
    if (nat.q < 0.99) { g.save(); g.translate(0, Math.max(1 - ui, nat.q) * 110); abas("mapa"); g.restore(); }
    if (nat.fala && nat.fala.t > 0 && nat.lugar) falaCastor(k);
  },
  guia() {
    if (voos.length) return null;
    const pronto = castores.find(c => c.faz === "pronto" && (!nat.lugar || nat.lugar === c.lugar));
    if (pronto && !pronto.andando) { const p = naTela(pronto.x, pronto.y - 80); return p; }
    const m = melhorBusca();
    if (!m) return Object.keys(precisa()).length ? null : { x: 304, y: topoFaixa + 28 };
    if (!nat.lugar) { const L = LUGARES[m.l], p = naTela(L.x, L.y - 60); return p.x > 20 && p.x < 340 ? p : null; }
    if (nat.lugar !== m.l || !m.b || !livres(m.l).length || time(m.l).some(c => c.busca === m.b)) return null;
    const i = LUGARES[m.l].buscas.indexOf(m.b), c = posBusca(m.l, i);
    return nat.q > 0.95 && Math.floor(i / 4) === nat.pag ? { x: c.x + c.w / 2, y: c.y + c.h - 18 } : null;
  },
};

function luzes(k) {
  if (calmo) return;
  [[36, 470], [58, 560], [30, 640], [60, 1130], [100, 1210], [170, 1330], [210, 1420], [150, 1280]].forEach(([x, y], i) => {
    const a = Math.sin(T * 1.8 + i * 2.3);
    if (a <= 0) return;
    const p = naTela(x + Math.sin(T * 0.9 + i) * 8, y);
    g.globalAlpha = a * 0.75; cabe("brilho", p.x, p.y, 15 + a * 5); g.globalAlpha = 1;
  });
  for (let i = 0; i < 5; i++) {
    const c = (T * 0.055 + i * 0.21) % 1, p = naTela(140 + i * 190 + Math.sin(T * 0.9 + i * 2) * 60, 120 + c * 1250);
    g.globalAlpha = Math.min(1, Math.sin(c * Math.PI) * 2) * 0.9;
    desenha(IMG[i % 2 ? "folha2" : "folha1"], p.x, p.y, i % 2 ? 9 : 14, i % 2 ? 15 : 10, 0.5, 0.5, { gira: Math.sin(T * 1.6 + i) * 1.1 });
    g.globalAlpha = 1;
  }
}
function marcaLugar(l, L, k, ui) {
  const p = naTela(L.x, L.y), t = naTela(L.x, L.topo), id = "lugar_" + l, e = ui * afunda(id), pronto = time(l).find(c => c.faz === "pronto"), indo = time(l).find(c => c.busca && c.faz !== "pronto"), m = melhorBusca();
  if (e > 0.01) {
    const s = L.nome, w = mede(s, 15, 600) + 26;
    g.save(); g.translate(prende(p.x, w / 2 + 8, LARG - w / 2 - 8), p.y + 34 * k / 0.474); g.scale(e, e);
    quadro(-w / 2, -13, w, 26, 13, m && m.l === l ? "#ffe07a" : "#fff7e8", "#6a3214", 2.4, true); texto(s, 0, 1, 15, { cor: "#5a2c12" }); g.restore();
    const by = t.y + 4 - (calmo ? 0 : Math.abs(Math.sin(T * 2.8 + L.x)) * 5);
    if (pronto) balao(p.x, by - 40, 56, 46, p.x, { s: e, dentro: (x, y, w2, h) => cabe("i_" + Object.keys(pronto.busca.da)[0], x + w2 / 2, y + h / 2, 34) });
    else if (indo) relogio(p.x, by, tempoTexto(indo.busca.seg * (1 - (indo.faz === "busca" ? prende(indo.t / indo.dur, 0, 1) : indo.faz === "traz" ? 1 : 0))), { px: 13, s: e });
  }
  const w = L.larg * k;
  zona(id, p.x - w / 2, t.y, w, p.y + 50 * k / 0.474 - t.y, () => abreMenu(l), arrastaChao);
}

// ---------- castor ----------
function castor(c, k) {
  const h = 190 * k, p = naTela(c.x, c.y);
  let img = "c_parado", o = { vira: c.vira }, alto = 0;
  if (c.faz === "dorme") {
    sombraChao(p.x, p.y - 2, 150 * k, 34 * k, 0.24);
    const r = Math.sin(T * 1.7 + c.fase) * 0.02;
    pe("c_dorme", p.x, p.y, 116 * k, { sx: 1 - r * 0.5, sy: 1 + r });
    for (let i = 0; i < 3; i++) { const q = (T * 0.4 + i / 3) % 1; g.globalAlpha = Math.sin(q * Math.PI); texto("z", p.x - 26 * k - q * 12, p.y - 100 * k - q * 26, 11 + q * 7, { cor: "#fff", contorno: "#4a5a1e", grosso: 3 }); g.globalAlpha = 1; }
    return;
  }
  const corre = c.faz === "vai" || c.faz === "traz" || c.andando;
  if (c.faz === "acorda") { img = "c_festa"; alto = Math.abs(Math.sin(c.t * 7)) * 16; }
  else if (corre) { img = c.faz === "traz" || c.faz === "pronto" ? "c_leva" : "c_corre"; alto = calmo ? 0 : Math.abs(Math.sin(T * 10.5)) * 13; o.gira = (c.vira ? -1 : 1) * Math.sin(T * 10.5) * 0.05; }
  else if (c.faz === "busca") {
    const b = c.busca, corta = b.jeito === "corta" || b.jeito === "pedra", ciclo = corta ? 0.62 : 0.8, f = (c.t / ciclo) % 1, n = Math.floor(c.t / ciclo);
    const antes = corta ? 0.58 : 0.5;
    if (corta) { img = f < antes ? "c_ergue" : "c_bate"; o.sy = f < antes ? 1 + 0.03 * suave(f / antes) : 1 - 0.05 * Math.sin((f - antes) / (1 - antes) * Math.PI); o.sx = 2 - o.sy; }
    else { img = f < 0.5 ? "c_bate" : "c_festa"; if (f < 0.5) o.sy = 1 - 0.09 * Math.sin(f * 2 * Math.PI); else alto = Math.sin((f - 0.5) * 2 * Math.PI) * 7; }
    if (n !== c.bateu && f >= antes + 0.02) {
      c.bateu = n; c.golpe = T;
      if (cena === "natureza" && !viagem) {
        const q = naTela(b.x + b.lado * b.longe * 0.42, b.y - 70), lado = b.lado < 0 ? -2.1 : -1.0;
        solta(q.x, q.y, 5, b.jeito === "corta" ? { angulo: lado, abre: 0.8, forca: 150, peso: 420, lado: 7 } : b.jeito === "pedra" ? { angulo: lado, abre: 0.8, forca: 150, peso: 420, lado: 6, cores: ["#b9b4ae", "#8d8883", "#d8d4ce"] }
          : b.jeito === "agua" ? { angulo: -1.57, abre: 0.9, forca: 130, peso: 420, tipo: "po", cores: ["#d9f3ff", "#9fdcf7"], lado: 4 } : { angulo: -1.57, abre: 0.9, forca: 120, tipo: "folha", lado: 5 });
      }
    }
  } else if (c.faz === "pronto") { img = "c_leva"; alto = calmo ? 0 : Math.abs(Math.sin(c.t * 5)) * 7; raios(p.x, p.y - 84 * k, 110 * k); }
  else if (nat.lugar === c.lugar && nat.fala && nat.fala.c === c && nat.fala.t > 0) { img = "c_acena"; alto = calmo ? 0 : Math.abs(Math.sin(T * 7)) * 5; }
  const r = calmo ? 0 : Math.sin(T * 2.4 + c.fase) * 0.012, e = IMG[img].height / 308;
  sombraChao(p.x, p.y - 2, (116 - alto * 1.4) * k, 30 * k, 0.28);
  pe(img, p.x, p.y - alto * k / 0.474, h * e, Object.assign({ sx: 1 - r * 0.5, sy: 1 + r }, o));
  // o que ele trouxe, bem à vista nos braços
  if (c.faz === "traz" || c.faz === "pronto") {
    const lista = Object.entries(c.busca.da), y = p.y - 92 * k - alto * k / 0.474;
    lista.forEach(([m, n], i) => { const x = p.x + (c.vira ? -1 : 1) * 18 * k + (i - (lista.length - 1) / 2) * 56 * k; for (let q = Math.min(3, n) - 1; q >= 0; q--) cabe("i_" + m, x + (q % 2 ? 7 : -7) * k * (q ? 1 : 0), y - q * 24 * k, 72 * k); });
    if (c.faz === "pronto" && !c.andando) lista.forEach(([, n], i) => selo(p.x + (i - (lista.length - 1) / 2) * 34 + 20, p.y - 176 * k, "×" + n, COR.verde));
  }
}
function zonaCastor(c, k) {
  if (c.faz === "dorme") return;
  const p = naTela(c.x, c.y);
  zona("castor_" + c.lugar + c.nivel, p.x - 62 * k, p.y - 190 * k, 124 * k, 196 * k, () => { if (c.faz === "pronto") recebe(c); else if (c.faz === "espera") nat.fala = { s: "O que eu busco?", t: 0, dura: 1.8, c }; });
}
function falaCastor(k) {
  const f = nat.fala, p = naTela(f.c.x, f.c.y - 205), w = mede(f.s, 15, 600) + 28;
  balao(p.x + 26, p.y - 30, w, 34, p.x, { s: pula(f.t / 0.24) * (1 - prende((f.t - f.dura) / 0.18, 0, 1)), dentro: (x, y, bw, bh) => texto(f.s, x + bw / 2, y + bh / 2 + 1, 15) });
}

// ---------- o menu do lugar ----------
function posBusca(l, i) {
  const m = medidasMenu(l), n = Math.min(4, LUGARES[l].buscas.length), vao = 7, w = Math.min(104, (LARG - 34 - (n - 1) * vao) / n), total = n * w + (n - 1) * vao;
  return { x: 180 - total / 2 + (i % 4) * (w + vao) + (Math.floor(i / 4) - nat.rola) * LARG, y: m.caixaY + 14, w, h: m.carta };
}
const puxaCartoes = {
  pega() { nat.puxaCartao = true; },
  arrasta(_x, _y, dx) { const n = medidasMenu(nat.ultimo).paginas; nat.rola -= dx / LARG * (nat.rola < 0 || nat.rola > n - 1 ? 0.35 : 1); },
  solta() { nat.puxaCartao = false; const n = medidasMenu(nat.ultimo).paginas, d = nat.rola - nat.pag; nat.pag = prende(nat.pag + (Math.abs(d) > 0.12 ? Math.sign(d) : 0), 0, n - 1); },
};
function menuBusca(l, q) {
  const L = LUGARES[l], m = medidasMenu(l), desce = (1 - q) * (m.h + 160);
  g.save(); g.translate(0, desce);
  // a fila dos castores: quantos estão livres, quem está ocupado e com o quê
  const eq = time(l), livre = livres(l).length, y = m.filaY;
  quadro(8, y, LARG - 16, 59, 15, "#4a2a1c", "#2c1409", 3);
  cabe("c_cara", 39, y + 20, 34);
  texto(livre === 1 ? "1 livre" : livre + " livres", 39, y + 47, 13.5, { cor: livre ? "#ffe07a" : "#ffb39e" });
  const vagas = eq.length, w = Math.min(130, (LARG - 16 - 74 - (vagas - 1) * 7) / vagas), tremeX = Math.sin(T * 50) * (nat.treme.fila || 0) * 4;
  eq.forEach((c, i) => vaga(c, i, 78 + i * (w + 7) + tremeX, y + 4, w, 51));
  // a caixa com o que dá para buscar
  g.drawImage(IMG.caixa, 1, m.caixaY, LARG - 2, m.h + 8);
  zona("caixaBusca", 0, m.caixaY, LARG, m.h, () => {}, m.paginas > 1 ? puxaCartoes : null);
  g.save(); caixa(10, m.caixaY + 5, LARG - 20, m.h - 2, 12); g.clip();
  const alvo = melhorBusca();
  L.buscas.forEach((b, i) => { const p = posBusca(l, i); if (p.x > -p.w && p.x < LARG) cartaBusca(l, b, i, p, alvo && alvo.b === b, livre); });
  g.restore();
  bolinhas(m.paginas, nat.rola, m.caixaY + m.h - 9, i => { nat.pag = i; }, puxaCartoes);
  regua();
  itensRegua(Object.entries(LUGARES).map(([n, q2]) => ({ id: n, nome: q2.nome, img: q2.img, aceso: n === l, toca: () => abreMenu(n), selo: n !== l && time(n).filter(c => c.faz === "pronto").length || null }))
    .concat({ id: "sair", nome: "Sair", img: "sair", toca: fechaMenu }));
  g.restore();
  if (q < 0.9) zonas = zonas.filter(z => !/^(vaga|busca|regua_|pag|caixaBusca)/.test(z.id));
}
function vaga(c, i, x, y, w, h) {
  const id = "vaga" + i, e = afunda(id), meio = x + w / 2;
  g.save(); g.translate(meio, y + h / 2); g.scale(e, e); g.translate(-meio, -y - h / 2);
  if (c.faz === "dorme") {
    quadro(x, y, w, h, 12, "rgba(20,6,0,.28)", "rgba(255,238,205,.3)", 1.8);
    cabe("c_dorme", x + w * 0.3, y + 23, 44, { alfa: 0.75 }); cadeado(x + w * 0.72, y + 19, 27, { treme: nat.treme[id] });
    barrinha(x + 10, y + h - 13, w - 20, 9, LUGARES[c.lugar].xp / NIVEIS[c.nivel - 1]);
    zona(id, x, y, w, h, () => { nat.treme[id] = 1; avisa("Mais buscas acordam este castor"); });
  } else if (c.faz === "pronto") {
    quadro(x, y, w, h, 12, "#ffe07a", "#b87809", 2.4);
    const l = Object.entries(c.busca.da);
    l.forEach(([m, n], j) => { const cx = meio + (j - (l.length - 1) / 2) * 44; cabe("i_" + m, cx - 8, y + 17, 28); texto("×" + n, cx + 14, y + 19, 14, { cor: "#5a2c12" }); });
    texto("Pegar", meio, y + 40, 15, { cor: "#5a2c12" });
    zona(id, x, y, w, h, () => recebe(c));
  } else if (c.busca) {
    quadro(x, y, w, h, 12, "#fff7e8", "#6a3214", 2);
    const l = Object.keys(c.busca.da), f = c.faz === "busca" ? prende(c.t / c.dur, 0, 1) : c.faz === "traz" ? 1 : 0;
    cabe("c_cara", x + 21, y + 21, 28); l.forEach((m, j) => cabe("i_" + m, x + 48 + j * 20, y + 21, 26));
    texto(c.faz === "traz" ? "Trazendo" : tempoTexto(c.busca.seg * (1 - f)), x + w - 32 + (w < 110 ? 6 : 0), y + 21, c.faz === "traz" ? 11 : 14, { cor: "#5a2c12" });
    barrinha(x + 10, y + h - 14, w - 20, 9, f);
    zona(id, x, y, w, h, () => {});
  } else {
    g.save(); caixa(x, y, w, h, 12); g.fillStyle = "rgba(255,238,205,.12)"; g.fill(); g.setLineDash([6, 5]); g.lineWidth = 2; g.strokeStyle = "rgba(255,238,205,.6)"; g.stroke(); g.restore();
    pe("c_parado", x + w * 0.3, y + h - 4, 43); texto("Livre", x + w * 0.68, y + h / 2 + 1, 15, { cor: "#c9f29b" });
    zona(id, x, y, w, h, () => { nat.fala = { s: "O que eu busco?", t: 0, dura: 1.8, c }; });
  }
  g.restore();
}
function cartaBusca(l, b, i, p, pedida, livre) {
  const id = "busca" + i, aberto = nivel(l) >= b.nivel, e = pula(prende((T - nat.nasceu - 0.12 - (i % 4) * 0.04) / 0.3, 0, 1)) * afunda(id), w = p.w, h = p.h;
  g.save(); g.translate(p.x + w / 2 + Math.sin(T * 48) * (nat.treme[id] || 0) * 4, p.y + h / 2); g.scale(e, e); g.translate(-w / 2, -h / 2);
  cartao(w, h, { ouro: pedida, brilha: pedida });
  const da = Object.entries(b.da), n = da.length, topo = h - 80;
  da.forEach(([m, q], j) => {
    const cx = w / 2 + (j - (n - 1) / 2) * (w * 0.46), lado = n > 1 ? Math.min(34, w * 0.42) : Math.min(46, topo);
    cabe((aberto ? "i_" : "p_") + m, cx, topo * 0.46 + 3, lado, { alfa: aberto ? 1 : 0.6 });
    if (!aberto) return;
    const s = "×" + q, sw = mede(s, 13.5, 600) + 10; quadro(cx + lado * 0.32 - sw / 2 + 3, topo * 0.46 + lado * 0.22, sw, 18, 9, "#6a3214", "#fff3dc", 1.4); texto(s, cx + lado * 0.32 + 3, topo * 0.46 + lado * 0.22 + 9.8, 13.5, { cor: "#fff" });
  });
  if (b.da.hardwood) paragrafo("Madeira dura", w / 2, h - 67, w - 8, 12.5, { cor: "#5a2c12", alto: 12.5 });
  else if (n > 1) paragrafo(CURTO[da[0][0]] + " e " + CURTO[da[1][0]].toLowerCase(), w / 2, h - 67, Math.min(w - 8, 66), 12.5, { cor: "#5a2c12", alto: 12.5 });
  else texto(CURTO[da[0][0]], w / 2, h - 66, 14, { cor: "#5a2c12" });
  if (!aberto) {
    cadeado(w / 2, topo * 0.46 + 2, 32, { treme: nat.treme[id] });
    texto("Nível " + b.nivel, w / 2, h - 46, 13.5, { cor: "#8a4f24" }); barrinha(9, h - 32, w - 18, 11, LUGARES[l].xp / NIVEIS[b.nivel - 1]);
    zona(id, p.x, p.y, w, h, () => { nat.treme[id] = 1; }, medidasMenu(l).paginas > 1 ? puxaCartoes : null);
  } else {
    tempoSolto(w / 2, h - 47, tempoTexto(b.seg, true), 13);
    if (livre) botaoMini(6, h - 36, w - 12, 30, "Buscar"); else { quadro(7, h - 35, w - 14, 27, 10, "#e9d6b6", "#b9966a", 1.6); texto("Espere", w / 2, h - 21, 13.5, { cor: "#6b4526" }); }
    zona(id, p.x, p.y, w, h, () => manda(l, b), medidasMenu(l).paginas > 1 ? puxaCartoes : null);
  }
  g.restore();
}
function botaoMini(x, y, w, h, s) {
  nove("b_verde", x, y, w, h); let px = 15; while (px > 11 && mede(s, px, 600) > w - 12) px -= 0.5;
  texto(s, x + w / 2, y + h * 0.47, px, { cor: "#fff", contorno: "#1c6a26", grosso: 3 });
}
function barrinha(x, y, w, h, f) {
  pilula(x, y, w, h, "#e4cda3", "#a8743d", 1.4);
  g.save(); caixa(x + 1.4, y + 1.4, w - 2.8, h - 2.8, h / 2); g.clip();
  const c = g.createLinearGradient(0, y, 0, y + h); c.addColorStop(0, "#ffd95e"); c.addColorStop(1, "#f0a51e");
  g.fillStyle = c; g.fillRect(x, y, Math.max(h, w * prende(f, 0, 1)), h); g.restore();
}


// ---------- o que fica no alto ----------
// a faixa do alto: quem fala, uma frase e um botão
function faixa(o) {
  const y = topoFaixa, h = 54, ouro = o.ouro;
  g.save(); g.translate(0, -(1 - o.ui) * 170);
  g.save(); g.shadowColor = "rgba(60,30,8,.35)"; g.shadowBlur = 7 * ESC; g.shadowOffsetY = 2 * ESC;
  const c = g.createLinearGradient(0, y, 0, y + h);
  c.addColorStop(0, ouro ? "#ffe99a" : "#fffaf0"); c.addColorStop(1, ouro ? "#ffc94a" : "#fbe9c9");
  caixa(10, y, LARG - 20, h, 17); g.fillStyle = c; g.fill(); g.restore();
  g.lineWidth = 2.4; g.strokeStyle = ouro ? "#b87809" : "#7a4b22"; caixa(10, y, LARG - 20, h, 17); g.stroke();
  g.save(); g.beginPath(); g.rect(10, y - 40, 74, h + 38); g.clip();
  const q = calmo ? 0 : Math.sin(T * 2.2) * 0.8;
  const busto = { r_vovo: "vovo", r_nina: "nina" }[o.rosto], b = IMG[busto];
  if (b) { const w = 78; g.drawImage(b, 46 - w / 2 - 1, y - 27 - q, w, w * b.height / b.width); }
  else pe(o.rosto, 46, y + h - 1, 74 + q);
  g.restore();
  const l = mede(o.nome, 11.5, 600) + 14;
  pilula(46 - l / 2, y + h - 9, l, 17, "#6b3f20", "#fff1d2", 1.4); texto(o.nome, 46, y + h, 11.5, { cor: "#fff" });
  const direita = o.botao ? 96 : 16, larg = LARG - 20 - 78 - direita;
  if (o.icone) {
    const w = mede(o.frase, 17, 600), tot = w + 36, x0 = 84 + (larg - tot) / 2;
    texto(o.frase, x0 + w / 2, y + h / 2, 17); cabe(o.icone, x0 + w + 20, y + h / 2, 32);
  } else paragrafo(o.frase, 84 + larg / 2, y + h / 2 + 1, larg, 16.5, { maximo: 2 });
  if (o.botao) botao("faixa", LARG - 100, y + 8, 80, 38, o.botao, ouro ? "verde" : "laranja", o.toca, { px: 18, s: 1 + (calmo || !ouro ? 0 : 0.03 * Math.sin(T * 5)) });
  g.restore();
}
// a plaquinha de seta que volta, a mesma do galinheiro
function placaVolta(ui, s, toca) {
  const e = afunda("voltar");
  g.save(); g.translate(-(1 - ui) * 160, 0); g.translate(60, 170); g.scale(e, e); g.translate(-60, -170);
  g.drawImage(IMG.placa_volta, 6, 148, 104, 49.3); texto(s, 77, 173, 14.5, { cor: "#5a2c12" }); g.restore();
  zona("voltar", 4, 146, 108, 54, toca);
}
function alto(ui, menu) {
  const f = precisa(), m = Object.keys(f)[0], pega = m && lugarDe(m);
  cabecalho(ui);
  if (!m) faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: "Já dá para fazer!", botao: "Ir", ouro: true, toca: voltaParaBancada });
  else if (pega) faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: (f[m] === 1 ? "Falta 1 " + NOME[m] : "Faltam " + f[m] + " " + (NOMES[m] || NOME[m])), icone: "i_" + m, botao: nat.lugar ? null : "Ir", toca: () => abreMenu(lugarDe(m)) });
  else faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: "O que vamos buscar?" });
  placaVolta(ui * (1 - nat.q), "Sítio", () => { viaja("natureza", "sitio"); });
  // o que você já tem: é para cá que as coisas voam
  if (menu) mostrados().forEach(q => {
    const p = posTem(q), pulo = nat.chegou[q] || 0, s = String(bolsaVista[q] ?? quanto(q));
    g.save(); g.translate(p.x, p.y - (1 - nat.q) * 40); g.globalAlpha *= nat.q; g.scale(1 + pulo * 0.2, 1 + pulo * 0.2);
    quadro(-27, -13, 54, 26, 13, "#fff7e8", "#6a3214", 2.2, true); cabe("i_" + q, -12, 0, 24); texto(s, 11, 1, 15, { cor: "#5a2c12" }); g.restore();
  });
}
function cabecalho(ui) {
  g.save(); g.translate(0, -(1 - ui) * 90);
  centro("engrenagem", 132, 30, 32 * afunda("engrenagem")); zona("engrenagem", 112, 8, 40, 44, () => {});
  moedas(200, 30, Math.round(dinheiroVisto), { pulo: puloMoeda });
  g.restore();
}
function abas(qual) {
  regua();
  [["tiro", "Tiro"], ["mapa", "Mapa"], ["missoes", "Missões"], ["mochila", "Mochila"]].forEach(([n, nome], i) => {
    const on = n === qual, x = 51 + i * 86, y = ALT - REGUA + (on ? 23 : 31), id = "aba_" + n, e = afunda(id) * (on ? 1.08 : 1);
    g.save(); g.translate(x, y); g.scale(e, e); g.drawImage(IMG.soquete, -26, -26, 52, 52); cabe("aba_" + n, 0, 0, 33); g.restore();
    const w = 60; g.drawImage(IMG.rotulo, x - w / 2, ALT - 27 - (on ? 4 : 0), w, 23); texto(nome, x, ALT - 15 - (on ? 4 : 0), 13, { cor: "#5a2c12" });
    zona(id, x - 43, ALT - REGUA, 86, REGUA, () => { if (n !== "mapa") avisa("No protótipo só o Mapa abre"); });
  });
}
