// Protótipo dos menus de brincar e de truques. Tudo em 360 x 780, como no jogo.
// ?t=segundos&menu=nina&sel=2 congela um quadro, para tirar foto.
const W = 360, H = 780, TABS = 697, G = 470, RIM = 583, INK = "#5b3417";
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
// O gesto é desenhado no disco que saiu do caixote; daí sobe um brilho e o Tiro faz o truque.
const drawn = t => smooth(span(t % CYCLE, .35, 1.05));
function performs(id, t, x, h) {
	const k = TRICK[id], u = t % CYCLE, clip = "t_" + k.clip;
	const again = id === "roll" || id === "spin" || id === "jump" || id === "talk", at = (u - 1.3) * 12;
	let pose = clip + "_0";
	if (at > 0) { if (again) { if (at < 16) pose = frame(clip, at, 8); } else pose = u < 2.9 ? frame(clip, Math.min(at, 7), 8) : frame(clip, Math.max(0, 7 - (u - 2.9) * 14), 8); }
	shadow(x, G + 3, h * .34);
	const hop = Math.sin(span(u, 2.75, 3.15) * Math.PI) * (again ? 16 : 0);
	pic(pose, x, G - hop, h * ART[pose][4] / 299, { sy: 1 + Math.sin(t * 3) * .012 });
	const fly = span(u, 1.05, 1.32); if (fly > 0 && fly < 1) for (let i = 0; i < 5; i++) { const q = clamp(fly - i * .07); pic("spark", lerp(toyX(sel), x, q) + Math.sin(q * 8) * 10, lerp(RIM - 50, G - h * .5, outCubic(q)), 24 - i * 3, { mid: 1, rot: q * 5 }); }
	if (id === "talk" && u > 1.35 && u < 2.8) { const p = outBack(span(u, 1.35, 1.6)) * (1 - span(u, 2.6, 2.8)); cx.save(); cx.translate(x + h * .3, G - h * 1.12); cx.scale(p, p); cx.rotate(.1); words("Au au!", 0, 0, 28, "#fff", { stroke: 8 }); cx.restore(); }
	burst(u - 2.0, x, G - h * .7, h * .7, 9); hearts(u - 2.1, x, G - h);
	return u;
}
const trickStage = id => t => performs(id, t, 180, 150);
const ninaStage = id => t => {
	const u = t % CYCLE, clap = u > 1.7 && u < 2.7, party = u >= 2.7 && u < 3.35, pose = party ? "nina_3" : clap ? "nina_2" : u > .2 && u < 1.6 ? "nina_1" : "nina_0";
	const y = G - (party ? Math.sin(span(u, 2.7, 3.2) * Math.PI) * 22 : clap ? Math.abs(Math.sin(u * 11)) * 4 : 0);
	shadow(92, G + 3, 44); pic(pose, 92, y, 196 * ART[pose][4] / 494, { flip: 1, sy: 1 + Math.sin(t * 2.6) * .008 });
	performs(id, t, 246, 128);
};
function showStage(t) {
	const list = ["sit", "spin", "paw", "jump"], id = list[Math.floor(t / CYCLE) % 4], u = t % CYCLE, cheer = u > 1.8 && u < 3.3, f = cheer ? Math.floor(u * 7) % 4 : 0;
	pic("bloblo_" + f, 52, G + 18, 176); pic("lais_" + f, 312, G + 18 - (cheer ? Math.abs(Math.sin(u * 8)) * 10 : 0), 176);
	performs(id, t, 180, 132);
}

// ---------- os três menus ----------
const MENUS = {
	quintal: { bg: "yard", sign: "Sítio", extra: "ball_red", items: [
		{ id: "ball", name: "Bolinha", toy: "ball_red", stage: PLAY.ball, level: 4, fill: .6, best: 1840, prize: 2 },
		{ id: "catch", name: "Chuva de petiscos", toy: "r_basket_straw", stage: PLAY.catch, level: 2, fill: .3, best: 960, prize: 3 },
		{ id: "run", name: "Corrida", toy: "letter_t", stage: PLAY.run, best: 412, prize: 1, lock: "Abre com o primeiro leite" },
		{ id: "air", name: "Pega no ar!", toy: "frisbee", stage: PLAY.air, best: 230, prize: 3, lock: "Dê o graveto ao Tiro" }] },
	truques: { bg: "aula", sign: "Sítio", extra: "hat_party", items: [
		{ id: "sit", name: "Senta", trick: "sit", stage: trickStage("sit"), stars: 3, fill: 1, go: "Treinar", cost: 1 },
		{ id: "paw", name: "Dá a pata", trick: "paw", stage: trickStage("paw"), stars: 1, fill: .55, go: "Treinar", cost: 1 },
		{ id: "down", name: "Deita", trick: "down", stage: trickStage("down"), stars: 0, fill: .2, go: "Treinar", cost: 1 },
		{ id: "show", name: "Show do Tiro", toy: "hat_tophat", stage: showStage, bg: "show", level: 3, fill: .45, best: 2150, prize: 1, go: "Começar" }] },
	nina: { bg: "praca", sign: "Praça", items: [
		{ id: "talk", name: "Fala", trick: "talk", stage: ninaStage("talk"), known: 1, go: "Mostrar" },
		{ id: "roll", name: "Rola", trick: "roll", stage: ninaStage("roll"), fresh: 1, go: "Treinar" },
		{ id: "jump", name: "Pula", trick: "jump", stage: ninaStage("jump"), lock: "Primeiro o Rola" },
		{ id: "spin", name: "Gira", trick: "spin", stage: ninaStage("spin"), lock: "Primeiro o Pula" }] },
};
const NAMES = [["quintal", "Quintal"], ["truques", "Truques"], ["nina", "Nina"]];
let menu = query.get("menu") ?? "quintal", sel = +(query.get("sel") ?? (menu === "nina" ? 1 : 0)), since = 0, rise = [0, 0, 0, 0], opened = 0, idle = 0;
let iris = null, going = null, shake = 0, pressed = "", poke = -9, fade = null, open = query.has("aberto"), touched = false;
const items = () => MENUS[menu].items, item = () => items()[sel], locked = it => it.lock && !open;
const toyX = i => 66 + i * 76;

function choose(i) {
	touched = true; idle = now;
	if (i === sel) { rise[i] = .4; if (locked(item())) shake = now; return; }
	fade = { from: snapshot(), at: now };
	sel = i; since = now;
	if (locked(item())) shake = now + .25;
}
function snapshot() { return { bgName: item().bg ?? MENUS[menu].bg }; }
function go() {
	touched = true;
	if (locked(item())) { shake = now; return; }
	going = { at: now, name: item().name };
}
function goMenu(id) { if (id === menu && !iris) return; iris = { at: now, to: id, done: false }; }

function backdrop(name, dy) { const im = bg[name]; cx.drawImage(im, 0, dy, W, 800); if (dy > 0) { cx.save(); cx.translate(0, dy + .5); cx.scale(1, -1); cx.drawImage(im, 0, 0, im.width, im.height * dy / 800, 0, 0, W, dy + 1); cx.restore(); } }

function crate(drop) {
	const k = 384 / ART.crate_front[3], hh = ART.crate_front[4] * k, top = RIM - 20;
	cx.save(); cx.translate(0, drop);
	cx.fillStyle = "rgba(40,60,10,.25)"; cx.beginPath(); cx.ellipse(180, top + hh - 2, 190, 14, 0, 0, TAU); cx.fill();
	pic("crate_back", 180, top + ART.crate_back[4] * k, ART.crate_back[4] * k);
	items().forEach((it, i) => {
		const r = rise[i], enter = outBack(span(now - opened, .25 + i * .07, .65 + i * .07)), x = toyX(i), lock = locked(it);
		const disc = it.trick && !lock; const y = RIM - 16 - r * (disc ? 40 : 28) + (1 - enter) * 90 + (i === sel ? Math.sin(now * 3) * 2.5 : Math.sin(now * 1.6 + i * 2) * 1.2), size = 58 + r * (disc ? 32 : 14);
		if (i === sel) pic("halo", x, y, size * 1.9, { mid: 1, alpha: .75 * r * (.85 + .15 * Math.sin(now * 4)) });
		const rot = Math.sin(now * 2.4 + i) * .05 * (1 - r) + (i === sel ? Math.sin(now * 3) * .06 : 0);
		toy(it, x, y, size, rot, lock);
		if (lock) padlock(x + size * .24, y + size * .2, 27, i === sel ? shake : -9, i);
	});
	pic("crate_front", 180, top + hh, hh);
	bench(top);
	cx.restore();
}
function toy(it, x, y, size, rot, lock) {
	if (it.trick) {
		const k = TRICK[it.trick];
		cx.save(); cx.translate(x, y); cx.rotate(rot);
		cx.fillStyle = lock ? "#8a6a4c" : "#fff6df"; cx.strokeStyle = lock ? "#4a2a12" : k.color; cx.lineWidth = 5; cx.beginPath(); cx.arc(0, 0, size * .47, 0, TAU); cx.fill(); cx.stroke();
		cx.restore();
		const mine = it === item() && !lock && size > 60, u = (now - since) % CYCLE, live = mine && u < 3.3 ? drawn(u) : 1, wide = size * .095;
		if (mine) trail(k.path, x, y, size * .28, 1, "#ead9b4", wide);
		const tip = trail(k.path, x, y, size * .28, live, lock ? "#4a2a12" : k.color, wide, lock ? .6 : 1);
		if (live === 1) arrow(k.path, x, y, size * .28, lock ? "#4a2a12" : k.color, wide);
		if (mine && u > .15 && u < 1.25) pic("hand", tip[0] + 13, tip[1] + 22, 50, { mid: 1 });
	} else {
		const a = ART[it.toy], h = a[3] > a[4] ? size * a[4] / a[3] : size;
		pic(it.toy, x, y, h * (it.toy === "r_basket_straw" ? 1.15 : 1), { mid: 1, rot, dark: lock });
	}
}
function arrow(path, x, y, r, color, wide) {
	const b = path[path.length - 1], a = path[path.length - 3] ?? path[0], q = Math.atan2(b[1] - (a ?? path[0])[1], b[0] - (a ?? path[0])[0]);
	cx.save(); cx.translate(x + b[0] * r, y + b[1] * r); cx.rotate(q); cx.fillStyle = color; cx.strokeStyle = "#fff"; cx.lineWidth = 2; cx.lineJoin = "round";
	cx.beginPath(); cx.moveTo(wide * 1.5, 0); cx.lineTo(-wide * .7, -wide * 1.35); cx.lineTo(-wide * .7, wide * 1.35); cx.closePath(); cx.stroke(); cx.fill(); cx.restore();
}
function padlock(x, y, w, at, seed) {
	const s = now - at, r = s > 0 && s < .6 ? Math.sin(s * 34) * .28 * (1 - s / .6) : Math.sin(now * 1.7 + seed) * .05;
	cx.save(); cx.translate(x, y); cx.rotate(r);
	const h = w * 216 / 168; pic("lock_bow", 0, -2 - (s > 0 && s < .6 ? Math.abs(Math.sin(s * 17)) * 3 : 0), h, { mid: 1 }); pic("lock_body", 0, 0, h, { mid: 1 });
	cx.restore();
}
function bench(top) {
	const it = item(), lock = locked(it), show = outBack(span(now - since, .05, .35)), beat = lock ? 1 : 1 + Math.sin(now * 4.2) * .018, down = pressed === "go" ? 4 : 0;
	const x = 180, y = top + 80, w = lock ? 236 : 196, h = 56;
	cx.save(); cx.translate(x, y); const rattle = now - shake; cx.translate(rattle > 0 && rattle < .4 ? Math.sin(rattle * 50) * 5 * (1 - rattle / .4) : 0, 0);
	cx.scale(beat * lerp(.9, 1, show), beat * lerp(.9, 1, show));
	round(-w / 2, -h / 2 + 5, w, h, 26); cx.fillStyle = lock ? "#a9824f" : "#3f8a22"; cx.fill();
	round(-w / 2, -h / 2 + down, w, h, 26); const g = cx.createLinearGradient(0, -h / 2, 0, h / 2); g.addColorStop(0, lock ? "#f3dfb4" : "#9be35a"); g.addColorStop(1, lock ? "#dcbf85" : "#5fbb33"); cx.fillStyle = g; cx.fill(); cx.lineWidth = 3; cx.strokeStyle = lock ? "#8a6230" : "#2f6d17"; cx.stroke();
	if (!lock) { cx.fillStyle = "rgba(255,255,255,.35)"; round(-w / 2 + 14, -h / 2 + 6 + down, w - 28, 12, 6); cx.fill(); const s = (now % 2.6) / .7; if (s < 1) { cx.save(); round(-w / 2, -h / 2 + down, w, h, 26); cx.clip(); cx.fillStyle = "rgba(255,255,255,.4)"; cx.translate(lerp(-w / 2 - 30, w / 2 + 30, s), 0); cx.rotate(.4); cx.fillRect(-10, -60, 20, 120); cx.restore(); } }
	const label = lock ? it.lock : it.go ?? "Brincar";
	if (lock) { words(label, 0, 1 + down, 16, "#5b3417"); } else words(label + "!", 0, 1 + down, 27, "#fff", { stroke: 6, sc: "#2f6d17" });
	cx.restore();
	if (lock) return;
	if (it.best) { pic("trophy", 52, y - 9, 27, { mid: 1 }); words(it.best.toLocaleString("pt-BR"), 52, y + 17, 14, "#fff", { stroke: 4 }); }
	if (it.prize) { pic("coin", 308, y - 9, 27, { mid: 1, sx: Math.cos(Math.sin(now * 1.3) * .6) }); for (let i = 0; i < 3; i++) { cx.beginPath(); cx.arc(296 + i * 12, y + 17, 4, 0, TAU); cx.fillStyle = i < it.prize ? "#ffd84a" : "rgba(91,52,23,.35)"; cx.fill(); cx.lineWidth = 1.5; cx.strokeStyle = INK; cx.stroke(); } }
	if (it.cost) { words("1", 293, y - 6, 18, "#fff", { stroke: 5 }); pic("biscuit", 315, y - 7, 21, { mid: 1 }); }
}
function title() {
	const it = item(), t = now - since, out = going ? span(now - going.at, 0, .3) : 0;
	const px = it.name.length > 13 ? 30 : 38; cx.font = `700 ${px}px Fredoka`;
	const wide = cx.measureText(it.name).width; let x = 180 - wide / 2;
	cx.save(); cx.translate(0, -out * 190);
	for (let i = 0; i < it.name.length; i++) {
		const ch = it.name[i], w = cx.measureText(it.name.slice(0, i + 1)).width - cx.measureText(it.name.slice(0, i)).width, p = outBack(span(t, i * .025, .28 + i * .025));
		cx.save(); cx.translate(x + w / 2, 184 + (1 - p) * -34 + Math.sin(now * 2.2 + i * .55) * 1.6); cx.scale(p, p); words(ch, 0, 0, px, "#fff", { w: 700, stroke: 9 }); cx.restore(); cx.font = `700 ${px}px Fredoka`; x += w;
	}
	x = 180 - wide / 2;
	const p = outBack(span(t, .2, .5));
	cx.translate(180, 220); cx.scale(p, p);
	if (locked(it)) { /* a frase está no botão */ }
	else if (it.stars !== undefined) for (let i = 0; i < 3; i++) { const on = i < it.stars; pic("star", (i - 1) * 32, 0, 28, { mid: 1, dark: !on, alpha: on ? 1 : .45, rot: on ? Math.sin(now * 2 + i) * .06 : 0 }); }
	else if (it.level) { chip(-62, 124); words("Nível " + it.level, -49, 1, 14, INK, { align: "left" }); round(8, -5, 44, 10, 5); cx.fillStyle = "#e2c998"; cx.fill(); round(8, -5, 44 * it.fill * smooth(span(t, .4, .9)) + 6, 10, 5); cx.fillStyle = "#6cc63a"; cx.fill(); }
	else if (it.known) { chip(-46, 92); words("Ele já sabe", 0, 1, 14, "#3f8a22"); }
	else if (it.fresh) { chip(-52, 104); words("Truque novo!", 0, 1, 14, "#c2571a"); }
	cx.restore();
}
function chip(x, w) { round(x, -13, w, 26, 13); cx.fillStyle = "rgba(255,248,228,.94)"; cx.fill(); cx.lineWidth = 2; cx.strokeStyle = "rgba(91,52,23,.55)"; cx.stroke(); }
function lockedStage() {
	const t = now - since; shadow(180, G + 3, 46); pic("t_puzzled", 180, G, 134, { sy: 1 + Math.sin(now * 3) * .014 });
	const p = outBack(span(t, .1, .45)), it = item();
	cx.save(); cx.translate(180, G - 178 + Math.sin(now * 2) * 3); cx.scale(p, p);
	cx.fillStyle = "#fffaf0"; cx.strokeStyle = INK; cx.lineWidth = 2.5; round(-48, -40, 96, 76, 26); cx.fill(); cx.stroke();
	cx.beginPath(); cx.moveTo(-9, 35); cx.lineTo(0, 48); cx.lineTo(9, 35); cx.fill(); cx.beginPath(); cx.moveTo(-9, 36); cx.lineTo(0, 48); cx.lineTo(9, 36); cx.stroke();
	toy(it, 0, -3, 58, Math.sin(now * 2) * .05, true); padlock(24, 14, 30, shake, 1);
	cx.restore();
}
function tabs(drop) {
	cx.save(); cx.translate(0, drop); pic("tabbar", 180, H + 4, H + 4 - TABS + 4, { sx: 372 / (ART.tabbar[3] * (H + 8 - TABS) / ART.tabbar[4]) });
	const now_tab = menu === "nina" ? 1 : 1; ["pet", "map", "tasks", "bag"].forEach((n, i) => { const x = 48 + i * 88; if (i === now_tab) pic("halo", x, 733, 62, { mid: 1, alpha: .8 }); pic("tab_" + n, x, 731, 34, { mid: 1 }); words(["Tiro", "Mapa", "Missões", "Mochila"][i], x, 762, 13, "#fff3d6"); }); cx.restore();
}
function corner(out) {
	const slide = outBack(span(now - opened, .1, .5));
	cx.save(); cx.translate(-(1 - slide) * 150 - out * 150, 0); pic("sign_back", 71, 158, 56); words(MENUS[menu].sign, 92, 130, menu === "nina" ? 15 : 17); cx.restore();
	const extra = MENUS[menu].extra; if (extra) { cx.save(); cx.translate(326 + (1 - slide) * 80 + out * 80, 130); cx.beginPath(); cx.arc(0, 0, 25, 0, TAU); cx.fillStyle = "#fff6df"; cx.fill(); cx.lineWidth = 3.5; cx.strokeStyle = "#8a5a2b"; cx.stroke(); pic(extra, 0, 0, 32, { mid: 1, rot: Math.sin(now * 2.2) * .12 }); cx.restore(); }
}
function strip() { // só do protótipo: troca de menu
	round(8, 8, 344, 44, 22); cx.fillStyle = "rgba(255,250,238,.95)"; cx.fill(); cx.lineWidth = 2; cx.strokeStyle = "rgba(91,52,23,.4)"; cx.stroke();
	NAMES.forEach(([id, name], i) => { const x = 12 + i * 112, on = (iris ? iris.to : menu) === id; if (on) { round(x, 12, 112, 36, 18); cx.fillStyle = "#ffcf5c"; cx.fill(); } words(name, x + 56, 31, 16, INK); });
	const has = items().some(i => i.lock); if (has) { round(224, 60, 128, 34, 17); cx.fillStyle = "rgba(255,250,238,.9)"; cx.fill(); cx.stroke(); words(open ? "ver trancados" : "destrancar tudo", 288, 78, 13); }
}
function guide() {
	if (touched || now - opened < 2.6) return; const i = (sel + 1) % 4, p = (now - opened) % 1.6, tap = Math.sin(span(p, .5, .8) * Math.PI);
	pic("hand", toyX(i) + 16, RIM + 14 - tap * 8, 58 * (1 - tap * .08), { mid: 1 });
}
function draw() {
	cx.setTransform(S, 0, 0, S, 0, 0); cx.imageSmoothingQuality = "high";
	const it = item(), out = going ? smooth(span(now - going.at, 0, .45)) - smooth(span(now - going.at, 2.1, 2.55)) : 0;
	const zoomIn = 1 + (1 - smooth(span(now - opened, 0, .5))) * .16 + out * .16;
	cx.save(); cx.translate(180, G - 70); cx.scale(zoomIn, zoomIn); cx.translate(-180, -(G - 70));
	const here = it.bg ?? MENUS[menu].bg, mix = fade ? span(now - fade.at, 0, .3) : 1;
	if (mix < 1 && fade.from.bgName !== here) { backdrop(fade.from.bgName, 74); cx.globalAlpha = mix; }
	backdrop(here, 74); cx.globalAlpha = 1;
	const inn = outBack(span(now - since, 0, .32));
	cx.translate(180, G); cx.scale(lerp(.86, 1, inn), lerp(.86, 1, inn)); cx.translate(-180, -G); cx.globalAlpha = span(now - since, 0, .14);
	if (locked(it)) lockedStage(); else it.stage(now - since);
	cx.restore();
	if (now - since < .5) burst(now - since, 180, G - 60, 110, 10);
	crate((1 - outCubic(span(now - opened, .05, .5))) * 220 + out * 230); title(); corner(out); tabs(out * 100); strip(); if (!going) guide();
	if (going) { const t = now - going.at, p = outBack(span(t, .4, .7)) * (1 - span(t, 2, 2.2)); cx.save(); cx.translate(180, 250); cx.scale(p, p); words(going.name + "!", 0, 0, going.name.length > 13 ? 30 : 40, "#fff", { w: 700, stroke: 10 }); words("aqui a partida começa", 0, 34, 16, "#fff", { stroke: 5 }); cx.restore(); if (t > 2.6) { going = null; idle = now; } }
	if (iris) { const t = now - iris.at, r = t < .3 ? lerp(520, 0, smooth(t / .3)) : lerp(0, 520, smooth(span(t, .36, .7))); if (t >= .3 && !iris.done) { iris.done = true; menu = iris.to; sel = menu === "nina" ? 1 : 0; since = opened = now + .06; rise = [0, 0, 0, 0]; touched = false; fade = null; } cx.fillStyle = "#6bbf4a"; cx.beginPath(); cx.rect(0, 0, W, H); cx.arc(180, G - 60, Math.max(r, .01), 0, TAU, true); cx.fill(); if (t > .72) iris = null; }
}
let last = 0;
function step(ms) {
	const dt = Math.min(.05, (ms - last) / 1000 || 0); last = ms; now += dt;
	for (let i = 0; i < 4; i++) rise[i] += ((i === sel ? 1 : 0) - rise[i]) * (1 - Math.exp(-dt * 13));
	draw(); if (!FROZEN) requestAnimationFrame(step);
}

// ---------- dedo ----------
let start = null;
function spot(e) { const r = canvas.getBoundingClientRect(); return [(e.clientX - r.left) / r.width * W, (e.clientY - r.top) / r.height * H]; }
canvas.addEventListener("pointerdown", e => { const [x, y] = start = spot(e); if (!going && !iris && Math.abs(x - 180) < 120 && y > 614 && y < 682) pressed = "go"; });
canvas.addEventListener("pointercancel", () => { pressed = ""; start = null; });
addEventListener("pointerup", e => {
	if (!start) return; const [x, y] = spot(e), dx = x - start[0], was = pressed; pressed = ""; const from = start; start = null;
	if (going || iris) return;
	if (from[1] < 56) { goMenu(NAMES[clamp(Math.floor((x - 12) / 112), 0, 2)][0]); return; }
	if (from[1] < 100 && from[0] > 220 && items().some(i => i.lock)) { open = !open; since = now; touched = true; return; }
	if (Math.abs(dx) > 46 && from[1] > 170) { choose((sel + (dx < 0 ? 1 : 3)) % 4); return; }
	if (was) { go(); return; }
	if (y > 520 && y < 612) choose(clamp(Math.round((x - 66) / 76), 0, 3));
});

async function boot() {
	const get = src => new Promise((ok, no) => { const im = new Image(); im.onload = () => ok(im); im.onerror = no; im.src = src; });
	const names = ["yard", "aula", "show", "praca"];
	const all = await Promise.all([...Array(SHEETS).keys()].map(i => get(`atlas_${i}.webp`)).concat(names.map(n => get(`bg_${n}.webp`))));
	all.slice(0, SHEETS).forEach(im => sheets.push(im)); names.forEach((n, i) => bg[n] = all[SHEETS + i]);
	try { await document.fonts.load("700 30px Fredoka"); } catch (e) { /* segue com a fonte do aparelho */ }
	resize(); const wait = document.getElementById("wait"); wait.style.opacity = 0; setTimeout(() => wait.remove(), 300);
	if (FROZEN) { rise = [0, 0, 0, 0]; rise[sel] = 1; opened = since = -.001; now = +query.get("t"); draw(); document.title = "pronto"; window.shot = t => { now = t; draw(); }; return; }
	requestAnimationFrame(ms => { last = ms; step(ms); });
}
boot();
