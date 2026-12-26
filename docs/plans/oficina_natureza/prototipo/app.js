// O relógio, a passagem de um lugar para o outro e o começo de tudo.
"use strict";

let viagem = null, aviso = null, agenda = [], comecou = false, dicaAlfa = 0;
function setTimeoutJogo(seg, faz) { agenda.push({ t: seg, faz }); }
function avisa(s) { aviso = { s, t: 0 }; }

// ---------- a passagem: a janela de um lugar cresce até virar o outro ----------
function abrePassagem(fora, dentro, janela, dir) {
  if (viagem) return;
  viagem = { fora, dentro, janela, dir, t: 0 };
  zonas = []; dedo = null; fala = null; aviso = null;
  const vai = cenas[dir > 0 ? dentro : fora];
  if (vai.entra) vai.entra();
}
function entraNaOficina() { ofi.nasceu = T + 0.9; abrePassagem("sitio", "oficina", cenas.sitio.janela(), 1); }
function sairDaOficina() { abrePassagem("sitio", "oficina", cenas.sitio.janela(), -1); }
// de um mundo para o outro as nuvens passam na frente, como no jogo
function viaja(fora, dentro) {
  if (viagem) return;
  viagem = { fora, dentro, dir: 1, t: 0, nuvens: true };
  zonas = []; dedo = null; fala = null; aviso = null;
}
function vaiANatureza(lugar) { nat.abreAo = lugar; viaja("oficina", "natureza"); }
function voltaParaBancada() { ofi.nasceu = T + 0.9; nat.lugar = null; viaja("natureza", "oficina"); }
function chegouNaOficina() {
  // quem ajuda entrega o que foi buscado, e cada coisa entra no seu quadradinho
  const L = leiaute(), casas = encaixes(ofi.proj, L).filter(e => !e.tem);
  let i = 0;
  for (const m of Object.keys(bolsa)) {
    const n = quanto(m) - mostra(m);
    for (let q = 0; q < n; q++) {
      const casa = casas.find(e => e.m === m && !e.usada);
      if (casa) casa.usada = true;
      voa({ img: "i_" + m, de: { x: 62, y: L.mesaY - 34 }, para: casa ? { x: casa.x, y: casa.y } : { x: L.papel.x + L.papel.w / 2, y: L.papel.y + L.papel.h * 0.4 },
        lado0: 26, lado1: casa ? casa.lado : 24, arco: 54, dura: 0.6, espera: 0.1 + i++ * 0.075, gira: 3,
        chega: () => { guardaVisto(m, 1); ofi.somaPapel = 1; if (casa) solta(casa.x, casa.y, 3, { tipo: "estrela", forca: 60, lado: 3.5 }); } });
    }
  }
}
function passaViagem(dt) {
  if (!viagem) return;
  viagem.t += dt / (calmo ? 0.3 : viagem.nuvens ? 1.25 : 1.15);
  if (viagem.nuvens && !viagem.trocou && viagem.t >= 0.5) { viagem.trocou = true; if (cenas[viagem.dentro].entra) cenas[viagem.dentro].entra(); }
  if (viagem.t < 1) return;
  cena = viagem.dir > 0 ? viagem.dentro : viagem.fora;
  viagem = null; ultimoToque = T;
  if (cena === "oficina") chegouNaOficina();
  if (cenas[cena].chega) cenas[cena].chega();
}
function pintaNuvens() {
  const v = viagem, junta = v.t < 0.5 ? suave(v.t / 0.44) : 1 - suave((v.t - 0.56) / 0.44);
  cenas[v.t < 0.5 ? v.fora : v.dentro].pinta(v.t < 0.5 ? 1 - suave(v.t / 0.3) : suave((v.t - 0.74) / 0.26));
  g.fillStyle = "#f3e6e6"; g.globalAlpha = prende((junta - 0.72) / 0.28, 0, 1); g.fillRect(0, 0, LARG, ALT); g.globalAlpha = 1;
  for (let i = 0; i < 16; i++) {
    const lado = i % 2 ? 1 : -1, linha = Math.floor(i / 2), w = 330 + (i * 37) % 90, y = (linha + 0.4) / 8 * ALT * 1.08 + (i % 3) * 14 - 30;
    const perto = lado * (52 + (i * 23) % 46), longe = lado * (400 + (i * 31) % 90), x = 180 + mistura(longe, perto, prende(junta * 1.15 - linha * 0.012, 0, 1));
    cabe("nuvem" + (1 + i % 3), x, y, w, { vira: i % 4 > 1 });
  }
}
function pintaViagem() {
  if (viagem.nuvens) { pintaNuvens(); return; }
  const v = viagem, q = v.dir > 0 ? v.t : 1 - v.t;            // 0 = de fora, 1 = já dentro
  const a = suave(prende((q - 0.16) / 0.62, 0, 1)), j = v.janela;
  const uiFora = 1 - suave(prende(q / 0.24, 0, 1)), uiDentro = suave(prende((q - 0.76) / 0.24, 0, 1));
  const Z = Math.pow(Math.max(LARG / j.w, ALT / j.h) * 1.06, a), cx = j.x + j.w / 2, cy = j.y + j.h / 2;
  const px = mistura(cx, LARG / 2, suave(a)), py = mistura(cy, ALT / 2, suave(a));
  const w = j.w * Z, h = j.h * Z, x = px - w / 2, y = py - h / 2;
  if (a < 1) {
    g.save(); g.translate(px, py); g.scale(Z, Z); g.translate(-cx, -cy);
    cenas[v.fora].pinta(uiFora); g.restore();
  }
  if (a <= 0) return;
  // a parte da janela que aparece na tela recebe o lugar inteiro, do tamanho que cabe
  const x0 = Math.max(0, x), y0 = Math.max(0, y), x1 = Math.min(LARG, x + w), y1 = Math.min(ALT, y + h);
  const s = Math.max((x1 - x0) / LARG, (y1 - y0) / ALT), mx = (x0 + x1) / 2, my = (y0 + y1) / 2;
  g.save();
  g.globalAlpha = prende(a / 0.12, 0, 1);
  if (a < 1) { caixa(x, y, w, h, j.r * Z * (1 - a)); g.clip(); }
  // enquanto a janela é pequena, mostra o melhor pedaço do lugar
  const alto = (y1 - y0) / s / 2, foco = prende((cenas[v.dentro].foco ? cenas[v.dentro].foco() : ALT / 2), alto, ALT - alto);
  g.translate(mx, my); g.scale(s, s); g.translate(-LARG / 2, -foco);
  cenas[v.dentro].pinta(uiDentro);
  g.restore();
}

// ---------- quadro ----------
function passo(dt) {
  T += dt;
  puloMoeda = segue(puloMoeda, 0, 8, dt);
  if (fala) { fala.t += dt; if (fala.t > fala.dura + 0.2) fala = null; }
  if (aviso) { aviso.t += dt; if (aviso.t > 2.6) aviso = null; }
  for (const a of agenda) a.t -= dt;
  const prontos = agenda.filter(a => a.t <= 0); agenda = agenda.filter(a => a.t > 0); prontos.forEach(a => a.faz());
  passaTrabalhos(dt); passaCastores(dt);
  cenas[cena].passa(dt);
  if (viagem) cenas[cena === viagem.fora ? viagem.dentro : viagem.fora].passa(dt);
  passaToques(dt); passaVoos(dt); passaViagem(dt);
  if (cena === "oficina" && !viagem && !voos.length) for (const m in bolsa) visto[m] = bolsa[m];
}
function pinta() {
  g.setTransform(ESC, 0, 0, ESC, 0, 0);
  g.imageSmoothingQuality = "high";
  zonas = [];
  if (viagem) { pintaViagem(); zonas = []; }
  else {
    cenas[cena].pinta(1);
    pintaVoos();
    // parado um pouquinho, a mãozinha mostra o próximo toque
    const alvo = !dedo && T - ultimoToque > 2.4 ? (cenas[cena].guiaBalao && cenas[cena].guiaBalao()) || cenas[cena].guia() : null;
    dicaAlfa = alvo ? Math.min(1, dicaAlfa + 0.09) : 0;
    if (alvo) maozinha(alvo.x, alvo.y, { alfa: dicaAlfa });
  }
  if (aviso) {
    const a = Math.min(1, aviso.t * 6, (2.6 - aviso.t) * 5), w = mede(aviso.s, 14.5, 600) + 34, y = cena === "oficina" ? leiaute().palco - 24 : cena === "natureza" ? (nat.lugar ? 204 : 218) : ALT - 110;
    g.save(); g.globalAlpha = a; pilula(180 - w / 2, y - 16 + (1 - a) * 8, w, 32, "rgba(255,248,234,.97)", "#7a4b22", 2);
    texto(aviso.s, 180, y + 1 + (1 - a) * 8, 14.5, { cor: COR.madeira }); g.restore();
  }
}
let antes = 0, lento = 0, prova = 0;
function roda(agora) {
  requestAnimationFrame(roda);
  const dt = Math.min(0.05, (agora - antes) / 1000 || 0.016); antes = agora;
  // aparelho lento: experimenta menos nitidez; se não ajudar (tela travada em 30 quadros), volta à nitidez cheia
  if (comecou && T > 1.5 && prova !== Infinity) {
    lento = segue(lento, dt > 0.024 ? 1 : 0, 1.5, dt);
    if (!prova && lento > 0.75 && devicePixelRatio > 2) { prova = T; lento = 0.5; nitidez = 2; mudaTamanho(); }
    else if (prova && T - prova > 3) { if (lento > 0.6) { nitidez = 3; mudaTamanho(); } prova = Infinity; }
  }
  passo(dt); pinta();
}

async function comeca0() {
  const itens = new Set(["hardwood"]);
  for (const [id, r] of Object.entries(RECEITA)) { itens.add(id); Object.keys(r.pede).forEach(m => itens.add(m)); }
  const nomes = [...itens].flatMap(i => ["i_" + i, "p_" + i]).concat(
    ["bosque", "sitio", "martelo", "serrote", "agulha", "naveta", "colher", "galhos", "tronco", "riacho", "carvalho", "toca", "gruta", "pedreira", "pedra_grande", "capim", "arvore_verde", "margaridas", "buxo_grande", "ic_natureza", "nuvem1", "nuvem2", "nuvem3",
      "caixa", "cartao", "cartao_ouro", "disco", "disco_on", "barra", "soquete", "rotulo", "placa_volta", "estrela", "folha1", "folha2",
      "moeda", "mao", "cad_corpo", "cad_arco", "brilho", "b_verde", "b_laranja", "engrenagem", "aba_tiro", "aba_mapa", "aba_missoes", "aba_mochila", "sair", "bilhete", "bilhete_ouro"],
    ["parado", "corre", "ergue", "bate", "festa", "dorme", "acena", "leva", "cara"].map(n => "c_" + n), ["vovo", "feirante", "nina", "tiro"].map(n => "r_" + n),
    Object.values(ESTACOES).flatMap(e => [e.cena, e.disco, e.quem]));
  mudaTamanho();
  await Promise.all([carrega([...new Set(nomes)]), 
    // sem a letra certa a página abre do mesmo jeito
    ...["600 20px Fredoka", "800 14px Nunito"].map(f => document.fonts.load(f).catch(() => {}))]);
  document.getElementById("espera").remove();
  comecou = true; ultimoToque = -1;
  ofi.nasceu = -1;
  avisa("Protótipo: aqui o tempo corre rápido");
  if (new URLSearchParams(location.search).has("manual")) { passo(0.016); pinta(); return; }
  requestAnimationFrame(roda);
}
// para conferir quadro a quadro
window.__proto = {
  nomes: () => Object.keys(IMG),
  passo(seg, dt) { dt = dt || 1 / 60; for (let t = 0; t < seg - 1e-6; t += dt) { passo(dt); pinta(); } },
  toca(x, y) { desce(x, y); passo(0.03); pinta(); sobe(); passo(0.016); pinta(); },
  id(nome) { const z = zonas.filter(q => q.id === nome).pop(); return z ? { x: z.x + z.w / 2, y: z.y + z.h / 2, w: z.w, h: z.h } : null; },
  estado() { return { cena, viagem: !!viagem, bolsa: Object.assign({}, bolsa), visto: Object.assign({}, visto), dinheiro, proj: ofi.proj, volta: ofi.volta, est: ofi.est, trabalhos: JSON.parse(JSON.stringify(trabalhos)), castores: castores.map(c => c.lugar + c.nivel + ":" + c.faz), menu: nat.lugar, zonas: zonas.map(z => z.id), ALT, nitidez }; },
};
comeca0();
