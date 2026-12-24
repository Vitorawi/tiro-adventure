extends Control
## Caixa de pesca: bandeja que sobe com três fileiras curtas de ícones (varas, iscas, peças), o escolhido em dourado, e
## embaixo as sombras de quem pode aparecer. Toca fora, fecha. Sem isca, diz "Sem minhoca" e leva aonde conseguir.
## Nós (testes): `BoxClose`, `Rod_<id>`, `Bait_<id>`, `Piece_<id>` / `Piece_none`, `BoxGet`, `BoxOk`, `BoxTitle`.

const FONT_PX := 14
const WOOD := Color("9a6430")
const WOOD_EDGE := Color("5a3414")
const PAPER := Color("fff3d6")
const SLOT := Color("f6e3b8")
const GOLD := Color("ffd34d")
const GOLD_EDGE := Color("c2780a")
const SLOT_PX := 62.0
const EMPTY_BAIT := {"bait_worm": "Sem minhoca", "bait_dough": "Sem massa de milho", "bait_lure": "Sem isca artificial",
		"golden_worm": "Sem minhoca gorda"}

var game: LakeGame
var _height := 780.0
var _panel: PanelContainer
var _column: VBoxContainer
var _changed := false
var _rise := false


func setup(p_game: LakeGame, k: float, height_u: float) -> void:
	game = p_game
	_height = height_u
	scale = Vector2.ONE * k
	size = Vector2(360.0, height_u)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dim := ColorRect.new()
	dim.name = "BoxDim"
	dim.color = Color(0.02, 0.08, 0.16, 0.45)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.name = "BoxPanel"
	_panel.add_theme_stylebox_override("panel", _box_style(PAPER, WOOD, 22, 6, 14.0, 12.0))
	add_child(_panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 8)
	_panel.add_child(_column)
	_rise = not Motion.reduced and not game.manual
	_panel.resized.connect(_place)
	_fill()


## A altura só se sabe depois de montar: encosta a bandeja embaixo (e sobe na primeira vez).
func _place() -> void:
	_panel.size = Vector2(344.0, _panel.get_combined_minimum_size().y)
	var y := maxf(8.0, _height - _panel.size.y - 8.0)
	_panel.position.x = 8.0
	if _rise:
		_rise = false
		_panel.position.y = _height
		_panel.create_tween().tween_property(_panel, "position:y", y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_panel.position.y = y


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		game.close_box(_changed)


func _box_style(fill: Color, edge: Color, radius: int, border: int, pad_x: float, pad_y: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box


func _label(text: String, px: int, node_name := "", color := Palette.WOOD_INK) -> Label:
	var label := StepCardUi.wood(text, px, color)
	if node_name != "":
		label.name = node_name
	return label


func _empty_bait() -> bool:
	return GameState.inventory.count(GameState.fishing.bait) <= 0


func _fill() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	var head := HBoxContainer.new()
	var empty := _empty_bait()
	var title := _label(str(EMPTY_BAIT.get(GameState.fishing.bait, "Sem isca")) if empty else "Caixa de pesca", 22, "BoxTitle",
			Color("b0311f") if empty else Palette.WOOD_INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(44, 44)
	head.add_child(spacer)
	head.add_child(title)
	var close := BagUi.plain_button(func() -> void: game.close_box(_changed))
	close.name = "BoxClose"
	close.custom_minimum_size = Vector2(44, 44)
	_picture(close, LakeArt.tex("btn_close"), Rect2(2, 2, 40, 40))
	head.add_child(close)
	_column.add_child(head)
	if not empty and game.wants_big():
		var hint := _label("Peixe grande: molinete e massa!", 16, "BigHint", Color("b0611f"))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_column.add_child(hint)
	_rods_row()
	_baits_row()
	_pieces_row()
	_who_row()
	if empty:
		var get_button := FrameCard.button("Conseguir", "green", 200.0, "BoxGet", game.fetch_bait)
		get_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_column.add_child(get_button)
	else:
		var ok := FrameCard.button("Pescar", "green", 200.0, "BoxOk", func() -> void: game.close_box(_changed))
		ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_column.add_child(ok)
	_panel.custom_minimum_size = Vector2(344, 0)
	_place.call_deferred()


func _picture(parent: Control, texture: Texture2D, rect: Rect2, tint := Color.WHITE) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = rect.position
	picture.size = rect.size
	picture.modulate = tint
	parent.add_child(picture)
	return picture


func _row(caption: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var label := _label(caption, FONT_PX)
	label.custom_minimum_size = Vector2(52, 0)
	line.add_child(label)
	_column.add_child(line)
	return line


func _slot(line: HBoxContainer, node_name: String, texture: Texture2D, chosen: bool, action: Callable, badge := "", dim := false) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
	button.set_meta("chosen", chosen)
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", _box_style(GOLD if chosen else SLOT, GOLD_EDGE if chosen else Color("cfae78"), 14, 4 if chosen else 2, 0, 0))
	back.size = Vector2(SLOT_PX, SLOT_PX)
	button.add_child(back)
	_picture(button, texture, Rect2(7, 7, SLOT_PX - 14, SLOT_PX - 14), Color(1, 1, 1, 0.4 if dim else 1.0))
	if badge != "":
		var tag := Panel.new()
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_stylebox_override("panel", _box_style(PAPER, WOOD_EDGE, 9, 1, 0.0, 0.0))
		tag.position = Vector2(SLOT_PX - 32.0, SLOT_PX - 16.0)
		tag.size = Vector2(34, 18)
		button.add_child(tag)
		var text := _label(badge, 13)
		text.name = "Count"
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.position = Vector2.ZERO
		text.size = tag.size
		tag.add_child(text)
	line.add_child(button)
	return button


func _rods_row() -> void:
	var line := _row("Vara")
	for id: String in Database.fishing.rods:
		if not GameState.fishing.has_rod(id):
			continue
		_slot(line, "Rod_" + id, load(str(Database.fishing.rods[id].icon)) as Texture2D, id == GameState.current_rod(),
				_choose.bind("rod", id))


func _baits_row() -> void:
	var line := _row("Isca")
	var rod := GameState.current_rod()
	for id: String in Database.fishing.baits:
		if not GameState.bait_allowed(rod, id):
			continue
		var count := GameState.inventory.count(id)
		if id == "golden_worm" and count <= 0:
			continue
		var texture: Texture2D = LakeArt.tex(id) if LakeArt.has(id) else load(str(Database.items[id].icon))
		_slot(line, "Bait_" + id, texture, id == GameState.fishing.bait, _choose.bind("bait", id), "×%d" % count, count <= 0)


func _pieces_row() -> void:
	if GameState.fishing.pieces.is_empty():
		return
	var line := _row("Peça")
	line.name = "Pieces"
	_slot(line, "Piece_none", LakeArt.tex("hook"), GameState.fishing.piece == "", _choose.bind("piece", ""))
	var count := 0
	var flow: HBoxContainer = line
	for id: String in GameState.fishing.pieces:
		if not LakeArt.has("piece_" + id):
			continue
		count += 1
		if count == 4:
			flow = _row("")
		_slot(flow, "Piece_" + id, LakeArt.tex("piece_" + id), id == GameState.fishing.piece, _choose.bind("piece", id))
	var chosen := GameState.fishing.piece
	if chosen != "":
		var note := _label(str(Database.fishing.pieces[chosen].text), 13)
		note.name = "PieceText"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.custom_minimum_size = Vector2(300, 0)
		_column.add_child(note)


## Sombras de quem pode aparecer com essa isca (colorido = ele já pegou).
func _who_row() -> void:
	var cfg := LakeFishing.data()
	var bait := GameState.fishing.bait
	var ids: Array[String] = []
	if bait == "golden_worm":
		ids.append("fish_golden")
	else:
		var band := str(cfg.bait_band.get(bait, "raso"))
		var hour := GameState.lake_hour()
		for id: String in Database.fishing.fish:
			var def: Dictionary = Database.fishing.fish[id]
			if str(def.get("zone", "")) != band or bool(def.get("secret", false)):
				continue
			var when := str(def.get("hour", "any"))
			if (when == "night" and hour != "night" and GameState.fishing.piece != "glow") or (when == "morning" and hour != "morning"):
				continue
			ids.append(id)
	var label := _label("Quem aparece", FONT_PX)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(label)
	var panel := PanelContainer.new()
	panel.name = "Who"
	panel.add_theme_stylebox_override("panel", _box_style(Color("2b7fa8"), Color("1b5574"), 12, 2, 6.0, 6.0))
	_column.add_child(panel)
	var flow := GridContainer.new()
	flow.columns = mini(5, maxi(1, ids.size()))
	flow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 2)
	panel.add_child(flow)
	var shader := load("res://assets/shaders/flat_silhouette.gdshader") as Shader
	var shade := ShaderMaterial.new()
	shade.shader = shader
	shade.set_shader_parameter("tint", Color(0.04, 0.14, 0.27, 0.95))
	for id: String in ids:
		var holder := Control.new()
		holder.name = "Who_" + id
		holder.custom_minimum_size = Vector2(58, 38)
		flow.add_child(holder)
		var picture := _picture(holder, LakeArt.tex(LakeArt.fish_piece(id)), Rect2(0, 0, 58, 38))
		if GameState.fish_known(id) < 2:
			picture.material = shade


func _choose(kind: String, id: String) -> void:
	var error := ""
	match kind:
		"rod":
			error = GameState.choose_rod(id)
		"bait":
			error = GameState.choose_bait(id)
		"piece":
			error = GameState.choose_piece(id)
	if error != "":
		Events.toast_requested.emit(error)
		return
	Haptics.tap()
	_changed = true
	# A vara nova pode não usar a isca escolhida.
	if not GameState.bait_allowed(GameState.current_rod(), GameState.fishing.bait):
		GameState.choose_bait(str(Database.fishing.rods[GameState.current_rod()].baits[0]))
	_fill.call_deferred()
	game.hud.call("refresh")
