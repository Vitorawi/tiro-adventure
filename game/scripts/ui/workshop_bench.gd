class_name WorkshopBench
extends Control
## A mesa da oficina: um lugar entalhado na madeira por vaga da fila. A peça nasce a lápis e ganha cor de baixo para cima
## conforme o tempo passa, com a ferramenta trabalhando na linha da tinta; pronta, brilha e pula. O lugar vazio mostra a
## lápis o que vai nascer ali, e a próxima vaga à venda tem o cadeado vivo.
## Cada lugar é o botão `Slot_<i>` (metas `state`: free, busy, queued, ready ou locked; `output` = item).

signal pressed(index: int)
signal struck(point: Vector2, kind: String)  # a ferramenta bateu aqui

const DIR := "res://assets/sprites/ui/workshop/"
const INK := Color("5a2c12")
const CREAM := Color("ffe9bd")
const SAWN: Array[String] = ["plank", "stick", "stick_chew"]
const TOOLS := {"workbench": "hammer", "atelier": "shuttle", "sewing": "needle", "mill": "spoon", "dairy": "spoon", "blender": "spoon"}
const BEAT := 0.52

var station := "workbench"
var slots: Array[Slot] = []

var _t := 0.0


class Slot:
	extends Button
	var info: Dictionary = {"state": "free"}
	var side := 80.0
	var held := false  # o material ainda está voando para cá
	var born := 9.0
	var hop := 9.0
	var beat := -1
	var hit := 9.0
	var piece: SketchPic
	var tool: TextureRect
	var lock: Padlock

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(phase, StyleBoxEmpty.new())
		piece = SketchPic.new(self, Rect2(), "Piece")
		tool = SeedBox.pic(self, null, Rect2(), "Tool")
		tool.visible = false

	func state() -> String:
		return str(info.state)

	func remaining() -> float:
		return maxf(0.0, float(info.get("ready_at", 0.0)) - GameState.now())

	func done_part() -> float:
		return clampf(1.0 - remaining() / maxf(1.0, float(info.get("seconds", 1.0))), 0.0, 1.0)

	func middle() -> Vector2:
		return Vector2(size.x / 2.0, side / 2.0)

	func place(box: Rect2, px: float) -> void:
		position = box.position
		size = box.size
		side = px
		pivot_offset = middle()
		piece.position = Vector2((size.x - px) / 2.0, 0)
		piece.size = Vector2(px, px)
		piece.pivot_offset = piece.size / 2.0
		if lock != null:
			lock.position = middle() - lock.size / 2.0
		queue_redraw()

	func _draw() -> void:
		var now := state()
		var base := Vector2(size.x / 2.0, side * 0.83)
		draw_set_transform(base, 0.0, Vector2(1.0, 0.3))
		if now in ["free", "locked"]:  # o círculo entalhado
			draw_circle(Vector2.ZERO, side * 0.58, Color(0.43, 0.23, 0.07, 0.16), true, -1.0, true)
			draw_arc(Vector2.ZERO, side * 0.58, 0.0, TAU, 48, Color(0.38, 0.19, 0.05, 0.5), 3.0, true)
			draw_arc(Vector2(0, 6), side * 0.58, 0.25, 2.9, 32, Color(1.0, 0.89, 0.63, 0.6), 3.0, true)
		else:
			draw_circle(Vector2.ZERO, side * 0.44, Color(0.16, 0.1, 0.03, 0.26), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		if now == "ready":
			var spin := 0.0 if Motion.reduced else born * 0.35
			for i in 9:
				var a := spin + i * TAU / 9.0
				var far := side * 0.74
				var glow := Color(1.0, 0.93, 0.6, 0.85)
				var none := Color(glow, 0.0)
				draw_polygon(PackedVector2Array([middle(), middle() + Vector2(cos(a - 0.2), sin(a - 0.2)) * far, middle() + Vector2(cos(a + 0.2), sin(a + 0.2)) * far]), PackedColorArray([glow, none, none]))

	func press_time() -> String:
		return TimeText.short(ceili(remaining()))


class Tag:
	extends Control
	## Pílula do tempo, na beirada da mesa.
	var words := ""
	var clock := true

	func _init() -> void:
		name = "Time"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func dress(value: String, with_clock: bool) -> void:
		if words == value and clock == with_clock:
			return
		words = value
		clock = with_clock
		var wide := HomeText.width_of(words, 13) + (31.0 if clock else 18.0)
		position.x += (size.x - wide) / 2.0
		size = Vector2(wide, 21)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(SeedBox._pill(Color(0.23, 0.125, 0.055, 0.93), 11, Color("f7dfae"), 2), Rect2(Vector2.ZERO, size))
		var x := 9.0
		if clock:
			draw_arc(Vector2(14, 10.5), 5.4, 0.0, TAU, 20, CREAM, 1.7, true)
			draw_polyline(PackedVector2Array([Vector2(14, 7.4), Vector2(14, 10.5), Vector2(16.4, 11.8)]), CREAM, 1.6, true)
			x = 24.0
		var font := HomeText.font()
		draw_string(font, Vector2(x, (21.0 - font.get_height(13)) / 2.0 + font.get_ascent(13)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CREAM)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `infos` = `CookPanel._slot_states()`; `ghost` = {icon, count}: o que vai nascer nos primeiros lugares vazios.
func fill(infos: Array[Dictionary], ghost: Dictionary = {}) -> void:
	while slots.size() > infos.size():
		var old: Slot = slots.pop_back()
		remove_child(old)
		old.queue_free()
	while slots.size() < infos.size():
		var slot := Slot.new()
		slot.name = "Slot_%d" % slots.size()
		slot.pressed.connect(func() -> void: pressed.emit(slots.find(slot)))
		var tag := Tag.new()
		slot.add_child(tag)
		add_child(slot)
		slots.append(slot)
	var left := int(ghost.get("count", 0))
	for i in infos.size():
		var slot := slots[i]
		var info := infos[i]
		var before := slot.state()
		var same: bool = before == str(info.state) and slot.info.get("ready_at") == info.get("ready_at")
		slot.info = info
		var now := slot.state()
		slot.set_meta("state", now)
		slot.set_meta("output", str(info.get("output", "")))
		if now == "ready" and before in ["busy", "queued"]:
			slot.born = 0.0
		if now in ["busy", "queued", "ready"]:
			slot.piece.dress(WorkshopPanel.art_of(str(info.output)), 1.0 if now == "ready" else (0.0 if now == "queued" else slot.done_part()))
			slot.piece.modulate.a = 0.62 if now == "queued" else 1.0
		elif now == "free" and left > 0:
			left -= 1
			slot.piece.dress(ghost.icon, 0.0)
			slot.piece.modulate.a = float(ghost.get("alpha", 0.45))
		else:
			slot.piece.texture = null
		if now == "locked" and slot.lock == null:
			slot.lock = Padlock.put(slot, slot.middle(), 40.0)
			slot.lock.alive = true
		elif now != "locked" and slot.lock != null:
			slot.lock.queue_free()
			slot.lock = null
		var file := "saw" if station == "workbench" and str(info.get("output", "")) in SAWN else str(TOOLS.get(station, "spoon"))
		slot.tool.texture = KitchenFx.art(DIR + "tool_%s.png" % file)
		slot.tool.set_meta("kind", file)
		if not same:
			slot.queue_redraw()
		_tick_slot(slot, 0.0)


## Põe os lugares na mesa. `top` = beirada de trás, `front` = beirada da frente, na tela de `wide`.
func layout(wide: float, top: float, front: float) -> void:
	size = Vector2(wide, front + 14.0)
	var count := slots.size()
	var px := clampf((front - top) * 0.98, 60.0, 86.0 if count < 3 else 78.0)
	var spread := 0.0 if count < 2 else (148.0 if count == 2 else minf(114.0, 330.0 / count))
	for i in count:
		var x := wide / 2.0 + (i - (count - 1) / 2.0) * spread
		var tall := front - top + 26.0
		slots[i].place(Rect2(x - 46.0, top + (front - top) * 0.36 - px / 2.0, 92, tall), px)
		var tag := slots[i].get_node("Time") as Tag
		tag.position = Vector2(46.0 - tag.size.x / 2.0, front - slots[i].position.y - 9.0)


func point(index: int) -> Vector2:
	return slots[index].position + slots[index].middle() if index >= 0 and index < slots.size() else size / 2.0


func hop(index: int) -> void:
	slots[index].hop = 0.0
	if slots[index].lock != null:
		slots[index].lock.rattle()


func advance(delta: float) -> void:
	_t += delta
	for slot: Slot in slots:
		_tick_slot(slot, delta)


func _tick_slot(slot: Slot, delta: float) -> void:
	slot.born += delta
	slot.hop += delta
	slot.hit += delta
	var now := slot.state()
	var tag := slot.get_node("Time") as Tag
	tag.visible = now in ["busy", "queued"] and not slot.held
	slot.piece.visible = not slot.held or now == "free"
	slot.tool.visible = now == "busy" and not slot.held
	var lift := 0.0
	var squash := 0.0
	if not Motion.reduced:
		if slot.hop < 0.4:
			lift = 9.0 * absf(sin(slot.hop / 0.4 * PI * 2.0))
		if now == "ready":
			var beat := fmod(slot.born, 2.6)
			lift += absf(sin(slot.born * 3.6)) * 6.0 if beat < 1.75 else 0.0
			squash = 0.25 * sin(slot.born / 0.35 * PI) if slot.born < 0.35 else 0.0
			slot.queue_redraw()
	slot.piece.position.y = -lift
	slot.piece.scale = Vector2.ONE * (1.0 + squash)
	if now == "busy":
		slot.piece.part = slot.done_part()
		tag.dress(slot.press_time(), true)
		_work(slot)
	elif now == "queued":
		tag.dress("depois", false)


## A ferramenta trabalha na altura em que a cor está chegando.
func _work(slot: Slot) -> void:
	var kind := str(slot.tool.get_meta("kind", "hammer"))
	var px := slot.side
	var line := px * (0.92 - 0.84 * slot.done_part())
	var x := slot.size.x / 2.0
	var time := 0.0 if Motion.reduced else _t
	var phase := fposmod(time / BEAT, 1.0)
	var beat := floori(time / BEAT)
	var tool := slot.tool
	var strike := 0.5
	match kind:
		"hammer":
			var turn := lerpf(-0.32, 0.72, smoothstep(0.0, 1.0, phase / 0.55)) if phase < 0.55 else (lerpf(0.72, -0.42, pow((phase - 0.55) / 0.17, 2.4)) if phase < 0.72 else lerpf(-0.42, -0.32, (phase - 0.72) / 0.28))
			_put(tool, Vector2(x + px * 0.6, line + 34.0), Vector2(36, 63), Vector2(0.6, 0.92), turn)
			strike = 0.7
		"saw":
			var slide := sin(phase * TAU)
			_put(tool, Vector2(x + px * 0.3 + slide * 8.0, line - slide * 13.0 + 8.0), Vector2(40, 65), Vector2(0.3, 0.74), 0.1)
		"needle":
			var row := fposmod(time / BEAT, 5.0) / 5.0
			_put(tool, Vector2(x + lerpf(-0.32, 0.32, row) * px, line - absf(sin(phase * PI)) * 15.0 + 4.0), Vector2(34, 44), Vector2(0.24, 1.0), 0.08)
			strike = 0.9
		"shuttle":
			_put(tool, Vector2(x + sin(time * 3.6) * px * 0.42, line), Vector2(42, 40), Vector2(0.5, 0.5), -0.5)
		_:
			_put(tool, Vector2(x + px * 0.36 + sin(time * 6.0) * 5.0, line - 14.0 + cos(time * 6.0) * 4.0), Vector2(26, 50), Vector2(0.5, 0.5), 0.35 + sin(time * 6.0) * 0.12)
	if not Motion.reduced and phase >= strike and slot.beat != beat:
		slot.beat = beat
		slot.hit = 0.0
		struck.emit(slot.position + Vector2(x + px * 0.12, line), kind)
	var dent := clampf(1.0 - slot.hit / 0.16, 0.0, 1.0)
	slot.piece.scale = Vector2(1.0 + dent * 0.035, 1.0 - dent * 0.05)


func _put(tool: TextureRect, at: Vector2, box: Vector2, pivot: Vector2, turn: float) -> void:
	tool.size = box
	tool.pivot_offset = box * pivot
	tool.position = at - box * pivot
	tool.rotation = turn
