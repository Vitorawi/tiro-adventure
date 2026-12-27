// O jardim de flores do lado da casa: canteiros redondos em roda, o arco, o bebedouro e os insetos.
const FLOR = { // cada flor: haste e cabeça, no alto de y
  margarida: (o, x, y, z) => { for (let i = 0; i < 6; i++) o.bola(4.6, COR.br, x + Math.cos(i * 1.05) * 6.5, y, z + Math.sin(i * 1.05) * 6.5, 0); o.bola(4.6, COR.am, x, y + 2, z, 0); },
  tulipa: (o, x, y, z, i) => o.cil(8, 4, 15, [COR.verm, COR.rosa, COR.am][i % 3], x, y, z, 7).bola(5, [COR.verm, COR.rosa, COR.am][i % 3], x, y - 6, z, 0),
  lavanda: (o, x, y, z, i) => { for (let j = 0; j < 4; j++) o.bola(5.4 - j * .8, j % 2 ? "#b58fd6" : "#9a72c4", x, y - 12 + j * 8, z, 0); },
  rosa: (o, x, y, z, i) => o.bola(10, i % 3 ? COR.rosa : COR.verm, x, y, z).bola(5.5, i % 3 ? "#f7b3bd" : "#ef7f6a", x + 3, y + 5, z + 3, 0),
  girassol: (o, x, y, z) => o.cil(16, 16, 5, COR.am, x + 4, y + 26, z + 4, 12, .8, 0, 1.1).cil(8, 8, 7, "#7a4b33", x + 6, y + 28, z + 6, 10, .8, 0, 1.1),
  hortensia: (o, x, y, z, i) => { const c = ["#8fb8e8", "#b7a3ea", "#f0b4d3"][i % 3]; for (const [a, b, d] of [[0, 0, 3], [6, 2, 0], [-5, 4, 0], [1, -6, 0]]) o.bola(7.5, c, x + a, y + d, z + b, 0); },
};
const POUSOS = RODA.map(([, x, z]) => [x, z]);
for (const [de, x, z, tipo] of RODA) {
  peca(x, z, de, 2, g => {
    const o = new Obra(); for (const [l, r] of [[-20, 48], [0, 54], [20, 48]]) o.cil(r, r + 5, 15, COR.solo, l, 7, 0, 22);
    for (let i = 0; i < 21; i++) { const a = i / 21 * 6.283; o.bola(9 + i % 3 * 2, i % 2 ? "#e2cdb0" : "#cdb49a", Math.cos(a) * 73, 6, Math.sin(a) * 57); } g.add(o.malha());
    const f = new Obra(), n = tipo === "girassol" ? 15 : 27; for (let i = 0; i < n; i++) { const a = i * 2.4, r = Math.sqrt((i + .5) / n), X = Math.cos(a) * r * 58, Z = Math.sin(a) * r * 43, y = 34 + i % 4 * 4 + (1 - r) * 10; f.cil(1.8, 2.2, y, "#7f9440", X, y / 2, Z, 5).bola(9, i % 2 ? "#8fae3f" : "#a3bd55", X + 4, 17, Z - 3, 0); if (tipo === "girassol") f.cil(2.2, 2.4, 28, "#7f9440", X + 2, y + 12, Z + 2, 5); FLOR[tipo](f, X, y + 3, Z, i); }
    const m = f.malha(); g.add(m); const q = sorte() * 6; return [t => { m.rotation.z = Math.sin(t * 1.4 + q) * .03; m.rotation.x = Math.sin(t * 1.1 + q) * .02; }];
  });
  if (de) peca(x, z, de - 1, de - 1, g => { // o próximo canteiro já está cavado, com os brotinhos
    const o = new Obra(); for (let i = 0; i < 16; i++) { const a = i / 16 * 6.283; o.bola(7, "#e2cdb0", Math.cos(a) * 66, 4, Math.sin(a) * 51); } for (let i = 0; i < 9; i++) { const X = (i % 3 - 1) * 28, Z = ((i / 3 | 0) - 1) * 24; o.cil(1.6, 2, 12, "#8fae3f", X, 7, Z, 5).caixa(11, 2.5, 5, "#a3bd55", X + 4, 13, Z, .5, .4).caixa(11, 2.5, 5, "#94b548", X - 4, 13, Z, .5, -.4); } g.add(o.malha());
  });
}
peca(120, -597, 0, 2, g => { // bebedouro de passarinho no meio da roda
  const o = new Obra().cil(20, 25, 10, COR.pedra2, 0, 5, 0, 14).cil(8, 12, 34, COR.pedra, 0, 24, 0, 12).cil(36, 22, 14, COR.pedra, 0, 46, 0, 20).cil(30, 30, 3, "#6fd0d6", 0, 53, 0, 20); g.add(o.malha());
  const p = new Obra().bola(8, "#6fa8d8", 0, 7, 0).bola(6, "#6fa8d8", 7, 14, 0).por(new T.ConeGeometry(2.4, 7, 5), COR.lar, 14, 14, 0, 0, -PI / 2).caixa(14, 3, 6, "#4f86b8", -11, 8, 0, 0, -.3).bola(4.5, COR.br, 3, 4, 0).malha(); p.position.set(20, 54, 18); p.rotation.y = -.4; g.add(p);
  return [t => { const u = t % 5; p.rotation.z = u < 1.4 ? -Math.abs(Math.sin(u * 6.7)) * .7 : 0; p.position.y = 54 + (u > 3 && u < 3.6 ? Math.sin((u - 3) * 5.2) * 14 : 0); }];
});
peca(118, -392, 0, 2, g => { // o arco de flores da entrada
  const o = new Obra(); for (const x of [-46, 46]) for (const z of [-11, 11]) o.caixa(7, 104, 7, COR.br, x, 52, z);
  for (let i = 0; i <= 10; i++) { const a = i / 10 * PI, x = Math.cos(a) * 46, y = 104 + Math.sin(a) * 40; o.caixa(9, 7, 30, COR.br, x, y, 0, 0, a + PI / 2); }
  for (let i = 0; i < 46; i++) { const u = i / 45 * 1.5 - .25, a = Math.max(0, Math.min(1, u)) * PI, y = u < 0 ? 104 + u * 360 : u > 1 ? 104 - (u - 1) * 360 : 104 + Math.sin(a) * 42, x = Math.cos(a) * 47; o.bola(9 + sorte() * 5, i % 3 ? "#9cb84c" : [COR.rosa, COR.br, COR.lil, COR.am][(i / 3 | 0) % 4], x + (sorte() - .5) * 13, y, (sorte() - .5) * 34); } g.add(o.malha());
});
peca(0, 0, 1, 2, g => { const o = new Obra(); banco(o, 120, -724); o.caixa(24, 18, 16, COR.lil, -6, 9, -360).cil(3, 5, 22, COR.lil, 12, 18, -360, 8, 0, -.9).cil(7, 4, 5, COR.br, 21, 25, -360, 8, 0, -.9); g.add(o.malha()); }); // banquinho e regador
peca(0, 0, 0, 2, g => [arvore(g, -112, -476, .5, COR.rosa), arvore(g, 405, -505, .62, "#f6dcd8")]);
peca(0, 0, 1, 2, g => [arvore(g, 345, -776, .62, COR.lil), arvore(g, -110, -790, .6, COR.am)]);

// ---------- os insetos: voam de flor em flor, pousam um pouquinho e seguem ----------
function voar(m, i, vel, alto, espera) { // pulos suaves entre os canteiros que já existem
  let de = null, para = null, u = 1, pausa = i * .37 % espera; const novo = v => { const l = v[Math.random() * v.length | 0], a = Math.random() * 6.3, r = Math.random() * 40; return [l[0] + Math.cos(a) * r, 50 + Math.random() * 8, l[1] + Math.sin(a) * r * .8]; };
  return (t, dt, vagos) => {
    de ||= novo(vagos); if (u >= 1) { m.position.set(...de); if ((pausa -= dt) > 0) return 0; para = novo(vagos); u = 0; m.rotation.y = -Math.atan2(para[2] - de[2], para[0] - de[0]); }
    u = Math.min(1, u + dt * vel / (60 + Math.hypot(para[0] - de[0], para[2] - de[2]))); const s = u * u * (3 - 2 * u), h = Math.sin(u * PI);
    m.position.set(de[0] + (para[0] - de[0]) * s + Math.sin(t * 3 + i) * 13 * h, de[1] + (para[1] - de[1]) * s + h * alto + Math.sin(t * 5 + i) * 6 * h, de[2] + (para[2] - de[2]) * s + Math.cos(t * 2.6 + i) * 13 * h); if (u >= 1) { de = para; pausa = .6 + Math.random() * espera; } return 1;
  };
}
for (const f of [0, 1, 2]) peca(0, 0, f, f, g => {
  const vagos = POUSOS.filter((_, i) => RODA[i][0] <= f), passos = [];
  for (let i = 0; i < [5, 9, 13][f]; i++) { // borboletas
    const b = new T.Group(), c = lisa([COR.lar, "#fff6e6", "#7fb4e6", COR.rosa, COR.am][i % 5], { side: T.DoubleSide }), asas = [-1, 1].map(l => { const p = new T.Group(); for (const [x, r] of [[5, 12], [-7, 8.5]]) { const q = new T.Mesh(new T.CircleGeometry(r, 10), c); q.rotation.x = -PI / 2; q.position.set(x, 0, l * r * .85); q.castShadow = false; p.add(q); } b.add(p); return p; });
    b.add(new Obra().caixa(20, 3.4, 3.4, "#5b3a2a", 0, 0, 0).malha(false)); g.add(b); const v = voar(b, i, 95, 46, 2.4); passos.push((t, dt) => { const a = v(t, dt || .016, vagos) ? .15 + Math.abs(Math.sin(t * 10 + i)) * 1.1 : .75 + Math.sin(t * 2.2 + i) * .5; asas[0].rotation.x = a; asas[1].rotation.x = -a; });
  }
  for (let i = 0; i < [4, 7, 10][f]; i++) { // abelhinhas listradas
    const o = new Obra().bola(6.5, COR.am, 3, 0, 0).cil(6.3, 6.3, 3.4, "#5b4034", -2, 0, 0, 10, 0, PI / 2).bola(5.6, COR.am, -6, 0, 0).bola(4, "#5b4034", 10, 1, 0), m = new T.Group(); m.add(o.malha(false)); const a = [-1, 1].map(l => { const q = new T.Mesh(new T.CircleGeometry(6.5, 8), new T.MeshBasicMaterial({ color: "#fffdf2", transparent: true, opacity: .8, side: T.DoubleSide })); q.position.set(0, 7, l * 5); q.rotation.x = -PI / 2; m.add(q); return q; }); g.add(m); const v = voar(m, i + 20, 150, 28, 1.1); passos.push((t, dt) => { v(t, dt || .016, vagos); a[0].rotation.x = -PI / 2 + Math.sin(t * 40 + i) * .6; a[1].rotation.x = -PI / 2 - Math.sin(t * 40 + i) * .6; });
  }
  for (let i = 0; i < [2, 4, 6][f]; i++) { // joaninhas dando a volta nas pedrinhas
    const o = new Obra().bola(8, COR.verm, 0, 4, 0).bola(4.6, "#3a2418", 7, 4, 0, 0).bola(2, "#3a2418", -2, 11, 3, 0).bola(2, "#3a2418", -3, 10, -4, 0).bola(2, "#3a2418", 3, 10.5, -1, 0), m = o.malha(false), [x, z] = vagos[i % vagos.length], q = i * 2.1; g.add(m); passos.push(t => { const a = q + t * .13 + Math.sin(t * .9 + q) * .1; m.position.set(x + Math.cos(a) * 73, 13, z + Math.sin(a) * 57); m.rotation.y = -Math.atan2(Math.cos(a) * 57, -Math.sin(a) * 73); });
  }
  if (f) for (let i = 0; i < 4; i++) { // libélulas na beira do rio
    const m = new T.Group(), c = ["#3fb0b8", "#5b8fd6"][i % 2]; m.add(new Obra().caixa(34, 3.4, 3.4, c, -8, 0, 0).bola(5, c, 10, 1, 0, 0).malha(false)); const a = [-1, 1].flatMap(l => [6, -2].map(x => { const q = new T.Mesh(new T.PlaneGeometry(6, 24), new T.MeshBasicMaterial({ color: "#e8fffb", transparent: true, opacity: .75, side: T.DoubleSide })); q.rotation.x = -PI / 2; q.position.set(x, 2, l * 13); m.add(q); return q; })); g.add(m); const p = i * 1.9; passos.push(t => { const u = t * .5 + p, k = Math.floor(u), s = Math.min(1, (u - k) * 3), onde = n => [230 + Math.sin(n * 2.3 + p) * 300, 40 + Math.sin(n * 1.7) * 12, -872 + Math.cos(n * 3.1 + p) * 44], [A, B] = [onde(k), onde(k + 1)], e = s * s * (3 - 2 * s); m.position.set(A[0] + (B[0] - A[0]) * e, A[1] + (B[1] - A[1]) * e + Math.sin(t * 6 + p) * 2, A[2] + (B[2] - A[2]) * e); m.rotation.y = -Math.atan2(B[2] - A[2], B[0] - A[0]); a.forEach((q, j) => q.rotation.y = Math.sin(t * 34 + j) * .3); });
  }
  return passos;
});
