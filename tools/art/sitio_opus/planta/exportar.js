// Leva a prévia para o jogo: abre a planta parada e grava, em JSON e imagem, tudo que ela desenhou.
// Quem lê o resultado são tools/sitio_art.py (desenhos) e tools/build_farm.py (sala do Sítio).
// Uso: NODE_PATH=$(npm root -g) node exportar.js <pasta de saída>
// O jogo usa só a fase "Tudo de hoje", com três diferenças da prévia: sem os lotes marcados (nada aparece antes de servir para algo),
// com o gramado, a mata e a estrada seguindo até a borda da sala, e sem as mudas que só anunciavam o futuro.
const { chromium } = require("playwright"), http = require("http"), fs = require("fs"), path = require("path");
// a mata que fecha as bordas: [x, z, tamanho, cor], sorteada longe do rio, das estradas e do que é do sítio
const MATA = `
MATO.push([-1500, 330, .9, 0], [-1640, 470, .75, 2], [-2230, 250, .95, 1], [-1880, 640, .9, 0], [-1330, 700, .8, 1], [-1010, 860, .85, 0], [-1700, -1830, .9, 1], [-2080, -1700, .85, 0], [-2330, -1950, .95, 2], [-1890, -2150, .8, 0], [-480, -2260, .85, 1], [-1080, -2330, .9, 0], [390, 1420, .75, 0]);
{
  let s = 4177; const sor = () => (s = s * 16807 % 2147483647) / 2147483647, longeDe = (x, z, v, r) => v.every(([a, b]) => Math.hypot(a - x, b - z) > r);
  const perto = (x, z) => ESTRADAS.some(([, , , v]) => v.some((p, i) => { if (!i) return false; const [a, b] = v[i - 1], dx = p[0] - a, dz = p[1] - b, u = Math.max(0, Math.min(1, ((x - a) * dx + (z - b) * dz) / (dx * dx + dz * dz))); return Math.hypot(a + dx * u - x, b + dz * u - z) < 120; }));
  const velha = [[2107, -517], [1783, -986], [1426, -1503], [993, -1848], [480, -2154], [40, -2483], [-636, -2622], [-1505, -2658], [-2177, -2640], [-2610, -2511], [-2742, -1995], [-2760, -1100], [-2670, 120], [-2430, 616], [-2068, 902], [-1678, 1043], [-1180, 1228], [-780, 1661], [-220, 1915], [420, 1936], [1017, 1788], [1508, 1428], [1917, 999], [2107, 521]];
  const dentro = (x, z) => { let d = false; for (let i = 0, j = velha.length - 1; i < velha.length; j = i++) { const [a, b] = velha[i], [c, e] = velha[j]; if (b > z !== e > z && x < (c - a) * (z - b) / (e - b) + a) d = !d; } return d; };
  for (let i = 0; i < 9000; i++) { const x = LADO.x0 + sor() * LADO.t, z = LADO.z0 + sor() * LADO.t, U = (x - z) * .7071, V = -(x + z) * .40825;
    if (U < -1960 || U > 2110 || V < -1190 || V > 1760 || dentro(x, z) || perto(x, z) || LEITO.some(p => Math.hypot(p.x - x, p.z - z) < p.w + 95) || !longeDe(x, z, MATO, 175 + 110 * sor())) continue;
    MATO.push([x, z, .72 + sor() * .38, sor() * 3 | 0]); }
}`;
const CAMPINA = "[-2350, 170, 1650, 300], [-2050, 560, 1400, 330], [-1990, -1880, 560, 420], [-2560, -1900, 640, 480], [-2400, -2480, 2300, 330], [1240, 250, 460, 330], [230, 1290, 260, 260], ";
const TROCAS = {
  "lugares.js": s => s
    .replace("const RIO = [[-2940, -1050]", "const RIO = [[-3620, -960], [-2940, -1050]")
    .replace(/const LOTES = \[[\s\S]*?\n\];/, "const LOTES = [];").replace(/const MARCADOS = .*;/, "const MARCADOS = [];")
    .replace(/\[1, 1, 44, \[\[-?\d+, -?\d+\], \[-?\d+, -?\d+\]\]\],?/g, "").replace("[-2400, 40]", "[-3100, 40]").replace("[-2460, -1400], [60, -1400]", "[-3300, -1400], [60, -1400]"),
  "chao.js": s => s
    .replace(/const LADO = .*/, "const LADO = { x0: -3560, x1: 2800, z0: -3660, z1: 2700, t: 6360 };")
    .replace("NA_ILHA = (x, z) =>", "NA_ILHA = (x, z) => !LEITO.some(p => Math.hypot(p.x - x, p.z - z) < p.w + 12); window.NA_ILHA_VELHA = (x, z) =>")
    .replace("const PASSOS =", MATA + "\nconst PASSOS =").replace("const VAGO = [", "const VAGO = [" + CAMPINA).replace("florir(g, VAGO, 860)", "florir(g, VAGO, 1500)"),
  "relva.js": s => s.replace(/MAX_TUFOS = \d+/, "MAX_TUFOS = 14000"),
  "recantos.js": s => s.replace(/^so\(1, 1, \[\[1310, 290\].*$/m, "").replace(/^peca\(1500, 640, 1, 2.*$/m, ""),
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
  Object.assign(tudo, await pg.evaluate(() => ({ q: SITIO.q, tam: SITIO.tam, chaoQ: CHAO.q, chaoTam: CHAO.tam, casaTam: SITIO.casaTam, casaCorte: SITIO.casaCorte, NOS, TRECHOS, ESTRADAS, LOTES, MARCADOS, MATO, MOITAS: typeof MOITAS === "undefined" ? [] : MOITAS, LEITO, LADO, LAGOA, RIO, PONTES, PASSOS })));
  for (const [n, k] of [["atlas.webp", "SITIO.atlas"], ["casa.webp", "SITIO.casa"], ["grama.webp", "CHAO.grama"], ["terra.webp", "CHAO.terra"], ["tufos.webp", "CHAO.tufos"]]) png(n, await pg.evaluate(k));
  fs.writeFileSync(path.join(saida, "sitio.json"), JSON.stringify(tudo, (k, v) => r3(v)));
  console.log(tudo.pecas.length, "peças,", tudo.tufos.iMato.length, "tufos"); await b.close(); sv.close();
})();
