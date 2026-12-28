// O gramado do sítio: a grama e a terra do chão, e milhares de tufos de capim que balançam por cima.
// Os tufos são uma malha só, sempre a mesma: quem mexe cada um é a placa de vídeo, então encher o sítio de capim não pesa.

// O vento e as nuvens valem igual para o chão e para os tufos. `g` é o lugar no desenho: x para a direita, y para baixo.
const AR = `uniform vec4 uVento; // tempo, força da rajada, onde ela está, claridade
  float rajadaEm(float x){ float d=(uVento.z-x)/430.; return uVento.y*(d<0.?exp(d*3.2):exp(-d*.95)); }
  float ventoEm(float x){ float t=uVento.x; return .34+.2*sin(t*.7-x*.006)+.14*sin(t*1.7-x*.013+1.)+rajadaEm(x); }
  float ondas(vec2 q){ return sin(q.x+1.7*sin(q.y*.83+.6))*sin(q.y*1.13+1.3*sin(q.x*.71+2.1)); }
  uniform vec4 uCorte, uMato; // os quatro terrenos da horta: quanto já foi aparado e quanto mato tem (mesma conta de TERRENOS.varre)
  float do_(vec4 v, vec2 p){ return p.x>${HORTA_LIN[1]}.?(p.y>${HORTA_LIN[1]}.?v.w:v.y):(p.y>${HORTA_LIN[1]}.?v.z:v.x); }
  float naHorta(vec2 p){ return step(${HORTA_LIN[0]}.,p.x)*step(${HORTA_LIN[0]}.,p.y)*step(p.x,${HORTA_LIN[2]}.)*step(p.y,${HORTA_LIN[2]}.); }
  float corteEm(vec2 p){ vec2 u=(p-${HORTA_LIN[1]}.)/${HORTA_LIN[2] - HORTA_LIN[1]}.; float s=u.x>0.?(u.y>0.?(u.x+u.y)*.5:u.x):max(u.y,0.), c=do_(uCorte,p)*1.05-.02; return naHorta(p)*smoothstep(s-.012,s+.012,c); }
  float nuvem(vec2 g){ vec2 q=g*.0026-vec2(uVento.x*.028,uVento.x*.009); return 1.-.17*smoothstep(.12,.75,ondas(q)+.28*ondas(q*2.3+4.)); }`;

function chaoVivo(mat) {
  mat.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, { uGrama: { value: TEX.grama }, uTerra: { value: TEX.terra }, uVento: chaoVivo.vento, uCorte: chaoVivo.corte, uMato: chaoVivo.mato });
    sh.vertexShader = sh.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vLugar;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvLugar=(modelMatrix*vec4(position,1.)).xyz;");
    sh.fragmentShader = sh.fragmentShader.replace("#include <map_pars_fragment>", `#include <map_pars_fragment>
      varying vec3 vLugar; uniform sampler2D uGrama,uTerra; ${AR}
      const float DO_SITIO=${(1 / LADO.t).toFixed(9)};
      vec3 pintada(vec2 d){ return pow(texture2D(map,vMapUv+vec2(d.x,-d.y)*DO_SITIO).rgb,vec3(.4545)); } // d = passo no sítio (x, z)
      float secura(vec3 c){ return smoothstep(.055,.12,c.r-c.g); }`).replace("#include <map_fragment>", `
      vec2 p=vLugar.xz, g=vec2((p.x-p.y)*.7071,(p.x+p.y)*.4082); vec3 crua=pintada(vec2(0.));
      float rj=rajadaEm(g.x), balanco=(sin(uVento.x*1.5-g.x*.012+sin(g.y*.015))*1.1+rj*3.2*sin(uVento.x*6.-g.x*.045))/410.;
      // duas partes diferentes da mesma grama, trocadas por manchas: a repetição some
      vec2 ua=g/410., ub=vec2(-g.x,g.y)/447.+vec2(.37,.61);
      float ha=texture2D(uGrama,ua).g, hb=texture2D(uGrama,ub).g; // a ponta do capim (mais clara) mexe, o pé fica
      vec3 ga=texture2D(uGrama,ua-vec2(balanco*ha,0.)).rgb, gb=texture2D(uGrama,ub+vec2(balanco*hb,0.)).rgb;
      float qual=smoothstep(-.12,.12,ondas(p*.0061)+.5*ondas(p*.017+3.)+(hb-ha)*.55), alto=mix(ha,hb,qual); vec3 gr=mix(vec3(.51,.51,.17),mix(ga,gb,qual),.66);
      // o gramado da horta é aparado: mais liso e claro, com as faixas por onde a foice passou; no terreno fechado o mato escurece o chão
      vec2 beirada=p+7.*vec2(ondas(p*.03),ondas(p.yx*.034+2.))+(alto-.4)*22.; float aparado=corteEm(beirada)*(1.-secura(crua)), bravo=do_(uMato,p)*naHorta(beirada)*(1.-aparado);
      crua=mix(crua,vec3(.804,.784,.431),aparado); gr=mix(gr,vec3(.52,.52,.18),aparado*.45)*(1.+aparado*.045*smoothstep(-.35,.35,sin(p.x*.0331+.3)))*mix(vec3(1.),vec3(.90,.95,.80),bravo);
      gr*=vec3(1.58,1.62,1.55)*mix(vec3(1.),crua/vec3(.773,.729,.384),.80)*(1.+rj*.20*smoothstep(.45,.8,alto));
      // o capim da beira entra por cima do caminho, e faz um risquinho de sombra na terra
      vec2 torto=9.*vec2(ondas(p*.021),ondas(p.yx*.024+2.))+4.*vec2(ondas(p*.063+1.),ondas(p.yx*.057)); // a beirada nunca é uma linha reta
      float ponta=(alto-.38)*30., seco=min(secura(pintada(torto)),secura(pintada(torto+ponta))), na_sombra=1.-secura(pintada(torto-vec2(9.,5.)));
      vec3 tt=texture2D(uTerra,g/430.).rgb; vec3 te=crua*mix(vec3(1.),tt/vec3(.70,.47,.265),.62)*(1.-.22*na_sombra);
      diffuseColor.rgb=pow(mix(gr,te,smoothstep(.30,.70,seco))*nuvem(g),vec3(2.2))*uVento.w;`);
  };
  return mat;
}
/** A parede de terra na beira do rio e do terreno: areia clara em cima, molhada embaixo, com o capim caindo da ponta. */
function barranco(mat) {
  mat.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, { uTerra: { value: TEX.terra }, uVento: chaoVivo.vento, uCorte: chaoVivo.corte, uMato: chaoVivo.mato });
    sh.vertexShader = sh.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vLugar;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvLugar=(modelMatrix*vec4(position,1.)).xyz;");
    sh.fragmentShader = sh.fragmentShader.replace("#include <common>", `#include <common>
      varying vec3 vLugar; uniform sampler2D uTerra; ${AR}`).replace("#include <map_fragment>", `
      vec2 g=vec2((vLugar.x-vLugar.z)*.7071,(vLugar.x+vLugar.z)*.4082); vec3 tt=texture2D(uTerra,vec2(g.x,g.y-vLugar.y*.8165)/300.).rgb/vec3(.70,.47,.265);
      float h=-vLugar.y+2.5*ondas(vec2(g.x*.06,1.)), agua=1.4*sin(uVento.x*1.6+g.x*.05);
      vec3 te=mix(vec3(.90,.72,.47),vec3(.60,.42,.25),smoothstep(2.,14.,h)); te=mix(te,vec3(.36,.27,.18),smoothstep(14.,19.,h+agua)*.8);
      te=mix(te,vec3(.47,.31,.19),smoothstep(22.,40.,h)); // no fim do terreno a parede é mais funda
      diffuseColor.rgb=pow(te*mix(vec3(1.),tt,.6),vec3(2.2))*1.25;`);
  };
  return mat;
}
chaoVivo.vento = { value: new T.Vector4(0, 0, 0, .8) }; chaoVivo.corte = { value: new T.Vector4(1, 0, 0, 0) }; chaoVivo.mato = { value: new T.Vector4() };

// ---------- os tufos ----------
const MAX_TUFOS = 16000, PE = .13; // PE: a parte do desenho que fica deitada na frente do pé
const TUFO_VERT = `attribute vec2 iLugar; attribute vec4 iQ; attribute vec4 iJeito; attribute vec3 iCor; attribute float iMato; varying vec2 vUv; varying vec3 vCor; varying float vAlt; ${AR}
  void main(){ vAlt=position.y; float tam=iJeito.x*(iMato>.5?do_(uMato,iLugar):1.)*(1.-corteEm(iLugar)); // aparou, o tufo some
    float alt=position.y, sobe=(alt-${PE})*iQ.w*tam, up=max(0.,alt-${PE})/${(1 - PE).toFixed(2)};
    vec2 g=vec2((iLugar.x-iLugar.y)*.7071,(iLugar.x+iLugar.y)*.4082);
    float w=ventoEm(g.x), treme=.16*sin(uVento.x*3.3+iJeito.z)*(.5+rajadaEm(g.x));
    float lado=(position.x-.5)*iQ.z*tam+pow(up,1.6)*iQ.w*tam*(.20*w+treme)*iJeito.w;
    vec3 v=vec3(iLugar.x+.7071*lado,1.8,iLugar.y-.7071*lado);
    if(sobe<0.){ v.x-=sobe*1.2247; v.z-=sobe*1.2247; } else v.y+=sobe/.8165;
    float u=iJeito.y>0.?position.x:1.-position.x; vUv=vec2(iQ.x+u*iQ.z,iQ.y+(1.-alt)*iQ.w)/vec2(${CHAO.tam.map(v => v.toFixed(1))});
    vCor=iCor*nuvem(g)*(1.+rajadaEm(g.x)*.16*up); gl_Position=projectionMatrix*viewMatrix*vec4(v,1.);
  }`;
// o pé do tufo se desmancha no gramado e tem a cor dele; a ponta fica nítida
const TUFO_FRAG = `uniform sampler2D uTufos; varying vec2 vUv; varying vec3 vCor; varying float vAlt;
  void main(){ vec4 c=texture2D(uTufos,vUv)*smoothstep(.02,.42,vAlt); if(c.a<.02) discard;
    c.rgb=mix(c.rgb,vec3(.66,.60,.17)*c.a,mix(.62,.26,smoothstep(.1,.8,vAlt)))*vec3(1.06,.99,.88); gl_FragColor=vec4(c.rgb*vCor,c.a); }`;
const RELVA = {
  montar(cena) {
    const g = new T.InstancedBufferGeometry(), linhas = [0, PE, .4, .7, 1], id = [];
    g.setAttribute("position", new T.BufferAttribute(new Float32Array(linhas.flatMap(y => [0, y, 0, 1, y, 0])), 3));
    for (let i = 0; i < linhas.length - 1; i++) id.push(...[0, 1, 2, 2, 1, 3].map(v => v + i * 2));
    g.setIndex(id);
    for (const [n, t] of [["iLugar", 2], ["iQ", 4], ["iJeito", 4], ["iCor", 3], ["iMato", 1]]) g.setAttribute(n, new T.InstancedBufferAttribute(new Float32Array(MAX_TUFOS * t), t));
    const m = new T.Mesh(g, new T.ShaderMaterial({
      vertexShader: TUFO_VERT, fragmentShader: TUFO_FRAG, uniforms: { uTufos: { value: TEX.tufos }, uVento: chaoVivo.vento, uCorte: chaoVivo.corte, uMato: chaoVivo.mato }, transparent: true, depthWrite: false, side: T.DoubleSide,
      blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor, blendSrcAlpha: T.OneFactor, blendDstAlpha: T.OneMinusSrcAlphaFactor,
    }));
    m.frustumCulled = false; m.renderOrder = 4; cena.add(m); this.g = g; // atrás de tudo que é desenhado em pé
  },
  /** Olha a pintura do chão e semeia: moitinhas na beira dos caminhos, do rio e das peças; no meio do gramado, só alguns grupos. */
  semear(tela, limpos, fase) {
    const L = 980, lado = LADO.t / L, c = document.createElement("canvas"); c.width = c.height = L;
    const x2 = c.getContext("2d", { willReadFrequently: true }); x2.drawImage(tela, 0, 0, L, L); const d = x2.getImageData(0, 0, L, L).data;
    let s = 11; const sor = () => (s = s * 16807 % 2147483647) / 2147483647;
    // quantos passos até o que não é grama: duas passadas, de cima para baixo e de baixo para cima
    const longe = new Uint8Array(L * L), casa = (x, z) => ((z - LADO.z0) / lado | 0) * L + ((x - LADO.x0) / lado | 0);
    for (let i = 0; i < L * L; i++) longe[i] = d[i * 4] - d[i * 4 + 1] < 20 ? 255 : 0;
    for (let i = L + 1; i < L * L; i++) longe[i] = Math.min(longe[i], longe[i - 1] + 1, longe[i - L] + 1);
    for (let i = L * L - L - 2; i >= 0; i--) longe[i] = Math.min(longe[i], longe[i + 1] + 1, longe[i + L] + 1);
    const lista = [], grupo = (x, z) => Math.sin(x * .0093 + 1.7 * Math.sin(z * .0061)) * Math.sin(z * .0107 + 1.3 * Math.sin(x * .0053)) + .45 * Math.sin(x * .027 + z * .011) * Math.sin(z * .031 - x * .009);
    const entre = (a, b) => a + sor() * (b - a), um = v => v[sor() * v.length | 0];
    const poe = (x, z, n, k) => {
      const i = casa(x, z) * 4, clara = entre(1.12, 1.26); // a cor do tufo acompanha a mancha do chão onde ele nasce
      lista.push({ x, z, n, k, cor: [d[i] / 197, d[i + 1] / 186, d[i + 2] / 98].map(v => clara * (1 + (Math.min(1.25, v) - 1) * .7)) });
    };
    for (let x = LADO.x0 + 20; x < LADO.x1 - 20; x += 23) for (let z = LADO.z0 + 20; z < LADO.z1 - 20; z += 23) {
      const X = x + entre(-11, 11), Z = z + entre(-11, 11), n = longe[casa(X, Z)] * lado; if (n < 3) continue;
      const perto = X > -1080 && X < 1130 && Z > -1050 && Z < 1130, beira = n < 24, v = grupo(X, Z), sorte1 = sor();
      if (beira ? sorte1 > .46 + .3 * v : v < (perto ? .42 : .22) || sorte1 > (perto ? .34 : .42)) continue;
      if (limpos.some(([a, b, w, h, sobra = 0]) => X > a - sobra && X < a + w + sobra && Z > b - sobra && Z < b + h + sobra) || !NA_ILHA(X, Z) || !NA_ILHA(X + 26, Z + 26)) continue;
      const tipo = sor();
      if (beira) poe(X, Z, tipo < .5 ? um(["baixo1", "baixo2", "baixo3", "baixo4"]) : tipo < .93 ? um(["medio1", "medio2", "medio3", "medio4"]) : um(["trevos", "margaridas", "folhudo"]), entre(.15, .27));
      else if (tipo < .80) poe(X, Z, um(["medio1", "medio2", "medio3", "medio4"]), entre(.18, .28));
      else if (tipo < .93) poe(X, Z, um(["trevos", "margaridas", "folhudo", "trevos"]), entre(.22, .29));
      else poe(X, Z, perto ? um(["medio2", "alto4"]) : um(["alto1", "alto2", "alto3", "alto4", "palha"]), entre(.24, .34));
    }
    // o mato dos terrenos fechados: fechado e alto, e só aparece enquanto ninguém comprou
    const [A, B, C] = HORTA_LIN, meio = (v, de) => v > de + 12 && v < de + C - B - 11;
    if (fase) for (const [q, x0, z0] of [[1, B, A], [2, A, B], [3, B, B]]) if (fase === 1 || q === 3) for (let x = x0 + 20; x < x0 + C - B; x += 31) for (let z = z0 + 20; z < z0 + C - B; z += 31) { const X = x + entre(-13, 13), Z = z + entre(-13, 13); if (meio(X, x0) && meio(Z, z0)) { poe(X, Z, sor() < .55 ? um(["alto1", "alto2", "alto3", "alto4", "palha"]) : um(["medio1", "medio2", "medio3", "medio4", "folhudo", "margaridas"]), entre(.40, .60)); lista.at(-1).mato = 1; } }
    lista.sort((a, b) => a.x + a.z - b.x - b.z); // o de trás primeiro
    const n = Math.min(lista.length, MAX_TUFOS), a = this.g.attributes;
    for (let i = 0; i < n; i++) {
      const t = lista[i], alto = t.n[0] === "a" ? 1.25 : t.n[0] === "b" ? .8 : 1;
      a.iLugar.array.set([t.x, t.z], i * 2); a.iQ.array.set(CHAO.q[t.n], i * 4); a.iJeito.array.set([t.k, sor() < .5 ? 1 : -1, sor() * 6.3, alto], i * 4); a.iCor.array.set(t.cor, i * 3); a.iMato.array[i] = t.mato || 0;
    }
    for (const k of ["iLugar", "iQ", "iJeito", "iCor", "iMato"]) a[k].needsUpdate = true;
    this.g.instanceCount = this.n = n;
  },
};
