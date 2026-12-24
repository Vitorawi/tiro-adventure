class_name LakeWindow
extends RefCounted
## As janelas da lagoa são as MESMAS do resto do jogo: `FrameCard` (moldura com folhas, placa e X) com peças `cv_*` do
## `CookV2`. Aqui só o que se repete: abrir a janela, o cartão, o texto e o quadrinho de água do almanaque.
## A `FrameCard` mede em pixels da tela: a janela nunca mora num nó com a escala da lagoa.

const SOFT := Color(150.0 / 255.0, 112.0 / 255.0, 76.0 / 255.0)
const RED := Color("b0311f")
const CARD_K := 0.42
const CARD_M := 40
const ROUND := "shader_type canvas_item; uniform vec2 sz; void fragment(){ vec2 p=abs(UV-0.5)*sz-(sz*0.5-10.0); float d=length(max(p,0.0))+min(max(p.x,p.y),0.0)-10.0; COLOR.a*=1.0-smoothstep(-0.5,0.7,d);}"

static var _round: Shader


## Janela já posta em `host`, centrada entre o HUD e a base, com corpo de `height` pixels.
static func open(host: Node, title: String, height: float, on_close: Callable, with_x := true) -> FrameCard:
	var frame := FrameCard.new(title, on_close, with_x)
	host.add_child(frame)
	frame.fit(height)
	# Janela baixa espreme muito a faixa do meio da moldura: com mipmap a madeira lateral vira um borrão.
	if height < 320.0:
		var art := frame.get_node_or_null("Art") as Control
		if art != null:
			art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	frame.position = Vector2(FrameCard.rest_x(), FrameCard.rest_y(frame.size.y))
	return frame


static func card(parent: Node, rect: Rect2, piece := "card", node_name := "") -> Control:
	return CookV2.box(parent, piece, rect, CARD_M, CARD_K, node_name)


static func txt(parent: Node, value: String, rect: Rect2, px: int, color: Color = CookV2.INK,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, lines := 1, node_name := "") -> Label:
	var label := CookV2.txt(parent, value, rect, px, color, align, 12, lines, Color(0, 0, 0, 0), 0, node_name)
	label.clip_text = lines == 1
	return label


static func pic(parent: Node, texture: Texture2D, center: Vector2, size: Vector2, node_name := "", alpha := 1.0) -> TextureRect:
	return CookV2.picture(parent, texture, center, size, node_name, alpha)


## Cartão com a água do almanaque dentro, de cantos redondos.
static func water(parent: Node, rect: Rect2, zone := "raso", node_name := "") -> Control:
	var holder := Control.new()
	if node_name != "":
		holder.name = node_name
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = rect.position
	holder.size = rect.size
	parent.add_child(holder)
	card(holder, Rect2(Vector2.ZERO, rect.size))
	var picture := TextureRect.new()
	picture.texture = LakeArt.tex("vignette_" + zone)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(6, 6)
	picture.size = rect.size - Vector2(12, 12)
	if _round == null:
		_round = Shader.new()
		_round.code = ROUND
	var material := ShaderMaterial.new()
	material.shader = _round
	material.set_shader_parameter("sz", picture.size)
	picture.material = material
	holder.add_child(picture)
	return holder
