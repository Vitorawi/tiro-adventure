class_name MissionShelf
extends Control
## A prateleira das Missões: um cartão para cada pedido de quem está no meio. Quantos cartões, tantos pedidos;
## tocar num deles põe aquele pedido no balão. Selos: ossinho = história, check = pronto; a barrinha = quanto já fez.
## Com um pedido só ela não aparece (o balão já diz tudo). Os cartões nascem quando a lista muda, nunca por quadro.

signal picked(key: String)

const SIZE := Vector2(360.0, 86.0)
const PLANK := Rect2(4.0, 60.0, 352.0, 25.0)
const PLANK_ART := preload("res://assets/sprites/ui/bag/shelf_silo.png")
const PLANK_REGION := Rect2(0.0, 31.0, 664.0, 79.0)  # sem as espigas de cima
const CARD := preload("res://assets/sprites/ui/horta/card.png")
const CARD_NOW := preload("res://assets/sprites/ui/horta/card_want.png")
const DONE := HomeUi.DIR + "step_done.png"
const BONE := preload("res://assets/sprites/ui/missions/road_bone.png")
const FEET := 65.0       # onde os cartões pisam
const LIFT := 7.0        # o escolhido sobe
const DROP := 96.0       # a prateleira sai para trás do balão
const TOUCH := 44.0      # largura mínima de um cartão; não cabendo todos assim, a fila anda com o dedo
const VIEW := Rect2(6.0, -40.0, 348.0, 126.0)
const DRAG := 8.0
const BAR_BACK := Color("e3cda6")
const BAR := Color("6fb43c")

var _anim := HomeAnim.new()
var _plank := NinePatchRect.new()
var _view := Control.new()
var _row := Control.new()
var _keys: Array[String] = []
var _cards: Dictionary = {}  # chave -> Button
var _list: Array[Dictionary] = []
var _selected := ""
var _reach := 0.0        # quanto a fila pode andar (0 = cabe toda)
var _from := 0.0         # onde o dedo encostou e onde a fila estava
var _row_from := 0.0
var _dragging := false


func _init() -> void:
	name = "MissionShelf"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	add_child(_anim)
	_plank.name = "Plank"
	_plank.texture = PLANK_ART
	_plank.region_rect = PLANK_REGION
	_plank.patch_margin_left = 40
	_plank.patch_margin_right = 40
	_plank.scale = Vector2.ONE * (PLANK.size.y / PLANK_REGION.size.y)
	_plank.size = PLANK.size / _plank.scale
	_plank.position = PLANK.position
	_plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plank)
	_row.name = "Cards"
	_row.size = SIZE
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.name = "View"
	_view.position = VIEW.position
	_view.size = VIEW.size
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_view.add_child(_row)
	_row.position = -VIEW.position


## [{key, icon, level (0 a 1), ready, story}], na ordem dos pedidos.
func set_requests(list: Array[Dictionary], selected: String) -> void:
	if list.is_empty():
		leave()
		return
	var keys: Array[String] = []
	keys.assign(list.map(func(data: Dictionary) -> String: return str(data.key)))
	var fresh := not visible
	if keys != _keys:
		_keys = keys
		_build(list)
		_selected = ""
	elif list != _list:
		for data: Dictionary in list:
			_put(_cards[data.key], data)
	else:
		_select(selected)
		return
	_list = list.duplicate()
	visible = true
	_select(selected)
	if fresh:
		_anim.run(&"shelf", 320, func(p: float) -> void:
			var lift := float(HomeAnim.keys([0.0, 0.7, 1.0], [DROP, -4.0, 0.0], p))
			_plank.position.y = PLANK.position.y + lift
			_row.position.y = lift - VIEW.position.y, HomeAnim.EASE_OUT)


func leave() -> void:
	_keys.clear()
	_list.clear()
	if not visible:
		return
	_anim.run(&"shelf", 180, func(p: float) -> void:
		_plank.position.y = PLANK.position.y + DROP * p
		_row.position.y = DROP * p - VIEW.position.y, HomeAnim.EASE_IN, 0.0, func() -> void: visible = false)


func _build(list: Array[Dictionary]) -> void:
	for card: Button in _cards.values():
		_row.remove_child(card)
		card.queue_free()
	_cards.clear()
	var count := list.size()
	# Até cinco com folga; com seis ou mais encosta, sem passar do alvo mínimo de toque.
	var gap := 9.0 if count <= 5 else 3.0
	var width := clampf(floorf((PLANK.size.x - 10.0 - gap * (count - 1)) / count), TOUCH, 54.0)
	var total := width * count + gap * (count - 1)
	_reach = maxf(0.0, total + 6.0 - VIEW.size.x)
	_view.clip_contents = _reach > 0.0
	_dragging = false
	_slide(0.0)
	var left := maxf((SIZE.x - total) / 2.0, VIEW.position.x + 3.0)
	for i in count:
		var card := _make(str(list[i].key), width)
		card.position = Vector2(left + i * (width + gap), FEET - card.size.y)
		_row.add_child(card)
		_cards[list[i].key] = card
		_put(card, list[i])
		var face := card.get_node("Face") as Control
		_anim.run(face, 300, func(p: float) -> void:
			face.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.14, 1.0], p)), HomeAnim.EASE_OUT, 90.0 + i * 45.0)


func _make(key: String, width: float) -> Button:
	var card := Button.new()
	card.name = "Request_" + key.replace(":", "_")
	card.flat = true
	card.focus_mode = Control.FOCUS_NONE
	card.size = Vector2(width, 58.0)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.pressed.connect(func() -> void:
		if not _dragging:
			picked.emit(key))
	card.gui_input.connect(_on_drag)
	var face := Control.new()
	face.name = "Face"
	face.size = card.size
	face.pivot_offset = Vector2(width / 2.0, card.size.y)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(face)
	card.button_down.connect(func() -> void: _anim.to(face, ^"scale", Vector2.ONE * 0.92, 90))
	card.button_up.connect(func() -> void: _anim.to(face, ^"scale", Vector2.ONE, 160))
	var paper := NinePatchRect.new()
	paper.name = "Paper"
	paper.texture = CARD
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		paper.set_patch_margin(side, 75)
	paper.scale = Vector2.ONE / 4.2
	paper.position = Vector2(-4.0, -4.0)
	paper.size = (card.size + Vector2(8.0, 9.0)) / paper.scale
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(paper)
	_picture(face, "Icon", Rect2(7.0, 7.0, width - 14.0, 36.0))
	var back := HomeUi.patch(face, Rect2(9.0, 46.0, width - 18.0, 5.0), BAR_BACK, 3)
	back.name = "Bar"
	HomeUi.patch(back, Rect2(0.0, 0.0, 5.0, 5.0), BAR, 3).name = "Fill"
	_picture(face, "Story", Rect2(-3.0, -7.0, 23.0, 20.0)).texture = BONE
	_picture(face, "Done", Rect2(width - 17.0, -7.0, 23.0, 23.0)).texture = load(DONE)
	return card


func _picture(host: Control, node_name: String, rect: Rect2) -> TextureRect:
	var result := TextureRect.new()
	result.name = node_name
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result


func _put(card: Button, data: Dictionary) -> void:
	var face := card.get_node("Face") as Control
	var icon := face.get_node("Icon") as TextureRect
	icon.texture = data.icon
	if icon.texture != null:
		icon.texture_filter = UiKit.filter_for(icon.texture)
	var ready := bool(data.ready)
	(face.get_node("Done") as Control).visible = ready
	(face.get_node("Story") as Control).visible = bool(data.story)
	var bar := face.get_node("Bar") as Control
	var level := 1.0 if ready else clampf(float(data.level), 0.0, 1.0)
	var fill := bar.get_node("Fill") as Control
	bar.visible = level > 0.0  # ainda não começou: só o desenho
	fill.size.x = maxf(5.0, bar.size.x * level)


## Com pedidos demais para a tábua, a fila anda junto com o dedo; soltar depois de arrastar não escolhe.
func _on_drag(event: InputEvent) -> void:
	if _reach <= 0.0:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_from = event.global_position.x
		_row_from = _shift()
		_dragging = false
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var moved: float = event.global_position.x - _from
		_dragging = _dragging or absf(moved) > DRAG
		if _dragging:
			_anim.stop(&"slide")
			_slide(_row_from - moved)


func _shift() -> float:
	return -VIEW.position.x - _row.position.x


func _slide(to: float) -> void:
	_row.position.x = -VIEW.position.x - clampf(to, 0.0, _reach)


## Traz o cartão escolhido inteiro para a vista, com um pedaço do vizinho.
func _show_card(card: Button) -> void:
	if _reach <= 0.0:
		return
	var from := _shift()
	var right := card.position.x + card.size.x * 1.5 - VIEW.end.x
	var left := card.position.x - card.size.x * 0.5 - VIEW.position.x
	var to := clampf(clampf(from, right, left), 0.0, _reach)
	_anim.run(&"slide", 220, func(p: float) -> void: _slide(lerpf(from, to, p)), HomeAnim.EASE_OUT)


func _select(key: String) -> void:
	if key == _selected:
		return
	_selected = key
	for id: String in _cards:
		var card: Button = _cards[id]
		var face := card.get_node("Face") as Control
		(face.get_node("Paper") as NinePatchRect).texture = CARD_NOW if id == key else CARD
		card.z_index = 0
		_anim.to(face, ^"position:y", -LIFT if id == key else 0.0, 220, FaceTile.SELECT)
	if _cards.has(key):
		_show_card(_cards[key])
