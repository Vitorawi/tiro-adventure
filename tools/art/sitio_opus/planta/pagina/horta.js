// A horta: canteiros de vime que se plantam, regam e colhem com o dedo. As florzinhas da borda contam o tempo.
const HORTA = (() => {
  const P = 165, QS = [20, 640], LUZ = 9, CESTO = [-30, 92], TEMPO = 15, K = .452, ORDEM = [0, 1, 3, 4, 2, 5, 6, 7, 8], CULT = ["carrot", "potato", "strawberry", "corn", "pumpkin", "wheat"], ESTICA = [1.22, 1.06, 1, 1];
  const RETRATO = { // como cada fase do jogo começa: [cultura, quanto cresceu, com sede]
    0: [[0, .62], [1, .2]], 1: [[0, 1], [2, .72], [0, .46, 1], [3, .8], [4, 1], [1, .3], [5, .55]] };
  let camas = [], t = 0, soltos = [], gotas = [], poeira = [], reg = { x: 0, z: 0, X: 0, Z: 0, ate: -1, k: 0 }, cesto = { bate: -9, tem: [] }, vez = 0;
  const h = { camas: () => camas, CESTO };
  const cama = (q, i, e = {}) => ({ q, i, x: QS[q % 2] + 247 + (i % 3 - 1) * P, z: QS[q >> 1] + 247 + ((i / 3 | 0) - 1) * P, estado: "nada", c: 0, g: 0, sede: false, bebeu: false, agua: 0, nasce: 1, muda: 9, toca: 9, est: 0, f: sorte() * 6, ...e });
  h.fase = f => {
    camas = []; soltos = []; gotas = []; cesto.tem = []; const quadros = f < 2 ? 1 : 4; let preco = 0;
    for (let q = 0; q < quadros; q++) ORDEM.forEach((i, n) => {
      const c = cama(q, i), r = f < 2 ? RETRATO[f][n] : q < 3 || n < 4 ? [(q * 2 + (i / 3 | 0) + (q === 1 ? 1 : 0)) % 6, n % 5 === 3 ? 1 : .35 + ((n * 37 + q * 11) % 60) / 100, n % 6 === 2 ? 1 : 0] : null;
      if (r) { c.estado = "aberto"; c.planta = true; [c.c, c.g] = r; c.sede = !!r[2]; c.bebeu = c.g > .5; c.agua = c.sede ? 0 : c.bebeu ? .9 : 0; c.est = estagio(c); } camas.push(c);
    });
    h.vender();
  };
  const estagio = c => c.g >= 1 ? 4 : c.g > .6 ? 3 : c.g > .25 ? 2 : 1;
  h.vender = () => { if (camas.some(c => c.estado === "venda")) return; const c = camas.find(c => c.estado === "nada"); if (c) { c.estado = "venda"; c.toca = -.5; c.preco = PRECOS[Math.min(PRECOS.length - 1, Math.max(0, camas.filter(c => c.estado === "aberto").length - 2))]; } };
  const po = (x, z, n, cor, f = 1) => { for (let i = 0; i < n; i++) { const a = i / n * 6.28 + Math.random(); poeira.push({ x: x + Math.cos(a) * 40, z: z + Math.sin(a) * 40, y: 6, vx: Math.cos(a) * 90 * f, vz: Math.sin(a) * 90 * f, vy: 90 + Math.random() * 130, r: 4 + Math.random() * 7, u: 0, cor }); } };
  const TERRA_ = [.50, .29, .16], FOLHA_ = [.45, .62, .20];
  h.comprar = c => { c.estado = "aberto"; c.planta = false; c.nasce = 0; c.agua = 0; po(c.x, c.z, 14, FOLHA_, 1.3); po(c.x, c.z, 10, TERRA_); VOVO.feliz(); h.vender(); };
  h.plantar = c => { c.planta = true; c.c = vez++ % CULT.length; c.g = 0; c.est = 0; c.muda = 0; c.sede = false; c.bebeu = false; c.agua = 0; po(c.x, c.z, 7, TERRA_, .6); };
  h.regar = c => { c.sede = false; c.bebeu = true; c.toca = 0; reg.X = c.x; reg.Z = c.z; if (t > reg.ate) { reg.x = c.x - 30; reg.z = c.z + 30; reg.k = 0; } reg.ate = t + 1.25; };
  h.colher = c => { const n = "v_" + CULT[c.c]; for (let i = 0; i < 3; i++) soltos.push({ n, x: c.x + (i - 1) * 20, z: c.z - (i - 1) * 20, u: -.13 * i, f: i }); po(c.x, c.z, 8, TERRA_, .7); po(c.x, c.z, 5, FOLHA_, .8); c.planta = false; c.g = 0; c.est = 0; c.agua = Math.min(c.agua, .35); c.toca = 0; VOVO.feliz(); h.colheu?.(); };
  const achar = (x, z) => camas.find(c => c.estado !== "nada" && Math.abs(c.x - x) < 80 && Math.abs(c.z - z) < 80);
  const pode = c => c && c.estado === "aberto" && c.planta && (c.g >= 1 || c.sede);
  /** O dedo encostou num canteiro que quer algo? Então é ele que anda, e não a câmera. */
  h.pega = (x, z) => pode(achar(x, z)); h.passa = (x, z) => { const c = achar(x, z); if (!pode(c)) return false; c.g >= 1 ? h.colher(c) : h.regar(c); return true; };
  h.toque = (x, z) => { const c = achar(x, z); if (!c) return false; if (h.passa(x, z)) return true; if (c.estado === "venda") h.comprar(c); else if (!c.planta) h.plantar(c); else c.toca = 0; return true; };
  h.pronto = () => camas.find(c => c.g >= 1);
  // as oito florzinhas da borda, na ordem em que abrem (px a partir do meio da terra)
  const BORDA = [[-150, 68], [-78, 108], [78, 108], [150, 68], [172, -42], [92, -92], [-92, -92], [-172, -42]];
  h.desenhar = (l, dt) => {
    t += dt; const mostra = Math.abs(l.ver[0] - l.ver[2]) < 2600;
    for (const c of camas) {
      if (c.estado === "nada") continue; c.toca += dt; c.muda += dt; const s = c.x + c.z;
      if (c.estado === "venda") { // só o próximo está à venda: mato, e a tabuinha balançando no poste
        const u = pulo(Math.min(1, Math.max(0, c.toca + .5) * 2.2)), b = .055 * Math.sin(t * 1.9 + c.f) * (.6 + VENTO.em(c.x, c.z)) + (c.toca > 0 && c.toca < 1 ? .25 * Math.exp(-c.toca * 4) * Math.sin(c.toca * 18) : 0);
        l.chao("lote", c.x, c.z, { k: K * u, ay: 205, treme: .5 }); const kp = .46 * u, px = c.x + 14, pz = c.z + 26; posta(l, "poste", px, pz, { k: kp, ax: .24, ay: 292 });
        const dx = (168 - 241 * .24) * kp, dy = (292 - 84) * kp, kt = .40 * u, o = { dx, dy, giro: b, f: 6, ord: 6 }; l.pe("tabuinha", px, pz, { ...o, k: kt, ax: .52, ay: 4 });
        const D = 104 * .40, kn = .46 * u, km = .30 * u; l.pe("moeda", px, pz, { ...o, ord: 7, k: km, ax: .5 + 21 / km / 72 * u, ay: 36 - D * u / km }); l.pe("p" + c.preco, px, pz, { ...o, ord: 7, k: kn, ax: .5 - 11 / kn / 112 * u, ay: 33 - D * u / kn });
        continue;
      }
      if (c.nasce < 1) c.nasce = Math.min(1, c.nasce + dt * 1.9); const n = pulo(c.nasce), k = K * (.3 + .7 * n);
      if (c.planta && c.g < 1 && !c.sede) { c.g = Math.min(1, c.g + dt / TEMPO); if (c.g > .48 && !c.bebeu) { c.g = .48; c.sede = true; } }
      const molha = c.bebeu && c.planta ? 1 : 0; c.agua += Math.max(-dt * .25, Math.min(dt * 1.3, molha * (c.g > .85 ? .55 : 1) - c.agua));
      l.chao("seco", c.x, c.z, { k, ay: 193 }); if (c.agua > .02) l.chao("molhado", c.x, c.z, { k, ay: 193, a: Math.min(1, c.agua), ord: .1 });
      if (!c.planta) { if (mostra && c.nasce >= 1) { const u = .5 + .5 * Math.sin(t * 2.4 + c.f); l.pe("monte", c.x, c.z, { k: .24 * (1 + .05 * u), ay: 128, dy: 19, a: .92 }); } continue; } // vazio: o montinho com sementes convida
      const e = estagio(c); if (e !== c.est) { c.est = e; c.muda = 0; }
      const abertas = c.g * 8, pr = c.g >= 1;
      if (mostra) BORDA.forEach(([X, Y], i) => { const a = abertas - i, q = a >= 1 ? "flor" : a > .45 ? "meia" : "botao", w = VENTO.em(c.x, c.z), g = .08 * w * Math.sin(t * 2 + i * 1.7 + c.f), z = Math.max(.35, a >= 1 ? pulo((a - 1) * 2.5) : 1); l.pe(q, c.x, c.z, { k: (q === "flor" ? .33 : .30) * z * n, dx: X * K, dy: 19 - Y * K, giro: g + (pr ? .12 * Math.sin(t * 5 + i) : 0), ord: Y > 0 ? 40 : -40 }); });
      const d = SITIO.plantas[CULT[c.c]], nome = CULT[c.c] + e, w = SITIO.q[nome], m = Math.min(1, c.muda * 2.1), cres = .55 + .45 * pulo(m), toca = c.toca < .8 ? Math.exp(-c.toca * 5) * Math.sin(c.toca * 22) : 0, pul = pr ? Math.max(0, Math.sin(t * 2.3 + c.f)) ** 6 : 0;
      posta(l, nome, c.x, c.z, { k: .4 / .268 * d.k * ESTICA[e - 1], sy: cres * (1 + .05 * pul + .12 * toca), sx: (2 - cres) * (1 - .04 * pul - .08 * toca), ax: d.eixo[e - 1] / w[2], ay: w[3] - d.base[e - 1], dy: 19 + 4 * pul, vento: .7, treme: .5, giro: .07 * toca, sa: .28 });
      if (pr && mostra) for (let i = 0; i < 3; i++) { const u = (t * .5 + i / 3 + c.f) % 1, a = i * 2.1 + c.f + Math.floor(t * .5 + i / 3 + c.f) * 1.7; l.bola(c.x + Math.cos(a) * 46, 28 + u * 74, c.z + Math.sin(a) * 46, 10 * Math.sin(u * PI), [1, .88, .42], .75 * Math.sin(u * PI), { luz: 1, f: 12, ord: 45 }); }
      if (c.sede) { const u = Math.abs(Math.sin(t * 2.4 + c.f)); l.pe("gota", c.x, c.z, { k: .46, dy: 88 + 9 * u, sy: 1 + .05 * u, ord: 60, f: 10 }); }
    }
    // regador: vai atrás do dedo, inclina e derrama
    if (t < reg.ate + .25) { reg.k = Math.min(1, reg.k + dt * 5); const a = 1 - Math.exp(-dt * 11); reg.x += (reg.X - reg.x) * a; reg.z += (reg.Z - reg.z) * a; const sai = suave((t - reg.ate) * 4), u = pulo(reg.k) * (1 - sai), fim = suave((reg.ate - t) * 5), gi = .52 * fim * suave(reg.k * 1.4); l.pe("regador", reg.x + 34, reg.z - 34, { k: .52 * u, y: 74 + 5 * Math.sin(t * 6), ay: 120, giro: gi, ord: 160, f: 30 }); if (fim > .5 && reg.k > .5) for (let i = 0; i < 2; i++) gotas.push({ x: reg.x - 6 + Math.random() * 34 - 17, z: reg.z + 6 + Math.random() * 34 - 17, y: 88, v: -40 }); }
    gotas = gotas.filter(p => { p.v -= 620 * dt; p.y += p.v * dt; if (p.y < 14) { if (Math.random() < .5) poeira.push({ x: p.x, z: p.z, y: 14, vx: Math.random() * 60 - 30, vz: Math.random() * 60 - 30, vy: 70, r: 2.6, u: .3, cor: [.62, .86, .95] }); return false; } l.bola(p.x, p.y, p.z, 3.4, [.56, .84, .96], .9, { duro: .5, sy: 1.8, f: 14, ord: 130 }); return true; });
    poeira = poeira.filter(p => { p.u += dt * 1.5; p.vy -= 420 * dt; p.x += p.vx * dt; p.z += p.vz * dt; p.y = Math.max(2, p.y + p.vy * dt); if (p.u > 1) return false; l.bola(p.x, p.y, p.z, p.r * (1 - p.u * .5), p.cor, Math.min(1, (1 - p.u) * 2.2), { duro: .6, f: 10, ord: 50 }); return true; });
    // o que se colhe salta e cai no cesto, perto da vovó
    soltos = soltos.filter(p => { p.u += dt / .95; if (p.u < 0) { l.pe(p.n, p.x, p.z, { k: .42, y: 24, ord: 120 }); return true; } if (p.u >= 1) { cesto.bate = t; cesto.tem.push(p.n); if (cesto.tem.length > 5) cesto.tem.shift(); return false; } const u = p.u, a = suave(u), y = 24 + 190 * 4 * u * (1 - u) * .8 + 16 * u; l.pe(p.n, p.x + (CESTO[0] - p.x) * a, p.z + (CESTO[1] - p.z) * a, { k: .42 - .14 * u, y, ay: 60, giro: (p.f - 1) * 4 * u + 3 * u, ord: 400 }); return true; });
    const b = t - cesto.bate, q = b < .5 ? Math.exp(-b * 7) * Math.sin(b * 26) * .16 : 0; posta(l, "cesto", ...CESTO, { k: .38, sy: 1 - q, sx: 1 + q }); cesto.tem.forEach((n, i) => l.pe(n, ...CESTO, { k: .2, dx: (i - 2) * 8 * (i % 2 ? 1 : .9), dy: 25 + (i % 2) * 6, giro: (i - 2) * .25, ord: 2 + i }));
  };
  // o que mora em volta da horta
  h.enfeites = (l, f, dt) => {
    if (f > 0) { posta(l, "poco", 582, 582, { k: .46, ay: 330 }); posta(l, "balde", 655, 640, { k: .4 }); posta(l, "carrinho", -210, 860, { k: .42 }); }
    if (f === 1) posta(l, "espantalho", -92, 330, { k: .5, giro: .05 * VENTO.em(-92, 330) * Math.sin(t * 1.4), treme: .7 }); posta(l, "correio", -470, -36, { k: .46 });
  };
  return h;
})();
