// Protótipo dos menus de brincar e de truques. Tudo em 360 x 780, como no jogo.
// Quatro quadros grandes e vivos na tela: tocar num deles já começa.
// ?t=segundos&menu=nina congela um quadro, para tirar foto.
const W = 360, H = 780, TABS = 697, G = 470, INK = "#5b3417";
const canvas = document.getElementById("c"), cx = canvas.getContext("2d");
const query = new URLSearchParams(location.search);
const FROZEN = query.has("t");
let S = 1, now = 0;

const sheets = [], bg = {}, dark = {};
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
function tiro(name, x, y, h, o = {}) { shadow(x, G + 3, h * .3 * (1 - clamp((G - y) / 260)), .24); pic(name, x, y, h, o); }

// ---------- as brincadeiras, em miniatura ----------
const PLAY = {
	ball(t) {
		const u = t % 5.2;
		const bx = lerp(180, 318, outCubic(span(u, .1, 1.35))), fly = span(u, .1, .85), hop = span(u, .85, 1.25);
		const by = fly < 1 ? lerp(560, G - 14, fly) - Math.sin(fly * Math.PI) * 170 : G - 14 - Math.sin(hop * Math.PI) * 26;
		if (u < 1.62) { shadow(bx, G + 3, 12); pic("ball_red", bx, by, 34, { mid: 1, rot: u * 9 }); }
		if (u < .45) tiro("tiro_ready", 104, G, 104, { sy: 1 - .06 * Math.sin(u * 14) });
		else if (u < 1.6) { const x = lerp(104, 272, smooth(span(u, .45, 1.6))); tiro(frame("run", u * 15, 6), x, G, 106, { flip: 1 }); dust(u, x - 46); }
		else if (u < 2.75) { const x = lerp(272, 180, smooth(span(u, 1.72, 2.75))); tiro(frame("carry", u * 13, 6), x, G, 106, { flip: u > 1.74, sy: 1 - .1 * Math.sin(span(u, 1.6, 1.8) * Math.PI) }); }
		else if (u < 4.25) { const h = Math.abs(Math.sin(span(u, 2.85, 3.85) * TAU)) * 26; tiro("tiro_ball", 180, G - h, 122, { sy: 1 + h * .002 }); hearts(u - 2.9, 180, G - 128); }
		else { const p = span(u, 4.3, 5.2); tiro(frame("run", u * 14, 6), lerp(180, 104, smooth(p)), G, 106); pic("ball_red", 188 + p * 10, G - 14 + p * 130, 34, { mid: 1, rot: p * 6 }); }
	},
	catch(t) {
		const T = 6.4, u = t % T, drops = [[.5, 92, "bone"], [1.35, 236, "apple"], [2.2, 150, "carrot"], [3.05, 268, "cheese"], [3.9, 180, "strawberry"]];
		pic("r_branch", 180, 326, 112);
		let sx = 180; for (const [i, d] of drops.entries()) { const from = i ? drops[i - 1] : [-.6, 180]; if (u >= from[0]) sx = lerp(from[1], d[1], smooth(span(u, from[0] + .15, d[0] - .05))); }
		if (u > 3.95) sx = 180;
		const moving = drops.some((d, i) => u > (i ? drops[i - 1][0] : -.6) + .15 && u < d[0] - .05), back = drops.find(d => u < d[0]);
		pic(moving ? frame("sq", u * 16, 8) : "r_squirrel_drop", sx, 296 + (moving ? 0 : Math.sin(u * 9) * 2), 60, { flip: back && back[1] < sx });
		let x = 180, run = false, dir = 1;
		for (const [i, d] of drops.entries()) { const a = i ? drops[i - 1][0] + .8 : -.4, b = d[0] + .66, from = i ? drops[i - 1][1] : 180; if (u >= a) { x = lerp(from, d[1], smooth(span(u, a, b))); run = u < b; dir = d[1] > from ? 1 : -1; } }
		const done = u > 4.85, hop = done ? Math.abs(Math.sin(span(u, 4.95, 6.1) * TAU)) * 22 : 0;
		tiro(done && hop > 2 ? "r_tiro_joy" : run ? frame("rain_run", u * 15, 8) : "r_tiro_idle_0", x, G - hop, 118, { flip: dir < 0 && run });
		const top = G - 108 - hop, sway = run ? Math.sin(u * 13) * 2 * dir : 0;
		pic("r_basket_straw", x + sway, top + 8, 30);
		drops.forEach((d, i) => {
			const land = d[0] + .8, slot = top - 8 - i * 17;
			if (u > d[0] && u < land) { const p = span(u, d[0], land); pic("r_treat_" + d[2], d[1], lerp(296, slot, p * p), 27, { mid: 1, rot: p * 4 }); }
			else if (u >= land && u < 5.9) pic("r_treat_" + d[2], x + sway * (1 + i * .8), slot, 27 * (1 - span(u, 5.6 + i * .04, 5.9)), { mid: 1, rot: Math.sin(i * 9) * .25, sy: 1 - .3 * Math.sin(span(u, land, land + .25) * Math.PI) });
			if (u > land) burst(u - land, d[1], slot, 26, 5);
		});
		if (done) burst(u - 5, 180, top - 40, 80, 11);
	},
	run(t) {
		const T = 5.6, u = t % T, road = p => { const q = p ** 1.7; return { y: lerp(300, G + 40, q), s: lerp(.24, 1.12, q) }; };
		const X = (lane, p) => 180 + lane * 104 * road(p).s;
		cx.save(); cx.beginPath(); cx.rect(0, 300, W, 330); cx.clip();
		for (let i = 0; i < 9; i++) { const a = (i + t * 4.2 % 1) / 9, b = a + .055, A = road(a * 1.25), B = road(b * 1.25); cx.fillStyle = "rgba(255,255,190,.2)"; cx.beginPath(); cx.moveTo(180 - 165 * A.s, A.y); cx.lineTo(180 + 165 * A.s, A.y); cx.lineTo(180 + 165 * B.s, B.y); cx.lineTo(180 - 165 * B.s, B.y); cx.fill(); }
		cx.restore();
		const letters = [[.95, -1, "t"], [1.85, 1, "i"], [2.95, 0, "r"], [3.85, -1, "o"]], mud = [[1.85, -1], [2.45, 0], [3.85, 1]];
		const far = .84, seen = 1.5;
		const things = [...letters.map(l => ({ at: l[0], lane: l[1], pic: "letter_" + l[2], h: 46, up: 24, take: 1 })), ...mud.map(m => ({ at: m[0], lane: m[1], pic: "mud", h: 40, up: 0 }))];
		things.sort((a, b) => b.at - a.at);
		for (const o of things) { const p = far * (1 - (o.at - u) / seen); if (p <= 0 || p > 1.25 || (o.take && u > o.at)) continue; const r = road(p); if (o.take) shadow(X(o.lane, p), r.y + 4, 20 * r.s); pic(o.pic, X(o.lane, p), r.y + (o.take ? -8 * r.s + Math.sin(u * 7) * 3 : 10 * r.s), o.h * r.s, {}); }
		const lane = lerp(lerp(lerp(0, -1, smooth(span(u, .4, .75))), 1, smooth(span(u, 1.2, 1.6))), 0, smooth(span(u, 2.0, 2.3))) + lerp(0, -1, smooth(span(u, 3.2, 3.6))) + lerp(0, 1, smooth(span(u, 4.2, 4.6)));
		const jump = Math.sin(span(u, 2.25, 2.72) * Math.PI) * 58, x = X(lane, far), end = u > 4.35, spin = Math.sin(span(u, 4.55, 5.3) * Math.PI) * 46;
		tiro(end && u < 5.35 ? "tiro_leap" : jump > 3 ? "back_0" : frame("back", u * 13, 6), x, G + 6 - jump - spin, 112);
		letters.forEach((l, i) => { const got = span(u, l[0], l[0] + .3), sx = 180 + (i - 1.5) * 42, wave = end ? Math.sin(span(u, 4.4 + i * .08, 4.8 + i * .08) * Math.PI) * 12 : 0; cx.fillStyle = "rgba(91,52,23,.32)"; round(sx - 17, 255, 34, 34, 8); cx.fill(); if (got > 0) { const p = outCubic(got); pic("letter_" + l[2], lerp(X(l[1], far), sx, p), lerp(G - 30, 272, p) - wave, lerp(48, 36, p), { mid: 1 }); burst(u - l[0] - .25, sx, 272, 28, 6); } });
		if (end) burst(u - 4.6, x, G - 90, 90, 12);
	},
	air(t) {
		const T = 4.8, u = t % T, up = outBack(span(u, .15, .5)) - smooth(span(u, 1.2, 1.5)), swing = lerp(-.7, .35, smooth(span(u, .5, .72)));
		pic("grandma_arm", 66, G + 22 - up * 62, 92, { rot: swing * up });
		const fly = span(u, .66, 1.55), fx = lerp(86, 214, fly), fy = lerp(G - 120, G - 196, Math.sin(fly * Math.PI / 2)) - Math.sin(fly * Math.PI) * 34;
		const j = Math.sin(span(u, 1.22, 1.98) * Math.PI), ty = G - j * 86, got = u > 1.55 && u < 3.7;
		const ring = span(u, .8, 1.1) * (1 - span(u, 1.6, 1.75));
		if (ring > 0) { cx.save(); cx.globalAlpha = ring; cx.strokeStyle = "#ffd84a"; cx.lineWidth = 5; cx.setLineDash([12, 8]); cx.lineDashOffset = -t * 40; cx.beginPath(); cx.arc(214, G - 192, 32 + Math.sin(t * 10) * 2, 0, TAU); cx.stroke(); cx.restore(); }
		pic("bush", 58, G + 22, 88, { sx: 1 + Math.sin(u * 6) * .012 });
		const cheer = got && u > 2.1 ? Math.abs(Math.sin(span(u, 2.3, 3.3) * TAU)) * 20 : 0, crouch = Math.sin(span(u, 1.02, 1.24) * Math.PI) * .16 + Math.sin(span(u, 1.98, 2.2) * Math.PI) * .14;
		const pose = u > 1.22 && u < 1.98 ? "tiro_leap" : u < 1.22 ? "tiro_ready" : cheer > 3 ? "tiro_leap" : frame("catch", u * 8, 6);
		tiro(pose, 214, ty - cheer, 116, { sy: 1 - crouch, sx: 1 + crouch * .7 });
		if (u > .5 && !got && u < 1.6) pic("frisbee", fx, fy, 27, { mid: 1, rot: -.25 + Math.sin(u * 20) * .12 });
		if (got) pic("frisbee", 214, ty - cheer - 58, 27, { mid: 1, rot: .1 });
		if (u >= 3.7) { const p = span(u, 3.7, 4.4); if (p < 1) pic("frisbee", lerp(214, 66, p), lerp(G - 60, G - 40, p) - Math.sin(p * Math.PI) * 120, 27, { mid: 1, rot: p * 5 }); }
		burst(u - 1.56, 214, G - 192, 62, 9); hearts(u - 2.3, 214, G - 128);
	},
};
function dust(u, x) { for (let i = 0; i < 3; i++) { const p = (u * 3 + i / 3) % 1; cx.fillStyle = `rgba(255,250,215,${.6 * (1 - p)})`; cx.beginPath(); cx.arc(x - p * 26, G - 3 - p * 10, 3 + p * 7, 0, TAU); cx.fill(); } }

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
// O dedo desenha o gesto no disco do canto; daí sai um brilho e o Tiro faz o truque.
const drawn = t => smooth(span(t % CYCLE, .35, 1.05));
function performs(id, t, x, h, from) {
	const k = TRICK[id], u = t % CYCLE, clip = "t_" + k.clip;
	const again = id === "roll" || id === "spin" || id === "jump" || id === "talk", at = (u - 1.3) * 12;
	let pose = clip + "_0";
	if (at > 0) { if (again) { if (at < 16) pose = frame(clip, at, 8); } else pose = u < 2.9 ? frame(clip, Math.min(at, 7), 8) : frame(clip, Math.max(0, 7 - (u - 2.9) * 14), 8); }
	shadow(x, G + 3, h * .34);
	const hop = Math.sin(span(u, 2.75, 3.15) * Math.PI) * (again ? 16 : 0);
	pic(pose, x, G - hop, h * ART[pose][4] / 299, { sy: 1 + Math.sin(t * 3) * .012 });
	const fly = span(u, 1.05, 1.32); if (from && fly > 0 && fly < 1) for (let i = 0; i < 5; i++) { const q = clamp(fly - i * .07); pic("spark", lerp(from[0], x, q) + Math.sin(q * 8) * 10, lerp(from[1], G - h * .5, outCubic(q)), 28 - i * 3, { mid: 1, rot: q * 5 }); }
	if (id === "talk" && u > 1.35 && u < 2.8) { const p = outBack(span(u, 1.35, 1.6)) * (1 - span(u, 2.6, 2.8)); cx.save(); cx.translate(x + h * .1, G - h * 1.14); cx.scale(p, p); cx.rotate(.1); words("Au au!", 0, 0, 34, "#fff", { stroke: 9 }); cx.restore(); }
	burst(u - 2.0, x, G - h * .7, h * .7, 9);
}
const trickStage = id => t => performs(id, t, 196, 150, [96, G - 176]);
function showStage(t) {
	const list = ["sit", "spin", "paw", "jump"], id = list[Math.floor(t / CYCLE) % 4], u = t % CYCLE, cheer = u > 1.8 && u < 3.3, f = cheer ? Math.floor(u * 7) % 4 : 0;
	performs(id, t, 180, 132);
	pic("bloblo_" + f, 58, G + 62, 168); pic("lais_" + f, 304, G + 62 - (cheer ? Math.abs(Math.sin(u * 8)) * 10 : 0), 168);
}

// ---------- os três menus ----------
// view = [centro, largura] do pedaço de cena que aparece no quadro.
const MENUS = {
	quintal: { bg: "yard", sign: "Sítio", say: ["Vamos", "brincar!"], extra: "ball_red", top: 166, items: [
		{ name: "Bolinha", color: "#ee4b43", edge: "#a92a26", stage: PLAY.ball, view: [198, 236], from: 2.9 },
		{ name: "Chuva de petiscos", color: "#f28a1c", edge: "#ad5708", stage: PLAY.catch, view: [180, 232], from: 1.2 },
		{ name: "Corrida", color: "#2f9be8", edge: "#1a62a0", stage: PLAY.run, view: [180, 240], from: 1.1, lock: "Abre com o leite", still: 1.55 },
		{ name: "Pega no ar!", color: "#8f59dc", edge: "#5c3399", stage: PLAY.air, view: [148, 236], from: 1.3, lock: "Dê o graveto a ele", still: 1.5 }] },
	truques: { bg: "aula", sign: "Sítio", say: ["Qual", "truque?"], extra: "hat_party", top: 166, items: [
		{ name: "Senta", trick: "sit", stars: 3, from: 0 }, { name: "Dá a pata", trick: "paw", stars: 1, from: .9 }, { name: "Deita", trick: "down", stars: 0, from: 1.9 },
		{ name: "Show do Tiro", color: "#d8433f", edge: "#952420", stage: showStage, bg: "show", view: [180, 344], from: 1.2 }] },
	nina: { bg: "praca", sign: "Praça", say: ["Qual truque", "hoje?"], top: 272, items: [
		{ name: "Fala", trick: "talk", note: "Ele já sabe", from: 1.2 }, { name: "Rola", trick: "roll", note: "Novo!", from: 0 },
		{ name: "Pula", trick: "jump", lock: "Primeiro o Rola", from: 0 }, { name: "Gira", trick: "spin", lock: "Primeiro o Pula", from: 0 }] },
};
const DARKER = { sit: "#2f7a2b", paw: "#a8246c", down: "#1c5ca0", talk: "#9c2b23", roll: "#ab4f0b", jump: "#a9760c", spin: "#5c3399" };
for (const m of Object.values(MENUS)) for (const it of m.items) if (it.trick) Object.assign(it, { color: TRICK[it.trick].color, edge: DARKER[it.trick], stage: trickStage(it.trick), view: [180, 226] });
const NAMES = [["quintal", "Quintal"], ["truques", "Truques"], ["nina", "Nina"]];
const BAND = 44, SPOT = 864;   // altura da faixa do nome; linha do chão nas pinturas (800 de largura)
let menu = query.get("menu") ?? "quintal", opened = 0, open = query.has("aberto"), touched = false;
let iris = null, going = null, down = -1, squeeze = [0, 0, 0, 0], shake = [-9, -9, -9, -9];
const items = () => MENUS[menu].items, locked = it => it.lock && !open;
function place(i) { const top = MENUS[menu].top, h = (687 - top - 10) / 2; return [9 + (i % 2) * 176, top + (i >> 1) * (h + 10), 166, h]; }

function goMenu(id) { if (id !== menu && !iris) iris = { at: now, to: id, done: false }; }
function tapCard(i) { touched = true; if (locked(items()[i])) shake[i] = now; else going = { at: now, i }; }

// Fundo da página: a mesma pintura, embaçada (desenhada uma vez, bem pequena).
const soft = {};
function haze(name) {
	if (!soft[name]) { const c = soft[name] = document.createElement("canvas"); c.width = 45; c.height = 98; const d = c.getContext("2d"); d.imageSmoothingQuality = "high"; d.drawImage(bg[name], 0, 0, 45, 98); d.fillStyle = "rgba(255,252,226,.3)"; d.fillRect(0, 0, 45, 98); }
	return soft[name];
}
// A cena viva dentro de um retângulo; `grow` de 0 (quadro) a 1 (tela inteira).
function scene(it, i, x, y, w, h, grow) {
	const im = bg[it.bg ?? MENUS[menu].bg], k = w / 800, room = h - BAND * (1 - grow), lock = locked(it);
	const from = Math.max(0, SPOT - (it.trick ? .84 : it.bg ? .82 : .88) * room / k), floor = y + (SPOT - from) * k;
	cx.drawImage(im, 0, from, 800, Math.min(1778 - from, h / k), x, y, w, Math.min(1778 - from, h / k) * k);
	const wide = lerp(it.view[1], 360, grow), s = w / wide, mid = lerp(it.view[0], 180, grow);
	cx.save(); cx.translate(x + w / 2, floor); cx.scale(s, s); cx.translate(-mid, -G);
	const t = now - opened + it.from; it.stage(lock ? it.still ?? 0 : t);
	cx.restore();
	if (it.trick && grow < .5) disc(it, x + 33, y + 34, 25, t, lock);
	if (lock) { cx.fillStyle = "rgba(58,40,66,.4)"; cx.fillRect(x, y, w, h); }
}
function disc(it, x, y, r, t, lock) {
	const k = TRICK[it.trick], live = lock ? 1 : t % CYCLE < 3.3 ? drawn(t) : 1, u = t % CYCLE;
	cx.fillStyle = "#fff9ea"; cx.strokeStyle = k.color; cx.lineWidth = 3.5; cx.beginPath(); cx.arc(x, y, r, 0, TAU); cx.fill(); cx.stroke();
	trail(k.path, x, y, r * .6, 1, "#ead9b4", r * .19);
	const tip = trail(k.path, x, y, r * .6, live, k.color, r * .19);
	if (live === 1) arrow(k.path, x, y, r * .6, k.color, r * .19);
	if (!lock && u > .1 && u < 1.25) pic("hand", tip[0] + 9, tip[1] + 15, 34, { mid: 1 });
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
	const it = items()[i], lock = locked(it), [x, y, w, h] = place(i), enter = outBack(span(now - opened, .08 + i * .07, .5 + i * .07));
	if (now - opened < .08 + i * .07) return;
	const s = now - shake[i], jolt = s > 0 && s < .4 ? Math.sin(s * 50) * 5 * (1 - s / .4) : 0, k = enter * (1 - squeeze[i] * .055);
	cx.save(); cx.translate(x + w / 2 + jolt, y + h / 2); cx.scale(k, k); cx.translate(-x - w / 2, -y - h / 2);
	round(x, y + 5, w, h, 24); cx.fillStyle = lock ? "#6d6070" : it.edge; cx.fill();          // a grossura de botão
	round(x, y, w, h, 24); cx.fillStyle = "#fff"; cx.fill();
	cx.save(); round(x + 4, y + 4, w - 8, h - 8, 20); cx.clip();
	scene(it, i, x + 4, y + 4, w - 8, h - 8, 0);
	const by = y + h - 4 - BAND; cx.fillStyle = lock ? "#85778c" : it.color; cx.fillRect(x, by, w, BAND + 4); cx.fillStyle = "rgba(255,255,255,.24)"; cx.fillRect(x, by, w, 4);
	const glint = ((now - i * .55) % 4.4) / .8; if (!lock && glint > 0 && glint < 1) { cx.save(); cx.beginPath(); cx.rect(x, by, w, BAND); cx.clip(); cx.fillStyle = "rgba(255,255,255,.3)"; cx.translate(x + lerp(-30, w + 30, glint), by + 20); cx.rotate(.4); cx.fillRect(-9, -60, 18, 120); cx.restore(); }
	cx.restore();
	const mid = x + w / 2, wall = { w: 700, stroke: 5, sc: lock ? "#564a5c" : it.edge };
	if (lock) { padlock(mid, by - 23, 40, shake[i], i); words(it.name, mid, by + 17, 16, "#fff", wall); words(it.lock, mid, by + 33, 13, "#fff", { stroke: 3, sc: "#564a5c" }); }
	else words(it.name, mid, by + (it.note ? 25 : 22), it.name.length > 13 ? 17 : 22, "#fff", wall);
	if (it.stars !== undefined && !lock) for (let n = 0; n < 3; n++) { const on = n < it.stars; pic("star", mid + (n - 1) * 25, by - 3 - (n === 1 ? 3 : 0), 25, { mid: 1, dark: !on, alpha: on ? 1 : .5, rot: on ? Math.sin(now * 2 + n) * .07 : 0 }); }
	if (it.note && !lock) { const fresh = it.note === "Novo!", nw = fresh ? 62 : 92, b = fresh ? 1 + Math.sin(now * 5) * .05 : 1; cx.save(); cx.translate(mid, by - 4); cx.scale(b, b); round(-nw / 2, -13, nw, 26, 13); cx.fillStyle = fresh ? "#ffd84a" : "#fff9ea"; cx.fill(); cx.lineWidth = 2; cx.strokeStyle = INK; cx.stroke(); words(it.note, 0, 1, 14); cx.restore(); }
	cx.restore();
}
// O quadro tocado cresce até virar o jogo.
function grown() {
	const t = now - going.at, it = items()[going.i], p = smooth(span(t, 0, .42)) - smooth(span(t, 2.2, 2.6)), [x, y, w, h] = place(going.i);
	const X = lerp(x, 0, p), Y = lerp(y, 0, p), A = lerp(w, W, p), B = lerp(h, H, p);
	cx.save(); round(X, Y, A, B, 24 * (1 - p)); cx.clip(); scene(it, going.i, X, Y, A, B, p); cx.restore();
	cx.lineWidth = 5 * (1 - p); if (p < .98) { cx.strokeStyle = "#fff"; round(X + 2, Y + 2, A - 4, B - 4, 22 * (1 - p)); cx.stroke(); }
	const q = outBack(span(t, .4, .7)) * (1 - span(t, 2, 2.2));
	cx.save(); cx.translate(180, 150); cx.scale(q, q); words(it.name + "!", 0, 0, it.name.length > 13 ? 32 : 44, "#fff", { w: 700, stroke: 10, sc: it.edge }); words("aqui a partida começa", 0, 38, 17, "#fff", { stroke: 5 }); cx.restore();
	if (t > 2.62) { going = null; }
}
function header() {
	const m = MENUS[menu], slide = outBack(span(now - opened, .1, .5)), off = (1 - slide) * 150;
	if (menu === "nina") {
		const u = (now - opened) % 6, clap = u > 3 && u < 4.2, joy = going && now - going.at < .5, pose = joy ? "nina_3" : clap ? "nina_2" : u < 1.4 || u > 5 ? "nina_1" : "nina_0";
		cx.save(); cx.translate(0, (1 - slide) * 200); pic(pose, 262, 352 + (clap ? -Math.abs(Math.sin(u * 11)) * 4 : 0), 250 * ART[pose][4] / 494, { sy: 1 + Math.sin(now * 2.6) * .008 }); cx.restore();
		const p = outBack(span(now - opened, .45, .8)); cx.save(); cx.translate(196, 214 + Math.sin(now * 2) * 1.5); cx.scale(p, p);
		cx.beginPath(); cx.roundRect(-180, -30, 160, 60, 22); cx.moveTo(-22, -10); cx.quadraticCurveTo(-8, -10, 4, -20); cx.quadraticCurveTo(-4, 4, -22, 10); cx.fillStyle = "#fffaf0"; cx.strokeStyle = INK; cx.lineWidth = 5; cx.lineJoin = "round"; cx.stroke(); cx.fill();
		words(m.say[0], -100, -10, 18); words(m.say[1], -100, 12, 18); cx.restore();
	} else m.say.forEach((line, n) => { let x = 0; cx.font = "700 26px Fredoka"; const full = cx.measureText(line).width; for (let i = 0; i < line.length; i++) { const w = cx.measureText(line.slice(0, i + 1)).width - x, p = outBack(span(now - opened, .15 + (n * 6 + i) * .025, .45 + (n * 6 + i) * .025)); cx.save(); cx.translate(218 - full / 2 + x + w / 2, 119 + n * 27 + Math.sin(now * 2.2 + i * .55 + n) * 1.3); cx.scale(p, p); words(line[i], 0, 0, 26, "#fff", { w: 700, stroke: 8 }); cx.restore(); cx.font = "700 26px Fredoka"; x += w; } });
	cx.save(); cx.translate(-off, 0); pic("sign_back", 71, 158, 56); words(m.sign, 92, 130, menu === "nina" ? 15 : 17); cx.restore();
	if (m.extra) { cx.save(); cx.translate(326 + off * .6, 131); cx.beginPath(); cx.arc(0, 0, 25, 0, TAU); cx.fillStyle = "#fff6df"; cx.fill(); cx.lineWidth = 3.5; cx.strokeStyle = "#8a5a2b"; cx.stroke(); pic(m.extra, 0, 0, 32, { mid: 1, rot: Math.sin(now * 2.2) * .12 }); cx.restore(); }
}
function tabs() {
	pic("tabbar", 180, H + 4, H + 4 - TABS + 4, { sx: 372 / (ART.tabbar[3] * (H + 8 - TABS) / ART.tabbar[4]) });
	["pet", "map", "tasks", "bag"].forEach((n, i) => { const x = 48 + i * 88; if (i === 1) pic("halo", x, 733, 62, { mid: 1, alpha: .8 }); pic("tab_" + n, x, 731, 34, { mid: 1 }); words(["Tiro", "Mapa", "Missões", "Mochila"][i], x, 762, 13, "#fff3d6"); });
}
function strip() { // só do protótipo: troca de menu
	round(8, 8, 344, 44, 22); cx.fillStyle = "rgba(255,250,238,.95)"; cx.fill(); cx.lineWidth = 2; cx.strokeStyle = "rgba(91,52,23,.4)"; cx.stroke();
	NAMES.forEach(([id, name], i) => { const x = 12 + i * 112, on = (iris ? iris.to : menu) === id; if (on) { round(x, 12, 112, 36, 18); cx.fillStyle = "#ffcf5c"; cx.fill(); } words(name, x + 56, 31, 16, INK); });
	if (items().some(i => i.lock)) { round(224, 60, 128, 34, 17); cx.fillStyle = "rgba(255,250,238,.9)"; cx.fill(); cx.stroke(); words(open ? "ver trancados" : "destrancar tudo", 288, 78, 13); }
}
function guide() {
	if (touched || now - opened < 3) return; const [x, y, w, h] = place(menu === "nina" ? 1 : 0), p = (now - opened) % 1.7, tap = Math.sin(span(p, .5, .8) * Math.PI);
	pic("hand", x + w * .74, y + h * .66 - tap * 9, 62 * (1 - tap * .08), { mid: 1 });
}
function draw() {
	cx.setTransform(S, 0, 0, S, 0, 0); cx.imageSmoothingEnabled = true; cx.imageSmoothingQuality = "high";
	cx.drawImage(haze(MENUS[menu].bg), 0, -10, W, 800);
	header(); for (let i = 0; i < 4; i++) if (i !== down) card(i); if (down >= 0) card(down);
	tabs(); strip(); if (!going) guide(); else grown();
	if (iris) { const t = now - iris.at, r = t < .3 ? lerp(520, 0, smooth(t / .3)) : lerp(0, 520, smooth(span(t, .36, .7))); if (t >= .3 && !iris.done) { iris.done = true; menu = iris.to; opened = now + .06; touched = false; shake = [-9, -9, -9, -9]; } cx.fillStyle = "#6bbf4a"; cx.beginPath(); cx.rect(0, 0, W, H); cx.arc(180, G - 60, Math.max(r, .01), 0, TAU, true); cx.fill(); if (t > .72) iris = null; }
}
let last = 0;
function step(ms) {
	const dt = Math.min(.05, (ms - last) / 1000 || 0); last = ms; now += dt;
	for (let i = 0; i < 4; i++) squeeze[i] += ((i === down ? 1 : 0) - squeeze[i]) * (1 - Math.exp(-dt * 22));
	draw(); if (!FROZEN) requestAnimationFrame(step);
}

// ---------- dedo ----------
let start = null;
function spot(e) { const r = canvas.getBoundingClientRect(); return [(e.clientX - r.left) / r.width * W, (e.clientY - r.top) / r.height * H]; }
const under = (x, y) => [0, 1, 2, 3].find(i => { const [a, b, w, h] = place(i); return x > a - 4 && x < a + w + 4 && y > b - 4 && y < b + h + 5; }) ?? -1;
canvas.addEventListener("pointerdown", e => { start = spot(e); if (!going && !iris) down = under(...start); });
canvas.addEventListener("pointermove", e => { if (start && down >= 0 && under(...spot(e)) !== down) down = -1; });
canvas.addEventListener("pointercancel", () => { down = -1; start = null; });
addEventListener("pointerup", () => {
	if (!start) return; const [x, y] = start, was = down; down = -1; start = null;
	if (going || iris) return;
	if (y < 56) goMenu(NAMES[clamp(Math.floor((x - 12) / 112), 0, 2)][0]);
	else if (y < 100 && x > 220 && items().some(i => i.lock)) { open = !open; touched = true; }
	else if (was >= 0) tapCard(was);
});

async function boot() {
	const get = src => new Promise((ok, no) => { const im = new Image(); im.onload = () => ok(im); im.onerror = no; im.src = src; });
	const names = ["yard", "aula", "show", "praca"];
	const all = await Promise.all([...Array(SHEETS).keys()].map(i => get(`atlas_${i}.webp`)).concat(names.map(n => get(`bg_${n}.webp`))));
	all.slice(0, SHEETS).forEach(im => sheets.push(im)); names.forEach((n, i) => bg[n] = all[SHEETS + i]);
	try { await document.fonts.load("700 30px Fredoka"); } catch (e) { /* segue com a fonte do aparelho */ }
	resize(); const wait = document.getElementById("wait"); wait.style.opacity = 0; setTimeout(() => wait.remove(), 300);
	if (FROZEN) { opened = -.001; if (query.has("vai")) going = { at: +query.get("vai"), i: +(query.get("sel") ?? 0) }; now = +query.get("t"); draw(); document.title = "pronto"; window.shot = t => { now = t; draw(); }; return; }
	requestAnimationFrame(ms => { last = ms; step(ms); });
}
boot();
