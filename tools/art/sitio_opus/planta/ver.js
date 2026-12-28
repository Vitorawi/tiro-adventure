// Abre a planta do sítio num Chromium sem placa de vídeo, com o laço parado, e fotografa.
// Uso: NODE_PATH=$(npm root -g) node ver.js <pasta de saída> [largura] [altura] [fotos separadas por vírgula, "fase:lugar", ex.: 1:primeira,2:toda,1:animais]
const { chromium } = require("playwright"), http = require("http"), fs = require("fs"), path = require("path");
(async () => {
  const saida = process.argv[2] || "/tmp", W = +process.argv[3] || 390, H = +process.argv[4] || 844, raiz = path.join(__dirname, "pagina"); fs.mkdirSync(saida, { recursive: true });
  const sv = http.createServer((q, a) => { const p = path.join(raiz, q.url === "/" ? "index.html" : q.url.split("?")[0]); if (!fs.existsSync(p)) { a.writeHead(404); return a.end(); } a.writeHead(200, { "content-type": p.endsWith("js") ? "text/javascript" : p.endsWith("html") ? "text/html" : "image/jpeg" }); a.end(fs.readFileSync(p)); }).listen(0);
  const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  const pg = await (await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 2, hasTouch: true, isMobile: true })).newPage();
  let falas = 0; pg.on("console", m => { if (!/ReadPixels|ERR_|Failed to load/.test(m.text()) && ++falas < 6) console.log(m.text().slice(0, 900)); }); pg.on("pageerror", e => console.log("ERRO", e.stack.slice(0, 500)));
  await pg.addInitScript(() => { window.__parado = window.__foto = true; });
  await pg.goto(`http://localhost:${sv.address().port}/`, { waitUntil: "domcontentloaded" }); await pg.waitForFunction(() => window.__planta?.pronto, null, { timeout: 25000 }); await pg.waitForTimeout(300);
  await pg.addStyleTag({ content: ".placa { transition: none !important; }" }); let antes = 1;
  for (const c of (process.argv[5] || "1:primeira").split(",")) {
    const [f, id] = c.split(":"); if (+f !== antes) await pg.evaluate(f => __planta.trocarFase(f, false), antes = +f);
    await pg.evaluate(i => { if (i === "toda" || i === "primeira") __planta.verModo(i); else __planta.escolher(i); __planta.passo(.05, 90); }, id); await pg.screenshot({ path: path.join(saida, `${f}_${id}.jpg`), type: "jpeg", quality: 88 });
  }
  if (process.argv[6]) await require(path.resolve(process.argv[6]))({ pg, saida });
  await b.close(); sv.close();
})();
