{
const $ = id => document.getElementById(id);
const tela = $("cena"), placas = $("placas"), quieto = matchMedia("(prefers-reduced-motion: reduce)").matches;
let r;
try { r = new T.WebGLRenderer({ canvas: tela, antialias: true, preserveDrawingBuffer: !!window.__foto }); } catch (e) { r = null; }

const s = new T.Scene(); s.background = new T.Color("#dcae72");
s.add(new T.HemisphereLight("#ffe7d2", "#c98f80", 1.75));
const sol = new T.DirectionalLight("#ffc27a", 2.5); sol.target.position.set(-290, 0, -265); s.add(sol.target); sol.position.set(-2090, 1380, -660); sol.castShadow = true;
sol.shadow.mapSize.set(4096, 4096); Object.assign(sol.shadow.camera, { left: -1900, right: 1900, top: 1900, bottom: -1900, far: 6000 });
sol.shadow.bias = -.0006; sol.shadow.normalBias = 2; s.add(sol);
if (r) { r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.shadowMap.autoUpdate = false; }

const LIVRES = LUGARES.filter(l => l.livre);

// ---------- chão: um terreno só, de grama, com caminhos de pedra pintados por cima ----------
const LIM = { x0: -1480, x1: 900, z0: -1450, z1: 920 }, cenario = [];
{
  const beira = [[900, 920], [900, -430], [-120, -1450], [-1100, -1450], [-1480, -1070], [-1480, -150], [-410, 920]], f = new T.Shape();
  beira.forEach((a, n) => { const q = beira[(n + 1) % beira.length], w = beira[(n + 2) % beira.length], d = Math.hypot(q[0] - a[0], q[1] - a[1]), e = Math.hypot(w[0] - q[0], w[1] - q[1]), R = n === 5 || n === 6 ? 40 : 110;
    const s1 = [q[0] - (q[0] - a[0]) / d * R, q[1] - (q[1] - a[1]) / d * R], s2 = [q[0] + (w[0] - q[0]) / e * R, q[1] + (w[1] - q[1]) / e * R];
    if (n) f.lineTo(s1[0], -s1[1]); else f.moveTo(s1[0], -s1[1]); f.quadraticCurveTo(q[0], -q[1], s2[0], -s2[1]); });
  const L = 4096, k = L / 2400, novo = () => { const c = document.createElement("canvas"); c.width = c.height = L; const q = c.getContext("2d"); q.setTransform(k, 0, 0, k, -LIM.x0 * k, -LIM.z0 * k); return q; };
  const g = novo(), c = novo();
  g.fillStyle = "#cbb968"; g.fillRect(LIM.x0, LIM.z0, 2400, 2400);
  for (let i = 0; i < 260; i++) { g.fillStyle = i % 2 ? "rgba(236,205,120,.10)" : "rgba(150,150,70,.09)"; g.beginPath(); g.ellipse(LIM.x0 + sorte() * 2400, LIM.z0 + sorte() * 2400, 60 + sorte() * 150, 40 + sorte() * 90, sorte() * 3, 0, 6.3); g.fill(); }
  // caminho curvo passando pelos pontos
  const traco = (q, nomes) => { const v = nomes.map(n => NOS[n]); q.beginPath(); q.moveTo(...v[0]); for (let i = 1; i < v.length - 1; i++) q.quadraticCurveTo(...v[i], (v[i][0] + v[i + 1][0]) / 2, (v[i][1] + v[i + 1][1]) / 2); q.lineTo(...v[v.length - 1]); };
  const larg = n => n === 0 ? 170 : n === 1 ? 90 : 96;
  c.lineCap = "round"; c.lineJoin = "round";
  for (const [cor, a] of [[COR.pedra2, 16], [COR.pedra, 0]]) {
    c.fillStyle = c.strokeStyle = cor; c.beginPath(); c.arc(0, 0, 380 + a / 2, 0, 6.3); c.fill();
    TRECHOS.slice(0, -1).forEach((t, n) => { c.lineWidth = larg(n) + a; traco(c, n ? t : [...t, "saida"]); c.stroke(); });
    c.fillRect(495 - a / 2, 760, 170 + a, 160);
  }
  // juntas das pedras, só por cima do piso
  c.globalCompositeOperation = "source-atop"; c.strokeStyle = "rgba(190,125,70,.38)"; c.lineWidth = 2.4;
  c.beginPath(); for (let q = -1500; q < 950; q += 56) { c.moveTo(q, -1500); c.lineTo(q, 950); c.moveTo(-1500, q); c.lineTo(950, q); } c.stroke();
  c.fillStyle = COR.pedra; c.beginPath(); c.arc(0, 0, 371, 0, 6.3); c.fill(); c.beginPath();
  for (let r = 175, n = 0; r < 372; r += 49, n++) { c.moveTo(r, 0); c.arc(0, 0, r, 0, 6.3); const m = Math.round(r / 11) * 2; if (r < 360) for (let i = 0; i < m; i++) { const a = (i + n % 2 / 2) / m * 6.2832; c.moveTo(Math.cos(a) * r, Math.sin(a) * r); c.lineTo(Math.cos(a) * Math.min(371, r + 49), Math.sin(a) * Math.min(371, r + 49)); } } c.stroke();
  g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(c.canvas, 0, 0);
  const tx = new T.CanvasTexture(g.canvas); tx.colorSpace = T.SRGBColorSpace; tx.anisotropy = 4; tx.repeat.set(1 / 2400, 1 / 2400); tx.offset.set(-LIM.x0 / 2400, 1 + LIM.z0 / 2400);
  const ch = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 44, bevelEnabled: false, curveSegments: 10 }), [new T.MeshLambertMaterial({ map: tx }), lisa(COR.terra)]);
  ch.rotation.x = -Math.PI / 2; ch.position.y = -44; ch.receiveShadow = true; s.add(ch);
  const o = new Obra(), z = 872;
  for (const [x, w] of [[45, 846], [784, 184]]) o.caixa(w, 28, 20, COR.pedra2, x, 14, z).caixa(w + 6, 7, 28, COR.pedra, x, 31, z);
  s.add(o.malha());
  for (const [x, z, t, c] of [[-1340, -180, 1, COR.folha], [-1120, -130, .8, "#a7a944"], [-820, 150, 1, COR.folha], [-640, 80, .7, COR.am], [-1380, -900, 1.1, COR.folha2], [-760, -1370, .9, COR.folha], [-560, -1330, 1.1, "#a7a944"], [-370, -1380, .8, COR.rosa], [130, -1010, .9, COR.folha], [330, -800, .8, COR.am], [790, -330, 1, COR.folha], [800, 30, .75, COR.rosa], [90, 730, .65, COR.am]]) cenario.push(arvore(s, x, z, t, c));
  const base = new T.Mesh(new T.PlaneGeometry(12000, 12000), new T.MeshLambertMaterial({ color: "#d9c3a0" })); base.rotation.x = -Math.PI / 2; base.position.y = -46; base.receiveShadow = true; s.add(base);
}

// ---------- câmera no ângulo da Casa ----------
const cam = new T.OrthographicCamera(-1, 1, 1, -1, 1, 14000), EL = 35.264 * Math.PI / 180;
const DIR = new T.Vector3(Math.cos(EL) / Math.SQRT2, Math.sin(EL), Math.cos(EL) / Math.SQRT2);
cam.position.copy(DIR).multiplyScalar(6000); cam.lookAt(0, 0, 0); cam.updateMatrixWorld();
const EIXO_X = new T.Vector3(1, 0, -1).normalize(), EIXO_Y = new T.Vector3().crossVectors(DIR, EIXO_X).normalize();
const vista = { x: 0, y: 0, z: .2 }, alvo = { x: 0, y: 0, z: .2 };
let W = 0, H = 0, sobra = 200, zmin = .15;
const naTela = (x, y, z) => { const v = new T.Vector3(x, y, z); return [v.dot(EIXO_X), v.dot(EIXO_Y)]; };
function medir() {
  W = innerWidth; H = innerHeight; if (r) { r.setPixelRatio(Math.min(devicePixelRatio || 1, 2)); r.setSize(W, H, false); }
  sobra = $("painel").offsetHeight + 8; zmin = Math.max(.1, Math.min(W / 1960, (H - sobra - 30) / 1900));
}
const centroVago = () => (H - sobra) / 2;
let modo = "primeira";
// a tela de abertura: fonte em cima, amigos à direita, portão embaixo
function primeira() { const [x, y] = naTela(270, 60, 250); alvo.x = x + 20; alvo.y = y + 45; alvo.z = Math.min(W / 850, (H - sobra) / 960); }
function inteira() { alvo.x = 0; alvo.y = 190; alvo.z = zmin; }
function verModo(m) { modo = m; escolhido = null; for (const l of LUGARES) l.placa.classList.remove("escolhida"); ficha(); medir(); m === "toda" ? inteira() : primeira(); }
function mirar(l) { const [x, y] = naTela(l.x, 30, l.z); alvo.x = x; alvo.y = y; alvo.z = Math.min(.62, W / 680, (H - sobra - 90) / 620); }
function limitar(v) { v.z = Math.max(zmin * .92, Math.min(1.1, v.z)); v.x = Math.max(-900, Math.min(900, v.x)); v.y = Math.max(-700, Math.min(1000, v.y)); }
function aplicar() {
  const w = W / 2 / vista.z, h = H / 2 / vista.z, dy = (centroVago() - H / 2) / vista.z;
  cam.left = -w; cam.right = w; cam.top = h; cam.bottom = -h; cam.updateProjectionMatrix();
  cam.position.copy(DIR).multiplyScalar(6000).addScaledVector(EIXO_X, vista.x).addScaledVector(EIXO_Y, vista.y + dy); cam.updateMatrixWorld();
}

// ---------- bichos: os desenhos que já existem no jogo, como plaquinhas viradas para a câmera ----------
const folha = new T.Texture(); folha.colorSpace = T.SRGBColorSpace; folha.generateMipmaps = true; folha.minFilter = T.LinearMipmapLinearFilter;
{ const im = new Image(); im.onload = () => { folha.image = im; folha.needsUpdate = true; }; im.src = FIG.img; }
const SOMBRA = new T.MeshBasicMaterial({ color: "#6d3f2e", transparent: true, opacity: .3, depthWrite: false });
class Bicho {
  constructor(pai, nome, h = 60) {
    this.h = h; this.m = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ map: folha, transparent: true, alphaTest: .3 }));
    this.m.quaternion.copy(cam.quaternion); this.sb = new T.Mesh(new T.CircleGeometry(h * .32, 20), SOMBRA); this.sb.rotation.x = -Math.PI / 2; pai.add(this.m, this.sb); this.quadro(nome, 0, false);
  }
  quadro(nome, n, vira) {
    const q = FIG.q[nome] || FIG.q[nome + "_walk"], [x, y, w, h] = q[(Math.floor(n) % q.length + q.length) % q.length], [fw, fh] = FIG.size, uv = this.m.geometry.attributes.uv;
    const a = x / fw, b = (x + w) / fw, c = 1 - y / fh, d = 1 - (y + h) / fh, e = vira ? b : a, f = vira ? a : b;
    uv.setXY(0, e, c); uv.setXY(1, f, c); uv.setXY(2, e, d); uv.setXY(3, f, d); uv.needsUpdate = true; this.m.scale.set(this.h * w / h, this.h, 1);
  }
  ir(x, y, z, pulo = 0) { this.m.position.set(x, y + pulo + this.h * .47, z).addScaledVector(DIR, 24); this.sb.position.set(x, y + 3, z); }
}

// ---------- quadras: cada uma guarda o modelo aberto e o gramado de antes ----------
function erguer(modelo, k) {
  const g = new T.Group(), estado = {}, passos = [];
  for (const p of MODELO[modelo](g, k, estado)) {
    if (typeof p === "function") { passos.push(p); continue; }
    const b = new Bicho(g, p.cao, p.h || 56), y = p.y || (() => 9);
    if (!p.rx) { b.quadro(p.cao, 0, p.vira); passos.push(t => b.ir(p.x, y(), p.z, p.pula ? Math.max(0, Math.sin(t * 5)) * (Math.sin(t * .9) > .2 ? 14 : 0) : 0)); continue; }
    let antes = 0;
    passos.push(t => {
      const u = t * p.v + p.f; let x, z, pulo = 0;
      if (p.quad) { const c = Math.cos(u), n = Math.sin(u), m = Math.max(Math.abs(c), Math.abs(n)); x = c / m * p.rx; z = n / m * p.rz; if (z > 120) pulo = Math.max(0, 27 - Math.abs(x) * .3); if (x < -80 && Math.min(Math.abs(z + 60), Math.abs(z - 40)) < 34) pulo = 34; if (x > 80 && Math.abs(z + 10) < 48) pulo = -2; }
      else { x = Math.cos(u) * p.rx; z = Math.sin(u) * p.rz; }
      const sx = x - z; b.quadro(p.cao, t * 9 + p.f * 7, sx < antes); antes = sx; b.ir(x, 9, z, pulo);
    });
  }
  return { g, estado, passos };
}
let escolhido = null;
for (const l of LUGARES) {
  l.grupo = new T.Group(); l.grupo.position.set(l.x, l.baixo || 0, l.z); if (l.livre) l.grupo.scale.setScalar(.84); s.add(l.grupo); l.k = 1;
  l.placa = document.createElement("div"); placas.append(l.placa); vestir(l, false);
}
function modeloDe(l) { return l.livre ? l.ideia : l.id; }
function vestir(l, anima) {
  if (l.aberto) l.grupo.remove(l.aberto.g); l.aberto = erguer(modeloDe(l)); l.grupo.add(l.aberto.g); if (anima && !quieto) l.k = 0;
  l.placa.textContent = !l.livre ? l.nome : l.ideia === "vazio" ? "Livre" : IDEIAS[l.ideia].nome; l.placa.className = "placa" + (l.livre ? " livre" : "") + (l === escolhido ? " escolhida" : ""); if (r) r.shadowMap.needsUpdate = true;
}

// ---------- ficha ----------
function ficha() {
  const l = escolhido, f = $("ficha"); for (const b of document.querySelectorAll("[data-modo]")) b.setAttribute("aria-pressed", !l && b.dataset.modo === modo);
  if (!l) { f.innerHTML = modo === "toda" ? `<p>Sete lugares e dois espaços livres.</p>` : `<p>É assim que a praça abre.</p>`; return; }
  const d = l.livre ? IDEIAS[l.ideia] : l;
  f.innerHTML = `<div class="linha"><h2>${d.titulo || d.nome}</h2><span class="selo ${l.livre ? "novo" : ""}">${l.livre ? "Livre" : "Capítulo " + l.cap}</span></div><p>${d.texto}</p>`
    + (l.passeios ? `<ul>${l.passeios.map(([a, b]) => `<li>${a}<span>${b}</span></li>`).join("")}</ul>` : "") + (d.vivo ? `<p class="vivo">${d.vivo}</p>` : "")
    + (l.livre ? `<div id="ideias">${Object.entries(IDEIAS).map(([k, v]) => `<button data-ideia="${k}" aria-pressed="${k === l.ideia}">${v.nome}</button>`).join("")}</div>` : "");
}
$("ficha").addEventListener("click", e => {
  const b = e.target.closest("[data-ideia]"); if (!b) return; const nova = b.dataset.ideia, onde = $("ideias").scrollLeft, outro = LIVRES.find(l => l !== escolhido && l.ideia === nova && nova !== "vazio");
  if (outro) { outro.ideia = "vazio"; vestir(outro, true); } escolhido.ideia = nova; vestir(escolhido, true); ficha(); medir(); $("ideias").scrollLeft = onde;
});
$("modos").addEventListener("click", e => { const b = e.target.closest("[data-modo]"); if (b) verModo(b.dataset.modo); });
function escolher(l) {
  if (!l) return verModo(modo);
  escolhido = l; for (const o of LUGARES) o.placa.classList.toggle("escolhida", o === l); ficha(); medir(); mirar(l); levar(l); l.aberto.estado.empurra?.();
}

// ---------- Tiro anda pelos caminhos; nas saídas ele vai embora e volta ----------
const VIZ = {}; for (const t of TRECHOS) for (let i = 1; i < t.length; i++) { (VIZ[t[i]] ||= []).push(t[i - 1]); (VIZ[t[i - 1]] ||= []).push(t[i]); }
function rota(de, ate) {
  const fila = [de], veio = { [de]: "" };
  while (fila.length) { const n = fila.shift(); if (n === ate) break; for (const v of VIZ[n]) if (!(v in veio)) { veio[v] = n; fila.push(v); } }
  const c = []; for (let n = ate; n; n = veio[n]) c.unshift(n); return c;
}
const ponto = n => ({ x: NOS[n][0], z: NOS[n][1], no: n });
const tiro = new Bicho(s, "tiro_walk", 78), pos = { x: NOS.a1[0], z: NOS.a1[1], no: "a1" }; let caminho = [], some = 0, olha = false, saida = null;
const FORA = { portao: [580, 912, 0], trilha: [-1370, -290, 0], mirante: [-1050, -1200, 84] };
function levar(l) {
  some = 0; const fim = PERTO[l.id]; caminho = rota(pos.no, fim).map(ponto); saida = null;
  if (FORA[l.id]) { const [x, z, sobe] = FORA[l.id]; caminho.push({ x, z, sobe }); saida = [ponto(fim)]; }
}
let altura = 0;
function andar(t, dt) {
  tiro.m.visible = tiro.sb.visible = !some;
  if (some) { some -= dt; if (some <= 0) { some = 0; caminho = saida || []; saida = null; } return; }
  const a = caminho[0];
  if (!a) { tiro.quadro("tiro_proud", 0, olha); tiro.ir(pos.x, altura, pos.z); return; }
  const dx = a.x - pos.x, dz = a.z - pos.z, d = Math.hypot(dx, dz), passo = 330 * dt, k = Math.min(1, passo / (d || 1));
  pos.x += dx * k; pos.z += dz * k; altura += ((a.sobe || 0) - altura) * k; if (Math.abs(dx - dz) > 2) olha = dx - dz < 0;
  tiro.quadro("tiro_walk", t * 11, olha); tiro.ir(pos.x, altura, pos.z);
  if (k >= 1) { if (a.no) pos.no = a.no; caminho.shift(); if (!caminho.length && saida) some = 1.6; }
}

// ---------- dedo ----------
const dedos = new Map(); let mexeu = 0, vel = { x: 0, y: 0 }, pinca = 0;
tela.addEventListener("pointerdown", e => { tela.setPointerCapture?.(e.pointerId); dedos.set(e.pointerId, [e.clientX, e.clientY]); if (dedos.size === 1) mexeu = 0; vel = { x: 0, y: 0 }; pinca = 0; });
tela.addEventListener("pointermove", e => {
  const a = dedos.get(e.pointerId); if (!a) return; const dx = e.clientX - a[0], dy = e.clientY - a[1]; dedos.set(e.pointerId, [e.clientX, e.clientY]); mexeu += Math.abs(dx) + Math.abs(dy);
  if (dedos.size === 1) { if (mexeu < 8) return; for (const v of [vista, alvo]) { v.x -= dx / vista.z; v.y += dy / vista.z; limitar(v); } alvo.z = vista.z; vel = { x: dx, y: dy }; }
  else { const [p, q] = [...dedos.values()], d = Math.hypot(p[0] - q[0], p[1] - q[1]); if (pinca) { alvo.z = vista.z *= d / pinca; limitar(vista); limitar(alvo); } pinca = d; mexeu = 99; }
});
function solta(e) {
  if (!dedos.delete(e.pointerId)) return; pinca = 0;
  if (mexeu < 8 && e.type === "pointerup") return tocar(e.clientX, e.clientY);
  if (!dedos.size) { alvo.x = vista.x - vel.x * 7 / vista.z; alvo.y = vista.y + vel.y * 7 / vista.z; limitar(alvo); }
}
tela.addEventListener("pointerup", solta); tela.addEventListener("pointercancel", solta);
tela.addEventListener("wheel", e => { e.preventDefault(); alvo.z *= Math.exp(-e.deltaY * .0012); limitar(alvo); }, { passive: false });
function tocar(x, y) {
  for (const l of LUGARES) { const c = l.placa.getBoundingClientRect(); if (!l.placa.classList.contains("some") && x > c.left - 6 && x < c.right + 6 && y > c.top - 8 && y < c.bottom + 8) return escolher(l); }
  const raio = new T.Raycaster(); raio.setFromCamera(new T.Vector2(x / W * 2 - 1, 1 - y / H * 2), cam); const p = new T.Vector3(); raio.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0), -20), p);
  const l = LUGARES.map(l => [Math.hypot(l.x - p.x, l.z - p.z), l]).sort((a, b) => a[0] - b[0])[0]; escolher(l[0] < 290 && l[1] !== escolhido ? l[1] : null);
}

// ---------- laço ----------
// parada na tela de abertura só ficam os três nomes dela; ao arrastar, os outros aparecem
function naAbertura() { const [x, y] = naTela(270, 60, 250); return Math.hypot(alvo.x - x - 20, alvo.y - y - 45) < 60; }
const ALTO = { pet: 215, coreto: 280, mirante: 190, fonte: 205, portao: 60, trilha: 250, amigos: 125, vazio: 60, parquinho: 195 };
function desenhar(t, dt) {
  const k = quieto ? 1 : 1 - Math.exp(-dt * 6); for (const c of ["x", "y", "z"]) vista[c] += (alvo[c] - vista[c]) * k; aplicar();
  let nasce = false;
  for (const l of LUGARES) {
    const e = l.aberto;
    if (l.k < 1) { l.k = Math.min(1, l.k + dt * 1.7); const u = l.k - 1; e.g.scale.setScalar(1 + 2.7 * u * u * u + 1.7 * u * u); nasce = true; }
    if (!quieto || !t) for (const p of e.passos) p(t, dt);
    const [x, y] = naTela(l.x, ALTO[modeloDe(l)] || 105, l.z), px = (x - vista.x) * vista.z + W / 2, py = centroVago() - (y - vista.y) * vista.z;
    l.placa.classList.toggle("some", modo === "primeira" && !escolhido && !l.primeira && vista.z > zmin * 1.6 && Math.hypot(vista.x - alvo.x, vista.y - alvo.y) < 60 && naAbertura());
    l.placa.style.transform = `translate(${px.toFixed(1)}px,${py.toFixed(1)}px) translate(-50%,-50%)`;
  }
  if (!quieto || !t) for (const p of cenario) p(t, dt);
  if (nasce) r.shadowMap.needsUpdate = true;
  andar(t, dt); r.render(s, cam);
}
medir(); ficha(); medir(); primeira(); Object.assign(vista, alvo);
if (!r) { tela.remove(); placas.remove(); const i = $("reserva"); i.src = "planta.jpg"; i.style.display = "block"; }
else {
  addEventListener("resize", () => { medir(); escolhido ? mirar(escolhido) : modo === "toda" ? inteira() : primeira(); });
  r.shadowMap.needsUpdate = true; let antes = 0, t = 0;
  const quadro = agora => { if (!window.__parado) { const dt = Math.min(.05, (agora - antes) / 1000 || .016); antes = agora; t += dt; desenhar(t, dt); } requestAnimationFrame(quadro); };
  requestAnimationFrame(quadro);
  window.__planta = { passo(dt, n = 1) { for (let i = 0; i < n; i++) { t += dt; desenhar(t, dt); } }, escolher: id => escolher(LUGARES.find(l => l.id === id) || null), verModo, LUGARES, r, tiro, pos, onde: () => ({ modo, escolhido: escolhido?.id, vista: { ...vista } }) };
}
}
