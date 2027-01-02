class_name BoxDemo
extends Control
## A mãozinha joga sozinha na caixa do Feirante, em laço, enquanto ele explica: peças de mentira por cima da tela de
## verdade. Nada do jogo muda. Cada cena é uma função do tempo (`_goal`, `_cook`, `_shut`, `_two`, `_old`, `_tip`, `_follow`), então repete sem sobras.
## Quem liga é o guia (`BoxBoard.guide_point("@box_demo_<cena>")`); ao sair, `stop()` devolve tudo ao lugar.

const LONG := {"goal": 6.4, "cook": 6.2, "close": 5.2, "two": 5.0, "old": 4.0, "tip": 4.2, "follow": 5.4}
const BOWL := "res://assets/sprites/ui/recipe_book/rb_bowl_%s.png"
const HAND := Vector2(46, 82)
const TIP := Vector2(27, 3)

var scene := ""
var _board: BoxBoard
var _t := 0.0
var _was := 0.0
var _hand: TextureRect
var _bits := {}                      # nome -> peça que voa
var _landed: Array[TextureRect] = [] # prato de mentira em cada lugar, atrás da tábua da frente


func setup(board: BoxBoard) -> void:
	name = "BoxDemo"
	_board = board
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(id: String) -> void:
	if id == scene:
		return
	stop()
	scene = id
	_t = 0.0
	_was = 0.0
	var types: Array = _board._view.types
	for i in 3:
		var bowl := load(BOWL % str(types[i])) as Texture2D
		_bits["dish%d" % i] = _bit(bowl, 78.0)
		var spot := _board._slot_center(str(types[i])) - _board._crate.position
		var down := _board._pic(_board._crate, bowl, Rect2(spot - Vector2(39, 37), Vector2(78, 78)), "DemoDish_%d" % i)
		down.pivot_offset = Vector2(39, 70)
		_board._crate.move_child(down, _board._crate_front.get_index())
		_landed.append(down)
	match scene:
		"cook":
			_bits["pot"] = _bit(load("res://assets/sprites/ui/kitchen/tab_invent.png") as Texture2D, 118.0)
			for k in 2:
				_bits["ing%d" % k] = _bit(BoxBoard.ingredient_art(str(_food(k)[0])), 44.0)
		"close":
			_bits["lid"] = _board._pic(self, BoxBoard.art("lid.png"), Rect2(Vector2.ZERO, BoxBoard.LID), "Lid")
			_bits["gift"] = _bit(BoxBoard.art("gift.png"), 104.0)
		"tip":
			_bits["lamp"] = _bit(BoxBoard.art("lamp.png"), 34.0)
			_bits["ing0"] = _bit(BoxBoard.ingredient_art(str(_food(0)[0])), 42.0)
		"two":
			_bits["lid"] = _board._pic(self, BoxBoard.art("lid.png"), Rect2(Vector2.ZERO, BoxBoard.LID), "Lid")
		"follow":
			_bits["note"] = _note()
			_bits["pot"] = _bit(load("res://assets/sprites/ui/kitchen/tab_invent.png") as Texture2D, 104.0)
			_bits["lamp"] = _bit(BoxBoard.art("lamp.png"), 34.0)
			_bits["ing0"] = _bit(BoxBoard.ingredient_art(str(_food(0)[0])), 40.0)
	if scene in ["old", "tip", "two"]:
		for k in 2:
			_bits["star%d" % k] = _bit(load(BoxBoard.STAR_ON) as Texture2D, 29.0)
	if scene == "old":
		_bits["seal"] = _board._plaque(self, "Repetido", Rect2(0, 0, 84, 25), 14)
	_hand = _board._pic(self, load("res://assets/sprites/ui/cook_together/hand.png") as Texture2D, Rect2(Vector2.ZERO, HAND), "DemoHand")
	_hand.pivot_offset = TIP
	_hide_real(true)
	_show(3.9 if Motion.reduced and scene not in ["cook", "goal"] else 5.2 if Motion.reduced else 0.0)


func stop() -> void:
	if scene == "":
		return
	scene = ""
	for piece: Node in get_children():
		remove_child(piece)
		piece.queue_free()
	for piece: TextureRect in _landed:
		if is_instance_valid(piece):
			piece.queue_free()
	_landed.clear()
	_bits.clear()
	_hide_real(false)


## Os pratos já postos e a prateleira dão lugar à demonstração (e voltam como estavam).
func _hide_real(on: bool) -> void:
	for type: String in _board._slots:
		var slot: Dictionary = _board._slots[type]
		for part: String in ["dish", "clues", "check"]:
			if is_instance_valid(slot[part]):
				(slot[part] as Control).modulate.a = 0.0 if on else 1.0
	_board._shelf_box.modulate.a = 0.0 if on else 1.0
	_full_tray()
	_all_stars()
	if not on:
		_board._sync_tray()


func _full_tray() -> void:
	for id: String in _board._tray_icons:
		for icon: TextureRect in _board._tray_icons[id].icons:
			icon.modulate = Color.WHITE
			icon.scale = Vector2.ONE


func _all_stars() -> void:
	for k in _board._value_stars.size():
		_board._value_stars[k].texture = load(BoxBoard.STAR_ON if scene != "" or k < _board._value_shown else BoxBoard.STAR_OFF) as Texture2D


func _process(delta: float) -> void:
	if scene == "":
		return
	if _board.phase != "fill":
		stop()
		return
	if Motion.reduced:
		return
	_was = _t
	_t += delta
	if _t >= float(LONG[scene]):
		_t = 0.0
		_was = 0.0
		_full_tray()
		_all_stars()
	_show(_t)


func _show(t: float) -> void:
	for id: String in _bits:
		(_bits[id] as Control).visible = false
	for piece: TextureRect in _landed:
		piece.visible = false
	_hand.visible = false
	modulate.a = 1.0
	match scene:
		"goal": _goal(t)
		"cook": _cook(t)
		"close": _shut(t)
		"two": _two(t)
		"old": _old(t)
		"tip": _tip(t)
		"follow": _follow(t)


# --- Cenas --------------------------------------------------------------------------------

## O desafio: só com o que está na bandeja (a mão passa por ela), sair com três pratos.
func _goal(t: float) -> void:
	var from := _board._tray.position + Vector2(44, 52)
	var to := _board._tray.position + Vector2(308, 52)
	var p := _ease(t, 0.5, 1.0)
	_point(from.lerp(to, p), clampf((t - 0.2) * 5.0, 0.0, 1.0) * (1.0 - clampf((t - 1.6) * 5.0, 0.0, 1.0)))
	var k := 0
	for id: String in _board._tray_icons:
		for icon: Control in _board._tray_icons[id].icons:
			icon.scale = Vector2.ONE * (1.0 + 0.3 * _bump(t, 0.55 + k * 0.11))
			k += 1
	for i in 3:
		_carry("dish%d" % i, i, t, 1.75 + i * 1.1, Vector2(180, _low() + 40.0))


## Ingrediente da bandeja -> panela -> prato -> lugar. O que foi usado some da bandeja.
func _cook(t: float) -> void:
	var pot := Vector2(180, _low() + 72.0)
	var shake := sin(t * 34.0) * 0.07 if t > 2.5 and t < 3.1 else 0.0
	_put("pot", pot, _pop(t, 0.0) * (1.0 + 0.12 * _bump(t, 1.35) + 0.12 * _bump(t, 2.45)), shake)
	for k in 2:
		var start := 0.55 + k * 1.1
		var food := _food(k)
		var from := _board._tray_center(str(food[0]), int(food[1]))
		if t < start + 0.8 and t >= start:
			var at := _arc(from, pot - Vector2(0, 22), _ease(t, start + 0.12, 0.62), 40.0)
			_put("ing%d" % k, at, lerpf(1.12, 0.7, _ease(t, start + 0.5, 0.3)))
		if t >= start:
			(_board._tray_icons[str(food[0])].icons[int(food[1])] as Control).modulate = Color(0, 0, 0, 0.17)
		_hold(t, start, from, pot - Vector2(0, 22), 0.62, 40.0)
	if _now(t, 3.1):
		_board._sparkle(pot - Vector2(0, 20), 8, 62.0)
	if t >= 3.1:
		_carry("dish0", 0, t, 3.1, pot - Vector2(0, 46))


## A caixa cheia fecha, as estrelas pulam e sai o presente.
func _shut(t: float) -> void:
	for i in 3:
		_land(i, t, 0.1 + i * 0.12)
	var on := _board._crate.position + Vector2(2, BoxBoard.LID_ON)
	var lid := _bits.lid as Control
	lid.visible = t > 0.9
	lid.modulate.a = clampf((t - 0.9) * 5.0, 0.0, 1.0)
	lid.position = on - Vector2(0, 84.0 * (1.0 - _ease(t, 1.1, 0.75)))
	var grip := lid.position + Vector2(212, 52)
	_point(grip, clampf((t - 0.9) * 4.0, 0.0, 1.0) * (1.0 - clampf((t - 2.1) * 4.0, 0.0, 1.0)))
	if _now(t, 1.85):
		_board._dust(_board._crate.position + Vector2(14, 150), -1)
		_board._dust(_board._crate.position + Vector2(342, 150), 1)
	for k in _board._value_stars.size():
		_board._value_stars[k].scale = Vector2.ONE * (1.0 + 0.55 * _bump(t, 2.1 + k * 0.13))
	var gift := Vector2(180, _low() + 66.0)
	if t > 3.1:
		_put("gift", gift, _pop(t, 3.1), sin(t * 9.0) * 0.05)
	if _now(t, 3.2):
		_board._sparkle(gift, 9, 78.0)


## Dois pratos também vão: duas estrelas apagam e a tampa fecha do mesmo jeito.
func _two(t: float) -> void:
	for i in 2:
		_land(i, t, 0.1 + i * 0.15)
	_drop_stars(t, 0.9, 2)
	var lid := _bits.lid as Control
	lid.visible = t > 1.9
	lid.modulate.a = clampf((t - 1.9) * 5.0, 0.0, 1.0)
	lid.position = _board._crate.position + Vector2(2, BoxBoard.LID_ON) - Vector2(0, 84.0 * (1.0 - _ease(t, 2.1, 0.75)))
	_point(lid.position + Vector2(212, 52), clampf((t - 1.9) * 4.0, 0.0, 1.0) * (1.0 - clampf((t - 3.1) * 4.0, 0.0, 1.0)))
	for k in _board._value_stars.size() - 2:  # as quatro que ficam
		_board._value_stars[k].scale = Vector2.ONE * (1.0 + 0.45 * _bump(t, 3.0 + k * 0.13))


## Prato que já foi numa caixa: duas estrelas apagam.
func _old(t: float) -> void:
	_carry("dish0", 0, t, 0.35, Vector2(180, _low() + 40.0))
	var seal := _bits.seal as Control
	seal.visible = true
	seal.position = (_bits.dish0 as Control).position + Vector2(-3, -20) if t < 1.55 else _board._slot_center(str(_board._view.types[0])) + Vector2(-42, -62)
	seal.modulate.a = clampf((t - 0.35) * 5.0, 0.0, 1.0)
	_drop_stars(t, 1.9, 2)


## A mão toca na Dica: uma estrela vai embora e um ingrediente que dá certo acende no lugar dele.
func _tip(t: float) -> void:
	var button := _board._deal.position + _board._tip.position + _board._tip.size * Vector2(0.4, 0.62)
	_point(button + Vector2(0, 18.0 * (1.0 - _ease(t, 0.3, 0.4)) + 5.0 * _bump(t, 0.9)), clampf(t * 4.0, 0.0, 1.0) * (1.0 - clampf((t - 1.5) * 4.0, 0.0, 1.0)))
	_drop_stars(t, 1.0, 1)
	var slot := _board._slot_center(str(_board._view.types[0]))
	if t > 1.2 and t < 2.1:
		_put("lamp", _arc(button, slot, _ease(t, 1.2, 0.8), 30.0), 1.2)
	if t >= 2.05:
		_put("ing0", slot, _pop(t, 2.05) * (1.0 + 0.08 * sin(t * 6.0)))
	if _now(t, 2.1):
		_board._sparkle(slot, 8, 50.0)


## A dica vai junto para a cozinha: acende no papel do alto do Inventar e diz o que jogar na panela.
func _follow(t: float) -> void:
	var at := Vector2(180, _low() + 18.0)
	var pot := Vector2(180, _low() + 104.0)
	_put("note", at, _pop(t, 0.0))
	_put("pot", pot, _pop(t, 0.1) * (1.0 + 0.12 * _bump(t, 3.75)))
	var button := _board._deal.position + _board._tip.position + _board._tip.size * Vector2(0.4, 0.62)
	var seat := at + Vector2(-84.0, 8.0)
	if t > 0.6 and t < 1.5:
		_put("lamp", _arc(button, seat, _ease(t, 0.6, 0.8), 20.0), 1.2)
	(_bits.note.get_node("Glow") as Control).modulate.a = clampf((t - 1.4) * 5.0, 0.0, 1.0) * (0.8 + 0.2 * sin(t * 6.0))
	if _now(t, 1.45):
		_board._sparkle(seat, 7, 42.0)
	if t >= 2.5 and t < 3.9:
		_put("ing0", _arc(seat, pot - Vector2(0, 20), _ease(t, 2.9, 0.8), 30.0), lerpf(1.15, 0.7, _ease(t, 3.4, 0.35)))
	_hold(t, 2.75, seat, pot - Vector2(0, 20), 0.8, 30.0)
	if _now(t, 3.8):
		_board._sparkle(pot - Vector2(0, 20), 8, 56.0)


# --- Peças --------------------------------------------------------------------------------

## A mão pega em `from`, leva ao lugar `i` e solta.
func _carry(id: String, i: int, t: float, start: float, from: Vector2) -> void:
	var to := _board._slot_center(str(_board._view.types[i]))
	if t < start:
		return
	if t < start + 1.15:
		_put(id, _arc(from, to, _ease(t, start + 0.4, 0.7), 20.0), _pop(t, start) * (1.0 + 0.1 * _ease(t, start + 0.3, 0.15)))
	else:
		_land(i, t, start + 1.15)
	_hold(t, start + 0.25, from, to, 0.7, 20.0)


func _land(i: int, t: float, at: float) -> void:
	if t < at:
		return
	_landed[i].visible = true
	_landed[i].scale = Vector2(1.0 + 0.12 * _bump(t, at + 0.1), 1.0 - 0.12 * _bump(t, at + 0.1))
	if _now(t, at):
		_board._sparkle(_board._slot_center(str(_board._view.types[i])), 5, 44.0)


func _drop_stars(t: float, at: float, many: int) -> void:
	var last := _board._value_stars.size() - 1
	for k in many:
		var star := _board._value_stars[last - k]
		var p := (t - at - k * 0.2) / 0.8
		star.texture = load(BoxBoard.STAR_ON if p < 0.0 else BoxBoard.STAR_OFF) as Texture2D
		if p > 0.0 and p < 1.0:
			var from := _board._value.position + star.position + Vector2(14.5, 14.5)
			_put("star%d" % k, from + Vector2(26.0 * p, 120.0 * p * p - 34.0 * p), 1.3, p * 3.0, 1.0 - p * p)


## A mão segurando alguma coisa de `from` a `to`: chega, aperta, leva, solta.
func _hold(t: float, start: float, from: Vector2, to: Vector2, seconds: float, arc: float) -> void:
	if t < start - 0.25 or t > start + seconds + 0.5:
		return
	var p := _ease(t, start + 0.15, seconds)
	_point(_arc(from, to, p, arc) + Vector2(4, 12), clampf((t - start + 0.25) * 6.0, 0.0, 1.0) * (1.0 - clampf((t - start - seconds - 0.2) * 5.0, 0.0, 1.0)),
		0.9 if t > start and p < 1.0 else 1.0)


func _point(tip: Vector2, alpha: float, zoom: float = 1.0) -> void:
	if alpha <= 0.0:
		return
	_hand.visible = true
	_hand.position = tip - TIP
	_hand.modulate.a = alpha
	_hand.scale = Vector2.ONE * zoom


func _bit(texture: Texture2D, side: float) -> TextureRect:
	var piece := _board._pic(self, texture, Rect2(0, 0, side, side), "DemoBit")
	piece.pivot_offset = Vector2(side, side) / 2.0
	piece.visible = false
	return piece


## O papel do pedido, como ele aparece no alto do Inventar.
func _note() -> Control:
	var note := Control.new()
	note.name = "DemoNote"
	note.size = Vector2(250, 62)
	note.pivot_offset = note.size / 2.0
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(note)
	HomeUi.patch(note, Rect2(Vector2.ZERO, note.size), Color8(255, 232, 170), 14).name = "Paper"
	HomeUi.text(note, "No alto do Inventar", Rect2(0, 1, 250, 20), 13, BoxBoard.INK, BoxBoard.INK, 0, "Say")
	_board._pic(note, BoxBoard.art("disc_on.png"), Rect2(18, 16, 46, 46), "Glow")
	var k := 0
	var first := str(_food(0)[0])
	var foods: Array = [first] + (_board._tray_icons.keys() as Array).filter(func(id: String) -> bool: return id != first)
	for id: String in foods.slice(0, 4):
		_board._pic(note, BoxBoard.ingredient_art(id), Rect2(24 + k * 56, 22, 34, 34), "Food_%d" % k).modulate.a = 1.0 if k == 0 else 0.55
		k += 1
	note.visible = false
	return note


func _put(id: String, center: Vector2, zoom: float = 1.0, turn: float = 0.0, alpha: float = 1.0) -> void:
	var piece := _bits[id] as Control
	piece.visible = zoom > 0.01
	piece.position = center - piece.size / 2.0
	piece.scale = Vector2.ONE * zoom
	piece.rotation = turn
	piece.modulate.a = alpha


## O k-ésimo ingrediente da demonstração: [nome, qual dos desenhos]. Primeiro o que mais aparece, depois outro.
func _food(k: int) -> Array:
	var most := BoxGuide.most_of(_board._view.limits)
	if k == 0:
		return [most, (_board._tray_icons[most].icons as Array).size() - 1]
	for id: String in _board._tray_icons:
		if id != most:
			return [id, (_board._tray_icons[id].icons as Array).size() - 1]
	return [most, 0]


## Onde começa a madeira livre, embaixo da bandeja.
func _low() -> float:
	return float(_board._gap.shelf)


func _now(t: float, at: float) -> bool:
	return _was < at and t >= at


static func _ease(t: float, at: float, seconds: float) -> float:
	return smoothstep(0.0, 1.0, (t - at) / seconds)


static func _pop(t: float, at: float) -> float:
	return float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.14, 1.0], clampf((t - at) / 0.28, 0.0, 1.0)))


static func _bump(t: float, at: float) -> float:
	return sin(clampf((t - at) / 0.32, 0.0, 1.0) * PI)


static func _arc(from: Vector2, to: Vector2, p: float, high: float) -> Vector2:
	return from.lerp(to, p) - Vector2(0, sin(p * PI) * high)
