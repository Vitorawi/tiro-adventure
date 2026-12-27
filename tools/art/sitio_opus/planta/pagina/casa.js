// A casa da vovó, viva: a pintura fica parada e tudo que mexe na vida real é peça solta por cima dela.
const CASA = (() => {
  const [W, H] = SITIO.casaTam, [cx, cy, e] = SITIO.casaCorte, [U0, V0] = naTela(-200, 150, -215), K = .5935 / e * .5469, CHAO = [[0, 630], [560, 1010], [W, 735]]; // px onde a casa encosta no chão
  const uv = (X, Y) => [U0 + (.5935 * (cx + X / e) + 61.5 - 512) * .5469, V0 + (512 - .5935 * (cy + Y / e) - 150) * .5469], pe = X => { const [a, b] = X < 560 ? [CHAO[0], CHAO[1]] : [CHAO[1], CHAO[2]]; return a[1] + (b[1] - a[1]) * (X - a[0]) / (b[0] - a[0]); };
  /** Um ponto da pintura (em pixels) no sítio: a coluna sobe reta do chão embaixo dela. */
  const ponto = (X, Y) => { const [U, Vb] = uv(X, pe(X)), [, V] = uv(X, Y), [x, z] = noChao(U, Vb); return V >= Vb ? [x, (V - Vb) / .8165, z] : [x - (V - Vb) / .8165, 1.5, z - (V - Vb) / .8165]; };
  const c = { K, ponto, luz: 0, festa: -9, sino: -9 }; let t = 0, gato = { dorme: true, ate: 6, k: 1 }, galo = { vira: false, ate: 4, canta: -9 };
  const bufos = Array.from({ length: 9 }, (_, i) => ({ u: i / 9, f: i * 2.4 }));
  c.montar = cena => {
    const g = new T.BufferGeometry(), pos = [], tx = [], id = [], cols = [0, 280, 560, 825, W];
    for (const X of cols) for (const Y of [0, pe(X), H]) { pos.push(...ponto(X, Y)); tx.push(X / W, Y / H); }
    for (let i = 0; i < cols.length - 1; i++) for (const j of [0, 1]) { const a = i * 3 + j; id.push(a, a + 1, a + 3, a + 3, a + 1, a + 4); }
    g.setAttribute("position", new T.Float32BufferAttribute(pos, 3)); g.setAttribute("uv", new T.Float32BufferAttribute(tx, 2)); g.setIndex(id);
    const m = new T.Mesh(g, new T.ShaderMaterial({ uniforms: { uFoto: { value: TEX.casa } }, vertexShader: "varying vec2 vUv; void main(){ vUv=uv; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }", fragmentShader: "uniform sampler2D uFoto; varying vec2 vUv; void main(){ vec4 c=texture2D(uFoto,vUv); if(c.a<.03) discard; gl_FragColor=c; }", transparent: true, side: T.DoubleSide, blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor }));
    m.frustumCulled = false; m.renderOrder = 2; cena.add(m);
  };
  c.toque = () => { c.festa = c.sino = t; gato.dorme = false; gato.ate = t + 5; galo.canta = t; };
  c.desenhar = (l, dt) => {
    t += dt; const v = VENTO.em(-200, -215), em = (n, X, Y, o) => { const [x, y, z] = ponto(X, Y); l.pe(n, x, z, { k: K, y: Math.max(6, y), f: 14, ...o }); };
    const [fx, fy, fz] = ponto(842, 108); // fumaça: sai redonda da chaminé, sobe, cresce e deita com o vento
    for (const b of bufos) { b.u = (b.u + dt * .105) % 1; const u = b.u, d = u * u * (60 + 90 * v); l.bola(fx + d + Math.sin(t * .9 + b.f) * 7 * u, fy + u * 165, fz - d * .8, 11 + 38 * u, [1, .975, .92], .62 * suave(u * 7) * Math.pow(1 - u, 1.2), { f: 20, sx: 1 + .15 * Math.sin(b.f + t), ord: 60 }); }
    const brilho = .10 + .025 * Math.sin(t * 1.7) + .02 * Math.sin(t * 4.3) + .3 * Math.max(0, 1 - (t - c.festa) / 1.6);
    for (const [X, Y, r] of [[240, 480, 58], [428, 415, 40], [730, 705, 62], [915, 585, 62]]) { const [x, y, z] = ponto(X, Y); l.bola(x, y, z, r * .8, [1, .72, .30], brilho, { luz: 1, f: 16 }); }
    em("cadeira", 142, 606, { giro: .02 + .075 * Math.sin(t * 1.55), ay: 184, k: K * .9 }); // a cadeira de balanço, atrás do guarda-corpo
    em("grade", 131, 745, { ay: 260, ord: 3 });
    const sino = Math.exp(-(t - c.sino) * 1.1) * .55 * Math.sin((t - c.sino) * 13) + .05 * v * Math.sin(t * 2.1);
    em("sino", 312, 612, { ay: 5, giro: sino, k: K * .95, ord: 4 }); em("florida", 512, 706, { ay: 6, giro: .05 * v * Math.sin(t * 1.5 + 1) + .02 * v, k: K * .86, treme: 1, ord: 4 });
    const cc = t - galo.canta; if (t > galo.ate) { galo.vira = !galo.vira; galo.ate = t + 3 + Math.random() * 6; if (Math.random() < .3) galo.canta = t; }
    em("galo", 432, 296, { k: K * .62, ay: 145, vira: galo.vira, giro: cc < 1.1 ? -.22 * Math.sin(cc / 1.1 * PI) : .04 * Math.sin(t * 2.6) * (Math.sin(t * .8) > .5), sy: cc < 1.1 ? 1 + .1 * Math.sin(cc / 1.1 * PI) : 1 + .012 * Math.sin(t * 3) });
    if (t > gato.ate) { gato.dorme = !gato.dorme; gato.ate = t + (gato.dorme ? 12 : 4) + Math.random() * 6; gato.k = 0; } gato.k = Math.min(1, gato.k + dt * 2.4); // o gatinho dorme no sol e de vez em quando senta
    const q = pulo(gato.k), ar = 1 + (gato.dorme ? .035 : .015) * Math.sin(t * 2); posta(l, gato.dorme ? "gato_dorme" : "gato", -318, 66, { k: .37, sy: (.75 + .25 * q) * ar, sx: 2 - (.75 + .25 * q) * ar - .25 * (1 - q) });
  };
  return c;
})();

// ---------- a vovó: fica no terreiro, conversa com as plantas e festeja a colheita ----------
const VOVO = {
  x: -168, z: 84, t: 0, ate: 0, bate: -9, humor: -9, feliz() { this.bate = this.t; }, puxa() { this.humor = this.t; },
  desenhar(l, dt) {
    const t = this.t += dt, b = t - this.bate; let n = "vovo0", sy = 1 + .010 * Math.sin(t * 2.2), dy = 0, giro = .012 * Math.sin(t * .9);
    if (b < 2.3) { n = b < .75 ? "vovo2" : Math.floor(b * 7) % 2 ? "vovo1" : "vovo0"; dy = Math.abs(Math.sin(b * 8.4)) * 9 * Math.max(0, 1 - b / 2.3); sy = 1 + .04 * Math.sin(b * 16.8) * Math.max(0, 1 - b / 2.3); }
    else if (t - this.humor < 1.8) n = "vovo3"; else if (t % 7 > 5.9) n = Math.floor(t * 6) % 2 ? "vovo1" : "vovo0";
    posta(l, n, this.x, this.z, { k: .385, sy, dy, giro, ay: 296 });
  },
};

// ---------- passarinhos: pousam, ciscam e fogem quando o Tiro chega ----------
const PASSAROS = [[-118, 172], [96, 540], [-352, -34]].map(([x, z], i) => ({ x, z, i, voo: 1, vira: i % 2, de: [x, z], para: [x, z], ate: 3 + i * 4 })), GALHINHOS = [[-118, 172], [96, 552], [-352, -34], [330, 560], [-240, 180], [560, 260], [-30, -70], [-420, 210], [240, 560]];
function revoar(p, tudo) { const livre = GALHINHOS.filter(q => !PASSAROS.some(o => o.para[0] === q[0] && o.para[1] === q[1])); p.de = [p.x, p.z]; p.para = livre[Math.random() * livre.length | 0]; p.voo = 0; p.vira = p.para[0] - p.para[1] < p.de[0] - p.de[1]; }
function passarinhos(l, t, dt, tx, tz) {
  for (const p of PASSAROS) {
    if (p.voo >= 1 && (Math.hypot(p.x - tx, p.z - tz) < 85 || t > p.ate)) revoar(p);
    if (p.voo < 1) { p.voo = Math.min(1, p.voo + dt / 1.7); const u = suave(p.voo), h = Math.sin(u * PI) * 130; p.x = p.de[0] + (p.para[0] - p.de[0]) * u; p.z = p.de[1] + (p.para[1] - p.de[1]) * u; if (p.voo >= 1) p.ate = t + 7 + Math.random() * 10; l.bola(p.x, 2, p.z, 9, ESCURO, .2, { sy: .4 }); l.pe("voando", p.x, p.z, { k: .27, y: 6 + h, vira: p.vira, sy: .72 + .4 * Math.sin(t * 26 + p.i), giro: .08 * Math.sin(t * 5) }); }
    else { const c = Math.sin(t * 1.3 + p.i * 2) > .45 ? Math.max(0, Math.sin(t * 11 + p.i)) : 0; posta(l, "pousado", p.x + (c ? 0 : 0), p.z, { k: .25, vira: p.vira, giro: (p.vira ? -1 : 1) * .34 * c, sa: .22 }); }
  }
}
