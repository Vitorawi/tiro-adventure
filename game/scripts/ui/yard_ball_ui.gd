class_name YardBallUi
extends RefCounted
## Telas da coleção de bolinhas (docs/plans/bolinha/01_JOGO.md, seção 15): barra de nível, desafio do dia
## e "Bolinha nova!" (a escolha antes da partida é a `YardStart`). As regras ficam no `GameState`; aqui é só desenho.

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
