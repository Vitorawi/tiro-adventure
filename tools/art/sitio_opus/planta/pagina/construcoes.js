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
function cercado(de, ate, L, vaos, z0 = L) { // folga na frente, para o trilho dos canteiros aparecer inteiro; os vãos são as entradas
  peca(0, 0, de, ate, g => { const o = new Obra(); for (const [a, b] of vaos) { cerca(o, a, z0, b, z0); if (z0 === L) cerca(o, L, a, L, b); } g.add(o.malha()); });
}
cercado(0, 0, 556, [[4, 370]], 240); cercado(1, 1, 556, [[4, 450]]); cercado(2, 2, 1186, [[4, 520], [640, 1080]]);
// ---------- vender: banca da vovó e barraca do Feirante ----------
peca(400, -165, 0, 2, g => { const o = new Obra(); desenho(o, "banca", 0, 0, { k: .52, ax: .6, ay: 333 }); g.add(o.malha()); });
// guardar, pomar e estufa moram em recantos.js; as oficinas, em producao.js
// ---------- cercado com porta: os animais moram em animais.js ----------
function roda(o, x0, z0, x1, z1, cor, porta) { const p = porta; cerca(o, x0, z0, x1, z0, cor); cerca(o, x0, z0, x0, z1, cor); cerca(o, x1, z0, x1, z1, cor); cerca(o, x0, z1, p - 44, z1, cor); cerca(o, p + 44, z1, x1, z1, cor); }
