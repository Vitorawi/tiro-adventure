// Fotografa de perto, sem os painéis: a casa, a horta, o jardim e a banca.
module.exports = async ({ pg, saida }) => {
  await pg.addStyleTag({ content: "#fases,#painel,#placas{display:none}" });
  const fotos = { casa: [-160, -190, 1], horta: [250, 290, .72], jardim: [120, -560, .8], banca: [400, -120, .85], canto: [592, 592, .7] };
  await pg.evaluate(() => __planta.verModo("primeira"));
  for (const [n, onde] of Object.entries(fotos)) { await pg.evaluate(o => { __planta.olhar(...o); __planta.passo(.04, 10); }, onde); await pg.screenshot({ path: `${saida}/${n}.jpg`, type: "jpeg", quality: 86 }); }
};
