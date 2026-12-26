// Abre a planta num Chromium sem placa de vídeo, com o laço parado, e fotografa.
// Uso: NODE_PATH=$(npm root -g) node ver.js <pasta de saída> [largura] [altura]
const { chromium } = require("playwright"), http = require("http"), fs = require("fs"), path = require("path");
(async () => {
  const saida = process.argv[2] || "/tmp", W = +process.argv[3] || 390, H = +process.argv[4] || 844, raiz = path.join(__dirname, "pagina");
  const sv = http.createServer((q, a) => { const p = path.join(raiz, q.url === "/" ? "index.html" : q.url.split("?")[0]); if (!fs.existsSync(p)) { a.writeHead(404); return a.end(); } a.writeHead(200, { "content-type": p.endsWith("js") ? "text/javascript" : p.endsWith("html") ? "text/html" : "image/jpeg" }); a.end(fs.readFileSync(p)); }).listen(0);
  const b = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
  const pg = await (await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 2, hasTouch: true, isMobile: true })).newPage();
  pg.on("console", m => console.log(m.text().slice(0, 300))); pg.on("pageerror", e => console.log("ERRO", e.stack.slice(0, 500)));
  await pg.addInitScript(() => { window.__parado = true; window.__foto = true; });
  await pg.goto(`http://localhost:${sv.address().port}/`); await pg.waitForFunction(() => window.__planta, null, { timeout: 60000 }); await pg.waitForTimeout(300);
  const foto = async n => { await pg.screenshot({ path: path.join(saida, n + ".jpg"), type: "jpeg", quality: 88 }); };
  const passo = (dt, n) => pg.evaluate(([dt, n]) => __planta.passo(dt, n), [dt, n]);
  const toque = async (x, y) => { await pg.touchscreen.tap(x, y); };
  await passo(.05, 4); await foto("a_tudo");
  const cena = (process.argv[5] || "").split(",").filter(Boolean);
  for (const id of cena) { if (/^\d+$/.test(id)) { await pg.evaluate(n => { __planta.escolher(null); __planta.capitulo(n); }, +id); } else await pg.evaluate(i => { __planta.capitulo(24); __planta.escolher(i); }, id); await pg.evaluate(() => { __planta.passo(.05, 2); }); await passo(.05, 30); await foto("c_" + id); }
  if (process.argv[6]) await require(path.resolve(process.argv[6]))({ pg, passo, foto, toque });
  await b.close(); sv.close();
})();
