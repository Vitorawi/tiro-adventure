// O terreno: um tabuleiro de grama partido em dois pelo rio, com as estradas pintadas por cima.
const LADO = { x0: -1600, x1: 1600, z0: -1480, z1: 1230, t: 3200 };
const LEITO = (() => { // centro, direção e meia largura do rio em cada ponto; na lagoa ele abre
  const c = new T.CatmullRomCurve3(RIO.map(([x, z]) => new T.Vector3(x, 0, z))), v = [];
  for (let i = 0; i <= 260; i++) { const p = c.getPoint(i / 260), d = c.getTangent(i / 260), u = (p.x - 1310) / 175; v.push({ x: p.x, z: p.z, dx: d.x, dz: d.z, w: 62 + 7 * Math.sin(i * .21) + 185 * Math.exp(-u * u) }); }
  return v;
})();
const AGUA_Y = -20;
function margem(l) { return LEITO.map(p => [p.x + p.dz * p.w * l, p.z - p.dx * p.w * l]).filter(([x]) => x > LADO.x0 && x < LADO.x1); }
function fazerChao(s) {
  const norte = margem(1), sul = margem(-1), ponta = (v, x) => [x, v[1]];
  const forma = (rio, cantos) => { // segue a margem e fecha pelos cantos arredondados do tabuleiro
    const f = new T.Shape(), a = ponta(rio[0], LADO.x0), b = ponta(rio[rio.length - 1], LADO.x1); f.moveTo(a[0], -a[1]); for (const [x, z] of rio) f.lineTo(x, -z); f.lineTo(b[0], -b[1]);
    const v = [b, ...cantos, a]; for (let i = 1; i < v.length - 1; i++) { const [p, q, w] = [v[i - 1], v[i], v[i + 1]], d = Math.hypot(q[0] - p[0], q[1] - p[1]), e = Math.hypot(w[0] - q[0], w[1] - q[1]), R = 130; f.lineTo(q[0] - (q[0] - p[0]) / d * R, -(q[1] - (q[1] - p[1]) / d * R)); f.quadraticCurveTo(q[0], -q[1], q[0] + (w[0] - q[0]) / e * R, -(q[1] + (w[1] - q[1]) / e * R)); }
    return f;
  };
  const formas = [forma(norte, [[1600, -600], [720, -1480], [-1280, -1480], [-1600, -1160]]), forma(sul, [[1600, 760], [1130, 1230], [-590, 1230], [-1600, 220]])];
  const L = 4096, k = L / LADO.t, tela = document.createElement("canvas"); tela.width = tela.height = L; const g = tela.getContext("2d");
  const manchas = Array.from({ length: 340 }, () => [LADO.x0 + sorte() * 3200, LADO.z0 + sorte() * 2800, 60 + sorte() * 150, 40 + sorte() * 90, sorte() * 3]);
  const tx = new T.CanvasTexture(tela); tx.colorSpace = T.SRGBColorSpace; tx.anisotropy = 4; tx.repeat.set(1 / LADO.t, 1 / LADO.t); tx.offset.set(-LADO.x0 / LADO.t, 1 + LADO.z0 / LADO.t);
  const caixa = (q, x, z, w, d, r) => { q.beginPath(); q.roundRect(x, z, w, d, r); };
  function pintar(fase) {
    g.setTransform(k, 0, 0, k, -LADO.x0 * k, -LADO.z0 * k); g.fillStyle = "#c5ba62"; g.fillRect(LADO.x0, LADO.z0, 3200, 3200);
    manchas.forEach(([x, z, a, b, r], i) => { g.fillStyle = i % 2 ? "rgba(236,205,120,.13)" : "rgba(132,152,66,.12)"; g.beginPath(); g.ellipse(x, z, a, b, r, 0, 6.3); g.fill(); });
    g.lineCap = g.lineJoin = "round"; // areia molhada na beira do rio
    for (const [cor, a] of [["#d8b874", 46], ["#e6c88b", 28]]) for (const m of [norte, sul]) { g.strokeStyle = cor; g.lineWidth = a * 2; g.beginPath(); m.forEach((p, i) => i ? g.lineTo(...p) : g.moveTo(...p)); g.stroke(); }
    for (const [cor, a] of [["#c9985f", 14], ["#efc48b", 0]]) {
      g.strokeStyle = g.fillStyle = cor;
      for (const [de, ate, larg, v] of ESTRADAS) { if (fase < de || fase > ate) continue; g.lineWidth = larg + a; g.beginPath(); g.moveTo(...v[0]); for (let i = 1; i < v.length - 1; i++) { const d = i < v.length - 2; g.quadraticCurveTo(...v[i], ...(d ? [(v[i][0] + v[i + 1][0]) / 2, (v[i][1] + v[i + 1][1]) / 2] : v[i + 1])); } if (v.length === 2) g.lineTo(...v[1]); g.stroke(); }
      caixa(g, -480 - a / 2, -130 - a / 2, 560 + a, 126 + a, 60); g.fill(); // terreiro da casa
      if (fase) { caixa(g, -470 - a / 2, 130 - a / 2, 400 + a, 550 + a, 60); g.fill(); caixa(g, -430 - a / 2, 730 - a / 2, 300 + a, 270 + a, 90); g.fill(); }
      if (fase < 2) { const w = fase ? 512 : 346, d = fase ? 512 : 182; caixa(g, 12 - a / 2, 12 - a / 2, w + a, d + a, 26); g.fill(); } else for (const [x, z] of [[12, 12], [577, 12], [12, 577], [577, 577]]) { caixa(g, x - a / 2, z - a / 2, 512 + a, 512 + a, 26); g.fill(); }
      if (fase === 2) { g.beginPath(); g.arc(550, 550, 96 + a / 2, 0, 6.3); g.fill(); }
    }
    if (fase === 1) { g.setLineDash([22, 26]); g.lineWidth = 7; for (const [x, z, w, d] of RESERVAS) { caixa(g, x, z, w, d, 40); g.fillStyle = "rgba(255,240,190,.20)"; g.fill(); g.strokeStyle = "rgba(255,246,214,.85)"; g.stroke(); } g.setLineDash([]); }
    tx.needsUpdate = true;
  }
  for (const f of formas) { const m = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 60, bevelEnabled: false, curveSegments: 10 }), [new T.MeshLambertMaterial({ map: tx }), lisa(COR.terra)]); m.rotation.x = -PI / 2; m.position.y = -60; m.receiveShadow = m.castShadow = true; s.add(m); }
  // a água, um degrau abaixo da grama, e a bica no fim do tabuleiro
  const f = new T.Shape(); const a = [[LADO.x0, norte[0][1]], ...norte, [LADO.x1, norte[norte.length - 1][1]]], b = [[LADO.x0, sul[0][1]], ...sul, [LADO.x1, sul[sul.length - 1][1]]].reverse(); [...a, ...b].forEach(([x, z], i) => i ? f.lineTo(x, -z) : f.moveTo(x, -z));
  const agua = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 40, bevelEnabled: false }), [lisa("#45b3bd", { emissive: "#0d4a52" }), lisa("#7fd3d6", { emissive: "#1a5a60" })]); agua.rotation.x = -PI / 2; agua.position.y = AGUA_Y - 40; agua.receiveShadow = true; s.add(agua);
  const base = new T.Mesh(new T.PlaneGeometry(16000, 16000), lisa("#d9c3a0")); base.rotation.x = -PI / 2; base.position.y = -61; base.receiveShadow = true; s.add(base);
  // pedrinhas, taboas e vitórias-régias
  const o = new Obra(), nasPontes = x => Math.abs(x + 560) < 95 || Math.abs(x - 560) < 95;
  for (const [m, l] of [[norte, 1], [sul, -1]]) for (let i = 3; i < m.length - 3; i += 2) { const [x, z] = m[i]; if (nasPontes(x)) continue; const q = 9 + sorte() * 13; if (sorte() < .72) o.bola(q, sorte() < .5 ? "#cdb49a" : "#b89e8c", x + sorte() * 10, -8, z + sorte() * 10); if (sorte() < .2) for (let j = 0; j < 4; j++) { const h = 40 + sorte() * 26, X = x + (sorte() - .5) * 26, Z = z + l * 14 + (sorte() - .5) * 18; o.cil(1.7, 2.4, h, "#7f9440", X, h / 2 - 16, Z, 5).cil(4.5, 4.5, 16, "#a5673c", X, h - 12, Z, 7); } }
  for (const [x, z, q] of [[1395, -395, 24], [1440, -350, 17], [1330, -420, 19], [1400, -200, 22], [1350, -160, 15], [1250, -390, 16]]) { o.cil(q, q, 3, "#86a645", x, AGUA_Y + 2, z, 14); if (q > 18) o.bola(7, COR.rosa, x + 4, AGUA_Y + 8, z); }
  s.add(o.malha());
  // reflexos que descem com a correnteza
  const n = 120, luz = new T.InstancedMesh(new T.PlaneGeometry(38, 4.5), new T.MeshBasicMaterial({ color: "#d9fbf6", transparent: true, opacity: .62, depthWrite: false }), n), h = new T.Object3D(); h.rotation.order = "YXZ"; luz.frustumCulled = false; s.add(luz);
  const dado = Array.from({ length: n }, () => [sorte(), sorte() * 1.6 - .8, .5 + sorte() * .8]);
  const correr = t => { dado.forEach(([f, l, e], i) => { const u = (f + t * .011) % 1, p = LEITO[Math.min(259, u * 260 | 0)], q = LEITO[Math.min(260, (u * 260 | 0) + 1)], m = u * 260 % 1, x = p.x + (q.x - p.x) * m, z = p.z + (q.z - p.z) * m; h.position.set(x + p.dz * p.w * l, AGUA_Y + 1.5, z - p.dx * p.w * l); h.rotation.set(-PI / 2, Math.atan2(-p.dz, p.dx), 0); h.scale.setScalar(e * Math.min(1, u * 20, (1 - u) * 20) * (Math.abs(x) > 1560 ? 0 : 1) * (.6 + .4 * Math.sin(t * 2 + i)) + .001); h.updateMatrix(); luz.setMatrixAt(i, h.matrix); }); luz.instanceMatrix.needsUpdate = true; };
  return { pintar, correr };
}

// ---------- pontes, píer e o mato da volta ----------
function ponte(x) {
  peca(x, -748, x > 0 ? 0 : 1, 2, g => { const o = new Obra(), n = 15; for (let i = 0; i < n; i++) { const u = i / (n - 1) * 2 - 1, y = 24 * (1 - u * u); o.caixa(104, 9, 15, i % 2 ? COR.mad : "#c98a4e", 0, y + 3, u * 108, 0, 0, u * .4); for (const l of [-50, 50]) if (i % 2 === 0) o.caixa(8, 34, 8, COR.mad2, l, y + 22, u * 108); if (i) { const w = u - 1 / (n - 1); for (const l of [-50, 50]) o.caixa(8, 8, 17, COR.mad2, l, 24 * (1 - w * w) + 42, w * 108, 0, 0, w * .42); } }
    for (const l of [-50, 50]) for (const z of [-112, 112]) o.caixa(15, 58, 15, COR.mad2, l, 29, z).bola(11, COR.luz, l, 68, z); g.add(o.malha()); });
}
ponte(-560); ponte(560);
peca(1200, -190, 1, 2, g => { // píer, vara e um peixe que pula
  const o = new Obra(), a = Math.atan2(.64, .76), em = (u, l) => [.76 * u + .64 * l, -.64 * u + .76 * l]; for (let i = 0; i < 15; i++) { const [x, z] = em(-84 + i * 15, 0); o.caixa(14, 8, 84, i % 2 ? COR.mad : "#c98a4e", x, 6, z, a); }
  for (const u of [-20, 60, 128]) for (const l of [-42, 42]) { const [x, z] = em(u, l); o.cil(8, 8, 58, COR.mad2, x, 2, z, 9); } const [vx, vz] = em(118, 20); o.caixa(26, 24, 26, COR.mad, vx - 30, 22, vz - 8).cil(2, 3, 120, COR.mad2, vx + 20, 50, vz - 18, 6, a, -.95); g.add(o.malha());
  const p = new Obra().bola(13, COR.lar, 0, 0, 0).por(new T.ConeGeometry(11, 18, 4), COR.lar, -18, 0, 0, 0, -PI / 2).malha(false), onda = new T.Mesh(new T.RingGeometry(17, 21, 26), new T.MeshBasicMaterial({ color: "#e6fffb", transparent: true, depthWrite: false })); onda.rotation.x = -PI / 2; onda.position.set(190, AGUA_Y + 2, -150); g.add(p, onda);
  return [t => { const u = t * .28 % 1 * 3.4; p.visible = u < 1; p.position.set(150 + u * 80, AGUA_Y - 14 + 300 * u * (1 - u), -150); p.rotation.z = 1.1 - u * 2.2; const v = (t * .5) % 1; onda.scale.setScalar(.4 + v * 1.8); onda.material.opacity = .8 * (1 - v); }];
});
const MATO = [[-1540, -1000, 1.05, 1], [-1440, -1390, 1, 0], [-1180, -1440, .85, 2], [-560, -1440, 1, 0], [-420, -1420, .75, 1], [180, -1390, 1.05, 0], [330, -1330, .85, 2], [200, -1160, .7, 1], [930, -1120, .95, 0], [1050, -960, 1.1, 1], [1190, -860, .8, 2], [1420, -660, .85, 0], [-1540, -480, .8, 1], [-1540, -140, .95, 0], [-1370, 170, 1, 1], [-1240, 400, .8, 2], [-1000, 580, .95, 0], [-810, 860, .8, 1], [-640, 620, .7, 0], [1500, 200, .8, 0], [1430, 560, .9, 2], [1260, -10, .6, 1], [-560, 1170, .7, 2], [-740, -540, .75, 0], [-230, -560, .8, 1], [150, -590, .7, 2], [-520, -480, .55, 0]];
const VAGO = [[-420, -1150, 430, 420], [-1050, -1150, 560, 420], [-1420, -420, 900, 300], [-540, 160, 420, 560], [640, -560, 420, 420], [-680, 760, 620, 330], [560, 120, 900, 900], [60, 600, 480, 520], [930, 60, 380, 420]];
peca(0, 0, 0, 0, g => florir(g, VAGO, 620)); peca(0, 0, 1, 1, g => florir(g, VAGO.slice(6), 170));
function florir(g, areas, n) { const v = Array.from({ length: n }, (_, i) => { const [x, z, w, d] = areas[i % areas.length]; return [x + sorte() * w, z + sorte() * d, i]; }), m = new T.InstancedMesh(new T.IcosahedronGeometry(8, 0), new T.MeshLambertMaterial({ color: "#fff" }), n), h = new T.Object3D(), c = new T.Color(); m.frustumCulled = false; v.forEach(([x, z, i], j) => { h.position.set(x, 9, z); h.scale.setScalar(.6 + sorte() * .8); h.updateMatrix(); m.setMatrixAt(j, h.matrix); m.setColorAt(j, c.set([COR.br, COR.am, COR.rosa, COR.lil, COR.br][i % 5])); }); g.add(m); }
