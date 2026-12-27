{
const $ = id => document.getElementById(id);
const tela = $("cena"), placas = $("placas"), quieto = matchMedia("(prefers-reduced-motion: reduce)").matches;
let r; try { r = new T.WebGLRenderer({ canvas: tela, antialias: true, preserveDrawingBuffer: !!window.__foto }); } catch (e) { r = null; }
// a mesma luz de fim de tarde da praça
const s = new T.Scene(); s.background = new T.Color("#dcae72"); s.add(new T.HemisphereLight("#ffe7d2", "#c98f80", 1.75));
const sol = new T.DirectionalLight("#ffc27a", 2.5); sol.target.position.set(0, 0, -100); s.add(sol.target); sol.position.set(-3000, 2300, -825); sol.castShadow = true;
sol.shadow.mapSize.set(4096, 4096); Object.assign(sol.shadow.camera, { left: -3350, right: 3350, top: 3200, bottom: -3200, near: 10, far: 8200 }); sol.shadow.bias = -.0006; sol.shadow.normalBias = 2; s.add(sol);
if (r) { r.shadowMap.enabled = true; r.shadowMap.type = T.PCFSoftShadowMap; r.shadowMap.autoUpdate = false; }

const chao = fazerChao(s), cenario = [];
for (const [x, z, k, c] of MATO) cenario.push(arvore(s, x, z, k, [COR.folha, COR.folha2, COR.folha3][c]));
{ const o = new Obra(); for (const [x, z, c] of MOITAS) moita(o, x, z, 1, c); s.add(o.malha()); }

// ---------- câmera no ângulo da Casa e da praça ----------
const cam = new T.OrthographicCamera(-1, 1, 1, -1, 1, 16000), EL = 35.264 * PI / 180, DIR = new T.Vector3(Math.cos(EL) / Math.SQRT2, Math.sin(EL), Math.cos(EL) / Math.SQRT2);
cam.position.copy(DIR).multiplyScalar(7000); cam.lookAt(0, 0, 0); cam.updateMatrixWorld();
const EIXO_X = new T.Vector3(1, 0, -1).normalize(), EIXO_Y = new T.Vector3().crossVectors(DIR, EIXO_X).normalize(), vista = { x: 0, y: 0, z: .2 }, alvo = { x: 0, y: 0, z: .2 };
let W = 0, H = 0, sobra = 200, cima = 64, zmin = .1, modo = "primeira", fase = 1, escolhido = null;
const naTela = (x, y, z) => { const v = new T.Vector3(x, y, z); return [v.dot(EIXO_X), v.dot(EIXO_Y)]; }, centroVago = () => (cima + H - sobra) / 2;
function medir() { W = innerWidth; H = innerHeight; if (r) { r.setPixelRatio(Math.min(devicePixelRatio || 1, 2)); r.setSize(W, H, false); } sobra = $("painel").offsetHeight + 14; cima = $("fases").offsetTop + $("fases").offsetHeight + 6; zmin = Math.min(W / 4060, (H - sobra - cima) / 3560); }
function primeira() { const [x, y] = naTela(50, 60, -50); alvo.x = x; alvo.y = y; alvo.z = Math.min(W / 860, (H - sobra - cima) / 720); }
function inteira() { alvo.x = 10; alvo.y = 330; alvo.z = zmin; }
function verModo(m) { modo = m; escolhido = null; ficha(); medir(); m === "toda" ? inteira() : primeira(); }
function mirar(l) { const [x, y] = naTela(l.x, 40, l.z); alvo.x = x; alvo.y = y; alvo.z = Math.min(.62, W / 700, (H - sobra - cima) / 560) * l.zoom; }
function limitar(v) { v.z = Math.max(zmin * .9, Math.min(1.1, v.z)); v.x = Math.max(-1700, Math.min(1750, v.x)); v.y = Math.max(-1250, Math.min(1950, v.y)); }
TERRENOS.abriu = (a, [x, z]) => { const [u, v] = naTela(a.x * .8 + x * .2, 20, a.z * .8 + z * .2); alvo.x = u; alvo.y = v; limitar(alvo); }; // comprou um terreno: a câmera desliza até ele, sem mudar o tamanho das coisas
function aplicar() {
  const w = W / 2 / vista.z, h = H / 2 / vista.z, dy = (centroVago() - H / 2) / vista.z; cam.left = -w; cam.right = w; cam.top = h; cam.bottom = -h; cam.updateProjectionMatrix();
  cam.position.copy(DIR).multiplyScalar(7000).addScaledVector(EIXO_X, vista.x).addScaledVector(EIXO_Y, vista.y + dy); cam.updateMatrixWorld();
}

// ---------- quem anda ----------
const VIZ = {}; for (const t of TRECHOS) for (let i = 1; i < t.length; i++) { (VIZ[t[i]] ||= []).push(t[i - 1]); (VIZ[t[i - 1]] ||= []).push(t[i]); }
function rota(de, ate) { const fila = [de], veio = { [de]: "" }; while (fila.length) { const n = fila.shift(); if (n === ate) break; for (const v of VIZ[n]) if (!(v in veio)) { veio[v] = n; fila.push(v); } } const c = []; for (let n = ate; n; n = veio[n]) c.unshift(n); return c; }
const lote = new Lote(s), tiro = TIRINHO; let relogio = 0; ARTE.then(() => { CASA.montar(s); lote.pronto = true; if (r) r.shadowMap.needsUpdate = true; });
HORTA.colheu = () => tiro.festa();

// ---------- peças de cada fase ----------
function trocarFase(f, anima) {
  fase = f; TERRENOS.fase(f); chao.pintar(f); HORTA.fase(f); let n = 0;
  for (const p of PECAS) {
    const quer = f >= p.de && f <= p.ate; if (quer === !!p.g) continue;
    if (!quer) { s.remove(p.g); p.g.traverse(o => { o.geometry?.dispose(); }); p.g = null; continue; }
    p.g = new T.Group(); p.g.position.set(p.x, 0, p.z); p.passos = p.monta(p.g) || []; s.add(p.g); p.k = anima && !quieto ? -.09 * n++ : 1; if (p.k < 1) p.g.scale.setScalar(.001);
  }
  for (const b of $("fases").children) b.setAttribute("aria-pressed", +b.dataset.fase === f); if (escolhido && escolhido.desde > f) escolhido = null; if (!f) { [tiro.x, tiro.z] = NOS.a; tiro.no = "a"; tiro.caminho = []; }
  if (r) r.shadowMap.needsUpdate = true; ficha(); medir(); if (!escolhido) modo === "toda" ? inteira() : 0;
}
const da = v => Array.isArray(v) ? v[fase] : v;
function ficha() {
  const l = escolhido; for (const b of document.querySelectorAll("[data-modo]")) b.setAttribute("aria-pressed", !l && b.dataset.modo === modo); for (const o of LUGARES) o.placa?.classList.toggle("escolhida", o === l);
  $("ficha").innerHTML = l ? `<div class="linha"><h2>${l.nome}</h2><span class="selo">${da(l.cap)}</span></div><p>${da(l.texto)}</p><p class="cresce">${l.cresce}</p>` : `<h2>${FASES[fase]}</h2><p>${FRASES[fase]}</p>`;
}
for (const l of LUGARES) { l.placa = document.createElement("div"); l.placa.className = "placa"; l.placa.textContent = l.nome; placas.append(l.placa); }
function escolher(l) { if (!l) return verModo(modo); escolhido = l; ficha(); medir(); mirar(l); tiro.vai(rota(tiro.no, PERTO[l.id]), true); }
document.fonts?.ready.then(() => { for (const l of LUGARES) l.larga = 0; });
$("modos").addEventListener("click", e => { const b = e.target.closest("[data-modo]"); if (b) verModo(b.dataset.modo); });
$("fases").addEventListener("click", e => { const b = e.target.closest("[data-fase]"); if (b && +b.dataset.fase !== fase) trocarFase(+b.dataset.fase, true); });

// ---------- dedo ----------
const dedos = new Map(); let mexeu = 0, vel = { x: 0, y: 0 }, pinca = 0;
const noSitio = (x, y) => noChao(vista.x + (x - W / 2) / vista.z, vista.y + (centroVago() - y) / vista.z - .8165 * 15); let lida = false; // `lida` = o dedo está cuidando da horta, e a câmera fica quieta
tela.addEventListener("pointerdown", e => { tela.setPointerCapture?.(e.pointerId); dedos.set(e.pointerId, [e.clientX, e.clientY]); if (dedos.size === 1) { mexeu = 0; lida = vista.z > .24 && !!HORTA.pega(...noSitio(e.clientX, e.clientY)); } else lida = false; vel = { x: 0, y: 0 }; pinca = 0; });
tela.addEventListener("pointermove", e => {
  const a = dedos.get(e.pointerId); if (!a) return; const dx = e.clientX - a[0], dy = e.clientY - a[1]; dedos.set(e.pointerId, [e.clientX, e.clientY]); mexeu += Math.abs(dx) + Math.abs(dy);
  if (dedos.size === 1) { if (mexeu < 8) return; if (lida) { for (let i = 0; i <= 1; i += .25) HORTA.passa(...noSitio(a[0] + dx * i, a[1] + dy * i)); return; } for (const v of [vista, alvo]) { v.x -= dx / vista.z; v.y += dy / vista.z; limitar(v); } alvo.z = vista.z; vel = { x: dx, y: dy }; }
  else { const [p, q] = [...dedos.values()], d = Math.hypot(p[0] - q[0], p[1] - q[1]); if (pinca) { alvo.z = vista.z *= d / pinca; limitar(vista); limitar(alvo); } pinca = d; mexeu = 99; }
});
function solta(e) { if (!dedos.delete(e.pointerId)) return; pinca = 0; if (mexeu < 8 && e.type === "pointerup") return tocar(e.clientX, e.clientY); if (!dedos.size) { alvo.x = vista.x - vel.x * 7 / vista.z; alvo.y = vista.y + vel.y * 7 / vista.z; limitar(alvo); } }
tela.addEventListener("pointerup", solta); tela.addEventListener("pointercancel", solta);
tela.addEventListener("wheel", e => { e.preventDefault(); alvo.z *= Math.exp(-e.deltaY * .0012); limitar(alvo); }, { passive: false });
function tocar(x, y) {
  const vale = LUGARES.filter(l => l.desde <= fase && !(l.perto && vista.z < .3));
  for (const l of vale) { const c = l.placa.getBoundingClientRect(); if (!l.placa.classList.contains("some") && x > c.left - 6 && x < c.right + 6 && y > c.top - 10 && y < c.bottom + 10) return escolher(l); }
  const [px, pz] = noSitio(x, y), p = { x: px, z: pz }; if (vista.z > .24) { if (HORTA.toque(px, pz) || ANIMAIS.toque(px, pz, fase) || PORTAO.toque(px, pz, fase) || RECANTOS.toque(px, pz, fase) || PRODUCAO.toque(px, pz, fase)) return; const [U, V] = naTela(-200, 150, -215), u = vista.x + (x - W / 2) / vista.z, v = vista.y + (centroVago() - y) / vista.z; if (Math.abs(u - U) < 190 && Math.abs(v - V) < 165) { CASA.toque(); return escolher(null); } }
  const l = vale.map(l => [Math.hypot(l.x - p.x, l.z - p.z) * l.zoom, l]).sort((a, b) => a[0] - b[0])[0]; escolher(l[0] < 330 && l[1] !== escolhido ? l[1] : null);
}

// ---------- laço ----------
function desenhar(t, dt, mostra = true) {
  const k = quieto ? 1 : 1 - Math.exp(-dt * 6); for (const c of ["x", "y", "z"]) vista[c] += (alvo[c] - vista[c]) * k; aplicar(); let nasce = false;
  for (const p of PECAS) { if (!p.g) continue; if (p.k < 1) { p.k = Math.min(1, p.k + dt * 1.9); const u = Math.max(0, p.k) - 1; p.g.scale.setScalar(p.k <= 0 ? .001 : 1 + 2.7 * u * u * u + 1.7 * u * u); nasce = true; } if (!quieto || !t) for (const a of p.passos) a(t, dt); }
  const perto = modo === "primeira" && !escolhido && Math.abs(alvo.z - vista.z) < .3 && (() => { const [x, y] = naTela(50, 60, -50); return Math.hypot(alvo.x - x, alvo.y - y) < 60; })();
  for (const l of LUGARES) {
    // a placa nunca fica cortada: encosta na borda enquanto o lugar aparece e some quando ele sai da tela; a banca só tem placa de perto, porque de longe ela é a própria casa
    const [x, y] = l.longe && vista.z < .25 ? naTela(...l.longe) : naTela(l.x, l.y, l.z), px = (x - vista.x) * vista.z + W / 2, py = centroVago() - (y - vista.y) * vista.z, m = (l.larga ||= l.placa.offsetWidth) / 2 + 8;
    l.placa.classList.toggle("some", !!(l.desde > fase || l.soPerto && vista.z < .25 || ["casa", "horta"].includes(l.id) && vista.z > .3 && l !== escolhido || px < -30 || px > W + 30 || perto && !["casa", "horta", "vender", "tiro", "jardim"].includes(l.id)));
    l.placa.style.transform = `translate(${Math.max(m, Math.min(W - m, px)).toFixed(1)}px,${py.toFixed(1)}px) translate(-50%,-50%)`;
  }
  if (!quieto || !t) { for (const p of cenario) p(t, dt); } if (nasce) r.shadowMap.needsUpdate = true; relogio = t; if (!lote.pronto) { if (mostra) r.render(s, cam); return; }
  VENTO.passa(quieto ? 0 : dt); const v = chaoVivo.vento.value, rj = VENTO.rajadas.at(-1), a = rj ? VENTO.t - rj.t : 0; v.set(VENTO.t, rj ? rj.f * Math.min(1, a * 2) : 0, a * 430 - 900, .8);
  tiro.anda(dt, fase, !!escolhido, rota); const w = W / 2 / vista.z, h = H / 2 / vista.z, my = vista.y + (centroVago() - H / 2) / vista.z;
  lote.comeca([vista.x - w, my - h, vista.x + w, my + h]); porVerde(lote); CASA.desenhar(lote, dt); TERRENOS.desenhar(lote, dt); HORTA.desenhar(lote, dt); HORTA.enfeites(lote, fase, dt); VOVO.desenhar(lote, dt); RIO_VIVO.desenhar(lote, t, dt, fase); QUINTAL.desenhar(lote, t, dt, fase, tiro); ANIMAIS.desenhar(lote, t, dt, fase, tiro); PORTAO.desenhar(lote, t, dt, fase, tiro); PRODUCAO.desenhar(lote, t, dt, fase); RECANTOS.desenhar(lote, t, dt, fase, tiro); CARINHO.desenhar(lote, dt); INSETOS.desenhar(lote, t, dt, fase); passarinhos(lote, t, dt, tiro.x, tiro.z); tiro.desenhar(lote, fase); lote.fecha(t); if (mostra) r.render(s, cam);
}
if (!r) { document.body.classList.add("sem3d"); $("reserva").src = "planta.jpg"; }
else {
  trocarFase(1, false); primeira(); Object.assign(vista, alvo); addEventListener("resize", () => { medir(); escolhido ? mirar(escolhido) : modo === "toda" ? inteira() : primeira(); });
  let antes = 0, t = 0; const quadro = agora => { if (!window.__parado) { const dt = Math.min(.05, (agora - antes) / 1000 || .016); antes = agora; t += dt; desenhar(t, dt); } requestAnimationFrame(quadro); }; requestAnimationFrame(quadro);
  window.__planta = { tela: (x, y, z) => { const [u, v] = naTela(x, y, z); return [(u - vista.x) * vista.z + W / 2, centroVago() - (v - vista.y) * vista.z]; }, get pronto() { return !!lote.pronto; }, lote, passo(dt, n = 1) { for (let i = 0; i < n; i++) { t += dt; desenhar(t, dt, i === n - 1); } }, escolher: id => escolher(LUGARES.find(l => l.id === id) || null), verModo, trocarFase, LUGARES, r, cena: s, olhar: (x, z, k) => { const [a, b] = naTela(x, 0, z); Object.assign(alvo, { x: a, y: b, z: k }); Object.assign(vista, alvo); }, onde: () => ({ modo, fase, escolhido: escolhido?.id, vista: { ...vista } }) };
}
}
