// O que dá vida entre uma área e outra: lotes preparados, o comerciante e os detalhes do meio do caminho.
const MOITAS = [[-1950, 470, COR.rosa], [-1700, 520, COR.lil], [-1000, 960, COR.am], [-1290, 930, COR.lil], [-1660, 800, COR.am], [-780, 1390, COR.rosa], [430, 1800, COR.lil], [1060, 1590, COR.am], [1620, 620, COR.rosa], [1560, 1000, COR.lil], [1300, -860, COR.rosa], [600, -1640, COR.lil],
  [-2220, -1250, COR.am], [-330, -790, COR.rosa], [480, -330, COR.am], [-1330, -640, COR.lil], [-600, -650, COR.am], [1330, -820, COR.lil], [-1330, 650, COR.rosa], [-860, 210, COR.lil], [-560, 330, COR.am], [70, 1200, COR.rosa], [1240, 560, COR.am], [-560, -1230, COR.rosa], [420, -1330, COR.lil]];

// ---------- peças pequenas ----------
function poste(o, x, z) { o.cil(9, 11, 10, COR.pedra2, x, 5, z, 10).caixa(8, 112, 8, COR.mad2, x, 56, z).caixa(34, 7, 7, COR.mad2, x + 12, 108, z).caixa(20, 26, 20, "#fff3b0", x + 24, 88, z).caixa(13, 5, 13, COR.mad2, x + 24, 103, z); }
function banco(o, x, z, girado) { const w = girado ? 26 : 92, d = girado ? 92 : 26; o.caixa(w, 7, d, COR.mad, x, 25, z).caixa(girado ? 6 : 92, 24, girado ? 92 : 6, "#c98a4e", x - (girado ? 14 : 0), 44, z - (girado ? 0 : 14)); for (const l of [-34, 34]) o.caixa(girado ? 22 : 8, 24, girado ? 8 : 22, COR.mad2, x + (girado ? 0 : l), 12, z + (girado ? l : 0)); }
function barril(o, x, z, cor) { o.cil(19, 17, 34, COR.mad, x, 17, z, 14).cil(20, 20, 4, COR.mad2, x, 10, z, 14).cil(20, 20, 4, COR.mad2, x, 27, z, 14); for (let i = 0; i < 7; i++) o.bola(7 + sorte() * 4, i % 3 ? cor : COR.folha2, x + (sorte() - .5) * 28, 39 + sorte() * 8, z + (sorte() - .5) * 28); }
function pedras(o, x, z, k = 1) { for (const [a, b, r] of [[0, 0, 20], [22, 10, 13], [-14, 16, 10]]) o.bola(r * k, a ? "#b89e8c" : "#cdb49a", x + a * k, r * k * .45, z + b * k); }
function feno(o, x, z, a = 0) { o.caixa(66, 34, 40, COR.palha, x, 17, z, a).caixa(6, 36, 42, "#c99a3d", x + Math.cos(a) * 17, 17, z - Math.sin(a) * 17, a).caixa(6, 36, 42, "#c99a3d", x - Math.cos(a) * 17, 17, z + Math.sin(a) * 17, a); }
function girassol(o, x, z) { const h = 74 + sorte() * 26; o.cil(2.5, 3, h, "#7f9440", x, h / 2, z, 5).caixa(24, 3, 12, "#8fae3f", x + 8, h * .45, z, .6, .4).cil(17, 17, 5, COR.am, x + 5, h, z + 5, 12, .8, 0, 1.2).cil(8, 8, 7, "#7a4b33", x + 7, h + 1, z + 7, 10, .8, 0, 1.2); }
function caixote(o, x, z, cor) { o.caixa(42, 28, 36, COR.mad, x, 14, z).caixa(35, 4, 29, COR.mad2, x, 28, z); for (let i = 0; i < 6; i++) o.bola(8, cor, x + (i % 3 - 1) * 11, 32 + (i > 3 ? 7 : 0), z + (i % 2 - .5) * 13); }
function sacos(o, x, z) { for (const [a, b, h] of [[0, 0, 0], [32, 4, 0], [16, 3, 25]]) o.bola(19, "#e3c492", x + a, 15 + h, z + b).cil(5, 9, 10, "#caa36c", x + a, 34 + h, z + b, 8); }

// ---------- lotes: estacas, corda, uma plaquinha com o desenho e o material já separado ----------
const DESENHO = {
  pata: (o, x, y, z) => o.bola(9, COR.mad2, x, y - 4, z).bola(4.5, COR.mad2, x - 11, y + 5, z).bola(4.5, COR.mad2, x - 4, y + 11, z).bola(4.5, COR.mad2, x + 5, y + 11, z).bola(4.5, COR.mad2, x + 12, y + 5, z),
  martelo: (o, x, y, z) => o.caixa(5, 28, 4, COR.mad, x, y - 1, z, 0, -.5).caixa(22, 10, 5, COR.ferro, x + 7, y + 11, z, 0, -.5),
  cenoura: (o, x, y, z) => o.por(new T.ConeGeometry(8, 24, 10), COR.lar, x, y - 3, z, 0, PI).caixa(4, 12, 4, "#7fa03c", x - 4, y + 13, z, 0, .4).caixa(4, 12, 4, "#94b548", x + 4, y + 13, z, 0, -.4),
  caixa: (o, x, y, z) => o.caixa(24, 24, 4, COR.mad, x, y + 1, z).caixa(24, 4, 6, COR.mad2, x, y + 1, z).caixa(4, 24, 6, COR.mad2, x, y + 1, z),
};
for (const [de, ate, x, z, w, d, tipo] of LOTES) peca(x, z, de, ate, g => {
  const o = new Obra(), a = w / 2, b = d / 2, estaca = (X, Z) => o.cil(5, 6, 40, COR.mad2, X, 20, Z, 8).cil(6, 6, 7, COR.br, X, 37, Z, 8);
  const lados = [[-a, -b, a, -b], [a, -b, a, b], [a, b, -a, b], [-a, b, -a, -b]];
  if (tipo === "pata") { roda(o, -a, -b, a, b, COR.br, 0); o.caixa(96, 14, 26, COR.mad, a - 80, 7, -b + 46); feno(o, -a + 62, -b + 50, .3); feno(o, -a + 74, -b + 104, -.2); } // o cercado já está de pé, só falta o bicho
  else for (const [x0, z0, x1, z1] of lados) { const L = Math.hypot(x1 - x0, z1 - z0), n = Math.max(1, Math.round(L / 125)), ang = -Math.atan2(z1 - z0, x1 - x0); for (let i = 0; i < n; i++) estaca(x0 + (x1 - x0) * i / n, z0 + (z1 - z0) * i / n); o.caixa(L, 3, 3, COR.palha, (x0 + x1) / 2, 30, (z0 + z1) / 2, ang); }
  if (tipo === "martelo") { o.caixa(150, 10, 110, COR.pedra2, -14, 5, -18).caixa(136, 6, 96, COR.pedra, -14, 9, -18); toras(o, a - 62, b - 48, 3); for (let i = 0; i < 4; i++) o.caixa(70, 6, 16, i % 2 ? COR.palha : "#dcae5c", -a + 60, 4 + i * 6, b - 34, i * .12); }
  if (tipo === "caixa") o.cil(58, 62, 12, COR.pedra2, 0, 6, 0, 26).cil(50, 50, 5, COR.pedra, 0, 12, 0, 26);
  if (tipo === "cenoura") { sacos(o, a - 70, -b + 40); o.caixa(5, 84, 5, COR.mad2, a - 118, 40, -b + 34, 0, .22).caixa(24, 18, 5, COR.ferro, a - 126, 7, -b + 34); }
  const px = tipo === "pata" ? 92 : a - (tipo === "caixa" ? 22 : 40), pz = b + 20; o.caixa(8, 66, 8, COR.mad2, px, 33, pz).caixa(58, 46, 7, COR.mad, px, 76, pz + 3).caixa(50, 38, 3, COR.br, px, 76, pz + 7); DESENHO[tipo](o, px, 74, pz + 11); g.add(o.malha());
});

peca(0, 0, 1, 1, g => { const o = new Obra(); for (const [x, z, w, d] of MARCADOS) for (const a of [-1, 1]) for (const b of [-1, 1]) { const X = x + a * (w / 2 - 6), Z = z + b * (d / 2 - 6); o.cil(5, 6, 44, COR.mad2, X, 22, Z, 8).caixa(22, 14, 3, w > 300 ? COR.am : COR.lar, X + 11, 38, Z); } g.add(o.malha()); });

// ---------- o comerciante, o burrinho e a freguesa do dia ----------
peca(885, -985, 1, 2, g => {
  const o = new Obra(); for (const l of [-9, 9]) o.cil(8, 9, 26, "#6b4a3a", l, 13, 0, 10).bola(9, COR.mad2, l, 4, 4);
  o.cil(20, 25, 46, COR.azul, 0, 46, 0, 16).caixa(25, 44, 5, COR.br, 0, 42, 21, 0, 0, -.1).caixa(16, 11, 4, COR.am, 0, 36, 26).cil(21, 21, 5, COR.mad2, 0, 54, 0, 16); // avental de quem vende
  o.bola(19, "#f0be90", 0, 86, 0, 2).bola(5, "#e59d74", 0, 84, 19, 2).bola(6.5, "#6b3f26", -6, 77, 17, 1).bola(6.5, "#6b3f26", 6, 77, 17, 1).bola(2.4, "#3a2418", -7, 91, 17, 1).bola(2.4, "#3a2418", 7, 91, 17, 1);
  o.cil(33, 33, 4, COR.palha, 0, 99, -2, 20).cil(17, 21, 20, COR.palha, 0, 110, -2, 16).cil(21, 21, 6, COR.verm, 0, 103, -2, 16).caixa(11, 34, 11, COR.azul, -26, 50, 6, 0, -.4).bola(7, "#f0be90", -33, 33, 9);
  const eu = new T.Group(), corpo = o.malha(), braco = new T.Group(); braco.position.set(22, 62, 4); braco.add(new Obra().caixa(11, 34, 11, COR.azul, 0, 16, 0).bola(8, "#f0be90", 0, 36, 0).bola(9, COR.verm, 0, 50, 0).cil(1.5, 1.5, 7, "#7f9440", 0, 60, 0, 5).malha(false)); eu.add(corpo, braco); eu.rotation.y = PI / 4; eu.scale.setScalar(1.12); g.add(eu); const s = new T.Mesh(new T.CircleGeometry(30, 20), SOMBRA); s.rotation.x = -PI / 2; s.position.y = 3; g.add(s);
  return [t => { braco.rotation.z = -.55 + Math.sin(t * 3.4) * .28 * (Math.sin(t * .7) > -.3 ? 1 : .15); eu.scale.y = 1.12 + Math.sin(t * 2.2) * .014; eu.rotation.y = PI / 4 + Math.sin(t * .6) * .22; }];
});
peca(1205, -1070, 1, 2, g => { // o burrinho descansa na sombra, amarrado
  const o = new Obra().caixa(66, 34, 32, "#a5948f", 0, 48, 0).caixa(18, 34, 18, "#a5948f", 36, 70, 0, 0, -.5).caixa(36, 21, 20, "#b6a6a0", 54, 86, 0, 0, -.18).caixa(12, 15, 18, COR.br, 72, 81, 0).caixa(5, 24, 8, "#8c7b77", 40, 106, 7, 0, .15).caixa(5, 24, 8, "#8c7b77", 40, 106, -7, 0, .15).bola(2.6, "#3a2418", 60, 90, 11).caixa(44, 6, 36, COR.verm, -2, 67, 0).caixa(8, 30, 5, "#6b5a56", 26, 78, 0, 0, -.5).caixa(4, 30, 4, "#8c7b77", -35, 42, 0, 0, -.2);
  for (const x of [-24, 24]) for (const z of [-10, 10]) o.caixa(9, 32, 9, "#8c7b77", x, 16, z); const m = o.malha(); m.rotation.y = -.5; g.add(m); g.add(new Obra().caixa(9, 52, 9, COR.mad2, 74, 26, 40).caixa(50, 14, 26, COR.mad, 92, 7, 58).caixa(42, 8, 18, COR.palha, 92, 15, 58).malha()); return [t => m.rotation.z = -Math.max(0, Math.sin(t * .8)) * .05];
});
peca(0, 0, 1, 2, g => { const o = new Obra(); caixote(o, 1128, -1000, COR.verm); caixote(o, 1178, -1008, COR.am); barril(o, 672, -1130, COR.rosa); barril(o, 1080, -1170, COR.am); o.caixa(150, 3, 74, COR.verm, 1010, 2, -985).caixa(150, 4, 12, COR.br, 1010, 2, -985); sacos(o, 1130, -1060); g.add(o.malha()); return [bandeiras(g, new T.Vector3(920, 140, -1200), new T.Vector3(1086, 130, -1132), 7, 8)]; });

// ---------- em volta da casa ----------
peca(0, 0, 0, 2, g => {
  const o = new Obra(); for (const [x, z] of [[-430, -110], [16, -118], [700, 10]]) poste(o, x, z);
  banco(o, -430, 140); barril(o, -395, -52, COR.lil); flores(o, -420, -250, 40, 130, COR.am); pedras(o, -560, -700); pedras(o, 470, -800, .8);
  o.cil(24, 28, 26, COR.mad2, -620, 13, 560, 12).cil(23, 23, 3, COR.palha, -620, 27, 560, 12).caixa(5, 46, 5, COR.mad, -612, 48, 560, 0, -.5).caixa(20, 13, 5, COR.ferro, -601, 66, 560, 0, -.5); // toco e machado
  for (const [x, z] of [[-190, -640], [-130, -690], [-205, -720]]) { o.caixa(46, 10, 46, COR.mad2, x, 8, z); for (let i = 0; i < 3; i++) o.caixa(40 - i * 3, 17, 40 - i * 3, i % 2 ? COR.am : "#f7dc8a", x, 22 + i * 18, z); o.caixa(48, 6, 48, COR.telha, x, 68, z).caixa(14, 5, 4, COR.mad2, x, 18, z + 21); } // colmeias
  for (let i = 0; i < 11; i++) girassol(o, -330 + (i % 6) * 40, -400 - (i / 6 | 0) * 40); g.add(o.malha());
  const abelhas = Array.from({ length: 7 }, (_, i) => { const m = new Obra().bola(4, i % 2 ? COR.am : "#5b4034", 0, 0, 0).malha(false); g.add(m); return [m, sorte() * 6, 40 + sorte() * 60]; });
  return [t => abelhas.forEach(([m, f, q]) => m.position.set(-150 + Math.cos(t * 1.1 + f) * q, 74 + Math.sin(t * 2.3 + f) * 18, -670 + Math.sin(t * 1.4 + f * 2) * q))];
});
peca(-300, 270, 0, 2, g => { // varal com a roupa da vovó
  const o = new Obra(); for (const z of [-104, 104]) o.caixa(8, 108, 8, COR.mad2, 0, 54, z).caixa(46, 7, 7, COR.mad2, 0, 102, z); o.caixa(2, 2, 208, COR.br, 14, 103, 0).caixa(40, 22, 30, COR.palha, 40, 11, 78).bola(14, COR.br, 40, 26, 78); g.add(o.malha());
  const panos = [[-72, 44, 50, COR.br], [-22, 38, 42, COR.rosa], [26, 40, 58, COR.azul], [74, 36, 38, COR.am]].map(([z, w, h, c]) => { const p = new T.Mesh(new T.BoxGeometry(3, h, w), lisa(c)); p.geometry.translate(0, -h / 2, 0); p.position.set(14, 103, z); p.castShadow = true; g.add(p); return p; });
  return [t => panos.forEach((p, i) => p.rotation.z = .1 + Math.sin(t * 1.7 + i * .8) * .16)];
});
peca(500, -700, 1, 2, g => { // piquenique na beira do rio
  const o = new Obra(); for (let i = 0; i < 5; i++) for (let j = 0; j < 4; j++) o.caixa(28, 3, 28, (i + j) % 2 ? COR.br : COR.verm, (i - 2) * 28, 2, (j - 1.5) * 28); o.caixa(36, 22, 26, COR.palha, 26, 14, -14).cil(9, 9, 12, COR.azul, -24, 9, 12, 10).bola(9, COR.lar, -30, 9, -18).bola(9, COR.verm, -10, 9, -24); g.add(o.malha());
});

// ---------- o quintal do Tiro, fechado por uma cerquinha branca, e a árvore grande do balanço ----------
peca(0, 0, 1, 2, g => {
  const o = new Obra(); cerca(o, -905, -520, -530, -520, COR.br); cerca(o, -905, -520, -905, -40, COR.br); moita(o, -870, -480, .7, COR.rosa); moita(o, -560, -486, .7, COR.am); moita(o, -872, -90, .6, COR.lil);
  o.cil(20, 16, 8, COR.azul, -800, 4, -170, 16).cil(16, 16, 3, "#7fd3d6", -800, 8, -170, 16).bola(13, COR.verm, -838, 12, -220).caixa(26, 6, 6, COR.br, -470, 6, -196).bola(6, COR.br, -484, 7, -200).bola(6, COR.br, -484, 7, -191).bola(6, COR.br, -456, 7, -200).bola(6, COR.br, -456, 7, -191); g.add(o.malha()); // tigela, bola e osso
});
peca(-420, 540, 0, 2, g => {
  arvore(g, 0, 0, 1.55, COR.folha); g.add(new Obra().caixa(12, 12, 150, COR.tronco, 0, 150, 62).malha()); const b = new T.Group(); b.position.set(0, 146, 96); b.add(new Obra().caixa(2.5, 116, 2.5, COR.palha, 0, -58, -20).caixa(2.5, 116, 2.5, COR.palha, 0, -58, 20).caixa(22, 5, 54, COR.verm, 0, -116, 0).malha()); g.add(b); return [t => b.rotation.z = Math.sin(t * 1.5) * .28];
});

// ---------- caminhos, produção, guardar e campo ----------
peca(0, 0, 0, 2, g => { const o = new Obra(); for (const [x, z, k] of [[-1960, -640, 1.2], [1500, 760, 1.1], [-300, 1000, .8], [700, 1640, 1], [-2260, -1330, 1], [1180, 1180, .8], [60, -1640, .9]]) pedras(o, x, z, k); g.add(o.malha()); });
peca(0, 0, 1, 2, g => {
  const o = new Obra(); for (const [x, z] of [[-880, 105], [-1390, 480], [-1690, 105], [-1320, -24], [-720, -1060], [-420, -1060], [-1180, -1060], [840, -120], [1210, 12], [10, 1240], [-10, 760], [690, -1040], [-400, 1600]]) poste(o, x, z);
  for (const [x, z, c] of [[-1260, -90, COR.rosa], [-1376, -110, COR.am], [-1640, -130, COR.lil], [-1010, -110, COR.am], [900, -330, COR.lil], [-140, 1310, COR.rosa], [40, 1310, COR.am], [440, -300, COR.rosa]]) barril(o, x, z, c);
  banco(o, -1390, -60); banco(o, -168, 420, 1); banco(o, 560, -230); banco(o, -140, 1010, 1); banco(o, 1230, -190); sacos(o, -1690, -290); sacos(o, -1710, -235); toras(o, -1310, -330, 3); toras(o, -1310, -240, 2);
  sacos(o, -120, 1570); caixote(o, -170, 1600, COR.lar); caixote(o, 40, 1540, COR.am); caixote(o, 92, 1548, COR.verm); feno(o, 200, 1560); feno(o, 276, 1566, .1); feno(o, 236, 1610, -.2);
  for (const [x, z, a] of [[-640, -1720, .4], [-660, -1690, -.2], [-520, -1340, .9], [120, -1330, .3], [140, -1390, -.4]]) feno(o, x, z, a); for (let i = 0; i < 15; i++) girassol(o, 1200 + (i % 5) * 42, 640 + (i / 5 | 0) * 44);
  o.cil(24, 27, 24, COR.mad2, -300, 12, 660, 12).cil(23, 23, 3, COR.palha, -300, 25, 660, 12); for (const [x, z] of [[-352, 640], [-250, 688]]) o.cil(13, 14, 18, COR.mad, x, 9, z, 10); // mesinha de toco
  o.caixa(9, 90, 9, COR.mad2, 700, 45, -150).caixa(58, 17, 6, COR.palha, 716, 80, -146).caixa(58, 17, 6, COR.am, 684, 58, -146).caixa(9, 60, 9, COR.mad2, 560, 30, -1040).caixa(40, 26, 28, COR.verm, 560, 72, -1040); // setas e caixa de correio
  g.add(o.malha());
});
peca(-210, 860, 1, 2, g => { // carrinho de mão cheio de abóboras
  const o = new Obra(); o.caixa(74, 24, 48, COR.azul, 0, 34, 0).cil(16, 16, 8, COR.mad2, 48, 16, 0, 16, 0, 0, PI / 2).caixa(62, 6, 6, COR.mad, -58, 38, 20).caixa(62, 6, 6, COR.mad, -58, 38, -20).caixa(7, 30, 7, COR.mad2, -26, 15, 18).caixa(7, 30, 7, COR.mad2, -26, 15, -18); for (const [x, z, y] of [[-20, 0, 50], [10, 8, 52], [22, -12, 49], [-2, -8, 62]]) o.bola(15, COR.lar, x, y, z); const m = o.malha(); m.rotation.y = -.5; g.add(m);
});
peca(1455, 365, 1, 1, g => { // mudas do pomar, cada uma na sua estaca
  const o = new Obra(); for (const [x, z] of POMAR) { o.cil(30, 32, 5, "#b98455", x, 3, z, 16).cil(3, 4, 44, COR.tronco, x, 22, z, 7).caixa(5, 58, 5, COR.palha, x + 13, 29, z).bola(15, COR.folha3, x, 50, z).bola(11, COR.folha, x + 8, 60, z + 4); } g.add(o.malha());
});
peca(0, 0, 0, 1, g => { const o = new Obra(); for (const [x, z, k] of [[820, 760, 1], [240, 930, .8], [980, 1080, .7]]) pedras(o, x, z, k); for (const [x, z, c] of [[330, 760, COR.rosa], [940, 640, COR.am], [700, 1010, COR.lil]]) moita(o, x, z, .7, c); g.add(o.malha()); });
peca(800, 1275, 1, 2, g => { const o = new Obra(); o.cil(30, 34, 5, COR.pedra2, 0, 3, 0, 16); for (let i = 0; i < 7; i++) o.bola(9, "#b89e8c", Math.cos(i * .9) * 28, 6, Math.sin(i * .9) * 28); o.cil(5, 5, 44, COR.mad2, 0, 8, 0, 8, .5, PI / 2).cil(5, 5, 44, COR.mad, 0, 11, 0, 8, -.6, PI / 2); for (const a of [.6, 2.4, 4.4]) o.cil(12, 13, 20, COR.mad, Math.cos(a) * 66, 10, Math.sin(a) * 66, 10); g.add(o.malha()); }); // roda de fogueira no gramado da frente

// ---------- água e ar ----------
peca(1640, -250, 1, 2, g => { // barquinho amarrado
  const o = new Obra(), n = 7; for (let i = 0; i < n; i++) { const u = i / (n - 1) * 2 - 1, w = 46 * Math.sqrt(1 - u * u * .82); o.caixa(24, 9, w, COR.mad, u * 62, 2, 0).caixa(24, 18, 6, i % 2 ? COR.verm : "#e2674f", u * 62, 11, w / 2).caixa(24, 18, 6, i % 2 ? COR.verm : "#e2674f", u * 62, 11, -w / 2); } o.caixa(14, 6, 40, COR.palha, -18, 16, 0).caixa(14, 6, 38, COR.palha, 26, 16, 0).caixa(110, 5, 5, COR.br, 0, 24, 14, .35); const m = o.malha(); m.position.y = AGUA_Y; m.rotation.y = -.9; g.add(m); return [t => { m.position.y = AGUA_Y + Math.sin(t * 1.3) * 2; m.rotation.z = Math.sin(t * 1.1) * .04; }];
});
function pato(cor) { return new Obra().bola(14, cor, 0, 8, 0).bola(9, cor, -10, 11, 0).bola(8.5, cor, 13, 23, 0).por(new T.ConeGeometry(4, 10, 6), COR.lar, 23, 22, 0, 0, -PI / 2).bola(1.8, "#3a2418", 17, 26, 6).bola(1.8, "#3a2418", 17, 26, -6).malha(false); }
peca(0, 0, 0, 2, g => { // família de patos descendo o rio, e borboletas no campo
  const ps = [0, 1, 2, 3].map(i => { const m = pato(i ? COR.am : COR.br); m.scale.setScalar(i ? .75 : 1.25); g.add(m); return m; });
  const asas = Array.from({ length: 16 }, (_, i) => { const b = new T.Group(), c = lisa([COR.br, COR.am, COR.rosa, COR.lil][i % 4], { side: T.DoubleSide }), as = [-1, 1].map(l => { const p = new T.Group(), q = new T.Mesh(new T.CircleGeometry(8, 8), c); q.rotation.x = -PI / 2; q.position.z = l * 7; p.add(q); b.add(p); return p; }); g.add(b); const [x, z] = [[-280, 260], [300, 800], [900, 300], [820, 900], [-250, -560], [300, -480], [-560, 300], [1250, 300]][i % 8]; return [b, as, x, z, sorte() * 6]; });
  return [t => {
    ps.forEach((m, i) => { const u = (.18 + t * .006 - i * .0085) % .62 + .12, n = u * 260, p = LEITO[n | 0], q = LEITO[(n | 0) + 1], k = n % 1; m.position.set(p.x + (q.x - p.x) * k + p.dz * 18, AGUA_Y + 3 + Math.sin(t * 2 + i) * 1.4, p.z + (q.z - p.z) * k - p.dx * 18 + Math.sin(t * .8 + i) * 7); m.rotation.y = -Math.atan2(p.dz, p.dx); });
    for (const [b, as, x, z, f] of asas) { b.position.set(x + Math.sin(t * .31 + f) * 150 + Math.sin(t * 1.3 + f) * 20, 46 + Math.sin(t * 2.1 + f) * 16, z + Math.cos(t * .27 + f * 2) * 130); b.rotation.y = f + t * .4; const v = Math.abs(Math.sin(t * 9 + f)) * 1.15; as[0].rotation.x = v; as[1].rotation.x = -v; }
  }];
});
