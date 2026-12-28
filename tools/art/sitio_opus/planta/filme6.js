// Filma a horta crescendo: tocar na placa, a porteira abre, a cerca sai e o terreno vira horta. Uso: node ver.js <saída> 390 844 1:primeira filme6.js → quadros em <saída>/q
const fs = require("fs");
module.exports = async ({ pg, saida }) => {
  const F = 15, solta = 1 - Math.exp(-2.2 / F); fs.rmSync(`${saida}/q`, { recursive: true, force: true }); fs.mkdirSync(`${saida}/q`, { recursive: true });
  await pg.addStyleTag({ content: "#fases,#painel,.placa{display:none!important} #dedo{position:fixed;width:54px;height:54px;margin:-27px 0 0 -27px;border-radius:50%;border:4px solid #fff8;background:#ffffff66;pointer-events:none;opacity:0}" });
  await pg.evaluate(() => { const d = document.createElement("div"); d.id = "dedo"; document.body.append(d); __planta.trocarFase(1, false); __planta.verModo("primeira"); __planta.passo(.05, 60); });
  const TOQUES = [1.3, 6.6], CAMERA = [[0, [640, 330, .56]], [1.7, [790, 330, .5]], [5.0, [330, 720, .52]], [7.0, [330, 800, .5]], [10.6, [600, 600, .3]]];
  let l = [...CAMERA[0][1]];
  for (let i = 0; i < 13.4 * F; i++) {
    const t = i / F, para = CAMERA.filter(c => c[0] <= t).at(-1)[1]; l = l.map((v, j) => v + (para[j] - v) * solta);
    await pg.evaluate(([l, dt, t, TOQUES]) => {
      __planta.olhar(...l); const k = TOQUES.findIndex(x => t >= x - .45 && t < x + .35), v = TERRENOS.venda(), d = document.getElementById("dedo");
      if (k >= 0 && v && t < TOQUES[k]) { const [x, y] = __planta.tela(v.px, 70, v.pz), u = (TOQUES[k] - t) / .45; d.style.left = x + "px"; d.style.top = y + "px"; d.style.opacity = 1 - u; d.style.transform = `scale(${1 + u})`; } else d.style.opacity = Math.max(0, d.style.opacity - .2);
      if (k >= 0 && t >= TOQUES[k] && !window["foi" + k]) { window["foi" + k] = 1; TERRENOS.toque(v.x, v.z); }
      __planta.passo(dt, 1);
    }, [l, 1 / F, t, TOQUES]);
    await pg.screenshot({ path: `${saida}/q/q_${String(i).padStart(3, "0")}.jpg`, type: "jpeg", quality: 86 });
  }
};
