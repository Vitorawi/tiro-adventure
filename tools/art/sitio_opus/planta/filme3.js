// Filma os animais e o Feirante, com toques, avançando o relógio. Uso: node ver.js <saída> 390 844 1:primeira filme3.js → quadros q_000.jpg em <saída>/q
const fs = require("fs");
// CENA=0|1|2 filma só uma parte, para rodar as três ao mesmo tempo.
module.exports = async ({ pg, saida }) => {
  const so = process.env.CENA;
  if (!so) fs.rmSync(`${saida}/q`, { recursive: true, force: true }); fs.mkdirSync(`${saida}/q`, { recursive: true });
  await pg.addStyleTag({ content: "#fases,#painel,.placa{display:none!important}" });
  await pg.evaluate(() => { __planta.verModo("primeira"); __planta.passo(.05, 40); });
  const F = 15, S = 16; let l = [130, 60, .31]; const suave = 1 - Math.exp(-2.6 / F);
  // [início, x, z, zoom, percurso do Tiro]
  const cenas = [[0, -200, -1400, .84, null], [5.6, -900, -1400, .74, [[-960, -1130], [-820, -1130], [-700, -1130]]], [10.6, 1010, -1130, .78, [[760, -900], [775, -1040], [850, -1000]]]];
  // [quando, o que o dedo faz]
  const toques = [[1.6, () => ANIMAIS.solta(-270, -1290)], [4.6, () => { const g = ANIMAIS.turma.galinhas[1]; ANIMAIS.toque(g.x, g.z, 1); }], [7.4, () => { const v = ANIMAIS.turma.vacas[0]; ANIMAIS.toque(v.x, v.z, 1); }], [8.8, () => { const v = ANIMAIS.turma.bezerro; ANIMAIS.toque(v.x, v.z, 1); }], [14, () => PORTAO.toque(1282, -1102, 1)]];
  let c = -1, cam = l;
  for (let i = 0; i < S * F; i++) {
    const s = i / F; if (so && (s < cenas[+so][0] || s >= (cenas[+so + 1]?.[0] ?? S))) { while (toques[0] && s >= toques[0][0]) toques.shift(); if (cenas[c + 1] && s >= cenas[c + 1][0]) c++; if (c === +so) c--; continue; } if (cenas[c + 1] && s >= cenas[c + 1][0]) { c++; cam = cenas[c].slice(1, 4); if (c) l = [...cam.slice(0, 2), cam[2] * .86];
      await pg.evaluate(p => { if (!p) return; const T = TIRINHO; p.forEach((v, j) => NOS["_" + j] = v); [T.x, T.z] = p[0]; T.caminho = p.slice(1).map((_, j) => "_" + (j + 1)); T.pressa = false; T.depois = ["wag", 9, 40]; }, cenas[c][4]); }
    if (toques[0] && s >= toques[0][0]) await pg.evaluate(toques.shift()[1]);
    l = l.map((v, j) => v + (cam[j] - v) * suave);
    await pg.evaluate(([l, dt]) => { if (TIRINHO.no[0] === "_" && !TIRINHO.caminho.length) TIRINHO.no = "a"; __planta.olhar(...l); __planta.passo(dt, 1); }, [l, 1 / F]);
    await pg.screenshot({ path: `${saida}/q/q_${String(i).padStart(3, "0")}.jpg`, type: "jpeg", quality: 88 });
  }
};
