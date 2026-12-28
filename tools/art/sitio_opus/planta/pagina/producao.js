// A rua da produção: cada oficina com a cara do que faz, e sempre alguma coisa trabalhando.
// [construção, x, z, desde, tamanho, meio e pé da base no recorte, plaquinha, o que fica em volta: [peça, x, z, ajustes]]
const OFICINAS = [
  { n: "bancada", x: -1440, z: -240, de: 1, k: .7, ax: .5, ay: 366, placa: "pl_martelo", volta: [["cavalete", 192, -6, { k: .48, ay: 150 }], ["tabuas", 176, -112, { k: .5, ay: 112 }], ["bigorna", -176, -10, { k: .42, ay: 116 }]] },
  { n: "queijaria", x: -1860, z: -245, de: 1, k: .7, ax: .5, ay: 357, placa: "pl_queijo", volta: [] },
  { n: "moinho", x: -2290, z: -330, de: 1, k: .84, ax: .5, ay: 400, placa: "pl_trigo", volta: [["farinha", 172, 112, { k: .5, ay: 112 }]] },
  { n: "atelie", x: -1440, z: 290, de: 2, k: .7, ax: .49, ay: 365, placa: "pl_carretel", volta: [["cesto_la", 178, 66, { k: .5, ay: 108 }], ["tecidos", 186, -20, { k: .46, ay: 124 }]] },
  { n: "docearia", x: -1860, z: 290, de: 2, k: .7, ax: .49, ay: 385, placa: "pl_geleia", volta: [["docinhos", 120, 186, { k: .46, ay: 270 }]] },
];
const POSTINHO = [-164, 118]; // onde a plaquinha fica, do lado da porta
for (const c of OFICINAS) peca(c.x, c.z, c.de, 2, g => {
  const o = new Obra(); c.v = desenho(o, c.n, 0, 0, { k: c.k, ax: c.ax, ay: c.ay, sa: .28 }); desenho(o, "varal_a", ...POSTINHO, { k: .46, ax: .31, ay: 206, sa: .22 });
  for (const [n, x, z, e] of c.volta) desenho(o, n, x, z, { sa: .26, ...e }); g.add(o.malha());
});

/** Fumacinha de chaminé: nasce pequena, abre e some torta para o lado do vento. */
function chamine(n = 5) {
  const bufos = Array.from({ length: n }, (_, i) => ({ u: i / n, f: i * 2.1 }));
  return (l, x, y, z, t, dt, k = 1, forca = 1, cor = [1, .975, .92]) => {
    const v = VENTO.em(x, z); for (const b of bufos) { b.u = (b.u + dt * .105 * (.6 + .4 * forca)) % 1; const u = b.u, d = u * u * (60 + 90 * v) * k; l.bola(x + d + Math.sin(t * .9 + b.f) * 7 * u, y + u * 165 * k, z - d * .8, (11 + 38 * u) * k, cor, Math.min(.8, .56 * forca) * suave(u * 7) * Math.pow(1 - u, 1.2), { f: 20, sx: 1 + .15 * Math.sin(b.f + t), ord: 60 }); }
  };
}
/** Luz quente que respira: lampião, janela, brasa. */
const quentinho = (l, x, y, z, r, a, t, o = {}) => l.bola(x, y, z, r, [1, .72, .30], a * (.84 + .1 * Math.sin(t * 3.1 + x) + .06 * Math.sin(t * 7.3 + z)), { luz: 1, f: Math.max(14, 1.8 * (r * (o.sy || 1) - y)), ord: 8, ...o }); // o f traz a luz para a frente, senão o chão corta o brilho
/** Vapor baixinho, para torta e tacho. */
const vapor = (l, x, y, z, t, k = 1) => { for (let i = 0; i < 3; i++) { const u = (t * .32 + i / 3) % 1; l.bola(x + Math.sin(t * 1.6 + i * 2 + u * 4) * 5 * k, y + u * 46 * k, z, (6 + 9 * u) * k, [1, .98, .94], .5 * suave(u * 4) * (1 - u), { f: 10, sy: 1.4, ord: 30 }); } };

const PRODUCAO = (() => {
  let t = 0; const voando = [];
  for (const c of OFICINAS) { c.fuma = chamine(); c.toca = 9; c.bate = Math.random() * 3; c.gira = Math.random() * 6; }
  // um ponto do recorte da construção, no sítio
  const no = (c, px, py) => { const d = (px - c.ax * SITIO.q[c.n][2]) * c.k * Math.SQRT1_2; return [c.x + d, (c.ay - py) * c.k / .8165, c.z - d]; };
  const espirra = (p, n, q, forca) => { for (let i = 0; i < n && voando.length < 60; i++) voando.push({ x: p[0], y: p[1], z: p[2], vx: (Math.random() - .3) * forca, vy: 60 + Math.random() * 90, vz: (Math.random() - .1) * forca, g: Math.random() * 6, r: (Math.random() - .5) * 14, k: .16 + Math.random() * .12, n: q, t: 0 }); };
  const trabalha = { // o jeito de cada uma
    bancada(l, c, dt) { // serra em quatro puxadas, e a lasquinha voa
      const u = c.bate % 4.6; if (u < 1.9 && Math.floor(u / .45) !== c.vez) { c.vez = Math.floor(u / .45); espirra([c.x + 176, 74, c.z + 6], 2, "lasca", 60); if (c.vez % 2) espirra(no(c, 190, 268), 1, "lasca", 50); } if (u > 2) c.vez = -1;
      if (u < 2.1) for (let i = 0; i < 3; i++) { const v = (u * 1.4 + i / 3) % 1; l.bola(c.x + 178 + 12 * v, 60 - 44 * v, c.z + 26 + 10 * v, 5 + 5 * v, [.95, .80, .52], .5 * (1 - v), { f: 6, ord: 40 }); }
      quentinho(l, ...no(c, 150, 230), 74, .16, t);
    },
    queijaria(l, c, dt, f) { c.fuma(l, ...no(c, 365, 66), t, dt, 1, f); quentinho(l, ...no(c, 88, 262), 64, .26, t); quentinho(l, ...no(c, 352, 312), 40, .24, t + 2); },
    moinho(l, c, dt, f) { // as pás seguem o vento; perto da porta sobe um pozinho de farinha
      c.gira -= dt * (.32 + .5 * VENTO.em(c.x, c.z)) * f; const d = 105 * c.k / Math.SQRT1_2, y = (265 * c.k + d * .408) / .8165; l.plana("rotor", c.x, y, c.z + d + 4, c.k * 1.12, c.gira, { ord: 140 });
      for (let i = 0; i < 4; i++) { const u = (t * .16 + i / 4) % 1; l.bola(c.x + 160 + 14 * Math.sin(t + i * 2), 58 + 44 * u, c.z + 118 - 20 * u, 5 + 8 * u, [1, .98, .9], .42 * suave(u * 5) * (1 - u), { f: 14, ord: 40 }); } quentinho(l, ...no(c, 206, 214), 38, .24, t);
    },
    atelie(l, c, dt, f) { c.fuma(l, ...no(c, 347, 78), t, dt, .8, f * .8); quentinho(l, ...no(c, 90, 290), 62, .24, t); quentinho(l, ...no(c, 166, 282), 30, .34, t + 1); quentinho(l, ...no(c, 354, 322), 40, .22, t + 2); },
    docearia(l, c, dt, f) {
      c.fuma(l, ...no(c, 385, 70), t, dt, 1, f); vapor(l, ...no(c, 140, 306), t, .7); quentinho(l, ...no(c, 96, 282), 60, .24, t); quentinho(l, ...no(c, 354, 322), 40, .24, t + 2);
    },
  };
  return {
    desenhar(l, tt, dt, f) {
      if (f < 1) return; t += dt;
      for (const c of OFICINAS) {
        if (f < c.de) continue; c.toca += dt; c.bate += dt; const e = Math.max(0, 1 - c.toca / 1.6), q = Math.sin(c.toca * 11) * e * e, forca = 1 + 1.6 * e;
        if (c.v) { c.v.sy = 1 + .055 * q; c.v.sx = 1 - .035 * q; } trabalha[c.n](l, c, dt, forca);
        const x = c.x + POSTINHO[0], z = c.z + POSTINHO[1], w = VENTO.em(x, z); // a plaquinha balança pendurada
        l.pe(c.placa, x + 13, z - 13, { k: .4, ay: 6, y: 88, giro: Math.sin(t * 1.9 + c.x) * (.03 + .09 * w) + Math.sin(c.toca * 9) * .7 * e, ord: 60 });
      }
      for (let i = voando.length; i--;) { const p = voando[i]; p.t += dt; p.vy -= 330 * dt; p.x += p.vx * dt; p.z += p.vz * dt; p.y += p.vy * dt; p.g += p.r * dt; if (p.y < 2) { p.y = 2; p.vx = p.vz = p.vy = p.r = 0; } if (p.t > 2.2) { voando.splice(i, 1); continue; } l.pe(p.n, p.x, p.z, { k: p.k, ay: 28, y: p.y + 3, giro: p.g, a: Math.min(1, (2.2 - p.t) * 2), ord: 90 }); }
    },
    toque(x, z, f) { // tocou na oficina: ela dá um pulinho, a plaquinha roda e sai o que ela faz
      if (f < 1) return false; const [U, V] = naTela(x, 15, z);
      for (const c of OFICINAS) { if (f < c.de) continue; const [u, v] = naTela(c.x, 0, c.z), a = SITIO.q[c.n][3] * c.k; if (Math.abs(U - u) > 160 || V - v < -90 || V - v > a * .72) continue; c.toca = 0; CARINHO.solta(c.x, c.z, 150, 3); if (c.n === "bancada") espirra(no(c, 190, 268), 12, "lasca", 150); if (c.n === "moinho") c.gira -= .6; return true; }
      return false;
    },
  };
})();
