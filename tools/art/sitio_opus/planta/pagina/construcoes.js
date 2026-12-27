// Tudo que fica em pé no sítio. Cada peça diz em que fase aparece (de) e em qual some (ate).
const PECAS = [];
function peca(x, z, de, ate, monta) { PECAS.push({ x, z, de, ate, monta }); }

// ---------- casa da vovó e terreiro ----------
peca(-200, -215, 0, 2, g => {
  const o = new Obra();
  o.caixa(222, 22, 262, COR.pedra2, 50, 11, -10).caixa(210, 158, 250, COR.creme, 50, 100, -10).telhado(250, 240, 140, COR.telha, COR.creme, 50, 178, -10, 26, 1); // casa: a empena é a frente
  o.caixa(152, 22, 172, COR.pedra2, -120, 11, -50).caixa(140, 118, 160, COR.creme, -120, 80, -50).telhado(140, 184, 84, COR.telha, COR.creme, -128, 138, -50, 20); // o puxadinho da cozinha
  o.caixa(142, 14, 96, COR.mad, -122, 11, 78); for (const x of [-188, -128, -58]) o.caixa(8, 50, 8, COR.br, x, 40, 122); o.caixa(136, 8, 7, COR.br, -122, 62, 122).caixa(7, 8, 88, COR.br, -188, 62, 78); // varandinha
  o.caixa(74, 124, 8, COR.mad2, 50, 84, 116).bola(6, COR.am, 76, 80, 122).caixa(110, 11, 30, COR.pedra, 50, 16, 134).caixa(130, 8, 30, COR.pedra, 50, 4, 158); // porta e degraus
  for (const x of [0, 100]) o.caixa(8, 34, 8, COR.mad, x, 146, 136, 0, 0, -.5); o.telhado(62, 116, 40, COR.telha, COR.mad, 50, 156, 138, 8, 1);
  o.cil(24, 24, 8, COR.luz, 50, 248, 116, 18, 0, 0, PI / 2).caixa(54, 50, 7, COR.luz, -122, 96, 32).caixa(64, 7, 14, COR.mad, -122, 68, 35);
  for (const z of [-78, 48]) o.caixa(7, 60, 58, COR.luz, 156, 108, z).caixa(16, 14, 70, COR.mad, 162, 70, z);
  o.caixa(42, 110, 42, "#d9a679", 104, 290, -76).caixa(52, 11, 52, COR.telha2, 104, 348, -76);
  const m = o.malha(); m.traverse(p => { if (p.isMesh) p.material = new T.MeshBasicMaterial({ colorWrite: false, depthWrite: false }); }); g.add(m); // a casa de verdade é o desenho (casa.js); estes blocos só fazem a sombra dela
});

// ---------- horta: quadros de 9 canteiros que se encaixam em volta do poço ----------
// os canteiros moram em horta.js
function cercado(de, ate, L, portas) { peca(0, 0, de, ate, g => { const o = new Obra(), a = 4, b = L, m = (a + b) / 2, v = 52; for (const [x0, z0, x1, z1] of [[b, a, b, portas ? m - v : b], ...(portas ? [[b, m + v, b, b], [a, b, m - v, b], [m + v, b, b, b]] : [[a, b, b, b]])]) cerca(o, x0, z0, x1, z1); g.add(o.malha()); }); }
cercado(0, 1, 522); cercado(2, 2, 1156, true);
// ---------- vender: banca da vovó e barraca do Feirante ----------
peca(360, -165, 0, 2, g => { const o = new Obra(); desenho(o, "banca", 0, 0, { k: .52, ax: .6, ay: 333 }); g.add(o.malha()); });
// ---------- guardar: silo e armazém ----------
function silo(o, x, z, r, h, cor) { o.cil(r + 6, r + 8, 14, COR.pedra2, x, 7, z, 26).cil(r, r, h, cor, x, h / 2, z, 26).por(new T.SphereGeometry(r + 3, 22, 9, 0, 6.3, 0, PI / 2), COR.telha, x, h, z).bola(8, COR.am, x, h + r + 6, z); for (let y = 46; y < h; y += 46) o.cil(r + 2, r + 2, 6, "#c98d55", x, y, z, 26); o.caixa(34, 48, 8, COR.mad2, x, 36, z + r).caixa(8, 40, 24, COR.luz, x + r, h * .66, z); }
peca(150, 1365, 1, 1, g => { const o = new Obra(); silo(o, 0, 0, 62, 184, COR.creme); g.add(o.malha()); });
peca(150, 1365, 2, 2, g => { const o = new Obra(); silo(o, 8, -12, 70, 236, COR.creme); silo(o, 185, 0, 60, 178, COR.creme); g.add(o.malha()); });
function armazem(g, w) {
  const o = new Obra(); o.caixa(w + 14, 12, 206, COR.pedra2, 0, 6, 0).caixa(w, 112, 190, COR.verm, 0, 62, 0).telhado(w, 190, 80, "#8f6a58", COR.verm, 0, 118, 0, 16);
  o.caixa(94, 88, 7, "#b8402f", 0, 54, 95).caixa(94, 7, 10, COR.br, 0, 98, 96).caixa(7, 88, 10, COR.br, -46, 54, 96).caixa(7, 88, 10, COR.br, 46, 54, 96).caixa(118, 7, 9, COR.br, 0, 54, 97, 0, .75).caixa(118, 7, 9, COR.br, 0, 54, 97, 0, -.75);
  for (const x of w > 260 ? [-120, 120] : []) o.caixa(46, 40, 8, COR.luz, x, 66, 95); o.caixa(8, 44, 44, COR.luz, w / 2, 78, 0).caixa(10, 6, 56, COR.br, w / 2, 53, 0).caixa(8, 34, 34, COR.br, w / 2 + 2, 140, 0);
  o.caixa(42, 42, 42, COR.mad, w / 2 + 44, 21, 60).caixa(36, 36, 36, COR.palha, w / 2 + 42, 18, 10); g.add(o.malha());
}
peca(-290, 1420, 1, 1, g => armazem(g, 220)); peca(-350, 1420, 2, 2, g => armazem(g, 340));

// ---------- cercado com porta: os animais moram em animais.js ----------
function roda(o, x0, z0, x1, z1, cor, porta) { const p = porta; cerca(o, x0, z0, x1, z0, cor); cerca(o, x0, z0, x0, z1, cor); cerca(o, x1, z0, x1, z1, cor); cerca(o, x0, z1, p - 44, z1, cor); cerca(o, p + 44, z1, x1, z1, cor); }

// ---------- produção: uma rua de oficinas ----------
peca(-1140, -240, 1, 2, g => { // bancada: telheiro aberto com lenha e ferramentas
  const o = new Obra(); o.caixa(216, 9, 170, COR.pedra2, 0, 4, 0); for (const x of [-94, 94]) for (const z of [-70, 70]) o.caixa(12, 122, 12, COR.mad2, x, 61, z); o.telhado(210, 160, 62, COR.mad, COR.mad2, 0, 120, 0, 18);
  o.caixa(200, 70, 8, COR.mad, 0, 60, -70).caixa(126, 11, 52, COR.palha, 8, 56, 26).caixa(12, 50, 40, COR.mad2, -44, 28, 26).caixa(12, 50, 40, COR.mad2, 60, 28, 26).caixa(54, 6, 13, COR.br, 16, 65, 24, .4).caixa(20, 14, 14, COR.verm, -26, 68, 30); toras(o, 158, 30, 3); g.add(o.malha());
});
peca(-1500, -245, 1, 2, g => { // queijaria
  const o = new Obra(); o.caixa(216, 12, 180, COR.pedra2, 0, 6, 0).caixa(200, 108, 160, COR.br, 0, 60, 0).telhado(200, 160, 76, COR.azul, COR.br, 0, 114, 0, 18).caixa(48, 74, 7, COR.mad2, -40, 46, 80).caixa(62, 38, 7, COR.luz, 44, 64, 80).caixa(7, 40, 60, COR.luz, 100, 66, 0);
  o.cil(34, 34, 18, COR.am, 0, 150, 84, 22, 0, 0, PI / 2).cil(6, 6, 20, "#dda420", -10, 156, 85, 10, 0, 0, PI / 2).cil(5, 5, 20, "#dda420", 12, 142, 85, 10, 0, 0, PI / 2); for (const [x, z] of [[122, 60], [144, 34], [124, 14]]) o.cil(12, 16, 40, COR.escuro, x, 20, z, 14).cil(8, 9, 12, COR.br, x, 44, z, 12); g.add(o.malha());
});
peca(-1870, -330, 1, 2, g => { // moinho na beira do rio, o marco que se vê de longe
  const o = new Obra(); o.cil(98, 104, 14, COR.pedra2, 0, 7, 0, 22).cil(58, 90, 238, COR.creme, 0, 126, 0, 18).cil(63, 63, 12, COR.mad, 0, 244, 0, 18).por(new T.ConeGeometry(78, 84, 18), COR.telha, 0, 290, 0).caixa(48, 76, 12, COR.mad2, 0, 48, 82, 0, 0, -.13).caixa(32, 32, 10, COR.luz, 0, 138, 74).caixa(10, 32, 32, COR.luz, 72, 138, 0);
  for (const [x, z] of [[104, 62], [126, 34]]) o.bola(23, COR.palha, x, 20, z).cil(6, 9, 11, COR.palha, x, 42, z, 9); g.add(o.malha());
  const eixo = new T.Group(); eixo.position.set(0, 226, 82); const p = new Obra().cil(11, 11, 26, COR.mad2, 0, 0, -6, 12, 0, 0, PI / 2); for (let i = 0; i < 4; i++) { const a = i * PI / 2 + .4, c = Math.cos(a), s = Math.sin(a); p.caixa(134, 8, 7, COR.mad2, c * 70, s * 70, 6, 0, a).caixa(92, 36, 4, COR.br, c * 86 - s * 18, s * 86 + c * 18, 4, 0, a); } eixo.add(p.malha(false)); g.add(eixo); return [t => eixo.rotation.z = -t * .55];
});
function oficina(cor, teto, x) { peca(x, 285, 2, 2, g => { const o = new Obra(); o.caixa(196, 12, 170, COR.pedra2, 0, 6, 0).caixa(180, 92, 150, cor, 0, 52, 0).telhado(180, 150, 70, teto, cor, 0, 98, 0, 16).caixa(46, 66, 7, COR.mad2, 30, 42, 75).caixa(50, 34, 7, COR.luz, -40, 56, 75).caixa(7, 38, 56, COR.luz, 90, 58, 0); g.add(o.malha()); }); }
oficina("#e9b7a4", COR.lil, -1010); oficina("#cfe0b0", COR.telha, -1420);

// ---------- pomar e estufa ----------
peca(1010, -490, 1, 2, g => {
  const o = new Obra(); o.caixa(270, 20, 180, COR.pedra2, 0, 10, 0); for (let i = 0; i < 4; i++) { const x = -90 + i * 60; o.caixa(46, 14, 120, COR.solo, x, 26, 0); for (let j = 0; j < 4; j++) o.bola(14, ["#7fa03c", COR.rosa, "#94b548", COR.lil][(i + j) % 4], x, 42, -44 + j * 30); }
  for (const x of [-132, -44, 44, 132]) { for (const z of [-86, 86]) o.caixa(6, 92, 6, COR.br, x, 62, z); for (const l of [-1, 1]) o.caixa(6, 6, 108, COR.br, x, 138, l * 44, 0, 0, l * .66); } o.caixa(276, 8, 8, COR.br, 0, 171, 0); for (const z of [-86, 86]) o.caixa(272, 7, 7, COR.br, 0, 106, z); g.add(o.malha());
  const vidro = new T.MeshLambertMaterial({ color: "#cdeef0", transparent: true, opacity: .32, side: T.DoubleSide, depthWrite: false }), v = (w, h, x, y, z, ry, rx) => { const m = new T.Mesh(new T.PlaneGeometry(w, h), vidro); m.rotation.order = "YXZ"; m.rotation.y = ry; m.rotation.x = rx; m.position.set(x, y, z); g.add(m); }; v(268, 86, 0, 62, 87, 0, 0); v(172, 86, 133, 62, 0, PI / 2, 0); v(268, 106, 0, 139, 44, 0, -.91);
});
peca(1080, -230, 1, 2, g => [arvore(g, -120, 0, .95, COR.folha, COR.verm), bananeira(g, 110, -10, 1.15)]);
const POMAR = [[-150, -110], [30, -110], [210, -110], [-150, 70], [30, 70], [210, 70]];
peca(1455, 365, 2, 2, g => POMAR.map(([x, z], i) => i % 3 === 1 ? bananeira(g, x, z, .95) : arvore(g, x, z, .8, i % 2 ? COR.folha2 : COR.folha, [COR.lar, 0, COR.verm, COR.am, 0, COR.rosa][i])));

