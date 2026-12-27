/* Um pedacinho da praça: cena viva em WebGL2.
   Nada do que devia se mexer está pintado parado: a arte são peças soltas (preparar.py)
   e o vento, a água, a luz, as sombras, as pétalas e os bichos são calculados aqui.
   Unidade do mundo: a tela tem sempre ALTO de altura; a praça tem MUNDO de largura. */
(function () {
'use strict';

const ARTE = window.ARTE, MAPA = ARTE.mapa, Q = ARTE.quadros;
const TAU = Math.PI * 2, MUNDO = 600, ALTO = 844;
const tela = document.getElementById('cena');
const dica = document.getElementById('dica');
const espera = document.getElementById('espera');
// Dentro do jogo (game/web/fonte.js) a página de fora diz se é para mexer menos, se mostra a dica e ouve quando abriu, falhou ou a pessoa quer sair.
const JOGO = window.TIRO_JOGO || null;
const calmo = matchMedia('(prefers-reduced-motion: reduce)').matches || !!(JOGO && JOGO.calmo);
const gl = tela.getContext('webgl2', { alpha: false, antialias: false, powerPreference: 'high-performance', preserveDrawingBuffer: /quadros/.test(location.hash) });
if (!gl) { if (JOGO) JOGO.falhou(); espera.textContent = 'Este navegador não consegue abrir a cena.'; return; }

/* ---------- contas ---------- */
let semente = 20261226;
function rnd(a, b) {
  semente = (semente + 0x6D2B79F5) | 0;
  let t = Math.imul(semente ^ (semente >>> 15), 1 | semente);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  const r = ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  return a === undefined ? r : a + (b - a) * r;
}
const entre = (v, a, b) => v < a ? a : v > b ? b : v;
const mistura = (a, b, k) => a + (b - a) * k;
const suave = (a, b, v) => { const k = entre((v - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
const sorteia = (l) => l[Math.floor(rnd() * l.length)];

/* ---------- lugares (unidades do mundo) ---------- */
const SOL = { x: 232, y: 292 };
const FONTE = { x: 300, y: 511, k: 250 / 1190 };                    // k: mundo por pixel do recorte
const FONTE_C = { x: 610, y: 786 };                                  // centro da base no recorte
const BACIA = { x: 610, y: 584, rx: 499, ry: 118 }, TACA = { x: 610, y: 216, rx: 209, ry: 34 };
const POSTE = { x: 456, y: 414, h: 196 };
const BANCO = { x: 533, y: 470, w: 122 };
const ARVORE = { x: 84, y: 398, k: 0.318, px: 427, py: 1650 };
const fx = (px) => FONTE.x + (px - FONTE_C.x) * FONTE.k;
const fy = (py) => FONTE.y + (py - FONTE_C.y) * FONTE.k;
const muroTopo = (x) => 372 + 30 * Math.pow((x - 300) / 320, 2);
const muroPe = (x) => muroTopo(x) + 26;
const escala = (y) => mistura(0.64, 1, entre((y - 400) / 390, 0, 1.08));
const OBST = [
  { x: FONTE.x, y: FONTE.y + 2, rx: 138, ry: 52 },
  { x: BANCO.x, y: BANCO.y - 22, rx: 62, ry: 21 },
  { x: POSTE.x, y: POSTE.y, rx: 15, ry: 7 },
];

/* ---------- estado ---------- */
let T = 0, cam = 60, camV = 0, W = 390, H = 844, S = 1, VW = 390, dpr = 1, nitidez = 1;
let noite = 0, noiteAlvo = 0, jato = 0, jatoAlvo = 0, brilhoTronco = 0;
let toques = 0;

/* ---------- vento ---------- */
const rajadas = [];
let proximaRajada = 4;
function soprar(forca) { rajadas.push({ t: T, f: forca }); if (rajadas.length > 4) rajadas.shift(); }
function rajadaEm(x) {
  let s = 0;
  for (const r of rajadas) {
    const d = (T - r.t) * 430 - 160 - x;                 // a frente passa da esquerda para a direita
    s += r.f * (d < 0 ? Math.exp(-d * d / 3600) : Math.exp(-d / 420));
  }
  return s;
}
function vento(x) {
  const v = 0.34 + 0.2 * Math.sin(T * 0.7 - x * 0.006) + 0.14 * Math.sin(T * 1.7 - x * 0.013 + 1) + rajadaEm(x);
  return calmo ? v * 0.35 : v;
}

/* ================= WebGL ================= */
function programa(vs, fs) {
  const p = gl.createProgram();
  for (const [tipo, txt] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) {
    const s = gl.createShader(tipo);
    gl.shaderSource(s, '#version 300 es\nprecision highp float;\n' + txt); gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
    gl.attachShader(p, s);
  }
  ['a_pos', 'a_uv', 'a_cor', 'a_ex'].forEach((n, i) => gl.bindAttribLocation(p, i, n));
  gl.linkProgram(p);
  if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
  const u = {};
  const n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS);
  for (let i = 0; i < n; i++) { const a = gl.getActiveUniform(p, i); u[a.name.replace('[0]', '')] = gl.getUniformLocation(p, a.name); }
  return { p, u };
}
const RUIDO = `
float acaso(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float ruido(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
  return mix(mix(acaso(i),acaso(i+vec2(1,0)),f.x),mix(acaso(i+vec2(0,1)),acaso(i+vec2(1,1)),f.x),f.y); }
`;
const VS = `
in vec2 a_pos; in vec2 a_uv; in vec4 a_cor; in vec4 a_ex;
uniform vec2 u_vista; out vec2 v_uv; out vec4 v_cor; out vec4 v_ex; out vec2 v_pos;
void main(){ v_uv=a_uv; v_cor=a_cor; v_ex=a_ex; v_pos=a_pos;
  gl_Position=vec4(a_pos.x/u_vista.x*2.-1., 1.-a_pos.y/u_vista.y*2., 0., 1.); }`;

// Lote geral. a_ex: soma (0..1), silhueta (0..1), tremor da folha, desfoque.
const P_LOTE = programa(VS, `
in vec2 v_uv; in vec4 v_cor; in vec4 v_ex; uniform sampler2D u_tex; uniform float u_t; out vec4 cor;
void main(){
  vec2 uv=v_uv;
  uv+=v_ex.z*vec2(sin(v_uv.x*95.+v_uv.y*41.+u_t*3.3), cos(v_uv.y*88.-v_uv.x*37.+u_t*2.7));
  vec4 t=texture(u_tex,uv,v_ex.w);
  t.rgb=mix(t.rgb,vec3(t.a),v_ex.y);
  cor=vec4(t.rgb*v_cor.rgb*v_cor.a, t.a*v_cor.a*(1.-v_ex.x));
}`);

const P_FUNDO = programa(VS, RUIDO + `
in vec2 v_uv; in vec2 v_pos; uniform sampler2D u_tex; uniform float u_t,u_cam,u_noite,u_vento; out vec4 cor;
const vec2 SOL=vec2(.2275,.4635);
void main(){
  float v=(v_pos.y+4.)/643.;
  float par=mix(.24,.62,smoothstep(.44,.78,v));
  vec2 uv=vec2((v_pos.x+u_cam*par+26.)/900.,v);
  float capim=smoothstep(.70,.80,v);
  uv.x+=capim*(v-.7)*.02*u_vento*sin(u_t*1.6+uv.x*30.+v*50.);
  vec3 c=texture(u_tex,uv).rgb;
  // sombras de nuvem e ondas de luz passando pelos campos
  float campo=smoothstep(.52,.60,v);
  float n=ruido(vec2(uv.x*5.-u_t*.035,v*13.))*.65+ruido(vec2(uv.x*13.-u_t*.06,v*30.))*.35;
  c*=1.+campo*(n-.5)*.42;
  c+=campo*vec3(.10,.08,.0)*smoothstep(.62,.8,ruido(vec2(uv.x*22.-u_t*.5,v*60.-u_t*.1)))*(.4+.4*u_vento);
  // sol que respira
  vec2 d=(uv-SOL)*vec2(1.4,1.); float r=length(d);
  float pulso=1.+.06*sin(u_t*.8);
  vec3 dia=c+vec3(1.,.62,.22)*exp(-r*r*40.)*.10*pulso+vec3(1.,.8,.4)*exp(-r*r*330.)*.10*pulso;
  float am=max(0.,min(dia.r,dia.g)-dia.b); dia.g-=am*.13*smoothstep(.09,.22,r)*smoothstep(.56,.48,v); dia.b+=am*.06*smoothstep(.09,.2,r);
  // noite: o sol se põe, o céu esfria e as estrelas acendem
  vec3 sem=texture(u_tex,vec2(uv.x+.27,v)).rgb;
  float disco=smoothstep(.17,.09,r)*smoothstep(.525,.49,v);
  vec3 nc=mix(c,sem,disco);
  float ceu=smoothstep(.50,.40,v);
  float lum=dot(nc,vec3(.3,.59,.11));
  nc=mix(nc,vec3(lum),.35)*mix(vec3(.62,.70,1.25),vec3(1.1,.80,1.15),smoothstep(.05,.5,v));
  nc=mix(nc,mix(vec3(.15,.19,.50),vec3(.74,.48,.74),smoothstep(.05,.50,v)),ceu*.72);
  vec2 g=vec2(uv.x*46.,v*33.); vec2 id=floor(g); float s=acaso(id+3.);
  vec2 o=fract(g)-.5-.6*(vec2(acaso(id+7.),acaso(id+11.))-.5);
  float est=smoothstep(.10,.0,length(o))*step(.80,s)*(.55+.45*sin(u_t*(1.+s*3.)+s*60.));
  nc+=est*ceu*smoothstep(.44,.15,v)*1.6;
  // no meio do caminho o céu avermelha, em vez de ficar cinza
  float meio=u_noite*(1.-u_noite)*4.;
  dia*=mix(vec3(1.),vec3(1.,.60,.52),u_noite); dia+=vec3(.10,.0,.04)*meio*ceu;
  cor=vec4(mix(dia,nc,smoothstep(.0,1.,u_noite)),1.);
}`);

// Chão: pedra pintada + sombra viva da copa, luz rasante do sol e contato das peças.
const P_CHAO = programa(VS, RUIDO + `
in vec2 v_uv; in vec4 v_cor; in vec2 v_pos;
uniform sampler2D u_tex,u_arvore; uniform float u_t,u_noite,u_vento; uniform vec3 u_sol; uniform vec4 u_copa; out vec4 cor;
float copa(vec2 p,float lod){
  float d=p.y-u_copa.y;
  vec2 q=vec2(u_sol.x+(p.x-u_sol.x)/(1.+d/900.)+12., u_copa.y-d*1.18);
  float alto=u_copa.y-q.y;
  q.x+=alto*.16;
  q+=vec2(sin(u_t*1.3+p.y*.021+p.x*.012),cos(u_t*1.1+p.x*.024))*(2.+5.*u_vento)*smoothstep(80.,300.,alto);
  vec2 uv=vec2((q.x-u_copa.x)/u_copa.z+.2383, .9208-alto/u_copa.z);
  return uv.y<.01||uv.x<.01||uv.x>.99?0.:textureLod(u_arvore,uv,lod).a;
}
float furos(vec2 p,float tam,float f){ // o sol passa pela copa em bolinhas de luz achatadas pela perspectiva
  p=p/vec2(tam,tam*.52)+f; vec2 i=floor(p),c=fract(p); float m=0.;
  for(int y=-1;y<2;y++)for(int x=-1;x<2;x++){ vec2 g=vec2(x,y),k=i+g; float a=acaso(k),b=acaso(k+17.3);
    vec2 o=g+vec2(a,b)*.8+.1+vec2(sin(u_t*(.7+a)+b*6.),cos(u_t*(.6+b)+a*6.))*(.07+.12*u_vento)-c;
    float r=mix(.20,.62,acaso(k+5.1)); m=max(m,smoothstep(r,r*.45,length(o))*mix(.45,1.,a)); }
  return m;
}
void main(){
  vec4 t=texture(u_tex,v_uv); vec2 p=v_cor.xy; // posição no mundo
  float s=copa(p,5.6)*.55+copa(p,4.2)*.45, prof=mix(.62,1.15,smoothstep(420.,840.,p.y));
  float furo=max(furos(p,34.*prof,0.),furos(p+11.,19.*prof,40.)*.8);
  s=smoothstep(.12,.92,s)*(1.-furo*.86)*smoothstep(400.,560.,p.y);
  vec3 c=t.rgb/max(t.a,.001);
  float perto=smoothstep(420.,860.,p.y);
  vec3 luz=mix(vec3(1.03,.96,.87),vec3(1.0,.93,.90),perto);
  vec3 dia=c*mix(luz,vec3(.70,.55,.68),s*.70);
  // reflexo rasante do sol e poça de luz quente
  float raio=exp(-pow((p.x-u_sol.x-(p.y-400.)*.10)/(58.+(p.y-400.)*.30),2.))*exp(-(p.y-385.)/210.);
  dia+=vec3(.13,.07,.02)*raio*(.75+.25*ruido(p*vec2(.03,.11)))*(1.-s*.8);
  dia*=1.-.10*smoothstep(700.,860.,p.y);
  vec3 cn=c*mix(vec3(.92,.92,1.08),vec3(.80,.80,1.),s*.4);
  cor=vec4(mix(dia,cn,u_noite)*t.a,t.a);
}`);

// Fonte: a pedra é pintada; tudo que é turquesa vira água de verdade.
const P_FONTE = programa(VS, RUIDO + `
in vec2 v_uv; in vec4 v_cor; uniform sampler2D u_tex; uniform float u_t,u_noite,u_jato; uniform vec2 u_quedas[13]; uniform vec4 u_caixa; out vec4 cor;
float onda(vec2 p){
  float h=ruido(p*5.+vec2(u_t*.55,u_t*.3))+.5*ruido(p*11.-vec2(u_t*.8,u_t*.5));
  return h;
}
float linhas(vec2 p){ // rede de luz no fundo da água
  float a=0.; p*=6.;
  for(int i=0;i<3;i++){ float f=float(i); p+=vec2(sin(p.y*1.1+u_t*(.7+f*.2)+f),cos(p.x*1.2-u_t*(.6+f*.15)+f*2.)); a+=abs(1./(.6+6.*abs(sin(p.x+p.y*.6)))); }
  return a/3.;
}
void main(){
  vec2 px=v_cor.xy;                     // pixel do recorte
  vec4 t=texture(u_tex,v_uv); vec3 c=t.rgb/max(t.a,.001);
  float agua=smoothstep(.02,.14,c.b-c.r)*step(.5,t.a);
  if(agua>.001){
    bool baixo=px.y>400.;
    vec2 q=baixo?(px-vec2(610.,584.))/vec2(499.,118.):(px-vec2(610.,216.))/vec2(209.,34.);
    vec2 pl=baixo?q:q*.42;
    float aneis=0.;
    if(baixo){ for(int i=0;i<13;i++){ float d=length(pl-u_quedas[i]); aneis+=sin(d*46.-u_t*11.+float(i)*1.7)*exp(-d*7.5); } }
    else aneis=sin(length(q)*20.-u_t*9.)*.6;
    float e=.018;
    float h0=onda(pl), hx=onda(pl+vec2(e,0.)), hy=onda(pl+vec2(0.,e));
    vec2 nrm=vec2(hx-h0,hy-h0)/e*.12+aneis*.16*(1.+u_jato);
    float R=length(q);
    vec3 fundo=mix(vec3(.07,.50,.56),vec3(.02,.33,.44),smoothstep(.2,1.,R));
    float rede=linhas(pl+nrm*.12);
    fundo+=vec3(.16,.34,.26)*pow(rede,2.2)*1.3;
    // reflexo do céu: mais forte no fundo, onde a gente olha de lado
    float fres=clamp(.40-.36*q.y+nrm.y*1.1,0.,1.);
    vec3 ceu=mix(vec3(1.,.74,.42),vec3(.98,.56,.52),clamp(q.y*.5+.5+nrm.x*1.2,0.,1.));
    vec3 a=fundo*(1.-.45*fres)+ceu*fres*.46;
    float espelho=pow(clamp(1.-abs(q.x+.28+nrm.x*1.9),0.,1.),5.)*(.55+.45*sin(q.y*30.+nrm.y*26.+u_t));
    a+=vec3(1.,.78,.40)*max(espelho,0.)*.42*(1.-u_noite);
    a+=smoothstep(.50,.95,aneis*.6+nrm.x+nrm.y*.6)*vec3(.55,.52,.42);
    // sombra da borda e fio de luz onde a água encosta na pedra
    a*=mix(.62,1.,smoothstep(-1.0,-.72,q.y+abs(q.x)*.2));
    a+=vec3(.30,.32,.26)*smoothstep(.93,.985,R+nrm.x*.02);
    vec3 na=a*vec3(.55,.70,1.05)+vec3(.10,.55,.62)*(.35+.9*pow(rede,1.8))*smoothstep(1.1,.1,R);
    a=mix(a,na,u_noite);
    c=mix(c,a,agua);
  } else {
    // respingo molhado e luz do sol pela esquerda, na pedra
    float lado=(px.x-610.)/600.;
    c*=mix(vec3(1.10,1.02,.93),vec3(.84,.76,.86),smoothstep(-.7,.9,lado))*mix(1.,.9,smoothstep(700.,960.,px.y));
    float tremula=ruido(vec2(px.x*.018+u_t*.5,px.y*.05-u_t*.6))*ruido(vec2(px.x*.03-u_t*.4,px.y*.04));
    float perto=smoothstep(470.,280.,abs(px.y-430.)+abs(px.x-610.)*.9);
    c+=vec3(.42,.34,.20)*tremula*perto*.55*(1.-u_noite*.4);
  }
  cor=vec4(c*t.a,t.a);
}`);

const P_FILTRO = programa(VS, `
uniform sampler2D u_tex,u_luz; uniform vec2 u_px,u_dir; uniform float u_corte; out vec4 cor;
void main(){
  vec2 uv=gl_FragCoord.xy*u_px;
  if(u_corte>0.){ vec3 c=texture(u_tex,uv).rgb*texture(u_luz,uv).rgb*2.; float m=max(c.r,max(c.g,c.b)); cor=vec4(c*smoothstep(u_corte,1.12,m),1.); return; }
  vec3 s=texture(u_tex,uv).rgb*.227;
  s+=(texture(u_tex,uv+u_dir*1.385).rgb+texture(u_tex,uv-u_dir*1.385).rgb)*.316;
  s+=(texture(u_tex,uv+u_dir*3.231).rgb+texture(u_tex,uv-u_dir*3.231).rgb)*.0703;
  cor=vec4(s,1.);
}`);

const P_FINAL = programa(VS, RUIDO + `
uniform sampler2D u_cena,u_luz,u_brilho; uniform vec2 u_px,u_vista; uniform vec2 u_solv; uniform float u_t,u_noite,u_vento; out vec4 cor;
void main(){
  vec2 uv=gl_FragCoord.xy*u_px; vec2 p=vec2(uv.x,1.-uv.y)*u_vista;
  vec3 c=texture(u_cena,uv).rgb*texture(u_luz,uv).rgb*2.;
  c+=texture(u_brilho,uv).rgb*mix(.20,.70,u_noite);
  // raios de sol passando pela copa
  vec2 d=p-u_solv; float a=atan(d.y,d.x), r=length(d);
  float f=ruido(vec2(a*7.+3.,u_t*.10))*.6+ruido(vec2(a*17.-2.,u_t*.16+4.))*.4;
  float raios=smoothstep(.42,.86,f)*exp(-r/270.)*smoothstep(18.,70.,r);
  c+=vec3(1.,.66,.28)*raios*.20*(1.-u_noite)*(1.-u_noite);
  // ar quente perto do horizonte
  c=mix(c,vec3(1.,.74,.44),(1.-u_noite)*.10*exp(-pow((p.y-322.)/74.,2.)));
  // um só acabamento para todas as peças
  c.g-=max(0.,min(c.r,c.g)-c.b)*.085*(1.-u_noite*.5);       // dourado em vez de amarelo-limão
  float l=dot(c,vec3(.3,.59,.11));
  c=mix(vec3(l),c,1.05);
  c=mix(c,c*c*(3.-2.*c),.16);
  vec2 q=(uv-.5)*vec2(1.,1.05); float vin=smoothstep(.34,.80,length(q));
  c*=mix(vec3(1.),mix(vec3(.80,.66,.74),vec3(.62,.60,.80),u_noite),vin);
  c+=(acaso(gl_FragCoord.xy*.37+u_t)-.5)/255.;
  cor=vec4(c,1.);
}`);

/* ---------- texturas ---------- */
function textura(img, repete, tamanho) { // `tamanho`: o da arte original, em que as contas são feitas, quando o arquivo vem menor
  const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
  gl.generateMipmap(gl.TEXTURE_2D);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  const m = repete ? gl.REPEAT : gl.CLAMP_TO_EDGE;
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, m); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, m);
  return { t, w: tamanho ? tamanho[0] : img.width, h: tamanho ? tamanho[1] : img.height };
}
function desenhoEfeitos() {
  const c = document.createElement('canvas'); c.width = c.height = 512; const g = c.getContext('2d');
  const radial = (x, y, r, paradas) => { const d = g.createRadialGradient(x, y, 0, x, y, r); paradas.forEach(p => d.addColorStop(p[0], `rgba(255,255,255,${p[1]})`)); g.fillStyle = d; g.beginPath(); g.arc(x, y, r, 0, TAU); g.fill(); };
  radial(64, 64, 62, [[0, 1], [.25, .62], [.5, .26], [.75, .07], [1, 0]]);                       // halo
  radial(192, 64, 44, [[0, 1], [.62, 1], [.86, .55], [1, 0]]);                                    // gota
  for (let i = 0; i < 5; i++) { g.strokeStyle = `rgba(255,255,255,${.14 + i * .17})`; g.lineWidth = 12 - i * 2.4; g.beginPath(); g.arc(320, 64, 46, 0, TAU); g.stroke(); } // anel
  g.save(); g.translate(448, 64); for (const [s, a] of [[1, .35], [.72, 1]]) { g.fillStyle = `rgba(255,255,255,${a})`; g.beginPath(); for (let i = 0; i < 8; i++) { const r = (i % 2 ? 7 : 60) * s, n = i * TAU / 8; g.lineTo(Math.cos(n) * r, Math.sin(n) * r); } g.fill(); } g.restore(); // brilho
  g.save(); g.translate(64, 200); g.fillStyle = '#fff'; g.beginPath(); g.moveTo(0, 34); g.bezierCurveTo(-62, -8, -34, -56, 0, -24); g.bezierCurveTo(34, -56, 62, -8, 0, 34); g.fill(); g.restore(); // coração
  g.save(); g.translate(132, 192); g.fillStyle = '#fff'; g.strokeStyle = 'rgba(90,40,20,.85)'; g.lineWidth = 5;                       // asa de borboleta
  g.beginPath(); g.moveTo(4, 4); g.bezierCurveTo(30, -66, 112, -62, 108, -20); g.bezierCurveTo(104, 4, 44, 12, 4, 6); g.fill(); g.stroke();
  g.beginPath(); g.moveTo(4, 6); g.bezierCurveTo(50, 8, 92, 18, 80, 42); g.bezierCurveTo(66, 60, 22, 46, 4, 8); g.fill(); g.stroke();
  g.fillStyle = 'rgba(120,60,20,.45)'; g.beginPath(); g.arc(84, -26, 9, 0, TAU); g.fill(); g.beginPath(); g.arc(60, 32, 6, 0, TAU); g.fill(); g.restore();
  g.fillStyle = '#fff'; g.fillRect(264, 136, 112, 112);                                          // liso
  g.save(); g.translate(448, 192); g.fillStyle = '#4a3226'; g.fillRect(-10, -52, 20, 22); g.fillStyle = '#fff'; g.beginPath(); g.ellipse(0, 6, 27, 36, 0, 0, TAU); g.fill(); g.fillStyle = 'rgba(255,190,90,.35)'; g.beginPath(); g.ellipse(6, 14, 18, 24, 0, 0, TAU); g.fill(); g.restore(); // lâmpada
  const f = g.createLinearGradient(0, 264, 0, 296); f.addColorStop(0, 'rgba(255,255,255,0)'); f.addColorStop(.35, '#fff'); f.addColorStop(.65, '#fff'); f.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = f; g.fillRect(0, 264, 256, 32); // fio
  return c;
}
const E = { halo: [0, 0, 128, 128], gota: [128, 0, 128, 128], anel: [256, 0, 128, 128], brilho: [384, 0, 128, 128], coracao: [0, 136, 128, 112], asa: [130, 128, 120, 128], liso: [280, 152, 80, 80], lampada: [410, 134, 76, 112], fio: [8, 264, 240, 32] };
function desenhoJato() { // fio de água que rola e se repete
  const c = document.createElement('canvas'); c.width = 64; c.height = 256; const g = c.getContext('2d');
  const base = g.createLinearGradient(0, 0, 64, 0);
  [[0, 0], [.16, .30], [.34, .62], [.5, .42], [.68, .74], [.85, .30], [1, 0]].forEach(p => base.addColorStop(p[0], `rgba(226,246,250,${p[1]})`));
  g.fillStyle = base; g.fillRect(0, 0, 64, 256);
  for (let i = 0; i < 46; i++) {
    const x = rnd(10, 54), y = rnd(0, 256), h = rnd(24, 90), w = rnd(1.5, 5), a = rnd(.25, .95);
    for (const k of [-256, 0, 256]) { const d = g.createLinearGradient(0, y + k, 0, y + k + h); d.addColorStop(0, 'rgba(255,255,255,0)'); d.addColorStop(.6, `rgba(255,255,255,${a})`); d.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = d; g.fillRect(x, y + k, w, h); }
  }
  return c;
}
let TX = {}, copaMini = null;

/* ---------- alvos fora da tela ---------- */
function alvo(w, h) {
  const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
  for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
  const f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0);
  return { f, t, w, h, solta() { gl.deleteTexture(t); gl.deleteFramebuffer(f); } };
}
let A_CENA, A_LUZ, A_B1, A_B2;

/* ---------- lote ---------- */
const MAXQ = 6000, VF = 12;
const dados = new Float32Array(MAXQ * 4 * VF); let nq = 0, texAtual = null, progAtual = null, extraU = null;
const vbo = gl.createBuffer(), ibo = gl.createBuffer(), vao = gl.createVertexArray();
gl.bindVertexArray(vao);
gl.bindBuffer(gl.ARRAY_BUFFER, vbo); gl.bufferData(gl.ARRAY_BUFFER, dados.byteLength, gl.DYNAMIC_DRAW);
{ const idx = new Uint16Array(MAXQ * 6); for (let i = 0, v = 0; i < idx.length; i += 6, v += 4) idx.set([v, v + 1, v + 2, v, v + 2, v + 3], i); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ibo); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, idx, gl.STATIC_DRAW); }
[[0, 2, 0], [1, 2, 2], [2, 4, 4], [3, 4, 8]].forEach(([i, n, o]) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, gl.FLOAT, false, VF * 4, o * 4); });
gl.disable(gl.DEPTH_TEST); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);

function descarrega() {
  if (!nq) return;
  const P = progAtual; gl.useProgram(P.p);
  gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, texAtual.t);
  gl.uniform1i(P.u.u_tex, 0); gl.uniform2f(P.u.u_vista, VW, ALTO);
  if (P.u.u_t) gl.uniform1f(P.u.u_t, T);
  if (extraU) extraU(P.u);
  gl.bindBuffer(gl.ARRAY_BUFFER, vbo); gl.bufferSubData(gl.ARRAY_BUFFER, 0, dados, 0, nq * 4 * VF);
  gl.drawElements(gl.TRIANGLES, nq * 6, gl.UNSIGNED_SHORT, 0); nq = 0;
}
function usar(tex, prog, extra) {
  prog = prog || P_LOTE;
  if (tex !== texAtual || prog !== progAtual || extra) { descarrega(); texAtual = tex; progAtual = prog; extraU = extra || null; }
}
const tinta = [1, 1, 1, 1, 0, 0, 0, 0]; // r g b a | soma silhueta tremor desfoque
function pinta(r, g, b, a, soma, sil, trem, desf) { tinta[0] = r; tinta[1] = g; tinta[2] = b; tinta[3] = a === undefined ? 1 : a; tinta[4] = soma || 0; tinta[5] = sil || 0; tinta[6] = trem || 0; tinta[7] = desf || 0; }
function vert(o, x, y, u, v) {
  dados[o] = x; dados[o + 1] = y; dados[o + 2] = u; dados[o + 3] = v;
  for (let i = 0; i < 8; i++) dados[o + 4 + i] = tinta[i];
}
function quad(x0, y0, x1, y1, x2, y2, x3, y3, u0, v0, u1, v1) {
  if (nq >= MAXQ) descarrega();
  const o = nq * 4 * VF; nq++;
  vert(o, x0, y0, u0, v0); vert(o + VF, x1, y1, u1, v0); vert(o + 2 * VF, x2, y2, u1, v1); vert(o + 3 * VF, x3, y3, u0, v1);
}
// Peça girada em volta de um ponto dela (ox, oy de 0 a 1).
function peca(tex, r, x, y, w, h, ox, oy, ang, espelho) {
  const c = Math.cos(ang || 0), s = Math.sin(ang || 0), a = -ox * w, b = a + w, d = -oy * h, e = d + h;
  let u0 = r[0] / tex.w, u1 = (r[0] + r[2]) / tex.w; const v0 = r[1] / tex.h, v1 = (r[1] + r[3]) / tex.h;
  if (espelho) { const k = u0; u0 = u1; u1 = k; }
  quad(x + a * c - d * s, y + a * s + d * c, x + b * c - d * s, y + b * s + d * c, x + b * c - e * s, y + b * s + e * c, x + a * c - e * s, y + a * s + e * c, u0, v0, u1, v1);
}
const efeito = (n, x, y, w, h, ang) => { usar(TX.fx); peca(TX.fx, E[n], x, y, w, h === undefined ? w : h, .5, .5, ang); };
// Malha: a peça é dobrada pelo vento em vez de ficar dura. dobra(u, v) devolve o deslocamento.
const malhaP = [];
function malha(tex, r, x, y, w, h, nx, ny, espelho, dobra) {
  const L = nx + 1;
  for (let j = 0, i = 0; j <= ny; j++) for (let k = 0; k <= nx; k++, i += 2) { const u = k / nx, v = j / ny, d = dobra(u, v); malhaP[i] = x + u * w + d[0]; malhaP[i + 1] = y + v * h + d[1]; }
  for (let j = 0; j < ny; j++) for (let k = 0; k < nx; k++) {
    const a = (j * L + k) * 2, b = a + 2, d = a + L * 2, c = d + 2;
    let u0 = k / nx, u1 = (k + 1) / nx; if (espelho) { u0 = 1 - u0; u1 = 1 - u1; }
    quad(malhaP[a], malhaP[a + 1], malhaP[b], malhaP[b + 1], malhaP[c], malhaP[c + 1], malhaP[d], malhaP[d + 1],
      (r[0] + u0 * r[2]) / tex.w, (r[1] + j / ny * r[3]) / tex.h, (r[0] + u1 * r[2]) / tex.w, (r[1] + (j + 1) / ny * r[3]) / tex.h);
  }
}

/* ================= a cena ================= */

/* ---------- árvore ---------- */
const dArv = [0, 0];
// Do pixel da pintura para o mundo: curva fixa do tronco + vento.
function naArvore(px, py) {
  const k = ARVORE.k, dx = (px - ARVORE.px) * k, up = (ARVORE.py - py) * k;
  const a = 0.21 * suave(20, 260, up), c = Math.cos(a), s = Math.sin(a);
  const x = dx * c - up * s, y = up * c + dx * s;
  const alt = Math.pow(entre(y / 460, 0, 1.2), 1.5), fora = entre(Math.abs(dx) / 260, 0, 1.3);
  const v = vento(ARVORE.x + x);
  const bal = Math.sin(T * 1.25 + px * .0021) * 3.4 + v * 9.5;
  const solto = suave(120, 260, up);
  dArv[0] = ARVORE.x + x + alt * bal + solto * (Math.sin(T * 2.1 + px * .013 + py * .009) * (.8 + v * 2.0));
  dArv[1] = ARVORE.y - y + alt * fora * (Math.sin(T * 1.55 + px * .004) * 2.6 + v * 3.2) + solto * Math.cos(T * 1.9 + px * .010 - py * .014) * (.6 + v * 1.3);
  return dArv;
}
const CACHOS = [ // x, y na pintura (0..1792), peça, tamanho
  [165, 855, 'cacho4', 62], [700, 925, 'cacho3', 46], [985, 960, 'cacho4', 66], [1165, 890, 'cacho3', 44], [1420, 1000, 'cacho4', 70], [1590, 925, 'cacho3', 48],
  [1690, 730, 'cacho2', 60], [1700, 530, 'cacho1', 56], [1490, 360, 'cacho2', 62], [1230, 250, 'cacho1', 58], [930, 190, 'cacho2', 64], [640, 190, 'cacho1', 62],
  [1290, 760, 'cacho2', 66], [1060, 660, 'cacho3', 48], [360, 620, 'cacho2', 66], [840, 520, 'cacho1', 62], [130, 560, 'cacho1', 56],
].map((c, i) => ({ px: c[0], py: c[1], n: c[2], w: c[3], f: i * 1.93, a: 0, v: 0, x: 0, y: 0 }));
function passoCachos(dt) {
  for (const c of CACHOS) {
    const p = naArvore(c.px, c.py); const vx = (p[0] - c.x) / Math.max(dt, .001); c.x = p[0]; c.y = p[1];
    // pêndulo: o vento empurra, o peso devolve
    const alvoA = -vento(c.x) * .22 + Math.sin(T * 2.3 + c.f) * .05;
    c.v += ((alvoA - c.a) * 34 - c.v * 3.4 + entre(vx, -60, 60) * .01) * dt; c.a += c.v * dt;
  }
}
function desenhaArvore() {
  const luz = mistura(1, .92, noite);
  usar(TX.arvore); pinta(luz * 1.03, luz, luz * .97, 1, 0, 0, .0011);
  const N = 26, p = [], cel = 1792 / N;
  for (let j = 0; j <= N; j++) for (let i = 0; i <= N; i++) { const d = naArvore(i * cel, j * cel); p.push(d[0] - cam, d[1]); }
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const a = (j * (N + 1) + i) * 2, b = a + 2, d = a + (N + 1) * 2, c = d + 2; quad(p[a], p[a + 1], p[b], p[b + 1], p[c], p[c + 1], p[d], p[d + 1], i / N, j / N, (i + 1) / N, (j + 1) / N); }
  usar(TX.atlas);
  for (const c of CACHOS) {
    const r = MAPA[c.n].r, w = c.w, h = w * r[3] / r[2];
    pinta(.42, .26, .20, .30, 0, 1, 0, 2.4); peca(TX.atlas, r, c.x - cam + 3, c.y + 5, w, h, .5, .16, c.a);
    pinta(luz * 1.03, luz, luz * .97, 1); peca(TX.atlas, r, c.x - cam, c.y, w, h, .5, .16, c.a);
  }
}

/* ---------- pétalas ---------- */
const PET = ['petala1', 'petala2', 'petala3', 'petala4', 'petala5', 'petala6'], FLO = ['flor1', 'flor2', 'flor4'];
const noAr = [], noChao = [], naAgua = [];
function solta(x, y, forte) {
  if (noAr.length > 150) return;
  const gy = rnd(415, 812), r = rnd();
  noAr.push({ x, h: gy - y, gy, vx: rnd(4, 20) + (forte ? rnd(10, 60) : 0), vh: -rnd(4, 14), n: r < .84 ? sorteia(PET) : r < .93 ? sorteia(FLO) : sorteia(['folha1', 'folha2', 'folha3']), t: rnd(0, 9), r: rnd(0, TAU), w: rnd(1.6, 3.2), k: rnd(.85, 1.25) });
}
function soltaDaCopa(n, forte) { for (let i = 0; i < n; i++) { const c = sorteia(CACHOS); solta(c.x + rnd(-24, 24), c.y + rnd(0, 34), forte); } }
function pousa(p) {
  const dx = (p.x - FONTE.x) / 104, dy = (p.gy - fy(BACIA.y)) / 24;
  if (Math.abs(dx) < .95 && p.gy < fy(BACIA.y) + 40 && p.gy > fy(BACIA.y) - 30) {
    if (naAgua.length < 16) naAgua.push({ a: Math.atan2(Math.abs(dy) + .3, dx), d: rnd(.62, .88), n: p.n, r: p.r, k: p.k, t: 0 });
    return;
  }
  for (const o of OBST) if (Math.pow((p.x - o.x) / o.rx, 2) + Math.pow((p.gy - o.y) / o.ry, 2) < .9) return;
  noChao.push({ x: p.x, y: p.gy, r: p.r, n: p.n, k: p.k, vx: 0, vy: 0, h: 0, vh: 0, some: 0 });
  if (noChao.length > 250) noChao[0].some = noChao[0].some || .01;
}
function semeiaChao() {
  for (let i = 0; i < 1500 && noChao.length < 210; i++) {
    const x = rnd(-10, 610), y = rnd(400, 830);
    const copa = Math.exp(-Math.pow((x - 130) / 170, 2)) * Math.exp(-Math.pow((y - 470) / 150, 2));
    const muro = Math.exp(-(y - muroPe(x)) / 12), pe = Math.abs(Math.pow((x - FONTE.x) / 142, 2) + Math.pow((y - FONTE.y - 4) / 58, 2) - 1.08) < .12 && y > 490 ? .5 : 0;
    if (y < muroPe(x) + 3 || rnd() > copa * .85 + muro * .75 + pe + .07) continue;
    const r = rnd();
    pousa({ x, gy: y, r: rnd(0, TAU), n: r < .86 ? sorteia(PET) : r < .97 ? sorteia(FLO) : 'folha1', k: rnd(.85, 1.25) });
  }
}
function espanta(x, y, raio, fx_, fy_, forca) { // pétalas do chão saltam quando algo passa
  for (const p of noChao) {
    const dx = p.x - x, dy = (p.y - y) * 2, d = Math.hypot(dx, dy);
    if (d < raio && p.h < 2) { const k = (1 - d / raio) * forca; p.vx += (dx / (d + 4) * 40 + fx_) * k; p.vy += (dy / (d + 4) * 12 + fy_) * k; p.vh += rnd(20, 46) * k; }
  }
}
function passoPetalas(dt) {
  for (let i = noAr.length - 1; i >= 0; i--) {
    const p = noAr[i]; p.t += dt; const v = vento(p.x);
    const alvo_ = v * 46 + Math.sin(p.t * p.w) * 22; p.vx += (alvo_ - p.vx) * dt * 1.8;
    const cai = -26 - 12 * Math.cos(p.t * p.w * 2) + v * 5; p.vh += (cai - p.vh) * dt * 2.6;
    p.x += p.vx * dt; p.h += p.vh * dt; p.r += (p.vx * .05 + Math.sin(p.t * 2)) * dt;
    if (p.h <= 0) { noAr.splice(i, 1); pousa(p); } else if (p.x > MUNDO + 120) noAr.splice(i, 1);
  }
  for (let i = noChao.length - 1; i >= 0; i--) {
    const p = noChao[i], g = rajadaEm(p.x);
    if (g > .5 && p.h < 1 && rnd() < g * dt * 2.2) { p.vx += rnd(20, 70) * g; p.vh += rnd(8, 30) * g; p.vy += rnd(-8, 8); }
    if (p.h > 0 || p.vh > 0 || Math.abs(p.vx) + Math.abs(p.vy) > .6) {
      p.vh -= 90 * dt; p.h = Math.max(0, p.h + p.vh * dt); if (p.h === 0) { p.vh = 0; p.vx *= 1 - Math.min(1, dt * 5); p.vy *= 1 - Math.min(1, dt * 5); }
      p.x += p.vx * dt; p.y = Math.max(muroPe(p.x) + 2, p.y + p.vy * dt); p.r += p.vx * dt * .09;
      const o = OBST[0], e = Math.pow((p.x - o.x) / 132, 2) + Math.pow((p.y - o.y) / 54, 2); if (e < 1) { const q = 1 / Math.sqrt(e + .001); p.x = o.x + (p.x - o.x) * q; p.y = o.y + (p.y - o.y) * q; }
      if (p.x > MUNDO + 30) p.some = 1;
    }
    if (p.some) { p.some += dt * .8; if (p.some >= 1) noChao.splice(i, 1); }
  }
  for (let i = naAgua.length - 1; i >= 0; i--) { const p = naAgua[i]; p.t += dt; p.a += dt * (.10 + jato * .3) * (p.d > .75 ? 1 : 1.3); p.r += dt * .25; if (p.t > 34) naAgua.splice(i, 1); }
}
function desenhaChaoPetalas() {
  usar(TX.atlas);
  for (const p of noChao) {
    const e = escala(p.y), r = MAPA[p.n].r, base = (p.n[0] === 'f' && p.n[1] === 'l' ? 11.5 : 8.5) * p.k * e, w = base * r[2] / Math.max(r[2], r[3]), h = base * r[3] / Math.max(r[2], r[3]);
    const al = p.some ? 1 - p.some : 1, sm = 1 - .20 * sombraEm(p.x, p.y);
    const c = Math.cos(p.r), s = Math.sin(p.r), q = .56, x = p.x - cam, y = p.y - p.h;
    const pt = (a, b, yy) => [x + a * c - b * s, yy + (a * s + b * c) * q];
    const u0 = r[0] / TX.atlas.w, u1 = (r[0] + r[2]) / TX.atlas.w, v0 = r[1] / TX.atlas.h, v1 = (r[1] + r[3]) / TX.atlas.h;
    const pinga = (dy) => { const A = pt(-w / 2, -h / 2, y + dy), B = pt(w / 2, -h / 2, y + dy), C = pt(w / 2, h / 2, y + dy), D = pt(-w / 2, h / 2, y + dy); quad(A[0], A[1], B[0], B[1], C[0], C[1], D[0], D[1], u0, v0, u1, v1); };
    pinta(.35, .18, .16, .34 * al, 0, 1); pinga(1.1 + p.h);
    pinta(sm * 1.03, sm * .90, sm * .60, al, 0, .22); pinga(0);
  }
}
function desenhaPetala(p) {
  const y = p.gy - p.h, e = escala(p.gy), r = MAPA[p.n].r, m = Math.max(r[2], r[3]), base = (p.n[0] === 'f' && p.n[1] === 'l' ? 12.5 : 9.5) * p.k * e;
  const vira = Math.cos(p.t * p.w * 1.3), w = base * r[2] / m * (.35 + .65 * Math.abs(vira)), h = base * r[3] / m;
  usar(TX.atlas);
  if (p.h < 60) { pinta(.35, .18, .16, .22 * (1 - p.h / 60), 0, 1, 0, 1.5); peca(TX.atlas, r, p.x - cam + p.h * .1, p.gy, w * 1.1, h * .5, .5, .5, 0); }
  const l = 1.04 + .14 * vira, q = mistura(1, .9, noite); pinta(l * q, l * .87 * q, l * .40 * q, 1, 0, .42); peca(TX.atlas, r, p.x - cam, y, w, h, .5, .5, p.r + Math.sin(p.t * p.w) * .7);
}

/* ---------- sombra da copa para quem anda (a mesma conta do chão, em miniatura) ---------- */
function sombraEm(x, y) {
  if (!copaMini) return 0;
  const d = y - ARVORE.y, qx = SOL.x + (x - SOL.x) / (1 + d / 900) + 12, alto = d * 1.18, w = 1792 * ARVORE.k;
  const u = (qx + alto * .16 - ARVORE.x) / w + .2383, v = .9208 - alto / w;
  if (u < .02 || u > .98 || v < .02 || v > .98) return 0;
  return copaMini[Math.floor(v * 40) * 40 + Math.floor(u * 40)] * suave(400, 540, y) * (1 - noite);
}
function sombraNoChao(x, y, w, h, a) { pinta(.26, .12, .20, a, 0, 1); efeito('halo', x - cam, y, w, h); }

/* ---------- Tiro ---------- */
const CLIP = { wag: [12, 'loop'], bark: [12, 'once'], sit: [12, 'loop', 'sit_in', 14], lie: [8, 'hold', 'lie_in', 12], sleep: [8, 'hold', 'sleep_in', 9], sniff: [12, 'vai', 'sniff_in', 14], blink: [12, 'once'] };
const VISTA = (a) => a < 22.5 ? 's' : a < 67.5 ? 'se' : a < 112.5 ? 'e' : a < 157.5 ? 'ne' : 'n';
const tiro = { x: 262, y: 700, rumo: 45, ciclo: 0, rota: [], clip: 'sit', ct: 0, cd: 7.5, espera: 1.2, corre: 0, pulo: 0, dep: null };
function contorna(x0, y0, x1, y1) { // desvia da fonte: anda pela volta em vez de atravessar
  const o = OBST[0], ax = (x0 - o.x) / o.rx, ay = (y0 - o.y) / o.ry, bx = (x1 - o.x) / o.rx, by = (y1 - o.y) / o.ry;
  const dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy; if (l < 1e-6) return [[x1, y1]];
  const k = entre(-(ax * dx + ay * dy) / l, 0, 1);
  if (Math.hypot(ax + dx * k, ay + dy * k) >= 1.04) return [[x1, y1]];
  let a0 = Math.atan2(ay, ax), a1 = Math.atan2(by, bx), d = a1 - a0; while (d > Math.PI) d -= TAU; while (d < -Math.PI) d += TAU;
  const n = Math.max(2, Math.ceil(Math.abs(d) / .5)), r = [];
  for (let i = 1; i < n; i++) { const a = a0 + d * i / n; r.push([o.x + Math.cos(a) * o.rx * 1.12, o.y + Math.sin(a) * o.ry * 1.16]); }
  r.push([x1, y1]); return r;
}
function livre(x, y) { // o ponto pisável mais perto
  x = entre(x, 24, MUNDO - 24); y = entre(y, muroPe(x) + 12, 806);
  for (const o of OBST) { const ex = (x - o.x) / (o.rx + 8), ey = (y - o.y) / (o.ry + 6), e = Math.hypot(ex, ey); if (e < 1) { const q = 1.02 / Math.max(e, .05); x = o.x + (x - o.x) * q; y = o.y + (y - o.y) * q; if (e < .05) y = o.y + o.ry + 8; } }
  return [entre(x, 24, MUNDO - 24), entre(y, muroPe(x) + 12, 806)];
}
function tiroVai(x, y, corre, dep) { const p = livre(x, y); tiro.rota = contorna(tiro.x, tiro.y, p[0], p[1]); tiro.clip = null; tiro.corre = corre ? 1 : 0; tiro.dep = dep || null; }
function tiroFaz(n, dur) { tiro.rota = []; tiro.clip = n; tiro.ct = 0; tiro.cd = dur || 99; tiro.rumo = (tiro.rumo < 0 ? -45 : 45); }
function decideTiro() {
  const r = rnd();
  if (r < .30) { const b = pombas.filter(p => p.e === 'chao'); if (b.length) { const a = sorteia(b); tiroVai(a.x, a.y, true, 'bark'); return; } }
  if (r < .42) { tiroVai(FONTE.x + rnd(-70, 70), FONTE.y + 74, false, 'sniff'); return; }
  if (r < .54) { tiroVai(rnd(120, 230), rnd(470, 620), false, 'sniff'); return; }
  tiroVai(cam + rnd(40, VW - 40), rnd(590, 770), rnd() < .25, sorteia(['sit', 'wag', 'sit', 'lie', 'sniff']));
}
function passoTiro(dt) {
  if (tiro.pulo > 0) tiro.pulo = Math.max(0, tiro.pulo - dt * 2.6);
  if (tiro.clip) {
    tiro.ct += dt; const c = CLIP[tiro.clip], n = Q.clips[tiro.clip].length, te = c[2] ? Q.clips[c[2]].length / c[3] : 0;
    if (tiro.ct > tiro.cd || (c[1] === 'once' && tiro.ct > te + n / c[0])) { tiro.clip = null; tiro.espera = rnd(.5, 1.6); }
    return;
  }
  if (!tiro.rota.length) { tiro.espera -= dt; if (tiro.espera <= 0) decideTiro(); return; }
  const a = tiro.rota[0], dx = a[0] - tiro.x, dy = a[1] - tiro.y, d = Math.hypot(dx, dy), ultimo = tiro.rota.length === 1;
  if (d < (ultimo ? 2 : 9)) {
    tiro.rota.shift();
    if (!tiro.rota.length) { const q = tiro.dep || 'wag'; tiroFaz(q, { sit: rnd(3, 5.5), wag: rnd(1.6, 2.6), lie: rnd(4, 7), sniff: rnd(2, 3.2), bark: 2 }[q]); }
    return;
  }
  const quer = Math.atan2(dx, dy * 1.35) * 180 / Math.PI; let g = quer - tiro.rumo; while (g > 180) g -= 360; while (g < -180) g += 360;
  tiro.rumo += entre(g, -470 * dt, 470 * dt); if (tiro.rumo > 180) tiro.rumo -= 360; if (tiro.rumo < -180) tiro.rumo += 360;
  if (Math.abs(g) < 80) {
    const e = escala(tiro.y), ux = dx / d, uy = dy / d, freia = ultimo ? entre(d / 26, .35, 1) : 1, v = (tiro.corre ? 118 : 60) * e * (1 - .34 * uy * uy) * freia, p = Math.min(d, v * dt);
    tiro.x += ux * p; tiro.y += uy * p; tiro.ciclo += Math.min(p / (.5 * 80 * e), 2.4 * dt);
    for (const o of OBST) { const ex = (tiro.x - o.x) / o.rx, ey = (tiro.y - o.y) / o.ry, q = Math.hypot(ex, ey); if (q < 1) { tiro.x = o.x + (tiro.x - o.x) / q; tiro.y = o.y + (tiro.y - o.y) / q; } }
    espanta(tiro.x, tiro.y + 2, 20 * e, ux * 34, uy * 12, tiro.corre ? .85 : .38);
  }
}
function quadroTiro() {
  const esp = tiro.rumo < 0;
  if (tiro.clip) {
    const c = CLIP[tiro.clip], l = Q.clips[tiro.clip], en = c[2] ? Q.clips[c[2]] : [], te = en.length ? en.length / c[3] : 0;
    if (tiro.ct < te) return [en[Math.min(en.length - 1, Math.floor(tiro.ct * c[3]))], esp];
    // para sair do sentado ou deitado, a entrada toca de trás para a frente
    const falta = tiro.cd - tiro.ct; if (te && falta < te && c[1] !== 'once') return [en[Math.max(0, Math.min(en.length - 1, Math.floor(falta * c[3])))], esp];
    let i = Math.floor((tiro.ct - te) * c[0]); const n = l.length;
    if (c[1] === 'loop') i %= n; else if (c[1] === 'vai') { const m = Math.max(1, 2 * n - 2); i %= m; if (i >= n) i = m - i; } else i = Math.min(i, n - 1);
    return [l[Math.max(0, i)], esp];
  }
  const V = Q.views[VISTA(Math.abs(tiro.rumo))];
  if (tiro.rota.length) { const n = V.walk.length; let f = tiro.ciclo - V.offset + (esp ? .5 : 0); f -= Math.floor(f); return [V.walk[Math.floor(f * n + .5) % n], esp]; }
  return [V.stand, esp];
}
function desenhaTiro() {
  const [nome, esp] = quadroTiro(), q = Q.frames[nome], r = q.rect, e = escala(tiro.y), k = 80 * e / 240, kr = k / (Q.esc || 1);
  const pulo = Math.sin(tiro.pulo * Math.PI) * 16 * e, x = tiro.x - cam, y = tiro.y - pulo, w = r[2] * kr, h = r[3] * kr;
  const x0 = esp ? x - q.at[0] * k - w : x + q.at[0] * k, y0 = y + q.at[1] * k, cx = x0 + w / 2;
  const s = sombraEm(tiro.x, tiro.y), l = mistura(1.03, .80, s);
  // sombra comprida do sol, para a frente, e o contato das patas
  usar(TX.tiro);
  const u0 = r[0] / TX.tiro.w, u1 = (r[0] + r[2]) / TX.tiro.w, v0 = r[1] / TX.tiro.h, v1 = (r[1] + r[3]) / TX.tiro.h, ua = esp ? u1 : u0, ub = esp ? u0 : u1;
  const inc = (tiro.x - SOL.x) * .16, pe = tiro.y + (q.at[1] * k + h) * .5 - 5 * e, comp = h * .80;
  pinta(.24, .09, .20, .30 * (1 - s * .7) * (1 - noite), 0, 1, 0, 2.6);
  quad(x0 + inc, pe + comp, x0 + w + inc, pe + comp, x0 + w, pe, x0, pe, ua, v0, ub, v1);
  sombraNoChao(tiro.x, tiro.y + 1, 74 * e * (1 - pulo * .01), 25 * e, .50);
  usar(TX.tiro); pinta(l * 1.03, l, l * mistura(.95, 1.04, s), 1);
  quad(x0, y0, x0 + w, y0, x0 + w, y0 + h, x0, y0 + h, ua, v0, ub, v1);
  tiro.topo = y0; tiro.meio = cx;
}

/* ---------- pombas ---------- */
const POUSOS = [[120, 560], [70, 660], [420, 600], [350, 715], [470, 540], [560, 640], [215, 742], [500, 730]];
const NA_FONTE = [{ x: fx(168), y: fy(760), h: 26 }, { x: fx(1062), y: fy(745), h: 26 }];
const pombas = [];
function novaPomba(x, y, h) { return { x, y, h: h || 0, base: h || 0, e: 'chao', q: 'parada', t: rnd(.4, 2), d: rnd() < .5 ? 1 : -1, ax: 0, ay: 0, passo: 0, f: rnd(0, 9), vx: 0, vy: 0, vh: 0, para: null }; }
[[118, 585], [152, 604], [404, 628], [438, 612]].forEach(p => pombas.push(novaPomba(p[0], p[1])));
pombas.push(novaPomba(NA_FONTE[1].x, NA_FONTE[1].y, NA_FONTE[1].h));
function voa(p, dir) {
  if (p.e !== 'chao' && p.e !== 'pouso') return;
  p.e = 'voo'; p.t = 0; p.d = dir; p.vx = dir * rnd(70, 125); p.vh = rnd(90, 130); p.vy = rnd(-14, 4);
  for (let i = 0; i < 2; i++) noAr.push({ x: p.x, h: 14 + p.h, gy: p.y, vx: rnd(-20, 20), vh: 16, n: 'petala3', t: rnd(0, 9), r: rnd(0, TAU), w: 2, k: .6 });
  espanta(p.x, p.y, 30, 0, 0, .6);
}
function passoPombas(dt) {
  for (const p of pombas) {
    p.f += dt; p.t -= p.e === 'voo' ? 0 : dt;
    if (p.e === 'chao') {
      const perto = Math.hypot(p.x - tiro.x, (p.y - tiro.y) * 1.7);
      if (perto < (tiro.corre && tiro.rota.length ? 78 : 40) && !p.base) { voa(p, p.x > tiro.x ? 1 : -1); continue; }
      if (p.passo > 0) {
        const v = 17 * escala(p.y), dx = p.ax - p.x, dy = p.ay - p.y, d = Math.hypot(dx, dy); if (d < 2) p.passo = 0; else { p.x += dx / d * v * dt; p.y += dy / d * v * dt; if (Math.abs(dx) > 1) p.d = dx < 0 ? -1 : 1; } p.passo -= dt;
      }
      if (p.t <= 0) {
        const r = rnd();
        if (p.base) { p.q = r < .4 ? 'bica' : r < .7 ? 'olha' : 'parada'; if (r > .9) p.d *= -1; p.t = rnd(.8, 2.2); }
        else if (r < .42) { const a = livre(p.x + rnd(-46, 46), p.y + rnd(-20, 20)); p.ax = a[0]; p.ay = a[1]; p.passo = 3; p.q = 'parada'; p.t = rnd(1.2, 2.8); }
        else if (r < .80) { p.q = 'bica'; p.t = rnd(.9, 2); } else if (r < .93) { p.q = 'olha'; p.t = rnd(.8, 1.8); } else { p.q = 'dorme'; p.t = rnd(3, 5); }
      }
    } else if (p.e === 'voo') {
      p.t += dt; p.vh += 40 * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.h += p.vh * dt; p.vx *= 1 + .5 * dt;
      if (p.h > p.y + 60 || p.x < -120 || p.x > MUNDO + 160) { p.e = 'longe'; p.t = rnd(3.5, 7); }
    } else if (p.e === 'longe' && p.t <= 0) {
      const ocup = pombas.some(o => o !== p && o.base && o.e !== 'longe'), naBorda = !ocup && rnd() < .5, a = naBorda ? sorteia(NA_FONTE) : null, q = a ? [a.x, a.y] : sorteia(POUSOS);
      if (Math.hypot(q[0] - tiro.x, q[1] - tiro.y) < 90) { p.t = .8; continue; }
      p.d = rnd() < .5 ? 1 : -1; p.para = { x: q[0], y: q[1], h: a ? a.h : 0, x0: q[0] - p.d * 330, h0: 430 }; p.y = q[1]; p.e = 'desce'; p.t = 2.5;
    } else if (p.e === 'desce') {
      const k = 1 - Math.max(0, p.t) / 2.5, e = 1 - Math.pow(1 - k, 2.1), o = p.para; p.x = mistura(o.x0, o.x, e); p.h = mistura(o.h0, o.h, e) + Math.sin(k * Math.PI) * 12;
      if (k >= 1) { p.e = 'chao'; p.base = o.h; p.h = o.h; p.q = 'olha'; p.t = 1; if (!o.h) espanta(p.x, p.y, 24, 0, 0, .5); }
    }
  }
}
function desenhaPomba(p) {
  if (p.e === 'longe') return;
  let n = p.q, bob = 0;
  if (p.e === 'chao') {
    if (p.passo > 0) { n = ['parada', 'passo1', 'parada', 'passo2'][Math.floor(p.f * 8) % 4]; }
    else if (n === 'bica') { n = (p.f * 1.7) % 1 < .55 ? 'bica' : 'parada'; } else if (n === 'dorme') bob = Math.sin(p.f * 2) * .02;
  } else if (p.e === 'voo') n = p.t < .1 ? 'salta' : ['asa1', 'asa2', 'asa3', 'asa2'][Math.floor(p.f * 15) % 4];
  else n = p.t > .9 ? (Math.floor(p.f * .8) % 2 ? 'plana' : ['asa1', 'asa2', 'asa3', 'asa2'][Math.floor(p.f * 10) % 4]) : ['asa1', 'asa2', 'asa3', 'asa2'][Math.floor(p.f * 15) % 4];
  const m = MAPA['pomba_' + n], r = m.r, k = .30 * escala(p.y), w = r[2] * k, h = r[3] * k * (1 + bob), x = p.x - cam, y = p.y - p.h, s = p.base ? 0 : sombraEm(p.x, p.y), l = mistura(1.05, .80, s);
  if (p.h < 150 && !p.base) sombraNoChao(p.x + p.h * .1, p.y + 1, 30 * escala(p.y) * (1 + p.h * .008), 10 * escala(p.y), .42 * (1 - p.h / 150));
  usar(TX.atlas); pinta(l, l * .95, l * .92, 1);
  const x0 = p.d < 0 ? x - (m.at[0] + r[2]) * k : x + m.at[0] * k;
  peca(TX.atlas, r, x0, y + m.at[1] * k, w, h, 0, 0, 0, p.d < 0);
}

/* ---------- fonte ---------- */
const gotas = [], brilhos = [];
const QUEDAS = []; for (let i = 0; i < 13; i++) { const a = mistura(-.10, 1.10, i / 12) * Math.PI; QUEDAS.push({ a, f: i * 2.7, w: 1 + .35 * Math.sin(i * 2.3) }); }
const quedasU = new Float32Array(26);
QUEDAS.forEach((q, i) => { quedasU[i * 2] = Math.cos(q.a) * .655; quedasU[i * 2 + 1] = Math.sin(q.a) * .655; });
function gota(x, y, vx, vy, r, chao, frente) { if (gotas.length < 460) gotas.push({ x, y, vx, vy, r, chao, frente, v: 1 }); }
let contaJato = 0;
function passoFonte(dt) {
  jato += (jatoAlvo - jato) * dt * 3.2; if (jatoAlvo > 0) jatoAlvo = Math.max(0, jatoAlvo - dt * .30);
  contaJato += dt * (95 + jato * 130);
  while (contaJato > 1) {
    contaJato--; const alt = 24 + jato * 96 + 5 * Math.sin(T * 3), g = 190, v = Math.sqrt(2 * g * alt) * rnd(.92, 1.03), ab = 6 + jato * 13;
    gota(fx(610) + rnd(-1.4, 1.4), fy(16), rnd(-ab, ab) + vento(300) * 5, -v, rnd(.8, 1.7), jato > .3 && rnd() < .5 ? fy(rnd(540, 680)) : fy(rnd(190, 236)), true);
  }
  for (const q of QUEDAS) if (rnd() < dt * (9 + jato * 14)) gota(fx(BACIA.x + Math.cos(q.a) * 327), fy(BACIA.y + Math.sin(q.a) * 77), rnd(-15, 15), -rnd(16, 40), rnd(.7, 1.5), fy(BACIA.y + Math.sin(q.a) * 77) + rnd(0, 4), Math.sin(q.a) > -.05);
  for (let i = gotas.length - 1; i >= 0; i--) { const g = gotas[i]; g.vy += 190 * dt; g.x += g.vx * dt; g.y += g.vy * dt; if (g.vy > 0 && g.y > g.chao) { gotas.splice(i, 1); } }
  if (rnd() < dt * 9) { const a = rnd(0, TAU), d = Math.sqrt(rnd()) * .93; brilhos.push({ x: fx(BACIA.x + Math.cos(a) * d * BACIA.rx), y: fy(BACIA.y + Math.sin(a) * d * BACIA.ry), t: 0, d: rnd(.35, .8), k: rnd(5, 11) }); }
  for (let i = brilhos.length - 1; i >= 0; i--) { brilhos[i].t += dt; if (brilhos[i].t > brilhos[i].d) brilhos.splice(i, 1); }
}
function fio(x0, y0, x1, y1, w0, w1, a, f, vel, n) { // fio de água caindo em arco
  usar(TX.jato); let px = x0, py = y0, pw = w0, pv = f - T * vel;
  const v = vento(300) * 3;
  for (let i = 1; i <= n; i++) {
    const k = i / n, x = mistura(x0, x1, k) + v * k * k + Math.sin(T * 7 + f * 3 + k * 5) * .35 * k, y = mistura(y0, y1, k * k * .86 + k * .14), w = mistura(w0, w1, k) * (1 + .10 * Math.sin(T * 9 + f + k * 9)), tv = f - T * vel + Math.sqrt(k) * 1.0;
    pinta(1, .97, .92, a * (.82 + .18 * k)); quad(px - pw - cam, py, px + pw - cam, py, x + w - cam, y, x - w - cam, y, 0, pv, 1, tv); px = x; py = y; pw = w; pv = tv;
  }
}
function desenhaFonte() {
  const r = MAPA.fonte.r, k = FONTE.k, x0 = fx(0) - cam, y0 = fy(0), w = 1220 * k, h = 970 * k;
  // sombra comprida no chão (bacia, coluna e taça) e o contato em volta da base
  const sombra = (dy, sw, sh, a) => { pinta(.26, .11, .21, a * (1 - noite), 0, 1); efeito('gota', FONTE.x + (dy > 60 ? 9 : 3) - cam, FONTE.y + dy, sw, sh); };
  sombra(52, 372, 150, .30); sombra(118, 78, 130, .20); sombra(164, 196, 78, .26);
  sombraNoChao(FONTE.x + 4, FONTE.y + 9, 350, 128, .62); sombraNoChao(FONTE.x + 2, FONTE.y + 14, 300, 92, .5);
  // quedas de trás, antes da pedra
  usar(TX.atlas, P_FONTE, (u) => { gl.uniform1f(u.u_noite, noite); gl.uniform1f(u.u_jato, jato); gl.uniform2fv(u.u_quedas, quedasU); });
  tinta[0] = 0; const o = nq * 4 * VF; quad(x0, y0, x0 + w, y0, x0 + w, y0 + h, x0, y0 + h, r[0] / TX.atlas.w, r[1] / TX.atlas.h, (r[0] + r[2]) / TX.atlas.w, (r[1] + r[3]) / TX.atlas.h);
  [[0, 0], [1220, 0], [1220, 970], [0, 970]].forEach((p, i) => { dados[o + i * VF + 4] = p[0]; dados[o + i * VF + 5] = p[1]; });
  descarrega();
  // pétalas boiando
  usar(TX.atlas);
  for (const p of naAgua) {
    const px = BACIA.x + Math.cos(p.a) * p.d * BACIA.rx, py = BACIA.y + Math.sin(p.a) * p.d * BACIA.ry; if (Math.abs(px - 610) < 150 && py < 620) continue;
    const m = MAPA[p.n].r, b = 7.2 * p.k, y = fy(py) + Math.sin(T * 2 + p.a * 5) * .5, al = suave(0, .5, p.t) * (1 - suave(31, 34, p.t));
    pinta(.02, .16, .22, .4 * al, 0, 1); peca(TX.atlas, m, fx(px) - cam + .8, y + 1.2, b, b * m[3] / m[2] * .55, .5, .5, Math.sin(p.r) * .6);
    pinta(1, .97, .92, al); peca(TX.atlas, m, fx(px) - cam, y, b, b * m[3] / m[2] * .55, .5, .5, Math.sin(p.r) * .6);
  }
  // espuma onde a água cai
  for (const q of QUEDAS) {
    const s = Math.sin(q.a); if (s < -.32) continue; const x = fx(BACIA.x + Math.cos(q.a) * 327) - cam + vento(300) * 3, y = fy(BACIA.y + s * 77);
    for (let i = 0; i < 2; i++) { const f = (T * 1.5 + q.f + i * .5) % 1; pinta(1, .97, .90, (1 - f) * .55, .4); efeito('anel', x, y, 6 + f * 23, (6 + f * 23) * .28); }
    pinta(1, .98, .94, .75, .2); efeito('halo', x, y - .5, 13 + 2 * Math.sin(T * 11 + q.f), 5.5);
  }
  // o topinho derrama na taça e a taça derrama na bacia
  for (let i = 0; i < 7; i++) { const a = mistura(.02, .98, i / 6) * Math.PI; fio(fx(610 + Math.cos(a) * 92), fy(122 + Math.sin(a) * 21), fx(610 + Math.cos(a) * 118), fy(214 + Math.sin(a) * 20), 1.0, 1.5, .72, i * .37, 1.9, 5); }
  for (const q of QUEDAS) {
    const c = Math.cos(q.a), s = Math.sin(q.a); if (s < -.32) continue;
    fio(fx(610 + c * 258), fy(224 + s * 64), fx(BACIA.x + c * 327), fy(BACIA.y + s * 77), 1.5 * q.w, 2.9 * q.w, .80, q.f, 1.35, 9);
    pinta(1, .92, .78, .55, .5); efeito('halo', fx(610 + c * 258) - cam, fy(224 + s * 64) + .5, 8 * q.w, 4);
  }
  // jato e respingos
  usar(TX.fx);
  for (const g of gotas) { const v = Math.hypot(g.vx, g.vy), a = Math.atan2(g.vy, g.vx); pinta(1, .97, .90, .82, .25); efeito('gota', g.x - cam, g.y, g.r * 2.4 + v * .035, g.r * 2.2, a); }
  for (const b of brilhos) { const k = Math.sin(b.t / b.d * Math.PI); pinta(1, .93, .72, k, 1); efeito('brilho', b.x - cam, b.y, b.k * k, b.k * k * .8, 0); }
}

/* ---------- varal de luzes, poste, banco, moitas ---------- */
const LAMPS = [];
function varal(x0, y0, x1, y1, barriga, n, f) {
  const p = []; const bal = Math.sin(T * 1.1 + f) * 5 + vento((x0 + x1) / 2) * 9;
  for (let i = 0; i <= 28; i++) { const k = i / 28, s = 4 * k * (1 - k); p.push([mistura(x0, x1, k) + s * bal, mistura(y0, y1, k) + s * barriga + s * Math.sin(T * 1.7 + k * 7 + f) * 1.6]); }
  usar(TX.fx); pinta(.20, .13, .16, .95);
  for (let i = 0; i < 28; i++) { const a = p[i], b = p[i + 1], d = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, nx = -(b[1] - a[1]) / d * .85, ny = (b[0] - a[0]) / d * .85; const e = E.fio; quad(a[0] - cam - nx, a[1] - ny, b[0] - cam - nx, b[1] - ny, b[0] - cam + nx, b[1] + ny, a[0] - cam + nx, a[1] + ny, e[0] / 512, e[1] / 512, (e[0] + e[2]) / 512, (e[1] + e[3]) / 512); }
  for (let i = 1; i <= n; i++) { const k = i / (n + 1) * 28, j = Math.floor(k), a = p[j], b = p[Math.min(28, j + 1)], x = mistura(a[0], b[0], k - j), y = mistura(a[1], b[1], k - j), ang = -vento(x) * .35 + Math.sin(T * 2.4 + i * 1.3) * .12; LAMPS.push({ x: x - Math.sin(ang) * 5, y: y + 5, ang, x0: x, y0: y, f: i * 1.7 + f }); }
}
function desenhaVaral() {
  LAMPS.length = 0; const g = naArvore(1010, 830), gx = g[0], gy = g[1];
  varal(gx, gy, POSTE.x, POSTE.y - POSTE.h + 22, 34, 7, 0); varal(POSTE.x, POSTE.y - POSTE.h + 22, 700, 196, 40, 7, 3);
  for (const l of LAMPS) { const q = mistura(.93, 1, noite); usar(TX.fx); pinta(1 * q, mistura(.80, .90, noite), mistura(.52, .58, noite), 1); peca(TX.fx, E.lampada, l.x0 - cam, l.y0, 7, 10.3, .5, .04, l.ang); }
}
function desenhaPoste() {
  const r = MAPA.poste.r, h = POSTE.h, w = h * r[2] / r[3], x = POSTE.x - cam, y = POSTE.y, u = [r[0] / TX.atlas.w, r[1] / TX.atlas.h, (r[0] + r[2]) / TX.atlas.w, (r[1] + r[3]) / TX.atlas.h];
  const inc = (POSTE.x - SOL.x) * .42; usar(TX.atlas); pinta(.24, .09, .20, .34 * (1 - noite), 0, 1, 0, 1.8);
  quad(x - w / 2 + inc, y + 128, x + w / 2 + inc, y + 128, x + w / 2, y - 3, x - w / 2, y - 3, u[0], u[1], u[2], u[3]);
  sombraNoChao(POSTE.x + 1, y - 1, 58, 17, .6);
  usar(TX.atlas); pinta(1.08, 1.0, .96, 1); peca(TX.atlas, r, x, y, w, h, .5, 1);
}
function desenhaBanco() {
  const r = MAPA.banco.r, w = BANCO.w, h = w * r[3] / r[2], x = BANCO.x - cam, y = BANCO.y;
  usar(TX.atlas); pinta(.24, .09, .20, .30 * (1 - noite), 0, 1, 0, 2.4);
  quad(x - w / 2 + 62, y + 58, x + w / 2 + 62, y + 44, x + w / 2, y - 12, x - w / 2, y - 24, r[0] / TX.atlas.w, r[1] / TX.atlas.h, (r[0] + r[2]) / TX.atlas.w, (r[1] + r[3]) / TX.atlas.h);
  sombraNoChao(BANCO.x - 4, y - 16, 138, 44, .55);
  usar(TX.atlas); pinta(1, .97, .95, 1); peca(TX.atlas, r, x, y, w, h, .5, 1);
}
const MOITAS = [[-14, 168, 0, 14], [146, 116, 1, 13], [398, 118, 0, 12], [470, 176, 1, 16], [606, 168, 0, 14]];
function balanco(x, w, h, forca, f) { return (u, v) => { const up = 1 - v, k = Math.pow(up, 1.4), vx = vento(x + u * w); const a = k * forca * (vx * 6 + Math.sin(T * 1.6 + u * 5 + f) * 1.6) + up * Math.sin(T * 2.6 + u * 13 + v * 9 + f) * .7 * forca; return [a, k * forca * Math.cos(T * 1.9 + u * 8 + f) * 1.0]; }; }
function desenhaMoitas() {
  usar(TX.atlas); const r = MAPA.moita.r, l = mistura(1, .92, noite);
  MOITAS.forEach((m, i) => { const w = m[1], h = w * r[3] / r[2], x = m[0] - w / 2, y = muroTopo(m[0]) + m[3] - h; pinta(l * 1.02, l * .98, l * .95, 1, 0, 0, .0004); malha(TX.atlas, r, x - cam, y, w, h, 8, 4, m[2], balanco(x, w, h, .75, i * 2.1)); });
}
function desenhaFrente() { // canteiros bem na frente, com outra profundidade
  usar(TX.atlas); const l = mistura(.97, .86, noite), P = 1.12;
  const e = MAPA.canto_e.r, d = MAPA.canto_d.r, we = 244, wd = 216, he = we * e[3] / e[2], hd = wd * d[3] / d[2];
  pinta(l, l * .95, l * .95, 1, 0, 0, .00045);
  const xe = -30 - cam * P, xd = VW + 22 - wd + (MUNDO - VW - cam) * P;
  malha(TX.atlas, e, xe, ALTO + 10 - he, we, he, 9, 8, 0, balanco(xe + cam, we, he, 1.5, 1));
  malha(TX.atlas, d, xd, ALTO + 10 - hd, wd, hd, 9, 8, 0, balanco(xd + cam, wd, hd, 1.5, 4));
}

/* ---------- céu ---------- */
const NUVENS = [['nuvem1', 250, 148, 178, 2.0, .95], ['nuvem2', 200, 520, 232, 2.6, .9], ['nuvem3', 210, 330, 118, 3.6, .8], ['nuvem4', 170, 690, 96, 3.2, .8], ['nuvem5', 300, 420, 262, 1.6, .7], ['nuvem5', 220, 40, 70, 4.2, .55]].map(n => ({ n: n[0], w: n[1], x: n[2], y: n[3], v: n[4], a: n[5] }));
function desenhaNuvens() {
  usar(TX.atlas);
  for (const n of NUVENS) { const r = MAPA[n.n].r, h = n.w * r[3] / r[2], volta = 1060; let x = (n.x + T * n.v * 1.6 + 200) % volta - 200; const l = mistura(1, .66, noite); pinta(l * 1.02, l * mistura(.98, .80, noite), l * mistura(.97, 1.12, noite), n.a * mistura(1, .62, noite), 0, 0, 0, 0); peca(TX.atlas, r, x - cam * .2, n.y + Math.sin(T * .2 + n.x) * 1.5, n.w, h, .5, 1); }
}

/* ---------- borboletas e vaga-lumes ---------- */
const BORB = [{ x: 150, y: 640, c: [1, .55, .62], f: 0, h: 60 }, { x: 430, y: 560, c: [1, .96, .86], f: 3, h: 74 }, { x: 520, y: 700, c: [.66, .78, 1], f: 6, h: 50 }];
function desenhaBorboletas() {
  if (noite > .95) return; usar(TX.fx);
  for (const b of BORB) {
    const t = T * .55 + b.f, x = b.x + Math.sin(t) * 74 + Math.sin(t * 2.7) * 18 - cam, y = b.y - b.h + Math.cos(t * 1.3) * 26 + Math.sin(T * 5 + b.f) * 3, vai = Math.cos(t) * 74 + Math.cos(t * 2.7) * 48, asa = Math.abs(Math.sin(T * 13 + b.f)) * .85 + .15, a = 1 - noite, e = E.asa, s = 11;
    pinta(b.c[0], b.c[1], b.c[2], a); const inc = vai > 0 ? .35 : -.35;
    peca(TX.fx, e, x, y, s * asa, s, 0, .5, inc); peca(TX.fx, e, x, y, s * asa * .8, s * .95, 1, .5, inc, true);
    sombraNoChao(x + cam, b.y + 6, 12, 4, .22 * a);
  }
}
const VAGA = []; for (let i = 0; i < 22; i++) VAGA.push({ x: rnd(10, 590), y: rnd(330, 800), f: rnd(0, 60), k: rnd(.6, 1.3), v: rnd(.25, .6) });
const posVaga = (g) => [g.x + Math.sin(T * g.v + g.f) * 34 + Math.sin(T * g.v * 2.3 + g.f) * 9, g.y + Math.cos(T * g.v * 1.4 + g.f) * 22, Math.pow(.5 + .5 * Math.sin(T * 1.5 * g.k + g.f), 2)];

/* ---------- marcas do toque ---------- */
const marcas = [], coracoes = [];
function desenhaMarcas() {
  for (let i = marcas.length - 1; i >= 0; i--) { const m = marcas[i], k = (T - m.t) / .7; if (k > 1) { marcas.splice(i, 1); continue; } const w = 14 + 40 * (1 - Math.pow(1 - k, 3)); pinta(1, .95, .78, (1 - k) * .85, .3); efeito('anel', m.x - cam, m.y, w, w * .42); }
}
function desenhaCoracoes() {
  for (let i = coracoes.length - 1; i >= 0; i--) { const c = coracoes[i], k = (T - c.t) / 1.5; if (k > 1) { coracoes.splice(i, 1); continue; } if (k < 0) continue; const s = 15 * Math.min(1, k * 6) * (1 - .3 * k); pinta(1, .36, .44, 1 - suave(.55, 1, k)); efeito('coracao', c.x + Math.sin(k * 7 + c.f) * 6 - cam, c.y - k * 46, s, s * .9, Math.sin(k * 6 + c.f) * .2); }
}

/* ---------- chão ---------- */
const CHAO_V = [[.165, 365.5], [.18, 372], [.49, 511], [.745, 640], [1, 862]];
function chaoY(v) { // perspectiva: o fundo mais deitado, a frente mais aberta
  for (let i = 0; i < CHAO_V.length - 1; i++) {
    const a = CHAO_V[i], b = CHAO_V[i + 1]; if (v > b[0] && i < CHAO_V.length - 2) continue;
    const m = (j) => { const p = CHAO_V[Math.max(0, j - 1)], n = CHAO_V[Math.min(CHAO_V.length - 1, j + 1)]; return (n[1] - p[1]) / (n[0] - p[0]); };
    const h = b[0] - a[0], t = (v - a[0]) / h, t2 = t * t, t3 = t2 * t; return (2 * t3 - 3 * t2 + 1) * a[1] + (t3 - 2 * t2 + t) * h * m(i) + (3 * t2 - 2 * t3) * b[1] + (t3 - t2) * h * m(i + 1);
  }
}
function desenhaChao() {
  usar(TX.chao, P_CHAO, (u) => { gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, TX.arvore.t); gl.uniform1i(u.u_arvore, 1); gl.uniform1f(u.u_noite, noite); gl.uniform1f(u.u_vento, vento(200)); gl.uniform3f(u.u_sol, SOL.x, SOL.y, 0); gl.uniform4f(u.u_copa, ARVORE.x, ARVORE.y, 1792 * ARVORE.k, 0); });
  const N = 34, x0 = -20, x1 = 620; let va = .165, ya = chaoY(va);
  for (let i = 1; i <= N; i++) { const v = mistura(.165, 1, i / N), y = chaoY(v), o = nq * 4 * VF; quad(x0 - cam, ya, x1 - cam, ya, x1 - cam, y, x0 - cam, y, 0, va, 1, v); [[x0, ya], [x1, ya], [x1, y], [x0, y]].forEach((p, j) => { dados[o + j * VF + 4] = p[0]; dados[o + j * VF + 5] = p[1]; }); va = v; ya = y; }
  descarrega();
}

/* ================= quadro ================= */
function telaCheia(P, extra) { nq = 0; usar(TX.fx, P, extra); pinta(1, 1, 1, 1); quad(0, 0, VW, 0, VW, ALTO, 0, ALTO, 0, 0, 1, 1); descarrega(); }
function para(a) { gl.bindFramebuffer(gl.FRAMEBUFFER, a ? a.f : null); gl.viewport(0, 0, a ? a.w : tela.width, a ? a.h : tela.height); texAtual = null; progAtual = null; extraU = null; }

function desenha() {
  if (!A_CENA) return;
  /* 1. cena */
  para(A_CENA);
  telaCheia(P_FUNDO, (u) => { gl.bindTexture(gl.TEXTURE_2D, TX.fundo.t); gl.uniform1f(u.u_cam, cam); gl.uniform1f(u.u_noite, noite); gl.uniform1f(u.u_vento, vento(300)); });
  desenhaNuvens(); desenhaMoitas(); desenhaArvore(); desenhaChao(); desenhaChaoPetalas(); desenhaMarcas();
  const fila = [[POSTE.y, desenhaPoste], [BANCO.y - 8, desenhaBanco], [FONTE.y, desenhaFonte], [tiro.y, desenhaTiro]];
  for (const p of pombas) if (p.h - p.base < 60) fila.push([p.base ? FONTE.y + 1 : p.y, () => desenhaPomba(p)]);
  for (const p of noAr) if (p.gy < FONTE.y) fila.push([p.gy, () => desenhaPetala(p)]);
  fila.sort((a, b) => a[0] - b[0]).forEach(f => f[1]());
  desenhaVaral(); desenhaBorboletas();
  for (const p of noAr) if (p.gy >= FONTE.y) desenhaPetala(p);
  for (const p of pombas) if (p.h - p.base >= 60) desenhaPomba(p);
  desenhaCoracoes(); desenhaFrente(); descarrega();

  /* 2. luz: ambiente + lâmpadas (metade da escala, para poder passar de 1) */
  para(A_LUZ); const n = noite; gl.clearColor(mistura(.5, .185, n), mistura(.5, .185, n), mistura(.5, .335, n), 1); gl.clear(gl.COLOR_BUFFER_BIT);
  const ly = POSTE.y - POSTE.h + 42;
  if (n > .01) {
    pinta(1, .66, .28, .34 * n, 1); efeito('halo', POSTE.x - cam, ly + 20, 190, 230); pinta(1, .72, .40, .55 * n, 1); efeito('halo', POSTE.x - cam, POSTE.y + 22, 470, 190);
    pinta(1, .74, .42, .20 * n, 1); efeito('halo', 300 - cam, 640, 900, 420);
    for (const l of LAMPS) { pinta(1, .62, .26, .16 * n, 1); efeito('halo', l.x - cam, l.y + 6, 70, 70); }
    pinta(.35, .95, 1, .42 * n, 1); efeito('halo', FONTE.x - cam, fy(570), 300, 150); pinta(.5, .95, 1, .30 * n, 1); efeito('halo', FONTE.x - cam, fy(230), 130, 110);
    for (const g of VAGA) { const p = posVaga(g); pinta(.85, 1, .45, .26 * n * p[2], 1); efeito('halo', p[0] - cam, p[1], 40, 34); }
  }
  descarrega();

  /* 3. brilho do que é muito claro */
  para(A_B1); telaCheia(P_FILTRO, (u) => { gl.bindTexture(gl.TEXTURE_2D, A_CENA.t); gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, A_LUZ.t); gl.uniform1i(u.u_luz, 1); gl.uniform2f(u.u_px, 1 / A_B1.w, 1 / A_B1.h); gl.uniform1f(u.u_corte, .84); });
  for (let i = 0; i < 3; i++) { const k = i + 1;
    para(A_B2); telaCheia(P_FILTRO, (u) => { gl.bindTexture(gl.TEXTURE_2D, A_B1.t); gl.uniform2f(u.u_px, 1 / A_B2.w, 1 / A_B2.h); gl.uniform2f(u.u_dir, k / A_B2.w, 0); gl.uniform1f(u.u_corte, 0); });
    para(A_B1); telaCheia(P_FILTRO, (u) => { gl.bindTexture(gl.TEXTURE_2D, A_B2.t); gl.uniform2f(u.u_px, 1 / A_B1.w, 1 / A_B1.h); gl.uniform2f(u.u_dir, 0, k / A_B1.h); gl.uniform1f(u.u_corte, 0); });
  }

  /* 4. junta tudo e acende os pontos de luz */
  para(null);
  telaCheia(P_FINAL, (u) => { [A_CENA, A_LUZ, A_B1].forEach((a, i) => { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, a.t); }); gl.uniform1i(u.u_cena, 0); gl.uniform1i(u.u_luz, 1); gl.uniform1i(u.u_brilho, 2); gl.uniform2f(u.u_px, 1 / tela.width, 1 / tela.height); gl.uniform2f(u.u_solv, 178.7 - cam * .24, 294); gl.uniform1f(u.u_noite, noite); gl.uniform1f(u.u_vento, vento(200)); });
  const aceso = .16 + .84 * n;
  for (const l of LAMPS) { const c = .85 + .15 * Math.sin(T * 3 + l.f); pinta(1, .66, .28, aceso * .74 * c, mistura(1, .5, n)); efeito('halo', l.x - cam, l.y + 3, 32 + 12 * n, 32 + 12 * n); }
  if (n > .01) { const c = 1 + .03 * Math.sin(T * 9); pinta(1, .62, .24, .80 * n * c, .42); efeito('halo', POSTE.x - cam, ly, 150, 160); pinta(1, .95, .80, .9 * n, 1); efeito('halo', POSTE.x - cam, ly, 34, 46);
    for (const g of VAGA) { const p = posVaga(g); pinta(.86, 1, .42, n * p[2] * .85, 1); efeito('halo', p[0] - cam, p[1], 17 * g.k); pinta(1, 1, .8, n * p[2], 1); efeito('halo', p[0] - cam, p[1], 5); } }
  descarrega();
}

/* ================= passo ================= */
let proxPetala = 0;
function passo(dt) {
  T += dt;
  noite += entre(noiteAlvo - noite, -dt * .55, dt * .55);
  proximaRajada -= dt; if (proximaRajada <= 0) { soprar(rnd(.55, 1)); proximaRajada = rnd(8, 14); }
  passoCachos(dt);
  proxPetala -= dt * (.8 + rajadaEm(200) * 7); if (proxPetala <= 0) { soltaDaCopa(1); proxPetala = calmo ? .8 : .22; }
  passoPetalas(dt); passoTiro(dt); passoPombas(dt); passoFonte(dt);
  if (!arrasto) { cam += camV * dt; camV *= Math.exp(-dt * 4.2); }
  const max = Math.max(0, MUNDO - VW); if (cam < 0) { cam += -cam * Math.min(1, dt * 12); camV *= .8; } if (cam > max) { cam += (max - cam) * Math.min(1, dt * 12); camV *= .8; }
}

/* ================= toque ================= */
let arrasto = null;
const noMundo = (e) => { const b = tela.getBoundingClientRect(); return [(e.clientX - b.left) / S, (e.clientY - b.top) / S]; };
tela.addEventListener('pointerdown', (e) => { const p = noMundo(e); arrasto = { id: e.pointerId, x0: p[0], y0: p[1], x: p[0], t: performance.now(), tt: performance.now(), andou: false }; camV = 0; try { tela.setPointerCapture(e.pointerId); } catch (_) { } });
tela.addEventListener('pointermove', (e) => {
  if (!arrasto || e.pointerId !== arrasto.id) return; const p = noMundo(e), t = performance.now();
  if (!arrasto.andou && Math.hypot(p[0] - arrasto.x0, p[1] - arrasto.y0) > 9) { arrasto.andou = true; arrasto.x = p[0]; }
  if (arrasto.andou) { let d = arrasto.x - p[0]; const max = Math.max(0, MUNDO - VW); if (cam < 0 || cam > max) d *= .35; cam += d; const v = d / Math.max(.004, (t - arrasto.tt) / 1000); camV = mistura(camV, v, .4); arrasto.x = p[0]; arrasto.tt = t; }
});
function solte(e) { if (!arrasto || e.pointerId !== arrasto.id) return; const a = arrasto; arrasto = null; if (a.andou) { if (performance.now() - a.tt > 90) camV = 0; camV = entre(camV, -900, 900); return; } if (e.type === 'pointerup' && performance.now() - a.t < 600) toca(a.x0 + cam, a.y0); }
tela.addEventListener('pointerup', solte); tela.addEventListener('pointercancel', solte);
tela.addEventListener('keydown', (e) => { if (e.key === 'ArrowLeft') camV = -260; else if (e.key === 'ArrowRight') camV = 260; else if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); toca(ARVORE.x + 200, 120); } });

function toca(x, y) {
  toques++; if (toques >= 3) dica.classList.remove('visivel');
  for (const p of pombas) if (p.e === 'chao' && Math.hypot(x - p.x, y - (p.y - p.h - 10)) < 20) { voa(p, x < p.x ? 1 : -1); return 'pomba'; }
  const e = escala(tiro.y);
  if (Math.abs(x - tiro.x) < 36 * e && y < tiro.y + 8 && y > tiro.y - 88 * e) {
    tiroFaz('bark'); tiro.pulo = 1; for (let i = 0; i < 3; i++) coracoes.push({ x: tiro.x + rnd(-16, 16), y: tiro.y - 74 * e, t: T + i * .16, f: rnd(0, 6) }); return 'tiro';
  }
  if (Math.abs(x - POSTE.x) < 30 && y > POSTE.y - POSTE.h - 12 && y < POSTE.y + 8) { noiteAlvo = noiteAlvo ? 0 : 1; return 'poste'; }
  if (Math.abs(x - FONTE.x) < 128 && y > fy(-20) && y < fy(980) && (y > fy(430) || Math.abs(x - FONTE.x) < 64)) {
    jatoAlvo = 1.25; pombas.forEach(p => { if (p.base && p.e === 'chao') voa(p, p.x > 300 ? 1 : -1); });
    if (!tiro.clip || tiro.clip !== 'bark') tiroVai(tiro.x < 300 ? 196 : 404, 604, true, 'bark'); return 'fonte';
  }
  if (y < 330 && x < ARVORE.x + 400) { soprar(1.7); proximaRajada = rnd(9, 14); soltaDaCopa(46, true); return 'arvore'; }
  if (y > muroPe(x)) { const p = livre(x, y); marcas.push({ x: p[0], y: p[1], t: T }); tiroVai(p[0], p[1], Math.hypot(p[0] - tiro.x, p[1] - tiro.y) > 120, sorteia(['wag', 'sit', 'wag'])); return 'chao'; }
  soprar(.9); return 'ceu';
}

/* ================= tamanho e relógio ================= */
const NITIDEZ_MAX = JOGO ? 2.25 : 3; // dentro do jogo a memória do celular é dividida com ele
function medir() {
  if (acabou) return;
  const lw = innerWidth, lh = innerHeight; H = lh; W = Math.min(lw, Math.floor(lh * MUNDO / ALTO)); S = H / ALTO; VW = W / S;
  tela.style.width = W + 'px'; tela.style.height = H + 'px';
  dpr = Math.min(window.devicePixelRatio || 1, NITIDEZ_MAX) * nitidez; const w = Math.max(2, Math.round(W * dpr)), h = Math.max(2, Math.round(H * dpr));
  if (tela.width === w && tela.height === h && A_CENA) return;
  tela.width = w; tela.height = h; [A_CENA, A_LUZ, A_B1, A_B2].forEach(a => a && a.solta());
  A_CENA = alvo(w, h); const q = [Math.ceil(w / 4), Math.ceil(h / 4)]; A_LUZ = alvo(q[0], q[1]); A_B1 = alvo(q[0], q[1]); A_B2 = alvo(q[0], q[1]);
  cam = entre(cam, 0, Math.max(0, MUNDO - VW));
}
addEventListener('resize', medir);
let antes = 0, manual = false; const medidas = [];
function roda(agora) {
  if (manual) return; requestAnimationFrame(roda);
  const real = (agora - antes) / 1000; antes = agora; if (real > .5) { return; }
  let dt = Math.min(real, .05); while (dt > 0) { const p = Math.min(dt, 1 / 60); passo(p); dt -= p + 1e-6; }
  desenha();
  // aparelho apertado: baixa a nitidez aos poucos em vez de engasgar
  medidas.push(real); if (medidas.length === 90) { const m = medidas.slice().sort()[60]; medidas.length = 0; if (m > .0235 && dpr > 1.3) { nitidez *= .84; medir(); } }
}

// Devolve na hora a memória de vídeo: só tirar o quadro da página deixa isso para quando o navegador quiser.
let acabou = false;
function acaba() {
  if (acabou) return;
  acabou = true; manual = true;
  Object.values(TX).forEach(x => gl.deleteTexture(x.t)); [A_CENA, A_LUZ, A_B1, A_B2].forEach(a => a && a.solta()); A_CENA = null;
  const solta = gl.getExtension('WEBGL_lose_context'); if (solta) solta.loseContext();
  tela.width = tela.height = 1;
}

// ImageBitmap é o único jeito de soltar um desenho aberto na hora: com <img>, 55 MB por visita ficavam com o navegador.
const bitmap = async (endereco) => createImageBitmap(await (await fetch(endereco)).blob(), { premultiplyAlpha: 'premultiply' });

async function abreDesenho(endereco, solto) {
  if (solto) { try { return await bitmap(endereco); } catch (_) { /* a página não deixa buscar: vai pelo jeito antigo */ } }
  const i = new Image(); i.src = endereco; await i.decode();
  return i;
}

// Há navegador que erra a transparência do ImageBitmap (borda clara em volta das peças). Um ponto branco meio transparente
// tira a dúvida: já multiplicado, ele chega à placa de vídeo com a cor na metade.
async function aceitaSolto() {
  try {
    const c = document.createElement('canvas'); c.width = c.height = 2;
    const g = c.getContext('2d'); g.fillStyle = 'rgba(255,255,255,.5)'; g.fillRect(0, 0, 2, 2);
    const ponto = await bitmap(c.toDataURL()), x = textura(ponto), lido = new Uint8Array(4), alvo = gl.createFramebuffer();
    ponto.close();
    gl.bindFramebuffer(gl.FRAMEBUFFER, alvo);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, x.t, 0);
    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, lido);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.deleteFramebuffer(alvo); gl.deleteTexture(x.t);
    return Math.abs(lido[0] - 128) < 8 && Math.abs(lido[3] - 128) < 8;
  } catch (_) { return false; }
}

async function abrir() {
  // Um desenho por vez: aberto, entregue à placa de vídeo e solto. Todos abertos juntos estouravam a memória do iPhone.
  const solto = await aceitaSolto();
  for (const nome of ['fundo', 'chao', 'arvore', 'atlas', 'tiro']) {
    const i = await abreDesenho(ARTE[nome], solto);
    if (acabou) return;
    TX[nome] = textura(i, false, ARTE.tamanho && ARTE.tamanho[nome]);
    if (nome === 'arvore') { const c = document.createElement('canvas'); c.width = c.height = 40; const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(i, 0, 0, 40, 40); const d = g.getImageData(0, 0, 40, 40).data; copaMini = new Float32Array(1600); for (let j = 0; j < 1600; j++) copaMini[j] = d[j * 4 + 3] / 255; }
    if (i.close) i.close(); else i.removeAttribute('src');
    ARTE[nome] = null;
    await new Promise(requestAnimationFrame);
    if (acabou) return;
  }
  TX.fx = textura(desenhoEfeitos()); TX.jato = textura(desenhoJato(), true);
  medir(); cam = entre(88, 0, MUNDO - VW); semeiaChao(); passoCachos(1 / 60);
  for (let i = 0; i < 240; i++) passo(1 / 60); // a cena já abre em movimento
  desenha(); espera.classList.add('fim'); tela.classList.add('pronta');
  if (!JOGO || JOGO.dica) { dica.textContent = 'Toque no chão, na árvore, na fonte e no poste'; setTimeout(() => dica.classList.add('visivel'), 1200); setTimeout(() => dica.classList.remove('visivel'), 11000); }
  if (!manual) requestAnimationFrame((t) => { antes = t; requestAnimationFrame(roda); });
  window.PRACA.pronta = true; if (JOGO) JOGO.pronta();
}
tela.addEventListener('webglcontextlost', (e) => { if (acabou) return; e.preventDefault(); if (JOGO) JOGO.falhou(); else location.reload(); });
if (JOGO) addEventListener('keydown', (e) => { if (e.key === 'Escape') JOGO.sair(); });
// Para conferir e filmar quadro a quadro.
window.PRACA = { pronta: false, acaba, parar() { manual = true; }, avancar(s) { for (let i = Math.round(s * 60); i > 0; i--) passo(1 / 60); desenha(); }, toca, camera(x) { if (x !== undefined) { cam = x; camV = 0; } return cam; }, tiro, pombas, estado: () => ({ T, noite, jato, cam, dpr, VW, ar: noAr.length, chao: noChao.length, gotas: gotas.length }) };
abrir().catch((e) => { if (JOGO) { console.error(e); JOGO.falhou(); return; } espera.classList.remove('fim'); espera.textContent = 'Não consegui abrir a cena: ' + e.message; console.error(e); });
})();
