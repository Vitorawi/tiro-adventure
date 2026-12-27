class_name BookPages
extends Control
## O livro aberto na bancada: a madeira, as duas folhas à vista e a folha que vira. Quem monta o conteúdo é o `BookSpread`.

signal swiped(direction: int)

const WIDE := 362.0
const SPINE := 181.0
const HALF := 151.0  # papel de cada lado
const LEAF_TOP := 33.0
const PAGE_W := 129.0  # conteúdo, a uns 9 pontos da beirada do papel e da dobra
const LEFT := 42.0
const RIGHT := 189.0
const TOP := 41.0
const SWIPE := 34.0
const DIR := "res://assets/sprites/ui/recipe_book/"

var spread: BookSpread
var tall := 240.0  # altura do conteúdo
var anim: HomeAnim

var _seats: Array[Control] = []
var _leaf := Node2D.new()
var _faces: Array[Control] = []
var _shades: Array[Panel] = []
var _turn: Dictionary = {}
var _press := Vector2.INF


func _init() -> void:
	name = "RecipeBook"
	mouse_filter = Control.MOUSE_FILTER_STOP


func build(motion: HomeAnim, height: float) -> void:
	anim = motion
	size = Vector2(WIDE, height)
	pivot_offset = Vector2(SPINE, height)
	tall = height - 88.0
	var shade := NotebookKit.paper(Color.TRANSPARENT, 22)
	shade.shadow_color = Color(0.2, 0.07, 0.01, 0.45)
	shade.shadow_size = 9
	shade.shadow_offset = Vector2(0, 7)
	NotebookKit.panel(self, Rect2(12, 18, WIDE - 24.0, height - 30.0), shade, "Shadow")
	var art := NinePatchRect.new()
	art.name = "Art"
	art.texture = KitchenFx.art(DIR + "book.png")
	art.patch_margin_top = 210
	art.patch_margin_bottom = 282
	art.scale = Vector2.ONE / 3.0
	art.size = Vector2(WIDE, height) * 3.0
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	for x: float in [LEFT, RIGHT]:
		_seats.append(NotebookKit.group(self, "Seat", Rect2(x, TOP, PAGE_W, tall)))
	_leaf.name = "Leaf"
	_leaf.position = Vector2(SPINE, LEAF_TOP + (height - 77.0) / 2.0)
	_leaf.hide()
	add_child(_leaf)
	var half := Vector2(HALF, height - 77.0)
	for side in 2:  # 0 = verso (deita à esquerda), 1 = frente (deita à direita)
		var face := NotebookKit.group(_leaf, ["Back", "Front"][side], Rect2(-HALF if side == 0 else 0.0, -half.y / 2.0, half.x, half.y))
		var paper := NotebookKit.fill(face, KitchenFx.art(DIR + "leaf.png"), Rect2(Vector2.ZERO, half), "Paper")
		paper.flip_h = side == 0
		var seat := NotebookKit.group(face, "Seat", Rect2(LEFT - (SPINE - HALF) if side == 0 else RIGHT - SPINE, TOP - LEAF_TOP, PAGE_W, tall))
		_faces.append(seat)
		var dark := NotebookKit.panel(face, Rect2(Vector2.ZERO, half), NotebookKit.paper(Color8(74, 32, 10), 9), "Shade")
		dark.modulate.a = 0.0
		_shades.append(dark)


func busy() -> bool:
	return not _turn.is_empty()


func _put(page: Control, seat: Control) -> void:
	if page.get_parent() != null:
		page.get_parent().remove_child(page)
	seat.add_child(page)
	page.position = Vector2.ZERO


func show_now(next: BookSpread) -> void:
	finish()
	if spread != null:
		spread.drop()
	spread = next
	for side in 2:
		_put(next.sides[side], _seats[side])


## A folha passa e a nova já está embaixo dela. `dir` 1 = para a frente.
func turn(next: BookSpread, dir: int, done: Callable = Callable()) -> void:
	if Motion.reduced or spread == null:
		show_now(next)
		if done.is_valid(): done.call()
		return
	finish()
	var old := spread
	spread = next
	_turn = {"old": old, "dir": dir, "done": done}
	if dir > 0:
		_put(old.sides[1], _faces[1])
		_put(next.sides[0], _faces[0])
		_put(next.sides[1], _seats[1])
	else:
		_put(old.sides[0], _faces[0])
		_put(next.sides[1], _faces[1])
		_put(next.sides[0], _seats[0])
	_leaf.show()
	anim.run(&"book_turn", 430, _pose, [0.45, 0.05, 0.35, 1.0], 0.0, finish)


func _pose(p: float) -> void:
	if _turn.is_empty():
		return
	var a := p if int(_turn.dir) > 0 else 1.0 - p
	var lift := sin(a * PI)
	var front := a < 0.5
	(_faces[1].get_parent() as Control).visible = front
	(_faces[0].get_parent() as Control).visible = not front
	_leaf.transform = Transform2D(Vector2(maxf(0.001, absf(cos(a * PI))), -0.13 * lift * (1.0 if front else -1.0)), Vector2(0, 1.0 + 0.05 * lift), _leaf.position)
	for shade: Panel in _shades:
		shade.modulate.a = lift * 0.34


## Termina na hora a folha que está virando.
func finish() -> void:
	if _turn.is_empty():
		return
	anim.stop(&"book_turn")
	var ended := _turn
	_turn = {}
	for side in 2:
		_put(spread.sides[side], _seats[side])
	(ended.old as BookSpread).drop()
	_leaf.hide()
	if (ended.done as Callable).is_valid():
		(ended.done as Callable).call()


# --- Dedo: passar de lado vira a folha ---------------------------------------------------------------

## O dedo já andou: os botões das folhas não contam (`BookSpread` pergunta).
var dragged := false


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and is_visible_in_tree():
		if button.pressed:
			dragged = false
			_press = button.global_position if get_global_rect().has_point(button.global_position) else Vector2.INF
		elif _press != Vector2.INF:
			var move := (button.global_position - _press) / get_global_transform().get_scale()
			_press = Vector2.INF
			if dragged and absf(move.x) > SWIPE and absf(move.x) > absf(move.y):
				swiped.emit(1 if move.x < 0.0 else -1)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _press != Vector2.INF and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		dragged = dragged or motion.global_position.distance_to(_press) > 10.0 * get_global_transform().get_scale().x
