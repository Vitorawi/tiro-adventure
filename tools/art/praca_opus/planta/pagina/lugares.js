// Conteúdo da planta: cada lugar da praça, onde fica, quando abre e o que tem.
// A grade é de quadras; i cresce para baixo e à direita na tela, j para baixo e à esquerda.
const LUGARES = [
  { id: "fonte", i: 0, j: 0, nome: "Fonte", titulo: "Largo da fonte", cap: 12,
    texto: "O meio de tudo, com o canto que você já viu: água, árvore amarela, banco e poste.",
    vivo: "Jogar uma moedinha por dia e ver o que volta." },
  { id: "portao", i: 1, j: 2, nome: "Portão", titulo: "Portão da rua", cap: 12,
    texto: "Por aqui se chega à praça, e daqui saem os passeios da cidade.",
    passeios: [["Volta na praça", "Cap. 12"], ["Rua das flores", "Cap. 13"], ["Feirinha da Vila", "Cap. 18"]] },
  { id: "nina", i: 0, j: 1, nome: "Nina", titulo: "Cantinho da Nina", cap: 13,
    texto: "O treino de hoje: Fala, Rola, Pula e Gira, com tapete, arco e cones.",
    vivo: "O Tiro treina ali mesmo, no mapa." },
  { id: "amigos", i: 1, j: 0, nome: "Amigos", titulo: "Gramado dos amigos", cap: 13,
    texto: "Pipoca, Fred, Mel, Bolota, Paçoca e Nuvem. Petiscos, corações e a Bolinha a dois.",
    vivo: "Cada amigo chega andando pela saída dele e corre na grama." },
  { id: "pet", i: 0, j: -1, nome: "Pet shop", titulo: "Pet shop", cap: 13,
    texto: "O único prédio da praça. Roupas, bolsinha de passeio e a mesa de costura ficam lá dentro.",
    vivo: "O toldo balança, a porta abre e a luz acende de noite." },
  { id: "trilha", i: -2, j: -1, nome: "Trilha", titulo: "Trilha do bosque", cap: 14,
    texto: "O caminho some entre as árvores e leva à Natureza.",
    passeios: [["Trilha do Bosque", "Cap. 14"], ["Caminho do Prado", "Aventureiro"], ["Clareira dos passarinhos", "Mocinho"]] },
  { id: "mirante", i: -1, j: -2, nome: "Mirante", titulo: "Subida do mirante", cap: 16,
    texto: "O ponto mais alto da praça, onde bate o sol da tarde.",
    passeios: [["Passeio ao pôr do sol", "Cap. 16"], ["Mirante da Praça", "Cap. 17"], ["Mirante do morro", "Adulto"]] },
  { id: "livre1", i: 2, j: 1, livre: true, cap: 19, ideia: "parquinho" },
  { id: "livre2", i: 1, j: -1, livre: true, cap: 20, ideia: "laguinho" },
  { id: "livre3", i: -1, j: 0, livre: true, cap: 21, ideia: "jardim" },
  { id: "livre4", i: -1, j: -1, livre: true, cap: 22, ideia: "coreto" },
  { id: "banco", i: 1, j: 1, nome: "Banco", titulo: "Banco da Praça", cap: 23,
    texto: "A obra que já existe, em três fases: o banco, o conforto e as boas-vindas.",
    vivo: "O Tiro sobe e descansa. Antes da obra é só um gramado com sombra." },
  { id: "piquenique", i: -1, j: 1, nome: "Piquenique", titulo: "Piquenique da turma", cap: 24,
    texto: "A segunda obra de hoje: o cantinho, a cesta e o encontro.",
    vivo: "A turma senta em volta da toalha e as bandeirinhas balançam." },
];

const IDEIAS = {
  parquinho: { nome: "Parquinho", texto: "Balanço e gangorra com um amigo. Você empurra com o dedo.", vivo: "É o que mais usa a física que você gostou." },
  laguinho: { nome: "Laguinho", texto: "Ponte, patinhos e barquinhos de papel para soltar na água.", vivo: "Os patos vão atrás do Tiro pela beira." },
  jardim: { nome: "Jardim da turma", titulo: "Jardim da turma", texto: "Cada amigo com três corações ganha um canteiro da cor dele.", vivo: "Quanto mais flor, mais borboleta." },
  coreto: { nome: "Coreto", texto: "O encontro da turma e um show de truques especial, com os amigos assistindo.", vivo: "As luzinhas acendem quando escurece." },
  pista: { nome: "Pista", titulo: "Pista de obstáculos", texto: "Salto, túnel e rampa para o Tiro correr com um amigo.", vivo: "Aproveita os pulos que já existem nos passeios." },
};

const NOVIDADE = {
  12: "Abre a praça: portão e fonte", 13: "Chegam a Nina, os amigos e o pet shop", 14: "Abre a trilha do bosque",
  15: "A Mel chega para brincar", 16: "Abre a subida do mirante", 17: "Novo passeio no mirante", 18: "Novo passeio no portão",
  19: "Primeiro espaço novo", 20: "Segundo espaço novo", 21: "Terceiro espaço novo", 22: "Quarto espaço novo",
  23: "O Banco da Praça", 24: "O piquenique: praça completa",
};
