// Foto da praça inteira com os nomes (reserva da página e imagem para mostrar). Uso: ver.js <saída> 540 960 "" foto.js
module.exports = async ({ pg, passo, foto }) => {
  await pg.evaluate(() => { document.querySelector("header").style.visibility = "hidden"; document.querySelector("#painel").style.opacity = 0; });
  await passo(.05, 40); await pg.screenshot({ path: __dirname + "/pagina/planta.jpg", type: "jpeg", quality: 86, clip: { x: 0, y: 70, width: 540, height: 610 } });
  await pg.evaluate(() => { __planta.capitulo(12, false); __planta.passo(.05, 3); }); await pg.waitForTimeout(400); await foto("cap12");
};
