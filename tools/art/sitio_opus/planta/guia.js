// Fotografa peças da maquete sozinhas, no ângulo do jogo, para servir de guia de desenho.
module.exports = async ({ pg, saida }) => {
  const quais = await pg.evaluate(() => {
    const s = __planta.cena, luz = o => o.isLight || o.type === "Object3D"; window.__guia = new T.Group();
    for (const o of s.children) if (!luz(o)) o.visible = false; s.background = new T.Color("#ffffff"); s.add(__guia);
    document.querySelectorAll("body > :not(canvas):not(script)").forEach(e => e.style.display = "none");
    return Object.keys(window.GUIAS || {});
  });
  const jogos = {
    casa: () => { PECAS[0].monta(__guia); __guia.children.slice(1).forEach(m => m.visible = false); return [0, 150, 0, 560]; },
    canteiro: () => { const o = new Obra(); o.caixa(150, 16, 150, COR.mad, 0, 8, 0).caixa(128, 14, 128, COR.solo, 0, 12, 0); __guia.add(o.malha()); return [0, 10, 0, 260]; },
    poco: () => { PECAS.find(p => p.x < -150 && p.x > -240 && p.z > 380 && p.z < 420).monta(__guia); return [0, 75, 0, 230]; },
    casinha: () => { PECAS.find(p => p.x === -590 && p.z === -140).monta(__guia); return [-10, 40, 10, 420]; },
    palco: () => { PECAS.find(p => p.x === -745 && p.z === -410).monta(__guia); return [0, 70, 20, 440]; },
    ponte: () => { PECAS.find(p => p.x === PONTES[1][0] && p.ate === 2).monta(__guia); return [0, 20, 0, 420]; },
    pier: () => { PECAS.find(p => p.x === 1400 && p.z === -160).monta(__guia); return [20, 10, -20, 430]; },
    barco: () => { PECAS.find(p => p.x === 1640 && p.z === -250).monta(__guia); return [0, 0, 0, 230]; },
    galinheiro: () => { PECAS.find(p => p.x === -200 && p.z === -1420 && p.ate === 1).monta(__guia); return [0, 62, -80, 330]; },
    curral: () => { PECAS.find(p => p.x === -920 && p.z === -1420 && p.ate === 1).monta(__guia); return [-60, 80, -90, 430]; },
    carroca: () => { PECAS.find(p => p.x === 1010 && p.z === -1095).monta(__guia); return [-10, 90, 0, 330]; },
    porteira: () => { PECAS.find(p => p.x === 840 && p.z === -1150).monta(__guia); return [0, 80, -60, 330]; },
    bancada: () => { PECAS.find(p => p.x === -1140 && p.z === -240).monta(__guia); return [10, 80, 0, 400]; },
    queijaria: () => { PECAS.find(p => p.x === -1500 && p.z === -245).monta(__guia); return [0, 85, 0, 400]; },
    moinho: () => { PECAS.find(p => p.x === -1870 && p.z === -330).monta(__guia); return [0, 165, 0, 470]; },
    costura: () => { PECAS.find(p => p.x === -1010 && p.z === 285).monta(__guia); return [0, 70, 0, 400]; },
    silo: () => { PECAS.find(p => p.x === 150 && p.z === 1365 && p.ate === 1).monta(__guia); return [0, 130, 0, 400]; },
    armazem: () => { PECAS.find(p => p.x === -290 && p.z === 1420).monta(__guia); return [0, 80, 0, 420]; },
    estufa: () => { PECAS.find(p => p.x === 1010 && p.z === -490).monta(__guia); return [0, 80, 0, 480]; },
    varal: () => { PECAS.find(p => p.x === -300 && p.z === 270).monta(__guia); return [0, 50, 0, 330]; },
  };
  const so = process.env.GUIAS?.split(",");
  for (const [n, f] of Object.entries(jogos)) {
    if (so && !so.includes(n)) continue;
    await pg.evaluate(([f]) => { __guia.clear(); const [x, y, z, larg] = eval(f)(); const c = new T.OrthographicCamera(-larg / 2, larg / 2, larg / 2, -larg / 2, 1, 9000), e = 35.264 * Math.PI / 180; c.position.set(Math.cos(e) / Math.SQRT2, Math.sin(e), Math.cos(e) / Math.SQRT2).multiplyScalar(4000).add(new T.Vector3(x, y, z)); c.lookAt(x, y, z); __planta.r.setPixelRatio(1); __planta.r.setSize(1024, 1024, false); __planta.r.shadowMap.enabled = false; __planta.r.render(__planta.cena, c); }, ["(" + f + ")"]);
    const d = await pg.evaluate(() => __planta.r.domElement.toDataURL("image/png")); require("fs").writeFileSync(`${saida}/guia_${n}.png`, Buffer.from(d.split(",")[1], "base64"));
  }
};
