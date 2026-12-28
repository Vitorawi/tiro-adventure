// Os terrenos da horta: áreas grandes e inteiras, coladas uma na outra. O próximo já aparece do lado, com mato alto e a cerca de varas fechada.
// Comprou: a porteira abre, o mato é aparado, a cerca do meio vai embora e fica tudo uma horta só.
const TERRENOS = (() => {
  const LIN = HORTA_LIN, LADO_ = LIN[2] - LIN[1], MEIO = [(LIN[0] + LIN[1]) / 2, (LIN[1] + LIN[2]) / 2], PLACA = [[298, 298], [872, 276], [276, 872], [880, 880]], PORTA = 120, ABERTOS = [[0], [0], [0, 1, 2]], VIZINHO = [[1, 2], [0, 3], [0, 3], [1, 2]], FOLHA = [.45, .62, .20], PALHA = [.86, .74, .36], CORTA = 1.5; // o terreno q começa em LIN[q & 1], LIN[q >> 1]
  let ter = [], bordas = [], cantos = [], campo = [], t = 0;
  const h = { todos: () => ter, abriu: null };
  const venda = () => ter.find(a => a.estado === "fechado"), tem = q => ter[q] && ter[q].estado;
  h.venda = venda; h.abertos = () => ter.filter(a => a.estado === "aberto").map(a => [LIN[a.q & 1], LIN[a.q >> 1], LIN[(a.q & 1) + 1] - LIN[a.q & 1], LIN[(a.q >> 1) + 1] - LIN[a.q >> 1]]);
  const varre = (q, x, z) => { const u = (x - LIN[1]) / LADO_, v = (z - LIN[1]) / LADO_; return [0, u, v, (u + v) / 2][q]; }; // por onde a foice passa: da cerca que abriu até o outro lado (igual ao `corteEm` da relva)

  // ---------- as cercas ----------
  // Doze divisas possíveis. Branca = em volta da horta dela; de varas = terreno que ainda está fechado; entre dois terrenos dela, nada.
  const LADOS = []; for (const deX of [true, false]) for (let i = 0; i < 3; i++) for (let j = 0; j < 2; j++) LADOS.push({ deX, i, antes: i ? deX ? (i - 1) * 2 + j : j * 2 + i - 1 : -1, depois: i < 2 ? deX ? i * 2 + j : j * 2 + i : -1, x: deX ? LIN[j] : LIN[i], z: deX ? LIN[i] : LIN[j], L: LIN[j + 1] - LIN[j] });
  function tipo(b) {
    const [A, B] = [tem(b.antes), tem(b.depois)], fechado = A === "fechado" ? b.antes : B === "fechado" ? b.depois : -1;
    if (fechado >= 0) return A === "aberto" || B === "aberto" ? "varas+" + (VIZINHO[fechado].find(q => tem(q) === "aberto") === (A === "aberto" ? b.antes : b.depois) ? "porta" : "") : "varas+";
    return A === "aberto" && B !== "aberto" ? "branca" : ""; // do lado da casa e da estrada a horta é aberta
  }
  function monta(b, nome) { // as peças de uma divisa
    if (!nome) return []; const pecas = [], branca = nome === "branca", em = d => [b.x + (b.deX ? d : 0), b.z + (b.deX ? 0 : d)];
    const trecho = (a, L, fim) => { const n = Math.max(1, Math.round(L / (branca ? 49 : 56))), k = L / n / (branca ? 158 : 195) * Math.SQRT1_2;
      for (let i = 0; i < n + (fim ? 1 : 0); i++) { const [x, z] = em(a + L * i / n), f = i === n; pecas.push({ x, z, n: branca ? f ? "cerca_fim" : "cerca" : f ? "rustica_fim" : "rustica", o: { k, vira: !b.deX, ax: branca ? f ? 39 / 73 : 38 / 158 : f ? 29 / 67 : 29 / 195, ay: branca ? f ? 254 : 252 : f ? 233 : 222, sa: .2, desce: .577 } }); } };
    if (!nome.endsWith("porta")) { trecho(0, b.L, true); return pecas; }
    const m = (b.L - PORTA) / 2; trecho(0, m, false); trecho(m + PORTA, m, true);
    const [x, z] = em(m), [X, Z] = em(m + PORTA); pecas.push({ x, z, n: "folha", deX: b.deX, q: b.depois, tarde: 1 }, { x, z, n: "mourao", tarde: 1.1, o: { k: .23, ay: 306, ord: 3, sa: .24 } }, { x: X, z: Z, n: "mourao", tarde: 1.1, o: { k: .23, ay: 306, ord: 3, sa: .24, vira: true } });
    return pecas;
  }
  const CANTOS = LIN.flatMap(x => LIN.map(z => ({ x, z }))), toca = (b, c) => b.deX ? b.z === c.z && (b.x === c.x || b.x + b.L === c.x) : b.x === c.x && (b.z === c.z || b.z + b.L === c.z);
  function cercar(ox, oz, ja) { // troca só o que mudou, em onda, a partir de onde ela abriu
    const nomes = LADOS.map(tipo), quinas = CANTOS.map(c => LADOS.filter((b, i) => nomes[i].startsWith("varas") && toca(b, c)).length > 1 ? "quina" : ""); // onde duas cercas de varas se encontram tem um mourão com hera
    const monta_ = (b, nome) => nome === "quina" ? [{ x: b.x, z: b.z, n: "mourao", o: { k: .205, ay: 306, ord: 6, sa: .24, vira: b.x > b.z } }] : monta(b, nome), troca = (lista, b, i, novo) => { const v = lista[i]; if (v && v.nome === novo) return; const espera = p => ja ? -9 : .5 + Math.hypot(p.x - ox, p.z - oz) / 760;
      const some = (v ? v.pecas : []).map(p => ({ ...p, sai: t + (p.tarde ? .35 + p.tarde : espera(p)) })), nasce = monta_(b, novo).map(p => ({ ...p, vem: t + espera(p) + (v && v.pecas.length ? .16 : 0) + (p.tarde ? .25 : 0) }));
      lista[i] = { nome: novo, pecas: nasce, some }; };
    LADOS.forEach((b, i) => troca(bordas, b, i, nomes[i])); CANTOS.forEach((c, i) => troca(cantos, c, i, quinas[i]));
  }
  function peca_(l, p) {
    let u = p.vem === undefined ? 1 : Math.min(1, (t - p.vem) / .42), dy = 0, sy = 1, k = 1; if (u <= 0) return true;
    if (u < 1) { k = pulo(u); dy = 16 * Math.sin(u * PI) * (1 - u); }
    if (p.sai !== undefined && t > p.sai) { const s = (t - p.sai) / .34; if (s >= 1) return false; if (!p.foi) { p.foi = 1; HORTA.po(p.x, p.z, 3, PALHA, .5, "lasca"); } dy = 34 * Math.sin(Math.min(1, s * 1.15) * PI) * .8; k = 1 - suave(s * 1.2 - .2); sy = 1 + .2 * Math.sin(s * PI); }
    if (p.n !== "folha") { posta(l, p.n, p.x, p.z, { ...p.o, k: p.o.k * k, sy, dy }); return true; }
    const a = ter[p.q], b = a.estado === "aberto" ? (t - a.quando - .12) / 1.05 : 0, bate = a.toca < .9 ? Math.exp(-a.toca * 5) * Math.sin(a.toca * 26) * .09 : 0; // a porteira é uma folha só, girando na dobradiça
    const abre = b <= 0 ? bate + .012 * Math.sin(t * 1.3 + p.x) : 1.3 * suave(Math.min(1, b * 1.25)) - .14 * Math.sin(Math.min(1, Math.max(0, b - .55) / .45) * PI), ang = p.deX ? abre * 1.12 : PI / 2 - abre * 1.12, co = Math.cos(ang), si = Math.sin(ang);
    let sx = co - si; if (Math.abs(sx) < .07) sx = sx < 0 ? -.07 : .07; const K = PORTA * Math.SQRT1_2 / 352;
    posta(l, "porteira_folha", p.x, p.z, { k: K * k, sx, cis: .577 * (1 - co - si), desce: .577, ax: 33 / 422, ay: 266, dy, ord: 4 + 40 * Math.max(0, co + si - 1) + (ang > 1.6 || ang < 0 ? 20 : 0), sa: .24 }); return true;
  }

  // ---------- cada terreno ----------
  function mato(q) { // moitas altas com flor, em volta da placa, e nunca em fila
    const r = [], x0 = LIN[q & 1], z0 = LIN[q >> 1], [cx, cz] = PLACA[q]; let s = 91 + q * 733; const sor = () => (s = s * 16807 % 2147483647) / 2147483647;
    for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) { const x = x0 + 78 + i * 143 + (sor() - .5) * 66, z = z0 + 78 + j * 143 + (sor() - .5) * 62, d = [x - cx, z - cz]; if (Math.hypot(...d) < 74 || (d[0] + d[1] > 0 && Math.abs(d[0] - d[1]) < 120 && d[0] + d[1] < 250)) continue; r.push({ x, z, n: sor() < .55 ? "mato_a" : "mato_b", k: .30 + sor() * .11, vira: sor() < .5, f: sor() * 6, s: varre(q, x, z), giro: sor() < .5 ? 1 : -1 }); }
    return r;
  }
  h.fase = f => {
    const ab = ABERTOS[f]; t = 0; bordas = []; cantos = []; ter = [0, 1, 2, 3].map(q => ({ q, x: MEIO[q & 1], z: MEIO[q >> 1], px: PLACA[q][0], pz: PLACA[q][1], estado: ab.includes(q) ? "aberto" : f && VIZINHO[q].some(v => ab.includes(v)) ? "fechado" : "livre", quando: -99, surge: -99, toca: 9, placa: -99, preco: PRECO_TERRENO[q - 1], mato: [] }));
    if (f === 1) ter[3].estado = "livre"; for (const a of ter) if (a.estado === "fechado") a.mato = mato(a.q);
    campo = f === 1 ? [[640, 700, 0], [760, 640, 1], [930, 720, 0], [700, 880, 2], [880, 880, 0], [1030, 840, 3], [800, 1030, 0], [990, 1030, 1], [650, 1050, 3], [1070, 660, 0]].map(([x, z, i]) => ({ x, z, n: ["florzinhas", "r_margarida", "r_lavanda", "r_calendula"][i], k: i ? .22 : .28 })) : [];
    cercar(0, 0, true);
  };
  /** Comprou: a porteira gira, o mato cai, as cercas do meio pulam fora e o terreno já vem com dois canteiros. */
  h.abrir = a => {
    const b = LADOS.find((b, i) => bordas[i].nome === "varas+porta" && b.depois === a.q) || LADOS.find((b, i) => bordas[i].nome === "varas+porta" && b.antes === a.q), ox = b.x + (b.deX ? b.L / 2 : 0), oz = b.z + (b.deX ? 0 : b.L / 2);
    a.estado = "aberto"; a.quando = t; a.toca = 9; const d = a.q === 1 ? ter[3] : null; if (d && d.estado === "livre") { d.estado = "fechado"; d.surge = t + 2; d.mato = mato(3); d.placa = 1e9; }
    const p = venda(); if (p) p.placa = t + 2.6; cercar(ox, oz); HORTA.po(ox, oz, 12, PALHA, 1.2, "lasca"); VOVO.feliz(); HORTA.ganhar(a.q, 2, 1.5); h.abriu?.(a, b.deX ? [a.x, LIN[1]] : [LIN[1], a.z]);
  };
  h.toque = (x, z) => {
    const a = ter.find(a => a.estado === "fechado" && t > a.surge + .5 && Math.abs(x - a.x) < LADO_ / 2 + 10 && Math.abs(z - a.z) < LADO_ / 2 + 10); if (!a) { if (!h.abertos().some(([X, Z, w, p]) => x > X && x < X + w && z > Z && z < Z + p)) return false; HORTA.po(x, z, 3, FOLHA, .4, "capim1"); return true; } // na grama da própria horta: só mexe o capim, a câmera fica
    const v = venda();
    if (a !== v) { a.toca = 0; v.toca = 0; return true; } if (t > v.placa + .3) h.abrir(a); return true;
  };
  const MARCO = [["moeda", -72, 177, .29, 36], ["preco", 32, 190, .47, 30]], roda = (x, y, a) => [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)];
  h.desenhar = (l, dt) => {
    t += dt; const corte = chaoVivo.corte.value, alto = chaoVivo.mato.value, v = venda();
    for (const a of ter) {
      a.toca += dt; const c = a.estado === "aberto" ? Math.min(1, Math.max(0, (t - a.quando - .55) / CORTA)) : 0, s = a.estado === "livre" ? 0 : suave((t - a.surge) / 1.1), e = "xyzw"[a.q]; corte[e] = a.quando < -9 && a.estado === "aberto" ? 1 : c; alto[e] = s;
      if (a.mato.length && c < 1) for (const m of a.mato) {
        const w = Math.hypot(m.x - a.x, m.z - a.z), n = pulo(Math.min(1, Math.max(0, (t - a.surge - w / 900) * 1.7))); if (n <= 0) continue; if (m.cai === undefined && c > 0 && c * 1.05 - .02 > m.s) { m.cai = t; HORTA.po(m.x, m.z, 9, FOLHA, 1.1, "capim" + (1 + m.k * 100 % 2 | 0)); }
        const q = m.cai === undefined ? 0 : (t - m.cai) / .4; if (q >= 1) continue; const toca = a.toca < .9 ? Math.exp(-a.toca * 4) * Math.sin(a.toca * 20 - w * .01) * .10 : 0;
        posta(l, m.n, m.x, m.z, { k: m.k * n, vira: m.vira, vento: 1, treme: .6, sa: .24, ay: m.n === "mato_a" ? 208 : 194, sy: 1 - .85 * q, a: 1 - q * q, dy: 30 * Math.sin(q * PI), giro: toca + m.giro * q * .9, f: m.f * 0 });
      }
      if (a === v || a.estado === "aberto" && t - a.quando < .5) { // só o próximo tem a placa de venda
        const some = a.estado === "aberto" ? (t - a.quando) / .4 : 0, n = pulo(Math.min(1, Math.max(0, (t - a.placa) * 2))) * (1 - suave(some)); if (n <= 0) continue;
        const vez = (t + 1.5) % 5.5, salta = vez < .5 ? Math.sin(vez * 2 * PI) : 0, toca = a.toca < 1 ? Math.exp(-a.toca * 5) * Math.sin(a.toca * 20) : 0, g = .014 * Math.sin(t * 1.5 + a.q) * (.6 + VENTO.em(a.px, a.pz)) + .10 * toca, dy = 7 * Math.max(0, salta) + 40 * some, k = .37 * n, sy = 1 + .05 * salta + .1 * toca;
        posta(l, "placa_terreno", a.px, a.pz, { k, ay: 306, dy, giro: g, sy, ord: 30 }); for (const [nome, X, Y, kk, ay] of MARCO) { const [dx, y] = roda(X * k, Y * k * sy, g); l.pe(nome === "preco" ? "p" + a.preco : nome, a.px, a.pz, { k: kk * n, ay, dx, dy: y + dy, giro: g + .10, ord: 31 }); }
      }
    }
    for (const f of campo) { const n = 1 - suave((t - ter[3].surge + .3) * 2) * (ter[3].estado === "livre" ? 0 : 1); if (n > 0) posta(l, f.n, f.x, f.z, { k: f.k * n, vento: .8, sa: .22 }); }
    for (const b of [...bordas, ...cantos]) { b.some = b.some.filter(p => peca_(l, p)); for (const p of b.pecas) peca_(l, p); }
  };
  return h;
})();
