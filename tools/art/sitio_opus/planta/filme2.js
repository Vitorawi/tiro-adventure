// Filma o quintal do Tiro, a ponte e a água avançando o relógio. Uso: node ver.js <saída> 390 844 1:primeira filme2.js → quadros q_000.jpg em <saída>/q
const fs = require("fs");
module.exports = async ({ pg, saida }) => {
  fs.rmSync(`${saida}/q`, { recursive: true, force: true }); fs.mkdirSync(`${saida}/q`, { recursive: true });
  await pg.addStyleTag({ content: "#fases,#painel,.placa{display:none!important}" });
  await pg.evaluate(() => { __planta.verModo("primeira"); __planta.passo(.05, 40); });
  const F = 15, S = 12; let l = [130, 60, .31]; const suave = 1 - Math.exp(-2.6 / F);
  // [início, x, z, zoom, percurso do Tiro]
  const cenas = [[0, -690, -290, .82, [[-640, 20], [-645, -40], [-645, -330], [-700, -360], [-745, -400]]], [5, 760, -860, .95, [[760, -720], [760, -1000]]], [8.5, 1480, -110, .72, null]];
  let c = -1, cam = l;
  for (let i = 0; i < S * F; i++) {
    const s = i / F; if (cenas[c + 1] && s >= cenas[c + 1][0]) { c++; cam = cenas[c].slice(1, 4); if (c) l = [...cam.slice(0, 2), cam[2] * .86];
      await pg.evaluate(p => { if (!p) return; const T = TIRINHO; p.forEach((v, j) => NOS["_" + j] = v); [T.x, T.z] = p[0]; T.caminho = p.slice(1).map((_, j) => "_" + (j + 1)); T.pressa = false; T.depois = ["wag", 9, 40]; }, cenas[c][4]); }
    l = l.map((v, j) => v + (cam[j] - v) * suave);
    await pg.evaluate(([l, dt]) => { if (TIRINHO.no[0] === "_" && !TIRINHO.caminho.length) TIRINHO.no = "a"; __planta.olhar(...l); __planta.passo(dt, 1); }, [l, 1 / F]);
    await pg.screenshot({ path: `${saida}/q/q_${String(i).padStart(3, "0")}.jpg`, type: "jpeg", quality: 88 });
  }
};
