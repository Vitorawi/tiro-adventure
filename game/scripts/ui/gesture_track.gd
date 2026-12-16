class_name GestureTrack
extends Control
## Trilho de madeira com cartões de gesto que correm da direita para o anel dourado, à esquerda. Quando o cartão chega
## ao anel o jogador desenha o gesto EM QUALQUER LUGAR deste controle (ele cobre a área de jogo). Mesmo motor da Aula do
## Tiro, do show, da gorjeta da refeição e do treino com a Nina. Só emite o resultado de cada cartão (0 errou · 1 Boa ·
## 2 Perfeito): quem usa decide o que isso vale. O reconhecimento mora em `GestureRules`.

signal card_resolved(index: int, result: int, trick: String)
signal finished(results: Array)
## Traço que não valeu como tentativa: "tap" (toque), "far" (o cartão ainda não chegou) ou "unknown" (não reconheci).
## "wrong" = desenhou outro gesto com o cartão guiado parado; "far" e "unknown" como acima.
signal stroke_ignored(reason: String)
## O 1º cartão chegou ao anel e o trilho parou esperando o gesto (só com `hold_first`).
signal hold_started

const DIR := "res://assets/sprites/ui/trick/"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const CARD_W := 62.0
const RING_X := 60.0
## Janelas (s) em torno do instante em que o cartão está no centro do anel.
const PERFECT := 0.4
const EARLY := 1.15
const LATE := 0.7
const PASS_LATE := 1.05
const SETTLE := 0.7

var strip_top := 8.0
var strip_height := 92.0
## Quadro tracejado "Desenhe aqui" abaixo do trilho (o treino da Nina liga). Só mostra onde desenhar: o traço continua
## valendo em qualquer lugar do controle. `box_gesture` = símbolo pequeno ao lado do título do quadro.
var show_box := false
var box_gesture := ""
## Primeira vez: o 1º cartão para no anel até o jogador acertar o gesto, e uma mãozinha desenha o gesto no quadro.
## Só funciona junto com `show_box`. Com `Motion.reduced` a mão fica parada no meio do traço, que aparece inteiro.
var hold_first := false
var held := false
var _hold_done := false
var _hand_t := 0.0
var running := false
var time := 0.0
var combo := 0
var best_combo := 0
var _cards: Array[Dictionary] = []
var _strokes: Array[Dictionary] = []
var _points := PackedVector2Array()
var _stroke_t0 := 0.0
var _touch := -2
var _pending_until := -1.0
var _trail := PackedVector2Array()
var _trail_alpha := 0.0
var _finish_at := -1.0
var _emitted := true
var _tex: Dictionary = {}


func _init() -> void:
	name = "GestureTrack"
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = SOFT


func _ready() -> void:
	set_process(true)


## Começa uma rodada: `ids` são ids de truques (o gesto vem de `progression.json → tricks.<id>.gesture`).
## Opções: `speed` (px/s do 1º cartão), `gap` (s entre cartões), `ramp` (quanto o fim fica mais rápido), `lead` (s até o 1º).
func begin(ids: Array, options: Dictionary = {}) -> void:
	_cards.clear()
	_strokes.clear()
	_points = PackedVector2Array()
	_trail = PackedVector2Array()
	_touch = -2
	_pending_until = -1.0
	held = false
	_hold_done = false
	_hand_t = 0.0
	combo = 0
	best_combo = 0
	var speed := float(options.get("speed", 100.0))
	var gap := float(options.get("gap", 1.7))
	var ramp := float(options.get("ramp", 0.5))
	var width := maxf(size.x, 320.0)
	var lead := float(options.get("lead", (width - RING_X) / speed + 0.35))
	var n := ids.size()
	var arrive := lead
	for i in n:
		var p := float(i) / float(maxi(n - 1, 1))
		var spd := speed * (1.0 + ramp * p)
		if i > 0:
			arrive += gap * (1.0 - 0.3 * p)
		var id := str(ids[i])
		_cards.append({"id": id, "gesture": str(Database.progression.tricks[id].gesture), "arrive": arrive, "speed": spd,
			"result": -1, "done_at": -1.0})
	time = 0.0
	_finish_at = -1.0
	_emitted = false
	running = true
	queue_redraw()


func stop() -> void:
	running = false


func cards() -> Array[Dictionary]:
	return _cards


func results() -> Array:
	var out := []
	for card in _cards:
		out.append(int(card.result))
	return out


func points() -> int:
	var total := 0
	for card in _cards:
		total += maxi(int(card.result), 0)
	return total


func misses() -> int:
	var total := 0
	for card in _cards:
		total += int(int(card.result) == 0)
	return total


## Índice do primeiro cartão ainda sem resultado (-1 = todos resolvidos).
func current_index() -> int:
	for i in _cards.size():
		if int(_cards[i].result) < 0:
			return i
	return -1


func strip_rect() -> Rect2:
	return Rect2(0.0, strip_top, size.x, strip_height)


func box_rect() -> Rect2:
	var top := strip_top + strip_height + 12.0
	return Rect2(10.0, top, maxf(size.x - 20.0, 0.0), maxf(size.y - top - 4.0, 0.0))


func ring_center() -> Vector2:
	return Vector2(RING_X, strip_top + strip_height * 0.5)


func _card_x(card: Dictionary) -> float:
	return RING_X + (float(card.arrive) - time) * float(card.speed)


func _process(delta: float) -> void:
	if running and is_visible_in_tree():
		tick(delta)


## Avança o relógio (o `_process` chama; os testes chamam com passos fixos).
func tick(delta: float) -> void:
	if not running:
		return
	time += delta
	if hold_first and not _hold_done and not _cards.is_empty() and int(_cards[0].result) < 0 \
			and time >= float(_cards[0].arrive):
		time = float(_cards[0].arrive)
		if not held:
			held = true
			_hand_t = 0.0
			hold_started.emit()
		_hand_t += delta
	if _pending_until >= 0.0 and time > _pending_until:
		_pending_until = -1.0
		var i := current_index()
		if i >= 0:
			_resolve(i, 0, "Só um!")
	while true:
		var i := current_index()
		if i < 0 or time <= float(_cards[i].arrive) + PASS_LATE:
			break
		_resolve(i, 0, "Passou!")
	if current_index() < 0 and not _cards.is_empty() and not _emitted and time >= _finish_at:
		_emitted = true
		running = false
		finished.emit(results())
	if _trail_alpha > 0.0 and _touch == -2:
		_trail_alpha = maxf(0.0, _trail_alpha - delta * 4.0)
	queue_redraw()


# --- Entrada -----------------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch == -2:
			_begin_stroke(touch.position, touch.index)
		elif not touch.pressed and touch.index == _touch:
			_end_stroke()
		accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch:
			_points.append(drag.position)
			_trail = _points
			accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var button := event as InputEventMouseButton
		if button.pressed and _touch == -2:
			_begin_stroke(button.position, -1)
		elif not button.pressed and _touch == -1:
			_end_stroke()
		accept_event()
	elif event is InputEventMouseMotion and _touch == -1:
		_points.append((event as InputEventMouseMotion).position)
		_trail = _points
		accept_event()


func _begin_stroke(at: Vector2, index: int) -> void:
	_touch = index
	_points = PackedVector2Array([at])
	_trail = _points
	_trail_alpha = 1.0
	_stroke_t0 = time


func _end_stroke() -> void:
	_touch = -2
	var drawn := _points
	_points = PackedVector2Array()
	_trail_alpha = 1.0
	draw_stroke(drawn, _stroke_t0, time)


## Entrega um traço pronto (a entrada real usa isto no fim do toque; os testes também).
func draw_stroke(points: PackedVector2Array, t0: float, t1: float) -> void:
	if not running:
		return
	if GestureRules.path_length(points) < GestureRules.TAP_LENGTH:
		stroke_ignored.emit("tap")
		return
	_strokes.append({"points": points, "t0": t0, "t1": t1})
	while _strokes.size() > 3:
		_strokes.remove_at(0)
	_judge()


func _judge() -> void:
	var i := current_index()
	if i < 0:
		return
	var card := _cards[i]
	var gesture := str(card.gesture)
	var last: Dictionary = _strokes[_strokes.size() - 1]
	var mid := (float(last.t0) + float(last.t1)) * 0.5
	var pair := false
	if gesture == "double_up" and _strokes.size() >= 2:
		var before: Dictionary = _strokes[_strokes.size() - 2]
		if GestureRules.is_short_up(before.points) and float(last.t0) - float(before.t1) <= GestureRules.DOUBLE_GAP:
			pair = true
			mid = (float(before.t0) + float(last.t1)) * 0.5
	var dt := float(card.arrive) - mid
	if dt > EARLY or dt < -LATE:
		stroke_ignored.emit("far")
		return
	var perfect := absf(dt) <= PERFECT
	if gesture == "double_up":
		if pair and GestureRules.is_short_up(last.points):
			_pending_until = -1.0
			_resolve(i, 2 if perfect else 1)
		elif GestureRules.is_short_up(last.points):
			_pending_until = float(last.t1) + GestureRules.DOUBLE_GAP  # o segundo deslize ainda pode vir
		elif GestureRules.classify(last.points) != "":
			if held:
				stroke_ignored.emit("wrong")
			else:
				_resolve(i, 0, "Outro gesto!")
		else:
			stroke_ignored.emit("unknown")
		return
	var seen := GestureRules.classify(last.points)
	if seen == "":
		stroke_ignored.emit("unknown")
	elif seen == gesture:
		_resolve(i, 2 if perfect else 1)
	elif held:
		stroke_ignored.emit("wrong")
	else:
		_resolve(i, 0, "Outro gesto!")


func _resolve(index: int, result: int, note: String = "") -> void:
	var card := _cards[index]
	card.result = result
	card.done_at = time
	if index == 0:
		held = false
		_hold_done = true
	_pending_until = -1.0
	_strokes.clear()
	if result == 2:
		combo += 1
		best_combo = maxi(best_combo, combo)
	else:
		combo = 0
	if current_index() < 0:
		_finish_at = time + SETTLE
	#_pop(["Ops!" if note == "" else note, "Boa!", "Perfeito!" if combo < 2 else "Perfeito! x%d" % combo][result], result)
	card_resolved.emit(index, result, str(card.id))


func _pop(text: String, result: int) -> void:
	var label := StepCardUi.wood(text, 20)
	label.name = "GesturePop"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", [Palette.ALERT_INK, Palette.WOOD_INK, Palette.GO_INK][result])
	add_child(label)
	var at := ring_center() + Vector2(-34.0, -strip_height * 0.5 - 26.0)
	label.position = Vector2(clampf(at.x, 4.0, maxf(4.0, size.x - 150.0)), maxf(0.0, at.y))
	if Motion.reduced:
		get_tree().create_timer(0.7).timeout.connect(label.queue_free)
		return
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 18.0, 0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


# --- Desenho -----------------------------------------------------------------------------------------------------

func _texture(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(DIR + file + ".png")
	return _tex[file]


func _draw() -> void:
	var strip := strip_rect()
	var plank := _texture("track")
	var cap := 110.0
	var scale := strip.size.y / float(plank.get_height())
	var cap_w := cap * scale
	var left := Rect2(strip.position, Vector2(cap_w, strip.size.y))
	var right := Rect2(strip.position + Vector2(strip.size.x - cap_w, 0.0), Vector2(cap_w, strip.size.y))
	var tw := float(plank.get_width())
	draw_texture_rect_region(plank, left, Rect2(0, 0, cap, plank.get_height()))
	draw_texture_rect_region(plank, Rect2(strip.position + Vector2(cap_w, 0.0), Vector2(maxf(strip.size.x - 2.0 * cap_w, 0.0), strip.size.y)),
		Rect2(cap, 0, tw - 2.0 * cap, plank.get_height()))
	draw_texture_rect_region(plank, right, Rect2(tw - cap, 0, cap, plank.get_height()))
	var ring := _texture("ring")
	var ring_h := strip.size.y * 1.25
	var ring_w := ring_h * float(ring.get_width()) / float(ring.get_height())
	var pulse := 1.0
	var active := current_index()
	if active >= 0 and absf(float(_cards[active].arrive) - time) <= PERFECT and not Motion.reduced:
		pulse = 1.0 + 0.05 * sin(time * 14.0)
	draw_texture_rect(ring, Rect2(ring_center() - Vector2(ring_w, ring_h) * 0.5 * pulse, Vector2(ring_w, ring_h) * pulse), false)
	for i in _cards.size():
		_draw_card(i, i == active)
	if show_box:
		_draw_box(active >= 0 and absf(float(_cards[active].arrive) - time) <= EARLY)
	if held and show_box:
		_draw_hand()
	if _trail.size() >= 2 and _trail_alpha > 0.0:
		var shown := _trail
		draw_polyline(shown, Color(1, 1, 1, 0.55 * _trail_alpha), 9.0, true)
		draw_polyline(shown, Color(Palette.WOOD_INK, 0.85 * _trail_alpha), 4.0, true)


## Quadro de desenhar: borda tracejada (dourada e mais grossa quando é a hora de desenhar), fundo creme bem leve e o
## título "Desenhe aqui" com o símbolo do gesto.
func _draw_box(now: bool) -> void:
	var box := box_rect()
	if box.size.x < 40.0 or box.size.y < 40.0:
		return
	var drawing := _touch != -2
	var color := Color(Palette.WOOD_INK, 0.55)
	var width := 3.0
	if now or drawing:
		color = Color(Palette.GO, 0.95) if drawing else Color(0.86, 0.62, 0.12, 0.95)
		width = 4.0
	draw_rect(box, Color(1.0, 0.98, 0.9, 0.22 if now or drawing else 0.12), true)
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for k in 4:
		_dashed(corners[k], corners[(k + 1) % 4], color, width)
	var font: Font = _font()
	var title := "Desenhe aqui"
	var px := 17
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var sym := 22.0 if box_gesture != "" else 0.0
	var gap := 8.0 if box_gesture != "" else 0.0
	var x := box.get_center().x - (tw + gap + sym) * 0.5
	var y := box.position.y + 26.0
	draw_string(font, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Palette.WOOD_INK, 0.9))
	if box_gesture != "":
		draw_symbol(self, box_gesture, Vector2(x + tw + gap + sym * 0.5, y - 6.0), sym * 0.5, Color(Palette.WOOD_INK, 0.9), 2.5)


## Mãozinha que desenha o gesto do 1º cartão dentro do quadro, em laço (traço aparecendo, pausa, de novo).
func _draw_hand() -> void:
	var box := box_rect()
	if box.size.x < 80.0 or box.size.y < 80.0 or _cards.is_empty():
		return
	var lines: Array = symbol_lines(str(_cards[0].gesture))
	if lines.is_empty():
		return
	var half := minf(box.size.x * 0.3, box.size.y * 0.3)
	var center := box.position + Vector2(box.size.x * 0.5, box.size.y * 0.4)
	var progress := 0.5 if Motion.reduced else clampf(fmod(_hand_t, 2.6) / 1.7, 0.0, 1.0)
	if Motion.reduced:
		progress = 1.0
	var total := float(lines.size())
	var tip := center
	var shown_to := progress * total
	for k in lines.size():
		var line: PackedVector2Array = lines[k]
		var part := clampf(shown_to - float(k), 0.0, 1.0)
		if part <= 0.0:
			continue
		var pts := PackedVector2Array()
		var steps := line.size() - 1
		var upto := part * float(steps)
		for j in steps + 1:
			if float(j) <= upto:
				pts.append(center + line[j] * half)
		var whole := int(floor(upto))
		if whole < steps:
			pts.append(center + line[whole].lerp(line[whole + 1], upto - float(whole)) * half)
		if pts.size() >= 2:
			draw_polyline(pts, Color(1, 1, 1, 0.8), 11.0, true)
			draw_polyline(pts, Color(0.86, 0.5, 0.1, 0.95), 6.0, true)
		if pts.size() >= 1:
			tip = pts[pts.size() - 1]
	if Motion.reduced:
		var mid_line: PackedVector2Array = lines[lines.size() - 1]
		tip = center + mid_line[mid_line.size() / 2] * half
	var hand := _hand_texture()
	var h := 64.0
	var w := h * float(hand.get_width()) / float(hand.get_height())
	draw_texture_rect(hand, Rect2(tip - Vector2(w * 0.55, h * 0.04), Vector2(w, h)), false)


func _hand_texture() -> Texture2D:
	if not _tex.has("_hand"):
		_tex["_hand"] = load("res://assets/sprites/ui/cook_together/hand.png")
	return _tex["_hand"]


func _dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var length := a.distance_to(b)
	if length <= 0.0:
		return
	var dir := (b - a) / length
	var dash := 14.0
	var space := 9.0
	var d := 0.0
	while d < length:
		draw_line(a + dir * d, a + dir * minf(d + dash, length), color, width, true)
		d += dash + space


func _font() -> Font:
	if not _tex.has("_font"):
		_tex["_font"] = load("res://assets/fonts/font_wood.tres")
	return _tex["_font"]


func _draw_card(index: int, current: bool) -> void:
	var card := _cards[index]
	var result := int(card.result)
	var center := ring_center()
	var x := _card_x(card)
	var alpha := 1.0
	var grow := 1.0
	if result >= 0:
		var age := time - float(card.done_at)
		var fade := clampf(age / 0.55, 0.0, 1.0)
		alpha = 1.0 - fade
		if result > 0:
			x = RING_X
			grow = 1.0 + 0.35 * fade
	if alpha <= 0.0 or x < -CARD_W or x > size.x + CARD_W:
		return
	var near := current and absf(float(card.arrive) - time) <= PERFECT
	var tex := _texture("card_gold" if near or result == 2 else "card")
	var w := CARD_W * grow
	var h := w * float(tex.get_height()) / float(tex.get_width())
	var rect := Rect2(Vector2(x - w * 0.5, center.y - h * 0.5), Vector2(w, h))
	if result == 0:
		rect.position.x += sin(age_shake(card)) * 3.0
	var tint := Color(1, 1, 1, alpha)
	draw_texture_rect(tex, rect, false, tint)
	draw_symbol(self, str(card.gesture), rect.get_center() + Vector2(0, -h * 0.02), w * 0.3, Color(Palette.WOOD_INK, alpha), maxf(3.0, w * 0.075))
	if result >= 0:
		var badge := _texture("check" if result > 0 else "cross")
		var bw := 24.0 * grow
		draw_texture_rect(badge, Rect2(rect.end.x - bw * 0.7, rect.position.y - bw * 0.3, bw, bw * float(badge.get_height()) / float(badge.get_width())), false, tint)


func age_shake(card: Dictionary) -> float:
	return (time - float(card.done_at)) * 40.0


## Símbolos do gesto em coordenadas -1..1 (y para baixo): uma polilinha por traço; a seta fica na ponta final.
static func symbol_lines(gesture: String) -> Array:
	match gesture:
		"up":
			return [PackedVector2Array([Vector2(0, 0.75), Vector2(0, -0.45)])]
		"down":
			return [PackedVector2Array([Vector2(0, -0.75), Vector2(0, 0.45)])]
		"hook":
			return [PackedVector2Array([Vector2(-0.5, -0.8), Vector2(-0.5, -0.1), Vector2(-0.42, 0.3), Vector2(-0.18, 0.52),
				Vector2(0.15, 0.58), Vector2(0.5, 0.5)])]
		"cw", "ccw":
			var line := PackedVector2Array()
			for k in 14:
				var a := lerpf(-2.3, 2.7, float(k) / 13.0)
				line.append(Vector2(cos(a), sin(a)) * 0.68 * Vector2(1.0 if gesture == "cw" else -1.0, 1.0))
			return [line]
		"double_up":
			return [PackedVector2Array([Vector2(-0.38, 0.7), Vector2(-0.38, -0.3)]), PackedVector2Array([Vector2(0.38, 0.7), Vector2(0.38, -0.3)])]
		"zigzag":
			return [PackedVector2Array([Vector2(-0.8, 0.5), Vector2(-0.4, -0.5), Vector2(0.0, 0.5), Vector2(0.4, -0.5), Vector2(0.78, 0.4)])]
	return []


## Desenha o símbolo (setas marrons grossas) centrado em `center`, com `half` px de meia-largura.
static func draw_symbol(canvas: CanvasItem, gesture: String, center: Vector2, half: float, color: Color, width: float) -> void:
	for line: PackedVector2Array in symbol_lines(gesture):
		var pts := PackedVector2Array()
		for p in line:
			pts.append(center + p * half)
		canvas.draw_polyline(pts, color, width, true)
		var end := pts[pts.size() - 1]
		var dir := (end - pts[pts.size() - 2]).normalized()
		var side := dir.orthogonal()
		var head := width * 1.9
		canvas.draw_colored_polygon(PackedVector2Array([end + dir * head * 0.9, end - dir * head * 0.45 + side * head * 0.8,
			end - dir * head * 0.45 - side * head * 0.8]), color)
