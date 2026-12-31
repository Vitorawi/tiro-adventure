class_name SaleNote
extends Control
## A notinha da venda: um papel preso por um alfinete, ao lado da cesta, com uma linha para cada produto escolhido (desenho,
## quantos e quanto vale). Em cada linha, o − tira um (segurar tira vários) e o × tira o produto inteiro.
## Só mostra e avisa: quem mexe na cesta é a `MarketStall`. Linhas que não cabem ficam na página seguinte (`NoteMore`).

signal less(id: String)
signal out(id: String)
signal holding(id: String, on: bool)

const WIDE := 164.0
const ROW := 44.0
const HEAD := 28.0
const FOOT := 13.0
const EDGE := 6.0  # borda e sombra do papel, para fora do nó
const INK := PageCard.INK
const MOVE := [0.4, 0.05, 0.3, 1.0]

var page := 0
var pages := 1

var _anim := HomeAnim.new()
var _paper := NinePatchRect.new()
var _box := Control.new()
var _more: Button
var _rows: Dictionary = {}
var _lines: Array[Dictionary] = []
var _focus := ""
var _room := 0.0
var _tall := 0.0
var _gone := false


func _init() -> void:
	name = "SaleNote"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_anim)
	_paper.name = "Paper"
	_paper.texture = MarketStall.art("note.png")
	_paper.patch_margin_top = 60
	_paper.patch_margin_bottom = 54
	_paper.patch_margin_left = 60
	_paper.patch_margin_right = 60
	_paper.scale = Vector2.ONE / 3.0
	_paper.position = Vector2(-EDGE, -EDGE)
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paper)
	HomeUi.text(self, "Na cesta", Rect2(0, 8, WIDE, 20), 14, PageCard.SOFT, INK, 0, "NoteTitle")
	_box.name = "Rows"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	pin(self, Vector2(WIDE / 2.0 - 8.0, -8), Color8(220, 70, 56))
	pivot_offset = Vector2(WIDE / 2.0, 0)


## `lines` = [{id, icon, count, value}] na ordem em que entraram; `focus` = o último tocado (a página dele aparece);
## `room` = altura que a tela oferece.
func fill(lines: Array[Dictionary], focus: String, room: float) -> void:
	if _gone:
		return
	var fits := maxi(2, floori((room - HEAD - FOOT) / ROW))
	var per := lines.size() if lines.size() <= fits else fits - 1
	pages = maxi(1, ceili(float(lines.size()) / maxi(1, per)))
	if focus != "" and (focus != _focus or lines.size() != _lines.size()):
		for i in lines.size():
			if str(lines[i].id) == focus:
				page = i / per
	_focus = focus
	_room = room
	_lines = lines
	page = clampi(page, 0, pages - 1)
	_show(lines.slice(page * per, (page + 1) * per), lines.size() - per)


func _show(visible_lines: Array[Dictionary], hidden: int) -> void:
	var first := _rows.is_empty()
	var wait := 0.0
	var ids := visible_lines.map(func(line: Dictionary) -> String: return str(line.id))
	for id: String in _rows.keys():
		if id not in ids:
			(_rows[id] as Row).leave(_anim)
			_rows.erase(id)
			wait = 110.0  # quem fica só sobe depois que a linha saiu, para uma não passar por cima da outra
	for i in visible_lines.size():
		var line := visible_lines[i]
		var id := str(line.id)
		var at := Vector2(0, HEAD + i * ROW)
		var row: Row = _rows.get(id)
		if row == null:
			row = Row.new(id)
			row.minus.pressed.connect(func() -> void: less.emit(id))
			row.minus.button_down.connect(func() -> void: holding.emit(id, true))
			row.minus.button_up.connect(func() -> void: holding.emit(id, false))
			row.cross.pressed.connect(func() -> void: out.emit(id))
			_box.add_child(row)
			_rows[id] = row
			row.position = at
			if not first:
				row.enter(_anim)
		elif not row.position.is_equal_approx(at):
			_anim.to(row, ^"position", at, 230.0, MOVE, wait)
		row.dress(line, i > 0, _anim)
	_dress_more(hidden, HEAD + visible_lines.size() * ROW)
	_grow(HEAD + visible_lines.size() * ROW + (ROW if hidden > 0 else 0.0) + FOOT, wait)


func _dress_more(hidden: int, y: float) -> void:
	if hidden <= 0:
		if _more != null:
			remove_child(_more)
			_more.queue_free()
			_more = null
		return
	if _more == null:
		_more = BagUi.plain_button(_turn)
		_more.name = "NoteMore"
		_more.custom_minimum_size = Vector2.ZERO
		add_child(_more)
		_more.size = Vector2(WIDE, ROW)
		HomeUi.text(_more, "", Rect2(20, 0, 80, ROW), 15, PageCard.SOFT, INK, 0, "Text")
		SeedBox.pic(_more, load(CookV2.DIR + "cv_arrow.png") as Texture2D, Rect2(104, 7, 30, 30), "Picture")
	_more.position = Vector2(0, y)
	(_more.get_node("Text") as Label).text = "%d de %d" % [page + 1, pages]


func _turn() -> void:
	Haptics.tap()
	page = (page + 1) % pages
	fill(_lines, _focus, _room)


func _grow(tall: float, wait: float = 0.0) -> void:
	size = Vector2(WIDE, tall)
	if _tall <= 0.0 or not is_inside_tree():
		_tall = tall
		_fit(tall)
		return
	if is_equal_approx(_tall, tall):
		return
	var from := _paper.size.y / 3.0 - EDGE * 2.0
	_tall = tall
	_anim.run(&"paper", 230, func(p: float) -> void: _fit(lerpf(from, tall, p)), MOVE, wait)


func _fit(tall: float) -> void:
	_paper.size = Vector2(WIDE + EDGE * 2.0, tall + EDGE * 2.0) * 3.0


# --- Movimento ----------------------------------------------------------------------

## Cai de cima e balança no alfinete.
func enter(delay: float = 0.0) -> void:
	modulate.a = 0.0
	_anim.run(&"note", 520, func(p: float) -> void:
		modulate.a = minf(1.0, p * 4.0)
		scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.55, 1.0], [0.6, 1.05, 1.0, 1.0], p))
		rotation = deg_to_rad(float(HomeAnim.keys([0.0, 0.35, 0.6, 0.8, 1.0], [-9.0, 4.0, -2.5, 1.0, 0.0], p))), HomeAnim.EASE_OUT, delay)


## A cesta ficou vazia: o papel sobe e some.
func leave() -> void:
	_retire()
	_anim.run(&"note", 200, func(p: float) -> void:
		modulate.a = 1.0 - p
		scale = Vector2.ONE * (1.0 - 0.3 * p), HomeAnim.EASE_IN, 0.0, queue_free)


## Vendido: a patinha carimba a notinha e ela voa para a mão de quem comprou (`to`, na tela da banca).
func sold(to: Vector2) -> void:
	_retire()
	if Motion.reduced or not is_inside_tree():
		queue_free()
		return
	scale = Vector2.ONE
	rotation = 0.0
	modulate.a = 1.0
	var stamp := SeedBox.pic(self, load(MissionBalloon.DIR + "stamp.png") as Texture2D, Rect2(WIDE / 2.0 - 40.0, _tall / 2.0 - 34.0, 80, 80), "Stamp")
	stamp.pivot_offset = Vector2(40, 40)
	stamp.rotation_degrees = -12.0
	_anim.run(&"stamp", 170, func(p: float) -> void:
		stamp.modulate.a = minf(1.0, p * 3.0)
		stamp.scale = Vector2.ONE * lerpf(2.2, 1.0, p), HomeAnim.EASE_IN)
	var start := position
	_anim.run(&"note", 420, func(p: float) -> void:
		position = start.lerp(to - Vector2(WIDE / 2.0, 0), p) - Vector2(0, 40.0 * 4.0 * p * (1.0 - p))
		scale = Vector2.ONE * lerpf(1.0, 0.2, p)
		rotation = deg_to_rad(-18.0) * p
		modulate.a = 1.0 if p < 0.8 else (1.0 - p) * 5.0, [0.45, 0.05, 0.55, 0.95], 420.0, queue_free)


func _retire() -> void:
	_gone = true
	name = "NoteLeaving"
	for button: Node in find_children("*", "Button", true, false):
		(button as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE


## Uma linha: desenho, "×3", a moeda com o valor, e os dois botões.
class Row extends Control:
	var id := ""
	var minus: Button
	var cross: Button
	var _picture: TextureRect
	var _count: Label
	var _value: Label
	var _dots := false
	var _shown := -1

	func _init(item: String) -> void:
		id = item
		name = "Line_" + item
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(WIDE, ROW)
		_picture = SeedBox.pic(self, null, Rect2(5, 6, 33, 33), "Picture")
		_picture.pivot_offset = Vector2(16, 28)
		_count = HomeUi.text(self, "", Rect2(40, 2, 40, 20), 16, INK, INK, 0, "LineCount")
		_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		SeedBox.pic(self, QuestArt.icon("coin"), Rect2(39, 22, 15, 15), "Coin")
		_value = HomeUi.text(self, "", Rect2(55, 20, 26, 18), 14, INK, INK, 0, "LineValue")
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		minus = _button("NoteMinus_" + item, "station_minus", Rect2(76, 0, 44, 44), Rect2(8, 6, 28, 32))
		cross = _button("NoteOut_" + item, "station_x", Rect2(119, 0, 44, 44), Rect2(7, 6, 28, 32))

	func _button(node_name: String, file: String, rect: Rect2, inside: Rect2) -> Button:
		var button := BagUi.plain_button(func() -> void: pass)
		button.name = node_name
		button.custom_minimum_size = Vector2.ZERO
		add_child(button)
		button.position = rect.position
		button.size = rect.size
		var look := SeedBox.pic(button, load(HomeUi.DIR + file + ".png") as Texture2D, inside, "Picture")
		look.pivot_offset = inside.size / 2.0
		button.button_down.connect(func() -> void: look.scale = Vector2.ONE * 0.88)
		button.button_up.connect(func() -> void: look.scale = Vector2.ONE)
		return button

	func dress(line: Dictionary, dots: bool, anim: HomeAnim) -> void:
		_picture.texture = line.icon
		_picture.texture_filter = UiKit.filter_for(line.icon) if line.icon != null else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_dots = dots
		queue_redraw()
		var n := int(line.count)
		HomeText.fit(_count, "×%d" % n, 38.0, [17, 16, 15, 14, 13] as Array[int], 1)
		HomeText.fit(_value, str(int(line.value)), 25.0, [15, 14, 13, 12] as Array[int], 1)
		if _shown >= 0 and n != _shown:
			anim.run(_picture, 220, func(p: float) -> void:
				_picture.scale = HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [Vector2.ONE, Vector2(1.16, 0.86), Vector2(0.96, 1.06), Vector2.ONE], p))
		_shown = n

	func _draw() -> void:
		if _dots:  # picotinho entre uma linha e outra
			draw_dashed_line(Vector2(10, 0), Vector2(WIDE - 10.0, 0), Color(0.54, 0.31, 0.14, 0.4), 1.5, 4.0)

	func enter(anim: HomeAnim) -> void:
		modulate.a = 0.0
		anim.run([get_instance_id(), "in"], 240, func(p: float) -> void:
			modulate.a = p
			_picture.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.3, 1.15, 1.0], p)), HomeAnim.EASE_OUT, 90.0)

	func leave(anim: HomeAnim) -> void:
		name = "LineLeaving"
		minus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		anim.stop([get_instance_id(), "in"])
		anim.stop([get_instance_id(), ^"position"])
		var x := position.x
		var from := modulate.a
		anim.run([get_instance_id(), "out"], 130, func(p: float) -> void:
			position.x = x + 26.0 * p
			modulate.a = from * (1.0 - p), HomeAnim.EASE_IN, 0.0, queue_free)


## Cabeça do alfinete que prende a notinha.
static func pin(host: Control, at: Vector2, color: Color) -> void:
	var head := Panel.new()
	head.name = "Pin"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = at
	head.size = Vector2(16, 16)
	var style := SeedBox._pill(color, 8, Color(0.25, 0.08, 0.02, 0.55), 1)
	style.shadow_color = Color(0.2, 0.08, 0.02, 0.35)
	style.shadow_size = 2
	style.shadow_offset = Vector2(1, 3)
	head.add_theme_stylebox_override("panel", style)
	host.add_child(head)
	HomeUi.patch(head, Rect2(3.5, 3, 5, 4), Color(1, 1, 1, 0.75), 2)
