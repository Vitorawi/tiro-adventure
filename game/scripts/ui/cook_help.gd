class_name CookHelp
extends Node2D
## As ajudas do Cozinhar junto, sempre no mesmo lugar: o balão do Tiro (desenho do gesto + frase curta, placa verde na
## hora certa), o botão grande de segurar e a mãozinha que mostra o gesto em cima do objeto.

const FONT := preload("res://assets/fonts/font_wood.tres")
const INK := Color("4a2410")
const CREAM := Color("fff3dc")
const WHITE := Color("fffaf0")
const GOLD := Color("ffd23a")
const TEXT_PX := 19
const GO_PX := 25
const BALLOON_H := 58.0
const BUTTON := Vector2(212, 80)
const BUTTON_DOWN_H := 68.0
const DEMO_LOOP := 1.9

var run: CookPlay.Run
## Texto e estilo mostrados agora (para os testes): "tip", "warn" ou "go".
var text := ""
var style := "tip"
var icon := ""
var balloon_rect := Rect2()

var _clock := 0.0
var _hop := 0.0
var _demo_t := 0.0
var _auto := 0.0
var _auto_done := ""
var _was_demo := false
var _was_down := false


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func setup(value: CookPlay.Run) -> void:
	run = value
	text = ""
	icon = ""
	_auto = 0.0
	_auto_done = ""


func button_rect() -> Rect2:
	return Rect2(180.0 - BUTTON.x / 2.0, run.h - BUTTON.y - 10.0, BUTTON.x, BUTTON.y)


func has_button() -> bool:
	return run != null and run.gesture() in ["hold", "pour"]


## A mãozinha está mostrando o gesto agora?
func demo_on() -> bool:
	if run == null or run.done or run.gesture() == "":
		return false
	if run.down:
		return false
	return run.demo or run.frozen() or _auto > 0.0


## Frase do balão. Devolve true quando aparece uma ajuda nova (o Tiro aponta).
func advance(dt: float) -> bool:
	_clock += dt
	_hop = maxf(0.0, _hop - dt / 0.3)
	_auto = maxf(0.0, _auto - dt)
	if run == null:
		return false
	var g := run.gesture()
	var next := _message(g)
	var fresh := false
	if str(next[0]) != text:
		var new_gesture: bool = str(next[2]) != icon and str(next[2]) != ""
		text = str(next[0])
		if str(next[1]) == "go":
			_hop = 1.0
		fresh = new_gesture
	style = str(next[1])
	icon = str(next[2])
	# A ajuda volta sozinha: parado, ou dois fracos seguidos no mesmo gesto.
	if run.down:
		_auto = 0.0
		_was_down = true
	elif g != "" and not run.frozen() and not run.demo:
		var cfg: Dictionary = run.d.help
		var key := "%d:%d:%d:%s" % [run.stage, run.at, run.piece, g]
		if (run.idle >= float(cfg.idle) or run.weak_streak >= int(cfg.weak_streak)) and _auto_done != key:
			_auto_done = key
			_auto = DEMO_LOOP
			run.weak_streak = 0
			fresh = true
	var showing := demo_on()
	if showing and not _was_demo:
		_demo_t = 0.0
	_was_demo = showing
	if showing:
		_demo_t += dt
	queue_redraw()
	return fresh


## [texto, estilo, gesto]
func _message(g: String) -> Array:
	if g == "":
		return ["", "tip", ""]
	var t := func(key: String) -> String: return CookPlay.text(key)
	match g:
		"slice", "egg", "pumpkin":
			if run.go():
				return [t.call(g + "_go"), "go", g]
			return [t.call(g if run.hit == 0 or run.frozen() else g + "_wait"), "tip", g]
		"hold", "pour":
			var level := run.fill if g == "hold" else run.level_fill
			if run.go():
				return [t.call("hold_go"), "go", g]
			if not run.pouring and level > 0.01:
				return [t.call("hold_more"), "warn", g]
			return [t.call(g), "tip", g]
		"turn":
			return [t.call("turn"), "go", g]
		"stir":
			if run.soon_turn():
				return [t.call("stir_soon"), "warn", g]
			if run.wrong > 0.5:
				return [t.call("turn"), "warn", "turn"]
			if not run.started or run.speed_n < 0.6:
				return [t.call("stir"), "tip", g]
			var range_v := run.green()
			if run.speed_n < range_v.x:
				return [t.call("stir_slow"), "warn", g]
			if run.speed_n > range_v.y:
				return [t.call("stir_fast"), "warn", g]
			return [t.call("stir_ok"), "tip", g]
		"cream":
			return [t.call("cream" if run.path_at < 4 else "cream_go"), "tip", g]
		"drop":
			if run.aligned() and not run.frozen():
				return [t.call("drop_go"), "go", g]
			if run.gold():
				return [t.call("gold"), "warn", g]
			return [t.call("drop"), "tip", g]
	return [t.call(g), "tip", g]


# --- Demonstração -------------------------------------------------------------

## Onde a ponta do dedo está no instante `t` (0..1) da demonstração.
func demo_point(g: String, t: float) -> Vector2:
	var e := clampf(t / 0.75, 0.0, 1.0)
	var cy := run.chop_y()
	match g:
		"slice":
			var x := run.line_x(run.hit)
			if str(run.ing().get("art", "")) == "":
				x = 105.0 + 150.0 * float(run.strip().cuts[run.hit])
			return Vector2(x, cy - 62 + e * 124)
		"egg":
			return Vector2(190, cy + (8.0 if t < 0.5 else 30.0))
		"pull":
			return Vector2(184 + e * 92, cy + 6)
		"pumpkin":
			return Vector2(180, cy - 78 + e * 156)
		"seeds":
			return Vector2(259 if run.cleared[0] else 100, cy + 8 + (0.0 if t < 0.5 else 22.0))
		"corn":
			return Vector2(190 + sin(t * TAU * 2.0) * 86.0, cy)
		"hold", "pour":
			var b := button_rect()
			return Vector2(b.end.x - 24, b.position.y + 30 + (0.0 if t < 0.5 else 8.0))
		"stir", "turn":
			var q := run.pot()
			var a := t * TAU * (float(run.dir) if g == "turn" and run.dir != 0 else 1.0)
			return Vector2(float(q.cx) + cos(a) * float(q.rx) * 0.62, float(q.cy) + sin(a) * float(q.ry) * 0.62)
		"cream":
			return run.path_point(run.path_at + (run.path.size() - 1 - run.path_at) * 0.6 * clampf((t - 0.12) / 0.8, 0.0, 1.0))
		"drop":
			return Vector2(280, run.h - 96 + (0.0 if t < 0.5 else 20.0))
	return Vector2(180, cy)


func _draw_hand(at: Vector2, press: float) -> void:
	var hand := CookArt.tex("hand")
	var w := 50.0
	var h := CookArt.height_for(hand, w)
	var s := 1.0 - press * 0.06
	draw_texture_rect(hand, Rect2(at.x - w * 0.62 * s, at.y - 3, w * s, h * s), false)


func _draw_demo() -> void:
	var g := run.gesture()
	var t := fmod(_demo_t, DEMO_LOOP) / DEMO_LOOP
	var at := demo_point(g, t)
	if Motion.reduced:
		at = demo_point(g, 0.4)
	# Brilho onde começa.
	var start := demo_point(g, 0.0)
	if not g in ["hold", "pour", "drop"]:
		var pulse := 1.0 + sin(_clock * 7.0) * 0.12
		draw_arc(start, 20.0 * pulse, 0, TAU, 32, Color(GOLD, 0.9), 4, true)
	# Rastro dourado.
	if not g in ["hold", "pour", "drop", "egg", "seeds"] and not Motion.reduced:
		var previous := at
		for i in range(1, 14):
			var back := t - i * 0.018
			if back < 0.0:
				break
			var p := demo_point(g, back)
			var k := 1.0 - i / 14.0
			draw_line(previous, p, Color(GOLD, k * 0.85), 12.0 * k, true)
			draw_line(previous, p, Color(1, 1, 1, k), 4.0 * k, true)
			previous = p
	var tap := g in ["egg", "seeds", "drop"] and t >= 0.5
	if tap:
		var k := (t - 0.5) / 0.5
		draw_arc(demo_point(g, 0.0), 8.0 + k * 30.0, 0, TAU, 32, Color(1, 1, 1, 1.0 - k), 5, true)
	_draw_hand(at, 1.0 if tap else 0.0)


# --- Botão de segurar -----------------------------------------------------------

func _draw_button() -> void:
	var rect := button_rect()
	var pressed := run.pouring
	var hot := pressed and run.go()
	var name := "btn_red" if hot else "btn_green"
	var art := rect
	if pressed:
		name += "_down"
		art = Rect2(rect.position.x, rect.end.y - BUTTON_DOWN_H + 1.0, rect.size.x, BUTTON_DOWN_H)
	var breathe := 1.0 if pressed or Motion.reduced else 1.0 + maxf(0.0, sin(_clock * 4.0)) * 0.025
	var center := art.get_center()
	draw_set_transform(center, 0.0, Vector2(breathe, breathe))
	draw_texture_rect(CookArt.tex(name), Rect2(art.position - center, art.size), false)
	var value := CookPlay.text("hold_button_go" if hot else ("hold_button_on" if pressed else "hold_button"))
	var px := 27 if value.length() < 8 else 23
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(-width / 2.0, (-6.0 if pressed else -8.0) + px * 0.36)
	draw_string_outline(FONT, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color("7a1f12") if hot else Color("1f5c18"))
	draw_string(FONT, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, WHITE)
	draw_set_transform(Vector2.ZERO)
	if not pressed and not demo_on():
		var push := 0.0 if Motion.reduced else maxf(0.0, sin(_clock * 4.0)) * 9.0
		_draw_hand(Vector2(rect.end.x - 24, rect.position.y + 30 + push), push / 9.0)


# --- Balão ----------------------------------------------------------------------

## Balão com o rabinho para cima, logo abaixo das patinhas do Tiro.
func _draw_balloon() -> void:
	if text == "":
		balloon_rect = Rect2()
		return
	var go := style == "go"
	var px := GO_PX if go else TEXT_PX
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var icon_w := 40.0
	var want := clampf(width + icon_w + 40.0, 120.0, 344.0)
	var top := run.counter() + 2.0
	var hop := 0.0 if Motion.reduced else sin(_hop * PI) * 8.0
	var content: Rect2
	if go:
		balloon_rect = Rect2(180.0 - want / 2.0, top + 6.0 - hop, want, BALLOON_H - 4.0)
		_three_slice(CookArt.tex("plate_green"), balloon_rect, 90.0)
		content = Rect2(balloon_rect.position.x, balloon_rect.position.y + 2.0, want, balloon_rect.size.y - 10.0)
	else:
		var bubble := CookArt.tex("bubble")
		var s := (BALLOON_H + 4.0) / bubble.get_height()
		want = maxf(want, 285.0 * s)
		balloon_rect = Rect2(180.0 - want / 2.0, top, want, BALLOON_H + 4.0)
		_bubble_slices(bubble, balloon_rect, s, Color("ffe79a") if style == "warn" else Color.WHITE)
		content = Rect2(balloon_rect.position.x, top + 35.0 * s, want, (177.0 - 35.0 - 8.0) * s)
	var total := width + icon_w + 6.0
	var x := content.position.x + (content.size.x - total) / 2.0
	var mid := content.position.y + content.size.y / 2.0
	_draw_icon(Vector2(x + icon_w / 2.0, mid), go)
	var at := Vector2(x + icon_w + 6.0, mid + FONT.get_ascent(px) * 0.5 - FONT.get_descent(px) * 0.5)
	if go:
		draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color("1f5c18"))
		draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, WHITE)
	else:
		draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


## Três fatias na horizontal: as pontas não esticam.
func _three_slice(texture: Texture2D, rect: Rect2, cap: float) -> void:
	var size := texture.get_size()
	var s := rect.size.y / size.y
	var c := minf(cap * s, rect.size.x / 2.0)
	draw_texture_rect_region(texture, Rect2(rect.position, Vector2(c, rect.size.y)), Rect2(0, 0, cap, size.y))
	draw_texture_rect_region(texture, Rect2(rect.position + Vector2(c, 0), Vector2(rect.size.x - c * 2.0, rect.size.y)), Rect2(cap, 0, size.x - cap * 2.0, size.y))
	draw_texture_rect_region(texture, Rect2(rect.end.x - c, rect.position.y, c, rect.size.y), Rect2(size.x - cap, 0, cap, size.y))


## Cinco fatias: pontas e rabinho do meio inteiros, só os dois trechos lisos esticam.
func _bubble_slices(texture: Texture2D, rect: Rect2, s: float, tint: Color) -> void:
	var cuts: Array = [0.0, 90.0, 195.0, 285.0, 390.0, 480.0]
	var fixed := 270.0 * s
	var stretch := maxf(0.0, (rect.size.x - fixed) / 2.0)
	var widths: Array = [90.0 * s, stretch, 90.0 * s, stretch, 90.0 * s]
	var x := rect.position.x
	for i in 5:
		var w: float = widths[i]
		if w > 0.0:
			draw_texture_rect_region(texture, Rect2(x, rect.position.y, w, rect.size.y), Rect2(cuts[i], 0, float(cuts[i + 1]) - float(cuts[i]), texture.get_height()), tint)
		x += w


## Desenhinho do gesto dentro do balão.
func _draw_icon(at: Vector2, go: bool) -> void:
	var line := WHITE if go else Color("c4571a")
	var move := 0.0 if Motion.reduced else sin(_clock * 6.0)
	var finger := at
	match icon:
		"slice", "pumpkin":
			_icon_arrow(at + Vector2(-9, -14), at + Vector2(-9, 14), line)
			finger = at + Vector2(6, -6 + move * 8.0)
		"pull":
			_icon_arrow(at + Vector2(-16, -12), at + Vector2(16, -12), line)
			finger = at + Vector2(move * 9.0, -2)
		"corn":
			_icon_arrow(at + Vector2(0, -13), at + Vector2(17, -13), line)
			_icon_arrow(at + Vector2(0, -13), at + Vector2(-17, -13), line)
			finger = at + Vector2(move * 11.0, -3)
		"cream":  # mãozinha seguindo um pontilhado em curva
			for i in 6:
				var a := PI + i / 5.0 * PI
				draw_circle(at + Vector2(cos(a) * 15.0, 4.0 + sin(a) * 15.0), 2.4, line)
			var t := 0.5 if Motion.reduced else fmod(_clock * 0.6, 1.0)
			finger = at + Vector2(cos(PI + t * PI) * 15.0, 4.0 + sin(PI + t * PI) * 15.0)
		"stir", "turn":
			var turn := CookArt.tex("arrow_turn")
			var flip := -1.0 if icon == "turn" and run.dir < 0 else 1.0
			draw_set_transform(at, 0.0, Vector2(flip, 1))
			draw_texture_rect(turn, Rect2(-17, -16, 34, 30), false)
			draw_set_transform(Vector2.ZERO)
			return
		_:
			draw_arc(at + Vector2(-2, -8), 7.0 + (move + 1.0) * 3.0, 0, TAU, 20, line, 2.5, true)
			finger = at + Vector2(-2, -8 + (move + 1.0) * 1.5)
	var hand := CookArt.tex("hand")
	draw_texture_rect(hand, Rect2(finger.x - 12, finger.y - 1, 19, CookArt.height_for(hand, 19)), false)


func _icon_arrow(a: Vector2, b: Vector2, tint: Color) -> void:
	draw_line(a, b, tint, 3.5, true)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([b + dir * 4, b - dir * 5 + side * 5, b - dir * 5 - side * 5]), tint)


func _draw() -> void:
	if run == null or run.done:
		return
	if has_button():
		_draw_button()
	_draw_balloon()
	if demo_on():
		_draw_demo()
