// O Tirinho da praça, morando no sítio: os mesmos desenhos, com jeito de quem está em casa.
const TIRINHO = (() => {
  const GIROS = Object.fromEntries(TIRO.giro); for (const v of Object.values(TIRO.vistas)) GIROS[v.ang] ||= v.para; const K = 78 / TIRO.alto, rumo = (dx, dz) => Math.atan2(dx - dz, dx + dz) * 180 / PI;
  const b = { x: -60, z: 20, no: "a", ang: 40, caminho: [], pressa: false }; let t = 0, fase = 0, ritmo = 0, quer = 40, espera = 2, cena = null, ultimas = [], q = GIROS[45], vira = false, estica = 1;
  const andando = () => { const a = Math.abs(b.ang), v = TIRO.vistas[a < 26 ? "s" : a < 66 ? "se" : a < 112 ? "e" : a < 156 ? "ne" : "n"]; vira = b.ang < 0; const f = ((fase - v.fase + (vira ? .5 : 0)) % 1 + 1) % 1; q = v.anda[Math.floor(f * v.anda.length) % v.anda.length]; };
  const parado = () => { const a = Math.round(Math.abs(b.ang) / 15) * 15; q = GIROS[a] || GIROS[45]; vira = b.ang < 0; };
  b.vai = (lista, pressa) => { b.caminho = lista; b.pressa = pressa; if (cena) cena.seg = 0; };
  b.faz = (nome, seg, ang) => { if (!TIRO.cenas[nome]) return; cena = { nome, c: TIRO.cenas[nome], seg, u: 0, p: "entra" }; if (ang !== undefined) quer = ang; };
  const girar = dt => { let d = ((quer - b.ang) % 360 + 540) % 360 - 180; const p = 430 * dt; b.ang += Math.abs(d) < p ? d : Math.sign(d) * p; b.ang = ((b.ang + 540) % 360) - 180; return Math.abs(d); };
  function encenar(dt) {
    const c = cena.c, n = c.q.length, e = c.entra.length; cena.u += dt; vira = b.ang < 0;
    if (cena.p === "entra") { const i = Math.floor(cena.u * c.fpsEntra); if (i < e) { q = c.entra[i]; return; } cena.p = "laco"; cena.u = 0; }
    if (cena.p === "laco") { const i = Math.floor(cena.u * c.fps); cena.seg -= dt; if (c.laco === "once" ? i >= n : cena.seg <= 0) { cena.p = "sai"; cena.u = 0; } else { const m = i % (2 * n - 2 || 1); q = c.q[c.laco === "pingpong" ? m < n ? m : 2 * n - 2 - m : c.laco === "hold" ? Math.min(i, n - 1) : i % n]; return; } }
    const i = e - 1 - Math.floor(cena.u * c.fpsEntra * 1.2); if (i >= 0) q = c.entra[i]; else { cena = null; parado(); espera = .8 + Math.random() * 1.6; }
  }
  // o que ele inventa quando ninguém chama: [onde, o que faz, segundos, para onde olha, em que fase existe]
  const IDEIAS = [["porta", "lie", 6, 30, 0], ["porta", "sleep", 9, 40, 0], ["a", "sit", 4, 45, 0], ["a", "wag", 2, -30, 0], ["h2", "sniff", 3, 90, 0], ["a", "sniff", 2.6, 80, 0], ["a2", "bark", 1, 50, 0], ["v", "sit", 3, 150, 0], ["y", "dig", 3, 60, 0], ["y2", "sniff", 3, 90, 0], ["b", "wag", 2, 60, 0], ["q", "dig", 3.4, 40, 1], ["t", "sit", 4, 45, 1], ["g", "sniff", 3, 60, 1], ["e", "wag", 2.4, 30, 1], ["fb", "lie", 5, 40, 1], ["p", "wag", 3.4, 45, 1], ["p", "bark", 1, 45, 1], ["cs", "sleep", 9, 45, 1], ["ar", "wag", 1.6, -45, 1]];
  b.festa = () => { if (!b.caminho.length || !b.pressa) { b.caminho = b.pressa ? b.caminho : []; if (cena?.nome !== "wag") b.faz(Math.random() < .3 ? "bark" : "wag", 1.6, rumo(200, 100)); } };
  b.anda = (dt, fasejogo, preso, rota) => {
    t += dt; estica = 1 + Math.sin(t * 2.62) * .01; const alvo = b.caminho[0] && NOS[b.caminho[0]];
    if (alvo && cena) { cena.seg = 0; if (cena.p !== "sai" && cena.c.laco !== "once") { cena.p = "sai"; cena.u = 0; } encenar(dt); return; }
    if (alvo) {
      const dx = alvo[0] - b.x, dz = alvo[1] - b.z, d = Math.hypot(dx, dz); if (d > 1) quer = rumo(dx, dz); const falta = girar(dt), freio = falta > 70 ? .12 : falta > 30 ? .6 : 1, v = (b.pressa ? 330 : 128) * freio; ritmo += (v - ritmo) * (1 - Math.exp(-dt * 8)); const p = Math.min(d, ritmo * dt); if (d) { b.x += dx / d * p; b.z += dz / d * p; }
      fase += Math.min(b.pressa ? 3.6 : 2.7, p / dt / 46) * dt || 0; falta > 34 && ritmo < 60 ? parado() : andando(); if (d - p < 1) { b.no = b.caminho.shift(); if (!b.caminho.length) { espera = preso ? 1.2 : .4; if (b.depois) { const e = b.depois; b.depois = null; b.faz(...e); } else if (preso) b.faz("wag", 2.4, 45); } } return;
    }
    ritmo = 0; if (cena) { girar(dt); encenar(dt); return; } if (girar(dt) > 3 || espera > 0) { espera -= dt; parado(); return; }
    if (preso) { b.faz(["sit", "wag", "blink"][Math.random() * 3 | 0], 3); return; }
    const pode = IDEIAS.filter((e, i) => e[4] <= fasejogo && !ultimas.includes(i)), e = pode[Math.random() * pode.length | 0]; ultimas.push(IDEIAS.indexOf(e)); if (ultimas.length > 6) ultimas.shift(); b.depois = [e[1], e[2], e[3]]; b.pressa = false; b.caminho = rota(b.no, e[0]); if (b.caminho.length < 2) { b.caminho = []; b.faz(...b.depois); b.depois = null; }
  };
  b.desenhar = (l, f) => {
    const [y, ord] = degrau(b.x, b.z, f), o = { q, k: K, ax: -q[4] / q[2], ay: -q[5], vira, sy: estica }; if (y > 2) l.bola(b.x, y > 40 || !ord ? 2 : y, b.z, 30, ESCURO, .26, { sy: .5, ord: ord - 1 }); else l.chao("", b.x, b.z, { ...o, cam: 1, sombra: true, cor: ESCURO, a: .34 });
    l.pe("", b.x, b.z, { ...o, y, ord });
  };
  return b;
})();
