// Etapa 2: a fonte. A pedra é um desenho só; a água, os fios, as gotas, as pétalas que boiam e
// os passarinhos são feitos aqui. As medidas estão nos pontos do desenho original (1280 de lado).
const FT = {
  K: .2041, V: .2327, CX: 640, CY: 927, // unidades do mundo por ponto (o desenho é esticado 1,14 na altura) e o centro da base
  FRENTE: 110, // empurra a plaquinha para a câmera, para o pé não afundar no chão
  tanque: { x: 640, y: 722, rx: 466, ry: 197.5, R: 95, alto: 58 }, // água de baixo: centro, meio-tamanho, raio e altura no mundo
  taca: { x: 640, y: 325, rx: 235, ry: 97, R: 48, alto: 170 }, // água de cima
  mureta: { x: 640, y: 716, rx: 545, ry: 254 }, // meio da borda de pedra, onde os passarinhos andam
  bico: [640, 92], // ponta do botão, de onde sai o jorro
  FIOS: 13, CAI: .84, // fios que transbordam da taça e onde caem (parte do raio do tanque)
  ARCOS: 8, CAI_TACA: .66,
};
const ARTE_FONTE = {};
for (const n of ["pedra", "mascaras", "atlas"]) {
  const t = ARTE_FONTE[n] = new T.Texture(); t.generateMipmaps = true; t.minFilter = T.LinearMipmapLinearFilter; t.anisotropy = 4;
  const im = new Image(); im.src = FONTE_ARTE[n]; ESPERA.push(im.decode().then(() => { t.image = im; t.needsUpdate = true; }));
}
const POMBA_LARGA = .235; // unidades do mundo por ponto do atlas dos passarinhos

const AGUA_FONTE = { uJato: { value: 0 }, uVento: { value: 0 }, uToque: { value: [0, 1, 2, 3].map(() => new T.Vector4(0, 0, -99, 0)) } };

const GLSL_AGUA = `
uniform float uJato; uniform vec4 uToque[4];
// altura da onda num ponto da água; cai = distância do centro onde os fios batem
float onda(vec2 p, float cai, float n, float r){
  float h=.30*sin(p.x*.13+uT*1.5+sin(p.y*.09+uT*.7)*1.6)+.26*sin(p.y*.17-uT*1.2+sin(p.x*.11-uT*.5)*1.5)+.16*sin((p.x+p.y)*.29+uT*2.3);
  float a=floor(atan(p.y,p.x)/6.28318*n+.5)/n*6.28318, d=length(p-vec2(cos(a),sin(a))*cai);
  h+=sin(d*.62-uT*8.5+a*3.)*exp(-d*.085)*(.95+uJato*.5);
  if(r>60.) for(int i=0;i<4;i++){ vec4 t=uToque[i]; float e=uT-t.z; if(e<3.){ float q=length(p-t.xy), f=q-e*62.; h+=sin(f*.42)*exp(-f*f*.006)*exp(-e*1.1)*4.2*t.w; } }
  return h;
}
// rede de luz do sol no fundo da água
float rede(vec2 p){
  vec2 q=p*.052, i=q; float c=0.;
  for(int n=0;n<3;n++){ float t=uT*.55*(1.-.35/float(n+1)); i=q+vec2(cos(t-i.x)+sin(t+i.y),sin(t-i.y)+cos(t+i.x)); c+=1./length(vec2(q.x/(sin(i.x+t)/.0075),q.y/(cos(i.y+t)/.0075))+1e-4); }
  c=1.17-pow(c/3.,1.4); return clamp(pow(abs(c),7.),0.,1.);
}`;

class Fonte {
  constructor(s, X, Y, DIR) {
    this.X = X; this.Y = Y; this.D = DIR; this.t = 0; this.jato = 0; this.alvo = 0; this.toque = 0; this.som = 0;
    const g = this.g = new T.Group(); s.add(g);
    // a pedra e a água: a mesma plaquinha é desenhada duas vezes, a segunda só com a taça e a coluna, por cima dos fios de trás
    const quad = new T.BufferGeometry(), p = [], u = [];
    for (const [a, b] of [[0, 0], [1280, 0], [0, 1280], [1280, 1280]]) { p.push(...this.ponto(a, b)); u.push(a, b); }
    quad.setAttribute("position", new T.Float32BufferAttribute(p, 3)); quad.setAttribute("uv", new T.Float32BufferAttribute(u, 2)); quad.setIndex([0, 2, 1, 2, 3, 1]);
    const pedra = parte => { const m = new T.Mesh(quad, new T.ShaderMaterial({ uniforms: { ...LUZ, ...AGUA_FONTE, pedra: { value: ARTE_FONTE.pedra }, masc: { value: ARTE_FONTE.mascaras }, uParte: { value: parte } },
      transparent: true, depthWrite: false, vertexShader: `varying vec2 vP; void main(){ vP=uv; gl_Position=projectionMatrix*viewMatrix*vec4(position,1.); }`, fragmentShader: Fonte.PINTA })); m.frustumCulled = false; g.add(m); return m; };
    this.inteira = pedra(0); this.cima = pedra(1);
    this.fios(); this.boia = new Lote(260, 0, this.arteBoia()); this.gota = new Lote(420, 0, this.arteAtlas()); this.ave = new Lote(24, 0, this.arteAtlas()); this.petala = new Lote(90, 0);
    g.add(this.boia.m, this.petala.m, this.gota.m, this.ave.m);
    this.gotas = []; this.flutua = []; this.brilhos = []; this.conta = 0; this.contaBrilho = 0; this.voltas = 0;
    this.ordem(true); this.povoar(); this.sombra(s);
    for (let i = 0; i < 15; i++) { const a = acaso(0, 6.283), r = Math.sqrt(acaso(.12, .8)); this.boiar(i % 4 ? PETALAS[i % 6] : FLORES[i % 3], a, r, acaso(0, 20)); }
  }
  arteAtlas() { return Fonte.atlas ||= { tex: ARTE_FONTE.atlas, q: FONTE_ARTE.q, tam: FONTE_ARTE.tam }; }
  arteBoia() { return this.arteAtlas(); }
  // ponto do desenho → lugar no mundo, no plano da plaquinha (d = um pouco mais para perto da câmera)
  ponto(px, py, d = 0) { const { X, Y, D } = this, x = (px - FT.CX) * FT.K, y = (FT.CY - py) * FT.V, k = FT.FRENTE + d; return [X.x * x + Y.x * y + D.x * k, Y.y * y + D.y * k, X.z * x + Y.z * y + D.z * k]; }
  // tela → ponto do desenho
  desenho(sx, sy) { return [sx / FT.K + FT.CX, FT.CY - sy / FT.V]; }
  naAgua(px, py, q = FT.tanque) { return [(px - q.x) / q.rx, (py - q.y) / q.ry]; }

  // quem está atrás da fonte some atrás dela; quem está na frente passa por cima
  ordem(tiroNaFrente) {
    if (this.frenteTiro === tiroNaFrente) return; this.frenteTiro = tiroNaFrente; const b = tiroNaFrente ? 1.5 : 2.1;
    [this.inteira, this.boia.m, this.petala.m, this.tras, this.cima, this.arcos, this.frente, this.gota.m, this.ave.m].forEach((m, i) => { m.renderOrder = b + i * .03; });
  }

  // ---------- fios d'água: fitas que saem da borda da taça e do botão ----------
  fios() {
    const N = 14, faz = lista => {
      const de = [], ate = [], t = [], ix = [];
      for (const f of lista) for (let i = 0; i <= N; i++) for (const l of [-1, 1]) { de.push(...f.de, f.larg, f.salto); ate.push(...f.ate, f.f, f.curva); t.push(i / N, l, 0); if (i < N && l < 0) { const k = t.length / 3 - 1; ix.push(k, k + 1, k + 2, k + 2, k + 1, k + 3); } }
      const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(t, 3)); g.setAttribute("de", new T.Float32BufferAttribute(de, 4)); g.setAttribute("ate", new T.Float32BufferAttribute(ate, 4)); g.setIndex(ix);
      const m = new T.Mesh(g, Fonte.fio ||= new T.ShaderMaterial({ uniforms: { ...LUZ, ...AGUA_FONTE, uX: { value: this.X }, uY: { value: this.Y }, uD: { value: this.D } }, transparent: true, depthWrite: false, side: T.DoubleSide, vertexShader: Fonte.FIO_V, fragmentShader: Fonte.FIO_F }));
      m.frustumCulled = false; this.g.add(m); return m;
    };
    const tras = [], frente = [], q = FT.tanque, L = { x: 640, y: 330, rx: 306, ry: 136 };
    this.quedas = [];
    for (let i = 0; i < FT.FIOS; i++) {
      const a = (i / FT.FIOS) * 6.28318, c = Math.cos(a), s = Math.sin(a), ate = [q.x + q.rx * FT.CAI * c, q.y + q.ry * FT.CAI * s];
      const f = { de: this.plano(L.x + L.rx * c, L.y + L.ry * s), ate: this.plano(...ate), larg: 4.4 + (i * 7 % 5) * .55, salto: -s * 9, f: i * 2.39, curva: 1 };
      (s < -.05 ? tras : frente).push(f); this.quedas.push({ a, x: ate[0], y: ate[1], f: f.f, tras: s < -.05 });
    }
    const arcos = [], b = FT.taca; this.pingos = [];
    for (let i = 0; i < FT.ARCOS; i++) {
      const a = (i + .5) / FT.ARCOS * 6.28318, c = Math.cos(a), s = Math.sin(a), x = b.x + b.rx * FT.CAI_TACA * c, y = b.y + b.ry * FT.CAI_TACA * s;
      arcos.push({ de: this.plano(...FT.bico), ate: this.plano(x, y), larg: 2.9, salto: 15, f: i * 1.7, curva: 0 }); this.pingos.push({ x, y });
    }
    this.tras = faz(tras); this.frente = faz(frente); this.arcos = faz(arcos);
  }
  plano(px, py) { return [(px - FT.CX) * FT.K, (FT.CY - py) * FT.V]; }

  // sombra de verdade no chão: um torno invisível com o formato da fonte
  sombra(s) {
    const o = new Obra();
    o.torno([[117, 0], [117, 14], [108, 18], [108, 44], [119, 48], [119, 60], [95, 60], [95, 50], [0, 50]], "#fff", 0, 0);
    o.torno([[30, 50], [22, 74], [14, 98], [22, 112], [50, 136], [64, 160], [64, 172], [0, 172]], "#fff", 0, 0).bola(16, "#fff", 0, 214, 0).cil(9, 12, 34, "#fff", 0, 188, 0);
    const m = o.malha(); m.material = new T.MeshLambertMaterial({ colorWrite: false, depthWrite: false }); m.receiveShadow = false; m.renderOrder = -1; s.add(m);
  }

  // ---------- pétalas boiando ----------
  // chamada pelo ipê com uma pétala no ar: se ela chegou na água do tanque, passa a ser nossa
  pega(q) {
    const r = Math.hypot(q.x, q.z) / FT.tanque.R; if (r > .93 || q.y > FT.tanque.alto + 2 || q.y < FT.tanque.alto - 14) return false;
    const a = Math.atan2((q.x + q.z), (q.x - q.z)); this.boiar(q.n, a, r, 0); this.pingar(a, r, .28); return true;
  }
  boiar(n, a, r, idade) { if (this.flutua.length > 34) this.flutua[0].vida = Math.min(this.flutua[0].vida, this.flutua[0].t + 1); this.flutua.push({ n, x: Math.cos(a) * r, y: Math.sin(a) * r, vx: 0, vy: 0, t: idade, vida: acaso(26, 44), g: acaso(0, 6.283), f: acaso(0, 6.283) }); }
  // ondinha redonda num ponto da água (ângulo e distância do centro)
  pingar(a, r, forca) { const u = AGUA_FONTE.uToque.value[this.toque = (this.toque + 1) % 4]; u.set(Math.cos(a) * r * FT.tanque.R, Math.sin(a) * r * FT.tanque.R, VENTO.t, forca); }

  gotear(px, py, vx, vy, chao, t = 1) { if (this.gotas.length < 260) this.gotas.push({ x: px, y: py, vx, vy, chao, t }); }

  // ---------- o dedo ----------
  // devolve "agua", "pedra" ou nada
  acertou(sx, sy) {
    const [px, py] = this.desenho(sx, sy), [u, v] = this.naAgua(px, py), m = FT.mureta;
    if (py > 60 && py < 480 && Math.abs(px - 640) < 330 || Math.abs(px - 640) < 160 && py > 60 && py < 800) return "alto";
    if (u * u + v * v < 1) return { a: Math.atan2(v, u), r: Math.hypot(u, v) };
    return ((px - m.x) / 590) ** 2 + ((py - 760) / 400) ** 2 < 1 && py > 430 ? "alto" : null;
  }
  tocar(onde) {
    if (onde === "alto") { this.alvo = 1.25; this.assustar(0, 0, 9999); for (let i = 0; i < 26; i++) this.gotear(640 + acaso(-20, 20), 120, acaso(-190, 190), acaso(520, 900), null, acaso(.9, 1.5)); navigator.vibrate?.(12); return; }
    this.pingar(onde.a, onde.r, 1); const q = FT.tanque, x = q.x + q.rx * onde.r * Math.cos(onde.a), y = q.y + q.ry * onde.r * Math.sin(onde.a);
    for (let i = 0; i < 16; i++) this.gotear(x + acaso(-10, 10), y, acaso(-170, 170), acaso(240, 620), y + acaso(-16, 26), acaso(.7, 1.3));
    for (const p of this.flutua) { const dx = p.x - Math.cos(onde.a) * onde.r, dy = p.y - Math.sin(onde.a) * onde.r, d = Math.hypot(dx, dy) || .01, k = Math.max(0, .75 - d) * .9; p.vx += dx / d * k; p.vy += dy / d * k; }
    this.assustar(x, y, 330); navigator.vibrate?.(8);
  }

  // ---------- passarinhos ----------
  povoar() { this.aves = [2.35, .62, 1.72, 3.05].map((a, i) => ({ a, faz: ["parada", "dorme", "bica", "olha"][i], modo: "pousada", conta: acaso(1.5, 5) + i, vira: Math.cos(a) > 0, f: i * 1.9, pulo: 0 })); }
  lugarAve(a) { const m = FT.mureta; return [m.x + m.rx * Math.cos(a), m.y + m.ry * Math.sin(a)]; }
  assustar(x, y, raio) { for (const p of this.aves) if (p.modo === "pousada") { const [u, v] = this.lugarAve(p.a); if (Math.hypot(u - x, (v - y) * 1.6) < raio || raio > 9000) this.voa(p, u, v, Math.sign(u - 640) || 1); } }
  voa(p, x, y, lado) { Object.assign(p, { modo: "voo", x, y, vx: lado * acaso(330, 620), vy: acaso(520, 700), t: -acaso(0, .22), vira: lado > 0 }); }
  bicho(dt, tiro) {
    const A = this.ave, W = nome => FONTE_ARTE.q[nome][2] * POMBA_LARGA; A.zerar();
    // onde o Tiro está, no desenho: passarinho perto dele não fica
    const [tx, ty] = tiro ? this.desenho((tiro.x - tiro.z) * .7071, -(tiro.x + tiro.z) * .4082) : [1e4, 1e4];
    for (const p of this.aves) {
      p.f += dt; let nome = "parada", x = p.x, y = p.y, sobe = 0;
      if (p.modo === "pousada") {
        [x, y] = this.lugarAve(p.a);
        if (tiro && tiro.anda && Math.hypot(tx - x, (ty - y - 150) * 1.2) < 300) { this.voa(p, x, y, Math.sign(x - tx) || 1); continue; }
        p.conta -= dt;
        if (p.faz === "anda") {
          const passo = p.sentido * dt * .16; p.a += passo; p.vira = -Math.sin(p.a) * p.sentido > 0; nome = ["parada", "passo1", "parada", "passo2"][Math.floor(p.f * 8) % 4]; sobe = Math.abs(Math.sin(p.f * 12)) * 1.2;
          if (p.a < .15 || p.a > 3.0 || this.aves.some(o => o !== p && o.modo === "pousada" && Math.abs(o.a - p.a) < .32 && (o.a - p.a) * p.sentido > 0)) { p.sentido *= -1; p.a = Math.max(.15, Math.min(3, p.a)); if (this.aves.some(o => o !== p && Math.abs(o.a - p.a) < .32)) p.conta = Math.min(p.conta, .3); }
        } else if (p.faz === "bica") { nome = Math.sin(p.f * 3.1) > -.1 ? "bica" : "parada"; p.vira = Math.cos(p.a) < 0; } else nome = p.faz === "salta" ? "salta" : p.faz;
        if (p.conta <= 0) { const s = Math.random(); p.faz = s < .34 ? "anda" : s < .58 ? "bica" : s < .76 ? "olha" : s < .9 ? "parada" : "dorme"; p.conta = p.faz === "dorme" ? acaso(6, 10) : p.faz === "anda" ? acaso(1.2, 3) : acaso(1.6, 4); p.sentido = Math.random() < .5 ? -1 : 1; if (p.faz === "bica") p.f = 0; }
        // sombrinha na pedra
        this.gota.plaquinha(...this.ponto(x + 22, y - 2, 2), "luz", 25, 0, .5, .5, 0, .16, .42, false, 1); const n = this.gota.n - 1; for (let i = 0; i < 4; i++) this.gota.c.set([.30, .14, .16, .42], n * 16 + i * 4);
        // a sombra é achatada para deitar na borda
        const P = this.gota.p, k = n * 12, c = this.ponto(x + 22, y - 2, 2); for (let i = 0; i < 4; i++) { const dy = (i >> 1 ? -1 : 1) * 5, dx = (i % 2 ? 1 : -1) * 14; P[k + i * 3] = c[0] + this.X.x * dx + this.Y.x * dy; P[k + i * 3 + 1] = c[1] + this.Y.y * dy; P[k + i * 3 + 2] = c[2] + this.X.z * dx + this.Y.z * dy; }
      } else if (p.modo === "voo") {
        p.t += dt; if (p.t < 0) nome = "olha"; else { p.x += p.vx * dt; p.y -= p.vy * dt; p.vy += 90 * dt; nome = p.t < .1 ? "salta" : ["asa1", "asa2", "asa3", "asa2"][Math.floor(p.f * 15) % 4]; }
        x = p.x; y = p.y; if (p.t > 2.6) { p.modo = "longe"; p.conta = acaso(2.8, 6.5); continue; }
      } else if (p.modo === "longe") {
        p.conta -= dt; if (p.conta > 0) continue;
        // volta para um lugar vago da borda, longe do Tiro
        let bom = null; for (let i = 0; i < 12; i++) { const a = acaso(.3, 2.95), [u, v] = this.lugarAve(a); if (Math.hypot(tx - u, ty - 150 - v) > 420 && !this.aves.some(o => o !== p && o.a !== undefined && o.modo !== "voo" && o.modo !== "longe" && Math.abs(o.a - a) < .4)) { bom = a; break; } }
        if (bom === null || this.jato > .5) { p.conta = 1.5; continue; }
        p.a = bom; [p.fx, p.fy] = this.lugarAve(bom); p.lado = Math.random() < .5 ? -1 : 1; p.vira = p.lado < 0; p.modo = "desce"; p.t = 0; continue;
      } else {
        p.t += dt / 2.3; const k = Math.min(1, p.t), e = 1 - (1 - k) ** 2.2; x = p.fx + p.lado * 1500 * (1 - e); y = p.fy - 1250 * (1 - e) ** 1.25 + 26 * Math.sin(k * 3.14159) * (k > .7 ? 1 : 0);
        nome = k < .62 ? (Math.sin(p.f * 2.2) > .1 ? "plana" : ["asa1", "asa2", "asa3", "asa2"][Math.floor(p.f * 12) % 4]) : ["asa1", "asa2", "asa3", "asa2"][Math.floor(p.f * 16) % 4];
        if (k >= 1) { p.modo = "pousada"; p.faz = "olha"; p.conta = acaso(.8, 1.8); p.f = 0; }
      }
      const [ax, ay] = FONTE_ARTE.pes[nome], respira = nome === "dorme" || nome === "parada" ? 1 + Math.sin(p.f * 2.4) * .012 : 1, c = this.ponto(x, y, 6);
      A.plaquinha(c[0], c[1] + sobe, c[2], nome, W(nome) * respira, 0, p.vira ? ax : 1 - ax, ay, 0, 1.03, 1, false, 1, !p.vira);
    }
  }

  passo(dt, tiro) {
    const V = VENTO, q = FT.tanque; this.t += dt; this.jato += (this.alvo - this.jato) * Math.min(1, dt * 3.4); this.alvo = Math.max(0, this.alvo - dt * .34);
    const vento = V.em(0); AGUA_FONTE.uJato.value = this.jato; AGUA_FONTE.uVento.value = vento;
    if (tiro) this.ordem(tiro.x + tiro.z > 0);
    const G = this.gota, B = this.boia, P = this.petala; G.zerar(); B.zerar(); P.zerar();
    // espuma onde cada fio cai
    for (const f of this.quedas) {
      const mexe = (Math.sin(this.t * 1.3 + f.f) * 1.1 + vento * 6.5) / FT.K, x = f.x + mexe;
      for (let k = 0; k < 2; k++) { const u = (this.t * .95 + f.f + k * .5) % 1; B.plaquinha(...this.ponto(x, f.y), "anel", 7 + u * 25, 0, .5, .5, 0, 1, (1 - u) * .6, false, 1); this.achata(B, .5); }
      for (let k = 0; k < 2; k++) { const u = (this.t * 2.3 + f.f * 1.7 + k * .5) % 1; B.plaquinha(...this.ponto(x + Math.sin(f.f * 5 + k * 3) * 9, f.y - 2), "espuma", 9 + u * 7, f.f + k * 2 + Math.floor(this.t * 2.3 + f.f * 1.7 + k * .5) * 1.3, .5, .5, 0, 1, (1 - u) * .85, false, 1); this.achata(B, .62); }
    }
    for (const [i, f] of this.pingos.entries()) { const u = (this.t * 1.25 + i * .37) % 1; B.plaquinha(...this.ponto(f.x, f.y), "anel", 4 + u * 15, 0, .5, .5, 0, 1, (1 - u) * .62, false, 1); this.achata(B, .5); }
    // pétalas que boiam: o vento empurra, os fios e a coluna afastam
    for (let i = this.flutua.length - 1; i >= 0; i--) {
      const p = this.flutua[i]; p.t += dt; if (p.t > p.vida) { this.flutua.splice(i, 1); continue; }
      const r = Math.hypot(p.x, p.y) || .01, nx = p.x / r, ny = p.y / r; let ax = vento * .05 - ny * .012 + Math.sin(p.t * .7 + p.f) * .008, ay = nx * .012 + Math.cos(p.t * .6 + p.f) * .008;
      if (r > .74) { ax -= nx * (r - .74) * .9; ay -= ny * (r - .74) * .9; } if (r < .42) { ax += nx * (.42 - r) * 1.2; ay += ny * (.42 - r) * 1.2; }
      p.vx += (ax - p.vx * .9) * dt; p.vy += (ay - p.vy * .9) * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.g += (p.vx - p.vy) * dt * 2 + dt * .05 * Math.sin(p.f);
      const x = q.x + p.x * q.rx, y = q.y + p.y * q.ry - Math.sin(this.t * 2.1 + p.f) * 2.2, flor = p.n[0] === "f" && p.n[1] === "l", w = flor ? 13 : 9.5, a = Math.min(1, p.t * 3 + .2, (p.vida - p.t) * .8);
      P.plaquinha(...this.ponto(x + 9, y + 13), p.n, w, p.g, .5, .5, 0, .1, a * .28, false, 1); this.achata(P, .62); P.plaquinha(...this.ponto(x, y), p.n, w, p.g, .5, .5, 0, .99, a, false, 1); this.achata(P, .62);
    }
    // gotas: do jorro, dos arcos que batem na taça e dos fios que batem no tanque
    this.conta += dt * (34 + this.jato * 150);
    while (this.conta > 1) {
      this.conta--; const s = Math.random();
      if (s < .30 + this.jato * .4) this.gotear(640 + acaso(-7, 7), 104, acaso(-60, 60) * (1 + this.jato * 1.3), acaso(230, 330) + this.jato * acaso(330, 560), null, acaso(.6, 1));
      else if (s < .72) { const f = this.quedas[Math.floor(Math.random() * FT.FIOS)]; if (!f.tras || Math.abs(f.x - 640) > 300) this.gotear(f.x + vento * 28, f.y, acaso(-75, 75), acaso(110, 270), f.y + acaso(-8, 16), acaso(.5, .85)); }
      else { const f = this.pingos[Math.floor(Math.random() * FT.ARCOS)]; this.gotear(f.x, f.y, acaso(-45, 45), acaso(80, 170), f.y + acaso(-5, 8), acaso(.4, .65)); }
    }
    for (let i = this.gotas.length - 1; i >= 0; i--) {
      const d = this.gotas[i]; d.vy -= 1150 * dt; d.vx += vento * 130 * dt; d.x += d.vx * dt; d.y -= d.vy * dt;
      // a do jorro cai na taça; se saiu dela, vai até o tanque
      if (d.chao === null && d.vy < 0) { const [u, v] = this.naAgua(d.x, 325, FT.taca); d.chao = Math.abs(u) < .9 ? 325 + acaso(-40, 70) : 722 + acaso(-90, 170); }
      if (d.chao !== null && d.y > d.chao && d.vy < 0) { this.gotas.splice(i, 1); if (d.t > .8 && d.chao > 500) { const [u, v] = this.naAgua(d.x, d.chao); if (u * u + v * v < .9) this.brilhos.push({ x: d.x, y: d.chao, t: 0, n: "anel", v: .7, w: 16 }); } continue; }
      G.plaquinha(...this.ponto(d.x, d.y, 3), "gota", 3.3 * d.t, Math.atan2(-d.vx, Math.abs(d.vy) + 60) * (d.vy < 0 ? -1 : 1), .5, .5, 0, 1, .85);
    }
    // brilhos do sol na água
    this.contaBrilho += dt * 13; while (this.contaBrilho > 1) { this.contaBrilho--; const c = Math.random() < .78 ? q : FT.taca, a = acaso(0, 6.283), r = Math.sqrt(acaso(.15, .92)); this.brilhos.push({ x: c.x + c.rx * r * Math.cos(a), y: c.y + c.ry * r * Math.sin(a), t: 0, n: "estrela", v: acaso(.4, .9), w: acaso(11, 25) * (c === q ? 1 : .7) }); }
    for (let i = this.brilhos.length - 1; i >= 0; i--) {
      const b = this.brilhos[i]; b.t += dt / b.v; if (b.t >= 1) { this.brilhos.splice(i, 1); continue; } const s = Math.sin(b.t * 3.14159);
      if (b.n === "anel") { B.plaquinha(...this.ponto(b.x, b.y), "anel", 4 + b.t * b.w, 0, .5, .5, 0, 1, (1 - b.t) * .7); this.achata(B, .5); } else B.plaquinha(...this.ponto(b.x, b.y), "estrela", b.w * (.5 + .5 * s), b.t * .5, .5, .5, 0, 1.3, s * .95);
    }
    this.bicho(dt, tiro); B.mandar(); P.mandar(); G.mandar(); this.ave.mandar();
  }
  // deita na água a última plaquinha posta: encolhe a altura dela na tela
  achata(l, k) {
    const p = l.p, o = (l.n - 1) * 12, Y = this.Y; let mx = 0, my = 0, mz = 0; for (let i = 0; i < 4; i++) { mx += p[o + i * 3] / 4; my += p[o + i * 3 + 1] / 4; mz += p[o + i * 3 + 2] / 4; }
    for (let i = 0; i < 4; i++) { const j = o + i * 3, h = ((p[j] - mx) * Y.x + (p[j + 1] - my) * Y.y + (p[j + 2] - mz) * Y.z) * (k - 1); p[j] += Y.x * h; p[j + 1] += Y.y * h; p[j + 2] += Y.z * h; }
  }
}

// ---------- pintura da pedra e da água ----------
Fonte.PINTA = `uniform sampler2D pedra, masc; uniform float uParte; varying vec2 vP; ${GLSL_LUZ} ${GLSL_AGUA}
const vec3 EX=vec3(.7071,0.,-.7071), EF=vec3(.7071,0.,.7071);
vec4 arte(vec2 p){ return texture2D(pedra,vec2(p.x/1280.,1.-p.y/1280.)); }
// sombra que a coluna deixa na água e na borda, e a da própria mureta no lado do sol
float sombraCurta(vec2 p, float raio, float fundo, float grossa){
  vec2 w=vec2(p.x+p.y,p.y-p.x)*.7071; // mundo: x e z
  float t=dot(w,vec2(.978,.21)), d=abs(dot(w,vec2(-.21,.978)));
  float s=smoothstep(0.,12.,t)*(1.-smoothstep(grossa*.7,grossa*1.25,d));
  return max(s,smoothstep(raio-3.,raio+3.,length(w-vec2(.978,.21)*fundo)));
}
vec3 agua(vec2 p, float R, float cai, float n, float s, vec2 px){
  float e=1.6, h=onda(p,cai,n,R); vec2 g=vec2(onda(p+vec2(e,0.),cai,n,R)-h,onda(p+vec2(0.,e),cai,n,R)-h)/e;
  float r=length(p)/R, y=p.y/R;
  vec3 c=mix(vec3(.10,.44,.50),vec3(.26,.68,.68),smoothstep(-1.,1.,y+g.y*1.2));
  float luz=rede(p+g*9.)*(1.-s*.8); c+=vec3(.95,.80,.50)*luz*.42;
  c*=mix(1.,.72,s);
  // reflexo do céu dourado nas costas das ondas
  float ceu=smoothstep(.06,.52,g.x*.75-g.y*.65+.18+.16*y); c=mix(c,vec3(1.,.83,.58),ceu*(.62-.30*s));
  c+=vec3(1.,.95,.80)*smoothstep(.42,.72,g.x*.9-g.y*.6)*(1.-s*.7)*.75;
  c*=mix(1.,.74,smoothstep(.80,1.,r)*smoothstep(.35,-.7,y));
  return c;
}
void main(){
  vec4 m=texture2D(masc,vec2(vP.x/1280.,1.-vP.y/1280.)), a=arte(vP); if(uParte>.5) a.a*=m.b; if(a.a<.01) discard;
  vec2 t=vec2((vP.x-640.)/466.,(vP.y-722.)/197.5)*95., b=vec2((vP.x-640.)/235.,(vP.y-325.)/97.)*48.;
  float cima=step(.5,m.b); vec3 w; float sp=0.;
  vec2 o=vec2((vP.x-640.)/583.,(vP.y-720.)/280.);
  if(cima>.5) w=m.g>.4?EX*b.x+EF*b.y+vec3(0.,170.,0.):vec3(0.,max(0.,(927.-vP.y)*.285),0.)+EX*(vP.x-640.)*.2041+EF*16.;
  else if(vP.y<720.||dot(o,o)<1.){ o/=max(1.,length(o)); w=EX*o.x*119.+EF*o.y*119.+vec3(0.,58.,0.); sp=sombraCurta(o*119.,999.,0.,17.); }
  else { float k=sqrt(max(0.,1.-o.x*o.x)); w=EX*o.x*117.+EF*k*117.+vec3(0.,58.-(vP.y-720.-280.*k)*.285,0.); }
  float s=sombraIpe(w), al=a.a; s=max(s,sp*.85);
  vec3 c=a.rgb*vec3(1.07,1.0,.94); c*=mix(vec3(1.),vec3(.76,.64,.72),s);
  // luz da água dançando na pedra de dentro e embaixo da taça
  float dentro=cima>.5?smoothstep(430.,520.,vP.y)*smoothstep(800.,640.,vP.y):(1.-step(1.,dot(o,o)))*smoothstep(690.,560.,vP.y)*smoothstep(1.12,1.0,length(t)/95.);
  c+=vec3(.62,.60,.36)*rede(vec2(vP.x*.23,vP.y*.34)+uT*3.)*.34*dentro*(1.-s*.5);
  if(m.r>.01&&uParte<.5){
    vec2 q=vP; vec3 f=agua(t,95.,95.*${FT.CAI},${FT.FIOS}.,max(sombraIpe(EX*t.x+EF*t.y+vec3(0.,58.,0.)),sombraCurta(t,93.,9.,17.)),q);
    // a coluna espelhada, tremendo com as ondas
    float pe=745.+58.*sqrt(max(0.,1.-pow((vP.x-640.)/150.,2.))), treme=onda(t,80.,13.,95.);
    vec2 e=vec2(640.+(vP.x-640.)*1.+treme*7.,2.*pe-vP.y+treme*5.); vec2 ue=vec2(e.x/1280.,1.-e.y/1280.); vec4 ar=textureLod(pedra,ue,1.6); float ha=textureLod(masc,ue,1.6).b*smoothstep(.5,1.,ar.a)*step(pe,vP.y)*(1.-smoothstep(120.,170.,abs(vP.x-640.)));
    f=mix(f,ar.rgb*vec3(.72,.78,.72),ha*.46*smoothstep(960.,790.,vP.y));
    f*=mix(.62,1.,smoothstep(0.,26.,length((vP-vec2(640.,745.))*vec2(1.,2.4))-148.));
    c=mix(c,f,m.r);
  }
  if(m.g>.01){ vec3 f=agua(b*1.0,48.,48.*${FT.CAI_TACA},${FT.ARCOS}.,max(sombraIpe(EX*b.x+EF*b.y+vec3(0.,170.,0.)),sombraCurta(b,47.,6.,9.)),vP); f*=mix(.66,1.,smoothstep(0.,16.,length((vP-vec2(640.,322.))*vec2(1.,1.9))-62.)); c=mix(c,f,m.g); }
  gl_FragColor=vec4(c,al);
}`;

// ---------- pintura dos fios ----------
Fonte.FIO_V = `attribute vec4 de, ate; uniform vec3 uX,uY,uD; uniform float uT,uJato,uVento; varying vec3 vF; varying float vTipo;
vec2 em(float t){ vec2 a=de.xy,b=ate.xy; float alto=de.w;
  if(ate.w>.5){ float x=mix(a.x,b.x,t)+(sin(uT*1.3+ate.z)*1.1+uVento*6.5)*t*t; float y=a.y+alto*t+(b.y-a.y-alto)*t*t; return vec2(x,y); }
  alto*=1.+uJato*4.2+.10*sin(uT*5.+ate.z); return vec2(mix(a.x,b.x,t)+uVento*3.*t*t,mix(a.y,b.y,t*t)+alto*4.*t*(1.-t)*(1.-.3*t)); }
void main(){ float t=position.x; vec2 p=em(t), d=normalize(em(t+.02)-em(t-.02)); float w=de.z*.5;
  w*=ate.w>.5?mix(1.25,.72,smoothstep(0.,.35,t))+.35*smoothstep(.6,1.,t)+uJato*.14:.9-.25*t+uJato*.22;
  p+=vec2(-d.y,d.x)*position.y*w; vF=vec3(position.y,t,ate.z); vTipo=ate.w;
  vec3 q=uX*p.x+uY*p.y+uD*(${FT.FRENTE}.+2.); gl_Position=projectionMatrix*viewMatrix*vec4(q,1.); }`;
Fonte.FIO_F = `uniform float uT; varying vec3 vF; varying float vTipo;
float az(vec2 p){ return fract(sin(dot(p,vec2(41.3,289.1)))*43758.5); }
float ru(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(az(i),az(i+vec2(1.,0.)),f.x),mix(az(i+vec2(0.,1.)),az(i+1.),f.x),f.y); }
void main(){ float x=vF.x, t=vF.y, c=pow(t,.62); 
  float fio=ru(vec2(x*2.6+vF.z*9.,c*5.-uT*4.6)), fino=ru(vec2(x*5.+vF.z*3.,c*11.-uT*7.5));
  float borda=1.-smoothstep(.45,1.,abs(x)+(fino-.5)*.45*smoothstep(.1,.9,t));
  float rala=vTipo>.5?mix(.95,.70,t):mix(.9,.55,t); float furo=smoothstep(.12,.42,fio+(1.-t)*.35);
  vec3 cor=mix(vec3(.50,.80,.82),vec3(1.,.97,.90),smoothstep(.40,.80,fio*.55+fino*.5+(1.-abs(x+.25))*.18));
  gl_FragColor=vec4(cor,borda*rala*furo*.86); if(gl_FragColor.a<.01) discard; }`;
