class_name NotebookBook
extends Control
## O livro aberto na mesa: as duas metades, a folha que vira (sozinha ou com o dedo) e a capa que abre e fecha.
## Ele só mexe nas folhas (`NotebookPage`); o que cada toque faz é da tela, avisada por `acted`.

signal acted(kind: String, value: Variant)
signal settled(view: Dictionary, by_finger: bool)

const WIDE := 358.0
const SPINE := 176.0  # a lombada, onde as folhas se encontram
const TOP := 9.0
const LEFT := SPINE - NotebookPage.HALF
const HALF := NotebookPage.HALF
const SLOP := 10.0
const TURN_MS := 470.0

static var dragging := false  # o dedo está virando a folha: nenhum botão conta

var anim: HomeAnim
var page: NotebookPage  # a folha à vista (ou a que está chegando, no meio de uma virada)
var tall := 180.0  # altura das folhas
var titles: Array[String] = ["Caderno", "do Tiro"]  # as duas linhas da capa
var beside := Callable()  # (direção) -> a folha vizinha, ou {} no fim
var _left: Node2D
var _right: Node2D
var _left_seat: Control
var _right_seat: Control
var _leaf: Node2D
var _front: Control
var _back: Control
var _front_shade: Panel
var _back_shade: Panel
var _floor_shade: Panel
var _over: Control  # a demonstração da Ajuda, por cima das duas folhas
var _cover: Node2D
var _block: Control
var _open := 1.0
var _turn: Dictionary = {}
var _press := Vector2.INF
var _press_at := 0


func _init() -> void:
	name = "Book"
	mouse_filter = Control.MOUSE_FILTER_STOP
	anim = HomeAnim.new()
	add_child(anim)


func _exit_tree() -> void:
	dragging = false


## Monta o livro nesta altura (de novo, quando a tela muda de tamanho). A folha à vista é refeita.
func build(height: float) -> void:
	finish_turn()
	var view: Dictionary = page.view if page != null else {}
	if page != null:
		page.drop()
		page = null
	for child: Node in get_children():
		if child != anim:
			remove_child(child)
			child.queue_free()
	_cover = null
	size = Vector2(WIDE, height + 18.0)
	tall = height - 33.0
	var shade := NotebookKit.paper(Color.TRANSPARENT, 26)
	shade.shadow_color = Color8(60, 25, 8, 105)
	shade.shadow_size = 11
	shade.shadow_offset = Vector2(0, 8)
	NotebookKit.panel(self, Rect2(8, 6, WIDE - 16, height - 8), shade, "Shadow")
	_block = _page_block(height)
	_left = _half("Left", 0.0, height)
	_right = _half("Right", 1.0, height)
	_left_seat = NotebookKit.group(_left, "Seat", Rect2(-HALF, TOP, HALF, tall))
	_right_seat = NotebookKit.group(_right, "Seat", Rect2(0, TOP, HALF, tall))
	_floor_shade = _shade_panel(self, Rect2(LEFT, TOP, HALF, tall))
	_leaf = Node2D.new()
	_leaf.name = "Leaf"
	_leaf.position = Vector2(SPINE, TOP + tall / 2.0)
	add_child(_leaf)
	_front = NotebookKit.group(_leaf, "Front", Rect2(0, -tall / 2.0, HALF, tall))
	_front_shade = _shade_panel(_front, Rect2(0, 0, HALF, tall))
	_back = NotebookKit.group(_leaf, "Back", Rect2(-HALF, -tall / 2.0, HALF, tall))
	_back_shade = _shade_panel(_back, Rect2(0, 0, HALF, tall))
	_leaf.hide()
	_over = NotebookKit.group(self, "Over", Rect2(LEFT, TOP, NotebookPage.WIDE, tall))
	if not view.is_empty():
		show_now(view)
	set_open(_open)


func _shade_panel(host: Node, box: Rect2) -> Panel:
	var node := NotebookKit.panel(host, box, NotebookKit.paper(Color8(70, 32, 8), 9), "Shade")
	node.modulate.a = 0.0
	return node


## Metade do livro (madeira e folhas de baixo), com o eixo na lombada para poder dobrar.
func _half(node_name: String, which: float, height: float) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	node.position.x = SPINE
	add_child(node)
	var window := NotebookKit.group(node, "Window", Rect2(-SPINE if which == 0.0 else 0.0, 0, SPINE if which == 0.0 else WIDE - SPINE, height + 18.0))
	window.clip_contents = true
	var art := NinePatchRect.new()
	art.name = "Art"
	art.texture = NotebookKit.art("book.png")
	art.patch_margin_top = 120
	art.patch_margin_bottom = 160
	var k := WIDE / art.texture.get_width()
	art.scale = Vector2.ONE * k
	art.size = Vector2(art.texture.get_width(), (height + 18.0) / k)
	art.position.x = 0.0 if which == 0.0 else -SPINE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	window.add_child(art)
	return node


# --- As folhas -----------------------------------------------------------------------------------

func _seat(which: NotebookPage) -> void:
	_put(which.sides[0], _left_seat)
	_put(which.sides[1], _right_seat)


func _put(side: Control, host: Control, under: Node = null) -> void:
	if side.get_parent() != null:
		side.get_parent().remove_child(side)
	host.add_child(side)
	side.position = Vector2.ZERO
	if under != null:
		host.move_child(side, 0)


func _make(view: Dictionary) -> NotebookPage:
	var fresh := _new_page(view)
	add_child(fresh)
	fresh.act.connect(func(kind: String, value: Variant) -> void:
		if _turn.is_empty() and _open >= 1.0:
			acted.emit(kind, value))
	return fresh


## A folha deste livro (o Diário de passeios tem a dele).
func _new_page(view: Dictionary) -> NotebookPage:
	return NotebookPage.new(view, tall)


## Troca a folha sem virar (primeira vez, ou a mesma coisa com um dado novo).
func show_now(view: Dictionary, enter: bool = false) -> void:
	finish_turn()
	if page != null:
		page.drop()
	page = _make(view)
	_seat(page)
	_place_stage()
	if enter:
		page.enter(anim)


func _place_stage() -> void:
	for child: Node in _over.get_children():
		child.queue_free()
	if page.stage != null:
		_over.add_child(page.stage)


## Vira até `view`. `dir` 1 = para a frente. A folha nova chega embaixo da que vira.
func turn_to(view: Dictionary, dir: int, ms: float = TURN_MS) -> void:
	begin(view, dir)
	if Motion.reduced:
		_end(true)
		return
	_run(1.0, ms)


func turning() -> bool:
	return not _turn.is_empty()


func begin(view: Dictionary, dir: int) -> void:
	finish_turn()
	var old := page
	page = _make(view)
	for child: Node in _over.get_children():
		child.queue_free()
	_turn = {"old": old, "dir": dir, "p": 0.0, "finger": false}
	if dir > 0:
		_put(old.sides[1], _front, _front_shade)
		_put(page.sides[0], _back, _back_shade)
		_put(page.sides[1], _right_seat)
	else:
		_put(old.sides[0], _back, _back_shade)
		_put(page.sides[1], _front, _front_shade)
		_put(page.sides[0], _left_seat)
	_floor_shade.position.x = LEFT if dir > 0 else SPINE
	_leaf.show()
	_pose(0.0)


## Onde a folha está: 0 = parada no lado de onde sai, 1 = deitada do outro lado.
func _pose(p: float) -> void:
	_turn.p = p
	var a := p if int(_turn.dir) > 0 else 1.0 - p
	var lift := sin(a * PI)
	var wide := absf(cos(a * PI))
	var front := a < 0.5
	_front.visible = front
	_back.visible = not front
	# A beirada solta sobe um pouco no meio do caminho: a folha parece vir para perto.
	_leaf.transform = Transform2D(Vector2(maxf(0.001, wide), -0.13 * lift * (1.0 if front else -1.0)), Vector2(0, 1.0 + 0.05 * lift), _leaf.position)
	_front_shade.modulate.a = lift * 0.34
	_back_shade.modulate.a = lift * 0.3
	_floor_shade.modulate.a = lift * 0.16


func _run(to: float, ms: float) -> void:
	var from := float(_turn.p)
	anim.run("turn", ms * maxf(0.3, absf(to - from)), func(t: float) -> void:
		if not _turn.is_empty():
			_pose(lerpf(from, to, 2.0 * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0)),
		HomeAnim.LINEAR, 0, func() -> void: _end(to >= 1.0))


func _end(accept: bool) -> void:
	if _turn.is_empty():
		return
	anim.stop("turn")
	var turn := _turn
	_turn = {}
	var old: NotebookPage = turn.old
	var gone := old if accept else page
	page = page if accept else old
	_seat(page)
	gone.drop()
	_leaf.hide()
	_floor_shade.modulate.a = 0.0
	_place_stage()
	if accept:
		page.enter(anim)
		settled.emit(page.view, bool(turn.finger))
	elif page.stage != null:
		page.stage.play()


## Termina na hora a virada em andamento.
func finish_turn() -> void:
	if turning():
		_end(true)


# --- O dedo ---------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = event.global_position
			_press_at = Time.get_ticks_msec()
		else:
			_release(event.global_position)
	elif event is InputEventMouseMotion and _press != Vector2.INF:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
			_release(event.global_position)
		else:
			_drag(event.global_position)


func _drag(at: Vector2) -> void:
	var move := (at - _press) / get_global_transform().get_scale()
	if not dragging:
		if absf(move.x) < SLOP or absf(move.x) < absf(move.y) or _open < 1.0 or not beside.is_valid():
			return
		if turning():
			finish_turn()
		var dir := 1 if move.x < 0.0 else -1
		var next: Dictionary = beside.call(dir)
		if next.is_empty():
			return
		dragging = true
		begin(next, dir)
		_turn.finger = true
	if dragging and turning():
		_pose(clampf(-move.x * int(_turn.dir) / 250.0, 0.0, 1.0))


func _release(at: Vector2) -> void:
	if _press == Vector2.INF:
		return
	_press = Vector2.INF
	if not dragging:
		return
	# O botão embaixo do dedo recebe este mesmo soltar antes do livro: só agora ele volta a valer.
	dragging = false
	if turning():
		var p := float(_turn.p)
		_run(1.0 if p > 0.3 or (p > 0.04 and Time.get_ticks_msec() - _press_at < 280) else 0.0, 420.0)


# --- Abrir e fechar -------------------------------------------------------------------------------

## 0 = fechado no meio da mesa, 1 = aberto. A tela anda com o livro; aqui só a capa e as metades.
func set_open(p: float) -> void:
	_open = p
	var ready_now := p >= 1.0
	if ready_now:
		if _cover != null:
			_cover.queue_free()
			_cover = null
	elif _cover == null:
		_build_cover()
	_left.visible = p > 0.5
	_left.scale.x = 1.0 if ready_now else maxf(0.001, absf(cos(p * PI)))
	_left.position.x = SPINE
	if _cover != null:
		_cover.visible = p <= 0.5
		_cover.transform = Transform2D(Vector2(maxf(0.001, cos(p * PI)), -0.16 * sin(p * PI)), Vector2(0, 1), Vector2(SPINE, 0))
	for half: Node2D in [_left, _right]:  # a fitinha do meio só desce quando o livro se abre
		(half.get_node("Window") as Control).size.y = size.y - 18.0 * clampf(2.0 - p * 2.0, 0.0, 1.0)
	(get_node("Shadow") as Panel).position.x = 8.0 if p > 0.5 else SPINE
	(get_node("Shadow") as Panel).size.x = (WIDE - 16.0) if p > 0.5 else WIDE - SPINE - 6.0
	var rest := maxf(0.0, 1.0 - p * 5.0)
	_block.visible = rest > 0.0
	_block.position = Vector2(SPINE + 6.0 * rest, 8.0 * rest)
	_over.visible = ready_now


func _page_block(height: float) -> Control:
	var box := NotebookKit.group(self, "PageBlock", Rect2(SPINE, 0, WIDE - SPINE, height))
	var ribbon := Polygon2D.new()
	ribbon.polygon = PackedVector2Array([Vector2(0, 0), Vector2(15, 0), Vector2(15, 26), Vector2(7.5, 20), Vector2(0, 26)])
	ribbon.color = Color8(214, 52, 42)
	ribbon.position = Vector2(box.size.x - 50.0, height - 8.0)
	box.add_child(ribbon)
	NotebookKit.panel(box, Rect2(Vector2.ZERO, box.size), NotebookKit.paper(Color8(245, 226, 184), 26, Color8(107, 47, 18), 3), "Paper")
	return box


func _build_cover() -> void:
	_cover = Node2D.new()
	_cover.name = "Cover"
	add_child(_cover)
	var tall_box := size.y - 18.0
	var w := WIDE - SPINE
	var face := NotebookKit.group(_cover, "Face", Rect2(0, 0, w, tall_box))
	PlayBox.wood(NotebookKit.group(face, "Wood", Rect2(0, 0, w, tall_box)))
	NotebookKit.fill(face, NotebookKit.fade("crease", [Color(0.2, 0.07, 0.0, 0.0), Color(0.2, 0.07, 0.0, 0.42), Color(1.0, 0.8, 0.5, 0.25), Color(1, 0.8, 0.5, 0)], [0.0, 0.4, 0.6, 1.0], Vector2(0, 0.5), Vector2(1, 0.5)),
		Rect2(17, 10, 12, tall_box - 20.0), "Crease")
	for i: int in 2:
		NotebookKit.text(face, titles[i], Rect2(30, tall_box * 0.17 + 25.0 * i, w - 46.0, 28), [23], Color8(255, 233, 189), "Title%d" % i, 1, 0, Color8(74, 32, 9), 5)
	var disc := NotebookKit.pic(face, KitchenFx.art("res://assets/sprites/ui/recipe_book/rb_tab.png"), Rect2(w / 2.0 + 6.0 - 38.0, tall_box * 0.64 - 38.0, 76, 76), "Disc")
	NotebookKit.pic(disc, KitchenFx.art("res://assets/sprites/ui/day/paw_gold.png"), Rect2(17, 15, 42, 42), "Paw")


## Onde o desenho grande pousa, na conta do livro.
func spot() -> Vector2:
	return Vector2(LEFT, TOP) + (page.spot if page != null else Vector2.ZERO)
