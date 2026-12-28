// Caixa de montar da maquete: cada construção é feita de blocos simples, sem nenhuma arte nova.
const COR = { mad: "#b9733c", mad2: "#8f5530", ferro: "#4c4454", folha: "#8f9d42", folha2: "#748b3b", folha3: "#a7a944", tronco: "#7a4b33", am: "#fbc938", rosa: "#ee8fa0", lil: "#b48ad6",
  br: "#fff1d8", verm: "#d9553f", azul: "#5aa3c9", telha: "#cf6a43", telha2: "#a94f30", luz: "#ffe39a", terra: "#b98552", solo: "#8b5a3a", pedra: "#efd3a6", pedra2: "#cda27a", escuro: "#97828a", palha: "#ecc25c", creme: "#fbe3b8", lar: "#f08a35" };
let semente = 11; const sorte = () => (semente = (semente * 16807) % 2147483647) / 2147483647;
const MAT = new T.MeshLambertMaterial({ vertexColors: true }), lisa = (c, o = {}) => new T.MeshLambertMaterial({ color: c, ...o });
const PI = Math.PI;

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
  bola(r, cor, x, y, z, d = 1) { return this.por(new T.IcosahedronGeometry(r, d), cor, x, y, z); }
  // telhado de duas águas com a cumeeira no eixo x, e a parede triangular nas pontas
  telhado(w, d, h, cor, parede, x, y, z, aba = 16, girado = 0) {
    const s = new T.Shape(); s.moveTo(-d / 2, 0); s.lineTo(d / 2, 0); s.lineTo(0, h); const L = Math.hypot(d / 2, h) + aba, a = Math.atan2(h, d / 2);
    const vira = (gx, gz) => girado ? [x + gz, z + gx] : [x + gx, z + gz];
    { const g = new T.ExtrudeGeometry(s, { depth: w, bevelEnabled: false }); g.translate(0, 0, -w / 2); this.por(g, parede, x, y, z, girado ? 0 : PI / 2); }
    for (const l of [-1, 1]) { const m = L / 2 - aba, [px, pz] = vira(0, l * (d / 2 - m * Math.cos(a))); this.caixa(girado ? L : w + aba * 2, 11, girado ? w + aba * 2 : L, cor, px, y + m * Math.sin(a) + 5, pz, 0, girado ? -l * a : 0, girado ? 0 : l * a); }
    return this.caixa(girado ? 14 : w + aba * 2 + 4, 13, girado ? w + aba * 2 + 4 : 14, COR.telha2, x, y + h + 8, z);
  }
  malha(sombra = true) {
    const g = new T.BufferGeometry(); for (const [n, v] of [["position", this.pos], ["normal", this.nor], ["color", this.cor]]) g.setAttribute(n, new T.Float32BufferAttribute(v, 3));
    const m = new T.Mesh(g, MAT); m.castShadow = sombra; m.receiveShadow = true; return m;
  }
}

// ---------- peças que se repetem ----------
function arvore(g, x, z, k = 1, cor = COR.folha, fruta) {
  g.add(new Obra().cil(8 * k, 15 * k, 110 * k, COR.tronco, x, 55 * k, z, 9).malha());
  const o = new Obra(), c2 = new T.Color(cor).offsetHSL(0, 0, -.045).getStyle();
  for (let i = 0; i < 17; i++) { const a = sorte() * 6.283, h = sorte(), q = Math.sqrt(sorte()) * 74 * k * Math.sin(.75 + h * 2); o.bola((30 + sorte() * 16) * k, i % 3 ? cor : c2, Math.cos(a) * q, (30 + h * 88) * k, Math.sin(a) * q); }
  if (fruta) for (let i = 0; i < 16; i++) { const a = -.7 + sorte() * 3, h = sorte(); o.bola(9 * k, fruta, Math.cos(a) * 84 * k, (22 + h * 80) * k, Math.sin(a) * 84 * k); }
  const copa = o.malha(); copa.position.set(x, 110 * k, z); g.add(copa); const f = sorte() * 6;
  return t => { const v = Math.sin(t * 1.1 + f) * .022 + Math.sin(t * 2.7 + f * 2) * .01; copa.rotation.z = v; copa.rotation.x = v * .6; };
}
function bananeira(g, x, z, k = 1) {
  g.add(new Obra().cil(9 * k, 14 * k, 104 * k, "#b9a45a", x, 52 * k, z, 9).malha()); const o = new Obra();
  for (let i = 0; i < 8; i++) { const a = i / 8 * 6.283; o.caixa(78 * k, 5, 24 * k, i % 2 ? "#8fae3f" : "#a3b94a", Math.cos(a) * 38 * k, 8 - i % 2 * 9, Math.sin(a) * 38 * k, -a, -.32); }
  for (let i = 0; i < 7; i++) o.caixa(8, 24 * k, 8, COR.am, (i % 4 * 9 - 4) * k, (-20 - (i >> 2) * 14) * k, 16 * k, 0, .15);
  const c = o.malha(); c.position.set(x, 106 * k, z); g.add(c); const f = sorte() * 6; return t => c.rotation.z = Math.sin(t * 1.4 + f) * .05;
}
function cerca(o, x0, z0, x1, z1, cor = COR.br, h = 34) {
  const L = Math.hypot(x1 - x0, z1 - z0), n = Math.max(1, Math.round(L / 62)), a = -Math.atan2(z1 - z0, x1 - x0);
  for (let i = 0; i <= n; i++) o.caixa(9, h + 8, 9, cor, x0 + (x1 - x0) * i / n, (h + 8) / 2, z0 + (z1 - z0) * i / n);
  for (const y of [.42, .85]) o.caixa(L, 6, 5, cor, (x0 + x1) / 2, h * y, (z0 + z1) / 2, a);
}
function flores(o, x, z, w, d, cor, h = 16) {
  o.caixa(w, h, d, COR.pedra2, x, h / 2, z).caixa(w - 12, 6, d - 12, COR.folha2, x, h, z);
  for (let i = 0; i < w * d / 240; i++) o.bola(7 + sorte() * 5, i % 4 ? cor : COR.br, x + (sorte() - .5) * (w - 18), h + 8 + sorte() * 7, z + (sorte() - .5) * (d - 18));
}
function moita(o, x, z, k, cor) { for (let i = 0; i < 6; i++) o.bola((16 + sorte() * 10) * k, i % 2 ? cor || COR.folha : COR.folha2, x + (sorte() - .5) * 48 * k, 14 * k, z + (sorte() - .5) * 48 * k); }
function toras(o, x, z, n = 3) { for (let i = 0; i < n; i++) for (let j = 0; j < n - i; j++) o.cil(12, 12, 84, i % 2 ? COR.mad : COR.mad2, x, 13 + i * 21, z + (j - (n - 1 - i) / 2) * 25, 10, 0, PI / 2); }
function bandeiras(g, a, b, n = 9, queda = 22) {
  const cores = [COR.verm, COR.am, COR.azul, COR.rosa], v = u => new T.Vector3().lerpVectors(a, b, u).add(new T.Vector3(0, -queda * 4 * u * (1 - u), 0)), ang = Math.atan2(-(b.z - a.z), b.x - a.x), fs = [];
  g.add(new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3([0, .25, .5, .75, 1].map(v)), 20, 1.4, 5), lisa(COR.mad2)));
  for (let i = 0; i < n; i++) { const s = new T.Shape(); s.moveTo(-10, 0); s.lineTo(10, 0); s.lineTo(0, -24); const m = new T.Mesh(new T.ShapeGeometry(s), lisa(cores[i % 4], { side: T.DoubleSide })); m.position.copy(v((i + .5) / n)); m.rotation.order = "YXZ"; m.rotation.y = ang; g.add(m); fs.push(m); }
  return t => fs.forEach((m, i) => m.rotation.x = Math.sin(t * 2.3 + i * .7) * .35);
}
function toldo(o, x, y, z, w, d, cor = COR.verm) { const n = Math.round(w / 22); for (let i = 0; i < n; i++) o.caixa(w / n, 5, d, i % 2 ? COR.br : cor, x - w / 2 + (i + .5) * w / n, y, z, 0, 0, .38); }

// ---------- plantas da horta: uma por canteiro, no centro ----------
const PLANTAS = [
  o => { for (let i = 0; i < 7; i++) { const a = i * .9; o.por(new T.ConeGeometry(7, 56, 5), i % 2 ? "#7fa03c" : "#94b548", Math.cos(a) * 11, 42, Math.sin(a) * 11, 0, -Math.cos(a) * .35, Math.sin(a) * .35); } o.cil(21, 15, 18, COR.lar, 0, 17, 0, 14); },
  o => { for (let i = 0; i < 9; i++) { const a = i * .7; o.bola(20, i % 2 ? "#9cc35a" : "#b7d47a", Math.cos(a) * 25, 24, Math.sin(a) * 25); } o.bola(26, "#c9e08c", 0, 34, 0); },
  o => { for (const [x, z] of [[-24, 6], [2, -16], [22, 14]]) { o.cil(4, 5, 104, "#8aa83f", x, 58, z, 7).caixa(46, 4, 9, "#9dbb4c", x + 12, 66, z, .6, .5).caixa(46, 4, 9, "#9dbb4c", x - 12, 50, z, .4, -.5).cil(8, 10, 32, COR.am, x + 6, 78, z + 8, 9); } },
  o => { for (let i = 0; i < 8; i++) { const a = i / 8 * 6.283; o.bola(18, i % 2 ? COR.lar : "#e2752a", Math.cos(a) * 17, 28, Math.sin(a) * 17); } o.cil(4, 6, 18, "#6f8433", 0, 52, 0, 7).caixa(44, 4, 26, "#8aa83f", 36, 18, -26, .7); },
  o => { for (let i = 0; i < 26; i++) { const x = (sorte() - .5) * 78, z = (sorte() - .5) * 78; o.cil(2, 2.5, 56, "#d9ab3f", x, 38, z, 5).por(new T.ConeGeometry(7, 24, 6), COR.palha, x, 74, z); } },
  o => { for (let i = 0; i < 9; i++) o.bola(18, i % 2 ? "#7c9a3c" : "#90ae45", (sorte() - .5) * 62, 23, (sorte() - .5) * 62); for (let i = 0; i < 9; i++) { const a = -.6 + i * .33; o.bola(8, COR.verm, Math.cos(a) * 44, 23 + i % 3 * 7, Math.sin(a) * 44); } },
];

// ---------- bichos de blocos ----------
function galinha(cor = COR.br) {
  return new Obra().bola(17, cor, 0, 22, 0).bola(11, cor, 15, 39, 0).por(new T.ConeGeometry(4, 11, 5), COR.am, 28, 38, 0, 0, -PI / 2).bola(5, COR.verm, 14, 51, 0).bola(4, COR.verm, 24, 31, 0)
    .por(new T.ConeGeometry(11, 24, 5), cor, -19, 32, 0, 0, .8).cil(1.6, 1.6, 12, COR.am, 0, 5, 5, 5).cil(1.6, 1.6, 12, COR.am, 0, 5, -5, 5).bola(2, "#3a2418", 22, 42, 8).malha(false);
}
function vaca(cor = COR.br, mancha = "#8a5a3f") {
  const o = new Obra().caixa(82, 46, 44, cor, 0, 52, 0).caixa(34, 34, 32, cor, 54, 72, 0).caixa(15, 19, 27, COR.rosa, 76, 65, 0).caixa(28, 5, 30, mancha, -14, 75, 6).caixa(25, 27, 3, mancha, 9, 58, 22.5).caixa(20, 20, 3, mancha, -26, 50, 22.5).caixa(17, 7, 12, mancha, 48, 82, 21).caixa(17, 7, 12, mancha, 48, 82, -21).cil(2, 3, 13, COR.pedra, 53, 94, 10, 6).cil(2, 3, 13, COR.pedra, 53, 94, -10, 6).bola(2.8, "#3a2418", 66, 78, 16.5).caixa(4, 40, 4, cor, -44, 52, 0, 0, -.2);
  for (const x of [-30, 30]) for (const z of [-14, 14]) o.caixa(12, 31, 12, x > 0 ? cor : mancha, x, 15, z); return o.malha(false);
}
function ovelha() { const o = new Obra(); for (let i = 0; i < 12; i++) { const a = i * 2.4; o.bola(16, i % 2 ? "#fff6e6" : "#f3e4cd", Math.cos(a) * 21, 34 + Math.sin(i * 1.7) * 11, Math.sin(a) * 13); } o.bola(12, "#6b5148", 34, 44, 0); for (const x of [-15, 15]) for (const z of [-8, 8]) o.caixa(6, 20, 6, "#6b5148", x, 10, z); return o.malha(false); }
const SOMBRA = new T.MeshBasicMaterial({ color: "#5a3a24", transparent: true, opacity: .26, depthWrite: false });
// cada bicho tem o seu pedaço do cercado, para não andarem um por dentro do outro
function pedaco([x0, z0, x1, z1], cols, lin, i) { const w = (x1 - x0) / cols, d = (z1 - z0) / lin, c = i % cols, l = i / cols | 0; return [x0 + (c + .22) * w, z0 + (l + .22) * d, x0 + (c + .78) * w, z0 + (l + .78) * d]; }
// passeia dentro do cercado: anda, para e belisca o chão
function passear(g, bicho, r, [x0, z0, x1, z1], vel, belisca) {
  const eu = new T.Group(), sb = new T.Mesh(new T.CircleGeometry(r, 18), SOMBRA); sb.rotation.x = -PI / 2; sb.position.y = 2.5; bicho.rotation.order = "YXZ"; eu.add(bicho, sb); g.add(eu);
  const lugar = () => [x0 + sorte() * (x1 - x0), z0 + sorte() * (z1 - z0)]; let [x, z] = lugar(), alvo = lugar(), espera = sorte() * 3, ang = sorte() * 6; bicho.rotation.y = ang; eu.position.set(x, 0, z);
  return (t, dt) => {
    if (espera > 0) { espera -= dt; bicho.rotation.z = belisca * Math.max(0, Math.sin(espera * 5)); bicho.position.y = 0; if (espera <= 0) alvo = lugar(); return; }
    const dx = alvo[0] - x, dz = alvo[1] - z, d = Math.hypot(dx, dz); if (d < 6) { espera = 1 + sorte() * 4; return; }
    let da = -Math.atan2(dz, dx) - ang; da = Math.atan2(Math.sin(da), Math.cos(da)); ang += da * Math.min(1, dt * 4); const a = vel * Math.max(.1, Math.cos(da)); x += dx / d * a * dt; z += dz / d * a * dt;
    eu.position.set(x, 0, z); bicho.rotation.y = ang; bicho.rotation.z = Math.sin(t * vel * .22) * .05; bicho.position.y = Math.abs(Math.sin(t * vel * .22)) * 2.4;
  };
}
