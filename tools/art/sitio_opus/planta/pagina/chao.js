// O terreno: um tabuleiro de grama partido em dois pelo rio, com as estradas pintadas por cima.
const LADO = { x0: -2390, x1: 1960, z0: -2480, z1: 1960, t: 4480 };
const LEITO = (() => { // centro, direção e meia largura do rio em cada ponto; na lagoa ele abre
  const c = new T.CatmullRomCurve3(RIO.map(([x, z]) => new T.Vector3(x, 0, z))), v = [];
  for (let i = 0; i <= 260; i++) { const p = c.getPoint(i / 260), d = c.getTangent(i / 260), u = (p.x - 1530) / 185; v.push({ x: p.x, z: p.z, dx: d.x, dz: d.z, w: 66 + 8 * Math.sin(i * .21) + 205 * Math.exp(-u * u) }); }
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
  const formas = [forma(norte, [[1930, -420], [1640, -800], [1330, -1230], [960, -1560], [480, -1850], [40, -2180], [-520, -2330], [-1200, -2370], [-1820, -2350], [-2240, -2210], [-2372, -1700]]), forma(sul, [[1930, 480], [1760, 960], [1400, 1420], [980, 1760], [420, 1900], [-220, 1880], [-640, 1640], [-960, 1220], [-1360, 1010], [-1720, 850], [-2060, 560], [-2300, 120]])];
  const L = 4096, k = L / LADO.t, tela = document.createElement("canvas"); tela.width = tela.height = L; const g = tela.getContext("2d");
  const manchas = Array.from({ length: 520 }, () => [LADO.x0 + sorte() * LADO.t, LADO.z0 + sorte() * LADO.t, 60 + sorte() * 150, 40 + sorte() * 90, sorte() * 3]);
  const tx = new T.CanvasTexture(tela); tx.colorSpace = T.SRGBColorSpace; tx.anisotropy = 4; tx.repeat.set(1 / LADO.t, 1 / LADO.t); tx.offset.set(-LADO.x0 / LADO.t, 1 + LADO.z0 / LADO.t);
  const caixa = (q, x, z, w, d, r) => { q.beginPath(); q.roundRect(x, z, w, d, r); };
  function pintar(fase) {
    g.setTransform(k, 0, 0, k, -LADO.x0 * k, -LADO.z0 * k); g.fillStyle = "#c5ba62"; g.fillRect(LADO.x0, LADO.z0, LADO.t, LADO.t);
    manchas.forEach(([x, z, a, b, r], i) => { g.fillStyle = i % 2 ? "rgba(236,205,120,.13)" : "rgba(132,152,66,.12)"; g.beginPath(); g.ellipse(x, z, a, b, r, 0, 6.3); g.fill(); });
    g.lineCap = g.lineJoin = "round"; // areia molhada na beira do rio
    for (const [cor, a] of [["#d8b874", 46], ["#e6c88b", 28]]) for (const m of [norte, sul]) { g.strokeStyle = cor; g.lineWidth = a * 2; g.beginPath(); m.forEach((p, i) => i ? g.lineTo(...p) : g.moveTo(...p)); g.stroke(); }
    for (const [cor, a] of [["#c9985f", 14], ["#efc48b", 0]]) {
      g.strokeStyle = g.fillStyle = cor;
      for (const [de, ate, larg, v] of ESTRADAS) { if (fase < de || fase > ate) continue; g.lineWidth = larg + a; g.beginPath(); g.moveTo(...v[0]); for (let i = 1; i < v.length - 1; i++) { const d = i < v.length - 2; g.quadraticCurveTo(...v[i], ...(d ? [(v[i][0] + v[i + 1][0]) / 2, (v[i][1] + v[i + 1][1]) / 2] : v[i + 1])); } if (v.length === 2) g.lineTo(...v[1]); g.stroke(); }
      caixa(g, -440 - a / 2, -90 - a / 2, 430 + a, 185 + a, 70); g.fill(); // terreiro da casa, colado na horta
      if (fase) { const m = fase > 1 ? 110 : 0; caixa(g, -440 - m - a / 2, 1290 - a / 2, 710 + 2 * m + a, 330 + a, 100); g.fill(); caixa(g, -780 - a / 2, -290 - a / 2, 340 + a, 300 + a, 100); g.fill(); caixa(g, 790 - a / 2, -1060 - a / 2, 370 + a, 130 + a, 60); g.fill(); }
      const quadros = fase < 2 ? [[12, 12, fase ? 512 : 346, fase ? 512 : 182]] : [[12, 12, 512, 512], [632, 12, 512, 512], [12, 632, 512, 512], [632, 632, 512, 512]]; for (const [x, z, w, d] of quadros) { caixa(g, x - a / 2, z - a / 2, w + a, d + a, 26); g.fill(); }
      if (fase) { g.beginPath(); g.arc(582, 582, 86 + a / 2, 0, 6.3); g.fill(); }
      for (const [x, z] of PASSOS) { if (a) { g.beginPath(); g.ellipse(x + 3, z + 3, 25, 20, x, 0, 6.3); g.fill(); } }
    }
    for (const [x, z] of PASSOS) { g.fillStyle = "#e9cfa6"; g.beginPath(); g.ellipse(x, z, 21, 16, x, 0, 6.3); g.fill(); }
    if (fase === 1) for (const [x, z, w, d] of CAMPOS) { caixa(g, x, z, w, d, 40); g.fillStyle = "rgba(255,238,176,.20)"; g.fill(); }
    if (fase === 1) for (const [x, z, w, d] of MARCADOS) { caixa(g, x - w / 2, z - d / 2, w, d, 34); g.fillStyle = "rgba(255,238,176,.30)"; g.fill(); g.lineWidth = 6; g.setLineDash([22, 24]); g.strokeStyle = "rgba(255,248,220,.75)"; g.stroke(); g.setLineDash([]); }
    for (const [r, cor] of [[64, "#c9985f"], [57, "#efc48b"]]) { g.fillStyle = cor; g.beginPath(); g.ellipse(120, -597, r, r, 0, 0, 6.3); g.fill(); } // a rodinha do jardim
    for (const [de, x, z] of RODA) if (de === fase + 1) { g.fillStyle = "#b98455"; g.beginPath(); g.ellipse(x, z, 62, 48, 0, 0, 6.3); g.fill(); }
    for (const [de, ate, x, z, w, d, tipo] of LOTES) { // terra batida e varrida, esperando a próxima construção
      if (fase < de || fase > ate) continue; const [x0, z0] = [x - w / 2, z - d / 2];
      if (tipo === "cenoura") { // a próxima horta: nove canteiros só cavados na grama, no mesmo passo dos de verdade
        for (let i = 0; i < 9; i++) { const x = x0 + 18 + (i % 3) * 165, z = z0 + 18 + (i / 3 | 0) * 165; for (const [b, cor] of [[7, "#a9a04e"], [0, "#b98d57"], [-9, "#b08050"]]) { caixa(g, x - b, z - b, 146 + b * 2, 146 + b * 2, 34 + b); g.fillStyle = cor; g.fill(); }
          g.lineWidth = 8; g.lineCap = "round"; for (const [d, cor] of [[0, "rgba(104,62,36,.30)"], [6, "rgba(236,190,130,.28)"]]) { g.strokeStyle = cor; for (let j = 0; j < 4; j++) { g.beginPath(); g.moveTo(x + 22, z + 27 + j * 30 + d); g.quadraticCurveTo(x + 73, z + 20 + j * 30 + d, x + 124, z + 27 + j * 30 + d); g.stroke(); } } }
        continue;
      }
      caixa(g, x0 - 8, z0 - 8, w + 16, d + 16, 30); g.fillStyle = "#c9a062"; g.fill(); caixa(g, x0, z0, w, d, 26); g.fillStyle = tipo === "cenoura" ? "#b98455" : tipo === "pata" ? "#d9c274" : "#e3b981"; g.fill();
      g.save(); g.clip(); g.lineWidth = 7; g.strokeStyle = tipo === "cenoura" ? "rgba(120,72,42,.42)" : "rgba(160,110,60,.16)"; for (let i = 14; i < d; i += 27) { g.beginPath(); g.moveTo(x0, z0 + i); g.lineTo(x0 + w, z0 + i); g.stroke(); } g.restore();
    }
    tx.needsUpdate = true; semearMato(tela);
  }
  for (const f of formas) { const m = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 60, bevelEnabled: false, curveSegments: 10 }), [chaoVivo(new T.MeshLambertMaterial({ map: tx })), lisa(COR.terra)]); m.rotation.x = -PI / 2; m.position.y = -60; m.receiveShadow = m.castShadow = true; s.add(m); }
  // a água, um degrau abaixo da grama, e a bica no fim do tabuleiro
  const f = new T.Shape(); const a = [[LADO.x0, norte[0][1]], ...norte, [LADO.x1, norte[norte.length - 1][1]]], b = [[LADO.x0, sul[0][1]], ...sul, [LADO.x1, sul[sul.length - 1][1]]].reverse(); [...a, ...b].forEach(([x, z], i) => i ? f.lineTo(x, -z) : f.moveTo(x, -z));
  const agua = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 40, bevelEnabled: false }), [lisa("#45b3bd", { emissive: "#0d4a52" }), lisa("#7fd3d6", { emissive: "#1a5a60" })]); agua.rotation.x = -PI / 2; agua.position.y = AGUA_Y - 40; agua.receiveShadow = true; s.add(agua);
  const base = new T.Mesh(new T.PlaneGeometry(20000, 20000), lisa("#d9c3a0")); base.rotation.x = -PI / 2; base.position.y = -61; base.receiveShadow = true; s.add(base);
  // pedrinhas, taboas e vitórias-régias
  const o = new Obra(), nasPontes = x => PONTES.some(([p]) => Math.abs(x - p) < 95);
  for (const [m, l] of [[norte, 1], [sul, -1]]) for (let i = 3; i < m.length - 3; i += 2) { const [x, z] = m[i]; if (nasPontes(x)) continue; const q = 9 + sorte() * 13; if (sorte() < .72) o.bola(q, sorte() < .5 ? "#cdb49a" : "#b89e8c", x + sorte() * 10, -8, z + sorte() * 10); if (sorte() < .2) for (let j = 0; j < 4; j++) { const h = 40 + sorte() * 26, X = x + (sorte() - .5) * 26, Z = z + l * 14 + (sorte() - .5) * 18; o.cil(1.7, 2.4, h, "#7f9440", X, h / 2 - 16, Z, 5).cil(4.5, 4.5, 16, "#a5673c", X, h - 12, Z, 7); } }
  for (const [x, z, q] of [[1630, -390, 24], [1680, -340, 17], [1560, -430, 19], [1650, -170, 22], [1600, -130, 15], [1470, -420, 16], [1500, -455, 22]]) { o.cil(q, q, 3, "#86a645", x, AGUA_Y + 2, z, 14); if (q > 18) o.bola(7, COR.rosa, x + 4, AGUA_Y + 8, z); }
  s.add(o.malha());
  // reflexos que descem com a correnteza
  const n = 170, luz = new T.InstancedMesh(new T.PlaneGeometry(38, 4.5), new T.MeshBasicMaterial({ color: "#d9fbf6", transparent: true, opacity: .62, depthWrite: false }), n), h = new T.Object3D(); h.rotation.order = "YXZ"; luz.frustumCulled = false; s.add(luz);
  const dado = Array.from({ length: n }, () => [sorte(), sorte() * 1.6 - .8, .5 + sorte() * .8]);
  const correr = t => { dado.forEach(([f, l, e], i) => { const u = (f + t * .011) % 1, p = LEITO[Math.min(259, u * 260 | 0)], q = LEITO[Math.min(260, (u * 260 | 0) + 1)], m = u * 260 % 1, x = p.x + (q.x - p.x) * m, z = p.z + (q.z - p.z) * m; h.position.set(x + p.dz * p.w * l, AGUA_Y + 1.5, z - p.dx * p.w * l); h.rotation.set(-PI / 2, Math.atan2(-p.dz, p.dx), 0); h.scale.setScalar(e * Math.min(1, u * 20, (1 - u) * 20) * (x < LADO.x0 + 40 || x > LADO.x1 - 40 ? 0 : 1) * (.6 + .4 * Math.sin(t * 2 + i)) + .001); h.updateMatrix(); luz.setMatrixAt(i, h.matrix); }); luz.instanceMatrix.needsUpdate = true; };
  return { pintar, correr };
}

// ---------- pontes, píer e o mato da volta ----------
function ponte(x, desde) {
  const l = LEITO.reduce((a, b) => Math.abs(b.x - x) < Math.abs(a.x - x) ? b : a);
  peca(x, l.z, desde, 2, g => { const o = new Obra(), n = 15; for (let i = 0; i < n; i++) { const u = i / (n - 1) * 2 - 1, y = 24 * (1 - u * u); o.caixa(104, 9, 15, i % 2 ? COR.mad : "#c98a4e", 0, y + 3, u * 108, 0, 0, u * .4); for (const l of [-50, 50]) if (i % 2 === 0) o.caixa(8, 34, 8, COR.mad2, l, y + 22, u * 108); if (i) { const w = u - 1 / (n - 1); for (const l of [-50, 50]) o.caixa(8, 8, 17, COR.mad2, l, 24 * (1 - w * w) + 42, w * 108, 0, 0, w * .42); } }
    for (const l of [-50, 50]) for (const z of [-112, 112]) o.caixa(15, 58, 15, COR.mad2, l, 29, z).bola(11, COR.luz, l, 68, z); g.add(o.malha()); });
}
for (const p of PONTES) ponte(...p);
peca(1400, -160, 1, 2, g => { // píer, vara e um peixe que pula
  const o = new Obra(), a = Math.atan2(.64, .76), em = (u, l) => [.76 * u + .64 * l, -.64 * u + .76 * l]; for (let i = 0; i < 15; i++) { const [x, z] = em(-84 + i * 15, 0); o.caixa(14, 8, 84, i % 2 ? COR.mad : "#c98a4e", x, 6, z, a); }
  for (const u of [-20, 60, 128]) for (const l of [-42, 42]) { const [x, z] = em(u, l); o.cil(8, 8, 58, COR.mad2, x, 2, z, 9); } const [vx, vz] = em(118, 20); o.caixa(26, 24, 26, COR.mad, vx - 30, 22, vz - 8).cil(2, 3, 120, COR.mad2, vx + 20, 50, vz - 18, 6, a, -.95); g.add(o.malha());
  const p = new Obra().bola(13, COR.lar, 0, 0, 0).por(new T.ConeGeometry(11, 18, 4), COR.lar, -18, 0, 0, 0, -PI / 2).malha(false), onda = new T.Mesh(new T.RingGeometry(17, 21, 26), new T.MeshBasicMaterial({ color: "#e6fffb", transparent: true, depthWrite: false })); onda.rotation.x = -PI / 2; onda.position.set(190, AGUA_Y + 2, -150); g.add(p, onda);
  return [t => { const u = t * .28 % 1 * 3.4; p.visible = u < 1; p.position.set(150 + u * 80, AGUA_Y - 14 + 300 * u * (1 - u), -150); p.rotation.z = 1.1 - u * 2.2; const v = (t * .5) % 1; onda.scale.setScalar(.4 + v * 1.8); onda.material.opacity = .8 * (1 - v); }];
});
const MATO = [ // árvores: x, z, tamanho, cor. Mais na volta do terreno, e umas soltas dando sombra no meio
  [-2290, -1560, 1, 1], [-2240, -2080, .85, 0], [-2330, -1880, .8, 1], [-590, -2210, .8, 0], [-1170, -2230, .85, 2], [40, -1990, 1, 1], [330, -1720, .8, 0], [240, -1430, .95, 2], [-1760, -2250, .8, 1],
  [560, -1560, .9, 0], [470, -1210, 1, 1], [330, -1080, .7, 0], [1290, -1190, .95, 0], [1500, -800, .9, 1], [1560, -720, .85, 0], [1760, -560, .95, 2], [1870, -300, .7, 0],
  [-2260, -640, .95, 0], [-2130, -330, 1.05, 1], [-2180, 40, .85, 2], [-2020, 330, .9, 0], [-1490, -590, .8, 0], [-1130, -650, .95, 1], [-790, -690, .75, 2], [-1740, 640, .95, 1],
  [-640, 1330, .8, 1], [-650, 1500, .9, 0], [-330, 960, .7, 2], [-120, 1790, .9, 1], [620, 1740, 1, 0], [900, 1590, .85, 1], [1180, 1420, 1.05, 0], [1450, 1130, .8, 2], [1700, 850, 1, 1], [1810, 420, .85, 0], [1680, 130, .7, 2],
  [-470, -640, .72, 0], [-260, -520, .6, 2], [610, -640, .95, 1], [590, -430, .7, 0], [-800, 420, .55, 2]];
const PASSOS = [[-140, 520], [-196, 536], [-252, 526], [-306, 540], [-640, -318], [-672, -270], [62, -130], [56, -185], [66, -240], [76, -296], [96, -346], [116, -392], [119, -440], [122, -488], [1270, 20], [1310, 70], [1360, 110], [640, 1260], [590, 1250], [540, 1262]];
const VAGO = [[-460, -780, 380, 260], [-1580, -760, 540, 260], [-880, -780, 360, 170], [-900, 180, 560, 260], [-560, 700, 400, 420], [-1180, 890, 420, 90], [440, -400, 270, 260], [430, -780, 260, 300], [900, 120, 900, 900], [620, 1180, 430, 420], [1200, 150, 420, 700], [-1950, -700, 380, 460], [-2200, -1080, 1500, 60], [260, -1500, 420, 300], [-1160, -2240, 700, 60], [-1050, -1740, 640, 20], [-560, 620, 400, 120]], CAMPO = [[30, 650, 480, 480], [650, 650, 480, 480]];
peca(0, 0, 0, 0, g => florir(g, [...VAGO, [60, 560, 900, 560], [560, 60, 520, 440], [-1500, -1700, 1400, 500], [-1800, 160, 900, 240], [-800, 520, 440, 500]], 900)); peca(0, 0, 1, 1, g => florir(g, [...VAGO, ...CAMPO, ...CAMPO], 760)); peca(0, 0, 2, 2, g => florir(g, VAGO, 640));
// flores do campo: moitas desenhadas, poucas e grandes, no lugar das bolinhas
function florir(g, areas, n) { const o = new Obra(); for (let i = 0; i < n / 13; i++) { const [x, z, w, d] = areas[i % areas.length]; desenho(o, i % 3 ? "florzinhas" : ["r_margarida", "r_lavanda", "r_calendula"][i / 3 % 3 | 0], x + sorte() * w, z + sorte() * d, { k: (i % 3 ? .3 : .24) * (.8 + sorte() * .4), vira: sorte() < .5, vento: .8, sa: .22 }); } o.caixa(.01, .01, .01, COR.br, 0, -9, 0); g.add(o.malha()); }
