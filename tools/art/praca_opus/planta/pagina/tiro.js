// O Tiro bebê, quadro a quadro (os mesmos desenhos da Casa), andando sozinho pela praça.
const FOLHA_TIRO = new T.Texture(); FOLHA_TIRO.colorSpace = T.SRGBColorSpace; FOLHA_TIRO.generateMipmaps = true; FOLHA_TIRO.minFilter = T.LinearMipmapLinearFilter; FOLHA_TIRO.anisotropy = 4;
{ const im = new Image(); im.src = TIRO.img; ESPERA.push(im.decode().then(() => { FOLHA_TIRO.image = im; FOLHA_TIRO.needsUpdate = true; })); }

// ---------- por onde dá para andar: uma grade; as pedras custam menos que a grama ----------
const PASSEIO = (() => {
  const C = 20, X0 = -1510, Z0 = -690, N = 120, M = 80, custo = new Float32Array(N * M), segs = [];
  for (const t of TRECHOS.slice(0, 2)) for (let i = 1; i < t.length; i++) segs.push([NOS[t[i - 1]], NOS[t[i]]]);
  // o caminho até a trilha, a estradinha debaixo do portal e o cantinho do toco
  const mato = []; for (const l of [["a5", "c1", "t1", "t2", "trilha"].map(k => NOS[k]), ESTRADA.slice(0, 4), [NOS.trilha, [-1010, -330]], [NOS.trilha, [-930, -440]]]) for (let i = 1; i < l.length; i++) mato.push([l[i - 1], l[i]]);
  const bola = [[0, 0, 158], [ONDE_IPE.x, ONDE_IPE.z, 46], [TIGELA.x, TIGELA.z, 30], ...POSTES.map(p => [p[0], p[1], 24]), ...PORTAO.x.map(x => [x, PORTAO.z, 40]), ...ARVORES.map(a => [a[0], a[1], a[3] * .13]), ...MOITAS.filter(m => /moita|roseira|buxo/.test(m[2])).map(m => [m[0], m[1], m[3] * .36]), [446, 893, 34], [714, 893, 34], ...Trilha.troncos.map(t => [...t, 34]), [TOCO.x, TOCO.z, 44], [-944, -508, 20]];
  const caixa = [[-400, 850, 470, 895], [690, 850, 880, 895]];
  for (const [x, z, ao, n, w] of CANTEIROS) { const a = w * .36 * (ao === "x" ? 1.4 : .75), b = w * .36 * (ao === "x" ? .75 : 1.4); caixa.push([x - a, z - b, x + a, z + b]); }
  for (const b of BANCOS) { const a = b.ao === "x" ? 72 : 36, c = b.ao === "x" ? 36 : 72; caixa.push([b.x - a, b.z - c, b.x + a, b.z + c]); }
  const ate = (l, x, z) => { let m = 1e9; for (const [a, b] of l) { const dx = b[0] - a[0], dz = b[1] - a[1], u = Math.max(0, Math.min(1, ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz))); m = Math.min(m, Math.hypot(x - a[0] - dx * u, z - a[1] - dz * u)); } return m; };
  const naTrilha = (x, z) => ate(mato, x, z), fora = (x, z) => x < -425 || z < -425 || x + z < -640;
  const preso = (x, z) => x > 846 || z > 925 || z > 846 && Math.abs(x - 580) > 78 || fora(x, z) && naTrilha(x, z) > 66 || bola.some(b => Math.hypot(x - b[0], z - b[1]) < b[2]) || caixa.some(c => x > c[0] && x < c[2] && z > c[1] && z < c[3]);
  for (let j = 0; j < M; j++) for (let i = 0; i < N; i++) { const x = X0 + i * C, z = Z0 + j * C; custo[j * N + i] = preso(x, z) ? 0 : Math.hypot(x, z) < 372 || Math.min(ate(segs, x, z), naTrilha(x, z)) < 62 ? 1 : 1.35; }
  const de = (x, z) => [Math.max(0, Math.min(N - 1, Math.round((x - X0) / C))), Math.max(0, Math.min(M - 1, Math.round((z - Z0) / C)))];
  // a casa livre mais perto de um ponto
  const livre = (x, z) => { const [a, b] = de(x, z); let m = null; for (let R = 0; R < 26 && !m; R++) for (let j = b - R; j <= b + R; j++) for (let i = a - R; i <= a + R; i++) if (Math.max(Math.abs(i - a), Math.abs(j - b)) === R && i >= 0 && j >= 0 && i < N && j < M && custo[j * N + i]) { const d = Math.hypot(X0 + i * C - x, Z0 + j * C - z); if (!m || d < m.d) m = { d, n: j * N + i }; } return m ? m.n : 0; };
  const limpo = (a, b) => { const n = Math.ceil(Math.hypot(a.x - b.x, a.z - b.z) / 9); for (let i = 1; i < n; i++) if (preso(a.x + (b.x - a.x) * i / n, a.z + (b.z - a.z) * i / n)) return false; return true; };
  function rota(p, q) {
    const s = livre(p.x, p.z), f = livre(q.x, q.z), fim = preso(q.x, q.z) ? { x: X0 + f % N * C, z: Z0 + Math.floor(f / N) * C } : { x: q.x, z: q.z }; if (limpo(p, fim)) return [fim];
    const g = new Float32Array(N * M).fill(1e9), veio = new Int32Array(N * M).fill(-1), fila = [[0, s]]; g[s] = 0; const fx = f % N, fz = Math.floor(f / N);
    while (fila.length) {
      let k = 0; for (let i = 1; i < fila.length; i++) if (fila[i][0] < fila[k][0]) k = i; const n = fila[k][1]; fila[k] = fila[fila.length - 1]; fila.pop(); if (n === f) break; const x = n % N, z = Math.floor(n / N);
      for (let dz = -1; dz < 2; dz++) for (let dx = -1; dx < 2; dx++) { const a = x + dx, b = z + dz, m = b * N + a; if (!dx && !dz || a < 0 || b < 0 || a >= N || b >= M || !custo[m] || dx && dz && (!custo[z * N + a] || !custo[b * N + x])) continue; const c = g[n] + Math.hypot(dx, dz) * custo[m]; if (c < g[m] - 1e-4) { g[m] = c; veio[m] = n; fila.push([c + Math.hypot(a - fx, b - fz), m]); } }
    }
    const c = []; for (let n = f; n >= 0 && n !== s; n = veio[n]) c.unshift({ x: X0 + n % N * C, z: Z0 + Math.floor(n / N) * C }); if (c.length) c[c.length - 1] = fim; else return [];
    const r = []; let a = p; for (let i = 0; i < c.length;) { let k = i; for (let j = i; j < Math.min(c.length, i + 14); j++) if (limpo(a, c[j])) k = j; r.push(c[k]); a = c[k]; i = k + 1; } return r;
  }
  return { rota, preso, naTrilha, livre: (x, z) => { const n = livre(x, z); return { x: X0 + n % N * C, z: Z0 + Math.floor(n / N) * C }; } };
})();

class Tirinho {
  constructor(s, X, Y, DIR, x, z) {
    Object.assign(this, { X, Y, D: DIR, x, z, y: 0, ang: 45, quer: 45, fase: 0, vel: 0, caminho: [], depois: null, cena: null, tc: 0, espera: 1.2, relogio: 0, sobe: null, frente: 8, ritmo: 1, lembra: [] });
    const g = this.g = new T.BufferGeometry(); g.setAttribute("position", new T.BufferAttribute(new Float32Array(12), 3).setUsage(T.DynamicDrawUsage)); g.setAttribute("uv", new T.BufferAttribute(new Float32Array(8), 2).setUsage(T.DynamicDrawUsage)); g.setIndex([0, 2, 1, 2, 3, 1]);
    this.m = new T.Mesh(g, new T.MeshBasicMaterial({ map: FOLHA_TIRO, transparent: true, alphaTest: .12, side: T.DoubleSide })); this.m.frustumCulled = false; this.m.renderOrder = 2; s.add(this.m);
    // sombra macia, puxada para o lado oposto ao sol
    const c = document.createElement("canvas"); c.width = c.height = 64; const q = c.getContext("2d"), d = q.createRadialGradient(32, 32, 2, 32, 32, 32); d.addColorStop(0, "rgba(70,34,30,.62)"); d.addColorStop(.55, "rgba(70,34,30,.36)"); d.addColorStop(1, "rgba(70,34,30,0)"); q.fillStyle = d; q.fillRect(0, 0, 64, 64);
    this.sb = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: new T.CanvasTexture(c), transparent: true, depthWrite: false })); this.sb.rotation.x = -Math.PI / 2; this.sb.renderOrder = 1.4; s.add(this.sb);
    this.k = 78 / TIRO.alto; this.giros = Object.fromEntries(TIRO.giro); for (const v of Object.values(TIRO.vistas)) this.giros[v.ang] = v.para;
  }
  cel(q, vira, estica = 1) {
    const { X, Y, k } = this, [W, H] = TIRO.tam, p = this.g.attributes.position, u = this.g.attributes.uv, e = vira ? -1 : 1, D = this.D, f = this.frente, y0 = this.y;
    [[q[4], q[5]], [q[4] + q[2], q[5]], [q[4], q[5] + q[3]], [q[4] + q[2], q[5] + q[3]]].forEach(([a, b], i) => { const sx = a * k * e, sy = -b * k * estica; p.setXYZ(i, this.x + X.x * sx + Y.x * sy + D.x * f, y0 + Y.y * sy + D.y * f, this.z + X.z * sx + Y.z * sy + D.z * f); u.setXY(i, (q[0] + (i % 2 ? q[2] : 0)) / W, 1 - (q[1] + (i > 1 ? q[3] : 0)) / H); });
    p.needsUpdate = u.needsUpdate = true; const l = this.y > 1 ? .75 : 1; this.sb.position.set(this.x + 8, this.chao || 2.5, this.z + 2); this.sb.scale.set(74 * l, 50 * l, 1); this.sb.material.opacity = (this.y > 1 && !this.chao ? .6 : 1) * (this.apaga ?? 1);
  }
  rumo(dx, dz) { return Math.atan2(dx - dz, dx + dz) * 180 / Math.PI; }

  // ---------- ordens ----------
  vai(x, z, depois = null, ritmo = 1) { this.descer(); const c = PASSEIO.rota(this.sobe || this, { x, z }); this.caminho = c; this.depois = depois; this.cena = null; this.bebe = false; if (!this.pulo) this.frente = 8; this.ritmo = ritmo; this.espera = 0; this.deitado = false; }
  faz(nome, seg, ang) { this.cena = nome; this.tc = 0; this.dura = seg; this.solto = false; if (ang !== undefined) this.quer = ang; else this.quer = this.ang < 0 && this.ang > -178 ? -45 : 45; }
  descer() { if (this.banco) { this.pulo = { t: 0, de: { x: this.x, y: this.y, z: this.z }, para: { ...this.banco.sai, y: 0 }, f: 8 }; this.sobe = this.banco.sai; this.banco = null; this.chao = 0; } }
  // banco: chega na frente, pula, senta olhando para a praça
  noBanco(b) {
    const x = b.ao === "x"; if (this.banco && this.banco.b === b) return this.faz("bark", 1.2);
    const sai = { x: b.x + (x ? 0 : 66), z: b.z + (x ? 66 : 0) };
    this.vai(sai.x, sai.z, () => { this.pulo = { t: 0, de: { x: this.x, y: 0, z: this.z }, para: { x: b.x + (x ? 0 : 6), y: 32, z: b.z + (x ? 6 : 0) }, f: 64 }; this.banco = { b, sai }; this.quer = x ? -45 : 45; this.faz("sit", 13, x ? -45 : 45); }, 1.3);
  }
  beber() { this.vai(TIGELA.x - 56, TIGELA.z + 10, () => { this.faz("sniff", 4.2, 45); this.frente = 42; this.bebe = true; }, 1.25); }

  // o que ele resolve fazer quando ninguém chama
  ideia(noite) {
    const v = [["ipê", -318, 8, () => this.faz(noite ? "sleep" : "lie", noite ? 16 : 9, 45)], ["fonte", 118, 128, () => this.faz("wag", 4, -135)], ["borda", 172, 30, () => this.faz("sit", 6, -45)], ["rua", 588, 914, () => this.faz("sit", 6, 45)], ["tigela", TIGELA.x, TIGELA.z, null],
      ["canteiro", 470, 278, () => this.faz("sniff", 3.6, 135)], ["tulipa", 300, 526, () => this.faz("sniff", 3.2, -45)], ["buraco", 640, 260, () => this.faz("dig", 2.6, 45)], ["gramado", 560, 330, () => this.faz("lie", 8, 45)], ["lavanda", 392, 86, () => this.faz("sniff", 3.4, 45)], ["meio", 330, 420, () => this.faz("bark", 1.2, 45)], ["poste", 380, 648, () => this.faz(noite ? "sit" : "wag", noite ? 9 : 3, 45)], ["banco", 0, 0, null],
      ["samambaia", -1240, -455, () => this.faz("sniff", 3.4, -135)], ["toco", -1004, -340, () => this.faz(noite ? "lie" : "sit", noite ? 11 : 6, -45)], ["portal", -1060, -418, () => this.faz("wag", 3, 45)]].filter(o => !this.lembra.includes(o[0]));
    const o = v[Math.floor(sorte() * v.length)]; this.lembra = [...this.lembra, o[0]].slice(-6);
    if (o[0] === "tigela") this.beber(); else if (o[0] === "banco") this.noBanco(BANCOS[sorte() > .5 ? 1 : 0]); else this.vai(o[1], o[2], o[3], .92);
  }

  passo(dt, noite) {
    this.relogio += dt; let q, vira = false; const antes = [this.x, this.z];
    if (this.pulo) {
      const p = this.pulo, u = Math.min(1, (p.t += dt) / .42); this.x = p.de.x + (p.para.x - p.de.x) * u; this.z = p.de.z + (p.para.z - p.de.z) * u; this.y = p.de.y + (p.para.y - p.de.y) * u + Math.sin(u * Math.PI) * 30; if (u > (p.para.y ? .25 : .6)) this.frente = p.f;
      if (u >= 1) { this.pulo = null; this.y = p.para.y; this.chao = p.para.y ? p.para.y + 3 : 0; this.frente = p.f; this.amassa = .16; this.sobe = null; }
      const v = TIRO.vistas.se; this.cel(v.anda[4], this.quer < 0, 1.03); return { x: this.x, z: this.z, anda: true };
    }
    const a = this.caminho[0];
    if (a) {
      const dx = a.x - this.x, dz = a.z - this.z, d = Math.hypot(dx, dz); if (d > 3) this.quer = this.rumo(dx, dz);
      const falta = this.virar(dt), resto = d + this.caminho.slice(1).reduce((n, c, i) => n + Math.hypot(c.x - this.caminho[i].x, c.z - this.caminho[i].z), 0), max = 128 * this.ritmo * (falta > 70 ? .12 : falta > 30 ? .6 : 1) * Math.min(1, .3 + resto / 55);
      this.vel += (max - this.vel) * (1 - Math.exp(-dt * 8)); const p = Math.min(d, this.vel * dt); if (d > 0) { this.x += dx / d * p; this.z += dz / d * p; }
      this.fase += Math.min(2.7, p / dt / 46 || 0) * dt; if (d - p < 2) { this.caminho.shift(); if (!this.caminho.length) { this.vel = 0; this.espera = 1.4 + sorte() * 1.6; const f = this.depois; this.depois = null; f && f(); } }
      [q, vira] = falta > 34 ? this.parado() : this.andando();
    } else if (this.cena) {
      const falta = this.virar(dt); if (falta > 4 && this.tc === 0) [q, vira] = this.parado(); else { vira = this.ang < 0; q = this.encenar(dt); if (!q) { this.cena = null; this.bebe = false; if (!this.banco) this.frente = 8; [q, vira] = this.parado(); this.espera = (this.banco ? 1 : .8) + sorte() * 1.6; } }
    } else {
      this.virar(dt); this.espera -= dt; [q, vira] = this.parado(); if (this.espera <= 0) sorte() < .3 && !this.banco ? this.faz(sorte() < .5 ? "wag" : "blink", 1.6) : this.ideia(noite);
    }
    this.amassa = Math.max(0, (this.amassa || 0) - dt); const respira = this.caminho.length ? 1 : 1 + Math.sin(this.relogio * 2.62) * .01; this.cel(q, vira, respira * (1 - Math.sin(this.amassa / .16 * Math.PI) * .09));
    return { x: this.x, z: this.z, anda: Math.hypot(this.x - antes[0], this.z - antes[1]) > .15 };
  }
  virar(dt) { let d = this.quer - this.ang; d -= Math.round(d / 360) * 360; const p = Math.min(Math.abs(d), 430 * dt); this.ang += Math.sign(d) * p; this.ang -= Math.round(this.ang / 360) * 360; return Math.abs(d) - p; }
  parado() { const a = Math.abs(this.ang), n = Math.round(a / 15) * 15; return [this.giros[n] || this.giros[45], this.ang < 0]; }
  andando() {
    const a = Math.abs(this.ang), v = TIRO.vistas[a < 26 ? "s" : a < 66 ? "se" : a < 112 ? "e" : a < 156 ? "ne" : "n"], vira = this.ang < 0, n = v.anda.length; let f = this.fase - v.fase + (vira ? .5 : 0); f -= Math.floor(f); return [v.anda[Math.floor(f * n) % n], vira];
  }
  encenar(dt) {
    this.tc += dt; const c = TIRO.cenas[this.cena], lie = TIRO.cenas.lie, t0 = this.cena === "sleep" ? lie.entra.length / lie.fpsEntra : 0; let t = this.tc;
    if (t < t0) return lie.entra[Math.floor(t * lie.fpsEntra)]; t -= t0;
    if (c.entra?.length) { const e = c.entra.length / c.fpsEntra; if (t < e) return c.entra[Math.floor(t * c.fpsEntra)]; t -= e; }
    const n = c.q.length, i = Math.floor(t * c.fps); if (c.laco === "once") return i < n ? c.q[i] : null;
    if (t > this.dura) { // sai pelo mesmo caminho por onde entrou
      const e = c.entra || [], j = Math.floor((t - this.dura) * (c.fpsEntra || 12) * 1.3); return j < e.length ? e[e.length - 1 - j] : null; }
    if (c.laco === "pingpong") { const m = i % (2 * n - 2); return c.q[m < n ? m : 2 * n - 2 - m]; } return c.q[c.laco === "loop" ? i % n : n - 1];
  }
}
