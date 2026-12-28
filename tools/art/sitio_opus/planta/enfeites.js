// O que faz cada canto parecer sítio, e o campo da frente: entra no fim de recantos.js (veja campo.js).
for (const [x, z, w, d, n, k, px, pz, cor] of CAMPOS) peca(0, 0, 1, 1, g => {
  const o = new Obra(), f = 48, e = DE_PERTO(x + w / 2, z + d / 2);
  if (cor) for (const v of [[x - f, z - f, x + w + f, z - f], [x - f, z - f, x - f, z + d + f], [x - f, z + d + f, x + w + f, z + d + f], [x + w + f, z - f, x + w + f, z + d + f]]) cerca(o, ...v, COR[cor]);
  for (let a = x + px / 2; a < x + w; a += px) for (let b = z + pz / 2; b < z + d; b += pz) desenho(o, n, a + (sorte() - .5) * 14, b + (sorte() - .5) * 12, { k: k * e * (.88 + sorte() * .24), vira: sorte() < .5, vento: 1.2, sa: .2 }); g.add(o.malha());
});
peca(0, 0, 1, 1, g => { const o = new Obra(); roda(o, -1878, -1883, -1500, -1515, COR.br, -1690); g.add(o.malha()); }); // o cercado do feno, ao lado do curral
so(1, 1, [
  ["fardos", -1790, -1770, { k: .5, ay: 186 }], ["rolo", -1600, -1800, { k: .46, ay: 150 }], ["fardo", -1690, -1690, { k: .5, ay: 118 }], ["cocho", -1570, -1620, { k: .46, ay: 108 }], ["latoes", -1830, -1600, { k: .4 }], ["carrinho", -1640, -1470, { k: .42 }],
  ["toras", -1520, 235, { k: .5 }], ["toras", -1400, 215, { k: .44, vira: 1 }], ["cavalete", -1400, 330, { k: .5 }], ["tabuas", -1520, 370, { k: .5 }], ["toco", -1340, 400, { k: .42 }], ["bigorna", -1250, -40, { k: .4 }], ["barril", -1580, -30, { k: .32 }], ["sacos", -2040, -40, { k: .46 }], ["sacos", -2380, -60, { k: .5 }], ["latoes", -1600, -90, { k: .42 }], ["carrinho_flor", -2200, 130, { k: .42 }], ["trigo2", -2470, -120, { k: .5 }],
  ["espantalho", -780, 930, { k: .46, vento: .4 }], ["espantalho", -1560, 640, { k: .44, vento: .4 }], ["cesto_ovos", -330, -1500, { k: .34 }], ["sacos", -60, -1480, { k: .42 }], ["latoes", -1130, -1490, { k: .42 }], ["fardo", -760, -1500, { k: .46 }], ["rolo", -610, -1560, { k: .42 }],
  ...[[-1930, -2400], [-1640, -2290], [-1450, -2430], [-1180, -2300], [-960, -2410], [-700, -2290]].map(([x, z], i) => ["rolo", x, z, { k: .46 + .06 * (i % 3), ay: 150, vira: i % 2 }]),
  ["correio_f", 330, 1790, { k: .42 }], ["setas", 2010, -1010, { k: .46, ay: 214 }], ["fardos", 520, 1330, { k: .44 }], ["fardo", 630, 1420, { k: .44 }],
  ["rolo", TX + 420, TZ - 60, { k: .6 }], ["fardos", TX + 410, TZ + 120, { k: .6 }],
]);
peca(0, 0, 1, 1, g => { // a beirada do sítio: moitas floridas atrás, flor baixa e capim alto na frente
  const o = new Obra(), n = VOLTA.length; let s = 733, resto = 0; const sor = () => (s = s * 16807 % 2147483647) / 2147483647;
  for (let i = 0; i < n; i++) {
    const [ax, az] = VOLTA[i], [bx, bz] = VOLTA[(i + 1) % n], l = Math.hypot(bx - ax, bz - az), nx = (bz - az) / l, nz = -(bx - ax) / l, fora = NO_SITIO(ax + nx * 30, az + nz * 30) ? -1 : 1, frente = (nx + nz) * fora > .1;
    if ((resto -= l) > 0) continue; resto = (frente ? 74 : 92) * (.8 + sor() * .5);
    const x = ax + nx * fora * (frente ? -6 : 10), z = az + nz * fora * (frente ? -6 : 10); if (!LONGE_ESTRADA(x, z, 44) || !LONGE_RIO(x, z, 44)) { resto = 20; continue; }
    const v = sor(), nome = frente ? (v < .30 ? "r_margarida" : v < .48 ? "florzinhas" : v < .62 ? "moi1" : v < .74 ? "moi3" : v < .86 ? "r_calendula" : "mato_b") : (v < .34 ? "moi1" : v < .56 ? "moi2" : v < .76 ? "moi3" : v < .88 ? "r_margarida" : "r_hortensia");
    desenho(o, nome, x, z, { k: (nome.startsWith("moi") ? (frente ? .34 : .46) : nome === "florzinhas" ? .34 : .38) * (.85 + sor() * .35), vira: sor() < .5, vento: .7, sa: .26 });
    if (frente) for (const u of [-24, 22]) desenho(o, sor() < .5 ? "capim1" : "capim2", x + (bx - ax) / l * u, z + (bz - az) / l * u, { k: .42 * (.85 + sor() * .4), vira: sor() < .5, vento: 1, sa: .2 });
  }
  g.add(o.malha());
});
peca(0, 0, 1, 1, g => { // o campo aberto: moitinhas soltas de flor, pedra e capim, maiores quanto mais perto
  const o = new Obra(); let s = 5519; const sor = () => (s = s * 16807 % 2147483647) / 2147483647, ja = [];
  for (let i = 0; i < 5000 && ja.length < 120; i++) {
    const X = -190 + sor() * 2360, Y = 60 + sor() * 2080, [x, z] = DA_SALA(X, Y), e = DE_PERTO(x, z);
    if (NO_SITIO(x, z) || EM_LAVOURA(x, z, 90) || !LONGE_ESTRADA(x, z, 40 * e) || !LONGE_RIO(x, z, 50 * e) || ja.some(([a, b]) => Math.hypot(a - x, b - z) < 230 * e) || VOLTA.some(([a, b]) => Math.hypot(a - x, b - z) < 90) || MATO.some(([a, b]) => Math.hypot(a - x, b - z) < 90)) continue;
    ja.push([x, z]); const v = sor(), turma = v < .34 ? ["r_margarida", "florzinhas", "capim1"] : v < .5 ? ["pedra0", "r_margarida", "capim2"] : v < .66 ? ["moi1", "r_calendula", "florzinhas"] : v < .8 ? ["mato_a", "papoula", "capim1"] : v < .9 ? ["moi3", "moi1", "pedras"] : ["r_lavanda", "margarida", "pedra2"];
    turma.forEach((n, i) => { const r = i ? 62 * e : 0, t = sor() * 6.3; desenho(o, n, x + r * Math.cos(t), z + r * Math.sin(t), { k: (n.startsWith("moi") ? .38 : n === "florzinhas" ? .34 : .40) * e * (.85 + sor() * .35), vira: sor() < .5, vento: .8, sa: .26 }); });
  }
  g.add(o.malha());
});
