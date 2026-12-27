// O portão da fazenda, onde a estrada vai embora: a porteira com a placa que balança, a carroça e o Feirante, e o burrinho dele.
const PORTEIRA = [850, -1470], CARROCA = [1145, -1430], FEIRANTE = [996, -1290], BURRO = [1375, -1368];
peca(0, 0, 1, 2, g => {
  const o = new Obra(), [px, pz] = PORTEIRA, [cx, cz] = CARROCA; cerca(o, px + 86, pz, px + 250, pz, COR.mad); cerca(o, px - 86, pz, px - 230, pz, COR.mad);
  desenho(o, "carroca", cx, cz, { k: .6, ax: .52, ay: 436, sa: .3 }); desenho(o, "tapete", 1118, -1278, { k: .62, ay: 146, sa: 0, ord: -400 }); desenho(o, "caixote_maca", 1096, -1284, { k: .42, ay: 100, sa: .28 }); desenho(o, "cesto_ovos", 1142, -1276, { k: .42, ay: 92, sa: .28 });
  sacos(o, 1232, -1312); barril(o, 668, -1400, COR.rosa); feno(o, 1300, -1262); moita(o, 1230, -1560, .55, COR.rosa); moita(o, 600, -1456, .5, COR.am); g.add(o.malha());
});
const PORTAO = (() => {
  let t = 0, oi = -9, maca = -9, perto = 0, giro = 0, vg = 0, zurra = -9; const b = { x: BURRO[0], z: BURRO[1], faz: "burro0", ate: 6 };
  const feliz = () => { oi = t; CARINHO.solta(...FEIRANTE, 118, 3); };
  return {
    desenhar(l, tt, dt, f, eu) {
      if (f < 1) return; t += dt; const d = Math.hypot(eu.x - FEIRANTE[0], eu.z - FEIRANTE[1]), chegou = d < 250 && !perto; perto = d < 250 ? 1 : d > 320 ? 0 : perto; if (chegou && t - oi > 6) oi = t;
      { // a porteira: a placa pende de dois ganchos, o vento empurra e quem passa embaixo encosta nela
        const [x, z] = PORTEIRA, k = .5, p = PINOS.porteira, q = SITIO.q.porteira, r = SITIO.q.porteira_solto, meio = [(867 - 848) * .8, (1113 - 800) * .8], passa = Math.hypot(eu.x - x, eu.z - z) < 60; vg += (-16 * giro - .9 * vg + (VENTO.em(x, z) - .3) * 1.1 * Math.sin(t * 1.7) + (passa ? Math.sin(t * 9) * 2 : 0)) * dt; giro += vg * dt;
        posta(l, "porteira", x, z, { k, ax: (p[0] + meio[0]) / q[2], ay: p[1] + meio[1], sa: .26 }); l.pe("porteira_solto", x, z, { k, ax: p[2] / r[2], ay: p[3], dx: -meio[0] * k, dy: meio[1] * k, giro: giro * .8, sx: 1 - .04 * Math.abs(giro), ord: .5 });
      }
      { const p = .8 + .12 * Math.sin(t * 3.3) + .08 * Math.sin(t * 7.7), [X, Z] = noChao(-118, 0); l.bola(CARROCA[0] + X, 0, CARROCA[1] + Z, 46, [1, .72, .3], .42 * p, { luz: 1, y: 0, ord: 300, f: 160 }); }
      { // o Feirante: olha a estrada, mostra uma maçã de vez em quando e acena quando o Tiro aparece
        const h = t - oi, m = t - maca; let n = "feirante0", sy = 1 + .009 * Math.sin(t * 2), dy = 0, g = .01 * Math.sin(t * .8); if (h < 2.6) { n = Math.floor(h * 5) % 2 ? "feirante2" : "feirante1"; dy = Math.abs(Math.sin(h * 7)) * 8 * Math.max(0, 1 - h / 1.4); sy += .035 * Math.sin(h * 14) * Math.max(0, 1 - h / 1.4); g += .03 * Math.sin(h * 10); }
        else if (m < 3.4) { n = "feirante3"; sy += .05 * Math.sin(m * 13) * Math.exp(-m * 4); } else if (m > 11) maca = t; else if (m > 7.6 && m < 8.8) n = "feirante2";
        const ax = { feirante0: .5, feirante1: .58, feirante2: .555, feirante3: .62 }[n]; posta(l, n, ...FEIRANTE, { k: .4, ax, ay: 318, sy, dy, giro: g });
      }
      { // o burrinho: come, cochila e abana o rabo
        if (t > b.ate) { b.faz = b.faz === "burro0" ? Math.random() < .6 ? "burro2" : "burro1" : "burro0"; b.ate = t + (b.faz === "burro0" ? 4 : 7) + Math.random() * 4; b.t0 = t; } if (Math.hypot(eu.x - b.x, eu.z - b.z) < 210 && b.faz !== "burro0") { b.faz = "burro0"; b.ate = t + 5; b.t0 = t; }
        const e = t - (b.t0 ?? -9), z = t - zurra, sy = 1 + .010 * Math.sin(t * 1.7) + .05 * Math.sin(e * 14) * Math.exp(-e * 5) + (b.faz === "burro2" ? .012 * Math.sin(t * 6) : 0); comRabo(l, b.faz, b.faz, b, 1, .43, 88, 109, .14 * Math.sin(t * 1.6) + ((t + 2) % 4.4 < .8 ? .5 * Math.sin((t + 2) % 4.4 / .8 * 2 * PI) : 0) + (z < 1.6 ? .3 * Math.sin(z * 16) : 0), { sy, dy: z < .5 ? Math.sin(z / .5 * PI) * 12 : 0 });
      }
    },
    toque(x, z, f) {
      if (f < 1) return false; const [U, V] = naTela(x, 15, z), em = ([a, c], alto, r) => { const [u, v] = naTela(a, 0, c); return Math.abs(u - U) < r && Math.abs(v + alto - V) < alto + 6; };
      if (em(FEIRANTE, 62, 44)) { feliz(); return true; } if (em(BURRO, 52, 52)) { zurra = t; b.faz = "burro0"; b.ate = t + 5; CARINHO.solta(...BURRO, 116, 3); return true; } return false;
    }
  };
})();
