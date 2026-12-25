// O que a pessoa tem e o que dá para fazer. Receitas e tempos são os do jogo.
"use strict";

const NOME = {
  wood: "madeira", stone: "pedra", stick: "graveto", fiber: "fibra", crystal: "cristal", copper: "cobre", wheat: "trigo",
  hardwood: "madeira dura", fishing_line: "carretel", fabric: "tecido", yarn: "lã", plank: "tábua", brick: "tijolo",
};
const NOMES = {
  wood: "madeiras", stone: "pedras", stick: "gravetos", fiber: "fibras", crystal: "cristais", copper: "cobres", wheat: "trigos",
  hardwood: "madeiras duras", fishing_line: "carretéis", fabric: "tecidos", yarn: "lãs", plank: "tábuas", brick: "tijolos",
};
// de onde vem cada material: o botão do papel leva até lá
const ONDE = {
  wood: ["Ir ao Bosque", "bosque"], stone: ["Ir ao Bosque", "bosque"], hardwood: ["Ir ao Bosque", "bosque"],
  fiber: ["Ir ao Prado", "prado"], yarn: ["Ir ao Prado", "prado"], crystal: ["Ir à Caverna", "caverna"], copper: ["Ir à Caverna", "caverna"],
  wheat: ["Ir à horta", "horta"], fishing_line: ["Ir à banca", "banca"],
};

const RECEITA = {
  plank: { nome: "Tábua", pede: { wood: 3 }, seg: 120 },
  crate: { nome: "Caixote", pede: { plank: 3 }, seg: 600 },
  stick: { nome: "Gravetos", pede: { wood: 1 }, seg: 60, rende: 2 },
  chew: { nome: "Mordedor", pede: { stick: 3, wood: 1 }, seg: 300 },
  stool: { nome: "Banquinho", pede: { plank: 2, stick: 2 }, seg: 480 },
  birdhouse: { nome: "Casinha", pede: { plank: 2, stick: 2, brick: 1 }, seg: 900 },
  garden_fence: { nome: "Cerquinha", pede: { plank: 4, brick: 2 }, seg: 1200 },
  brick: { nome: "Tijolo", pede: { stone: 3 }, seg: 180 },
  rod_reel: { nome: "Vara", pede: { plank: 2, stick: 4, fishing_line: 1 }, seg: 900 },
  lantern: { nome: "Lanterna", pede: { plank: 1, brick: 2, pebble: 1 }, seg: 600, tranca: "Capítulo 17" },
  fabric: { nome: "Tecido", pede: { fiber: 3 }, seg: 900 },
  accessory_set: { nome: "Acessórios", pede: { fabric: 2, crystal: 1 }, seg: 1800 },
  braided_toy: { nome: "Corda trançada", pede: { fabric: 1, stick: 2 }, seg: 720 },
  topknot: { nome: "Lacinho", pede: { fabric: 1, yarn: 1 }, seg: 600 },
  flour: { nome: "Farinha", pede: { wheat: 3 }, seg: 300, rende: 2 },
};

const ESTACOES = {
  bancada: { nome: "Bancada", disco: "d_bancada", cena: "cena_oficina", quem: "vovo", chama: "Vovó", ferramenta: "martelo",
    faz: ["plank", "crate", "stick", "chew", "stool", "birdhouse", "garden_fence", "brick", "rod_reel", "lantern"] },
  atelie: { nome: "Ateliê", disco: "d_atelie", cena: "cena_atelie", quem: "artesa", chama: "Artesã", ferramenta: "agulha",
    faz: ["fabric", "braided_toy", "accessory_set"] },
  costura: { nome: "Costura", disco: "d_costura", cena: "cena_costura", quem: "nina", chama: "Nina", ferramenta: "agulha", faz: ["topknot"] },
  moinho: { nome: "Moinho", disco: "d_moinho", cena: "cena_moinho", quem: "vovo", chama: "Vovó", ferramenta: "po", faz: ["flour"] },
};
const estacaoDe = id => Object.keys(ESTACOES).find(e => ESTACOES[e].faz.includes(id));

const bolsa = { wood: 1, plank: 1, stone: 4, stick: 1, fiber: 1, wheat: 3 };
const quanto = id => bolsa[id] || 0;
const guarda = (id, n) => { bolsa[id] = quanto(id) + n; };
let dinheiro = 95, dinheiroVisto = 95, puloMoeda = 0;

let pedidos = [
  { peca: "crate", rosto: "r_feirante", quem: "Feirante", feito: 0, quer: 1, premio: 60 },
  { peca: "chew", rosto: "r_tiro", quem: "Tiro", feito: 0, quer: 1, premio: 20 },
  { peca: "braided_toy", rosto: "r_nina", quem: "Nina", feito: 0, quer: 1, premio: 45 },
];
const proximosPedidos = [
  { peca: "birdhouse", rosto: "r_nina", quem: "Nina", feito: 0, quer: 1, premio: 50 },
  { peca: "stool", rosto: "r_feirante", quem: "Feirante", feito: 0, quer: 2, premio: 70 },
  { peca: "garden_fence", rosto: "r_vovo", quem: "Vovó", feito: 0, quer: 1, premio: 80 },
  { peca: "crate", rosto: "r_feirante", quem: "Feirante", feito: 0, quer: 2, premio: 90 },
];

// quanto falta de cada coisa para fazer `n` vezes
function falta(id, n) {
  const f = {};
  for (const [m, q] of Object.entries(RECEITA[id].pede)) if (quanto(m) < q * (n || 1)) f[m] = q * (n || 1) - quanto(m);
  return f;
}
const dahParaFazer = id => !RECEITA[id].tranca && Object.keys(falta(id)).length === 0;

// "9:32", "45 s", "15 min": sempre o tempo do jogo, mesmo com o relógio do protótipo correndo
function tempoTexto(seg, cheio) {
  seg = Math.max(0, Math.ceil(seg));
  if (cheio) return seg >= 3600 ? (seg % 3600 ? Math.floor(seg / 3600) + "h" + String(Math.round(seg % 3600 / 60)).padStart(2, "0") : seg / 3600 + " h") : seg >= 60 ? Math.round(seg / 60) + " min" : seg + " s";
  if (seg >= 3600) return Math.floor(seg / 3600) + ":" + String(Math.floor(seg % 3600 / 60)).padStart(2, "0") + ":" + String(seg % 60).padStart(2, "0");
  return Math.floor(seg / 60) + ":" + String(seg % 60).padStart(2, "0");
}
// no protótipo o tempo corre rápido: 2 min viram uns 4 s, 1 h vira uns 14 s
const tempoRapido = seg => prende(2.4 + Math.sqrt(seg) * 0.19, 3.2, 14);
