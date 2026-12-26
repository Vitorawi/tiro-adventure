{
const $ = id => document.getElementById(id);
const tela = $("cena"), placas = $("placas"), quieto = matchMedia("(prefers-reduced-motion: reduce)").matches;
let r;
try { r = new T.WebGLRenderer({ canvas: tela, antialias: true, preserveDrawingBuffer: !!window.__foto }); } catch (e) { r = null; }

const s = new T.Scene(); s.background = new T.Color("#d9b27e");
s.add(new T.HemisphereLight("#ffe7d2", "#c98f80", 1.75));
const sol = new T.DirectionalLight("#ffc27a", 2.5); sol.target.position.set(-290, 0, -265); s.add(sol.target); sol.position.set(-2090, 1380, -660); sol.castShadow = true;
sol.shadow.mapSize.set(4096, 4096); Object.assign(sol.shadow.camera, { left: -1900, right: 1900, top: 1900, bottom: -1900, far: 6000 });
sol.shadow.bias = -.0006; sol.shadow.normalBias = 2; s.add(sol);
if (r) { r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.shadowMap.autoUpdate = false; }

const LIVRES = LUGARES.filter(l => l.livre);

// ---------- chão: um terreno só; a grama e a pedra vêm de ipe.js ----------
const cenario = [];
{
  const beira = [[900, 920], [900, -430], [-120, -1450], [-1100, -1450], [-1480, -1070], [-1480, -150], [-410, 920]], f = new T.Shape();
  beira.forEach((a, n) => { const q = beira[(n + 1) % beira.length], w = beira[(n + 2) % beira.length], d = Math.hypot(q[0] - a[0], q[1] - a[1]), e = Math.hypot(w[0] - q[0], w[1] - q[1]), R = n === 5 ? 40 : 118;
    const s1 = [q[0] - (q[0] - a[0]) / d * R, q[1] - (q[1] - a[1]) / d * R], s2 = [q[0] + (w[0] - q[0]) / e * R, q[1] + (w[1] - q[1]) / e * R];
    if (n) f.lineTo(s1[0], -s1[1]); else f.moveTo(s1[0], -s1[1]); f.quadraticCurveTo(q[0], -q[1], s2[0], -s2[1]); });
  const ch = new T.Mesh(new T.ExtrudeGeometry(f, { depth: 44, bevelEnabled: false, curveSegments: 10 }), [matGrama(), lisa(COR.terra)]);
  ch.rotation.x = -Math.PI / 2; ch.position.y = -44; ch.receiveShadow = true; s.add(ch);
  comSombra(MAT); chaoDeArte(s);
  const jardim = new T.Group(); jardim.position.set(-300, 0, 90); s.add(jardim); cenario.push(borboletas(jardim, 4, 190, ["#fff4e2", "#f2a0b8", "#ffd35e", "#c9a6e8"]));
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
let modo = "primeira", segue = false; // segue: a câmera acompanha o Tiro, até a pessoa arrastar
// a tela de abertura: fonte em cima, amigos à direita, portão embaixo
function primeira() { const [x, y] = naTela(270, 60, 250); alvo.x = x + 20; alvo.y = y + 45; alvo.z = Math.min(W / 850, (H - sobra) / 960); }
// de perto: a câmera acompanha o Tiro
function perto() { segue = true; acompanhar(); alvo.z = Math.min(1.1, W / 460, (H - sobra) / 640); }
function acompanhar() { const [x, y] = naTela(tiro.x, 34 + tiro.y, tiro.z); alvo.x = x * .92; alvo.y = Math.max(-430, y + 24); }
const VISTAS = { perto, primeira, toda: inteira };
function inteira() { alvo.x = 0; alvo.y = 190; alvo.z = zmin; }
function verModo(m) { modo = m; segue = false; escolhido = null; for (const l of LUGARES) l.placa.classList.remove("escolhida"); ficha(); medir(); VISTAS[m](); }
function mirar(l) { const [x, y] = naTela(l.x, 30, l.z); alvo.x = x; alvo.y = y; alvo.z = Math.min(.62, W / 680, (H - sobra - 90) / 620); }
function limitar(v) {
  v.z = Math.max(modo === "toda" ? zmin * .92 : Math.min(W / 1050, (H - sobra) / 1150), Math.min(1.25, v.z)); if (modo !== "toda") { v.x = Math.max(-420, Math.min(600, v.x)); v.y = Math.max(-740, Math.min(420, v.y)); }
  v.x = Math.max(-900, Math.min(900, v.x)); v.y = Math.max(-700, Math.min(1000, v.y)); }
function aplicar() {
  const w = W / 2 / vista.z, h = H / 2 / vista.z, dy = (centroVago() - H / 2) / vista.z;
  cam.left = -w; cam.right = w; cam.top = h; cam.bottom = -h; cam.updateProjectionMatrix();
  cam.position.copy(DIR).multiplyScalar(6000).addScaledVector(EIXO_X, vista.x).addScaledVector(EIXO_Y, vista.y + dy); cam.updateMatrixWorld();
}

// ---------- quadras: cada uma guarda o modelo aberto e o gramado de antes ----------
const PRONTOS = { fonte: 1, portao: 1, amigos: 1 }; // já são arte: não têm mais bloco
function erguer(modelo, k) {
  const g = new T.Group(), estado = {}; return { g, estado, passos: PRONTOS[modelo] ? [] : MODELO[modelo](g, k, estado).filter(p => typeof p === "function") };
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
  if (!l) { f.innerHTML = `<p>${modo === "toda" ? "O que está em blocos ainda vai virar desenho." : modo === "perto" ? "Toque no chão e o Tiro vai." : "Toque num poste e anoitece."}</p>`; return; }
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

// ---------- a praça de arte e o Tiro ----------
const ipe = new Ipe(s, EIXO_X, EIXO_Y, DIR), fonte = ipe.tanque = new Fonte(s, EIXO_X, EIXO_Y, DIR), jardim = new Jardim(s, EIXO_X, EIXO_Y, DIR, ipe), tiro = new Tirinho(s, EIXO_X, EIXO_Y, DIR, 250, 268);
// ao tocar num lugar da planta ele vai até lá, ou até onde a praça pronta alcança
const PERTINHO = { fonte: [118, 128], amigos: [560, 330], portao: [588, 914], livre1: [-300, 330], livre2: [330, -300], pet: [60, -400], piquenique: [-300, -300], trilha: [-400, 40], mirante: [-330, -260] };
function levar(l) { const [x, z] = PERTINHO[l.id]; tiro.vai(x, z, () => tiro.faz("wag", 3), 1.3); if (l.id === "portao") jardim.abrir(5); }

// ---------- dedo ----------
const dedos = new Map(); let mexeu = 0, vel = { x: 0, y: 0 }, pinca = 0;
tela.addEventListener("pointerdown", e => { tela.setPointerCapture?.(e.pointerId); dedos.set(e.pointerId, [e.clientX, e.clientY]); if (dedos.size === 1) mexeu = 0; vel = { x: 0, y: 0 }; pinca = 0; });
tela.addEventListener("pointermove", e => {
  const a = dedos.get(e.pointerId); if (!a) return; const dx = e.clientX - a[0], dy = e.clientY - a[1]; dedos.set(e.pointerId, [e.clientX, e.clientY]); mexeu += Math.abs(dx) + Math.abs(dy);
  if (dedos.size === 1) { if (mexeu < 8) return; segue = false; for (const v of [vista, alvo]) { v.x -= dx / vista.z; v.y += dy / vista.z; limitar(v); } alvo.z = vista.z; vel = { x: dx, y: dy }; }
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
  const [tx, ty] = [(x - W / 2) / vista.z + vista.x, (centroVago() - y) / vista.z + vista.y];
  const molha = vista.z > .3 && fonte.acertou(tx, ty); if (molha) { fonte.tocar(molha); if (molha === "alto" && Math.hypot(tiro.x, tiro.z) < 460) tiro.vai(118, 128, () => tiro.faz("bark", 1.2, -135), 1.4); return; }
  if (vista.z > .3 && ipe.acertou(tx, ty)) return ipe.sacudir();
  const a = vista.z > .3 && jardim.acertou(tx, ty);
  if (a) {
    if (a.tipo === "poste") return jardim.anoitecer(a.lampada);
    if (a.tipo === "portao") { jardim.abrir(); if (tiro.z < 880) tiro.vai(588, 914, () => tiro.faz("bark", 1.2, 45), 1.3); return; }
    if (a.tipo === "banco") return tiro.noBanco(a.banco);
    if (a.tipo === "tigela") return tiro.beber();
    jardim.balancar(a); if (a.grande || a.raso) return;
  }
  if (modo !== "toda" && !escolhido) { ipe.espalhar(p.x, p.z, 85, 120); const m = p.x + p.z; if (p.x > -460 && p.z > -460 && p.x < 900 && p.z < 960 && m > -700) tiro.vai(p.x, p.z, () => tiro.faz("wag", 2.4), 1.35); return; }
  const l = LUGARES.map(l => [Math.hypot(l.x - p.x, l.z - p.z), l]).sort((a, b) => a[0] - b[0])[0]; escolher(l[0] < 290 && l[1] !== escolhido ? l[1] : null);
}

// ---------- laço ----------
const ALTO = { pet: 215, coreto: 280, mirante: 190, fonte: 205, portao: 60, trilha: 250, amigos: 125, vazio: 60, parquinho: 195 };
let conta = 0, antesNoite = 0;
function desenhar(t, dt, mostra = true) {
  if (segue) acompanhar(); const k = quieto ? 1 : 1 - Math.exp(-dt * (segue ? 2.6 : 6)); for (const c of ["x", "y", "z"]) vista[c] += (alvo[c] - vista[c]) * k; aplicar();
  let nasce = false;
  for (const l of LUGARES) {
    const e = l.aberto;
    if (l.k < 1) { l.k = Math.min(1, l.k + dt * 1.7); const u = l.k - 1; e.g.scale.setScalar(1 + 2.7 * u * u * u + 1.7 * u * u); nasce = true; }
    if (!quieto || !t) for (const p of e.passos) p(t, dt);
    const [x, y] = naTela(l.x, ALTO[modeloDe(l)] || 105, l.z), px = (x - vista.x) * vista.z + W / 2, py = centroVago() - (y - vista.y) * vista.z;
    l.grupo.visible = modo === "toda"; l.placa.classList.toggle("some", modo !== "toda");
    l.placa.style.transform = `translate(${px.toFixed(1)}px,${py.toFixed(1)}px) translate(-50%,-50%)`;
  }
  if (!quieto || !t) for (const p of cenario) p(t, dt);
  if (nasce) r.shadowMap.needsUpdate = true;
  const eu = tiro.passo(quieto ? 0 : dt, jardim.querNoite); ipe.passo(quieto ? 0 : dt, eu); fonte.passo(quieto ? 0 : dt, eu);
  if (jardim.passo(dt, eu, cam) && ++conta % 4 === 0) r.shadowMap.needsUpdate = true;
  const n = jardim.escuridao; sol.intensity = 2.5 - 1.5 * n; if (n !== antesNoite) { antesNoite = n; $("sol").style.opacity = 1 - n; }
  const q = ipe.sombraEm(tiro.x, tiro.z); tiro.m.material.color.setRGB(1 - .38 * q, 1 - .46 * q, 1 - .34 * q); if (mostra) r.render(s, cam);
}
medir(); ficha(); medir(); primeira(); Object.assign(vista, alvo);
if (!r) { tela.remove(); placas.remove(); const i = $("reserva"); i.src = "planta.jpg"; i.style.display = "block"; }
else {
  addEventListener("resize", () => { medir(); escolhido ? mirar(escolhido) : VISTAS[modo](); });
  Promise.all(ESPERA).then(() => {
    r.shadowMap.needsUpdate = true; let antes = 0, t = 0;
    const quadro = agora => { if (!window.__parado) { const dt = Math.min(.05, (agora - antes) / 1000 || .016); antes = agora; t += dt; desenhar(t, dt); } requestAnimationFrame(quadro); };
    requestAnimationFrame(quadro);
    window.__planta = { passo(dt, n = 1) { for (let i = 0; i < n; i++) { t += dt; desenhar(t, dt, i === n - 1); } }, escolher: id => escolher(LUGARES.find(l => l.id === id) || null), verModo, LUGARES, r, tiro, jardim, ipe, bancos: BANCOS, olhar: (x, y, z) => { Object.assign(alvo, { x, y, z }); Object.assign(vista, alvo); }, onde: () => ({ modo, escolhido: escolhido?.id, vista: { ...vista } }) };
  });
}
}
