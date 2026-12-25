class_name MissionFaces
extends Control
## A fileira de rostos (360×65, centrada em 180): quem tem pedido aberto. Um rosto por pessoa, criado uma vez.

signal picked(npc: String)

const SIZE := Vector2(360.0, 65.0)
const SLIDE := [0.3, 1.35, 0.5, 1.0]
const DROP := 250.0

var _anim := HomeAnim.new()
var _tiles: Dictionary = {}  # npc -> FaceTile
var _order: Array[String] = []
var _list: Array[Dictionary] = []
var _selected := ""


func _init() -> void:
	name = "MissionFaces"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_anim)


## [{npc, level (0 a 1), icon, ready, count, clock}], na ordem da fileira.
func set_people(list: Array[Dictionary]) -> void:
	if list == _list:
		return
	var animate := is_visible_in_tree() and not Motion.reduced and not _order.is_empty()
	_list = list.duplicate(true)
	var order: Array[String] = []
	for data: Dictionary in list:
		var npc := str(data.npc)
		order.append(npc)
		if not _tiles.has(npc):
			_tiles[npc] = _make(npc)
		(_tiles[npc] as FaceTile).put(data)
	for npc: String in _order:
		if npc not in order:
			_go_away(_tiles[npc], animate)
	var before := _order
	_order = order
	_place(before, animate)
	select(_selected)


func _make(npc: String) -> FaceTile:
	var card := FaceTile.create(_anim, npc)
	card.pivot_offset = FaceTile.SIZE / 2.0
	card.pressed.connect(func() -> void: picked.emit(npc))
	card.gui_input.connect(_on_input.bind(card, npc))
	add_child(card)
	return card


func _on_input(event: InputEvent, card: FaceTile, npc: String) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var was := card.down
	card.set_down(event.pressed)
	if not event.pressed and was and Rect2(Vector2.ZERO, card.size).has_point(event.position):
		picked.emit(npc)


## Onde cada um fica: menos vão e rosto menor quando há muita gente. Com um só, a fileira some.
func _place(before: Array[String], animate: bool) -> void:
	var count := _order.size()
	visible = count > 1
	# Com sete (todo mundo), encolhe até o limite do alvo de toque para caber nos 360.
	var scale_to := 0.69 if count > 6 else 0.78 if count > 5 else (0.9 if count > 4 else 1.0)
	var gap := 7.0 if count > 6 else 9.0 if count > 5 else (12.0 if count > 4 else (18.0 if count > 3 else 26.0))
	var width := FaceTile.SIZE.x * scale_to
	var left := (SIZE.x - (count * width + (count - 1) * gap)) / 2.0
	for i in count:
		var card: FaceTile = _tiles[_order[i]]
		var at := Vector2(left + i * (width + gap) - (FaceTile.SIZE.x - width) / 2.0, 0.0)
		var stays := _order[i] in before and card.visible
		card.visible = true
		card.scale = Vector2.ONE * scale_to
		if animate and stays:
			_anim.to(card, ^"position", at, 450, SLIDE)
			continue
		_anim.stop([card.get_instance_id(), ^"position"])
		card.position = at
		card.settle()
		if animate:
			_rise(card, 0.0)


func _go_away(card: FaceTile, animate: bool) -> void:
	if not animate:
		card.visible = false
		return
	_anim.run(card._drop, 260, func(p: float) -> void:
		card._drop.position.y = 150.0 * p
		card._drop.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void: card.visible = false)


func _rise(card: FaceTile, delay: float) -> void:
	_anim.run(card._drop, 400, func(p: float) -> void:
		card._drop.position.y = float(HomeAnim.keys([0.0, 0.7, 1.0], [DROP, -9.0, 0.0], p))
		card._drop.modulate.a = 1.0, HomeAnim.EASE_OUT, delay)


## O cartão de alguém (null se nunca apareceu), para quem vem de fora pousar em cima.
func tile(npc: String) -> FaceTile:
	return _tiles.get(npc)


func select(npc: String) -> void:
	_selected = npc
	for id: String in _tiles:
		(_tiles[id] as FaceTile).select(id == npc)


func enter(delay: float = 0.0) -> void:
	for i in _order.size():
		var card: FaceTile = _tiles[_order[i]]
		card.settle()
		_rise(card, delay + i * 45.0)


func leave() -> void:
	for i in _order.size():
		var card: FaceTile = _tiles[_order[i]]
		_anim.run(card._drop, 230, func(p: float) -> void:
			card._drop.position.y = DROP * p, HomeAnim.EASE_IN, i * 22.0)
