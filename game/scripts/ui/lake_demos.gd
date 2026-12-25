class_name LakeDemos
extends RefCounted
## O que cada ajuda faz, em desenho animado e sem texto: primeiro sem ela dá errado, ela cai na cena, e com ela dá certo.
## Só desenha; o motor não entra aqui. Porte de `tools/lab_briga/demos.js`.

const LONG := 3.8  ## dura
const POP := 1.35  ## a ajuda aparece
const WITH := 1.75  ## a parte certa começa

const BAND_EDGE := Color8(255, 232, 140)
const GOLD_HALO := Color8(255, 217, 59)
const GLEAM := Color("fff3a0")
const LIME := Color8(236, 255, 120)
const ICE := Color8(120, 215, 255)
const BLUE_DARK := Color("123f63")
const BLUE_DEEP := Color("0c3f6b")
const RED_SOON := Color("ff6b52")
const RED_HALO := Color8(255, 70, 50)
const PAW_GOLD := Color8(255, 210, 60)
const OK_HALO := Color8(150, 255, 110)
const FALL_HALO := Color8(255, 230, 120)
const STEEL := Color("c3d3df")
const COPPER := Color("e9b26a")
const BEAD_SHINE := Color("fff6c8")
const SHADE := Color8(6, 40, 80, 87)
const FADE := Color("0b4a74")

static var _soft: GradientTexture2D  ## brilho branco que some até a borda (tingido na hora)


## Desenha a cena da ajuda `id` num quadrinho de (0, 0) a (wide, tall) u do que está valendo no pincel, no instante `clock`.
## `calm`: só a parte que dá certo, parada (Menos animação).
static func draw(pen: LakePen, id: String, clock: float, wide: float, tall: float, calm := false) -> void:
	var t := WITH + 1.3 if calm else fmod(clock, LONG)
	var ok := t >= POP + 0.16
	var back := "window_" + ("raso" if id in ["tiny_hook", "float"] else "fundo" if id == "glow" else "meio")
	if pen.ready(back):
		var a := LakeArt.size(back)
		var k := maxf(wide / a.x, tall / a.y)
		pen.alpha = 1.0
		pen.image(back, (wide - a.x * k) * 0.5, (tall - a.y * k) * 0.4, a.x * k, a.y * k)
		pen.rect(0.0, 0.0, wide, tall, SHADE)
	var at := maxf(0.0, t - WITH) if ok else t
	match id:
		"float":
			_float(pen, at, ok, wide, tall)
		"sinker":
			_sinker(pen, at, ok, wide, tall)
		"tiny_hook":
			_hook(pen, at, ok, wide, tall)
		"glow":
			_glow(pen, at, ok, wide, tall)
		"swivel":
			_swivel(pen, at, ok, wide, tall)
		"steel_line":
			_steel(pen, at, ok, wide, tall)
	# A ajuda caindo na cena entre as duas partes.
	var fall := (t - POP) / 0.4
	if not calm and fall > 0.0 and fall < 1.0:
		var s := LakeFx.back_out(clampf(fall / 0.45, 0.0, 1.0)) * (1.0 - smoothstep(0.72, 1.0, fall))
		_halo(pen, wide * 0.5, tall * 0.5, 46.0, FALL_HALO, 0.9 * (1.0 - fall * fall))
		var art := "piece_" + id
		var size := LakeArt.size(art)
		if size.x > 0.0:
			var m := 50.0 / maxf(size.x, size.y)
			pen.piece(art, wide * 0.5, tall * 0.5, size.x * m * s, 1.0, 1.0, 1.0, (1.0 - fall) * 0.4)
	var fade := 0.0
	if not calm and t > LONG - 0.18:
		fade = (t - LONG + 0.18) / 0.18
	elif not calm and t < 0.18:
		fade = 1.0 - t / 0.18
	if fade > 0.0:
		pen.alpha = fade
		pen.rect(0.0, 0.0, wide, tall, FADE)
	pen.alpha = 1.0


# --- Peças das cenas ------------------------------------------------------------------------------------------------

static func _disc(pen: LakePen, x: float, y: float, r: float, color: Color, a := 1.0) -> void:
	pen.alpha = a
	pen.disc(x, y, r, color)
	pen.alpha = 1.0


static func _hoop(pen: LakePen, x: float, y: float, r: float, width: float, color: Color, from := 0.0, to := TAU, a := 1.0, caps := true) -> void:
	pen.alpha = a
	pen.ring(x, y, r, width, color, from, to, caps)
	pen.alpha = 1.0


static func _line(pen: LakePen, points: PackedVector2Array, width: float, color: Color, a := 1.0) -> void:
	pen.alpha = a
	pen.line(points, width, color)
	pen.alpha = 1.0


static func _halo(pen: LakePen, x: float, y: float, r: float, color: Color, a: float) -> void:
	if _soft == null:
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = ramp
		_soft.width = 96
		_soft.height = 96
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
	pen.texture(_soft, x, y, r * 2.0, a, 1.0, 1.0, 0.0, color)


static func _gleam(pen: LakePen, x: float, y: float, k: float) -> void:
	for i in 6:
		var a := i * TAU / 6.0 + 0.4
		var r := 12.0 + 14.0 * k
		_disc(pen, x + cos(a) * r, y + sin(a) * r, 2.3 * (1.0 - k), GLEAM, 1.0 - k * k)


## Selo de certo ou errado, estalando no canto.
static func _mark(pen: LakePen, ok: bool, k: float) -> void:
	if k > 0.0:
		pen.piece("wood_ok" if ok else "mark_x", 15.0, 15.0, 21.0 * LakeFx.back_out(clampf(k, 0.0, 1.0)))


static func _bait(pen: LakePen, x: float, y: float) -> void:
	var s := LakeArt.size("bait_worm") * 0.36
	pen.alpha = 1.0
	pen.image("bait_worm", x - s.x * 0.5, y - s.y * 0.62, s.x, s.y)


static func _finger(pen: LakePen, x: float, y: float, a := 1.0, wide := 21.0) -> void:
	pen.piece("hand", x + 8.0, y + 11.0, wide, a)


# --- As seis cenas (t desde o começo da parte; ok = com a ajuda) ----------------------------------------------------

static func _path_at(u: float, w: float, h: float) -> Vector2:
	return Vector2(lerpf(14.0, w - 22.0, u), h * 0.56 + sin(u * 7.4) * h * 0.17)


## Boinha: a mesma isca torta; a faixa fica larga e agora vale.
static func _float(pen: LakePen, t: float, ok: bool, w: float, h: float) -> void:
	var u := clampf(t / 1.5, 0.0, 1.0) if ok else minf(t / 1.5, 0.44)
	var fail := not ok and t > 0.66
	var points := PackedVector2Array()
	for i in 34:
		points.append(_path_at(i / 33.0, w, h))
	var band := lerpf(10.0, 34.0, LakeFx.back_out(clampf((t + 0.35) / 0.35, 0.0, 1.0))) if ok else 10.0
	_line(pen, points, band + 3.0, BAND_EDGE, 0.16)
	_line(pen, points, band, LakePen.SUN, 0.12 if fail else 0.34)
	for i in range(1, 16):
		if i / 15.0 > u:
			var p := _path_at(i / 15.0, w, h)
			_disc(pen, p.x, p.y, 2.8, LakePen.INK, 0.4 if fail else 1.0)
			_disc(pen, p.x, p.y, 1.8, LakePen.SUN, 0.4 if fail else 1.0)
	var at := _path_at(u, w, h)
	var off := sin(u * 13.0) * 11.0 * smoothstep(0.02, 0.16, u)
	var jump := sin(t * 60.0) * 2.0 * maxf(0.0, 1.0 - (t - 0.66) * 4.0) if fail else 0.0
	if ok:
		_halo(pen, at.x, at.y + off, 22.0, GOLD_HALO, 0.54)
	_bait(pen, at.x + jump, at.y + off)
	if ok:
		pen.piece("piece_float", at.x + 1.0, at.y + off - 21.0, 7.0)
	if ok and u >= 1.0:
		_gleam(pen, at.x, at.y + off, clampf((t - 1.5) / 0.4, 0.0, 1.0))
	_mark(pen, ok, (t - (1.45 if ok else 0.66)) / 0.18)


## Chumbada: a patinha corria demais; agora vai devagar e a isca acompanha.
static func _sinker(pen: LakePen, t: float, ok: bool, w: float, h: float) -> void:
	var pace := 2.5 if ok else 8.4
	var late := 0.05 if ok else 0.19
	var s := t + 0.2
	var p := Vector2(w * 0.48 + sin(s * pace) * w * 0.29, h * 0.56 + sin(s * pace * 2.0) * h * 0.15)
	var b := Vector2(w * 0.48 + sin((s - late) * pace) * w * 0.29, h * 0.56 + sin((s - late) * pace * 2.0) * h * 0.15)
	var points := PackedVector2Array()
	for i in 41:
		points.append(Vector2(w * 0.48 + sin(i * TAU / 40.0) * w * 0.29, h * 0.56 + sin(i * TAU / 20.0) * h * 0.15))
	_line(pen, points, 5.0, LakePen.SUN, 0.22)
	if ok:
		_halo(pen, p.x, p.y, 25.0, GOLD_HALO, 0.72)
	else:
		for i in range(1, 4):
			var q := s - i * 0.035
			pen.piece("hold", w * 0.48 + sin(q * pace) * w * 0.29, h * 0.56 + sin(q * pace * 2.0) * h * 0.15, 25.0, 0.22)
	pen.piece("hold", p.x, p.y, 26.0)
	_bait(pen, b.x, b.y - (9.0 if ok else 3.0))
	if ok:
		pen.piece("piece_sinker", b.x + 1.0, b.y - 27.0, 9.0)
	_mark(pen, ok, (t - (1.2 if ok else 0.62)) / 0.18)


## Anzol: o anel azul dura mais, cabem mais toques.
static func _hook(pen: LakePen, t: float, ok: bool, w: float, h: float) -> void:
	var time := 1.75 if ok else 0.72
	var left := clampf(1.0 - t / time, 0.0, 1.0)
	var x := w * 0.4
	var y := h * 0.54
	var beat := 0.17
	var n := mini(floori(minf(t, time) / beat), 99)
	var down := left > 0.0 and fmod(t, beat) < beat * 0.45
	_halo(pen, x, y, 40.0, ICE, 0.5)
	_hoop(pen, x, y, 25.0, 8.4, LakePen.INK)
	_hoop(pen, x, y, 25.0, 5.0, BLUE_DARK)
	if left > 0.01:
		_hoop(pen, x, y, 25.0, 5.0, Color.WHITE if ok or left >= 0.5 else RED_SOON, -TAU / 4.0, -TAU / 4.0 + TAU * left, 1.0, false)
	_disc(pen, x, y + 3.0, 18.0, BLUE_DEEP)
	pen.piece("duel_paw_tired", x, y - (0.0 if down else 3.0), 34.0)
	if left > 0.0:
		_finger(pen, x + (0.0 if down else 5.0), y + (0.0 if down else 7.0), 1.0, 23.0)
	var pop := 1.14 if down else 1.0
	pen.save()
	pen.move(w * 0.76, y)
	pen.grow(pop, pop)
	pen.text(str(n), 0.0, 0.0, 30.0, LakePen.SUN if ok else LakePen.CREAM, "center", 6.0, LakePen.INK)
	pen.restore()
	_mark(pen, ok, (t - (1.62 if ok else 0.74)) / 0.18)


## Vaga-lume: a patinha pisca antes de ficar vermelha; dá tempo de tirar o dedo.
static func _glow(pen: LakePen, t: float, ok: bool, w: float, h: float) -> void:
	var x := w * 0.45
	var y := h * 0.54
	var blink := 0.35 if ok else 9.0
	var red := 1.3 if ok else 0.62
	var lift := smoothstep(0.85, 1.12, t) if ok else 0.0
	var bad := t > red
	var warn := t > blink and not bad
	var on := bad or (warn and floori(t * 9.0) % 2 == 0)
	var shake := sin(t * 60.0) * 3.0 * maxf(0.0, 1.0 - (t - red) * 2.4) if not ok and bad else 0.0
	if ok:
		var a := t * 3.0
		_halo(pen, x, y, 46.0, LIME, 0.71 if warn else 0.38)
		pen.piece("piece_glow", x + cos(a) * 34.0, y - 6.0 + sin(a) * 14.0, 15.0)
	_halo(pen, x, y, 34.0, RED_HALO if on else PAW_GOLD, (0.95 if bad else 0.6) * 0.9)
	pen.piece("duel_paw_red" if on else "hold", x + shake, y, 40.0)
	if lift < 1.0:
		_finger(pen, x + shake + lift * 14.0, y + 2.0 + lift * 22.0, 1.0 - lift, 25.0)
	_mark(pen, ok, (t - (1.34 if ok else red + 0.08)) / 0.18)


## Girador: a argola cresce e cobre a patinha mesmo quando ela escapa um pouco.
static func _swivel(pen: LakePen, t: float, ok: bool, w: float, h: float) -> void:
	var p := Vector2(w * 0.45 + sin((t + 0.3) * 4.3) * 19.0, h * 0.54 + sin((t + 0.3) * 6.1) * 7.0)
	var r := Vector2(w * 0.45 + sin((t + 0.08) * 4.3) * 19.0, h * 0.54 + sin((t + 0.08) * 6.1) * 7.0)
	var size := lerpf(35.0, 62.0, LakeFx.back_out(clampf((t + 0.35) / 0.32, 0.0, 1.0))) if ok else 35.0
	_halo(pen, p.x, p.y, 30.0, OK_HALO if ok else Color.WHITE, 0.63 if ok else 0.18)
	pen.piece("hold", p.x, p.y, 32.0)
	pen.piece("duel_ring_ok" if ok else "duel_ring", r.x, r.y, size)
	_mark(pen, ok, (t - (1.2 if ok else 0.6)) / 0.18)


## Linha de aço: ganha uma conta a mais no cordão e aguenta.
static func _steel(pen: LakePen, t: float, ok: bool, w: float, h: float) -> void:
	var y := h * 0.55
	var n := 4 if ok else 3
	var gap := 27.0
	var x0 := w * 0.47 - gap * (n - 1) / 2.0
	var falls := {3: 1.15} if ok else {2: 0.18, 1: 0.52, 0: 0.86}  # conta -> quando cai
	var shake := sin(t * 50.0) * (0.6 if ok else 2.2)
	var cord := PackedVector2Array()
	var shine := PackedVector2Array()
	for i in 15:
		var x := lerpf(6.0, w - 6.0, i / 14.0)
		var cy := y + sin(i * 1.1) * shake * sin(PI * i / 14.0)
		cord.append(Vector2(x, cy))
		shine.append(Vector2(x, cy - 1.0))
	_line(pen, cord, 7.4, LakePen.INK)
	_line(pen, cord, 4.2, STEEL if ok else COPPER)
	if ok:
		_line(pen, shine, 1.2, Color.WHITE, 0.9)
	for i in n:
		var drop: bool = falls.has(i) and t > float(falls[i])
		var k := t - float(falls[i]) if drop else 0.0
		var born := LakeFx.back_out(clampf((t - 0.1) / 0.28, 0.0, 1.0)) if ok and i == 3 else 1.0
		var x := x0 + i * gap + k * 16.0
		var yy := y - 34.0 * k + 150.0 * k * k
		var a := clampf(1.0 - k * 1.7, 0.0, 1.0)
		if k > 0.0:
			_hoop(pen, x0 + i * gap, y, 6.0, 2.4, LakePen.INK, 0.0, TAU, 0.45)
		if born <= 0.0 or a <= 0.0:
			continue
		if ok and i == 3 and t < 0.7:
			_halo(pen, x, yy, 24.0, GOLD_HALO, 0.76 * (1.0 - t / 0.7))
		_disc(pen, x, yy, 10.4 * born, LakePen.INK, a)
		_disc(pen, x, yy, 8.0 * born, LakePen.SUN, a)
		_disc(pen, x - 2.6, yy - 2.6, 2.4 * born, BEAD_SHINE, a)
	_mark(pen, ok, (t - (1.5 if ok else 1.0)) / 0.18)
