// O Bosque: os castores buscam, a pessoa passa o dedo e pega.
// Posições em pixels da imagem do cenário (1024 por 1536), sempre no pé da coisa.
"use strict";

const NIVEIS = [0, 24, 120, 360];
const mata = { cam: 50, vel: 0, alvo: null, puxa: false, xp: 12, xpVisto: 12, balao: null, treme: {}, cesto: 0, lista: 0, voltaPara: "oficina", subiu: 0 };
const cestoVisto = { wood: 0, stone: 0, hardwood: 0 };

const BUSCA = {
  carvalho: { nome: "Carvalho velho", x: 742, y: 650, h: 350, da: { wood: 8, hardwood: 3 }, seg: 3600, xp: 35, nivel: 3, lado: -1, longe: 128, jeito: "corta" },
  riacho: { nome: "Riacho", x: 168, y: 706, h: 212, vira: true, da: { stone: 2 }, seg: 120, xp: 2, nivel: 1, lado: 1, longe: 172, jeito: "cata" },
  galhos: { nome: "Galhos caídos", x: 325, y: 985, h: 172, da: { wood: 2 }, seg: 120, xp: 2, nivel: 1, lado: 1, longe: 158, jeito: "cata" },
  tronco: { nome: "Tronco", x: 706, y: 945, h: 190, da: { wood: 8 }, seg: 900, xp: 12, nivel: 1, lado: -1, longe: 172, jeito: "corta" },
};
const TOCA = { x: 610, y: 1262, h: 222 };
const castores = [
  { nome: "Tico", nivel: 1, casa: { x: 412, y: 1276 }, x: 412, y: 1276, faz: "espera", t: 0, vira: false, fase: 0 },
  { nome: "Teca", nivel: 2, casa: { x: 812, y: 1284 }, x: 812, y: 1284, faz: "dorme", t: 0, vira: true, fase: 1.7 },
];
const nivelDe = xp => NIVEIS.filter(n => xp >= n).length;
const nivel = () => nivelDe(mata.xp);

const kB = () => Math.max(LARG / 1024, (ALT - 52) / 1536);
const fimB = () => 1024 * kB() - LARG;
const naTela = (x, y) => ({ x: x * kB() - mata.cam, y: y * kB() });
const topoFaixa = 88;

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

// ---------- mandar, trabalhar, recolher ----------
const daVez = () => castores.find(c => c.faz === "espera");
const quemEsta = onde => castores.find(c => c.onde === onde);
function manda(onde, castor) {
  const b = BUSCA[onde], c = castor || daVez();
  if (!c || nivel() < b.nivel || quemEsta(onde)) return false;
  c.onde = onde; c.faz = "vai"; c.para = { x: b.x + b.lado * b.longe, y: b.y + 14 }; c.t = 0;
  mata.balao = null; mata.alvo = camera(b.x); mata.vel = 0;
  return true;
}
function passaCastores(dt) {
  for (const c of castores) {
    c.t += dt;
    if (c.faz === "vai" || c.faz === "volta") {
      const alvo = c.faz === "vai" ? c.para : c.casa, dx = alvo.x - c.x, dy = alvo.y - c.y, d = Math.hypot(dx, dy), v = 430 * dt;
      if (Math.abs(dx) > 6) c.vira = dx < 0;
      if (d <= v) {
        c.x = alvo.x; c.y = alvo.y; c.t = 0;
        if (c.faz === "vai") {
          const b = BUSCA[c.onde];
          c.faz = "busca"; c.vira = b.lado > 0; c.dur = tempoRapido(b.seg); c.seg = b.seg; c.bateu = 0;
          c.coisas = [];
          for (const [m, n] of Object.entries(b.da)) for (let i = 0; i < n; i++) c.coisas.push({ m });
        } else { c.faz = "espera"; c.vira = false; }
      } else { c.x += dx / d * v; c.y += dy / d * v; }
    } else if (c.faz === "busca") {
      const f = c.t / c.dur, n = c.coisas.length;
      c.coisas.forEach((k, i) => { if (!k.saiu && f >= (i + 0.7) / (n + 0.2)) k.saiu = T; });
      if (f >= 1) { c.faz = "pronto"; c.t = 0; c.coisas.forEach(k => { k.saiu = k.saiu || T; }); if (cena === "bosque" && !viagem) { const p = monte(c.onde, 0, 1); solta(p.x, p.y - 10, 10, { tipo: "estrela", forca: 130, lado: 6 }); } }
    } else if (c.faz === "dorme" && nivel() >= c.nivel) { c.faz = "acorda"; c.t = 0; }
    else if (c.faz === "acorda" && c.t > 1.6) c.faz = "espera";
  }
}
// onde cada coisa fica no monte ao pé do lugar
function monte(onde, i, n) {
  const b = BUSCA[onde], k = kB();
  const filas = n <= 3 ? [n] : n <= 8 ? [4, 3, 1] : [5, 4, 2];
  let fila = 0, resto = i;
  while (fila < filas.length - 1 && resto >= filas[fila]) { resto -= filas[fila]; fila++; }
  const naFila = Math.min(filas[fila], n - (i - resto));
  const p = naTela(b.x - b.lado * 6, b.y + 54), passo = 27;
  return { x: p.x + (resto - (naFila - 1) / 2) * passo * (k / 0.474), y: p.y - fila * 15 * (k / 0.474), lado: 38 * (k / 0.474) };
}
function pegaMonte(c) {
  if (c.faz !== "pronto") return;
  const b = BUSCA[c.onde], n = c.coisas.length;
  c.coisas.forEach((k, i) => {
    const p = monte(c.onde, i, n);
    guarda(k.m, 1);
    voa({ img: "i_" + k.m, de: { x: p.x, y: p.y }, para: posCesto, lado0: p.lado, lado1: 24, arco: 74, dura: 0.55, espera: i * 0.055, parado: true, gira: i % 2 ? 1.2 : -1.2,
      chega: () => { mata.cesto = 1; cestoVisto[k.m] = (cestoVisto[k.m] || 0) + 1; } });
  });
  const p = monte(c.onde, 0, n), antes = nivel();
  for (let i = 0; i < Math.min(5, b.xp); i++) voa({ img: "estrela", de: { x: p.x, y: p.y - 26 }, para: { x: 264, y: 30 }, lado0: 20, lado1: 14, arco: 40, dura: 0.6, espera: 0.15 + i * 0.07, chega: () => { mata.xpVisto = Math.min(mata.xp, mata.xpVisto + Math.ceil(b.xp / 5)); } });
  mata.xp += b.xp;
  if (nivel() > antes) { mata.subiu = T + 0.7; setTimeoutJogo(0.9, () => { avisa(nivel() === 2 ? "Nível 2: acordou mais um castor!" : "Nível " + nivel() + "!"); const q = naTela(castores[1].casa.x, castores[1].casa.y - 90); solta(q.x, q.y, 14, { tipo: "estrela", forca: 150 }); mata.alvo = camera(castores[1].casa.x - 60); }); }
  c.onde = null; c.coisas = null; c.faz = "volta"; c.t = 0;
}
const camera = x => prende(x * kB() - 180, 0, fimB());
const posCesto = () => ({ x: 312, y: ALT - 126 });

// ---------- a cena ----------
const arrastaChao = {
  desce() { mata.vel = 0; mata.alvo = null; },
  pega() { mata.puxa = true; mata.balao = null; },
  arrasta(_x, _y, dx) { mata.cam -= dx * (mata.cam < 0 || mata.cam > fimB() ? 0.4 : 1); mata.vel = -dx * 60; },
  solta() { mata.puxa = false; },
};
cenas.bosque = {
  entra() { for (const m in cestoVisto) cestoVisto[m] = quanto(m); mata.balao = null; mata.cam = prende(mata.cam, 0, fimB()); },
  passa(dt) {
    mata.xpVisto = segue(mata.xpVisto, Math.min(mata.xp, Math.ceil(mata.xpVisto)), 9, dt);
    if (!voos.some(v => v.img === "estrela")) mata.xpVisto = segue(mata.xpVisto, mata.xp, 5, dt);
    mata.cesto = segue(mata.cesto, 0, 7, dt);
    mata.lista = Math.max(0, mata.lista - dt);
    for (const k in mata.treme) mata.treme[k] = segue(mata.treme[k], 0, 6, dt);
    if (mata.balao) mata.balao.t += dt;
    if (mata.alvo !== null) { mata.cam = segue(mata.cam, mata.alvo, 7, dt); if (Math.abs(mata.cam - mata.alvo) < 0.4) mata.alvo = null; }
    else if (!mata.puxa) {
      mata.cam += mata.vel * dt; mata.vel = segue(mata.vel, 0, 5, dt);
      if (mata.cam < 0) { mata.cam = segue(mata.cam, 0, 12, dt); mata.vel = 0; }
      if (mata.cam > fimB()) { mata.cam = segue(mata.cam, fimB(), 12, dt); mata.vel = 0; }
    } else mata.vel = segue(mata.vel, 0, 9, dt);
  },
  passaDedo(x, y) {
    for (const c of castores) {
      if (c.faz !== "pronto") continue;
      const p = monte(c.onde, 0, 1);
      if (Math.abs(x - p.x) < 62 && Math.abs(y - p.y + 8) < 40) pegaMonte(c);
    }
  },
  pinta(ui) {
    const k = kB(), i = IMG.bosque;
    g.fillStyle = "#7fae35"; g.fillRect(0, 0, LARG, ALT);
    g.drawImage(i, -mata.cam, 0, 1024 * k, 1536 * k);
    // a folhagem continua, espelhada, por trás da barra
    g.save(); g.translate(0, 3072 * k); g.scale(1, -1); g.drawImage(i, 0, 1536 - 180, 1024, 180, -mata.cam, (1536 - 180) * k, 1024 * k, 180 * k + 0.5); g.restore();
    luzes(k);
    zona("chao", 0, 0, LARG, ALT, () => { mata.balao = null; }, arrastaChao);
    const ordem = Object.keys(BUSCA).map(n => ({ y: BUSCA[n].y, pinta: () => lugarB(n, k) }));
    ordem.push({ y: TOCA.y, pinta: () => { const p = naTela(TOCA.x, TOCA.y); sombraChao(p.x, p.y - 8 * k, 300 * k, 62 * k, 0.22); centroPe("toca", p.x, p.y, TOCA.h * k); } });
    for (const c of castores) if (!c.mao) ordem.push({ y: c.y + 2, pinta: () => castor(c, k) });
    ordem.sort((a, b) => a.y - b.y).forEach(o => o.pinta());
    for (const c of castores) if (c.faz === "pronto" || c.faz === "busca") monteB(c, k);
    if (ui <= 0.001) return;
    if (mata.balao) balaoBusca(k);
    for (const c of castores) if (c.mao) castor(c, k);
    controles(ui);
  },
  guia() {
    if (mata.balao || mata.puxa) return null;
    const pronto = castores.find(c => c.faz === "pronto");
    if (pronto) { const p = monte(pronto.onde, 0, 1); return { x: p.x, y: p.y - 8 }; }
    const f = precisa();
    if (!Object.keys(f).length) return mata.voltaPara === "oficina" ? { x: 304, y: topoFaixa + 28 } : null;
    if (!daVez() || castores.some(c => c.onde)) return null;
    const onde = f.wood ? (f.wood > 2 ? "tronco" : "galhos") : f.stone ? "riacho" : null;
    if (!onde) return null;
    const b = BUSCA[onde], p = naTela(b.x, b.y - b.h * 0.45);
    if (p.x < 30 || p.x > 330) mata.alvo = camera(b.x);
    return p;
  },
  guiaBalao() { const b = mata.balao; return b && b.botao ? b.botao : null; },
};
function centroPe(n, x, y, h, o) { pe(n, x, y, h, o); }

function luzes(k) {
  if (calmo) return;
  // brilhos na água e folhas que caem
  const agua = [[36, 470], [58, 560], [30, 640], [60, 1130], [100, 1210], [170, 1330], [210, 1420], [150, 1280]];
  agua.forEach(([x, y], i) => {
    const a = Math.sin(T * 1.8 + i * 2.3);
    if (a <= 0) return;
    const p = naTela(x + Math.sin(T * 0.9 + i) * 8, y);
    g.globalAlpha = a * 0.75; cabe("brilho", p.x, p.y, 15 + a * 5); g.globalAlpha = 1;
  });
  for (let i = 0; i < 5; i++) {
    const c = (T * 0.055 + i * 0.21) % 1, x = 140 + i * 190 + Math.sin(T * 0.9 + i * 2) * 60, y = 120 + c * 1250, p = naTela(x, y);
    g.globalAlpha = Math.min(1, Math.sin(c * Math.PI) * 2) * 0.9;
    desenha(IMG[i % 2 ? "folha2" : "folha1"], p.x, p.y, i % 2 ? 9 : 14, i % 2 ? 15 : 10, 0.5, 0.5, { gira: Math.sin(T * 1.6 + i) * 1.1 });
    g.globalAlpha = 1;
  }
}

function lugarB(n, k) {
  const b = BUSCA[n], p = naTela(b.x, b.y), id = "lugar_" + n, i = IMG[n], c = quemEsta(n), trancado = nivel() < b.nivel;
  const w = b.h * i.width / i.height * k, h = b.h * k, bate = c && c.golpe ? prende(1 - (T - c.golpe) / 0.2, 0, 1) : 0;
  const esc = 2 - afunda(id) + (mata.balao && mata.balao.n === n ? 0.03 : 0);
  const mira = castores.some(q => q.mao && perto(q.mao, n));
  if (n !== "riacho") sombraChao(p.x, p.y - 6 * k, w * 0.86, h * (n === "carvalho" ? 0.14 : 0.2), 0.2);
  const treme = Math.sin(T * 50) * ((mata.treme[n] || 0) * 3 + bate * 2.2);
  pe(n, p.x + treme, p.y, h, { vira: b.vira, sx: esc * (mira ? 1.06 : 1), sy: esc * (mira ? 1.06 : 1) * (1 - bate * 0.02), gira: n === "carvalho" && !calmo ? Math.sin(T * 0.8) * 0.006 : 0 });
  if (trancado) {
    const y = Math.max(p.y - h * 0.42, 184);
    cadeado(p.x, y, 46, { treme: mata.treme[n] });
  }
  zona(id, p.x - w * 0.46, p.y - h * 0.96, w * 0.92, h, () => {
    if (c && c.faz === "pronto") { pegaMonte(c); return; }
    if (c) { mata.treme[n] = 0.5; return; }
    if (trancado) mata.treme[n] = 1;
    mata.balao = mata.balao && mata.balao.n === n ? null : { n, t: 0 };
    mata.alvo = camera(b.x); mata.vel = 0;
  }, arrastaChao);
}
const perto = (m, n) => { const b = BUSCA[n], p = naTela(b.x, b.y - b.h * 0.4), k = kB(); return nivel() >= b.nivel && !quemEsta(n) && Math.hypot(m.x - p.x, m.y - p.y) < 150 * k; };

// ---------- castor ----------
function castor(c, k) {
  const h = 190 * k;
  let p = naTela(c.x, c.y), img = "c_parado", o = { vira: c.vira }, alto = 0;
  if (c.mao) {
    g.save(); g.globalAlpha = 0.25; sombraChao(c.mao.x, c.mao.y + h * 0.62, h * 0.5, h * 0.14, 1); g.restore();
    desenha(IMG.c_corre, c.mao.x, c.mao.y, h * 0.96, h, 0.5, 0.42, { gira: Math.sin(T * 11) * 0.09, vira: c.vira });
    return;
  }
  if (c.faz === "dorme") {
    sombraChao(p.x, p.y - 2, 150 * k, 34 * k, 0.24);
    const r = Math.sin(T * 1.7) * 0.02;
    pe("c_dorme", p.x, p.y, 116 * k, { sx: 1 - r * 0.5, sy: 1 + r });
    for (let i = 0; i < 3; i++) { const q = (T * 0.4 + i / 3) % 1; g.globalAlpha = Math.sin(q * Math.PI); texto("z", p.x - 26 * (k / 0.474) - q * 12, p.y - 100 * k - q * 26, 11 + q * 7, { cor: "#fff", contorno: "#4a5a1e", grosso: 3 }); g.globalAlpha = 1; }
    cadeado(p.x + 52 * k, p.y - 26 * k, 27, { treme: mata.treme.teca });
    zona("teca", p.x - 80 * k, p.y - 130 * k, 170 * k, 150 * k, () => { mata.treme.teca = 1; avisa("Acorda no nível 2"); }, arrastaChao);
    return;
  }
  if (c.faz === "acorda") { img = "c_festa"; alto = Math.abs(Math.sin(c.t * 7)) * 16; }
  else if (c.faz === "vai" || c.faz === "volta") { img = "c_corre"; alto = calmo ? 0 : Math.abs(Math.sin(c.t * 10.5)) * 13; o.gira = (c.vira ? -1 : 1) * Math.sin(c.t * 10.5) * 0.05; }
  else if (c.faz === "busca") {
    const b = BUSCA[c.onde];
    if (b.jeito === "corta") {
      const ciclo = 0.62, f = (c.t / ciclo) % 1, n = Math.floor(c.t / ciclo);
      img = f < 0.58 ? "c_ergue" : "c_bate";
      o.sy = f < 0.58 ? 1 + 0.03 * suave(f / 0.58) : 1 - 0.05 * Math.sin((f - 0.58) / 0.42 * Math.PI); o.sx = 2 - o.sy;
      if (n !== c.bateu && f >= 0.6) { c.bateu = n; c.golpe = T; if (cena === "bosque") { const q = naTela(b.x + b.lado * b.longe * 0.42, b.y - 74); solta(q.x, q.y, 5, { angulo: b.lado < 0 ? -2.2 : -0.9, abre: 0.8, forca: 150, peso: 420, lado: 7 }); } }
    } else {
      const f = (c.t / 0.8) % 1;
      img = f < 0.5 ? "c_bate" : "c_festa"; if (f < 0.5) o.sy = 1 - 0.09 * Math.sin(f * 2 * Math.PI);
      if (f >= 0.5) alto = Math.sin((f - 0.5) * 2 * Math.PI) * 7;
      const n = Math.floor(c.t / 0.8);
      if (n !== c.bateu && f > 0.3) { c.bateu = n; c.golpe = T; if (cena === "bosque") { const q = naTela(b.x + b.lado * b.longe * 0.45, b.y - 40); solta(q.x, q.y, 4, c.onde === "riacho" ? { angulo: -1.57, abre: 0.9, forca: 130, peso: 420, tipo: "po", cores: ["#d9f3ff", "#9fdcf7"], lado: 4 } : { angulo: -1.57, abre: 0.9, forca: 120, tipo: "folha", lado: 5 }); } }
    }
  } else if (c.faz === "pronto") { const q = c.t % 1.6; img = q < 0.9 ? "c_festa" : "c_acena"; alto = q < 0.9 ? Math.abs(Math.sin(q * 7)) * 12 : 0; }
  else if (c.oi && T - c.oi < 1.1) { img = "c_acena"; alto = Math.abs(Math.sin((T - c.oi) * 8)) * 7; }
  const r = calmo ? 0 : Math.sin(T * 2.4 + c.fase) * 0.012;
  const e = IMG[img].height / 308;          // as poses têm tamanhos diferentes; a escala do corpo é a mesma
  sombraChao(p.x, p.y - 2, (116 - alto * 1.4) * k, 30 * k, 0.28);
  pe(img, p.x, p.y - alto * (k / 0.474), h * e, Object.assign({ sx: 1 - r * 0.5, sy: 1 + r }, o));
  if (c.faz === "espera") zona("castor" + c.nivel, p.x - 58 * k, p.y - 190 * k, 116 * k, 196 * k, () => { c.oi = T; diz("Oi! Me leve até uma coisa", 1.6); }, {
    pega(x, y) { c.mao = { x, y }; mata.balao = null; },
    arrasta(x, y, dx) { c.mao = { x, y }; if (Math.abs(dx) > 0.6) c.vira = dx < 0; if (x < 34) mata.cam = prende(mata.cam - 3, 0, fimB()); if (x > 326) mata.cam = prende(mata.cam + 3, 0, fimB()); },
    solta(x, y) {
      const n = Object.keys(BUSCA).find(q => perto(c.mao, q)), kk = kB();
      c.x = (x + mata.cam) / kk; c.y = Math.min(1330, (y + 50) / kk); c.mao = null;
      if (n) manda(n, c); else { c.faz = "volta"; c.t = 0; }
    },
  });
}

// ---------- monte e relógio ----------
function monteB(c, k) {
  const n = c.coisas.length, b = BUSCA[c.onde], boca = naTela(b.x + b.lado * b.longe * 0.3, b.y - 60), pronto = c.faz === "pronto";
  const base = monte(c.onde, 0, 1);
  if (pronto) raios(base.x, base.y - 8, 56);
  const quica = pronto && !calmo ? Math.abs(Math.sin(c.t * 4)) * 5 * (c.t % 2.2 < 1.5 ? 1 : 0) : 0;
  if (c.coisas.some(q => q.saiu)) sombraChao(base.x, base.y + 12, prende(n * 22, 50, 118) * k / 0.474, 17, 0.22);
  c.coisas.forEach((q, i) => {
    if (!q.saiu) return;
    const f = prende((T - q.saiu) / 0.42, 0, 1), p = monte(c.onde, i, n);
    cabe("i_" + q.m, mistura(boca.x, p.x, f), mistura(boca.y, p.y, f) - Math.sin(f * Math.PI) * 46 - quica, p.lado * (0.6 + 0.4 * f), { gira: (1 - f) * 3 * (i % 2 ? 1 : -1) });
  });
  const alto = naTela(b.x, b.y - b.h - 8).y;
  if (!pronto) relogio(naTela(b.x, 0).x, Math.max(alto, topoFaixa + 78), tempoTexto(c.seg * (1 - prende(c.t / c.dur, 0, 1))), { px: 14 });
  else {
    let dx = 58;
    for (const [m, q] of Object.entries(b.da)) { selo(base.x + dx * (k / 0.474), base.y - 26 - quica, "×" + q, m === "wood" ? COR.verde : COR.madeira); dx -= 116; }
    zona("monte" + c.nivel, base.x - 66, base.y - 58, 132, 84, () => pegaMonte(c), arrastaChao);
  }
}

// ---------- balão do lugar ----------
function balaoBusca() {
  const { n, t } = mata.balao, b = BUSCA[n], p = naTela(b.x, b.y - b.h), pp = naTela(b.x, b.y), trancado = nivel() < b.nivel, w = trancado ? 176 : 186, h = trancado ? 78 : 104;
  const embaixo = p.y - h - 14 < topoFaixa + 100, y = embaixo ? pp.y + 14 : p.y - h - 8;
  mata.balao.botao = null;
  balao(p.x, y, w, h, p.x, { s: pula(t / 0.26), embaixo, dentro: (x, y0) => {
    zona("dentroBalao", x, y0, w, h, () => {});
    texto(b.nome, x + w / 2, y0 + 20, 16.5, { cor: COR.madeira });
    if (trancado) {
      cabe("estrela", x + 28, y0 + 50, 38); texto(String(b.nivel), x + 28, y0 + 51.5, 16, { cor: "#6b3a00" });
      barrinha(x + 52, y0 + 43, 108, 14, mata.xpVisto / NIVEIS[b.nivel - 1]);
      return;
    }
    let cx = x + 24;
    for (const [m, q] of Object.entries(b.da)) { cabe("i_" + m, cx + 6, y0 + 45, 30); texto("×" + q, cx + 24, y0 + 46, 16.5, { lado: "left", cor: COR.madeira }); cx += 62; }
    relogio(x + w - 46, y0 + 45, tempoTexto(b.seg, true), { claro: true, px: 13 });
    if (daVez()) { botao("buscar", x + 26, y0 + 61, w - 52, 36, "Buscar", "verde", () => manda(n), {}); mata.balao.botao = { x: x + w / 2, y: y0 + 80 }; }
    else { pilula(x + 16, y0 + 64, w - 32, 30, "#f1e2c6", "#c9a877"); texto("Espere o castor voltar", x + w / 2, y0 + 80, 13.5, { cor: "#6b4526" }); }
  } });
}
function barrinha(x, y, w, h, f) {
  pilula(x, y, w, h, "#e4cda3", "#a8743d", 1.4);
  g.save(); caixa(x + 1.4, y + 1.4, w - 2.8, h - 2.8, h / 2); g.clip();
  const c = g.createLinearGradient(0, y, 0, y + h); c.addColorStop(0, "#ffd95e"); c.addColorStop(1, "#f0a51e");
  g.fillStyle = c; g.fillRect(x, y, Math.max(h, w * prende(f, 0, 1)), h); g.restore();
}

// ---------- o que fica por cima ----------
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
function cabecalho(ui, esquerda) {
  g.save(); g.translate(esquerda ? -26 : 0, -(1 - ui) * 90);
  centro("engrenagem", 132, 30, 32 * afunda("engrenagem")); zona("engrenagem", esquerda ? 86 : 112, 8, 40, 44, () => {});
  moedas(200, 30, Math.round(dinheiroVisto), { pulo: puloMoeda });
  g.restore();
}
function pilulaVolta(ui, s, toca) {
  const w = mede(s, 16, 600) + 44, e = afunda("voltar");
  g.save(); g.translate(-(1 - ui) * 160, 0);
  g.save(); g.translate(10 + w / 2, 170); g.scale(e, e); g.translate(-10 - w / 2, -170);
  g.fillStyle = "rgba(60,30,8,.25)"; caixa(10, 154, w, 36, 16); g.fill();
  pilula(10, 152, w, 36, "#fff8ea", "#7a4b22", 2.2);
  g.strokeStyle = COR.madeira; g.lineWidth = 3; g.lineCap = "round"; g.lineJoin = "round"; g.beginPath(); g.moveTo(31, 163); g.lineTo(24, 170); g.lineTo(31, 177); g.stroke();
  texto(s, 38, 171, 16, { lado: "left", cor: COR.madeira }); g.restore();
  zona("voltar", 6, 148, w + 8, 44, toca);
  g.restore();
}
function controles(ui) {
  const f = precisa(), m = Object.keys(f)[0], indo = mata.voltaPara === "oficina";
  cabecalho(ui, true);
  if (indo) {
    if (!m) faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: "Já dá para fazer!", botao: "Voltar", ouro: true, toca: voltaDoBosque });
    else if (["wood", "stone", "hardwood"].includes(m)) faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: (f[m] === 1 ? "Falta 1 " : "Faltam " + f[m] + " ") + (f[m] === 1 ? NOME[m] : NOMES[m] || NOME[m]), icone: "i_" + m });
    else faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: "Agora falta " + NOME[m], icone: "i_" + m, botao: "Voltar", toca: voltaDoBosque });
  } else faixa({ ui, rosto: "r_vovo", nome: "Vovó", frase: "O que vamos pegar?" });
  pilulaVolta(ui, indo ? "Bancada" : "Sítio", voltaDoBosque);
  // nível do Bosque
  const nv = nivelDe(Math.floor(mata.xpVisto + 0.5)), a = NIVEIS[nv - 1], b = NIVEIS[nv] ?? a;
  g.save(); g.translate(0, -(1 - ui) * 90);
  const pulo = mata.subiu && T > mata.subiu ? prende(1 - (T - mata.subiu) / 0.6, 0, 1) : 0;
  g.save(); g.translate(300, 30); g.scale(1 + pulo * 0.2, 1 + pulo * 0.2); g.translate(-300, -30);
  pilula(262, 19, 88, 22, "#fff8ea", "#c08a48", 1.8);
  cabe("estrela", 263, 29, 32); texto(String(nv), 263, 30.5, 14.5, { cor: "#6b3a00" });
  barrinha(281, 24.5, 63, 11, b > a ? (mata.xpVisto - a) / (b - a) : 1);
  g.restore(); g.restore();
  // os outros dois lugares são esta mesma tela
  const y = ALT - 122;
  g.save(); g.translate(-(1 - ui) * 130, 0);
  [["gruta", "Caverna", 34], ["i_fiber", "Prado", 92]].forEach(([img, nome, x]) => {
    const id = "ir_" + nome;
    disco(x, y, 22, img, { s: afunda(id), cheio: 1.45 });
    texto(nome, x, y + 31, 12.5, { cor: "#fff", contorno: "#4a5a1e", grosso: 3.4 });
    cadeado(x + 17, y - 14, 21, { treme: mata.treme[id] });
    zona(id, x - 28, y - 28, 56, 68, () => { mata.treme[id] = 1; avisa(nome + ": será esta mesma tela"); });
  });
  g.restore();
  // o cesto
  const p = posCesto(), e = 1 + mata.cesto * 0.14;
  g.save(); g.translate((1 - ui) * 130, 0);
  cabe("cesto", p.x, p.y, 74, { sx: e, sy: 2 - e });
  const tem = Object.keys(cestoVisto).filter(q => cestoVisto[q] > 0);
  tem.slice(0, 3).forEach((q, i) => cabe("i_" + q, p.x + (i - (Math.min(3, tem.length) - 1) / 2) * 17, p.y + 1, 28));
  cabe("cesto_frente", p.x, p.y, 74, { sx: e, sy: 2 - e });
  selo(p.x, p.y + 36, String(cestoVisto.wood || 0), COR.madeira);
  if (mata.lista > 0) {
    const itens = ["wood", "stone", "hardwood"], a2 = Math.min(1, mata.lista * 5, (2.4 - mata.lista) * 7);
    g.globalAlpha *= prende(a2, 0, 1);
    itens.forEach((q, i) => { const yy = p.y - 62 - i * 30; pilula(p.x - 32, yy - 13, 66, 26, "#fff8ea", "#7a4b22", 1.8); cabe("i_" + q, p.x - 15, yy, 24); texto(String(cestoVisto[q] || 0), p.x + 14, yy + 1, 15, { cor: COR.madeira }); });
  }
  zona("cesto", p.x - 40, p.y - 40, 80, 86, () => { mata.lista = 2.4; });
  g.restore();
  g.save(); g.translate(0, (1 - ui) * 100); abas("mapa"); g.restore();
  if (fala && ui > 0.9) {
    const c = daVez() || castores[0], q = naTela(c.x, c.y - 200), w = Math.min(190, mede(fala.s, 14, 600) + 28);
    balao(q.x, q.y - 34, w, 32, q.x, { s: pula(fala.t / 0.24) * (1 - prende((fala.t - fala.dura) / 0.18, 0, 1)), dentro: (x, yy, bw, bh) => texto(fala.s, x + bw / 2, yy + bh / 2 + 1, 14) });
  }
}
function abas(qual) {
  barraMadeira(leiaute());
  [["tiro", "Tiro"], ["mapa", "Mapa"], ["missoes", "Missões"], ["mochila", "Mochila"]].forEach(([n, nome], i) => {
    const x = 45 + i * 90, y = ALT - 45, id = "aba_" + n;
    disco(x, y, 22, "aba_" + n, { aceso: n === qual, s: afunda(id) * (n === qual ? 1.06 : 1), cheio: 1.5 });
    texto(nome, x, ALT - 13, 12.5, { cor: "#fff4dc", contorno: "#5a3115", grosso: 3 });
    zona(id, x - 44, ALT - 74, 88, 74, () => { if (n !== "mapa") avisa("No protótipo só o Mapa abre"); else if (cena === "bosque") voltaDoBosque(true); });
  });
}
