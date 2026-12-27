// O Sítio por áreas. x cresce para baixo e para a direita na tela; z, para baixo e para a esquerda.
// fase: 0 = começo do jogo, 1 = tudo que o jogo já tem hoje, 2 = o sítio crescido.
const LUGARES = [
  { id: "casa", x: -200, z: -215, y: 275, zoom: 1, desde: 0, nome: "Casa da vovó", cap: "Capítulo 1",
    texto: "O coração do sítio. Da varanda já se pisa na horta.", cresce: "Não cresce. É o ponto que nunca muda de lugar." },
  { id: "horta", x: 270, z: 270, y: 70, zoom: .95, desde: 0, nome: "Horta", cap: "Capítulo 1",
    texto: ["Começa com 2 canteiros, na porta da casa.", "Os 9 canteiros de hoje, num quadro só, na porta da casa.", "Quatro quadros de 9 canteiros, com o poço no meio."],
    cresce: "Ganha um quadro inteiro por vez, sempre para a frente. O próximo já está marcado." },
  { id: "vender", x: 360, z: -165, y: 215, soPerto: true, zoom: 1, desde: 0, nome: "Vender", cap: "Capítulo 2",
    texto: "A banca da vovó, do lado da horta: colheu, vendeu.", cresce: "Sobra gramado para uma banca maior." },
  { id: "jardim", x: 120, z: -590, y: 165, longe: [180, 0, -530], zoom: 1.1, desde: 0, nome: "Jardim", cap: "Ideia nova",
    texto: ["Dois canteirinhos redondos de flor, do lado da casa.", "Flores em roda, do lado da casa, com borboletas, abelhas, joaninhas e libélulas.", "A roda inteira florida, com as arvorezinhas de flor em volta."],
    cresce: "Ganha um canteiro redondo por vez. Flor nova pode trazer bichinho novo." },
  { id: "tiro", x: -650, z: -250, y: 420, zoom: .95, desde: 1, nome: "Quintal do Tiro", cap: "Capítulos 5 e 10",
    texto: "Colado na casa: a casinha, os brinquedos e o palquinho de truques, tudo junto.", cresce: "Cabem brinquedos novos no gramado, dentro da mesma cerquinha." },
  { id: "feirante", x: 960, z: -1060, y: 300, zoom: .95, desde: 1, nome: "Feirante", cap: "Capítulo 3",
    texto: "No portão, do lado da estrada: você sai do sítio e encontra o comerciante.", cresce: "Fica sempre aqui, na saída da fazenda." },
  { id: "guardar", x: -40, z: 1430, y: 260, zoom: .75, desde: 1, nome: "Guardar", cap: "Capítulos 2 e 15",
    texto: "Silo e armazém num pátio só deles, no fundo do sítio.", cresce: "Já tem base pronta para mais silos, e o armazém fica mais comprido." },
  { id: "animais", x: -800, z: -1420, y: 215, zoom: .55, desde: 1, nome: "Animais", cap: "Capítulos 4 e 16",
    texto: ["", "Cabem 8 cercados: 2 em uso, 2 já de pé esperando bicho e 4 marcados na rua de trás.", "Cabem 8 cercados: 3 em uso e 5 prontos esperando bicho."], cresce: "Bicho novo ganha o próximo cercado, e cada cercado ainda estica para trás." },
  { id: "producao", x: -1620, z: -40, y: 350, zoom: .6, desde: 1, nome: "Produção", cap: "Capítulos 15 e 18",
    texto: ["", "Cabem 9 oficinas: 3 em uso, 3 lotes prontos em frente e 3 marcados na rua de baixo.", "Cabem 9 oficinas: 5 em uso e 4 lotes prontos."], cresce: "Oficina nova entra no próximo lote, sem mudar nenhuma de lugar." },
  { id: "estufa", x: 1060, z: -330, y: 110, zoom: .85, desde: 1, nome: "Pomar e estufa", cap: "Capítulo 7 e depois",
    texto: "O que se colhe fora da horta: macieira, bananeira e as plantas delicadas.", cresce: "As mudinhas ali embaixo já marcam as próximas árvores." },
  { id: "lagoa", x: 1540, z: -280, y: 60, zoom: .8, desde: 1, nome: "Lagoa", cap: "Capítulo 6",
    texto: "O rio corta o sítio inteiro e termina aqui, com o píer para pescar.", cresce: "Sobra margem para um segundo píer." },
];
const FASES = ["Começo do jogo", "Tudo de hoje", "Sítio crescido"];
const FRASES = ["Toque nos canteiros: plantar, regar e colher.", "Toque nos bichos e no Feirante. Solte milho para as galinhas.", "Tudo crescido: mais galinhas, vacas e ovelhas."];
// o rio, de uma ponta à outra do terreno, e as estradinhas de terra
const RIO = [[-2560, -840], [-2100, -900], [-1600, -850], [-1100, -915], [-650, -930], [-150, -880], [350, -930], [760, -880], [1120, -745], [1380, -500], [1560, -260], [1720, -60], [2160, 120]];
const PONTES = [[-960, 1], [760, 0]]; // [x, desde]
const ESTRADAS = [ // [desde, até, largura, pontos]
  [0, 2, 96, [[-60, 10], [60, -55], [760, -55]]], [1, 2, 92, [[-60, 40], [-1980, 40]]], [0, 2, 92, [[760, -55], [760, -1090], [900, -1250], [1330, -1470]]],
  [1, 2, 84, [[-60, 20], [-90, 500], [-50, 950], [-60, 1440]]], [1, 2, 84, [[-960, 40], [-960, -1130]]], [1, 2, 84, [[-2200, -1130], [40, -1130]]],
  [1, 1, 44, [[-1320, 40], [-1320, 545]]], [1, 1, 44, [[-1600, 545], [-580, 545]]], [2, 2, 84, [[-1320, 40], [-1320, 545]]], [2, 2, 84, [[-1600, 545], [-580, 545]]],
  [1, 1, 44, [[-1258, -1130], [-1258, -1790]]], [1, 1, 44, [[-2200, -1790], [-150, -1790]]], [2, 2, 84, [[-1258, -1130], [-1258, -1790]]], [2, 2, 84, [[-2200, -1790], [-150, -1790]]],
  [1, 2, 84, [[760, -55], [1190, -55], [1330, -115]]], [2, 2, 78, [[577, -30], [577, 1150]]], [2, 2, 78, [[-60, 577], [1150, 577]]],
];
// lotes já preparados: [desde, até, x, z, largura, fundo, desenho da plaquinha]
const LOTES = [
  [1, 1, 888, 268, 512, 512, "cenoura"],
  [1, 1, -1140, 290, 250, 230, "martelo"], [1, 1, -1500, 290, 250, 230, "martelo"], [1, 2, -1860, 290, 250, 230, "martelo"],
  [2, 2, -700, 735, 250, 230, "martelo"], [2, 2, -1080, 735, 250, 230, "martelo"], [2, 2, -1460, 735, 250, 230, "martelo"],
  [1, 1, -1500, -1420, 380, 360, "pata"], [1, 2, -2010, -1420, 380, 360, "pata"], [2, 2, -330, -2025, 380, 330, "pata"], [2, 2, -850, -2025, 380, 330, "pata"], [2, 2, -1500, -2025, 380, 330, "pata"], [2, 2, -2010, -2025, 380, 330, "pata"], [1, 1, 330, 1375, 170, 170, "caixa"], [2, 2, 530, 1375, 160, 160, "caixa"],
];
const CAMPOS = [[12, 632, 512, 512], [632, 632, 512, 512]]; // por onde a horta segue depois
// a segunda rua, só marcada no gramado: [x, z, largura, fundo]
const MARCADOS = [[-700, 735, 250, 230], [-1080, 735, 250, 230], [-1460, 735, 250, 230], [-330, -2025, 380, 330], [-850, -2025, 380, 330], [-1500, -2025, 380, 330], [-2010, -2025, 380, 330]];
// a roda de flores: [desde, x, z, qual flor]
const RODA = [[0, 10, -455, "margarida"], [0, 230, -455, "tulipa"], [1, -65, -597, "lavanda"], [1, 305, -597, "rosa"], [2, 10, -738, "girassol"], [2, 230, -738, "hortensia"]];
// por onde o Tiro anda
const NOS = { porta: [-200, 30], a: [-60, 20], a2: [70, -55], v: [350, -55], y: [66, -230], y2: [118, -420], y3: [120, -505], b: [760, -55], q: [-600, 40], t: [-590, -70], c: [-960, 40], d: [-1480, 40], d2: [-1880, 40], e: [760, -1050], e2: [860, -1010], f: [-960, -1130], fa: [-1500, -1130], fb: [-200, -1130], h2: [-78, 270], g: [-68, 740], h: [-55, 1100], i: [-60, 1430], j: [1180, -55], k: [1330, -115], m: [-640, -190], p1: [-700, -232], p: [-742, -392], cs: [-790, -38], ar0: [-645, -40], ar: [-645, -250] };
const TRECHOS = [["d2", "d", "c", "q", "porta", "a", "a2", "v", "b", "j", "k"], ["b", "e", "e2"], ["q", "t"], ["a2", "y", "y2", "y3"], ["c", "f"], ["fa", "f", "fb"], ["a", "h2", "g", "h", "i"], ["t", "m", "p1", "p"], ["q", "cs"], ["t", "ar0", "ar"]];
const PERTO = { casa: "porta", horta: "h2", vender: "v", feirante: "e2", guardar: "i", animais: "f", producao: "d", estufa: "j", lagoa: "k", tiro: "p", jardim: "y3" };
