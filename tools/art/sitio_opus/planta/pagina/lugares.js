// O Sítio por áreas. x cresce para baixo e para a direita na tela; z, para baixo e para a esquerda.
// fase: 0 = começo do jogo, 1 = tudo que o jogo já tem hoje, 2 = o sítio crescido.
const LUGARES = [
  { id: "casa", x: -200, z: -215, y: 345, zoom: 1, desde: 0, nome: "Casa da vovó", cap: "Capítulo 1",
    texto: "O coração do sítio. Da varanda já se pisa na horta.", cresce: "Não cresce. É o ponto que nunca muda de lugar." },
  { id: "horta", x: 270, z: 270, y: 70, zoom: .95, desde: 0, nome: "Horta", cap: "Capítulo 1",
    texto: ["Começa com 2 canteiros, na porta da casa.", "Os 9 canteiros de hoje, num quadro só, na porta da casa.", "Quatro quadros de 9 canteiros, com o poço no meio."],
    cresce: "Ganha um quadro inteiro por vez, sempre para a frente. O próximo já está marcado." },
  { id: "vender", x: 200, z: -235, y: 185, zoom: 1, desde: 0, nome: "Vender", cap: ["Capítulo 2", "Capítulos 2 e 3", "Capítulos 2 e 3"],
    texto: ["A banca da vovó, do lado da horta.", "A banca da vovó e, do lado, o Feirante com a barraca dele.", "A banca da vovó e, do lado, o Feirante com a barraca dele."],
    cresce: "Sobra gramado para mais uma barraca." },
  { id: "feirante", x: 400, z: -110, y: -25, zoom: 1.1, desde: 1, perto: true, nome: "Feirante", cap: "Capítulo 3",
    texto: "O comerciante chega pela ponte da estrada, com a barraca e o burrinho.", cresce: "Fica sempre aqui, no caminho de quem entra no sítio." },
  { id: "guardar", x: -600, z: 780, y: 230, zoom: .78, desde: 1, nome: "Guardar", cap: "Capítulos 2 e 15",
    texto: "Silo e armazém num pátio só deles, mais longe da casa.", cresce: "Já tem base pronta para mais silos, e o armazém fica mais comprido." },
  { id: "animais", x: -800, z: -1420, y: 215, zoom: .55, desde: 1, nome: "Animais", cap: "Capítulos 4 e 16",
    texto: "Do outro lado do rio: galinheiro, curral e lotes já cercados.", cresce: "Cada cercado estica para trás, e bicho novo ganha o próximo lote." },
  { id: "producao", x: -1290, z: -40, y: 190, zoom: .6, desde: 1, nome: "Produção", cap: "Capítulos 15 e 18",
    texto: "Uma rua só de oficinas: bancada, queijaria e o moinho no fim.", cresce: "O outro lado da rua já tem os lotes prontos para as próximas." },
  { id: "estufa", x: 1060, z: -330, y: 110, zoom: .85, desde: 1, nome: "Pomar e estufa", cap: "Capítulo 7 e depois",
    texto: "O que se colhe fora da horta: macieira, bananeira e as plantas delicadas.", cresce: "As mudinhas ali embaixo já marcam as próximas árvores." },
  { id: "lagoa", x: 1540, z: -280, y: 60, zoom: .8, desde: 1, nome: "Lagoa", cap: "Capítulo 6",
    texto: "O rio corta o sítio inteiro e termina aqui, com o píer para pescar.", cresce: "Sobra margem para um segundo píer." },
  { id: "tiro", x: 0, z: 1450, y: 150, zoom: .75, desde: 1, nome: "Cantinho do Tiro", cap: "Capítulos 5 e 10",
    texto: "O quintal de brincar e o palco de truques, com espaço para correr.", cresce: "Cabem brinquedos novos no gramado." },
];
const FASES = ["Começo do jogo", "Tudo de hoje", "Sítio crescido"];
const FRASES = ["Só o que já dá para usar. O resto é campo florido.", "Cada coisa na sua área, com lotes já prontos para crescer.", "Mais horta, mais bichos e oficinas novas, e ainda sobra lote."];
// o rio, de uma ponta à outra do terreno, e as estradinhas de terra
const RIO = [[-2560, -840], [-2100, -900], [-1600, -850], [-1100, -915], [-650, -930], [-150, -880], [350, -930], [760, -880], [1120, -745], [1380, -500], [1560, -260], [1720, -60], [2160, 120]];
const PONTES = [[-650, 1], [760, 0]]; // [x, desde]
const ESTRADAS = [ // [desde, até, largura, pontos]
  [0, 2, 96, [[-60, 10], [60, -55], [760, -55]]], [1, 2, 92, [[-60, 40], [-1980, 40]]], [0, 2, 92, [[760, -55], [760, -1090], [900, -1250], [1330, -1470]]],
  [1, 2, 84, [[-60, 20], [-75, 700], [-60, 1160], [130, 1330]]], [1, 2, 84, [[-60, 780], [-420, 780]]], [1, 2, 84, [[-650, 40], [-650, -1130]]], [1, 2, 84, [[-2200, -1130], [40, -1130]]],
  [1, 2, 84, [[760, -55], [1190, -55], [1330, -115]]], [2, 2, 78, [[577, -30], [577, 1150]]], [2, 2, 78, [[-60, 577], [1150, 577]]],
];
// lotes já preparados: [desde, até, x, z, largura, fundo, desenho da plaquinha]
const LOTES = [
  [1, 1, 888, 268, 512, 512, "cenoura"],
  [1, 1, -1010, 290, 250, 230, "martelo"], [1, 1, -1420, 290, 250, 230, "martelo"], [2, 2, -1810, 280, 250, 230, "martelo"],
  [1, 1, -1500, -1420, 380, 360, "pata"], [1, 2, -2010, -1420, 380, 360, "pata"], [1, 1, -700, 610, 170, 170, "caixa"], [2, 2, -860, 610, 150, 150, "caixa"],
];
const CAMPOS = [[12, 632, 512, 512], [632, 632, 512, 512]]; // por onde a horta segue depois
// por onde o Tiro anda
const NOS = { porta: [-200, 30], a: [-60, 20], a2: [70, -55], v: [350, -55], b: [760, -55], c: [-650, 40], d: [-1290, 40], d2: [-1800, 40], e: [760, -1050], f: [-650, -1130], fa: [-920, -1130], fb: [-200, -1130], h2: [-65, 270], g: [-70, 780], g2: [-400, 780], h: [-60, 1160], i: [120, 1330], j: [1180, -55], k: [1330, -115] };
const TRECHOS = [["d2", "d", "c", "porta", "a", "a2", "v", "b", "j", "k"], ["b", "e"], ["c", "f"], ["fa", "f", "fb"], ["a", "h2", "g", "h", "i"], ["g", "g2"]];
const PERTO = { casa: "porta", horta: "h2", vender: "a2", feirante: "v", guardar: "g2", animais: "f", producao: "d", estufa: "j", lagoa: "k", tiro: "i" };
