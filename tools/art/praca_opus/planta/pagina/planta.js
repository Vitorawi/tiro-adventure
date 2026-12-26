{
const $ = id => document.getElementById(id);
const tela = $("cena"), placas = $("placas"), quieto = matchMedia("(prefers-reduced-motion: reduce)").matches;
let r;
try { r = new T.WebGLRenderer({ canvas: tela, antialias: true, preserveDrawingBuffer: !!window.__foto }); } catch (e) { r = null; }

const s = new T.Scene(); s.background = new T.Color("#dcae72");
s.add(new T.HemisphereLight("#ffe7d2", "#c98f80", 1.75));
const sol = new T.DirectionalLight("#ffc27a", 2.5); sol.position.set(-1500, 1150, -330); sol.castShadow = true;
sol.shadow.mapSize.set(4096, 4096); Object.assign(sol.shadow.camera, { left: -1750, right: 1750, top: 1750, bottom: -1750, far: 5000 });
sol.shadow.bias = -.0006; sol.shadow.normalBias = 2; s.add(sol);
if (r) { r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.shadowMap.autoUpdate = false; }

const tem = new Set(LUGARES.map(l => l.i + "," + l.j)), ha = (i, j) => tem.has(i + "," + j);
const LIVRES = LUGARES.filter(l => l.livre);

// ---------- chão ----------
{
  const o = new Obra();
  for (const { i, j } of LUGARES) {
    const x = i * P, z = j * P;
    o.caixa(P + 26, 46, P + 26, COR.pedra2, x, -32, z).caixa(P, 60, P, COR.pedra, x, -30, z);
    // mureta florida nas beiradas de trás, para nada na frente tampar a vista
    if (!ha(i - 1, j)) o.caixa(16, 26, P, COR.pedra2, x - P / 2 + 8, 13, z).caixa(20, 6, P, COR.br, x - P / 2 + 8, 28, z);
    if (!ha(i, j - 1)) o.caixa(P, 26, 16, COR.pedra2, x, 13, z - P / 2 + 8).caixa(P, 6, 20, COR.br, x, 28, z - P / 2 + 8);
  }
  s.add(o.malha());
  const g = new T.BufferGeometry(), v = [];
  for (const { i, j } of LUGARES) for (let k = -4; k <= 4; k++) { const q = k * 60; v.push(i * P + q, .8, (j - .5) * P, i * P + q, .8, (j + .5) * P, (i - .5) * P, .8, j * P + q, (i + .5) * P, .8, j * P + q); }
  g.setAttribute("position", new T.Float32BufferAttribute(v, 3)); s.add(new T.LineSegments(g, new T.LineBasicMaterial({ color: "#dba970" })));
  const base = new T.Mesh(new T.PlaneGeometry(9000, 9000), new T.MeshLambertMaterial({ color: "#d9c3a0" })); base.rotation.x = -Math.PI / 2; base.position.y = -56; base.receiveShadow = true; s.add(base);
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
  sobra = $("painel").offsetHeight + 8; const alto = $("tempo") && document.querySelector("header").offsetHeight;
  zmin = Math.min(W / 2090, (H - sobra - alto - 6) / 1960); zmin = Math.max(zmin, .1);
}
const centroVago = () => { const alto = document.querySelector("header").offsetHeight; return (alto + H - sobra) / 2; };
function inteira() { alvo.x = 0; alvo.y = 0; alvo.z = zmin; }
function mirar(l) { const [x, y] = naTela(l.i * P, 30, l.j * P); alvo.x = x; alvo.y = y; alvo.z = Math.max(zmin, Math.min(.62, W / 680, (H - sobra - 90) / 620)); }
function limitar(v) { v.z = Math.max(zmin * .92, Math.min(1.1, v.z)); v.x = Math.max(-980, Math.min(980, v.x)); v.y = Math.max(-900, Math.min(900, v.y)); }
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
let cap = 24, escolhido = null;
for (const [k, l] of LUGARES.entries()) {
  l.grupo = new T.Group(); l.grupo.position.set(l.i * P, 0, l.j * P); s.add(l.grupo);
  l.fechado = erguer("livre", k); l.grupo.add(l.fechado.g); l.aberto = null; l.k = 1;
  l.placa = document.createElement("div"); l.placa.className = "placa" + (l.livre ? " livre" : ""); placas.append(l.placa);
}
function modeloDe(l) { return l.livre ? l.ideia : l.id; }
function vestir(l, anima) {
  const abre = cap >= l.cap, qual = abre ? modeloDe(l) : "";
  if (abre && l.feito !== qual) { if (l.aberto) l.grupo.remove(l.aberto.g); l.aberto = erguer(qual); l.feito = qual; l.grupo.add(l.aberto.g); l.visto = false; }
  if (l.aberto) l.aberto.g.visible = abre; l.fechado.g.visible = !abre;
  if (abre && !l.visto && anima && !quieto) l.k = 0; l.visto = abre;
  l.placa.textContent = l.livre ? IDEIAS[l.ideia].nome : l.nome; l.placa.classList.toggle("some", !abre); l.placa.classList.toggle("escolhida", l === escolhido);
}
function capitulo(n, anima = true) {
  cap = n; $("cap").value = n; $("quando").innerHTML = `<b>Capítulo ${n}</b> · ${NOVIDADE[n]}`;
  for (const l of LUGARES) vestir(l, anima); if (r) r.shadowMap.needsUpdate = true;
}

// ---------- ficha ----------
function ficha() {
  const l = escolhido, f = $("ficha");
  if (!l) { f.innerHTML = `<h2>Nove lugares, quatro livres</h2><p>Toque num lugar para ver o que ele faz. Arraste para andar e mova o capítulo para ver a praça crescer.</p>`; return; }
  const d = l.livre ? IDEIAS[l.ideia] : l, aberto = cap >= l.cap;
  const lista = l.passeios ? `<ul>${l.passeios.map(([a, b]) => `<li>${a}<span>${b}</span></li>`).join("")}</ul>` : "";
  f.innerHTML = `<div class="linha"><h2>${d.titulo || d.nome}</h2><span class="selo ${l.livre ? "novo" : ""}">${l.livre ? "Espaço novo" : "Capítulo " + l.cap}</span></div>`
    + `<p>${aberto ? d.texto : "Até o capítulo " + l.cap + " aqui é só um gramado com sombra."}</p>${aberto ? lista : ""}${aberto && d.vivo ? `<p class="vivo">${d.vivo}</p>` : ""}`
    + (l.livre && aberto ? `<div id="ideias">${Object.entries(IDEIAS).map(([k, v]) => `<button data-ideia="${k}" aria-pressed="${k === l.ideia}">${v.nome}</button>`).join("")}</div>` : "");
  f.querySelector("[aria-pressed=true]")?.scrollIntoView({ inline: "center", block: "nearest" });
}
$("ficha").addEventListener("click", e => {
  const b = e.target.closest("[data-ideia]"); if (!b) return; const nova = b.dataset.ideia, outro = LIVRES.find(l => l !== escolhido && l.ideia === nova);
  if (outro) { outro.ideia = escolhido.ideia; vestir(outro, true); } escolhido.ideia = nova; vestir(escolhido, true); if (r) r.shadowMap.needsUpdate = true; ficha(); medir();
});
function escolher(l) {
  parar(); escolhido = l; for (const o of LUGARES) o.placa.classList.toggle("escolhida", o === l); ficha(); medir();
  if (l) { mirar(l); levar(l); l.aberto?.estado.empurra?.(); } else inteira();
}

// ---------- capítulos passando sozinhos ----------
let relogio = 0;
function parar() { clearInterval(relogio); relogio = 0; }
$("crescer").addEventListener("click", () => {
  parar(); escolhido = null; ficha(); medir(); inteira(); capitulo(12);
  relogio = setInterval(() => { if (cap >= 24) return parar(); capitulo(cap + 1); }, 1500);
});
$("cap").addEventListener("input", e => { parar(); capitulo(+e.target.value); if (escolhido) { ficha(); medir(); } });

// ---------- Tiro anda pelas ruas entre as quadras; nas saídas ele vai embora e volta ----------
const NOS = new Map();
for (let i = -2.5; i <= 2.5; i++) for (let j = -2.5; j <= 2.5; j++) if ([[-.5, -.5], [-.5, .5], [.5, -.5], [.5, .5]].filter(([a, b]) => ha(i + a, j + b)).length > 2) NOS.set(i + "," + j, [i, j]);
const perto = (i, j) => [...NOS.values()].reduce((a, b) => Math.hypot(b[0] - i, b[1] - j) < Math.hypot(a[0] - i, a[1] - j) - .01 ? b : a);
function rota(de, ate) {
  const fila = [de], veio = new Map([[de + "", null]]);
  while (fila.length) { const n = fila.shift(); if (n + "" === ate + "") break; for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = [n[0] + a, n[1] + b] + "", v = NOS.get(k); if (v && !veio.has(k)) { veio.set(k, n); fila.push(v); } } }
  const c = []; for (let n = ate; n; n = veio.get(n + "")) c.unshift(n); return c;
}
const tiro = new Bicho(s, "tiro_walk", 74), pos = { x: .5 * P, z: .5 * P, no: [.5, .5] }; let caminho = [], some = 0, olha = false, saida = null;
const FORA = { portao: [1, 2.44], trilha: [-2.3, -1.3], mirante: [-1.04, -1.75] };
function levar(l) {
  if (some) { some = 0; } const fim = perto(l.i + .1, l.j + .1); caminho = rota(pos.no, fim).map(([i, j]) => ({ x: i * P, z: j * P, no: [i, j] })); saida = null;
  if (FORA[l.id] && cap >= l.cap) { const [i, j] = FORA[l.id]; const meio = l.id === "mirante" ? { x: l.i * P - 20, z: l.j * P + 215 } : l.id === "portao" ? { x: l.i * P, z: fim[1] * P } : { x: l.i * P + 200, z: l.j * P + 130 }; caminho.push(meio, { x: i * P, z: j * P, sobe: l.id === "mirante" ? 92 : 0 }); saida = [meio, { x: fim[0] * P, z: fim[1] * P, no: fim }]; }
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
  for (const l of LUGARES) { const c = l.placa.getBoundingClientRect(); if (cap >= l.cap && x > c.left - 6 && x < c.right + 6 && y > c.top - 8 && y < c.bottom + 8) return escolher(l); }
  const raio = new T.Raycaster(); raio.setFromCamera(new T.Vector2(x / W * 2 - 1, 1 - y / H * 2), cam); const p = new T.Vector3(); raio.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0), -20), p);
  const l = LUGARES.find(l => l.i === Math.round(p.x / P) && l.j === Math.round(p.z / P)); escolher(l === escolhido ? null : l || null);
}

// ---------- laço ----------
const ALTO = { pet: 215, coreto: 280, mirante: 190, fonte: 205, portao: 185, trilha: 60, parquinho: 195 };
function desenhar(t, dt) {
  const k = quieto ? 1 : 1 - Math.exp(-dt * 6); for (const c of ["x", "y", "z"]) vista[c] += (alvo[c] - vista[c]) * k; aplicar();
  document.body.classList.toggle("perto", vista.z > zmin * 1.25);
  let nasce = false;
  for (const l of LUGARES) {
    const e = l.aberto?.g.visible ? l.aberto : l.fechado;
    if (l.k < 1) { l.k = Math.min(1, l.k + dt * 1.7); const u = l.k - 1; e.g.scale.setScalar(1 + 2.7 * u * u * u + 1.7 * u * u); nasce = true; }
    if (!quieto || !t) for (const p of e.passos) p(t, dt);
    const [x, y] = naTela(l.i * P, ALTO[modeloDe(l)] || 105, l.j * P), px = (x - vista.x) * vista.z + W / 2, py = centroVago() - (y - vista.y) * vista.z;
    l.placa.style.transform = `translate(${px.toFixed(1)}px,${py.toFixed(1)}px) translate(-50%,-50%)`;
  }
  if (nasce) r.shadowMap.needsUpdate = true;
  andar(t, dt); r.render(s, cam);
}
medir(); ficha(); capitulo(24, false); medir(); inteira(); Object.assign(vista, alvo);
if (!r) { tela.remove(); placas.remove(); const i = $("reserva"); i.src = "planta.jpg"; i.style.display = "block"; }
else {
  addEventListener("resize", () => { const z = alvo.z <= zmin * 1.02; medir(); if (z) inteira(); });
  r.shadowMap.needsUpdate = true; let antes = 0, t = 0;
  const quadro = agora => { if (!window.__parado) { const dt = Math.min(.05, (agora - antes) / 1000 || .016); antes = agora; t += dt; desenhar(t, dt); } requestAnimationFrame(quadro); };
  requestAnimationFrame(quadro);
  window.__planta = { passo(dt, n = 1) { for (let i = 0; i < n; i++) { t += dt; desenhar(t, dt); } }, escolher: id => escolher(LUGARES.find(l => l.id === id) || null), capitulo, LUGARES, r, tiro, pos, onde: () => ({ cap, escolhido: escolhido?.id, vista: { ...vista } }) };
}
}
