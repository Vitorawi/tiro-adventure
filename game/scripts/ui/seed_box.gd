class_name SeedBox
extends Control
## Caixa de sementes com páginas (horta nova). Contrato em docs/plans/horta/JOGO.md; medidas, curvas e tempos são
## os do protótipo aprovado (px de tela = px lógico). Fica na casca (`room.main_host()`), por cima da barra de abas
## e por baixo do HUD. Um toque no cartão planta no canteiro da marca dourada (`SeedAim`, no mundo) e a marca pula
## para o vazio mais perto; de lado troca de página; para cima carrega a planta e semeia por onde o dedo passar.

const WIDTH := 352.0
const BOTTOM := 6.0
const CARD := Vector2(94.0, 108.0)
const GAP := 7.0
const SIDE := 17.0
const PER_PAGE := 6
const PAGE := 3.0 * (94.0 + 7.0)
const VIEW_X := 11.0
const VIEW_Y := 10.0
const VIEW_W := 330.0
const TITLE := "O que vamos plantar?"
const SLOP := 9.0
const LIFT_TOUCH := 34.0
const DIVE_PX := 60.0
const DIVE_GUARD := 0.9  # se o voo não avisar (sala saiu de vista), planta mesmo assim
const DIR := "res://assets/sprites/ui/horta/"
const AIM_DIR := "res://assets/sprites/areas/farm/horta/"
const INK := Color("5a2c12")
const CREAM := Color("fff3dc")
const TIME_INK := Color("8a4f24")
const LOCK_INK := Color("ffe9c4")

static var _current: SeedBox
static var _last_page := 0
## Canteiros com semente voando até eles (vale mesmo depois de a caixa fechar).
static var _held: Dictionary = {}

var _title: Panel
var room: RoomView
var aim := -1
var page := 0
var closing := false

var _host: Control
var _box: Control
var _view: Control
var _track: Control
var _dots: HBoxContainer
var _prev: Button
var _next: Button
var _mark: AimMark
var _cards: Dictionary = {}  # id -> Card
var _ids: Array[String] = []
var _locked_id := ""
var _want := ""
var _want_npc := ""
var _focus := ""
var _pages := 1
var _height := 162.0
var _rest_y := 0.0
var _track_x := 0.0
var _track_tween: Tween
var _slide_tween: Tween
var _signature := ""
var _planted: Dictionary = {}  # canteiros plantados com esta caixa aberta
var _last_planted := -1
var _finger: Dictionary = {}
var _ghost: Control
var _soon_id := 0
var _bar: CanvasItem
var _bar_was := false
var _main: Node


## Abre a caixa apontando `index` (ou o primeiro vazio). `focus` = planta pedida pelo "Ir". Sem canteiro vazio, null.
static func open(host_room: RoomView, index: int, focus: String = "") -> SeedBox:
	if host_room == null or not host_room.is_inside_tree():
		return null
	if is_instance_valid(_current):
		_current.close(true)
	var box := SeedBox.new()
	box.name = "SeedBox"
	box.room = host_room
	box._focus = focus
	var first := index if index >= 0 and box._is_free(index) else box._first_free()
	if first < 0:
		box.free()
		return null
	_current = box
	var perf := PerfRecorder.begin()
	box._build(first)
	PerfRecorder.end("farm.box_open", perf)
	return box


static func current() -> SeedBox:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func is_open_for(host_room: RoomView) -> bool:
	var box := current()
	return box != null and box.room == host_room


## Topo da caixa na tela (com o título e o X): o aviso fica acima disto.
func screen_top() -> float:
	return (_host.global_position.y if is_instance_valid(_host) else 0.0) + _rest_y - 24.0


# --- Montagem ------------------------------------------------------------------------

func _build(first: int) -> void:
	_host = room.main_host()
	if _host == null:
		_host = room.get_parent() as Control
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 7
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_host.add_child(self)
	position = Vector2.ZERO
	size = _host.size
	_box = Control.new()
	_box.name = "Box"
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	aim = first
	_read_content()
	_make_box()
	if _want != "":
		turn(_ids.find(_want) / PER_PAGE, false)
	else:
		turn(mini(_last_page, _pages - 1), false)
	_mark = AimMark.new()
	_mark.name = "SeedAim"
	var world: Node = room.get("_world")
	world.add_child(_mark)
	_move_mark(false)
	for index: int in room.plot_indices():
		var view := room.plot_view(index)
		if view:
			view.set_boxed(true)
	_main = _host if _host.has_method("set_row2_blocker") else null
	if _main:
		_main.call("set_row2_blocker", "seed_box", true)
		if _main.has_method("set_tabs_down"):
			_main.call("set_tabs_down", true)
	_bar = _host.find_child("WorldBar", true, false) as CanvasItem
	if _bar != null:
		_bar_was = _bar.visible
		_bar.visible = false
	room.frame_plots(_host.global_position.y + Hud.ROW2_TOP, _host.global_position.y + _rest_y - 30.0)
	_host.resized.connect(_on_resized)
	Events.state_changed.connect(_on_state_changed)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(_on_sheet_close)
	Events.world_requested.connect(_on_world)
	_open_motion()


## Culturas deste canteiro: liberadas da mais rápida à mais demorada e uma só trancada (a próxima do `crops.json`);
## e quem pediu o quê.
func _read_content() -> void:
	var found := _crops_for(GameState.is_greenhouse_plot(aim))
	var open_ids: Array[String] = found.open
	var order: Dictionary = found.order
	_locked_id = str(found.locked)
	open_ids.sort_custom(func(a: String, b: String) -> bool:
		var time_a := GameState.crop_seconds(aim, a)
		var time_b := GameState.crop_seconds(aim, b)
		return time_a < time_b if time_a != time_b else int(order[a]) < int(order[b]))
	_ids = open_ids
	if _locked_id != "":
		_ids.append(_locked_id)
	var asked := _asked(open_ids)
	_want = str(asked.get("crop", ""))
	_want_npc = str(asked.get("npc", ""))
	if _focus in open_ids:
		_want_npc = _want_npc if _want == _focus else ""
		_want = _focus
	_signature = _make_signature()


## {open: culturas liberadas, locked: a próxima ("" = nenhuma), order: lugar de cada uma no `crops.json`}.
static func _crops_for(greenhouse: bool) -> Dictionary:
	var open_ids: Array[String] = []
	var order: Dictionary = {}
	var locked := ""
	for crop_id: String in Database.crops:
		var crop: Dictionary = Database.crops[crop_id]
		var mode := str(crop.get("greenhouse", ""))
		if (greenhouse and mode == "") or (not greenhouse and mode == "only"):
			continue
		order[crop_id] = order.size()
		if GameState.content_error("crop", crop_id, crop) == "":
			open_ids.append(crop_id)
		elif locked == "":
			locked = crop_id
	return {"open": open_ids, "locked": locked, "order": order}


## Desenhos que a caixa da horta comum usa agora: as `FarmHands` carregam antes, aos poucos (abrir com tudo por
## carregar dava uma pausa de meio segundo em celular lento). A madeira, a mais pesada, é a primeira.
static func art_paths() -> PackedStringArray:
	var found := _crops_for(false)
	var ids: Array[String] = (found.open as Array[String]).duplicate()
	if str(found.locked) != "":
		ids.append(str(found.locked))
	var result := PackedStringArray([DIR + _wood_file(ids.size()) + ".png"])
	for file: String in ["card", "card_tint", "clock", "close", "card_want", "card_lock", "lock"]:
		result.append(DIR + file + ".png")
	for crop_id in ids:
		result.append(DIR + "v_%s.png" % crop_id)
	result.append(CookV2.DIR + "cv_arrow.png")
	for file: String in ["aim_ring", "aim_arrow"]:
		result.append(AIM_DIR + file + ".png")
	return result


static func _wood_file(count: int) -> String:
	return "box%d" % (3 if count > PER_PAGE else (2 if count > 3 else 1))


## A planta que um passo ativo pede (a história primeiro), entre as liberadas: {crop, npc}.
func _asked(open_ids: Array[String]) -> Dictionary:
	var quests: Array[String] = []
	var main_id := GameState.progress.current_main_quest()
	if main_id != "":
		quests.append(main_id)
	for id: String in GameState.progress.active_steps().values():
		if not id in quests:
			quests.append(id)
	for id: String in quests:
		var quest: Dictionary = Database.quests.get(id, {})
		for goal: Dictionary in quest.get("goals", []):
			if GameState.goal_value(goal) >= int(goal.get("target", 1)):
				continue
			var crop := _goal_crop(goal)
			if crop in open_ids:
				return {"crop": crop, "npc": str(quest.get("npc", ""))}
	return {}


func _goal_crop(goal: Dictionary) -> String:
	var key := str(goal.get("key", ""))
	match str(goal.get("type", "")):
		"stat":
			if key.begins_with("harvest:") or key.begins_with("plant:"):
				return key.get_slice(":", 1)
		"have", "deliver", "week_delivered":
			for source: Dictionary in Database.item_sources(key):
				if str(source.get("key", "")).begins_with("harvest:"):
					return str(source.key).get_slice(":", 1)
	var place := str(Places.goal_target(goal).get("place", ""))
	return place.trim_prefix("crop:") if place.begins_with("crop:") else ""


func _make_signature() -> String:
	var parts := PackedStringArray()
	for crop_id: String in Database.crops:
		parts.append("%s%d" % [crop_id, int(GameState.content_error("crop", crop_id, Database.crops[crop_id]) == "")])
	var list: Array[String] = []
	for crop_id: String in Database.crops:
		if GameState.content_error("crop", crop_id, Database.crops[crop_id]) == "":
			list.append(crop_id)
	var asked := _asked(list)
	return ",".join(parts) + "|" + str(asked.get("crop", "")) + str(asked.get("npc", ""))


static func art(file: String) -> Texture2D:
	return load(DIR + file + ".png") as Texture2D


static func pic(host: Control, texture: Texture2D, rect: Rect2, node_name: String = "") -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	if node_name != "":
		result.name = node_name
	host.add_child(result)
	return result


static func _pill(bg: Color, radius: int, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(width)
	style.anti_aliasing = true
	style.corner_detail = 12
	return style


## Uma caixa: fundo de madeira de 1, 2 fileiras ou com páginas, cartões, título, X, setas e bolinhas.
func _make_box() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_cards.clear()
	var count := _ids.size()
	_pages = maxi(1, ceili(float(count) / PER_PAGE))
	var two := count > 3
	_height = 318.0 if _pages > 1 else (276.0 if two else 162.0)
	_rest_y = _host.size.y - BOTTOM - _height
	_box.size = Vector2(WIDTH, _height)
	_box.position = Vector2(roundf((_host.size.x - WIDTH) / 2.0), _rest_y)
	var shadow := Panel.new()
	var shadow_style := _pill(INK, 32, INK, 0)
	shadow_style.shadow_color = Color(0.2, 0.08, 0.02, 0.4)
	shadow_style.shadow_size = 14
	shadow_style.shadow_offset = Vector2(0, -3)
	shadow.add_theme_stylebox_override("panel", shadow_style)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.position = Vector2(6, 6)
	shadow.size = Vector2(WIDTH - 12.0, _height - 12.0)
	_box.add_child(shadow)
	var wood := pic(_box, art(_wood_file(count)), Rect2(0, 0, WIDTH, _height), "Wood")
	wood.stretch_mode = TextureRect.STRETCH_SCALE
	_view = Control.new()
	_view.name = "View"
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.position = Vector2(VIEW_X, VIEW_Y)
	_view.size = Vector2(VIEW_W, 246.0 if two else _height - 24.0)
	_view.gui_input.connect(_on_view_input)
	_box.add_child(_view)
	_track = Control.new()
	_track.name = "Track"
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_track)
	var few := (3 - count) * (CARD.x + GAP) / 2.0 if count < 3 else 0.0
	for i in count:
		var card := _make_card(_ids[i])
		var j := i % PER_PAGE
		card.position = Vector2(SIDE + few + (i / PER_PAGE) * PAGE + (j % 3) * (CARD.x + GAP), 14.0 + (j / 3) * (CARD.y + GAP))
		_track.add_child(card)
		_cards[_ids[i]] = card
	_make_title()
	_prev = _make_round("PagePrev", load(CookV2.DIR + "cv_arrow.png") as Texture2D, Rect2(18, 255, 50, 48), Rect2(3, 2, 44, 44), func() -> void: turn(page - 1))
	for child: Node in _prev.get_children():
		(child as TextureRect).flip_h = true
	_next = _make_round("PageNext", load(CookV2.DIR + "cv_arrow.png") as Texture2D, Rect2(WIDTH - 68.0, 255, 50, 48), Rect2(3, 2, 44, 44), func() -> void: turn(page + 1))
	_dots = HBoxContainer.new()
	_dots.name = "Dots"
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 0)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.position = Vector2(72, 255)
	_dots.size = Vector2(WIDTH - 144.0, 48)
	_box.add_child(_dots)
	if _pages > 1:
		for i in _pages:
			var dot := Dot.new()
			dot.name = "PageDot_%d" % i
			dot.pressed.connect(turn.bind(i))
			_dots.add_child(dot)
	_make_round("CloseBox", art("close"), Rect2(WIDTH - 45.0, -21, 48, 48), Rect2(3, 3, 42, 42), func() -> void: close())
	_prev.visible = _pages > 1
	_next.visible = _pages > 1


func _make_title() -> void:
	var title := Panel.new()
	title.name = "BoxTitle"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _pill(INK, 18, CREAM, 3)
	style.shadow_color = Color(0.2, 0.08, 0.02, 0.4)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 3)
	title.add_theme_stylebox_override("panel", style)
	_box.add_child(title)
	_title = title
	var label := HomeUi.text(title, "", Rect2(0, 0, 10, 34), 18, CREAM)
	label.name = "Text"
	_write_title(TITLE)


## Na lição, o próprio título diz a frase do guia ("Toque na cenoura."): um balão ali em cima o cobria.
func guide_say(text: String) -> void:
	_write_title(text if text != "" else TITLE)


func guide_hush() -> void:
	_write_title(TITLE)


func _write_title(text: String) -> void:
	var label := _title.get_node("Text") as Label
	if label.text == text:
		return
	var font := load(HomeUi.FONT) as Font
	var px := 18
	while px > 13 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > WIDTH - 150.0:
		px -= 1
	var width := minf(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 46.0, WIDTH - 104.0)
	HomeUi.resize(label, px)
	label.text = text
	label.position = Vector2.ZERO
	label.size = Vector2(width, 34)
	_title.position = Vector2(roundf((WIDTH - width) / 2.0), -19)
	_title.size = Vector2(width, 36)


func _make_round(node_name: String, texture: Texture2D, rect: Rect2, picture: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	button.position = rect.position
	button.size = rect.size
	var shade := pic(button, texture, Rect2(picture.position + Vector2(0, 2), picture.size), "Shade")
	shade.modulate = Color(0.2, 0.08, 0.02, 0.4)
	pic(button, texture, picture, "Picture")
	button.pivot_offset = rect.size / 2.0
	button.button_down.connect(func() -> void: button.scale = Vector2.ONE * 0.9)
	button.button_up.connect(func() -> void: button.scale = Vector2.ONE)
	button.pressed.connect(action)
	_box.add_child(button)
	return button


func _make_card(crop_id: String) -> Card:
	var locked := crop_id == _locked_id
	var want := not locked and crop_id == _want
	var card := Card.new()
	card.name = "Tile_" + crop_id
	card.crop_id = crop_id
	card.locked = locked
	var inner := card.inner
	var bg := pic(inner, art("card_lock" if locked else ("card_want" if want else "card")), Rect2(-8, -8, 110, 124), "Art")
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	var icon := Database.produce_texture(crop_id)
	if icon == null:
		icon = Database.item_icon(crop_id)
	if not locked:
		var tint := pic(inner, art("card_tint"), Rect2(9, 5, 76, 66), "Tint")
		tint.stretch_mode = TextureRect.STRETCH_SCALE
		tint.modulate = Color(str(Database.farm_art.get("crops", {}).get(crop_id, {}).get("tint", "#ffe391")))
		var shade := pic(inner, icon, Rect2(17, 10, 60, 58), "Shade")
		shade.modulate = Color(0.27, 0.12, 0.02, 0.3)
	var picture := pic(inner, icon, Rect2(17, 8, 60, 58), "Picture")
	card.picture = picture
	if locked:
		picture.modulate = Color(0, 0, 0, 0.42)
		pic(inner, art("lock"), Rect2(34, 22, 26, 32), "LockIcon")
		HomeUi.text(inner, PlotTray.lock_caption(Database.crops[crop_id]), Rect2(0, 74, CARD.x, 18), 14, LOCK_INK, INK, 0, "Caption")
	else:
		HomeUi.text(inner, Database.item_name(crop_id), Rect2(0, 66, CARD.x, 18), 14, INK, INK, 0, "Caption")
		var row := HBoxContainer.new()
		row.name = "TimeRow"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 3)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position = Vector2(0, 83)
		row.size = Vector2(CARD.x, 16)
		inner.add_child(row)
		var clock := pic(row, art("clock"), Rect2(), "Clock")
		clock.custom_minimum_size = Vector2(14, 14)
		clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var time := Label.new()
		time.name = "Time"
		time.theme = HomeUi.theme(13, TIME_INK)
		time.text = TimeText.short(int(round(GameState.crop_seconds(aim, crop_id))))
		time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		time.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(time)
	if want and _want_npc != "":
		var face := Face.new()
		face.name = "Face"
		face.portrait = ProgressionUi.npc_portrait(_want_npc)
		face.position = Vector2(CARD.x - 36.0 + 4.0, -6.0)
		inner.add_child(face)
	return card


# --- Páginas -----------------------------------------------------------------------

func turn(to: int, animate: bool = true) -> void:
	page = clampi(to, 0, _pages - 1)
	_last_page = page
	_slide_track(-page * PAGE, animate)
	for button: Button in [_prev, _next]:
		if not is_instance_valid(button):
			continue
		var off := (button == _prev and page < 1) or (button == _next and page >= _pages - 1)
		button.disabled = off
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE if off else Control.MOUSE_FILTER_STOP
		var alpha := 0.0 if off else 1.0
		if Motion.reduced or not animate:
			button.modulate.a = alpha
		else:
			button.create_tween().tween_property(button, "modulate:a", alpha, 0.2)
	for i in _dots.get_child_count():
		(_dots.get_child(i) as Dot).set_current(i == page, animate)


func page_of(crop_id: String) -> int:
	return _ids.find(crop_id) / PER_PAGE if crop_id in _ids else -1


## O guia aponta um cartão: se ele está em outra página, a caixa vai até ela.
func show_crop(crop_id: String) -> void:
	var to := page_of(crop_id)
	if to >= 0 and to != page:
		turn(to)


func entry_ids() -> Array[String]:
	return _ids.duplicate()


func page_count() -> int:
	return _pages


func card(crop_id: String) -> Control:
	return _cards.get(crop_id)


func _set_track(x: float) -> void:
	_track_x = x
	_track.position.x = x


func _slide_track(x: float, animate: bool) -> void:
	if is_instance_valid(_track_tween):
		_track_tween.kill()
	if not animate or Motion.reduced or not is_inside_tree():
		_set_track(x)
		return
	var from := _track_x
	_track_tween = create_tween()
	_track_tween.tween_method(func(p: float) -> void: _set_track(lerpf(from, x, bezier(0.22, 1.0, 0.3, 1.0, p))), 0.0, 1.0, 0.36)


## cubic-bezier do CSS: y no ponto em que x vale `p`.
static func bezier(x1: float, y1: float, x2: float, y2: float, p: float) -> float:
	if p <= 0.0 or p >= 1.0:
		return clampf(p, 0.0, 1.0)
	var low := 0.0
	var high := 1.0
	var t := p
	for i in 20:
		t = (low + high) / 2.0
		var x := 3.0 * (1.0 - t) * (1.0 - t) * t * x1 + 3.0 * (1.0 - t) * t * t * x2 + t * t * t
		if x < p:
			low = t
		else:
			high = t
	return 3.0 * (1.0 - t) * (1.0 - t) * t * y1 + 3.0 * (1.0 - t) * t * t * y2 + t * t * t


# --- Abrir e fechar -----------------------------------------------------------------

func _slide_box(to_y: float, seconds: float, x1: float, y1: float, x2: float, y2: float) -> Tween:
	if is_instance_valid(_slide_tween):
		_slide_tween.kill()
	var from := _box.position.y
	_slide_tween = create_tween()
	_slide_tween.tween_method(func(p: float) -> void: _box.position.y = lerpf(from, to_y, bezier(x1, y1, x2, y2, p)), 0.0, 1.0, seconds)
	return _slide_tween


func _open_motion() -> void:
	if Motion.reduced or not is_inside_tree():
		return
	_box.position.y = _host.size.y + 44.0
	_slide_box(_rest_y, 0.46, 0.25, 1.22, 0.45, 1.0)
	for i in _ids.size():
		if i / PER_PAGE != page:
			continue
		var j := i % PER_PAGE
		(_cards[_ids[i]] as Card).enter(0.09 + (j % 3) * 0.038 + (j / 3) * 0.055)


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	_soon_id += 1
	_drop_finger()
	_last_page = page
	if _current == self:
		_current = null
	for connection: Array in [[Events.state_changed, _on_state_changed], [Events.sheet_requested, _on_sheet],
			[Events.sheet_close_requested, _on_sheet_close], [Events.world_requested, _on_world]]:
		if (connection[0] as Signal).is_connected(connection[1]):
			(connection[0] as Signal).disconnect(connection[1])
	if is_instance_valid(_host) and _host.resized.is_connected(_on_resized):
		_host.resized.disconnect(_on_resized)
	if is_instance_valid(_mark):
		_mark.dismiss(immediate or Motion.reduced)
	if _main and is_instance_valid(_main):
		_main.call("set_row2_blocker", "seed_box", false)
		if _main.has_method("set_tabs_down"):
			_main.call("set_tabs_down", false, immediate)
	_restore_bar()
	if is_instance_valid(room):
		_release_plots(immediate or Motion.reduced)
		room.unframe_plots()
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)  # o nome fica livre já para a próxima caixa
		queue_free()
		return
	name = "SeedBoxClosing"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button: Node in _box.find_children("*", "Button", true, false):
		(button as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slide_box(_host.size.y + 44.0, 0.34, 0.5, 0.0, 0.8, 0.6).tween_callback(queue_free)


## Fechou: os canteiros plantados agora pedem água, um depois do outro.
func _release_plots(now: bool) -> void:
	var views: Array[PlotView] = []
	for index: int in room.plot_indices():
		var view := room.plot_view(index)
		if view == null:
			continue
		view.set_boxed(false)
		if view.fresh:
			views.append(view)
	views.sort_custom(func(a: PlotView, b: PlotView) -> bool:
		return a.center.y < b.center.y if a.center.y != b.center.y else a.center.x < b.center.x)
	for i in views.size():
		if now or not room.is_inside_tree():
			_ask(views[i])
		else:
			room.get_tree().create_timer(0.34 + i * 0.075).timeout.connect(_ask.bind(views[i]))


## Estática: o temporizador sobrevive à caixa.
static func _ask(view: Variant) -> void:
	if is_instance_valid(view) and current() == null:
		(view as PlotView).fresh = false
		(view as PlotView).refresh()


func _restore_bar() -> void:
	if is_instance_valid(_bar) and _bar_was:
		_bar.visible = true
	_bar = null


func _exit_tree() -> void:
	if not closing:
		# A casca saiu da árvore com a caixa aberta.
		closing = true
		_restore_bar()
		if _current == self:
			_current = null
	if is_instance_valid(_mark) and not _mark.leaving:
		_mark.queue_free()


func _on_sheet(_title: String, _node: Control) -> void:
	close()


func _on_sheet_close() -> void:
	close()


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _on_resized() -> void:
	if closing:
		return
	size = _host.size
	_rest_y = _host.size.y - BOTTOM - _height
	_box.position = Vector2(roundf((_host.size.x - WIDTH) / 2.0), _rest_y)
	room.frame_plots(_host.global_position.y + Hud.ROW2_TOP, _host.global_position.y + _rest_y - 30.0)


func _on_state_changed() -> void:
	if closing:
		return
	if _finger.is_empty() and _make_signature() != _signature:
		var perf := PerfRecorder.begin()
		var kept := page
		_read_content()
		_make_box()
		turn(mini(kept, _pages - 1), false)
		PerfRecorder.end("farm.box_rebuild", perf)
	if aim >= 0 and not _is_free(aim) and not _planted.has(aim):
		aim_at(_nearest(aim, ""))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		close()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if closing:
		return
	if not is_instance_valid(room) or not room.is_visible_in_tree():
		close(true)


# --- Canteiros e marca --------------------------------------------------------------

func _is_free(index: int) -> bool:
	if _held.has(index) or GameState.plot_status(index) != "empty":
		return false
	var view := room.plot_view(index)
	return view == null or view.status() == "empty"


## O canteiro do milho é sempre o último a ser procurado.
func _search_order() -> Array[int]:
	var result: Array[int] = []
	var corn := int(Database.farm.get("corn_plot", -1))
	for index: int in room.plot_indices():
		if index != corn:
			result.append(index)
	if corn in room.plot_indices():
		result.append(corn)
	return result


func _first_free() -> int:
	for index in _search_order():
		if _is_free(index):
			return index
	return -1


## O vazio mais perto de `from` que aceita `crop_id` ("" = qualquer um); −1 se não há.
func _nearest(from: int, crop_id: String) -> int:
	var origin := room.plot_center(from)
	var corn := int(Database.farm.get("corn_plot", -1))
	var best := -1
	var best_score := INF
	for index in _search_order():
		if index == from or not _is_free(index) or (crop_id != "" and GameState.plant_error(index, crop_id) != ""):
			continue
		var delta := room.plot_center(index) - origin
		var score := Vector2(delta.x, delta.y * 1.6).length() + (100000.0 if index == corn else 0.0)
		if score < best_score:
			best_score = score
			best = index
	return best


## Muda a marca (toque num canteiro vazio ou recém-plantado; −1 = nenhum).
func aim_at(index: int) -> void:
	if closing:
		aim = index
		return
	if index >= 0 and (_is_free(index) or _planted.has(index)):
		_soon_id += 1
	var moved := index != aim
	aim = index
	if moved:
		_move_mark(true)


func _move_mark(animate: bool) -> void:
	if not is_instance_valid(_mark):
		return
	if aim < 0:
		_mark.hide_mark()
	else:
		_mark.go(room.plot_center(aim), animate and not Motion.reduced)


# --- Plantar ------------------------------------------------------------------------

## O toque no cartão: planta no canteiro marcado (ou no mais perto que aceite) e a marca anda.
func pick(crop_id: String) -> void:
	if closing or not _cards.has(crop_id):
		return
	var card_node := _cards[crop_id] as Card
	if card_node.locked:
		card_node.wiggle()
		Padlock.swing_inside(card_node)
		Haptics.error()
		TaskHelp.open("crop", crop_id)
		return
	var from := card_node.picture.get_global_rect().get_center()
	var target := -1
	var replace := false
	if aim >= 0 and _is_free(aim) and GameState.plant_error(aim, crop_id) == "":
		target = aim
	elif aim >= 0 and _planted.has(aim) and not _held.has(aim) and GameState.replant_error(aim, crop_id) == "":
		target = aim
		replace = true
	else:
		var origin := aim if aim >= 0 else (_last_planted if _last_planted >= 0 else _first_free())
		if origin >= 0:
			target = origin if _is_free(origin) and GameState.plant_error(origin, crop_id) == "" else _nearest(origin, crop_id)
	if target < 0:
		var free := _first_free()
		if free >= 0:
			card_node.wiggle()
			Haptics.error()
			Events.toast_requested.emit(GameState.plant_error(free, crop_id))
		return
	Haptics.tap()
	card_node.squash()
	_sow(target, crop_id, replace, from, true)
	aim_at(_nearest(target, ""))
	if aim < 0:
		_soon(0.76)


## Planta `crop_id` no canteiro, com a planta voando do ponto `from` (`dive`) ou só as sementes caindo.
func _sow(index: int, crop_id: String, replace: bool, from: Vector2, dive: bool) -> void:
	_held[index] = true
	_planted[index] = true
	_last_planted = index
	var view := room.plot_view(index)
	if view:
		view.hold = true
		view.fresh = true
	var guard := [false]
	var host_room := room
	var land := func() -> void:
		if guard[0]:
			return
		guard[0] = true
		_land(host_room, index, crop_id, replace)
	var hands := host_room.farm_hands()
	var fx: FarmFx = hands.fx if hands != null else null
	var texture := Database.produce_texture(crop_id)
	if Motion.reduced or fx == null or texture == null:
		land.call()
		return
	var target := func() -> Vector2:
		return host_room.world_to_screen(host_room.plot_center(index)) if is_instance_valid(host_room) else from
	if not dive:
		fx.seeds(from, target.call())
		land.call()
		return
	fx.dive(texture, from, target, DIVE_PX, land)
	if not guard[0]:
		host_room.get_tree().create_timer(DIVE_GUARD).timeout.connect(land)


## Estática: a semente cai mesmo que a caixa já tenha fechado.
static func _land(host_room: Variant, index: int, crop_id: String, replace: bool) -> void:
	_held.erase(index)
	if not is_instance_valid(host_room):
		return
	var target_room := host_room as RoomView
	var view := target_room.plot_view(index)
	if view:
		view.hold = false
		view.fresh = current() != null
	var reason := ""
	if replace and GameState.plot_status(index) != "empty":
		reason = GameState.replant(index, crop_id)
		if reason == "":
			target_room.plot_feedback(index, &"plant")
	else:
		reason = target_room.plant_plot(index, crop_id)
	if reason != "":
		Events.toast_requested.emit(reason)
	if view:
		view.refresh()


## Fecha sozinha quando não há mais vazio, um tempinho depois do último toque.
func _soon(seconds: float) -> void:
	_soon_id += 1
	var id := _soon_id
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if id == _soon_id and not closing and _first_free() < 0 and _finger.is_empty():
			close())


# --- Dedo na caixa: parado planta, de lado troca de página, para cima carrega ------------

func _on_view_input(event: InputEvent) -> void:
	if closing:
		return
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_press(button.global_position, button.device == InputEvent.DEVICE_ID_EMULATION)
		else:
			_release(button.global_position)
		_view.accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and not _finger.is_empty():
		if motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move_finger(motion.global_position)
		else:
			_release(motion.global_position)  # o "soltar" se perdeu
		_view.accept_event()


func _card_at(point: Vector2) -> String:
	if not _view.get_global_rect().has_point(point):
		return ""
	for id: String in _cards:
		if (_cards[id] as Card).get_global_rect().has_point(point):
			return id
	return ""


func _press(point: Vector2, touch: bool) -> void:
	_drop_finger()
	if is_instance_valid(_track_tween):
		_track_tween.kill()
	var id := _card_at(point)
	_finger = {"id": id, "start": point, "last": point, "mode": "", "x0": _track_x, "vel": 0.0, "time": Time.get_ticks_msec(),
		"lift": LIFT_TOUCH if touch else 0.0, "sown": 0}
	if id != "":
		(_cards[id] as Card).press(true)


func _move_finger(point: Vector2) -> void:
	var delta: Vector2 = point - (_finger.start as Vector2)
	var id := str(_finger.id)
	if str(_finger.mode) == "":
		if delta.length() < SLOP:
			return
		if id != "":
			(_cards[id] as Card).press(false)
		if id != "" and delta.y < 0.0 and -delta.y > absf(delta.x) * 0.8:
			if (_cards[id] as Card).locked:
				(_cards[id] as Card).wiggle()
				_finger.mode = "no"
			elif _first_free() < 0:
				_finger.mode = "no"
			else:
				_finger.mode = "carry"
				_soon_id += 1
				_make_ghost(id)
		else:
			_finger.mode = "page" if _pages > 1 else "no"
	match str(_finger.mode):
		"page":
			var now := Time.get_ticks_msec()
			var step: float = point.x - (_finger.last as Vector2).x
			_finger.vel = lerpf(float(_finger.vel), step / maxf(1.0, float(now - int(_finger.time))), 0.6)
			_finger.time = now
			var low := -(_pages - 1) * PAGE
			var x := float(_finger.x0) + delta.x
			if x > 0.0:
				x *= 0.32
			if x < low:
				x = low + (x - low) * 0.32
			_set_track(x)
		"carry":
			var last: Vector2 = _finger.last
			var lift := Vector2(0, float(_finger.lift))
			var steps := maxi(1, ceili(last.distance_to(point) / 10.0))
			for i in range(1, steps + 1):
				_carry(last.lerp(point, float(i) / steps) - lift)
				if _finger.is_empty():
					return
	_finger.last = point


func _release(point: Vector2) -> void:
	if _finger.is_empty():
		return
	var info := _finger
	_finger = {}
	var id := str(info.id)
	if id != "":
		(_cards[id] as Card).press(false)
	match str(info.mode):
		"":
			if id != "" and _card_at(point) == id:
				pick(id)
		"page":
			var from := roundi(-float(info.x0) / PAGE)
			var velocity := float(info.vel) if Time.get_ticks_msec() - int(info.time) < 120 else 0.0
			var to := from - int(signf(velocity)) if absf(velocity) > 0.25 else roundi(-_track_x / PAGE)
			turn(clampi(to, from - 1, from + 1))
		"carry":
			_drop_ghost(int(info.sown) == 0, id, point - Vector2(0, float(info.lift)))
			if _first_free() < 0:
				_soon(0.42)


func _drop_finger() -> void:
	if not _finger.is_empty():
		var id := str(_finger.id)
		if id != "" and _cards.has(id):
			(_cards[id] as Card).press(false)
		_finger = {}
		if page >= 0 and is_instance_valid(_track):
			_slide_track(-page * PAGE, false)
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null


func _make_ghost(crop_id: String) -> void:
	_ghost = Control.new()
	_ghost.name = "Ghost"
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghost)
	var body := Control.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.rotation = deg_to_rad(-8.0)
	_ghost.add_child(body)
	var texture := (_cards[crop_id] as Card).picture.texture
	var shade := pic(body, texture, Rect2(-27, -20, 54, 54), "Shade")
	shade.modulate = Color(0.24, 0.11, 0.02, 0.35)
	pic(body, texture, Rect2(-27, -27, 54, 54), "Picture")
	if not Motion.reduced:
		body.scale = Vector2.ONE * 0.7
		var tween := body.create_tween()
		tween.tween_property(body, "scale", Vector2.ONE * 1.2, 0.12).set_ease(Tween.EASE_OUT)
		tween.tween_property(body, "scale", Vector2.ONE, 0.08)


func _carry(point: Vector2) -> void:
	if not is_instance_valid(_ghost):
		return
	_ghost.global_position = point
	if point.y >= _box.global_position.y:
		return
	var id := str(_finger.id)
	var index := room.plot_at(room.screen_to_world(point))
	if index < 0 or not _is_free(index) or GameState.plant_error(index, id) != "":
		return
	Haptics.tap()
	_finger.sown = int(_finger.sown) + 1
	_sow(index, id, false, point, false)
	if not Motion.reduced:
		var body := _ghost.get_child(0) as Control
		var tween := body.create_tween()
		tween.tween_property(body, "scale", Vector2(1.18, 0.85), 0.06)
		tween.tween_property(body, "scale", Vector2.ONE, 0.1)
	aim_at(_nearest(index, ""))


## Solta a ficha: se não plantou nada, ela volta para o cartão.
func _drop_ghost(back: bool, crop_id: String, from: Vector2) -> void:
	var ghost := _ghost
	_ghost = null
	if not is_instance_valid(ghost):
		return
	if not back or Motion.reduced or not _cards.has(crop_id):
		ghost.queue_free()
		return
	ghost.global_position = from
	var home := (_cards[crop_id] as Card).get_global_rect().get_center() - Vector2(0, 12)
	var tween := ghost.create_tween().set_parallel()
	tween.tween_method(func(p: float) -> void: ghost.global_position = from.lerp(home, bezier(0.4, 0.05, 0.3, 1.0, p)), 0.0, 1.0, 0.2)
	tween.tween_property(ghost, "modulate:a", 0.4, 0.2)
	tween.chain().tween_callback(ghost.queue_free)


# --- Peças --------------------------------------------------------------------------

## Um cartão de semente. Quem recebe o dedo é a janela da caixa; `inner` é o que encolhe e pula.
class Card extends Control:
	var crop_id := ""
	var locked := false
	var inner: Control
	var picture: TextureRect
	var _tween: Tween

	func _init() -> void:
		size = SeedBox.CARD
		custom_minimum_size = SeedBox.CARD
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner = Control.new()
		inner.name = "In"
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.size = SeedBox.CARD
		inner.pivot_offset = SeedBox.CARD / 2.0
		add_child(inner)

	func _fresh() -> Tween:
		if is_instance_valid(_tween):
			_tween.kill()
		inner.position = Vector2.ZERO
		inner.scale = Vector2.ONE
		inner.rotation = 0.0
		modulate.a = 1.0
		_tween = create_tween()
		return _tween

	func press(down: bool) -> void:
		if Motion.reduced or not is_inside_tree():
			return
		if is_instance_valid(_tween):
			_tween.kill()
		modulate.a = 1.0  # tocado no meio da entrada ou da balançada
		inner.rotation = 0.0
		_tween = create_tween().set_parallel()
		var seconds := 0.07 if down else 0.22
		var trans := Tween.TRANS_SINE if down else Tween.TRANS_BACK
		_tween.tween_property(inner, "position:y", 3.0 if down else 0.0, seconds).set_trans(trans).set_ease(Tween.EASE_OUT)
		_tween.tween_property(inner, "scale", Vector2.ONE * (0.94 if down else 1.0), seconds).set_trans(trans).set_ease(Tween.EASE_OUT)

	## Toque: amassa e estica (260 ms).
	func squash() -> void:
		if Motion.reduced or not is_inside_tree():
			return
		var tween := _fresh()
		tween.tween_property(inner, "scale", Vector2(1.07, 0.93), 0.08)
		tween.tween_property(inner, "scale", Vector2(0.97, 1.04), 0.08)
		tween.tween_property(inner, "scale", Vector2.ONE, 0.10)

	func wiggle() -> void:
		if Motion.reduced or not is_inside_tree():
			return
		var tween := _fresh()
		tween.tween_property(inner, "position:y", -7.0, 0.14)
		tween.parallel().tween_property(inner, "rotation", deg_to_rad(-5.0), 0.14)
		tween.tween_property(inner, "rotation", deg_to_rad(5.0), 0.14)
		tween.tween_property(inner, "position:y", 0.0, 0.14)
		tween.parallel().tween_property(inner, "rotation", 0.0, 0.14)

	## Entrada ao abrir a caixa: sobe de baixo com um pulinho (330 ms).
	func enter(delay: float) -> void:
		var tween := _fresh()
		modulate.a = 0.0
		inner.position.y = 46.0
		inner.scale = Vector2.ONE * 0.7
		tween.tween_interval(delay)
		tween.tween_property(inner, "position:y", -5.0, 0.23).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(inner, "scale", Vector2.ONE * 1.04, 0.23).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(self, "modulate:a", 1.0, 0.18)
		tween.tween_property(inner, "position:y", 0.0, 0.10)
		tween.parallel().tween_property(inner, "scale", Vector2.ONE, 0.10)


## O rosto de quem pediu, redondo, no canto do cartão dourado.
class Face extends Control:
	var portrait: Texture2D

	func _init() -> void:
		size = Vector2(36, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var center := size / 2.0
		draw_circle(center, 20.0, SeedBox.CREAM, true, -1.0, true)
		draw_circle(center, 18.0, SeedBox.INK, true, -1.0, true)
		draw_circle(center, 15.5, Color("dcebad"), true, -1.0, true)
		if portrait == null:
			return
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 32:
			var unit := Vector2.from_angle(TAU * i / 32.0)
			points.append(center + unit * 15.5)
			uvs.append(Vector2(0.5, 0.5) + unit * 0.46)
		draw_colored_polygon(points, Color.WHITE, uvs, portrait)


## Uma bolinha de página: a atual vira um traço dourado comprido.
class Dot extends Button:
	var wide := 0.0  # 0 = bolinha, 1 = atual

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(27, 48)
		for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(phase, StyleBoxEmpty.new())

	func set_current(on: bool, animate: bool) -> void:
		var target := 1.0 if on else 0.0
		if not animate or Motion.reduced or not is_inside_tree():
			_set_wide(target)
		elif not is_equal_approx(wide, target):
			create_tween().tween_method(_set_wide, wide, target, 0.25)

	func _set_wide(value: float) -> void:
		wide = value
		custom_minimum_size.x = lerpf(27.0, 40.0, value)
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(lerpf(7.0, 6.0, wide), 17.0, lerpf(13.0, 28.0, wide), 13.0)
		if wide > 0.5:
			draw_style_box(SeedBox._pill(Color("5a2712"), 9, Color("5a2712"), 0), rect.grow(2.5))
			draw_style_box(SeedBox._pill(Color("fff0a8"), 7, Color("fff0a8"), 0), rect)
			draw_style_box(SeedBox._pill(Color("ffd23f"), 6, Color("ffd23f"), 0), Rect2(rect.position + Vector2(0, 2), rect.size - Vector2(0, 2)))
		else:
			draw_style_box(SeedBox._pill(Color(1.0, 0.84, 0.63, 0.45), 7, Color.TRANSPARENT, 0), Rect2(rect.position + Vector2(0, 1), rect.size))
			draw_style_box(SeedBox._pill(Color("5a2712"), 7, Color("5a2712"), 0), rect)


## A marca dourada no mapa (losango com contorno + seta), pulando de canteiro em canteiro.
class AimMark extends Node2D:
	var leaving := false
	var _ring: Sprite2D
	var _arrow: Sprite2D
	var _body: Node2D
	var _clock := 0.0
	var _on := false
	var _move: Tween
	var _fade: Tween

	func _init() -> void:
		z_index = 3
		scale = Vector2.ONE * PlotView.px
		modulate.a = 0.0
		_body = Node2D.new()
		add_child(_body)
		_ring = _sprite("aim_ring", Vector2(0, -1))
		_arrow = _sprite("aim_arrow", Vector2(0, -28))

	func _sprite(file: String, at: Vector2) -> Sprite2D:
		var sprite := Sprite2D.new()
		sprite.name = file
		sprite.texture = load(SeedBox.AIM_DIR + file + ".png") as Texture2D
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.scale = Vector2.ONE / 3.0
		sprite.position = at
		_body.add_child(sprite)
		return sprite

	func _alpha(value: float, seconds: float) -> void:
		if is_instance_valid(_fade):
			_fade.kill()
		if Motion.reduced or not is_inside_tree():
			modulate.a = value
			return
		_fade = create_tween()
		_fade.tween_property(self, "modulate:a", value, seconds)

	## Vai para o canteiro: em arco se já estava à vista, senão aparece com um pulinho.
	func go(target: Vector2, animate: bool) -> void:
		if is_instance_valid(_move):
			_move.kill()
		var from := position
		var was := _on
		_on = true
		_alpha(1.0, 0.18)
		if not animate or not is_inside_tree():
			position = target
			_body.scale = Vector2.ONE
			return
		_move = create_tween()
		if was:
			_body.scale = Vector2.ONE
			var mid := Vector2((from.x + target.x) / 2.0, minf(from.y, target.y) - 20.0 * PlotView.px)
			_move.tween_method(func(p: float) -> void:
				var t := SeedBox.bezier(0.4, 0.05, 0.3, 1.0, p)
				position = from.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(target, t * 2.0 - 1.0), 0.0, 1.0, 0.25)
		else:
			position = target
			_body.scale = Vector2.ONE * 0.5
			_move.tween_property(_body, "scale", Vector2.ONE * 1.12, 0.156).set_ease(Tween.EASE_OUT)
			_move.tween_property(_body, "scale", Vector2.ONE, 0.104)

	func hide_mark() -> void:
		_on = false
		_alpha(0.0, 0.18)

	func dismiss(now: bool) -> void:
		leaving = true
		name = "SeedAimLeaving"
		_on = false
		if now or not is_inside_tree():
			get_parent().remove_child(self)
			queue_free()
			return
		_alpha(0.0, 0.18)
		if is_instance_valid(_fade):
			_fade.tween_callback(queue_free)
		else:
			queue_free()

	func _process(delta: float) -> void:
		if Motion.reduced or not _on:
			return
		_clock += delta
		var pulse := 0.5 - 0.5 * cos(TAU * _clock / 1.05)
		_ring.scale = Vector2.ONE / 3.0 * lerpf(0.985, 1.03, pulse)
		var bob := 0.5 - 0.5 * cos(TAU * _clock / 0.82)
		_arrow.position.y = -28.0 + lerpf(-5.0, 2.0, bob)
