// Filma a horta limpa, a ponte do lago, as oficinas e a fogueira. Uso: CENA=0|1|2|3 node ver.js <saída> 390 844 1:primeira filme4.js → quadros q_000.jpg em <saída>/q
const fs = require("fs");
module.exports = async ({ pg, saida }) => {
  const so = +process.env.CENA; fs.mkdirSync(`${saida}/q`, { recursive: true });
  await pg.addStyleTag({ content: "#fases,#painel,.placa{display:none!important}" });
  await pg.evaluate(() => { __planta.verModo("primeira"); __planta.passo(.05, 40); });
  const F = 15, suave = 1 - Math.exp(-2.6 / F);
  // [início, fim, de onde, para onde, percurso do Tiro]
  const [ini, fim, de, cam, p] = [[0, 5, [60, 60, .44], [122, 108, .74], [[-120, 60], [-20, 40], [120, 70]]], [5, 9.4, [1180, -60, .6], [1440, -80, .92], [[1190, -60], [1290, -58], [1400, -56], [1470, -55]]], [9.4, 13.6, [-1650, -120, .5], [-2060, -236, .68], null], [13.6, 18, [560, 1130, .6], [800, 1250, 1.2], [[560, 1130], [640, 1180], [700, 1210]]]][so];
  const toques = [[[1.5, () => { for (const c of HORTA.camas()) HORTA.passa(c.x, c.z); }]], [], [[1.6, () => PRODUCAO.toque(-2290, -330, 1)]], [[1.6, () => RECANTOS.toque(800, 1275, 1)]]][so];
  let l = [...de];
  await pg.evaluate(p => { if (!p) return; const T = TIRINHO; p.forEach((v, j) => NOS["_" + j] = v); [T.x, T.z] = p[0]; T.caminho = p.slice(1).map((_, j) => "_" + (j + 1)); T.pressa = false; T.depois = ["wag", 9, 40]; }, p);
  for (let i = Math.round(ini * F); i < Math.round(fim * F); i++) {
    const s = i / F - ini; if (toques[0] && s >= toques[0][0]) await pg.evaluate(toques.shift()[1]);
    l = l.map((v, j) => v + (cam[j] - v) * suave);
    await pg.evaluate(([l, dt]) => { if (TIRINHO.no[0] === "_" && !TIRINHO.caminho.length) TIRINHO.no = "a"; __planta.olhar(...l); __planta.passo(dt, 1); }, [l, 1 / F]);
    await pg.screenshot({ path: `${saida}/q/q_${String(i).padStart(3, "0")}.jpg`, type: "jpeg", quality: 86 });
  }
};
