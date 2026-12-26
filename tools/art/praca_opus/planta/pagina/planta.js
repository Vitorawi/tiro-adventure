{
const $ = id => document.getElementById(id);
const tela = $("cena"), placas = $("placas"), quieto = matchMedia("(prefers-reduced-motion: reduce)").matches;
let r;
try { r = new T.WebGLRenderer({ canvas: tela, antialias: true, preserveDrawingBuffer: !!window.__foto }); } catch (e) { r = null; }

const s = new T.Scene(); s.background = new T.Color("#8f9a45");
s.add(new T.HemisphereLight("#ffe7d2", "#c98f80", 1.75));
const sol = new T.DirectionalLight("#ffc27a", 2.5); sol.target.position.set(-290, 0, -265); s.add(sol.target); sol.position.set(-2090, 1380, -660); sol.castShadow = true;
// justo no tamanho do que faz sombra: a mesma nitidez com um terço da memória
sol.shadow.mapSize.set(2624, 2112); Object.assign(sol.shadow.camera, { left: -1210, right: 1210, top: 1010, bottom: -935, far: 6000 });
sol.shadow.bias = -.0006; sol.shadow.normalBias = 2; s.add(sol);
if (r) { r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.shadowMap.autoUpdate = false; }

const LIVRES = LUGARES.filter(l => l.livre);

// ---------- chão: um terreno só; a grama e a pedra vêm de ipe.js ----------
const cenario = [];
{
  const beira = [[900, 920], [900, -700], [150, -1450], [-1100, -1450], [-1480, -1070], [-1480, -150], [-410, 920]], f = new T.Shape();
  beira.forEach((a, n) => { const q = beira[(n + 1) % beira.length], w = beira[(n + 2) % beira.length], d = Math.hypot(q[0] - a[0], q[1] - a[1]), e = Math.hypot(w[0] - q[0], w[1] - q[1]), R = n === 5 ? 40 : 118;
    const s1 = [q[0] - (q[0] - a[0]) / d * R, q[1] - (q[1] - a[1]) / d * R], s2 = [q[0] + (w[0] - q[0]) / e * R, q[1] + (w[1] - q[1]) / e * R];
    if (n) f.lineTo(s1[0], -s1[1]); else f.moveTo(s1[0], -s1[1]); f.quadraticCurveTo(q[0], -q[1], s2[0], -s2[1]); });
  // na rua a grama acaba no meio-fio; do lado do mato ela vai sumindo dentro da pintura
  const grama = matGrama("diffuseColor.a*=mancha.r;");
  grama.transparent = true; const ch = new T.Mesh(new T.ShapeGeometry(f, 10), grama); ch.rotation.x = -Math.PI / 2; ch.renderOrder = .15; s.add(ch);
  comSombra(MAT, "", {}, true); chaoDeArte(s); Trilha.terra(s);
  // a sombra das árvores que passa da beirada e cai na margem do rio
  const margem = new T.Mesh(new T.PlaneGeometry(480, 2380), new T.ShaderMaterial({ uniforms: LUZ, transparent: true, depthWrite: false, vertexShader: "varying vec3 vMundo; void main(){ vec4 p=modelMatrix*vec4(position,1.); vMundo=p.xyz; gl_Position=projectionMatrix*viewMatrix*p; }",
    fragmentShader: `varying vec3 vMundo; ${GLSL_LUZ} void main(){ gl_FragColor=vec4(.29,.165,.29,sombraParada(vMundo)*.3); }` })); margem.rotation.x = -Math.PI / 2; margem.position.set(1000, -14, -260); margem.renderOrder = .1; s.add(margem);
  const jardim = new T.Group(); jardim.position.set(-300, 0, 90); s.add(jardim); cenario.push(borboletas(jardim, 4, 190, ["#fff4e2", "#f2a0b8", "#ffd35e", "#c9a6e8"]));
}

// ---------- câmera no ângulo da Casa ----------
const cam = new T.OrthographicCamera(-1, 1, 1, -1, 1, 14000), EL = 35.264 * Math.PI / 180;
const DIR = new T.Vector3(Math.cos(EL) / Math.SQRT2, Math.sin(EL), Math.cos(EL) / Math.SQRT2);
cam.position.copy(DIR).multiplyScalar(6000); cam.lookAt(0, 0, 0); cam.updateMatrixWorld();
const EIXO_X = new T.Vector3(1, 0, -1).normalize(), EIXO_Y = new T.Vector3().crossVectors(DIR, EIXO_X).normalize();
const vista = { x: 0, y: 0, z: .2 }, alvo = { x: 0, y: 0, z: .2 };
let W = 0, H = 0, sobra = 200, zmin = .15;
const naTela = (x, y, z) => { const v = new T.Vector3(x, y, z); return [v.dot(EIXO_X), v.dot(EIXO_Y)]; };
const leve = r && new Leve(r, s, sol), ritmo = new Ritmo(() => medir());
function medir() {
  W = innerWidth; H = innerHeight; const pontos = Math.min(devicePixelRatio || 1, 2) * ritmo.fator, feito = W + " " + H + " " + pontos;
  if (r && feito !== medir.feito) { medir.feito = feito; r.setPixelRatio(pontos); r.setSize(W, H, false); } // trocar o tamanho custa caro: só quando muda
  sobra = $("painel").offsetHeight + 8; zmin = Math.max(W / 2360, H / 4950);
}
const centroVago = () => (H - sobra) / 2;
let modo = "primeira", segue = false, voo = null; // segue: a câmera acompanha o Tiro, até a pessoa arrastar
// a tela de abertura: fonte em cima, amigos à direita, portão embaixo
function primeira() { const [x, y] = naTela(270, 60, 250); alvo.x = x + 20; alvo.y = y + 45; alvo.z = Math.min(W / 850, (H - sobra) / 960); }
// de perto: a câmera acompanha o Tiro
function perto() { segue = true; acompanhar(); alvo.z = Math.min(1.1, W / 460, (H - sobra) / 640); }
function acompanhar() { const [x, y] = naTela(tiro.x, 34 + tiro.y, tiro.z); alvo.x = x * .92; alvo.y = Math.max(-430, y + 24); }
// a entrada da trilha, com o vale e a serra por trás
function trilha() { alvo.x = -470; alvo.y = 880; alvo.z = Math.min(W / 1000, (H - sobra) / 1950); }
const VISTAS = { perto, primeira, trilha, toda: inteira };
// tudo: a serra em cima e a praça embaixo; em tela larga, que não cabe tudo, fica a praça
function inteira() { const c = centroVago() / zmin; alvo.x = 0; alvo.y = Math.min(2925 - c, c - 800); alvo.z = zmin; }
function verModo(m) { voo = null; modo = m; segue = false; escolhido = null; for (const l of LUGARES) l.placa.classList.remove("escolhida"); ficha(); medir(); VISTAS[m](); }
function mirar(l) { const [x, y] = naTela(l.x, 30, l.z); alvo.x = x; alvo.y = y; alvo.z = Math.min(.62, W / 680, (H - sobra - 90) / 620); }
// a câmera passeia pela pintura inteira, sem nunca passar da borda
function limitar(v) {
  v.z = Math.max(zmin, Math.min(1.25, v.z)); const c = centroVago() / v.z, x = Math.max(0, 1185 - W / 2 / v.z);
  v.x = Math.max(-x, Math.min(x, v.x)); v.y = Math.max(-2040 + H / v.z - c, Math.min(2925 - c, v.y)); }
function aplicar() {
  const w = W / 2 / vista.z, h = H / 2 / vista.z, dy = (centroVago() - H / 2) / vista.z;
  cam.left = -w; cam.right = w; cam.top = h; cam.bottom = -h; cam.updateProjectionMatrix();
  cam.position.copy(DIR).multiplyScalar(6000).addScaledVector(EIXO_X, vista.x).addScaledVector(EIXO_Y, vista.y + dy); cam.updateMatrixWorld();
}

// ---------- quadras: cada uma guarda o modelo aberto e o gramado de antes ----------
const PRONTOS = { fonte: 1, portao: 1, amigos: 1, trilha: 1 }; // já são arte: não têm mais bloco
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
  l.placa.textContent = !l.livre ? l.nome : l.ideia === "vazio" ? "Livre" : IDEIAS[l.ideia].nome; l.placa.className = "placa" + (l.placa.className ? "" : " some") + (l.livre ? " livre" : "") + (l === escolhido ? " escolhida" : ""); desenhar.sombra = 1;
}

// ---------- ficha ----------
function ficha() {
  const l = escolhido, f = $("ficha"); for (const b of document.querySelectorAll("[data-modo]")) b.setAttribute("aria-pressed", !l && b.dataset.modo === modo);
  if (!l) { f.innerHTML = `<p>${modo === "toda" ? "O que está em blocos ainda vai virar desenho." : modo === "perto" ? "Toque no chão e o Tiro vai." : modo === "trilha" ? "Toque num lampião e anoitece." : "Toque na fonte, no portão ou num poste."}</p>`; return; }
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
const ipe = new Ipe(s, EIXO_X, EIXO_Y, DIR), fonte = ipe.tanque = new Fonte(s, EIXO_X, EIXO_Y, DIR), jardim = new Jardim(s, EIXO_X, EIXO_Y, DIR, ipe), tiro = new Tirinho(s, EIXO_X, EIXO_Y, DIR, 250, 268), vale = new Paisagem(s, EIXO_X, EIXO_Y); Trilha.vida(s, EIXO_X, EIXO_Y);
// ao tocar num lugar da planta ele vai até lá, ou até onde a praça pronta alcança
const PERTINHO = { fonte: [118, 128], amigos: [560, 330], portao: [588, 914], livre1: [-300, 330], livre2: [330, -300], pet: [60, -400], piquenique: [-300, -300], trilha: [-1240, -455], mirante: [-330, -260] };
function levar(l) { const [x, z] = PERTINHO[l.id]; tiro.vai(x, z, () => tiro.faz("wag", 3), 1.3); if (l.id === "portao") jardim.abrir(5); }

// ---------- a fonte de pertinho e os lugares que chamam ----------
const mergulho = new Mergulho({ vista, centro: centroVago, noite: v => v === undefined ? !!jardim.querNoite : v === !!jardim.querNoite || jardim.clarear(v), chegou: () => {}, saiu: v => Object.assign(alvo, v) }, quieto);
function verFonte() { fonte.tocar("alto"); segue = false; voo = null; mergulho.entrar(); }
const chamas = new Chamas(s, $("chamas"), { fonte: verFonte, portao: () => escolher(lugar("portao")), trilha: () => escolher(lugar("trilha")) }, naTela);
function lugar(id) { return LUGARES.find(l => l.id === id); }

// ---------- dedo ----------
const dedos = new Map(); let mexeu = 0, vel = { x: 0, y: 0 }, pinca = 0;
tela.addEventListener("pointerdown", e => { tela.setPointerCapture?.(e.pointerId); dedos.set(e.pointerId, [e.clientX, e.clientY]); if (voo) { voo = null; Object.assign(alvo, vista); } if (dedos.size === 1) mexeu = 0; vel = { x: 0, y: 0 }; pinca = 0; });
tela.addEventListener("pointermove", e => {
  const a = dedos.get(e.pointerId); if (!a) return; const dx = e.clientX - a[0], dy = e.clientY - a[1]; dedos.set(e.pointerId, [e.clientX, e.clientY]); mexeu += Math.abs(dx) + Math.abs(dy);
  if (dedos.size === 1) { if (mexeu < 8) return; segue = false; voo = null; for (const v of [vista, alvo]) { v.x -= dx / vista.z; v.y += dy / vista.z; limitar(v); } alvo.z = vista.z; vel = { x: dx, y: dy }; }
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
  if (fonte.acertou(tx, ty)) return verFonte();
  if (vista.z > .3 && ipe.acertou(tx, ty)) return ipe.sacudir();
  const a = vista.z > .3 && jardim.acertou(tx, ty);
  if (a) {
    if (a.tipo === "poste") return jardim.anoitecer(a.lampada);
    if (a.tipo === "portao") return escolher(lugar("portao"));
    if (a.portal) return escolher(lugar("trilha"));
    if (a.tipo === "banco") return tiro.noBanco(a.banco);
    if (a.tipo === "tigela") return tiro.beber();
    jardim.balancar(a); if (a.grande || a.raso) return;
  }
  if (modo !== "toda" && !escolhido) { ipe.espalhar(p.x, p.z, 85, 120); const m = p.x + p.z; if (p.x > -460 && p.z > -460 && p.x < 900 && p.z < 960 && m > -700 || PASSEIO.naTrilha(p.x, p.z) < 150) tiro.vai(p.x, p.z, () => tiro.faz("wag", 2.4), 1.35); return; }
  const l = LUGARES.map(l => [Math.hypot(l.x - p.x, l.z - p.z), l]).sort((a, b) => a[0] - b[0])[0]; escolher(l[0] < 290 && l[1] !== escolhido ? l[1] : null);
}

// ---------- laço ----------
const ALTO = { pet: 215, coreto: 280, mirante: 190, fonte: 205, portao: 60, trilha: 250, amigos: 125, vazio: 60, parquinho: 195 };
let conta = 0, antesNoite = 0;
function desenhar(t, dt, mostra = true) {
  if (voo) { // abertura: começa na serra e desce até a praça
    const u = Math.max(0, Math.min(1, ((voo.t += dt) - .7) / 3.4)), e = u * u * u * (u * (u * 6 - 15) + 10), { de, para } = voo; vista.z = alvo.z = de.z * Math.pow(para.z / de.z, e);
    const g = (1 / vista.z - 1 / de.z) / (1 / para.z - 1 / de.z); for (const c of ["x", "y"]) vista[c] = alvo[c] = de[c] + (para[c] - de[c]) * g; if (u >= 1) voo = null;
  }
  mergulho.passo(dt); if (mergulho.tampada) return; const livre = mergulho.fora;
  if (segue) acompanhar(); const k = quieto ? 1 : 1 - Math.exp(-dt * (segue ? 2.6 : 6)); if (livre) for (const c of ["x", "y", "z"]) vista[c] += (alvo[c] - vista[c]) * k; aplicar();
  let nasce = false;
  for (const l of LUGARES) {
    const e = l.aberto;
    if (l.k < 1) { l.k = Math.min(1, l.k + dt * 1.7); const u = l.k - 1; e.g.scale.setScalar(1 + 2.7 * u * u * u + 1.7 * u * u); nasce = true; }
    if (!quieto || !t) for (const p of e.passos) p(t, dt);
    const [x, y] = naTela(l.x, ALTO[modeloDe(l)] || 105, l.z), px = (x - vista.x) * vista.z + W / 2, py = centroVago() - (y - vista.y) * vista.z;
    l.grupo.visible = l === escolhido; l.placa.classList.toggle("some", modo !== "toda" || !!PRONTOS[l.id] && l.id !== "amigos");
    l.placa.style.transform = `translate(${px.toFixed(1)}px,${py.toFixed(1)}px) translate(-50%,-50%)`;
  }
  chamas.passo(dt, { vista, W, H, sobra, meio: centroVago(), noite: jardim.escuridao, calma: !voo && !dedos.size, escolhido: escolhido?.id });
  if (!quieto || !t) for (const p of cenario) p(t, dt);
  if (nasce || desenhar.antes !== escolhido) { desenhar.sombra = 1; desenhar.antes = escolhido; }
  const eu = tiro.passo(quieto ? 0 : dt, jardim.querNoite); ipe.passo(quieto ? 0 : dt, eu); fonte.passo(quieto ? 0 : dt, eu);
  if (jardim.passo(dt, eu, cam) && ++conta % 4 === 0) desenhar.sombra ||= 2;
  const n = jardim.escuridao; vale.passo(vista, n); Trilha.passo(dt, VENTO.t, n, ipe, vista); sol.intensity = 2.5 - 1.5 * n; if (n !== antesNoite) { antesNoite = n; $("sol").style.opacity = 1 - n; }
  const q = ipe.sombraEm(tiro.x, tiro.z); tiro.m.material.color.setRGB(1 - .38 * q, 1 - .46 * q, 1 - .34 * q); if (mostra) { if (desenhar.sombra) leve.sombras(desenhar.sombra === 2 && [380, 780, 920, 1200]); desenhar.sombra = 0; leve.copaNoChao(); r.render(s, cam); }
}
function abertura() { inteira(); const de = { ...alvo }; primeira(); voo = { t: 0, de, para: { ...alvo } }; Object.assign(vista, de); }
medir(); ficha(); medir(); primeira(); Object.assign(vista, alvo); if (!quieto && !window.__foto) abertura();
if (!r) { tela.remove(); placas.remove(); const i = $("reserva"); i.src = "planta.jpg"; i.style.display = "block"; }
else {
  addEventListener("resize", () => { medir(); escolhido ? mirar(escolhido) : VISTAS[modo](); });
  Promise.all(ESPERA).then(async () => {
    // tudo que ainda vai aparecer (noite, luzes, lugares) já fica pronto na placa de vídeo antes da abertura, para não engasgar na hora
    const vistas = new Set(); s.traverse(o => { for (const m of [].concat(o.material || [])) for (const v of [...Object.values(m), ...Object.values(m.uniforms || {}).map(u => u.value)]) if (v?.isTexture && !v.isRenderTargetTexture && v.image) vistas.add(v); });
    vistas.forEach(v => r.initTexture(v)); const grama = leve.manchas(), [A, B, C, D] = [EIXO_X.x, EIXO_X.z, EIXO_Y.x, EIXO_Y.z], det = A * D - B * C;
    vale.recortar((X, Y) => grama((X * D - Y * B) / det, (Y * A - X * C) / det)); leve.sombras(); leve.copaNoChao(true); await r.compileAsync(s, cam);
    let antes = 0, t = 0;
    const quadro = agora => { if (!window.__parado) { ritmo.passo(agora - antes); const dt = Math.min(.05, (agora - antes) / 1000 || .016); antes = agora; t += dt; desenhar(t, dt); } requestAnimationFrame(quadro); };
    requestAnimationFrame(quadro);
    setTimeout(() => mergulho.adiantar(), 6500);
    window.__planta = { cena: s, sol, ritmo, leve, mergulho, chamas, passo(dt, n = 1) { for (let i = 0; i < n; i++) { t += dt; desenhar(t, dt, i === n - 1); } }, escolher: id => escolher(LUGARES.find(l => l.id === id) || null), verModo, abertura, LUGARES, r, tiro, jardim, ipe, bancos: BANCOS, olhar: (x, y, z) => { Object.assign(alvo, { x, y, z }); Object.assign(vista, alvo); }, onde: () => ({ modo, escolhido: escolhido?.id, vista: { ...vista } }) };
  });
}
}
