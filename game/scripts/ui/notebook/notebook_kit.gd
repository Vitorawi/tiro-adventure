class_name NotebookKit
extends RefCounted
## As peças soltas do Caderno do Tiro: texto que cabe, papelzinho, botão laranja, toque que afunda e os brilhos. Só desenho.

const INK := Color8(90, 44, 18)
const LIGHT := Color8(141, 90, 53)
const CREAM := Color8(255, 243, 220)
const WOOD := Color8(106, 50, 20)
const GREEN := Color8(63, 138, 44)
const RED := Color8(208, 74, 34)
const GOLD := Color8(246, 182, 44)
const SPRING: Array = [0.34, 1.56, 0.64, 1.0]
const BOUNCE: Array = [0.3, 1.7, 0.5, 1.0]
const RISE: Array = [0.25, 1.14, 0.45, 1.0]
const AWAY: Array = [0.5, 0.0, 0.8, 0.6]
const DIR := "res://assets/sprites/ui/notebook/"
const GO := "res://assets/sprites/ui/album/book/boost_go.png"

static var _soft: Dictionary = {}


## "dog:<nome>" = o cachorro (`DogArt.picture`), que troca com a fase dele.
static func art(file: String) -> Texture2D:
	if file.begins_with("dog:"):
		return KitchenFx.art(DogArt.picture(file.trim_prefix("dog:")))
	return KitchenFx.art(DIR + file)


static func group(host: Node, node_name: String, box: Rect2 = Rect2()) -> Control:
	var node := Control.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = box.position
	node.size = box.size
	node.pivot_offset = box.size / 2.0
	host.add_child(node)
	return node


static func pic(host: Node, texture: Texture2D, box: Rect2, node_name: String = "Picture") -> TextureRect:
	return InkPic.new(host, texture, box, 1.0, node_name)


## Preenche a caixa toda, sem guardar proporção (papel, madeira, brilho).
static func fill(host: Node, texture: Texture2D, box: Rect2, node_name: String) -> TextureRect:
	var node := pic(host, texture, box, node_name)
	node.stretch_mode = TextureRect.STRETCH_SCALE
	return node


static func panel(host: Node, box: Rect2, style: StyleBox, node_name: String = "Paper") -> Panel:
	var node := Panel.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", style)
	node.position = box.position
	node.size = box.size
	host.add_child(node)
	return node


static func paper(color: Color, radius: int, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	return SeedBox._pill(color, radius, border, width)


## Texto na maior letra de `sizes` que couber. `align`: -1 esquerda, 0 meio, 1 direita. `edge` = contorno.
static func text(host: Node, value: String, box: Rect2, sizes: Array[int], color: Color, node_name: String = "Text", lines: int = 1,
		align: int = 0, outline: Color = Color.TRANSPARENT, edge: int = 0) -> Label:
	var label := HomeUi.text(host, "", box, sizes[0], color, outline, edge, node_name)  # vazio: a frase inteira alargaria a caixa
	var plan := HomeText.fit(label, value, box.size.x, sizes, lines)
	label.set_meta("plan", plan)
	label.theme = HomeUi.theme(int(plan.px), color, outline, edge)  # fora da árvore o ajuste do tamanho perde a cor
	label.position = box.position
	label.size = box.size
	label.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][align + 1]
	return label


static func wide(value: String, px: int) -> float:
	return HomeText.width_of(value, px)


## Área de toque que afunda. Deixa o gesto passar para quem está embaixo (o livro vira a folha com o dedo em cima de um
## botão); quem está sendo arrastado não conta como toque.
static func tap(host: Node, node_name: String, box: Rect2, action: Callable) -> Button:
	var button := BagUi.plain_button(func() -> void: pass)
	button.name = node_name
	button.custom_minimum_size = Vector2.ZERO
	button.position = box.position
	button.size = box.size
	button.pivot_offset = box.size / 2.0
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	host.add_child(button)
	button.button_down.connect(func() -> void: ease_to(button, "scale", Vector2.ONE * 0.93, 0.07, HomeAnim.EASE_OUT))
	button.button_up.connect(func() -> void: ease_to(button, "scale", Vector2.ONE, 0.2, BOUNCE))
	if action.is_valid():
		on(button, action)
	return button


static func on(button: Button, action: Callable) -> void:
	button.pressed.connect(func() -> void:
		if not NotebookBook.dragging:
			action.call())


static func ease_to(node: CanvasItem, property: String, target: Variant, seconds: float, curve: Array) -> void:
	if not node.is_inside_tree():
		return
	var key := "tween_" + property.replace(":", "_")
	if node.has_meta(key) and is_instance_valid(node.get_meta(key)):
		(node.get_meta(key) as Tween).kill()
	if Motion.reduced:
		node.set_indexed(property, target)
		return
	var from: Variant = node.get_indexed(property)
	var tween := node.create_tween()
	node.set_meta(key, tween)
	tween.tween_method(func(p: float) -> void: node.set_indexed(property, lerp(from, target, HomeAnim.bezier(curve, p))), 0.0, 1.0, seconds)


## Amassa e volta, como tudo que se toca no jogo.
static func squash(node: Control, big: float = 1.14) -> void:
	if Motion.reduced or not node.is_inside_tree():
		return
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(big, 2.0 - big)
	ease_to(node, "scale", Vector2.ONE, 0.42, BOUNCE)


## O botão laranja: leva até lá.
static func go(host: Node, value: String, box: Rect2, action: Callable, node_name: String = "NotebookGo") -> Button:
	var button := tap(host, node_name, box, action)
	var plate := NinePatchRect.new()
	plate.name = "Plate"
	plate.texture = KitchenFx.art(GO)
	plate.patch_margin_left = 84
	plate.patch_margin_right = 84
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := box.size.y / 160.0
	plate.scale = Vector2.ONE * k
	plate.size = Vector2(box.size.x / k + 8.0, 168.0)
	plate.position = Vector2(-4.0, -3.0) * k
	button.add_child(plate)
	var tall := box.size.y > 44.0
	var sizes: Array[int] = [16, 15, 14, 13]
	if tall:
		sizes = [19, 18, 17, 16]
	text(button, value, Rect2(10, -2, box.size.x - 20, box.size.y), sizes, Color8(255, 251, 233), "Caption", 1, 0, Color8(138, 69, 8), 5)
	return button


## Luz redonda e macia (atrás do desenho da página).
static func glow(host: Node, box: Rect2, color: Color, node_name: String = "Glow") -> TextureRect:
	var node := fill(host, soft_disc(), box, node_name)
	node.modulate = color
	return node


static func soft_disc() -> Texture2D:
	if not _soft.has("disc"):
		_soft["disc"] = _radial([Color.WHITE, Color(1, 1, 1, 0.72), Color(1, 1, 1, 0)], [0.0, 0.35, 1.0])
	return _soft["disc"]


## Faixa que some para um lado: sombra da lombada, da mesa e do varal.
static func fade(name: String, stops: Array[Color], offsets: Array[float], from: Vector2, to: Vector2) -> Texture2D:
	if not _soft.has(name):
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray(stops)
		gradient.offsets = PackedFloat32Array(offsets)
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 64 if from.x != to.x else 4
		texture.height = 64 if from.y != to.y else 4
		texture.fill_from = from
		texture.fill_to = to
		_soft[name] = texture
	return _soft[name]


static func _radial(stops: Array[Color], offsets: Array[float]) -> Texture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray(stops)
	gradient.offsets = PackedFloat32Array(offsets)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 96
	texture.height = 96
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
