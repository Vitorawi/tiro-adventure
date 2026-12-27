// Fotos da maquete (reserva da página e imagem para mostrar). Uso: ver.js <saída> 540 960 "" foto.js
module.exports = async ({ pg, passo }) => {
  await pg.evaluate(() => { document.querySelector("#painel").style.opacity = 0; });
  await passo(.05, 40); await pg.waitForTimeout(500); await pg.screenshot({ path: __dirname + "/pagina/planta.jpg", type: "jpeg", quality: 86 });
};
