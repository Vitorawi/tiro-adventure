// Toques de verdade na horta e na casa: comprar, plantar, regar passando o dedo e colher. Uso: node ver.js <saída> 390 844 1:primeira horta_toque.js
module.exports = async ({ pg, saida }) => {
  let falhas = 0; const confere = (n, ok, v) => { console.log(ok ? "ok" : "FALHOU", n, ok ? "" : JSON.stringify(v)); if (!ok) falhas++; };
  const camas = () => pg.evaluate(() => HORTA.camas().map(c => ({ ...c, tela: __planta.tela(c.x, 15, c.z) }))), espera = s => pg.evaluate(s => __planta.passo(.05, s * 20), s), foto = n => pg.screenshot({ path: `${saida}/t_${n}.jpg`, type: "jpeg", quality: 84 });
  const c = await pg.context().newCDPSession(pg), dedo = (type, p) => c.send("Input.dispatchTouchEvent", { type, touchPoints: p ? [{ x: p[0], y: p[1], id: 1 }] : [] }), vista = () => pg.evaluate(() => __planta.onde().vista);
  await pg.evaluate(() => { __planta.verModo("primeira"); __planta.passo(.05, 60); });
  let v = await camas(), i = v.findIndex(c => c.estado === "venda"); await pg.touchscreen.tap(...v[i].tela); await espera(.6); await foto("compra"); await espera(1.5); v = await camas();
  confere("tocar na plaquinha abre o canteiro", v[i].estado === "aberto", v[i]); confere("a próxima plaquinha aparece", v.filter(c => c.estado === "venda").length === 1, v.map(c => c.estado));
  await pg.touchscreen.tap(...v[i].tela); await espera(1); v = await camas(); confere("tocar na terra vazia planta", !!v[i].planta, v[i]);
  const secos = v.map((c, n) => [c, n]).filter(([c]) => c.sede), antes = await vista(); await dedo("touchStart", secos[0][0].tela);
  for (let k = 1; k <= 12; k++) { const [a, b] = [secos[0][0].tela, secos[secos.length - 1][0].tela]; await dedo("touchMove", [a[0] + (b[0] - a[0]) * k / 12, a[1] + (b[1] - a[1]) * k / 12]); await pg.evaluate(() => __planta.passo(.05, 2)); if (k === 7) await foto("rega"); }
  await dedo("touchEnd"); await espera(.5); v = await camas(); confere("passar o dedo rega", secos.every(([, n]) => !v[n].sede), secos.map(([, n]) => v[n])); const depois = await vista(); confere("a câmera fica quieta ao cuidar da horta", Math.hypot(antes.x - depois.x, antes.y - depois.y) < 2, [antes, depois]);
  const p = v.findIndex(c => c.planta && c.g >= 1); await pg.touchscreen.tap(...v[p].tela); await espera(.3); await foto("colhe"); await espera(1.5); v = await camas(); confere("tocar no pronto colhe", !(v[p].planta && v[p].g >= 1), v[p]);
  await pg.touchscreen.tap(...await pg.evaluate(() => __planta.tela(-150, 60, -120))); await espera(.5); await foto("casa"); confere("tocar na casa não abre painel de lugar", !(await pg.evaluate(() => __planta.onde().escolhido)));
  await pg.evaluate(() => { __planta.trocarFase(1, false); __planta.verModo("primeira"); __planta.passo(.05, 60); });
  for (let n = 0; n < 3; n++) { // os três terrenos, um por vez, cada um na sua plaquinha
    await pg.evaluate(() => { const a = TERRENOS.venda(); __planta.olhar(a.px, a.pz, .5); __planta.passo(.05, 40); }); const era = await pg.evaluate(() => ({ venda: TERRENOS.venda(), camas: HORTA.camas().length, tela: __planta.tela(TERRENOS.venda().px, 50, TERRENOS.venda().pz) }));
    await pg.touchscreen.tap(...era.tela); await espera(.1); await pg.touchscreen.tap(...era.tela); await espera(1); await foto("terreno" + n); await espera(3.5);
    const ja = await pg.evaluate(() => ({ venda: TERRENOS.venda(), camas: HORTA.camas() })); confere("tocar na placa abre o terreno " + (n + 1), ja.camas.length > era.camas && ja.venda?.q !== era.venda.q, [era.camas, ja.camas.length, ja.venda]);
    confere(n < 2 ? "o próximo terreno aparece com a placa" : "acabaram os terrenos", n < 2 ? !!ja.venda : !ja.venda, ja.venda); const vazio = ja.camas.findIndex((c, i) => i >= era.camas && c.estado === "aberto" && !c.planta);
    const onde = await pg.evaluate(i => { const c = HORTA.camas()[i]; return c && __planta.tela(c.x, 15, c.z); }, vazio); if (onde) { await pg.touchscreen.tap(...onde); await espera(1); } confere("dá para plantar no terreno novo", !!onde && (await camas())[vazio].planta, [vazio, onde]);
  }
  console.log(falhas ? falhas + " FALHAS" : "HORTA CERTA");
};
