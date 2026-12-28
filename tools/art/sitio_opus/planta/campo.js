// O sítio e o campo da volta: entra no meio de chao.js só quando o mapa do jogo é gerado (exportar.js). A página da prévia não muda.
// Medidas em unidades da prévia; na sala do jogo: x = ((x - z) * .7071 + 1900) / 2, y = (1750 + (x + z) * .40825) / 2.
const SALA_Y = (x, z) => (1750 + (x + z) * .40825) / 2, DA_SALA = (X, Y) => { const a = (2 * X - 1900) / .7071, b = (2 * Y - 1750) / .40825; return [(a + b) / 2, (b - a) / 2]; };
// depois do sítio o chão vem na direção de quem olha: tudo cresce (a mesma conta em sitio_art.py e no shader do chão)
const DE_PERTO = (x, z) => 1 + 1.3 * Math.max(0, Math.min(1.1, (SALA_Y(x, z) - 1470) / 700));
// o contorno do sítio, um degrau acima do campo
const SITIO_VOLTA = [[2107, -517], [1783, -986], [1426, -1503], [993, -1848], [480, -2154], [40, -2483], [-636, -2622], [-1505, -2658], [-2177, -2640], [-2610, -2511], [-2742, -1995], [-2760, -1100], [-2670, 120], [-2430, 616], [-2068, 902], [-1678, 1043], [-1180, 1228], [-780, 1661], [-220, 1915], [420, 1936], [1017, 1788], [1508, 1428], [1917, 999], [2107, 521]];
const VOLTA = new T.CatmullRomCurve3(SITIO_VOLTA.map(([x, z]) => new T.Vector3(x, 0, z)), true, "centripetal").getSpacedPoints(260).slice(0, -1).map(p => [p.x, p.z]); window.VOLTA = VOLTA;
const NO_SITIO = (x, z) => { let d = false; for (let i = 0, j = VOLTA.length - 1; i < VOLTA.length; j = i++) { const [a, b] = VOLTA[i], [c, e] = VOLTA[j]; if (b > z !== e > z && x < (c - a) * (z - b) / (e - b) + a) d = !d; } return d; };

// as duas estradas que saem para a frente alargam no caminho: cada trecho é uma estradinha com a sua largura
function naFrente(largura, sala) {
  const c = new T.CatmullRomCurve3(sala.map(v => { const [x, z] = DA_SALA(...v); return new T.Vector3(x, 0, z); }), false, "centripetal").getPoints(44).map(p => [p.x, p.z]);
  for (let i = 1; i < c.length; i++) ESTRADAS.push([1, 2, largura * DE_PERTO(...c[i]), [c[i - 1], c[i]]]);
}
naFrente(92, [[405, 1190], [382, 1330], [410, 1470], [520, 1610], [700, 1730], [900, 1850], [1070, 2010], [1150, 2260]]);
naFrente(96, [[1846, 828], [1960, 850], [2070, 905], [2190, 940]]);
const LONGE_ESTRADA = (x, z, folga) => !ESTRADAS.some(([, , l, v]) => v.some((p, i) => { if (!i) return false; const [a, b] = v[i - 1], dx = p[0] - a, dz = p[1] - b, u = Math.max(0, Math.min(1, ((x - a) * dx + (z - b) * dz) / (dx * dx + dz * dz || 1))); return Math.hypot(a + dx * u - x, b + dz * u - z) < l / 2 + folga; }));
const NA_ESTRADA = (x, z) => !LONGE_ESTRADA(x, z, 20), LONGE_RIO = (x, z, folga) => !LEITO.some(p => Math.hypot(p.x - x, p.z - z) < p.w + folga);

// terreiros de terra batida: [x, z, largura, fundo, canto]
const TERREIROS = [
  [-2500, -250, 1370, 310, 100], // a fila das oficinas
  [-430, -1560, 480, 190, 70], [-1200, -1560, 480, 190, 70], // na frente dos abrigos
  [-1580, 170, 280, 260, 60], // o pátio da lenha
];
// chão de cada canto do sítio: "arada" (terra com sulcos), "palha" (feno e curral), "restolho" (trigo cortado)
const PISOS = [
  [-430, -1885, 385, 372, "palha"], [-1172, -1885, 385, 372, "palha"], [-1880, -1885, 385, 372, "palha"], [-2436, -1885, 385, 372, "arada"],
  [-2000, 170, 285, 250, "arada"], [-2420, 170, 285, 250, "arada"], [-2050, -2520, 1560, 330, "restolho"],
];
// lavouras: [x, z, largura, fundo, planta, tamanho, passo de lado, passo de fundo, cerca]
const [TX, TZ] = DA_SALA(1420, 1610), [GX, GZ] = DA_SALA(815, 1585);
const CAMPOS = [
  [-1840, 690, 590, 250, "corn4", .40, 74, 62, "br"], [-985, 770, 410, 330, "wheat4", .42, 62, 58, "br"],
  [-1975, 195, 235, 200, "pumpkin4", .30, 78, 66, ""], [-2395, 195, 235, 200, "girassois", .34, 78, 66, ""], [-2410, -1860, 335, 322, "corn3", .38, 84, 80, "br"],
  [TX - 300, TZ - 250, 600, 500, "wheat4", .50, 78, 72, "mad"], [GX - 190, GZ - 160, 380, 320, "girassois", .42, 98, 90, "mad"],
];
const EM_LAVOURA = (x, z, f) => CAMPOS.some(([a, b, w, d]) => x > a - f && x < a + w + f && z > b - f && z < b + d + f) || PISOS.some(([a, b, w, d]) => x > a - f && x < a + w + f && z > b - f && z < b + d + f) || TERREIROS.some(([a, b, w, d]) => x > a - f && x < a + w + f && z > b - f && z < b + d + f);

function pintarTerreiros(g, a, caixa) { for (const [x, z, w, d, r] of TERREIROS) { caixa(g, x - a / 2, z - a / 2, w + a, d + a, r); g.fill(); } }
function pintarCampo(g, claro) { // antes das estradas: o campo é mais fundo; dentro do sítio o gramado é aparado e pega mais sol
  const volta = () => { g.beginPath(); VOLTA.forEach((p, i) => i ? g.lineTo(...p) : g.moveTo(...p)); g.closePath(); };
  g.fillStyle = "rgba(96,112,34,.20)"; g.fillRect(LADO.x0, LADO.z0, LADO.t, LADO.t);
  g.save(); volta(); g.clip(); g.fillStyle = "rgba(222,206,104,.34)"; g.fillRect(LADO.x0, LADO.z0, LADO.t, LADO.t);
  g.lineWidth = 46; g.strokeStyle = "rgba(92,106,30,.22)"; volta(); g.stroke(); g.restore(); // a beirada, de capim alto
}
function pintarPisos(g, caixa) {
  let s = 91; const sor = () => (s = s * 16807 % 2147483647) / 2147483647;
  const risca = (x, z, w, d, passo, largo, cor) => { g.strokeStyle = cor; g.lineWidth = largo; for (let i = passo / 2; i < d; i += passo) { g.beginPath(); g.moveTo(x, z + i); for (let k = 0; k <= w; k += 40) g.lineTo(x + k, z + i + (sor() - .5) * 5); g.lineTo(x + w, z + i); g.stroke(); } };
  for (const [x, z, w, d, n] of [...PISOS, ...CAMPOS.map(([x, z, w, d, planta]) => [x - 26, z - 26, w + 52, d + 52, planta[0] === "w" ? "trigal" : "arada"])]) {
    g.save(); caixa(g, x, z, w, d, 30); const [beira, meio, sulco] = { arada: ["#b98049", "#a86d3a", "rgba(96,52,24,.42)"], palha: ["#cfa866", "#dfbd7e", "rgba(172,122,58,.20)"], restolho: ["#c9ac58", "#d8bb62", "rgba(150,112,44,.34)"], trigal: ["#bf9048", "#b88a42", "rgba(120,80,30,.30)"] }[n];
    g.lineWidth = 14; g.strokeStyle = beira; g.stroke(); g.fillStyle = meio; g.fill(); g.clip();
    risca(x, z, w, d, n === "restolho" ? 46 : 33, n === "palha" ? 6 : n === "restolho" ? 16 : 13, sulco); if (n !== "palha") risca(x, z + 15, w, d, n === "restolho" ? 46 : 33, 5, "rgba(255,226,160,.22)");
    if (n === "palha") for (let i = 0; i < 90; i++) { g.strokeStyle = i % 2 ? "rgba(246,220,140,.55)" : "rgba(190,142,70,.35)"; g.lineWidth = 4; const a = x + sor() * w, b = z + sor() * d, r = sor() * 3; g.beginPath(); g.moveTo(a, b); g.lineTo(a + 26 * Math.cos(r), b + 26 * Math.sin(r)); g.stroke(); }
    g.restore();
  }
}

{ // a mata: fora do sítio, em grupos no fundo e dos lados; na frente o campo é aberto. Rosa é a exceção, não a regra
  let s = 4177; const sor = () => (s = s * 16807 % 2147483647) / 2147483647, longe = (x, z, r) => MATO.every(([a, b, k]) => Math.hypot(a - x, b - z) > r * (.4 + .6 * k));
  for (let i = MATO.length; i--;) { const [x, z] = MATO[i]; if (EM_LAVOURA(x, z, 40) || !LONGE_ESTRADA(x, z, 34)) MATO.splice(i, 1); else if (MATO[i][3] === 2 && i % 3) MATO[i][3] = i % 2; }
  const grupo = (x, z) => Math.sin(x * .0021 + 1.9 * Math.sin(z * .0013)) * Math.sin(z * .0025 + 1.4 * Math.sin(x * .0017)) + .35 * Math.sin(x * .0067 + z * .0043);
  for (let i = 0; i < 9000; i++) {
    const x = LADO.x0 + sor() * LADO.t, z = LADO.z0 + sor() * LADO.t, X = ((x - z) * .7071 + 1900) / 2, Y = SALA_Y(x, z), cor = sor() < .14 ? 2 : sor() * 2 | 0, k = .7 + sor() * .5;
    if (X < -230 || X > 2200 || Y < -160 || Y > 1330 || grupo(x, z) < (Y < 420 ? .16 : .34) || NO_SITIO(x, z) || EM_LAVOURA(x, z, 90) || !LONGE_ESTRADA(x, z, 90) || !LONGE_RIO(x, z, 90) || !longe(x, z, 190 + 130 * sor()) || VOLTA.some(([a, b]) => Math.hypot(a - x, b - z) < 110)) continue;
    MATO.push([x, z, k, cor]);
  }
  for (const [X, Y, k, cor] of [[-40, 1440, 1.0, 0], [95, 1555, .9, 1], [-70, 1690, 1.1, 0], [2060, 1395, .95, 1], [2130, 1560, 1.05, 0], [1985, 1500, .8, 2], [1180, 1505, .72, 1]]) { const [x, z] = DA_SALA(X, Y); MATO.push([x, z, k * DE_PERTO(x, z), cor]); }
}
