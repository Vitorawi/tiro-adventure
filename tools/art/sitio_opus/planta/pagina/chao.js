// O terreno: um tabuleiro de grama partido em dois pelo rio, com as estradas pintadas por cima.
const LADO = { x0: -2760, x1: 2140, z0: -2760, z1: 2000, t: 4900 };
const LEITO = (() => { // centro, direção e meia largura do rio em cada ponto; na lagoa ele abre
  const c = new T.CatmullRomCurve3(RIO.map(([x, z]) => new T.Vector3(x, 0, z))), v = [];
  for (let i = 0; i <= 260; i++) { const p = c.getPoint(i / 260), d = c.getTangent(i / 260), u = Math.hypot(p.x - LAGOA[0], p.z - LAGOA[1]) / 300; v.push({ x: p.x, z: p.z, dx: d.x, dz: d.z, w: 66 + 8 * Math.sin(i * .21) + 232 * Math.exp(-u * u) }); }
  return v;
})();
const AGUA_Y = -20;
function margem(l) { return LEITO.map(p => [p.x + p.dz * p.w * l, p.z - p.dx * p.w * l]).filter(([x]) => x > LADO.x0 && x < LADO.x1); }
function fazerChao(s) {
  const norte = margem(1), sul = margem(-1), ponta = (v, x) => [x, v[1]];
  const forma = (rio, volta) => { // segue a margem e volta pelo contorno do terreno, sem nenhuma quina
    const f = new T.Shape(), a = ponta(rio[0], LADO.x0), b = ponta(rio[rio.length - 1], LADO.x1); f.moveTo(a[0], -a[1]); for (const [x, z] of rio) f.lineTo(x, -z); f.lineTo(b[0], -b[1]);
    for (const p of new T.CatmullRomCurve3([b, ...volta, a].map(([x, z]) => new T.Vector3(x, 0, z)), false, "centripetal").getPoints(90).slice(1, -1)) f.lineTo(p.x, -p.z); return f;
  };
  const formas = [forma(norte, [[2107, -517], [1783, -986], [1426, -1503], [993, -1848], [480, -2154], [40, -2483], [-636, -2622], [-1505, -2658], [-2177, -2640], [-2610, -2511], [-2742, -1995]]), forma(sul, [[2107, 521], [1917, 999], [1508, 1428], [1017, 1788], [420, 1936], [-220, 1915], [-780, 1661], [-1180, 1228], [-1678, 1043], [-2068, 902], [-2430, 616], [-2670, 120]])];
  const bordas = formas.map(f => f.getPoints()); NA_ILHA = (x, z) => bordas.some(v => { let d = false; for (let i = 0, j = v.length - 1; i < v.length; j = i++) { const p = v[i], q = v[j]; if (p.y > -z !== q.y > -z && x < (q.x - p.x) * (-z - p.y) / (q.y - p.y) + p.x) d = !d; } return d; });
  const L = 4096, k = L / LADO.t, tela = document.createElement("canvas"); tela.width = tela.height = L; const g = tela.getContext("2d");
  // as manchas do gramado: pedaços mais dourados de sol e outros de capim mais fundo, sem nenhuma beirada
  const manchas = document.createElement("canvas"); manchas.width = manchas.height = 1024;
  { const m = manchas.getContext("2d"), cores = ["236,218,112", "128,152,58", "214,192,104", "104,138,56"]; for (let i = 0; i < 620; i++) { const x = sorte() * 1024, y = sorte() * 1024, r = 14 + sorte() * 42, l = m.createRadialGradient(0, 0, 0, 0, 0, r), c = cores[i % 4]; l.addColorStop(0, `rgba(${c},.34)`); l.addColorStop(1, `rgba(${c},0)`); m.setTransform(1, 0, 0, .7, x, y); m.fillStyle = l; m.fillRect(-r, -r, r * 2, r * 2); } }
  const tx = new T.CanvasTexture(tela); tx.colorSpace = T.SRGBColorSpace; tx.anisotropy = 4; tx.repeat.set(1 / LADO.t, 1 / LADO.t); tx.offset.set(-LADO.x0 / LADO.t, 1 + LADO.z0 / LADO.t);
  const caixa = (q, x, z, w, d, r) => { q.beginPath(); q.roundRect(x, z, w, d, r); };
  function pintar(fase) {
    g.setTransform(k, 0, 0, k, -LADO.x0 * k, -LADO.z0 * k); g.fillStyle = "#c5ba62"; g.fillRect(LADO.x0, LADO.z0, LADO.t, LADO.t);
    g.drawImage(manchas, LADO.x0, LADO.z0, LADO.t, LADO.t);
    g.lineCap = g.lineJoin = "round"; // areia molhada na beira do rio
    for (const [cor, a] of [["#d8b874", 46], ["#e6c88b", 28]]) for (const m of [norte, sul]) { g.strokeStyle = cor; g.lineWidth = a * 2; g.beginPath(); m.forEach((p, i) => i ? g.lineTo(...p) : g.moveTo(...p)); g.stroke(); }
    for (const [cor, a] of [["#dcae74", 12], ["#e5ba80", -8], ["#ecc389", -26], ["#f2cb95", -46]]) { // mais clara e lisa no meio, onde todo mundo pisa
      g.strokeStyle = g.fillStyle = cor;
      for (const [de, ate, larg, v] of ESTRADAS) { if (fase < de || fase > ate) continue; g.lineWidth = larg + a; g.beginPath(); g.moveTo(...v[0]); for (let i = 1; i < v.length - 1; i++) { const d = i < v.length - 2; g.quadraticCurveTo(...v[i], ...(d ? [(v[i][0] + v[i + 1][0]) / 2, (v[i][1] + v[i + 1][1]) / 2] : v[i + 1])); } if (v.length === 2) g.lineTo(...v[1]); g.stroke(); }
      caixa(g, -440 - a / 2, -90 - a / 2, 430 + a, 185 + a, 70); g.fill(); // terreiro da casa, colado na horta
      if (fase) { const m = fase > 1 ? 110 : 0; caixa(g, -440 - m - a / 2, 1290 - a / 2, 710 + 2 * m + a, 330 + a, 100); g.fill(); caixa(g, -945 - a / 2, -390 - a / 2, 330 + a, 380 + a, 110); g.fill(); caixa(g, 860 - a / 2, -1405 - a / 2, 470 + a, 240 + a, 70); g.fill(); }
      if (fase) { g.beginPath(); g.arc(582, 582, 86 + a / 2, 0, 6.3); g.fill(); }
      for (const [x, z] of PASSOS) { if (a > 0) { g.beginPath(); g.ellipse(x + 2, z + 2, 25, 20, x, 0, 6.3); g.fill(); } }
    }
    const quadros = fase < 2 ? [[8, 8, fase ? 536 : 350, fase ? 536 : 190]] : [[8, 8, 522, 522], [628, 8, 522, 522], [8, 628, 522, 522], [628, 628, 522, 522]]; // a horta mora num gramadinho aparado, mais claro
    for (const [x, z, w, d] of quadros) for (const [a, cor] of [[10, "#bdb45c"], [0, "#cdc86e"]]) { caixa(g, x - a, z - a, w + a * 2, d + a * 2, 30); g.fillStyle = cor; g.fill(); }
    for (const [x, z] of PASSOS) { g.fillStyle = "#e9cfa6"; g.beginPath(); g.ellipse(x, z, 21, 16, x, 0, 6.3); g.fill(); }
    if (fase === 1) for (const [x, z, w, d] of CAMPOS) { caixa(g, x, z, w, d, 40); g.fillStyle = "rgba(255,238,176,.20)"; g.fill(); }
    if (fase === 1) for (const [x, z, w, d] of MARCADOS) { caixa(g, x - w / 2, z - d / 2, w, d, 34); g.fillStyle = "rgba(255,238,176,.30)"; g.fill(); g.lineWidth = 6; g.setLineDash([22, 24]); g.strokeStyle = "rgba(255,248,220,.75)"; g.stroke(); g.setLineDash([]); }
    for (const [r, cor] of [[64, "#dcae74"], [57, "#efc48b"]]) { g.fillStyle = cor; g.beginPath(); g.ellipse(120, -755, r * 1.12, r * 1.12, 0, 0, 6.3); g.fill(); } // a rodinha do jardim
    for (const [de, x, z] of RODA) if (de === fase + 1) { g.fillStyle = "#b98455"; g.beginPath(); g.ellipse(x, z, 62, 48, 0, 0, 6.3); g.fill(); }
    for (const [de, ate, x, z, w, d, tipo] of LOTES) { // terra batida e varrida, esperando a próxima construção
      if (fase < de || fase > ate) continue; const [x0, z0] = [x - w / 2, z - d / 2];
      if (tipo === "cenoura") { // a próxima horta: nove contornos claros na grama, no mesmo passo dos canteiros de verdade
        for (let i = 0; i < 9; i++) { const x = x0 + 18 + (i % 3) * 165, z = z0 + 18 + (i / 3 | 0) * 165; caixa(g, x, z, 146, 146, 34); g.fillStyle = "rgba(255,240,180,.26)"; g.fill(); g.lineWidth = 6; g.lineCap = "round"; g.setLineDash([16, 19]); g.strokeStyle = "rgba(255,250,226,.72)"; g.stroke(); g.setLineDash([]); }
        continue;
      }
      caixa(g, x0 - 8, z0 - 8, w + 16, d + 16, 30); g.fillStyle = "#c9a062"; g.fill(); caixa(g, x0, z0, w, d, 26); g.fillStyle = tipo === "cenoura" ? "#b98455" : tipo === "pata" ? "#d9c274" : "#e3b981"; g.fill();
      g.save(); g.clip(); g.lineWidth = 7; g.strokeStyle = tipo === "cenoura" ? "rgba(120,72,42,.42)" : "rgba(160,110,60,.16)"; for (let i = 14; i < d; i += 27) { g.beginPath(); g.moveTo(x0, z0 + i); g.lineTo(x0 + w, z0 + i); g.stroke(); } g.restore();
    }
    tx.needsUpdate = true; semearMato(tela); RELVA.semear(tela, [...SEM_MATO, ...quadros.map(q => [...q, -4]), ...(fase === 1 ? CAMPOS : [])]);
  }
  for (const f of formas) { const m = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 60, bevelEnabled: false, curveSegments: 10 }), [chaoVivo(new T.MeshLambertMaterial({ map: tx })), barranco(lisa("#ffffff"))]); m.rotation.x = -PI / 2; m.position.y = -60; m.receiveShadow = m.castShadow = true; s.add(m); }
  // a água, um degrau abaixo da grama, e a bica no fim do tabuleiro
  const f = new T.Shape(); const a = [[LADO.x0, norte[0][1]], ...norte, [LADO.x1, norte[norte.length - 1][1]]], b = [[LADO.x0, sul[0][1]], ...sul, [LADO.x1, sul[sul.length - 1][1]]].reverse(); [...a, ...b].forEach(([x, z], i) => i ? f.lineTo(x, -z) : f.moveTo(x, -z));
  const agua = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 40, bevelEnabled: false }), [lisa("#45b3bd", { emissive: "#0d4a52" }), lisa("#7fd3d6", { emissive: "#1a5a60" })]); agua.rotation.x = -PI / 2; agua.position.y = AGUA_Y - 40; agua.receiveShadow = true; s.add(agua);
  const base = new T.Mesh(new T.PlaneGeometry(20000, 20000), lisa("#d9c3a0")); base.rotation.x = -PI / 2; base.position.y = -61; base.receiveShadow = true; s.add(base);
  aguaViva(s); RELVA.montar(s);
  return { pintar };
}

// ---------- o mato da volta ----------
const MATO = [ // árvores: x, z, tamanho, cor. Mais na volta do terreno, e umas soltas dando sombra no meio
  [-2660, -1848, 1, 1], [-2610, -2391, .85, 0], [-2700, -2186, .8, 1], [-726, -2511, .8, 0], [-1472, -2529, .85, 2], [40, -2303, 1, 1], [330, -2016, .8, 0], [240, -1711, .95, 2], [-2112, -2548, .8, 1],
  [560, -1848, .9, 0], [470, -1483, 1, 1], [330, -1341, .7, 0], [1326, -1588, .9, 0], [1625, -986, .9, 1], [1693, -877, .85, 0], [1917, -695, .95, 2], [2040, -343, .7, 0],
  [-2630, -786, .95, 0], [-2500, -377, 1.05, 1], [-2550, 40, .85, 2], [-2390, 339, .9, 0], [-1819, -729, .8, 0], [-1426, -797, .95, 1], [-944, -843, .75, 2], [-2090, 700, .95, 1],
  [-780, 1332, .8, 1], [-791, 1513, .9, 0], [-330, 999, .7, 2], [-120, 1820, .9, 1], [620, 1767, 1, 0], [923, 1608, .85, 1], [1250, 1428, 1.05, 0], [1566, 1149, .8, 2], [1850, 902, 1, 1],
  [-513, -786, .72, 0], [-260, -649, .6, 2], [560, -806, .8, 1], [-955, 448, .55, 2]];
const PASSOS = [[-140, 520], [-196, 536], [-252, 526], [-306, 540], [62, -130], [55, -186], [61, -244], [68, -302], [80, -360], [98, -418], [114, -474], [119, -530], [122, -586], [120, -642], [1330, 20], [1372, 72], [1408, 124], [1436, 180], [640, 1260], [590, 1250], [540, 1262]];
const SEM_FLOR = [[800, 1275, 170], [1290, 96, 80], [610, -650, 90], [600, -850, 170], [1500, 640, 80], [-327, 236, 170], [1280, 690, 130], [500, -1010, 110], [-470, 1236, 90], [1500, 400, 330], [1090, -575, 230]]; // aqui mora outra coisa
const VAGO = [[-540, -1000, 200, 330], [-1950, -930, 600, 300], [-1070, -970, 420, 240], [-1080, 180, 680, 300], [-560, 700, 400, 420], [-1420, 970, 420, 60], [490, -500, 210, 330], [450, -980, 240, 330], [900, 130, 1000, 900], [620, 1180, 430, 420], [1230, 160, 420, 700], [-2360, -880, 420, 380], [-2460, -1330, 1750, 110], [270, -1800, 420, 380], [-1400, -2600, 800, 70], [-1200, -2030, 740, 20], [-560, 620, 400, 120], [-640, -640, 200, 330], [820, -900, 260, 300]], CAMPO = [[30, 650, 480, 480], [650, 650, 480, 480]];
peca(0, 0, 0, 0, g => florir(g, [...VAGO, [60, 560, 900, 560], [560, 60, 520, 440], [-2300, -2400, 2200, 900], [-2300, 160, 1300, 300], [-800, 520, 440, 500]], 1150)); peca(0, 0, 1, 1, g => florir(g, [...VAGO, ...CAMPO, ...CAMPO], 980)); peca(0, 0, 2, 2, g => florir(g, VAGO, 860));
// flores do campo: moitas desenhadas, poucas e grandes, no lugar das bolinhas
function florir(g, areas, n) {
  const o = new Obra();
  for (let i = 0; i < n / 13; i++) {
    const [x, z, w, d] = areas[i % areas.length], X = x + sorte() * w, Z = z + sorte() * d; if (SEM_FLOR.some(([a, b, r]) => Math.hypot(X - a, Z - b) < r)) continue;
    desenho(o, i % 3 ? "florzinhas" : ["r_margarida", "r_lavanda", "r_calendula"][i / 3 % 3 | 0], X, Z, { k: (i % 3 ? .3 : .24) * (.8 + sorte() * .4), vira: sorte() < .5, vento: .8, sa: .22 });
  }
  o.caixa(.01, .01, .01, COR.br, 0, -9, 0); g.add(o.malha());
}
