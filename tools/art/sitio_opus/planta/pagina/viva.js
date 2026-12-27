// A arte de verdade do sítio, que entra no lugar dos blocos uma parte por vez.
// Tudo que é desenhado mora num Lote só: uma folha de recortes, uma malha, um desenho por quadro.
const PRO_LADO = new T.Vector3(1, 0, -1).normalize(), EL_ = 35.264 * PI / 180, PRA_CA = new T.Vector3(Math.cos(EL_) / Math.SQRT2, Math.sin(EL_), Math.cos(EL_) / Math.SQRT2);
const naTela = (x, y, z) => [(x - z) * Math.SQRT1_2, .8165 * y - (x + z) * .40825]; // onde um ponto do sítio cai no desenho
const noChao = (U, V) => { const m = U * Math.SQRT2, s = -V / .40825; return [(s + m) / 2, (s - m) / 2]; };
const suave = u => (u = Math.max(0, Math.min(1, u)), u * u * (3 - 2 * u)), pulo = u => { if (u >= 1) return 1; u = Math.max(0, u) - 1; return 1 + 2.7 * u * u * u + 1.7 * u * u; };

// ---------- vento: o mesmo da praça, em rajadas que atravessam o sítio ----------
const VENTO = {
  t: 0, rajadas: [], proxima: 2,
  rajada(x) { let v = 0; for (const r of this.rajadas) { const d = this.t - r.t - (x + 900) / 430; v += r.f * (d < 0 ? Math.exp(d * 3.2) : Math.exp(-d * .95)); } return v; },
  em(x, z = 0) { x = (x - z) * Math.SQRT1_2; return .34 + .2 * Math.sin(this.t * .7 - x * .006) + .14 * Math.sin(this.t * 1.7 - x * .013 + 1) + this.rajada(x); },
  passa(dt) { this.t += dt; if (this.t > this.proxima) { this.rajadas.push({ t: this.t, f: .5 + Math.random() * .5 }); this.proxima = this.t + 6 + Math.random() * 6; } this.rajadas = this.rajadas.filter(r => this.t - r.t < 9); },
};

// ---------- a folha de recortes ----------
const PRECOS = [40, 60, 80, 100, 120, 150, 180, 200], [LARG, ALT] = SITIO.tam, ALTO_ATLAS = ALT + 72, foto = src => { const im = new Image(); im.src = src; return im; };
const folhaSitio = document.createElement("canvas"); folhaSitio.width = LARG; folhaSitio.height = ALTO_ATLAS;
const textura = (im, o = {}) => Object.assign(new T.Texture(im), { flipY: false, premultiplyAlpha: true, generateMipmaps: true, minFilter: T.LinearMipmapLinearFilter, anisotropy: 4, colorSpace: T.NoColorSpace }, o);
const TEX = { atlas: textura(folhaSitio), tiro: textura(), casa: textura(), grama: textura(null, { wrapS: T.RepeatWrapping, wrapT: T.RepeatWrapping, premultiplyAlpha: false }), terra: textura(null, { wrapS: T.MirroredRepeatWrapping, wrapT: T.MirroredRepeatWrapping, premultiplyAlpha: false }) };
const pintarAtlas = im => {
  const g = folhaSitio.getContext("2d"); g.clearRect(0, 0, LARG, ALTO_ATLAS); g.drawImage(im, 0, 0); g.font = "600 52px Fredoka, sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillStyle = "#6b3d1c";
  PRECOS.forEach((p, i) => { SITIO.q["p" + p] = [i * 112, ALT, 112, 66]; g.fillText(p, i * 112 + 56, ALT + 36); }); for (const [x, y, r] of [[0, 12, 17], [-22, -6, 8.5], [-9, -19, 9], [9, -19, 9], [22, -6, 8.5]]) { g.beginPath(); g.ellipse(940 + x, ALT + 38 + y, r, r * .92, 0, 0, 7); g.fill(); } TEX.atlas.needsUpdate = true;
};
PRECOS.forEach((p, i) => SITIO.q["p" + p] = [i * 112, ALT, 112, 66]); SITIO.q.patinha = [904, ALT + 2, 72, 68];
const ARTE = Promise.all([["atlas", SITIO.atlas], ["casa", SITIO.casa], ["grama", SITIO.grama], ["terra", SITIO.terra], ["tiro", TIRO.img]].map(([n, src]) => { const im = foto(src); return im.decode().then(() => { if (n === "atlas") { pintarAtlas(im); document.fonts?.load("600 52px Fredoka", "0123456789").then(() => pintarAtlas(im), () => { }); } else { TEX[n].image = im; TEX[n].needsUpdate = true; } }); }));

// ---------- o lote ----------
const VERT = `attribute vec4 cor; attribute vec3 que; varying vec2 vUv; varying vec4 vCor; varying vec3 vQue; void main(){ vUv=uv; vCor=cor; vQue=que; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }`;
const FRAG = `uniform sampler2D uAtlas,uTiro; uniform vec2 uTam; uniform float uT; varying vec2 vUv; varying vec4 vCor; varying vec3 vQue;
void main(){ vec4 c; float q=vQue.x;
 if(q>2.5){ float a=texture2D(uAtlas,vUv,1.6).a; if(q>3.5) a=texture2D(uTiro,vUv,1.6).a; a*=vCor.a; c=vec4(vCor.rgb*a,a); } // sombra: a silhueta deitada
 else if(q>1.5){ float d=length(vUv-.5)*2.; float a=smoothstep(1.,vQue.y,d)*vCor.a; c=vec4(vCor.rgb*a,a*vQue.z); } // bolinha macia: fumaça, brilho, gota, poeira
 else if(q>.5) c=texture2D(uTiro,vUv)*vec4(vCor.rgb*vCor.a,vCor.a);
 else { vec2 p=vUv*uTam; vec2 b=vec2(sin(p.y*.11+uT*3.1+p.x*.05),cos(p.x*.10+uT*2.6+p.y*.06)*.6)*vQue.y; c=texture2D(uAtlas,(p+b)/uTam)*vec4(vCor.rgb*vCor.a,vCor.a); }
 if(c.a+c.r<.012) discard; gl_FragColor=c; }`;
class Lote {
  constructor(cena, max = 14000) {
    this.max = max; this.n = 0; this.pos = new Float32Array(max * 12); this.uv = new Float32Array(max * 8); this.cor = new Float32Array(max * 16); this.que = new Float32Array(max * 12);
    const g = new T.BufferGeometry(), id = new Uint32Array(max * 6); for (let i = 0; i < max; i++) id.set([0, 1, 2, 2, 1, 3].map(v => v + i * 4), i * 6);
    for (const [n, a, t] of [["position", this.pos, 3], ["uv", this.uv, 2], ["cor", this.cor, 4], ["que", this.que, 3]]) g.setAttribute(n, new T.BufferAttribute(a, t).setUsage(T.DynamicDrawUsage));
    g.setIndex(new T.BufferAttribute(id, 1)); this.g = g;
    this.mat = new T.ShaderMaterial({ vertexShader: VERT, fragmentShader: FRAG, uniforms: { uAtlas: { value: TEX.atlas }, uTiro: { value: TEX.tiro }, uTam: { value: new T.Vector2(LARG, ALTO_ATLAS) }, uT: { value: 0 } }, transparent: true, depthWrite: false, side: T.DoubleSide, blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor, blendSrcAlpha: T.OneFactor, blendDstAlpha: T.OneMinusSrcAlphaFactor });
    this.m = new T.Mesh(g, this.mat); this.m.frustumCulled = false; this.m.renderOrder = 5; cena.add(this.m); this.fila = []; this.ver = [-1e9, -1e9, 1e9, 1e9];
  }
  comeca(ver) { this.fila.length = 0; this.ver = ver; }
  /** Uma peça em pé, virada para quem olha. `k` = unidades por pixel do recorte; âncora no pé. */
  pe(n, x, z, o = {}) { this.fila.push({ n, x, z, o, ord: 2e5 + x + z + (o.ord || 0) }); }
  /** Uma peça deitada no chão (canteiro, sombra). `cam` 0 = piso, 1 = sombra. */
  chao(n, x, z, o = {}) { this.fila.push({ n, x, z, o, ord: (o.cam || 0) * 1e5 + x + z + (o.ord || 0), deitada: true }); }
  bola(x, y, z, r, cor, a, o = {}) { this.fila.push({ x, y, z, r, cor, a, o, ord: 2e5 + x + z + (o.ord || 0) }); }
  /** Uma peça de pé que olha para a rua (para +z): as pás do moinho giram neste plano, já no ângulo da torre. */
  plana(n, x, y, z, k, giro, o = {}) { this.fila.push({ n, x, y, z, k, giro, o, ord: 2e5 + x + z + (o.ord || 0), plana: true }); }
  v(p, x, y, z, u, v) { this.pos[p * 3] = x; this.pos[p * 3 + 1] = y; this.pos[p * 3 + 2] = z; this.uv[p * 2] = u; this.uv[p * 2 + 1] = v; }
  pinta(p, c, a, q, t, l) { this.cor[p * 4] = c[0]; this.cor[p * 4 + 1] = c[1]; this.cor[p * 4 + 2] = c[2]; this.cor[p * 4 + 3] = a; this.que[p * 3] = q; this.que[p * 3 + 1] = t; this.que[p * 3 + 2] = l; }
  ponto(p, f, du, dv, u, v) { // o que fica abaixo do pé deita no chão, na frente; o resto sobe
    const o = f.o, y0 = o.y || 0, s = Math.SQRT1_2 * du, e = (o.f || 0) * .577; let x = f.x + s + e, z = f.z - s + e, y = y0 + e + dv / .8165;
    if (f.deitada || y0 < 5 && dv < 0) { const d = -dv / .8165; x += d; z += d; y = f.deitada ? o.alt || 1.6 : 1.6; x += y; z += y; } else if (y < 1.6) { const d = 1.6 - y; x += d; z += d; y += d; }
    this.v(p, x, y, z, u, v);
  }
  fecha(t) {
    this.fila.sort((a, b) => a.ord - b.ord); this.n = 0; const [vx0, vy0, vx1, vy1] = this.ver, BR = [1, 1, 1], longe = vx1 - vx0 > 2600; // de longe, o miúdo não se vê: nem desenha
    for (const f of this.fila) {
      if (this.n > this.max - 8) break; const o = f.o;
      if (f.r) { const [U, V] = naTela(f.x, f.y, f.z), r = f.r; if (U + r < vx0 || U - r > vx1 || V + r < vy0 || V - r > vy1) continue; const p = this.n++ * 4, e = (o.f || 0) * .577; for (let i = 0; i < 4; i++) { const a = i & 1 ? 1 : -1, b = i & 2 ? -1 : 1, s = a * r * (o.sx || 1) * Math.SQRT1_2; this.v(p + i, f.x + s + e, f.y + b * r * (o.sy || 1) / .8165 + e, f.z - s + e, a * .5 + .5, b * .5 + .5); this.pinta(p + i, f.cor, f.a, 2, o.duro || 0, o.luz ? 0 : 1); } continue; }
      const q = o.q || SITIO.q[f.n]; if (!q) continue;
      if (f.plana) { const [U, V] = naTela(f.x, f.y, f.z), w = q[2] * f.k, h = q[3] * f.k, R = Math.max(w, h), co = Math.cos(f.giro), si = Math.sin(f.giro); if (U + R < vx0 || U - R > vx1 || V + R < vy0 || V - R > vy1) continue; const p = this.n++ * 4; for (let i = 0; i < 4; i++) { const d = i & 1, b = i >> 1, X = (d - .5) * w, Y = (.5 - b) * h; this.v(p + i, f.x + X * co - Y * si, f.y + X * si + Y * co, f.z, (q[0] + (d ? q[2] - .5 : .5)) / LARG, (q[1] + (b ? q[3] - .5 : .5)) / ALTO_ATLAS); this.pinta(p + i, o.cor || BR, o.a ?? 1, 0, 0, 1); } continue; }
      const [qx, qy, W0, h] = q, w = W0 * (o.ate ?? 1), tw = o.q ? TIRO.tam[0] : LARG, th = o.q ? TIRO.tam[1] : ALTO_ATLAS, k = o.k || .4, kx = k * (o.sx || 1), ky = k * (o.sy || 1), ax = (o.ax ?? .5) * W0, ay = o.ay ?? h - 4, giro = o.giro || 0, co = Math.cos(giro), si = Math.sin(giro);
      const [U, V] = naTela(f.x, o.y || 0, f.z), R = Math.max(w * Math.abs(kx), h * Math.abs(ky)) * 1.6; if (U + R < vx0 || U - R > vx1 || V + R < vy0 || V - R > vy1) continue;
      if (longe && Math.max(w * Math.abs(kx), h * Math.abs(ky)) < 22) continue; const vira = o.vira ? -1 : 1, forca = o.vento ? o.vento * VENTO.em(f.x, f.z) : 0, linhas = forca ? longe ? [0, .5, ay / h, 1] : [0, .28, .5, .75, ay / h, 1] : ay < h - 1 && ay > 0 ? [0, ay / h, 1] : [0, 1], tipo = o.sombra ? o.q ? 4 : 3 : o.q ? 1 : 0, cor = o.cor || BR, a = o.a ?? 1;
      let ant = -1;
      for (let i = 0; i < linhas.length; i++) {
        const l = linhas[i]; if (l === ant && i) continue;
        const linha = Y => { const up = (ay - Y) * ky, curva = up > 0 ? forca * Math.pow(up / (ay * ky), 1.7) * h * ky * .085 : 0; return [0, 1].map(b => { let dx = (b * w - ax) * kx * vira, dy = up; const X = dx * co - dy * si, Z = dx * si + dy * co; if (o.sombra) { const s = Math.max(0, Z); return [X * .9 + curva + s * .67, Math.min(0, Z) - s * .5]; } return [X + curva + (o.dx || 0), Z + (o.dy || 0)]; }); };
        const Y = l * h, pts = linha(Y), cose = !o.sombra && Y === ay && l < 1 ? 1.2 : 0, cima = cose ? linha(Y - cose) : pts; // a parte deitada começa um tiquinho antes: sem risco na emenda
        const u0 = (qx + .5) / tw, u1 = (qx + w - .5) / tw, vv = (qy + (l ? l < 1 ? Y : h - .5 : .5)) / th;
        if (i) { const p = this.n * 4 + 2; for (const b of [0, 1]) { this.ponto(p + b, f, pts[b][0], pts[b][1], b ? u1 : u0, vv); this.pinta(p + b, cor, a, tipo, o.treme || 0, 1); } this.n++; }
        if (i < linhas.length - 1) { const p = this.n * 4; for (const b of [0, 1]) { this.ponto(p + b, f, cima[b][0], cima[b][1], b ? u1 : u0, vv - cose / th); this.pinta(p + b, cor, a, tipo, o.treme || 0, 1); } }
        ant = l;
      }
    }
    const g = this.g; g.setDrawRange(0, this.n * 6); for (const n in g.attributes) { const at = g.attributes[n]; at.clearUpdateRanges(); at.addUpdateRange(0, this.n * 4 * at.itemSize); at.needsUpdate = true; } this.mat.uniforms.uT.value = t;
  }
}
const ESCURO = [.29, .15, .13];
/** Peça em pé com a sombra dela deitada no chão. */
function posta(l, n, x, z, o = {}) { l.chao(n, x, z, { ...o, cam: 1, sombra: true, cor: ESCURO, a: (o.sa ?? .3) * (o.a ?? 1), treme: 0, dx: 0, dy: 0, f: 0, y: 0, ord: 0 }); l.pe(n, x, z, o); }

// ---------- chão: a grama da praça, com vento, e a terra batida por cima da cor de cada lugar ----------
function chaoVivo(mat) {
  mat.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, { uGrama: { value: TEX.grama }, uTerra: { value: TEX.terra }, uVento: chaoVivo.vento });
    sh.vertexShader = sh.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vLugar;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvLugar=(modelMatrix*vec4(position,1.)).xyz;");
    sh.fragmentShader = sh.fragmentShader.replace("#include <common>", "#include <common>\nvarying vec3 vLugar; uniform sampler2D uGrama,uTerra; uniform vec4 uVento;").replace("#include <map_fragment>", `
      vec3 pinta=texture2D(map,vMapUv).rgb; vec3 crua=pow(pinta,vec3(.4545)); float seco=smoothstep(.055,.12,crua.r-crua.g);
      vec2 p=vLugar.xz, g=vec2((p.x-p.y)*.7071,-(p.x+p.y)*.4082);
      float onda=.5+.5*sin(uVento.x*1.3-g.x*.011+sin(g.y*.017)*1.3), rj=uVento.y*exp(-pow((g.x-uVento.z)/260.,2.));
      vec2 b=vec2((onda-.5)*2.6+rj*4.*sin(uVento.x*7.-g.x*.05),0.);
      vec3 ga=texture2D(uGrama,(g+b)/310.).rgb, gb=texture2D(uGrama,(vec2(-g.x,g.y)-b)/257.+.37).rgb; float mz=texture2D(uGrama,p/1900.).g; vec3 gr=mix(ga,gb,smoothstep(.45,.62,mz));
      float cz=dot(gr,vec3(.3,.59,.11)); gr=mix(vec3(cz),gr,.80)*mix(vec3(.66,1.04,.62),vec3(.92,1.10,.76),smoothstep(.3,.7,texture2D(uGrama,p/1270.+.2).g));
      gr*=1.+rj*.16*max(0.,sin(uVento.x*5.-g.x*.03)); gr*=mix(vec3(1.),crua/vec3(.772,.729,.384),.55);
      vec3 te=crua*mix(vec3(1.),texture2D(uTerra,g/330.).rgb/vec3(.701,.421,.184),.62);
      float borda=seco+(texture2D(uGrama,g/170.).g-.62)*1.5*seco*(1.-seco)*2.; diffuseColor.rgb=pow(mix(gr,te,clamp(borda,0.,1.)),vec3(2.2))*uVento.w;`);
  };
  return mat;
}
chaoVivo.vento = { value: new T.Vector4(0, 0, 0, .8) };

// ---------- verde: as árvores e as moitas dos blocos viram desenho, e balançam ----------
const VERDE = [], noMundo = g => { for (; g; g = g.parent) if (g.isScene) return true; return false; };
const COPA = { [COR.folha]: "arv1", [COR.folha2]: "arv2", [COR.folha3]: "arv3" };
arvore = function (g, x, z, k = 1, cor = COR.folha, fruta) { VERDE.push({ g, x, z, k: .66 * k, n: COPA[cor] || "arv3", tom: COPA[cor] ? null : new T.Color(cor), fruta: fruta && new T.Color(fruta), f: sorte() * 9 }); return () => { }; };
const flor3 = { [COR.rosa]: "moi1", [COR.am]: "moi2", [COR.lil]: "moi3" };
moita = function (o, x, z, k, cor) { (o.verdes ||= []).push({ x, z, k: .33 * k, n: flor3[cor] || "moi2", f: sorte() * 9 }); };
/** Bloco que virou desenho: entra na mesma lista das árvores e segue a fase da peça a que pertence. */
const desenho = (o, n, x, z, e = {}) => { const v = { x, z, n, k: .4, f: sorte() * 9, parado: true, ...e }; (o.verdes ||= []).push(v); return v; };
cerca = function (o, x0, z0, x1, z1, cor) { // módulos de um mourão e as travessas até o próximo; no outro eixo, espelhados
  const deX = Math.abs(x1 - x0) > Math.abs(z1 - z0), L = deX ? Math.abs(x1 - x0) : Math.abs(z1 - z0), n = Math.max(1, Math.round(L / 49)), k = L / n / 158 * Math.SQRT1_2 * 1.0, x = Math.min(x0, x1), z = Math.min(z0, z1), c = cor === COR.mad ? [.84, .62, .42] : null;
  for (let i = 0; i <= n; i++) desenho(o, i < n ? "cerca" : "cerca_fim", x + (deX ? L * i / n : 0), z + (deX ? 0 : L * i / n), { k, vira: !deX, ax: i < n ? 38 / 158 : 39 / 73, ay: i < n ? 252 : 254, cor: c, sa: .2 });
};
const malha0 = Obra.prototype.malha; Obra.prototype.malha = function (s) { let m; try { m = malha0.call(this, s); } catch (e) { m = new T.Group(); } for (const v of this.verdes || []) VERDE.push(Object.assign(v, { g: m })); return m; };

// ---------- matinho: capim e florzinhas onde é grama ----------
const SEM_MATO = [[4, 4, 545, 545], [625, 4, 526, 526], [4, 625, 526, 526], [625, 625, 526, 526], [-1020, -600, 285, 215], [-1055, -248, 190, 180], [-815, -322, 140, 90], [570, -965, 170, 170], [715, 1190, 170, 170]]; // onde tem piso ou brinquedo
let NA_ILHA = () => true; // o chão troca pelo contorno de verdade
const MATINHOS = [], TIPOS = ["capim1", "capim2", "trevo", "capim1", "margarida", "capim2", "violeta", "trigo1", "papoula", "trevo", "trigo2"].filter(n => SITIO.q[n]);
function semearMato(tela, k) { // olha a pintura do chão em tamanho pequeno e só nasce onde tem grama
  const L = 560, c = document.createElement("canvas"); c.width = c.height = L; const g = c.getContext("2d", { willReadFrequently: true }); g.drawImage(tela, 0, 0, L, L); const d = g.getImageData(0, 0, L, L).data, e = L / LADO.t; MATINHOS.length = 0; let s = 7; const sor = () => (s = s * 16807 % 2147483647) / 2147483647;
  const grama = (x, z) => { const i = (((z - LADO.z0) * e | 0) * L + ((x - LADO.x0) * e | 0)) * 4; return d[i] - d[i + 1] < 16; };
  for (let i = 0; i < 1800 && MATINHOS.length < 500; i++) { const perto = i < 760, x = perto ? -1120 + sor() * 2260 : -2560 + sor() * 4500, z = perto ? -1080 + sor() * 2100 : -2560 + sor() * 4460, q = 34; if (!SEM_MATO.some(([a, b, w, d]) => x > a && x < a + w && z > b && z < b + d) && grama(x, z) && grama(x + q, z) && grama(x - q, z) && grama(x, z + q) && grama(x, z - q) && Math.abs(z - RIO_Z(x)) > 170 && NA_ILHA(x + 46, z + 46) && NA_ILHA(x - 46, z - 46) && NA_ILHA(x + 46, z - 46) && NA_ILHA(x - 46, z + 46)) MATINHOS.push({ x, z, n: TIPOS[sor() * TIPOS.length | 0], k: .2 + sor() * .1, vira: sor() < .5 }); }
}
const RIO_Z = x => { let m = 1e9, v = 0; for (const p of LEITO) { const d = Math.abs(p.x - x); if (d < m) { m = d; v = p.z; } } return v; };
function lanterna(l, v) { // pendurada no gancho: balança no vento e ilumina em volta
  const t = VENTO.t + v.f, w = VENTO.em(v.X, v.Z), k = v.k, dx = 53 * k, dy = 255 * k, giro = (.05 + .12 * w) * Math.sin(t * 1.9), p = .82 + .1 * Math.sin(t * 3.1) + .08 * Math.sin(t * 7.3);
  l.pe("lanterna", v.X, v.Z, { k, ay: 6, dx, dy, giro, ord: 1, f: 2 });
  const [ux, uz] = noChao(dx, 0); l.bola(v.X + ux - 4, 188 * k / .8165, v.Z + uz - 4, 66, [1, .72, .30], .34 * p, { luz: 1, f: 12, ord: 6 }); l.bola(v.X + ux, 4, v.Z + uz, 92, [1, .70, .30], .17 * p, { sy: .56, luz: 1, f: 92, ord: -1e5 });
}
function porVerde(l) {
  for (let i = VERDE.length; i--;) if (VERDE[i].visto && !noMundo(VERDE[i].g)) VERDE.splice(i, 1);
  for (const v of VERDE) {
    if (!noMundo(v.g)) continue; v.visto = 1; if (v.X === undefined) { const p = new T.Vector3(v.x, 0, v.z); v.g.updateWorldMatrix(true, false); const e = v.g.getWorldScale(new T.Vector3()).x; if (e < .99) { if (e > .1) posta(l, v.n, v.g.getWorldPosition(p).x + v.x * e, p.z + v.z * e, { k: v.k * e, vira: v.vira, ax: v.ax, ay: v.ay, cor: v.cor || undefined }); continue; } p.applyMatrix4(v.g.matrixWorld); v.X = p.x; v.Z = p.z; v.cor = v.tom ? [.55 + v.tom.r * .5, .55 + v.tom.g * .5, .55 + v.tom.b * .5] : null; }
    if (v.parado) { const o = { k: v.k, vira: v.vira, ax: v.ax, ay: v.ay, cor: v.cor || undefined, sa: v.sa, ord: v.ord, vento: v.vento, giro: v.giro, sx: v.sx, sy: v.sy, treme: v.treme }; posta(l, v.n, v.X, v.Z, o); if (v.n === "lampiao") lanterna(l, v); continue; }
    const grande = v.n[0] === "a"; posta(l, v.n, v.X, v.Z, { k: v.k, vento: grande ? .55 : .5, treme: grande ? 1.5 + VENTO.em(v.X, v.Z) : .8, cor: v.cor, sa: .34, ay: SITIO.q[v.n][3] - (grande ? 14 : 8) });
    if (v.fruta) for (let i = 0; i < 6; i++) { const a = i * 2.4 + v.f, w = VENTO.em(v.X, v.Z); l.bola(v.X, 330 * v.k * (.5 + .13 * Math.sin(i * 1.9)), v.Z, 13 * v.k, [v.fruta.r ** .45, v.fruta.g ** .45, v.fruta.b ** .45], 1, { duro: .8, f: 30 + 0 * w, ord: 4 }); }
  }
  for (const m of MATINHOS) l.pe(m.n, m.x, m.z, { k: m.k, vira: m.vira, vento: 1.5, ay: SITIO.q[m.n][3] - 6 });
}
