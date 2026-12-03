class_name CookLane
extends Control
## Lista que rola da cozinha v2: o `CookScroll` com a faixa de rolagem de 14 px à direita (setas de madeira, trilho de 10 px e
## pegador de 7 px, os mesmos da grade de pratos do fogão) e o esmaecer de 12 px na beirada de baixo enquanto ainda há lista.
## Usada pelo Livro de receitas (grade, caminho do cozinheiro, receitas secretas, painel do prato).
##
## `setup(area, lane_x, step, prefix)`: `area` = onde a lista desenha, em coordenadas do pai (a folga lateral de 4 px já está
## nele); `lane_x` = centro da faixa; `step` = quanto as setas rolam. Nós: `<prefix>Scroll`, `<prefix>Bar` (`Up`, `Down`, `Track`,
## `Thumb`, `ThumbHit`), `ListFade`. O conteúdo vai em `content` (pai dos filhos tocáveis: `meta on_tap`).

const LANE := 14.0

var scroll: CookScroll
var content: Control
var fade: TextureRect
var bar: Control
var area_rect := Rect2()
var lane_x := 0.0  # centro da faixa, em coordenadas do pai

var _step := 60.0
var _thumb: Control
var _thumb_hit: Control
var _track_top := 0.0
var _track_bottom := 0.0
var _thumb_drag := false


func setup(area: Rect2, lane_center_x: float, step: float, prefix: String) -> void:
	area_rect = area
	lane_x = lane_center_x
	_step = step
	name = prefix + "Lane"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = area.position
	size = Vector2(lane_center_x + 8.0 - area.position.x, area.size.y)
	scroll = CookScroll.new()
	scroll.name = prefix + "Scroll"
	scroll.size = area.size
	scroll.scrolled.connect(sync)
	add_child(scroll)
	content = scroll.content
	_build_fade()
	_build_bar(prefix)


## Termina a montagem do conteúdo: altura total, mantém a rolagem e ajusta a barra.
func finish(content_height: float) -> void:
	scroll.content.size = Vector2(area_rect.size.x, content_height)
	scroll.move_to(scroll.offset)
	sync()


## Rolagem local (0 = topo) do que está na lista; usado pelo teste e pelo Livro ao refazer a lista.
func offset() -> float:
	return scroll.offset


func _build_fade() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(CookV2.CREAM_BG, 0.0))
	gradient.set_color(1, CookV2.CREAM_BG)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 8
	texture.height = 12
	fade = TextureRect.new()
	fade.name = "ListFade"
	fade.texture = texture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.position = Vector2(0, area_rect.size.y - 12.0)
	fade.size = Vector2(area_rect.size.x, 12.0)
	add_child(fade)


func _build_bar(prefix: String) -> void:
	var x := lane_x - area_rect.position.x
	_track_top = 13.0
	_track_bottom = area_rect.size.y - 13.0
	bar = Control.new()
	bar.name = prefix + "Bar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var up := _node("Up", Vector2(x - 6.0, -1.0), Vector2(12, 12))
	bar.add_child(up)
	CookV2.contained(up, "scroll_up", Vector2(6, 6), 12.0, "Art")
	CookPanel.widen(up, Vector4(6, 16, 6, 16), func() -> void: scroll.scroll_to(scroll.offset - _step)).set_meta("lane_hit", true)
	var down := _node("Down", Vector2(x - 6.0, area_rect.size.y - 11.0), Vector2(12, 12))
	bar.add_child(down)
	CookV2.contained(down, "scroll_down", Vector2(6, 6), 12.0, "Art")
	CookPanel.widen(down, Vector4(6, 16, 6, 16), func() -> void: scroll.scroll_to(scroll.offset + _step)).set_meta("lane_hit", true)
	CookV2.box(bar, "scroll_track", Rect2(x - 5.0, _track_top, 10.0, _track_bottom - _track_top), 30, 10.0 / 59.0, "Track")
	_thumb = CookV2.box(bar, "scroll_thumb", Rect2(x - 3.5, _track_top + 2.0, 7.0, 30.0), 26, 7.0 / 51.0, "Thumb")
	_thumb_hit = _node("ThumbHit", Vector2(x - 3.5, _track_top + 2.0), Vector2(7, 30))
	bar.add_child(_thumb_hit)
	CookPanel.widen(_thumb_hit, Vector4(8, 0, 8, 0), Callable(), _on_thumb_input).set_meta("lane_hit", true)


static func _node(node_name: String, pos: Vector2, new_size: Vector2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = pos
	node.size = new_size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Posição e tamanho do pegador e do esmaecer a partir da rolagem; a barra some quando a lista cabe.
func sync() -> void:
	if _thumb == null or scroll == null:
		return
	var x := lane_x - area_rect.position.x
	var travel := _track_bottom - _track_top - 4.0
	var total := maxf(scroll.content_length(), 1.0)
	var view := scroll.view_length()
	var height := travel if total <= view else clampf(travel * view / total, 30.0, travel)
	var share := 0.0 if scroll.max_offset() <= 0.0 else scroll.offset / scroll.max_offset()
	var top := _track_top + 2.0 + (travel - height) * share
	CookV2.place(_thumb, Rect2(x - 3.5, top, 7.0, height))
	_thumb_hit.position = Vector2(x - 3.5, top)
	_thumb_hit.size = Vector2(7.0, height)
	var scrolls := scroll.max_offset() > 0.0
	_thumb.visible = scrolls
	_thumb_hit.visible = scrolls
	fade.visible = scroll.max_offset() - scroll.offset > 1.0


func _on_thumb_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_thumb_drag = button.pressed
		_thumb_hit.accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _thumb_drag:
		var travel := _track_bottom - _track_top - 4.0 - _thumb_hit.size.y
		if travel > 0.0:
			scroll.scroll_to(scroll.offset + motion.relative.y * scroll.max_offset() / travel, false)
		_thumb_hit.accept_event()
