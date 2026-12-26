// Protótipo do menu de brincar e de truques. Tudo em 360 x 780, como no jogo.
// É um menu rápido: toca no quintal (ou no palco, ou na Nina), a caixa sobe e o mapa continua à vista.
// ?t=segundos&cena=quintal|palco|nina congela um quadro, para tirar foto.
const W = 360, H = 780, INK = "#5b3417";
const canvas = document.getElementById("c"), cx = canvas.getContext("2d");
const query = new URLSearchParams(location.search);
const FROZEN = query.has("t");
let S = 1, now = 0;

const sheets = [], art = {}, dark = {};
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const lerp = (a, b, t) => a + (b - a) * t;
const span = (t, a, b) => clamp((t - a) / (b - a));
const smooth = t => t * t * (3 - 2 * t);
const outBack = t => 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2;
const outCubic = t => 1 - (1 - t) ** 3;
const TAU = Math.PI * 2;

// ---------- desenho ----------
function resize() {
	const k = Math.min(innerWidth / W, innerHeight / H);
	const dpr = Math.min(devicePixelRatio || 1, 3);
	canvas.style.width = W * k + "px"; canvas.style.height = H * k + "px";
	canvas.width = Math.round(W * k * dpr); canvas.height = Math.round(H * k * dpr);
	S = canvas.width / W;
}
addEventListener("resize", resize);

function pic(name, x, y, h, o = {}) {
	const a = ART[name]; if (!a) return;
	const [sheet, ax, ay, aw, ah, fx, fy] = a, k = h / ah;
	cx.save();
	cx.translate(x, y);
	if (o.rot) cx.rotate(o.rot);
	cx.scale((o.flip ? -1 : 1) * (o.sx ?? 1), o.sy ?? 1);
	if (o.alpha !== undefined) cx.globalAlpha *= o.alpha;
	const px = o.mid ? .5 : fx, py = o.mid ? .5 : fy;
	const src = o.dark ? shade(name) : sheets[sheet];
	cx.drawImage(src, o.dark ? 0 : ax, o.dark ? 0 : ay, aw, ah, -aw * k * px, -ah * k * py, aw * k, ah * k);
	cx.restore();
}
function shade(name) {
	if (dark[name]) return dark[name];
	const [sheet, ax, ay, aw, ah] = ART[name], c = document.createElement("canvas");
	c.width = aw; c.height = ah;
	const d = c.getContext("2d");
	d.drawImage(sheets[sheet], ax, ay, aw, ah, 0, 0, aw, ah);
	d.globalCompositeOperation = "source-atop"; d.fillStyle = "rgba(74,42,18,.72)"; d.fillRect(0, 0, aw, ah);
	return dark[name] = c;
}
const frame = (clip, i, n) => { let k = ((Math.floor(i) % n) + n) % n; while (k > 0 && !ART[clip + "_" + k]) k--; return clip + "_" + k; };
function shadow(x, y, w, a = .22) { cx.fillStyle = `rgba(40,60,10,${a})`; cx.beginPath(); cx.ellipse(x, y, w, w * .24, 0, 0, TAU); cx.fill(); }
function round(x, y, w, h, r) { cx.beginPath(); cx.roundRect(x, y, w, h, r); }
function words(t, x, y, px, color = INK, o = {}) {
	cx.font = `${o.w ?? 600} ${px}px Fredoka, system-ui, sans-serif`;
	cx.textAlign = o.align ?? "center"; cx.textBaseline = "middle"; cx.lineJoin = "round";
	if (o.stroke) { cx.lineWidth = o.stroke; cx.strokeStyle = o.sc ?? INK; cx.strokeText(t, x, y); }
	cx.fillStyle = color; cx.fillText(t, x, y);
}
function heart(x, y, r, a = 1) {
	cx.save(); cx.translate(x, y); cx.scale(r, r); cx.globalAlpha *= a; cx.fillStyle = "#ff5f7e"; cx.strokeStyle = "#fff"; cx.lineWidth = .22;
	cx.beginPath(); cx.moveTo(0, .9); cx.bezierCurveTo(-1.5, -.2, -.8, -1.2, 0, -.45); cx.bezierCurveTo(.8, -1.2, 1.5, -.2, 0, .9); cx.stroke(); cx.fill(); cx.restore();
}
function hearts(t, x, y) { for (let i = 0; i < 3; i++) { const p = span(t, i * .18, i * .18 + 1); if (p > 0 && p < 1) heart(x + (i - 1) * 26 + Math.sin(p * 7 + i) * 5, y - p * 52, 8 * outBack(span(p, 0, .3)), 1 - span(p, .7, 1)); } }
function burst(t, x, y, r = 60, n = 9) { const p = span(t, 0, .65); if (p <= 0 || p >= 1) return; for (let i = 0; i < n; i++) { const a = i / n * TAU + .3, d = outCubic(p) * r; pic("spark", x + Math.cos(a) * d, y + Math.sin(a) * d, 20 * (1 - p), { mid: 1, rot: p * 3 }); } }

// Pose nova do Tiro: todas saem da folha na mesma escala, então o tamanho dele não muda.
const PUP = .325;
const pose = (name, x, y, o = {}) => pic(name, x, y, ART[name][4] * PUP * (o.k ?? 1), o);
const hopOf = (u, a, b) => Math.sin(span(u, a, b) * Math.PI);
const squash = (u, at, len = .22, k = .16) => { const p = Math.sin(span(u, at, at + len) * Math.PI) * k; return { sx: 1 + p, sy: 1 - p }; };

// ---------- as quatro brincadeiras ----------
// Cada quadrinho tem 160 x 124; o chão (pé do Tiro) fica em G.
const CW = 160, CH = 124, G = 108;
const PLAY = {
	ball(t) { // chama a bolinha, pula, agarra e faz festa
		const u = t % 3.6;
		if (u < 1.25) {
			const q = u / 1.25, x = lerp(176, 118, q), y = G - 10 - Math.abs(Math.sin(q * Math.PI * 2.5)) * lerp(78, 46, q);
			shadow(x, G + 1, 11); pic("ball_red", x, y, 31, { mid: 1, rot: -u * 8 });
			shadow(62, G + 1, 40); pose("b0", 62, G + 2, { flip: 0, sy: 1 + Math.sin(u * 16) * .02, rot: Math.sin(u * 16) * .02 });
		} else if (u < 2.15) {
			const j = hopOf(u, 1.3, 2.15), x = lerp(66, 84, span(u, 1.3, 1.8));
			shadow(x, G + 1, 36 - j * 12, .2); pose("b1", x, G + 4 - j * 11, squash(u, 1.25, .16, .2));
			if (u < 1.72) { const q = span(u, 1.25, 1.72); pic("ball_red", lerp(118, 127, q), lerp(G - 50, 20, outCubic(q)), 31, { mid: 1, rot: -u * 8 }); }
			else pic("ball_red", 127, 20 + (u - 1.72) * 26, 31, { mid: 1 });
			burst(u - 1.72, 127, 20, 38, 8);
		} else {
			const h = Math.abs(Math.sin(span(u, 2.3, 3.2) * TAU)) * 9;
			shadow(80, G + 1, 40); pose("b2", 80, G + 2 - h, squash(u, 2.13));
			const roll = span(u, 2.15, 2.6); pic("ball_red", lerp(127, 140, outCubic(roll)), lerp(30, G - 14, Math.min(1, roll * 1.6) ** 2), 31, { mid: 1, rot: roll * 5 });
			hearts(u - 2.35, 78, 40);
		}
	},
	rain(t) { // petiscos caem; ele se estica com o cesto
		const u = t % 3.8, kinds = ["bone", "apple", "carrot", "cheese", "strawberry"];
		const fall = (i, x, at, end, big = 25) => { const p = (u - at) / (end - at); if (p > 0 && p < 1) pic("treat_" + kinds[i], x, lerp(-16, 52, p * (.6 + .4 * p)), big, { mid: 1, rot: p * 5 + i }); };
		for (let i = 0; i < 6; i++) { const p = ((t * .42 + i * .37) % 1); pic("treat_" + kinds[i % 5], [16, 146, 34, 128, 8, 152][i], lerp(-14, 128, p), 17, { mid: 1, rot: t * 2 + i, alpha: .9 }); }
		const lean = u > .9 && u < 2.35;
		if (!lean && u < .9) { fall(0, 80, .1, .8); shadow(80, G + 1, 32); pose("c0", 80, G + 3, { sy: 1 + Math.sin(u * 9) * .02, ...squash(u, .78, .2, .1) }); burst(u - .78, 80, 50, 26, 5); }
		else if (lean) {
			const left = u < 1.62, x = left ? lerp(84, 74, outCubic(span(u, .9, 1.15))) : lerp(74, 92, outCubic(span(u, 1.62, 1.85)));
			fall(1, 44, .8, 1.38); fall(2, 118, 1.5, 2.1);
			shadow(x, G + 1, 30); pose("c1", x, G + 3 - hopOf(u, left ? .9 : 1.62, left ? 1.4 : 2.1) * 6, { flip: !left, k: .97 });
			burst(u - 1.36, 46, 46, 26, 5); burst(u - 2.08, 118, 46, 26, 5);
		} else { const h = Math.abs(Math.sin(span(u, 2.5, 3.4) * TAU)) * 8; shadow(80, G + 1, 36); pose("c2", 80, G + 3 - h, { ...squash(u, 2.35), k: 1.02 }); burst(u - 2.42, 80, 44, 66, 11); hearts(u - 2.6, 80, 36); }
	},
	run(t) { // galope com a pista correndo e a barreira
		const u = t % 2.9, hx = lerp(330, -110, span(u, .5, 2.05));
		for (let i = 0; i < 5; i++) { const p = (t * 2.1 + i * .2) % 1; cx.fillStyle = `rgba(255,255,255,${.6 * Math.sin(p * Math.PI)})`; round(170 - p * 230, [22, 40, 58, 74, 30][i], 34, 3, 1.5); cx.fill(); }
		const j = hopOf(u, .95, 1.62), air = u > .95 && u < 1.62;
		shadow(80, G + 1, 44 - j * 16, .24);
		if (!air) for (let i = 0; i < 3; i++) { const p = (t * 3 + i / 3) % 1; cx.fillStyle = `rgba(255,238,214,${.75 * (1 - p)})`; cx.beginPath(); cx.arc(40 - p * 34, G - 2 - p * 10, 3 + p * 6, 0, TAU); cx.fill(); }
		hurdle(hx, G + 5, 0);
		if (air) pose("r2", 84, G - 2 - j * 20, { rot: lerp(-.12, .14, span(u, .95, 1.62)) });
		else { const k = Math.floor(t * 8) % 2; pose(k ? "r1" : "r0", 82, G + 2 - (k ? 5 : 0), squash(u, 1.6, .18, .12)); }
		hurdle(hx, G + 5, 1);
	},
	air(t) { // agacha, voa e morde o disco
		const u = t % 3.5;
		if (u < 1.05) {
			const q = u / 1.05; shadow(66, G + 1, 40); pose("p0", 66, G + 2, { sy: 1 - Math.sin(u * 15) * .025 - span(u, .85, 1.05) * .1, sx: 1 + span(u, .85, 1.05) * .07 });
			if (q > .25) disk(lerp(196, 128, span(q, .25, 1)), lerp(66, 24, span(q, .25, 1)), t);
		} else if (u < 2.5) {
			const p = span(u, 1.05, 2.5), slow = p < .5 ? .5 * (1 - (1 - 2 * p) ** 2) : .5 + .5 * (2 * p - 1) ** 2, up = Math.sin(slow * Math.PI), x = lerp(62, 96, slow), y = G + 2 - up * 34, got = u > 1.62;
			shadow(x, G + 1, 42 - up * 16, .18);
			if (!got) disk(lerp(128, 134, span(u, 1.05, 1.62)), lerp(24, 26, span(u, 1.05, 1.62)), t);
			pose(got ? "p2" : "p1", x, y, { rot: lerp(-.16, .1, slow) }); burst(u - 1.62, 126, 30, 46, 9);
		} else { const h = Math.abs(Math.sin(span(u, 2.62, 3.4) * TAU)) * 8; shadow(84, G + 1, 40); pose("p2", 84, G + 2 - h, { ...squash(u, 2.48), rot: .1 }); hearts(u - 2.55, 86, 36); }
	},
};
function disk(x, y, t) { // o mesmo disco que ele segura na boca
	cx.save(); cx.translate(x, y); cx.rotate(-.2 + Math.sin(t * 22) * .1); cx.lineWidth = 2;
	const ring = (dy, rx, ry, fill) => { cx.beginPath(); cx.ellipse(0, dy, rx, ry, 0, 0, TAU); cx.fillStyle = fill; cx.fill(); };
	ring(3, 18, 8, "#a51f16"); ring(0, 18, 8, "#ea3a25"); ring(0, 13, 5.4, "#ffc83a"); ring(0, 8.5, 3.4, "#ea3a25"); cx.strokeStyle = "#5e160e"; cx.beginPath(); cx.ellipse(0, 1.5, 18.6, 9.6, 0, 0, TAU); cx.stroke(); cx.restore();
}
function hurdle(x, y, front) { // desenhada em duas metades: o Tiro passa no meio
	cx.save(); cx.translate(x, y); cx.lineCap = "round";
	const post = px => { cx.strokeStyle = "#8a3a1d"; cx.lineWidth = 7; cx.beginPath(); cx.moveTo(px, 0); cx.lineTo(px, -32); cx.stroke(); cx.strokeStyle = "#fff"; cx.lineWidth = 3.6; cx.stroke(); };
	if (!front) post(9); else { post(-9); cx.save(); cx.transform(1, -.32, 0, 1, 0, -27); round(-13, -7, 26, 13, 4); cx.fillStyle = "#8a3a1d"; cx.fill(); round(-11.5, -5.5, 23, 10, 3); cx.fillStyle = "#fff"; cx.fill(); cx.clip(); cx.fillStyle = "#ee4b43"; for (let i = 0; i < 3; i++) cx.fillRect(-13 + i * 10, -8, 5, 16); cx.restore(); }
	cx.restore();
}

// ---------- truques ----------
const arc = (a, b, r = .8, n = 40) => Array.from({ length: n }, (_, i) => { const q = lerp(a, b, i / (n - 1)); return [Math.cos(q) * r, Math.sin(q) * r]; });
const TRICK = {
	sit: { name: "Senta", clip: "sit", color: "#4FB34A", path: [[0, .85], [0, -.85]] },
	paw: { name: "Dá a pata", clip: "paw", color: "#EC3F9B", path: [[-.45, -.8], [-.45, .2], ...arc(Math.PI, 0, .45, 20).map(([x, y]) => [x, .25 - y * -1]), [.45, -.05]] },
	down: { name: "Deita", clip: "down", color: "#2F8BE6", path: [[0, -.85], [0, .85]] },
	talk: { name: "Fala", clip: "talk", color: "#E0453A", path: [[-.85, .35], [-.4, -.45], [0, .35], [.42, -.45], [.85, .35]] },
	roll: { name: "Rola", clip: "roll", color: "#F47A1F", path: arc(-Math.PI / 2, Math.PI * 1.35) },
	jump: { name: "Pula", clip: "jump", color: "#F2B01E", path: [[-.35, .7], [-.35, -.7], null, [.35, .7], [.35, -.7]] },
	spin: { name: "Gira", clip: "spin", color: "#8E55D9", path: arc(-Math.PI / 2, -Math.PI * 2.35) },
};
// Desenha a trilha do gesto até p (0 a 1); devolve a ponta.
function trail(path, x, y, r, p, color, wide, alpha = 1) {
	const runs = [[]]; for (const q of path) q ? runs[runs.length - 1].push(q) : runs.push([]);
	let total = 0; const len = runs.map(run => run.slice(1).map((q, i) => { const d = Math.hypot(q[0] - run[i][0], q[1] - run[i][1]); total += d; return d; }));
	let left = total * p, tip = runs[0][0];
	cx.save(); cx.globalAlpha *= alpha; cx.lineCap = cx.lineJoin = "round";
	for (const pass of [["#fff", wide + 6], [color, wide]]) {
		left = total * p; cx.strokeStyle = pass[0]; cx.lineWidth = pass[1]; cx.beginPath();
		runs.forEach((run, k) => { if (left <= 0) return; cx.moveTo(x + run[0][0] * r, y + run[0][1] * r); run.slice(1).forEach((q, i) => { if (left <= 0) return; const f = Math.min(1, left / len[k][i]); tip = [lerp(run[i][0], q[0], f), lerp(run[i][1], q[1], f)]; cx.lineTo(x + tip[0] * r, y + tip[1] * r); left -= len[k][i]; }); });
		cx.stroke();
	}
	cx.restore(); return [x + tip[0] * r, y + tip[1] * r];
}
const CYCLE = 3.7;
const drawn = t => smooth(span(t % CYCLE, .35, 1.05));
function performs(id, t, x, h, from, y = G) {
	const u = t % CYCLE, clip = "t_" + TRICK[id].clip, again = ["roll", "spin", "jump", "talk"].includes(id), at = (u - 1.25) * 13;
	let now_ = clip + "_0";
	if (at > 0) { if (again) { if (at < 16) now_ = frame(clip, at, 8); } else now_ = u < 2.9 ? frame(clip, Math.min(at, 7), 8) : frame(clip, Math.max(0, 7 - (u - 2.9) * 14), 8); }
	shadow(x, y + 1, h * .36);
	pic(now_, x, y + 2 - hopOf(u, 2.75, 3.15) * (again ? 9 : 0), h * ART[now_][4] / 299, { sy: 1 + Math.sin(t * 3) * .012 });
	const fly = span(u, 1.05, 1.3); if (from && fly > 0 && fly < 1) for (let i = 0; i < 4; i++) { const q = clamp(fly - i * .08); pic("spark", lerp(from[0], x, q), lerp(from[1], y - h * .5, outCubic(q)) - Math.sin(q * 3) * 8, 17 - i * 2, { mid: 1, rot: q * 5 }); }
	if (id === "talk" && u > 1.3 && u < 2.8) { const p = outBack(span(u, 1.3, 1.55)) * (1 - span(u, 2.6, 2.8)); cx.save(); cx.translate(x + 26, 14); cx.scale(p, p); cx.rotate(.1); words("Au au!", 0, 0, 18, "#fff", { w: 700, stroke: 5 }); cx.restore(); }
	burst(u - 1.95, x, y - h * .7, h * .62, 8);
}
const trick = id => t => performs(id, t, 98, 98, [28, 28]);
function show(t) { performs(["sit", "spin", "paw", "jump"][Math.floor(t / CYCLE) % 4], t, 80, 92, null, G - 8); }

// ---------- os três menus ----------
const MENUS = {
	quintal: { say: "Do que vamos brincar?", extra: "ball_red", items: [
		{ name: "Bolinha", bg: "bola", color: "#ee4b43", edge: "#a92a26", stage: PLAY.ball, from: .3 },
		{ name: "Chuva de petiscos", bg: "chuva", color: "#f28a1c", edge: "#a04d05", stage: PLAY.rain, from: 1.0 },
		{ name: "Corrida", bg: "corrida", color: "#2f9be8", edge: "#17588f", stage: PLAY.run, from: .5, slide: 1, lock: "Abre com o leite", still: 1.28 },
		{ name: "Pega no ar!", bg: "pega", color: "#8f59dc", edge: "#553092", stage: PLAY.air, from: 1.5, lock: "Dê o graveto a ele", still: 1.5 }] },
	palco: { say: "Qual truque hoje?", extra: "hat_party", items: [
		{ name: "Senta", bg: "verde", trick: "sit", stars: 3, from: .1 }, { name: "Dá a pata", bg: "girassol", trick: "paw", stars: 1, from: 1 },
		{ name: "Deita", bg: "lavanda", trick: "down", stars: 0, from: 2 }, { name: "Show do Tiro", bg: "palco", color: "#d8433f", edge: "#8d2220", stage: show, from: 1.5 }] },
	nina: { say: "Qual truque hoje?", items: [
		{ name: "Fala", bg: "corrida", trick: "talk", note: "Ele já sabe", from: 1.2 }, { name: "Rola", bg: "verde", trick: "roll", note: "Novo!", from: .2 },
		{ name: "Pula", bg: "girassol", trick: "jump", lock: "Primeiro o Rola", from: 2, still: 1.7 }, { name: "Gira", bg: "lavanda", trick: "spin", lock: "Primeiro o Pula", from: 2.6, still: 1.6 }] },
};
const DARKER = { sit: "#2f7a2b", paw: "#a8246c", down: "#1c5ca0", talk: "#9c2b23", roll: "#ab4f0b", jump: "#a9760c", spin: "#5c3399" };
for (const m of Object.values(MENUS)) for (const it of m.items) if (it.trick) Object.assign(it, { color: TRICK[it.trick].color, edge: DARKER[it.trick], stage: trick(it.trick) });

// A caixa: mesma família da caixa de sementes. Sobe em um quarto de segundo.
const BOX = { x: 4, y: 456, w: 352, h: 318 };
let place = "sitio", menu = "quintal", open = false, changed = -9, opened = 0, locks = false, touched = false;
let drag = 0, going = null, down = -1, squeeze = [0, 0, 0, 0], shake = [-9, -9, -9, -9], poke = { yard: -9, stage: -9, nina: -9, extra: -9, dev: -9 }, trip = null, note = null;
const items = () => MENUS[menu].items, locked = it => it.lock && locks;
const cell = i => [BOX.x + 12 + (i % 2) * (CW + 8), BOX.y + 32 + (i >> 1) * (CH + 18), CW, CH];
const lift = () => { const t = now - changed; return open ? outBack(span(t, 0, .3)) : 1 - smooth(span(t, 0, .2)); };

function openMenu(id) { if (open && id === menu) return; menu = id; open = true; changed = opened = now; drag = 0; touched = true; shake = [-9, -9, -9, -9]; }
function closeMenu() { if (open) { open = false; changed = now; } }

// ---------- o mapa de verdade ----------
function view() { // fechado: enquadramento do jogo; aberto: chega perto sem sair do lugar
	const k = smooth(clamp(lift()));
	if (place === "praca") { const z = lerp(1, 1.22, k); return { z, x: Math.min(0, lerp(0, 180 - 118 * z, k)), y: Math.min(0, lerp(0, 330 - 372 * z, k)), im: "mapa_praca", w: 360 }; }
	const near = menu === "palco" ? [240, 352] : [284, 326], z = lerp(1.25, 1.62, k);
	return { z, x: lerp(180 - 262 * 1.25, 180 - near[0] * z, k), y: lerp(372 - 345 * 1.25, 276 - near[1] * z, k), im: "mapa_sitio", w: 520 };
}
function map() {
	const v = view(); cx.save(); cx.translate(v.x, v.y); cx.scale(v.z, v.z);
	cx.drawImage(art[v.im], 0, 0, v.w, 780);
	if (place === "sitio") {
		const thing = (name, x, y, w, id, on) => { const s = now - poke[id], hop = s > 0 && s < .5 ? Math.sin(s / .5 * Math.PI * 2) * Math.exp(-s * 5) * .2 : 0, live = Math.sin(now * 2.2 + x) * .006; pic(name, x + w / 2, y, w * ART[name][4] / ART[name][3], { sx: 1 - hop * .6, sy: 1 + hop + live }); };
		thing("yard", 214.5, 370.6, 146, "yard"); thing("stage", 160.1, 402.2, 147.3, "stage");
	}
	cx.restore();
}
const onMap = (x, y) => { const v = view(), X = (x - v.x) / v.z, Y = (y - v.y) / v.z; if (place === "praca") return X > 20 && X < 175 && Y > 290 && Y < 440 ? "nina" : ""; if (X > 160 && X < 307 && Y > 300 && Y < 402 && Y > 352 - (X - 160) * .05 - 40 && (Y - 300) > (X - 160) * .28 - 6) return "stage"; if (X > 214 && X < 360 && Y > 258 + Math.max(0, X - 262) * .62 && Y < 371) return "yard"; return ""; };
function hud() {
	const k = clamp(lift());
	if (k < 1) { cx.save(); cx.globalAlpha = 1 - k; cx.drawImage(art.hud_faixa, 0, 13.3 - k * 60, 360, 146.7); cx.restore(); const side = art[place === "praca" ? "hud_lados2" : "hud_lados"]; cx.drawImage(side, 0, 0, 480, 355, -k * 170, 165, 160, 118.3); cx.drawImage(side, 840, 0, 240, 355, 280 + k * 90, 165, 80, 118.3); }
	cx.drawImage(art.hud_canto, 150, 0, 210, 78.7);
}

// ---------- os quadrinhos ----------
function scene(it, i, w, h, grow) {
	const lock = locked(it), t = now - opened + it.from, im = art["bg_" + it.bg], big = Math.max(w / 762, h / 506) * (1.05 + .03 * Math.sin(now * .5 + i));
	if (it.slide && !lock) { const wide = 762 * big, off = (now * 95) % (wide * 2); for (let n = 0; n < 3; n++) { cx.save(); const x = n * wide - off; if (n % 2) { cx.translate(x + wide, 0); cx.scale(-1, 1); } else cx.translate(x, 0); cx.drawImage(im, 0, h - 506 * big, wide + 1, 506 * big); cx.restore(); } }
	else cx.drawImage(im, (w - 762 * big) / 2 + Math.sin(now * .6 + i) * 2, h - 506 * big, 762 * big, 506 * big);
	return () => { const s = Math.min(w / CW, h / CH * 1.02); cx.save(); cx.translate(w / 2, h - (CH - G) * s - grow * h * .24); cx.scale(s, s); cx.translate(-CW / 2, -G); it.stage(lock ? it.still ?? 0 : t); if (it.trick && !grow) disc(it, 28, 28, 19, lock ? 1.1 : t, lock); cx.restore(); };
}
function disc(it, x, y, r, t, lock) {
	const k = TRICK[it.trick], live = lock ? 1 : t % CYCLE < 3.3 ? drawn(t) : 1, u = t % CYCLE;
	cx.fillStyle = "#fff9ea"; cx.strokeStyle = k.color; cx.lineWidth = 3; cx.beginPath(); cx.arc(x, y, r, 0, TAU); cx.fill(); cx.stroke();
	trail(k.path, x, y, r * .6, 1, "#ead9b4", r * .2);
	const tip = trail(k.path, x, y, r * .6, live, k.color, r * .2);
	if (live === 1) arrow(k.path, x, y, r * .6, k.color, r * .2);
	if (!lock && u > .1 && u < 1.2) pic("hand", tip[0] + 7, tip[1] + 11, 25, { mid: 1 });
}
function arrow(path, x, y, r, color, wide) {
	const b = path[path.length - 1], a = path[path.length - 3] ?? path[0], q = Math.atan2(b[1] - (a ?? path[0])[1], b[0] - (a ?? path[0])[0]);
	cx.save(); cx.translate(x + b[0] * r, y + b[1] * r); cx.rotate(q); cx.fillStyle = color; cx.strokeStyle = "#fff"; cx.lineWidth = 1.5; cx.lineJoin = "round";
	cx.beginPath(); cx.moveTo(wide * 1.5, 0); cx.lineTo(-wide * .7, -wide * 1.35); cx.lineTo(-wide * .7, wide * 1.35); cx.closePath(); cx.stroke(); cx.fill(); cx.restore();
}
function padlock(x, y, w, at, seed) {
	const s = now - at, r = s > 0 && s < .6 ? Math.sin(s * 34) * .28 * (1 - s / .6) : Math.sin(now * 1.7 + seed) * .07;
	cx.save(); cx.translate(x, y); cx.rotate(r);
	const h = w * 216 / 168; pic("lock_bow", 0, -2 - (s > 0 && s < .6 ? Math.abs(Math.sin(s * 17)) * 4 : 0), h, { mid: 1 }); pic("lock_body", 0, 0, h, { mid: 1 });
	cx.restore();
}
function card(i) {
	const it = items()[i], lock = locked(it), [x, y, w, h] = cell(i), since = now - opened - .05 - i * .035;
	if (since < 0) return;
	const away = going ? smooth(span(now - going.at, 0, .16)) : 0; if (going && going.i === i) return;
	const s = now - shake[i], jolt = s > 0 && s < .4 ? Math.sin(s * 50) * 5 * (1 - s / .4) : 0, k = outBack(span(since, 0, .28)) * (1 - squeeze[i] * .07) * (1 - away * .3);
	cx.save(); cx.globalAlpha = 1 - away; cx.translate(x + w / 2 + jolt, y + h / 2); cx.scale(k, k); cx.translate(-w / 2, -h / 2);
	round(-1, 5, w + 2, h + 3, 21); cx.fillStyle = "rgba(60,28,8,.35)"; cx.fill();
	round(0, 4, w, h, 20); cx.fillStyle = lock ? "#5d4f63" : it.edge; cx.fill();
	round(0, 0, w, h, 20); cx.fillStyle = lock ? "#b9aebd" : "#fff"; cx.fill();
	cx.save(); round(3, 3, w - 6, h - 6, 17); cx.clip(); cx.translate(3, 3); const acts = scene(it, i, w - 6, h - 6, 0); cx.translate(-3, -3);
	const fade = cx.createLinearGradient(0, h - 46, 0, h - 3); fade.addColorStop(0, it.color + "00"); fade.addColorStop(1, it.color); 
	if (lock) { cx.translate(3, 3); acts(); cx.translate(-3, -3); }
	cx.fillStyle = fade; if (lock) { cx.globalCompositeOperation = "saturation"; cx.globalAlpha *= .55; cx.fillStyle = "#777"; cx.fillRect(0, 0, w, h); cx.globalAlpha /= .55; cx.globalCompositeOperation = "source-over"; cx.fillStyle = "rgba(52,34,82,.44)"; cx.fillRect(0, 0, w, h); }
	else cx.fillRect(0, h - 46, w, 46);
	cx.restore();
	if (!lock) { // a cabeça pode sair por cima do quadrinho; os lados, não
		cx.save(); cx.beginPath(); cx.roundRect(3, 3, w - 6, h - 6, 17); cx.rect(12, -16, w - 24, 36); cx.clip(); cx.translate(3, 3); acts(); cx.restore();
		cx.save(); round(3, 3, w - 6, h - 6, 17); cx.clip(); cx.globalAlpha *= .9; cx.fillStyle = fade; cx.fillRect(0, h - 30, w, 30);
		const glint = ((now - i * .6) % 4.6) / .7; if (glint > 0 && glint < 1) { cx.fillStyle = "rgba(255,255,255,.28)"; cx.translate(lerp(-40, w + 40, glint), h / 2); cx.rotate(.4); cx.fillRect(-10, -120, 20, 240); } cx.restore();
	}
	const px = it.name.length > 13 ? 16.5 : 20, wall = { w: 700, stroke: 5, sc: lock ? "#43364a" : it.edge };
	if (lock) { padlock(w / 2, h * .4, 40, shake[i], i); words(it.name, w / 2, h - 33, 18, "#fff", wall); words(it.lock, w / 2, h - 14, 13, "#fff", { stroke: 3.5, sc: "#43364a" }); }
	else words(it.name, w / 2, h - 16, px, "#fff", wall);
	if (it.stars !== undefined && !lock) for (let n = 0; n < 3; n++) { const on = n < it.stars; pic("star", w - 58 + n * 21, 15, 20, { mid: 1, dark: !on, alpha: on ? 1 : .55, rot: on ? Math.sin(now * 2 + n) * .08 : 0 }); }
	if (it.note && !lock) { const fresh = it.note === "Novo!", nw = fresh ? 58 : 86, b = fresh ? 1 + Math.sin(now * 5) * .05 : 1; cx.save(); cx.translate(w - nw / 2 - 4, 12); cx.scale(b, b); round(-nw / 2, -11, nw, 22, 11); cx.fillStyle = fresh ? "#ffd84a" : "#fff9ea"; cx.fill(); cx.lineWidth = 2; cx.strokeStyle = INK; cx.stroke(); words(it.note, 0, 1, 13); cx.restore(); }
	cx.restore();
}
function box() {
	const k = lift(); if (k <= 0 && !open) return;
	const dip = (1 - k) * 350 + drag + (going ? smooth(span(now - going.at, .05, .3)) * (now - going.at > 2.3 ? 1 - smooth(span(now - going.at, 2.3, 2.6)) : 1) * 350 : 0);
	if (menu === "nina") bust(k, dip);
	cx.save(); cx.translate(0, dip);
	const im = art.caixa, c = 72, f = 1 / 3, inner = BOX.h - c * 2 * f; // só o miolo estica
	cx.drawImage(im, 0, 0, 1056, c, BOX.x, BOX.y, BOX.w, c * f); cx.drawImage(im, 0, c, 1056, 828 - 2 * c, BOX.x, BOX.y + c * f - .3, BOX.w, inner + .6); cx.drawImage(im, 0, 828 - c, 1056, c, BOX.x, BOX.y + BOX.h - c * f, BOX.w, c * f);
	for (let i = 0; i < 4; i++) if (i !== down) card(i); if (down >= 0) card(down);
	const say = MENUS[menu].say; cx.font = "600 17px Fredoka"; const tw = cx.measureText(say).width + 34, mid = MENUS[menu].extra ? 180 : 168;
	cx.save(); cx.translate(mid, BOX.y + 3); const p = outBack(span(now - opened, .1, .34)); cx.scale(p, p); round(-tw / 2, -17, tw, 34, 17); cx.fillStyle = "#fff3d3"; cx.fill(); round(-tw / 2 + 3, -14, tw - 6, 28, 14); cx.fillStyle = "#6e3b1a"; cx.fill(); words(say, 0, 1, 17, "#fff6df"); cx.restore();
	pic("close", 338, BOX.y + 2, 40, { mid: 1 });
	if (MENUS[menu].extra) { const s = now - poke.extra, b = 1 + (s > 0 && s < .4 ? Math.sin(s / .4 * Math.PI) * .2 : 0); cx.save(); cx.translate(24, BOX.y + 2); cx.scale(b, b); cx.beginPath(); cx.arc(0, 0, 20, 0, TAU); cx.fillStyle = "#6e3b1a"; cx.fill(); cx.beginPath(); cx.arc(0, 0, 17.5, 0, TAU); cx.fillStyle = "#fff6df"; cx.fill(); pic(MENUS[menu].extra, 0, 0, 25, { mid: 1, rot: Math.sin(now * 2.2) * .14 }); cx.restore(); }
	cx.restore();
}
function bust(k, dip) { // a Nina atrás da caixa, falando
	const u = (now - opened) % 6, clap = u > 3 && u < 4.2, joy = going, one = joy ? "nina_3" : clap ? "nina_2" : u < 1.4 || u > 5 ? "nina_1" : "nina_0";
	pic(one, 268, BOX.y + 96 + dip * .8 - (clap ? Math.abs(Math.sin(u * 11)) * 4 : 0), 262 * ART[one][4] / 494, { sy: 1 + Math.sin(now * 2.6) * .008 });
	const p = open ? outBack(span(now - opened, .22, .46)) : 1 - span(now - changed, 0, .1); if (p <= 0 || going) return;
	cx.save(); cx.translate(200, BOX.y - 78 + Math.sin(now * 2) * 1.5); cx.scale(p, p); cx.beginPath(); cx.roundRect(-178, -32, 158, 62, 22); cx.moveTo(-22, -10); cx.quadraticCurveTo(-8, -10, 6, -18); cx.quadraticCurveTo(-4, 4, -22, 10);
	cx.strokeStyle = INK; cx.lineWidth = 5; cx.lineJoin = "round"; cx.stroke(); cx.fillStyle = "#fffaf0"; cx.fill(); words("Escolhe um que", -99, -11, 17); words("eu ensino!", -99, 11, 17); cx.restore();
}
// O quadrinho tocado cresce até virar o jogo.
function grown() {
	const t = now - going.at, it = items()[going.i], back = smooth(span(t, 2.3, 2.6)), p = smooth(span(t, .02, .36)) - back, [x, y, w, h] = cell(going.i);
	const pop = hopOf(t, 0, .2) * 5, X = lerp(x, 0, p) - pop, Y = lerp(y, 0, p) - pop, A = lerp(w, W, p) + pop * 2, B = lerp(h, H, p) + pop * 2;
	round(X, Y, A, B, 20 * (1 - p)); cx.fillStyle = "#fff"; cx.fill();
	cx.save(); round(X + 3 * (1 - p), Y + 3 * (1 - p), A - 6 * (1 - p), B - 6 * (1 - p), 17 * (1 - p)); cx.clip(); cx.translate(X, Y); scene(it, going.i, A, B, p)(); cx.restore();
	const q = outBack(span(t, .34, .6)) * (1 - span(t, 2.1, 2.3));
	cx.save(); cx.translate(180, 170); cx.scale(q, q); words(it.name, 0, 0, it.name.length > 13 ? 34 : 46, "#fff", { w: 700, stroke: 10, sc: it.edge }); words("aqui a partida começa", 0, 42, 17, "#fff", { stroke: 5, sc: it.edge }); cx.restore();
	if (t > 2.6) { going = null; opened = now - 5; }
}
function hint() { // a mãozinha mostra onde tocar, só enquanto ninguém tocou
	if (open || touched || now - changed < 1) return; const v = view(), p = (now * .75) % 1, tap = hopOf(p, .35, .6), q = place === "praca" ? [92, 382] : [290, 335];
	const x = v.x + q[0] * v.z, y = v.y + q[1] * v.z; if (p > .5) { cx.strokeStyle = `rgba(255,255,255,${1 - span(p, .5, .95)})`; cx.lineWidth = 4; cx.beginPath(); cx.arc(x, y, 8 + span(p, .5, .95) * 26, 0, TAU); cx.stroke(); }
	pic("hand", x + 14, y + 20 - tap * 8, 46, { mid: 1 });
}
function toast() { if (!note) return; const t = now - note.at, p = outBack(span(t, 0, .25)) * (1 - span(t, 1.9, 2.1)); if (t > 2.1) { note = null; return; } cx.font = "600 15px Fredoka"; const w = cx.measureText(note.text).width + 36; cx.save(); cx.translate(180, open ? BOX.y - 44 : 660); cx.scale(p, p); round(-w / 2, -18, w, 36, 18); cx.fillStyle = "#fff9ea"; cx.fill(); cx.lineWidth = 2.5; cx.strokeStyle = INK; cx.stroke(); words(note.text, 0, 1, 15); cx.restore(); }
function draw() {
	cx.setTransform(S, 0, 0, S, 0, 0); cx.imageSmoothingEnabled = true; cx.imageSmoothingQuality = "high";
	map(); hud(); cx.drawImage(art.hud_abas, 0, 660 + clamp(lift()) * 130, 360, 120); box(); hint(); if (going) grown(); toast();
	if (trip) { const t = now - trip.at, a = Math.sin(span(t, 0, .5) * Math.PI); if (t >= .25 && !trip.done) { trip.done = true; place = place === "sitio" ? "praca" : "sitio"; menu = place === "praca" ? "nina" : "quintal"; touched = false; changed = -9; } cx.fillStyle = `rgba(255,253,244,${Math.min(1, a * 1.15)})`; cx.fillRect(0, 0, W, H); if (t > .5) trip = null; }
}
let last = 0;
function step(ms) {
	const dt = Math.min(.05, (ms - last) / 1000 || 0); last = ms; now += dt;
	for (let i = 0; i < 4; i++) squeeze[i] += ((i === down ? 1 : 0) - squeeze[i]) * (1 - Math.exp(-dt * 24));
	if (!start && drag > 0) drag = Math.max(0, drag - dt * 900);
	draw(); if (!FROZEN) requestAnimationFrame(step);
}

// ---------- dedo ----------
let start = null;
const spot = e => { const r = canvas.getBoundingClientRect(); return [(e.clientX - r.left) / r.width * W, (e.clientY - r.top) / r.height * H]; };
const under = (x, y) => [0, 1, 2, 3].find(i => { const [a, b, w, h] = cell(i); return x > a - 4 && x < a + w + 4 && y > b - 8 && y < b + h + 8; }) ?? -1;
canvas.addEventListener("pointerdown", e => { if (going || trip) return; start = spot(e); if (open) down = under(...start); });
canvas.addEventListener("pointermove", e => { if (!start || !open) return; const q = spot(e), dy = q[1] - start[1]; if (start[1] > BOX.y - 20 && dy > 10) { drag = dy; down = -1; } else if (down >= 0 && under(...q) !== down) down = -1; });
canvas.addEventListener("pointercancel", () => { down = -1; start = null; });
addEventListener("pointerup", () => {
	if (!start) return; const [x, y] = start, was = down, pulled = drag; down = -1; start = null;
	if (pulled > 60) { closeMenu(); drag = 0; return; } if (pulled > 10) return;
	if (x > 155 && x < 197 && y < 54) { locks = !locks; note = { at: now, text: locks ? "Mostrando como fica trancado" : "Tudo destrancado" }; return; }
	if (open && y > BOX.y - 20) {
		if (x > 312 && y < BOX.y + 26) closeMenu();
		else if (x < 50 && y < BOX.y + 26 && MENUS[menu].extra) { poke.extra = now; note = { at: now, text: menu === "quintal" ? "Aqui ficam as suas bolinhas" : "Aqui ficam os chapéus dele" }; }
		else if (was >= 0) { if (locked(items()[was])) shake[was] = now; else going = { at: now, i: was }; }
		return;
	}
	if (!open && x < 160 && y > 170 && y < 235) { trip = { at: now, done: false }; return; }
	const hit = onMap(x, y);
	if (hit) { poke[hit] = now; const id = { yard: "quintal", stage: "palco", nina: "nina" }[hit]; if (open && id === menu) closeMenu(); else openMenu(id); } else closeMenu();
});

async function boot() {
	const get = src => new Promise((ok, no) => { const im = new Image(); im.onload = () => ok(im); im.onerror = no; im.src = src; });
	const names = ["bg_bola", "bg_chuva", "bg_corrida", "bg_pega", "bg_verde", "bg_girassol", "bg_lavanda", "bg_palco", "mapa_sitio", "mapa_praca", "caixa", "hud_canto", "hud_faixa", "hud_lados", "hud_lados2", "hud_abas"];
	const all = await Promise.all([...Array(SHEETS).keys()].map(i => get(`atlas_${i}.webp`)).concat(names.map(n => get(n + ".webp"))));
	all.slice(0, SHEETS).forEach(im => sheets.push(im)); names.forEach((n, i) => art[n] = all[SHEETS + i]);
	try { await document.fonts.load("700 30px Fredoka"); } catch (e) { /* segue com a fonte do aparelho */ }
	resize(); const wait = document.getElementById("wait"); wait.style.opacity = 0; setTimeout(() => wait.remove(), 300);
	if (FROZEN) {
		const c = query.get("cena"); locks = query.has("trancado"); changed = opened = 0; if (c) { if (c === "nina") place = "praca"; menu = c; open = true; touched = true; poke[{ quintal: "yard", palco: "stage", nina: "nina" }[c]] = 0; } else { changed = -9; if (query.has("praca")) { place = "praca"; menu = "nina"; } }
		if (query.has("vai")) going = { at: +query.get("vai"), i: +(query.get("sel") ?? 0) }; now = +query.get("t"); draw(); document.title = "pronto"; window.shot = t => { now = t; draw(); }; return;
	}
	changed = -9; requestAnimationFrame(ms => { last = ms; step(ms); });
}
boot();
