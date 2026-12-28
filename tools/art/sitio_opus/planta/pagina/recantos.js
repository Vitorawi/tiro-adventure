// Guardar, pomar e estufa, e os recantos do meio do caminho: varal, fogueira, piquenique, bichinhos e o que o vento leva.
const so = (de, ate, itens) => peca(0, 0, de, ate, g => { const o = new Obra(); for (const [n, x, z, e] of itens) desenho(o, n, x, z, { sa: .26, ...e }); g.add(o.malha()); });

// ---------- guardar: silo e armazém crescem no mesmo lugar ----------
const GUARDAR = [
  { n: "silo", x: 150, z: 1365, de: 1, ate: 1, k: .64, ax: .5, ay: 355 }, { n: "silo", x: 150, z: 1365, de: 2, ate: 2, k: .72, ax: .5, ay: 355 }, { n: "silo", x: 330, z: 1395, de: 2, ate: 2, k: .56, ax: .5, ay: 355 },
  { n: "armazem", x: -300, z: 1420, de: 1, ate: 1, k: .66, ax: .49, ay: 335 }, { n: "armazem", x: -350, z: 1420, de: 2, ate: 2, k: .80, ax: .49, ay: 335 },
];
for (const c of GUARDAR) { c.toca = 9; peca(c.x, c.z, c.de, c.ate, g => { const o = new Obra(); c.v = desenho(o, c.n, 0, 0, { k: c.k, ax: c.ax, ay: c.ay, sa: .28 }); g.add(o.malha()); }); }
so(1, 2, [["carrinho_flor", -470, 1236, { k: .4, ay: 182 }], ["cogumelos", -560, 1420, { k: .32, ay: 122 }]]);

// ---------- estufa e pomar ----------
const ESTUFA = { x: 1090, z: -575, toca: 9 };
peca(ESTUFA.x, ESTUFA.z, 1, 2, g => { const o = new Obra(); ESTUFA.v = desenho(o, "estufa", 0, 0, { k: .68, ax: .51, ay: 294, sa: .28 }); desenho(o, "vasinhos", 186, 70, { k: .42, sa: .24 }); g.add(o.malha()); });
const ARVORES = [["macieira", 910, -250, 1, .6, "maca"], ["bananeira", 1160, -300, 1, .5, 0], ["laranjeira", 1310, 290, 2, .62, "laranja"], ["macieira", 1520, 290, 2, .62, "maca"], ["amora", 1730, 290, 2, .56, 0], ["amora", 1310, 505, 2, .56, 0], ["laranjeira", 1520, 505, 2, .62, "laranja"], ["macieira", 1730, 505, 2, .62, "maca"]].map(([n, x, z, de, k, cai]) => ({ n, x, z, de, k, cai, toca: 9 }));
for (const a of ARVORES) peca(a.x, a.z, a.de, 2, g => { const o = new Obra(); a.v = desenho(o, a.n, 0, 0, { k: a.k, ay: SITIO.q[a.n][3] - 16, vento: .5, treme: 1.6, sa: .3 }); g.add(o.malha()); });
so(1, 1, [[1310, 290], [1520, 290], [1730, 290], [1310, 505], [1520, 505], [1730, 505]].map(([x, z], i) => ["muda", x, z, { k: .46, ay: 136, vento: .9, vira: i % 2 > 0 }])); // o pomar começa pequeno
peca(1500, 640, 1, 2, g => { const o = new Obra(); placa(o, 0, 0, "v_pumpkin", .27); g.add(o.malha()); });

// ---------- recantos ----------
so(0, 2, [["cogumelos", -560, -640, { k: .3, ay: 122 }], ["casinha_ave", -610, 250, { k: .44, ay: 240 }], ["bebedouro", 238, -430, { k: .4, ay: 186 }], ["lanterna_pedra", 20, -482, { k: .36, ay: 186 }]]);
so(1, 2, [["piquenique", 655, -880, { k: .56, ay: 104 }], ["setas", 846, -130, { k: .44, ay: 214 }], ["correio_f", 640, -1330, { k: .4, ay: 178 }], ["toco", 690, 1240, { k: .38, ay: 92 }], ["toco", 850, 1385, { k: .38, ay: 92, vira: true }], ["toco", 905, 1262, { k: .36, ay: 92 }], ["lanterna_pedra", 1420, 92, { k: .36, ay: 186 }], ["amora", 720, -560, { k: .42, ay: 164, vento: .6 }]]);

const RECANTOS = (() => {
  let t = 0; const CATA = [[1290, 96, 1], [-640, 420, 0]], POSTE_A = [-412, 208], POSTE_B = [-186, 208], ROUPA = [["lencol", .5], ["avental", .48], ["bandana", .42]], FOGO = [800, 1275];
  const giro = CATA.map(() => 0), faiscas = [], folhas = [], frutas = [], vaga = Array.from({ length: 22 }, (_, i) => ({ c: [[1640, 60], [160, -760], [1500, 420], [-880, -640]][i % 4], a: Math.random() * 6.3, r: 40 + Math.random() * 190, f: Math.random() * 9, v: .1 + Math.random() * .16 }));
  const toque = { roupa: 9, fogo: 9, estufa: 9 };

  // ---------- bichinhos ----------
  const PRA_LA = (a, b) => (b[0] - a[0]) - (b[1] - a[1]) < 0; // na tela, vai para a esquerda?
  const coelhos = [{ de: 0, roda: [[-250, 330], [-330, 400], [-440, 420], [-520, 350], [-400, 330]] }, { de: 1, roda: [[560, -640], [620, -590], [668, -660], [600, -706]] }, { de: 1, roda: [[1250, 930], [1320, 1000], [1400, 960], [1340, 900]] }].map(c => ({ ...c, i: 0, x: c.roda[0][0], z: c.roda[0][1], y: 0, modo: 0, t: Math.random() * 2, vira: false, pulos: 0 }));
  function coelho(l, c, dt, eu) { // senta, olha, come a cenourinha e segue aos pulinhos; se o Tiro chega perto, ele sai antes
    c.t += dt; const alvo = c.roda[(c.i + 1) % c.roda.length], d = Math.hypot(alvo[0] - c.x, alvo[1] - c.z); let n = "coelho0", y = 0, sx = 1, sy = 1;
    if (c.modo === 1) { const P = .4, u = c.t / P; if (u >= 1) { c.t = 0; if (d < 14) { c.modo = 0; c.i = (c.i + 1) % c.roda.length; c.come = Math.random() < .5; } } else if (u < .2) { n = "coelho2"; sy = .92; sx = 1.06; } else { const w = (u - .2) / .8, a = Math.min(1, dt * 118 / Math.max(1, d)); c.x += (alvo[0] - c.x) * a; c.z += (alvo[1] - c.z) * a; c.vira = PRA_LA([c.x, c.z], alvo); n = w < .85 ? "coelho3" : "coelho2"; y = 26 * 4 * w * (1 - w); } }
    else { const perto = Math.hypot(eu.x - c.x, eu.z - c.z) < 90; n = c.come ? "coelho4" : c.t % 3.4 < 1 ? "coelho1" : "coelho0"; sy = 1 + (c.come ? .03 * Math.sin(t * 13) : .012 * Math.sin(t * 4)); if (c.t > (c.come ? 4.2 : 3) || perto) { c.modo = 1; c.t = 0; } }
    posta(l, n, c.x, c.z, { k: .37, ay: SITIO.q[n][3] - 6, y, vira: c.vira, sx, sy, sa: .3 });
  }
  const sapo = { folha: [[1884, -196], [1908, -136], [1862, -104]], i: 0, t: 0 };
  function sapinho(l, dt, f) {
    if (f < 1) return; const s = sapo; s.t += dt; const a = s.folha[s.i], b = s.folha[(s.i + 1) % 3];
    if (s.t < 5.2) { const c = s.t % 2.6 > 1.2 && s.t % 2.6 < 2.1; l.pe(c ? "sapo1" : "sapo0", a[0], a[1], { k: .34, ay: 78, y: 4, sy: 1 + (c ? .05 * Math.sin(t * 16) : 0), vira: PRA_LA(a, b), ord: 30 }); s.caiu = 0; }
    else { const u = (s.t - 5.2) / .55; if (u >= 1) { s.i = (s.i + 1) % 3; s.t = 0; return; } l.pe("sapo2", a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, { k: .34, ay: 84, y: 4 + 150 * u * (1 - u), vira: PRA_LA(a, b), giro: (u - .5) * -.7, ord: 60 }); }
  }
  const esquilo = { volta: [[-560, -742], [-470, -660], [-372, -640], [-300, -612]], i: 0, ida: 1, x: -560, z: -742, t: 0, anda: 0 };
  function esquilinho(l, dt) { // corre de uma árvore à outra em ondas, para e rói a noz
    const e = esquilo; e.t += dt; const a = e.volta[e.i + e.ida];
    if (e.anda && a) { const d = Math.hypot(a[0] - e.x, a[1] - e.z), p = Math.min(1, dt * 165 / Math.max(1, d)); e.vira = PRA_LA([e.x, e.z], a); e.x += (a[0] - e.x) * p; e.z += (a[1] - e.z) * p; if (d < 6) { e.i += e.ida; if (!e.volta[e.i + e.ida]) { e.ida *= -1; e.anda = 0; e.t = 0; } else if (Math.random() < .4) { e.anda = 0; e.t = 3; } } const u = (e.t * 3.4) % 1; posta(l, u < .55 ? "esquilo1" : "esquilo2", e.x, e.z, { k: .32, ay: (u < .55 ? 84 : 128), y: 14 * Math.sin(u * Math.PI), vira: e.vira, giro: (u < .55 ? .12 : -.08) * (e.vira ? 1 : -1), sa: .28 }); }
    else { posta(l, "esquilo0", e.x, e.z, { k: .34, ay: 129, vira: e.vira, sy: 1 + .025 * Math.sin(t * 15) * (Math.sin(t * 2.1) > 0 ? 1 : 0), sa: .28 }); if (e.t > 5) { e.anda = 1; e.t = 0; } }
  }
  const ourico = { roda: [[250, -470], [310, -520], [400, -600], [440, -690], [400, -600], [310, -520]], i: 0, x: 250, z: -470, t: 0 };
  function ouricinho(l, dt) { // passinho miúdo, para e cheira
    const o = ourico; o.t += dt; const a = o.roda[(o.i + 1) % o.roda.length], ciclo = o.t % 6, anda = ciclo < 3.8; if (anda) { const d = Math.hypot(a[0] - o.x, a[1] - o.z), p = Math.min(1, dt * 26 / Math.max(1, d)); o.vira = PRA_LA([o.x, o.z], a); o.x += (a[0] - o.x) * p; o.z += (a[1] - o.z) * p; if (d < 3) o.i = (o.i + 1) % o.roda.length; }
    posta(l, anda && o.t * 7 % 2 < 1 ? "ourico1" : "ourico0", o.x, o.z, { k: .3, ay: 95, vira: o.vira, giro: anda ? .035 * Math.sin(o.t * 22) : 0, sy: anda ? 1 : 1 + .05 * Math.sin(o.t * 12), sa: .28 });
  }

  // ---------- o que o vento leva ----------
  function ventania(l, dt) {
    const [x0, y0, x1, y1] = l.ver; if (folhas.length < 26 && Math.random() < dt * (1.6 + 5 * VENTO.em(...noChao((x0 + x1) / 2, (y0 + y1) / 2)))) { const [x, z] = noChao(x0 + Math.random() * (x1 - x0) * .9, y0 + Math.random() * (y1 - y0)); folhas.push({ n: Math.random() < .6 ? "folha" + (Math.random() * 3 | 0) : "petala", x, z, y: 60 + Math.random() * 130, t: 0, f: Math.random() * 9, k: .3 + Math.random() * .16 }); }
    for (let i = folhas.length; i--;) { const p = folhas[i], w = VENTO.em(p.x, p.z); p.t += dt; if (p.y > 2) { p.y -= dt * (16 + 10 * Math.sin(p.t * 2 + p.f)); const v = (22 + 85 * w) * dt; p.x += v * .85; p.z -= v * .5; } else p.fim = (p.fim || 0) + dt; if (p.fim > 1.6 || p.t > 14) { folhas.splice(i, 1); continue; } const a = Math.min(1, p.t * 3, p.fim ? (1.6 - p.fim) * 1.4 : 1);
      if (p.n === "petala") l.bola(p.x, p.y, p.z, 4.4, [.98, .74, .80], a, { duro: .7, f: 60, sx: .5 + .5 * Math.abs(Math.sin(p.t * 3 + p.f)), ord: 200 }); else l.pe(p.n, p.x, p.z, { k: p.k, ay: 18, y: p.y + 3, giro: p.t * 1.4 * (p.f > 4 ? 1 : -1) + Math.sin(p.t * 2 + p.f), sx: .45 + .55 * Math.abs(Math.sin(p.t * 2.3 + p.f)), a, ord: 200 }); }
  }
  function cai(a) { if (a.cai && frutas.length < 12) frutas.push({ x: a.x + (Math.random() - .2) * 70, z: a.z + 20 + Math.random() * 50, y: 120 * a.k / .6, vy: 0, t: 0, n: a.cai, g: 0 }); }
  function pomar(l, dt, f) {
    for (const a of ARVORES) { if (f < a.de) continue; a.toca += dt; const e = Math.max(0, 1 - a.toca / 1.4); if (a.v) { a.v.giro = .05 * Math.sin(a.toca * 13) * e * e; a.v.treme = 1.6 + 5 * e; } if (Math.random() < dt * .035) cai(a); }
    for (let i = frutas.length; i--;) { const p = frutas[i]; p.t += dt; if (p.y > 0 || p.vy > 30) { p.vy -= 560 * dt; p.y += p.vy * dt; p.g += dt * 3; if (p.y < 0) { p.y = 0; p.vy = Math.abs(p.vy) > 70 ? Math.abs(p.vy) * .38 : 0; } } if (p.t > 9) { frutas.splice(i, 1); continue; } const c = p.n === "maca" ? [.90, .24, .19] : [.99, .62, .16], a = Math.min(1, (9 - p.t) * 1.5); l.bola(p.x, 1, p.z, 9, ESCURO, .3 * a, { sy: .5, f: 14 }); l.bola(p.x, p.y + 6, p.z, 7.4, c, a, { duro: .82, f: 60 }); l.bola(p.x - 2, p.y + 9, p.z, 2.4, [1, .92, .82], .75 * a, { duro: .5, f: 66 }); }
  }
  function fogueira(l, dt) {
    const [x, z] = FOGO, e = Math.max(0, 1 - toque.fogo / 1.6), q = t * 9, n = "chama" + [0, 1, 2, 1][q % 4 | 0], b = 1 + .06 * Math.sin(t * 11) + .35 * e;
    posta(l, "fogueira", x, z, { k: .5, ay: 74, sa: .28 }); l.pe(n, x, z, { k: .44 * b, ay: SITIO.q[n][3] - 4, y: 12, giro: .05 * Math.sin(t * 6) - .1 * VENTO.em(x, z), ord: 6 }); l.pe("chama0", x + 8, z - 4, { k: .3 * b, ay: 126, y: 10, giro: -.1 + .08 * Math.sin(t * 8), ord: 5, vira: true });
    quentinho(l, x, 40, z, 88, .46, t * 2, { ord: 30 }); quentinho(l, x, 3, z, 190, .24, t * 2, { sy: .56, ord: -1e5 });
    if (Math.random() < dt * (7 + 40 * e)) faiscas.push({ x: x + (Math.random() - .5) * 16, y: 40, z, t: 0, f: Math.random() * 9, v: 60 + Math.random() * 60 }); for (let i = faiscas.length; i--;) { const p = faiscas[i]; p.t += dt; if (p.t > 1.5) { faiscas.splice(i, 1); continue; } p.y += p.v * dt; p.x += (Math.sin(p.t * 6 + p.f) * 18 + 16) * dt; l.bola(p.x, p.y, p.z, 3 * (1 - p.t / 1.7), [1, .74, .30], 1 - p.t / 1.5, { luz: 1, duro: .4, f: 40 }); }
  }
  const fumo = chamine(4);
  function varal(l) { // três peças de roupa, cada uma no seu balanço
    const e = Math.max(0, 1 - toque.roupa / 1.8), k = .5, [ax, az] = POSTE_A, [bx, bz] = POSTE_B, alto = 180 * k / .8165, A = [ax + 45 * k * .707, alto, az - 45 * k * .707], B = [bx - 45 * k * .707, alto, bz + 45 * k * .707];
    posta(l, "varal_a", ax, az, { k, ax: .31, ay: 206, sa: .26 }); posta(l, "varal_a", bx, bz, { k, ax: .31, ay: 206, vira: true, sa: .26 });
    fio(l, A, B, 14, 10, t, () => {}, 20); const w = VENTO.em(ax, az);
    ROUPA.forEach(([n, q], i) => { const u = [.24, .56, .82][i], c = 4 * u * (1 - u), p = [A[0] + (B[0] - A[0]) * u, A[1] - 14 * c, A[2] + (B[2] - A[2]) * u], b = Math.sin(t * (1.5 + i * .3) + i * 2); l.pe(n, p[0], p[2], { k: q, y: p[1] + 3, ay: 8, giro: (.03 + .16 * w) * (b + .6) + .5 * e * Math.sin(toque.roupa * 9 + i), vento: 0, sx: 1 - .05 * w * (1 + b), ord: 26 }); l.chao(n, p[0], p[2], { k: q * .8, ay: 0, cam: 1, sombra: true, cor: ESCURO, a: .16, treme: 0 }); });
    posta(l, "cesto_roupa", -150, 262, { k: .38, ay: 112, sa: .26 });
  }
  return {
    desenhar(l, tt, dt, f, eu) {
      t += dt; for (const k in toque) toque[k] += dt;
      varal(l); CATA.forEach(([x, z, de], i) => { if (f < de) return; const k = .56; giro[i] -= dt * (.7 + 7 * VENTO.em(x, z)); posta(l, "cata_cabo", x, z, { k, ay: 118, sa: .24 }); l.pe("cata_roda", x, z, { k, ay: 52, y: 106 * k / .8165, giro: giro[i], ord: 4 }); });
      for (const c of coelhos) if (f >= c.de) coelho(l, c, dt, eu); esquilinho(l, dt); ouricinho(l, dt); sapinho(l, dt, f);
      for (const [x, z, de] of [[20, -482, 0], [1420, 92, 1]]) if (f >= de) { quentinho(l, x, 46, z, 40, .4, t); quentinho(l, x, 3, z, 70, .16, t, { sy: .56, ord: -1e5 }); }
      if (f >= 1) { fogueira(l, dt); fumo(l, FOGO[0], 92, FOGO[1], t, dt, .7, .6); pomar(l, dt, f); ESTUFA.toca += dt; const e = Math.max(0, 1 - ESTUFA.toca / 1.6); if (ESTUFA.v) ESTUFA.v.sy = 1 + .05 * Math.sin(ESTUFA.toca * 11) * e * e; quentinho(l, ESTUFA.x - 30, 92, ESTUFA.z + 40, 150, .15 + .3 * e, t * .6, { ord: 40 }); quentinho(l, ESTUFA.x + 74, 70, ESTUFA.z + 30, 90, .15 + .2 * e, t * .5, { ord: 40 }); }
      for (const c of GUARDAR) { c.toca += dt; const e = Math.max(0, 1 - c.toca / 1.6), q = Math.sin(c.toca * 11) * e * e; if (c.v) { c.v.sy = 1 + .055 * q; c.v.sx = 1 - .035 * q; } }
      ventania(l, dt); for (const v of vaga) { v.a += dt * v.v; const b = Math.max(0, Math.sin(t * 1.3 + v.f)), x = v.c[0] + Math.cos(v.a + v.f) * v.r, z = v.c[1] + Math.sin(v.a * 1.3) * v.r * .8, y = 40 + 18 * Math.sin(t * .8 + v.f); if (b > .05) { l.bola(x, y, z, 3, [1, .95, .55], b, { luz: 1, duro: .5, ord: 220 }); l.bola(x, y, z, 15, [1, .88, .40], .42 * b, { luz: 1, ord: 219 }); } }
    },
    toque(x, z, f) {
      const [U, V] = naTela(x, 15, z), em = (a, alto, raio, desce = 30) => { const [u, v] = naTela(a[0], 0, a[1]); return Math.abs(U - u) < raio && V - v > -desce && V - v < alto; };
      if (em([(POSTE_A[0] + POSTE_B[0]) / 2, 208], 110, 100)) { toque.roupa = 0; return true; }
      for (const c of coelhos) if (f >= c.de && em([c.x, c.z], 60, 36)) { c.modo = 1; c.t = 0; CARINHO.solta(c.x, c.z, 60, 2); return true; }
      if (em([esquilo.x, esquilo.z], 60, 36)) { esquilo.anda = 1; esquilo.t = 0; CARINHO.solta(esquilo.x, esquilo.z, 56, 2); return true; }
      if (em([ourico.x, ourico.z], 46, 32)) { CARINHO.solta(ourico.x, ourico.z, 44, 2); return true; }
      if (f < 1) return false;
      if (em(FOGO, 90, 56)) { toque.fogo = 0; return true; }
      for (const a of ARVORES) if (f >= a.de && em([a.x, a.z], 200 * a.k / .6, 66)) { a.toca = 0; cai(a); cai(a); return true; }
      for (const c of GUARDAR) if (f >= c.de && f <= c.ate && em([c.x, c.z], 210, c.n === "silo" ? 80 : 150, 80)) { c.toca = 0; CARINHO.solta(c.x, c.z, 150, 3); return true; }
      if (em([ESTUFA.x, ESTUFA.z], 190, 140, 80)) { ESTUFA.toca = 0; CARINHO.solta(ESTUFA.x, ESTUFA.z, 130, 3); return true; }
      return false;
    },
  };
})();
