// Os animais, do outro lado do rio: galinheiro, curral e, depois, as ovelhas. Construção é desenho parado; bicho, rabo, ovo e água se mexem aqui.
const PINOS = SITIO.pinos;

// ---------- o que cresce em cada fase ----------
const CURRAL = { galinhas: [-240, -1700], vacas: [-980, -1700], ovelhas: [-1690, -1700] };
const COCHO = [CURRAL.galinhas[0] + 168, CURRAL.galinhas[1] + 128]; // ninguém pisa dentro do milho
const fundoDe = f => f > 1 ? 130 : 0; // ao crescer, o cercado só estica para trás
function galinheiro(g, fundo) {
  const o = new Obra(), z0 = -190 - fundo, cz = z0 + 100; roda(o, -230, z0, 230, 180, COR.br, 0);
  desenho(o, "galinheiro", 0, cz, { k: .7, ax: .53, ay: 372, sa: .28 }); desenho(o, "cocho", 168, 128, { k: .46, ay: 108, sa: .24 }); desenho(o, "cesto_ovos", -196, 128, { k: .42, ay: 92, sa: .26 }); desenho(o, "sacos", -190, z0 + 46, { k: .46, ay: 112, sa: .26 });
  moita(o, 196, z0 + 34, .5, COR.am); g.add(o.malha());
}
peca(...CURRAL.galinhas, 1, 1, g => galinheiro(g, 0)); peca(...CURRAL.galinhas, 2, 2, g => galinheiro(g, 130));
function curral(g, fundo) {
  const o = new Obra(), z0 = -190 - fundo, cz = z0 + 100; roda(o, -290, z0, 290, 180, COR.mad, 0);
  desenho(o, "estabulo", -78, cz, { k: .74, ax: .5, ay: 402, sa: .28 }); desenho(o, "fardos", 196, cz - 28, { k: .52, ay: 138, sa: .28 }); desenho(o, "fardo", 240, cz + 44, { k: .46, ay: 84, sa: .26 });
  desenho(o, "bebedouro_bicho", 226, 122, { k: .56, ay: 112, sa: .24 }); desenho(o, "sal", 262, 34, { k: .42, ay: 138, sa: .26 }); desenho(o, "latao", -256, cz + 82, { k: .42, ay: 106, sa: .28 }); desenho(o, "latao", -236, cz + 104, { k: .36, ay: 106, sa: .28 }); g.add(o.malha());
}
peca(...CURRAL.vacas, 1, 1, g => curral(g, 0)); peca(...CURRAL.vacas, 2, 2, g => curral(g, 130));
peca(...CURRAL.ovelhas, 2, 2, g => {
  const o = new Obra(); roda(o, -170, -240, 170, 180, COR.br, 0); desenho(o, "estabulo", -34, -160, { k: .5, ax: .5, ay: 402, sa: .28, cor: [.96, .99, 1.07] });
  desenho(o, "cocho", 112, -92, { k: .44, ay: 108, sa: .24 }); desenho(o, "fardo", 124, 142, { k: .42, ay: 84, sa: .26 }); g.add(o.malha());
});

// ---------- carinho: o que sobe de quem ficou feliz ----------
const CARINHO = (() => {
  const vivos = []; return {
    solta(x, z, y, n = 3) { for (let i = 0; i < n && vivos.length < 40; i++) vivos.push({ x, z, y, t: -i * .16, f: Math.random() * 9, d: (i - (n - 1) / 2) * 18 }); },
    desenhar(l, dt) {
      for (let i = vivos.length; i--;) { const c = vivos[i]; c.t += dt; if (c.t < 0) continue; const u = c.t / 1.5; if (u > 1) { vivos.splice(i, 1); continue; }
        l.pe("coracao", c.x, c.z, { k: .3 * pulo(Math.min(1, u * 4)), ay: 37, dx: c.d * (.4 + u) + Math.sin(c.t * 5 + c.f) * 4, dy: c.y + 58 * suave(u), giro: .2 * Math.sin(c.t * 4 + c.f), a: Math.min(1, (1 - u) * 3), ord: 400 }); }
    }
  };
})();

// ---------- jeito de andar que serve para todos ----------
/** Vai até (px, pz). Todos olham para a esquerda no desenho; `lado` vira aos poucos, como uma folha de papel. */
function caminha(b, dt, vel) {
  const dx = b.px - b.x, dz = b.pz - b.z, d = Math.hypot(dx, dz); b.vel += (Math.min(vel, d * 3 + 6) - b.vel) * (1 - Math.exp(-dt * 6)); const p = Math.min(d, b.vel * dt); if (d < 3) return true;
  b.x += dx / d * p; b.z += dz / d * p; b.passo += p; olhaPara(b, b.x + dx, b.z + dz); return false;
}
function olhaPara(b, x, z) { const u = x - b.x - z + b.z; if (Math.abs(u) > 12) b.quer = u > 0 ? -1 : 1; }
function vira(b, dt) { b.lado += Math.sign(b.quer - b.lado) * Math.min(Math.abs(b.quer - b.lado), dt * 9); return Math.abs(b.lado) < .18 ? .18 * (b.quer || 1) : b.lado; }
const longeNaTela = (x, z) => Math.hypot(x - z, (x + z) * .9) * .707; // o que conta é não ficar um na frente do outro
/** Um lugar do cercado longe de onde os outros estão ou vão. */
function lugarLivre(b, turma, [x0, z0, x1, z1], folga) {
  let m = null, bom = -1e9; for (let i = 0; i < 14; i++) { const x = x0 + Math.random() * (x1 - x0), z = z0 + Math.random() * (z1 - z0); let perto = 1e9; for (const o of turma) if (o !== b) perto = Math.min(perto, longeNaTela(o.px - x, o.pz - z), longeNaTela(o.x - x, o.z - z)); const n = Math.min(perto, folga) - (Math.hypot(x - COCHO[0], z - COCHO[1]) < 78 ? 200 : 0) - Math.hypot(x - b.x, z - b.z) * .12; if (n > bom) { bom = n; m = [x, z]; } }
  [b.px, b.pz] = m;
}
const novo = (x, z, e = {}) => ({ x, z, px: x, pz: z, vel: 0, passo: 0, lado: 1, quer: Math.random() < .5 ? 1 : -1, faz: "olha", ate: 1 + Math.random() * 3, t0: -9, festa: -9, f: Math.random() * 9, ...e });
const mudou = (b, t, faz, seg) => { b.faz = faz; b.t0 = t; b.ate = t + seg; };

/** Corpo e rabo: o rabo gira no pino dele, que fica a (gx, gy) pixels do ponto onde o bicho pisa. */
function comRabo(l, n, chave, b, lado, k, gx, gy, abana, { sy = 1, dy = 0, solto = n + "_solto" } = {}) {
  const p = PINOS[chave], q = SITIO.q[n], r = SITIO.q[solto];
  posta(l, n, b.x, b.z, { k, sx: lado, sy, dy, ax: (p[0] - gx) / q[2], ay: p[1] + gy }); l.pe(solto, b.x, b.z, { k, sx: lado, ax: p[2] / r[2], ay: p[3], dx: gx * k * lado, dy: gy * k * sy + dy, giro: abana * Math.sign(lado), ord: .4 });
}

// ---------- a galinha, com as mesmas peças do galinheiro do jogo ----------
const GAL = { S: .44, quadril: [-2, 30], pescoco: [-26, 60], asa: [-9, 49] };
function galinhaViva(l, b, lado, { bica = 0, bate = 0, dy = 0, feliz = false }) {
  const S = GAL.S, k = S * 2 / 3, c = "g_" + b.cor + "_", s = Math.sign(lado), gira = ([x, y], a) => { const [qx, qy] = GAL.quadril, X = x - qx, Y = y - qy, co = Math.cos(a), si = Math.sin(a); return [qx + X * co - Y * si, qy + X * si + Y * co]; };
  const parte = (n, em, de, a, ord) => { const q = SITIO.q[c + n]; if (q) l.pe(c + n, b.x, b.z, { k, sx: lado, ax: (em[0] - de[0]) * 1.5 / q[2], ay: (de[1] - em[1]) * 1.5, dx: 0, dy: 0, giro: 0, ord, ...a }); };
  const poe = ([x, y], a, extra = 0) => ({ dx: x * S * lado, dy: y * S + dy + extra, giro: a * s }), anda = b.vel > 6 ? Math.sin(b.passo / 5.2) : 0, sobe = b.vel > 6 ? Math.abs(Math.cos(b.passo / 5.2)) * 1.6 : 0, corpo = .42 * bica + .05 * anda * .5;
  l.bola(b.x + 2, 2, b.z, 21, ESCURO, .26 - Math.min(.14, dy * .004), { sy: .46, ord: -3 });
  for (const [em, a, o] of [[[-29, 33.5], -anda, -.3], [[-8, 33], anda, .1]]) parte("leg", [em[0] + 14, em[1] - 3], em, poe([em[0] + 14, em[1] - 3], a * .55 + (dy > 4 ? .5 : 0)), o);
  parte("body", GAL.quadril, [-43.2, 91], poe(GAL.quadril, corpo, sobe), 0); const pe = gira(GAL.pescoco, corpo);
  parte(feliz ? "head_happy" : "head", GAL.pescoco, [-51.5, 110.9], poe([pe[0] - 7 * bica - (b.vel > 6 ? 3 * Math.sin(b.passo / 2.6) : 0), pe[1] - 9 * bica], .62 * bica, sobe), .2);
  parte("wing", GAL.asa, [-14.4, 60], poe(gira(GAL.asa, corpo), corpo - bate, sobe), .3);
}

const ANIMAIS = (() => {
  let galinhas = [], pintinhos = [], vacas = [], ovelhas = [], bezerro = null, ninhos = [], milho = [], penas = [], de = -1, chama = null, agora = 0;
  const CORES_G = ["white", "brown", "black"]; let areaG, areaV, areaO;
  function povoar(f) {
    const [gx, gz] = CURRAL.galinhas, [vx, vz] = CURRAL.vacas, [ox, oz] = CURRAL.ovelhas, F = fundoDe(f); areaG = [gx - 190, gz + 62 - F, gx + 190, gz + 160]; areaV = [vx - 192, vz + 34 - F, vx + 152, vz + 142]; areaO = [ox - 128, oz - 40, ox + 118, oz + 150];
    const poe = (turma, n, area, folga, cria) => { while (turma.length < n) { const b = cria(turma.length); b.x = b.px = (area[0] + area[2]) / 2; b.z = b.pz = (area[1] + area[3]) / 2; lugarLivre(b, turma, area, folga); b.x = b.px; b.z = b.pz; turma.push(b); } turma.length = n; };
    poe(galinhas, f < 1 ? 0 : f < 2 ? 5 : 9, areaG, 90, i => novo(0, 0, { cor: CORES_G[(i * 2 + 1) % 3] })); poe(vacas, f < 1 ? 0 : f < 2 ? 3 : 5, areaV, 170, i => novo(0, 0, { cor: i % 2 ? "p" : "" })); poe(ovelhas, f < 2 ? 0 : 3, areaO, 130, () => novo(0, 0));
    pintinhos = galinhas.length ? [0, 1, 2].map(i => novo(galinhas[0].x + 20, galinhas[0].z + i * 14, { i })) : []; bezerro = vacas.length ? novo(vacas[0].x + 60, vacas[0].z + 30) : null; if (bezerro) bezerro.mae = vacas[0];
    const cz = gz - 90 - F; ninhos = f < 1 ? [] : [[gx + 176, cz + 22, 0], [gx + 186, cz + 88, 1], ...(f > 1 ? [[gx - 172, cz + 56, 1], [gx - 184, cz + 118, 1]] : [])].map(([x, z, ovo], i) => ({ x, z, choca: !ovo, ovos: ovo ? [{ t: -9, c: i % 2 ? "egg_white" : "egg_brown" }] : [], ate: agora + 4 + i * 5, sai: null }));
    milho = []; chama = null; de = f;
  }

  // ---------- galinhas ----------
  function galinha(l, b, t, dt, eu) {
    const perto = Math.hypot(b.x - eu.x, b.z - eu.z); let bica = 0, bate = 0, dy = 0;
    if (chama && t < chama.ate && b.faz !== "come" && b.faz !== "corre") { const a = galinhas.indexOf(b) / galinhas.length * 2 * PI + .5, r = 50 + galinhas.length * 3; b.px = chama.x + Math.cos(a) * r; b.pz = chama.z + Math.sin(a) * r; mudou(b, t, "corre", 9); }
    else if (perto < 74 && b.faz !== "foge") { lugarLivre(b, [...galinhas, { x: eu.x, z: eu.z, px: eu.x, pz: eu.z }], areaG, 220); mudou(b, t, "foge", 6); for (let i = 0; i < 2; i++) penas.push({ x: b.x, z: b.z, y: 26, t: 0, f: Math.random() * 9, c: b.cor }); }
    if (b.faz === "anda") { if (caminha(b, dt, 40)) mudou(b, t, Math.random() < .75 ? "cisca" : "olha", 2 + Math.random() * 3.5); }
    else if (b.faz === "corre") { bate = .3 + .3 * Math.sin(t * 30 + b.f); if (caminha(b, dt, 120)) { mudou(b, t, "come", 3 + Math.random() * 1.4); olhaPara(b, chama ? chama.x : b.x, chama ? chama.z : b.z); } }
    else if (b.faz === "foge") { bate = .7 + .6 * Math.sin(t * 34 + b.f); dy = Math.abs(Math.sin((t - b.t0) * 9)) * 13; if (caminha(b, dt, 135)) mudou(b, t, "olha", 1.4); }
    else {
      b.vel = 0; const q = t - b.t0 + b.f; if (b.faz === "cisca" || b.faz === "come") { const c = q * (b.faz === "come" ? 2.6 : 1.5) % 1; bica = c < .5 ? Math.pow(Math.sin(c * 2 * PI), .7) : 0; if (b.faz === "cisca" && q % 5 > 3.6) bica = 0; }
      else if (q % 4 < .5) bate = .9 * Math.abs(Math.sin(q * 20)); // espreguiça a asa
      if (t > b.ate) { lugarLivre(b, galinhas, areaG, 90); mudou(b, t, "anda", 20); }
    }
    const h = t - b.festa; if (h < .7) { dy += Math.sin(h / .7 * PI) * 24; bate = .8 + .7 * Math.sin(t * 36); }
    galinhaViva(l, b, vira(b, dt), { bica, bate, dy, feliz: h < 2 || b.faz === "come" });
  }
  function filhote(l, b, t, dt) { // cada pintinho tem o lugar dele atrás da mãe e chega sempre um pouco atrasado
    const m = galinhas[0], s = Math.sign(m.lado); b.px = m.x + s * (24 + b.i * 15) + Math.sin(t * .7 + b.i * 2) * 7; b.pz = m.z - s * (18 + b.i * 13) + Math.cos(t * .6 + b.i) * 7; const longe = Math.hypot(b.px - b.x, b.pz - b.z), quieto = longe < 9;
    if (b.anda) { if (caminha(b, dt, 34 + longe * 1.6)) b.anda = false; } else { b.vel = 0; if (longe > 24) b.anda = true; }
    const h = b.anda ? Math.abs(Math.sin(b.passo / 5)) * 5 : 0, c = !b.anda && (t * 1.1 + b.i * .7) % 2.4 < 1.1 && (t * 4.4 + b.i) % 1 < .5; b.x = Math.max(areaG[0] - 14, Math.min(areaG[2] + 14, b.x)); b.z = Math.max(areaG[1] - 14, Math.min(areaG[3] + 6, b.z));
    posta(l, c ? "pintinho1" : "pintinho0", b.x, b.z, { k: .25, sx: vira(b, dt), dy: h, sy: 1 + .04 * Math.sin(t * 5 + b.i), sa: .22 }); return quieto;
  }
  function ninho(l, n, t) {
    const k = .37; posta(l, "nest", n.x, n.z, { k, ay: 84, sa: .24 });
    if (n.choca) { posta(l, "choca", n.x, n.z, { k: .42, ay: 112, sy: 1 + .02 * Math.sin(t * 2.1), sx: 1 - .008 * Math.sin(t * 2.1), giro: .015 * Math.sin(t * 1.1), sa: 0, ord: 1 }); return; }
    if (t > n.ate) { if (n.ovos.length < 3) n.ovos.push({ t, c: Math.random() < .5 ? "egg_white" : "egg_brown" }); n.ate = t + 9 + Math.random() * 8; }
    n.ovos.forEach((o, i) => { const u = Math.min(1, (t - o.t) / .5); l.pe(o.c, n.x, n.z, { k: .4 * pulo(u), ay: 44, dx: [-10, 10, 0][i], dy: 7 + [0, 1, 6][i], giro: [.24, -.2, .04][i] + .1 * Math.sin((t - o.t) * 16) * Math.exp(-(t - o.t) * 2), ord: 1 + i * .1 }); if (u < 1 || t - o.t < 1.2) l.bola(n.x, 16, n.z, 30, [1, .9, .55], .5 * (1.2 - Math.min(1.2, t - o.t)), { luz: 1, ord: 2 }); });
    l.pe("nest_front", n.x, n.z, { k, ay: 84, ord: 3 });
  }

  // ---------- vacas, bezerro e ovelhas ----------
  function vaca(l, b, t, dt, eu) {
    const d = Math.hypot(b.x - eu.x, b.z - eu.z), k = .57, deitada = b.faz === "deita" || b.faz === "dorme"; let n = "vaca0", sy = 1 + .009 * Math.sin(t * 1.8 + b.f), dy = 0;
    if (d < 175 && !deitada && b.faz !== "gosta") mudou(b, t, "gosta", 2.5 + Math.random() * 2); if (b.faz === "dorme" && d < 175) mudou(b, t, "deita", 5);
    if (b.faz === "anda") { if (caminha(b, dt, 27)) mudou(b, t, ["pasta", "pasta", "mastiga", "olha", "deita"][Math.random() * 5 | 0], 4 + Math.random() * 6); else { const c = Math.floor(b.passo / 13) % 4; n = ["vaca1", "vaca0", "vaca2", "vaca0"][c]; dy = c % 2 ? 1.6 : 0; } }
    else {
      b.vel = 0; if (b.faz === "gosta") { olhaPara(b, eu.x, eu.z); n = "vaca4"; sy += .014 * Math.sin(t * 9); } if (b.faz === "mastiga") { n = "vaca4"; sy += .012 * Math.sin(t * 8.4); } if (b.faz === "pasta") { n = "vaca3"; sy += .016 * Math.sin(t * 5.5 + b.f); }
      if (t > b.ate) { if (b.faz === "deita") mudou(b, t, "dorme", 10 + Math.random() * 8); else { lugarLivre(b, bezerro ? [...vacas, bezerro] : vacas, areaV, 170); mudou(b, t, "anda", 30); } }
    }
    const e = t - b.t0; sy += .07 * Math.sin(e * 14) * Math.exp(-e * 5); const h = t - b.festa; if (h < .55) { dy += Math.sin(h / .55 * PI) * 14; n = "vaca4"; }
    const lado = vira(b, dt), abana = .16 * Math.sin(t * 1.5 + b.f) + (b.faz === "gosta" ? .3 * Math.sin(t * 7) : (t + b.f * 3) % 5 < .9 ? .55 * Math.sin((t + b.f * 3) % 5 / .9 * 2 * PI) : 0);
    if (deitada && h > .55) { posta(l, b.cor + (b.faz === "dorme" ? "vaca_dorme" : "vaca_deita"), b.x, b.z, { k, sx: lado, sy: sy + (b.faz === "dorme" ? .014 * Math.sin(t * 1.3 + b.f) : 0), ax: .48, ay: b.faz === "dorme" ? 128 : 124 }); return; }
    comRabo(l, b.cor + n, n, b, lado, k, 97, 110, abana, { sy, dy });
  }
  function bebe(l, b, t, dt, eu) {
    const m = b.mae, longe = Math.hypot(m.x - b.x, m.z - b.z); if (b.faz === "anda") { if (caminha(b, dt, longe > 190 ? 74 : 40)) mudou(b, t, "olha", 1.5 + Math.random() * 3); }
    else { b.vel = 0; if (Math.hypot(b.x - eu.x, b.z - eu.z) < 190) olhaPara(b, eu.x, eu.z); if (t > b.ate) { const a = Math.random() * 2 * PI, r = 78 + Math.random() * 30; b.px = Math.max(areaV[0], Math.min(areaV[2], m.x + Math.cos(a) * r)); b.pz = Math.max(areaV[1], Math.min(areaV[3], m.z + Math.sin(a) * r * .7)); mudou(b, t, "anda", 20); } }
    const h = t - b.festa, dy = b.faz === "anda" ? Math.abs(Math.sin(b.passo / 11)) * 8 : h < .6 ? Math.sin(h / .6 * PI) * 22 : 0; posta(l, "bezerro", b.x, b.z, { k: .5, ay: 140, sx: vira(b, dt), dy, sy: 1 + .014 * Math.sin(t * 2.6) - (b.faz === "anda" ? .05 * Math.cos(b.passo / 5.5) : 0), giro: b.faz === "anda" ? .04 * Math.sin(b.passo / 11) : 0 });
  }
  function ovelha(l, b, t, dt, eu) {
    let n = "ovelha0", dy = 0, fofo = .012 * Math.sin(t * 2 + b.f); if (b.faz === "anda") { if (caminha(b, dt, 34)) mudou(b, t, Math.random() < .7 ? "pasta" : "olha", 3 + Math.random() * 5); else { const c = Math.sin(b.passo / 9); n = c > 0 ? "ovelha1" : "ovelha0"; dy = Math.abs(c) * 5; fofo += .03 * Math.cos(b.passo / 4.5); } }
    else { b.vel = 0; if (b.faz === "pasta") { n = "ovelha2"; fofo += .016 * Math.sin(t * 6 + b.f); } if (Math.hypot(b.x - eu.x, b.z - eu.z) < 180) { n = "ovelha0"; olhaPara(b, eu.x, eu.z); } if (t > b.ate) { lugarLivre(b, ovelhas, areaO, 130); mudou(b, t, "anda", 20); } }
    const h = t - b.festa; if (h < .6) dy += Math.sin(h / .6 * PI) * 20; const e = t - b.t0; fofo += .06 * Math.sin(e * 15) * Math.exp(-e * 5); posta(l, n, b.x, b.z, { k: .5, ay: SITIO.q[n][3] - 14, sx: vira(b, dt) * (1 - fofo), sy: 1 + fofo, dy });
  }

  return {
    get turma() { return { galinhas, vacas, ovelhas, bezerro, ninhos }; },
    desenhar(l, t, dt, f, eu) {
      agora = t; if (f !== de) povoar(f); if (f < 1) return; for (const n of ninhos) ninho(l, n, t); for (const b of galinhas) galinha(l, b, t, dt, eu); for (const b of pintinhos) filhote(l, b, t, dt); for (const b of vacas) vaca(l, b, t, dt, eu); if (bezerro) bebe(l, bezerro, t, dt, eu); for (const b of ovelhas) ovelha(l, b, t, dt, eu);
      if (chama && t > chama.ate) chama = null; for (let i = milho.length; i--;) { const m = milho[i]; m.y = Math.max(0, m.y - (m.v += 420 * dt) * dt); if ((m.t -= dt) < 0) { milho.splice(i, 1); continue; } l.pe("grain", m.x, m.z, { k: .4, ay: 11, y: m.y, giro: m.f + m.y * .05, a: Math.min(1, m.t * 2), ord: m.y ? 60 : -40 }); }
      for (let i = penas.length; i--;) { const p = penas[i]; p.t += dt; if (p.t > 2.4) { penas.splice(i, 1); continue; } const u = p.t / 2.4; l.pe("feather", p.x, p.z, { k: .3, ay: 17, y: p.y + 60 * Math.sin(Math.min(1, u * 2.4) * PI / 2) - 78 * u, dx: Math.sin(p.t * 3 + p.f) * 16 + (p.f - 4.5) * 5 * u, giro: Math.sin(p.t * 3 + p.f) * .7, a: Math.min(1, (1 - u) * 3), cor: p.c === "white" ? null : p.c === "brown" ? [.86, .58, .4] : [.44, .43, .5], ord: 80 }); }
      const [bx, bz] = [CURRAL.vacas[0] + 226, CURRAL.vacas[1] + 122]; for (let i = 0; i < 3; i++) { const u = (t * .16 + i / 3) % 1; l.bola(bx - 34 + 68 * u, 24, bz, 9, [.92, 1, 1], .5 * Math.sin(u * PI), { sy: .22, ord: 30, luz: 1 }); } // o brilho da água passeando no bebedouro
    },
    /** Joga um punhado de milho: a roda de comer cabe inteira no cercado, longe do cocho. */
    solta(x, z) {
      const r = 50 + galinhas.length * 3, m = COCHO[0] - 70 - r; chama = { x: Math.max(areaG[0] + r, Math.min(m, x)), z: Math.max(areaG[1] + r - 24, Math.min(areaG[3] - r + 24, z)), ate: agora + 2.4 }; x = chama.x; z = chama.z; for (let i = 0; i < 22; i++) milho.push({ x: x + (Math.random() - .5) * 74, z: z + (Math.random() - .5) * 74, y: 70 + Math.random() * 60, v: 0, t: 3.6 + Math.random() * 2, f: Math.random() * 6 });
    },
    /** Quem estava embaixo do dedo fica feliz; no chão do galinheiro, cai milho e todas vêm correndo. */
    toque(x, z, f) {
      if (f < 1) return false; const [U, V] = naTela(x, 15, z); let m = null, bom = 58; for (const [turma, alto] of [[galinhas, 24], [vacas, 48], [ovelhas, 38], [bezerro ? [bezerro] : [], 36]]) for (const b of turma) { const [u, v] = naTela(b.x, 0, b.z), d = Math.hypot(u - U, v + alto - V) * (alto < 30 ? 1.7 : 1); if (d < bom) { bom = d; m = [b, alto]; } }
      if (m) { m[0].festa = agora; CARINHO.solta(m[0].x, m[0].z, m[1] * 2, 3); if (galinhas.includes(m[0])) penas.push({ x: m[0].x, z: m[0].z, y: 26, t: 0, f: 3, c: m[0].cor }); return true; }
      for (const n of ninhos) { const [u, v] = naTela(n.x, 12, n.z); if (Math.hypot(u - U, v - V) < 34) { if (n.choca) CARINHO.solta(n.x, n.z, 56, 2); else { CARINHO.solta(n.x, n.z, 30, n.ovos.length); n.ovos = []; n.ate = agora + 3; } return true; } }
      if (x > areaG[0] - 20 && x < areaG[2] + 20 && z > areaG[1] - 10 && z < areaG[3] + 14) { this.solta(x, z); return true; }
      return false;
    }
  };
})();
