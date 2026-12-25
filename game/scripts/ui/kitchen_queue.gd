class_name KitchenQueue
extends Control
## A fila do fogão numa faixa só dela, com lugares numerados: pronto (botão "Pegar"), no fogo (chama, tempo e a barra),
## esperando ("A seguir"), livre e a próxima vaga à venda. Quando um prato é recolhido, os outros andam para a frente.
## Cada lugar é o botão `Slot_<i>` (meta `state`: free, busy, queued, ready ou locked; meta `output` = item).

signal pressed(index: int)

const KDIR := "res://assets/sprites/ui/kitchen/"
const BOX := Vector2(344, 61)
const LANE := Rect2(45, 4, 294, 53)
const GAP := 5.0
const INK := Color("5a2c12")
const CREAM := Color("fff3dc")

var slots: Array[Slot] = []

var _count: Label
var _keys: Array[String] = []


class Slot:
	extends Button
	var number := 1
	var info: Dictionary = {"state": "free"}
	var held := false  # a panelinha ainda está voando para cá
	var next := false  # é o primeiro que espera
	var slide := 0.0
	var _food: Texture2D
	var _t := randf() * 3.0
	var _hop := 1.0
	var _born := 9.0
	var _lock: Padlock

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(phase, StyleBoxEmpty.new())

	func dress(data: Dictionary) -> void:
		var before := str(info.get("state", ""))
		info = data
		var now := str(data.state)
		set_meta("state", now)
		set_meta("output", str(data.get("output", "")))
		_food = KitchenOrders.item_icon(str(data.output)) if data.has("output") else null
		if now == "locked" and _lock == null:
			_lock = Padlock.put(self, Vector2(size.x / 2.0, 16.0), 21.0)
			_lock.alive = true
		elif now != "locked" and _lock != null:
			_lock.queue_free()
			_lock = null
		if now == "ready" and before != "ready":
			_born = 0.0
		queue_redraw()

	func state() -> String:
		return str(info.state)

	func hop() -> void:
		_hop = 0.0

	func remaining() -> float:
		return maxf(0.0, float(info.get("ready_at", 0.0)) - GameState.now())

	func _process(delta: float) -> void:
		_t += delta
		_born += delta
		_hop = minf(1.0, _hop + delta / 0.48)
		if slide != 0.0:
			slide = 0.0 if Motion.reduced or absf(slide) < 0.5 else slide * exp(-delta * 11.0)
			queue_redraw()
		if state() in ["busy", "ready"] or _hop < 1.0:
			queue_redraw()

	func _draw() -> void:
		var lift := 0.0 if Motion.reduced or _hop >= 1.0 else float(HomeAnim.keys([0.0, 0.3, 0.55, 0.75, 1.0], [0.0, -8.0, 0.0, -4.0, 0.0], _hop))
		var now := state()
		if now == "free" or held:
			_draw_free()
		elif now == "locked":
			_draw_lock(lift)
		else:
			_draw_food(now, lift)
		if now != "locked":
			draw_set_transform(Vector2.ZERO)
			draw_circle(Vector2(5, 3), 9.0, INK, true, -1.0, true)
			draw_circle(Vector2(5, 3), 7.0, CREAM, true, -1.0, true)
			_text(str(number), Rect2(-5, -4, 20, 14), 12, INK)

	func _text(value: String, box: Rect2, px: int, color: Color, outline: Color = Color.TRANSPARENT) -> void:
		var font := HomeText.font()
		var at := Vector2(box.position.x, box.position.y + (box.size.y - font.get_height(px)) / 2.0 + font.get_ascent(px))
		if outline.a > 0.0:
			draw_string_outline(font, at, value, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, 4, outline)
		draw_string(font, at, value, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, color)

	func _draw_free() -> void:
		draw_set_transform(Vector2.ZERO)
		draw_style_box(SeedBox._pill(Color(1.0, 0.93, 0.8, 0.1), 13, Color.TRANSPARENT, 0), Rect2(Vector2.ZERO, size))
		var line := Color(1.0, 0.93, 0.8, 0.5)
		for y: float in [1.0, size.y - 1.0]:
			draw_dashed_line(Vector2(13, y), Vector2(size.x - 13.0, y), line, 2.0, 5.0)
		for x: float in [1.0, size.x - 1.0]:
			draw_dashed_line(Vector2(x, 13), Vector2(x, size.y - 13.0), line, 2.0, 5.0)
		for corner: Array in [[Vector2(13, 13), PI], [Vector2(size.x - 13.0, 13), -PI / 2.0], [Vector2(size.x - 13.0, size.y - 13.0), 0.0], [Vector2(13, size.y - 13.0), PI / 2.0]]:
			draw_arc(corner[0], 12.0, float(corner[1]) + 0.35, float(corner[1]) + 1.2, 8, line, 2.0, true)
		draw_texture_rect(KitchenFx.art(KDIR + "burner.png"), Rect2(size.x / 2.0 - 19.0, 5, 38, 25), false, Color(1, 1, 1, 0.6))
		_text("Livre", Rect2(0, size.y - 19.0, size.x, 16), 13, Color("ffe9c4"))

	func _draw_lock(lift: float) -> void:
		draw_set_transform(Vector2(0, lift + (1.5 if button_pressed else 0.0)))
		draw_style_box(SeedBox._pill(Color(0.08, 0.02, 0.0, 0.3), 13, Color(1.0, 0.93, 0.8, 0.24), 2), Rect2(Vector2.ZERO, size))
		var wide := minf(56.0, size.x - 8.0)
		var pill := Rect2((size.x - wide) / 2.0, size.y - 22.0, wide, 19)
		draw_style_box(SeedBox._pill(Color8(255, 250, 240), 9, Color.TRANSPARENT, 0), pill)
		draw_texture_rect(KitchenFx.art("res://assets/sprites/ui/missions/coin.png"), Rect2(pill.position + Vector2(2, 2), Vector2(15, 15)), false)
		_text(str(int(info.get("price", 0))), Rect2(pill.position + Vector2(16, 0), Vector2(wide - 18.0, 19)), 13, INK)

	func _draw_food(now: String, lift: float) -> void:
		draw_set_transform(Vector2(slide, lift + (1.5 if button_pressed else 0.0)))
		var paper: Color = {"busy": Color("fff6e2"), "queued": Color("efd8b2"), "ready": Color("ffe79a")}[now]
		draw_style_box(SeedBox._pill(paper, 13, Color("7a3f1c"), 2), Rect2(Vector2.ZERO, size))
		if now == "busy":
			var share := clampf(1.0 - remaining() / maxf(1.0, float(info.get("seconds", 1.0))), 0.0, 1.0)
			if share > 0.02:
				draw_style_box(SeedBox._pill(Color("f8aa2a"), 5, Color.TRANSPARENT, 0), Rect2(3, size.y - 19.0, maxf(9.0, (size.x - 6.0) * share), 16))
		var up := 0.0
		var grow := 1.0
		if now == "ready" and not Motion.reduced:
			var beat := fmod(_t, 1.1) / 1.1
			up = sin(beat / 0.55 * PI) * 4.0 if beat < 0.55 else 0.0
			if _born < 0.42:
				grow = float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [0.0, 1.2, 0.94, 1.0], _born / 0.42))
		if _food != null:
			var full := _food.get_size()
			var box := full * minf(minf(46.0, size.x - 10.0) / full.x, 32.0 / full.y) * grow
			draw_texture_rect(_food, Rect2(Vector2((size.x - box.x) / 2.0, 34.0 - up - box.y), box), false, Color(1, 1, 1, 0.82 if now == "queued" else 1.0))
		var label := Rect2(0, size.y - 19.0, size.x, 16)
		match now:
			"busy":
				var flick := 1.0 if Motion.reduced else 1.0 + 0.06 * sin(_t * 12.0)
				draw_texture_rect(KitchenFx.art(KDIR + "flame.png"), Rect2(12.0 - 8.5 * flick, 32.0 - 19.0 / flick, 17.0 * flick, 19.0 / flick), false)
				_text(KitchenQueue.clock_text(remaining()), label, 14, INK, Color(1.0, 0.96, 0.88, 0.9))
			"queued":
				_text("A seguir" if next and size.x >= 60.0 else "Espera", label, 13 if size.x >= 60.0 else 12, INK)
			"ready":
				draw_style_box(SeedBox._pill(Color8(103, 186, 38), 7, Color8(47, 95, 12), 2), Rect2(4, size.y - 22.0, size.x - 8.0, 19))
				_text("Pegar", Rect2(4, size.y - 22.0, size.x - 8.0, 18), 13, Color.WHITE, Color("2f6a08"))
				draw_texture_rect(KitchenFx.art(CookV2.DIR + "cv_check.png"), Rect2(size.x - 23.0, 3.0 - up, 20, 20), false)


func _init() -> void:
	custom_minimum_size = BOX
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	SeedBox.pic(self, load(KDIR + "flame.png") as Texture2D, Rect2(15, 1, 20, 22), "Flame")
	HomeUi.text(self, "Fila", Rect2(3, 21, 42, 18), 16, CREAM, Color("2c160d"), 3, "Title")
	_count = HomeUi.text(self, "", Rect2(3, 39, 42, 17), 14, Color("ffd873"), Color("2c160d"), 3, "Count")


func _draw() -> void:
	var stove := SeedBox._pill(Color("4b2e22"), 17, Color("2c160d"), 3)
	stove.shadow_color = Color(0.2, 0.07, 0.01, 0.35)
	stove.shadow_size = 4
	stove.shadow_offset = Vector2(0, 3)
	draw_style_box(stove, Rect2(Vector2.ZERO, BOX))
	draw_line(Vector2(16, 5), Vector2(BOX.x - 16.0, 5), Color(1.0, 0.84, 0.67, 0.22), 3.0, true)


## `states` = `CookPanel._slot_states()` já sem as vagas que ainda não podem ser compradas.
func fill(states: Array[Dictionary]) -> void:
	while slots.size() > states.size():
		var gone: Slot = slots.pop_back()
		remove_child(gone)
		gone.queue_free()
	while slots.size() < states.size():
		var slot := Slot.new()
		slot.name = "Slot_%d" % slots.size()
		slot.number = slots.size() + 1
		slot.pressed.connect(func() -> void: pressed.emit(slot.number - 1))
		add_child(slot)
		slots.append(slot)
	var wide := minf(96.0, (LANE.size.x - GAP * (states.size() - 1)) / maxf(1.0, states.size()))
	var keys: Array[String] = []
	var used := 0
	var total := 0
	var waiting := false
	for i in states.size():
		var info := states[i]
		var slot := slots[i]
		slot.position = LANE.position + Vector2(i * (wide + GAP), 0)
		slot.size = Vector2(wide, LANE.size.y)
		slot.next = str(info.state) == "queued" and not waiting
		waiting = waiting or str(info.state) == "queued"
		var key := "%s|%.1f" % [info.output, info.get("ready_at", 0.0)] if info.has("output") else ""
		keys.append(key)
		var old := _keys.find(key) if key != "" else -1
		if old >= 0 and old != i:
			slot.slide = (old - i) * (wide + GAP)
		slot.dress(info)
		total += int(str(info.state) != "locked")
		used += int(info.has("output"))
	_keys = keys
	_count.text = "%d/%d" % [used, total]
	_count.theme = HomeUi.theme(14, Color("ff9d80") if used >= total else Color("ffd873"), Color("2c160d"), 3)


func index_of(key: String) -> int:
	return _keys.find(key)


## Meio do desenho do lugar, no espaço do pai.
func point(index: int) -> Vector2:
	if index < 0 or index >= slots.size():
		return position + BOX / 2.0
	return position + slots[index].position + Vector2(slots[index].size.x / 2.0, 20.0)


## "4:59", "1h 20".
static func clock_text(seconds: float) -> String:
	var left := ceili(seconds)
	if left >= 3600:
		return "%dh %02d" % [left / 3600, left % 3600 / 60]
	return "%d:%02d" % [left / 60, left % 60]
