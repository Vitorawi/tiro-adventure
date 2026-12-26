// Modelos de blocos da maquete. Tudo que fica parado numa quadra vira uma malha só (Obra);
// o que se mexe é criado à parte e devolve uma função (t, dt) chamada a cada quadro.
const COR = { pedra: "#f2cf9c", pedra2: "#e2ad79", escuro: "#97828a", agua: "#38bfc0", mad: "#b9733c", mad2: "#8f5530", ferro: "#4c4454",
  grama: "#b5b254", folha: "#8f9d42", folha2: "#748b3b", am: "#fbc938", tronco: "#7a4b33", rosa: "#ee8fa0", lil: "#b48ad6", br: "#fff1d8",
  verm: "#d9553f", azul: "#5aa3c9", telha: "#cf6a43", luz: "#ffe39a", terra: "#b98552" };
const P = 480; // tamanho de uma quadra

let semente = 7;
const sorte = () => (semente = (semente * 16807) % 2147483647) / 2147483647;
const MAT = new T.MeshLambertMaterial({ vertexColors: true });
const lisa = (c, o = {}) => new T.MeshLambertMaterial({ color: c, ...o });

class Obra {
  constructor() { this.pos = []; this.nor = []; this.cor = []; }
  por(geo, cor, x, y, z, ry = 0, rz = 0, rx = 0) {
    const g = geo.index ? geo.toNonIndexed() : geo;
    g.applyMatrix4(new T.Matrix4().compose(new T.Vector3(x, y, z), new T.Quaternion().setFromEuler(new T.Euler(rx, ry, rz, "YXZ")), new T.Vector3(1, 1, 1)));
    const c = new T.Color(cor), p = g.attributes.position.array, n = g.attributes.normal.array;
    for (let i = 0; i < p.length; i++) { this.pos.push(p[i]); this.nor.push(n[i]); }
    for (let i = 0; i < p.length / 3; i++) this.cor.push(c.r, c.g, c.b);
    return this;
  }
  caixa(w, h, d, cor, x, y, z, ry, rz, rx) { return this.por(new T.BoxGeometry(w, h, d), cor, x, y, z, ry, rz, rx); }
  cil(a, b, h, cor, x, y, z, n = 14, ry, rz, rx) { return this.por(new T.CylinderGeometry(a, b, h, n), cor, x, y, z, ry, rz, rx); }
  bola(r, cor, x, y, z) { return this.por(new T.IcosahedronGeometry(r, 1), cor, x, y, z); }
  torno(pts, cor, x, z, n = 40) { return this.por(new T.LatheGeometry(pts.map(p => new T.Vector2(...p)), n), cor, x, 0, z); }
  malha() {
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(this.pos, 3));
    g.setAttribute("normal", new T.Float32BufferAttribute(this.nor, 3));
    g.setAttribute("color", new T.Float32BufferAttribute(this.cor, 3));
    const m = new T.Mesh(g, MAT); m.castShadow = m.receiveShadow = true;
    return m;
  }
}

// ---------- peças que se repetem ----------
function arvore(g, x, z, k = 1, cor = COR.folha, alt = 120) {
  const base = new Obra().cil(8 * k, 15 * k, alt * k, COR.tronco, x, alt / 2 * k, z, 9).malha(); g.add(base);
  const o = new Obra(), c2 = new T.Color(cor).offsetHSL(0, 0, -.045).getStyle();
  for (let i = 0; i < 17; i++) { const a = sorte() * 6.283, h = sorte(), q = Math.sqrt(sorte()) * 74 * k * Math.sin(.75 + h * 2); o.bola((30 + sorte() * 16) * k, i % 3 ? cor : c2, Math.cos(a) * q, (30 + h * 88) * k, Math.sin(a) * q); }
  const copa = o.malha(); copa.position.set(x, alt * k, z); g.add(copa);
  const f = sorte() * 6;
  return t => { const v = Math.sin(t * 1.1 + f) * .022 + Math.sin(t * 2.7 + f * 2) * .01; copa.rotation.z = v; copa.rotation.x = v * .6; };
}
function poste(o, x, z) { o.cil(9, 12, 10, COR.ferro, x, 5, z).cil(3.6, 4.6, 140, COR.ferro, x, 76, z).cil(12, 8, 24, COR.luz, x, 158, z, 6).por(new T.ConeGeometry(17, 14, 6), COR.ferro, x, 177, z); }
function banco(o, x, z, a, k = 1) {
  const c = Math.cos(a), s = Math.sin(a), p = (dx, dz) => [x + dx * c + dz * s, z - dx * s + dz * c];
  for (let i = 0; i < 3; i++) { const [q, r] = p(0, (-10 + i * 11) * k); o.caixa(112 * k, 5, 9 * k, COR.mad, q, 30 * k, r, a); }
  for (let i = 0; i < 2; i++) { const [q, r] = p(0, -18 * k); o.caixa(112 * k, 10 * k, 5, COR.mad, q, (44 + i * 14) * k, r, a); }
  for (const e of [-46, 46]) { let [q, r] = p(e * k, 0); o.caixa(6, 30 * k, 30 * k, COR.ferro, q, 15 * k, r, a); [q, r] = p(e * k, -20 * k); o.caixa(6, 64 * k, 5, COR.ferro, q, 32 * k, r, a); }
}
function flores(o, x, z, w, d, cor, h = 16) {
  o.caixa(w, h, d, COR.pedra2, x, h / 2, z).caixa(w - 14, 6, d - 14, COR.folha2, x, h, z);
  for (let i = 0; i < w * d / 260; i++) o.bola(8 + sorte() * 5, i % 4 ? cor : COR.br, x + (sorte() - .5) * (w - 22), h + 8 + sorte() * 7, z + (sorte() - .5) * (d - 22));
}
function gramado(o, w = 370, d = 370, cor = COR.grama) {
  o.caixa(w + 14, 6, d + 14, COR.pedra2, 0, 3, 0).caixa(w, 8, d, cor, 0, 5, 0);
  for (let i = 0; i < 26; i++) { const x = (sorte() - .5) * (w - 30), z = (sorte() - .5) * (d - 30); o.por(new T.ConeGeometry(4, 9, 4), COR.folha, x, 12, z); if (i % 5 == 0) o.bola(4.5, [COR.br, COR.rosa, COR.am][i % 3], x + 12, 13, z); }
}
function disco(r, cor, x, y, z) { const m = new T.Mesh(new T.CircleGeometry(r, 48), cor); m.rotation.x = -Math.PI / 2; m.position.set(x, y, z); m.receiveShadow = true; return m; }
const AGUA = new T.MeshLambertMaterial({ color: COR.agua, emissive: "#0c5a63" });

// Bandeirinhas numa corda entre dois pontos altos
function bandeiras(g, a, b, n = 9, queda = 26) {
  const cores = [COR.verm, COR.am, COR.azul, COR.rosa], fs = [];
  const v = u => new T.Vector3().lerpVectors(a, b, u).add(new T.Vector3(0, -queda * 4 * u * (1 - u), 0));
  g.add(new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3([0, .25, .5, .75, 1].map(v)), 20, 1.4, 5), lisa(COR.mad2)));
  const ang = Math.atan2(-(b.z - a.z), b.x - a.x);
  for (let i = 0; i < n; i++) {
    const s = new T.Shape(); s.moveTo(-10, 0); s.lineTo(10, 0); s.lineTo(0, -24);
    const m = new T.Mesh(new T.ShapeGeometry(s), lisa(cores[i % 4], { side: T.DoubleSide })); m.position.copy(v((i + .5) / n)); m.rotation.order = "YXZ"; m.rotation.y = ang; g.add(m); fs.push(m);
  }
  return t => fs.forEach((m, i) => m.rotation.x = Math.sin(t * 2.3 + i * .7) * .35);
}

// Gotas ou pétalas: muitas cópias da mesma pecinha, cada uma num caminho calculado
function nuvem(g, geo, cor, n, caminho) {
  const m = new T.InstancedMesh(geo, lisa(cor, { emissive: cor, emissiveIntensity: .25, side: T.DoubleSide }), n), h = new T.Object3D(); m.frustumCulled = false; g.add(m);
  return t => { for (let i = 0; i < n; i++) { caminho(h, i, t); h.updateMatrix(); m.setMatrixAt(i, h.matrix); } m.instanceMatrix.needsUpdate = true; };
}
function borboletas(g, n, raio, cor) {
  const bs = []; for (let i = 0; i < n; i++) { const b = new T.Group(); for (const l of [-1, 1]) { const s = new T.Shape(); s.absellipse(l * 6, 0, 6, 8, 0, 6.283); b.add(new T.Mesh(new T.ShapeGeometry(s, 8), lisa(cor[i % cor.length], { side: T.DoubleSide, emissive: cor[i % cor.length], emissiveIntensity: .3 }))); } b.rotation.order = "YXZ"; g.add(b); bs.push(b); }
  return t => bs.forEach((b, i) => { const u = t * (.35 + i * .04) + i * 2.1; b.position.set(Math.cos(u) * raio * Math.sin(u * .43 + i), 46 + Math.sin(u * 3) * 14 + i % 3 * 10, Math.sin(u * 1.2) * raio); b.rotation.y = u * 1.4; b.rotation.x = -1.2; const a = Math.abs(Math.sin(t * 11 + i)) * 1.1; b.children[0].rotation.y = a; b.children[1].rotation.y = -a; });
}

// ---------- os lugares ----------
const MODELO = {
  fonte(g) {
    const o = new Obra();
    for (let i = 0; i < 40; i++) { const a = i / 40 * 6.283; o.caixa(25, 3, 16, COR.escuro, Math.cos(a) * 168, 1, Math.sin(a) * 168, -a + Math.PI / 2); }
    o.torno([[112, 0], [112, 10], [104, 14], [104, 32], [113, 36], [113, 44], [94, 44], [94, 20]], COR.pedra2, 0, 0);
    o.torno([[27, 34], [27, 50], [15, 56], [13, 78], [22, 92], [11, 98], [15, 102], [44, 118], [52, 130], [52, 134], [43, 134], [38, 126]], COR.pedra2, 0, 0);
    o.torno([[12, 128], [8, 146], [22, 154], [22, 158], [7, 160], [7, 164]], COR.pedra2, 0, 0).bola(11, COR.pedra2, 0, 174, 0);
    banco(o, -20, -205, 0); poste(o, 200, -200); poste(o, -200, 200); flores(o, 205, 40, 44, 130, COR.rosa); flores(o, 40, 205, 130, 44, COR.lil);
    g.add(o.malha(), disco(95, AGUA, 0, 37, 0), disco(44, AGUA, 0, 130, 0));
    const an = [arvore(g, -190, -150, 1.05, COR.am, 130)];
    an.push(nuvem(g, new T.IcosahedronGeometry(3.4, 0), "#e6fdff", 150, (h, i, t) => { const j = i % 15, u = (t * .85 + i / 150 * 10) % 1, a = j / 15 * 6.283; const r = 48 + u * 32; h.position.set(Math.cos(a) * r, 134 + 26 * u - 122 * u * u, Math.sin(a) * r); h.scale.setScalar(1.1 - u * .35); }));
    an.push(nuvem(g, new T.IcosahedronGeometry(3, 0), "#e6fdff", 24, (h, i, t) => { const u = (t * .9 + i / 24) % 1, a = i * 2.4; h.position.set(Math.cos(a) * u * 34, 176 + 90 * u * (1 - u) * 1.6 - 44 * u, Math.sin(a) * u * 34); h.scale.setScalar(1); }));
    an.push(nuvem(g, new T.PlaneGeometry(7, 5), COR.am, 34, (h, i, t) => { const u = (t * .075 + i * .618) % 1, a = i * 2.4; const c = Math.min(1, u * 1.35); h.position.set(-190 + Math.cos(a) * 80 + c * 90 + Math.sin(t + i) * 9 * (1 - c), 215 * (1 - c) + 3, -150 + Math.sin(a) * 80 + c * 40); h.rotation.set(c < 1 ? t * 2 + i : -1.57, i, c < 1 ? t + i : 0); h.scale.setScalar(u > .93 ? (1 - u) / .07 : 1); }));
    return an;
  },
  portao(g) {
    const o = new Obra(), z = 212;
    for (const x of [-92, 92]) { o.caixa(40, 128, 40, COR.pedra2, x, 64, z).caixa(52, 12, 52, COR.pedra, x, 132, z).bola(17, COR.pedra2, x, 152, z); }
    for (const l of [-1, 1]) { o.caixa(100, 30, 22, COR.pedra2, l * 176, 15, z).caixa(106, 7, 28, COR.pedra, l * 176, 33, z); flores(o, l * 165, 150, 110, 50, l < 0 ? COR.rosa : COR.am); }
    for (let i = 0; i < 9; i++) o.caixa(30, 3, 30, i % 2 ? COR.escuro : COR.br, 0, 1, -200 + i * 46, .785);
    g.add(o.malha());
    const folhas = [-1, 1].map(l => { const p = new T.Group(); p.position.set(l * 72, 0, z); const f = new Obra(); for (let i = 0; i < 6; i++) f.caixa(4, 84 - i * 4, 4, COR.ferro, -l * (6 + i * 12), 48 - i * 2, 0); f.caixa(66, 5, 5, COR.ferro, -l * 35, 22, 0).caixa(66, 5, 5, COR.ferro, -l * 35, 62, 0); p.add(f.malha()); g.add(p); return p; });
    return [arvore(g, -170, -90, .8, COR.folha), t => folhas.forEach((p, i) => p.rotation.y = (i ? -1 : 1) * (-1.15 + Math.sin(t * .8 + i) * .05)), bandeiras(g, new T.Vector3(-92, 150, z), new T.Vector3(92, 150, z), 7, 14)];
  },
  nina(g) {
    const o = new Obra(); gramado(o, 380, 380);
    o.caixa(210, 4, 150, COR.lil, -10, 11, 20).caixa(186, 4, 126, COR.br, -10, 12.5, 20).caixa(160, 4, 100, COR.lil, -10, 14, 20);
    for (let i = 0; i < 4; i++) o.por(new T.ConeGeometry(11, 32, 12), COR.telha, 130, 25, -120 + i * 60).cil(7, 8, 6, COR.br, 130, 24, -120 + i * 60);
    o.caixa(6, 70, 6, COR.mad, -120, 44, -120).caixa(6, 70, 6, COR.mad, -40, 44, -120);
    g.add(o.malha());
    const arco = new T.Mesh(new T.TorusGeometry(34, 5, 8, 28), lisa(COR.verm)); arco.position.set(-80, 62, -120); arco.castShadow = true; g.add(arco);
    return [arvore(g, -150, -160, .8, COR.rosa), arvore(g, -160, 140, .62, COR.folha), t => arco.rotation.y = Math.sin(t * 1.3) * .3, { cao: "tiro_proud", x: -10, z: 24, pula: 1, h: 62 }];
  },
  amigos(g) {
    const o = new Obra(); gramado(o, 390, 390, "#c0ba58");
    for (const [x, z] of [[150, -140], [172, -120], [150, -105]]) o.cil(13, 10, 9, COR.azul, x, 13, z, 16).cil(10, 10, 2, COR.terra, x, 18, z, 16);
    flores(o, -165, 60, 30, 200, COR.am, 12);
    g.add(o.malha());
    const bola = new T.Mesh(new T.IcosahedronGeometry(11, 2), lisa(COR.verm)); bola.castShadow = true; g.add(bola);
    return [arvore(g, -150, -150, .9, COR.folha), t => { const u = t * .9; bola.position.set(Math.cos(u + .5) * 105, 20 + Math.abs(Math.sin(t * 4.2)) * 26, Math.sin(u + .5) * 95); bola.rotation.x = t * 5; },
      { cao: "pipoca", x: 0, z: 0, rx: 105, rz: 95, v: .9, f: 0 }, { cao: "fred", rx: 105, rz: 95, x: 0, z: 0, v: .9, f: -.55 }, { cao: "mel_sit", x: 110, z: 130 }, { cao: "nuvem_sit", x: -90, z: 145, vira: 1 }];
  },
  pet(g) {
    const o = new Obra(); gramado(o, 380, 380, "#c2ab5c");
    o.caixa(230, 120, 190, "#fbe3b8", -30, 68, -40).caixa(240, 14, 200, COR.pedra2, -30, 14, -40);
    for (const l of [-1, 1]) o.caixa(256, 12, 126, COR.telha, -30, 160, -40 + l * 54, 0, 0, l * .62);
    o.caixa(260, 12, 12, "#a94f30", -30, 194, -40);
    for (const x of [-139, 79]) o.por(new T.CylinderGeometry(0, 102, 66, 4, 1), "#fbe3b8", x, 158, -40, Math.PI / 4);
    o.caixa(50, 84, 6, COR.mad2, 34, 50, 57).caixa(92, 54, 6, "#fff0b0", -66, 76, 57).caixa(102, 7, 14, COR.mad, -66, 46, 60).caixa(6, 54, 9, COR.mad, -66, 76, 58);
    o.cil(26, 26, 8, COR.br, -30, 142, 68, 20, 0, 0, Math.PI / 2).cil(9, 9, 10, COR.verm, -30, 138, 69, 12, 0, 0, Math.PI / 2);
    for (const [x, y] of [[-42, 151], [-30, 156], [-18, 151]]) o.cil(4.5, 4.5, 10, COR.verm, x, y, 69, 10, 0, 0, Math.PI / 2);
    flores(o, -120, 130, 90, 40, COR.rosa); flores(o, 140, 60, 40, 120, COR.lil);
    g.add(o.malha());
    const toldo = new T.Group(); toldo.position.set(-30, 120, 56); const f = new Obra(); for (let i = 0; i < 10; i++) f.caixa(23, 4, 62, i % 2 ? COR.br : COR.verm, -103.5 + i * 23, -14, 28, 0, 0, .45); toldo.add(f.malha()); g.add(toldo);
    return [t => toldo.rotation.x = Math.sin(t * 1.7) * .035, arvore(g, 150, -150, .75, COR.folha)];
  },
  trilha(g) {
    const o = new Obra(); gramado(o, 400, 400, "#a5a84d");
    for (let i = 0; i < 9; i++) o.cil(26 - i, 27 - i, 6, COR.terra, 190 - i * 48, 10, 120 - Math.sin(i * .55) * 90, 9);
    for (let i = 0; i < 9; i++) o.bola(10 + sorte() * 9, i % 2 ? COR.escuro : COR.pedra2, (sorte() - .5) * 330, 12, 160 + sorte() * 24);
    o.cil(5, 6, 92, COR.mad2, 150, 50, 40).caixa(74, 20, 6, COR.mad, 160, 84, 42, .5).caixa(56, 17, 6, COR.mad, 144, 60, 42, .5);
    for (let i = 0; i < 4; i++) o.cil(9, 6, 5, COR.verm, -60 + i * 34, 22, 172 - i * 4, 9).cil(3, 4, 12, COR.br, -60 + i * 34, 15, 172 - i * 4, 7);
    g.add(o.malha());
    return [[-160, -160, 1.15], [-40, -170, 1.3], [80, -165, 1.05], [165, -110, .85], [-165, -40, 1.2], [-170, 90, 1], [-60, -70, 1.05], [40, -70, .8], [-120, 160, .8]].map(([x, z, k], i) => arvore(g, x, z, k, [COR.folha2, COR.folha, "#a2a03e"][i % 3], 105)).concat(borboletas(g, 3, 120, [COR.am, COR.br]));
  },
  mirante(g) {
    const o = new Obra(), alt = 92; gramado(o, 400, 400);
    o.cil(150, 180, alt, "#c9925e", -20, alt / 2, -20, 28).cil(152, 152, 10, COR.pedra, -20, alt, -20, 28);
    for (let i = 0; i < 16; i++) { const a = 2.2 + i / 15 * 4.1; o.caixa(6, 30, 6, COR.br, -20 + Math.cos(a) * 140, alt + 20, -20 + Math.sin(a) * 140); o.caixa(38, 5, 5, COR.br, -20 + Math.cos(a) * 140, alt + 33, -20 + Math.sin(a) * 140, -a + Math.PI / 2); }
    for (let i = 0; i < 9; i++) o.caixa(76, 11, 24, COR.pedra, -20, 6 + (8 - i) * 10.4, 118 + i * 15);
    for (let i = 0; i < 9; i++) o.caixa(76, (8 - i) * 10.4 + 2, 24, COR.pedra2, -20, (8 - i) * 5.2, 118 + i * 15);
    o.cil(4, 9, 46, COR.ferro, -60, alt + 26, -90); banco(o, 40, -50, -.5); 
    g.add(o.malha());
    const luneta = new Obra().cil(8, 12, 60, COR.am, 0, 0, 0, 12, 0, 1.35).malha(); luneta.position.set(-60, alt + 56, -90); g.add(luneta);
    const flor = new Obra(); flores(flor, 150, 150, 70, 60, COR.am); flores(flor, -160, 150, 60, 60, COR.rosa); g.add(flor.malha());
    return [t => luneta.rotation.y = Math.sin(t * .4) * .6, bandeiras(g, new T.Vector3(-160, 160, -20), new T.Vector3(110, 160, -70), 9, 20), arvore(g, 165, -150, .8, COR.am)];
  },
  banco(g) {
    const o = new Obra();
    o.cil(160, 164, 6, COR.pedra2, 0, 3, 0, 40).cil(148, 148, 8, "#f8dcae", 0, 4, 0, 40);
    banco(o, -30, -30, .785, 1.35); poste(o, 95, -95); flores(o, -190, 40, 40, 210, COR.am); flores(o, 40, -190, 210, 40, COR.rosa);
    o.caixa(40, 6, 30, COR.verm, -14, 44, -44, .785);
    o.cil(16, 12, 12, COR.azul, 60, 14, 60, 18);
    g.add(o.malha());
    return [arvore(g, -120, -120, 1, "#a7a944"), { cao: "bolota_sit", x: 30, z: 40, h: 44 }];
  },
  piquenique(g) {
    const o = new Obra(); gramado(o, 385, 385);
    for (let i = 0; i < 7; i++) for (let j = 0; j < 7; j++) o.caixa(26, 2.4, 26, (i + j) % 2 ? COR.br : COR.verm, -78 + i * 26, 11, -78 + j * 26);
    o.caixa(48, 28, 34, COR.mad, 0, 26, -12).caixa(50, 5, 36, COR.mad2, 0, 40, -12).cil(15, 15, 4, COR.br, -44, 14, 34, 20).cil(15, 15, 4, COR.br, 42, 14, 40, 20).bola(8, COR.am, -44, 20, 34).bola(8, COR.verm, 42, 20, 40);
    for (const [x, z] of [[-150, -120], [150, -120]]) o.cil(4, 6, 140, COR.mad2, x, 76, z);
    g.add(o.malha());
    return [bandeiras(g, new T.Vector3(-150, 144, -120), new T.Vector3(150, 144, -120), 11, 24), arvore(g, -155, 150, .75, COR.folha), { cao: "pacoca_sit", x: 112, z: 20, vira: 1 }, { cao: "pipoca_sit", x: -20, z: 112 }];
  },
  // ---------- ideias para os espaços livres ----------
  livre(g, k) { const o = new Obra(); gramado(o, 385, 385); g.add(o.malha()); return [arvore(g, -110, -110, .95, k % 2 ? COR.folha : "#a7a944"), arvore(g, 90, -140, .7, COR.folha2), arvore(g, -140, 80, .62, "#a7a944")]; },
  parquinho(g, _, estado) {
    const o = new Obra(); gramado(o, 385, 385); o.cil(150, 150, 5, "#f0d08c", 0, 9, 0, 36);
    for (const x of [-140, 40]) for (const l of [-1, 1]) o.cil(5, 6, 172, COR.verm, x, 90, -80 + l * 26, 9, 0, 0, -l * .3);
    o.cil(5, 5, 186, COR.verm, -50, 170, -80, 9, 0, Math.PI / 2);
    o.por(new T.ConeGeometry(24, 34, 4), COR.azul, 40, 24, 100);
    g.add(o.malha());
    const ass = [-94, -6].map(x => { const p = new T.Group(); p.position.set(x, 168, -80); p.add(new Obra().cil(1.6, 1.6, 120, COR.ferro, -20, -60, 0, 6).cil(1.6, 1.6, 120, COR.ferro, 20, -60, 0, 6).caixa(52, 6, 24, COR.am, 0, -122, 0).malha()); g.add(p); return p; });
    const tab = new T.Group(); tab.position.set(40, 42, 100); tab.add(new Obra().caixa(210, 7, 28, COR.am, 0, 0, 0).caixa(5, 22, 24, COR.verm, -78, 12, 0).caixa(5, 22, 24, COR.verm, 78, 12, 0).malha()); g.add(tab);
    // pêndulo de verdade: o toque soma velocidade, o atrito gasta
    const a = [.5, -.3], v = [0, 0]; estado.empurra = () => { v[0] += 2.4; v[1] += 1.8; };
    return [(t, dt) => { ass.forEach((p, i) => { v[i] += (-6.2 * Math.sin(a[i]) - v[i] * .1) * dt; if (Math.abs(a[i]) < .06 && Math.abs(v[i]) < .9) v[i] += Math.sign(v[i] || 1) * .5; a[i] = Math.max(-1.1, Math.min(1.1, a[i] + v[i] * dt)); p.rotation.x = a[i]; }); tab.rotation.z = estado.tabua = Math.sin(t * 1.6) * .2; },
      arvore(g, 150, -150, .8, COR.am), { cao: "tiro_proud", x: -38, z: 100, y: () => 40 - Math.sin(estado.tabua) * 78, h: 52 }, { cao: "mel_sit", x: 118, z: 100, y: () => 40 + Math.sin(estado.tabua) * 78, h: 48, vira: 1 }];
  },
  laguinho(g) {
    const o = new Obra(); gramado(o, 390, 390);
    for (let i = 0; i < 36; i++) { const a = i / 36 * 6.283; o.bola(12 + sorte() * 7, i % 3 ? COR.pedra2 : COR.escuro, Math.cos(a) * 158, 10, Math.sin(a) * 138); }
    for (let i = 0; i < 19; i++) { const u = i / 18 * 2 - 1; o.caixa(60, 5, 19, COR.mad, -40, 20 + 38 * (1 - u * u), u * 172); for (const k of [-28, 28]) if (i % 3 == 0) o.caixa(6, 32, 6, COR.mad2, -40 + k, 36 + 38 * (1 - u * u), u * 168); }
    for (const [x, z] of [[70, -70], [96, -50], [30, 86], [100, 40]]) o.cil(15, 15, 2, COR.folha2, x, 12, z, 14).bola(6, COR.rosa, x + 4, 17, z);
    g.add(o.malha()); const l = disco(1, AGUA, 0, 10.5, 0); l.scale.set(154, 134, 1); g.add(l);
    const pato = k => new Obra().bola(13 * k, COR.br, 0, 8, 0).bola(8 * k, COR.br, 11 * k, 20 * k, 0).por(new T.ConeGeometry(4 * k, 9 * k, 6), COR.am, 21 * k, 19 * k, 0, 0, -Math.PI / 2).malha();
    const ps = [1.15, .75, .75, .75].map(k => { const p = pato(k); g.add(p); return p; });
    const s = new T.Shape(); s.moveTo(-20, 0); s.lineTo(20, 0); s.lineTo(12, -11); s.lineTo(-12, -11); const barco = new Obra().por(new T.ExtrudeGeometry(s, { depth: 14, bevelEnabled: false }), COR.br, 0, 14, -7).por(new T.ConeGeometry(13, 26, 4), COR.br, 0, 26, 0).malha(); g.add(barco);
    return [t => { ps.forEach((p, i) => { const u = t * .38 - i * .27 - (i ? .1 : 0); p.position.set(60 + Math.cos(u) * 62, 10 + Math.sin(t * 3 + i) * 1.2, Math.sin(u) * 88); p.rotation.y = -u - Math.PI / 2 + Math.PI; }); barco.position.set(-100 + Math.sin(t * .25) * 14, 12, Math.sin(t * .2) * 70); barco.rotation.set(0, .5 + Math.sin(t * .4) * .4, Math.sin(t * 2) * .08); }, arvore(g, -160, -160, .8, COR.rosa), arvore(g, 165, -165, .7, COR.folha)];
  },
  jardim(g) {
    const o = new Obra(); gramado(o, 385, 385); const cs = [COR.am, "#f2f0f7", COR.rosa, "#e88b45", COR.verm, COR.lil];
    o.cil(46, 48, 10, COR.pedra, 0, 10, 0, 24);
    cs.forEach((c, i) => { const x = -118 + i % 3 * 118, z = i < 3 ? -112 : 112; flores(o, x, z, 98, 92, c); o.cil(2.5, 2.5, 46, COR.mad2, x + 38, 36, z + 38, 6).caixa(26, 18, 4, COR.br, x + 38, 56, z + 38, .6); });
    for (const x of [-150, -90, -60, 60, 90, 150]) o.cil(15, 15, 4, COR.pedra, x, 9, 0, 9);
    o.cil(9, 14, 34, COR.pedra2, 0, 30, 0).cil(30, 16, 12, COR.pedra2, 0, 52, 0, 20); g.add(o.malha(), disco(24, AGUA, 0, 59, 0));
    return [borboletas(g, 9, 150, [COR.am, COR.rosa, COR.lil, COR.br, COR.azul]), arvore(g, -165, 5, .6, COR.lil)];
  },
  coreto(g) {
    const o = new Obra(); gramado(o, 385, 385); const n = 8, r = 116;
    o.cil(138, 146, 30, COR.pedra2, 0, 18, 0, n).cil(142, 142, 6, COR.pedra, 0, 34, 0, n);
    for (let i = 0; i < n; i++) { const a = (i + .5) / n * 6.283, x = Math.cos(a) * r, z = Math.sin(a) * r; o.cil(5, 6, 130, COR.br, x, 100, z, 9); const b = (i + 1) / n * 6.283; if (i != 0 && i != 7) o.caixa(76, 5, 5, COR.br, Math.cos(b) * 108, 66, Math.sin(b) * 108, -b + Math.PI / 2); }
    o.por(new T.ConeGeometry(150, 66, n), COR.telha, 0, 198, 0, Math.PI / n).por(new T.ConeGeometry(34, 40, n), "#a94f30", 0, 236, 0).bola(9, COR.am, 0, 262, 0);
    for (let i = 0; i < 3; i++) o.caixa(30, 10, 80, COR.pedra, 150 + i * 14, 28 - i * 9, 0);
    g.add(o.malha());
    const luz = nuvem(g, new T.IcosahedronGeometry(6, 1), COR.luz, 24, (h, i, t) => { const a = i / 24 * 6.283, q = Math.abs((i / 3 % 1) - .5) * 14; h.position.set(Math.cos(a) * 132, 154 + q + Math.sin(t * 1.5 + i) * 1.5, Math.sin(a) * 132); h.scale.setScalar(1 + Math.sin(t * 3 + i * 1.7) * .16); });
    return [luz, arvore(g, -160, 160, .7, COR.folha), { cao: "tiro_proud", x: 52, z: 52, y: () => 36, pula: 1, h: 58 }, { cao: "fred_sit", x: 130, z: 128, vira: 1 }, { cao: "mel_sit", x: 172, z: 86, vira: 1 }];
  },
  pista(g) {
    const o = new Obra(); gramado(o, 390, 390); o.caixa(84, 3, 340, "#eac27f", -90, 10, 0).caixa(84, 3, 340, "#eac27f", 90, 10, 0).caixa(264, 3, 84, "#eac27f", 0, 10, 128).caixa(264, 3, 84, "#eac27f", 0, 10, -128);
    for (const z of [-60, 40]) { for (const l of [-40, 40]) o.caixa(7, 50, 7, COR.br, -90 + l, 34, z); o.caixa(80, 7, 6, COR.verm, -90, 36, z).caixa(80, 7, 6, COR.br, -90, 48, z); }
    for (let i = 0; i < 6; i++) o.por(new T.TorusGeometry(33, 8, 8, 20, Math.PI), i % 2 ? COR.azul : COR.am, 90, 10, -50 + i * 16);
    o.caixa(60, 6, 66, COR.mad, 0, 31, 128).caixa(70, 6, 60, COR.am, -58, 20, 128, 0, .35).caixa(70, 6, 60, COR.am, 58, 20, 128, 0, -.35);
    for (let i = 0; i < 5; i++) o.por(new T.ConeGeometry(9, 28, 10), COR.telha, -70 + i * 35, 24, -128 + (i % 2 ? 18 : -18));
    g.add(o.malha());
    return [arvore(g, 0, 0, .7, COR.am), { cao: "tiro_walk", x: 0, z: 0, rx: 90, rz: 128, quad: 1, v: .8, f: 0, h: 66 }, { cao: "bolota", x: 0, z: 0, rx: 90, rz: 128, quad: 1, v: .8, f: -.6 }];
  },
};
