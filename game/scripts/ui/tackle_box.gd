extends Control
## A folha de UMA escolha (vara, isca ou ajuda), que sobe da bancadinha: cartões grandes com o que cada coisa faz; o
## trancado diz onde conseguir ("Ir"); no pé, "Quem pode aparecer" muda na hora. Um toque escolhe e fecha. Toca fora,
## fecha. Nós (testes): `BoxTitle`, `BoxClose`, `Rod_<id>`, `Bait_<id>`, `Piece_<id>`/`Piece_none` (metas `chosen`,
## `locked`), `Go_<id>`, `Ribbon_<id>`, `Who`, `Who_<id>`, `BigHint`.

const TITLE := {"rod": "Escolha a vara", "bait": "Escolha a isca", "piece": "Escolha a ajuda"}

var game: LakeGame
var kind := "bait"
var _window: FrameCard
var _body: Control
var _width := 340.0
var _changed := false
var _rise := false
var _closing := false
var _wanted := {}
var _was: Array[String] = []  ## quem aparecia antes da última escolha


func setup(p_game: LakeGame, _k: float, _height_u: float, p_kind: String) -> void:
	game = p_game
	kind = p_kind
	position = Vector2.ZERO
	size = game.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dim := FrameCard.dim(self)
	dim.name = "BoxDim"
	dim.gui_input.connect(_on_dim_input)
	_rise = not Motion.reduced and not game.manual
	_fill()


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT and not _closing:
		game.close_box(_changed)


## A janela inteira (refeita quando se escolhe, para mostrar quem passa a aparecer).
func _fill() -> void:
	if _window != null:
		remove_child(_window)
		_window.queue_free()
	_wanted = TackleKit.suggestion(LakeGame.interest)
	_width = FrameCard.inner_width()
	var ids: Array = []
	match kind:
		"rod":
			ids = Database.fishing.rods.keys()
		"bait":
			ids = Database.fishing.baits.keys().filter(func(id: String) -> bool:
				return id != "golden_worm" or GameState.inventory.count(id) > 0)
		"piece":
			ids = [""] + Database.fishing.pieces.keys()
	var row := 56.0 if kind == "piece" else 68.0
	var gap := 4.0 if kind == "piece" else 6.0
	var hint := game.wants_big() and kind != "piece"
	var top := 26.0 if hint else 0.0
	var tall := top + ids.size() * (row + gap) + 112.0
	_window = LakeWindow.open(self, str(TITLE[kind]), tall, func() -> void: game.close_box(_changed))
	_window.name = "BoxPanel"
	_window.position -= game.global_position
	(_window.get_node("CloseButton") as Control).name = "BoxClose"
	_window.find_child("RibbonTitle", true, false).name = "BoxTitle"
	_help_button()
	_body = _window.body
	if hint:
		LakeWindow.txt(_body, "Peixe grande: molinete e massa!", Rect2(0, 0, _width, 22), 15, Color("a9500a"),
				HORIZONTAL_ALIGNMENT_CENTER, 1, "BigHint")
	for i in ids.size():
		_row(str(ids[i]), Rect2(0, top + i * (row + gap), _width, row))
	_who(top + ids.size() * (row + gap))
	if _rise:
		_rise = false
		var y := _window.position.y
		_window.position.y = size.y
		_window.create_tween().tween_property(_window, "position:y", y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## "?": rever a aula da vovó na próxima linha. Mora no canto oposto ao X.
func _help_button() -> void:
	var help := BagUi.plain_button(game.replay_lesson)
	help.name = "BoxHelp"
	help.size = Vector2(44, 44)
	help.position = Vector2(20.0, 60.0 * _window.kf) - help.size * 0.5
	CookV2.contained(help, "tab", Vector2(22, 22), 34.0)
	LakeWindow.txt(help, "?", Rect2(0, 0, 44, 42), 22, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_window.add_child(help)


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
			if GameState.bait_resting(id):
				return {"locked": true, "note": "Só volta amanhã", "place": {}}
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


## Uma linha: o cartão inteiro escolhe (ou explica por que não); à direita a quantidade, "Usando", "Ir" ou o cadeado.
func _row(id: String, rect: Rect2) -> void:
	var state := _state(id)
	var chosen := _current(id)
	var locked := bool(state.locked)
	var button := BagUi.plain_button(_choose.bind(id))
	button.name = _node_name(id)
	button.position = rect.position
	button.size = rect.size
	button.set_meta("chosen", chosen)
	button.set_meta("locked", locked)
	_body.add_child(button)
	var h := rect.size.y
	LakeWindow.card(button, Rect2(Vector2.ZERO, rect.size), "card_out" if locked else ("card_on" if chosen else "card"))
	LakeWindow.pic(button, TackleKit.icon_of(kind, id), Vector2(38, h * 0.5), Vector2(48, h - 16.0), "",
			0.45 if locked or (kind == "piece" and id == "") else 1.0)
	var has_go := locked and str(state.place.get("open", "")) != ""
	var tail := ""
	if not locked:
		if kind == "bait":
			tail = "×%d" % GameState.inventory.count(id)
		elif chosen:
			tail = "Usando"
	var room := rect.size.x - 70.0 - (84.0 if has_go else (40.0 if locked else (72.0 if tail != "" else 12.0)))
	var line := str(state.note) if locked else TackleKit.text_of(kind, id)
	LakeWindow.txt(button, TackleKit.name_of(kind, id), Rect2(70, h * 0.5 - 25.0, room, 26), 18, CookV2.INK,
			HORIZONTAL_ALIGNMENT_LEFT, 1, "Name")
	var two := FrameCard.text_w(line, 13) > room
	LakeWindow.txt(button, line, Rect2(70, h * 0.5, room, 26.0 if two else 20.0), 12 if two else 13,
			LakeWindow.RED if line.begins_with("Acabou") else LakeWindow.SOFT, HORIZONTAL_ALIGNMENT_LEFT, 2 if two else 1,
			"Note" if locked else "Text")
	if tail != "":
		LakeWindow.txt(button, tail, Rect2(rect.size.x - 76.0, h * 0.5 - 13.0, 62, 26), 18 if kind == "bait" else 14,
				CookV2.INK, HORIZONTAL_ALIGNMENT_RIGHT, 1, "Extra")
	if has_go:
		var go := FrameCard.button("Ir", "yellow", 64.0, "Go_" + id, _go.bind(state.place))
		go.position = Vector2(rect.size.x - 74.0, roundf((h - 44.0) * 0.5))
		button.add_child(go)
	elif locked:
		LakeWindow.pic(button, FrameCard.lock_icon(), Vector2(rect.size.x - 24.0, h * 0.5), Vector2(24, 24), "Lock")
	if str(_wanted.get(kind, "-")) == id:
		var word := str(_wanted.label)
		var wide := FrameCard.text_w(word, 12) + 18.0
		var tag := Control.new()
		tag.name = "Ribbon_" + (id if id != "" else "none")
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.position = Vector2(rect.size.x - wide - (84.0 if has_go else 14.0), -5.0)
		tag.size = Vector2(wide, 20)
		button.add_child(tag)
		CookV2.box(tag, "pill_gold", Rect2(0, 0, wide, 20), 38, 0.25)
		LakeWindow.txt(tag, word, Rect2(0, 0, wide, 19), 12, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 1, "Text")


## Sombras de quem pode aparecer com o que está escolhido (colorido = já pegou), na água do almanaque.
func _who(y: float) -> void:
	var ids := TackleKit.who(GameState.fishing.bait, GameState.fishing.piece)
	var gone: Array[String] = []
	for id: String in _was:
		if id not in ids:
			gone.append(id)
	LakeWindow.txt(_body, "Quem pode aparecer", Rect2(0, y, _width, 24), 15, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 1,
			"WhoCaption")
	var holder := LakeWindow.water(_body, Rect2(0, y + 26.0, _width, 86), "raso", "Who")
	var all: Array[String] = ids.duplicate()
	all.append_array(gone)
	var step := minf(62.0, (_width - 16.0) / maxf(1.0, all.size()))
	var left := (_width - step * all.size()) * 0.5
	var shade := ShaderMaterial.new()
	shade.shader = load("res://assets/shaders/flat_silhouette.gdshader") as Shader
	shade.set_shader_parameter("tint", Color(0.04, 0.14, 0.27, 0.95))
	for i in all.size():
		var id: String = all[i]
		var out := id in gone
		var cx := left + (i + 0.5) * step
		var picture := LakeWindow.pic(holder, LakeArt.tex(LakeArt.fish_piece(id)), Vector2(cx, 34), Vector2(step - 4.0, 36),
				("Gone_" if out else "Who_") + id)
		if not LakeGame.seen(id):
			picture.material = shade
		if Database.fishing.fish.has(id):
			var tier := int(Database.fishing.fish[id].get("rarity", 0))
			var seal := LakeWindow.pic(holder, LakeArt.tex("rare_%d" % tier), Vector2(cx, 66), Vector2(22, 22), "Seal_" + id)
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
	game.fly(TackleKit.icon_of(kind, id), _body.global_position, kind)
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
