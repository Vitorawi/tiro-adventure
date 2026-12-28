// Toques de verdade na planta: placa, chão, arrasto, fases e modos. Uso: node ver.js <saída> 390 844 1:primeira toque.js
module.exports = async ({ pg, saida }) => {
  const onde = () => pg.evaluate(() => { __planta.passo(.05, 60); return __planta.onde(); }), falhou = [];
  const confere = (nome, ok, v) => { console.log(ok ? "ok" : "FALHOU", nome); if (!ok) falhou.push([nome, v]); };
  const placa = nome => pg.evaluate(n => { const c = [...document.querySelectorAll(".placa")].find(p => p.textContent === n).getBoundingClientRect(); return [c.x + c.width / 2, c.y + c.height / 2]; }, nome);
  let v = await onde(); confere("abre na primeira tela, em Hoje", v.modo === "primeira" && v.fase === 1, v);
  await pg.touchscreen.tap(...await placa("Vender")); v = await onde(); confere("tocar na placa abre a banca", v.escolhido === "vender", v);
  await pg.tap('[data-modo="toda"]'); v = await onde(); confere("Sítio todo", v.modo === "toda" && !v.escolhido, v);
  for (const [nome, id] of [["Animais", "animais"], ["Lagoa", "lagoa"], ["Produção", "producao"], ["Guardar", "guardar"], ["Quintal do Tiro", "tiro"], ["Pomar e estufa", "estufa"], ["Jardim", "jardim"]]) {
    await pg.tap('[data-modo="toda"]'); await onde(); await pg.touchscreen.tap(...await placa(nome)); v = await onde(); confere("tocar em " + nome, v.escolhido === id, v);
  }
  await pg.tap('[data-fase="2"]'); v = await onde(); confere("Crescido mantém o lugar escolhido", v.fase === 2 && v.escolhido === "jardim", v);
  await pg.tap('[data-fase="0"]'); v = await onde(); confere("Começo", v.fase === 0, v);
  await pg.tap('[data-modo="primeira"]'); const Y = Math.round(await pg.evaluate(() => innerHeight) * .7), a = await onde(), c = await pg.context().newCDPSession(pg), ponto = (x, y) => [{ x, y, id: 1 }];
  await c.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: ponto(300, Y) }); for (let i = 1; i < 9; i++) await c.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: ponto(300 - i * 12, Y) }); await c.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  v = await onde(); confere("arrastar move o sítio", v.vista.x > a.vista.x + 60, [a.vista, v.vista]);
  const dois = d => [{ x: 195 - d, y: 380, id: 1 }, { x: 195 + d, y: 380, id: 2 }];
  await c.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: dois(40) }); for (let i = 1; i < 9; i++) await c.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: dois(40 + i * 8) }); await c.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
  const z = await onde(); confere("pinça aproxima", z.vista.z > v.vista.z * 1.3, [v.vista, z.vista]);
  const corta = await pg.evaluate(() => { const ruins = []; for (const f of [0, 1, 2]) { __planta.trocarFase(f, false); for (const m of ["primeira", "toda"]) { __planta.verModo(m); __planta.passo(.05, 60); const vis = [...document.querySelectorAll(".placa:not(.some)")].map(p => [p.textContent, p.getBoundingClientRect()]); vis.forEach(([n, c], i) => { if (c.left < 4 || c.right > innerWidth - 4) ruins.push([f, m, n]); for (const [k, d] of vis.slice(i + 1)) if (c.left < d.right && d.left < c.right && c.top < d.bottom && d.top < c.bottom) ruins.push([f, m, n, k]); }); } } return ruins; });
  confere("placas inteiras e sem se cobrir", !corta.length, corta); console.log(falhou.length ? JSON.stringify(falhou) : "TUDO CERTO");
};
