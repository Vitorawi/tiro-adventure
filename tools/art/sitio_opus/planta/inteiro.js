// Fotos do sítio inteiro, só com as placas (sem botões). Uso: node ver.js <saída> 1200 900 1:toda inteiro.js
module.exports = async ({ pg, saida }) => {
  await pg.addStyleTag({ content: "#fases, #painel { visibility: hidden; } .placa { font-size: 19px !important; line-height: 27px !important; padding: 4px 15px !important; }" });
  for (const f of [0, 1, 2]) { await pg.evaluate(f => { __planta.trocarFase(f, false); __planta.verModo("toda"); for (const l of __planta.LUGARES) l.larga = 0; Object.assign(document.getElementById("painel").style, { height: "0", padding: "0", overflow: "hidden", bottom: "0" }); __planta.verModo("toda"); __planta.passo(.05, 40); }, f); await pg.screenshot({ path: `${saida}/inteiro_${f}.jpg`, type: "jpeg", quality: 88 }); }
};
