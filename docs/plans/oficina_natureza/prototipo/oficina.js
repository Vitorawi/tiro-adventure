// A oficina: a mesma tela para bancada, ateliê, costura e moinho.
// Em cima os pedidos; no meio quem ajuda, o papel do projeto e a mesa; embaixo a gaveta dos desenhos.
// Uma regra só: o que é a lápis ainda falta, o que tem cor já está ali.
"use strict";

const ofi = {
  est: "bancada", proj: "crate", antes: null, volta: null, quer: 1, vira: 1,
  pag: 0, rola: 0, puxa: false, nasceu: 0, desl: null, quica: 0, bate: 0,
  tremeBotao: 0, tremeLugar: 0, tremeCarta: {}, balao: null, abriu: {}, abrindo: {}, voltaEm: 0, somaPapel: 0,
};
const trabalhos = { bancada: [], atelie: [], costura: [], moinho: [] };
const cor = {};                 // quanto do desenho já tem cor, andando macio até o valor de verdade
for (const id in RECEITA) cor[id] = parteQueTem(id);
let fala = null;
function diz(s, seg) { fala = { s, t: 0, dura: seg || 2.6 }; }

function leiaute() {
  const barra = 74, gaveta = prende(ALT * 0.35, 208, 300), palco = ALT - barra - gaveta;
  const k = Math.max(palco / 940, 0.36), varal = prende(ALT * 0.105, 66, 82);
  const mesaY = palco - 272 * k, frente = palco - 90 * k;
  return { barra, gaveta, palco, k, varal, mesaY, frente, papel: { x: 184, y: varal + 6, w: 168, h: mesaY - varal - 4 } };
}
const lugares = est => ESTACOES[est].lugares + (ofi.abriu[est] ? 1 : 0);
const temMais = est => !!ESTACOES[est].mais && !ofi.abriu[est];

// ---------- o que o botão do papel faz agora ----------
function acao(id) {
  const r = RECEITA[id], est = estacaoDe(id);
  if (r.tranca) return { tipo: "tranca", s: r.tranca };
  const f = falta(id);
  let espera = null;
  for (const m of Object.keys(f)) {
    const e = estacaoDe(m);
    if (!e) return { tipo: "vai", m, s: ONDE[m][0], lugar: ONDE[m][1] };
    const feitas = trabalhos[e].filter(t => t.id === m), vindo = feitas.length * (RECEITA[m].rende || 1);
    if (vindo < f[m]) return { tipo: "antes", m, s: "Fazer " + NOME[m] };
    espera = { tipo: "espera", s: feitas.some(t => t.pronta) ? "Pegue na mesa" : "Fazendo " + NOME[m] };
  }
  if (espera) return espera;
  const livres = lugares(est) - trabalhos[est].length;
  if (livres <= 0) return { tipo: "espera", s: trabalhos[est].some(t => t.pronta) ? "Pegue na mesa" : trabalhos[est].some(t => t.id === id) ? "Fazendo…" : "Mesa cheia" };
  const n = Math.max(1, Math.min(ofi.quer, livres, quantasVezes(id)));
  return { tipo: "faz", n, s: n > 1 ? "Fazer " + n : "Fazer" };
}

function trocaProjeto(id, o) {
  o = o || {};
  if (id === ofi.proj && !o.volta) return;
  const est = estacaoDe(id);
  ofi.antes = ofi.proj; ofi.proj = id; ofi.vira = 0; ofi.balao = null;
  ofi.volta = o.volta || null; ofi.quer = o.quer || 1; ofi.voltaEm = 0;
  if (est !== ofi.est) {
    ofi.desl = { de: ofi.est, t: 0, lado: Object.keys(ESTACOES).indexOf(est) > Object.keys(ESTACOES).indexOf(ofi.est) ? 1 : -1 };
    ofi.est = est; ofi.rola = 0; ofi.nasceu = T;
  }
  ofi.pag = Math.floor(ESTACOES[est].faz.indexOf(id) / 6);
}
function trocaEstacao(est) {
  if (est === ofi.est) return;
  const pedido = pedidos.find(p => p.feito < p.quer && estacaoDe(p.peca) === est);
  trocaProjeto(pedido ? pedido.peca : ESTACOES[est].faz.find(dahParaFazer) || ESTACOES[est].faz[0]);
}
function fazAntes(m) {
  const pai = ofi.proj, f = falta(pai)[m] || 1;
  trocaProjeto(m, { volta: pai, quer: Math.ceil(f / (RECEITA[m].rende || 1)) });
}

function apertaPapel() {
  const a = acao(ofi.proj), L = leiaute();
  if (a.tipo === "faz") {
    for (let i = 0; i < a.n; i++) comeca(ofi.proj, L, i);
    if (ofi.volta) { ofi.quer -= a.n; if (ofi.quer <= 0) { ofi.quer = 1; ofi.voltaEm = T + 0.75; } }
  } else if (a.tipo === "antes") fazAntes(a.m);
  else if (a.tipo === "vai") {
    if (a.lugar === "bosque") vaiAoBosque();
    else { ofi.tremeBotao = 1; avisa("No protótipo só o Bosque abre"); }
  } else {
    ofi.tremeBotao = 1;
    diz(a.tipo === "tranca" ? "Ainda não!" : a.s === "Mesa cheia" ? "A mesa está cheia" : a.s, 1.8);
  }
}

function comeca(id, L, ordem) {
  const est = estacaoDe(id), usados = trabalhos[est].map(t => t.lugar);
  let lugar = 0;
  while (usados.includes(lugar)) lugar++;
  const alvo = posLugar(L, est, lugar), casas = encaixes(id, L);
  let i = 0;
  for (const [m, q] of Object.entries(RECEITA[id].pede)) {
    for (let j = 0; j < q; j++) {
      const c = casas.filter(e => e.m === m)[j];
      voa({ img: "i_" + m, de: { x: c.x, y: c.y }, para: { x: alvo.x, y: alvo.y }, lado0: c.lado, lado1: 26, arco: 34, dura: 0.42, espera: i++ * 0.05 + ordem * 0.18, parado: true,
        chega: () => solta(alvo.x, alvo.y, 3, { tipo: "po", cores: ["#f3dcae", "#e8c78e"], forca: 40, peso: -10, lado: 4 }) });
    }
    bolsa[m] -= q; guardaVisto(m, -q);
  }
  const r = RECEITA[id];
  trabalhos[est].push({ id, t: -0.42 - i * 0.05 - ordem * 0.18, dur: tempoRapido(r.seg), seg: r.seg, pronta: false, lugar, nasce: T, bateu: 0 });
  ofi.quica = 1;
}

// o relógio das estações anda com a pessoa em qualquer tela
function passaTrabalhos(dt) {
  for (const est in trabalhos) {
    const t = trabalhos[est].find(j => !j.pronta);
    if (!t) continue;
    const mais = trabalhos[est].filter(j => !j.pronta && j !== t);
    for (const m of mais) if (m.t < 0) m.t = Math.min(0, m.t + dt);
    t.t += dt;
    if (t.t >= t.dur) {
      t.pronta = true; t.quando = T;
      if (cena === "oficina" && est === ofi.est && !viagem) {
        const p = posLugar(leiaute(), est, t.lugar);
        solta(p.x, p.y - 8, 9, { tipo: "estrela", forca: 130, lado: 6 });
        ofi.quica = 1.2;
      }
    }
  }
}

function recolhe(t) {
  const est = estacaoDe(t.id), L = leiaute(), p = posLugar(L, est, t.lugar), rende = RECEITA[t.id].rende || 1;
  trabalhos[est].splice(trabalhos[est].indexOf(t), 1);
  solta(p.x, p.y, 6, { tipo: "estrela", forca: 110, lado: 5 });
  for (let i = 0; i < rende; i++) {
    const base = { img: "i_" + t.id, de: { x: p.x, y: p.y }, lado0: p.lado * 0.94, dura: 0.55, espera: i * 0.09, parado: true, arco: 46 };
    const ped = pedidos.find(q => q.peca === t.id && q.feito + (q.vindo || 0) < q.quer);
    if (ped && !(RECEITA[ofi.proj].pede[t.id] && falta(ofi.proj)[t.id])) {
      ped.vindo = (ped.vindo || 0) + 1;
      voa(Object.assign(base, { para: () => posPedido(pedidos.indexOf(ped)), lado1: 30, chega: () => { ped.vindo--; ped.feito++; ped.pulo = 1; if (ped.feito >= ped.quer) { ped.quando = T; const q = posPedido(pedidos.indexOf(ped)); solta(q.x, q.y, 8, { tipo: "estrela", forca: 100, lado: 5 }); } } }));
      continue;
    }
    const casa = encaixes(ofi.proj, L).filter(e => e.m === t.id && !e.tem)[i];
    guarda(t.id, 1);
    voa(Object.assign(base, { para: casa ? { x: casa.x, y: casa.y } : posCarta(t.id, L), lado1: casa ? casa.lado : 40, chega: () => { guardaVisto(t.id, 1); if (casa) ofi.somaPapel = 1; } }));
  }
}
function recebePedido(i) {
  const p = pedidos[i], q = posPedido(i);
  if (p.saindo) return;
  p.saindo = T;
  dinheiro += p.premio;
  for (let j = 0; j < 7; j++) voa({ img: "moeda", de: { x: q.x + sorteio(-10, 10), y: q.y + sorteio(-8, 12) }, para: { x: 286, y: 22 }, lado0: 17, lado1: 20, arco: sorteio(-46, -14), dura: 0.5, espera: j * 0.055, gira: 3,
    chega: () => { puloMoeda = 1; dinheiroVisto = Math.min(dinheiro, dinheiroVisto + Math.ceil(p.premio / 7)); } });
  letra("+" + p.premio, q.x, q.y + 34, "#ffd84d");
  setTimeoutJogo(0.5, () => { pedidos[pedidos.indexOf(p)] = Object.assign(proximosPedidos.shift() || { peca: "stick", rosto: "r_tiro", quer: 2, premio: 15 }, { feito: 0, entrou: T }); dinheiroVisto = dinheiro; });
  // o papel vira sozinho para o próximo pedido
  setTimeoutJogo(1.1, () => {
    if (cena !== "oficina" || viagem || (ofi.volta || ofi.proj) !== p.peca || pedidos.some(q => q.peca === p.peca && q.feito < q.quer)) return;
    const resta = pedidos.filter(q => q.feito < q.quer), aqui = resta.find(q => estacaoDe(q.peca) === ofi.est);
    if (aqui) trocaProjeto(aqui.peca);
  });
}

// ---------- onde cada coisa fica ----------
function posLugar(L, est, i) {
  const n = lugares(est) + (temMais(est) ? 1 : 0);
  const x = n === 1 ? 180 : n === 2 ? [106, 254][i] : [66, 180, 294][i];
  const lado = prende((L.frente - L.mesaY) * 0.98, 60, n > 2 ? 78 : 86);
  return { x, y: L.mesaY + (L.frente - L.mesaY) * 0.36, lado };
}
function posPedido(i) { const L = leiaute(); return { x: 38 + i * 66, y: L.varal * 0.5 }; }
function encaixes(id, L) {
  const P = L.papel, un = [];
  for (const [m, q] of Object.entries(RECEITA[id].pede)) for (let i = 0; i < q; i++) un.push({ m, tem: i < mostra(m) });
  const passo = Math.min(38, (P.w - 26) / un.length), lado = Math.min(33, passo * 1.12), y = P.y + P.h - 51 - lado / 2 - 5;
  un.forEach((u, i) => { u.x = P.x + P.w / 2 + (i - (un.length - 1) / 2) * passo; u.y = y; u.lado = lado; });
  return un;
}
function medidaCarta(L) {
  // estação com uma ou duas receitas: cartões grandes, sem gaveta vazia
  const poucas = ESTACOES[ofi.est].faz.length;
  if (poucas <= 2) {
    const w = 158, h = Math.min(L.gaveta - 30, 214);
    return { w, h, vao: 12, x0: (LARG - poucas * w - (poucas - 1) * 12) / 2, y0: L.palco + 1 + (L.gaveta - h) / 2 };
  }
  const w = 104, vao = 8, h = (L.gaveta - 22 - 18 - vao) / 2;
  return { w, h, vao, x0: (LARG - 3 * w - 2 * vao) / 2, y0: L.palco + 13 };
}
function posCarta(id, L) {
  const c = medidaCarta(L), i = ESTACOES[estacaoDe(id)].faz.indexOf(id);
  const n = i % 6;
  return { x: c.x0 + (n % 3) * (c.w + c.vao) + c.w / 2 + (Math.floor(i / 6) - ofi.rola) * LARG, y: c.y0 + Math.floor(n / 3) * (c.h + c.vao) + c.h * 0.42 };
}

// ---------- desenho que se pinta ----------
function pintado(id, x, y, lado, parte, o) {
  o = o || {};
  const a = IMG["p_" + id], b = IMG["i_" + id];
  if (!a || !b) return;
  const e = lado / Math.max(b.width, b.height), w = b.width * e, h = b.height * e;
  g.save();
  g.translate(x, y); if (o.gira) g.rotate(o.gira);
  g.scale(o.sx ?? o.s ?? 1, o.sy ?? o.s ?? 1);
  if (o.alfa !== undefined) g.globalAlpha *= o.alfa;
  if (parte < 0.995) { g.save(); g.globalAlpha *= o.lapis ?? 1; g.drawImage(a, -w / 2, -h / 2, w, h); g.restore(); }
  if (parte > 0.005) {
    if (parte < 0.995) {
      const linha = h / 2 - h * parte;
      g.beginPath(); g.moveTo(-w / 2, h / 2 + 1);
      for (let i = 0; i <= 8; i++) g.lineTo(-w / 2 + w * i / 8, linha + Math.sin(i * 1.7 + T * 5) * Math.min(1.6, lado * 0.022));
      g.lineTo(w / 2, h / 2 + 1); g.closePath(); g.clip();
    }
    g.drawImage(b, -w / 2, -h / 2, w, h);
  }
  g.restore();
}

// ---------- a tela ----------
cenas.oficina = {
  passa(dt) {
    ofi.vira = Math.min(1, ofi.vira + dt / 0.34);
    ofi.quica = segue(ofi.quica, 0, 7, dt); ofi.tremeBotao = segue(ofi.tremeBotao, 0, 6, dt); ofi.tremeLugar = segue(ofi.tremeLugar, 0, 5, dt);
    ofi.somaPapel = segue(ofi.somaPapel, 0, 8, dt);
    for (const k in ofi.tremeCarta) ofi.tremeCarta[k] = segue(ofi.tremeCarta[k], 0, 6, dt);
    if (!ofi.puxa) ofi.rola = segue(ofi.rola, ofi.pag, 13, dt);
    if (ofi.desl) { ofi.desl.t += dt / 0.42; if (ofi.desl.t >= 1) ofi.desl = null; }
    if (ofi.balao) ofi.balao.t += dt;
    for (const k in ofi.abrindo) { ofi.abrindo[k] += dt / 0.7; if (ofi.abrindo[k] >= 1) { delete ofi.abrindo[k]; ofi.abriu[k] = true; } }
    if (ofi.voltaEm && T > ofi.voltaEm) { const v = ofi.volta; ofi.voltaEm = 0; if (v) trocaProjeto(v); }
    for (const id of ESTACOES[ofi.est].faz) cor[id] = segue(cor[id], parteQueTem(id), 7, dt);
    for (const p of pedidos) p.pulo = segue(p.pulo || 0, 0, 6, dt);
  },
  passaDedo(x, y) {
    const L = leiaute();
    for (const t of trabalhos[ofi.est]) {
      if (!t.pronta) continue;
      const p = posLugar(L, ofi.est, t.lugar);
      if (Math.hypot(x - p.x, y - p.y) < 40) { recolhe(t); return; }
    }
  },
  foco() { return leiaute().mesaY * 0.72; },
  janela() { const L = leiaute(), x0 = fundoX(L), y0 = L.palco - 940 * L.k; return { x: x0 + 448 * L.k, y: y0 + 80 * L.k, w: 292 * L.k, h: 340 * L.k, r: 8 }; },
  pinta(ui) {
    const L = leiaute(), fora = 1 - ui;
    gavetaFechada(L);
    if (ofi.desl) {
      const q = suave(ofi.desl.t);
      palco(L, ofi.desl.de, -ofi.desl.lado * q * LARG, ui, true);
      palco(L, ofi.est, ofi.desl.lado * (1 - q) * LARG, ui, false);
    } else palco(L, ofi.est, 0, ui, false);
    if (ui <= 0.001) return;
    g.save(); g.translate(fora * 230, 0); papel(L); g.restore();
    mesa(L, ui);
    g.save(); g.translate(0, -fora * 130); varal(L); g.restore();
    g.save(); g.translate(0, fora * (L.gaveta + L.barra + 20)); gaveta(L); barraEstacoes(L); g.restore();
    if (ofi.balao) balaoLugar(L);
    if (fala) {
      const w = Math.min(172, mede(fala.s, 14, 600) + 28), topo = L.varal + 4;
      const e = pula(fala.t / 0.24) * (1 - prende((fala.t - fala.dura) / 0.18, 0, 1));
      balao(92, topo, w, 32, 92, { s: e, dentro: (x, y, bw, bh) => texto(fala.s, x + bw / 2, y + bh / 2 + 1, 14) });
    }
  },
  // o próximo toque, para a mãozinha apontar quando a pessoa fica parada
  guia() {
    const L = leiaute();
    if (ofi.balao || ofi.desl || ofi.vira < 1 || ofi.voltaEm || voos.length || pedidos.some(p => p.saindo)) return null;
    const pronta = trabalhos[ofi.est].find(t => t.pronta);
    if (pronta) { const p = posLugar(L, ofi.est, pronta.lugar); return { x: p.x, y: p.y }; }
    const i = pedidos.findIndex(p => p.feito >= p.quer && !p.saindo);
    if (i >= 0) return posPedido(i);
    // projeto que ninguém pediu: mostra o próximo pedido desta estação
    const topo = ofi.volta || ofi.proj, outro = pedidos.findIndex(p => p.feito < p.quer && estacaoDe(p.peca) === ofi.est);
    if (outro >= 0 && !pedidos.some(p => p.peca === topo && p.feito < p.quer)) return posPedido(outro);
    const a = acao(ofi.proj);
    if (trabalhos[ofi.est].some(t => t.id === ofi.proj) && a.tipo !== "faz") return null;
    if (a.tipo === "faz" || a.tipo === "antes" || (a.tipo === "vai" && a.lugar === "bosque")) return { x: L.papel.x + L.papel.w / 2, y: L.papel.y + L.papel.h - 28 };
    return null;
  },
};

// a frente do móvel, que aparece antes de a gaveta abrir
function gavetaFechada(L) {
  const y = L.palco - 8;
  const c = g.createLinearGradient(0, y, 0, ALT);
  c.addColorStop(0, "#7d4720"); c.addColorStop(0.08, "#9a5b2b"); c.addColorStop(1, "#6d3c1a");
  g.fillStyle = c; g.fillRect(0, y - 60, LARG, ALT - y + 60);
  for (const [y0, h] of [[y + 18, L.gaveta - 34], [y + L.gaveta, L.barra + 20]]) {
    caixa(16, y0, LARG - 32, h, 12); g.lineWidth = 5; g.strokeStyle = "rgba(66,32,10,.55)"; g.stroke();
    caixa(16, y0 + 2, LARG - 32, h, 12); g.lineWidth = 1.5; g.strokeStyle = "rgba(255,206,140,.4)"; g.stroke();
  }
  for (const x of [180]) { sombraChao(x, y + L.gaveta * 0.46 + 7, 30, 18, 0.35); const d = g.createRadialGradient(x - 4, y + L.gaveta * 0.46 - 5, 2, x, y + L.gaveta * 0.46, 13); d.addColorStop(0, "#ffe08a"); d.addColorStop(1, "#b9771e"); g.fillStyle = d; g.beginPath(); g.arc(x, y + L.gaveta * 0.46, 12, 0, 7); g.fill(); }
}
function fundoX(L) { return prende(98 - 594 * L.k, LARG - 1236 * L.k, 0); }

function palco(L, est, dx, ui, saindo) {
  const E = ESTACOES[est], i = IMG[E.cena], w = 1236 * L.k, h = 1024 * L.k, x = fundoX(L) + dx, y = L.palco - 940 * L.k;
  g.save();
  g.beginPath(); g.rect(Math.max(0, dx), 0, LARG - Math.abs(dx), ALT); g.clip();
  g.drawImage(i, x, y, w, h);
  // poeirinha na luz da janela
  if (!calmo) {
    g.fillStyle = "#fff3c4";
    for (let j = 0; j < 9; j++) {
      const a = (T * 0.05 + j * 0.137) % 1, px = dx + 60 + ((j * 53) % 140) + Math.sin(T * 0.6 + j) * 9, py = L.varal + 20 + a * (L.mesaY - L.varal);
      g.globalAlpha = Math.sin(a * Math.PI) * 0.5;
      g.beginPath(); g.arc(px, py, 1 + (j % 3) * 0.5, 0, 7); g.fill();
    }
    g.globalAlpha = 1;
  }
  // quem ajuda fica atrás da mesa
  const alto = Math.min(L.mesaY - L.varal - 16, 208), base = L.mesaY + 14;
  const q = saindo ? 0 : ofi.quica * Math.abs(Math.sin(T * 13)) * 0.035, resp = calmo ? 0 : Math.sin(T * 2.1) * 0.008;
  const px = 88 + dx - (1 - ui) * 210;
  g.save(); g.globalAlpha = 0.3; g.fillStyle = "#2a1505"; g.beginPath(); g.ellipse(px + 10, base - alto * 0.36, alto * 0.42, alto * 0.42, 0, 0, 7); g.filter = "none"; g.restore();
  pe(E.quem, px, base, alto, { sx: 1 + q * 0.6 - resp * 0.5, sy: 1 - q + resp, gira: calmo ? 0 : Math.sin(T * 1.05) * 0.008 });
  if (!saindo && ui > 0.9) zona("quem", px - 60, base - alto, 110, alto - 16, () => { ofi.quica = 1; diz(["Oi!", "Vamos fazer?", "Capricha!"][Math.floor(T) % 3], 1.6); });
  // a mesa por cima dela
  const sy = 664, corte = 1024 - sy;
  g.drawImage(i, 0, sy, 1236, corte, x, y + sy * L.k, w, corte * L.k);
  g.restore();
}

// ---------- papel do projeto ----------
function folha(x, y, w, h) {
  const i = IMG.papel, e = 0.62, cx = 60, ct = 74, cb = 66;      // cantos do desenho que não esticam
  const W = i.width, H = i.height, dx = cx * e, dt = ct * e, db = cb * e;
  const X = [[0, cx, x, dx], [cx, W - 2 * cx, x + dx, w - 2 * dx], [W - cx, cx, x + w - dx, dx]];
  const Y = [[0, ct, y, dt], [ct, H - ct - cb, y + dt, h - dt - db], [H - cb, cb, y + h - db, db]];
  for (const [sx, sw, px, pw] of X) for (const [sy, sh, py, ph] of Y) g.drawImage(i, sx, sy, sw, sh, px - 0.25, py - 0.25, pw + 0.5, ph + 0.5);
}
function papel(L) {
  const P = L.papel, meio = P.x + P.w / 2;
  let id = ofi.proj, sx = 1;
  if (ofi.vira < 1) { sx = Math.abs(Math.cos(Math.PI * suave(ofi.vira))); if (ofi.vira < 0.5) id = ofi.antes || id; }
  g.save();
  g.translate(meio, P.y); g.scale(Math.max(0.02, sx), 1); g.rotate(calmo ? 0 : Math.sin(T * 0.9) * 0.004); g.translate(-meio, -P.y);
  g.save(); g.globalAlpha = 0.28; g.fillStyle = "#2a1505"; caixa(P.x + 4, P.y + 8, P.w - 2, P.h, 8); g.fill(); g.restore();
  folha(P.x - 3, P.y - 4, P.w + 6, P.h + 8);
  const r = RECEITA[id], a = acao(id), casas = encaixes(id, L), by = P.y + P.h - 50;
  // nome, e de quem este pedaço faz parte
  texto(r.nome + (r.rende ? " ×" + r.rende : ""), meio, P.y + 19, 18, { cor: "#5a3418" });
  const topo = P.y + 31, fim = casas[0].y - casas[0].lado / 2 - 3, alto = fim - topo;
  const cheio = r.tranca ? 0 : cor[id];
  const lado = Math.min(alto, 118) * (1 + 0.05 * ofi.somaPapel + (cheio > 0.99 && a.tipo === "faz" && !calmo ? 0.025 * Math.sin(T * 4.5) : 0));
  if (cheio > 0.99) { g.save(); g.globalAlpha = 0.5; const c = g.createRadialGradient(meio, topo + alto / 2, 4, meio, topo + alto / 2, lado * 0.75); c.addColorStop(0, "#ffe27a"); c.addColorStop(1, "rgba(255,226,122,0)"); g.fillStyle = c; g.fillRect(P.x + 8, topo - 8, P.w - 16, alto + 16); g.restore(); }
  pintado(id, meio - 8, topo + alto / 2, lado, cheio);
  relogio(P.x + P.w - 37, topo + 10, tempoTexto(r.seg, true), { claro: true, px: 12 });
  if (ofi.volta && id === ofi.proj) {
    const x = P.x + 24, y = topo + 12;
    disco(x, y, 16 * afunda("volta"), null, {}); pintado(ofi.volta, x, y, 23, cor[ofi.volta]);
    pilula(x - 24, y + 5, 17, 15, COR.madeira, "#fff6e2", 1.2);
    g.strokeStyle = "#fff"; g.lineWidth = 2; g.lineCap = "round"; g.beginPath(); g.moveTo(x - 13.5, y + 9); g.lineTo(x - 17.5, y + 12.5); g.lineTo(x - 13.5, y + 16); g.stroke();
    if (ofi.vira >= 1) zona("volta", x - 26, y - 20, 48, 46, () => trocaProjeto(ofi.volta));
  }
  // encaixes: um por coisa pedida
  casas.forEach((c, i) => {
    const ide = "casa" + i;
    if (!c.tem) { g.save(); g.globalAlpha = 0.5; g.fillStyle = "#fffdf6"; g.beginPath(); g.arc(c.x, c.y, c.lado * 0.46, 0, 7); g.fill(); g.restore(); }
    cabe((c.tem ? "i_" : "p_") + c.m, c.x, c.y, c.lado * (c.tem ? 1 : 0.9), { alfa: c.tem ? 1 : 0.72, s: afunda(ide) });
    if (!c.tem && ofi.vira >= 1 && !r.tranca) zona(ide, c.x - 16, c.y - 20, 32, 40, () => { const e = estacaoDe(c.m); if (e) fazAntes(c.m); else apertaPapel(); });
  });
  // o botão diz sempre o próximo passo
  const x = P.x + 11 + Math.sin(T * 50) * ofi.tremeBotao * 5, w = P.w - 22;
  if (a.tipo === "faz") botao("fazer", x, by, w, 41, a.s, "verde", apertaPapel, { icone: ferramentaDe(id), segura: true, s: 1 + (calmo ? 0 : 0.018 * Math.sin(T * 4.5)) });
  else if (a.tipo === "antes") botao("fazer", x, by, w, 41, a.s, "laranja", apertaPapel, { icone: "i_" + a.m, px: 17 });
  else if (a.tipo === "vai") botao("fazer", x, by, w, 41, a.s, "laranja", apertaPapel, { icone: "i_" + a.m, px: 17 });
  else {
    pilula(x + 3, by + 3, w - 6, 35, "rgba(120,78,38,.16)", "rgba(120,78,38,.45)", 1.6);
    if (a.tipo === "tranca") { cadeado(x + 26, by + 20, 27, { treme: ofi.tremeBotao }); texto(a.s, x + w / 2 + 12, by + 21, 16, { cor: "#6b4526" }); }
    else texto(a.s, x + w / 2, by + 21, 15.5, { cor: "#6b4526" });
    zona("fazer", x, by, w, 41, apertaPapel);
  }
  g.restore();
}
const SERRA = ["plank", "stick", "chew"];
function ferramentaDe(id) { const f = ESTACOES[estacaoDe(id)].ferramenta; return f === "martelo" && SERRA.includes(id) ? "serrote" : f === "po" ? "d_moinho" : f; }

// ---------- mesa ----------
function mesa(L, ui) {
  const est = ofi.est, n = lugares(est), livre = [];
  if (ofi.desl) return;
  g.save(); g.globalAlpha *= ui;
  for (let i = 0; i < n; i++) if (!trabalhos[est].some(t => t.lugar === i)) livre.push(i);
  // o lugar vazio mostra a lápis o que vai nascer ali
  const a = acao(ofi.proj);
  for (const i of livre) {
    const p = posLugar(L, est, i);
    entalhe(p);
    if (a.tipo === "faz" && ofi.vira >= 1 && livre.indexOf(i) < a.n) pintado(ofi.proj, p.x, p.y, p.lado * 0.8, 0, { alfa: 0.34 + 0.1 * Math.sin(T * 3) });
  }
  if (temMais(est)) {
    const p = posLugar(L, est, n);
    entalhe(p);
    cadeado(p.x, p.y + 2, 44, { treme: ofi.tremeLugar, abre: ofi.abrindo[est] || 0 });
    zona("mais", p.x - 38, p.y - 38, 76, 84, () => { ofi.tremeLugar = 1; ofi.balao = ofi.balao ? null : { t: 0 }; });
  }
  const andando = trabalhos[est].find(t => !t.pronta);
  for (const t of trabalhos[est]) peca(L, est, t, t === andando);
  g.restore();
}
// o lugar de trabalhar é um círculo entalhado na madeira
function entalhe(p) {
  const y = p.y + p.lado * 0.3, w = p.lado * 0.58, h = p.lado * 0.17;
  g.fillStyle = "rgba(110,58,18,.16)"; g.beginPath(); g.ellipse(p.x, y, w, h, 0, 0, 7); g.fill();
  g.lineWidth = 2; g.strokeStyle = "rgba(96,48,14,.5)"; g.stroke();
  g.lineWidth = 1.4; g.strokeStyle = "rgba(255,226,160,.65)"; g.beginPath(); g.ellipse(p.x, y + 1.6, w, h, 0, 0.25, 2.9); g.stroke();
}
function peca(L, est, t, andando) {
  const p = posLugar(L, est, t.lugar), f = prende(t.t / t.dur, 0, 1), id = "peca" + t.lugar;
  const ny = prende((T - t.nasce - 0.3) / 0.3, 0, 1), baixo = L.frente + 1;
  if (t.pronta) {
    const q = T - t.quando, alto = calmo ? 0 : Math.abs(Math.sin(q * 3.6)) * 6 * (q % 2.6 < 1.75 ? 1 : 0), e = (q < 0.35 ? 1 + 0.25 * Math.sin(q / 0.35 * Math.PI) : 1) * afunda(id);
    raios(p.x, p.y, p.lado * 0.86);
    sombraChao(p.x, p.y + p.lado * 0.4, p.lado * (0.86 - alto * 0.02), p.lado * 0.22, 0.3);
    cabe("i_" + t.id, p.x, p.y - alto, p.lado, { s: e });
    if (RECEITA[t.id].rende) selo(p.x + p.lado * 0.42, p.y - p.lado * 0.36 - alto, "×" + RECEITA[t.id].rende);
    zona(id, p.x - 44, p.y - 44, 88, 96, () => recolhe(t));
    return;
  }
  sombraChao(p.x, p.y + p.lado * 0.4, p.lado * 0.86, p.lado * 0.22, 0.26 * ny);
  const tq = t.golpe !== undefined ? prende(1 - (T - t.golpe) / 0.16, 0, 1) : 0;
  pintado(t.id, p.x, p.y + tq * 1.5, p.lado, f, { sx: ny * (1 + tq * 0.035), sy: ny * (1 - tq * 0.05), alfa: andando ? 1 : 0.62 });
  if (andando && t.t > 0) {
    usaFerramenta(est, t, p, f);
    relogio(p.x, baixo, tempoTexto(t.seg * (1 - f)), { px: 13 });
  } else if (!andando && ny >= 1) {
    pilula(p.x - 29, baixo - 10, 58, 20, "rgba(58,32,14,.72)"); texto("depois", p.x, baixo + 1, 12.5, { cor: "#ffe9bd" });
  }
}
function raios(x, y, r) {
  g.save(); g.translate(x, y); if (!calmo) g.rotate(T * 0.35);
  const c = g.createRadialGradient(0, 0, r * 0.2, 0, 0, r);
  c.addColorStop(0, "rgba(255,236,140,.9)"); c.addColorStop(1, "rgba(255,214,80,0)");
  g.fillStyle = c;
  for (let i = 0; i < 9; i++) { g.rotate(Math.PI * 2 / 9); g.beginPath(); g.moveTo(0, 0); g.lineTo(r, -r * 0.17); g.lineTo(r, r * 0.17); g.closePath(); g.fill(); }
  g.beginPath(); g.arc(0, 0, r * 0.74, 0, 7); g.fill();
  g.restore();
}
// a ferramenta trabalha na linha em que a cor está chegando
function usaFerramenta(est, t, p, f) {
  const tipo = ferramentaDe(t.id), lado = p.lado, ly = p.y + lado * 0.44 - lado * 0.84 * f;
  const ciclo = 0.52, fase = (t.t / ciclo) % 1, n = Math.floor(t.t / ciclo);
  const golpe = (q, x, y, cores, tipoB) => { if (n !== t.bateu && fase >= q) { t.bateu = n; t.golpe = T; ofi.quica = Math.max(ofi.quica, 0.55); solta(x, y, 4, { angulo: -1.57, abre: 1.1, forca: 115, peso: 330, cores, tipo: tipoB, lado: tipoB ? 5 : 6 }); } };
  if (tipo === "martelo") {
    const a = fase < 0.55 ? mistura(-0.32, 0.72, suave(fase / 0.55)) : fase < 0.72 ? mistura(0.72, -0.42, entraMacio((fase - 0.55) / 0.17)) : mistura(-0.42, -0.32, (fase - 0.72) / 0.28);
    golpe(0.7, p.x + lado * 0.14, ly);
    desenha(IMG.martelo, p.x + lado * 0.6, ly + 34, 36, 63, 0.6, 0.92, { gira: a });
  } else if (tipo === "serrote") {
    const v = Math.sin(fase * Math.PI * 2);
    golpe(0.5, p.x + lado * 0.1, ly + 3, ["#f3d08c", "#e2ad62", "#ffe6b0"]);
    desenha(IMG.serrote, p.x + lado * 0.3 + v * 8, ly - v * 13 + 8, 40, 65, 0.3, 0.74, { gira: 0.1 });
  } else if (tipo === "agulha") {
    const v = Math.abs(Math.sin(fase * Math.PI));
    golpe(0.9, p.x + mistura(-0.3, 0.3, (n % 5) / 4) * lado, ly, ["#ffe9a8", "#ff9fb0"], "estrela");
    desenha(IMG.agulha, p.x + mistura(-0.32, 0.32, ((n + fase) % 5) / 5) * lado, ly - v * 15 + 4, 34, 44, 0.24, 1, { gira: 0.08 });
  } else if (tipo === "naveta") {
    const v = Math.sin(t.t * 3.6);
    golpe(0.5, p.x, ly, ["#fff", "#bcdcff"], "po");
    cabe("naveta", p.x + v * lado * 0.42, ly, 42, { gira: -0.62 + Math.PI / 4 * 0.2, vira: Math.cos(t.t * 3.6) < 0 });
  } else {
    golpe(0.5, p.x, ly, ["#fffdf4", "#f6ead0"], "po");
    cabe("colher", p.x + lado * 0.36 + Math.sin(t.t * 6) * 5, ly - 14 + Math.cos(t.t * 6) * 4, 50, { gira: 0.35 + Math.sin(t.t * 6) * 0.12 });
  }
}
function balaoLugar(L) {
  const est = ofi.est;
  if (!temMais(est)) { ofi.balao = null; return; }
  const p = posLugar(L, est, lugares(est)), preco = ESTACOES[est].mais, e = pula(ofi.balao.t / 0.26);
  zona("fora", 0, 0, LARG, ALT, () => { ofi.balao = null; });
  balao(p.x, p.y + 44, 178, 100, p.x, { s: e, embaixo: true, dentro: (x, y, w) => {
    texto("Mais um lugar", x + w / 2, y + 23, 17, { cor: COR.madeira });
    texto("para fazer mais coisas", x + w / 2, y + 42, 13, { familia: "Nunito", peso: 800, cor: COR.tintaLeve });
    if (dinheiro >= preco) botao("compra", x + 26, y + 54, w - 52, 38, String(preco), "verde", () => {
      dinheiro -= preco; dinheiroVisto = dinheiro; ofi.balao = null; ofi.abrindo[est] = 0.001;
      solta(p.x, p.y, 12, { tipo: "estrela", forca: 130 });
    }, { icone: "moeda" });
    else { pilula(x + 26, y + 56, w - 52, 34, "#f1e2c6", "#c9a877"); cabe("moeda", x + 50, y + 73, 22); texto("Faltam " + (preco - dinheiro), x + w / 2 + 12, y + 74, 15, { cor: COR.alerta }); zona("compra", x + 26, y + 54, w - 52, 38, () => { ofi.tremeLugar = 1; }); }
  } });
}

// ---------- varal dos pedidos ----------
function varal(L) {
  const h = L.varal;
  g.strokeStyle = "#7a4b22"; g.lineWidth = 3; g.beginPath(); g.moveTo(-6, 7); g.quadraticCurveTo(110, 15, 226, 6); g.stroke();
  g.strokeStyle = "#c08b4e"; g.lineWidth = 1.2; g.beginPath(); g.moveTo(-6, 6.4); g.quadraticCurveTo(110, 14.4, 226, 5.4); g.stroke();
  pedidos.forEach((p, i) => {
    const q = posPedido(i), pronto = p.feito >= p.quer, id = "pedido" + i;
    const sai = p.saindo ? entraMacio((T - p.saindo) / 0.45) : 0, entra = p.entrou ? 1 - saiMacio((T - p.entrou) / 0.5) : 0;
    const balanca = calmo ? 0 : Math.sin(T * 1.7 + i * 1.3) * 0.025 + (p.pulo || 0) * Math.sin(T * 22) * 0.12 + (pronto ? Math.sin(T * 5) * 0.03 : 0);
    g.save();
    g.translate(q.x, 6 - sai * 120 - entra * 110); g.rotate(balanca); g.scale(afunda(id), afunda(id));
    const w = h * 181 / 260 * 1.02;
    if (ofi.proj === p.peca && !pronto) { g.save(); g.shadowColor = "rgba(255,214,80,.95)"; g.shadowBlur = 9 * ESC; g.drawImage(IMG.bilhete, -w / 2, -4, w, h); g.restore(); }
    else g.drawImage(IMG[pronto ? "bilhete_ouro" : "bilhete"], -w / 2, -4, w, h);
    const lado = h * 0.43;
    if (pronto) { cabe("i_" + p.peca, 0, h * 0.44, lado, { s: 1 + (calmo ? 0 : 0.05 * Math.sin(T * 6)) }); texto("Pegar", 0, h * 0.76, 13.5, { cor: "#5a3000" }); }
    else {
      pintado(p.peca, 3, h * 0.43, lado, p.quer > 1 ? p.feito / p.quer : cor[p.peca]);
      cabe(p.rosto, -w * 0.3, h * 0.74, 22);
      texto(p.feito + "/" + p.quer, w * 0.17, h * 0.76, 13, { cor: "#6b4526" });
    }
    g.restore();
    if (!p.saindo) zona(id, q.x - 32, 0, 64, h + 4, () => { if (pronto) recebePedido(i); else trocaProjeto(p.peca); });
  });
  moedas(306, 22, Math.round(dinheiroVisto), { pulo: puloMoeda });
}

// ---------- gaveta dos desenhos ----------
const puxaGaveta = {
  pega() { ofi.puxa = true; },
  arrasta(_x, _y, dx) { const n = paginas(); ofi.rola -= dx / LARG * (ofi.rola < 0 || ofi.rola > n - 1 ? 0.35 : 1); },
  solta(x) { ofi.puxa = false; const d = x - dedo0(); ofi.pag = prende(Math.round(ofi.rola - (Math.abs(d) > 34 ? Math.sign(d) * 0.35 : 0)), 0, paginas() - 1); },
};
let ultimoX0 = 0;
const dedo0 = () => ultimoX0;
const paginas = () => Math.ceil(ESTACOES[ofi.est].faz.length / 6);
function gaveta(L) {
  const y = L.palco, h = L.gaveta;
  // frente da mesa, borda e fundo da gaveta
  let c = g.createLinearGradient(0, y - 8, 0, y + 10);
  c.addColorStop(0, "#b8743a"); c.addColorStop(1, "#7a4620");
  g.fillStyle = c; g.fillRect(0, y - 7, LARG, h + 24);
  g.fillStyle = "#5a3418"; g.fillRect(0, y - 8.5, LARG, 2);
  c = g.createLinearGradient(0, y, 0, y + h);
  c.addColorStop(0, "#4a2811"); c.addColorStop(0.12, "#6a3d1d"); c.addColorStop(1, "#7b4a25");
  caixa(6, y + 4, LARG - 12, h - 6, 13); g.fillStyle = c; g.fill(); g.lineWidth = 2; g.strokeStyle = "#472610"; g.stroke();
  g.save(); caixa(7, y + 5, LARG - 14, h - 8, 12); g.clip();
  zona("gaveta", 0, y, LARG, h, null, puxaGaveta);
  const m = medidaCarta(L), lista = ESTACOES[ofi.est].faz;
  lista.forEach((id, i) => {
    const pag = Math.floor(i / 6), n = i % 6;
    const x = m.x0 + (n % 3) * (m.w + m.vao) + (pag - ofi.rola) * LARG, cy = m.y0 + Math.floor(n / 3) * (m.h + m.vao);
    if (x < -m.w || x > LARG) return;
    const e = pula(prende((T - ofi.nasceu - 0.1 - n * 0.035) / 0.3, 0, 1));
    carta(id, x, cy, m.w, m.h, e);
  });
  g.restore();
  // bolinhas das páginas
  const n = paginas();
  if (n > 1) for (let i = 0; i < n; i++) {
    const perto = 1 - prende(Math.abs(i - ofi.rola), 0, 1), x = 180 + (i - (n - 1) / 2) * 17;
    g.fillStyle = perto > 0.5 ? "#ffd35c" : "#c99a63"; g.beginPath(); g.arc(x, y + h - 13, 3.6 + perto * 1.8, 0, 7); g.fill();
    zona("pag" + i, x - 9, y + h - 24, 18, 24, () => { ofi.pag = i; }, puxaGaveta);
  }
}
function carta(id, x, y, w, h, e) {
  const r = RECEITA[id], sel = ofi.proj === id, chave = "carta_" + id, dah = dahParaFazer(id), treme = (ofi.tremeCarta[id] || 0);
  g.save();
  g.translate(x + w / 2 + Math.sin(T * 48) * treme * 4, y + h / 2); const z = e * afunda(chave); g.scale(z, z); g.translate(-w / 2, -h / 2);
  g.fillStyle = "rgba(40,18,4,.4)"; caixa(1, 3.5, w - 2, h, 12); g.fill();
  const c = g.createLinearGradient(0, 0, 0, h);
  if (sel) { c.addColorStop(0, "#fff1b8"); c.addColorStop(1, "#ffd766"); }
  else if (r.tranca) { c.addColorStop(0, "#d9c09a"); c.addColorStop(1, "#c4a578"); }
  else { c.addColorStop(0, "#fff8e8"); c.addColorStop(1, "#f7e3bd"); }
  caixa(0, 0, w, h, 12); g.fillStyle = c; g.fill();
  g.lineWidth = sel ? 3 : 1.8; g.strokeStyle = sel ? "#e09a17" : "#a8743d"; g.stroke();
  const grande = w > 120, nomeY = h - (grande ? 19 : 13), lado = Math.min(w - 26, h - (grande ? 58 : 31));
  pintado(id, w / 2, (h - (grande ? 32 : 22)) / 2 + 2, lado, r.tranca ? 0 : cor[id], { alfa: r.tranca ? 0.55 : 1 });
  texto(r.nome, w / 2, nomeY, grande ? 17 : 13.5, { cor: r.tranca ? "#6d4d2d" : COR.madeira });
  if (r.tranca) cadeado(w / 2, h * 0.42, Math.min(36, h * 0.4), { treme });
  else if (dah) {
    g.fillStyle = COR.verde; g.strokeStyle = "#fff"; g.lineWidth = 2; g.beginPath(); g.arc(15, 15, 9.5, 0, 7); g.fill(); g.stroke();
    g.lineWidth = 2.6; g.lineCap = "round"; g.lineJoin = "round"; g.beginPath(); g.moveTo(10.6, 15.4); g.lineTo(14, 18.6); g.lineTo(19.6, 11.6); g.stroke();
  }
  if (mostra(id) > 0) selo(w - 17, 15, "×" + mostra(id));
  g.restore();
  zona(chave, x, y, w, h, () => {
    if (r.tranca) { ofi.tremeCarta[id] = 1; }
    trocaProjeto(id);
  }, puxaGaveta);
}

// ---------- discos das estações ----------
function barraMadeira(L) {
  const y = ALT - L.barra;
  let c = g.createLinearGradient(0, y, 0, ALT);
  c.addColorStop(0, "#c98a4c"); c.addColorStop(0.1, "#b57438"); c.addColorStop(1, "#8f5526");
  g.fillStyle = c; g.fillRect(0, y, LARG, L.barra + 40);
  g.fillStyle = "#4f2b12"; g.fillRect(0, y - 1.5, LARG, 3);
  g.strokeStyle = "rgba(90,50,20,.28)"; g.lineWidth = 1.2;
  for (const [a, b] of [[24, 6], [52, -5]]) { g.beginPath(); g.moveTo(0, y + a); g.bezierCurveTo(110, y + a + b, 230, y + a - b, 360, y + a + b * 0.5); g.stroke(); }
}
function barraEstacoes(L) {
  barraMadeira(L);
  const nomes = Object.keys(ESTACOES), y = ALT - L.barra + 29;
  nomes.concat("sair").forEach((e, i) => {
    const x = 36 + i * 72, id = "est_" + e, aceso = e === ofi.est, E = ESTACOES[e];
    disco(x, y, 22, E ? E.disco : "sair", { aceso, s: afunda(id) * (aceso ? 1.06 : 1), cheio: 1.42 });
    texto(E ? E.nome : "Sair", x, ALT - 13, 12.5, { cor: "#fff4dc", contorno: "#5a3115", grosso: 3 });
    if (E) {
      const prontas = trabalhos[e].filter(t => t.pronta).length, anda = trabalhos[e].find(t => !t.pronta);
      if (anda && !prontas) { g.strokeStyle = "#49b85a"; g.lineWidth = 3.4; g.lineCap = "round"; g.beginPath(); g.arc(x, y, 24.5, -1.57, -1.57 + 6.28 * prende(anda.t / anda.dur, 0.02, 1)); g.stroke(); }
      if (prontas) selo(x + 18, y - 17, String(prontas), COR.verde);
    }
    zona(id, x - 35, ALT - L.barra, 70, L.barra, () => { if (e === "sair") sairDaOficina(); else trocaEstacao(e); });
  });
}
