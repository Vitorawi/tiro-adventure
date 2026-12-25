// O que a pessoa tem e o que dá para fazer. Receitas e tempos são os do jogo.
"use strict";

const NOME = {
  wood: "madeira", stone: "pedra", stick: "graveto", fiber: "fibra", crystal: "cristal", copper: "cobre", wheat: "trigo",
  hardwood: "madeira dura", fishing_line: "carretel", fabric: "tecido", yarn: "novelo", plank: "tábua", brick: "tijolo",
  ribbon: "fita", bolt: "parafuso", wildflower: "flor", river_shell: "conchinha", color_button: "botão", bird_feather: "pena",
  golden_leaf: "folha dourada", moon_pebble: "pedra da lua", shiny_pebble: "pedra brilhante",
};
const NOMES = {
  wood: "madeiras", stone: "pedras", stick: "gravetos", fiber: "fibras", plank: "tábuas", brick: "tijolos", hardwood: "madeiras duras",
};
// nome curto, para caber no quadradinho da ficha
const CURTO = {
  wood: "Madeira", stone: "Pedra", stick: "Graveto", fiber: "Fibra", crystal: "Cristal", copper: "Cobre", wheat: "Trigo", hardwood: "Madeira dura",
  fishing_line: "Carretel", fabric: "Tecido", yarn: "Novelo", plank: "Tábua", brick: "Tijolo", ribbon: "Fita", bolt: "Parafuso", wildflower: "Flor",
  river_shell: "Concha", color_button: "Botão", bird_feather: "Pena", golden_leaf: "Folha", moon_pebble: "Pedrinha", shiny_pebble: "Pedrinha",
};
// de onde vem cada material: o botão da ficha leva até lá
const PASSEIO = ["Ir passear", "praca"], BUSCA = lugar => ["Buscar", lugar];
const ONDE = {
  wood: BUSCA("bosque"), stone: BUSCA("bosque"), hardwood: BUSCA("bosque"), crystal: BUSCA("caverna"), copper: BUSCA("caverna"), fiber: BUSCA("prado"),
  wheat: ["Ir à horta", "horta"], fishing_line: ["Ir à banca", "banca"],
  yarn: PASSEIO, ribbon: PASSEIO, bolt: PASSEIO, wildflower: PASSEIO, river_shell: PASSEIO, color_button: PASSEIO,
  bird_feather: PASSEIO, golden_leaf: PASSEIO, moon_pebble: PASSEIO, shiny_pebble: PASSEIO,
};

const RECEITA = {
  // bancada
  plank: { nome: "Tábua", pede: { wood: 3 }, seg: 120 },
  crate: { nome: "Caixote", pede: { plank: 3 }, seg: 600 },
  stick: { nome: "Gravetos", pede: { wood: 1 }, seg: 60, rende: 2 },
  chew: { nome: "Mordedor", pede: { stick: 3, wood: 1 }, seg: 300 },
  brick: { nome: "Tijolo", pede: { stone: 3 }, seg: 180 },
  stool: { nome: "Banquinho", pede: { plank: 2, stick: 2 }, seg: 480 },
  birdhouse: { nome: "Casinha", pede: { plank: 2, stick: 2, brick: 1 }, seg: 900 },
  garden_fence: { nome: "Cerquinha", pede: { plank: 4, brick: 2 }, seg: 1200 },
  rod_reel: { nome: "Vara", pede: { plank: 2, stick: 4, fishing_line: 1 }, seg: 900 },
  brush: { nome: "Escova", pede: { plank: 1, fiber: 2 }, seg: 600 },
  braided_toy: { nome: "Corda", pede: { fabric: 1, stick: 2 }, seg: 720 },
  sinker: { nome: "Chumbada", pede: { stone: 3, fiber: 1 }, seg: 120 },
  swivel: { nome: "Girador", pede: { bolt: 1, copper: 1 }, seg: 180 },
  lantern: { nome: "Lanterna", pede: { plank: 1, brick: 2, shiny_pebble: 1 }, seg: 600, tranca: "Capítulo 17" },
  bait_lure: { nome: "Isca", pede: { copper: 1, stick: 1 }, seg: 120, tranca: "Vara nova" },
  steel_line: { nome: "Linha de aço", pede: { copper: 3 }, seg: 300, tranca: "Vara nova" },
  // ateliê
  fabric: { nome: "Tecido", pede: { fiber: 3 }, seg: 900 },
  accessory_set: { nome: "Acessórios", pede: { fabric: 2, crystal: 1 }, seg: 1800 },
  // costura
  flower_crown: { nome: "Coroa", pede: { wildflower: 3, ribbon: 1 }, seg: 300 },
  shell_collar: { nome: "Coleira", pede: { river_shell: 4, ribbon: 1 }, seg: 480 },
  sweater: { nome: "Suéter", pede: { yarn: 4, color_button: 2 }, seg: 600 },
  hat: { nome: "Chapéu", pede: { bird_feather: 2, yarn: 2, stick: 1 }, seg: 600 },
  topknot: { nome: "Lacinho", pede: { fabric: 1, ribbon: 2 }, seg: 600 },
  cape: { nome: "Capa dourada", pede: { golden_leaf: 3, yarn: 2, moon_pebble: 1 }, seg: 1200, tranca: "Capítulo 20" },
  // moinho
  flour: { nome: "Farinha", pede: { wheat: 3 }, seg: 300, rende: 2 },
};

// Toda estação de fazer coisas usa a mesma tela: muda o cenário, quem ajuda, a ferramenta e os desenhos da gaveta.
const ESTACOES = {
  bancada: { nome: "Bancada", disco: "d_bancada", cena: "cena_oficina", quem: "vovo", ferramenta: "martelo", lugares: 2,
    faz: ["plank", "crate", "stick", "chew", "brick", "stool", "birdhouse", "garden_fence", "rod_reel", "brush", "braided_toy", "sinker", "swivel", "lantern", "bait_lure", "steel_line"] },
  atelie: { nome: "Ateliê", disco: "d_atelie", cena: "cena_atelie", quem: "artesa", ferramenta: "naveta", lugares: 2, mais: 80, faz: ["fabric", "accessory_set"] },
  costura: { nome: "Costura", disco: "d_costura", cena: "cena_costura", quem: "nina", ferramenta: "agulha", lugares: 1,
    faz: ["flower_crown", "shell_collar", "sweater", "hat", "topknot", "cape"] },
  moinho: { nome: "Moinho", disco: "d_moinho", cena: "cena_moinho", quem: "vovo", ferramenta: "po", lugares: 2, faz: ["flour"] },
};
const estacaoDe = id => Object.keys(ESTACOES).find(e => ESTACOES[e].faz.includes(id));

// `bolsa` é o que a pessoa tem; `visto` é o que a tela mostra, e só alcança a bolsa quando a coisa chega voando
const bolsa = { wood: 1, plank: 1, stone: 4, stick: 1, fiber: 4, wheat: 3, wildflower: 3, ribbon: 1, yarn: 2, river_shell: 2, color_button: 1, bird_feather: 1 };
const visto = Object.assign({}, bolsa);
const quanto = id => bolsa[id] || 0, mostra = id => visto[id] || 0;
const guarda = (id, n) => { bolsa[id] = quanto(id) + n; };
const guardaVisto = (id, n) => { visto[id] = Math.max(0, mostra(id) + n); };
let dinheiro = 95, dinheiroVisto = 95, puloMoeda = 0;

let pedidos = [
  { peca: "crate", rosto: "r_feirante", feito: 0, quer: 1, premio: 60 },
  { peca: "chew", rosto: "r_tiro", feito: 0, quer: 1, premio: 20 },
  { peca: "flower_crown", rosto: "r_nina", feito: 0, quer: 1, premio: 45 },
];
const proximosPedidos = [
  { peca: "birdhouse", rosto: "r_nina", feito: 0, quer: 1, premio: 50 },
  { peca: "stool", rosto: "r_feirante", feito: 0, quer: 2, premio: 70 },
  { peca: "garden_fence", rosto: "r_vovo", feito: 0, quer: 1, premio: 80 },
  { peca: "crate", rosto: "r_feirante", feito: 0, quer: 2, premio: 90 },
];

// quanto falta de cada coisa para fazer `n` vezes
function falta(id, n) {
  const f = {};
  for (const [m, q] of Object.entries(RECEITA[id].pede)) if (quanto(m) < q * (n || 1)) f[m] = q * (n || 1) - quanto(m);
  return f;
}
const dahParaFazer = id => !RECEITA[id].tranca && Object.keys(falta(id)).length === 0;
// quantas vezes dá para fazer com o que tem agora
const quantasVezes = id => Math.min(...Object.entries(RECEITA[id].pede).map(([m, q]) => Math.floor(quanto(m) / q)));
// de 0 a 1: que parte das coisas já está à mão. É quanto do desenho a lápis já ganhou cor.
function parteQueTem(id) {
  let tem = 0, total = 0;
  for (const [m, q] of Object.entries(RECEITA[id].pede)) { tem += Math.min(q, mostra(m)); total += q; }
  return tem / total;
}

// "9:32", "45 s", "15 min": sempre o tempo do jogo, mesmo com o relógio do protótipo correndo
function tempoTexto(seg, cheio) {
  seg = Math.max(0, Math.ceil(seg));
  if (cheio) return seg >= 3600 ? (seg % 3600 ? Math.floor(seg / 3600) + "h" + String(Math.round(seg % 3600 / 60)).padStart(2, "0") : seg / 3600 + " h") : seg >= 60 ? Math.round(seg / 60) + " min" : seg + " s";
  if (seg >= 3600) return Math.floor(seg / 3600) + ":" + String(Math.floor(seg % 3600 / 60)).padStart(2, "0") + ":" + String(seg % 60).padStart(2, "0");
  return Math.floor(seg / 60) + ":" + String(seg % 60).padStart(2, "0");
}
// no protótipo o tempo corre rápido: 2 min viram uns 4 s, 1 h vira uns 14 s
const tempoRapido = seg => prende(2.4 + Math.sqrt(seg) * 0.19, 3.2, 14);
