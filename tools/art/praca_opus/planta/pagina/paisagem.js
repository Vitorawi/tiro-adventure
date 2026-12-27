// A paisagem em volta da praça: uma pintura só, atrás de tudo, que a placa de vídeo põe para andar.
// O rio corre, a cachoeira cai, as copas vão com o mesmo vento da praça, as nuvens passam e a serra fica mais longe.
const ARTE_PAISAGEM = {};
for (const n of ["alto", "baixo", "ceu", "mapa"]) {
  const t = ARTE_PAISAGEM[n] = new T.Texture(), im = new Image(); t.generateMipmaps = true; t.minFilter = T.LinearMipmapLinearFilter; t.anisotropy = n === "alto" ? 4 : 2;
  im.src = PAISAGEM[n]; ESPERA.push(im.decode().then(() => { t.image = im; t.needsUpdate = true; }));
}
// a pintura em unidades da tela: x de -1200 a 1200, y de 2950 (céu) a -2059 (rio lá embaixo)
const VALE = { x: 1200, topo: 2950, pe: -2059, sol: [-665, 2381], cachoeira: [705, 1405, 1700], chamines: [[-880, 1815], [-555, 1776], [-626, -845]] };
// quanto a serra acompanha a câmera: é isso que faz ela parecer longe
// a metade de baixo começa um pouco antes do meio, para as duas se emendarem
const METADE_DE_BAIXO = 1860 / 3840;
const LONGE = `uniform vec2 uCam; vec2 longe(vec2 p){ float d=smoothstep(1150.,2300.,p.y); return p+vec2(uCam.x*.22,(uCam.y-900.)*.1)*d; }`;

class Paisagem {
  // o que o gramado cobre por inteiro não precisa ser pintado por baixo dele: tampado(q) diz se um ponto da tela está coberto
  recortar(tampado) {
    const g = this.pintura, p = g.attributes.position, ix = g.index.array, fica = [];
    for (let i = 0; i < ix.length; i += 3) {
      const v = [0, 1, 2].map(k => [p.getX(ix[i + k]), p.getY(ix[i + k])]); let some = v.every(q => q[1] < 1140);
      for (let a = 0; some && a <= 8; a++) for (let b = 0; some && a + b <= 8; b++) { const c = 8 - a - b; some = tampado((v[0][0] * a + v[1][0] * b + v[2][0] * c) / 8, (v[0][1] * a + v[1][1] * b + v[2][1] * c) / 8); }
      if (!some) fica.push(ix[i], ix[i + 1], ix[i + 2]);
    }
    g.setIndex(fica); return fica.length / ix.length;
  }
  constructor(s, X, Y) {
    Object.assign(this, { X, Y }); const base = this.uni = { uT: LUZ.uT, uRaj: LUZ.uRaj, uCam: { value: new T.Vector2() }, uNoite: { value: 0 }, uX: { value: X }, uY: { value: Y } };
    const por = (g, m, ordem) => { const o = new T.Mesh(g, m); o.frustumCulled = false; o.renderOrder = ordem; s.add(o); return o; }, NO_LUGAR = `gl_Position=projectionMatrix*viewMatrix*vec4(uX*q.x+uY*q.y,1.);`;
    // ---------- a pintura ----------
    const N = 24, M = 80, p = [], uv = [], rio = [], ix = [], meioRio = y => { const l = PAISAGEM.rio; for (let i = 1; i < l.length; i++) if (y >= l[i][0]) { const k = (y - l[i][0]) / (l[i - 1][0] - l[i][0]); return l[i][1] + (l[i - 1][1] - l[i][1]) * Math.min(1, k); } return l[l.length - 1][1]; };
    for (let j = 0; j <= M; j++) for (let i = 0; i <= N; i++) { const u = i / N, v = j / M, y = VALE.topo + (VALE.pe - VALE.topo) * v; p.push(-VALE.x + 2 * VALE.x * u, y, 0); uv.push(u, 1 - v); rio.push(meioRio(y)); }
    for (let j = 0; j < M; j++) for (let i = 0; i < N; i++) { const a = j * (N + 1) + i; ix.push(a, a + N + 1, a + 1, a + 1, a + N + 1, a + N + 2); }
    const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(p, 3)); g.setAttribute("uv", new T.Float32BufferAttribute(uv, 2)); g.setAttribute("rio", new T.Float32BufferAttribute(rio, 1)); g.setIndex(ix); this.pintura = g;
    por(g, new T.ShaderMaterial({
      uniforms: { ...base, alto: { value: ARTE_PAISAGEM.alto }, baixo: { value: ARTE_PAISAGEM.baixo }, ceu: { value: ARTE_PAISAGEM.ceu }, mapa: { value: ARTE_PAISAGEM.mapa } }, depthTest: false, depthWrite: false,
      vertexShader: `attribute float rio; uniform vec3 uX,uY; varying vec2 vUv,vP; varying float vRio; ${LONGE} void main(){ vUv=uv; vP=position.xy; vRio=rio; vec2 q=longe(position.xy); ${NO_LUGAR} }`,
      fragmentShader: `uniform sampler2D alto,baixo,ceu,mapa; uniform float uT,uNoite; uniform vec2 uRaj[3]; varying vec2 vUv,vP; varying float vRio;
        float azar(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
        float nevoa(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(azar(i),azar(i+vec2(1,0)),f.x),mix(azar(i+vec2(0,1)),azar(i+vec2(1,1)),f.x),f.y); }
        // a pintura em duas metades: a de cima tem o dobro de pontos
        vec3 pinta(vec2 u){ float v=1.-u.y; vec3 a=texture2D(alto,vec2(u.x,1.-v*2.)).rgb, b=texture2D(baixo,vec2(u.x,1.-(v-${METADE_DE_BAIXO})/${(1 - METADE_DE_BAIXO)})).rgb; return mix(a,b,smoothstep(.487,.498,v)); }
        // as nuvens sozinhas: a pintura menos o céu limpo. Vão embora por um lado e voltam pelo outro, espelhadas, sem emenda
        vec3 limpo(vec2 u){ return texture2D(ceu,vec2(u.x,1.-(1.-u.y)*3840./520.)).rgb; }
        vec3 nuvem(vec2 p){ float x=abs(mod(p.x+1200.,4800.)-2400.); vec2 u=vec2(1.-x/2400.,(p.y+2059.)/5009.);
          float k=smoothstep(.06,.3,texture2D(mapa,u).b)*smoothstep(105.,150.,length(vec2(u.x*2400.-1200.,p.y)-vec2(${VALE.sol.map(v => v + ".").join(",")})))*smoothstep(2940.,2925.,p.y);
          return (pinta(u)-limpo(u))*k; }
        void main(){
          vec3 m=texture2D(mapa,vUv).rgb; vec2 P=vP, K=vec2(1./2400.,1./5009.), S=P-vec2(${VALE.sol.map(v => v + ".").join(",")}); float ds=length(S);
          vec3 c;
          if(m.b>.02&&P.y>2200.){ // céu: o fundo fica, o sol também, e as nuvens passam em duas alturas, cada uma no seu passo
            c=limpo(vUv)+(azar(P)-.5)*.008; float disco=smoothstep(97.,93.,ds); c=mix(c,vec3(1.,.95,.60),disco);
            vec2 onda=vec2(5.*sin(uT*.21+P.y*.02),3.*sin(uT*.27+P.x*.011));
            vec3 perto_=nuvem(P+onda+vec2(-uT*13.,0.)), alta=nuvem(vec2(P.x*1.7+900.-uT*9.,2950.-(2950.-P.y)*1.45+onda.y));
            c+=(perto_+alta*.55*(1.-min(1.,length(perto_)*5.)))*(1.-disco*.45);
            c=mix(pinta(vUv),c,smoothstep(.02,.14,m.b));
            float luz=dot(c,vec3(.3,.59,.11)); vec3 n=mix(vec3(.98,.70,.62),vec3(.50,.52,.60),smoothstep(2230.,2800.,P.y))+(luz-.68)*.35*smoothstep(150.,420.,ds);
            c=mix(c,n,uNoite*max(smoothstep(.02,.3,m.b),smoothstep(.52,.68,luz)));
          } else {
            float r=0.; for(int i=0;i<3;i++){ float d=uRaj[i].x-(P.x+700.)/430.; r+=uRaj[i].y*(d<0.?exp(d*3.2):exp(-d*.95)); }
            float perto=1.-smoothstep(1100.,2100.,P.y)*.5, onda=.5+.5*sin(P.x*.0052+P.y*.0021-uT*.62+sin(P.x*.0017)*2.), rajada=onda*onda*onda; vec2 d=vec2(0.);
            d+=m.g*perto*(.8+r*1.6+rajada*1.7)*vec2(1.7*sin(uT*1.5-P.x*.013+P.y*.021)+.8*sin(uT*3.1+P.x*.043-P.y*.037),.8*sin(uT*1.9+P.x*.031));
            // rio: riscos de luz que descem com a corrente; na cachoeira, mais depressa e mais juntos
            float q=m.r*smoothstep(1395.,1440.,P.y)*step(P.y,1730.), l=P.x-vRio;
            d+=m.r*vec2(2.6*sin(uT*2.1+P.y*.05+l*.04),1.6*sin(uT*1.7+l*.07));
            c=pinta(vUv+d*K);
            if(m.r>.03){
              float v=P.y+uT*mix(62.,330.,q), e=mix(16.,7.,q), w=nevoa(vec2(l/e+sin(v*.011)*1.1,v/mix(74.,96.,q))), w2=nevoa(vec2(l/(e*.62)+7.,(v+uT*20.)/52.+3.));
              float risco=smoothstep(.62,.86,w)*.6+smoothstep(.76,.94,w2)*.7, brilho=pow(nevoa(vec2(P.x/6.,P.y/4.)+vec2(uT*.9,-uT*.6)),9.);
              c+=m.r*(vec3(.55,.62,.5)*risco*mix(.42,.75,q)+vec3(1.,.9,.62)*brilho*1.3*(1.-uNoite*.5)); c*=1.-m.r*.1*smoothstep(.45,.15,w);
            }
            c*=1.+m.g*perto*(.05*sin(uT*1.6-P.x*.012)+.14*min(r,1.)*(.5+.5*sin(uT*2.3+P.x*.02))+.13*rajada*(1.-uNoite*.6));
            // sombra de nuvem passeando pelos morros
            float o=smoothstep(.46,.74,nevoa(vec2(P.x/520.-uT*.055,P.y/240.+3.))); c*=mix(vec3(1.),vec3(.74,.71,.88),o*smoothstep(1050.,1450.,P.y)*(1.-uNoite)*.75);
          }
          // à noite a água e as serras perdem a cor de tarde
          { float q=dot(c,vec3(.3,.59,.11)); c=mix(c,vec3(q)*vec3(.92,.95,1.05),uNoite*max(m.r*.62,smoothstep(1750.,2250.,P.y)*(1.-smoothstep(.0,.2,m.b))*.45)); }
          // bruma dourada entre as serras e raios do sol
          float b=smoothstep(1880.,2060.,P.y)*(1.-smoothstep(2120.,2330.,P.y)), z=nevoa(vec2(P.x/330.-uT*.075,P.y/95.+.3*sin(uT*.1)))*.6+nevoa(vec2(P.x/140.+uT*.1,P.y/60.+9.))*.4;
          c=mix(c,mix(vec3(1.,.83,.70),vec3(.60,.62,.95),uNoite),b*smoothstep(.34,.8,z)*.72);
          float g=atan(S.y,S.x), raio=nevoa(vec2(g*5.+uT*.09,1.))*.6+nevoa(vec2(g*11.-uT*.13,4.))*.4;
          c+=(1.-uNoite)*(vec3(1.,.66,.26)*exp(-ds/330.)*(.30+.05*sin(uT*.8))+vec3(1.,.72,.34)*smoothstep(.42,.85,raio)*exp(-ds/640.)*smoothstep(80.,170.,ds)*.34);
          gl_FragColor=vec4(c,1.); }`,
    }), -10);

    // ---------- bolinhas macias: fumaça das chaminés e o vapor da cachoeira; pássaros ao longe ----------
    // cada uma nasce, sobe e some sozinha, sem conta nenhuma no processador
    const quadros = (l, atr) => { const a = Object.fromEntries(atr.map(([n]) => [n, []])), c = [], ii = []; l.forEach((o, i) => { for (const [x, y] of [[-1, 1], [1, 1], [-1, -1], [1, -1]]) { c.push(x, y); for (const [n] of atr) a[n].push(...o[n]); } ii.push(i * 4, i * 4 + 2, i * 4 + 1, i * 4 + 2, i * 4 + 3, i * 4 + 1); });
      const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(c.flatMap((v, i) => i % 2 ? [v, 0] : [v]), 3)); for (const [n, k] of atr) g.setAttribute(n, new T.Float32BufferAttribute(a[n], k)); g.setIndex(ii); return g; };
    const sopros = []; VALE.chamines.forEach(([x, y], i) => { const k = i === 2 ? 1.5 : .8; for (let j = 0; j < 9; j++) sopros.push({ de: [x, y, j / 9, 9 + i], jeito: [58 * k, 210 * k, 40 * k, .34] }); });
    const [cx, cy] = VALE.cachoeira; for (let j = 0; j < 12; j++) sopros.push({ de: [cx + (j % 4 - 1.5) * 34, cy + 6 + (j % 3) * 8, j / 12, 3.2 + j % 3 * .5], jeito: [(j % 4 - 1.5) * 26, 62, 46, .42] });
    por(quadros(sopros, [["de", 4], ["jeito", 4]]), new T.ShaderMaterial({ uniforms: base, transparent: true, depthTest: false, depthWrite: false,
      vertexShader: `attribute vec4 de,jeito; uniform vec3 uX,uY; uniform float uT; varying vec2 vC; varying float vA; ${LONGE} void main(){ vC=position.xy; float k=fract(uT/de.w+de.z); vA=jeito.w*sin(min(1.,k*1.12)*3.1416)*(1.-k*.4); vec2 q=longe(de.xy)+vec2(jeito.x*k*k+sin(uT*.7+de.z*19.)*7.*k,jeito.y*k)+position.xy*jeito.z*(.28+.72*k); ${NO_LUGAR} }`,
      fragmentShader: `uniform float uNoite; varying vec2 vC; varying float vA; void main(){ float a=1.-smoothstep(.1,1.,length(vC)); gl_FragColor=vec4(mix(vec3(1.,.95,.88),vec3(.7,.75,.95),uNoite),a*vA); }` }), -9);
    // bandos: atravessam o vale em curva, batendo as asas e planando
    const p2 = [], q2 = [], f2 = [], i2 = []; let nb = 0; const bando = (n, y, tam, v, f) => { for (let i = 0; i < n; i++) { const l = Math.ceil(i / 2) * (i % 2 ? 1 : -1), a = [-Math.abs(l) * tam * 2.4, y - l * tam * 1.5, tam * (.88 + i % 3 * .1), v], b = nb * 5; nb++; for (const [x, z] of [[-1, 1], [-.18, .1], [0, -.32], [.18, .1], [1, 1]]) { p2.push(x, z, 0); q2.push(...a); f2.push(f, i * .7); } i2.push(b, b + 2, b + 1, b + 1, b + 2, b + 3, b + 3, b + 2, b + 4); } };
    bando(5, 2250, 15, 46, 0); bando(3, 1600, 19, 58, .55); bando(4, 2560, 12, -38, .3);
    const g2 = new T.BufferGeometry(); g2.setAttribute("position", new T.Float32BufferAttribute(p2, 3)); g2.setAttribute("de", new T.Float32BufferAttribute(q2, 4)); g2.setAttribute("fase", new T.Float32BufferAttribute(f2, 2)); g2.setIndex(i2);
    por(g2, new T.ShaderMaterial({ uniforms: base, transparent: true, depthTest: false, depthWrite: false, side: T.DoubleSide,
      vertexShader: `attribute vec4 de; attribute vec2 fase; uniform vec3 uX,uY; uniform float uT; ${LONGE} void main(){ float L=3400., k=fract(uT*abs(de.w)/L+fase.x), s=sign(de.w), x=s*(k*L-L*.5+de.x); float bate=sin(uT*7.5+fase.y)*smoothstep(-.35,.4,sin(uT*.6+fase.y*.25+fase.x*9.));
        vec2 q=longe(vec2(x,de.y+sin(x*.0028+fase.x*7.)*60.+sin(uT*1.1+fase.y)*4.))+vec2(position.x*(1.-.22*abs(bate)),position.y*(position.y>.5?.18+.85*bate:1.)*.62)*de.z; ${NO_LUGAR} }`,
      fragmentShader: `uniform float uNoite; void main(){ gl_FragColor=vec4(.36,.20,.27,.82*(1.-uNoite)); }` }), -8);

    // ---------- noite: estrelas, lua e janelas acesas, por cima do véu ----------
    const luzes = [], sorteia = (() => { let n = 11; return () => (n = (n * 16807) % 2147483647) / 2147483647; })();
    for (let i = 0; i < 90; i++) luzes.push({ de: [-1230 + 2460 * sorteia(), 2470 + 520 * Math.pow(sorteia(), .8), 4 + 7 * Math.pow(sorteia(), 3), sorteia() * 6.3], tom: [.92, .95, 1, .5 + .5 * sorteia()] });
    luzes.push({ de: [330, 2660, 64, -1], tom: [1, .96, .82, 1] }, { de: [330, 2660, 300, 0], tom: [.55, .65, 1, .28] });
    for (const [x, y, r] of [[-407, 1822, 34], [-407, 1822, 11], [-565, 1690, 22], [-540, 1688, 9], [-250, 1675, 24], [-262, 1676, 9], [-292, 1672, 8], [-843, -1090, 62], [-852, -1080, 18], [-790, -1172, 15], [-680, -1090, 54], [-655, -1190, 18], [-540, -1140, 15]]) luzes.push({ de: [x, y, r, 40 + x % 7], tom: [1, .72, .34, r > 21 ? .42 : .95] });
    this.noite = por(quadros(luzes, [["de", 4], ["tom", 4]]), new T.ShaderMaterial({ uniforms: base, transparent: true, depthTest: false, depthWrite: false, blending: T.AdditiveBlending,
      vertexShader: `attribute vec4 de,tom; uniform vec3 uX,uY; varying vec2 vC; varying vec4 vT; varying float vF; ${LONGE} void main(){ vC=position.xy; vT=tom; vF=de.w; vec2 q=longe(de.xy)+position.xy*de.z; ${NO_LUGAR} }`,
      fragmentShader: `uniform float uT,uNoite; varying vec2 vC; varying vec4 vT; varying float vF; void main(){ float d=length(vC),a;
        if(vF<0.) a=smoothstep(1.,.93,d)*(1.-.10*smoothstep(.34,.2,length(vC-vec2(.3,.25)))-.08*smoothstep(.24,.14,length(vC+vec2(.35,.1)))); else a=pow(max(0.,1.-d),2.)*(vF>9.?.93+.07*sin(uT*5.+vF):.62+.38*sin(uT*(1.1+vF*.3)+vF*9.));
        gl_FragColor=vec4(vT.rgb,a*vT.a*smoothstep(.45,1.,uNoite)); }` }), 51.5); this.noite.visible = false;
  }
  passo(vista, noite) { this.uni.uCam.value.set(vista.x, vista.y); this.uni.uNoite.value = noite; this.noite.visible = noite > .4; }
}
