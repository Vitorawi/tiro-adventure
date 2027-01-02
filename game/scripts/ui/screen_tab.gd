class_name ScreenTab
extends Control
## Um botão da barra de baixo das telas cheias (`ScreenBar`). As medidas são as do `NavTab`, a aba do jogo.

var button: Button
var icon: TextureRect
var chosen := false
var _cushion := Control.new()
var _socket: TextureRect
var _pill: TextureRect
var _title: Label
var _tween: Tween
var _k := 1.0


func build(owner_button: Button, title: String, texture: Texture2D) -> void:
	name = "Face"
	button = owner_button
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cushion.name = "Cushion"
	_cushion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cushion)
	_socket = SeedBox.pic(_cushion, HomeUi.tex("tab_socket"), Rect2(Vector2.ZERO, NavTab.CUSHION), "Socket")
	icon = SeedBox.pic(_cushion, texture, Rect2((NavTab.CUSHION - Vector2.ONE * NavTab.ICON) / 2.0, Vector2.ONE * NavTab.ICON), "Icon")
	icon.pivot_offset = icon.size / 2.0
	_pill = SeedBox.pic(self, HomeUi.tex("tab_label"), NavTab.LABEL, "LabelPill")
	_pill.stretch_mode = TextureRect.STRETCH_SCALE
	_title = HomeUi.text(self, title, NavTab.LABEL, 15, Palette.WOOD_INK, Color.TRANSPARENT, 0, "Text")


## Encaixa no espaço de um botão: o tamanho da barra do jogo, ou menor quando os botões não cabem assim.
func fit(step: float) -> void:
	_k = minf(1.0, step / 84.0)
	position.x = button.size.x / 2.0
	_cushion.scale = Vector2.ONE * _k
	_cushion.position.x = -NavTab.CUSHION.x / 2.0 * _k
	var font := load(HomeUi.FONT) as Font
	var px := 15
	var words := font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var wide := minf(maxf(NavTab.LABEL.size.x, words + 16.0), step - 1.0)
	while px > 11 and font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide - 7.0:
		px -= 1
	_title.theme = HomeUi.theme(px, Palette.WOOD_INK)
	for part: Control in [_pill, _title]:
		part.size = Vector2(wide, NavTab.LABEL.size.y)
		part.position.x = -wide / 2.0
	_settle()


func set_on(on: bool, animate: bool = false) -> void:
	button.set_meta("selected", on)
	if on == chosen and _tween == null:
		_settle()
		return
	chosen = on
	if _tween:
		_tween.kill()
	_tween = null
	if not animate or Motion.reduced or not is_inside_tree():
		_settle()
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_cushion, "position:y", _top(), Motion.TAB)
	for part: Control in [_pill, _title]:
		_tween.tween_property(part, "position:y", _label(), Motion.TAB)


## Canto de cima à direita do encaixe, onde moram a flor de novidade e os selos.
func corner() -> Vector2:
	return Vector2(27.0 * _k, NavTab.CUSHION_TOP + 10.0)


## O que gira ou brilha atrás do encaixe (os raios das Habilidades).
func behind(texture: Texture2D, px: float) -> TextureRect:
	var pic := SeedBox.pic(_cushion, texture, Rect2((NavTab.CUSHION - Vector2.ONE * px) / 2.0, Vector2.ONE * px), "Rays")
	pic.pivot_offset = Vector2.ONE * px / 2.0
	_cushion.move_child(pic, 0)
	return pic


func _settle() -> void:
	_cushion.position.y = _top()
	_pill.position.y = _label()
	_title.position.y = _label()


## Encaixe menor fica apoiado na pílula, como os grandes.
func _top() -> float:
	return NavTab.CUSHION_TOP + NavTab.CUSHION.y * (1.0 - _k) - (NavTab.LIFT if chosen else 0.0)


func _label() -> float:
	return NavTab.LABEL.position.y - (NavTab.LIFT if chosen else 0.0)
