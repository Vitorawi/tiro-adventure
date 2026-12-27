// Etapa 1 da praça: o ipê e o chão, já em arte. O resto continua em blocos.
// O que se mexe aqui: copa, cachos, pétalas (no ar e no chão), matinhos, brilho do vento na grama
// e a sombra da copa na pedra, que é calculada pelo mesmo vento que balança a árvore.
const SOL_IPE = new T.Vector3(-1800, 1380, -395).normalize();
const ONDE_IPE = new T.Vector3(-392, 0, -86), LADO_IPE = 500, PE_IPE = [.52, .80];

const acaso = (a, b) => a + Math.random() * (b - a);
const suave = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

// ---------- vento: uma brisa que nunca para e rajadas que atravessam a tela ----------
const VENTO = {
  t: 0, rajadas: [], proxima: 1.4,
  soprar(f) { this.rajadas.push({ t: this.t, f }); if (this.rajadas.length > 3) this.rajadas.shift(); },
  rajada(x) {
    let v = 0;
    for (const r of this.rajadas) { const d = (this.t - r.t) - (x + 700) / 430; v += r.f * (d < 0 ? Math.exp(d * 3.2) : Math.exp(-d * .95)); }
    return v;
  },
  em(x) { return .34 + .2 * Math.sin(this.t * .7 - x * .006) + .14 * Math.sin(this.t * 1.7 - x * .013 + 1) + this.rajada(x); },
};

// ---------- sombra da copa: o chão pergunta à própria árvore, vista do lado do sol ----------
const LUZ = {
  uSombra: { value: null }, uParada: { value: null }, uChao: { value: null },
  uCopa: { value: null }, uT: { value: 0 }, uTombo: { value: 0 }, uSacode: { value: 0 },
  uPe: { value: ONDE_IPE }, uSol: { value: SOL_IPE },
  uLado: { value: new T.Vector3().crossVectors(new T.Vector3(0, 1, 0), SOL_IPE).normalize() }, uAlto: { value: new T.Vector3() },
  uRaj: { value: [new T.Vector2(-9999, 0), new T.Vector2(-9999, 0), new T.Vector2(-9999, 0)] },
};
LUZ.uAlto.value.crossVectors(SOL_IPE, LUZ.uLado.value).normalize();
// o pedaço do mundo guardado em papel (leve.js)
const MUNDO = { x: -1500, z: -1480, lado: 2900 };
const GLSL_LUZ = `
uniform sampler2D uCopa,uSombra,uParada,uChao; uniform float uT,uTombo,uSacode; uniform vec3 uPe,uSol,uLado,uAlto; uniform vec2 uRaj[3];
float azar(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float nuvenzinha(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(azar(i),azar(i+vec2(1,0)),f.x),mix(azar(i+vec2(0,1)),azar(i+vec2(1,1)),f.x),f.y); }
float copaEm(vec2 q,float lod){
  float h=q.y/.8; if(h<-40.||h>${LADO_IPE}.0||abs(q.x)>${(LADO_IPE * .6).toFixed(1)}) return 0.;
  float alto=clamp(h/420.,0.,1.); q.x-=uTombo*pow(alto,1.6);
  q+=vec2(sin(uT*1.3+q.y*.03+q.x*.02),cos(uT*1.1+q.x*.03))*(2.+uTombo*.12+uSacode*4.)*smoothstep(90.,230.,h);
  vec2 uv=vec2(q.x/${LADO_IPE}.0+${PE_IPE[0]},1.-${PE_IPE[1].toFixed(2)}+q.y/.8/${LADO_IPE}.0);
  if(uv.x<.004||uv.x>.996||uv.y>.996) return 0.;
  return textureLod(uCopa,uv,lod).a;
}
// o sol passa entre as folhas em bolinhas redondas
float furos(vec2 p,float tam){
  p/=tam; vec2 i=floor(p),c=fract(p); float m=0.;
  for(int y=-1;y<2;y++)for(int x=-1;x<2;x++){ vec2 g=vec2(x,y),k=i+g; float a=azar(k+3.7),b=azar(k+17.3);
    vec2 o=g+vec2(a,b)*.8+.1+vec2(sin(uT*(.7+a)+b*6.),cos(uT*(.6+b)+a*6.))*(.07+.004*uTombo+uSacode*.15)-c;
    float r=mix(.16,.54,azar(k+5.1)); m=max(m,smoothstep(r,r*.45,length(o))*mix(.35,1.,a)); }
  return m;
}
float sombraIpeConta(vec3 p){
  vec3 d=p-uPe; if(dot(d.xz,uSol.xz)>60.) return 0.;
  vec2 q=vec2(dot(d,uLado),dot(d,uAlto)); float s=0.;
  if(abs(q.x)<${(LADO_IPE * .62).toFixed(1)}&&q.y<${(LADO_IPE * .84).toFixed(1)}){
    float h=q.y/.8, perto=smoothstep(30.,190.,h);
    s=copaEm(q,mix(2.6,5.4,perto))*.55+copaEm(q,mix(2.2,4.3,perto))*.45;
    s=smoothstep(.10,.80,s);
    float f=max(furos(p.xz,40.),furos(p.zx+31.,23.)*.8);
    s*=1.-f*.90*smoothstep(95.,170.,h);
  }
  float pe=1.-smoothstep(.25,1.,length(d.xz/vec2(150.,135.)));
  return max(s,pe*.8);
}
// a mesma sombra, já feita em leve.js: aqui é só ler
float sombraIpe(vec3 p){
  vec3 d=p-uPe; if(dot(d.xz,uSol.xz)>60.) return 0.; vec2 q=(vec2(dot(d,uLado),dot(d,uAlto))-vec2(-310.,-44.))/vec2(620.,464.);
  return q.x<0.||q.y<0.||q.x>1.||q.y>1.?0.:textureLod(uSombra,q,0.).r;
}
vec2 noPapel(vec2 p){ return vec2(p.x-(${MUNDO.x}.),${MUNDO.z + MUNDO.lado}.-p.y)/${MUNDO.lado}.; }
float sombraParada(vec3 p){ vec2 q=noPapel(p.xz-uSol.xz*p.y/uSol.y); return q.x<0.||q.y<0.||q.x>1.||q.y>1.?0.:textureLod(uParada,q,0.).r; }
vec4 manchas(vec2 p){ vec2 q=noPapel(p); return textureLod(uChao,vec2(q.x,1.-q.y),0.); }
float rajadaEm(float x){ float v=0.; for(int i=0;i<3;i++){ float d=uRaj[i].x-(x+700.)/430.; v+=uRaj[i].y*(d<0.?exp(d*3.2):exp(-d*.95)); } return v; }
`;
// Liga a sombra da copa num material comum do three. "pintar" troca a cor de base.
// a margem do rio pintado, em unidades da tela [x, y]: a grama, a rua e os matinhos param nela
const MARGEM = [[560, 1130], [613, 1100], [750, 1048], [813, 995], [876, 943], [918, 885], [940, 848], [940, 785], [958, 722], [952, 628], [950, 533], [936, 470], [934, 418], [946, 344], [964, 239], [975, 176], [994, 50], [960, -20], [900, -60], [900, -150], [890, -205], [862, -260], [880, -315], [905, -365], [895, -430], [835, -500], [770, -560], [718, -625], [668, -690], [610, -760], [560, -825], [490, -880], [380, -915], [250, -930]];
// distância até a margem: positiva do lado da praça
function margem(X, Y) {
  let d = 1e9, dentro = false; const n = MARGEM.length;
  for (let i = 1; i < n; i++) { const [ax, ay] = MARGEM[i - 1], [bx, by] = MARGEM[i], vx = bx - ax, vy = by - ay, k = Math.max(0, Math.min(1, ((X - ax) * vx + (Y - ay) * vy) / (vx * vx + vy * vy))); d = Math.min(d, Math.hypot(X - ax - vx * k, Y - ay - vy * k)); if (ay > Y !== by > Y && X < ax + (Y - ay) / vy * vx) dentro = !dentro; }
  return dentro || Y > MARGEM[0][1] ? d : -d;
}
const naMargem = (x, z) => margem((x - z) * .7071, -(x + z) * .4082);
// a mesma conta numa textura pequena, para os desenhos do chão: x de 240 a 1140, y de -960 a 1140, um ponto a cada 6
const MAPA_MARGEM = (() => { const w = 150, h = 350, a = new Uint8Array(w * h * 4); for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) a.fill(Math.max(0, Math.min(255, 128 + margem(243 + i * 6, -957 + j * 6) / 2)), (j * w + i) * 4, (j * w + i) * 4 + 4); const t = new T.DataTexture(a, w, h); t.minFilter = t.magFilter = T.LinearFilter; t.needsUpdate = true; return t; })();
const GLSL_MARGEM = "vec2 pMargem=vec2((vMundo.x-vMundo.z)*.7071,-(vMundo.x+vMundo.z)*.4082); float margem=(texture2D(mMargem,clamp((pMargem-vec2(240.,-960.))/vec2(900.,2100.),0.,1.)).r*255.-128.)*2.;";
// de pé: blocos, que ainda recebem sombra um do outro; o chão lê a sombra pronta
function comSombra(m, pintar = "", unis = {}, emPe = false) {
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, LUZ, unis);
    sh.vertexShader = sh.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vMundo;")
      .replace("#include <project_vertex>", "#include <project_vertex>\nvMundo=(modelMatrix*vec4(transformed,1.)).xyz;");
    sh.fragmentShader = sh.fragmentShader.replace("#include <common>", "#include <common>\nvarying vec3 vMundo;\n" + Object.keys(unis).map(n => `uniform sampler2D ${n};`).join("") + GLSL_LUZ)
      .replace("#include <map_fragment>", "#include <map_fragment>\n" + pintar)
      .replace("#include <lights_fragment_begin>", "float solIpe=1.-sombraIpe(vMundo)*.92, solChao=" + (emPe ? "1." : "1.-sombraParada(vMundo)") + ";\n" + T.ShaderChunk.lights_fragment_begin.replace(/RE_Direct\( directLight/g, "directLight.color*=solIpe*solChao; RE_Direct( directLight"))
      // na sombra o ar também esfria um pouco, e as bolinhas de sol ficam mais douradas
      .replace("#include <opaque_fragment>", "outgoingLight*=mix(vec3(1.),vec3(.70,.60,.80),1.-solIpe);\n#include <opaque_fragment>");
  };
  m.customProgramCacheKey = () => pintar + Object.keys(unis) + emPe;
  return m;
}
// As luzes da maquete são bem laranja; a arte já vem pintada, então aqui se compensa.
const COR_ARTE = new T.Color().setRGB(1.0, 1.24, 1.72, T.LinearSRGBColorSpace);
const arteNoChao = (o = {}) => new T.MeshLambertMaterial({ color: COR_ARTE, ...o });

// ---------- texturas ----------
const ARTE = {}, ESPERA = [];
for (const [n, cor] of [["ipe", 0], ["atlas", 0], ["piso", 1], ["pedra", 1], ["grama", 1]]) {
  const t = ARTE[n] = new T.Texture(); t.generateMipmaps = true; t.minFilter = T.LinearMipmapLinearFilter; t.anisotropy = 4; if (cor) t.colorSpace = T.SRGBColorSpace;
  if (n === "pedra" || n === "grama") t.wrapS = t.wrapT = T.RepeatWrapping;
  const im = new Image(); im.src = IPE[n]; ESPERA.push(im.decode().then(() => { t.image = im; t.needsUpdate = true; }));
}
LUZ.uCopa.value = ARTE.ipe;

// ---------- chão ----------
// A grama é lida "de pé" na tela (esticada pelo ângulo), para as folhinhas parecerem levantadas.
const matGrama = (fim = "") => comSombra(arteNoChao(), `
  vec2 g=vec2((vMundo.x-vMundo.z)*.7071,-(vMundo.x+vMundo.z)*.4082);
  float rj=rajadaEm(g.x), onda=sin(uT*1.6-g.x*.021+g.y*.017)*.5+.5;
  vec2 b=vec2((onda-.5)*2.2+rj*3.4*sin(uT*5.+g.x*.05+g.y*.09),0.);
  vec3 ga=texture2D(uGrama,(g+b)/310.).rgb, gb=texture2D(uGrama,(vec2(-g.x,g.y)-b)/257.+.37).rgb;
  vec4 mancha=manchas(vMundo.xz);
  vec3 gr=mix(ga,gb,mancha.g);
  gr=mix(vec3(dot(gr,vec3(.3,.6,.1))),gr,.86); gr*=mix(vec3(.67,1.07,.62),vec3(.90,1.12,.78),mancha.b);
  gr*=1.+(.05*onda+.22*min(rj,1.)*(.4+.6*onda));
  diffuseColor.rgb*=gr; ${fim}`, { uGrama: { value: ARTE.grama } });

const RAIO_PISO = 388;
function disco2(raio, corte, x, z, y, giro = 0) { // recorte redondo do desenho do piso
  const g = new T.CircleGeometry(raio, 96), p = g.attributes.position, uv = g.attributes.uv, c = Math.cos(giro), s = Math.sin(giro);
  for (let i = 0; i < p.count; i++) { const a = p.getX(i) / raio * corte / 2, b = p.getY(i) / raio * corte / 2; uv.setXY(i, .5 + a * c - b * s, .5 + a * s + b * c); }
  const m = new T.Mesh(g, disco2.mat ||= comSombra(arteNoChao({ map: ARTE.piso }))); m.rotation.x = -Math.PI / 2; m.position.set(x, y, z); return m;
}
// Caminho: fileiras de lajes que acompanham a curva, sobre um filete de terra.
const CAMINHOS = [];
function caminho(pontos, largura) {
  const v = pontos, c = new T.CurvePath(), V = a => new T.Vector3(a[0], 0, a[1]), meio = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]; let de = v[0];
  for (let i = 1; i < v.length - 1; i++) { const m = i === v.length - 2 ? v[i + 1] : meio(v[i], v[i + 1]); c.add(new T.QuadraticBezierCurve3(V(de), V(v[i]), V(m))); de = m; }
  if (v.length === 2) c.add(new T.LineCurve3(V(v[0]), V(v[1])));
  const L = c.getLength(), n = Math.ceil(L / 14), pts = [], nor = [];
  for (let i = 0; i <= n; i++) { const p = c.getPointAt(i / n), t = c.getTangentAt(i / n); pts.push(p); nor.push([-t.z, t.x]); CAMINHOS.push([p.x, p.z, largura / 2]); }
  const tira = (d0, d1, y, u0, vira) => {
    const pos = [], uv = [], nn = [], ix = [];
    for (let i = 0; i <= n; i++) for (const [d, w] of [[d0, vira], [d1, 1 - vira]]) { pos.push(pts[i].x + nor[i][0] * d, y, pts[i].z + nor[i][1] * d); uv.push(u0 + i / n * L / 1780, w); nn.push(0, 1, 0); }
    for (let i = 0; i < n; i++) { const a = i * 2; ix.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(pos, 3)); g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2)); g.setAttribute("normal", new T.Float32BufferAttribute(nn, 3)); g.setIndex(ix); return g;
  };
  const g = new T.Group(), fil = Math.round(largura / 56), w = largura / fil, y = 1.05 - CAMINHOS.k * .06; CAMINHOS.k++;
  caminho.terra ||= comSombra(arteNoChao({ color: new T.Color("#8a7a3c").multiply(COR_ARTE), side: T.DoubleSide }));
  caminho.pedra ||= comSombra(arteNoChao({ map: ARTE.pedra, side: T.DoubleSide }));
  const por = (geo, mat) => { g.add(new T.Mesh(geo, mat)); };
  por(tira(-largura / 2 - 5, largura / 2 + 5, y - .3, 0, 0), caminho.terra);
  for (let f = 0; f < fil; f++) por(tira(-largura / 2 + f * w + .6, -largura / 2 + (f + 1) * w - .6, y, .137 * (f * 3 + CAMINHOS.k), f % 2), caminho.pedra);
  return g;
}
CAMINHOS.k = 0;

function chaoDeArte(s) {
  TRECHOS.slice(0, -1).forEach((t, n) => {
    const p = t.map(k => NOS[k]); if (!n) p.push([580, 850], [580, 921]);
    s.add(caminho(p, n === 0 ? 168 : n === 1 ? 88 : 100));
  });
  // medalhões onde os caminhos se encontram ou acabam
  for (const [no, raio] of [["c1", 92], ["grama", 58], ["pet", 74], ["piq", 70], ["l1", 60], ["l2", 60], ["trilha", 66], ["mirante", 70]]) s.add(disco2(raio, .567, ...NOS[no], 1.1, .3)), CAMINHOS.push([...NOS[no], raio]);
  s.add(disco2(RAIO_PISO, .992, 0, 0, 1.3, .1));
}

// ---------- lote de plaquinhas: muitos desenhos soltos numa malha só ----------
class Lote {
  constructor(max, ordem, arte = Lote.ipe ||= { tex: ARTE.atlas, q: IPE.q, tam: IPE.tam }) {
    this.n = 0; this.arte = arte; const g = this.g = new T.BufferGeometry(), ix = new Uint16Array(max * 6);
    this.p = new Float32Array(max * 12); this.u = new Float32Array(max * 8); this.c = new Float32Array(max * 16);
    for (let i = 0; i < max; i++) ix.set([0, 2, 1, 2, 3, 1].map(k => i * 4 + k), i * 6);
    g.setAttribute("position", new T.BufferAttribute(this.p, 3).setUsage(T.DynamicDrawUsage)); g.setAttribute("uv", new T.BufferAttribute(this.u, 2).setUsage(T.DynamicDrawUsage));
    g.setAttribute("cor", new T.BufferAttribute(this.c, 4).setUsage(T.DynamicDrawUsage)); g.setIndex(new T.BufferAttribute(ix, 1));
    this.m = new T.Mesh(g, arte.mat ||= new T.ShaderMaterial({
      uniforms: { ...LUZ, tex: { value: arte.tex } }, transparent: true, depthWrite: false, side: T.DoubleSide,
      vertexShader: `attribute vec4 cor; varying vec2 vUv; varying vec4 vC; varying vec3 vM; void main(){ vUv=uv; vC=cor; vM=position; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }`,
      // cor.r > 1 marca o que fica no chão e recebe a sombra da copa
      fragmentShader: `uniform sampler2D tex; varying vec2 vUv; varying vec4 vC; varying vec3 vM; ${GLSL_LUZ}
        void main(){ vec4 t=texture2D(tex,vUv); vec3 k=vC.rgb; float s=0.; if(k.r>1.5){ k.r-=2.; s=sombraIpe(vM); } gl_FragColor=vec4(t.rgb*k*mix(vec3(1.),vec3(.80,.68,.74),s),t.a*vC.a); if(gl_FragColor.a<.01) discard; }`,
    })); this.m.frustumCulled = false; this.m.renderOrder = ordem;
  }
  zerar() { this.n = 0; }
  // quatro cantos: cima-esq, cima-dir, baixo-esq, baixo-dir
  canto(i, x, y, z) { const k = (this.n * 4 + i) * 3; this.p[k] = x; this.p[k + 1] = y; this.p[k + 2] = z; }
  fecha(nome, r, g, b, a, chao, vira) {
    const q = this.arte.q[nome], [w, h] = this.arte.tam, k = this.n * 8, x0 = q[0] / w, x1 = (q[0] + q[2]) / w, y0 = 1 - q[1] / h, y1 = 1 - (q[1] + q[3]) / h, e = vira ? x1 : x0, d = vira ? x0 : x1;
    this.u.set([e, y0, d, y0, e, y1, d, y1], k); for (let i = 0; i < 4; i++) this.c.set([r + (chao ? 2 : 0), g, b, a], this.n * 16 + i * 4); this.n++;
  }
  // virada para a câmera; (ax, ay) é o ponto do desenho que fica preso; "tomba" empurra o alto de lado
  plaquinha(x, y, z, nome, w, giro = 0, ax = .5, ay = 1, tomba = 0, luz = 1, a = 1, chao = false, achata = 1, vira = false) {
    const q = this.arte.q[nome], h = w * q[3] / q[2], c = Math.cos(giro), s = Math.sin(giro), X = Lote.X, Y = Lote.Y;
    for (let i = 0; i < 4; i++) {
      const u = i % 2, v = i >> 1; let dx = (u - ax) * w * achata + (v ? 0 : tomba), dy = (ay - v) * h; const ex = dx * c - dy * s, ey = dx * s + dy * c;
      this.canto(i, x + X.x * ex + Y.x * ey, y + X.y * ex + Y.y * ey, z + X.z * ex + Y.z * ey);
    }
    this.fecha(nome, luz, luz, luz, a, chao, vira);
  }
  deitada(x, y, z, nome, w, giro, luz = 1, a = 1, preta = false) {
    const q = this.arte.q[nome], h = w * q[3] / q[2], c = Math.cos(giro), s = Math.sin(giro);
    for (let i = 0; i < 4; i++) { const dx = (i % 2 - .5) * w, dz = ((i >> 1) - .5) * h; this.canto(i, x + dx * c - dz * s, y, z + dx * s + dz * c); }
    preta ? this.fecha(nome, .28, .12, .10, a, false) : this.fecha(nome, luz, luz, luz, a, true);
  }
  mandar() { const g = this.g; g.setDrawRange(0, this.n * 6); for (const a of ["position", "uv", "cor"]) g.attributes[a].needsUpdate = true; }
}

// ---------- o ipê ----------
const PETALAS = ["petala1", "petala2", "petala3", "petala4", "petala5", "petala6"], FLORES = ["flor1", "flor2", "flor4"], FOLHAS = ["folha1", "folha2", "folha3"];
// cachos soltos por cima da copa: lugar no desenho (0 a 1), peça e tamanho
const CACHOS = [[.17, .20, 2, 66], [.31, .115, 1, 58], [.47, .045, 2, 70], [.63, .075, 1, 58], [.75, .12, 2, 66], [.88, .235, 1, 56], [.93, .36, 2, 60], [.80, .335, 1, 56], [.645, .245, 2, 70], [.475, .20, 1, 60],
  [.345, .26, 2, 66], [.215, .335, 1, 54], [.075, .30, 2, 58], [.50, .335, 2, 62], [.70, .40, 1, 58], [.585, .46, 4, 44], [.095, .475, 4, 46], [.205, .485, 4, 44], [.33, .425, 4, 42], [.735, .505, 4, 46], [.875, .555, 4, 46],
  [.955, .47, 4, 42], [.05, .40, 3, 44], [.27, .52, 3, 38], [.80, .585, 3, 40], [.40, .12, 3, 46], [.56, .13, 3, 46], [.86, .455, 3, 46], [.14, .395, 3, 44], [.60, .365, 3, 44]];

class Ipe {
  constructor(s, X, Y, DIR) {
    this.X = X; this.Y = Y; this.D = DIR; Lote.X = X; Lote.Y = Y; this.sacode = 0; this.pe = [ONDE_IPE.dot(X), ONDE_IPE.dot(Y)];
    const NX = 26, NY = 30, L = LADO_IPE, g = this.g = new T.PlaneGeometry(1, 1, NX, NY), uv = g.attributes.uv; this.br = new Float32Array(uv.count);
    this.pts = []; for (let i = 0; i < uv.count; i++) this.pts.push([(uv.getX(i) - PE_IPE[0]) * L, (uv.getY(i) - 1 + PE_IPE[1]) * L]);
    g.setAttribute("br", new T.BufferAttribute(this.br, 1).setUsage(T.DynamicDrawUsage)); g.attributes.position.setUsage(T.DynamicDrawUsage);
    this.m = new T.Mesh(g, new T.ShaderMaterial({
      uniforms: { tex: { value: ARTE.ipe } }, transparent: true, depthWrite: false,
      vertexShader: `attribute float br; varying vec2 vUv; varying float vB; void main(){ vUv=uv; vB=br; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }`,
      fragmentShader: `uniform sampler2D tex; varying vec2 vUv; varying float vB; void main(){ vec4 t=texture2D(tex,vUv); if(t.a<.01) discard;
        float copa=smoothstep(.30,.48,vUv.y), lado=clamp((vUv.x-.12)*.55+(.86-vUv.y)*.75,0.,1.);
        vec3 c=t.rgb*mix(vec3(1.),mix(vec3(1.05,1.05,1.02),vec3(.93,.80,.80),smoothstep(.15,.85,lado)),copa); c*=mix(1.,vB,copa); c=mix(vec3(dot(c,vec3(.3,.6,.1))),c,mix(1.,.90,copa))*mix(vec3(1.),vec3(.98,.93,1.),copa); gl_FragColor=vec4(c,t.a); }`,
    })); this.m.frustumCulled = false; this.m.renderOrder = 4; s.add(this.m);
    this.cachos = CACHOS.map(([u, v, n, w], i) => ({ x: (u - PE_IPE[0]) * L, h: (PE_IPE[1] - v) * L, n: "cacho" + n, w, a: 0, va: 0, f: i * 1.7, k: acaso(.96, 1.05), p: acaso(26, 44), vira: i % 3 === 1 }));
    this.frente = new Lote(40, 5); this.ar = new Lote(260, 6); this.rente = new Lote(560, 1); this.mato = new Lote(260, 3); s.add(this.frente.m, this.ar.m, this.rente.m, this.mato.m);
    this.noAr = []; this.noChao = []; this.conta = 0; this.matos = []; this.semear();
  }
  // quanto um ponto da árvore anda com o vento: o tronco quase nada, a copa bastante, cada moita no seu tempo
  dobra(x, h) {
    const t = VENTO.t, q = Math.max(0, Math.min(1.1, (h - 40) / 380)), v = this.vt = VENTO.em(this.pe[0] + x), m = suave(70, 190, h), sc = this.sacode, f = .45 + v;
    return [v * Math.pow(q, 1.6) * 20 + m * f * (Math.sin(t * 1.9 + x * .021 + h * .013) * 2.4 + Math.sin(t * 3.3 - x * .037 + h * .031) * 1.2) + sc * Math.sin(t * 21 + h * .02) * 5 * q + sc * m * Math.sin(t * 29 + x * .09) * 2.5,
      m * f * (Math.cos(t * 1.6 + x * .027 - h * .018) * 1.8 + Math.sin(t * 2.9 + x * .05) * .8) - v * q * 3 + sc * m * Math.cos(t * 25 + x * .07 + h * .05) * 2.5];
  }
  lugar(x, h, frente = 6) { const k = Math.max(frente, h < 0 ? 4 - h * 1.42 : 0), { X, Y, D } = this; return [ONDE_IPE.x + X.x * x + Y.x * h + D.x * k, X.y * x + Y.y * h + D.y * k, ONDE_IPE.z + X.z * x + Y.z * h + D.z * k]; }
  // pétalas já caídas, mais juntas embaixo da copa e para onde o vento leva
  semear() {
    for (let i = 0; i < 230; i++) { const a = acaso(0, 6.283), d = Math.pow(Math.random(), .75) * (i % 5 ? 250 : 430), perto = i % 5 ? 90 : 170; this.pousar(ONDE_IPE.x + perto + Math.cos(a) * d * 1.05, ONDE_IPE.z + 20 + Math.sin(a) * d); }
    // matinhos: na beirada do piso, no pé da árvore, ao lado dos caminhos e soltos na grama
    const livre = (x, z, folga) => naMargem(x, z) > 34 && Math.hypot(x, z) > RAIO_PISO + folga && CAMINHOS.every(([a, b, w]) => Math.hypot(a - x, b - z) > w + folga) && LUGARES.every(l => l.id === "fonte" || l.livre || Math.hypot(l.x - x, l.z - z) > 150);
    const dentro = (x, z) => z < 850 && x < 850 && z > -1400 && x > -1440 && x + z > -2460 && x * .72 - z > -1190;
    const tipos = ["capim1", "capim2", "capim1", "trigo1", "capim2", "margarida", "violeta", "trevo", "trigo2", "papoula", "capim1", "margarida"];
    const por = (x, z, w, n) => { if (!livre(x, z, 9) || !dentro(x, z)) return; if (this.matos.some(o => Math.hypot(o.x - x, o.z - z) < (o.w + w) * .28)) return; this.matos.push({ x, z, w, n: n || tipos[Math.floor(sorte() * tipos.length)], f: sorte() * 6, e: 0, vira: sorte() > .5 }); };
    for (const [dx, dz, w, n] of [[-60, -95, 58, "margarida"], [-120, -20, 62, "capim1"], [-95, 60, 56, "violeta"], [-30, 118, 60, "trigo1"], [20, -150, 60, "capim2"], [-150, 70, 46, "trevo"], [-175, -90, 54, "papoula"], [-60, 170, 48, "margarida"], [70, -215, 50, "violeta"]]) por(ONDE_IPE.x + dx, ONDE_IPE.z + dz, w, n);
    for (let i = 0; i < 74; i++) { const a = i / 74 * 6.283 + sorte() * .06, d = RAIO_PISO + 12 + sorte() * sorte() * 70; por(Math.cos(a) * d, Math.sin(a) * d, 34 + sorte() * 26); }
    CAMINHOS.forEach(([x, z, w], i) => { if (i % 5 === 0) { const a = sorte() * 6.283, d = w + 14 + sorte() * 30; por(x + Math.cos(a) * d, z + Math.sin(a) * d, 32 + sorte() * 22); } });
    for (let i = 0; i < 210; i++) por(-1440 + sorte() * 2300, -1400 + sorte() * 2250, 34 + sorte() * 26, i % 17 === 0 ? "musgo" : i % 23 === 0 ? "pedrinhas" : undefined);
    this.matos.sort((a, b) => a.x + a.z - b.x - b.z);
  }
  // o que cai na água da fonte (ipe.tanque) fica boiando lá
  pousar(x, z, n) {
    const r = Math.hypot(x, z); if (r < 128 || x < -1470 || x > 820 || z > 820 || z < -1200) return;
    const s = Math.random(); this.noChao.push({ x, z, y: 2 + Math.random() * .8, n: n || (s < .72 ? PETALAS[Math.floor(Math.random() * 6)] : s < .95 ? FLORES[Math.floor(Math.random() * 3)] : FOLHAS[Math.floor(Math.random() * 3)]), g: acaso(0, 6.283), a: 0 }); if (this.noChao.length > 330) this.noChao.shift();
  }
  voar(p, vx, vy, vz) { if (this.noAr.length < 200) this.noAr.push({ ...p, vx, vy, vz, t: acaso(0, 9), w: acaso(1.6, 3.4), r: acaso(0, 6.283), h: 0 }); }
  soltar(n, forte = false) {
    for (let i = 0; i < n; i++) {
      const um = () => this.cachos[Math.floor(Math.random() * this.cachos.length)], q = um(), w = um(), c = forte && w.h < q.h ? w : q, x = c.x + acaso(-30, 30), h = c.h - acaso(10, 60), s = Math.random(), [a, b, d] = this.lugar(x, h, 40);
      // ponto da copa: espalha para a frente e para trás, senão tudo cairia na mesma linha
      const k = acaso(-110, 120); this.voar({ x: a + k * .7, y: b, z: d + k * .7, n: s < .8 ? PETALAS[Math.floor(Math.random() * 6)] : s < .93 ? FLORES[Math.floor(Math.random() * 3)] : FOLHAS[Math.floor(Math.random() * 3)] }, forte ? acaso(-50, 70) : 0, forte ? acaso(-20, 40) : -8, forte ? acaso(-50, 50) : 0);
    }
  }
  // o dedo na árvore
  sacudir() { this.sacode = 1; for (const c of this.cachos) c.va += acaso(-4, 4) + Math.sign(c.x || 1) * 1.5; this.soltar(70, true); navigator.vibrate?.(12); }
  // o dedo no chão, ou o Tiro passando: as pétalas pulam
  espalhar(x, z, raio, forca, chance = 1) {
    for (let i = this.noChao.length - 1; i >= 0; i--) { const p = this.noChao[i], dx = p.x - x, dz = p.z - z, d = Math.hypot(dx, dz); if (d > raio || Math.random() > chance) continue; this.noChao.splice(i, 1); const f = forca * (1.2 - d / raio); this.voar(p, dx / (d || 1) * f * .8, f * acaso(.7, 1.3), dz / (d || 1) * f * .8); }
    for (const m of this.matos) { const dx = (m.x - m.z) - (x - z); if (Math.hypot(m.x - x, m.z - z) < raio + 20) m.e += Math.sign(dx || 1) * forca * .12 * chance; }
  }
  acertou(x, y) { const dx = (x - this.pe[0]) / LADO_IPE, dy = (y - this.pe[1]) / LADO_IPE; return Math.hypot(dx / .5, (dy - .44) / .36) < 1 || Math.abs(dx) < .13 && dy > -.06 && dy < .3; }
  // quanto o ponto do chão está na sombra da copa (para escurecer o Tiro junto)
  sombraEm(x, z) { const d = new T.Vector3(x - ONDE_IPE.x, 0, z - ONDE_IPE.z), u = d.dot(LUZ.uLado.value) / 230, v = (d.dot(LUZ.uAlto.value) / .8 - 235) / 165; return d.x * SOL_IPE.x + d.z * SOL_IPE.z > 30 ? 0 : 1 - suave(.7, 1.05, Math.hypot(u, v)); }
  passo(dt, tiro) {
    const V = VENTO; V.t += dt; V.proxima -= dt; if (V.proxima <= 0) { V.soprar(acaso(.5, 1.05)); V.proxima = acaso(5.5, 9); }
    this.sacode *= Math.exp(-dt * 2.4); if (this.sacode < .004) this.sacode = 0;
    LUZ.uT.value = V.t; LUZ.uTombo.value = V.em(this.pe[0] + 60) * 20; LUZ.uSacode.value = this.sacode; LUZ.uRaj.value.forEach((v, i) => { const r = V.rajadas[i]; r ? v.set(V.t - r.t, r.f) : v.set(-999, 0); });
    // copa
    const p = this.g.attributes.position;
    this.pts.forEach(([x, h], i) => { const [dx, dy] = this.dobra(x, h), q = this.lugar(x + dx, h + dy); p.setXYZ(i, ...q); this.br[i] = 1 + Math.min(.16, V.rajada(this.pe[0] + x) * .16) + .03 * Math.sin(V.t * 2.2 + x * .03 - h * .02); });
    p.needsUpdate = this.g.attributes.br.needsUpdate = true;
    // cachos: cada um é um pêndulo preso na copa
    const F = this.frente; F.zerar();
    for (const c of this.cachos) {
      const [dx, dy] = this.dobra(c.x, c.h), alvo = this.vt * .16 + Math.sin(V.t * 1.4 + c.f) * .05 * (.5 + this.vt), n = Math.min(3, Math.ceil(dt / .017)), e = dt / n;
      for (let i = 0; i < n; i++) { c.va += (-(c.a - alvo) * c.p - c.va * 2.1) * e; c.a += c.va * e; }
      const [x, y, z] = this.lugar(c.x + dx, c.h + dy, 20); F.plaquinha(x, y, z, c.n, c.w, c.a, .5, 0, 0, c.k * (1 + Math.min(.10, V.rajada(this.pe[0] + c.x) * .1)), 1, false, 1, c.vira);
    }
    F.mandar();
    // pétalas que se soltam
    this.conta -= dt * (.7 + V.rajada(this.pe[0]) * 8); if (this.conta <= 0) { this.soltar(1); this.conta = .32; }
    const A = this.ar, R = this.rente, X = this.X; A.zerar(); R.zerar();
    for (let i = this.noChao.length - 1; i >= 0; i--) {
      const q = this.noChao[i], g = V.rajada((q.x - q.z) * .707); q.a = Math.min(1, q.a + dt * 3);
      if (g > .42 && Math.random() < dt * g * .5) { this.noChao.splice(i, 1); this.voar(q, X.x * 60 * g, acaso(30, 90) * g, X.z * 60 * g); continue; }
      const flor = q.n[0] === "f" && q.n[1] === "l"; R.deitada(q.x, q.y, q.z, q.n, flor ? 19 : 14, q.g, .97, Math.min(1, q.a, i / 24 + .1));
    }
    for (let i = this.noAr.length - 1; i >= 0; i--) {
      const q = this.noAr[i], v = V.em((q.x - q.z) * .707); q.t += dt; const alto = Math.min(1, q.y / 60 + .25), solta = 1 - Math.exp(-dt * 1.7);
      q.vx += (X.x * v * 95 * alto + Math.cos(q.t * q.w) * 26 - q.vx) * solta; q.vz += (X.z * v * 95 * alto + Math.sin(q.t * q.w * .8) * 26 - q.vz) * solta; q.vy += (-46 - Math.cos(q.t * q.w * 1.3) * 20 + v * 12 - q.vy) * solta;
      q.x += q.vx * dt; q.y += q.vy * dt; q.z += q.vz * dt; q.r += dt * q.w * .8;
      if (this.tanque && q.vy < 0 && this.tanque.pega(q)) { this.noAr.splice(i, 1); continue; }
      if (q.y <= 3 && q.vy < 0) { this.noAr.splice(i, 1); this.pousar(q.x, q.z, q.n); const u = this.noChao[this.noChao.length - 1]; if (u && u.x === q.x) { u.g = q.r; u.a = 1; } continue; }
      const flor = q.n[0] === "f" && q.n[1] === "l", w = flor ? 20 : 15, ac = .35 + .65 * Math.abs(Math.cos(q.t * q.w * 1.1));
      if (q.y < 130) R.deitada(q.x + q.y * 1.305, 1.8, q.z + q.y * .286, q.n, w * ac, q.r, 1, .30 * (1 - q.y / 130), true);
      A.plaquinha(q.x + this.D.x * 60, q.y + this.D.y * 60, q.z + this.D.z * 60, q.n, w, q.r, .5, .5, 0, .97 + .08 * Math.sin(q.t * 3), 1, false, ac);
    }
    A.mandar(); R.mandar();
    // matinhos
    const M = this.mato; M.zerar();
    for (const m of this.matos) {
      m.e *= Math.exp(-dt * 3.2); const sx = (m.x - m.z) * .707, duro = m.n === "musgo" || m.n === "pedrinhas", v = duro ? 0 : V.em(sx) * m.w * .16 + Math.sin(V.t * 2.4 + m.f) * m.w * .035 + m.e * Math.cos(V.t * 9 + m.f);
      M.plaquinha(m.x + this.D.x * 9, this.D.y * 9 - 3, m.z + this.D.z * 9, m.n, m.w, 0, .5, 1, v, 1, 1, true, 1, m.vira);
    }
    M.mandar();
    if (tiro && tiro.anda) this.espalhar(tiro.x, tiro.z, 34, 70, .5);
  }
}
