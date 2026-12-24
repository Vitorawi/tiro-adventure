class_name CookStage
extends Node2D
## Desenho do mundo do Cozinhar junto (360 u de largura): tábua, panela, tigela, peças, creme, efeitos e a barra das
## estrelas. Só lê a `CookPlay.Run`; quem anda o jogo é a tela. Porte do desenho da prévia `cozinha_v3`.

const FONT := preload("res://assets/fonts/font_wood.tres")
const INK := Color("4a2410")
const CREAM := Color("fff3dc")
const GOLD := Color("ffd83d")
const GREEN := Color("57b53c")
const RING_GREEN := Color("6be03f")
## Fogão: largura em relação à panela e a altura do desenho em que o fundo da panela encosta na grelha.
const STOVE_W := 1.1
const STOVE_SEAT := 0.5

var run: CookPlay.Run
## Com área, desenha só a tigela pronta (cartões): o desenho perfeito ou, com `preview_played`, o que a pessoa fez.
var preview := Rect2()
var preview_played := false
## Cartão de abertura: a cozinha aparece sem a barra e sem a palavra da etapa.
var quiet := false
## Cor do prato (molho/sopa) e nome do desenho, dados pela tela.
var color := Color("ff9419")
var dark := Color("d96a05")

var _fx: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _trail: Array[Dictionary] = []
var _chunks: Array[Dictionary] = []
var _cream_cache: Dictionary = {}
var _stack: Array[Transform2D] = []
var _xf := Transform2D.IDENTITY
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _shown := 0.0
var _star_pop: Array[float] = [0.0, 0.0, 0.0]
var _badge_pop := 0.0
var _shake := 0.0
## Camadas que só se redesenham quando algo nelas muda ("bowl" fica atrás, "model" e "hud" na frente): o resto da
## etapa é barato, mas refazer creme, peças e cartão a cada quadro pesava no celular.
var part := ""
var _parts: Dictionary = {}
var _signature: Array = []
var _arcs: Dictionary = {}
static var _styles: Dictionary = {}
static var _units: Dictionary = {}
static var _flame_mesh: ArrayMesh


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rng.randomize()


func setup(value: CookPlay.Run) -> void:
	run = value
	_fx.clear()
	_texts.clear()
	_trail.clear()
	_cream_cache.clear()
	_shown = 0.0
	_star_pop = [0.0, 0.0, 0.0]
	_badge_pop = 0.0
	_chunks.clear()
	for i in 17:
		_chunks.append({"a": i / 17.0 * TAU + _rng.randf_range(-0.2, 0.2), "r": _rng.randf_range(0.28, 0.85),
			"s": _rng.randf_range(19, 25), "item": str(run.ings[i % run.ings.size()].item), "rot": _rng.randf_range(-0.4, 0.4)})
	if part == "" and not preview.has_area():
		for id: String in ["bowl", "model", "hud"]:
			if not _parts.has(id):
				var layer := CookStage.new()
				layer.part = id
				layer.visible = false
				layer.show_behind_parent = id == "bowl"
				_parts[id] = layer
				add_child(layer)
			_parts[id].setup(run)
			_parts[id]._signature = []


## Põe cada camada no lugar e pede desenho novo só se a assinatura dela mudou.
func _sync_parts() -> void:
	if _parts.is_empty() or run == null:
		return
	var plate := run.stage == 2 and not quiet
	var slide := 0.0
	if run.trans > 0.0:
		var t := 1.0 - run.trans / float(run.d.trans)
		slide = (1.0 - t * t * (3.0 - 2.0 * t)) * 420.0
	var base := Vector2(slide + (sin(_clock * 90.0) * _shake * 14.0 if _shake > 0.0 else 0.0), 0)
	var bowl: CookStage = _parts.bowl
	bowl.visible = plate
	bowl.position = base
	if plate:
		var last: Dictionary = run.pieces.back() if not run.pieces.is_empty() else {}
		var moving := not last.is_empty() and run.clock - float(last.at) < 1.3
		var cream := 0
		for stroke: Array in run.cream:
			cream += stroke.size()
		bowl._sync([run.level_fill, cream, run.cream.size(), run.pieces.size(), run.extras.size(), run.dim, run.h, color,
			_clock if moving or run.pstep == "present" else 0.0], self)
	var model: CookStage = _parts.model
	var k := clampf((run.age - 0.15) / 0.25, 0.0, 1.0)
	model.visible = plate and not run.pstep in ["present", "done"] and k > 0.0
	if model.visible:
		var size := 0.6 + 0.4 * k + sin(k * PI) * 0.1
		model.transform = Transform2D(-0.05, Vector2(size, size), 0.0, Vector2(54, run.counter() - 55.0) + base)
		model._sync([color, run.design], self)
	var hud: CookStage = _parts.hud
	hud.visible = not quiet
	if hud.visible:
		var popping := _star_pop[0] + _star_pop[1] + _star_pop[2] > 0.0
		hud._sync([snappedf(_shown, 0.002), run.score, run.stage, run.at, run.h, _clock if popping or run.gold() else 0.0], self)


func _sync(signature: Array, owner_stage: CookStage) -> void:
	if signature == _signature:
		return
	_signature = signature
	color = owner_stage.color
	dark = owner_stage.dark
	_clock = owner_stage._clock
	_shown = owner_stage._shown
	_star_pop = owner_stage._star_pop
	queue_redraw()



## Anda os efeitos (o relógio do desenho é o da tela, não o do motor, para a demonstração continuar viva).
func advance(dt: float) -> void:
	_clock += dt
	_shake = maxf(0.0, _shake - dt)
	if run != null:
		_shown += (run.bar_pos(run.fraction()) - _shown) * (1.0 - exp(-dt * 10.0))
	_badge_pop = maxf(0.0, _badge_pop - dt * 2.4)
	for i in 3:
		_star_pop[i] = maxf(0.0, _star_pop[i] - dt * 1.8)
	for i in range(_fx.size() - 1, -1, -1):
		var p := _fx[i]
		p.t += dt
		p.v += Vector2(0, float(p.g) * dt)
		p.pos += (p.v as Vector2) * dt
		p.rot += float(p.vr) * dt
		if p.t > p.life:
			_fx.remove_at(i)
	for i in range(_texts.size() - 1, -1, -1):
		_texts[i].t += dt
		if _texts[i].t > 0.8:
			_texts.remove_at(i)
	while not _trail.is_empty() and _clock - float(_trail[0].t) > 0.14:
		_trail.pop_front()
	_sync_parts()
	queue_redraw()


func trail_point(p: Vector2) -> void:
	_trail.append({"p": p, "t": _clock})
	if _trail.size() > 14:
		_trail.pop_front()


func clear_trail() -> void:
	_trail.clear()


## Eventos do motor viram efeitos (som e vibração são da tela).
func apply(event: Dictionary) -> void:
	var still := Motion.reduced
	match str(event.e):
		"judge":
			var q := int(event.q)
			var at: Vector2 = event.pos
			# No objeto só brilho; a palavra pula ao lado do Tiro, para nunca tapar o jogo.
			burst(at, [0, 4, 10][q], Color("fff1a0"), "spark")
			_texts.clear()
			_texts.append({"q": q, "pos": word_point(), "word": str(event.word), "t": 0.0})
			if q == 0 and not still:
				_shake = 0.22
		"mult":
			_badge_pop = 1.0
		"star":
			_star_pop[int(event.i)] = 1.0
			burst(Vector2(_star_x(int(event.i)), 34), 12, Color("ffe36a"), "spark")
		"cut":
			burst(event.pos, 9, Color("ff8a1e") if str(run.ing().item) == "carrot" else Color("fbe7a8"))
		"tap":
			burst(event.pos, 5, Color("fff6e0"))
		"egg_open":
			burst(event.pos, 14, Color("ffcf3d"))
		"seeds":
			for i in 9:
				fling(event.pos + Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-20, 20)),
					Vector2(_rng.randf_range(-130, 130), _rng.randf_range(-300, -100)), "seed")
		"kernel":
			if _rng.randf() < 0.45:
				fling(event.pos + Vector2(0, _rng.randf_range(-20, 20)), Vector2(_rng.randf_range(-120, 120), _rng.randf_range(-320, -120)), "kernel")
		"grain":
			if _rng.randf() < 0.3:
				var c := run.cup_rect()
				burst(Vector2(c.get_center().x + _rng.randf_range(-8, 8), c.get_center().y - 40), 1, Color("e9c077"), "dot")
		"next":
			var ing: Dictionary = run.ings[int(event.index)]
			var cy := run.chop_y()
			if str(ing.gesture) == "slice":
				for i in 8:
					fling(Vector2(_rng.randf_range(80, 280), cy), Vector2(_rng.randf_range(-160, 160), _rng.randf_range(-340, -160)), "slice", str(ing.item))
			else:
				burst(Vector2(180, cy), 14, Color("ffd45c"), "spark")
		"turn":
			_texts.clear()  # a seta grande de "Gire ao contrário!" fica livre
		"turned":
			var pot := run.pot()
			for i in 10:
				var a := i / 10.0 * TAU
				burst(Vector2(float(pot.cx) + cos(a) * float(pot.rx), float(pot.cy) + sin(a) * float(pot.ry)), 1, Color("fff1a0"), "spark")
		"spill":
			var b := run.bowl()
			for i in 16:
				var a := _rng.randf_range(0, TAU)
				fling(Vector2(float(b.cx) + cos(a) * float(b.w) * 0.38, float(b.cy) + sin(a) * float(b.h) * 0.2),
					Vector2(cos(a) * 120, _rng.randf_range(-190, -60)), "drop")
		"cream_done":
			for i in range(0, run.path.size(), 12):
				burst(run.path_point(i), 1, Color("fff1a0"), "spark")
		"land":
			var good := int(event.q) == 2
			burst(event.pos, 14 if good else 6, Color("fff1a0") if good else dark, "spark" if good else "dot")
		"cloche_up":
			var bw := run.bowl()
			burst(Vector2(float(bw.cx), float(bw.cy)), 26, Color("ffd84a"), "spark")


## Lugar da palavra do acerto: na altura da orelha do Tiro, à esquerda, longe da tábua, da panela e da tigela.
func word_point() -> Vector2:
	return Vector2(64.0, maxf(run.counter() - 116.0, 134.0))


func burst(at: Vector2, count: int, tint: Color, kind: String = "dot") -> void:
	if Motion.reduced:
		count = mini(count, 3)
	for i in count:
		var a := _rng.randf_range(0, TAU)
		var v := _rng.randf_range(60, 190)
		_fx.append({"pos": at, "v": Vector2(cos(a) * v, sin(a) * v - 90), "g": 520.0, "t": 0.0, "life": _rng.randf_range(0.35, 0.7),
			"r": _rng.randf_range(2.5, 5.0), "color": tint, "kind": kind, "rot": 0.0, "vr": 0.0})


func fling(at: Vector2, velocity: Vector2, kind: String, item: String = "") -> void:
	if Motion.reduced:
		return
	_fx.append({"pos": at, "v": velocity, "g": 700.0, "t": 0.0, "life": 0.7, "kind": kind, "item": item, "rot": 0.0,
		"vr": _rng.randf_range(-7, 7), "r": 6.0, "color": color})


func hearts(at: Vector2) -> void:
	for i in 6:
		_fx.append({"pos": at + Vector2(_rng.randf_range(-90, 90), 0), "v": Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-90, -40)),
			"g": 0.0, "t": 0.0, "life": 1.2, "r": _rng.randf_range(8, 13), "kind": "heart", "rot": 0.0, "vr": 0.0, "color": Color("ff5f7e")})


# --- Desenho ------------------------------------------------------------------

func _draw() -> void:
	if run == null:
		return
	_stack.clear()
	_xf = Transform2D.IDENTITY
	if preview.has_area():
		_draw_preview()
		return
	match part:
		"bowl": _draw_bowl_layer()
		"model": _draw_model()
		"hud": _draw_hud()
	if quiet or part != "":
		return
	var trans := float(run.d.trans)
	if _shake > 0.0:
		_push(Transform2D(0.0, Vector2(sin(_clock * 90.0) * _shake * 14.0, 0)))
	if run.trans > 0.0 and run.stage > 0:
		var t := 1.0 - run.trans / trans
		var e := t * t * (3.0 - 2.0 * t)
		_push(Transform2D(0.0, Vector2(-e * 420.0, 0)))
		_draw_stage(run.stage - 1)
		_pop()
		_push(Transform2D(0.0, Vector2((1.0 - e) * 420.0, 0)))
		_draw_stage(run.stage)
		_pop()
	else:
		_draw_stage(run.stage)
	_draw_trail()
	_draw_fx()
	_draw_badge()
	_draw_texts()
	while not _stack.is_empty():
		_pop()
	_draw_stage_word()
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_preview() -> void:
	var w := preview.size.x
	var h := preview.size.y
	var x := preview.position.x
	var y := preview.position.y
	var q := {"x": x, "y": y, "w": w, "h": h, "k": w / 344.0, "cx": x + w * 0.508, "cy": y + h * 0.385}
	_shadow(x + w / 2.0, y + h * 0.93, w * 0.47, h * 0.09)
	_img(CookArt.tex("bowl"), Rect2(x, y, w, h))
	_draw_fill(q, run.level_fill if preview_played else float(run.d.plate.pour_target))
	var center := Vector2(q.cx, q.cy)
	if preview_played:
		_cream_cache.clear()
		_draw_cream(center, q.k)
		_draw_pieces(run.pieces + run.extras, center, q.k, false)
	else:
		draw_perfect(center, q.k)


func _draw_stage(index: int) -> void:
	match index:
		0: _draw_chop()
		1: _draw_stir()
		2: _draw_plate()


func _push(t: Transform2D) -> void:
	_stack.append(_xf)
	_xf = _xf * t
	draw_set_transform_matrix(_xf)


func _pop() -> void:
	_xf = _stack.pop_back()
	draw_set_transform_matrix(_xf)


func _at(pos: Vector2, rot: float = 0.0, scale_value: Vector2 = Vector2.ONE) -> void:
	_push(Transform2D(rot, scale_value, 0.0, pos))


static func ellipse(center: Vector2, rx: float, ry: float, count: int = 48) -> PackedVector2Array:
	if not _units.has(count):
		var unit := PackedVector2Array()
		for i in count:
			unit.append(Vector2.from_angle(i / float(count) * TAU))
		_units[count] = unit
	return Transform2D(Vector2(rx, 0), Vector2(0, ry), center) * (_units[count] as PackedVector2Array)


func _oval(center: Vector2, rx: float, ry: float, fill: Color, outline: Color = Color(0, 0, 0, 0), width: float = 0.0) -> void:
	var points := ellipse(center, maxf(0.5, rx), maxf(0.5, ry), 32)
	if width > 0.0:
		var closed := points.duplicate()
		closed.append(points[0])
		draw_polyline(closed, outline, width * 2.0, true)
	if fill.a > 0.0:
		draw_colored_polygon(points, fill)
		if fill.a >= 1.0:  # o polígono não tem suavização: uma linha fina da mesma cor tira o serrilhado
			var edge := points.duplicate()
			edge.append(points[0])
			draw_polyline(edge, fill, 1.2, true)


func _shadow(x: float, y: float, rx: float, ry: float) -> void:
	_oval(Vector2(x, y), rx, ry, Color(0.27, 0.11, 0.016, 0.26))


func _textured_oval(texture: Texture2D, center: Vector2, rx: float, ry: float) -> void:
	var points := ellipse(center, rx, ry)
	draw_colored_polygon(points, Color.WHITE, ellipse(Vector2(0.5, 0.5), 0.5, 0.5), texture)


func _img(texture: Texture2D, rect: Rect2, alpha: float = 1.0) -> void:
	draw_texture_rect(texture, rect, false, Color(1, 1, 1, alpha))


func _fit(texture: Texture2D, center: Vector2, box: Vector2, alpha: float = 1.0) -> void:
	var size := texture.get_size()
	size *= minf(box.x / size.x, box.y / size.y)
	_img(texture, Rect2(center - size / 2.0, size), alpha)


func _line(a: Vector2, b: Vector2, tint: Color, width: float) -> void:
	draw_line(a, b, tint, width, true)
	if width > 3.5:  # em linha fina a ponta redonda não aparece
		draw_circle(a, width / 2.0, tint)
		draw_circle(b, width / 2.0, tint)


func _dashed(a: Vector2, b: Vector2, tint: Color, width: float, dash: float = 14.0, gap: float = 9.0) -> void:
	var total := a.distance_to(b)
	var dir := (b - a) / maxf(0.01, total)
	var at := 0.0
	while at < total:
		_line(a + dir * at, a + dir * minf(total, at + dash), tint, width)
		at += dash + gap + width


func _arrow_head(pos: Vector2, angle: float, tint: Color) -> void:
	var t := Transform2D(angle, pos)
	var points := PackedVector2Array([t * Vector2(10, 0), t * Vector2(-7, -10), t * Vector2(-7, 10)])
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, INK, 4.0, true)
	draw_colored_polygon(points, tint)


func word(value: String, pos: Vector2, size: int, fill: Color = Color("fff3c4"), alpha: float = 1.0, outline: Color = Color("5b2a08")) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := pos + Vector2(-width / 2.0, FONT.get_ascent(size) * 0.5 - FONT.get_descent(size) * 0.5)
	draw_string_outline(FONT, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(size * 0.3), Color(outline, alpha))
	draw_string(FONT, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(fill, alpha))


func _rounded(rect: Rect2, radius: float, fill: Color, border: Color = Color(0, 0, 0, 0), width: float = 0.0) -> void:
	var corner := int(minf(radius, rect.size.y / 2.0))
	var key := [corner, fill.to_rgba32(), border.to_rgba32(), int(width)]
	if not _styles.has(key):
		if _styles.size() > 160:  # os selos que somem criam uma cor por quadro
			_styles.clear()
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(corner)
		style.corner_detail = 8
		if width > 0.0:
			style.border_color = border
			style.set_border_width_all(int(width))
		_styles[key] = style
	draw_style_box(_styles[key], rect)


func _pill(value: String, pos: Vector2, bg: Color, fg: Color, size: int) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 24.0
	var height := size * 1.8
	_rounded(Rect2(pos.x - width / 2.0, pos.y - height / 2.0, width, height), height / 2.0, bg, INK, 3)
	var at := Vector2(pos.x - width / 2.0 + 12.0, pos.y + FONT.get_ascent(size) * 0.5 - FONT.get_descent(size) * 0.5)
	draw_string(FONT, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fg)


func _glow(at: Vector2, radius: float, alpha: float = 1.0) -> void:
	_img(CookArt.glow(), Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), alpha)


# --- Picar --------------------------------------------------------------------

func _draw_chop() -> void:
	var cy := run.chop_y()
	var ing := run.ing()
	var g := str(ing.gesture)
	var finished := run.stage != 0
	var board := CookArt.tex("board")
	var bh := CookArt.height_for(board, 344.0)
	_shadow(180, cy + bh / 2.0 - 8.0, 168, 16)
	_img(board, Rect2(8, cy - bh / 2.0, 344, bh))
	var slid := false
	if not finished and run.inn > 0.0:
		_at(Vector2(run.inn * run.inn * 340.0, -sin(run.inn * PI) * 60.0))
		slid = true
	elif run.out > 0.0 and g != "slice":
		var k := maxf(0.0, run.out - 0.4) / 0.4 if g == "egg" else minf(1.0, run.out / 0.45)
		_at(Vector2(-k * k * 380.0, -sin(k * PI) * 50.0))
		slid = true
	match g:
		"slice": _draw_strip(ing, cy)
		"egg": _draw_egg(cy)
		"pumpkin": _draw_pumpkin(cy)
		"corn": _draw_corn(cy)
		_: _draw_cup(ing, cy)
	if slid:
		_pop()
	if finished or run.inn > 0.0 or run.out > 0.0:
		return
	if run.trans <= 0.0:
		_draw_guides(g, cy)
	if g == "hold":
		_draw_meter_column(run.fill, float(run.d.hold.target), float(run.d.hold.band) * run.scale, cy - 66.0, cy + 82.0)


func _slice_tex(ing: Dictionary) -> String:
	var name := str(ing.get("slice", "coin"))
	return "slice_%d" % (1 + run.hit % 3) if name == "slices" else name


## Tira deitada na tábua: o que falta cortar, a face do corte e as fatias já cortadas à esquerda.
func _draw_strip(ing: Dictionary, cy: float) -> void:
	var def := run.strip()
	var cuts: Array = def.cuts
	var n := run.hit
	if run.out > 0.12:
		return
	var from := float(cuts[n - 1]) if n > 0 else 0.0
	var own := str(ing.get("art", ""))
	var texture: Texture2D
	var height := 112.0
	var x0 := float(def.x0)
	var width := float(def.w)
	var profile := PackedVector2Array()
	if own != "":
		var data := CookArt.strip(own, bool(ing.get("straighten", false)))
		texture = data.tex
		profile = data.prof
		height = minf(124.0, maxf(92.0, CookArt.height_for(texture, width)))
	else:
		texture = CookArt.item_icon(str(ing.item))
		width = 150.0
		x0 = 105.0
		height = CookArt.height_for(texture, width)
	var src := texture.get_size()
	var top := cy - height / 2.0
	_shadow(x0 + width * (from + 1.0) / 2.0, cy + minf(48.0, height * 0.32), width * (1.0 - from) / 2.0, 9)
	draw_texture_rect_region(texture, Rect2(x0 + from * width, top, (1.0 - from) * width, height), Rect2(from * src.x, 0, (1.0 - from) * src.x, src.y))
	if n > 0 and not profile.is_empty():
		var column := profile[clampi(int((from + 0.004) * profile.size()), 0, profile.size() - 1)]
		var h := column.y * height / src.y
		var mid := top + (column.x + column.y / 2.0) * height / src.y
		var face: Array = ing.get("face", ["fbeab0", "f0d488"])
		if h >= 6.0:
			var at := Vector2(x0 + from * width + 1.0, mid)
			_oval(at, maxf(3.0, h * 0.15), h * 0.485, Color(str(face[0])), INK, 1.25)
			_oval(at, maxf(2.0, h * 0.085), h * 0.31, Color(str(face[1])))
	var gap := 27.0 if str(ing.item) == "carrot" else 33.0
	for i in n:
		var last := run.anim if i == n - 1 else 0.0
		var x := x0 + 16.0 + i * gap - last * 4.0
		if own == "":
			x = 46.0 + i * 26.0
		var tx := lerpf(x, x0 + width * float(cuts[i]) - 20.0, last)
		_at(Vector2(tx, cy + 6.0 - sin(last * PI) * 34.0), -0.16 - last * 0.5)
		var name := str(ing.get("slice", "coin"))
		if name == "slices":
			name = "slice_%d" % (1 + i % 3)
		if name == "coin":
			if own == "":
				var piece := src.x * 0.2
				draw_texture_rect_region(texture, Rect2(-17, -height / 2.0, 34, height), Rect2(src.x * float(cuts[i]) - piece / 2.0, 0, piece, src.y))
			else:
				_coin(17.0, 28.0)
		else:
			var art := CookArt.tex(name)
			_fit(art, Vector2.ZERO, Vector2(46, 66))
		_pop()


func _coin(rx: float, ry: float) -> void:
	_oval(Vector2.ZERO, rx, ry, Color("fbe9ad"), INK, 1.75)
	_oval(Vector2.ZERO, rx * 0.68, ry * 0.68, Color("fff5cf"))
	for i in 3:
		var a := i * TAU / 3.0 - 1.57
		draw_circle(Vector2(cos(a) * rx * 0.26, sin(a) * ry * 0.26), 2.1, Color("b98b3a"))


func _draw_egg(cy: float) -> void:
	_shadow(180, cy + 62, 58, 12)
	if run.hit >= 3:
		var k := 1.0 + sin(run.open_anim * PI) * 0.1
		var open := CookArt.tex("egg_open")
		_img(open, Rect2(180 - 100 * k, cy - 90 * k, 200 * k, CookArt.height_for(open, 200 * k)))
		return
	if run.hit == 2:
		_draw_egg_halves(cy)
		return
	var egg := CookArt.tex("egg")
	var wob := sin(_clock * 34.0) * 0.16 * run.anim if run.wobble > 0.0 else 0.0
	var pop := 1.06 if run.go() else 1.0
	_at(Vector2(180, cy + 62), wob, Vector2(pop, pop))
	_img(egg, Rect2(-52, -132, 104, CookArt.height_for(egg, 104)))
	if run.hit == 1:
		draw_polyline(PackedVector2Array([Vector2(-14, -104), Vector2(-4, -92), Vector2(-12, -80), Vector2(2, -68)]), Color("7a4420"), 3.0, true)
	_pop()


## Casca em duas metades: balançam sozinhas pedindo e abrem com o dedo.
func _draw_egg_halves(cy: float) -> void:
	var texture := CookArt.tex("egg_crack")
	var size := texture.get_size()
	var k := 128.0 / size.y
	var nudge := 0.15 if Motion.reduced else maxf(0.0, sin(_clock * 5.0)) * 0.18
	var o := maxf(run.pull, nudge) * 30.0
	if o > 1.0:
		_oval(Vector2(180, cy + 8), 6 + o * 0.9, 36, Color("fbe9b4"), Color("c99a4a"), 1.25)
		draw_circle(Vector2(180, cy + 10), minf(19.0, 4.0 + o * 0.9), Color("ffae17"))
		draw_circle(Vector2(175, cy + 3), 4.0, Color(1, 1, 1, 0.55))
	var crack: Array[Vector2] = [Vector2(0, 200), Vector2(30, 192), Vector2(50, 207), Vector2(85, 194), Vector2(118, 215), Vector2(163, 165), Vector2(207, 190), Vector2(245, 178), Vector2(280, 145)]
	var scale_x := size.x / 280.0
	var scale_y := size.y / 366.0
	for side: int in [-1, 1]:
		var points := PackedVector2Array()
		for p: Vector2 in crack:
			points.append(Vector2(p.x * scale_x, p.y * scale_y))
		if side < 0:
			points.append_array([Vector2(size.x, 0), Vector2(0, 0)])
		else:
			points.append_array([Vector2(size.x, size.y), Vector2(0, size.y)])
		var uvs := PackedVector2Array()
		for p: Vector2 in points:
			uvs.append(p / size)
		_at(Vector2(180 + side * o, cy + 8), -PI / 2.0 + side * o * 0.008, Vector2(k, k))
		_push(Transform2D(0.0, Vector2(-size.x / 2.0, -198.0 * scale_y)))
		draw_colored_polygon(points, Color.WHITE, uvs, texture)
		_pop()
		_pop()


func _draw_pumpkin(cy: float) -> void:
	_shadow(180, cy + 72, 150 if run.hit > 0 else 80, 13)
	if run.hit == 0:
		_fit(CookArt.tex("pumpkin"), Vector2(180, cy + 2), Vector2(148, 148))
		return
	var open := CookArt.tex("pumpkin_open")
	var w := 290.0
	var h := CookArt.height_for(open, w)
	var sp := 1.0 + sin(run.open_anim * PI) * 0.08
	_img(open, Rect2(180 - w * sp / 2.0, cy - h / 2.0, w * sp, h))
	for k in 2:
		if run.cleared[k]:
			_at(Vector2(180 - w / 2.0 + w * (0.745 if k else 0.255), cy - h / 2.0 + h * 0.56), 0.35 if k else -0.35)
			_oval(Vector2.ZERO, w * 0.092, h * 0.27, Color("f08b0c"), Color("c95f05"), 1.5)
			_oval(Vector2(0, 4), w * 0.055, h * 0.17, Color("ffa418"))
			_pop()


func _draw_corn(cy: float) -> void:
	var corn := CookArt.tex("corn")
	var w := 290.0
	var h := CookArt.height_for(corn, w)
	var x := 34.0
	var y := cy - h / 2.0
	_shadow(182, cy + h * 0.36, 130, 11)
	_img(CookArt.tex("corn_bare"), Rect2(x, y, w, h))
	var progress := minf(1.0, (run.hit + run.scrub / float(run.d.chop.corn_dist) * run.scale) / 4.0)
	if progress >= 1.0:
		return
	var cut := 0.0 if progress <= 0.0 else 0.27 + 0.73 * progress
	var src := corn.get_size()
	draw_texture_rect_region(corn, Rect2(x + cut * w, y, (1.0 - cut) * w, h), Rect2(cut * src.x, 0, (1.0 - cut) * src.x, src.y))
	if progress > 0.0:
		draw_texture_rect_region(corn, Rect2(x, y, 0.27 * w, h), Rect2(0, 0, 0.27 * src.x, src.y))


func _cup_point(cup: Rect2, fx: float, fy: float) -> Vector2:
	return cup.position + Vector2(fx * cup.size.x, fy * cup.size.y)


## Copo medidor (grãos, farinha, leite) e o saco ou o próprio item despejando.
func _draw_cup(ing: Dictionary, cy: float) -> void:
	var cup := run.cup_rect()
	var glass := CookArt.tex("cup")
	var bottom := 0.875
	var top := 0.12
	var level := func(f: float) -> float: return cup.position.y + (bottom - (bottom - top) * f) * cup.size.y
	_shadow(cup.get_center().x - 12, cup.end.y - 4, 78, 11)
	_img(glass, cup)
	var milk := str(ing.item) == "milk"
	var grain := Color("f7f4ea") if milk else (Color("f6f0e0") if str(ing.item) in ["rice", "flour", "wheat"] else Color("d99f45"))
	if run.fill > 0.0:
		var ly: float = level.call(run.fill)
		var points := PackedVector2Array()
		for i in 11:
			var fx := 0.11 + (0.74 - 0.11) * i / 10.0
			points.append(Vector2(cup.position.x + fx * cup.size.x, ly + (0.0 if milk else sin(i * 2.1) * 2.5)))
		points.append(_cup_point(cup, 0.70, 0.86))
		points.append(_cup_point(cup, 0.55, 0.89))
		points.append(_cup_point(cup, 0.30, 0.89))
		points.append(_cup_point(cup, 0.17, 0.86))
		draw_colored_polygon(points, grain)
		if not milk:
			for i in 70:
				var ox := cup.position.x + (0.18 + float((i * 47) % 101) / 101.0 * 0.5) * cup.size.x
				var oy := cup.position.y + cup.size.y * 0.86 - float((i * 29) % 83) / 83.0 * cup.size.y * 0.74
				if oy < ly + 5.0:
					continue
				_at(Vector2(ox, oy), i)
				_oval(Vector2.ZERO, 6, 3.8, grain.lightened(0.3) if i % 3 else grain.darkened(0.08), grain.darkened(0.4), 0.8)
				_pop()
	var o: Dictionary = run.d.hold
	var band := float(o.band) * run.scale
	var hi: float = level.call(float(o.target) + band)
	var lo: float = level.call(float(o.target) - band)
	draw_colored_polygon(PackedVector2Array([_cup_point(cup, 0.11, 0), Vector2(cup.position.x + 0.11 * cup.size.x, hi),
		Vector2(cup.position.x + 0.73 * cup.size.x, hi), _cup_point(cup, 0.73, 0)]), Color(0, 0, 0, 0))
	draw_rect(Rect2(cup.position.x + 0.11 * cup.size.x, hi, 0.62 * cup.size.x, lo - hi), Color(0.36, 0.78, 0.31, 0.34))
	_img(glass, cup, 0.14)
	var ty: float = level.call(float(o.target))
	_line(Vector2(cup.position.x + cup.size.x * 0.08, ty), Vector2(cup.position.x + cup.size.x * 0.77, ty), Color("8a4b05"), 7)
	_line(Vector2(cup.position.x + cup.size.x * 0.08, ty), Vector2(cup.position.x + cup.size.x * 0.77, ty), Color("ffd23a"), 3.5)
	_arrow_head(Vector2(cup.position.x + cup.size.x * 0.04, ty), 0.0, Color("ffd23a"))
	var bag: Texture2D = CookArt.tex(str(ing.bag)) if ing.has("bag") else CookArt.item_icon(str(ing.item))
	_at(Vector2(78, cup.position.y - 2), 0.42 if run.pouring else 0.06)
	_fit(bag, Vector2(0, -4), Vector2(124, 116))
	_pop()
	if run.pouring:
		var target_y: float = level.call(run.fill)
		for i in 16:
			var k := fmod(_clock * 2.2 + i / 16.0, 1.0)
			var p := Vector2(lerpf(128, cup.get_center().x - 10, k), lerpf(cup.position.y + 18, target_y, k * k))
			_at(p + Vector2(sin(i * 5.0) * 5.0, 0), i)
			_oval(Vector2.ZERO, 5, 3, grain if i % 2 else grain.darkened(0.15))
			_pop()


## Anel que fecha na hora certa: verde quando vale Perfeito.
func _ring(at: Vector2, p: float) -> void:
	var k := clampf(p, 0.0, 1.0)
	var radius := lerpf(56.0, 22.0, k)
	var ready := p >= float(run.d.chop.perfect_from) / run.scale
	if ready:
		draw_circle(at, radius, Color(0.43, 0.88, 0.27, 0.38))
	draw_arc(at, radius, 0, TAU, 48, Color(0.29, 0.14, 0.06, 0.75), 12.0 if ready else 8.0, true)
	draw_arc(at, radius, 0, TAU, 48, RING_GREEN if ready else Color.WHITE, 8.0 if ready else 4.5, true)
	for i in 14:
		draw_arc(at, 22.0, i / 14.0 * TAU, (i + 0.55) / 14.0 * TAU, 4, Color(1.0, 0.84, 0.24, 0.95), 2.5, true)


func _arrow_art(center: Vector2, width: float, angle: float = 0.0) -> void:
	var art := CookArt.tex("arrow")
	var h := CookArt.height_for(art, width)
	_at(center, angle)
	_img(art, Rect2(-width / 2.0, -h / 2.0, width, h))
	_pop()


func _draw_guides(g: String, cy: float) -> void:
	var p := run.ring_p()
	var bob := 0.0 if Motion.reduced else maxf(0.0, sin(_clock * 5.0)) * 9.0
	match g:
		"slice":
			var cuts: Array = run.strip().cuts
			for k in range(cuts.size() - 1, run.hit - 1, -1):
				var x := run.line_x(k)
				if str(run.ing().get("art", "")) == "":
					x = 105.0 + 150.0 * float(cuts[k])
				var current := k == run.hit
				if current:
					_dashed(Vector2(x, cy - 64), Vector2(x, cy + 64), Color(1.0, 0.81, 0.16, 0.45), 13)
				_dashed(Vector2(x, cy - 64), Vector2(x, cy + 64), GOLD if current else Color(1, 1, 1, 0.85), 7.0 if current else 3.0)
				if current:
					_ring(Vector2(x, cy), p)
		"egg":
			if run.hit < 2:
				_ring(Vector2(180, cy - 2), p)
			else:
				_arrow_art(Vector2(84 - bob, cy), 62, PI)
				_arrow_art(Vector2(276 + bob, cy), 62)
		"pumpkin":
			if run.hit == 0:
				_dashed(Vector2(180, cy - 96), Vector2(180, cy + 90), Color(1.0, 0.81, 0.16, 0.45), 12)
				_dashed(Vector2(180, cy - 96), Vector2(180, cy + 90), Color("fff1a8"), 6)
				_ring(Vector2(180, cy), p)
			else:
				for k in 2:
					if not run.cleared[k]:
						var grow := sin(_clock * 7.0) * 3.0
						var points := ellipse(Vector2(251 if k else 109, cy + 8), 30 + grow, 40 + grow, 32)
						points.append(points[0])
						draw_polyline(points, Color(1.0, 0.81, 0.16, 0.4), 11, true)
						draw_polyline(points, Color("ffe14a"), 5, true)
		"corn":
			_arrow_art(Vector2(122 - bob, cy + 74), 66, PI)
			_arrow_art(Vector2(238 + bob, cy + 74), 66)


## Medidor em coluna (azul falta, verde certo, vermelho passou) com o ponteiro.
## Faixa colorida com o brilho das barras do jogo, por baixo da moldura (que tem o miolo vazado).
func _zone(points: PackedVector2Array, uvs: PackedVector2Array, name: String) -> void:
	draw_colored_polygon(points, Color.WHITE, uvs, CookArt.tex(name))


func _zone_rect(x: float, y0: float, y1: float, name: String) -> void:
	var r := 9.5
	_zone(PackedVector2Array([Vector2(x - r, y0), Vector2(x - r, y1), Vector2(x + r, y1), Vector2(x + r, y0)]),
		PackedVector2Array([Vector2(0.5, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0.5, 1)]), name)


func _draw_meter_column(level: float, target: float, band: float, top: float, bot: float) -> void:
	var a := target - band
	var b := target + band
	var x := 336.0
	var at := func(v: float) -> float: return bot - (bot - top) * v
	_zone_rect(x, at.call(a), bot + 9.5, "zone_blue")
	_zone_rect(x, top - 9.5, at.call(b), "zone_red")
	_zone_rect(x, at.call(b), at.call(a), "zone_green")
	if level >= a and level <= b:
		draw_rect(Rect2(x - 9, at.call(b), 18, at.call(a) - at.call(b)), Color(1, 1, 0.75, 0.3 + 0.2 * sin(_clock * 12.0)))
	var frame := CookArt.tex("gauge_col")
	var cap := 48.0
	var h := frame.get_height()
	draw_texture_rect_region(frame, Rect2(x - 16, top - 16, 32, 16), Rect2(0, 0, 96, cap))
	draw_texture_rect_region(frame, Rect2(x - 16, top, 32, bot - top), Rect2(0, cap, 96, h - cap * 2.0))
	draw_texture_rect_region(frame, Rect2(x - 16, bot, 32, 16), Rect2(0, h - cap, 96, cap))
	_at(Vector2(x - 12, at.call(level)), -PI / 2.0)
	_img(CookArt.tex("pointer"), Rect2(-13, -25, 26, 25))
	_pop()


# --- Mexer --------------------------------------------------------------------

func _draw_stir() -> void:
	var q := run.pot()
	var qx: float = q.x
	var qy: float = q.y
	var qw: float = q.w
	var qh: float = q.h
	var center := Vector2(q.cx, q.cy)
	var rx: float = q.rx
	var ry: float = q.ry
	var by := qy + qh
	_draw_stove(q)
	_glow(Vector2(180, by - 30), qw * 0.42, 0.55)
	for i in 9:
		var k := (i - 4) / 4.0
		_flame(Vector2(180 + k * qw * 0.33, by - 4 - k * k * 34.0), 14, 34 + (0.0 if Motion.reduced else sin(_clock * 11.0 + i * 2.3) * 6.0))
	_img(CookArt.tex("pot"), Rect2(qx, qy, qw, qh))
	_textured_oval(CookArt.radial(color.lightened(0.28), color, dark), center, rx, ry)
	_at(center, 0.0, Vector2(1, ry / rx))
	for i in 3:
		var points := PackedVector2Array()
		for k in 31:
			var a := run.swirl * 1.7 + i * 2.1 + k / 30.0 * 3.6
			var r := rx * (0.12 + k / 30.0 * 0.6 + i * 0.07)
			points.append(Vector2(cos(a) * r, sin(a) * r))
		draw_polyline(points, Color(1, 1, 1, 0.18 + minf(0.25, absf(run.w) * 0.025)), 7.0 - i, true)
	_pop()
	for chunk: Dictionary in _chunks:
		var a := float(chunk.a) + run.swirl * (1.25 - float(chunk.r) * 0.5)
		var p := center + Vector2(cos(a) * rx * float(chunk.r), sin(a) * ry * float(chunk.r) + (0.0 if Motion.reduced else sin(_clock * 3.0 + float(chunk.a) * 3.0) * 1.5))
		_chunk(p, float(chunk.s), str(chunk.item), float(chunk.rot) + a * 0.3)
	var spoon_at := run.spoon()
	var ring := ellipse(spoon_at + Vector2(0, 4), 30, 11, 24)
	ring.append(ring[0])
	draw_polyline(ring, Color(1, 1, 1, 0.55), 3, true)
	var spoon := CookArt.tex("spoon")
	var sw := qw * 0.54
	var sh := CookArt.height_for(spoon, sw)
	_img(spoon, Rect2(spoon_at.x - sw * 0.2, spoon_at.y - sh * 0.8, sw, sh))
	_oval(spoon_at + Vector2(0, 12), 36, 15, Color(color, 0.55))
	if not Motion.reduced:
		for i in 3:
			var k := fmod(_clock * 0.35 + i / 3.0, 1.0)
			_img(CookArt.tex("steam"), Rect2(center.x - 80 + i * 66 + sin(_clock + i) * 8.0, center.y - 30 - k * 90.0, 34, 41), sin(k * PI) * 0.55)
	if run.stage != 1:
		return
	_draw_flow(q)
	if run.turn.is_empty():
		_draw_stir_meter(q)


## A chama é uma malha feita uma vez (unidade: largura e altura 1), com a beirada esfumada; cada uma só muda de tamanho.
func _flame(at: Vector2, w: float, h: float) -> void:
	if _flame_mesh == null:
		_flame_mesh = ArrayMesh.new()
		for layer: Array in [[1.0, 1.0, Color("ff8b1f")], [0.55, 0.62, Color("ffe05a")]]:
			var vertices := PackedVector2Array([Vector2(0, -0.35 * float(layer[1]))])
			var colors := PackedColorArray([layer[2]])
			var indices := PackedInt32Array()
			for i in 24:  # gota: ponta em cima, barriga redonda embaixo
				var a := i / 24.0 * TAU
				var p := Vector2(sin(a) * pow(sin(a / 2.0), 1.4) * 0.72 * float(layer[0]), (-0.5 - cos(a) * 0.5) * float(layer[1]))
				var out := p + (p - vertices[0]).normalized() * Vector2(0.07, 0.03)
				vertices.append_array([p, out])
				colors.append_array([layer[2], Color(layer[2] as Color, 0.0)])
				var here := 1 + i * 2
				var next := 1 + ((i + 1) % 24) * 2
				indices.append_array([0, here, next, here, here + 1, next, next, here + 1, next + 1])
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_INDEX] = indices
			_flame_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	draw_mesh(_flame_mesh, null, Transform2D(Vector2(w, 0), Vector2(0, h), at))


func _chunk(at: Vector2, s: float, item: String, rot: float) -> void:
	_at(at, rot)
	match item:
		"carrot":
			var cube := CookArt.tex("cube_%d" % (1 + int(s) % 3))
			_img(cube, Rect2(-s / 2.0, -s / 2.0, s, s * 1.08))
		"pumpkin":
			_rounded(Rect2(-s / 2.0, -s / 2.0, s, s * 0.85), 5, Color("ffb52b"), INK, 2)
		"egg":
			_rounded(Rect2(-s / 2.0, -s / 2.0, s, s * 0.85), 7, Color("fff6dd"), INK, 2)
			draw_circle(Vector2(1, -1), s * 0.18, Color("ffc328"))
		"corn":
			_oval(Vector2.ZERO, s * 0.36, s * 0.42, Color("ffd32b"), INK, 1.25)
		"banana":
			_coin(s * 0.52, s * 0.42)
		"potato":
			_img(CookArt.tex("potato_cube_%d" % (1 + int(s) % 3)), Rect2(-s / 2.0, -s / 2.0, s, s))
		_:
			var tint := item_color(item)
			_oval(Vector2.ZERO, s * 0.45, s * 0.32, tint, tint.darkened(0.45), 1.25)
	_pop()


## Cor do molho: sempre apetitosa (`cook_play.json → soup`); item sem cor própria usa a do ingrediente, mais viva.
static func soup_color(item: String) -> Color:
	var soup: Dictionary = CookPlay.data().get("soup", {})
	if soup.has(item):
		return Color(str(soup[item]))
	var tint := item_color(item)
	return Color.from_hsv(tint.h, tint.s, maxf(tint.v, 0.95))


static func item_color(item: String) -> Color:
	var colors: Dictionary = Database.cooking.get("colors", {})
	return Color(str(colors.get(DishRules.ingredient_of_item(item), colors.get("default", "e0b070"))))


## Setas que correm pela beirada no sentido do giro; na troca, o anel que enche e a seta grande ao contrário.
func _draw_flow(q: Dictionary) -> void:
	if not run.started:
		return
	var center := Vector2(q.cx, q.cy)
	var rx: float = q.rx
	var ry: float = q.ry
	if not run.turn.is_empty():
		_oval(center, rx, ry, Color(0.55, 0.2, 0.02, 0.26))
		_at(center, 0.0, Vector2(run.dir, ry / rx))
		var radius := rx * 0.93
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(1.0, 0.95, 0.77, 0.5), 9, true)
		if float(run.turn.p) > 0.01:
			draw_arc(Vector2.ZERO, radius, -PI / 2.0, -PI / 2.0 + TAU * minf(1.0, float(run.turn.p)), 64, RING_GREEN, 13, true)
		_pop()
		var art := CookArt.tex("arrow_turn")
		var w := rx * 1.05
		var h := CookArt.height_for(art, w)
		var spin := 0.0 if Motion.reduced else fmod(_clock * 2.6, TAU)
		_at(center, spin * run.dir, Vector2(run.dir, 1))
		_img(art, Rect2(-w / 2.0, -h / 2.0, w, h))
		_pop()
		return
	var move := _clock * 1.5 * run.sgn
	var soon := run.soon_turn()
	var alpha := 0.55 + 0.45 * sin(_clock * 16.0) if soon else 0.75
	for i in 10:
		var a := i / 10.0 * TAU + move
		var p := center + Vector2(cos(a) * rx * 0.93, sin(a) * ry * 0.93)
		var heading := atan2(cos(a) * ry * run.sgn, -sin(a) * rx * run.sgn)
		_at(p, heading)
		var chevron := PackedVector2Array([Vector2(-5, -8), Vector2(4, 0), Vector2(-5, 8)])
		draw_polyline(chevron, Color(INK, alpha), 9, true)
		draw_polyline(chevron, Color(Color("ff9a2e") if soon else Color("fff3c4"), alpha), 4.5, true)
		_pop()


## Fogão de bancada debaixo da panela; o relógio da etapa fica no painel dele, entre os botões.
func _draw_stove(q: Dictionary) -> void:
	var stove := CookArt.tex("stove")
	var w: float = float(q.w) * STOVE_W
	var h := CookArt.height_for(stove, w)
	var top: float = float(q.y) + float(q.h) - h * STOVE_SEAT
	_shadow(180, top + h * 0.97, w * 0.48, 9)
	_img(stove, Rect2(180 - w / 2.0, top, w, h))
	var k := clampf(run.stir_t / float(run.d.stir.time), 0.0, 1.0)
	var bar := Rect2(180 - w * 0.15, top + h * 0.79 - 12.0, w * 0.30, 24)
	CookArt.pill(self, "leash/hud/track", bar, 36)
	var inner := bar.grow(-6.5)
	CookArt.pill(self, "leash/hud/fill", Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * (1.0 - k)), inner.size.y)), 21)


## Pedaço do arco (ângulos a..b) em polígono com o brilho atravessado; guardado, porque as faixas não mudam na partida.
func _arc_zone(center: Vector2, radius: float, a: float, b: float, name: String) -> void:
	var key := [center, radius, a, b]
	if not _arcs.has(key):
		if _arcs.size() > 24:
			_arcs.clear()
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 17:
			points.append(center + Vector2.from_angle(lerpf(a, b, i / 16.0)) * (radius + 9.5))
			uvs.append(Vector2(0.5, 0))
		for i in 17:
			points.append(center + Vector2.from_angle(lerpf(b, a, i / 16.0)) * (radius - 9.5))
			uvs.append(Vector2(0.5, 1))
		_arcs[key] = [points, uvs]
	_zone(_arcs[key][0], _arcs[key][1], name)


## Medidor em arco acima da panela: faixas embaixo, moldura creme por cima e o ponteiro dourado.
func _draw_stir_meter(q: Dictionary) -> void:
	var cfg: Dictionary = run.d.stir
	var radius: float = float(q.w) * 0.62
	var center := Vector2(180, float(q.y) - 8.0 + radius)
	var a0 := -PI / 2.0 - 0.66
	var a1 := -PI / 2.0 + 0.66
	var meter_max := float(cfg.meter_max)
	var at := func(v: float) -> float: return a0 + (a1 - a0) * clampf(v / meter_max, 0.0, 1.0)
	var g := run.green()
	var cap := 9.5 / radius
	_arc_zone(center, radius, a0 - cap, at.call(g.x), "zone_blue")
	_arc_zone(center, radius, at.call(g.y), a1 + cap, "zone_red")
	_arc_zone(center, radius, at.call(g.x), at.call(g.y), "zone_green")
	if run.speed_n >= g.x and run.speed_n <= g.y:
		draw_arc(center, radius, at.call(g.x), at.call(g.y), 24, Color(1, 1, 0.75, 0.28 + 0.16 * sin(_clock * 12.0)), 17)
	var frame := CookArt.tex("gauge_arc")
	var k := radius / 213.28
	var w := frame.get_width() / 3.0 * k
	_img(frame, Rect2(180 - w / 2.0, center.y - (213.28 + 16.0) * k, w, frame.get_height() / 3.0 * k))
	var a: float = at.call(run.speed_n)
	_at(center + Vector2.from_angle(a) * (radius + 1.0), a + PI / 2.0)
	_img(CookArt.tex("pointer"), Rect2(-15, -25, 30, 29))
	_pop()


# --- Montar -------------------------------------------------------------------

func _fill_oval(q: Dictionary, f: float) -> Dictionary:
	var k := clampf(f / float(run.d.plate.pour_target), 0.0, 1.3)
	return {"c": Vector2(q.cx, float(q.y) + float(q.h) * lerpf(0.47, 0.385, k)), "rx": float(q.w) * lerpf(0.27, 0.368, k),
		"ry": float(q.h) * lerpf(0.17, 0.272, k)}


func draw_bowl(q: Dictionary, level: float) -> void:
	var x: float = q.x
	var y: float = q.y
	var w: float = q.w
	var h: float = q.h
	_shadow(180, y + h * 0.93, w * 0.47, h * 0.09)
	_img(CookArt.tex("bowl"), Rect2(x, y, w, h))
	_draw_fill(q, level)


func _draw_fill(q: Dictionary, level: float) -> void:
	var y: float = q.y
	var w: float = q.w
	var h: float = q.h
	if level <= 0.01:
		return
	var fill := _fill_oval(q, level)
	var clip := ellipse(Vector2(q.cx, y + h * 0.358), w * 0.386, h * 0.322)
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(ellipse(fill.c, fill.rx, fill.ry), clip):
		var uvs := PackedVector2Array()
		for p: Vector2 in piece:
			uvs.append(Vector2(0.5, 0.5) + (p - (fill.c as Vector2)) / Vector2(float(fill.rx) * 2.0, float(fill.ry) * 2.0))
		draw_colored_polygon(piece, Color.WHITE, uvs, CookArt.radial(color.lightened(0.22), color, dark))
	if level > 0.3:
		for arc: Array in [[0.86, 0.4, 2.6], [0.8, 3.6, 5.2]]:
			var points := PackedVector2Array()
			for i in 17:
				var a := lerpf(arc[1], arc[2], i / 16.0)
				points.append((fill.c as Vector2) + Vector2(cos(a) * float(fill.rx), sin(a) * float(fill.ry)) * float(arc[0]))
			draw_polyline(points, Color(1, 1, 1, 0.16), 5, true)


## O que quase não muda na etapa Montar: bandeja, tigela, molho, creme já posto e peças no lugar.
func _draw_bowl_layer() -> void:
	var q := run.bowl()
	if run.dim > 0.0:
		draw_rect(Rect2(-200, -200, 760, run.h + 400), Color(0.16, 0.055, 0.016, 0.38 * run.dim))
	if run.pstep == "present":
		_rays(q)
	var tray := CookArt.tex("tray")
	var tw := minf(356.0, float(q.w) * 1.1)
	var th := CookArt.height_for(tray, tw)
	_shadow(180, float(q.tray_bottom) - 10.0, tw * 0.47, 18)
	_img(tray, Rect2(180 - tw / 2.0, float(q.tray_bottom) - th, tw, th))
	draw_bowl(q, run.level_fill)
	_draw_cream(Vector2(q.cx, q.cy), float(q.k))
	_draw_pieces(run.pieces + run.extras, Vector2(q.cx, q.cy), float(q.k))


func _draw_plate() -> void:
	var q := run.bowl()
	match run.pstep:
		"pour":
			_draw_pour(q)
		"cream":
			_draw_piping(q)
		"pause":
			if not run.after_cream:
				_draw_piping(q)
	if run.pstep == "drop":
		_draw_drop(q)
	elif run.open_t > 0.0 and run.pstep != "present" and not run.pieces.is_empty():
		_draw_tongs(run.open_pos, run.piece_size(run.pieces.back().slot), float(q.k), true, minf(1.0, run.open_t * 8.0))
	if run.pstep == "present" and not Motion.reduced:
		_draw_cloche(q)


## Alisa o traço (só no desenho) para o creme não ter quinas; o que já está pronto fica em cache.
func _smooth(stroke: Array) -> PackedVector3Array:
	var passes := int(run.d.plate.cream.smooth)
	var out := PackedVector3Array(stroke)
	var n := out.size()
	for k in passes:
		var prev := out[0]
		for i in range(1, n - 1):
			var current := out[i]
			out[i] = Vector3((prev.x + 2.0 * current.x + out[i + 1].x) / 4.0, (prev.y + 2.0 * current.y + out[i + 1].y) / 4.0, current.z)
			prev = current
	return out


func _draw_cream(center: Vector2, k: float) -> void:
	var squash := float(run.d.plate.squash)
	var strokes: Array = []
	for i in run.cream.size():
		var stroke: Array = run.cream[i]
		var cached: Array = _cream_cache.get(i, [0, PackedVector3Array()])
		if int(cached[0]) != stroke.size():
			cached = [stroke.size(), _smooth(stroke)]
			_cream_cache[i] = cached
		strokes.append(cached[1])
	draw_cream_strokes(strokes, center, k, squash)


## Creme com relevo: contorno, corpo, luz e brilho.
func draw_cream_strokes(strokes: Array, center: Vector2, k: float, squash: float) -> void:
	for layer: Array in [[Color("b8701f"), 1.0, 3.2, 0.16], [Color("f6e2b8"), 1.0, 0.0, 0.0], [Color("fff6de"), 0.74, 0.0, -0.08], [Color.WHITE, 0.22, 0.0, -0.22]]:
		var tint: Color = layer[0]
		var factor: float = layer[1]
		var extra: float = layer[2]
		var lift: float = layer[3]
		for stroke: PackedVector3Array in strokes:
			var n := stroke.size()
			var i := 0
			while i < n:
				var end := mini(n, i + 7)
				var points := PackedVector2Array()
				var width := 0.0
				for j in range(i, end):
					var p := stroke[j]
					points.append(center + Vector2(p.x * k, p.y * squash * k + lift * p.z * k))
					width += p.z
				width = (width / float(end - i) * factor + extra) * k
				if points.size() > 1:
					draw_polyline(points, tint, width, true)
				draw_circle(points[0], width / 2.0, tint)
				draw_circle(points[points.size() - 1], width / 2.0, tint)
				if end >= n:
					break
				i = end - 1


func _draw_piece(slot: Dictionary, at: Vector2, k: float, rot: float, shade: bool) -> void:
	var size := run.piece_size(slot)
	var texture := CookArt.tex(str(slot.img))
	var flip := -1.0 if bool(slot.get("flip", false)) else 1.0
	if shade:
		var dark_sil: Texture2D = CookArt.silhouettes(str(slot.img)).dark
		var scale_value := size.y / texture.get_height()
		var pad := CookArt.SIL_PAD * scale_value
		for off: Array in [[3.0, 0.22], [6.0, 0.12]]:
			_at(at + Vector2(0, float(off[0]) * k))
			_push(Transform2D(rot, Vector2(k * flip, k * float(run.d.plate.piece_squash)), 0.0, Vector2.ZERO))
			_img(dark_sil, Rect2(-size / 2.0 - Vector2(pad, pad), size + Vector2(pad, pad) * 2.0), off[1])
			_pop()
			_pop()
	_push(Transform2D(0.0, at))
	_push(Transform2D(0.0, Vector2(k, k * float(run.d.plate.piece_squash)), 0.0, Vector2.ZERO))
	_push(Transform2D(rot, Vector2(flip, 1.0), 0.0, Vector2.ZERO))
	_img(texture, Rect2(-size / 2.0, size))
	_pop()
	_pop()
	_pop()


## Peças do desenho, de baixo para cima; a recém-caída amassa um pouco.
func _draw_pieces(list: Array, center: Vector2, k: float, animated: bool = true) -> void:
	var squash := float(run.d.plate.squash)
	var ordered := list.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var za := int(a.slot.get("z", 2))
		var zb := int(b.slot.get("z", 2))
		return za < zb if za != zb else float(a.y) < float(b.y))
	for piece: Dictionary in ordered:
		if animated and run.clock < float(piece.at):
			continue
		var at := center + Vector2(float(piece.x), float(piece.y)) * k
		var settle := clampf(1.0 - (run.clock - float(piece.at)) * 4.0, 0.0, 1.0) if animated else 0.0
		if animated and bool(piece.gold) and run.clock - float(piece.at) < 1.2:
			_glow(at, float(piece.slot.h) * 0.75 * k)
		_at(at, 0.0, Vector2(1.0 + settle * 0.22, 1.0 - settle * 0.24))
		_draw_piece(piece.slot, Vector2.ZERO, k, float(piece.slot.get("rot", 0.0)) + float(piece.tilt), true)
		_pop()


## O prato desenhado sem erro (cartão modelo e cartões).
func draw_perfect(center: Vector2, k: float) -> void:
	var squash := float(run.d.plate.squash)
	var width := float(run.d.plate.cream.width)
	var flat := PackedVector3Array()
	for p: Vector2 in run.path:
		flat.append(Vector3(p.x, p.y / squash, width))
	draw_cream_strokes([flat], center, k, squash)
	var list: Array = []
	for slot: Dictionary in run.slots + (CookPlay.design(run.design).extras as Array):
		list.append({"slot": slot, "x": float(slot.x), "y": float(slot.y), "tilt": 0.0, "at": 0.0, "gold": false})
	_draw_pieces(list, center, k, false)


func _draw_pour(q: Dictionary) -> void:
	var p: Dictionary = run.d.plate
	var band := float(p.pour_band) * run.scale
	var lo := _fill_oval(q, float(p.pour_target) - band)
	var hi := _fill_oval(q, minf(1.0, float(p.pour_target) + band))
	var inside := run.pour_zone() == 1
	var outer := ellipse(hi.c, hi.rx, hi.ry)
	var inner := ellipse(lo.c, lo.rx, lo.ry)
	var band_color := Color(0.38, 0.84, 0.24, 0.75 if inside else 0.42)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		draw_primitive(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]), PackedColorArray([band_color, band_color, band_color, band_color]), PackedVector2Array())
	var edge := Color.WHITE if inside else Color("3f9a2b")
	for ring: PackedVector2Array in [inner, outer]:
		for i in range(0, ring.size(), 3):
			draw_line(ring[i], ring[(i + 2) % ring.size()], edge, 3.5, true)
	var jx := 46.0
	var jy := maxf(run.counter() + 66.0, float(q.y) - 14.0)
	var jar := CookArt.tex("puree")
	if run.pouring:
		var e := _fill_oval(q, run.level_fill)
		var start := Vector2(jx + 34, jy + 8)
		var control := Vector2(float(q.cx) - 6.0, jy + 4)
		var end := Vector2(float(q.cx), (e.c as Vector2).y)
		var points := PackedVector2Array()
		for i in 17:
			var t := i / 16.0
			points.append(start.lerp(control, t).lerp(control.lerp(end, t), t))
		draw_polyline(points, dark, 17, true)
		draw_polyline(points, color, 12, true)
	_at(Vector2(jx, jy), 0.75 if run.pouring else 0.1)
	_fit(jar, Vector2.ZERO, Vector2(88, 84))
	if absf(color.h - 0.09) > 0.035 or color.s < 0.6:  # a cumbuca desenhada é de abóbora: outro molho pinta por cima
		_oval(Vector2(0, -13), 33, 18, dark)
		_oval(Vector2(0, -12), 31, 16, color)
	_pop()
	_draw_meter_column(run.level_fill, float(p.pour_target), band, run.counter() + 66.0, minf(run.h - 96.0, float(q.tray_bottom) - 8.0))


func _guide_dots(from: int, to: int, alpha: float) -> void:
	var i := from - (from % 6) + 6
	while i <= to:
		var p := run.path_point(i)
		var tw := 0.5 + 0.5 * sin(_clock * 5.0 - i * 0.12)
		draw_circle(p, 3.6, Color(Color("7a3c05"), alpha))
		draw_circle(p, 2.2 + tw * 0.5, Color(Color.WHITE if tw > 0.8 else Color("ffe27a"), alpha))
		i += 6


func _draw_piping(q: Dictionary) -> void:
	var n := run.path.size()
	var rest := PackedVector2Array()
	for i in range(run.path_at, n, 2):
		rest.append(run.path_point(i))
	var k: float = q.k
	if rest.size() > 1:
		draw_polyline(rest, Color(0.43, 0.19, 0.016, 0.30), 15.0 * k, true)
		draw_polyline(rest, Color(1, 1, 1, 0.38), 10.0 * k, true)
	_guide_dots(run.path_at, n - 1, 1.0)
	if not run.down:
		for i in 9:
			var p := run.path_point(run.path_at + fmod(_clock * 0.55, 1.0) * (n - 1 - run.path_at) - i * 3)
			draw_circle(p, 6.0 - i * 0.5, Color(1, 1, 1, 1.0 - i / 9.0))
	if run.path_at < 4:
		var a := run.path_point(0)
		var b := run.path_point(20)
		var pulse := fmod(_clock * 1.2, 1.0)
		draw_arc(a, 10.0 + pulse * 24.0, 0, TAU, 32, Color(RING_GREEN, 1.0 - pulse), 5, true)
		var r := 10.0 + sin(_clock * 6.0) * 2.0
		draw_circle(a, r + 3.0, INK)
		draw_circle(a, r, RING_GREEN)
		_arrow_head(b, (b - a).angle(), RING_GREEN)
	elif run.cream_idle > 1.5:
		var a := run.path_point(run.path_at + 5)
		draw_circle(a, 9.5 + sin(_clock * 7.0) * 2.0, INK)
		draw_circle(a, 7.0 + sin(_clock * 7.0) * 2.0, Color("ffc92b"))
	var nozzle := run.nozzle_point()
	var up := 0.0 if run.down else 6.0 + sin(_clock * 3.0) * 2.0
	_oval(nozzle + Vector2(3, 2), 7, 3.5, Color(0.27, 0.11, 0.016, 0.3))
	var bottle := CookArt.tex("bottle")
	var w := 82.0
	var s := w / bottle.get_width()
	_at(nozzle + Vector2(0, -up), -0.04 if run.down else 0.0)
	_img(bottle, Rect2(-6 * s, -396 * s, w, bottle.get_height() * s))
	_pop()
	_guide_dots(run.path_at, mini(n - 1, run.path_at + 24), 0.75)
	if run.path_at < 4:
		var a := run.path_point(0)
		var hop := 0.0 if Motion.reduced else absf(sin(_clock * 4.0)) * 6.0
		var x := maxf(76.0, a.x - 92.0)
		var y: float = float(q.y) - 22.0 - hop  # na madeira, acima da tigela: a seta entra, o texto não tapa o prato
		_line(Vector2(x + 34, y + 12), a + Vector2(-14 - hop, -9 - hop), INK, 9)
		_line(Vector2(x + 34, y + 12), a + Vector2(-14 - hop, -9 - hop), Color("ffe9a0"), 5)
		_arrow_head(a + Vector2(-14 - hop, -9 - hop), (a - Vector2(x + 34, y + 12)).angle(), Color("ffe9a0"))
		_pill(CookPlay.text("start_here"), Vector2(x, y), GREEN, Color.WHITE, 18)


func _draw_tongs(at: Vector2, piece: Vector2, k: float, open: bool, alpha: float) -> void:
	var tongs := CookArt.tex("tongs")
	var size := tongs.get_size()
	var f := 124.0 / size.x
	var grip := at + Vector2(minf(34.0, piece.x * k * 0.3), -minf(10.0, piece.y * k * 0.12))
	_push(Transform2D(0.0, Vector2(f, f), 0.0, grip - Vector2(82, 420) * f))
	if not open:
		_img(tongs, Rect2(Vector2.ZERO, size), alpha)
	else:
		var hinge := Vector2(436, 40) * size.x / 468.0
		var tip := Vector2(70, 450) * size.x / 468.0
		for side: int in [-1, 1]:
			# Metade da imagem de cada lado da diagonal dobradiça-ponta.
			var points := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(tip.x, size.y)] if side > 0 else [Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(tip.x, size.y)])
			var uvs := PackedVector2Array()
			for p: Vector2 in points:
				uvs.append(p / size)
			_push(Transform2D(side * 0.1, hinge) * Transform2D(0.0, -hinge))
			draw_colored_polygon(points, Color(1, 1, 1, alpha), uvs, tongs)
			_pop()
	_pop()


## Contorno do lugar da peça; aceso quando a pinça está na faixa Perfeita.
func _ghost(slot: Dictionary, at: Vector2, k: float, lit: bool, gold: bool) -> void:
	var size := run.piece_size(slot)
	var texture := CookArt.tex(str(slot.img))
	var sil := CookArt.silhouettes(str(slot.img))
	var pad := CookArt.SIL_PAD * size.y / texture.get_height()
	var rect := Rect2(-size / 2.0 - Vector2(pad, pad), size + Vector2(pad, pad) * 2.0)
	var flip := -1.0 if bool(slot.get("flip", false)) else 1.0
	_push(Transform2D(0.0, at))
	_push(Transform2D(0.0, Vector2(k, k * float(run.d.plate.piece_squash)), 0.0, Vector2.ZERO))
	_push(Transform2D(float(slot.get("rot", 0.0)), Vector2(flip, 1.0), 0.0, Vector2.ZERO))
	_img(sil.fill, rect, 0.5 if lit else 0.22)
	_img(sil.gold if lit or gold else sil.white, rect, 1.0 if lit or gold else 0.75 + sin(_clock * 6.0) * 0.25)
	if lit:
		_img(sil.gold, rect)
	_pop()
	_pop()
	_pop()


func _held() -> Vector2:
	var p := Vector2(float(run.fall.x) if not run.fall.is_empty() else run.pinch_x(), run.pinch_y())
	if run.load_t > 0.0:
		var k := 1.0 - run.load_t / float(run.d.plate.load)
		var e := k * (2.0 - k)
		p = Vector2(lerpf(410.0, p.x, e), lerpf(p.y - 60.0, p.y, e))
	return p


func _draw_drop(q: Dictionary) -> void:
	var slot: Dictionary = run.slots[mini(run.piece, run.slots.size() - 1)]
	var gold := run.gold()
	var held := _held()
	var target := run.target()
	var k: float = q.k
	var lit := run.aligned() or (not run.fall.is_empty() and absf(float(run.fall.x) - target.x) / k <= float(run.d.plate.perfect) * run.scale)
	_ghost(slot, target, k, lit, gold)
	var y := held.y
	var size := run.piece_size(slot)
	if not run.fall.is_empty():
		var t := float(run.fall.t) / float(run.d.plate.fall)
		y = lerpf(held.y, target.y, t * t)
	elif run.load_t <= 0.0:
		var top := held.y + size.y * k * 0.42
		var bot := target.y - size.y * k * 0.3 - 4.0
		if bot > top + 8.0:
			var tint := Color("ffe14a") if lit else Color(1, 1, 1, 0.95)
			_dashed(Vector2(held.x, top), Vector2(held.x, bot), tint, 3, 9, 4)
			_arrow_head(Vector2(held.x, bot + 4), PI / 2.0, tint)
	if run.open_t > 0.0 and not run.pieces.is_empty():
		_draw_tongs(run.open_pos, run.piece_size(run.pieces.back().slot), k, true, minf(1.0, run.open_t * 8.0))
	if gold:
		_glow(Vector2(held.x, y), size.y * k * 0.8 + sin(_clock * 9.0) * 6.0)
	var sway := 0.0 if not run.fall.is_empty() else sin(run.swing_t * TAU / run.swing_period()) * 0.1
	_draw_piece(slot, Vector2(held.x, y), k, float(slot.get("rot", 0.0)) + sway, false)
	if gold:
		var sparkle := CookArt.tex("sparkle")
		_img(sparkle, Rect2(held.x + 20, y - 40, 15, 18))
		_img(sparkle, Rect2(held.x - 38, y + 6, 11, 13))
	if run.fall.is_empty():
		_draw_tongs(held, size, k, false, 1.0)


func _draw_cloche(q: Dictionary) -> void:
	var cfg: Dictionary = run.d.plate.present
	var t := run.pres
	var cloche := CookArt.tex("cloche")
	var w: float = float(q.w) * 0.93
	var h := CookArt.height_for(cloche, w)
	var rest := float(q.cy) + float(q.h) * 0.25 - h
	var y := 0.0
	var side := 0.0
	var down := float(cfg.down)
	var hold := float(cfg.hold)
	if t < down:
		var k := t / down
		y = lerpf(-h - 20.0, rest, k * k)
	elif t < down + hold:
		var k := (t - down) / 0.14
		y = rest - (sin(k * PI) * 9.0 if k < 1.0 else 0.0)
	else:
		var k := clampf((t - down - hold) / float(cfg.up), 0.0, 1.0)
		y = lerpf(rest, rest - float(q.h) * 0.9, sin(k * PI / 2.0))
		side = k * k
	_at(Vector2(float(q.cx) + side * 420.0, y + h), side * 0.5)
	_img(cloche, Rect2(-w / 2.0, -h, w, h))
	_pop()
	if t > down and t < down + hold:
		var sparkle := CookArt.tex("sparkle")
		_img(sparkle, Rect2(float(q.cx) + w * 0.22, y + h * 0.2, 20, 24))
		_img(sparkle, Rect2(float(q.cx) - w * 0.34, y + h * 0.5, 13, 16))


func _rays(q: Dictionary) -> void:
	if Motion.reduced:
		return
	var cfg: Dictionary = run.d.plate.present
	var a := clampf((run.pres - float(cfg.down) - float(cfg.hold)) / 0.2, 0.0, 1.0)
	if a <= 0.0:
		return
	_at(Vector2(q.cx, q.cy), 0.0, Vector2(1, 0.85))
	for i in 12:
		var r := i / 12.0 * TAU + _clock * 0.35
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(r) * 290.0, Vector2.from_angle(r + 0.22) * 290.0]),
			PackedColorArray([Color(1.0, 0.94, 0.55, 0.85 * a), Color(1.0, 0.86, 0.24, 0.0), Color(1.0, 0.86, 0.24, 0.0)]))
	_pop()


## Cartãozinho "vai ficar assim" no canto da bancada.
func _draw_model() -> void:
	var size := Vector2(96, 82)
	_rounded(Rect2(-size / 2.0, size), 14, CREAM, Color("8a4d12"), 3)
	_oval(Vector2(0, -8), 40, 25, color)
	draw_perfect(Vector2(0, -8), 0.27)
	var name := str(CookPlay.design(run.design).name)
	var px := 16
	while px > 12 and FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 8:
		px -= 1
	draw_string(FONT, Vector2(-size.x / 2.0 + 4, size.y / 2.0 - 8), name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, px, INK)


# --- Topo, selo, textos e efeitos ----------------------------------------------

func _star_x(i: int) -> float:
	return 26.0 + 202.0 * (i + 1) / 3.0 - 12.0


func _draw_hud() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var rect := Rect2(8, 12, 240, 44)
	CookArt.pill(self, "leash/hud/track", rect, 36)
	if _shown > 0.005:
		CookArt.pill(self, "leash/hud/fill", Rect2(20, 23.5, maxf(21.0, 6.0 + 202.0 * _shown), 21), 21)
	var cuts := run.cuts()
	var list: Array = [cuts.first, cuts.second, cuts.third]
	var f := run.fraction()
	var next := float(cuts.second) if f < float(cuts.second) else (float(cuts.third) if f < float(cuts.third) else 0.0)
	var blink := run.gold() and next > 0.0 and (run.score + CookPlay.gain(2, int(run.d.gold_weight), run.combo + 1)) / run.max_total >= next
	for i in 3:
		var on := f >= float(list[i]) - 1e-9
		var at := Vector2(_star_x(i), rect.position.y + 21.0)
		var wanted := blink and float(list[i]) == next
		if wanted:
			_glow(at, 30.0 + sin(_clock * 10.0) * 5.0)
		var r := (21.0 if on else 18.0) * (1.0 + sin(_star_pop[i] * PI) * 0.6) * (1.0 + sin(_clock * 10.0) * 0.12 if wanted else 1.0)
		_fit(CookArt.tex("star_on" if on else "star_off"), at, Vector2(r, r) * 2.0)
	# Ingredientes que ainda vão para a tábua, empilhados à direita.
	if run.stage == 0:
		var rest := run.ings.slice(run.at + 1)
		for i in rest.size():
			var ing: Dictionary = rest[i]
			var at := Vector2(332, run.counter() - 28.0 - (rest.size() - 1 - i) * 50.0)
			_fit(CookArt.tex("leash/hud/ring"), at, Vector2(52, 52))
			var icon: Texture2D = CookArt.tex(str(ing.art)) if ing.has("art") else (CookArt.tex(str(ing.item)) if str(ing.item) in ["egg", "pumpkin", "corn", "oat"] else CookArt.item_icon(str(ing.item)))
			_fit(icon, at, Vector2(36, 32))


## Sequência ×1,5 / ×2 na pílula dourada dos outros minigames.
func _draw_badge() -> void:
	if run.mult <= 1.0 or run.stage == 2:
		return
	var at := Vector2(322, maxf(134.0, run.counter() - 166.0))
	var k := (1.0 if run.mult < 2.0 else 1.12) + sin(_badge_pop * PI) * 0.4
	_at(at, sin(_clock * 3.0) * 0.04 if not Motion.reduced else 0.0, Vector2(k, k))
	CookArt.pill(self, "cook_v2/cv_pill_gold", Rect2(-31, -18, 62, 36), 40)
	word("×" + str(run.mult).replace(".0", "").replace(".", ","), Vector2(0, 0), 21, Color("fffaf0"), 1.0, Color("7a3c05"))
	_pop()


## Palavra do acerto numa pílula do jogo: verde, dourada ou vermelha.
func _draw_texts() -> void:
	for t: Dictionary in _texts:
		var age: float = t.t
		var k := clampf(age / 0.14, 0.0, 1.0)
		var s := 0.5 + k * 0.5 + sin(k * PI) * 0.18
		var alpha := clampf((0.8 - age) / 0.22, 0.0, 1.0)
		var value: String = t.word
		var px := 19
		var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 30.0
		var at: Vector2 = t.pos
		at.x = maxf(at.x, width / 2.0 + 6.0)
		_at(at - Vector2(0, minf(8.0, age * 22.0)), -0.07, Vector2(s, s))
		CookArt.pill(self, ["cook_v2/cv_pill_missing", "cook_v2/cv_pill_gold", "cook_v2/cv_pill_ok"][int(t.q)], Rect2(-width / 2.0, -18, width, 36), 38, alpha)
		word(value, Vector2.ZERO, px, Color("fffaf0"), alpha, [Color("7a1f12"), Color("7a3c05"), Color("12471a")][int(t.q)])
		if int(t.q) == 2:
			_img(CookArt.tex("sparkle"), Rect2(width / 2.0 - 6, -28, 15, 19), alpha)
		_pop()


func _draw_fx() -> void:
	for p: Dictionary in _fx:
		var alpha := clampf((float(p.life) - float(p.t)) / 0.2, 0.0, 1.0)
		_at(p.pos, p.rot)
		var tint := Color(p.color, alpha)
		match str(p.kind):
			"spark":
				var r: float = p.r
				_img(CookArt.tex("sparkle"), Rect2(-r * 1.6, -r * 2.0, r * 3.2, r * 4.0), alpha)
			"heart":
				var r: float = p.r
				var points := PackedVector2Array()
				for i in 32:
					var a := i / 32.0 * TAU
					points.append(Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * r / 16.0)
				var closed := points.duplicate()
				closed.append(points[0])
				draw_polyline(closed, Color(INK, alpha), 5, true)
				draw_colored_polygon(points, tint)
			"seed":
				_oval(Vector2.ZERO, 5, 8, Color(Color("fff0c0"), alpha), Color(INK, alpha), 1.25)
			"kernel":
				_oval(Vector2.ZERO, 7, 8, Color(Color("ffd023"), alpha), Color(INK, alpha), 1.5)
			"drop":
				_oval(Vector2.ZERO, 6, 6, Color(color, alpha), Color(INK, alpha), 1.25)
			"slice":
				var ing := CookPlay.ingredient(str(p.item))
				var name := str(ing.get("slice", "coin"))
				if name == "slices":
					name = "slice_1"
				if name == "coin":
					_coin(14, 17)
				else:
					_fit(CookArt.tex(name), Vector2.ZERO, Vector2(40, 42), alpha)
			_:
				draw_circle(Vector2.ZERO, p.r, tint)
		_pop()


func _draw_trail() -> void:
	for i in range(1, _trail.size()):
		var k := i / float(_trail.size())
		_line(_trail[i - 1].p, _trail[i].p, Color(1.0, 0.8, 0.24, k * 0.7), 11.0 * k)
		_line(_trail[i - 1].p, _trail[i].p, Color(1, 1, 1, k), maxf(1.0, 4.5 * k))


func _draw_stage_word() -> void:
	if run.word_t <= 0.0 or run.done:
		return
	var total := float(run.d.word)
	var t := 1.0 - run.word_t / total
	var s := 0.4 + t * 3.2 if t < 0.25 else 1.2 - minf(0.2, t - 0.25)
	_at(Vector2(180, run.counter() + 100.0), 0.0, Vector2(s, s))
	word(str(run.d.stage_words[run.stage]), Vector2.ZERO, 52, Color("fff3c4"), clampf((1.0 - t) * 4.0, 0.0, 1.0))
	_pop()
	draw_set_transform_matrix(Transform2D.IDENTITY)
