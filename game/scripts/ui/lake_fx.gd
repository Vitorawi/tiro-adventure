extends Node2D
## A camada da frente da lagoa: plantas das beiradas, partículas (gotas, anéis, brilhos), lodo, palavras curtas
## ("Puxe!", "Solte!"), o "?" e o "!" da mordida, setas dos golpes, estrelinhas, vaga-lumes e os avisos de perigo.
## Tudo num `_draw` só; as partículas são uma lista limitada que só cresce em eventos.

const FONT := "res://assets/fonts/font_wood.tres"
const WANT_R := 20.0
const WANT_WORD := {"hops": "Pulinhos", "near_top": "Em cima", "still_plants": "Junto da planta", "still_rock": "Junto da pedra",
		"still_wood": "Junto do tronco", "still_bottom": "No chão", "drag_bottom": "Vai e vem", "fast_side": "Vai e vem",
		"slow_rise": "Sobe devagar", "still_then_pull": "Parada", "nibble_wait": "Parada", "flee": "Foge!", "fast_flee": "Foge!"}
const INK := Color("4a2408")
const CREAM := Color("fff6dc")
const CORAL := Color("ff5a4e")
const SUN := Color("ffd93b")
const MAX_PARTS := 90

var stage: LakeStage
var reduced := false
## Tutorial: o balão da vovó está na tela, então as palavras de ordem ficam quietas.
var hush := false
## Puxando: a palavra acompanha a seta, do lado de dentro (0 = lugar fixo no centro).
var order_side := 0
var order_at := Vector2.ZERO
var _order := ""
var _order_color := Color.WHITE
var _order_t := 0.0
var _order_life := 0.0

var _parts: Array[Dictionary] = []
var _words: Array[Dictionary] = []
var _want_zone := Rect2()  # onde o gesto do peixe foi desenhado neste quadro (as frases desviam dele)
var _font: Font
var _bite := 0.0               ## tempo desde a mordida (-1 = sem "!")
var _flash := 0.0
var _flash_color := CORAL
var _mud_left := 0.0
var _mud_at := Vector2.ZERO
var _legend_name := ""
var _legend_left := 0.0
var _arrow := PackedVector2Array()
var _burst := PackedVector2Array()
var _fireflies: Array[Vector3] = []


func setup(p_stage: LakeStage) -> void:
	stage = p_stage
	reduced = stage.reduced
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _font == null:
		_font = load(FONT) as Font
		for i in 14:
			_fireflies.append(Vector3(randf_range(10.0, 350.0), randf_range(30.0, 230.0), randf() * TAU))
		_arrow.resize(7)
		_burst.resize(24)
	clear()


func clear() -> void:
	_parts.clear()
	_words.clear()
	_order = ""
	_bite = -1.0
	_flash = 0.0
	_mud_left = 0.0
	_legend_left = 0.0


func tick(delta: float) -> void:
	for i in range(_parts.size() - 1, -1, -1):
		var p := _parts[i]
		p.t += delta
		if p.t >= p.life:
			_parts.remove_at(i)
			continue
		if p.kind == "fly":
			continue  # voa em coordenadas de tela
		p.vel.y += p.gravity * delta
		p.at += p.vel * delta
	for i in range(_words.size() - 1, -1, -1):
		var w := _words[i]
		w.t += delta
		if w.t >= w.life:
			_words.remove_at(i)
	if _bite >= 0.0:
		_bite += delta
	_order_t += delta
	if _order != "" and _order_t >= _order_life:
		_order = ""
	_flash = maxf(0.0, _flash - delta)
	_mud_left = maxf(0.0, _mud_left - delta)
	_legend_left = maxf(0.0, _legend_left - delta)
	queue_redraw()


# --- Efeitos (chamados pelos eventos) ----------------------------------------------------------------------------

func _add(kind: String, at: Vector2, vel: Vector2, life: float, size: float, color: Color, gravity := 0.0) -> void:
	if _parts.size() >= MAX_PARTS:
		_parts.remove_at(0)
	_parts.append({"kind": kind, "at": at, "vel": vel, "life": life, "t": 0.0, "size": size, "color": color, "gravity": gravity})


## Plop: gotas para cima e anéis na água. `at` em mundo.
func splash(at: Vector2, strength := 1.0) -> void:
	if reduced:
		return
	for i in int(10 * strength):
		_add("drop", at, Vector2(randf_range(-90.0, 90.0), randf_range(-230.0, -90.0)) * strength, 0.6, randf_range(2.0, 4.2), Color(0.86, 0.98, 1.0), 620.0)
	for i in 3:
		_add("ring", at, Vector2.ZERO, 0.5 + i * 0.18, (14.0 + i * 12.0) * strength, Color.WHITE)


func ripple(at: Vector2, size := 20.0, color := Color.WHITE) -> void:
	_add("ripple", at, Vector2.ZERO, 0.5, size, color)


func sparks(at: Vector2, color := SUN, count := 10, speed := 110.0) -> void:
	if reduced:
		return
	for i in count:
		var dir := Vector2.from_angle(TAU * i / count + randf() * 0.5)
		_add("spark", at, dir * speed * randf_range(0.6, 1.2), 0.55, randf_range(4.0, 8.0), color, 90.0)


func bubbles(at: Vector2, count := 6) -> void:
	if reduced:
		return
	for i in count:
		_add("bubble", at + Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0)), Vector2(randf_range(-20.0, 20.0), randf_range(-70.0, -30.0)),
				0.9, randf_range(2.0, 5.0), Color.WHITE)


## Prêmio de bolha: o ícone voa até o placar (`from` e `to` em u de tela).
func fly(icon: Texture2D, from: Vector2, to: Vector2) -> void:
	if icon == null:
		return
	_add("fly", from, Vector2.ZERO, 0.65, 0.0, Color.WHITE)
	var part: Dictionary = _parts.back()
	part.icon = icon
	part.to = to


## Conta de nó que solta e cai na água (`at` em u de tela).
func knot_fall(at: Vector2) -> void:
	_add("knot", stage.to_world(at), Vector2(randf_range(-50.0, 50.0), -150.0), 1.1, 6.4, SUN, 430.0)


func mud(at: Vector2) -> void:
	_mud_left = 1.6
	_mud_at = at


## Palavra curta num ponto do mundo. `rise` = sobe enquanto some.
func word(text: String, at: Vector2, color := CREAM, size := 30, life := 0.9, rise := 34.0, key := "") -> void:
	if key != "":
		for i in range(_words.size() - 1, -1, -1):
			if _words[i].key == key:
				_words.remove_at(i)
	at.y += _free_row(text, at, size)
	_words.append({"text": text, "at": at, "color": color, "size": size, "t": 0.0, "life": life, "rise": 0.0 if reduced else rise, "key": key})


## A palavra de ordem (uma de cada vez), no lugar fixo logo acima do controle.
func order(text: String, color: Color, seconds := 1.0) -> void:
	_order = text
	_order_color = color
	_order_life = seconds
	_order_t = 0.0


## Elogio curto: não passa por cima de um aviso que acabou de chegar.
func praise(text: String, color: Color) -> void:
	if _order == "" or _order_t > 0.7:
		order(text, color, 0.8)


## Caixa da palavra na tela (dentro da borda).
func _word_box(text: String, at: Vector2, size: int) -> Rect2:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 10.0
	var x := clampf(at.x - width * 0.5, 12.0, maxf(12.0, 348.0 - width))
	return Rect2(x, at.y - size * 0.6, width, size * 1.2)


## Quanto subir ou descer para a palavra não cair em cima de outra nem de uma bolha.
func _free_row(text: String, at: Vector2, size: int) -> float:
	var busy: Array[Rect2] = []
	for w in _words:
		busy.append(_word_box(w.text, stage.to_view(w.at), w.size))
	for bubble: Dictionary in stage.run.bubbles:
		if not bool(bubble.taken):
			busy.append(Rect2(stage.to_view(Vector2(float(bubble.x), float(bubble.y))) - Vector2(25, 25), Vector2(50, 50)))
	var view := stage.to_view(at)
	for shift: float in [0.0, -44.0, 44.0, -88.0, 88.0]:
		var box := _word_box(text, view + Vector2(0.0, shift), size)
		if box.position.y > 90.0 and not busy.any(func(other: Rect2) -> bool: return other.intersects(box)):
			return shift
	return 0.0


func drop_words() -> void:
	_words.clear()
	_order = ""


func bite_on() -> void:
	_bite = 0.0
	flash(SUN, 0.35)


func bite_off() -> void:
	_bite = -1.0


func flash(color: Color, seconds := 0.3) -> void:
	_flash = 0.0 if reduced else seconds
	_flash_color = color


func legend_banner(text: String) -> void:
	_legend_name = text
	_legend_left = 3.2


# --- Desenho ---------------------------------------------------------------------------------------------------

func _draw() -> void:
	_want_zone = Rect2()
	if stage == null or stage.run == null:
		return
	var run := stage.run
	_draw_mud()
	_draw_parts()
	_draw_eyes()
	_draw_dark()
	_draw_night()
	match run.state:
		"aim":
			_draw_aim()
		"lure", "nibble":
			_draw_interest()
		"bite":
			_draw_bite()
		"fight":
			_draw_fight()
		"net":
			_draw_net_cue()
	_draw_words()
	_draw_edges()
	_draw_legend()


func _text(at: Vector2, text: String, size: int, color: Color, alpha := 1.0, outline := 7) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := clampf(at.x - width * 0.5, 12.0, maxf(12.0, 348.0 - width))
	var pos := Vector2(x, at.y + size * 0.35)
	draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(INK, alpha))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, alpha))


func _draw_words() -> void:
	for w in _words:
		var k: float = w.t / w.life
		var at: Vector2 = stage.to_view(w.at) + Vector2(0.0, -float(w.rise) * k)
		at.y = clampf(at.y, 96.0, stage.height_u - 120.0)
		if _want_zone.has_area():
			var wide := _font.get_string_size(str(w.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(w.size)).x
			var x := clampf(at.x, 18.0 + wide * 0.5, maxf(18.0 + wide * 0.5, 342.0 - wide * 0.5))
			if _want_zone.intersects(Rect2(x - wide * 0.5, at.y - float(w.size) * 0.6, wide, float(w.size) * 1.2)):
				at.y = _want_zone.position.y - float(w.size) * 0.7 if _want_zone.position.y > 130.0 else _want_zone.end.y + float(w.size) * 0.7
		_shout(at, w.text, w.size, w.color, clampf((1.0 - k) * 3.0, 0.0, 1.0), w.t)
	if _order != "" and not hush:
		var size := 38 if _order.length() < 12 else 32
		var slot := Vector2(180.0, stage.height_u - 166.0)
		if order_side != 0:
			var wide := _font.get_string_size(_order, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			slot = Vector2(order_at.x - order_side * (6.0 + wide * 0.5), order_at.y - 64.0)
		_shout(slot, _order, size, _order_color, clampf((_order_life - _order_t) * 16.0, 0.0, 1.0), _order_t)


## Palavra com contorno que entra num pulo; o pulo conta na conta da borda (nunca sai cortada).
func _shout(at: Vector2, text: String, size: int, color: Color, a: float, age: float) -> void:
	var pop := 1.0 if reduced else 1.0 + 0.3 * maxf(0.0, 1.0 - age / 0.14)
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var half := (width * 0.5 + 6.0) * pop
	at.x = clampf(at.x, 12.0 + half, maxf(12.0 + half, 348.0 - half))
	draw_set_transform(at, 0.0, Vector2.ONE * pop)
	var pos := Vector2(-width * 0.5, size * 0.35)
	draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 11, Color(INK, a))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_parts() -> void:
	var spark := LakeArt.tex("spark")
	for p in _parts:
		var k: float = p.t / p.life
		var at: Vector2 = p.at if p.kind == "fly" else stage.to_view(p.at)
		var a := 1.0 - k * k
		match str(p.kind):
			"drop":
				draw_circle(at, p.size * (1.0 - k * 0.4), Color(p.color, a), true, -1.0, true)
			"ring":
				draw_set_transform(at, 0.0, Vector2(1.0, 0.3))
				draw_arc(Vector2.ZERO, p.size * (0.4 + k * 1.6), 0.0, TAU, 28, Color(p.color, a * 0.9), 3.0, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"ripple":
				draw_arc(at, p.size * (0.5 + k), 0.0, TAU, 28, Color(p.color, a), 2.6, true)
			"spark":
				var side: float = p.size * 2.0 * (1.0 - k * 0.6)
				draw_texture_rect(spark, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, Color(p.color, a))
			"bubble":
				draw_circle(at, p.size, Color(1, 1, 1, 0.16 * a), true, -1.0, true)
				draw_arc(at, p.size, 0.0, TAU, 14, Color(0.9, 1.0, 1.0, 0.8 * a), 1.0, true)
			"fly":
				var t := k * k * (3.0 - 2.0 * k)
				var spot: Vector2 = (p.at as Vector2).lerp(p.to, t) + Vector2(0.0, -sin(PI * k) * 50.0)
				var side: float = 34.0 * (1.0 + 0.3 * sin(PI * k))
				var icon: Texture2D = p.icon
				var box := icon.get_size() * (side / maxf(icon.get_width(), icon.get_height()))
				draw_circle(spot, side * 0.62, Color(1.0, 0.92, 0.45, 0.35), true, -1.0, true)
				draw_texture_rect(icon, Rect2(spot - box * 0.5, box), false)
			"knot":
				draw_circle(at, p.size + 1.6, Color(0.48, 0.29, 0.07, a), true, -1.0, true)
				draw_circle(at, p.size, Color(p.color, a), true, -1.0, true)


func _draw_mud() -> void:
	if _mud_left <= 0.0:
		return
	var texture := LakeArt.tex("mud")
	var age := 1.6 - _mud_left
	var a := clampf(_mud_left * 1.6, 0.0, 1.0)
	var at := stage.to_view(_mud_at)
	for i in 4:
		var side := 74.0 + i * 12.0 + age * 40.0
		var offset := Vector2.from_angle(i * 1.8) * (14.0 + age * 24.0)
		draw_texture_rect(texture, Rect2(at + offset - Vector2(side, side) * 0.5, Vector2(side, side)), false, Color(1, 1, 1, a * 0.85))


## Olho claro dos vultos (peixe que ele ainda não pegou).
func _draw_eyes() -> void:
	for i in stage.run.fish.size():
		var view := stage.fish_view(i)
		if view == null or not view.visible or not stage.is_shadow(i) or view.modulate.a < 0.5:
			continue
		var eye := view.point("eye")
		var r := clampf(view.length * 0.030, 1.8, 5.0)
		draw_circle(eye, r, Color(0.86, 0.97, 1.0, 0.95), true, -1.0, true)
		draw_circle(eye + Vector2(float(stage.run.fish[i].dir) * r * 0.3, 0.0), r * 0.45, Color(0.05, 0.12, 0.24), true, -1.0, true)


## Lenda "apaga a luz": escurece tudo, menos em volta do peixe.
func _draw_dark() -> void:
	var run := stage.run
	if run.state != "fight" or not run.fight.dark:
		return
	var view := stage.fish_view(run.hooked)
	var at := view.position
	for i in 6:
		var r := 120.0 + i * 70.0
		draw_arc(at, r, 0.0, TAU, 48, Color(0.01, 0.03, 0.12, 0.16 + 0.09 * i), 72.0)


func _draw_night() -> void:
	if not stage.night or reduced:
		return
	for i in _fireflies.size():
		var one := _fireflies[i]
		var at := Vector2(one.x + sin(stage.time * 0.7 + one.z) * 18.0, one.y + cos(stage.time * 0.9 + one.z * 2.0) * 12.0 - stage.cam)
		if at.y < 0.0:
			continue
		var a := 0.5 + 0.5 * sin(stage.time * 2.6 + one.z * 3.0)
		draw_circle(at, 5.5, Color(0.86, 1.0, 0.45, 0.20 * a), true, -1.0, true)
		draw_circle(at, 1.8, Color(0.96, 1.0, 0.70, a), true, -1.0, true)


func _draw_aim() -> void:
	var run := stage.run
	var from := stage.rod_tip()
	var target := stage.to_view(Vector2(run.aim_x, 0.0))
	for i in range(1, 14):
		var k := float(i) / 14.0
		var at := from.lerp(target, k)
		at.y -= sin(PI * k) * 46.0
		draw_circle(at, 3.4, Color(INK, 0.45), true, -1.0, true)
		draw_circle(at, 2.4, CREAM, true, -1.0, true)
	var beat := 0.0 if reduced else sin(stage.time * 5.0)
	draw_set_transform(target, 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 24.0 + beat * 2.0, Color(1.0, 0.85, 0.2, 0.30), true, -1.0, true)
	draw_arc(Vector2.ZERO, 24.0 + beat * 2.0, 0.0, TAU, 32, INK, 8.0, true)
	draw_arc(Vector2.ZERO, 24.0 + beat * 2.0, 0.0, TAU, 32, SUN, 4.4, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Por onde a isca desce.
	var depth := float(run.plan.depth)
	var y := 16.0
	while y < minf(depth, stage.height_u - stage.surface - 90.0):
		var a := 0.55 * (1.0 - y / 460.0)
		if a > 0.04:
			draw_circle(stage.to_view(Vector2(run.aim_x, y)), 2.0, Color(1, 1, 1, a), true, -1.0, true)
		y += 17.0
	if run.holding:
		for side: float in [-1.0, 1.0]:
			_arrow_shape(target + Vector2(side * (44.0 + beat * 3.0), 0.0), Vector2(side, 0.0), 22.0, CREAM, INK)


func _draw_interest() -> void:
	var run := stage.run
	var best := -1
	for i in run.fish.size():
		var other := run.fish[i]
		if other.state not in ["look", "approach", "nibble"] or other.interest < float(run.d.attract.look) - 0.01:
			continue
		if i == run.suitor:
			best = i
			break
		if best < 0 or other.interest > run.fish[best].interest:
			best = i
	if best < 0:
		# Quem está detestando a isca mostra o gesto em vermelho, mesmo sem "?" cheio.
		for i in run.fish.size():
			if run.fish[i].hating and run.fish[i].pos.distance_to(run.lure) < float(run.d.attract.notice):
				_draw_want(run.fish[i], stage.fish_view(i), Vector2.ZERO, 0.0)
				break
	if best >= 0:
		var i := best
		var one := run.fish[i]
		var view := stage.fish_view(i)
		var at := view.position + Vector2(float(one.dir) * view.length * 0.22, -view.length * 0.36 - 14.0)
		at.x = clampf(at.x, 24.0, 336.0)
		var chosen := i == run.suitor
		var r := 15.0 if chosen else 11.0
		var k := clampf((one.interest - 0.35) / 0.65, 0.0, 1.0) if one.ok else 0.0
		if chosen and not reduced:
			at.y += sin(stage.time * 6.0) * 1.6
		draw_circle(at + Vector2(-float(one.dir) * 7.0, r + 6.0), 3.6, CREAM, true, -1.0, true)
		draw_circle(at, r + 2.6, INK, true, -1.0, true)
		draw_circle(at, r, CREAM, true, -1.0, true)
		if not one.ok:
			_text(at, "×", 18, CORAL, 1.0, 3)
			return
		if chosen and k > 0.0:
			draw_arc(at, r - 2.6, -PI * 0.5, -PI * 0.5 + TAU * k, 36, Color("ff8a1f"), 4.6, true)
		_text(at, "?", int(r * 1.35), INK, 1.0, 0)
		_draw_want(one, view, at, r)
	if run.state == "nibble" and run.suitor >= 0:
		var lure := stage.to_view(run.lure)
		_text(lure + Vector2(0.0, -40.0), "...", 24, CREAM)


## O gesto que ele quer, num disco ao lado do "?": cinza parado, verde fazendo certo, vermelho quando detesta. Até a
## espécie ser pega, o nome do gesto vai colado nele, na mesma cor. Some para peixe já dominado (três patinhas).
func _draw_want(one: LakeFishing.Swimmer, view: LakeFishView, ring: Vector2, r: float) -> void:
	if view == null or not one.ok or one.want == "" or GameState.fish_known(one.id) >= 3:
		return
	var anchor := ring
	if r <= 0.0:
		anchor = view.position + Vector2(0.0, -view.length * 0.36 - 22.0)
	var back := Color("e7e0d0")
	var ink := Color("6f695f")
	var word_back := Color("e7e0d0")
	var word_ink := Color("4f4a42")
	var shake := 0.0
	if one.hating:
		back = Color("e8503a")
		word_back = back
		ink = Color.WHITE
		word_ink = Color.WHITE
		shake = 0.0 if reduced else sin(stage.time * 40.0) * 2.4
	elif one.matching:
		back = Color("2f9e3a")
		word_back = back
		ink = Color.WHITE
		word_ink = Color.WHITE
	var word := str(WANT_WORD.get(one.want, "")) if GameState.fish_known(one.id) < 2 else ""
	var spot := _want_spot(view, anchor, r, word)
	var disc := Rect2(spot[0] - Vector2(WANT_R, WANT_R), Vector2(WANT_R, WANT_R) * 2.0)
	_want_zone = (disc.merge(spot[1]) if word != "" else disc).grow(6.0)
	var at: Vector2 = spot[0] + Vector2(shake, 0.0)
	draw_circle(at, WANT_R + 3.0, INK, true, -1.0, true)
	draw_circle(at, WANT_R, back, true, -1.0, true)
	draw_set_transform(at, 0.0, Vector2(1.6, 1.6))
	draw_gesture(Vector2.ZERO, one.want, ink)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if word == "":
		return
	var rect: Rect2 = spot[1]
	rect.position.x += shake
	var box := StyleBoxFlat.new()
	box.bg_color = word_back
	box.border_color = INK
	box.set_border_width_all(2)
	box.set_corner_radius_all(11)
	draw_style_box(box, rect)
	var wide := _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(_font, Vector2(rect.get_center().x - wide * 0.5, rect.position.y + 17.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, word_ink)


## [centro do disco, retângulo da palavra]: ao lado do "?", a palavra em cima, sempre na tela e fora da isca e do peixe.
func _want_spot(view: LakeFishView, anchor: Vector2, r: float, word: String) -> Array:
	var lure := stage.to_view(stage.run.lure)
	var half := Vector2(view.length * 0.45, view.length * 0.26)
	var fish := Rect2(view.position - half, half * 2.0)
	var bait := Rect2(lure - Vector2(16, 18), Vector2(32, 36))
	var wide := _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16.0 if word != "" else 0.0
	var side := 1.0 if anchor.x >= lure.x else -1.0
	var first: Array = []
	for lift: float in [-6.0, -38.0, -70.0, -102.0]:
		for dir: float in [side, -side]:
			var at := anchor + Vector2(dir * (r + WANT_R + 8.0), lift)
			at.x = clampf(at.x, WANT_R + 4.0, 356.0 - WANT_R)
			var rect := Rect2(clampf(at.x - wide * 0.5, 4.0, 356.0 - wide), at.y - WANT_R - 27.0, wide, 23.0)
			var disc := Rect2(at - Vector2(WANT_R, WANT_R), Vector2(WANT_R, WANT_R) * 2.0)
			if first.is_empty():
				first = [at, rect]
			if disc.intersects(bait) or disc.intersects(fish) or (word != "" and (rect.intersects(bait) or rect.intersects(fish))):
				continue
			if r > 0.0 and disc.grow(2.0).intersects(Rect2(anchor - Vector2(r, r), Vector2(r, r) * 2.0)):
				continue
			return [at, rect]
	return first


## Desenhinho do gesto num quadro de ~22 u: isca (bolinha), chão, pausa e setas.
func draw_gesture(at: Vector2, key: String, ink: Color) -> void:
	var ground := func() -> void:
		draw_line(at + Vector2(-9, 8), at + Vector2(9, 8), ink, 2.6, true)
	var dot := func(p: Vector2) -> void:
		draw_circle(at + p, 2.8, ink, true, -1.0, true)
	var pause := func(p: Vector2) -> void:
		draw_line(at + p + Vector2(-2.6, -4), at + p + Vector2(-2.6, 4), ink, 2.8, true)
		draw_line(at + p + Vector2(2.6, -4), at + p + Vector2(2.6, 4), ink, 2.8, true)
	var arrow := func(from: Vector2, to: Vector2) -> void:
		var dir := (to - from).normalized()
		var side := dir.orthogonal()
		draw_line(at + from, at + to - dir * 2.0, ink, 2.4, true)
		draw_colored_polygon(PackedVector2Array([at + to + dir, at + to - dir * 4.6 + side * 3.6, at + to - dir * 4.6 - side * 3.6]), ink)
	match key:
		"hops":
			draw_arc(at + Vector2(-4.5, 5), 4.6, PI, TAU, 10, ink, 2.2, true)
			draw_arc(at + Vector2(4.5, 5), 4.6, PI, TAU, 10, ink, 2.2, true)
			dot.call(Vector2(0, -6))
		"near_top":
			draw_polyline(PackedVector2Array([at + Vector2(-9, -6), at + Vector2(-4.5, -8), at + Vector2(0, -6), at + Vector2(4.5, -8), at + Vector2(9, -6)]), ink, 2.2, true)
			dot.call(Vector2(0, 0))
		"slow_rise":
			dot.call(Vector2(0, 7))
			dot.call(Vector2(0, 2))
			arrow.call(Vector2(0, -1), Vector2(0, -9))
		"still_bottom":
			ground.call()
			pause.call(Vector2(0, -2))
		"still_plants":
			pause.call(Vector2(-4, 0))
			for x: float in [4.0, 8.0]:
				draw_polyline(PackedVector2Array([at + Vector2(x, 9), at + Vector2(x - 2, 3), at + Vector2(x + 1, -3), at + Vector2(x - 1, -8)]), ink, 2.0, true)
		"still_wood":
			pause.call(Vector2(0, -3))
			draw_line(at + Vector2(-9, 7), at + Vector2(9, 5), ink, 4.4, true)
			draw_line(at + Vector2(2, 5), at + Vector2(7, 0), ink, 2.2, true)
		"still_rock":
			pause.call(Vector2(-4, -2))
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, 9), at + Vector2(2, 1), at + Vector2(7, -2), at + Vector2(10, 9)]), ink)
		"drag_bottom":
			ground.call()
			arrow.call(Vector2(0, 1), Vector2(-10, 1))
			arrow.call(Vector2(0, 1), Vector2(10, 1))
		"fast_side":
			arrow.call(Vector2(0, -3), Vector2(-10, -3))
			arrow.call(Vector2(0, -3), Vector2(10, -3))
			for x: float in [-6.0, 0.0, 6.0]:
				draw_line(at + Vector2(x, 4), at + Vector2(x - 3, 8), ink, 2.0, true)
		"still_then_pull":
			pause.call(Vector2(-4, 1))
			arrow.call(Vector2(5, 8), Vector2(5, -8))
		"flee":
			dot.call(Vector2(-7, 0))
			arrow.call(Vector2(-2, 0), Vector2(10, 0))
		"fast_flee":
			for x: float in [-6.0, 0.0, 6.0]:
				draw_polyline(PackedVector2Array([at + Vector2(x - 2, -6), at + Vector2(x + 3, 0), at + Vector2(x - 2, 6)]), ink, 2.4, true)
		_:
			pause.call(Vector2.ZERO)


## O "!" da mordida: grande, amarelo, pulsando. Impossível não ver.
func _draw_bite() -> void:
	var run := stage.run
	var lure := stage.to_view(run.lure)
	var age := maxf(0.0, _bite)
	var pop := 1.0
	if not reduced:
		pop = 1.0 + 0.5 * maxf(0.0, 1.0 - age / 0.16) + 0.08 * sin(age * 22.0)
	var at := Vector2(clampf(lure.x, 62.0, 298.0), lure.y - 92.0)
	if at.y < 128.0:
		at.y = lure.y + 96.0
	# Ondas no ponto da mordida.
	for i in 3:
		var k := fposmod(age * 1.8 + i / 3.0, 1.0)
		draw_arc(lure, 20.0 + k * 62.0, 0.0, TAU, 40, Color(1.0, 0.95, 0.5, 1.0 - k), 4.0, true)
	for i in _burst.size():
		var r := (52.0 if i % 2 == 0 else 39.0) * pop
		_burst[i] = at + Vector2.from_angle(TAU * i / _burst.size() + (0.0 if reduced else age * 0.9)) * r
	draw_colored_polygon(_burst, SUN)
	for i in _burst.size():
		draw_line(_burst[i], _burst[(i + 1) % _burst.size()], INK, 4.5, true)
	draw_circle(at, 33.0 * pop, CREAM, true, -1.0, true)
	draw_set_transform(at, 0.0, Vector2.ONE * pop)
	var bar := PackedVector2Array([Vector2(-9, -28), Vector2(9, -28), Vector2(5, 6), Vector2(-5, 6)])
	draw_colored_polygon(bar, Color("f0372c"))
	draw_polyline(PackedVector2Array([bar[0], bar[1], bar[2], bar[3], bar[0]]), INK, 2.6, true)
	draw_circle(Vector2(0, 19), 9.0, INK, true, -1.0, true)
	draw_circle(Vector2(0, 19), 6.8, Color("f0372c"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_text(at + Vector2(0.0, 78.0 if at.y < lure.y else -74.0), "Toque!", 40, SUN, 1.0, 10)


## Seta gorda com contorno, apontando para `dir`.
func _arrow_shape(at: Vector2, dir: Vector2, size: float, fill: Color, edge: Color) -> void:
	# Nunca desce até o lugar das palavras de ordem.
	at.y = minf(at.y, stage.height_u - 222.0)
	var side := dir.orthogonal()
	_arrow[0] = at + dir * size
	_arrow[1] = at + side * size * 0.82
	_arrow[2] = at + side * size * 0.36
	_arrow[3] = at - dir * size * 0.92 + side * size * 0.36
	_arrow[4] = at - dir * size * 0.92 - side * size * 0.36
	_arrow[5] = at - side * size * 0.36
	_arrow[6] = at - side * size * 0.82
	draw_colored_polygon(_arrow, fill)
	for i in _arrow.size():
		draw_line(_arrow[i], _arrow[(i + 1) % _arrow.size()], edge, 3.4, true)


## Seta coral do peixe (arte), virada para onde ele vai; no aviso ela pisca.
func _fish_arrow(at: Vector2, dir: Vector2, width: float, warning: bool) -> void:
	at.y = minf(at.y, stage.height_u - 236.0)
	var texture := LakeArt.tex("arrow_fish")
	var box := texture.get_size() * (width / texture.get_width())
	var lit := 1.35 if warning and not reduced and fmod(stage.time, 0.18) < 0.09 else 1.0
	draw_set_transform(at, dir.angle(), Vector2(1.0, -1.0 if dir.x < 0.0 else 1.0))
	draw_texture_rect(texture, Rect2(-box * 0.5, box), false, Color(lit, lit, lit))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fight() -> void:
	var run := stage.run
	var f := run.fight
	var view := stage.fish_view(run.hooked)
	var at := view.position
	var half := view.length * 0.46
	var warning := f.warn_left > 0.0
	var mood := f.warn_kind if warning else f.mood
	var dir := f.warn_dir if warning else f.run_dir
	var beat := 0.0 if reduced else sin(stage.time * 16.0)
	if mood in ["run", "jerk", "wrap", "feint"] and dir != 0:
		# A seta coral na beirada para onde ele corre, na altura dele (sem tocar na régua nem cobrir o peixe).
		var spot := Vector2(296.0 if dir > 0 else 38.0, at.y)
		if absf(at.x - spot.x) < half + 26.0:
			spot.y = at.y - half * 0.55 - 34.0
		var throb := 1.0 if reduced else 1.0 + 0.10 * sin(stage.time * 10.0)
		spot.y = clampf(spot.y, stage.surface_y() + 30.0, stage.height_u - 236.0)
		_fish_arrow(spot + Vector2(dir * beat * 4.0, 0.0), Vector2(dir, 0.0), (70.0 if warning else 62.0) * throb, warning)
		# Rastro de velocidade.
		if not warning and not reduced:
			for i in 4:
				var y := at.y + (i - 1.5) * half * 0.26
				var from := at.x - dir * (half + 6.0 + i * 5.0)
				draw_line(Vector2(from, y), Vector2(from - dir * (26.0 + 8.0 * sin(stage.time * 20.0 + i)), y), Color(1, 1, 1, 0.55), 2.6, true)
	elif mood == "dive":
		_fish_arrow(at + Vector2(0.0, half * 0.7 + 46.0 + beat * 4.0), Vector2.DOWN, 64.0, warning)
	elif mood == "jump" and warning:
		_fish_arrow(Vector2(at.x, maxf(150.0, at.y - half - 38.0 - beat * 4.0)), Vector2.UP, 60.0, warning)
	elif mood == "jump" and stage.run.level >= int(run.d.features.jump_tap) and not f.jump_tapped:
		# Anel que fecha: toque no alto do salto.
		var k := clampf(1.0 - absf(f.mood_dur - f.mood_left - f.mood_dur * 0.5) / (f.mood_dur * 0.5), 0.0, 1.0)
		var good := absf(f.mood_dur - f.mood_left - f.mood_dur * 0.5) <= float(run.d.fight.jump_tap)
		draw_arc(at, half * 0.7 + (1.0 - k) * 60.0, 0.0, TAU, 44, Color("5ee05a") if good else CREAM, 5.0, true)
	elif mood == "shock":
		for i in 9:
			var a := TAU * i / 9.0 + stage.time * 6.0
			var from := at + Vector2.from_angle(a) * (half * 0.55)
			var mid := at + Vector2.from_angle(a + 0.22) * (half * 0.85)
			var to := at + Vector2.from_angle(a) * (half * 1.1)
			draw_polyline(PackedVector2Array([from, mid, to]), Color(SUN, 0.95 if f.mood == "shock" and not warning else 0.55), 3.4, true)
	elif mood == "stuck":
		for side: float in [-1.0, 1.0]:
			_arrow_shape(at + Vector2(side * (half + 26.0 + beat * 6.0 * side), 0.0), Vector2(side, 0.0), 19.0, CREAM, INK)
		order("Balance! %d/%d" % [f.wiggles, int(run.d.fight.stuck_wiggles)], SUN, 0.2)
	elif mood == "sleep":
		for i in 3:
			var k := fposmod(stage.time * 0.6 + i / 3.0, 1.0)
			_text(at + Vector2(half * 0.3 + k * 30.0, -half * 0.5 - k * 46.0), "Z", int(18 + k * 14), CREAM, 1.0 - k * 0.6, 5)
	if f.mood == "tired" and not warning:
		var head := at + Vector2(view.facing * half * 0.45, -half * 0.55)
		for i in 4:
			var a := stage.time * 4.0 + TAU * i / 4.0
			var p := head + Vector2(cos(a) * 24.0, sin(a) * 8.0)
			_star(p, 8.0)
	if f.snagged:
		order("Enroscou!", Color("ffb0a0"), 0.2)
	if f.power_left > 0.0:
		var dog := stage.dog_rect().get_center()
		for i in 3:
			var k := fposmod(stage.time * 2.2 + i / 3.0, 1.0)
			draw_arc(dog, 34.0 + k * 34.0, 0.0, TAU, 36, Color(SUN, 1.0 - k), 4.0, true)
	elif f.power >= 1.0 and stage.surface_y() > 60.0:
		var dog := stage.dog_rect().get_center()
		var pulse := 46.0 + beat * 5.0
		draw_arc(dog, pulse, 0.0, TAU, 40, INK, 8.0, true)
		draw_arc(dog, pulse, 0.0, TAU, 40, SUN, 4.6, true)


func _star(at: Vector2, size: float) -> void:
	var texture := LakeArt.tex("spark")
	draw_texture_rect(texture, Rect2(at - Vector2(size, size), Vector2(size, size) * 2.0), false, SUN)


func _draw_net_cue() -> void:
	# "Toque na rede!" mora no lugar das palavras de ordem: nunca encosta em peixe ou bolha.
	if stage.run.in_net():
		order("Agora!", Color("9dff86"), 0.2)
	elif _order == "" or _order == "Agora!":
		order("Toque na rede!", Color.WHITE, 0.2)


## Borda que pulsa: linha no vermelho, mordida, aviso de choque.
func _draw_edges() -> void:
	var run := stage.run
	var color := Color.TRANSPARENT
	if run.state == "fight" and run.line.heat > 0.7:
		var k := clampf((run.line.heat - 0.7) / 0.3, 0.0, 1.0)
		color = Color(1.0, 0.16, 0.10, k * (0.45 if reduced else 0.34 + 0.18 * sin(stage.time * 18.0)))
	if _flash > 0.0:
		color = Color(_flash_color, _flash * 1.4)
	elif run.state == "bite" and not reduced:
		color = Color(1.0, 0.86, 0.20, 0.24 + 0.18 * sin(stage.time * 14.0))
	if color.a <= 0.0:
		return
	var h := stage.height_u
	for i in 4:
		var inset := 3.0 + i * 7.0
		draw_rect(Rect2(inset, inset, 360.0 - inset * 2.0, h - inset * 2.0), Color(color, color.a * (1.0 - i * 0.24)), false, 8.0)


func _draw_legend() -> void:
	if _legend_left <= 0.0:
		return
	var a := clampf(minf(_legend_left, 3.2 - _legend_left) * 3.0, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 360, stage.height_u), Color(0.02, 0.05, 0.16, 0.38 * a))
	var y := stage.surface + 70.0 - stage.cam * 0.0
	draw_rect(Rect2(0, y - 34.0, 360.0, 68.0), Color(0.16, 0.07, 0.02, 0.86 * a))
	draw_line(Vector2(0, y - 34.0), Vector2(360, y - 34.0), Color(SUN, a), 3.0)
	draw_line(Vector2(0, y + 34.0), Vector2(360, y + 34.0), Color(SUN, a), 3.0)
	_text(Vector2(180.0, y - 14.0), "Uma lenda ronda!", 18, CREAM, a, 4)
	_text(Vector2(180.0, y + 10.0), _legend_name, 30, SUN, a, 7)
