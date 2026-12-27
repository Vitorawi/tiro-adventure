// A fonte de pertinho. É a primeira prévia (fonte_perto.js + arte_perto.js), inteira e sem mudança:
// a câmera da praça chega até a fonte ficar do mesmo tamanho e no mesmo lugar da outra cena, e uma
// lufada dourada de pétalas passa enquanto uma vira a outra. Só a cena que aparece gasta aparelho.
class Mergulho {
  // casa: { vista, centro(), noite(v), chegou(), saiu(vistaDeAntes) }
  constructor(casa, quieto) {
    this.casa = casa; this.quieto = quieto; this.etapa = "fora"; this.t = 0; this.pede = {};
    for (const n of ["perto", "perto-cena", "perto-dica", "veu", "voltar"]) this[n.replace("perto-", "")] = document.getElementById(n);
    for (let i = 0; i < 34; i++) { // a lufada: anda por conta do navegador, então não engasga enquanto a cena é montada
      const p = document.createElement("i"), longe = Math.random(); p.style.cssText = `--y:${(Math.random() * 105 - 8).toFixed(1)}vh;--q:${(16 + Math.random() * 34).toFixed(1)}vh;--t:${(1.5 + longe * 1.3).toFixed(2)}s;--d:${(-Math.random() * 2.6).toFixed(2)}s;--e:${(1.75 - longe * 1.25).toFixed(2)};--g:${Math.round(Math.random() * 360)}deg;${longe < .16 ? "filter:blur(2px);" : ""}`; this.veu.append(p);
    }
    this.voltar.addEventListener("click", () => this.sair()); addEventListener("keydown", e => { if (e.key === "Escape") this.sair(); });
  }
  // o desenho desce em segundo plano, com a praça já aberta
  script(nome) { return this.pede[nome] ??= new Promise((ok, erro) => { const c = document.createElement("script"); c.src = nome; c.onload = ok; c.onerror = () => { delete this.pede[nome]; c.remove(); erro(new Error(nome)); }; document.body.append(c); }); }
  adiantar() { this.script("arte_perto.js").catch(() => {}); }
  async montar() {
    await this.script("arte_perto.js"); await this.script("fonte_perto.js"); const ate = performance.now() + 15000;
    while (!window.FONTINHA?.pronta) { if (performance.now() > ate) throw new Error("demorou"); await new Promise(ok => setTimeout(ok, 40)); }
  }
  // onde a câmera da praça põe a fonte no mesmo lugar da outra cena; f aproxima as duas juntas
  foco(f = 1) {
    const u = innerHeight / 844, X = innerWidth / 2, Y = Mergulho.Y * u, z = Mergulho.Z * u * f; this.cena.style.transformOrigin = `50% ${Y}px`; this.cena.style.transform = f === 1 ? "" : `scale(${f})`;
    return { x: (innerWidth / 2 - X) / z, y: (Y - this.casa.centro()) / z, z };
  }
  get fora() { return this.etapa === "fora"; }
  get tampada() { return this.etapa === "dentro"; } // a praça não aparece: não precisa desenhar
  ir(e) { this.etapa = e; this.t = 0; document.body.dataset.fonte = e; }
  entrar() { if (!this.fora) return; this.antes = { ...this.casa.vista }; this.voltar.blur(); this.ir("indo"); }
  sair() { if (this.etapa === "dentro") { this.de = FONTINHA.camera(); this.ir("juntando"); } }
  // a câmera desliza de uma vista a outra sem o fundo dar tranco
  deslizar(de, para, u) {
    const e = u * u * u * (u * (u * 6 - 15) + 10), v = this.casa.vista, z = de.z * Math.pow(para.z / de.z, e), d = 1 / para.z - 1 / de.z, g = Math.abs(d) < 1e-4 ? e : (1 / z - 1 / de.z) / d;
    v.z = z; v.x = de.x + (para.x - de.x) * g; v.y = de.y + (para.y - de.y) * g;
  }
  passo(dt) {
    if (this.fora) return; const t = this.t += dt, q = this.quieto, u = d => Math.min(1, t / (q ? .01 : d)), fim = d => t >= (q ? .02 : d), mole = x => x * x * (3 - 2 * x), F = q ? 0 : .07, e = this.etapa;
    this.veu.classList.toggle("cheio", e === "indo" && t > .7 || e === "montando" || e === "abrindo" && t < .12 || e === "juntando" || e === "fechando" && t < .2);
    if (this.etapa === "indo") { this.deslizar(this.antes, this.foco(), u(1.45)); if (fim(1.45)) { this.ir("montando"); (window.FONTINHA?.pronta ? Promise.resolve() : this.montar()).then(() => { FONTINHA.noite(this.casa.noite()); FONTINHA.camera(FONTINHA.fonte().meio); FONTINHA.avancar(1 / 30); FONTINHA.continuar(); this.ir("abrindo"); }, () => { this.ir("voltando"); }); } }
    else if (this.etapa === "montando") Object.assign(this.casa.vista, this.foco());
    else if (this.etapa === "abrindo") { const k = u(1.1); Object.assign(this.casa.vista, this.foco(1 + F * mole(k))); this.cena.style.opacity = mole(Math.min(1, k * 1.25)); if (fim(1.1)) { this.ir("dentro"); this.casa.chegou(); } }
    else if (this.etapa === "dentro") { if (t < 1.5) this.foco(1 + F * (1 - mole(u(1.4)))); }
    else if (this.etapa === "juntando") { const k = mole(u(.55)); FONTINHA.camera(this.de + (FONTINHA.fonte().meio - this.de) * k); this.foco(1 + F * k); if (fim(.55)) { this.casa.noite(FONTINHA.noite()); this.ir("fechando"); } }
    else if (this.etapa === "fechando") { const k = u(1); Object.assign(this.casa.vista, this.foco(1 + F * (1 - mole(k)))); this.cena.style.opacity = 1 - mole(k); if (fim(1)) { FONTINHA.parar(); this.ir("voltando"); } }
    else if (this.etapa === "voltando") { this.deslizar(this.foco(), this.antes, u(1.5)); if (fim(1.5)) { this.ir("fora"); this.casa.saiu(this.antes); } }
  }
}
// a fonte na outra cena: 250 de largura no chão 511, numa tela de 844; aqui ela tem 222 de borda a borda
Mergulho.Y = 511; Mergulho.Z = 1.125;
