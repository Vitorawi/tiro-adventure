class_name LakeHelps
extends Control
## A folha das ajudas: cada cartão mostra, em desenho animado, o que ela faz. Porte de `#ajudas` (`tools/lab_briga`), com a
## aba das boias. Tudo desenhado com o `LakePen` em u, na escala da cena; os toques são botões transparentes por cima.
## Nós (testes): `HelpsClose`, `Help_<id>`, `HelpNone`, `HelpsTab_help`, `HelpsTab_float`, `Float_<id>`.

const LOCK := "res://assets/sprites/ui/home/farm_lock.png"
const DIM := Color8(6, 26, 56, 153)
const WOOD := Color("9a6430")
const RIM := Color("8a5a33")
const SHADOW := Color8(74, 36, 8, 115)
const SOFT := Color("6b3f16")
const LOCKED := Color("b0311f")
const BEHIND := Color("0b4a74")
const BOX_W := 348.0
const BOX_EDGE := 13.0
const BOX_K := 1.147  ## bordas da caixa com 13 u
const CARD := Vector2(156, 147)
const CARD_K := 0.9375  ## bordas do cartão com 10 u
const CARD_ON_K := 0.834
const DEMO := Vector2(156, 74)
const DEMO_AT := Rect2(8, 8, 140, 66.4)
const FLOAT_CELL := Vector2(77, 138)
const RISE := 0.32
const PICK_WAIT := 0.16

var game: LakeGame
var clock := 0.0
var _pen := LakePen.new()
var _dim: ColorRect
var _box: Control
var _page: Control  ## o que muda ao trocar de aba
var _tab := "help"
var _tabs := false
var _height := 530.0
var _lock: Texture2D
var _cards: Dictionary = {}  ## id -> cartão
var _demos: Array[Control] = []
var _rise := 0.0
var _rest := Vector2.ZERO
var _shake: Dictionary = {}  ## id -> segundos que ainda treme
var _pick := ""
var _pick_left := -1.0
var _pick_time := 1.0  ## desde que foi escolhido (o selo estala)


func setup(p_game: LakeGame) -> void:
	game = p_game
	_lock = load(LOCK) as Texture2D
	position = Vector2.ZERO
	size = game.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.size = size
	_dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			game.close_helps())
	add_child(_dim)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_box.draw.connect(_draw_box)
	add_child(_box)
	_tabs = GameState.lake_floats().filter(func(skin: Dictionary) -> bool: return bool(skin.owned)).size() > 1
	_pick = game.run.piece
	_build()
	_rise = RISE if Motion.reduced else 0.0
	_place()


func _build() -> void:
	if _page != null:
		_box.remove_child(_page)
		_page.queue_free()
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_cards.clear()
	_demos.clear()
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_page)
	var top := BOX_EDGE + 12.0 + (48.0 if _tabs else 33.0)
	if _tab == "float":
		_height = top + FLOAT_CELL.y * 2.0 + 4.0 + 2.0 + BOX_EDGE
		_build_floats(top)
	else:
		var none := game.run.piece != ""
		_height = top + CARD.y * 3.0 + 16.0 + (58.0 if none else 0.0) + 2.0 + BOX_EDGE
		_build_helps(top, none)
	if _tabs:
		_tab_button("help", "Ajudas", 54.0)
		_tab_button("float", "Boias", 178.0)
	_button(_box, "HelpsClose", Rect2(303, -5, 48, 48), func() -> void: game.close_helps())
	_place()
	_box.queue_redraw()


## Presa embaixo; passou da altura livre, encolhe inteira.
func _place() -> void:
	var k := game.scale_u()
	var origin := game.to_screen(Vector2.ZERO) - game.global_position
	var bottom := (size.y - origin.y) / k - 6.0 - game.scene.safe_bottom
	var free := bottom - (-origin.y / k + 12.0)
	var s := minf(1.0, free / _height)
	_box.size = Vector2(BOX_W, _height)
	_box.scale = Vector2.ONE * k * s
	_rest = origin + Vector2((360.0 - BOX_W * s) * 0.5, bottom - _height * s) * k
	_box.position = _rest + Vector2(0.0, (1.0 - _ease(_rise / RISE)) * (size.y - _rest.y))


## cubic-bezier(.2, 1.2, .45, 1): sobe e dá um pulinho no fim.
func _ease(x: float) -> float:
	var lo := 0.0
	var hi := 1.0
	for i in 16:
		var u := (lo + hi) * 0.5
		if bezier_interpolate(0.0, 0.2, 0.45, 1.0, u) < x:
			lo = u
		else:
			hi = u
	return 1.0 if x >= 1.0 else bezier_interpolate(0.0, 1.2, 1.0, 1.0, lo)


func _button(parent: Control, node_name: String, rect: Rect2, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.position = rect.position
	button.size = rect.size
	parent.add_child(button)
	return button


func _tab_button(tab: String, caption: String, x: float) -> void:
	var button := _button(_box, "HelpsTab_" + tab, Rect2(x, 20, 116, 48), _switch.bind(tab))
	button.set_meta("caption", caption)


func _switch(tab: String) -> void:
	if tab == _tab:
		return
	_tab = tab
	if tab == "float":
		GameState.see_lake_floats()
	_build()


func _build_helps(top: float, none: bool) -> void:
	var order: Array = LakeFishing.data().helps.keys()
	for i in order.size():
		var id := str(order[i])
		var card := _card(id, Rect2(Vector2(BOX_EDGE + 1.0 + (i % 2) * (CARD.x + 8.0) - 1.0, top + (i / 2) * (CARD.y + 8.0)), CARD))
		card.draw.connect(_draw_help.bind(card, id))
		# A cena: recortada nos cantos, no próprio nó.
		var window := Control.new()
		window.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.position = DEMO_AT.position
		window.size = DEMO_AT.size
		window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		window.draw.connect(_draw_window.bind(window))
		card.add_child(window)
		var demo := Control.new()
		demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		demo.size = DEMO_AT.size
		demo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		demo.draw.connect(_draw_demo.bind(demo, id, i))
		window.add_child(demo)
		_demos.append(demo)
		var over := Control.new()  # o cadeado e o selo, por cima da cena
		over.name = "Over"
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.size = CARD
		over.draw.connect(_draw_over.bind(over, id))
		card.add_child(over)
		_button(card, "Help_" + id, Rect2(Vector2.ZERO, CARD), _choose.bind(id))
	if none:
		var y := top + CARD.y * 3.0 + 16.0 + 10.0
		var plate := _button(_box, "HelpNone", Rect2(108, y, 132, 46), _none)
		plate.reparent(_page)


func _build_floats(top: float) -> void:
	var list := GameState.lake_floats()
	for i in list.size():
		var skin: Dictionary = list[i]
		var id := str(skin.id)
		var card := _card(id, Rect2(Vector2(14.0 + (i % 4) * (FLOAT_CELL.x + 4.0), top + (i / 4) * (FLOAT_CELL.y + 4.0)), FLOAT_CELL))
		card.draw.connect(_draw_float.bind(card, skin))
		_button(card, "Float_" + id, Rect2(Vector2.ZERO, FLOAT_CELL), _use_float.bind(id))


func _card(id: String, rect: Rect2) -> Control:
	var card := Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = rect.position
	card.size = rect.size
	card.set_meta("home", rect.position)
	_page.add_child(card)
	_cards[id] = card
	return card


# --- Toques ----------------------------------------------------------------------------------------

func _owned(id: String) -> bool:
	return game.trial != "" or GameState.has_piece(id)


## Escolheu: o cartão fica dourado, a folha desce e a ajuda voa até a linha.
func _choose(id: String) -> void:
	if _pick_left >= 0.0:
		return
	if not _owned(id):
		_shake[id] = 0.3
		Haptics.error()
		return
	_pick = id
	_pick_time = 0.0
	_pick_left = 0.0 if Motion.reduced else PICK_WAIT
	_redraw_cards()
	if Motion.reduced:
		_done()


func _none() -> void:
	var p_game := game
	p_game.close_helps()
	p_game.pick_help("")


func _done() -> void:
	var p_game := game
	var card: Control = _cards[_pick]
	var from := card.get_global_transform() * Vector2(40.0, 93.0)
	var id := _pick
	p_game.close_helps()
	p_game.pick_help(id, from)


func _use_float(id: String) -> void:
	if GameState.use_lake_float(id) != "":
		_shake[id] = 0.3
		Haptics.error()
		return
	Haptics.tap()
	_redraw_cards()


func _redraw_cards() -> void:
	for card: Control in _cards.values():
		card.queue_redraw()
		if card.has_node("Over"):
			(card.get_node("Over") as Control).queue_redraw()


func _process(delta: float) -> void:
	if game == null:
		return
	clock += delta
	_pick_time += delta
	if _rise < RISE:
		_rise = minf(RISE, _rise + delta)
		_place()
	for id: String in _shake.keys():
		var card: Control = _cards.get(id)
		_shake[id] = maxf(0.0, float(_shake[id]) - delta)
		if card != null:
			card.position = (card.get_meta("home") as Vector2) + Vector2(sin(float(_shake[id]) * 55.0) * 4.0 * minf(1.0, float(_shake[id]) * 6.0), 0.0)
		if float(_shake[id]) <= 0.0:
			_shake.erase(id)
	if not Motion.reduced:
		for demo in _demos:
			demo.queue_redraw()
		if _pick_time < 0.4 and _tab == "help" and _cards.has(_pick):
			(_cards[_pick].get_node("Over") as Control).queue_redraw()
	if _pick_left >= 0.0:
		_pick_left -= delta
		if _pick_left < 0.0:
			_done()


# --- Desenho ---------------------------------------------------------------------------------------

func _draw_box() -> void:
	_pen.begin(_box)
	_pen.nine("wood_box", 0.0, 0.0, BOX_W, _height, BOX_K)
	if _tabs:
		for tab: Array in [["help", "Ajudas", 54.0], ["float", "Boias", 178.0]]:
			var on: bool = tab[0] == _tab
			_pen.box(tab[2], 29.0, 116.0, 34.0, 15.0, SHADOW)
			_pen.box(tab[2], 26.0, 116.0, 34.0, 15.0, LakePen.SUN if on else LakePen.CREAM, 2.5, LakePen.INK if on else WOOD)
			_pen.text(str(tab[1]), float(tab[2]) + 58.0, 43.0, 17.0, LakePen.INK)
	else:
		_pen.text("Leve uma ajuda", BOX_W * 0.5, 37.0, 23.0, LakePen.INK)
	_pen.piece("wood_close", 327.0, 19.0, 44.0)
	if _tab == "help" and game.run.piece != "":
		var y := _height - BOX_EDGE - 2.0 - 46.0
		_pen.box(108.0, y + 3.0, 132.0, 46.0, 14.0, SHADOW)
		_pen.box(108.0, y, 132.0, 46.0, 14.0, LakePen.CREAM, 2.5, WOOD)
		_pen.text("Ir sem ajuda", 174.0, y + 23.0, 16.0, LakePen.INK)


func _draw_window(window: Control) -> void:
	_pen.begin(window)
	_pen.box(0.0, 0.0, DEMO_AT.size.x, DEMO_AT.size.y, 9.0, BEHIND)


func _draw_demo(demo: Control, id: String, i: int) -> void:
	_pen.begin(demo)
	var k := DEMO_AT.size.x / DEMO.x
	_pen.grow(k, k)
	LakeDemos.draw(_pen, id, clock + i * 0.55, DEMO.x, DEMO.y, Motion.reduced)


func _plate(card: Control, on: bool, size_u: Vector2, k: float, on_k: float) -> void:
	_pen.begin(card)
	_pen.nine("wood_card_on" if on else "wood_card", 0.0, 0.0, size_u.x, size_u.y, on_k if on else k)


func _draw_help(card: Control, id: String) -> void:
	var on := _pick == id
	_plate(card, on, CARD, CARD_K, CARD_ON_K)
	_pen.box(DEMO_AT.position.x, DEMO_AT.position.y, DEMO_AT.size.x, DEMO_AT.size.y, 9.0, Color.TRANSPARENT, 3.2, RIM)
	var owned := _owned(id)
	var def: Dictionary = Database.fishing.pieces[id]
	var icon := "piece_" + id
	var art := LakeArt.size(icon)
	var scale_icon := minf(26.0 / art.x, 26.0 / art.y)
	var icon_w := art.x * scale_icon
	var title := str(def.name)
	var title_w := minf(LakePen.text_width(title, 17), 138.0 - icon_w - 5.0)
	var x := (CARD.x - icon_w - 5.0 - title_w) * 0.5
	_pen.piece(icon, x + icon_w * 0.5, 93.0, icon_w)
	_pen.text(title, x + icon_w + 5.0, 93.0, 16.5, LakePen.INK, "left", 0.0, LakePen.INK, title_w)
	var says := str(LakeFishing.data().helps[id].text) if owned else str(def.how)
	var lines := _wrap(says, 13, 136.0)
	for i in lines.size():
		_pen.text(lines[i], CARD.x * 0.5, 114.5 + i * 14.5, 13.0, SOFT if owned else LOCKED, "center", 0.0, LakePen.INK, 138.0)


func _draw_over(over: Control, id: String) -> void:
	_pen.begin(over)
	if not _owned(id):
		_pen.disc(133.0, 23.0, 14.0, LakePen.CREAM)
		_pen.ring(133.0, 23.0, 14.0, 2.0, WOOD)
		_pen.texture(_lock, 133.0, 23.0, 19.0)
	if _pick == id:
		var pop := 1.0 if Motion.reduced or _pick_time >= 0.3 else maxf(0.0, LakeFx.back_out(_pick_time / 0.3))
		_pen.piece("wood_ok", 143.0, 13.0, 30.0 * pop)


func _draw_float(card: Control, skin: Dictionary) -> void:
	var id := str(skin.id)
	var on := GameState.lake_float() == id
	var owned := bool(skin.owned)
	_plate(card, on, FLOAT_CELL, 0.55, 0.49)
	var art := LakeArt.float_piece(id)
	var s := LakeArt.size(art)
	_pen.piece(art, FLOAT_CELL.x * 0.5, 31.0, 44.0 * s.x / s.y, 1.0 if owned else 0.4)
	var y := 64.0
	for line in _wrap(str(skin.name), 12, 68.0):
		_pen.text(line, FLOAT_CELL.x * 0.5, y, 12.0, LakePen.INK, "center", 0.0, LakePen.INK, 70.0)
		y += 13.0
	if not owned:
		y = 95.0
		for line in _wrap(str(skin.how_text), 12, 68.0):
			_pen.text(line, FLOAT_CELL.x * 0.5, y, 12.0, LOCKED, "center", 0.0, LakePen.INK, 70.0)
			y += 13.0
		_pen.texture(_lock, FLOAT_CELL.x * 0.5, 33.0, 22.0)
	if on:
		_pen.piece("wood_ok", FLOAT_CELL.x - 10.0, 10.0, 24.0)


## Quebra por palavra (e depois do hífen) para caber em `wide` u.
static func _wrap(value: String, px: int, wide: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word: String in value.replace("-", "- ").split(" ", false):
		var next := word if line == "" else (line + word if line.ends_with("-") else line + " " + word)
		if line != "" and LakePen.text_width(next, px) > wide:
			lines.append(line)
			line = word
		else:
			line = next
	lines.append(line)
	return lines
