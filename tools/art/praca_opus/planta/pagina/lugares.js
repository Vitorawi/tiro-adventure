// Conteúdo da planta: cada lugar da praça, onde fica (x, z), quando abre e o que tem.
// x cresce para baixo e à direita na tela, z para baixo e à esquerda. "primeira" = aparece na tela de abertura.
const LUGARES = [
  { id: "fonte", x: 0, z: 0, primeira: true, nome: "Fonte", titulo: "Fonte", cap: 12,
    texto: "O meio da praça. O Banco da Praça (capítulo 23) fica aqui ao lado, em vez de ganhar um canto só dele.",
    vivo: "Jogar uma moedinha por dia e ver o que volta." },
  { id: "amigos", x: 610, z: 300, primeira: true, baixo: -8, nome: "Amigos", titulo: "Gramado dos amigos", cap: 13,
    texto: "Os amigos brincam soltos na grama, logo na abertura. A Nina e o treino dela ficam na beirada, junto deles.",
    vivo: "Só aparecem os amigos que vieram no dia, dois ou três." },
  { id: "portao", x: 580, z: 660, primeira: true, nome: "Portão", titulo: "Portão da rua", cap: 12,
    texto: "Embaixo, perto do polegar. Um toque e o passeio começa.",
    passeios: [["Volta na praça", "Cap. 12"], ["Rua das flores", "Cap. 13"], ["Feirinha da Vila", "Cap. 18"]] },
  { id: "pet", x: -130, z: -880, baixo: -8, nome: "Pet shop", titulo: "Pet shop", cap: 13,
    texto: "O único prédio, lá atrás. Roupas, bolsinha e costura ficam dentro.",
    vivo: "O toldo balança e a luz acende de noite." },
  { id: "piquenique", x: -640, z: -640, baixo: -8, nome: "Piquenique", titulo: "Piquenique da turma", cap: 24,
    texto: "Só uma toalha na grama, sem cerca. Antes da obra é gramado aberto.",
    vivo: "A turma senta em volta e as bandeirinhas balançam." },
  { id: "trilha", x: -1180, z: -480, baixo: -8, nome: "Trilha", titulo: "Trilha do bosque", cap: 14,
    texto: "O caminho some entre as árvores e leva à Natureza.",
    passeios: [["Trilha do Bosque", "Cap. 14"], ["Caminho do Prado", "Aventureiro"], ["Clareira dos passarinhos", "Mocinho"]] },
  { id: "mirante", x: -1030, z: -1180, baixo: -8, nome: "Mirante", titulo: "Subida do mirante", cap: 16,
    texto: "O ponto mais alto, no fundo da praça.",
    passeios: [["Passeio ao pôr do sol", "Cap. 16"], ["Mirante da Praça", "Cap. 17"], ["Mirante do morro", "Adulto"]] },
  { id: "livre1", x: -450, z: 480, baixo: -8, livre: true, ideia: "vazio" },
  { id: "livre2", x: 480, z: -450, baixo: -8, livre: true, ideia: "vazio" },
];

const IDEIAS = {
  vazio: { nome: "Grama", titulo: "Espaço livre", texto: "Fica só gramado até você querer algo novo. Toque numa ideia para ver como ficaria." },
  parquinho: { nome: "Parquinho", texto: "Balanço e gangorra com um amigo. Você empurra com o dedo." },
  laguinho: { nome: "Laguinho", texto: "Ponte, patinhos e barquinhos de papel para soltar na água." },
  jardim: { nome: "Jardim", titulo: "Jardim da turma", texto: "Cada amigo com três corações ganha um canteiro da cor dele." },
  coreto: { nome: "Coreto", texto: "O encontro da turma e um show de truques especial." },
  pista: { nome: "Pista", titulo: "Pista de obstáculos", texto: "Salto, túnel e rampa para o Tiro correr com um amigo." },
};

// Pontos dos caminhos: servem para pintar o piso e para o Tiro andar.
const NOS = { saida: [580, 780], av2: [460, 620], av1: [310, 420], grama: [470, 330], l1: [-335, 340], l2: [350, -330],
  p1: [-20, -560], pet: [-96, -770], c1: [-420, -400], piq: [-560, -545], t1: [-660, -375], t2: [-880, -375], trilha: [-1000, -400],
  m1: [-395, -650], m2: [-500, -900], m3: [-790, -960], mirante: [-1050, -900] };
for (let k = 0; k < 8; k++) NOS["a" + k] = [Math.cos(k * Math.PI / 4) * 315, Math.sin(k * Math.PI / 4) * 315];
const TRECHOS = [["a1", "av1", "av2", "saida"], ["av1", "grama"], ["a3", "l1"], ["a7", "l2"], ["a6", "p1", "pet"], ["a5", "c1", "piq"],
  ["c1", "t1", "t2", "trilha"], ["c1", "m1", "m2", "m3", "mirante"], ["a0", "a1", "a2", "a3", "a4", "a5", "a6", "a7", "a0"]];
const PERTO = { fonte: "a1", amigos: "grama", portao: "saida", pet: "pet", piquenique: "piq", trilha: "trilha", mirante: "mirante", livre1: "l1", livre2: "l2" };
