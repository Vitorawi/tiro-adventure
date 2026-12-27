// O jardim de flores do lado da casa: canteiros redondos em roda, o arco, o bebedouro e os insetos.
const RAMO = { margarida: "r_margarida", tulipa: "r_tulipa", lavanda: "r_lavanda", rosa: "r_calendula", girassol: "girassois", hortensia: "r_hortensia" };
const POUSOS = RODA.map(([, x, z]) => [x, z]), COLMEIAS = [[-215, -640], [-120, -735]];
for (const [de, x, z, tipo] of RODA) {
  peca(x, z, de, 2, g => {
    const o = new Obra(); desenho(o, "roda", 0, 0, { k: .52, ay: 98, ord: -150, sa: .26 }); const alto = tipo === "girassol", n = alto ? 5 : 7;
    for (let i = 0; i < n; i++) { const a = i * 6.283 / (n - 1) + .5, r = i ? 1 : 0; desenho(o, RAMO[tipo], Math.cos(a) * 44 * r - 5, Math.sin(a) * 44 * r - 5, { k: (alto ? .34 : .31) * (.92 + sorte() * .18), vira: i % 2, vento: 1, sa: .16 }); } g.add(o.malha());
  });
  if (de) peca(x, z, de - 1, de - 1, g => { const o = new Obra(); desenho(o, "roda", 0, 0, { k: .52, ay: 98, ord: -150, sa: .26 }); g.add(o.malha()); }); // o próximo já está cavado, com os brotinhos
}
peca(120, -597, 0, 2, g => { const o = new Obra(); desenho(o, "bebedouro", 0, 0, { k: .42, ay: 262 }); g.add(o.malha()); }); // no meio da roda
peca(118, -392, 0, 2, g => { const o = new Obra(); desenho(o, "arco", 0, 0, { k: .4, ax: .458, ay: 395, vento: .1 }); g.add(o.malha()); }); // a entrada
peca(0, 0, 1, 2, g => { const o = new Obra(); banco(o, 120, -724); desenho(o, "vasinhos", -30, -345, { k: .4, ay: 170 }); g.add(o.malha()); });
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
peca(0, 0, 1, 2, g => {
  const f = 1, passos = [];
  if (f) for (let i = 0; i < 4; i++) { // libélulas na beira do rio
    const m = new T.Group(), c = ["#3fb0b8", "#5b8fd6"][i % 2]; m.add(new Obra().caixa(34, 3.4, 3.4, c, -8, 0, 0).bola(5, c, 10, 1, 0, 0).malha(false)); const a = [-1, 1].flatMap(l => [6, -2].map(x => { const q = new T.Mesh(new T.PlaneGeometry(6, 24), new T.MeshBasicMaterial({ color: "#e8fffb", transparent: true, opacity: .75, side: T.DoubleSide })); q.rotation.x = -PI / 2; q.position.set(x, 2, l * 13); m.add(q); return q; })); g.add(m); const p = i * 1.9; passos.push(t => { const u = t * .5 + p, k = Math.floor(u), s = Math.min(1, (u - k) * 3), onde = n => [230 + Math.sin(n * 2.3 + p) * 300, 40 + Math.sin(n * 1.7) * 12, -872 + Math.cos(n * 3.1 + p) * 44], [A, B] = [onde(k), onde(k + 1)], e = s * s * (3 - 2 * s); m.position.set(A[0] + (B[0] - A[0]) * e, A[1] + (B[1] - A[1]) * e + Math.sin(t * 6 + p) * 2, A[2] + (B[2] - A[2]) * e); m.rotation.y = -Math.atan2(B[2] - A[2], B[0] - A[0]); a.forEach((q, j) => q.rotation.y = Math.sin(t * 34 + j) * .3); });
  }
  return passos;
});
const INSETOS = (() => {
  const CORES = ["azul", "rosa", "amarela"], CAMPO_ = [[-280, 260], [300, 800], [900, 300], [820, 900], [-560, 300], [1250, 300], [60, 470], [470, 60]];
  const faz = (n, f) => Array.from({ length: n }, (_, i) => f(i)), solto = () => new T.Group();
  const borboletas = faz(12, i => { const m = solto(); return { m, i, voa: voar(m, i, 95, 46, 2.4), cor: CORES[i % 3] }; }), abelhas = faz(9, i => { const m = solto(); return { m, i, voa: voar(m, i + 20, 150, 28, 1.1) }; });
  const asa = (l, cor, x, y, z, bate, vira, k) => { l.pe(cor + (bate > .45 ? 0 : 1), x, z, { y, k, ay: 60, vira, sx: .55 + .45 * Math.abs(bate * 2 - 1), giro: vira ? .25 : -.25, ord: 12 }); l.bola(x, 2, z, 9, ESCURO, .16, { sy: .5 }); };
  return { desenhar(l, t, dt, f) {
    const flores = POUSOS.filter((_, i) => RODA[i][0] <= f);
    for (const b of borboletas.slice(0, [4, 8, 12][f])) { const x0 = b.m.position.x, voando = b.voa(t, dt, flores), p = b.m.position; if (Math.abs(p.x - x0) > .2) b.vira = p.x > x0; asa(l, b.cor, p.x, p.y, p.z, voando ? .5 + .5 * Math.sin(t * 17 + b.i) : .5 + .5 * Math.sin(t * 2.4 + b.i), b.vira, .24); }
    for (const [i, [x, z]] of CAMPO_.slice(0, [5, 8, 8][f]).entries()) { const q = i * 1.7, X = x + Math.sin(t * .31 + q) * 150 + Math.sin(t * 1.3 + q) * 20, Z = z + Math.cos(t * .27 + q * 2) * 130; asa(l, CORES[(i + 1) % 3], X, 52 + Math.sin(t * 2.1 + q) * 16, Z, .5 + .5 * Math.sin(t * 15 + q), Math.cos(t * .31 + q) > 0, .22); }
    const casas = [...flores, ...COLMEIAS];
    for (const a of abelhas.slice(0, [4, 6, 9][f])) { const x0 = a.m.position.x; a.voa(t, dt, casas); const p = a.m.position; if (Math.abs(p.x - x0) > .2) a.vira = p.x < x0; l.pe("abelha" + (Math.floor(t * 18 + a.i) % 2), p.x, p.z, { y: p.y + 12, k: .17, ay: 56, vira: a.vira, ord: 14, giro: .12 * Math.sin(t * 4 + a.i) }); }
    for (let i = 0; i < [2, 4, 6][f]; i++) { const [x, z] = flores[i % flores.length], a = i * 2.1 + t * .11 + Math.sin(t * .9 + i) * .1, X = x + Math.cos(a) * 92, Z = z + Math.sin(a) * 92, d = -Math.sin(a) - Math.cos(a) > 0 ? 1 : -1; l.bola(X, 1.5, Z, 7, ESCURO, .3, { sy: .5 }); l.bola(X + d * 3.4, 5, Z - d * 3.4, 3.2, [.2, .1, .08], 1, { duro: .75 }); l.bola(X, 5.5, Z, 5.6, [.86, .2, .13], 1, { duro: .82, sy: .86, ord: 1 }); for (const [u, v] of [[-2, 1.5], [1.8, 2], [0, -1.6]]) l.bola(X + u, 6 + v, Z - u, 1.2, [.2, .1, .08], 1, { duro: .6, f: 1, ord: 2 }); }
    for (let i = 0; i < 3; i++) { const u = (t * .45 + i * .37) % 1; l.bola(120 + (i - 1) * 13, 86 + (i % 2) * 4, -597 - (i - 1) * 13, 5 * Math.sin(u * PI), [1, 1, .95], .8, { luz: 1, f: 10, ord: 8, sy: .6 }); } // a água do bebedouro brilha
  } };
})();
