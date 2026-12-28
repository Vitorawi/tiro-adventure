// Leva a prévia para o jogo: abre a planta parada e grava, em JSON e imagem, tudo que ela desenhou.
// Quem lê o resultado são tools/sitio_art.py (desenhos) e tools/build_farm.py (sala do Sítio).
// Uso: NODE_PATH=$(npm root -g) node exportar.js <pasta de saída>
// O jogo usa só a fase "Tudo de hoje", com três diferenças da prévia: sem os lotes marcados (nada aparece antes de servir para algo),
// com o gramado, a mata e a estrada seguindo até a borda da sala, e sem as mudas que só anunciavam o futuro.
const { chromium } = require("playwright"), http = require("http"), fs = require("fs"), path = require("path");
// a mata que fecha as bordas: [x, z, tamanho, cor], sorteada longe do rio, das estradas e do que é do sítio
const MATA = `const NA_ESTRADA = (x, z) => ESTRADAS.some(([, , l, v]) => v.some((p, i) => { if (!i) return false; const [a, b] = v[i - 1], dx = p[0] - a, dz = p[1] - b, u = Math.max(0, Math.min(1, ((x - a) * dx + (z - b) * dz) / (dx * dx + dz * dz))); return Math.hypot(a + dx * u - x, b + dz * u - z) < l / 2 + 20; }));
const CAMPOS = [[1820, 1780, 800, 640], [1660, 3600, 500, 560], [3950, 1150, 430, 620], [3380, 2700, 480, 460]];
MATO.push([-1500, 330, .9, 0], [-1640, 470, .75, 2], [-2230, 250, .95, 1], [-1880, 640, .9, 0], [-1330, 700, .8, 1], [-1010, 860, .85, 0], [-1700, -1830, .9, 1], [-2080, -1700, .85, 0], [-2330, -1950, .95, 2], [-1890, -2150, .8, 0], [-480, -2260, .85, 1], [-1080, -2330, .9, 0], [390, 1420, .75, 0]);
{
  let s = 4177; const sor = () => (s = s * 16807 % 2147483647) / 2147483647, longeDe = (x, z, v, r) => v.every(([a, b]) => Math.hypot(a - x, b - z) > r);
  const perto = (x, z) => ESTRADAS.some(([, , , v]) => v.some((p, i) => { if (!i) return false; const [a, b] = v[i - 1], dx = p[0] - a, dz = p[1] - b, u = Math.max(0, Math.min(1, ((x - a) * dx + (z - b) * dz) / (dx * dx + dz * dz))); return Math.hypot(a + dx * u - x, b + dz * u - z) < 120; }));
  const velha = [[2107, -517], [1783, -986], [1426, -1503], [993, -1848], [480, -2154], [40, -2483], [-636, -2622], [-1505, -2658], [-2177, -2640], [-2610, -2511], [-2742, -1995], [-2760, -1100], [-2670, 120], [-2430, 616], [-2068, 902], [-1678, 1043], [-1180, 1228], [-780, 1661], [-220, 1915], [420, 1936], [1017, 1788], [1508, 1428], [1917, 999], [2107, 521]];
  const dentro = (x, z) => { let d = false; for (let i = 0, j = velha.length - 1; i < velha.length; j = i++) { const [a, b] = velha[i], [c, e] = velha[j]; if (b > z !== e > z && x < (c - a) * (z - b) / (e - b) + a) d = !d; } return d; };
  // em volta do sítio a mata vem em grupos, com campo aberto entre eles; na frente ela é mais rala, para a vista passar
  const grupo = (x, z) => Math.sin(x * .0021 + 1.9 * Math.sin(z * .0013)) * Math.sin(z * .0025 + 1.4 * Math.sin(x * .0017)) + .35 * Math.sin(x * .0067 + z * .0043);
  for (let i = 0; i < 16000; i++) { const x = LADO.x0 + sor() * LADO.t, z = LADO.z0 + sor() * LADO.t, U = (x - z) * .7071, V = -(x + z) * .40825, frente = V < -1150, g = grupo(x, z);
    if (U < -2330 || U > 2490 || V < -3500 || V > 1790 || dentro(x, z) || Math.hypot(x - 1900, z + 160) < 340 || perto(x, z) || g < (frente ? .60 : .02) || CAMPOS.some(([a, b, w, d]) => x > a - 130 && x < a + w + 130 && z > b - 130 && z < b + d + 130) || LEITO.some(p => Math.hypot(p.x - x, p.z - z) < p.w + 95) || !longeDe(x, z, MATO, (frente ? 125 : 170) + 130 * sor())) continue;
    MATO.push([x, z, .72 + sor() * .42, sor() * 3 | 0]); }
}`;
// lavouras do campo da frente, só para ver: [x, z, largura, fundo, planta, tamanho, passo de lado, passo de fundo]
const CAMPOS = [[1820, 1780, 800, 640, "wheat4", .47, 70, 66], [1660, 3600, 500, 560, "girassois", .40, 92, 84], [3950, 1150, 430, 620, "wheat4", .47, 70, 66]];
const LAVOURAS = `
for (const [x, z, w, d, n, k, px, pz] of ${JSON.stringify(CAMPOS)}) peca(0, 0, 1, 1, g => {
  const o = new Obra(); cerca(o, x - 50, z - 50, x + w + 50, z - 50, COR.mad); cerca(o, x - 50, z - 50, x - 50, z + d + 50, COR.mad); cerca(o, x - 50, z + d + 50, x + w + 50, z + d + 50, COR.mad); cerca(o, x + w + 50, z - 50, x + w + 50, z + d + 50, COR.mad);
  for (let a = x + px / 2; a < x + w; a += px) for (let b = z + pz / 2; b < z + d; b += pz) desenho(o, n, a + (sorte() - .5) * 16, b + (sorte() - .5) * 16, { k: k * (.88 + sorte() * .24), vira: sorte() < .5, vento: 1.2, sa: .2 }); g.add(o.malha());
});
so(1, 1, [["fardos", 3560, 2900, { k: .52, ay: 138 }], ["fardo", 3640, 3080, { k: .5, ay: 84 }], ["fardo", 3420, 3120, { k: .5, ay: 84 }], ["fardo", 3390, 2740, { k: .5, ay: 84 }], ["toco", 2900, 2650, { k: .4, ay: 92 }], ["setas", 2300, -960, { k: .46, ay: 214 }], ["correio_f", 640, 2210, { k: .42, ay: 178 }]]);
`;
const CAMPINA = "[-2350, 170, 1650, 300], [-2050, 560, 1400, 330], [-1990, -1880, 560, 420], [-2560, -1900, 640, 480], [-2400, -2480, 2300, 330], [1240, 250, 460, 330], [230, 1290, 260, 260], " + "[1000, 1500, 1700, 1500], [1700, 1100, 1900, 1700], [2300, 1900, 1900, 1900], [3000, 1300, 1500, 2100], ".repeat(4);
const TROCAS = {
  "lugares.js": s => s
    .replace("const RIO = [[-2940, -1050]", "const RIO = [[-3620, -960], [-2940, -1050]")
    .replace("[1890, 100], [2400, 230]]", "[1890, 100], [2400, 230], [2806, 402], [3184, 808], [3354, 1374], [3389, 1975], [3608, 2589], [4101, 3027], [4702, 3259], [5382, 3657]]") // depois da lagoa ele segue pelo campo da frente
    .replace("[1, 2, 84, [[760, -55], [1500, -55]]],", "[1, 2, 84, [[760, -55], [1500, -55]]], [1, 2, 88, [[1200, -1330], [1426, -1402], [1897, -1285], [2373, -879], [2813, -241], [3253, 397], [3873, 903], [4295, 1608], [4636, 2345], [5736, 3303]]], [1, 2, 72, [[-60, 1440], [116, 1672], [718, 2246], [1638, 2600], [2476, 3183], [3012, 4116], [4038, 5000]]],")
    .replace(/const LOTES = \[[\s\S]*?\n\];/, "const LOTES = [];").replace(/const MARCADOS = .*;/, "const MARCADOS = [];")
    .replace(/\[1, 1, 44, \[\[-?\d+, -?\d+\], \[-?\d+, -?\d+\]\]\],?/g, "").replace("[-2400, 40]", "[-3100, 40]").replace("[-2460, -1400], [60, -1400]", "[-3300, -1400], [60, -1400]"),
  "chao.js": s => s.replace("[2040, -343, .7, 0]", "[2260, -430, .8, 0]") // esta tapava o sapo
    .replace(/const LADO = .*/, "const LADO = { x0: -4400, x1: 5960, z0: -4520, z1: 5840, t: 10360 };")
    .replace("NA_ILHA = (x, z) =>", "NA_ILHA = (x, z) => !LEITO.some(p => Math.hypot(p.x - x, p.z - z) < p.w + 12); window.NA_ILHA_VELHA = (x, z) =>")
    .replace("i <= 260; i++", "i <= 409; i++").replaceAll("i / 260", "i / 409")
    .replace("const PASSOS =", MATA + "\nconst PASSOS =").replace("const VAGO = [", "const VAGO = [" + CAMPINA).replace("if (SEM_FLOR.some(", "if (LEITO.some(p => Math.hypot(p.x - X, p.z - Z) < p.w + 60) || CAMPOS.some(([a, b, w, d]) => X > a - 70 && X < a + w + 70 && Z > b - 70 && Z < b + d + 70) || NA_ESTRADA(X, Z) || SEM_FLOR.some(").replace("florir(g, VAGO, 860)", "florir(g, VAGO, 2300)"),
  "agua.js": s => s.replace("i < 252; i += 3", "i < 404; i += 5").replace("Math.min(.9999, u)", "Math.min(1.572, u)"), // as pedras e as taboas seguem o rio até o fim
  "relva.js": s => s.replace(/MAX_TUFOS = \d+/, "MAX_TUFOS = 60000").replace("L = 980", "L = 1600"),
  "recantos.js": s => s.replace(/^so\(1, 1, \[\[1310, 290\].*$/m, "").replace(/^peca\(1500, 640, 1, 2.*$/m, "") + LAVOURAS,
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
  Object.assign(tudo, await pg.evaluate(() => ({ q: SITIO.q, pinos: SITIO.pinos, tam: SITIO.tam, chaoQ: CHAO.q, chaoTam: CHAO.tam, casaTam: SITIO.casaTam, casaCorte: SITIO.casaCorte, NOS, TRECHOS, ESTRADAS, LOTES, MARCADOS, MATO, MOITAS: typeof MOITAS === "undefined" ? [] : MOITAS, LEITO, LADO, LAGOA, RIO, PONTES, PASSOS })));
  for (const [n, k] of [["atlas.webp", "SITIO.atlas"], ["casa.webp", "SITIO.casa"], ["grama.webp", "CHAO.grama"], ["terra.webp", "CHAO.terra"], ["tufos.webp", "CHAO.tufos"]]) png(n, await pg.evaluate(k));
  fs.writeFileSync(path.join(saida, "sitio.json"), JSON.stringify(tudo, (k, v) => r3(v)));
  console.log(tudo.pecas.length, "peças,", tudo.tufos.iMato.length, "tufos"); await b.close(); sv.close();
})();
