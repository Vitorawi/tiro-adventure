// Filma o chão novo: o capim com o vento, a beira do caminho e do rio. Uso: CENA=0|1|2 node ver.js <saída> 390 844 1:primeira filme5.js → quadros em <saída>/q
const fs = require("fs");
module.exports = async ({ pg, saida }) => {
  const so = +process.env.CENA, F = 15, suave = 1 - Math.exp(-1.5 / F); fs.mkdirSync(`${saida}/q`, { recursive: true });
  await pg.addStyleTag({ content: "#fases,#painel,.placa{display:none!important}" });
  await pg.evaluate(() => { __planta.verModo("primeira"); __planta.passo(.05, 40); });
  // [início, fim, de onde, para onde, percurso do Tiro]
  const [ini, fim, de, cam, p] = [
    [0, 5.4, [40, 760, 1.05], [330, 900, .8], [[-60, 690], [60, 790], [230, 850], [350, 960]]],
    [5.4, 9.6, [330, -640, .72], [60, -880, .62], null],
    [9.6, 14, [-120, 160, .95], [50, 60, .46], [[-300, 60], [-160, 60], [-20, 40], [110, 60]]]][so];
  let l = [...de];
  await pg.evaluate(p => { if (!p) return; const t = TIRINHO; p.forEach((v, j) => NOS["_" + j] = v); [t.x, t.z] = p[0]; t.caminho = p.slice(1).map((_, j) => "_" + (j + 1)); t.pressa = false; t.depois = ["wag", 9, 40]; }, p);
  for (let i = Math.round(ini * F); i < Math.round(fim * F); i++) {
    l = l.map((v, j) => v + (cam[j] - v) * suave);
    await pg.evaluate(([l, dt]) => { if (TIRINHO.no[0] === "_" && !TIRINHO.caminho.length) TIRINHO.no = "a"; __planta.olhar(...l); __planta.passo(dt, 1); }, [l, 1 / F]);
    await pg.screenshot({ path: `${saida}/q/q_${String(i).padStart(3, "0")}.jpg`, type: "jpeg", quality: 86 });
  }
};
