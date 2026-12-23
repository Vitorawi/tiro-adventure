class_name PlayMenuUi
extends RefCounted
## Menus ilustrados do quintal (brincadeiras) e do Caderno de truques: cartões de papel com o ícone de cada brincadeira ou
## truque (arte do Scenario, `tools/pega_aula_art.py` → `ui/yard/menu_*.png` e `ui/trick/menu_*.png`).

const YARD_DIR := "res://assets/sprites/ui/yard/"
const TRICK_DIR := "res://assets/sprites/ui/trick/"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const MODES := [
	["ball", "Bolinha", "YardBall", "Jogue e veja ele buscar"],
	["catch", "Chuva de petiscos", "YardCatch", "Empilhe e leve ao pote"],
	["run", "Corrida", "YardRun", "Desvie e junte T-I-R-O"],
	["air", "Pega no ar!", "YardAir", "Pule na hora certa"],
]


static func _icon(path: String, px: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load(path) as Texture2D
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(px, px)
	icon.texture_filter = SOFT
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


static func _label(text: String, px: int, color: Color = Palette.WOOD_INK) -> Label:
	var label := StepCardUi.wood(text, px, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Botão invisível do tamanho do cartão: o cartão inteiro é tocável e o nó mantém o nome que os testes e o tutorial usam.
static func _tap_card(node_name: String, card: Control, on_pressed: Callable, locked: bool, reason: String = "") -> Button:
	var button := Button.new()
	button.name = node_name
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("reason", reason)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.custom_minimum_size = card.get_combined_minimum_size()
	card.minimum_size_changed.connect(func() -> void: button.custom_minimum_size = card.get_combined_minimum_size())
	if locked:
		# Trancado também recebe o toque: explica o que falta (o cartão fica apagado, com cadeado).
		button.pressed.connect(func() -> void:
			Haptics.error()
			Events.toast_requested.emit(reason if reason != "" else "Continue a História"))
	else:
		button.pressed.connect(on_pressed)
		button.button_down.connect(func() -> void: Motion.press(button))
	return button


# --- Quintal --------------------------------------------------------------------------------------------------------
static func yard_menu() -> Control:
	var column := UiKit.vbox(10)
	column.name = "YardMenu"
	column.set_meta("frame_card", true)  # janela v2 de moldura reta (PurchaseCard), no lugar da folha de madeira
	var lead := _label("Do que o Tiro quer brincar?", 17)
	column.add_child(lead)
	var grid := GridContainer.new()
	grid.name = "YardMenuGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	for mode: Array in MODES:
		grid.add_child(_yard_card(mode))
	return column


static func _yard_card(mode: Array) -> Control:
	var id := str(mode[0])
	var locked := not GameState.yard_open(id)
	var card := FrameCard.card("", false, 8.0, 8.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inside := UiKit.vbox(2)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inside)
	var fetch := id == "ball" and not locked
	var rain := id == "catch" and not locked
	# A Bolinha e a Chuva mostram o escolhido na coleção.
	var icon: Control
	if rain:
		icon = YardRainUi.Basket.new(GameState.rain_skin(), true, Vector2(84, 70))
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	else:
		icon = _icon(YardBallUi.DIR + "ball_%s.png" % GameState.ball_skin(), 70.0) if fetch else _icon(YARD_DIR + "menu_%s.png" % id, 82.0)
	icon.name = "MenuIcon"
	inside.add_child(icon)
	# A Bolinha e a Chuva têm o mesmo miolo: o nome numa linha só mantém as duas alinhadas.
	inside.add_child(_label(str(mode[1]), 15 if fetch or rain else 17))
	var reason := GameState.yard_lock_text(id) if locked else ""
	var hint := _label(reason if locked else str(mode[3]), 13, Palette.WOOD_INK.lerp(Color.WHITE, 0.3))
	hint.name = "Hint"
	inside.add_child(hint)
	if fetch:
		hint.hide()   # o nível e o desafio dizem mais que a dica
		YardBallUi.menu_lines(inside)
	elif rain:
		hint.hide()
		YardRainUi.menu_lines(inside)
	var line := UiKit.hbox(4)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = 22.0
	inside.add_child(line)
	if locked:
		icon.modulate = Color(0.55, 0.52, 0.48, 0.75)
		line.add_child(UiKit.icon(FrameCard.lock_icon(), 18))
	else:
		line.add_child(UiKit.icon(load(YARD_DIR + "trophy.png") as Texture2D, 18))
		var record := StepCardUi.wood(str(GameState.yard_record(id)), 14)
		record.name = "Record_" + id
		line.add_child(record)
		var left := GameState.yard_rewards_left(id)
		if left > 0:
			line.add_child(UiKit.icon(UiKit.ui_icon("rare_star"), 18))
			var prize := StepCardUi.wood("×%d" % left, 14, Palette.GO_INK)
			prize.name = "Prize_" + id
			line.add_child(prize)
	var tap := _tap_card(str(mode[2]), card, YardPlay.start.bind(id), locked, reason)
	if fetch or rain:
		var skins := YardBallUi.skins_button(open_ball_collection) if fetch else YardRainUi.skins_button(open_rain_collection)
		tap.add_child(skins)
		skins.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
		skins.position = Vector2(-4, -4)
		tap.resized.connect(func() -> void: skins.position = Vector2(tap.size.x - 46.0, -4.0))
	return tap


static func open_ball_collection() -> void:
	Events.sheet_requested.emit("Bolinhas", YardBallUi.collection(func() -> void:
		Events.sheet_requested.emit("Quintal", yard_menu())))


static func open_rain_collection() -> void:
	Events.sheet_requested.emit("Cestinhos", YardRainUi.collection(func() -> void:
		Events.sheet_requested.emit("Quintal", yard_menu())))


# --- Caderno de truques ---------------------------------------------------------------------------------------------
## Menus de truques e do Show abrem na mesma janela v2 de moldura reta do quintal.
static func framed(content: Control) -> Control:
	content.set_meta("frame_card", true)
	return content


static func trick_icon(id: String) -> String:
	var path := TRICK_DIR + "menu_%s.png" % id
	return path if ResourceLoader.exists(path) else TRICK_DIR + "menu_sit.png"


## Cabeçalho do caderno: biscoitos na mochila e, quando abre, o cartão do Show com o palquinho.
static func trick_header(box: VBoxContainer) -> void:
	var cookies := 0
	for item: String in GameState.trick_lesson_cookies():
		cookies += GameState.inventory.count(item)
	var chip := StepCardUi.wood_chip(Database.item_icon("apple_biscuit"), "%d na mochila · 1 por aula" % cookies, "have" if cookies > 0 else "missing")
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(chip)
	if GameState.content_day() >= int(Database.progression.trick_settings.show.day) and not GameState.has_upgrade("dairy"):
		var card := FrameCard.card("ShowCard", true, 8.0, 4.0)
		var line := UiKit.hbox(8)
		card.add_child(line)
		line.add_child(_icon(TRICK_DIR + "menu_show.png", 46.0))
		var title := StepCardUi.wood("Show de truques", 16)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(title)
		var target := {"world": "farm", "place": "week_show"}
		line.add_child(FrameCard.button("Ver", "yellow", 64.0, "OpenTrickShow", Places.go.bind(target)))
		box.add_child(card)


## Uma linha por truque: ícone no disco, nome + gesto, estrelas + nível, barrinha e o Treinar ao lado.
static func trick_card(box: VBoxContainer, id: String) -> void:
	var def: Dictionary = Database.progression.tricks[id]
	var opened := GameState.content_day() >= int(def.requirements.story_day)
	var level := GameState.trick_level(id)
	var card := FrameCard.card("LessonCard_" + id, level >= 3, 8.0, 4.0)
	var line := UiKit.hbox(8)
	card.add_child(line)
	var disc := FrameCard.disc(load(trick_icon(id)) as Texture2D, 54.0, "TrickDisc_" + id, level > 0, 44.0)
	line.add_child(disc)
	if not opened:
		(disc.get_node("Icon") as CanvasItem).modulate = Color(0.55, 0.52, 0.48, 0.7)
	var text := UiKit.vbox(1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(text)
	var head := UiKit.hbox(4)
	text.add_child(head)
	head.add_child(StepCardUi.wood(str(def.name), 16))
	head.add_child(_gesture_chip(str(def.get("gesture", "up"))))
	var stars := UiKit.hbox(1)
	stars.name = "TrickStars_" + id
	text.add_child(stars)
	for i in 3:
		var star := UiKit.icon(UiKit.ui_icon("rare_star"), 14)
		star.modulate = Color.WHITE if i < level else Color(0.45, 0.4, 0.35, 0.35)
		stars.add_child(star)
	stars.add_child(StepCardUi.wood(" " + TrickUi.level_name(id), 12))
	if opened:
		var thresholds: Array = Database.growth.trick_levels.thresholds
		var need := float(thresholds[mini(level, thresholds.size() - 1)])
		text.add_child(StepCardUi.bar(float(GameState.progress.stat("trick:" + id)) / need, 6, "LessonProgress_" + id))
	var reason := GameState.trick_lesson_error(id)
	var action := FrameCard.button("Treinar", "green", 84.0, "LessonTrain_" + id, TrickUi.start_lesson.bind(id))
	if reason == "":
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(action)
	else:
		var note := ProjectUi.action_or_note(action, reason)
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		note.custom_minimum_size.x = 96.0
		note.size_flags_horizontal = Control.SIZE_SHRINK_END
		line.add_child(note)
	box.add_child(card)


## Quadradinho creme com o desenho do gesto do truque (o mesmo do trilho da aula).
static func _gesture_chip(gesture: String) -> Control:
	var chip := Control.new()
	chip.name = "Gesture"
	chip.custom_minimum_size = Vector2(24.0, 24.0)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, chip.size)
		chip.draw_style_box(UiKit.surface(Color(1.0, 0.96, 0.86), 10), rect)
		GestureTrack.draw_symbol(chip, gesture, rect.get_center(), chip.size.x * 0.32, Palette.WOOD_INK, 3.0))
	return chip
