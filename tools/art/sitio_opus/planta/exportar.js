// Leva a prévia para o jogo: abre a planta parada e grava, em JSON e imagem, tudo que ela desenhou.
// Quem lê o resultado são tools/sitio_art.py (desenhos) e tools/build_farm.py (sala do Sítio).
// Uso: NODE_PATH=$(npm root -g) node exportar.js <pasta de saída>
// O jogo usa só a fase "Tudo de hoje", com três diferenças da prévia: sem os lotes marcados (nada aparece antes de servir para algo),
// com o gramado, a mata e a estrada seguindo até a borda da sala, e sem as mudas que só anunciavam o futuro.
const { chromium } = require("playwright"), http = require("http"), fs = require("fs"), path = require("path");
// a mata que fecha as bordas: [x, z, tamanho, cor], sorteada longe do rio, das estradas e do que é do sítio
const CAMPO = fs.readFileSync(path.join(__dirname, "campo.js"), "utf8"), ENFEITES = fs.readFileSync(path.join(__dirname, "enfeites.js"), "utf8");
const TROCAS = {
  "lugares.js": s => s
    .replace("const RIO = [[-2940, -1050]", "const RIO = [[-3620, -960], [-2940, -1050]")
    .replace("[1890, 100], [2400, 230]]", "[1890, 100], [2400, 230], [2806, 402], [3265, 748], [3611, 1165], [4080, 1676], [4567, 2218]]") // depois da lagoa ele segue pelo campo da frente
    .replace(/const LOTES = \[[\s\S]*?\n\];/, "const LOTES = [];").replace(/const MARCADOS = .*;/, "const MARCADOS = [];")
    .replace("[-2400, 40]", "[-3100, 40]").replace("[-2460, -1400], [60, -1400]", "[-3300, -1400], [60, -1400]").replaceAll("2, 92, [[", "2, 104, [[").replaceAll("2, 84, [[", "2, 98, [[").replaceAll("[1, 1, 44, [[", "[1, 1, 60, [["),
  "chao.js": s => s.replace("[2040, -343, .7, 0]", "[2260, -430, .8, 0]") // esta tapava o sapo
    .replace(/const LADO = .*/, "const LADO = { x0: -4100, x1: 5100, z0: -4200, z1: 5000, t: 9200 };")
    .replace("w: 66 + 8 * Math.sin(i * .21)", "w: 66 * (1 + 1.3 * Math.max(0, ((1750 + (p.x + p.z) * .40825) / 2 - 1470) / 700)) + 8 * Math.sin(i * .21)")
    .replace("NA_ILHA = (x, z) =>", "NA_ILHA = (x, z) => !LEITO.some(p => Math.hypot(p.x - x, p.z - z) < p.w + 12); window.NA_ILHA_VELHA = (x, z) =>")
    .replace("i <= 260; i++", "i <= 353; i++").replaceAll("i / 260", "i / 353")
    .replace("const PASSOS =", CAMPO + "\nconst PASSOS =").replace("if (SEM_FLOR.some(", "if (!LONGE_RIO(X, Z, 60) || EM_LAVOURA(X, Z, 50) || NA_ESTRADA(X, Z) || SEM_FLOR.some(")
    .replace("g.drawImage(manchas, LADO.x0, LADO.z0, LADO.t, LADO.t);", "g.drawImage(manchas, LADO.x0, LADO.z0, LADO.t, LADO.t); pintarCampo(g);")
    .replace("if (fase) { g.beginPath(); g.arc(...POCO", "pintarTerreiros(g, a, caixa); if (fase) { g.beginPath(); g.arc(...POCO")
    .replace('for (const [x, z] of PASSOS) { g.fillStyle = "#e9cfa6"', 'pintarPisos(g, caixa); for (const [x, z] of PASSOS) { g.fillStyle = "#e9cfa6"'),
  "agua.js": s => s.replace("i < 252; i += 3", "i < 349; i += 3").replace("r < .34", "r < .56").replace("r < .5)", "r < .70)").replace("r < .78", "r < .80").replace('sor() < .5 ? "pedra0" : "pedra1"', 'sor() < .25 ? "pedra1" : "pedra2"').replace("Math.min(.9999, u)", "Math.min(1.357, u)"), // as pedras e as taboas seguem o rio até o fim
  "relva.js": s => s.replace(/MAX_TUFOS = \d+/, "MAX_TUFOS = 60000").replace("L = 980", "L = 1600"),
  "recantos.js": s => s.replace(/^so\(1, 1, \[\[1310, 290\].*$/m, "").replace(/^peca\(1500, 640, 1, 2.*$/m, "") + ENFEITES,
};
(async () => {
  const saida = process.argv[2] || "/tmp/sitio_dados", raiz = path.join(__dirname, "pagina"); fs.mkdirSync(saida, { recursive: true });
  const sv = http.createServer((q, a) => { const p = path.join(raiz, q.url === "/" ? "index.html" : q.url.split("?")[0]); if (!fs.existsSync(p)) { a.writeHead(404); return a.end(); } a.writeHead(200, { "content-type": p.endsWith(".js") ? "text/javascript" : "text/html" }); const troca = TROCAS[path.basename(p)]; a.end(troca ? troca(fs.readFileSync(p, "utf8")) : fs.readFileSync(p)); }).listen(0);
  const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  const pg = await (await b.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 })).newPage(); pg.on("pageerror", e => console.log("ERRO", e.stack.slice(0, 400)));
  await pg.addInitScript(() => { window.__parado = window.__foto = true; });
  await pg.goto(`http://localhost:${sv.address().port}/`, { waitUntil: "domcontentloaded" }); await pg.waitForFunction(() => window.__planta?.pronto, null, { timeout: 25000 });
  const png = (nome, url) => fs.writeFileSync(path.join(saida, nome), Buffer.from(url.split(",")[1], "base64"));
  const r3 = v => typeof v === "number" ? Math.round(v * 1000) / 1000 : v;
  await pg.evaluate(() => { // cada peça guarda de que arquivo veio
    const l = __planta.lote; for (const n of ["pe", "chao", "bola", "plana"]) { const era = l[n].bind(l); l[n] = (...a) => { era(...a); const p = (new Error().stack.match(/\/(\w+)\.js/g) || []).map(v => v.slice(1, -3)).find(v => v !== "viva") || "viva"; l.fila.at(-1).mod = p; }; }
    const fecha = l.fecha.bind(l); l.fecha = t => { window.__fila = l.fila.map(f => ({ ...f, o: { ...f.o } })); fecha(t); };
  });
  await pg.evaluate(() => { __planta.trocarFase(1, false); __planta.verModo("toda"); __planta.passo(.001, 2); });
  const tudo = { pecas: await pg.evaluate(() => window.__fila) };
  png("chao.png", await pg.evaluate(() => { let c; __planta.cena.traverse(o => { const m = Array.isArray(o.material) ? o.material[0] : o.material; if (m?.map?.image?.width === 4096) c = m.map.image; }); return c.toDataURL("image/png"); }));
  tudo.tufos = await pg.evaluate(() => { const a = RELVA.g.attributes, n = RELVA.n; return Object.fromEntries(["iLugar", "iQ", "iJeito", "iCor", "iMato"].map(k => [k, Array.from(a[k].array.slice(0, n * a[k].itemSize))])); });
  Object.assign(tudo, await pg.evaluate(() => ({ q: SITIO.q, pinos: SITIO.pinos, tam: SITIO.tam, chaoQ: CHAO.q, chaoTam: CHAO.tam, casaTam: SITIO.casaTam, casaCorte: SITIO.casaCorte, NOS, TRECHOS, ESTRADAS, LOTES, MARCADOS, MATO, MOITAS: typeof MOITAS === "undefined" ? [] : MOITAS, LEITO, LADO, VOLTA, LAGOA, RIO, PONTES, PASSOS })));
  for (const [n, k] of [["atlas.webp", "SITIO.atlas"], ["casa.webp", "SITIO.casa"], ["grama.webp", "CHAO.grama"], ["terra.webp", "CHAO.terra"], ["tufos.webp", "CHAO.tufos"]]) png(n, await pg.evaluate(k));
  fs.writeFileSync(path.join(saida, "sitio.json"), JSON.stringify(tudo, (k, v) => r3(v)));
  console.log(tudo.pecas.length, "peças,", tudo.tufos.iMato.length, "tufos"); await b.close(); sv.close();
})();
