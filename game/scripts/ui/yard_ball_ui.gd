class_name YardBallUi
extends RefCounted
## Telas da coleção de bolinhas (docs/plans/bolinha/01_JOGO.md, seção 15): barra de nível, desafio do dia,
## cartão do quintal, janela da coleção e "Bolinha nova!". As regras ficam no `GameState`; aqui é só desenho.

const DIR := "res://assets/sprites/ui/yard/ball/"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const TROUGH := Color("e7cfa4")
const FILL := Color("58b84a")
const EDGE := Color("8a5a2c")


static func art(key: String) -> Texture2D:
	return load(DIR + key + ".png") as Texture2D


static func ball(id: String) -> Texture2D:
	return art("ball_" + id)


static func picture(texture: Texture2D, px: float, node_name: String = "") -> TextureRect:
	var rect := TextureRect.new()
	if node_name != "":
		rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(px, px)
	rect.texture_filter = SOFT
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Barrinha de madeira; `ratio` de 0 a 1 (pode ser animada).
class Bar extends Control:
	var ratio := 0.0:
		set(value):
			ratio = clampf(value, 0.0, 1.0)
			queue_redraw()

	func _init(height: float = 12.0, width: float = 60.0) -> void:
		custom_minimum_size = Vector2(width, height)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = YardBallUi.TROUGH
		box.border_color = YardBallUi.EDGE
		box.set_border_width_all(2)
		box.set_corner_radius_all(int(size.y * 0.5))
		box.anti_aliasing = true
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		if ratio <= 0.0:
			return
		var fill := StyleBoxFlat.new()
		fill.bg_color = YardBallUi.FILL
		fill.set_corner_radius_all(int(size.y * 0.5))
		draw_style_box(fill, Rect2(2, 2, maxf(size.y - 4.0, (size.x - 4.0) * ratio), size.y - 4.0))


## Desafio do dia numa linha: rótulo, ícone, n/m e o visto quando pronto. Devolve também o rótulo do n/m (meta "count").
static func challenge_line(caption: String, icon_key: String, have: int, need: int, done: bool, px: int = 14) -> HBoxContainer:
	var line := UiKit.hbox(4)
	line.name = "ChallengeLine"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(StepCardUi.wood(caption, px))
	line.add_child(picture(art(icon_key), px + 10.0, "ChallengeIcon"))
	var count := StepCardUi.wood("%d/%d" % [have, need], px, Palette.GO_INK if done else Palette.WOOD_INK)
	count.name = "ChallengeCount"
	line.add_child(count)
	line.set_meta("count", count)
	if done:
		line.add_child(picture(UiKit.ui_icon("check"), px + 4.0, "ChallengeDone"))
	return line


## Há bolinha que ainda não foi vista na coleção.
static func has_new() -> bool:
	for skin: Dictionary in GameState.ball_skins():
		if bool(skin.new):
			return true
	return false


# --- Cartão do quintal ----------------------------------------------------------------------------------------------

## Miolo do cartão da Bolinha: a bolinha escolhida, o nível com a barrinha e o desafio de hoje.
static func menu_lines(inside: VBoxContainer) -> void:
	var progress := GameState.ball_progress()
	var level := UiKit.hbox(5)
	level.alignment = BoxContainer.ALIGNMENT_CENTER
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := StepCardUi.wood("Mestre" if bool(progress.master) else "Nível %d" % int(progress.level), 14)
	text.name = "BallLevel"
	level.add_child(text)
	if not bool(progress.max):
		var bar := Bar.new(11.0, 52.0)
		bar.name = "BallLevelBar"
		bar.ratio = float(progress.xp) / 100.0
		level.add_child(bar)
	inside.add_child(level)
	var challenge := GameState.ball_challenge()
	inside.add_child(challenge_line("Hoje", str(challenge.icon), int(challenge.have), int(challenge.need), bool(challenge.done), 13))


## Botão redondo "Bolinhas" no canto do cartão (selo quando há bolinha nova).
static func skins_button(open_collection: Callable) -> Button:
	var button := Button.new()
	button.name = "BallSkins"
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "Bolinhas"
	button.custom_minimum_size = Vector2(48, 48)
	button.size = Vector2(48, 48)
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("ffd34d") if state == "pressed" else Color("ffe79a")
		box.border_color = EDGE
		box.set_border_width_all(2)
		box.set_corner_radius_all(24)
		box.shadow_color = Color(0, 0, 0, 0.2)
		box.shadow_size = 3
		box.anti_aliasing = true
		button.add_theme_stylebox_override(state, box)
	# Três bolinhas empilhadas: diz "coleção" sem texto.
	var spots := {"tennis": Vector2(6, 18), "star": Vector2(21, 19), "rainbow": Vector2(13, 6)}
	for id: String in spots:
		var small := picture(ball(id), 22.0)
		small.size = Vector2(22, 22)
		small.position = spots[id]
		button.add_child(small)
	if has_new():
		var badge := Panel.new()
		badge.name = "BallSkinsNew"
		var dot := StyleBoxFlat.new()
		dot.bg_color = Color("e8493f")
		dot.border_color = Color.WHITE
		dot.set_border_width_all(2)
		dot.set_corner_radius_all(8)
		badge.add_theme_stylebox_override("panel", dot)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.position = Vector2(34, -2)
		badge.size = Vector2(16, 16)
		button.add_child(badge)
	button.button_down.connect(func() -> void: Motion.press(button))
	button.pressed.connect(open_collection)
	return button


# --- Coleção --------------------------------------------------------------------------------------------------------

## Conteúdo da janela "Bolinhas". `back` volta ao quintal.
static func collection(back: Callable) -> Control:
	var skins := GameState.ball_skins()
	var chosen := GameState.ball_skin()
	var column := UiKit.vbox(8)
	column.name = "BallCollection"
	column.set_meta("frame_card", true)
	var big := picture(ball(chosen), 104.0, "BigBall")
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	big.pivot_offset = Vector2(52, 52)
	column.add_child(big)
	var chosen_name := StepCardUi.wood("", 19)
	chosen_name.name = "BigBallName"
	chosen_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(chosen_name)
	if not Motion.reduced:
		big.tree_entered.connect(func() -> void:
			big.create_tween().set_loops().tween_property(big, "rotation", TAU, 7.0).from(0.0))
	var grid := GridContainer.new()
	grid.name = "BallGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	var tile_width := floorf((FrameCard.inner_width() - 12.0) / 4.0)
	var fresh := false
	for skin: Dictionary in skins:
		var id := str(skin.id)
		var owned := bool(skin.owned)
		fresh = fresh or bool(skin.new)
		if id == chosen:
			chosen_name.text = str(skin.name)
		grid.add_child(_tile(skin, id == chosen, tile_width, big, chosen_name, grid))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(FrameCard.button("Voltar", "yellow", 150.0, "BallSkinsBack", back))
	column.add_child(row)
	if fresh:
		# Os selos "nova" valem nesta abertura; depois de vista não volta.
		column.tree_entered.connect(func() -> void: GameState.see_ball_skins(), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	return column


static func _tile(skin: Dictionary, chosen: bool, width: float, big: TextureRect, title: Label, grid: GridContainer) -> Button:
	var id := str(skin.id)
	var owned := bool(skin.owned)
	var button := Button.new()
	button.name = "Skin_" + id
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(width, 96)
	button.set_meta("owned", owned)
	button.set_meta("selected", chosen)
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, _tile_box(chosen, owned))
	var inside := UiKit.vbox(1)
	inside.name = "Inside"
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(inside)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
	var image := picture(ball(id), 46.0, "Ball")
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inside.add_child(image)
	if not owned:
		image.modulate = Color(0.2, 0.15, 0.12, 0.6)   # sombra da bolinha que falta
	var caption := StepCardUi.wood(str(skin.name) if owned else str(skin.how_text), 12,
			Palette.WOOD_INK if owned else Palette.WOOD_INK.lerp(Color.WHITE, 0.2))
	caption.name = "Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	caption.add_theme_constant_override("line_spacing", -2)
	inside.add_child(caption)
	if bool(skin.new):
		var badge := picture(UiKit.ui_icon("rare_star"), 18.0, "NewSkin")
		badge.size = Vector2(18, 18)
		badge.position = Vector2(width - 19.0, 1.0)
		button.add_child(badge)
	button.pressed.connect(func() -> void:
		var error := GameState.use_ball_skin(id)
		if error != "":
			Haptics.error()
			Motion.shake(button)
			Events.toast_requested.emit(error)
			return
		Haptics.tap()
		big.texture = ball(id)
		title.text = str(skin.name)
		Motion.bounce(big)
		for other: Node in grid.get_children():
			var on := other == button
			other.set_meta("selected", on)
			for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
				(other as Button).add_theme_stylebox_override(state, _tile_box(on, bool(other.get_meta("owned")))))
	return button


static func _tile_box(chosen: bool, owned: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("ffefb4") if chosen else (Color("fff6e0") if owned else Color("eadcbe"))
	box.border_color = Color("f0a818") if chosen else Color("cfae78")
	box.set_border_width_all(4 if chosen else 2)
	box.set_corner_radius_all(12)
	box.anti_aliasing = true
	return box


# --- Bolinha nova ---------------------------------------------------------------------------------------------------

## Conteúdo do cartão "Bolinha nova!": a bolinha grande girando nos raios, o nome, Usar e Depois.
static func new_ball(id: String, name_text: String, width: float, use: Callable, later: Callable) -> Control:
	var column := UiKit.vbox(10)
	column.name = "NewBall"
	column.custom_minimum_size.x = width
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(width, 170)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	column.add_child(stage)
	var rays := picture(load("res://assets/sprites/ui/fx/rays.png") as Texture2D, 190.0, "NewBallRays")
	rays.size = Vector2(190, 190)
	rays.pivot_offset = Vector2(95, 95)
	rays.position = Vector2(width * 0.5 - 95.0, -10.0)
	rays.modulate = Color(1.0, 0.85, 0.4, 0.55)
	stage.add_child(rays)
	var image := picture(ball(id), 118.0, "NewBallImage")
	image.size = Vector2(118, 118)
	image.pivot_offset = Vector2(59, 59)
	image.position = Vector2(width * 0.5 - 59.0, 26.0)
	stage.add_child(image)
	var title := StepCardUi.wood(name_text, 22)
	title.name = "NewBallName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(FrameCard.button("Usar", "green", 160.0, "NewBallUse", use))
	row.add_child(FrameCard.button("Depois", "yellow", 104.0, "NewBallLater", later))
	column.add_child(row)
	if not Motion.reduced:
		stage.tree_entered.connect(func() -> void:
			rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 14.0).from(0.0)
			var jump := image.create_tween()
			image.scale = Vector2.ONE * 0.2
			jump.tween_property(image, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			jump.parallel().tween_property(image, "rotation", TAU, 0.9).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	return column
