// A entrada da trilha: portal de galhos com lampiões, a estradinha de terra que some no mato e o cantinho em volta.
// Entra na mesma malha do jardim, então o vento, o dedo, a sombra e a noite valem aqui também.
const noMundo = (X, Y) => { const s = X / .7071, t = -Y / .4082; return [(s + t) / 2, (t - s) / 2]; }; // ponto da tela -> chão
// a estrada: sai da pedra, passa debaixo do portal e encontra a estradinha pintada na paisagem
const ESTRADA = [[-985, -398], [-1120, -440], [-1262, -462], [-1400, -455], [-1530, -468], [-1650, -486], [-1720, -470]], LARGO_ESTRADA = 104;
const PORTAL = { x: -1120, z: -440, w: 316 }, TOCO = { x: -1040, z: -262, w: 112 };
for (const a of [[-1340, -660, "carvalho", 330], [-1190, -800, "pinheiros", 260], [-1575, -640, "pinheiros", 240], [-1030, -625, "betula", 172], [-1505, -300, "betula", 165], [-1405, -200, "redonda", 226], [-1335, 100, "pinheiros", 232]]) ARVORES.push(a);
// plantinhas, pelo lugar na tela: x, y, desenho, largura
const MATINHO = [[-632, 604, "samambaia", 76], [-352, 652, "samambaia2", 62], [-598, 590, "cogumelos", 38], [-374, 632, "cogumelos2", 34], [-654, 642, "pedra", 86], [-322, 624, "pedras", 60], [-286, 582, "campainhas", 58], [-592, 514, "campainhas", 54],
  [-246, 646, "mirtilo", 80], [-742, 626, "capinzal", 80], [-388, 706, "capinzal", 72], [-664, 700, "samambaia", 66], [-566, 764, "cogumelos", 42], [-690, 848, "campainhas", 56], [-792, 790, "pedras", 62], [-420, 508, "capinzal", 66], [-770, 512, "samambaia", 78], [-812, 580, "mirtilo", 76],
  // a beirada do gramado, onde ele encontra a paisagem
  [-938, 372, "samambaia", 88], [-962, 262, "pedra", 92], [-930, 190, "capinzal", 88], [-958, 96, "mirtilo", 92], [-934, 6, "campainhas", 70], [-956, -92, "samambaia", 86], [946, 300, "capinzal", 88], [958, 150, "samambaia", 84], [940, 20, "mirtilo", 86], [956, -80, "capinzal", 84]];

const PH = PORTAL.w * .981, PB = .107 * PH, PX = (PORTAL.x - PORTAL.z) * .7071 - .512 * PORTAL.w, PY = -(PORTAL.x + PORTAL.z) * .4082 - PB; // o portal na tela: altura, sobra embaixo e canto
const Trilha = {
  troncos: [[.227, .057], [.805, .163]].map(([u, v]) => noMundo(PX + u * PORTAL.w, PY + v * PH)),
  // ---------- a terra ----------
  terra(s) {
    const V = ESTRADA.map(([x, z]) => new T.Vector3(x, 0, z)), c = new T.CatmullRomCurve3(V), N = 46, D = [-1, -.62, 0, .62, 1], p = [], uv = [], cor = [], nn = [], ix = [];
    for (let i = 0; i <= N; i++) {
      const a = c.getPointAt(i / N), t = c.getTangentAt(i / N), ponta = suave(0, .07, i / N) * (1 - suave(.86, 1, i / N)), l = LARGO_ESTRADA * (.92 + .12 * Math.sin(i * .7)) * .5; if (i % 3 === 0) CAMINHOS.push([a.x, a.z, l]);
      for (const d of D) { p.push(a.x - t.z * d * l, .8, a.z + t.x * d * l); uv.push((a.x - t.z * d * l) / 250, (a.z + t.x * d * l) / 250); cor.push(1, 1, 1, Math.abs(d) === 1 ? 0 : ponta); nn.push(0, 1, 0); }
    }
    for (let i = 0; i < N; i++) for (let j = 0; j < 4; j++) { const a = i * 5 + j; ix.push(a, a + 1, a + 5, a + 1, a + 6, a + 5); }
    const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(p, 3)); g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2)); g.setAttribute("color", new T.Float32BufferAttribute(cor, 4)); g.setAttribute("normal", new T.Float32BufferAttribute(nn, 3)); g.setIndex(ix);
    const m = new T.Mesh(g, comSombra(arteNoChao({ map: ARTE_JARDIM.terra, vertexColors: true, transparent: true, depthWrite: false, side: T.DoubleSide }), `
      float beira=vColor.a+(nuvenzinha(vMundo.xz/13.)-.5)*.62+(nuvenzinha(vMundo.xz/44.)-.5)*.3; diffuseColor.a=smoothstep(.3,.62,beira); diffuseColor.rgb*=mix(vec3(.80,.86,.72),vec3(1.12,1.26,1.32),smoothstep(.42,.95,beira));`));
    m.receiveShadow = true; m.renderOrder = .25; s.add(m);
  },
  // ---------- o que fica em pé ----------
  montar(j) {
    const P = PORTAL, h = PH, k = PB / .4082 / 2, copa = (u, v) => [v < .34 ? 5 * (1 - v / .34) : 0, v < .34 ? 2.2 : 0], id = ++j.conta;
    // duas metades: a perna da direita nasce mais atrás, e o Tiro passa no meio
    const r = j.em_pe("portal", P.x + k, P.z + k, P.w, { quina: .512, us: [0, .2, .4, .512], vs: [0, .16, .34, 1], id, jeito: copa });
    j.em_pe("portal", P.x + k, P.z + k, P.w, { quina: .512, frente: 5 - .095 * h * 1.414, us: [.512, .6, .8, 1], vs: [0, .16, .34, 1], id, jeito: copa });
    j.alvo("planta", { x: r.x, y: r.y + h * .62, w: P.w, h: h * .38 }, { id, petala: "folha", x0: P.x, y0: h * .85, z0: P.z, grande: P.w * .8, portal: 1 });
    const L = POSTES.length + 2; [.331, .698].forEach((u, i) => j.alvo("poste", { x: r.x + u * P.w - 24, y: r.y + .42 * h, w: 48, h: 62 }, { lampada: L + i }));
    // lampiões: onde a luz fica na tela e onde ela bate no chão
    const luz = (u, v, pe, R) => { const [x, z] = noMundo(r.x + u * P.w, r.y + pe * h); return { x, z, h: (1 - v - pe) * h, r: R, k: .9, dia: 1 }; };
    this.lampadas = [luz(.331, .46, .1, 215), luz(.698, .46, .15, 215)];
    const t = j.em_pe("toco", TOCO.x, TOCO.z, TOCO.w); j.alvo("poste", { x: t.x + 10, y: t.y + t.h * .4, w: t.w - 20, h: t.h * .65 }, { lampada: L + 2 }); this.lampadas.push({ x: TOCO.x - 8, z: TOCO.z - 8, h: t.h * .68, r: 230, k: .9, dia: 1 });
    j.em_pe("tronco", -1190, -178, 200, { frente: -8 }); j.em_pe("placa", -944, -508, 92);
    for (const [X, Y, n, w] of MATINHO) {
      const [x, z] = noMundo(X, Y), duro = /pedra/.test(n), id = ++j.conta, r = j.em_pe(n, x, z, w, duro ? {} : { us: [0, .5, 1], vs: [0, .35, .7, 1], id, jeito: (u, v) => /cogu/.test(n) ? [2.5 * (1 - v), 0] : [11 * (1 - v), 2.2 * (1 - v)] });
      if (!duro) j.alvo("planta", r, { id, petala: n === "capinzal" ? "branca" : "folha", x0: x, y0: r.h * .6, z0: z });
    }
  },
  sombras(o, c) {
    const [a, b] = this.troncos, h = PORTAL.w * .981 / .8165, m = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]; for (const [x, z] of this.troncos) o.cil(20, 34, h * .7, c, x, h * .35, z, 8).bola(46, c, x, h * .8, z);
    o.bola(40, c, m[0], h * .84, m[1]).bola(34, c, (a[0] + m[0]) / 2, h * .84, (a[1] + m[1]) / 2).bola(34, c, (b[0] + m[0]) / 2, h * .84, (b[1] + m[1]) / 2).cil(24, 40, 52, c, TOCO.x, 26, TOCO.z, 8).cil(8, 9, 30, c, TOCO.x, 66, TOCO.z, 6).cil(7, 8, 150, c, -944, 75, -508, 6);
    for (let i = -2; i < 3; i++) { const [x, z] = noMundo(-715 + i * 38, 588 + i * 16); o.bola(24, c, x, 24, z); }
    for (const [X, Y, n, w] of MATINHO) { const [x, z] = noMundo(X, Y); o.bola(w * .3, c, x, w * .24, z); }
  },
  // ---------- o que vive: raios de sol entre as copas, folhas douradas e borboletas ----------
  vida(s, X, Y) {
    const p = [], uv = [], f = [], ix = [];
    [[-930, 1120, 74, .2], [-800, 1180, 120, 1.7], [-640, 1150, 60, 3.1], [-520, 1210, 96, 4.4]].forEach(([x, y, w, k], i) => { for (const [a, b] of [[0, 1], [1, 1], [0, 0], [1, 0]]) { p.push(x + (b ? 0 : 330) + a * w * (b ? 1 : 1.7), y - (b ? 0 : 640), 0); uv.push(a, b); f.push(k); } ix.push(i * 4, i * 4 + 2, i * 4 + 1, i * 4 + 2, i * 4 + 3, i * 4 + 1); });
    const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(p, 3)); g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2)); g.setAttribute("fase", new T.Float32BufferAttribute(f, 1)); g.setIndex(ix);
    this.raios = new T.Mesh(g, new T.ShaderMaterial({ uniforms: { uT: LUZ.uT, uX: { value: X }, uY: { value: Y }, uNoite: { value: 0 } }, transparent: true, depthTest: false, depthWrite: false, blending: T.AdditiveBlending,
      vertexShader: `attribute float fase; uniform vec3 uX,uY; uniform float uT; varying vec2 vU; varying float vF; void main(){ vU=uv; vF=fase; gl_Position=projectionMatrix*viewMatrix*vec4(uX*(position.x+sin(uT*.23+fase)*22.)+uY*position.y,1.); }`,
      fragmentShader: `uniform float uT,uNoite; varying vec2 vU; varying float vF; void main(){ float a=pow(sin(vU.x*3.1416),1.6)*smoothstep(0.,.35,vU.y)*(1.-smoothstep(.62,1.,vU.y)); gl_FragColor=vec4(1.,.80,.42,a*(1.-uNoite)*(.17+.09*sin(uT*.5+vF*2.))); }` }));
    this.raios.frustumCulled = false; this.raios.renderOrder = 3; s.add(this.raios);
    // borboletas: duas asas cada, que fecham e abrem
    this.bor = [["#ff9f3d", -590, 540], ["#8fb4ff", -330, 640], ["#ffd65a", -690, 720]].map(([cor, x, y], i) => ({ cor: new T.Color(cor), cx: x, cy: y, f: i * 2.3 }));
    const b = this.borG = new T.BufferGeometry(), M = this.bor.length * 2, c = [], u2 = []; for (const o of this.bor) for (let k = 0; k < 8; k++) { c.push(o.cor.r, o.cor.g, o.cor.b); u2.push(k % 2, Math.floor(k % 4 / 2)); }
    b.setAttribute("position", new T.BufferAttribute(new Float32Array(M * 12), 3).setUsage(T.DynamicDrawUsage)); b.setAttribute("cor", new T.Float32BufferAttribute(c, 3)); b.setAttribute("uv", new T.Float32BufferAttribute(u2, 2)); b.setIndex(Array.from({ length: M }, (_, i) => [0, 2, 1, 2, 3, 1].map(n => n + i * 4)).flat());
    this.borM = new T.Mesh(b, new T.ShaderMaterial({ transparent: true, depthTest: false, depthWrite: false, side: T.DoubleSide,
      vertexShader: `attribute vec3 cor; varying vec3 vC; varying vec2 vU; void main(){ vC=cor; vU=uv; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }`,
      fragmentShader: `varying vec3 vC; varying vec2 vU; void main(){ float a=length((vU-vec2(.5,.36))/vec2(.5,.36)), b=length((vU-vec2(.38,.78))/vec2(.36,.24)), d=min(a,b); if(d>1.) discard; gl_FragColor=vec4(mix(vC*1.05+.08,vC*.42,smoothstep(.78,.92,d)),1.); }` }));
    this.borM.frustumCulled = false; this.borM.renderOrder = 4; s.add(this.borM); this.X = X; this.Y = Y; this.folha = 0;
  },
  passo(dt, t, noite, ipe, vista) {
    this.raios.material.uniforms.uNoite.value = noite; const { X, Y } = this, p = this.borG.attributes.position; this.borM.visible = noite < .5;
    this.bor.forEach((o, i) => {
      const a = t * .55 + o.f, x = o.cx + Math.sin(a) * 74 + Math.sin(a * 2.7) * 22, y = o.cy + Math.sin(a * 1.6 + 1) * 34 + Math.sin(t * 5 + o.f) * 5, dir = Math.cos(a) > 0 ? .5 : -.5, abre = .25 + .75 * Math.abs(Math.sin(t * 9 + o.f * 3)), w = 15 * abre, h = 21;
      [-1, 1].forEach((l, k) => [[0, 1], [1, 1], [0, 0], [1, 0]].forEach(([u, v], n) => { const sx = l * (1 - u) * w + (v - .5) * h * dir, sy = (.5 - v) * -h + l * (1 - u) * 3; p.setXYZ((i * 2 + k) * 4 + n, X.x * (x + sx) + Y.x * (y + sy), Y.y * (y + sy), X.z * (x + sx) + Y.z * (y + sy)); }));
    }); p.needsUpdate = true;
    // folha dourada que se solta, só quando a trilha está à vista
    if ((this.folha -= dt) < 0 && Math.abs(vista.x + 500) < 700) { this.folha = acaso(.5, 1.5); const [X0, Y0] = [acaso(-860, -300), acaso(560, 760)], [x, z] = noMundo(X0, Y0); ipe.voar({ x, y: acaso(190, 330), z, n: Math.random() < .5 ? "folha1" : "folha2" }, acaso(10, 40), acaso(-12, 6), acaso(-20, 20)); }
  },
};
