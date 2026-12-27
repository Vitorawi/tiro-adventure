// Tudo que fica em pé no sítio. Cada peça diz em que fase aparece (de) e em qual some (ate).
const PECAS = [];
function peca(x, z, de, ate, monta) { PECAS.push({ x, z, de, ate, monta }); }

// ---------- casa da vovó e terreiro ----------
peca(-200, -215, 0, 2, g => {
  const o = new Obra();
  o.caixa(330, 14, 280, COR.pedra2, 0, 7, 0).caixa(310, 142, 230, COR.creme, 0, 84, -18).telhado(310, 262, 122, COR.telha, COR.creme, 0, 154, -18, 24);
  o.caixa(312, 24, 232, "#d9a679", 0, 25, -18);
  for (const x of [-150, -50, 50, 150]) o.caixa(9, 112, 9, COR.mad, x, 70, 126); o.caixa(336, 9, 78, COR.telha, 0, 134, 124, 0, 0, .3); // varanda
  o.caixa(330, 8, 60, COR.mad, 0, 17, 116).caixa(88, 11, 26, COR.pedra, 0, 6, 160);
  o.caixa(58, 96, 8, COR.mad2, 0, 66, 99).bola(4, COR.am, 20, 64, 104).caixa(56, 46, 7, COR.luz, -98, 88, 98).caixa(56, 46, 7, COR.luz, 98, 88, 98).caixa(64, 6, 11, COR.mad, -98, 62, 101).caixa(64, 6, 11, COR.mad, 98, 62, 101);
  o.caixa(7, 52, 60, COR.luz, 156, 92, -60).caixa(7, 52, 60, COR.luz, 156, 92, 44).caixa(11, 6, 70, COR.mad, 159, 64, -60).caixa(11, 6, 70, COR.mad, 159, 64, 44).cil(20, 20, 8, COR.luz, 157, 204, -18, 18, 0, PI / 2);
  o.caixa(42, 96, 42, "#d9a679", -86, 262, -60).caixa(52, 10, 52, COR.telha2, -86, 312, -60);
  flores(o, 190, -30, 42, 170, COR.rosa); flores(o, -118, 166, 96, 34, COR.lil); flores(o, 122, 166, 96, 34, COR.am);
  g.add(o.malha()); const fumo = [0, 1, 2, 3].map(() => { const m = new T.Mesh(new T.IcosahedronGeometry(20, 2), lisa("#fffaf0", { transparent: true })); g.add(m); return m; });
  return [t => fumo.forEach((m, i) => { const u = (t * .16 + i / 4) % 1; m.position.set(-86 + u * u * 74, 322 + u * 130, -60 - u * 16); m.scale.setScalar(.45 + u * 1.2); m.material.opacity = .85 * (1 - u); })];
});

// ---------- horta: quadros de 9 canteiros que se encaixam em volta do poço ----------
const PASSO = 165, QUADRO = [20, 640];
function canteiro(o, x, z) { o.caixa(150, 12, 150, COR.mad, x, 6, z).caixa(136, 12, 136, COR.solo, x, 9, z); for (let i = -2; i < 3; i++) o.caixa(128, 5, 9, "#7a4c31", x, 16, z + i * 26); }
function quadro(q, de, ate, so) {
  const [x0, z0] = [QUADRO[q % 2], QUADRO[q >> 1]];
  peca(x0 + 247, z0 + 247, de, ate, g => {
    const o = new Obra(), vivas = [];
    for (let i = 0; i < 9; i++) {
      const x = (i % 3 - 1) * PASSO, z = ((i / 3 | 0) - 1) * PASSO; if (so && !so.includes(i)) continue; canteiro(o, x, z);
      const p = new Obra(); PLANTAS[so ? i % 2 * 0 : (i * 2 + (i / 3 | 0) + q * 5) % 6](p); const m = p.malha(); m.position.set(x, 13, z); m.scale.setScalar(1.12); g.add(m); const f = sorte() * 6; vivas.push(t => { m.rotation.z = Math.sin(t * 1.6 + f) * .035; });
    }
    g.add(o.malha()); return vivas;
  });
}
quadro(0, 0, 0, [0, 1]); quadro(0, 1, 2); quadro(1, 2, 2); quadro(2, 2, 2); quadro(3, 2, 2);
function cercado(de, ate, L, portas) { peca(0, 0, de, ate, g => { const o = new Obra(), a = 4, b = L, m = (a + b) / 2, v = 52; for (const [x0, z0, x1, z1] of [[b, a, b, portas ? m - v : b], ...(portas ? [[b, m + v, b, b], [a, b, m - v, b], [m + v, b, b, b]] : [[a, b, b, b]])]) cerca(o, x0, z0, x1, z1); g.add(o.malha()); }); }
cercado(0, 1, 522); cercado(2, 2, 1156, true);
peca(582, 582, 1, 2, g => { // o poço no encontro dos quatro quadros
  const o = new Obra().cil(43, 46, 40, COR.pedra2, 0, 20, 0, 16).cil(36, 36, 2, "#2e9fb0", 0, 41, 0, 16).cil(47, 47, 7, COR.pedra, 0, 38, 0, 16).cil(35, 35, 9, "#2e9fb0", 0, 38.5, 0, 16);
  for (const x of [-38, 38]) o.caixa(8, 104, 8, COR.mad2, x, 76, 0); o.telhado(94, 78, 34, COR.telha, COR.mad, 0, 126, 0, 8).cil(4, 4, 80, COR.mad, 0, 100, 0, 8, 0, PI / 2); g.add(o.malha());
});
peca(592, 330, 1, 1, g => { // o espantalho espera no canto da cerca
  const o = new Obra().cil(4, 5, 118, COR.mad2, 0, 59, 0, 7).caixa(92, 7, 7, COR.mad2, 0, 84, 0).caixa(40, 46, 22, COR.azul, 0, 76, 0).bola(19, COR.palha, 0, 116, 0, 2).cil(29, 29, 4, COR.mad, 0, 128, 0, 16).por(new T.ConeGeometry(17, 25, 14), COR.mad, 0, 142, 0); const m = o.malha(); g.add(m); return [t => m.rotation.z = Math.sin(t * 1.3) * .04];
});

// ---------- vender: banca da vovó e barraca do Feirante ----------
peca(200, -235, 0, 2, g => {
  const o = new Obra(); for (const x of [-78, 78]) for (const [z, h] of [[-42, 146], [44, 116]]) o.caixa(8, h, 8, COR.mad2, x, h / 2, z);
  o.caixa(164, 48, 46, COR.mad, 0, 24, 22).caixa(172, 7, 56, COR.palha, 0, 50, 22); toldo(o, 0, 134, 2, 190, 122);
  for (let i = 0; i < 4; i++) { const x = -60 + i * 40; o.caixa(34, 14, 34, COR.mad2, x, 60, 24); for (let j = 0; j < 5; j++) o.bola(8, [COR.lar, COR.verm, "#b7d47a", COR.am][i], x + (j % 3 - 1) * 10, 70 + (j > 2 ? 6 : 0), 20 + (j % 2) * 12); }
  o.caixa(38, 34, 38, COR.mad, 112, 17, 28).bola(17, COR.lar, 112, 42, 28); g.add(o.malha());
});
peca(1010, -1095, 1, 2, g => {
  const o = new Obra(); for (const x of [-56, 56]) o.cil(29, 29, 9, COR.mad2, x, 29, 50, 18, 0, 0, PI / 2).cil(9, 9, 13, COR.am, x, 29, 51, 12, 0, 0, PI / 2);
  o.caixa(172, 13, 84, COR.mad, 0, 40, 0).caixa(172, 34, 7, COR.azul, 0, 62, 42).caixa(7, 34, 84, COR.azul, 86, 62, 0); for (const x of [-78, 78]) for (const z of [-38, 38]) o.caixa(7, 90, 7, COR.br, x, 90, z);
  const n = 9; for (let i = 0; i < n; i++) o.por(new T.CylinderGeometry(56, 56, 192 / n, 16, 1, false, 0, PI), i % 2 ? COR.br : COR.azul, -96 + (i + .5) * 192 / n, 130, 0, 0, PI / 2);
  for (let i = 0; i < 4; i++) o.bola(14, [COR.verm, COR.am, COR.lar, COR.rosa][i], -54 + i * 36, 84, 16); o.caixa(90, 8, 8, COR.mad2, -128, 40, 0); g.add(o.malha());
});
peca(840, -1150, 1, 2, g => { // porteira da estrada, depois da ponte
  const o = new Obra(); for (const x of [-78, 78]) o.caixa(16, 150, 16, COR.mad2, x, 75, -60); o.caixa(200, 17, 18, COR.mad, 0, 150, -60).caixa(110, 34, 8, COR.palha, 0, 118, -58); cerca(o, 86, -60, 250, -60, COR.mad); cerca(o, -86, -60, -230, -60, COR.mad); g.add(o.malha()); return [bandeiras(g, new T.Vector3(-78, 146, -50), new T.Vector3(78, 146, -50), 7, 6)];
});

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

// ---------- animais, do outro lado do rio ----------
function roda(o, x0, z0, x1, z1, cor, porta) { const p = porta; cerca(o, x0, z0, x1, z0, cor); cerca(o, x0, z0, x0, z1, cor); cerca(o, x1, z0, x1, z1, cor); cerca(o, x0, z1, p - 44, z1, cor); cerca(o, p + 44, z1, x1, z1, cor); }
function galinheiro(g, n, fundo) {
  const o = new Obra(), z0 = -190 - fundo; roda(o, -230, z0, 230, 180, COR.br, 0); const cz = z0 + 100;
  for (const x of [-92, 92]) for (const z of [-54, 54]) o.caixa(10, 34, 10, COR.mad2, x, 17, cz + z); o.caixa(214, 86, 126, COR.am, 0, 76, cz).telhado(214, 126, 62, COR.telha, COR.am, 0, 118, cz, 16).caixa(44, 48, 7, COR.mad2, 0, 62, cz + 63).caixa(40, 5, 92, COR.mad, 0, 20, cz + 104, 0, 0, .42);
  for (const x of [-68, 68]) o.caixa(44, 32, 7, COR.br, x, 82, cz + 63); o.caixa(7, 34, 44, COR.br, 107, 82, cz);
  for (let i = 0; i < n; i++) { const x = -160 + i % 4 * 106, z = cz + 170 + (i >> 2) * 82; if (Math.abs(x) < 30) continue; o.por(new T.TorusGeometry(19, 9, 6, 14), COR.palha, x, 9, z, 0, 0, PI / 2); if (i % 2) o.bola(8, COR.br, x, 14, z); }
  o.caixa(74, 13, 24, COR.mad, 150, 7, 120).caixa(64, 6, 16, COR.am, 150, 14, 120); g.add(o.malha());
  return Array.from({ length: n }, (_, i) => passear(g, galinha([COR.br, "#c9743f", "#5b4a4a"][i % 3]), 17, pedaco([-200, cz + 140, 200, 150], 4, n / 4, i), 34, -.5));
}
peca(-200, -1420, 1, 1, g => galinheiro(g, 4, 0)); peca(-200, -1420, 2, 2, g => galinheiro(g, 8, 130));
function curral(g, n, fundo) {
  const o = new Obra(), z0 = -190 - fundo, cz = z0 + 100; roda(o, -290, z0, 290, 180, COR.mad, 0);
  o.caixa(300, 108, 160, COR.mad, -60, 54, cz).telhado(300, 160, 78, COR.palha, COR.mad, -60, 108, cz, 20).caixa(104, 80, 7, "#6b3f26", -60, 42, cz + 80).caixa(116, 8, 11, COR.br, -60, 84, cz + 81).caixa(7, 40, 54, "#6b3f26", 91, 62, cz);
  for (const [x, z] of [[170, cz - 30], [226, cz - 26], [198, cz + 20]]) o.cil(28, 28, 44, COR.palha, x, 28, z, 16, 0, PI / 2); o.caixa(110, 22, 34, COR.pedra2, 206, 11, 130).caixa(98, 4, 24, "#42b4bd", 206, 22, 130); g.add(o.malha());
  return Array.from({ length: n }, (_, i) => passear(g, vaca(i % 3 === 1 ? "#c98a54" : COR.br, i % 3 === 1 ? "#a5673c" : i % 3 ? "#4c4040" : "#8a5a3f"), 44, pedaco([-270, cz + 125, 250, 115], n / 2, 2, i), 22, 0));
}
peca(-920, -1420, 1, 1, g => curral(g, 4, 0)); peca(-920, -1420, 2, 2, g => curral(g, 6, 130));
peca(-1500, -1420, 2, 2, g => { const o = new Obra(); roda(o, -170, -240, 170, 180, COR.br, 0); o.caixa(150, 70, 90, COR.azul, 0, 35, -170).telhado(150, 90, 46, COR.br, COR.azul, 0, 70, -170, 14).caixa(46, 50, 7, "#3b6f8c", 0, 26, -125); g.add(o.malha()); return [0, 1, 2].map(i => passear(g, ovelha(), 28, pedaco([-160, -70, 160, 150], 3, 1, i), 24, -.12)); });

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

// ---------- cantinho do Tiro ----------
peca(-590, -140, 1, 2, g => { // quintal de brincar
  const o = new Obra(); o.caixa(96, 62, 88, COR.verm, -92, 31, -34).telhado(88, 96, 42, COR.azul, COR.verm, -92, 62, -34, 12).cil(20, 20, 6, "#5a2a20", -92, 28, 11, 16, 0, 0, PI / 2).caixa(40, 28, 6, "#5a2a20", -92, 14, 11);
  for (const x of [38, 104]) o.caixa(7, 66, 7, COR.mad, x, 33, -46); o.cil(27, 21, 26, COR.palha, 30, 13, 66, 16).bola(11, COR.verm, 22, 30, 62).bola(11, COR.azul, 38, 31, 70).bola(11, COR.am, 32, 33, 56); for (const z of [30, 70, 110]) o.por(new T.ConeGeometry(11, 32, 12), COR.telha, 126, 16, z).cil(7, 8, 6, COR.br, 126, 15, z); g.add(o.malha());
  const arco = new T.Mesh(new T.TorusGeometry(30, 5, 8, 28), lisa(COR.am)); arco.position.set(71, 62, -46); arco.castShadow = true; g.add(arco); return [t => arco.rotation.y = Math.sin(t * 1.3) * .3];
});
peca(-745, -410, 1, 2, g => { // palco de truques
  const o = new Obra(); o.caixa(240, 26, 160, COR.mad, 0, 13, 0).caixa(228, 5, 148, COR.palha, 0, 28, 0); for (const x of [-108, 108]) o.caixa(11, 164, 11, COR.mad2, x, 104, -70); o.caixa(216, 118, 6, COR.verm, 0, 92, -74); for (let i = 0; i < 9; i++) o.caixa(8, 118, 6, "#b8402f", -100 + i * 25, 92, -71); o.caixa(236, 26, 16, COR.am, 0, 176, -70); for (const x of [-70, 0, 70]) o.caixa(52, 24, 20, COR.mad, x, 12, 140); g.add(o.malha()); return [bandeiras(g, new T.Vector3(-108, 160, -58), new T.Vector3(108, 160, -58), 9, 9)];
});
