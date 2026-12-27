class_name CardPager
extends Control
## Cartões em páginas, sem rolagem comum: a página do lado espia na beirada, o dedo arrasta de lado, tocar num cartão que
## espia vai até ele, e segurar um cartão repete (`held`). Reutilizável: `fill` recebe os conteúdos do `PageCard` na ordem;
## cartão que continua é aproveitado, o que sumiu encolhe e os outros deslizam para o lugar.
## O tamanho do nó é a janela (use a largura toda da tela); as bolinhas ficam em `dots_y`, embaixo dela.

signal tapped(id: String)
signal held(id: String)
signal turned(page: int)

const GAP := 7.0
const SLOP := 9.0
const HOLD_MS := 380
const REPEAT_MS := 130
const TOP := 8.0
const DOTS := 7

var cols := 3
var rows := 2
var card_size := PageCard.SIZE
var gap := GAP
var centered := false  # a última fileira, quando sobra lugar, fica no meio
var maker := func() -> PageCard: return PageCard.new()  # outro tipo de cartão (bilhete da carroça)
var prefix := "Card_"
var page := 0
var dots_y := 0.0

var _view := Control.new()
var _track := Control.new()
var _dots := HBoxContainer.new()
var _cards: Dictionary = {}
var _ids: Array[String] = []
var _x := 0.0
var _slide: Tween
var _finger: Dictionary = {}
var _anim := HomeAnim.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view.name = "View"
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_track.name = "Track"
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_track)
	_dots.name = "Dots"
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 0)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dots)
	add_child(_anim)
	set_process(false)


func per_page() -> int:
	return cols * rows


func pages() -> int:
	return maxi(1, ceili(float(_ids.size()) / per_page()))


func step() -> float:
	return cols * (card_size.x + gap)


func ids() -> Array[String]:
	return _ids.duplicate()


func card(id: String) -> PageCard:
	return _cards.get(id)


func _place(index: int) -> Vector2:
	var wide := step() - gap
	var side := (size.x - wide) / 2.0
	var few := 0.0
	if centered:
		var in_row := mini(cols, _ids.size() - index / cols * cols)
		few = (cols - in_row) * (card_size.x + gap) / 2.0
	elif _ids.size() < cols:  # uma fileira curta fica no meio
		few = (cols - _ids.size()) * (card_size.x + gap) / 2.0
	var slot := index % per_page()
	var drop := (card_size.y + gap) * 0.42 if rows > 1 and _ids.size() <= cols else 0.0  # uma fileira só: mais para o meio
	return Vector2(side + few + (index / per_page()) * step() + (slot % cols) * (card_size.x + gap), TOP + drop + (slot / cols) * (card_size.y + gap))


func layout() -> void:
	_view.size = size
	_dots.position = Vector2(0, dots_y)
	_dots.size = Vector2(size.x, 48)
	for i in _ids.size():
		(_cards[_ids[i]] as PageCard).position = _place(i)
	_set_x(-page * step())


## `list` = conteúdos do `PageCard`. `fresh` = outra lista (troca de aba): os cartões de antes saem e a página volta à primeira.
func fill(list: Array[Dictionary], fresh: bool = false) -> void:
	var before := _ids.duplicate()
	if fresh:
		for id: String in _cards:
			_forget(_cards[id])
		_cards.clear()
		before.clear()
		page = 0
	_ids.clear()
	for data: Dictionary in list:
		_ids.append(str(data.id))
	for id: String in before:
		if id not in _ids and _cards.has(id):
			_forget(_cards[id])
			_cards.erase(id)
	for i in list.size():
		var id := _ids[i]
		var node: PageCard = _cards.get(id)
		var at := _place(i)
		if node == null:
			node = maker.call()
			node.name = prefix + id
			node.pressed.connect(func() -> void: tapped.emit(id))
			_track.add_child(node)
			node.position = at
			_cards[id] = node
			if not fresh and not before.is_empty():
				node.enter(0.05)
		elif not node.position.is_equal_approx(at):
			_anim.to(node, ^"position", at, 230.0, [0.4, 0.05, 0.3, 1.0])
		_track.move_child(node, i)
		node.dress(list[i])
	if before.size() != _ids.size() or fresh:
		_build_dots()
	if page > pages() - 1:
		turn(pages() - 1)
	elif fresh:
		_set_x(-page * step())


## O nome fica livre já: a lista nova pode trazer o mesmo cartão.
func _forget(node: PageCard) -> void:
	node.name = "Leaving"
	_anim.stop([node.get_instance_id(), ^"position"])
	node.leave()


func _build_dots() -> void:
	for dot: Node in _dots.get_children():
		_dots.remove_child(dot)
		dot.queue_free()
	if pages() < 2:
		return
	for i in pages():
		var dot := SeedBox.Dot.new()
		dot.name = "PageDot_%d" % i
		dot.pressed.connect(func() -> void: turn(i))
		_dots.add_child(dot)
		dot.set_current(i == page, false)
	_window_dots()


## Lista comprida: só as bolinhas perto da página atual; a da ponta fica mais fraca quando há mais para lá.
func _window_dots() -> void:
	var first := clampi(page - DOTS / 2, 0, maxi(0, pages() - DOTS))
	for i in _dots.get_child_count():
		var dot := _dots.get_child(i) as Control
		dot.visible = i >= first and i < first + DOTS
		dot.modulate.a = 0.5 if (i == first and first > 0) or (i == first + DOTS - 1 and i < pages() - 1) else 1.0


func turn(to: int, animate: bool = true) -> void:
	var goal := clampi(to, 0, pages() - 1)
	var moved := goal != page
	page = goal
	for i in _dots.get_child_count():
		(_dots.get_child(i) as SeedBox.Dot).set_current(i == page, animate)
	_window_dots()
	if is_instance_valid(_slide):
		_slide.kill()
	var target := -page * step()
	if not animate or Motion.reduced or not is_inside_tree():
		_set_x(target)
	else:
		var from := _x
		_slide = create_tween()
		_slide.tween_method(func(p: float) -> void: _set_x(lerpf(from, target, HomeAnim.bezier([0.22, 1.0, 0.3, 1.0], p))), 0.0, 1.0, 0.36)
	if moved:
		turned.emit(page)


func page_of(id: String) -> int:
	return _ids.find(id) / per_page() if id in _ids else -1


## Vai até a página do cartão (o guia e o "Ir" pedem por aqui).
func show_id(id: String, animate: bool = true) -> void:
	var to := page_of(id)
	if to >= 0 and to != page:
		turn(to, animate)


func _set_x(x: float) -> void:
	_x = x
	_track.position.x = x


## Os cartões da página chegam um a um.
func enter(delay: float = 0.0) -> void:
	for i in _ids.size():
		if i / per_page() == page or i == (page + 1) * per_page():
			var slot := i % per_page()
			(_cards[_ids[i]] as PageCard).enter(delay + (slot % cols) * 0.038 + (slot / cols) * 0.055)


func busy() -> bool:
	return not _finger.is_empty() or _anim.busy() or (is_instance_valid(_slide) and _slide.is_running())


# --- Dedo ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_press(button.global_position)
		else:
			_release(button.global_position)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and not _finger.is_empty():
		if motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move(motion.global_position)
		else:
			_release(motion.global_position)  # o "soltar" se perdeu
		accept_event()


func _card_at(point: Vector2) -> String:
	for id: String in _ids:
		if (_cards[id] as PageCard).get_global_rect().has_point(point):
			return id
	return ""


func _press(point: Vector2) -> void:
	_let_go()
	if is_instance_valid(_slide):
		_slide.kill()
	var id := _card_at(point)
	var now := Time.get_ticks_msec()
	_finger = {"id": id, "start": point, "last": point, "mode": "", "x0": _x, "vel": 0.0, "time": now, "next": now + HOLD_MS}
	if id != "":
		(_cards[id] as PageCard).press(true)
	set_process(true)


## Pixels do dedo na escala dos cartões (a banca inteira é desenhada numa tela de 360 e ampliada).
func _zoom() -> float:
	return maxf(0.01, get_global_transform().get_scale().x)


func _move(point: Vector2) -> void:
	if str(_finger.mode) == "hold":
		return
	var delta: Vector2 = (point - (_finger.start as Vector2)) / _zoom()
	if str(_finger.mode) == "":
		if delta.length() < SLOP:
			return
		var id := str(_finger.id)
		if id != "" and _cards.has(id):
			(_cards[id] as PageCard).press(false)
		_finger.mode = "page" if pages() > 1 else "no"
	if str(_finger.mode) == "page":
		var now := Time.get_ticks_msec()
		var walked: float = (point.x - (_finger.last as Vector2).x) / _zoom()
		_finger.vel = lerpf(float(_finger.vel), walked / maxf(1.0, float(now - int(_finger.time))), 0.6)
		_finger.time = now
		var low := -(pages() - 1) * step()
		var x := float(_finger.x0) + delta.x
		if x > 0.0:
			x *= 0.32
		if x < low:
			x = low + (x - low) * 0.32
		_set_x(x)
	_finger.last = point


func _release(point: Vector2) -> void:
	if _finger.is_empty():
		return
	var info := _finger
	_finger = {}
	set_process(false)
	var id := str(info.id)
	if id != "" and _cards.has(id):
		(_cards[id] as PageCard).press(false)
	match str(info.mode):
		"":
			if id != "" and _card_at(point) == id:
				if page_of(id) != page:
					show_id(id)  # estava espiando na beirada: vai até ele
				else:
					(_cards[id] as PageCard).pressed.emit()
			else:
				turn(page)
		"page":
			var from := roundi(-float(info.x0) / step())
			var velocity := float(info.vel) if Time.get_ticks_msec() - int(info.time) < 120 else 0.0
			var to := from - int(signf(velocity)) if absf(velocity) > 0.25 else roundi(-_x / step())
			turn(clampi(to, from - 1, from + 1))


func _let_go() -> void:
	if _finger.is_empty():
		return
	var id := str(_finger.id)
	if id != "" and _cards.has(id):
		(_cards[id] as PageCard).press(false)
	_finger = {}
	set_process(false)
	_set_x(-page * step())


## Dedo parado em cima de um cartão: repete, cada vez um pouco mais depressa.
func _process(_delta: float) -> void:
	if _finger.is_empty():
		set_process(false)
		return
	var id := str(_finger.id)
	if str(_finger.mode) not in ["", "hold"] or id == "" or not _cards.has(id) or page_of(id) != page:
		return
	var now := Time.get_ticks_msec()
	if now < int(_finger.next):
		return
	var times := int(_finger.get("times", 0)) + 1
	_finger.times = times
	_finger.mode = "hold"
	_finger.next = now + maxi(55, REPEAT_MS - times * 6)
	held.emit(id)
