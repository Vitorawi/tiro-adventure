class_name FarewellPage
extends Control
## O almoço da turma (página inteira do `FramePanel`, nó `FarewellPanel`): Vovó, Tiro e Laís na mesa do quintal, um prato vazio na
## frente de cada um. Tocar numa comida a faz voar para o próximo prato; com os três servidos sai a foto e o caminho para crescer.
## Regras no `GameState` (`serve_week_farewell`); aqui só se lê, se toca e se desenha.

const SHEET := 236.0
const BACK := preload("res://assets/sprites/ui/growth/back_quintal.webp")
const PLATE := preload("res://assets/sprites/ui/stage/prop_plate.png")
const FACES := {"bloblo": "res://assets/sprites/ui/stage/char_bloblo.png", "lais": "res://assets/sprites/ui/stage/char_lais.png"}
const PLACES := {"bloblo": 0.21, "tiro": 0.5, "lais": 0.79}
const MAX_TILES := 8

var _anim := HomeAnim.new()
var _bottom := 0.0
var _scene := Control.new()
var _sheet := Control.new()
var _signature := ""
var _flying := ""       # quem está esperando o prato que voa
var _clock := 0.0
var _entered := false


func _init() -> void:
	name = "FarewellPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	add_child(_anim)
	for part: Control in [_scene, _sheet]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	Events.state_changed.connect(refresh)


static func open() -> void:
	FramePanel.open({"name": "FarewellScreen", "page": FarewellPage.new()})


func _has_point(point: Vector2) -> bool:
	return point.y < _bottom


func place(area: Vector2, bottom: float) -> void:
	size = area
	_bottom = bottom
	_signature = ""
	refresh()
	if not _entered and not Motion.reduced:
		var top := _sheet.position.y
		_anim.run(&"sheet", 320, func(p: float) -> void: _sheet.position.y = top + 70.0 * (1.0 - p))
	_entered = true


## Quem ainda está sem prato, na ordem da mesa.
static func waiting() -> Array[String]:
	var list: Array[String] = []
	for role: String in Database.week_story.farewell.roles:
		if not GameState.week.farewell.has(role): list.append(role)
	return list


static func who(role: String) -> String:
	return {"bloblo": "a vovó", "lais": "a Laís"}.get(role, "o Tiro")


func refresh() -> void:
	if size.x <= 0.0 or is_queued_for_deletion():
		return
	var foods := {}
	for id in GameState.meal_items_owned(): foods[id] = GameState.inventory.count(id)
	var next := str([GameState.week.farewell, foods, size, _flying])
	if next == _signature:
		return
	_signature = next
	_build_scene()
	_build_sheet()


func _clear(host: Control) -> void:
	for old: Node in host.get_children():
		host.remove_child(old)
		old.queue_free()


func _build_scene() -> void:
	_clear(_scene)
	var tall := _bottom - SHEET + 14.0
	_scene.size = Vector2(size.x, tall)
	var wide := maxf(size.x, tall * 1.6)
	GrowthPage.art(_scene, BACK, Rect2((size.x - wide) / 2.0, tall - wide / 1.6, wide, wide / 1.6), "Yard").stretch_mode = TextureRect.STRETCH_SCALE
	var flags := Bunting.new()
	flags.name = "Bunting"
	flags.size = Vector2(size.x, 60.0)
	flags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(flags)
	var plaque := HomeUi.patch(_scene, Rect2(size.x / 2.0 - 100.0, 66.0, 200.0, 38.0), Color("fff6e6"), 19)
	HomeUi.text(plaque, "Almoço da turma", Rect2(0, 0, 200.0, 38.0), 21, Palette.WOOD_INK, Palette.WOOD_INK, 0, "FarewellTitle")
	var table := tall - 92.0
	for role: String in ["bloblo", "lais", "tiro"]:
		var served: bool = GameState.week.farewell.has(role) and _flying != role
		var texture: Texture2D = load(str(FACES[role])) if FACES.has(role) else load("res://assets/sprites/ui/growth/dog_%s.png" % GrowthPage.body_of(GameState.growth.phase))
		var high := minf(232.0, table - 70.0) if role != "tiro" else 176.0
		var broad := high * texture.get_width() / texture.get_height()
		var face := GrowthPage.art(_scene, texture, Rect2(size.x * float(PLACES[role]) - broad / 2.0, table - high + (34.0 if role != "tiro" else 58.0), broad, high), "Face_" + role)
		face.pivot_offset = Vector2(broad / 2.0, high)
		face.set_meta("happy", served)
	var cloth := Cloth.new()
	cloth.name = "Table"
	cloth.position = Vector2(10.0, table)
	cloth.size = Vector2(size.x - 20.0, 100.0)
	cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(cloth)
	var line := waiting()
	for role: String in PLACES:
		var seat := Control.new()
		seat.name = "Farewell_" + role
		seat.position = Vector2(size.x * float(PLACES[role]), table + 22.0)
		seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_scene.add_child(seat)
		var plate := GrowthPage.art(seat, PLATE, Rect2(-41.0, -18.0, 82.0, 40.0), "Plate")
		plate.pivot_offset = plate.size / 2.0
		var item := str(GameState.week.farewell.get(role, ""))
		if item != "" and _flying != role:
			GrowthPage.art(seat, MealUi.dish_texture(item), Rect2(-29.0, -46.0, 58.0, 58.0), "Dish")
		var turn := not line.is_empty() and line[0] == role
		seat.set_meta("turn", turn)
		var words := str(Database.week_story.farewell.roles[role])
		var span := HomeText.width_of(words, 16) + 24.0
		var tag := HomeUi.patch(seat, Rect2(-span / 2.0, 30.0, span, 25.0), Palette.HONEY if turn else Color("fff6e6"), 13)
		HomeUi.text(tag, words, Rect2(0, 0, span, 25.0), 16, Palette.WOOD_INK, Palette.WOOD_INK, 0, "SeatName")
	var close := GrowthPage.round_button(_scene, "CloseButton", "close", Vector2(size.x - 28.0, 36.0))
	close.pressed.connect(func() -> void: FramePanel.close_current())
	if line.is_empty() and _flying == "":
		_build_photo(table)


## A foto da turma aparece embaixo do nome.
func _build_photo(table: float) -> void:
	var photo := PhotoCard.make(str(Database.week_story.farewell.photo), 150)
	photo.name = "GroupPhoto"
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(photo)
	photo.position = Vector2(size.x / 2.0 - 75.0, minf(108.0, table - 160.0))
	photo.pivot_offset = Vector2(75.0, 75.0)
	photo.rotation = -0.05
	if not Motion.reduced:
		_anim.run(&"photo", 620, func(p: float) -> void:
			var shot := _scene.get_node_or_null("GroupPhoto") as Control
			if shot != null: shot.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.55, 0.8, 1.0], [0.1, 1.12, 0.96, 1.0], p)))


func _build_sheet() -> void:
	_clear(_sheet)
	_sheet.position = Vector2(0.0, _bottom - SHEET)
	_sheet.size = Vector2(size.x, SHEET)
	GrowthPage.paper(_sheet, size.y - _sheet.position.y)
	var wide := minf(size.x - 24.0, 404.0)
	var left := (size.x - wide) / 2.0
	var line := waiting()
	var foods := GameState.meal_items_owned()
	var owned := 0
	for id in foods: owned += GameState.inventory.count(id)
	var phrase := "Todo mundo comeu! Saiu a foto da turma."
	if not line.is_empty():
		phrase = "Toque num prato para servir %s." % who(line[0])
		if foods.is_empty():
			phrase = "Falta 1 prato. Vamos cozinhar?" if line.size() == 1 else "Faltam %d pratos. Vamos cozinhar?" % line.size()
	var title := HomeUi.text(_sheet, "", Rect2(left, 12.0, wide, 46.0), 20, Palette.WOOD_INK, Palette.WOOD_INK, 0, "FarewellPhrase")
	HomeText.fit(title, phrase, wide - 8.0, [21, 20, 19, 18] as Array[int], 2)
	if line.is_empty() or foods.is_empty():
		var done := line.is_empty()
		var go := GrowthPage.go_button(_sheet, Rect2(size.x / 2.0 - 125.0, 96.0, 250.0, 62.0), "Ver se já cresce" if done else "Cozinhar", true, 24)
		go.name = "FarewellGrow" if done else "FarewellCook"
		go.pressed.connect(func() -> void:
			FramePanel.close_current()
			Places.go({"growth": true} if done else {"world": "house", "place": "stove"}))
		return
	var short := owned < line.size()   # nem todos os pratos existem: deixa espaço para o Cozinhar
	var shown := foods.slice(0, 4 if short else MAX_TILES)
	var side := 68.0
	var gap := 10.0
	for i in shown.size():
		var row := i / 4
		var count := mini(4, shown.size() - row * 4)
		var from := (size.x - count * side - (count - 1) * gap) / 2.0
		_build_food(shown[i], Rect2(from + (i % 4) * (side + gap), 70.0 + row * (side + 8.0) + (28.0 if shown.size() <= 4 and not short else 0.0), side, side))
	if short:
		var missing := line.size() - owned
		var cook := GrowthPage.go_button(_sheet, Rect2(size.x / 2.0 - 125.0, 158.0, 250.0, 54.0), "Cozinhar mais %d" % missing, false, 21)
		cook.name = "FarewellCook"
		cook.pressed.connect(func() -> void:
			FramePanel.close_current()
			Places.go({"world": "house", "place": "stove"}))


func _build_food(id: String, rect: Rect2) -> void:
	var tile := GrowthPage.plain_tile(rect.size, false, false)
	tile.name = "Serve_" + id
	tile.position = rect.position
	_sheet.add_child(tile)
	GrowthPage.art(tile, MealUi.dish_texture(id), Rect2(8.0, 4.0, rect.size.x - 16.0, rect.size.y - 16.0), "Dish")
	var amount := HomeUi.text(tile, "×%d" % GameState.inventory.count(id), Rect2(rect.size.x - 38.0, rect.size.y - 25.0, 32.0, 20.0), 16, Palette.WOOD_INK, GrowthPage.TILE, 5, "Quantity")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tile.pressed.connect(_serve.bind(id, tile))


func _serve(id: String, tile: Control) -> void:
	var line := waiting()
	if _flying != "" or line.is_empty():
		return
	var role := line[0]
	var from := tile.get_global_rect().get_center() - global_position
	if not Motion.reduced: _flying = role
	var error := GameState.serve_week_farewell(role, id)
	if error != "":
		_flying = ""
		Motion.shake(tile)
		Events.toast_requested.emit(error)
		return
	Haptics.tap()
	if Motion.reduced:
		return
	var to := (_scene.get_node("Farewell_" + role) as Control).position + Vector2(0.0, -17.0)
	var dish := GrowthPage.art(self, MealUi.dish_texture(id), Rect2(from - Vector2(29.0, 29.0), Vector2(58.0, 58.0)), "FlyingDish")
	dish.pivot_offset = dish.size / 2.0
	var fly := func(p: float) -> void:
		dish.position = from.lerp(to, p) - Vector2(29.0, 29.0 + sin(p * PI) * 60.0)
		dish.scale = Vector2.ONE * (1.0 + sin(p * PI) * 0.25)
	var land := func() -> void:
		dish.queue_free()
		_flying = ""
		refresh()
		_cheer(role)
	_anim.run(&"fly", 480, fly, HomeAnim.EASE_IN_OUT, 0, land)


## Quem recebeu o prato dá um pulinho.
func _cheer(role: String) -> void:
	Haptics.success()
	var face := _scene.get_node_or_null("Face_" + role) as Control
	if face == null:
		return
	var rest := face.position.y
	_anim.run(&"cheer", 620, func(p: float) -> void:
		var who_jumps := _scene.get_node_or_null("Face_" + role) as Control
		if who_jumps != null: who_jumps.position.y = rest - absf(sin(p * TAU)) * 13.0 * (1.0 - p * 0.5))


func _process(delta: float) -> void:
	_clock += delta
	if Motion.reduced:
		return
	(_scene.get_node("Bunting") as Bunting).clock = _clock
	(_scene.get_node("Bunting") as Bunting).queue_redraw()
	for role: String in PLACES:
		var face := _scene.get_node_or_null("Face_" + role) as Control
		if face != null:
			face.scale = Vector2(1.0, 1.0 + sin(_clock * 2.1 + float(PLACES[role]) * 6.0) * 0.012)
			face.rotation = sin(_clock * 1.3 + float(PLACES[role]) * 9.0) * 0.012
		var seat := _scene.get_node_or_null("Farewell_" + role) as Control
		if seat != null and bool(seat.get_meta("turn")):
			(seat.get_node("Plate") as Control).scale = Vector2.ONE * (1.06 + sin(_clock * 4.4) * 0.06)


## A mesa: tampo de toalha xadrez com a beirada caindo em bicos arredondados.
class Cloth extends Control:
	func _draw() -> void:
		var top := StyleBoxFlat.new()
		top.bg_color = Color("fffaf0")
		top.set_corner_radius_all(20)
		top.border_color = Color("d9b98a")
		top.set_border_width_all(2)
		top.shadow_color = Color(0.24, 0.16, 0.12, 0.25)
		top.shadow_size = 6
		draw_style_box(top, Rect2(0, 0, size.x, size.y + 20.0))
		var step := size.x / 16.0
		var red := Color(0.86, 0.36, 0.28, 0.20)
		for i in 8:
			draw_rect(Rect2(step * (i * 2 + 0.5), 2.0, step, size.y), red)
		for i in 3:
			draw_rect(Rect2(2.0, 10.0 + i * step * 2.0, size.x - 4.0, step), red)


## Bandeirinhas no alto do quintal, balançando.
class Bunting extends Control:
	const COLORS := [Color("f2a93b"), Color("7fb83f"), Color("e8705a"), Color("5fb0d8")]
	var clock := 0.0

	func _rope(p: float) -> Vector2:
		return Vector2(size.x * p, 6.0 + sin(p * PI) * 26.0 + sin(clock * 1.4 + p * 5.0) * 1.5)

	func _draw() -> void:
		var rope := PackedVector2Array()
		for i in 25: rope.append(_rope(i / 24.0))
		draw_polyline(rope, Color("8a5a34"), 2.5, true)
		for i in 9:
			var at := _rope((i + 0.5) / 9.0)
			var sway := sin(clock * 2.2 + i * 1.3) * 3.0
			var flag := PackedVector2Array([at + Vector2(-13.0, 0.0), at + Vector2(13.0, 0.0), at + Vector2(sway, 27.0)])
			draw_colored_polygon(flag, COLORS[i % 4])
			flag.append(flag[0])
			draw_polyline(flag, Color("fff6e6"), 2.0, true)
