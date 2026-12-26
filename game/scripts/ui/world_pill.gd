class_name WorldPill
extends Button
## O botão do mapa, no canto de cima à esquerda: um adesivo do lugar onde o Tiro está, com o nome embaixo.
## Tem um selinho verde com o desenho da coisa quando algo está pronto em OUTRO lugar. Tocar abre o mapa.

const HEIGHT := 104
const WIDTH := 100
const ART := 84.0        # largura do desenho
const PX := 16

var world_id := ""
var _art: Texture2D
var _news: Texture2D
var _born := 0.0
var _time := 0.0
var _tween: Tween


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flat = true
	focus_mode = Control.FOCUS_NONE
	# O nome fica em `text` para quem lê a tela; o desenho dele é a etiqueta.
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		add_theme_color_override(color_name, Color.TRANSPARENT)
	add_theme_font_size_override("font_size", 8)
	for state: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	Motion.press(self)


func _ready() -> void:
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree() and not Motion.reduced))
	set_process(not Motion.reduced)


## Mostra o lugar e, se mudou, o adesivo cola de novo com um pulinho.
func set_world(new_world_id: String) -> void:
	if new_world_id == world_id:
		return
	world_id = new_world_id
	text = WorldCard.place_name(world_id)
	_art = load(MapArt.DIR + "adesivo_%s.png" % world_id) as Texture2D
	if _tween:
		_tween.kill()
	if Motion.reduced or not is_visible_in_tree():
		_set_born(1.0)
		return
	_tween = create_tween()
	_tween.tween_method(_set_born, 0.0, 1.0, 0.42)


## Desenho do que já dá para pegar em outro lugar (null = nada).
func set_news(art: Texture2D) -> void:
	if art != _news:
		_news = art
		queue_redraw()


func _set_born(value: float) -> void:
	_born = value
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _art == null:
		return
	var grow := MapArt.spring(_born)
	var foot := Vector2(WIDTH / 2.0 - 2.0, 80.0)
	var breath := 1.0 + 0.012 * sin(_time * 2.2)
	var box := Vector2(ART, ART * _art.get_height() / _art.get_width())
	MapArt.shadow(self, foot + Vector2(0.0, -5.0), Vector2(ART * 0.52, 13.0) * grow, 0.3)
	draw_set_transform(foot, 0.0, Vector2(grow / breath, grow * breath))
	draw_texture_rect(_art, Rect2(-box.x / 2.0, -box.y + 3.0, box.x, box.y), false)
	draw_set_transform(foot + Vector2(0.0, 8.0), 0.0, Vector2.ONE * grow)
	MapArt.tag(self, text, Vector2.ZERO, PX, false)
	if _news:
		var hop := maxf(0.0, sin(_time * 3.1)) * 2.5
		draw_set_transform(foot + Vector2(36.0, -62.0 - hop), 0.0, Vector2.ONE * grow)
		draw_circle(Vector2.ZERO, 17.0, MapArt.EDGE, true, -1.0, true)
		draw_circle(Vector2.ZERO, 15.2, Palette.GO, true, -1.0, true)
		draw_circle(Vector2.ZERO, 12.6, Color("fff6e0"), true, -1.0, true)
		draw_texture_rect(_news, UiKit.fit_rect(_news, Vector2.ZERO, 21.0), false)
		MapArt.seal(self, Vector2(12.0, 11.0), 6.0, true)
	draw_set_transform(Vector2.ZERO)
