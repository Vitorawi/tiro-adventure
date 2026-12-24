extends Control
## A folha de UMA escolha (vara, isca ou ajuda), que sobe da bancadinha: cartões grandes com o que cada coisa faz; o
## trancado diz onde conseguir ("Ir"); no pé, "Quem pode aparecer" muda na hora. Um toque escolhe e fecha. Toca fora,
## fecha. Nós (testes): `BoxTitle`, `BoxClose`, `Rod_<id>`, `Bait_<id>`, `Piece_<id>`/`Piece_none` (metas `chosen`,
## `locked`), `Go_<id>`, `Ribbon_<id>`, `Who`, `Who_<id>`, `BigHint`.

const WOOD := Color("9a6430")
const WOOD_EDGE := Color("5a3414")
const PAPER := Color("fff3d6")
const SLOT := Color("f9e9c2")
const GOLD := Color("ffe27a")
const GOLD_EDGE := Color("c2780a")
const INK := Color("4a2408")
const SOFT := Color("7a5126")
const RED := Color("b0311f")
const TITLE := {"rod": "Escolha a vara", "bait": "Escolha a isca", "piece": "Escolha a ajuda"}
const WIDTH := 344.0
const CARD_W := 152.0

var game: LakeGame
var kind := "bait"
var _height := 780.0
var _panel: PanelContainer
var _column: VBoxContainer
var _changed := false
var _rise := false
var _closing := false
var _wanted := {}
var _was: Array[String] = []  ## quem aparecia antes da última escolha


func setup(p_game: LakeGame, k: float, height_u: float, p_kind: String) -> void:
	game = p_game
	kind = p_kind
	_height = height_u
	scale = Vector2.ONE * k
	size = Vector2(360.0, height_u)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dim := ColorRect.new()
	dim.name = "BoxDim"
	dim.color = Color(0.02, 0.08, 0.16, 0.5)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.name = "BoxPanel"
	_panel.add_theme_stylebox_override("panel", _style(PAPER, WOOD, 22, 6, 16.0, 12.0))
	add_child(_panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 7)
	_panel.add_child(_column)
	_rise = not Motion.reduced and not game.manual
	_panel.resized.connect(_place)
	_fill()


## A altura só se sabe depois de montar: a folha encosta embaixo, sem entrar na barrinha do iPhone.
func _place() -> void:
	_panel.size = Vector2(WIDTH, _panel.get_combined_minimum_size().y)
	var y := maxf(8.0, _height - _panel.size.y - 26.0)
	_panel.position.x = 8.0
	if _rise:
		_rise = false
		_panel.position.y = _height
		_panel.create_tween().tween_property(_panel, "position:y", y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_panel.position.y = y


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT and not _closing:
		game.close_box(_changed)


func _style(fill: Color, edge: Color, radius: int, border: int, pad_x: float, pad_y: float) -> StyleBoxFlat:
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


func _label(parent: Control, text: String, px: int, rect: Rect2, color := INK, node_name := "", lines := 1) -> Label:
	var label := StepCardUi.wood(text, px, color)
	if node_name != "":
		label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if lines > 1:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = lines
		label.add_theme_constant_override("line_spacing", -3)
	else:
		var font := load(HomeUi.FONT) as Font
		while px > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > rect.size.x:
			px -= 1
		label.add_theme_font_size_override("font_size", px)
		label.clip_text = true
	label.position = rect.position
	label.size = rect.size
	parent.add_child(label)
	return label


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


func _back(parent: Control, rect: Rect2, style: StyleBoxFlat) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
	panel.position = rect.position
	panel.size = rect.size
	parent.add_child(panel)
	return panel


func _fill() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_wanted = TackleKit.suggestion(LakeGame.interest)
	var head := Control.new()
	head.custom_minimum_size = Vector2(312, 44)
	_column.add_child(head)
	_label(head, str(TITLE[kind]), 23, Rect2(46, 4, 220, 36), INK, "BoxTitle")
	var close := BagUi.plain_button(func() -> void: game.close_box(_changed))
	close.name = "BoxClose"
	close.position = Vector2(268, 0)
	close.size = Vector2(44, 44)
	_picture(close, LakeArt.tex("btn_close"), Rect2(3, 3, 38, 38))
	head.add_child(close)
	# "?": rever a aula da vovó na próxima linha.
	var help := BagUi.plain_button(game.replay_lesson)
	help.name = "BoxHelp"
	help.position = Vector2(0, 0)
	help.size = Vector2(44, 44)
	_back(help, Rect2(4, 4, 36, 36), _style(Color("ffe27a"), GOLD_EDGE, 18, 2, 0, 0))
	_label(help, "?", 24, Rect2(0, 2, 44, 40), INK)
	head.add_child(help)
	if game.wants_big() and kind != "piece":
		var hint := _label(_row(20.0), "Peixe grande: molinete e massa!", 15, Rect2(0, 0, 312, 20), Color("a9500a"), "BigHint")
		hint.custom_minimum_size = hint.size
	match kind:
		"rod":
			_grid(Database.fishing.rods.keys())
		"bait":
			_grid(Database.fishing.baits.keys().filter(func(id: String) -> bool:
				return id != "golden_worm" or GameState.inventory.count(id) > 0))
		"piece":
			_list([""] + Database.fishing.pieces.keys())
	_who()
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_place.call_deferred()


func _row(height: float) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(312, height)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(row)
	return row


## {locked, note, place}: se não dá para usar, o porquê e aonde ir.
func _state(id: String) -> Dictionary:
	match kind:
		"rod":
			if not GameState.fishing.has_rod(id):
				var place := TackleKit.where("rod", id)
				return {"locked": true, "note": str(place.text), "place": place}
		"bait":
			var count := GameState.inventory.count(id)
			if not GameState.bait_allowed(GameState.current_rod(), id):
				var rod := TackleKit.rod_for(id)
				return {"locked": true, "note": str(TackleKit.ROD_NEEDS.get(rod, "Outra vara")),
						"place": {} if GameState.fishing.has_rod(rod) else TackleKit.where("rod", rod)}
			if count <= 0:
				var place := TackleKit.where("bait", id)
				return {"locked": true, "note": "Acabou! " + str(place.text), "place": place}
		"piece":
			if id != "" and not GameState.has_piece(id):
				var place := TackleKit.where("piece", id)
				return {"locked": true, "note": str(place.text), "place": place}
	return {"locked": false, "note": "", "place": {}}


func _current(id: String) -> bool:
	match kind:
		"rod":
			return id == GameState.current_rod()
		"bait":
			return id == GameState.fishing.bait
	return id == GameState.fishing.piece


func _node_name(id: String) -> String:
	var prefix: String = {"rod": "Rod_", "bait": "Bait_", "piece": "Piece_"}[kind]
	return prefix + (id if id != "" else "none")


## Base de um cartão: o botão inteiro escolhe (ou explica por que não).
func _card(id: String, rect_size: Vector2) -> Array:
	var state := _state(id)
	var chosen := _current(id)
	var locked := bool(state.locked)
	var button := BagUi.plain_button(_choose.bind(id))
	button.name = _node_name(id)
	button.custom_minimum_size = rect_size
	button.size = rect_size
	button.set_meta("chosen", chosen)
	button.set_meta("locked", locked)
	var fill := GOLD if chosen and not locked else (Color("e7dcc4") if locked else SLOT)
	var edge := GOLD_EDGE if chosen else (Color("b9a67f") if locked else Color("cfae78"))
	_back(button, Rect2(Vector2.ZERO, rect_size), _style(fill, edge, 14, 4 if chosen else 2, 0, 0))
	return [button, state, chosen]


func _go_button(parent: Control, id: String, place: Dictionary, rect: Rect2) -> void:
	if str(place.get("open", "")) == "":
		return
	var go := BagUi.plain_button(_go.bind(place))
	go.name = "Go_" + id
	go.position = rect.position
	go.size = rect.size
	_back(go, Rect2(Vector2(0, 2), rect.size - Vector2(0, 4)), _style(Color("ffb22e"), Color("9a5a08"), 12, 2, 0, 0))
	_label(go, "Ir", 17, Rect2(Vector2.ZERO, rect.size), INK)
	parent.add_child(go)


func _lock(parent: Control, at: Vector2) -> void:
	var lock := _picture(parent, load("res://assets/sprites/ui/home/farm_lock.png") as Texture2D, Rect2(at, Vector2(24, 24)))
	lock.name = "Lock"


func _ribbon(parent: Control, id: String, rect: Rect2) -> void:
	if str(_wanted.get(kind, "-")) != id:
		return
	var tag := _back(parent, rect, _style(Color("e8502f"), Color("8a2410"), 9, 2, 0, 0))
	tag.name = "Ribbon_" + (id if id != "" else "none")
	_label(tag, str(_wanted.label), 13, Rect2(4, 0, rect.size.x - 8.0, rect.size.y), Color("fff6dc"), "Text")


## Varas e iscas: cartões grandes em duas colunas.
func _grid(ids: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", int(312.0 - CARD_W * 2.0))
	grid.add_theme_constant_override("v_separation", 8)
	_column.add_child(grid)
	for id: String in ids:
		var parts := _card(id, Vector2(CARD_W, 134))
		var button: Button = parts[0]
		var state: Dictionary = parts[1]
		var locked := bool(state.locked)
		grid.add_child(button)
		_picture(button, TackleKit.icon_of(kind, id), Rect2(38, 12, 80, 48), Color(1, 1, 1, 0.35 if locked else 1.0))
		_label(button, TackleKit.name_of(kind, id), 17, Rect2(6, 62, CARD_W - 12, 22), INK, "Name")
		if locked:
			var has_go := str(state.place.get("open", "")) != ""
			_label(button, str(state.note), 13, Rect2(6, 84, CARD_W - 12 if not has_go else CARD_W - 58, 46),
					RED if str(state.note).begins_with("Acabou") else SOFT, "Note", 3)
			_go_button(button, id, state.place, Rect2(CARD_W - 50, 86, 44, 44))
			_lock(button, Vector2(8, 8))
		else:
			_label(button, TackleKit.text_of(kind, id), 13, Rect2(6, 83, CARD_W - 12, 20), SOFT, "Text")
			var bottom := "Usando" if bool(parts[2]) else ""
			if kind == "bait":
				bottom = "×%d%s" % [GameState.inventory.count(id), "  ·  Usando" if bool(parts[2]) else ""]
			_label(button, bottom, 14, Rect2(6, 106, CARD_W - 12, 22), Color("8a5200"), "Extra")
		_ribbon(button, id, Rect2(10, -6, CARD_W - 20, 20))


## Ajuda: uma linha inteira para cada uma.
func _list(ids: Array) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	_column.add_child(list)
	for id: String in ids:
		var parts := _card(id, Vector2(312, 52))
		var button: Button = parts[0]
		var state: Dictionary = parts[1]
		var locked := bool(state.locked)
		list.add_child(button)
		_picture(button, TackleKit.icon_of("piece", id), Rect2(8, 6, 46, 40), Color(1, 1, 1, 0.35 if locked or id == "" else 1.0))
		var has_go := locked and str(state.place.get("open", "")) != ""
		var room := 312.0 - 62.0 - (58.0 if has_go else 8.0)
		var title := _label(button, TackleKit.name_of("piece", id), 16, Rect2(62, 5, room, 20), INK, "Name")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var line := str(state.note) if locked else TackleKit.text_of("piece", id)
		var text := _label(button, line, 13, Rect2(62, 27, room, 20), SOFT, "Text")
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if has_go:
			_go_button(button, id, state.place, Rect2(262, 4, 44, 44))
		elif locked:
			_lock(button, Vector2(280, 14))
		elif bool(parts[2]):
			var using := _label(button, "Usando", 14, Rect2(238, 5, 66, 20), Color("8a5200"), "Extra")
			using.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_ribbon(button, id, Rect2(150, -5, 156, 18))


## Sombras de quem pode aparecer com o que está escolhido (colorido = já pegou).
func _who() -> void:
	var ids := TackleKit.who(GameState.fishing.bait, GameState.fishing.piece)
	var gone: Array[String] = []
	for id: String in _was:
		if id not in ids:
			gone.append(id)
	var caption := _label(_row(18.0), "Quem pode aparecer", 14, Rect2(0, 0, 312, 18), INK)
	caption.name = "WhoCaption"
	var holder := _row(48.0)
	holder.name = "Who"
	_back(holder, Rect2(0, 0, 312, 48), _style(Color("2b7fa8"), Color("1b5574"), 12, 2, 0, 0))
	var all: Array[String] = ids.duplicate()
	all.append_array(gone)
	var step := minf(60.0, 304.0 / maxf(1.0, all.size()))
	var left := 156.0 - step * all.size() * 0.5
	var shade := ShaderMaterial.new()
	shade.shader = load("res://assets/shaders/flat_silhouette.gdshader") as Shader
	shade.set_shader_parameter("tint", Color(0.04, 0.14, 0.27, 0.95))
	for i in all.size():
		var id: String = all[i]
		var out := id in gone
		var picture := _picture(holder, LakeArt.tex(LakeArt.fish_piece(id)), Rect2(left + i * step + 1.0, 5, step - 2.0, 38))
		picture.name = ("Gone_" if out else "Who_") + id
		if not LakeGame.seen(id):
			picture.material = shade
		if Database.fishing.fish.has(id):
			var tier := int(Database.fishing.fish[id].get("rarity", 0))
			var seal := _picture(holder, LakeArt.tex("rare_%d" % tier), Rect2(left + i * step + step - 21.0, 27, 20, 20))
			seal.name = "Seal_" + id
			seal.visible = not out
		if out:
			picture.create_tween().tween_property(picture, "modulate:a", 0.0, 0.4)
		elif not _was.is_empty() and id not in _was:
			picture.modulate.a = 0.0
			picture.create_tween().tween_property(picture, "modulate:a", 1.0, 0.3)
	_was = []


func _go(place: Dictionary) -> void:
	var from := game
	from.leave()
	TackleKit.go(place)


func _choose(id: String) -> void:
	if _closing:
		return
	var state := _state(id)
	if bool(state.locked):
		Haptics.error()
		Events.toast_requested.emit(str(state.note))
		return
	if _current(id):
		game.close_box(_changed)
		return
	var before := TackleKit.who(GameState.fishing.bait, GameState.fishing.piece)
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
	# A vara nova pode não usar a isca escolhida: a primeira com estoque entra.
	game._ensure_bait()
	game.fly(TackleKit.icon_of(kind, id), _column.global_position, kind)
	if game.manual or Motion.reduced:
		game.close_box(true)
		return
	# Meio segundo para ver o que mudou em "Quem pode aparecer".
	_closing = true
	_was = before
	_fill()
	get_tree().create_timer(0.55).timeout.connect(func() -> void:
		if is_instance_valid(game) and game.box == self:
			game.close_box(true))
