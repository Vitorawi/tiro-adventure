// Fotografa de perto a parte 2: o quintal do Tiro, as pontes e a lagoa.
module.exports = async ({ pg, saida }) => {
  await pg.addStyleTag({ content: "#fases,#painel,#placas{display:none}" });
  const fotos = { quintal: [-650, -230, .85], ponte: [760, -870, .95], lagoa: [1500, -260, .75], rio: [230, -880, .8], balanco: [-380, 540, .9], patos: [0, -900, 1.1] }, quer = (process.env.FOTOS || Object.keys(fotos).join()).split(",");
  await pg.evaluate(() => __planta.verModo("primeira"));
  for (const n of quer) {
    await pg.evaluate(([n, o]) => { if (n === "patos") { __planta.passo(.04, 5); const p = RIO_VIVO.pata; o = [p[0], p[1], 1.2]; } __planta.olhar(...o); __planta.passo(.04, 10); }, [n, fotos[n]]);
    await pg.screenshot({ path: `${saida}/${n}.jpg`, type: "jpeg", quality: 86 });
  }
};
