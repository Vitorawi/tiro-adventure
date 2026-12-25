class_name SideButton
extends Button
## Botão de tela da coluna da direita (Caderninho, Álbum): o mesmo desenho das abas de baixo, um disco creme com o
## desenho e uma plaquinha com o nome. Selo de novidade, com dois pulinhos do desenho a cada 5 s.

const SIZE := Vector2(84, 74)
const DISC_CENTER := Vector2(42, 28.5)
const ART_H := 41.0

## O desenho, centrado no disco (o filho usa posições a partir do centro). Dá os pulinhos.
var art: Control
var badge: Label
var _disc: Control
var _clock := 0.0
var _pop: Tween


func _init(node_name: String = "SideButton", caption: String = "", badge_name: String = "NewBadge") -> void:
	name = node_name
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_disc = Control.new()
	_disc.name = "Disc"
	_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_disc.size = SIZE
	_disc.pivot_offset = DISC_CENTER
	add_child(_disc)
	var shade := Panel.new()
	shade.name = "Shade"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var round_style := StyleBoxFlat.new()
	round_style.set_corner_radius_all(28)
	round_style.shadow_color = Color(Color("3c1806"), 0.32)
	round_style.shadow_size = 6
	round_style.shadow_offset = Vector2(0, 3)
	round_style.draw_center = false
	shade.add_theme_stylebox_override("panel", round_style)
	shade.position = Vector2(14, 1)
	shade.size = Vector2(56, 56)
	_disc.add_child(shade)
	HomeUi.pic(_disc, "tab_socket", Rect2(13, 0, 58, 58), "Socket")
	art = Control.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = DISC_CENTER
	_disc.add_child(art)
	var plate := HomeUi.pic(self, "tab_label", Rect2(0, 49, 84, 25), "SidePlate")
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	HomeUi.text(self, caption, Rect2(0, 48, 84, 25), 13, Palette.WOOD_INK, Palette.WOOD_INK, 0, "Caption")
	badge = UiKit.alert_badge()
	badge.name = badge_name
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.hide()
	add_child(badge)
	Motion.press(self)


func _ready() -> void:
	badge.reset_size()
	badge.position = Vector2(65, 6) - badge.size / 2.0


## O botão chega na tela pela primeira vez: nasce do tamanho de um ponto e salta.
func arrive() -> void:
	if Motion.reduced or not is_visible_in_tree():
		return
	pivot_offset = Vector2(size.x / 2.0, DISC_CENTER.y)
	scale = Vector2.ONE * 0.01
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * 1.18, 0.24).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.14)


## O disco dá um pulinho (ex.: foto nova na capa).
func pop() -> void:
	if _pop != null:
		_pop.kill()
	_disc.scale = Vector2.ONE
	if Motion.reduced or not is_visible_in_tree():
		return
	_pop = create_tween()
	_pop.tween_property(_disc, "scale", Vector2.ONE * 1.12, 0.14)
	_pop.tween_property(_disc, "scale", Vector2.ONE, 0.16)


func _process(delta: float) -> void:
	_clock += delta
	var p := fmod(_clock, 5.0)
	var hop := badge.visible and not Motion.reduced and p < 0.6
	art.position.y = DISC_CENTER.y - (4.0 * absf(sin(p / 0.3 * PI)) if hop else 0.0)
