class_name AskBubble
extends Control
## A nuvem do pedido do Tiro: UM pedido por vez. Um botão por tipo (só o do pedido fica visível) e um desenho só,
## que encolhe, troca e salta quando o pedido muda. Quem decide o pedido é a `PetScreen`.

const SIZE := Vector2(104, 94)
## Ponto de onde ela cresce (92% × 92%).
const PIVOT := Vector2(95.68, 86.48)
## Tipo de pedido -> nome do botão (os guias e testes procuram por eles).
const NAMES := {"grow": "GrowBubble", "gift": "GiveGift", "meal": "MealBubble", "need": "NeedBubble", "wish": "WishBubble", "visit": "VisitBubble", "walk": "CollectWalk"}
const FLOAT := [0.25, 0.1, 0.25, 1.0]

var kind := ""
var _key := ""
var _anim: HomeAnim
var _art: Control
var _cloud: Control
var _what: TextureRect
var _pill: Control
var _pill_text: Label
var _buttons: Dictionary = {}
var _clock := 0.0


func _init() -> void:
	name = "AskBubble"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	pivot_offset = PIVOT
	hide()
	_art = _box(self)
	_cloud = _box(_art)
	HomeUi.pic(_cloud, "nova_cloud", Rect2(-12, -12, 128, 117), "CloudArt")
	HomeUi.pic(_cloud, "bubble_dot_big", Rect2(99, 80, 14, 13), "DotBig")
	HomeUi.pic(_cloud, "bubble_dot_small", Rect2(113, 93, 9, 8), "DotSmall")
	_what = TextureRect.new()
	_what.name = "What"
	_what.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_what.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_what.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_what.position = Vector2(23, 18)
	_what.size = Vector2(58, 52)
	_cloud.add_child(_what)
	_pill = _box(_cloud)
	_pill.name = "Pill"
	_pill.position = Vector2(17, 71)
	_pill.size = Vector2(70, 30)
	var art := UiKit.icon(load("res://assets/sprites/ui/home/mission_claim.png"), 30)
	art.name = "PillArt"
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = Vector2(70, 30)
	_pill.add_child(art)
	_pill_text = HomeUi.text(_pill, "", Rect2(0, -1, 70, 28), 15, Color.WHITE, Color("2f6a08"), 3, "PillText")
	for type: String in NAMES:
		var button := Button.new()
		button.name = NAMES[type]
		button.focus_mode = Control.FOCUS_NONE
		for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		button.size = SIZE
		button.visible = false
		Motion.press(button)
		add_child(button)
		_buttons[type] = button


func _ready() -> void:
	_anim = HomeAnim.new()
	add_child(_anim)


static func _box(host: Control) -> Control:
	var result := Control.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.size = SIZE
	host.add_child(result)
	return result


func button(type: String) -> Button:
	return _buttons[type] as Button


## `type` "" = nenhum pedido. `pill` = pílula verde embaixo do desenho ("" = sem).
func ask(type: String, icon: Texture2D = null, pill: String = "") -> void:
	for id: String in _buttons:
		(_buttons[id] as Button).visible = id == type
	var key := "" if type == "" else "%s|%s|%s" % [type, str(icon.get_rid().get_id()) if icon != null else "", pill]
	if key == _key:
		return
	var had := _key != ""
	_key = key
	kind = type
	if type == "":
		_anim.run(&"pop", 180, func(p: float) -> void: _pose(1.0 - p, 1.0 - p), HomeAnim.EASE_IN, 0.0, func() -> void:
			if kind == "": hide())
		return
	if not had:
		_pose(0.0, 0.0)
	show()
	if had:
		_anim.run(&"pop", 180, func(p: float) -> void: _pose(1.0 - p, 1.0 - p), HomeAnim.EASE_IN, 0.0, _pop.bind(icon, pill, 240.0))
	else:
		_pop(icon, pill, 120.0)


func _pop(icon: Texture2D, pill: String, delay: float) -> void:
	_what.texture = icon
	_what.texture_filter = UiKit.filter_for(icon) if icon != null else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_what.position.y = 11.0 if pill != "" else 18.0
	_pill.visible = pill != ""
	_pill_text.text = pill
	_anim.run(&"pop", 420, func(p: float) -> void:
		_pose(float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.12, 1.0], p)), float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.0, 1.0], p))), HomeAnim.EASE_OUT, delay)


func _pose(factor: float, alpha: float) -> void:
	scale = Vector2.ONE * factor
	modulate.a = alpha


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Motion.reduced:
		_cloud.position.y = 0.0
		return
	_clock += delta
	_cloud.position.y = float(HomeAnim.keys([0.0, 0.5, 1.0], [0.0, -5.0, 0.0], fmod(_clock, 3.4) / 3.4, FLOAT))
