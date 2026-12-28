// Tudo o que reage ao toque, nas três fases, e se alguém some do mapa andando sozinho. Uso: node ver.js <saída> 390 844 1:primeira reage.js
module.exports = async ({ pg }) => {
  const r = await pg.evaluate(() => {
    const ruins = [], quer = (n, f, v, deve = true) => { if (!!v !== deve) ruins.push([n, f]); };
    for (const f of [0, 1, 2]) {
      __planta.trocarFase(f, false); __planta.passo(.05, 40);
      quer("galinheiro", f, ANIMAIS.toque(CURRAL.galinhas[0] + 60, CURRAL.galinhas[1] + 120, f), f > 0); quer("Feirante", f, PORTAO.toque(...FEIRANTE, f), f > 0);
      quer("varal", f, RECANTOS.toque(-299, 190, f)); quer("fogueira", f, RECANTOS.toque(800, 1262, f), f > 0); quer("estufa", f, RECANTOS.toque(1090, -575, f), f > 0); quer("macieira", f, RECANTOS.toque(910, -300, f), f > 0);
      for (const [n, x, z, de] of [["bancada", -1440, -240, 1], ["queijaria", -1860, -245, 1], ["moinho", -2290, -330, 1], ["ateliê", -1440, 290, 2], ["docearia", -1860, 290, 2]]) quer(n, f, PRODUCAO.toque(x, z, f), f >= de);
      __planta.passo(.05, 700); const t = ANIMAIS.turma; if ([...t.vacas, ...t.galinhas, ...t.ovelhas].some(b => !isFinite(b.x + b.z))) ruins.push(["bicho sumiu", f]); if (__planta.lote.n > __planta.lote.max - 400) ruins.push(["desenhos demais", f, __planta.lote.n]);
    }
    return ruins;
  });
  console.log(r.length ? "FALHOU " + JSON.stringify(r) : "TUDO REAGE");
};
