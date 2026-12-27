// Portão, muro, rua, bancos, postes, canteiros, árvores e a noite.
// Tudo que é arte mora numa malha só (um desenho por quadro); o vento e o dedo mexem os pontos na placa de vídeo.
const ARTE_JARDIM = {};
for (const [n, cor] of [["atlas", 0], ["rua", 1], ["terra", 1]]) {
  const t = ARTE_JARDIM[n] = new T.Texture(), im = new Image(); t.generateMipmaps = true; t.minFilter = T.LinearMipmapLinearFilter; t.anisotropy = 4;
  if (cor) { t.colorSpace = T.SRGBColorSpace; t.wrapS = t.wrapT = T.RepeatWrapping; }
  im.src = JARDIM[n]; ESPERA.push(im.decode().then(() => { t.image = im; t.needsUpdate = true; }));
}

const PORTAO = { z: 872, x: [475, 685], vao: [499, 661], alto: 176 }, MURO = { frente: 884, fundo: 860, alto: 50 };
// postes: x, z e a altura da lâmpada na tela
const POSTES = [[265, -195], [-230, 235], [368, 700], [612, 560]], LUZ_POSTE = 183, LUZ_PILAR = 206, BRILHOS = 110;
// árvores e moitas: x, z, desenho, largura
const ARVORES = [[-820, 150, "oliveira", 235], [-640, 80, "cerejeira", 180], [-760, -1370, "oliveira", 210], [-560, -1330, "branca", 250],
  [-370, -1380, "cerejeira", 190], [130, -1010, "oliveira", 215], [330, -800, "branca", 190], [790, -330, "oliveira", 240], [812, 40, "branca", 205], [150, 742, "cerejeira", 205], [-330, 800, "oliveira", 215]];
const MOITAS = [
  // por dentro do muro
  [300, 820, "roseira", 84], [222, 830, "buxo", 74], [60, 826, "moitaRosa", 118], [-40, 832, "lavanda", 64], [-120, 826, "moita", 122], [-215, 830, "roseira", 82], [764, 836, "lavanda", 60],
  // cerca viva da direita
  [858, 800, "roseira", 88], [866, 712, "moita", 124], [862, 610, "moitaLaranja", 116], [868, 520, "buxo", 80], [866, 440, "roseira", 86], [864, 345, "moita", 128], [866, 240, "moitaRosa", 118], [868, 150, "buxo", 80], [866, -60, "moitaLaranja", 118], [866, -150, "roseira", 84], [866, -245, "moita", 120],
  // em volta do largo
  [420, -120, "moitaRosa", 112], [392, -210, "lavanda", 62], [-60, 432, "roseira", 82], [-138, 420, "lavanda", 64], [28, 446, "tulipas", 46], [140, -420, "buxo", 72], [-60, -425, "moitaLaranja", 108], [440, 98, "lavanda", 60], [446, 40, "tulipas", 44],
  // na beira do caminho do portão
  [276, 566, "tulipas", 48], [252, 526, "margaridas", 50], [318, 640, "lavanda", 62], [578, 470, "roseira", 80], [534, 440, "margaridas", 50], [670, 640, "tulipas", 48], [700, 690, "amarelas", 50], [648, 600, "lavanda", 58],
  // gramado dos amigos
  [770, 200, "margaridas", 52], [742, 160, "amarelas", 50], [806, 440, "tulipas", 48], [560, 180, "rosa", 48], [600, 150, "margaridas", 48]];
// bancos e canteiros: o centro, metade do comprimento e da largura; "ao" diz se estão deitados em x ou em z
const BANCOS = [{ x: 40, z: -292, ao: "x", w: 152 }, { x: -262, z: 70, ao: "z", w: 152 }];
const CANTEIROS = [[388, 806, "x", "canteiroA", 158], [800, 812, "x", "canteiroB", 140], [-330, -330, "z", "canteiroB", 150], [470, 210, "z", "canteiroA", 150]];
const TIGELA = { x: 700, z: 400, w: 50 };

class Jardim {
  constructor(s, X, Y, DIR, ipe) {
    this.s = s; this.X = X; this.Y = Y; this.D = DIR; this.ipe = ipe; this.lista = []; this.alvos = []; this.conta = 0; this.toques = []; this.passos = []; this.noite = 0; this.querNoite = 0; this.relogio = 0; this.ordem = [];
    this.uni = { tex: { value: ARTE_JARDIM.atlas }, uT: LUZ.uT, uRaj: LUZ.uRaj, uX: { value: X }, uY: { value: Y }, uToque: { value: [0, 1, 2, 3, 4, 5].map(() => new T.Vector2(-1, 0)) } };
    this.mat = this.pintura(); this.rua(); this.muro(); this.portao(); this.moveis(); Trilha.montar(this); this.plantas(); this.juntar(); this.sombras(); this.escuro();
  }

  // ---------- a malha ----------
  pintura() {
    return new T.ShaderMaterial({
      uniforms: this.uni, transparent: true, side: T.DoubleSide,
      // jeito: quanto vai com o vento, quanto tremula, qual peça é (para o dedo), luz. pe: lugar na tela e tempo próprio
      vertexShader: `attribute vec4 jeito; attribute vec2 pe; uniform float uT; uniform vec2 uRaj[3]; uniform vec2 uToque[6]; uniform vec3 uX,uY; varying vec2 vUv; varying float vL;
        void main(){ vUv=uv; vec3 p=(modelMatrix*vec4(position,1.)).xyz; float r=0.,k=0.;
          for(int i=0;i<3;i++){ float d=uRaj[i].x-(pe.x+700.)/430.; r+=uRaj[i].y*(d<0.?exp(d*3.2):exp(-d*.95)); }
          for(int i=0;i<6;i++) if(abs(uToque[i].x-jeito.z)<.5) k+=uToque[i].y;
          float v=.34+.2*sin(uT*.7-pe.x*.006)+.14*sin(uT*1.7-pe.x*.013+1.)+r, a=dot(p,uX), b=dot(p,uY), f=jeito.y*(.5+v);
          vec2 d=vec2(jeito.x*(v-.3),0.)+f*vec2(sin(uT*1.9+a*.035+b*.02+pe.y)+.5*sin(uT*3.3-a*.06+b*.05+pe.y),.6*cos(uT*1.6+a*.045-b*.03+pe.y));
          d.x+=jeito.x*k*1.5; d+=jeito.y*abs(k)*2.2*vec2(sin(uT*27.+a*.09),cos(uT*24.+b*.08)); d.y-=abs(d.x)*.12;
          vL=jeito.w*(1.+min(.12,r*.11)*step(.01,jeito.y)); gl_Position=projectionMatrix*viewMatrix*vec4(p+uX*d.x+uY*d.y,1.); }`,
      fragmentShader: `uniform sampler2D tex; varying vec2 vUv; varying float vL; void main(){ vec4 t=texture2D(tex,vUv); if(t.a<.12) discard; vec3 c=t.rgb*vL; gl_FragColor=vec4(mix(c*vec3(.96,.93,1.04),c,smoothstep(.8,1.,vL)),t.a); }`,
    });
  }
  // guarda um pedaço de desenho numa grade; lugar(u,v) dá o ponto no mundo e jeito(u,v) quanto ele balança
  pedaco(nome, lugar, { us = [0, 1], vs = [0, 1], jeito, id = -2, luz = 1, tela = 0, fundo = 0, f = 0 }) {
    const q = JARDIM.q[nome], [W, H] = JARDIM.tam, p = [], uv = [], je = [], pe = [], ix = [], n = us.length, m = .5;
    for (const v of vs) for (const u of us) { p.push(...lugar(u, v)); uv.push((q[0] + m + (q[2] - 2 * m) * u) / W, 1 - (q[1] + m + (q[3] - 2 * m) * v) / H); const [a, b] = jeito ? jeito(u, v) : [0, 0]; je.push(a, b, id, luz); pe.push(tela, f); }
    for (let i = 0; i < vs.length - 1; i++) for (let j = 0; j < n - 1; j++) { const a = i * n + j; ix.push(a, a + n, a + 1, a + n, a + n + 1, a + 1); }
    return { p, uv, je, pe, ix, fundo };
  }
  costurar(ps) {
    const g = new T.BufferGeometry(), d = { p: [], uv: [], je: [], pe: [], ix: [] }; let base = 0;
    for (const o of ps.sort((a, b) => a.fundo - b.fundo)) { for (const k of ["p", "uv", "je", "pe"]) for (const v of o[k]) d[k].push(v); for (const i of o.ix) d.ix.push(i + base); base += o.p.length / 3; }
    for (const [n, k, t] of [["position", "p", 3], ["uv", "uv", 2], ["jeito", "je", 4], ["pe", "pe", 2]]) g.setAttribute(n, new T.Float32BufferAttribute(d[k], t));
    g.setIndex(d.ix); const m = new T.Mesh(g, this.mat); m.frustumCulled = false; m.renderOrder = 1.45; return m;
  }
  juntar() { this.s.add(this.costurar(this.lista)); }
  tela(x, z, y = 0) { return [x * this.X.x + z * this.X.z, x * this.Y.x + y * this.Y.y + z * this.Y.z]; }
  sombreado(x, z) { return 1 - .2 * this.ipe.sombraEm(x, z); }

  // coisa em pé, virada para a câmera. (x, z) é o ponto da frente que encosta no chão; "quina" é onde ele fica no desenho.
  // nas peças compridas o fundo acompanha a quina, senão o Tiro passaria na frente ou atrás na hora errada
  em_pe(nome, x, z, w, { quina = .5, caixa = false, vira = false, y = 0, frente = 5, us = [0, 1], vs = [0, 1], jeito, id, luz = 1, f = sorte() * 6 } = {}) {
    const q = JARDIM.q[nome], h = w * q[3] / q[2], { X, Y, D } = this, [tx, ty] = this.tela(x, z, y); if (vira) quina = 1 - quina;
    this.lista.push(this.pedaco(nome, (u, v) => {
      const dx = ((vira ? 1 - u : u) - quina) * w, dy = (1 - v) * h, k = frente - (caixa ? Math.abs(dx) * .8165 : 0);
      return [x + X.x * dx + Y.x * dy + D.x * k, y + X.y * dx + Y.y * dy + D.y * k, z + X.z * dx + Y.z * dy + D.z * k];
    }, { us: caixa ? [0, vira ? 1 - quina : quina, 1] : us, vs, jeito, id, luz: luz * this.sombreado(x, z), tela: tx, f, fundo: (x + z) * .577 + frente }));
    return { x: tx - quina * w, y: ty, w, h };
  }
  // quadro deitado ou de pé num plano do mundo: cantos cima-esq, cima-dir, baixo-esq, baixo-dir
  face(nome, [u0, v0, u1, v1], a, b, c, d, luz = 1, fundo) {
    const l = [a, b, c, d]; this.lista.push(this.pedaco(nome, (u, v) => l[(v === v1 ? 2 : 0) + (u === u1 ? 1 : 0)], { us: [u0, u1], vs: [v0, v1], luz, fundo: fundo ?? (c[0] + d[0] + c[2] + d[2]) * .2885 }));
  }
  alvo(tipo, r, o = {}) { this.alvos.push({ tipo, ...r, ...o }); return this.alvos[this.alvos.length - 1]; }

  // ---------- rua ----------
  rua() {
    const g = new T.PlaneGeometry(3000, 2200, 60, 44); g.rotateX(-Math.PI / 2); g.translate(500, -13, 400); const p = g.attributes.position, uv = g.attributes.uv, c = [];
    for (let i = 0; i < p.count; i++) { const x = p.getX(i), z = p.getZ(i), longe = Math.max(z - 915, x - 895), lado = Math.min(suave(-900, -380, x), suave(-900, -450, z)); uv.setXY(i, x / 330, z / 330); c.push(1, 1, 1, longe < -160 ? 0 : (1 - suave(120, 420, longe)) * lado); }
    g.setAttribute("color", new T.Float32BufferAttribute(c, 4)); const ix = g.index.array, fica = []; for (let i = 0; i < ix.length; i += 3) if (c[ix[i] * 4 + 3] || c[ix[i + 1] * 4 + 3] || c[ix[i + 2] * 4 + 3]) fica.push(ix[i], ix[i + 1], ix[i + 2]); g.setIndex(fica); // só onde tem pedra
    const m = new T.Mesh(g, comSombra(arteNoChao({ map: ARTE_JARDIM.rua, vertexColors: true, transparent: true, depthWrite: false }), `${GLSL_MARGEM}
      // as pedras vão sumindo uma aqui, outra ali, e param antes da margem do rio
      float falha=manchas(vMundo.xz).a-.5; diffuseColor.a=smoothstep(.34,.6,vColor.a+falha*step(.001,vColor.a)*(1.-smoothstep(.9,1.,vColor.a)))*smoothstep(4.,34.,margem+falha*46.);`, { mMargem: { value: MAPA_MARGEM } })); m.renderOrder = .2; this.s.add(m);
    // meio-fio: acompanha a beirada, com a esquina arredondada; o desenho da pedra se repete a cada 150
    const linha = [[-390, 912]]; for (let x = -240; x < 790; x += 150) linha.push([x, 912]); for (let i = 0; i <= 10; i++) { const u = i / 10, v = 1 - u; linha.push([790 * v * v + 1784 * u * v + 892 * u * u, 912 * v * v + 1824 * u * v + 802 * u * u]); } for (let z2 = 660; z2 > -500; z2 -= 150) linha.push([892, z2]);
    let u0 = 0; for (let i = 1; i < linha.length; i++) {
      const [a, b] = [linha[i - 1], linha[i]], n = k => { const p = linha[Math.max(0, k - 1)], q = linha[Math.min(linha.length - 1, k + 1)], d = Math.hypot(q[0] - p[0], q[1] - p[1]); return [-(q[1] - p[1]) / d, (q[0] - p[0]) / d]; }, na = n(i - 1), nb = n(i), P = (c, m, k, y) => [c[0] + m[0] * k, y, c[1] + m[1] * k];
      const w = Math.hypot(b[0] - a[0], b[1] - a[1]) / 150; if (u0 + w > 1.02) u0 = 0; const u1 = Math.min(1, u0 + w), lado = na[1] > .5 ? .84 : .9;
      this.face("muro", [u0, .015, u1, .2], P(a, na, -11, 1.5), P(b, nb, -11, 1.5), P(a, na, 11, 1.5), P(b, nb, 11, 1.5), 1.02); this.face("muro", [u0, .22, u1, .33], P(a, na, 11, 1.5), P(b, nb, 11, 1.5), P(a, na, 11, -13), P(b, nb, 11, -13), lado); u0 = u1 > .98 ? 0 : u1;
    }
  }

  // ---------- muro, com as primaveras por cima ----------
  muro() {
    const { frente: a, fundo: b, alto: h } = MURO, t = 196;
    for (const [x0, x1] of [[-392, 452], [708, 868]]) {
      for (let x = x0; x < x1; x += t) { const e = Math.min(x1, x + t), u = (e - x) / t; this.face("muro", [0, .20, u, 1], [x, h, a], [e, h, a], [x, 0, a], [e, 0, a], .93); this.face("muro", [0, .015, u, .20], [x, h, b], [e, h, b], [x, h, a + 1], [e, h, a + 1], 1.05); }
      this.face("muro", [.02, .2, .15, 1], [x1, h, a], [x1, h, b], [x1, 0, a], [x1, 0, b], .82, (x1 + a) * .577);
    }
    // cachos caindo por cima do muro: presos em cima, soltos embaixo
    const cai = (u, v) => [15 * v * v, 1.6 * v];
    for (const [x, n, w, y] of [[-330, "cachoB", 62], [-265, "tufo", 58], [-90, "cachoA", 58], [-34, "tufo", 50], [118, "cachoB", 60], [180, "cachoA", 54], [330, "tufo", 56], [395, "cachoB", 64], [738, "cachoA", 56], [800, "tufo", 56], [846, "cachoB", 52]]) this.pendurado(n, x, (y || MURO.alto) + 12, a + 4, w, cai);
  }
  // desenho preso pelo alto
  pendurado(nome, x, y, z, w, jeito, { vs = [0, .25, .5, .75, 1], us = [0, 1], id, luz = 1, frente = 8, vira = false } = {}) {
    const q = JARDIM.q[nome], h = w * q[3] / q[2], { X, Y, D } = this, [tx, ty] = this.tela(x, z, y);
    this.lista.push(this.pedaco(nome, (u, v) => { const dx = ((vira ? 1 - u : u) - .5) * w, dy = -v * h, k = frente; return [x + X.x * dx + Y.x * dy + D.x * k, y + X.y * dx + Y.y * dy + D.y * k, z + X.z * dx + Y.z * dy + D.z * k]; },
      { us, vs, jeito, id: id ?? ++this.conta, luz, tela: tx, f: sorte() * 6, fundo: (x + y + z) * .577 + frente }));
    this.alvo("planta", { x: tx - w / 2, y: ty - h, w, h }, { id: id ?? this.conta, petala: "rosa", x0: x, y0: y, z0: z, raso: true });
  }

  // ---------- portão ----------
  portao() {
    const { z, x: [a, b], vao, alto } = PORTAO, id = ++this.conta;
    for (const x of [a, b]) {
      const r = this.em_pe("pilar", x + 24, z + 24, 74, { quina: .52, caixa: true }); this.alvo("portao", r);
      this.pendurado("cipo", x - 15, 150, z + 30, 36, (u, v) => [9 * v * v, 1.4 * v], { frente: 14, vira: x === b });
    }
    // arco: em pé no mesmo plano do portão, preso nos dois pilares
    const h = (b - a) * JARDIM.q.arco[3] / JARDIM.q.arco[2]; this.face("arco", [0, 0, 1, 1], [a, alto + h, z], [b, alto + h, z], [a, alto, z], [b, alto, z], 1, (b + z) * .577 - 20);
    // guirlanda e cachos no arco
    const meio = (a + b) / 2, solto = (u, v) => [10 * v * v * (1 - Math.abs(u - .5)), 2 * v];
    this.pendurado("guirlanda", meio - 46, alto + 42, z + 4, 104, solto, { us: [0, .25, .5, .75, 1] }); this.pendurado("guirlanda", meio + 46, alto + 42, z + 4, 104, solto, { us: [0, .25, .5, .75, 1], vira: true });
    this.pendurado("tufo", a + 4, alto + 22, z + 20, 56, (u, v) => [8 * v * v, 1.6]); this.pendurado("tufo", b - 2, alto + 22, z + 20, 52, (u, v) => [8 * v * v, 1.6], { vira: true });
    // folhas do portão: giram na dobradiça, com o peso do ferro
    const L = (vao[1] - vao[0]) / 2 - 1, A = 112; this.folhas = [0, 1].map(i => {
      const f = this.costurar([this.pedaco("folha", (u, v) => [(i ? -1 : 1) * u * L, (1 - v) * A + 5, 0], { luz: .98 })]); f.position.set(vao[i], 0, z); f.rotation.order = "YXZ"; this.s.add(f); return f;
    });
    this.giro = { a: .22, v: 0, alvo: .22, aberto: 0 };
    const [tx, ty] = this.tela(meio, z, 0); this.alvo("portao", { x: tx - 62, y: ty - 50, w: 124, h: 200 });
    for (const [x, vira] of [[446, 0], [714, 1]]) { const w = ++this.conta, r = this.em_pe("vaso", x + 14, z + 46, 60, { vs: [0, .3, .58, 1], us: [0, .5, 1], id: w, vira: !!vira, jeito: (u, v) => v > .55 ? [0, 0] : [5 * (1 - v), 1.5] }); this.alvo("planta", r, { id: w, petala: "rosa", x0: x, y0: 40, z0: z + 40 }); }
  }
  abrir(t = 4) { this.giro.aberto = Math.max(this.giro.aberto, t); }

  // ---------- bancos, postes, canteiros e tigela ----------
  moveis() {
    BANCOS.forEach((b, i) => { const c = b.w * .5 * .7071 * 2 * .7112, l = b.w * .5 * .7071 * 2 * .2888, [hx, hz] = b.ao === "x" ? [c, l] : [l, c]; Object.assign(b, { hx, hz }); this.alvo("banco", this.em_pe("banco", b.x + hx, b.z + hz, b.w, { quina: .7112, caixa: true, vira: b.ao === "z" }), { banco: b }); });
    POSTES.forEach(([x, z], i) => { const w = 43, r = this.em_pe("poste", x + 6, z + 6, w, { quina: .505 }); this.alvo("poste", { x: r.x - 6, y: r.y, w: w + 12, h: r.h + 6 }, { lampada: i }); });
    for (const [x, z, ao, n, w] of CANTEIROS) {
      const q = n === "canteiroA" ? .683 : .696, c = w * .7071 * q, l = w * .7071 * (1 - q), [hx, hz] = ao === "x" ? [c, l] : [l, c], id = ++this.conta;
      const r = this.em_pe(n, x + hx, z + hz, w, { quina: q, caixa: true, vira: ao === "z", id }); this.alvo("planta", r, { id, petala: n === "canteiroA" ? "rosa" : "amarela", x0: x, y0: 26, z0: z });
      // flores de verdade por cima do canteiro, para ele também ir com o vento
      const leva = n === "canteiroA" ? ["margaridas", "tulipas", "rosa", "margaridas"] : ["amarelas", "tulipas", "amarelas", "margaridas"];
      leva.forEach((m, i) => { const k = (i - 1.5) / 2 * .72, d = (i % 2 ? .22 : -.18); this.em_pe(m, x + (ao === "x" ? hx * k * 1.25 : hx * d), z + (ao === "x" ? hz * d : hz * k * 1.25), 27, { y: 15, frente: 26 + i * .2, vs: [0, .5, 1], id, jeito: (u, v) => [8 * (1 - v), 1.2 * (1 - v)] }); });
    }
    const r = this.em_pe("pote", TIGELA.x + 16, TIGELA.z + 16, TIGELA.w, {}); this.alvo("tigela", { x: r.x - 8, y: r.y - 6, w: r.w + 16, h: r.h + 14 });
  }

  // ---------- árvores, moitas e flores ----------
  plantas() {
    for (const [x, z, n, w] of ARVORES) { const id = ++this.conta, r = this.em_pe(n, x + 12, z + 12, w, { us: [0, .25, .5, .75, 1], vs: [0, .2, .4, .6, .74, 1], id, jeito: (u, v) => [15 * Math.pow(1 - v, 1.5), v > .72 ? 0 : 2.8] }); this.alvo("planta", { x: r.x + w * .06, y: r.y + r.h * .24, w: w * .88, h: r.h * .74 }, { id, petala: n === "cerejeira" ? "rosa" : n === "branca" ? "branca" : /betula|redonda/.test(n) ? "amarela" : "folha", x0: x, y0: r.h * .8, z0: z, grande: w }); }
    for (const [x, z, n, w] of MOITAS) {
      const flor = /tulipas|margaridas|amarelas|rosa$|lavanda|raminhos/.test(n) && n !== "moitaRosa", id = ++this.conta, r = this.em_pe(n, x + w * .13, z + w * .13, w, { us: [0, .5, 1], vs: [0, .35, .7, 1], id, jeito: flor ? (u, v) => [13 * (1 - v), 2 * (1 - v)] : (u, v) => [7 * (1 - v), 1.9 * (1 - v * .8)], vira: sorte() > .5 });
      this.alvo("planta", r, { id, petala: /Rosa|roseira|rosa|tulipas/.test(n) ? "rosa" : /Laranja|amarelas/.test(n) ? "amarela" : n === "margaridas" ? "branca" : "folha", x0: x, y0: r.h * .6, z0: z });
    }
  }

  // ---------- sombras: formas simples, invisíveis, só para o sol ----------
  sombras() {
    const o = new Obra(), { z, x: P } = PORTAO, c = "#fff";
    for (const x of P) o.caixa(46, 176, 46, c, x, 88, z).caixa(56, 10, 56, c, x, 172, z).cil(12, 14, 46, c, x, 200, z, 8);
    o.caixa(844, 50, 22, c, 30, 25, 872).caixa(160, 50, 22, c, 788, 25, 872).caixa(200, 8, 8, c, 580, 204, z);
    for (const [x, z2] of POSTES) o.cil(4, 7, 170, c, x, 85, z2, 8).cil(12, 9, 34, c, x, 184, z2, 8);
    for (const b of BANCOS) { const x = b.ao === "x"; o.caixa(b.hx * 1.9, 5, b.hz * 1.7, c, b.x, 30, b.z).caixa(x ? b.hx * 1.9 : 6, 34, x ? 6 : b.hz * 1.9, c, b.x - (x ? 0 : b.hx * .8), 50, b.z - (x ? b.hz * .8 : 0)); }
    for (const [x, z2, ao, n, w] of CANTEIROS) { const q = .69, a = w * .7071 * q * 2, l = w * .7071 * (1 - q) * 2; o.caixa(ao === "x" ? a : l, 22, ao === "x" ? l : a, c, x, 11, z2); }
    for (const [x, z2, n, w] of ARVORES) { const h = w * 1.28 / .8165; o.cil(w * .06, w * .09, h * .4, c, x, h * .2, z2, 8); for (const [a, b, d, e] of [[0, .62, 0, .34], [-.2, .52, .1, .24], [.2, .52, -.1, .24], [.08, .5, .2, .22], [0, .8, 0, .24]]) o.bola(w * e, c, x + a * w, h * b, z2 + d * w); }
    for (const [x, z2, n, w] of MOITAS) if (/moita|roseira|buxo/.test(n)) o.bola(w * .36, c, x, w * .28, z2); else o.bola(w * .22, c, x, w * .3, z2);
    o.cil(18, 22, 14, c, TIGELA.x, 7, TIGELA.z, 12); Trilha.sombras(o, c);
    const m = o.malha(); m.material = new T.MeshLambertMaterial({ colorWrite: false, depthWrite: false }); m.receiveShadow = false; m.renderOrder = -1; this.s.add(m);
    for (const f of this.folhas) { const q = new Obra(); q.caixa(80, 6, 3, c, f === this.folhas[0] ? 40 : -40, 16, 0).caixa(80, 6, 3, c, f === this.folhas[0] ? 40 : -40, 78, 0); for (let i = 0; i < 6; i++) q.caixa(4, 90, 3, c, (f === this.folhas[0] ? 1 : -1) * (8 + i * 13.5), 50, 0); const e = q.malha(); e.material = m.material; e.receiveShadow = false; e.renderOrder = -1; f.add(e); }
  }

  // ---------- noite: um véu azul por cima de tudo, furado pela luz de cada lampião ----------
  escuro() {
    this.lampadas = [...POSTES.map(([x, z]) => ({ x, z, h: LUZ_POSTE, r: 330, k: 1 })), ...PORTAO.x.map(x => ({ x, z: PORTAO.z + 4, h: LUZ_PILAR, r: 230, k: .8 })), ...Trilha.lampadas].map(l => ({ ...l, chao: this.tela(l.x, l.z), topo: this.tela(l.x, l.z).map((v, i) => i ? v + l.h : v), a: 0 }));
    const N = this.lampadas.length, V4 = f => this.lampadas.map(f);
    this.veu = new T.Mesh(new T.PlaneGeometry(2, 2), new T.ShaderMaterial({
      uniforms: { uNoite: { value: 0 }, uVista: { value: new T.Vector4() }, uL: { value: V4(l => new T.Vector4(...l.chao, l.topo[1], l.r)) }, uA: { value: V4(() => 0) } }, transparent: true, depthTest: false, depthWrite: false,
      blending: T.CustomBlending, blendSrc: T.DstColorFactor, blendDst: T.SrcColorFactor,
      vertexShader: `uniform vec4 uVista; varying vec2 vP; void main(){ vP=uVista.xy+position.xy*uVista.zw; gl_Position=vec4(position.xy,0.,1.); }`,
      fragmentShader: `uniform float uNoite,uA[${N}]; uniform vec4 uL[${N}]; varying vec2 vP; void main(){ vec3 c=vec3(.27,.35,.72); float s=0.,g=0.;
        for(int i=0;i<${N};i++){ vec4 l=uL[i]; vec2 d=vP-l.xy; d.y/=.577; float a=1.-smoothstep(0.,1.,length(d)/l.w); vec2 e=(vP-vec2(l.x,l.y+(l.z-l.y)*.62))/vec2(l.w*.5,(l.z-l.y)*.75); float b=1.-smoothstep(0.,1.,length(e)); s=max(s,0.)+uA[i]*max(a*(.35+.65*a),b*b*.55)*(1.-s*.6); g+=uA[i]*(1.-smoothstep(6.,24.,length(vP-l.xz))); }
        c+=vec3(.92,.62,.16)*min(1.1,s)+vec3(.7,.55,.25)*min(1.,g); gl_FragColor=vec4(mix(vec3(1.),c,uNoite)*.5,1.); }`,
    })); this.veu.frustumCulled = false; this.veu.renderOrder = 50; this.veu.visible = false; this.s.add(this.veu);
    // brilhos: halo dos lampiões, vaga-lumes e mariposas
    const M = BRILHOS; this.brilho = { p: new Float32Array(M * 12), c: new Float32Array(M * 16) }; const g = this.brilho.g = new T.BufferGeometry(), uv = [], ix = [];
    for (let i = 0; i < M; i++) { uv.push(-1, 1, 1, 1, -1, -1, 1, -1); ix.push(i * 4, i * 4 + 2, i * 4 + 1, i * 4 + 2, i * 4 + 3, i * 4 + 1); }
    g.setAttribute("position", new T.BufferAttribute(this.brilho.p, 3).setUsage(T.DynamicDrawUsage)); g.setAttribute("cor", new T.BufferAttribute(this.brilho.c, 4).setUsage(T.DynamicDrawUsage)); g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2)); g.setIndex(ix);
    this.brilho.m = new T.Mesh(g, new T.ShaderMaterial({ transparent: true, depthTest: false, depthWrite: false, blending: T.AdditiveBlending,
      vertexShader: `attribute vec4 cor; varying vec4 vC; varying vec2 vUv; void main(){ vUv=uv; vC=cor; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }`,
      fragmentShader: `varying vec4 vC; varying vec2 vUv; void main(){ float d=length(vUv), a=pow(max(0.,1.-d),2.2); gl_FragColor=vec4(vC.rgb,a*vC.a); }` }));
    this.brilho.m.frustumCulled = false; this.brilho.m.renderOrder = 51; this.brilho.m.visible = false; this.s.add(this.brilho.m);
    const cantos = [[-300, 90], [430, -160], [120, 470], [640, 320], [780, 620], [300, 780], [-60, -380], [560, 200], [-1010, -330], [-1230, -400], [-1420, -420], [-1180, -190], [-1080, -560]];
    this.vaga = Array.from({ length: 42 }, (_, i) => { const [x, z] = cantos[i % cantos.length]; return { x: x + acaso(-90, 90), z: z + acaso(-90, 90), y: acaso(18, 95), f: acaso(0, 9), v: acaso(.35, .8), r: acaso(25, 60), p: acaso(.5, 1.1) }; });
    this.mari = this.lampadas.flatMap((l, i) => [0, 1].map(k => ({ l, f: k * 3 + i, v: 2.6 + k * .9 + i * .2 })));
  }
  halo(x, y, z, r, [a, b, c], forca) {
    const n = this.nb++, { X, Y } = this, p = this.brilho.p, q = this.brilho.c; if (n >= BRILHOS) return;
    [[-1, 1], [1, 1], [-1, -1], [1, -1]].forEach(([i, j], k) => { p.set([x + (X.x * i + Y.x * j) * r, y + Y.y * j * r, z + (X.z * i + Y.z * j) * r], n * 12 + k * 3); q.set([a, b, c, forca], n * 16 + k * 4); });
  }
  // acende ou apaga tudo, um lampião de cada vez, a partir do que foi tocado
  // muda de uma vez, sem o acender aos poucos: usado quando a praça está escondida
  clarear(v) { this.querNoite = this.noite = v ? 1 : 0; this.relogio = 0; for (const l of this.lampadas) { l.espera = -1; l.a = this.querNoite; } }
  anoitecer(de = 0) {
    this.querNoite = this.querNoite ? 0 : 1; this.relogio = 0; const o = this.lampadas[de] || this.lampadas[0];
    this.lampadas.forEach(l => l.espera = (this.querNoite ? .35 : .05) + Math.hypot(l.x - o.x, l.z - o.z) / (this.querNoite ? 520 : 1300)); navigator.vibrate?.(10);
  }

  // ---------- dedo ----------
  // de cima para baixo na pilha: o que está mais perto da câmera ganha
  acertou(tx, ty) {
    const ordem = { poste: 0, tigela: 1, banco: 2, portao: 3, planta: 4 }; let m = null;
    for (const a of this.alvos) if (tx > a.x && tx < a.x + a.w && ty > a.y && ty < a.y + a.h) { const n = ordem[a.tipo] * 1e5 + a.y; if (!m || n < m.n) m = { n, a }; }
    return m && m.a;
  }
  balancar(a, forca = 1) {
    this.toques = this.toques.filter(q => q.id !== a.id).slice(-5); this.toques.push({ id: a.id, t: 0, f: forca }); if (forca < .7) return;
    const n = a.grande ? 20 : a.raso ? 5 : 8, P = { rosa: ["petala1", "petala2", "petala3", "petala4", "petala5", "petala6"], amarela: ["folha1", "folha2"], branca: ["petala5", "petala6", "folha1"], folha: ["folha1", "folha2", "folha3"] }[a.petala], w = a.grande ? a.grande * .32 : 22;
    for (let i = 0; i < n; i++) this.ipe.voar({ x: a.x0 + acaso(-w, w) + 14, y: a.y0 + acaso(-w * .4, w * .4), z: a.z0 + acaso(-w, w) + 14, n: P[Math.floor(Math.random() * P.length)] }, acaso(-50, 60), acaso(a.grande ? -10 : 40, a.grande ? 50 : 110), acaso(-50, 60));
    navigator.vibrate?.(8);
  }

  // ---------- cada quadro ----------
  passo(dt, eu, cam) {
    // toques nas plantas
    const u = this.uni.uToque.value; for (const q of this.toques) q.t += dt; this.toques = this.toques.filter(q => q.t < 2.2);
    for (let i = 0; i < 6; i++) { const q = this.toques[i]; q ? u[i].set(q.id, q.f * Math.exp(-q.t * 2.3) * Math.sin(q.t * 10.5 + .4)) : u[i].set(-1, 0); }
    // o Tiro passando roça nas flores
    if (eu && eu.anda) for (const a of this.alvos) if (a.tipo === "planta" && !a.grande && !a.raso && Math.hypot(a.x0 - eu.x, a.z0 - eu.z) < 62 && !this.toques.some(q => q.id === a.id)) this.balancar(a, .45);
    // portão: mola com o peso da folha; range e assenta
    const g = this.giro, perto = eu && Math.hypot(eu.x - 580, eu.z - PORTAO.z) < 150; g.aberto -= dt; g.alvo = g.aberto > 0 || perto ? 1.28 : .2; let mexeu = false;
    for (let n = Math.ceil(dt / .02), i = 0; i < n; i++) { const e = dt / n; g.v += ((g.alvo - g.a) * 15 - g.v * 2.7) * e; g.a += g.v * e; if (g.a > 1.45) { g.a = 1.45; g.v *= -.35; } if (g.a < .02) { g.a = .02; g.v *= -.4; } }
    const vento = Math.sin(VENTO.t * 1.1) * .018 * VENTO.em(-200), a = g.a + vento; if (Math.abs(a - (this.ultimo ?? 9)) > .012) { this.ultimo = a; mexeu = Math.abs(g.v) > .05; } this.folhas[0].rotation.y = a; this.folhas[1].rotation.y = -a;
    // noite
    this.relogio += dt; const q = this.querNoite; this.noite += Math.sign(q - this.noite) * Math.min(Math.abs(q - this.noite), dt / (q ? 2.6 : 1.9)); const n = this.noite * this.noite * (3 - 2 * this.noite); this.escuridao = n;
    this.lampadas.forEach((l, i) => { const quer = this.relogio > (l.espera ?? 0) ? q : 1 - q; l.a += (quer - l.a) * (1 - Math.exp(-dt * (quer ? 7 : 5))); const pisca = quer && l.a < .93 ? .75 + .25 * Math.sin(this.relogio * 46 + i) : 1; this.veu.material.uniforms.uA.value[i] = l.a * l.k * pisca * (.97 + .03 * Math.sin(VENTO.t * 7.3 + i * 2.1)); });
    this.veu.visible = n > .002 || this.lampadas[0].a > .01; this.brilho.m.visible = true;
    {
      const U = this.veu.material.uniforms; U.uNoite.value = n; const c = cam.position; U.uVista.value.set(c.dot(this.X) + (cam.left + cam.right) / 2, c.dot(this.Y) + (cam.top + cam.bottom) / 2, (cam.right - cam.left) / 2, (cam.top - cam.bottom) / 2);
      this.nb = 0; const t = VENTO.t, A = U.uA.value;
      this.lampadas.forEach((l, i) => { const y = l.h / this.Y.y; this.halo(l.x, y, l.z, 74, [1, .66, .28], Math.max(A[i] * .5 * (.25 + .75 * n), l.dia ? .2 + .04 * Math.sin(t * 5 + i * 2) : 0)); this.halo(l.x, y, l.z, 24, [1, .9, .6], A[i] * .6); });
      if (n > .01) for (const v of this.vaga) { const x = v.x + Math.sin(t * v.v + v.f) * v.r + Math.sin(t * v.v * 2.3 + v.f * 2) * 14, z = v.z + Math.cos(t * v.v * .8 + v.f) * v.r, y = v.y + Math.sin(t * v.v * 1.7 + v.f) * 18, b = Math.pow(Math.max(0, Math.sin(t * v.p * 1.6 + v.f * 3)), 1.6) * n; this.halo(x, y, z, 15, [.86, 1, .34], b * .75); this.halo(x, y, z, 4.5, [1, 1, .8], b); }
      for (const m of this.mari) { const l = m.l, k = A[this.lampadas.indexOf(l)] * n; if (k > .05) this.halo(l.x + Math.sin(t * m.v + m.f) * 24, l.h / this.Y.y + Math.sin(t * m.v * 1.7 + m.f) * 14, l.z + Math.cos(t * m.v * .9 + m.f) * 24, 5, [1, .95, .8], k * .8); }
      this.brilho.g.setDrawRange(0, Math.min(BRILHOS, this.nb) * 6); this.brilho.g.attributes.position.needsUpdate = this.brilho.g.attributes.cor.needsUpdate = true;
    }
    return mexeu;
  }
}
