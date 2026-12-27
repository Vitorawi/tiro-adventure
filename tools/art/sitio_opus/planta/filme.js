// Filma a prévia avançando o relógio: horta sendo cuidada, casa e jardim. Uso: node ver.js <saída> 390 844 1:primeira filme.js → quadros q_000.jpg em <saída>/q
const fs = require("fs");
module.exports = async ({ pg, saida }) => {
  fs.mkdirSync(`${saida}/q`, { recursive: true }); await pg.addStyleTag({ content: "#fases,#painel,.placa{display:none!important}" });
  await pg.evaluate(() => { __planta.verModo("primeira"); __planta.passo(.05, 40); window.alvoF = null; });
  const F = 20, em = (s, f) => [Math.round(s * F), f], passos = new Map([
    em(.8, () => { const c = HORTA.camas().find(c => c.estado === "venda"); HORTA.toque(c.x, c.z); }), em(2.2, () => { const c = HORTA.camas().find(c => c.estado === "aberto" && !c.planta); c && HORTA.toque(c.x, c.z); }),
    em(3.2, () => HORTA.camas().filter(c => c.sede).slice(0, 1).forEach(c => HORTA.passa(c.x, c.z))), em(3.7, () => HORTA.camas().filter(c => c.sede).forEach(c => HORTA.passa(c.x, c.z))),
    em(4.8, () => HORTA.camas().filter(c => c.planta && c.g >= 1).slice(0, 1).forEach(c => HORTA.toque(c.x, c.z))), em(5.4, () => HORTA.camas().filter(c => c.planta && c.g >= 1).slice(0, 1).forEach(c => HORTA.toque(c.x, c.z))),
    em(7, () => { window.alvoF = [-150, -170, .46]; CASA.toque(); }), em(10, () => { window.alvoF = [130, -540, .46]; })]);
  let l = [130, 60, .31]; const suave = 1 - Math.exp(-2.6 / F);
  for (let i = 0; i < 13.5 * F; i++) {
    if (passos.has(i)) await pg.evaluate(passos.get(i)); const a = await pg.evaluate(() => window.alvoF); if (a) l = l.map((v, j) => v + (a[j] - v) * suave);
    await pg.evaluate(([l, dt]) => { __planta.olhar(...l); __planta.passo(dt, 1); }, [l, 1 / F]); await pg.screenshot({ path: `${saida}/q/q_${String(i).padStart(3, "0")}.jpg`, type: "jpeg", quality: 90 });
  }
};
