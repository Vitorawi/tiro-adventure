// O que deixa a praça leve sem mudar o desenho: contas que se repetiam em cada ponto da tela, em cada
// quadro, passam a ser feitas uma vez só, numa folha de papel guardada na placa de vídeo.
//   uSombra: a sombra da copa do ipê (anda com o vento, refeita quadro sim, quadro não)
//   uParada: a sombra das coisas que ficam paradas, no chão (refeita só quando o portão ou um lugar se mexe)
//   uChao:   as manchas da grama e a beirada do gramado e da rua (feita uma vez, na abertura)
const papel = (w, h, format) => new T.WebGLRenderTarget(w, h, { format, type: T.UnsignedByteType, minFilter: T.LinearFilter, magFilter: T.LinearFilter, generateMipmaps: false, depthBuffer: false });
class Leve {
  constructor(r, s, sol) {
    Object.assign(this, { r, s, sol, impar: 0 }); this.limpa = new T.Color(); this.cam = new T.OrthographicCamera(-1, 1, 1, -1, 0, 2);
    this.folha = new T.Mesh(new T.PlaneGeometry(2, 2)); this.folha.frustumCulled = false; this.mesa = new T.Scene(); this.mesa.add(this.folha);
    this.conta = (uniforms, corpo) => new T.ShaderMaterial({ uniforms, depthTest: false, depthWrite: false, vertexShader: "varying vec2 vUv; void main(){ vUv=uv; gl_Position=vec4(position.xy,0.,1.); }", fragmentShader: `varying vec2 vUv; ${uniforms.mMargem ? "uniform sampler2D mMargem;" : ""} ${GLSL_LUZ} void main(){ ${corpo} }` });
    this.copa = papel(640, 800, T.RedFormat);
    this.pintaCopa = this.conta(LUZ, `vec2 q=vUv*vec2(620.,464.)+vec2(-310.,-44.), e=normalize(uSol.xz); float k=q.y/dot(uAlto.xz,e);
      gl_FragColor=vec4(vec3(sombraIpeConta(vec3(uPe.x+uLado.x*q.x+e.x*k,0.,uPe.z+uLado.z*q.x+e.y*k))),1.);`);
    // a sombra parada é a mesma do three, vista de cima, num chão que só esta câmera enxerga. O three só põe na
    // sombra o que a câmera enxerga: por isso as peças entram na vista (camada 5) e o chão é pintado por último, por cima delas
    const lado = MUNDO.lado, meio = [MUNDO.x + lado / 2, MUNDO.z + lado / 2]; this.parada = papel(3072, 3072, T.RedFormat);
    this.cima = new T.OrthographicCamera(-lado / 2, lado / 2, lado / 2, -lado / 2, 1, 4000); this.cima.up.set(0, 0, -1); this.cima.position.set(meio[0], 2000, meio[1]); this.cima.lookAt(meio[0], 0, meio[1]); this.cima.layers.set(5); sol.layers.enable(5);
    this.chao = new T.Mesh(new T.PlaneGeometry(lado, lado), new T.ShadowMaterial({ depthTest: false, depthWrite: false, blending: T.NoBlending })); this.chao.material.onBeforeCompile = sh => { sh.fragmentShader = sh.fragmentShader.replace("#include <tonemapping_fragment>", "gl_FragColor=vec4(vec3(1.-getShadowMask()),1.);\n#include <tonemapping_fragment>"); }; this.chao.renderOrder = 999; this.chao.rotation.x = -Math.PI / 2; this.chao.position.set(meio[0], 0, meio[1]); this.chao.receiveShadow = true; this.chao.layers.set(5); s.add(this.chao);
    LUZ.uSombra.value = this.copa.texture; LUZ.uParada.value = this.parada.texture;
  }
  em(alvo, f) { const { r, limpa } = this, a = r.getClearAlpha(); r.getClearColor(limpa); r.setClearColor(0, 0); r.setRenderTarget(alvo); f(); r.setRenderTarget(null); r.setClearColor(limpa, a); }
  por(alvo, m) { this.folha.material = m; this.em(alvo, () => this.r.render(this.mesa, this.cam)); }
  manchas() {
    const alvo = papel(1536, 1536, T.RGBAFormat);
    this.por(alvo, this.conta({ ...LUZ, mMargem: { value: MAPA_MARGEM } }, `vec3 vMundo=vec3(${MUNDO.x}.+vUv.x*${MUNDO.lado}.,0.,${MUNDO.z}.+vUv.y*${MUNDO.lado}.); ${GLSL_MARGEM}
      float b=min(min(vMundo.x+1480.,vMundo.z+1450.),min(min((1330.+vMundo.x-vMundo.z)*.7071,margem+62.),(vMundo.x+vMundo.z+2550.)*.7071)); b+=(nuvenzinha(vMundo.xz/62.)-.5)*95.+(nuvenzinha(vMundo.xz/17.)-.5)*34.;
      gl_FragColor=vec4(smoothstep(8.,130.,b),smoothstep(.35,.65,nuvenzinha(vMundo.xz/150.)),nuvenzinha(vMundo.xz/420.+7.),(nuvenzinha(vMundo.xz/46.)-.5)*.7+(nuvenzinha(vMundo.xz/15.)-.5)*.4+.5);`)); LUZ.uChao.value = alvo.texture;
    const n = 1536, a = new Uint8Array(n * n * 4); this.r.readRenderTargetPixels(alvo, 0, 0, n, n, a);
    // ponto do chão com grama cheia, longe da calçada
    return (x, z) => { const i = (x - MUNDO.x) / MUNDO.lado * n | 0, j = (z - MUNDO.z) / MUNDO.lado * n | 0; return i >= 0 && j >= 0 && i < n && j < n && x < 850 && z < 870 && x + z < 1560 && a[(j * n + i) * 4] > 254; };
  }
  // canto: só o pedaço do portão, enquanto a folha gira
  sombras(canto) {
    const { r, s, parada } = this, fundo = s.background, n = 3072 / MUNDO.lado; s.background = null; r.shadowMap.needsUpdate = true; s.traverse(o => { if (o.castShadow) o.layers.enable(5); });
    if (canto) { const [x0, z0, x1, z1] = canto; parada.scissor.set((x0 - MUNDO.x) * n | 0, 3072 - (z1 - MUNDO.z) * n | 0, (x1 - x0) * n | 0, (z1 - z0) * n | 0); } parada.scissorTest = !!canto;
    this.em(parada, () => r.render(s, this.cima)); s.background = fundo;
  }
  copaNoChao(ja) { if (ja || (this.impar ^= 1)) this.por(this.copa, this.pintaCopa); }
}
// Se o aparelho não acompanha, a tela é desenhada com menos pontos. Se nem assim melhora (economia de
// bateria, que prende em 30), volta ao que era: o defeito não é da praça.
class Ritmo {
  constructor(mudar) { Object.assign(this, { mudar, fator: 1, n: -30, soma: 0, antes: 0, pronto: false }); }
  passo(ms) {
    if (this.pronto || ms > 250) return; if (this.n++ < 0) return; this.soma += ms; if (this.n < 50) return;
    const m = this.soma / this.n; this.n = -8; this.soma = 0;
    if (this.antes && m > this.antes * .92) { this.fator = this.bom; this.pronto = true; this.mudar(); return; }
    if (m < 21 || this.fator < .6) { this.antes = 0; return; }
    this.antes = m; this.bom = this.fator; this.fator *= .82; this.mudar();
  }
}
