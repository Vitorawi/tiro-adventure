// O que dá vida entre uma área e outra: lotes preparados, o comerciante e os detalhes do meio do caminho.
const MOITAS = [[-2318, 509, COR.rosa], [-2047, 570, COR.lil], [-1238, 999, COR.am], [-1602, 972, COR.lil], [-2003, 857, COR.am], [-933, 1396, COR.rosa], [430, 1830, COR.lil], [1110, 1608, COR.am], [1760, 679, COR.rosa], [1693, 1034, COR.lil], [1391, -1072, COR.rosa], [600, -1932, COR.lil],
  [-2590, -1524, COR.am], [-330, -972, COR.rosa], [480, -377, COR.am], [-1646, -786, COR.lil], [-737, -797, COR.am], [1426, -1015, COR.lil], [-1300, 742, COR.rosa], [-1021, 210, COR.lil], [-693, 339, COR.am], [70, 1211, COR.rosa], [1320, 616, COR.am], [-693, -1503, COR.rosa], [420, -1607, COR.lil]];

// ---------- peças pequenas ----------
function poste(o, x, z) { desenho(o, "lampiao", x, z, { ax: 30 / 158, k: .4 }); }
function banco(o, x, z, girado) { desenho(o, "banco", x, z, { vira: !!girado, k: .42, ay: 200 }); }
function barril(o, x, z, cor) { desenho(o, "barril", x, z, { k: .3, ay: 184, cor: cor === COR.am ? [1.05, 1, .8] : null }); }
function pedras(o, x, z, k = 1) { desenho(o, "pedras", x, z, { k: .46 * k, ay: 100 }); }
function feno(o, x, z) { desenho(o, "fardo", x, z, { k: .5, ay: 84, sa: .26 }); }
function girassol(o, x, z) { desenho(o, "girassois", x + (sorte() - .5) * 14, z + (sorte() - .5) * 14, { k: .29 + sorte() * .07, vira: sorte() < .5, vento: 1.1, sa: .2 }); }
function caixote(o, x, z, cor) { desenho(o, "caixote_maca", x, z, { k: .42, ay: 100, sa: .26, cor: cor === COR.verm ? null : [1.08, 1.04, .8] }); }
function sacos(o, x, z) { desenho(o, "sacos", x + 10, z, { k: .5, ay: 110, sa: .26 }); }

// ---------- lotes: estacas de verdade, corda frouxa, uma plaquinha com o desenho e o material já separado ----------
function corda(o, a, b, y = 33, queda = 9) { // de uma estaca à outra, fazendo barriga
  const n = 6, em = i => { const u = i / n; return [a[0] + (b[0] - a[0]) * u, y - queda * 4 * u * (1 - u), a[1] + (b[1] - a[1]) * u]; };
  for (let i = 0; i < n; i++) { const p = em(i), q = em(i + 1), L = Math.hypot(q[0] - p[0], q[2] - p[2]), deX = Math.abs(q[0] - p[0]) > Math.abs(q[2] - p[2]), inc = Math.atan2(q[1] - p[1], L); o.caixa(deX ? L + 2 : 3.4, 3.4, deX ? 3.4 : L + 2, COR.palha, (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2, 0, deX ? inc * Math.sign(q[0] - p[0]) : 0, deX ? 0 : -inc * Math.sign(q[2] - p[2])); }
}
/** Placa de madeira com um desenho no lugar da palavra. */
function placa(o, x, z, desenhado, k, k0 = .46) { desenho(o, "marco", x, z, { k: k0, ay: 146, sa: .24 }); desenho(o, desenhado, x, z, { k, ay: SITIO.q[desenhado][3] / 2 + 98 * k0 / k, ax: .5, sa: 0, ord: 1 }); }
const NA_PLACA = { pata: ["patinha", .4], martelo: ["pl_martelo", .27], cenoura: ["v_carrot", .27], caixa: ["espiga", .36] };
for (const [de, ate, x, z, w, d, tipo] of LOTES) peca(x, z, de, ate, g => {
  const o = new Obra(), a = w / 2, b = d / 2;
  if (tipo === "pata") { roda(o, -a, -b, a, b, COR.br, 0); desenho(o, "cocho", a - 80, -b + 46, { k: .5, ay: 112, sa: .24 }); feno(o, -a + 62, -b + 50); feno(o, -a + 74, -b + 104); } // o cercado já está de pé, só falta o bicho
  else { const c = [[-a, -b], [a, -b], [a, b], [-a, b]]; c.forEach((p, i) => { const q = c[(i + 1) % 4], L = Math.hypot(q[0] - p[0], q[1] - p[1]), n = Math.max(1, Math.round(L / 175)); for (let j = 0; j < n; j++) { const em = v => [p[0] + (q[0] - p[0]) * v / n, p[1] + (q[1] - p[1]) * v / n]; desenho(o, "estaca", ...em(j), { k: .24, ax: .32, ay: 190, sa: .2 }); corda(o, em(j), em(j + 1)); } }); }
  if (tipo === "martelo") { desenho(o, "toras", a - 74, -b + 62, { k: .42, ay: 150, sa: .24 }); desenho(o, "tabuas", -a + 70, -b + 56, { k: .44, ay: 112, sa: .24 }); }
  if (tipo === "cenoura") { sacos(o, a - 78, -b + 46); desenho(o, "regador", a - 168, -b + 44, { k: .3, ay: 122, sa: .24 }); }
  const [n, k] = NA_PLACA[tipo]; placa(o, tipo === "pata" ? 92 : a - (tipo === "caixa" ? 30 : 52), b + 22, n, k); g.add(o.malha());
});
peca(0, 0, 1, 1, g => { const o = new Obra(); for (const [x, z, w, d] of MARCADOS) for (const a of [-1, 1]) for (const b of [-1, 1]) desenho(o, "estaca", x + a * (w / 2 - 6), z + b * (d / 2 - 6), { k: .22, ax: .32, ay: 190, sa: .2 }); g.add(o.malha()); });

// ---------- em volta da casa ----------
peca(0, 0, 0, 2, g => {
  const o = new Obra(); for (const [x, z] of [[-440, -110], [250, -108], [690, 12]]) poste(o, x, z);
  barril(o, -395, -52, COR.lil); for (const [z, n] of [[-305, "r_calendula"], [-250, "r_margarida"], [-195, "r_lavanda"]]) desenho(o, n, -420, z, { k: .3, vento: .7, sa: .24 }); pedras(o, -500, -860); pedras(o, 640, -960, .8);
  desenho(o, "toco", -620, 560, { k: .4, ay: 96 });
  for (const [x, z] of [[-320, -760], [-255, -880]]) desenho(o, "colmeia", x, z, { k: .4, ay: 262 }); // colmeias
  for (let i = 0; i < 5; i++) girassol(o, -345 + i * 68, -404 - (i % 2) * 46); g.add(o.malha());
});

// ---------- caminhos, produção, guardar e campo ----------
peca(0, 0, 0, 2, g => { const o = new Obra(); for (const [x, z, k] of [[-2328, -786, 1.2], [1625, 822, 1.1], [-300, 1034, .8], [700, 1661, 1], [-2630, -1607, 1], [1250, 1193, .8], [60, -1932, .9]]) pedras(o, x, z, k); g.add(o.malha()); });
peca(0, 0, 1, 2, g => {
  const o = new Obra(); for (const [x, z] of [[-1010, 108], [-1995, 535], [-2070, 108], [-620, -1326], [-1395, -1326], [1200, 14], [10, 1240], [-10, 760], [690, -1290], [-400, 1600], [690, -560], [-590, 110]]) poste(o, x, z);
  for (const [x, z, c] of [[-1720, -112, COR.am], [-1300, -112, COR.am], [935, -420, COR.lil], [-140, 1310, COR.rosa], [40, 1310, COR.am], [500, -300, COR.rosa]]) barril(o, x, z, c);
  banco(o, -160, 650, 1); banco(o, 600, -250); banco(o, -140, 1010, 1); banco(o, 1236, -204); 
  sacos(o, -120, 1570); caixote(o, -170, 1600, COR.lar); caixote(o, 40, 1540, COR.am); caixote(o, 92, 1548, COR.verm); feno(o, 200, 1560); feno(o, 276, 1566, .1); feno(o, 236, 1610, -.2);
  for (const [x, z, a] of [[-640, -1990, .4], [-665, -1950, -.2], [-560, -1620, .9], [135, -1610, .3], [155, -1670, -.4]]) feno(o, x, z, a); for (let i = 0; i < 9; i++) girassol(o, 1200 + (i % 3) * 78, 620 + (i / 3 | 0) * 78);
  g.add(o.malha());
});
peca(0, 0, 0, 1, g => { const o = new Obra(); for (const [x, z, k] of [[820, 760, 1], [240, 930, .8], [980, 1080, .7]]) pedras(o, x, z, k); for (const [x, z, c] of [[330, 760, COR.rosa], [940, 640, COR.am], [700, 1010, COR.lil]]) moita(o, x, z, .7, c); g.add(o.malha()); });
