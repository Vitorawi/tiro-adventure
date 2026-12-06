class_name StageScene
extends Control
## Cena ilustrada com personagem no topo da bancada/estações, da carroça do Feirante e da banca de venda (aprovada pelo Vitor,
## propostas em `tools/art/estacoes_v3/fonte/`). Camadas, de trás para a frente: fundo (`StageBack`), personagem da cintura para
## cima (`StageChar`), balcão da frente (`StageFront`, cobre a cintura), pedestal (toco ou prato, `StagePedestal`), o item
## escolhido em destaque (`StageItem`) com a plaquinha de nome e tempo/preço (`StagePlaque`) e o balão de fala (`StageBubble`).
##
## Tudo vem de `data/stage.json` (`Database.stage`): por cena, o fundo, o personagem, onde fica cada peça e as falas. Os
## desenhos vivem num espaço de 1020×450 (o tamanho da arte) e são mapeados com UMA escala uniforme (cobre o retângulo; nunca
## distorce). Nada aqui pega toque (a cena só decora). Com `Motion.reduced` não há animação: tudo aparece direto.
##
## Uso: `var cena := StageScene.make("workbench", Vector2(330, 145))`; `set_showcase(item, título, "2 min", "clock")`;
## `say(StageScene.fala("workbench", "ready", {"item": "Tábua"}))`; `celebrate("make")` ao agir.

const DIR := "res://assets/sprites/ui/stage/"
const IMG := Vector2(1020, 450)
const CHAR_H := 340.0       # altura do personagem no espaço da arte
const CHAR_DROP := 28.0     # o personagem desce um pouco por baixo do balcão
const BUBBLE_MIN_PX := 12
const PAPER := Color8(255, 246, 226)
const EDGE := Color8(120, 78, 46)
const INK := Palette.WOOD_INK
const SOFT := Color8(150, 112, 76)
const CAP_COLOR := Color(0.22, 0.13, 0.07)
const BANNER_PEDESTAL_X := 0.74
const BANNER_CHAR_X := 0.15
const BANNER_RESERVE := 24.0  # faixa de baixo onde a placa da moldura se apoia
const BANNER_BUBBLE := [0.38, 0.03]

static var _tex: Dictionary = {}
## Reações pedidas antes de uma tela se refazer (a venda, a entrega e a compra refazem o corpo): `id` da cena → {text, fx}.
static var _pending: Dictionary = {}

var scene_id := ""
var def: Dictionary = {}

var _scale := 1.0
var _off := Vector2.ZERO
var _back: TextureRect
var _char: TextureRect
var _front: TextureRect
var _glow: TextureRect
var _pedestal: TextureRect
var _item: Control
var _plaque: Control
var _bubble: Control
var _border: Panel
var _item_id := ""
var _title := ""
var _sub := ""
var _sub_icon := ""
var _texture: Texture2D
var _say := ""
var _breath: Tween
## Falso = as peças aparecem sem o pulinho de entrada (a tela se refez, mas nada mudou na escolha).
var animate := true
## Banner (telas de bancada, carroça e venda): a cena ocupa a largura toda de y = 0 (atrás do HUD) até a moldura. `top_pad` é
## a linha 1 do HUD (nada importante fica ali) e `bottom_reserve` a faixa onde a placa da moldura se apoia.
var banner := false
var top_pad := 0.0
var bottom_reserve := 0.0
var _cap: ColorRect
var _shade_top: TextureRect
var _shade_bottom: TextureRect


# --- Dados ------------------------------------------------------------------------------------

static func tex(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(DIR + file + ".png") as Texture2D
	return _tex[file]


## Cena da estação (`stage.json → stations`); "" se a estação não tem cena (o fogão).
static func scene_for_station(station_id: String) -> String:
	return str(Database.stage.get("stations", {}).get(station_id, ""))


## Cena de uma tela (`stage.json → screens`): "cart", "sell_farm", "sell_village".
static func scene_for_screen(screen_id: String) -> String:
	return str(Database.stage.get("screens", {}).get(screen_id, ""))


## Fala `key` da cena `id` com os marcadores {item}, {price}, {missing}... trocados; sem a chave, a fala "idle".
static func fala(id: String, key: String, vars: Dictionary = {}) -> String:
	var lines: Dictionary = Database.stage.get("scenes", {}).get(id, {}).get("lines", {})
	var text := str(lines.get(key, lines.get("idle", "")))
	for name: String in vars:
		text = text.replace("{%s}" % name, str(vars[name]))
	return text


## Altura da cena para uma largura `width` (a proporção da arte × `factor`: telas apertadas usam uma cena mais baixa).
static func height_for(width: float, factor: float = 0.8) -> float:
	return clampf(width / (IMG.x / IMG.y) * factor, 96.0, 150.0)


## Guarda uma fala + animação (`fx` "make", "coins" ou "buy") para a PRÓXIMA cena `id` que for montada: chame antes da ação que
## refaz a tela. A cena nova diz a fala e toca a animação assim que entra na árvore.
static func queue_reaction(id: String, text: String, fx: String) -> void:
	_pending[id] = {"text": text, "fx": fx}


static func make(id: String, new_size: Vector2, animate_in: bool = true, as_banner: bool = false) -> StageScene:
	var scene := StageScene.new()
	scene.animate = animate_in
	scene.scene_id = id
	scene.def = Database.stage.get("scenes", {}).get(id, {})
	scene.name = "StageScene"
	scene.custom_minimum_size = new_size
	scene.size = new_size
	scene.banner = as_banner
	if as_banner:
		scene.top_pad = Hud.ROW2_TOP
		scene.bottom_reserve = BANNER_RESERVE
	scene.mouse_filter = Control.MOUSE_FILTER_STOP if as_banner else Control.MOUSE_FILTER_IGNORE  # o banner é da tela: o toque não vaza
	scene.clip_contents = true
	scene._build()
	if _pending.has(id):
		var reaction: Dictionary = _pending[id]
		_pending.erase(id)
		scene.animate = true
		scene._react.call_deferred(str(reaction.text), str(reaction.fx))
	return scene


# --- Montagem ---------------------------------------------------------------------------------

func _build() -> void:
	var file := str(def.get("scene", ""))
	_back = _layer("StageBack", tex("scene_" + file))
	_char = _layer("StageChar", tex(str(def.get("char", ""))))
	_front = _layer("StageFront", tex("scene_%s_front" % file) if bool(def.get("front", true)) else null)
	_glow = _layer("StageGlow", _glow_texture())
	_glow.visible = false
	_pedestal = _layer("StagePedestal", tex("prop_stump" if str(def.get("pedestal", "stump")) == "stump" else "prop_plate"))
	if banner:
		_cap = ColorRect.new()
		_cap.name = "StageCap"
		_cap.color = CAP_COLOR
		_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cap)
		move_child(_cap, 0)
		_shade_top = _shade("StageShadeTop", _gradient(Color(CAP_COLOR, 0.95), Color(CAP_COLOR, 0.0)))
		move_child(_shade_top, 2)
		_shade_bottom = _shade("StageShadeBottom", _gradient(Color(0, 0, 0, 0.0), Color(0.12, 0.06, 0.02, 0.45)))
	_border = Panel.new()
	_border.name = "StageBorder"
	_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = CookV2.CREAM_BG
	style.set_border_width_all(4)
	style.set_corner_radius_all(14)
	_border.add_theme_stylebox_override("panel", style)
	add_child(_border)
	resized.connect(_layout)
	_layout()
	_start_breath()


func _shade(node_name: String, texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _layer(node_name: String, texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


## Brilho quente redondo atrás do item (gradiente radial; só soma luz).
static func _glow_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.93, 0.62, 0.85))
	gradient.set_color(1, Color(1.0, 0.93, 0.62, 0.0))
	var result := GradientTexture2D.new()
	result.gradient = gradient
	result.fill = GradientTexture2D.FILL_RADIAL
	result.fill_from = Vector2(0.5, 0.5)
	result.fill_to = Vector2(1.0, 0.5)
	result.width = 128
	result.height = 128
	return result


## Ponto do espaço da arte (1020×450) na tela da cena.
func map(point: Vector2) -> Vector2:
	return _off + point * _scale


func _layout() -> void:
	if _back == null or size.x <= 0.0 or size.y <= 0.0:
		return
	# Banner: a cena é mapeada só no trecho abaixo do HUD (`top_pad`); o que sobra em cima ganha uma tampa escura que se dissolve.
	var region := Vector2(size.x, size.y - top_pad)
	_scale = maxf(region.x / IMG.x, region.y / IMG.y)
	var excess := IMG * _scale - region
	_off = Vector2(-excess.x / 2.0, top_pad - excess.y * 0.5)
	var vis_top := (top_pad - _off.y) / _scale
	var vis_bottom := (size.y - bottom_reserve - _off.y) / _scale
	for layer: TextureRect in [_back, _front]:
		layer.position = _off
		layer.size = IMG * _scale
	_border.position = Vector2.ZERO
	_border.size = size
	_border.visible = not banner
	if banner:
		_layout_banner_extras()
	var edge := float(def.get("edge", 0.7)) * IMG.y
	# Personagem: cintura reta embaixo, um pouco abaixo da borda de trás do balcão (o balcão da frente a cobre).
	var char_tex := _char.texture
	if char_tex != null:
		var h := minf(CHAR_H, edge + CHAR_DROP - vis_top - 3.0) * _scale
		var w := h * char_tex.get_width() / char_tex.get_height()
		_char.size = Vector2(w, h)
		var char_x := float(def.get("char_x", 0.2))
		if banner:
			char_x = minf(char_x, BANNER_CHAR_X)
		_char.position = map(Vector2(char_x * IMG.x, edge + CHAR_DROP)) - Vector2(w / 2.0, h)
		_char.pivot_offset = Vector2(w / 2.0, h)
	# Pedestal (toco ou prato): em cima do balcão, ao pé do item.
	var ped_tex := _pedestal.texture
	if ped_tex != null:
		var pw := (290.0 if str(def.get("pedestal", "stump")) == "stump" else 320.0) * _scale
		var ph := pw * ped_tex.get_height() / ped_tex.get_width()
		var bottom := minf(vis_bottom - 8.0, edge + 100.0)
		_pedestal.size = Vector2(pw, ph)
		var ped_x := float(def.get("pedestal_x", 0.5))
		if banner:
			ped_x = maxf(ped_x, BANNER_PEDESTAL_X)  # a placa da moldura ocupa o meio da junção
		_pedestal.position = map(Vector2(ped_x * IMG.x, bottom)) - Vector2(pw / 2.0, ph)
	_layout_item()
	_layout_bubble()


## Altura do trecho útil da cena (sem a parte atrás do HUD nem a faixa da placa da moldura).
func _h() -> float:
	return size.y - top_pad - bottom_reserve


## Banner: tampa escura acima da arte (que fica atrás da linha 1 do HUD) e uma sombra fina na borda de baixo.
func _layout_banner_extras() -> void:
	var image_top := _off.y
	_cap.position = Vector2.ZERO
	_cap.size = Vector2(size.x, maxf(0.0, image_top + 2.0))
	_cap.visible = image_top > 0.0
	_shade_top.position = Vector2.ZERO
	_shade_top.size = Vector2(size.x, minf(size.y, top_pad + 14.0))
	_shade_bottom.size = Vector2(size.x, 10.0)
	_shade_bottom.position = Vector2(0.0, size.y - 10.0)


static func _gradient(from: Color, to: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, from)
	gradient.set_color(1, to)
	var result := GradientTexture2D.new()
	result.gradient = gradient
	result.fill = GradientTexture2D.FILL_LINEAR
	result.fill_from = Vector2(0.0, 0.0)
	result.fill_to = Vector2(0.0, 1.0)
	result.width = 4
	result.height = 64
	return result


func _start_breath() -> void:
	if Motion.reduced or not is_instance_valid(_char):
		return
	_breath = create_tween().set_loops()
	_breath.tween_property(_char, "scale:y", 1.012, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breath.tween_property(_char, "scale:y", 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- Item em destaque e plaquinha -------------------------------------------------------------

## Põe o item escolhido no pedestal, grande, com a plaquinha (nome + linha de baixo). `sub_icon`: "clock", "coin" ou "".
## `picture` = textura própria (pacote, vara) no lugar do ícone do item. Tudo vazio = sem item nem plaquinha.
func set_showcase(item_id: String, title: String, subtitle: String, sub_icon: String = "", picture: Texture2D = null) -> void:
	if item_id == _item_id and title == _title and subtitle == _sub and sub_icon == _sub_icon and picture == _texture:
		return
	_item_id = item_id
	_title = title
	_sub = subtitle
	_sub_icon = sub_icon
	_texture = picture
	_layout_item()


func _layout_item() -> void:
	for node: Control in [_item, _plaque]:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	_item = null
	_plaque = null
	var has_item := _item_id != "" or _texture != null
	_glow.visible = has_item
	if not has_item or _pedestal == null or size.x <= 0.0:
		return
	var ped := Rect2(_pedestal.position, _pedestal.size)
	var item_px := _item_size()
	var top_y := ped.position.y + ped.size.y * 0.2  # o item pousa no tampo do toco / no meio do prato
	var center := Vector2(ped.get_center().x, top_y - item_px * 0.46)
	_glow.size = Vector2(item_px * 2.1, item_px * 1.7)
	_glow.position = center - _glow.size / 2.0
	var holder := Control.new()
	holder.name = "StageItem"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2.ZERO
	holder.size = size
	add_child(holder)
	_item = holder
	if _texture != null:
		var picture := CookV2.picture(holder, _texture, center, Vector2(item_px, item_px), "Picture")
		if _texture.get_width() <= 32:
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			picture.stretch_mode = TextureRect.STRETCH_SCALE
			picture.size = _texture.get_size() * maxf(1.0, roundf(item_px / float(_texture.get_width())))
			picture.position = center - picture.size / 2.0
	else:
		CookV2.item(holder, _item_id, center, item_px, "Picture")
	if not Motion.reduced and animate:
		Motion.pop_in(holder, Vector2.ONE, 0.8)
	_build_plaque(ped)


## Lado do item em destaque: ícone pixel em escala inteira (32 ou 64); ilustração suave (~42% da altura).
func _item_size() -> float:
	if _texture != null:
		var native := float(_texture.get_width())
		if native <= 32.0:
			return native * (2.0 if _h() * 0.6 >= native * 2.0 else 1.0)
		return _h() * 0.42
	var icon := Database.item_icon(_item_id)
	if StationWood.food_texture(_item_id) == null and icon != null and icon.get_width() <= 32:
		return float(icon.get_width()) * (2.0 if _h() * 0.6 >= icon.get_width() * 2.0 else 1.0)
	return _h() * 0.42


func _build_plaque(ped: Rect2) -> void:
	var plaque_h := clampf(_h() * 0.28, 36.0, 46.0)
	var plaque_w := clampf(maxf(ped.size.x * 1.05, maxf(CookPanel.text_width(_title, 13), CookPanel.text_width(_sub, 12) + 18.0) + 22.0), 100.0, size.x * (0.44 if banner else 0.62))
	var holder := Control.new()
	holder.name = "StagePlaque"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(plaque_w, plaque_h)
	holder.position = Vector2(clampf(ped.get_center().x - plaque_w / 2.0, size.x * 0.54 if banner else 4.0, size.x - plaque_w - 4.0), minf(ped.end.y - plaque_h + 6.0, size.y - bottom_reserve - plaque_h - 3.0))
	add_child(holder)
	_plaque = holder
	var panel := Panel.new()
	panel.name = "Paper"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = holder.size
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = EDGE
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 3
	panel.add_theme_stylebox_override("panel", style)
	holder.add_child(panel)
	var two_rows := _sub != ""
	var title_h := plaque_h - (17.0 if two_rows else 4.0) - 3.0
	CookV2.txt(holder, _title, Rect2(6, 3, plaque_w - 12.0, title_h), 14, INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "StageTitle")
	if two_rows:
		var sub_w := CookPanel.text_width(_sub, 12)
		var icon_w := 14.0 if _sub_icon != "" else 0.0
		var left := (plaque_w - icon_w - 3.0 - sub_w) / 2.0
		var row_y := plaque_h - 18.0
		if _sub_icon == "clock":
			CookV2.clock(holder, Vector2(left, row_y + 2.0), 12.0)
		elif _sub_icon == "coin":
			ShopV2.coin(holder, Vector2(left + 6.0, row_y + 8.0), 14.0)
		CookV2.txt(holder, _sub, Rect2(left + icon_w + (3.0 if icon_w > 0.0 else 0.0), row_y, sub_w + 6.0, 16.0), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, Color(0, 0, 0, 0), 0, "StageSub")
	if not Motion.reduced and animate:
		Motion.pop_in(holder, Vector2.ONE, 0.85)


# --- Balão de fala ----------------------------------------------------------------------------

## Fala do personagem (curta: até 2 linhas; a fonte nunca passa de 12 px para baixo, o balão alarga se preciso).
func say(text: String) -> void:
	if text == _say and is_instance_valid(_bubble):
		return
	_say = text
	_layout_bubble()
	if is_instance_valid(_bubble) and not Motion.reduced and animate:
		Motion.pop_in(_bubble, Vector2.ONE, 0.8)


## Marca a escolha atual: `animate` só liga quando ela mudou desde a última montagem (telas que se refazem a cada ação).
func track(model: Dictionary, key: String) -> void:
	animate = str(model.get("stage_key", "")) != key
	model["stage_key"] = key


## Descarta a reação guardada (a ação falhou, nada a comemorar).
static func clear_reaction(id: String) -> void:
	_pending.erase(id)


func current_say() -> String:
	return _say


func _layout_bubble() -> void:
	if is_instance_valid(_bubble):
		remove_child(_bubble)
		_bubble.queue_free()
	_bubble = null
	if _say == "" or size.x <= 0.0:
		return
	var tail_h := 9.0
	var chosen_w := size.x * 0.34
	var px := 14
	for fraction: float in [0.34, 0.4, 0.46]:
		chosen_w = size.x * fraction
		if _fits(chosen_w - 18.0):
			break
	var budget := 2.0 * HomeUi.theme(14, INK).default_font.get_height(14) + 1.0
	px = CookV2.fit_px(_say, Vector2(chosen_w - 18.0, budget), 14, BUBBLE_MIN_PX, 2)
	var font := HomeUi.theme(px, INK).default_font
	var lines := mini(2, int(ceil(font.get_multiline_string_size(_say, HORIZONTAL_ALIGNMENT_LEFT, chosen_w - 18.0, px).y / maxf(1.0, font.get_height(px)) - 0.01)))
	var text_h := maxf(1.0, float(lines)) * (font.get_height(px) + 1.0)
	var bubble_h := text_h + 14.0
	var holder := Control.new()
	holder.name = "StageBubble"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(chosen_w, bubble_h + tail_h)
	var anchor: Array = BANNER_BUBBLE if banner else def.get("bubble", [0.33, 0.05])
	var at := map(Vector2(float(anchor[0]) * IMG.x, 0.0))
	var x := clampf(at.x - chosen_w / 2.0, 4.0, size.x - chosen_w - 4.0)
	holder.position = Vector2(x, top_pad + 4.0 + float(anchor[1]) * _h())
	add_child(holder)
	_bubble = holder
	var shape := _BubbleShape.new()
	shape.name = "Shape"
	shape.size = holder.size
	shape.body_h = bubble_h
	shape.tail_left = banner or str(def.get("tail", "left")) == "left"
	holder.add_child(shape)
	var label := CookV2.txt(holder, _say, Rect2(9, 5, chosen_w - 18.0, text_h + 2.0), px, INK, HORIZONTAL_ALIGNMENT_CENTER, BUBBLE_MIN_PX, 2, Color(0, 0, 0, 0), 0, "StageSay")
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	holder.pivot_offset = Vector2(14.0 if shape.tail_left else chosen_w - 14.0, bubble_h + tail_h)


func _fits(width: float) -> bool:
	var font := HomeUi.theme(BUBBLE_MIN_PX, INK).default_font
	return font.get_multiline_string_size(_say, HORIZONTAL_ALIGNMENT_LEFT, width, BUBBLE_MIN_PX).y <= 2.0 * font.get_height(BUBBLE_MIN_PX) + 1.0


## Papel creme com borda marrom e o rabinho apontando para o personagem.
class _BubbleShape extends Control:
	var body_h := 30.0
	var tail_left := true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = StageScene.PAPER
		style.border_color = StageScene.EDGE
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		draw_style_box(style, Rect2(0, 0, size.x, body_h))
		var x0 := 12.0 if tail_left else size.x - 34.0
		var dir := -1.0 if tail_left else 1.0
		var tip := Vector2(x0 + (2.0 if tail_left else 22.0) + dir * 6.0, body_h + 9.0)
		var points := PackedVector2Array([Vector2(x0, body_h - 1.0), Vector2(x0 + 22.0, body_h - 1.0), tip])
		draw_colored_polygon(points, StageScene.PAPER)
		draw_polyline(PackedVector2Array([Vector2(x0, body_h - 1.0), tip, Vector2(x0 + 22.0, body_h - 1.0)]), StageScene.EDGE, 2.0, true)
		draw_line(Vector2(x0 + 2.0, body_h - 1.0), Vector2(x0 + 20.0, body_h - 1.0), StageScene.PAPER, 3.0)


# --- Animações de ação --------------------------------------------------------------------------

## Animação ao agir: "make" (lascas/brilhinhos saltam do pedestal), "coins" (moedas caem no balcão) ou "buy" (o item pula).
## O personagem sempre dá um pulinho. `origin_global` é opcional (ainda sem uso: o voo até a fila é do painel).
func celebrate(kind: String, _origin_global: Vector2 = Vector2.ZERO) -> void:
	if Motion.reduced or not is_inside_tree():
		return
	_hop_char()
	match kind:
		"make":
			if str(def.get("fx", "")) == "shavings":
				_burst(tex("prop_shavings"), 6, 20.0)
			else:
				_sparkles(7)
		"coins":
			_rain_coins(6)
		"buy":
			if is_instance_valid(_item):
				var tween := create_tween()
				tween.tween_property(_item, "position:y", -size.y * 0.12, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				tween.tween_property(_item, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			_sparkles(5)


func _react(text: String, fx: String) -> void:
	if not is_inside_tree():
		return
	say(text)
	celebrate(fx)


func _hop_char() -> void:
	if not is_instance_valid(_char):
		return
	var base := _char.position.y
	var tween := create_tween()
	tween.tween_property(_char, "position:y", base - 7.0 * maxf(0.8, _scale * 2.0), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_char, "position:y", base, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Onde o item em destaque pousa (no espaço da cena; para o ícone sair dali voando).
func item_point() -> Vector2:
	return _origin_point()


func _origin_point() -> Vector2:
	if _pedestal == null:
		return size / 2.0
	return Vector2(_pedestal.position.x + _pedestal.size.x / 2.0, _pedestal.position.y + _pedestal.size.y * 0.2)


## Peças pequenas que saltam do pedestal em arco e somem.
func _burst(texture: Texture2D, count: int, width: float) -> void:
	var spread := [-1.0, -0.55, -0.2, 0.2, 0.6, 1.0]
	for i in count:
		var piece := TextureRect.new()
		piece.name = "StageFx"
		piece.texture = texture
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.size = Vector2(width, width * texture.get_height() / texture.get_width())
		var from := _origin_point() - piece.size / 2.0
		piece.position = from
		add_child(piece)
		var dx: float = spread[i % spread.size()] * size.x * 0.12
		var peak := from + Vector2(dx * 0.6, -size.y * (0.22 + 0.04 * (i % 3)))
		var land := from + Vector2(dx, size.y * 0.1)
		var tween := create_tween()
		tween.tween_property(piece, "position", peak, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(piece, "position", land, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(piece, "modulate:a", 0.0, 0.28).set_delay(0.28)
		tween.tween_callback(piece.queue_free)


func _sparkles(count: int) -> void:
	for i in count:
		var star := Polygon2D.new()
		star.name = "StageFx"
		var points := PackedVector2Array()
		var radius := 5.0 + 2.0 * (i % 3)
		for k in 8:
			var r := radius if k % 2 == 0 else radius * 0.38
			points.append(Vector2(cos(k * PI / 4.0), sin(k * PI / 4.0)) * r)
		star.polygon = points
		star.color = Color(1.0, 0.86, 0.36, 1.0)
		var from := _origin_point() + Vector2((i - count / 2.0) * 7.0, 0.0)
		star.position = from
		add_child(star)
		var to := from + Vector2((i - count / 2.0) * 9.0, -size.y * (0.2 + 0.03 * (i % 4)))
		var tween := create_tween().set_parallel()
		tween.tween_property(star, "position", to, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(star, "modulate:a", 0.0, 0.3).set_delay(0.25)
		tween.tween_property(star, "scale", Vector2(0.3, 0.3), 0.5)
		tween.chain().tween_callback(star.queue_free)


func _rain_coins(count: int) -> void:
	var coin := tex("prop_coins")
	var floor_y := float(def.get("edge", 0.76)) * IMG.y * _scale + _off.y + 14.0
	for i in count:
		var piece := TextureRect.new()
		piece.name = "StageFx"
		piece.texture = coin
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.size = Vector2(22.0, 22.0 * coin.get_height() / coin.get_width())
		var x := size.x * (0.3 + 0.1 * i)
		piece.position = Vector2(x, -piece.size.y)
		piece.modulate.a = 0.0
		add_child(piece)
		var tween := create_tween()
		tween.tween_interval(0.06 * i)
		tween.tween_property(piece, "modulate:a", 1.0, 0.04)
		tween.tween_property(piece, "position:y", floor_y - piece.size.y, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(piece, "position:y", floor_y - piece.size.y - 10.0, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(piece, "position:y", floor_y - piece.size.y, 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property(piece, "modulate:a", 0.0, 0.3).set_delay(0.35)
		tween.tween_callback(piece.queue_free)
