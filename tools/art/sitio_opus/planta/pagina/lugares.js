// O Sítio por áreas. x cresce para baixo e para a direita na tela; z, para baixo e para a esquerda.
// fase: 0 = começo do jogo, 1 = tudo que o jogo já tem hoje, 2 = o sítio crescido.
const LUGARES = [
  { id: "casa", x: -200, z: -215, y: 275, zoom: 1, desde: 0, nome: "Casa da vovó", cap: "Capítulo 1",
    texto: "O coração do sítio. Da varanda já se pisa na horta.", cresce: "Não cresce. É o ponto que nunca muda de lugar." },
  { id: "horta", x: 270, z: 270, y: 70, zoom: .95, desde: 0, nome: "Horta", cap: "Capítulo 1",
    texto: ["Começa com 2 canteiros, na porta da casa.", "Os 9 canteiros de hoje, num quadro só, na porta da casa.", "Quatro quadros de 9 canteiros, com o poço no meio."],
    cresce: "Ganha um quadro inteiro por vez, sempre para a frente. O próximo já está marcado." },
  { id: "vender", x: 400, z: -165, y: 215, soPerto: true, zoom: 1, desde: 0, nome: "Vender", cap: "Capítulo 2",
    texto: "A banca da vovó, do lado da horta: colheu, vendeu.", cresce: "Sobra gramado para uma banca maior." },
  { id: "jardim", x: 120, z: -755, y: 165, longe: [345, 0, -575], zoom: 1.1, desde: 0, nome: "Jardim", cap: "Ideia nova",
    texto: ["Dois canteirinhos redondos de flor, do lado da casa.", "Flores em roda, do lado da casa, com borboletas, abelhas, joaninhas e libélulas.", "A roda inteira florida, com as arvorezinhas de flor em volta."],
    cresce: "Ganha um canteiro redondo por vez. Flor nova pode trazer bichinho novo." },
  { id: "tiro", x: -860, z: -320, y: 400, zoom: .95, desde: 1, nome: "Quintal do Tiro", cap: "Capítulos 5 e 10",
    texto: "Do lado da casa: a casinha, os brinquedos e o palquinho de truques, tudo junto.", cresce: "Cabem brinquedos novos no gramado, dentro da mesma cerquinha." },
  { id: "feirante", x: 1020, z: -1330, y: 300, zoom: .95, desde: 1, nome: "Feirante", cap: "Capítulo 3",
    texto: "No portão, do lado da estrada: você sai do sítio e encontra o comerciante.", cresce: "Fica sempre aqui, na saída da fazenda." },
  { id: "guardar", x: -40, z: 1430, y: 260, zoom: .75, desde: 1, nome: "Guardar", cap: "Capítulos 2 e 15",
    texto: "Silo e armazém num pátio só deles, no fundo do sítio.", cresce: "Já tem base pronta para mais silos, e o armazém fica mais comprido." },
  { id: "animais", x: -950, z: -1700, y: 215, zoom: .55, desde: 1, nome: "Animais", cap: "Capítulos 4 e 16",
    texto: ["", "Cabem 8 cercados: 2 em uso, 2 já de pé esperando bicho e 4 marcados na rua de trás.", "Cabem 8 cercados: 3 em uso e 5 prontos esperando bicho."], cresce: "Bicho novo ganha o próximo cercado, e cada cercado ainda estica para trás." },
  { id: "producao", x: -1860, z: -40, y: 350, longe: [-1980, 390, -160], zoom: .6, desde: 1, nome: "Produção", cap: "Capítulos 15 e 18",
    texto: ["", "Cabem 9 oficinas: 3 em uso, 3 lotes prontos em frente e 3 marcados na rua de baixo.", "Cabem 9 oficinas: 5 em uso e 4 lotes prontos."], cresce: "Oficina nova entra no próximo lote, sem mudar nenhuma de lugar." },
  { id: "estufa", x: 1130, z: -400, y: 110, zoom: .85, desde: 1, nome: "Pomar e estufa", cap: "Capítulo 7 e depois",
    texto: "O que se colhe fora da horta: macieira, bananeira e as plantas delicadas.", cresce: "As mudinhas ali embaixo já marcam as próximas árvores." },
  { id: "lagoa", x: 1700, z: -60, y: 60, zoom: .8, desde: 1, nome: "Lagoa", cap: "Capítulo 6",
    texto: "O rio corta o sítio inteiro e termina aqui, com o píer para pescar.", cresce: "Sobra margem para um segundo píer." },
];
const FASES = ["Começo do jogo", "Tudo de hoje", "Sítio crescido"];
const FRASES = ["Toque nos canteiros: plantar, regar e colher.", "Toque em tudo: bichos, moinho, varal, árvores de fruta e fogueira.", "Tudo crescido: mais galinhas, vacas e ovelhas."];
// o rio, de uma ponta à outra do terreno, e as estradinhas de terra
const RIO = [[-2940, -1050], [-2480, -1120], [-1900, -1060], [-1360, -1140], [-800, -1165], [-150, -1100], [350, -1165], [760, -1105], [1160, -945], [1440, -680], [1590, -400], [1690, -120], [1890, 100], [2400, 230]], LAGOA = [1665, -190];
const PONTES = [[-1180, 1], [760, 0]]; // [x, desde]
const ESTRADAS = [ // [desde, até, largura, pontos]
  [0, 2, 96, [[-60, 10], [60, -55], [760, -55]]], [1, 2, 92, [[-60, 40], [-2400, 40]]], [0, 2, 92, [[760, -55], [760, -1350], [940, -1520], [1420, -1760]]],
  [1, 2, 84, [[-60, 20], [-90, 500], [-50, 950], [-60, 1440]]], [1, 2, 84, [[-1180, 40], [-1180, -1400]]], [1, 2, 84, [[-2460, -1400], [60, -1400]]],
  [1, 1, 44, [[-1650, 40], [-1650, 600]]], [1, 1, 44, [[-1940, 600], [-600, 600]]], [2, 2, 84, [[-1650, 40], [-1650, 600]]], [2, 2, 84, [[-1940, 600], [-600, 600]]],
  [1, 1, 44, [[-1390, -1400], [-1390, -2090]]], [1, 1, 44, [[-2460, -2090], [-160, -2090]]], [2, 2, 84, [[-1390, -1400], [-1390, -2090]]], [2, 2, 84, [[-2460, -2090], [-160, -2090]]],
  [1, 2, 84, [[760, -55], [1500, -55]]], [2, 2, 78, [[577, -30], [577, 1150]]], [2, 2, 78, [[-60, 577], [1150, 577]]], // a da lagoa entra reta no píer
];
// lotes já preparados: [desde, até, x, z, largura, fundo, desenho da plaquinha]
const LOTES = [
  [1, 1, 888, 268, 512, 512, "cenoura"],
  [1, 1, -1440, 290, 250, 230, "martelo"], [1, 1, -1860, 290, 250, 230, "martelo"], [1, 2, -2280, 290, 250, 230, "martelo"],
  [2, 2, -760, 800, 250, 230, "martelo"], [2, 2, -1180, 800, 250, 230, "martelo"], [2, 2, -1600, 800, 250, 230, "martelo"],
  [1, 1, -1690, -1700, 380, 360, "pata"], [1, 2, -2240, -1700, 380, 360, "pata"], [2, 2, -380, -2340, 380, 330, "pata"], [2, 2, -970, -2340, 380, 330, "pata"], [2, 2, -1690, -2340, 380, 330, "pata"], [2, 2, -2240, -2340, 380, 330, "pata"], [1, 1, 330, 1375, 170, 170, "caixa"], [2, 2, 530, 1375, 160, 160, "caixa"],
];
const CAMPOS = [[12, 632, 512, 512], [632, 632, 512, 512]]; // por onde a horta segue depois
// a segunda rua, só marcada no gramado: [x, z, largura, fundo]
const MARCADOS = [[-760, 800, 250, 230], [-1180, 800, 250, 230], [-1600, 800, 250, 230], [-380, -2340, 380, 330], [-970, -2340, 380, 330], [-1690, -2340, 380, 330], [-2240, -2340, 380, 330]];
// a roda de flores: [desde, x, z, qual flor]
const RODA = [[0, -15, -583, "margarida"], [0, 255, -583, "tulipa"], [1, -110, -755, "lavanda"], [1, 350, -755, "rosa"], [2, -15, -927, "girassol"], [2, 255, -927, "hortensia"]];
// por onde o Tiro anda
const NOS = { porta: [-200, 30], a: [-60, 20], a2: [70, -55], v: [390, -55], y: [66, -235], y2: [118, -500], y3: [120, -655], b: [760, -55], q: [-760, 40], t: [-790, -62], c: [-1180, 40], d: [-1800, 40], d2: [-2290, 40], e: [760, -1300], e2: [905, -1268], f: [-1180, -1400], fa: [-1760, -1400], fb: [-220, -1400], h2: [-78, 270], g: [-68, 740], h: [-55, 1100], i: [-60, 1430], j: [1160, -55], k: [1640, -55], m: [-800, -270], p1: [-840, -330], p: [-878, -482], cs: [-955, -76], ar0: [-760, -62], ar: [-760, -272] };
const TRECHOS = [["d2", "d", "c", "q", "porta", "a", "a2", "v", "b", "j", "k"], ["b", "e", "e2"], ["q", "t"], ["a2", "y", "y2", "y3"], ["c", "f"], ["fa", "f", "fb"], ["a", "h2", "g", "h", "i"], ["t", "m", "p1", "p"], ["q", "cs"], ["t", "ar0", "ar"]];
const PERTO = { casa: "porta", horta: "h2", vender: "v", feirante: "e2", guardar: "i", animais: "f", producao: "d", estufa: "j", lagoa: "k", tiro: "p", jardim: "y3" };
