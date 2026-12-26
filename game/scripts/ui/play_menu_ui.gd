class_name PlayMenuUi
extends RefCounted
## Menu ilustrado do Caderno de truques: cartões de papel com o ícone de cada truque (arte do Scenario,
## `tools/pega_aula_art.py` → `ui/trick/menu_*.png`). O menu de brincar é a `PlayBox`.

const TRICK_DIR := "res://assets/sprites/ui/trick/"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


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


# --- Caderno de truques ---------------------------------------------------------------------------------------------
## Menus de truques e do Show abrem na janela v2 de moldura reta (`PurchaseCard`).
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


## O truque que leva o botão verde (um só por janela): o menos treinado dos que dá para treinar agora.
static func _next_lesson() -> String:
	var best := ""
	for id: String in Database.progression.tricks:
		if GameState.trick_is_lesson(id) and GameState.trick_lesson_error(id) == "" \
				and (best == "" or GameState.trick_level(id) < GameState.trick_level(best)):
			best = id
	return best


## Uma linha por truque: ícone no disco, nome + gesto na cor do truque, estrelas + nível, barrinha e o Treinar ao lado.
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
	head.add_child(TrickGameUi.gesture_chip(id))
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
	var action := FrameCard.button("Treinar", "green" if id == _next_lesson() else "yellow", 84.0, "LessonTrain_" + id, TrickUi.start_lesson.bind(id))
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
