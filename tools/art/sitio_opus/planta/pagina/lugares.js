// O Sítio por áreas. x cresce para baixo e para a direita na tela; z, para baixo e para a esquerda.
// fase: 0 = começo do jogo, 1 = tudo que o jogo já tem hoje, 2 = o sítio crescido.
const LUGARES = [
  { id: "casa", x: -270, z: -290, y: 330, zoom: 1, desde: 0, nome: "Casa da vovó", cap: "Capítulo 1",
    texto: "O coração do sítio. Todos os caminhos saem do terreiro dela.", cresce: "Não cresce. É o ponto que nunca muda de lugar." },
  { id: "horta", x: 265, z: 265, y: 70, zoom: .95, desde: 0, nome: "Horta", cap: "Capítulo 1",
    texto: ["Começa com 2 canteiros, colados na casa.", "Os 9 canteiros de hoje, num quadro só.", "Quatro quadros de 9 canteiros, com o poço no meio."],
    cresce: "Ganha um quadro inteiro por vez, sempre para a frente. A cerca anda junto." },
  { id: "vender", x: 275, z: -215, y: 175, zoom: 1, desde: 0, nome: "Vender", cap: ["Capítulo 2", "Capítulos 2 e 3", "Capítulos 2 e 3"],
    texto: ["A banca da vovó, do lado da horta.", "A banca da vovó e a barraca do Feirante, que chega pela ponte da estrada.", "A banca da vovó e a barraca do Feirante, que chega pela ponte da estrada."],
    cresce: "Sobra lugar para mais uma barraca." },
  { id: "guardar", x: -330, z: 400, y: 260, zoom: .95, desde: 1, nome: "Guardar", cap: "Capítulos 2 e 15",
    texto: "Silo e armazém no mesmo pátio, entre a horta e a casa.", cresce: "Cada ampliação aparece: o silo ganha irmãos e o armazém fica mais comprido." },
  { id: "animais", x: -560, z: -1190, y: 215, zoom: .62, desde: 1, nome: "Animais", cap: "Capítulos 4 e 16",
    texto: "Do outro lado do rio: galinheiro e curral, cada um com seu cercado.", cresce: "O cercado estica para trás e cabe mais um bicho novo no fim da fila." },
  { id: "producao", x: -1000, z: -290, y: 270, zoom: .7, desde: 1, nome: "Produção", cap: "Capítulos 15 e 18",
    texto: "Uma ruazinha só de oficinas: bancada, queijaria e moinho na beira do rio.", cresce: "O outro lado da rua fica livre para oficinas novas." },
  { id: "estufa", x: 810, z: -330, y: 80, zoom: .9, desde: 1, nome: "Pomar e estufa", cap: "Capítulo 7 e depois",
    texto: "O que se colhe fora da horta: macieira, bananeira e as plantas delicadas.", cresce: "Entram mais árvores, uma fileira por vez." },
  { id: "lagoa", x: 1330, z: -300, y: 60, zoom: .85, desde: 1, nome: "Lagoa", cap: "Capítulo 6",
    texto: "O rio corta o sítio inteiro e termina aqui, com o píer para pescar.", cresce: "Sobra margem para um segundo píer." },
  { id: "tiro", x: -390, z: 960, y: 170, zoom: .9, desde: 1, nome: "Cantinho do Tiro", cap: "Capítulos 5 e 10",
    texto: "O quintal de brincar e o palco de truques, lado a lado.", cresce: "Cabem brinquedos novos no gramado." },
];
const FASES = ["Começo do jogo", "Tudo de hoje", "Sítio crescido"];
const FRASES = ["Só o que já dá para usar. O resto é campo florido.", "Tudo que o sítio já tem, cada coisa na sua área.", "Mais horta, mais bichos e oficinas novas, sem mudar nada de lugar."];
// o rio, de uma ponta à outra do terreno, e as estradinhas de terra
const RIO = [[-1760, -560], [-1400, -690], [-1000, -680], [-560, -745], [-100, -715], [300, -775], [600, -745], [950, -640], [1190, -430], [1370, -260], [1500, -120], [1760, 10]];
const ESTRADAS = [ // [desde, até, largura, pontos]
  [0, 0, 96, [[-420, -55], [560, -55]]], [1, 2, 96, [[-1450, -55], [560, -55]]], [0, 2, 96, [[560, -55], [560, -1000], [640, -1230], [860, -1470]]],
  [1, 2, 84, [[-50, -55], [-50, 800], [-60, 1000], [-300, 1050]]], [1, 2, 84, [[-560, -55], [-560, -905]]], [1, 1, 84, [[-930, -905], [60, -905]]], [2, 2, 84, [[-1400, -905], [60, -905]]],
  [1, 2, 84, [[560, -55], [1000, -55], [1130, -130]]], [2, 2, 72, [[550, -30], [550, 1110]]], [2, 2, 72, [[-50, 550], [1110, 550]]],
];
// onde ainda cabe coisa: fica riscado de leve na grama em "Tudo de hoje"
const RESERVAS = [[532, 4, 565, 528], [4, 532, 528, 565], [532, 532, 565, 565], [-920, 88, 200, 174], [-1240, 88, 200, 174], [-1530, -1410, 340, 420]];
// por onde o Tiro anda
const NOS = { porta: [-210, -90], a: [-50, -55], b: [560, -55], c: [-560, -55], d: [-1060, -55], e: [560, -905], f: [-560, -905], fa: [-840, -905], fb: [-200, -905], g: [-50, 400], h: [-50, 800], i: [-160, 1010], j: [1000, -55], k: [1130, -130], v: [270, -55], h2: [-50, 260] };
const TRECHOS = [["d", "c", "porta", "a", "v", "b", "j", "k"], ["b", "e"], ["c", "f"], ["fa", "f", "fb"], ["a", "h2", "g", "h", "i"]];
const PERTO = { casa: "porta", horta: "h2", vender: "v", guardar: "g", animais: "f", producao: "d", estufa: "j", lagoa: "k", tiro: "i" };
