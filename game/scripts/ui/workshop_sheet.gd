class_name WorkshopSheet
extends Control
## A ficha do projeto escolhido, no alto da oficina: o desenho, o nome e o tempo; um quadradinho por tipo de coisa, com o
## nome e "tem 3" ou "1 de 3"; e UM botão com o próximo passo. `dress(view)`:
## {id, name, icon, part, time, locked, units: [{id, icon, name, need, have}], gold, main: {text, kind, icon, run, node},
##  side: {text, run}, back: {icon, part, run}}. `kind`: "claim" (verde), "go" (laranja) ou "off" (areia).
## Nós: `DetailName`, `DetailTime`, `Ingredient_<item>` (metas `ok`, `have`), `QueueButton`, `MakeAllButton`, `BackProject`.

signal unit_pressed(id: String)

const WIDE := 184.0
const WOOD := Color("6a3214")
const INK := Color("5a2c12")
const SOFT := Color("8a4f24")
const RED := Color("c23b22")
const GREEN := Color("4c7d17")
const BTN_H := 45.0

var main_button: Button
var side_button: Button
var back_button: Button

var _paper: Panel
var _picture: SketchPic
var _name: Label
var _time := Control.new()
var _row := Control.new()
var _back_pic: SketchPic
var _anim := HomeAnim.new()
var _key := ""
var _shape := ""
var _title := ""
var _main_run := func() -> void: pass
var _side_run := func() -> void: pass
var _back_run := func() -> void: pass


func _init() -> void:
	size = Vector2(WIDE, 190)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_anim)
	_paper = HomeUi.patch(self, Rect2(Vector2.ZERO, size), Color.WHITE, 20)
	_paper.name = "Art"
	_picture = SketchPic.new(self, Rect2(12, 8, 60, 60), "DetailPicture")
	_name = HomeUi.text(self, "", Rect2(), 18, INK, INK, 0, "DetailName")
	for node: Control in [_time, _row]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(node)
	_time.name = "DetailTime"
	_row.name = "Ingredients"
	main_button = _button("QueueButton", func() -> void: _main_run.call())
	side_button = _button("MakeAllButton", func() -> void: _side_run.call())
	back_button = BagUi.plain_button(func() -> void: _back_run.call())
	back_button.name = "BackProject"
	back_button.custom_minimum_size = Vector2.ZERO
	back_button.position = Vector2(-26, -20)
	back_button.size = Vector2(52, 48)
	add_child(back_button)
	var ring := HomeUi.patch(back_button, Rect2(11, 5, 38, 38), Color.WHITE, 19)
	ring.add_theme_stylebox_override("panel", SeedBox._pill(Color("fff7e8"), 19, WOOD, 3))
	_back_pic = SketchPic.new(back_button, Rect2(18, 12, 25, 24), "Project")
	var arrow := SeedBox.pic(back_button, CookV2.tex("arrow"), Rect2(2, 16, 17, 17), "Arrow")
	arrow.flip_h = true


func _button(node_name: String, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2.ZERO
	add_child(button)
	button.button_down.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE * 0.93, 70))
	button.button_up.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE, 180, [0.3, 1.7, 0.5, 1.0]))
	button.add_child(KitchenRecipe.Plate.new())
	SeedBox.pic(button, null, Rect2(), "Icon")
	HomeUi.text(button, "", Rect2(), 18, Color.WHITE, Color("2f6a08"), 5, "Text")
	return button


## Altura que cabe entre o varal e a mesa.
func set_tall(tall: float) -> void:
	if is_equal_approx(size.y, tall):
		return
	size = Vector2(WIDE, tall)
	pivot_offset = size / 2.0
	_paper.size = size
	_key = ""


func dress(view: Dictionary, animate: bool = false) -> void:
	var main: Dictionary = view.get("main", {})
	var side: Dictionary = view.get("side", {})
	var back: Dictionary = view.get("back", {})
	_main_run = main.get("run", func() -> void: pass)
	_side_run = side.get("run", func() -> void: pass)
	_back_run = back.get("run", func() -> void: pass)
	var units: Array = view.get("units", [])
	_picture.dress(view.get("icon"), float(view.get("part", 0.0)), _title == str(view.name))
	back_button.visible = not back.is_empty()
	if back_button.visible:
		_back_pic.dress(back.icon, float(back.part), true)
	var key := str([view.get("name"), view.get("time"), view.get("gold"), main.get("text"), main.get("kind"), side.get("text"), size.y,
		units.map(func(unit: Dictionary) -> String: return "%s:%d/%d" % [unit.id, unit.have, unit.need])])
	if key == _key:
		return
	_key = key
	var changed := _title != str(view.name)
	_title = str(view.name)
	var paper := SeedBox._pill(Color("ffeaa6") if bool(view.get("gold", false)) else Color("fff7e8"), 20, WOOD, 3)
	paper.shadow_color = Color(0.27, 0.11, 0.02, 0.32)
	paper.shadow_size = 5
	paper.shadow_offset = Vector2(0, 3)
	_paper.add_theme_stylebox_override("panel", paper)
	var unit_h := clampf(size.y - 118.0, 68.0, 82.0) if not units.is_empty() else 0.0
	var row_y := size.y - BTN_H - 14.0 - unit_h
	var head := row_y - 12.0
	var side_px := clampf(head, 44.0, 70.0)
	_picture.position = Vector2(11, 7.0 + (head - side_px) / 2.0)
	_picture.size = Vector2(side_px, side_px)
	var left := 11.0 + side_px + 5.0
	var wide := WIDE - left - 8.0
	var single := HomeText.width_of(_title, 14) <= wide
	var sizes: Array[int] = [18, 17, 16, 15, 14]
	if not single:
		sizes = [15, 14, 13, 12]
	var plan := HomeText.fit(_name, _title, wide, sizes, 1 if single else 2)
	var tall := HomeText.height_of(int(plan.lines), int(plan.px))
	var time_h := 18.0 if str(view.get("time", "")) != "" else 0.0
	_name.position = Vector2(left, 7.0 + (head - tall - time_h) / 2.0)
	_name.size = Vector2(wide, tall)
	_dress_time(str(view.get("time", "")), Rect2(left, _name.position.y + tall, wide, 18))
	_dress_units(units, row_y, unit_h, animate and changed)
	main_button.visible = not main.is_empty()
	side_button.visible = not side.is_empty()
	var y := size.y - BTN_H - 7.0
	if side_button.visible:
		_dress_button(side_button, Rect2(WIDE - 63.0, y, 55, BTN_H), str(side.text), "go", null)
	if main_button.visible:
		_dress_button(main_button, Rect2(8, y, 110 if side_button.visible else WIDE - 16.0, BTN_H), str(main.text), str(main.kind), main.get("icon"))
	if animate and changed and not Motion.reduced:
		_anim.run(&"flip", 260, func(p: float) -> void:
			scale.x = absf(cos(PI * p)) if p < 1.0 else 1.0)


func _clear(node: Control) -> void:
	for old: Node in node.get_children():
		node.remove_child(old)
		old.queue_free()


func _dress_time(words: String, box: Rect2) -> void:
	_clear(_time)
	_time.position = box.position
	_time.size = box.size
	_time.visible = words != ""
	var text_w := HomeText.width_of(words, 14)
	var x := (box.size.x - text_w - 19.0) / 2.0
	SeedBox.pic(_time, SeedBox.art("clock"), Rect2(x, 1, 16, 16), "Icon")
	HomeUi.text(_time, words, Rect2(x + 19.0, 0, text_w + 2.0, 18), 14, SOFT, INK, 0, "Text")


func _dress_units(units: Array, y: float, tall: float, animate: bool) -> void:
	_clear(_row)
	_row.position = Vector2(8, y)
	_row.size = Vector2(WIDE - 16.0, tall)
	var gap := 5.0
	var wide := minf(66.0, (_row.size.x - gap * (units.size() - 1)) / maxf(1.0, units.size()))
	var x := (_row.size.x - wide * units.size() - gap * (units.size() - 1)) / 2.0
	for i in units.size():
		var unit: Dictionary = units[i]
		var ok := int(unit.have) >= int(unit.need)
		var node := BagUi.plain_button(func() -> void: unit_pressed.emit(str(unit.id)))
		node.name = "Ingredient_" + str(unit.id)
		node.custom_minimum_size = Vector2.ZERO
		node.position = Vector2(x + i * (wide + gap), 0)
		node.size = Vector2(wide, tall)
		node.pivot_offset = node.size / 2.0
		node.set_meta("ok", ok)
		node.set_meta("have", int(unit.have))
		_row.add_child(node)
		var card := HomeUi.patch(node, Rect2(0, 0, wide, tall), Color.WHITE, 12)
		card.name = "Card"
		card.add_theme_stylebox_override("panel", SeedBox._pill(Color("fffdf6") if ok else Color("fdeee6"), 12, Color("8fbf63") if ok else Color("e0a08c"), 2))
		var art := SketchPic.new(node, Rect2(wide / 2.0 - 21.0, 3, 42, tall - 39.0))
		art.dress(unit.icon, float(unit.have) / float(unit.need))
		var title := HomeUi.text(node, "", Rect2(1, tall - 36.0, wide - 2.0, 15), 12, INK, INK, 0, "Name")
		var full := str(unit.name)
		if HomeText.width_of(full, 12) > wide - 3.0:
			full = full.get_slice(" ", 0)  # "Flor do campo" vira "Flor": o desenho diz o resto
		HomeText.fit(title, full, wide - 3.0, [13, 12] as Array[int], 1)
		var words := "tem %d" % int(unit.need) if ok else "%d de %d" % [int(unit.have), int(unit.need)]
		var label := HomeUi.text(node, words, Rect2(0, tall - 21.5, wide, 16), 14, GREEN if ok else RED, INK, 0, "Text")
		HomeText.fit(label, words, wide, [14, 13, 12] as Array[int], 1)
		if ok:
			SeedBox.pic(node, CookV2.tex("check"), Rect2(wide - 13.0, -5, 18, 18), "Check")
		if animate and not Motion.reduced:
			var id := node.get_instance_id()  # o quadradinho pode ser trocado no meio da entrada
			_anim.run(id, 200, func(p: float) -> void:
				var alive := instance_from_id(id) as Control
				if alive != null:
					alive.scale = Vector2.ONE * lerpf(0.7, 1.0, p)
					alive.modulate.a = p, [0.3, 1.5, 0.5, 1.0], 120.0 + i * 50.0)


## Meio do desenho de uma coisa pedida, no espaço do pai (INF = não está na ficha).
func unit_point(id: String) -> Vector2:
	var node := _row.get_node_or_null("Ingredient_" + id) as Control
	return position + _row.position + node.position + Vector2(node.size.x / 2.0, 24.0) if node != null else Vector2.INF


func _dress_button(button: Button, box: Rect2, text: String, kind: String, icon: Texture2D) -> void:
	button.position = box.position
	button.size = box.size
	button.pivot_offset = box.size / 2.0
	button.set_meta("locked", kind == "off")
	button.set_meta("caption", text)
	(button.get_node("Plate" if button.has_node("Plate") else "Art") as KitchenRecipe.Plate).dress(
		KitchenFx.art(HomeUi.DIR + {"claim": "mission_claim", "go": "mission_go", "off": "step_go_locked"}[kind] + ".png"), box.size)
	var label := button.get_node("Text") as Label
	var pic := button.get_node("Icon") as TextureRect
	var room := box.size.x - 14.0 - (28.0 if icon != null else 0.0)
	var plan := HomeText.fit(label, text, room, [19, 18, 17, 16, 15, 14, 13] as Array[int], 1)
	label.theme = HomeUi.theme(int(plan.px), Color.WHITE, {"claim": Color("2f6a08"), "go": Color("8a3c02"), "off": Color("6b5f50")}[kind], 5)
	var wide := float(plan.width) + (28.0 if icon != null else 0.0)
	pic.visible = icon != null
	pic.texture = icon
	pic.position = Vector2((box.size.x - wide) / 2.0, box.size.y / 2.0 - 15.0)
	pic.size = Vector2(25, 25)
	label.position = Vector2(pic.position.x + 26.0 if icon != null else 0.0, 0)
	label.size = Vector2(float(plan.width) + 4.0 if icon != null else box.size.x, box.size.y - 5.0)


func shake() -> void:
	Motion.shake(main_button)


## Chegou material: a ficha dá um pulinho.
func bump() -> void:
	if not Motion.reduced:
		_anim.run(&"bump", 240, func(p: float) -> void: scale = Vector2.ONE * (1.0 + 0.03 * sin(p * PI)))
