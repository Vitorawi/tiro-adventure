// Assa a prévia da praça para o jogo: chão e paisagem em pedaços, o muro, o arco e a sombra da copa, e a lista de
// tudo o que fica em pé (assado.json). Quem monta as peças do jogo a partir daqui é tools/praca_art.py.
// Uso: NODE_PATH=$(npm root -g) node assar.js <pasta de saída>
const { chromium } = require("playwright"), http = require("http"), fs = require("fs"), path = require("path");
const RAIZ = path.join(__dirname, "pagina"), SAIDA = path.resolve(process.argv[2] || "/tmp/assado");
// Pedaços do fundo, em unidades de tela da prévia: x0, x1, y0, y1 e pontos por unidade.
const PEDACOS = {
  meio: [-600, 600, -760, 600, 1.4], esquerda: [-1196, -600, -1160, 1180, 1], direita: [600, 1196, -1160, 1180, 1],
  acima: [-600, 600, 600, 1180, 1], abaixo: [-600, 600, -1160, -760, 1], vale: [-1196, 1196, 1180, 2944, .6], beira: [-1196, 1196, -1420, -1160, .6],
};
const TROCAS = {
  "jardim.js": [
    ["return { x: tx - quina * w, y: ty, w, h };", "this.lista[this.lista.length-1].ficha={t:'pe',nome,x,y,z,w,h,tx,ty,quina,vira,frente,us,luz:luz*this.sombreado(x,z),j:jeito?jeito(.3,0):[0,0]}; return { x: tx - quina * w, y: ty, w, h };"],
    ["this.alvo(\"planta\", { x: tx - w / 2, y: ty - h, w, h }", "this.lista[this.lista.length-1].ficha={t:'cai',nome,x,y,z,w,h,tx,ty,vira,luz,j:jeito(.5,1)}; this.alvo(\"planta\", { x: tx - w / 2, y: ty - h, w, h }"],
    ["fundo: fundo ?? (c[0] + d[0] + c[2] + d[2]) * .2885 }));", "fundo: fundo ?? (c[0] + d[0] + c[2] + d[2]) * .2885 })); this.lista[this.lista.length-1].ficha={t:'face',nome,l};"],
  ],
  // o vale sai pintado e parado: quem faz a água, as nuvens e o vento é o jogo
  "paisagem.js": [["gl_FragColor=vec4(c,1.); }`,", "gl_FragColor=vec4(pinta(vUv),1.); }`,"]],
  // a sombra da copa também se mexe no jogo: aqui o chão sai sem ela
  "ipe.js": [["float sombraIpe(vec3 p){", "float sombraIpe(vec3 p){ return 0.;"]],
};
function servir(q, a) {
  const nome = q.url === "/" ? "index.html" : q.url.split("?")[0].slice(1), p = path.join(RAIZ, nome);
  if (!fs.existsSync(p)) { a.writeHead(404); return a.end(); }
  let c = fs.readFileSync(p);
  if (TROCAS[nome]) { c = c.toString(); for (const [de, para] of TROCAS[nome]) { if (!c.includes(de)) throw Error("não achei em " + nome + ": " + de); c = c.replace(de, () => para); } }
  a.writeHead(200, { "content-type": nome.endsWith("js") ? "text/javascript" : nome.endsWith("html") ? "text/html" : "image/jpeg" }); a.end(c);
}
(async () => {
  fs.mkdirSync(SAIDA, { recursive: true });
  const sv = http.createServer(servir).listen(0);
  const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  const pg = await (await b.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true })).newPage();
  pg.on("pageerror", e => console.log("ERRO", e.stack.slice(0, 500)));
  await pg.addInitScript(() => { window.__parado = true; window.__foto = true; let s = 7; Math.random = () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; });
  await pg.goto(`http://localhost:${sv.address().port}/`); await pg.waitForFunction(() => window.__planta, null, { timeout: 60000 }); await pg.waitForTimeout(500);
  const guardar = (n, url) => fs.writeFileSync(path.join(SAIDA, n + ".png"), Buffer.from(url.split(",")[1], "base64"));
  const dados = await pg.evaluate(() => {
    const { r, cena, jardim, ipe } = __planta; __planta.passo(.05, 3); window.__f = cena.children.slice();
    window.__retrato = ([x0, x1, y0, y1], k, fundo) => {
      const X = new T.Vector3(1, 0, -1).normalize(), D = new T.Vector3(1, 1, 1).normalize(), Y = new T.Vector3().crossVectors(D, X).normalize();
      const c = new T.OrthographicCamera((x0 - x1) / 2, (x1 - x0) / 2, (y1 - y0) / 2, (y0 - y1) / 2, 1, 14000);
      c.position.copy(D).multiplyScalar(6000).addScaledVector(X, (x0 + x1) / 2).addScaledVector(Y, (y0 + y1) / 2); c.lookAt(c.position.clone().sub(D)); c.updateMatrixWorld();
      if (fundo !== undefined) { cena.background = null; r.setClearColor(fundo, 1); }
      r.setPixelRatio(1); r.setSize(Math.round((x1 - x0) * k), Math.round((y1 - y0) * k), false); r.render(cena, c); return r.domElement.toDataURL("image/png");
    };
    // o que vive ou fica em pé sai da foto do chão; volta só o meio-fio, que é deitado
    const VIVO = i => (i >= 34 && i <= 40) || (i >= 42 && i <= 49) || i > 50; __f.forEach((o, i) => { if (VIVO(i)) o.visible = false; });
    for (const o of __f) o.material?.uniforms?.uCam?.value.set(0, 900);
    const so = f => { const g = jardim.costurar(jardim.lista.filter(f)); g.frustumCulled = false; return g; }, face = o => o.ficha?.t === "face";
    const deitada = o => face(o) && Math.max(...o.ficha.l.map(p => p[1])) <= 2; const meioFio = so(deitada); cena.add(meioFio);
    window.__so = so; window.__face = face; window.__deitada = deitada;
    return {
      pecas: jardim.lista.filter(o => o.ficha && o.ficha.t !== "face").map(o => ({ ...o.ficha, fundo: o.fundo })),
      matos: ipe.matos.map(({ x, z, w, n, vira }) => ({ x, z, w, n, vira, luz: 1 - .2 * ipe.sombraEm(x, z) })),
      semficha: jardim.lista.filter(o => !o.ficha).length, copa: { LADO_IPE, PE_IPE, ONDE_IPE },
      chao: { NOS, TRECHOS, ESTRADA, CAMINHOS: CAMINHOS.map(c => c.slice()), TIGELA, POSTES, PORTAO, TOCO, CANTEIROS, BANCOS, LUGARES: LUGARES.map(l => ({ id: l.id, x: l.x, z: l.z })), troncos: Trilha.troncos, arvores: ARVORES.map(a => a.slice(0, 4)), moitas: MOITAS.map(m => m.slice(0, 4)) }, faces: jardim.lista.filter(o => face(o) && !deitada(o)).length,
    };
  });
  for (const [n, [x0, x1, y0, y1, k]] of Object.entries(PEDACOS)) {
    const sobra = 4, fina = k > .7 ? 2 : 1; // foto com o dobro de pontos, reduzida depois
    guardar("fundo_" + n, await pg.evaluate(([c, k]) => __retrato(c, k), [[x0 - sobra * (x0 > -1190 ? 1 : 0), x1 + sobra * (x1 < 1190 ? 1 : 0), y0 - sobra, y1 + sobra], k * fina]));
  }
  // muro e arco, sem fundo: uma foto no preto e outra no branco dizem o que é transparente
  const CORTES = { muro_e: [-930, -240, -700, 80], muro_d: [-190, 60, -720, -480], arco: [-330, -100, -560, -180] };
  const LADO = { muro_e: "o.ficha.nome==='muro'&&Math.min(...o.ficha.l.map(p=>p[0]))<500", muro_d: "o.ficha.nome==='muro'&&Math.min(...o.ficha.l.map(p=>p[0]))>=500", arco: "o.ficha.nome==='arco'" };
  for (const n in CORTES) {
    await pg.evaluate(f => { __planta.cena.children.forEach(o => { if (!o.isLight) o.visible = false; }); const t = eval("o=>" + f); window.__m && __planta.cena.remove(__m); window.__m = __so(o => __face(o) && !__deitada(o) && t(o)); __planta.cena.add(__m); }, LADO[n]);
    for (const [f, cor] of [["p", 0], ["b", 0xffffff]]) guardar(n + "_" + f, await pg.evaluate(([c, cor]) => __retrato(c, 3, cor), [CORTES[n], cor]));
  }
  // a sombra da copa no chão: preto é sol, branco é sombra
  guardar("sombra_copa", await pg.evaluate(() => {
    const { cena } = __planta; __m.visible = false; const g = new T.PlaneGeometry(1600, 1400); g.rotateX(-Math.PI / 2); g.translate(-200, 0, 0);
    const u = {}; for (const o of __f) Object.assign(u, o.material?.uniforms || {});
    const m = new T.Mesh(g, new T.ShaderMaterial({ uniforms: u, vertexShader: "varying vec3 vM; void main(){ vM=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }", fragmentShader: GLSL_LUZ + "varying vec3 vM; void main(){ gl_FragColor=vec4(vec3(sombraIpeConta(vM)),1.); }" }));
    cena.add(m); return __retrato([-660, 340, -160, 560], 1, 0); }));
  dados.pedacos = PEDACOS; dados.cortes = CORTES; fs.writeFileSync(path.join(SAIDA, "assado.json"), JSON.stringify(dados));
  console.log(dados.pecas.length, "peças,", dados.matos.length, "matinhos,", dados.semficha, "sem ficha,", dados.faces, "faces em pé");
  await b.close(); sv.close();
})();
