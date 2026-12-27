// O quintal do Tiro: a casinha, o palco, os brinquedos e o balanço da árvore. O que se mexe é desenhado aqui, a cada quadro.
const PALCO = [-745, -410], CASINHA = [-795, -132], ARGOLA = [-645, -168], ARVORE_G = [-420, 540];
peca(0, 0, 1, 2, g => {
  const o = new Obra(); cerca(o, -905, -520, -530, -520, COR.br); cerca(o, -905, -520, -905, -40, COR.br); moita(o, -870, -482, .7, COR.rosa); moita(o, -566, -490, .7, COR.am); moita(o, -874, -44, .5, COR.lil);
  desenho(o, "palco", ...PALCO, { k: .6, ax: .51, ay: 415, sa: .26 }); desenho(o, "casinha", ...CASINHA, { k: .47, ax: .5, ay: 330, sa: .28 });
  desenho(o, "argola", ...ARGOLA, { k: .52, ax: .5, ay: 208, sa: .24 }); desenho(o, "bolas", -575, -400, { k: .5, ay: 86 }); desenho(o, "tigela", -688, -58, { k: .44, ay: 58 }); desenho(o, "osso", -742, -22, { k: .42, ay: 42 }); desenho(o, "disco", -705, -4, { k: .36, ay: 34 });
  for (const x of [-808, -628]) desenho(o, "banquinho", x, -256, { k: .4, ay: 100, sa: .24 }); for (const [x, z] of [[-548, -214], [-592, -92], [-560, -40]]) desenho(o, "cone", x, z, { k: .46, ay: 80, sa: .24 }); g.add(o.malha());
});
peca(ARVORE_G[0], ARVORE_G[1], 0, 2, g => { arvore(g, 0, 0, 1.55, COR.folha); });

/** Onde o Tiro pisa mais alto: a ponte, o palco e o pulo da argola. Devolve [altura, ajuste da ordem de desenho]. */
function degrau(x, z, f) {
  for (const p of PONTE_EM) { const d = z - p.z; if (f >= p.desde && Math.abs(x - p.x) < 46 && Math.abs(d) < 165) { const u = Math.max(0, Math.min(1, (135 - d) / 270)); return [(40 - 30 * u + 260 * u * (1 - u)) * .41 * suave((165 - Math.abs(d)) / 34), Math.abs(d) < 150 ? 100 - d : 0]; } }
  if (f < 1) return [0, 0]; const a = x - PALCO[0], b = z - PALCO[1]; if (Math.abs(a) < 130 && b < 92 && b > -80) return [33 * suave((92 - b) / 20), 90 - a - b];
  const d = (z - ARGOLA[1]) / 56; return Math.abs(x - ARGOLA[0]) < 26 && Math.abs(d) < 1 ? [38 * (1 - d * d), 0] : [0, 0];
}

const QUINTAL = (() => {
  const bola = { x: -640, z: -30, y: 0, vx: 0, vz: 0, vy: 0, gira: 0 }, papel = [], CORES = [[.93, .42, .34], [.98, .78, .28], [.36, .66, .78], [.95, .62, .74]]; let show = 0, balanco = .2, giroV = 0;
  /** Um fio que faz barriga entre dois pontos, com algo pendurado a cada passo. */
  function fio(l, a, b, queda, n, t, pendura, ord) {
    const em = u => { const w = VENTO.em(a[0], a[2]), q = 4 * u * (1 - u); return [a[0] + (b[0] - a[0]) * u + q * Math.sin(t * 1.4) * 2.5 * w, a[1] + (b[1] - a[1]) * u - queda * q, a[2] + (b[2] - a[2]) * u - q * Math.sin(t * 1.4) * 2.5 * w]; };
    for (let i = 0; i < n; i++) { const p = em(i / n), q = em((i + 1) / n), [U, V] = naTela(...p), [A, B] = naTela(...q), L = Math.hypot(A - U, B - V), k = .32; l.pe("fio", p[0], p[2], { y: p[1], k, sx: (L + 1) / 24 / k, ax: 0, ay: 3, giro: Math.atan2(B - V, A - U), ord }); }
    for (let i = 0; i < n; i++) pendura(em((i + .5) / n), i, Math.atan2(naTela(...b)[1] - naTela(...a)[1], naTela(...b)[0] - naTela(...a)[0]));
  }
  function rolar(dt, eu) {
    const dx = bola.x - eu.x, dz = bola.z - eu.z, d = Math.hypot(dx, dz); if (d < 34 && bola.y < 20) { const v = 190 + Math.random() * 80, a = Math.atan2(dz, dx) + (Math.random() - .5) * .6; bola.vx = Math.cos(a) * v; bola.vz = Math.sin(a) * v; bola.vy = 120; }
    bola.x += bola.vx * dt; bola.z += bola.vz * dt; bola.y += bola.vy * dt; bola.vy -= 520 * dt; if (bola.y < 0) { bola.y = 0; bola.vy = bola.vy < -50 ? -bola.vy * .5 : 0; }
    const f = Math.exp(-dt * (bola.y ? .3 : 1.1)); bola.vx *= f; bola.vz *= f; bola.gira += (bola.vx - bola.vz) * Math.SQRT1_2 * dt / 13;
    if (bola.x < -690 && bola.vx < 0 || bola.x > -400 && bola.vx > 0) bola.vx *= -.7; if (bola.z < -200 && bola.vz < 0 || bola.z > 30 && bola.vz > 0) bola.vz *= -.7;
  }
  return { bola, empurra() { giroV += .9; }, desenhar(l, t, dt, f, eu) {
    { // o balanço, pendurado na copa: o vento empurra e ele volta sozinho
      const [X, Z] = ARVORE_G; giroV += (-3.1 * balanco - .16 * giroV + (VENTO.em(X, Z) - .3) * .5) * dt; balanco += giroV * dt; if (Math.abs(balanco) < .02 && Math.abs(giroV) < .03) giroV = .28;
      l.pe("balanco", X + 62, Z - 62, { y: 196, k: .47, ay: 6, giro: balanco * .55, ord: -6 }); l.bola(X + 70 + balanco * 40, 2, Z - 50 - balanco * 40, 34, ESCURO, .22, { sy: .5, ord: -9e4 });
    }
    if (f < 1) return; const [px, pz] = PALCO, la = Math.abs(eu.x - px) < 125 && eu.z < pz + 70 && eu.z > pz - 80; show += ((la ? 1 : 0) - show) * (1 - Math.exp(-dt * 3)); rolar(dt, eu);
    l.bola(bola.x, 2, bola.z, 13 - bola.y * .05, ESCURO, .3, { sy: .5, ord: -9e4 }); l.pe("bolinha", bola.x, bola.z, { y: bola.y + 14, k: .4, ay: 32, giro: bola.gira });
    const topo = [px + 106, 232, pz - 74], lar = [-806, 184, -121];
    fio(l, topo, [-372, 188, -300], 40, 11, t, (p, i, a) => l.pe("flamula" + i % 3, p[0], p[2], { y: p[1] + 2, k: .52, ay: 5, giro: a + Math.sin(t * 2.6 + i * .8) * (.06 + .22 * VENTO.em(p[0], p[2])), ord: 40 }), 39);
    fio(l, [-901, 186, -484], lar, 34, 8, t, (p, i) => { const c = .72 + .18 * Math.sin(t * 2 + i * 1.7) + show * .3; l.bola(p[0], p[1] - 5, p[2], 4.4, [1, .86, .5], 1, { duro: .6, ord: 262 }); l.bola(p[0], p[1] - 5, p[2], 22, [1, .7, .28], .3 * c, { luz: 1, ord: 263 }); }, 260);
    for (let i = 0; i < 6; i++) { const x = px - 104 + i * 41, c = .4 + .1 * Math.sin(t * 3 + i) + show * (.3 + .3 * Math.sin(t * 7 + i * 1.6)); l.bola(x, 30, pz + 80, 4, [1, .88, .56], 1, { duro: .6, ord: 104 }); l.bola(x, 36, pz + 80, 26, [1, .72, .3], .5 * c, { luz: 1, ord: 105 }); }
    if (show > .05) { // ele subiu no palco: a luz acende e chove papel picado
      l.bola(eu.x, 60, eu.z, 95, [1, .84, .5], .26 * show, { luz: 1, ord: 60 }); if (la && papel.length < 46 && Math.random() < dt * 16) papel.push({ x: px + (Math.random() - .5) * 230, z: pz + (Math.random() - .5) * 120, y: 250, f: Math.random() * 9, c: CORES[Math.random() * 4 | 0] });
    }
    for (let i = papel.length; i--;) { const p = papel[i]; p.y -= 62 * dt; if (p.y < 34) { papel.splice(i, 1); continue; } const s = Math.sin(t * 3 + p.f) * 12; l.bola(p.x + s, p.y, p.z - s, 4.2, p.c, Math.min(1, (p.y - 34) / 20), { duro: .75, sy: .35 + .65 * Math.abs(Math.sin(t * 6 + p.f)), ord: 130 }); }
  } };
})();
