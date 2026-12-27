// A horta: canteiros de toras que se plantam, regam e colhem com o dedo. O trilho verde nas toras da frente conta o tempo.
const HORTA = (() => {
  const P = 165, QS = [20, 639], LUZ = 9, CESTO = [-30, 92], TEMPO = 15, K = .376, MEIO = 185, SOBE = 9, ORDEM = [0, 1, 3, 4, 2, 5, 6, 7, 8], CULT = ["carrot", "potato", "strawberry", "corn", "pumpkin", "wheat"], ESTICA = [1.22, 1.06, 1, 1];
  const RETRATO = { // como cada fase do jogo começa: [cultura, quanto cresceu, com sede]
    0: [[0, .62], [1, .2]], 1: [[0, 1], [2, .72], [0, .46, 1], [3, .8], [4, 1], [1, .3], [5, .55]] };
  let camas = [], t = 0, soltos = [], gotas = [], poeira = [], reg = { x: 0, z: 0, X: 0, Z: 0, ate: -1, k: 0 }, cesto = { bate: -9, tem: [] }, vez = 0;
  const h = { camas: () => camas, CESTO };
  const cama = (q, i, e = {}) => ({ q, i, x: QS[q % 2] + 247 + (i % 3 - 1) * P, z: QS[q >> 1] + 247 + ((i / 3 | 0) - 1) * P, estado: "nada", c: 0, g: 0, sede: false, bebeu: false, agua: 0, nasce: 1, muda: 9, toca: 9, est: 0, f: sorte() * 6, ...e });
  h.fase = f => {
    camas = []; soltos = []; gotas = []; cesto.tem = []; const quadros = f < 2 ? 1 : 3; let preco = 0;
    for (let q = 0; q < quadros; q++) ORDEM.forEach((i, n) => {
      const c = cama(q, i), r = f < 2 ? RETRATO[f][n] : f ? [(q * 2 + (i / 3 | 0) + (q === 1 ? 1 : 0)) % 6, n % 5 === 3 ? 1 : .35 + ((n * 37 + q * 11) % 60) / 100, n % 6 === 2 ? 1 : 0] : null;
      if (r) { c.estado = "aberto"; c.planta = true; [c.c, c.g] = r; c.sede = !!r[2]; c.bebeu = c.g > .5; c.agua = c.sede ? 0 : c.bebeu ? .9 : 0; c.est = estagio(c); } camas.push(c);
    });
    h.vender();
  };
  const estagio = c => c.g >= 1 ? 4 : c.g > .6 ? 3 : c.g > .25 ? 2 : 1;
  h.vender = () => { if (camas.some(c => c.estado === "venda")) return; const c = camas.find(c => c.estado === "nada"); if (c) { c.estado = "venda"; c.toca = -.5; c.preco = PRECOS[Math.min(PRECOS.length - 1, Math.max(0, camas.filter(c => c.estado === "aberto").length - 2))]; } };
  /** Terreno novo: nove canteiros, e os dois primeiros já brotam da terra, prontos para plantar. */
  h.ganhar = (q, livres, demora) => { ORDEM.forEach((i, n) => camas.push(cama(q, i, n < livres ? { estado: "aberto", nasce: 0, espera: t + demora + n * .3 } : {}))); h.vender(); };
  const po = h.po = (x, z, n, cor, f = 1, arte = "") => { for (let i = 0; i < n; i++) { const a = i / n * 6.28 + Math.random(); poeira.push({ x: x + Math.cos(a) * 40, z: z + Math.sin(a) * 40, y: 6, vx: Math.cos(a) * 90 * f, vz: Math.sin(a) * 90 * f, vy: 90 + Math.random() * 130, r: 4 + Math.random() * 7, u: 0, cor, arte, g: Math.random() * 6 }); } };
  const TERRA_ = [.50, .29, .16], FOLHA_ = [.45, .62, .20];
  h.comprar = c => { c.estado = "aberto"; c.planta = false; c.nasce = 0; c.agua = 0; po(c.x, c.z, 14, FOLHA_, 1.3); po(c.x, c.z, 10, TERRA_); VOVO.feliz(); h.vender(); };
  h.plantar = c => { c.planta = true; c.c = vez++ % CULT.length; c.g = 0; c.est = 0; c.muda = 0; c.sede = false; c.bebeu = false; c.agua = 0; po(c.x, c.z, 7, TERRA_, .6); };
  h.regar = c => { c.sede = false; c.bebeu = true; c.toca = 0; reg.X = c.x; reg.Z = c.z; if (t > reg.ate) { reg.x = c.x - 30; reg.z = c.z + 30; reg.k = 0; } reg.ate = t + 1.25; };
  h.colher = c => { const n = "v_" + CULT[c.c]; for (let i = 0; i < 3; i++) soltos.push({ n, x: c.x + (i - 1) * 20, z: c.z - (i - 1) * 20, u: -.13 * i, f: i }); po(c.x, c.z, 8, TERRA_, .7); po(c.x, c.z, 5, FOLHA_, .8); c.planta = false; c.g = 0; c.est = 0; c.agua = Math.min(c.agua, .35); c.toca = 0; VOVO.feliz(); h.colheu?.(); };
  const achar = (x, z) => camas.find(c => c.estado !== "nada" && !(c.espera > t) && Math.abs(c.x - x) < 80 && Math.abs(c.z - z) < 80);
  const pode = c => c && c.estado === "aberto" && c.planta && (c.g >= 1 || c.sede);
  /** O dedo encostou num canteiro que quer algo? Então é ele que anda, e não a câmera. */
  h.pega = (x, z) => pode(achar(x, z)); h.passa = (x, z) => { const c = achar(x, z); if (!pode(c)) return false; c.g >= 1 ? h.colher(c) : h.regar(c); return true; };
  h.toque = (x, z) => { const c = achar(x, z); if (!c) return TERRENOS.toque(x, z); if (h.passa(x, z)) return true; if (c.estado === "venda") h.comprar(c); else if (!c.planta) h.plantar(c); else c.toca = 0; return true; };
  h.pronto = () => camas.find(c => c.g >= 1);
  // o trilho enche da esquerda para a frente e daí para a direita, como quem lê; `u` de 0 a 1
  const PARTES = [["trilho_e", 0], ["trilho_d", .5]], roda = (x, y, a) => [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)];
  function trilho(l, c, u, k, pr) {
    let ponta = null;
    for (const [nome, de] of PARTES) {
      const v = Math.min(1, Math.max(0, (u - de) * 2)); if (v <= 0) break;
      const [ox, oy, ax, ay, bx, by] = SITIO.sulcos[nome], w = SITIO.q[nome][2], ate = v >= 1 ? 1 : (ax + (bx - ax) * v) / w, o = { k, ax: (260 - ox) / w, ay: MEIO - oy, ord: .3 };
      l.chao(pr ? nome + "_ouro" : nome, c.x, c.z, { ...o, ate });
      const s = pr ? (t * .55 + c.f) % 1.6 * 2 - de * 2 : v; if (s >= 0 && s <= 1 && (pr || v < 1 || u >= 1)) ponta = [(ox + ax + (bx - ax) * s - 260) * k, (MEIO - oy - ay - (by - ay) * s) * k];
    }
    if (ponta) { const a = ponta[0] / 1.4142, b = -ponta[1] / .8165, x = c.x + a + b, z = c.z - a + b; l.bola(x, 4, z, pr ? 15 : 8 + 1.5 * Math.sin(t * 4 + c.f), pr ? [1, .97, .78] : [.86, 1, .58], pr ? .85 : .7, { luz: 1, f: 4, ord: 30 }); }
  }
  h.desenhar = (l, dt) => {
    t += dt; const mostra = Math.abs(l.ver[0] - l.ver[2]) < 2600;
    for (const c of camas) {
      if (c.estado === "nada") continue; c.toca += dt; c.muda += dt; const s = c.x + c.z;
      if (c.estado === "venda") { // só o próximo está à venda: o contorno respirando na grama e a plaquinha com o preço
        const u = pulo(Math.min(1, Math.max(0, c.toca + .5) * 2.2)), toca = c.toca > 0 && c.toca < 1 ? Math.exp(-c.toca * 5) * Math.sin(c.toca * 20) : 0, b = .022 * Math.sin(t * 1.7 + c.f) * (.6 + VENTO.em(c.x, c.z)) + .14 * toca;
        l.chao("lote", c.x, c.z, { k: K * (.6 + .4 * u) * (1 + .012 * Math.sin(t * 2.2)), ay: 160, a: .78 + .22 * Math.sin(t * 2.2) }); const kp = .40 * u; posta(l, "preco", c.x, c.z, { k: kp, dy: 4, giro: b, sy: 1 + .10 * toca });
        for (const [n, X, Y, k, w, ay] of [["moeda", -46, 138, .25, .5, 36], ["p" + c.preco, 27, 148, .39, .5, 30]]) { const [dx, dy] = roda(X * kp, Y * kp, b); l.pe(n, c.x, c.z, { k: k * u, ax: w, ay, dx, dy: dy + 4, giro: b + .165, ord: 1 }); }
        continue;
      }
      if (c.espera > t) continue; if (c.espera) { c.espera = 0; po(c.x, c.z, 12, TERRA_); }
      if (c.nasce < 1) c.nasce = Math.min(1, c.nasce + dt * 1.9); const n = pulo(c.nasce), k = K * (.3 + .7 * n);
      if (c.planta && c.g < 1 && !c.sede) { c.g = Math.min(1, c.g + dt / TEMPO); if (c.g > .48 && !c.bebeu) { c.g = .48; c.sede = true; } }
      const molha = c.bebeu && c.planta ? 1 : 0; c.agua += Math.max(-dt * .25, Math.min(dt * 1.3, molha * (c.g > .85 ? .55 : 1) - c.agua));
      l.chao("seco", c.x, c.z, { k, ay: MEIO }); if (c.agua > .02) l.chao("molhado", c.x, c.z, { k, ay: MEIO, a: Math.min(1, c.agua), ord: .1 });
      if (!c.planta) { if (mostra && c.nasce >= 1) { const u = .5 + .5 * Math.sin(t * 2.4 + c.f); l.pe("monte", c.x, c.z, { k: .30 * (1 + .06 * u), ay: 60, dy: SOBE, sy: 1 + .08 * u }); } continue; } // vazio: o montinho com sementes convida
      const e = estagio(c); if (e !== c.est) { c.est = e; c.muda = 0; }
      const pr = c.g >= 1; if (mostra) trilho(l, c, Math.max(.03, c.g), k, pr);
      const d = SITIO.plantas[CULT[c.c]], nome = CULT[c.c] + e, w = SITIO.q[nome], m = Math.min(1, c.muda * 2.1), cres = .55 + .45 * pulo(m), toca = c.toca < .8 ? Math.exp(-c.toca * 5) * Math.sin(c.toca * 22) : 0, pul = pr ? Math.max(0, Math.sin(t * 2.3 + c.f)) ** 6 : 0;
      posta(l, nome, c.x, c.z, { k: .4 / .268 * d.k * ESTICA[e - 1], sy: cres * (1 + .05 * pul + .12 * toca), sx: (2 - cres) * (1 - .04 * pul - .08 * toca), ax: d.eixo[e - 1] / w[2], ay: w[3] - d.base[e - 1], dy: SOBE + 4 * pul, vento: .7, treme: .5, giro: .07 * toca, sa: .28 });
      if (pr && mostra) for (let i = 0; i < 3; i++) { const u = (t * .5 + i / 3 + c.f) % 1, a = i * 2.1 + c.f + Math.floor(t * .5 + i / 3 + c.f) * 1.7; l.bola(c.x + Math.cos(a) * 46, 28 + u * 74, c.z + Math.sin(a) * 46, 10 * Math.sin(u * PI), [1, .88, .42], .75 * Math.sin(u * PI), { luz: 1, f: 12, ord: 45 }); }
      if (c.sede) { const u = Math.abs(Math.sin(t * 2.4 + c.f)); l.pe("gota", c.x, c.z, { k: .36, dy: 78 + 9 * u, sy: 1 + .05 * u, ord: 60, f: 10 }); }
    }
    // regador: vai atrás do dedo, inclina e derrama
    if (t < reg.ate + .25) { reg.k = Math.min(1, reg.k + dt * 5); const a = 1 - Math.exp(-dt * 11); reg.x += (reg.X - reg.x) * a; reg.z += (reg.Z - reg.z) * a; const sai = suave((t - reg.ate) * 4), u = pulo(reg.k) * (1 - sai), fim = suave((reg.ate - t) * 5), gi = .52 * fim * suave(reg.k * 1.4); l.pe("regador", reg.x + 34, reg.z - 34, { k: .52 * u, y: 74 + 5 * Math.sin(t * 6), ay: 120, giro: gi, ord: 160, f: 30 }); if (fim > .5 && reg.k > .5) for (let i = 0; i < 2; i++) gotas.push({ x: reg.x - 6 + Math.random() * 34 - 17, z: reg.z + 6 + Math.random() * 34 - 17, y: 88, v: -40 }); }
    gotas = gotas.filter(p => { p.v -= 620 * dt; p.y += p.v * dt; if (p.y < 14) { if (Math.random() < .5) poeira.push({ x: p.x, z: p.z, y: 14, vx: Math.random() * 60 - 30, vz: Math.random() * 60 - 30, vy: 70, r: 2.6, u: .3, cor: [.62, .86, .95] }); return false; } l.bola(p.x, p.y, p.z, 3.4, [.56, .84, .96], .9, { duro: .5, sy: 1.8, f: 14, ord: 130 }); return true; });
    poeira = poeira.filter(p => { p.u += dt * 1.5; p.vy -= 420 * dt; p.x += p.vx * dt; p.z += p.vz * dt; p.y = Math.max(2, p.y + p.vy * dt); if (p.u > 1) return false; if (p.arte) { p.g += dt * p.vx * .06; l.pe(p.arte, p.x, p.z, { y: p.y, k: (p.arte === "lasca" ? .035 : .015) * p.r, giro: p.g, a: Math.min(1, (1 - p.u) * 3), ord: 50 }); return true; } l.bola(p.x, p.y, p.z, p.r * (1 - p.u * .5), p.cor, Math.min(1, (1 - p.u) * 2.2), { duro: .6, f: 10, ord: 50 }); return true; });
    // o que se colhe salta e cai no cesto, perto da vovó
    soltos = soltos.filter(p => { p.u += dt / .95; if (p.u < 0) { l.pe(p.n, p.x, p.z, { k: .42, y: 24, ord: 120 }); return true; } if (p.u >= 1) { cesto.bate = t; cesto.tem.push(p.n); if (cesto.tem.length > 5) cesto.tem.shift(); return false; } const u = p.u, a = suave(u), y = 24 + 190 * 4 * u * (1 - u) * .8 + 16 * u; l.pe(p.n, p.x + (CESTO[0] - p.x) * a, p.z + (CESTO[1] - p.z) * a, { k: .42 - .14 * u, y, ay: 60, giro: (p.f - 1) * 4 * u + 3 * u, ord: 400 }); return true; });
    const b = t - cesto.bate, q = b < .5 ? Math.exp(-b * 7) * Math.sin(b * 26) * .16 : 0; posta(l, "cesto", ...CESTO, { k: .38, sy: 1 - q, sx: 1 + q }); cesto.tem.forEach((n, i) => l.pe(n, ...CESTO, { k: .2, dx: (i - 2) * 8 * (i % 2 ? 1 : .9), dy: 25 + (i % 2) * 6, giro: (i - 2) * .25, ord: 2 + i }));
  };
  // o que mora em volta da horta
  h.enfeites = (l, f, dt) => {
    if (f > 0) { posta(l, "poco", ...POCO, { k: .46, ay: 330 }); posta(l, "balde", POCO[0] + 4, POCO[1] + 92, { k: .4 }); posta(l, "carrinho", -210, 860, { k: .42 }); }
    if (f > 0) posta(l, "espantalho", 1214, 826, { k: .5, giro: .05 * VENTO.em(1214, 826) * Math.sin(t * 1.4), treme: .7 }); posta(l, "correio", -470, -36, { k: .46 });
  };
  return h;
})();
