class_name NotebookStrip
extends Control
## A fileira de bolinhas de madeira em cima dos cartões: os lugares do mundo (com o anel de quanto já tem cor) ou os
## três grupos do Tiro. Desliza de lado, com embalo; tocar escolhe.

signal picked(id: String)

const STEP := 65.0
const SLOP := 9.0
const FADE := 26.0
const SHADE := Color8(118, 63, 34)
const WOOD := Color(0.259, 0.102, 0.024, 0.45)
const LEAF := Color8(142, 208, 74)
const TAB := "res://assets/sprites/ui/recipe_book/"

var _row := Control.new()
var _discs: Dictionary = {}  # id -> Disc
var _ids: Array[String] = []
var _x := 0.0
var _speed := 0.0
var _finger: Dictionary = {}
var _slide: Tween
var _shades: Array[TextureRect] = []


## Uma bolinha: o anel fica ATRÁS do disco, só a beirada aparece.
class Disc:
	extends Control
	var id := ""
	var share := -1.0:
		set(value):
			share = value
			queue_redraw()
	var full := false
	var chosen := false
	var off: TextureRect
	var on: TextureRect
	var icon: TextureRect
	var body: Control
	var label: Label
	var flower: Control

	func _init(content: Dictionary, ring: bool) -> void:
		id = str(content.id)
		name = "Disc_" + id
		size = Vector2(60, 68)
		pivot_offset = Vector2(30, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		body = NotebookKit.group(self, "Body", Rect2(0, 0, 60, 60))
		off = NotebookKit.pic(body, KitchenFx.art(TAB + "rb_tab.png"), Rect2(7, 7, 46, 46), "DiscOff")
		on = NotebookKit.pic(body, KitchenFx.art(TAB + "rb_tab_on.png"), Rect2(1.5, 2, 57, 56), "DiscOn")
		on.visible = false
		icon = NotebookKit.pic(body, content.icon, Rect2(11.5, 11, 37, 37), "Icon")
		label = HomeUi.text(self, str(content.name), Rect2(-6, 50, 72, 17), 13, Color8(255, 246, 226), Color8(60, 22, 4), 5, "Caption")
		share = float(content.get("share", 0.0)) if ring else -1.0

	func _draw() -> void:
		if share < 0.0 or chosen:
			return
		draw_arc(Vector2(30, 30), 23.0, 0.0, TAU, 40, WOOD, 4.5, true)
		if share > 0.0:
			var to := -PI / 2.0 + TAU * minf(share, 1.0)
			draw_arc(Vector2(30, 30), 23.0, -PI / 2.0, to, 40, LEAF, 4.5, true)
			for angle: float in [-PI / 2.0, to]:
				draw_circle(Vector2(30, 30) + Vector2.from_angle(angle) * 23.0, 2.2, LEAF, true, -1.0, true)

	func choose(yes: bool, animate: bool) -> void:
		if chosen == yes and animate:
			return
		chosen = yes
		on.visible = yes
		off.visible = not yes
		set_meta("selected", yes)
		label.add_theme_color_override("font_color", Color8(255, 224, 122) if yes else Color8(255, 246, 226))
		z_index = 1 if yes else 0
		var to := Vector2.ONE * (1.16 if yes else 1.0)
		if animate and not Motion.reduced and is_inside_tree():
			NotebookKit.ease_to(body, "scale", to, 0.3, NotebookKit.SPRING)
		else:
			body.scale = to
		queue_redraw()

	func mark(yes: bool, animate: bool) -> void:
		if yes == (flower != null):
			return
		if not yes:
			flower.queue_free()
			flower.name = "Leaving"
			flower = null
			return
		flower = Marks.pin_novelty(self, Vector2(50, 12), 24.0)
		if animate and not Motion.reduced and is_inside_tree():
			flower.pivot_offset = flower.size / 2.0
			flower.scale = Vector2.ZERO
			flower.rotation = -2.4
			NotebookKit.ease_to(flower, "scale", Vector2.ONE, 0.52, NotebookKit.BOUNCE)
			NotebookKit.ease_to(flower, "rotation", 0.0, 0.52, NotebookKit.BOUNCE)

	func grow_ring(to: float) -> void:
		if share < 0.0 or is_equal_approx(share, to):
			return
		if Motion.reduced or not is_inside_tree():
			share = to
			return
		create_tween().tween_property(self, "share", to, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _init() -> void:
	name = "NotebookStrip"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	for left: bool in [true, false]:
		_shades.append(_shade(left))
	set_process(false)


## A beirada da fileira some na madeira: bolinha nenhuma aparece cortada a faca.
func _shade(left: bool) -> TextureRect:
	var blend := GradientTexture2D.new()
	blend.gradient = Gradient.new()
	blend.gradient.set_color(0, SHADE)
	blend.gradient.set_color(1, Color(SHADE, 0.0))
	blend.fill_from = Vector2(0.0 if left else 1.0, 0.0)
	blend.fill_to = Vector2(1.0 if left else 0.0, 0.0)
	var node := NotebookKit.fill(self, blend, Rect2(), "ShadeLeft" if left else "ShadeRight")
	node.hide()
	return node


func disc(id: String) -> Disc:
	return _discs.get(id)


func ids() -> Array[String]:
	return _ids


func middle_of(id: String) -> Vector2:
	var one := disc(id)
	return _row.position + one.position + Vector2(30, 30) if one != null else size / 2.0


## `list` = [{id, name, icon, share, fresh}]. Poucas (os grupos do Tiro) ficam no meio, sem anel e sem deslizar.
func fill(list: Array[Dictionary], chosen: String, animate: bool) -> void:
	for child: Node in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	_discs.clear()
	_ids.clear()
	var few := list.size() <= 4
	for i in list.size():
		var one := Disc.new(list[i], not few)
		_row.add_child(one)
		one.position = Vector2((size.x - (list.size() - 1) * 90.0) / 2.0 - 30.0 + i * 90.0 if few else 3.0 + i * STEP, 2)
		_discs[one.id] = one
		_ids.append(one.id)
		one.choose(one.id == chosen, false)
		one.mark(bool(list[i].get("fresh", false)), false)
		if animate and not Motion.reduced and is_inside_tree() and i < 7:
			one.scale = Vector2.ONE * 0.01
			var tween := one.create_tween()
			tween.tween_interval(0.06 + i * 0.045)
			tween.tween_method(func(p: float) -> void: one.scale = Vector2.ONE * HomeAnim.bezier(NotebookKit.SPRING, p), 0.01, 1.0, 0.34)
	_move_to(0.0 if few else _seat_for(chosen), false)


func refresh(list: Array[Dictionary]) -> void:
	for content: Dictionary in list:
		var one := disc(str(content.id))
		if one != null:
			one.grow_ring(float(content.get("share", 0.0)))
			one.mark(bool(content.get("fresh", false)), true)


func choose(id: String) -> void:
	for one: Disc in _discs.values():
		one.choose(one.id == id, true)
	_move_to(_seat_for(id), true)


func _low() -> float:
	return minf(0.0, size.x - (3.0 + _ids.size() * STEP + 6.0)) if _ids.size() > 4 else 0.0


func _seat_for(id: String) -> float:
	return clampf(size.x / 2.0 - (3.0 + maxi(0, _ids.find(id)) * STEP + 30.0), _low(), 0.0)


func _set_x(x: float) -> void:
	_x = x
	_row.position.x = x
	for i in 2:  # só do lado em que ainda há bolinha para ver
		var more := -x if i == 0 else x - _low()
		_shades[i].visible = _ids.size() > 4 and more > 1.0
		_shades[i].modulate.a = clampf(more / 24.0, 0.0, 1.0)
		_shades[i].position = Vector2(0 if i == 0 else size.x - FADE, 0)
		_shades[i].size = Vector2(FADE, size.y)


func _move_to(x: float, animate: bool) -> void:
	if is_instance_valid(_slide):
		_slide.kill()
	_speed = 0.0
	if not animate or Motion.reduced or not is_inside_tree():
		_set_x(x)
		return
	var from := _x
	_slide = create_tween()
	_slide.tween_method(func(p: float) -> void: _set_x(lerpf(from, x, HomeAnim.bezier([0.22, 1.0, 0.3, 1.0], p))), 0.0, 1.0, 0.4)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if button.pressed:
			if is_instance_valid(_slide):
				_slide.kill()
			_speed = 0.0
			_finger = {"start": button.position, "x": _x, "last": button.position.x, "at": Time.get_ticks_msec(), "moved": false, "speed": 0.0}
		else:
			_release(button.position)
	elif motion != null and not _finger.is_empty():
		accept_event()
		if motion.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
			_release(motion.position)
			return
		var walked: float = motion.position.x - (_finger.start as Vector2).x
		if not _finger.moved and absf(walked) < SLOP:
			return
		_finger.moved = true
		var now := Time.get_ticks_msec()
		_finger.speed = lerpf(float(_finger.speed), (motion.position.x - float(_finger.last)) / maxf(1.0, now - int(_finger.at)) * 1000.0, 0.6)
		_finger.last = motion.position.x
		_finger.at = now
		var x := float(_finger.x) + walked
		_set_x(x * 0.32 if x > 0.0 else (_low() + (x - _low()) * 0.32 if x < _low() else x))


func _release(at: Vector2) -> void:
	if _finger.is_empty():
		return
	var info := _finger
	_finger = {}
	if not info.moved:
		for one: Disc in _discs.values():
			if Rect2(_row.position + one.position + Vector2(0, -4), one.size + Vector2(0, 8)).has_point(at):
				picked.emit(one.id)
				return
		return
	_speed = float(info.speed) if Time.get_ticks_msec() - int(info.at) < 120 else 0.0
	set_process(true)


func _process(delta: float) -> void:
	_speed *= pow(0.02, delta)
	var x := _x + _speed * delta
	if x > 0.0 or x < _low():
		_move_to(clampf(x, _low(), 0.0), true)
		set_process(false)
		return
	_set_x(x)
	if absf(_speed) < 12.0:
		set_process(false)
