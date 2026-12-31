class_name YardPath
extends PlayBox
## Caminho do quintal: a caixa de brincar do Sítio em forma de trilha de fases (docs/plans/caminho_quintal).
## Cada fase é a Bolinha ou a Chuva num nível; as patinhas da partida viram estrelas; a cada cinco fases, uma
## porteira pede estrelas e guarda um baú. As regras moram no `GameState.yard_path()`; aqui é só a tela.
## O chão é uma pintura por trecho (`PARTS`, arte de tools/caminho_quintal_art.py): só aparecem as fases dos trechos já
## pintados, e depois da última porteira o caminho entra na névoa. Trecho novo = uma pintura e as posições dela.
## Herda da `PlayBox` para valer tudo o que já olha `PlayBox.current()` (avisos, guia, câmera, abas).

const TALL := 640.0               # altura da caixa (encolhe em tela baixa)
const FOOT := 78.0                # barra de baixo
const VIEW_X := 8.0
const HEAD := 56.0                # onde o cabeçalho termina, por cima da pintura
const MIST := 128.0               # névoa por cima do último trecho pintado
const PAINT := 664.0              # quanto dos 700 de largura da pintura cabe na janela
const TAIL := 26.0                # bico do balão
const NODE := 82.0                # largura do toco
const ART := "res://assets/sprites/ui/path/"
## Posições na pintura, em 700 x 1400: meio de cada fase, porteira (meio dos mourões, no chão), a trilha por onde o Tiro
## anda e o que balança no vento (meio, meia largura, meia altura; altura negativa = pendurado).
const PART := {
	"picture": "trecho1.webp",
	"stages": [Vector2(350, 1180), Vector2(458, 972), Vector2(302, 770), Vector2(464, 556), Vector2(302, 366)],
	"gate": Vector2(371, 158), "posts": 54.0,
	"way": [Vector2(370, 1395), Vector2(349, 1280), Vector2(350, 1188), Vector2(395, 1062), Vector2(458, 980), Vector2(392, 872), Vector2(302, 778),
		Vector2(365, 650), Vector2(464, 564), Vector2(400, 458), Vector2(302, 374), Vector2(350, 262), Vector2(418, 205), Vector2(371, 162)],
	"way_at": [2, 4, 6, 8, 10, 13],
	"sway": [Vector4(83, 40, 100, 75), Vector4(655, 495, 90, 125), Vector4(45, 748, 70, 80), Vector4(55, 1262, 95, 90), Vector4(150, 1320, 75, 65),
		Vector4(652, 1296, 80, 72)]}
const PICS := "res://assets/sprites/ui/missions/"
const DOG := "res://assets/sprites/ui/map/tirinho_%d.png"
const GRASS := Color("aeb03a")
const INK := Color("6e3b1a")
const EDGE := Color("c98850")     # a beirada lisa da caixa
const NAMES := {"ball": "Bolinha", "catch": "Chuva de petiscos"}

## O que a pessoa foi jogar: na volta, as estrelas novas saltam e o Tiro anda até a fase que abriu.
static var _went := {}

var _high := TALL
var _view: Control                # janela arredondada do caminho
var _track: Control               # o caminho inteiro; anda para cima e para baixo
var _more: Control                # as outras brincadeiras
var _head: Control
var _path := {}
var _spots: Array[Vector2] = []   # meio de cada fase, no caminho
var _gate_spots: Array[Vector2] = []
var _total := 0.0
var _stages: Array[Button] = []
var _gates: Array[Button] = []
var _balloon: Control
var _dog: TextureRect
var _dog_frame := 0.0
var _dog_walks := false
var _drag := Vector2.INF
var _speed := 0.0
var _tabs := {}
var _layers: Array[YardPathScene] = []
var _glow: ColorRect              # anéis de luz embaixo da fase da vez
var _way := Curve2D.new()
var _k := 0.5
var _slider: Tween
var _shown := -1                  # fase que tem o visual "da vez"


func _build(shell: Control) -> void:
	_host = shell
	name = "PlayBox"
	z_index = 7
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_host.add_child(self)
	size = _host.size
	_high = clampf(_host.size.y - FOOT - 112.0, 360.0, TALL)
	_box = Control.new()
	_box.name = str(MENUS[kind].node)
	_box.size = Vector2(WIDTH, _high)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	_place()
	_make_foot()
	_smooth()
	_make_view()
	_make_head()
	_make_more()
	_fill()
	_main = _host if _host.has_method("set_row2_blocker") else null
	if _main != null:
		_main.call("set_row2_blocker", KEY, true)
		_main.call("set_tabs_down", true)
	_look(true)
	_host.resized.connect(_on_resized)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(_on_world)
	Events.state_changed.connect(_on_state)
	if Motion.reduced:
		while not _pending.is_empty():
			_load_next()
	else:
		_box.position.y = _host.size.y + 24.0
		_slide_to(_rest_y, 0.34, true)
	_welcome_back()


func notice_line() -> float:
	return _host.global_position.y + _host.size.y - FOOT - 14.0


func _place() -> void:
	_rest_y = _host.size.y - FOOT - _high
	_box.position = Vector2(roundf((_host.size.x - WIDTH) / 2.0), _rest_y)


## Sem chegar a câmera: a caixa é alta e o quintal ficaria espremido. Só tira do caminho o que fala por cima.
func _look(on: bool) -> void:
	if _room == null:
		return
	if on:
		_bar = _host.find_child("WorldBar", true, false) as CanvasItem
		if _bar != null:
			_bar_was = _bar.visible
			_bar.visible = false
		_room.hush_balloons(true)
	elif is_instance_valid(_room):
		_room.hush_balloons(false)
		if is_instance_valid(_bar) and _bar_was:
			_bar.visible = true
		_bar = null


# --- Peças --------------------------------------------------------------------------

func _plain(node_name: String, rect: Rect2, parent: Control) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _bare(node_name: String, rect: Rect2, parent: Control, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size / 2.0
	button.button_down.connect(func() -> void: button.scale = Vector2.ONE * 0.93)
	button.button_up.connect(func() -> void: button.scale = Vector2.ONE)
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


static func _art(id: String) -> Texture2D:
	return load(ART + id + ".png") as Texture2D


## Botão de madeira pintada (`btn_green` ou `btn_orange`) do tamanho pedido: só o miolo estica.
static func _plank(parent: Control, id: String, rect: Rect2) -> NinePatchRect:
	var face := NinePatchRect.new()
	face.texture = _art(id)
	face.patch_margin_left = 84
	face.patch_margin_right = 84
	var fit := rect.size.y / float(face.texture.get_height())
	face.scale = Vector2.ONE * fit
	face.size = rect.size / fit
	face.position = rect.position
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(face)
	return face


static func _pic(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A barra de madeira de baixo, igual à da cozinha e à dos passeios: Caminho, Mais e Sair.
func _make_foot() -> void:
	var bar := _plain("PathBar", Rect2(0, _high, WIDTH, FOOT), _box)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var wide := _host.size.x + 24.0
	var board := SeedBox.pic(bar, HomeUi.tex("tabbar"), Rect2((WIDTH - wide) / 2.0, 0, wide, 112), "Board")
	board.stretch_mode = TextureRect.STRETCH_SCALE
	var list: Array[Array] = [
		["PathTab", "Caminho", ART + "icon_path.png", _show_more.bind(false)],
		["MoreTab", "Mais", ART + "icon_toys.png", _show_more.bind(true)],
		["CloseBox", "Sair", KitchenPanel.KDIR + "tab_out.png", close]]
	for i in list.size():
		var x := WIDTH / 2.0 + (i - 1) * 104.0 - KitchenPanel.TAB_W / 2.0
		var one := _bare(str(list[i][0]), Rect2(x, 3, KitchenPanel.TAB_W, 74), bar, list[i][3])
		_tabs[str(list[i][0])] = KitchenPanel.tab_face(one, {"id": "path", "text": list[i][1], "icon": list[i][2]})
		if i < 2:  # já são medalhões: ocupam o disco inteiro
			var icon := _tabs[str(list[i][0])].icon as Control
			icon.position = Vector2(18, 2)
			icon.size = Vector2(50, 50)
			icon.pivot_offset = Vector2(25, 25)
	_mark_tabs(false)


func _mark_tabs(more: bool) -> void:
	for id: String in _tabs:
		var chosen := id == ("MoreTab" if more else "PathTab")
		(_tabs[id].on as Control).visible = chosen
		(_tabs[id].off as Control).visible = not chosen
		if not Motion.reduced and chosen and is_inside_tree():
			var icon := _tabs[id].icon as Control
			icon.scale = Vector2.ONE * 0.8
			icon.create_tween().tween_property(icon, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_view() -> void:
	var frame := Panel.new()
	frame.name = "PathView"
	frame.position = Vector2(VIEW_X, VIEW_X)
	frame.size = Vector2(WIDTH - VIEW_X * 2.0, _high - VIEW_X * 2.0)
	frame.add_theme_stylebox_override("panel", SeedBox._pill(GRASS, 26, GRASS, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(frame)
	_view = frame


## A caixa é lisa e clara: a pintura ocupa quase tudo.
func _smooth() -> void:
	var box := Panel.new()
	box.name = "Edge"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := SeedBox._pill(EDGE, 34, Color("e2ab72"), 2)
	style.shadow_color = Color(0.2, 0.08, 0.02, 0.35)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, -2)
	box.add_theme_stylebox_override("panel", style)
	box.size = _box.size
	_box.add_child(box)


## No alto: quantas estrelas já tem e quanto falta para a próxima porteira.
func _make_head() -> void:
	_head = _plain("PathHead", Rect2(18, 16, WIDTH - 36, 42), _box)
	var pill := Panel.new()
	pill.name = "StarPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := SeedBox._pill(Color("fff6e2"), 21, Color("fff6e2"), 0)
	style.shadow_color = Color(0.3, 0.16, 0.02, 0.22)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 2)
	pill.add_theme_stylebox_override("panel", style)
	pill.size = _head.size
	_head.add_child(pill)
	SeedBox.pic(pill, _art("star"), Rect2(7, 4, 34, 33), "Star")
	HomeUi.text(pill, "0", Rect2(41, 0, 34, 41), 20, INK, INK, 0, "PathStars")
	var bar_wide := _head.size.x - 84.0 - 54.0
	var goal := HomeUi.text(_head, "", Rect2(84, 2, bar_wide, 20), 14, INK, INK, 0, "PathGoal")
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var trough := Panel.new()
	trough.name = "GoalBar"
	trough.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trough.add_theme_stylebox_override("panel", SeedBox._pill(Color("ead6b2"), 5, Color("ead6b2"), 0))
	trough.position = Vector2(84, 24)
	trough.size = Vector2(bar_wide, 10)
	_head.add_child(trough)
	var fill := Panel.new()
	fill.name = "Fill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffbf2e"), 5, Color("ffbf2e"), 0))
	fill.size = Vector2(0, 10)
	trough.add_child(fill)
	var chest := SeedBox.pic(_head, _art("chest"), Rect2(_head.size.x - 48, 1, 40, 38), "GoalChest")
	chest.pivot_offset = Vector2(20, 36)


## As brincadeiras que não têm fases (Corrida e Pega no ar): os mesmos cartões animados da caixa de sempre.
func _make_more() -> void:
	_more = _plain("PathMore", Rect2(0, HEAD + 4.0, WIDTH, _high - HEAD - 4.0), _box)
	_more.visible = false
	var at := 0
	for game: Dictionary in items("yard"):
		if GameState.PATH_KINDS.has(str(game.id)):
			continue
		var card := PlayCard.new()
		_more.add_child(card)
		card.setup(game, str(game.reason), at)
		# Dois cartões grandes, um embaixo do outro, cabendo na caixa.
		var room := _more.size.y - 48.0
		var fit := minf(1.72, room / 2.0 / (PlayCard.SIZE.y + 9.0))
		card.set_meta("fit", fit)
		card.scale = Vector2.ONE * fit
		card.position = Vector2(WIDTH / 2.0, room * (0.25 + 0.5 * at) + 2.0) - PlayCard.SIZE / 2.0
		card.set_meta("home", card.position)
		card.visible = false
		card.button_down.connect(_squeeze.bind(card, true))
		card.button_up.connect(_squeeze.bind(card, false))
		card.pressed.connect(_pick_more.bind(card))
		_cards.append(card)
		for path in card.art_paths():
			_pending.append([card, path])
		at += 1
	var note := HomeUi.text(_more, "Estas não têm fases: é só brincar.", Rect2(0, _more.size.y - 44.0, WIDTH, 22), 15, SeedBox.CREAM, Color("2c0f02"), 5, "MoreNote")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _pick_more(card: PlayCard) -> void:
	_went = {}
	PlayBox.back_to_path = false
	# O cartão cresce a partir da caixa: a `PlayBox` espera que ele seja filho direto dela.
	card.scale = Vector2.ONE
	var at := card.global_position - _box.global_position
	_more.remove_child(card)
	_box.add_child(card)
	card.position = at
	_pick(card)


func _show_more(on: bool) -> void:
	if closing or _picked:
		return
	_close_balloon()
	_more.visible = on
	_view.visible = not on
	_mark_tabs(on)
	Haptics.tap()


# --- O caminho ------------------------------------------------------------------------

func _fill() -> void:
	_path = GameState.yard_path()
	var wide := _view.size.x
	_k = wide / PAINT
	_total = MIST + 1400.0 * _k
	_spots.clear()
	_gate_spots.clear()
	for spot: Vector2 in PART.stages:
		_spots.append(_point(spot))
	_gate_spots.append(_point(PART.gate))
	var way: Array = PART.way
	for i in way.size():
		var pull := (_point(way[mini(i + 1, way.size() - 1)]) - _point(way[maxi(i - 1, 0)])) / 6.0
		_way.add_point(_point(way[i]), -pull, pull)
	_track = _plain("PathTrack", Rect2(0, 0, wide, _total), _view)
	_layer("land")
	_glow = ColorRect.new()
	_glow.name = "NowGlow"
	_glow.size = Vector2(150, 104)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := ShaderMaterial.new()
	light.shader = load("res://assets/shaders/park_glow.gdshader")
	light.set_shader_parameter("strength", 1.5)
	_glow.material = light
	_track.add_child(_glow)
	_layer("low")
	for i in _gate_spots.size():
		_gates.append(_make_gate(i))
	for i in range(_spots.size() - 1, -1, -1):
		_stages.push_front(_make_stage(_path.stages[i]))
	_dog = SeedBox.pic(_track, _pic(DOG % 0), Rect2(0, 0, 62, 54), "PathTiro")
	_dog.pivot_offset = Vector2(31, 50)
	_make_soon()
	_layer("air")
	_put_dog(_here())
	_refresh()
	_scroll_to(_stand(_here()).y, true)
	_pop_in()


func _point(at: Vector2) -> Vector2:
	return Vector2(_view.size.x / 2.0 + (at.x - 350.0) * _k, MIST + at.y * _k)


func _layer(part: String) -> void:
	var layer := YardPathScene.new()
	layer.name = "Scene_" + part
	layer.size = _track.size
	_track.add_child(layer)
	layer.setup(part, _k, MIST, str(PART.picture), PART.sway)
	_layers.append(layer)


## Onde o Tiro está: na fase da vez ou, se o que abriu ainda não foi pintado, na porteira.
func _here() -> int:
	return mini(int(_path.here), _spots.size())


## Depois da última porteira pintada, a plaquinha pendurada na névoa.
func _make_soon() -> void:
	var soon := SeedBox.pic(_track, _art("sign"), Rect2(_track.size.x / 2.0 - 62.0, 52, 124, 104), "SoonSign")
	soon.pivot_offset = Vector2(62, 0)
	HomeUi.text(soon, "Mais fases", Rect2(0, 50, 124, 22), 15, Color("6e3b1a"))
	HomeUi.text(soon, "em breve!", Rect2(0, 67, 124, 22), 14, Color("8a5a32"))


## A tela chega viva: cada toco pula no lugar, de baixo para cima.
func _pop_in() -> void:
	if Motion.reduced:
		return
	for i in _stages.size():
		var button := _stages[i]
		button.scale = Vector2.ONE * 0.01
		var tween := button.create_tween()
		tween.tween_interval(0.2 + i * 0.07)
		tween.tween_property(button, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_stage(stage: Dictionary) -> Button:
	var index := int(stage.index)
	var button := _bare("Stage_%d" % index, Rect2(_spots[index] - Vector2(44, 40), Vector2(88, 90)), _track, Callable())
	button.pivot_offset = Vector2(44, 70)
	button.pressed.connect(_tap_stage.bind(index))
	var disc := SeedBox.pic(button, _art("node"), Rect2(44.0 - NODE / 2.0, 0, NODE, 80), "Disc")
	disc.pivot_offset = Vector2(NODE / 2.0, 66)
	var icon := SeedBox.pic(button, _art("ball" if stage.kind == "ball" else "treats"), Rect2(26, 14, 36, 36), "Icon")
	icon.pivot_offset = Vector2(20, 36)
	var lock := Padlock.put(button, Vector2(44, 30), 27.0)
	lock.shaded = true
	HomeUi.text(button, str(index + 1), Rect2(14, 53, 60, 24), 18, SeedBox.CREAM, INK, 0, "Number")
	for star in 3:
		var one := SeedBox.pic(button, _art("star_empty"), Rect2(7.0 + star * 24.0, 77.0 + (4.0 if star == 1 else 0.0), 26, 25), "Star_%d" % star)
		one.pivot_offset = Vector2(13, 13)
	return button


## O visual do toco: "lock" (apagado e com cadeado), "now" (aro dourado) ou "open".
func _dress(index: int, look: String) -> void:
	var button := _stages[index]
	var disc := button.get_node("Disc") as TextureRect
	disc.texture = _art({"lock": "node_lock", "now": "node_now", "open": "node"}[look])
	var wide := NODE + (9.0 if look == "now" else 0.0)
	disc.position = Vector2(44.0 - wide / 2.0, -5.0 if look == "now" else 0.0)
	disc.size = Vector2(wide, 88.0 if look == "now" else 80.0)
	disc.pivot_offset = Vector2(wide / 2.0, 70)
	(button.get_node("Icon") as CanvasItem).visible = look != "lock"
	(button.get_node("LockIcon") as CanvasItem).visible = look == "lock"
	(button.get_node("Number") as Label).add_theme_color_override("font_color", INK if look == "now" else SeedBox.CREAM)
	for star in 3:
		(button.get_node("Star_%d" % star) as CanvasItem).visible = look != "lock"


func _star(index: int, star: int, on: bool) -> void:
	var one := _stages[index].get_node("Star_%d" % star) as TextureRect
	one.texture = _art("star" if on else "star_empty")
	one.self_modulate.a = 1.0 if on else 0.55


func _make_gate(index: int) -> Button:
	var button := _bare("Gate_%d" % index, Rect2(_gate_spots[index] - Vector2(120, 52), Vector2(240, 60)), _track, Callable())
	button.pivot_offset = Vector2(120, 52)
	button.pressed.connect(_tap_gate.bind(index))
	var doors := YardPathScene.Doors.new()
	doors.name = "Doors"
	doors.art = _art("gate_leaf")
	doors.wide = float(PART.posts) * _k + 1.0
	doors.size = Vector2(240, 52)
	doors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(doors)
	# À esquerda, a tábua com a conta; à direita, o baú.
	var need := _plain("Need", Rect2(-3, 10, 82, 38), button)
	need.pivot_offset = Vector2(41, 38)
	for id: String in ["btn_orange", "btn_green"]:
		_plank(need, id, Rect2(0, 0, 82, 38)).name = id
	SeedBox.pic(need, _art("star"), Rect2(5, 5, 26, 25), "Star")
	HomeUi.text(need, "", Rect2(26, 0, 54, 35), 16, Color.WHITE, Color("4a2409"), 5, "Count")
	var chest := SeedBox.pic(button, _art("chest"), Rect2(170, 0, 58, 53), "Chest")
	chest.pivot_offset = Vector2(29, 50)
	return button


## Põe cada fase e cada porteira como o jogo está agora (sem animar).
func _refresh() -> void:
	_path = GameState.yard_path()
	var here := int(_path.here)
	_shown = -1
	for i in _stages.size():
		var stage: Dictionary = _path.stages[i]
		var button := _stages[i]
		button.set_meta("open", bool(stage.open))
		button.set_meta("stars", int(stage.stars))
		var now := i == here and int(stage.stars) == 0
		if now:
			_shown = i
		_dress(i, "lock" if not bool(stage.open) else ("now" if now else "open"))
		(button.get_node("LockIcon") as Padlock).alive = i == here + 1
		for star in 3:
			_star(i, star, star < int(stage.stars))
	_place_glow()
	for i in _gates.size():
		var gate: Dictionary = _path.gates[i]
		var button := _gates[i]
		var state := "open" if bool(gate.open) else ("ready" if bool(gate.ready) else "shut")
		button.set_meta("state", state)
		(button.get_node("Doors") as YardPathScene.Doors).open = 1.0 if state == "open" else 0.0
		var need := button.get_node("Need") as Control
		need.visible = state != "open"
		(need.get_node("btn_green") as CanvasItem).visible = state == "ready"
		(need.get_node("btn_orange") as CanvasItem).visible = state != "ready"
		(need.get_node("Star") as CanvasItem).visible = state != "ready"
		var count := need.get_node("Count") as Label
		count.text = "Abrir!" if state == "ready" else "%d/%d" % [mini(int(_path.stars), int(gate.need)), int(gate.need)]
		count.position.x = 14.0 if state == "ready" else 26.0
		(button.get_node("Chest") as TextureRect).texture = _art("chest_open" if state == "open" else "chest")
	(_head.find_child("PathStars", true, false) as Label).text = str(int(_path.stars))
	var goal := _head.get_node("PathGoal") as Label
	var fill := _head.get_node("GoalBar/Fill") as Control
	var room := (_head.get_node("GoalBar") as Control).size.x
	var next := int(_path.next_gate)
	if next < 0 or next >= _gates.size():
		goal.text = "Porteira aberta!"
		fill.size.x = room
	else:
		var need := int(_path.gates[next].need)
		var missing := need - int(_path.stars)
		goal.text = "Abra a porteira!" if missing <= 0 else ("Falta 1 para o baú" if missing == 1 else "Faltam %d para o baú" % missing)
		var base := int(_path.gates[next - 1].need) if next > 0 else 0
		fill.size.x = room * clampf(float(int(_path.stars) - base) / maxf(1.0, float(need - base)), 0.0, 1.0)
	(_head.get_node("GoalChest") as TextureRect).texture = _art("chest_open" if next < 0 or next >= _gates.size() else "chest")
	_head.set_meta("goal", goal.text)


## A luz fica embaixo da fase da vez ou da porteira que já pode abrir.
func _place_glow() -> void:
	var at := Vector2.INF
	if _shown >= 0:
		at = _spots[_shown] + Vector2(0, 14)
	elif not _path.gates.is_empty() and bool(_path.gates[0].ready):
		at = _gate_spots[0]
	_glow.visible = at != Vector2.INF
	if _glow.visible:
		_glow.position = at - _glow.size / 2.0


## Onde as patas do Tiro ficam: ao lado do toco, ou na porteira.
func _stand(index: int) -> Vector2:
	if index >= _spots.size():
		return _gate_spots[-1] + Vector2(0, 6)
	return _spots[index] + Vector2(54, 26)


func _put_dog(index: int) -> void:
	_dog.position = _stand(index) - _dog.pivot_offset
	_dog.set_meta("at", index)
	_dog.flip_h = index < _spots.size()


func _scroll_to(spot_y: float, at_once: bool) -> void:
	var want := clampf(_view.size.y * 0.58 - spot_y, _view.size.y - _total, 0.0)
	if at_once:
		_track.position.y = want
	else:
		_slide_track(want)


func _slide_track(want: float) -> void:
	_speed = 0.0
	if Motion.reduced or not is_inside_tree():
		_track.position.y = want
		return
	if _slider != null:
		_slider.kill()
	_slider = create_tween()
	_slider.tween_property(_track, "position:y", want, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# --- Tocar ------------------------------------------------------------------------------

func _tap_stage(index: int) -> void:
	if _moved or closing or _picked:
		return
	var stage: Dictionary = _path.stages[index]
	var button := _stages[index]
	if _balloon != null and int(_balloon.get_meta("stage", -1)) == index:
		_close_balloon()
		return
	Haptics.tap()
	if not bool(stage.open):
		(button.get_node("LockIcon") as Padlock).rattle()
		_open_balloon(index, "Fase %d" % (index + 1), "Passe pela porteira primeiro." if _gate_before(index) else "Ganhe uma estrela na fase anterior.", "")
		return
	var text := str(stage.text)
	_open_balloon(index, str(NAMES[stage.kind]), text, "Jogar!" if int(stage.stars) == 0 else "De novo!")


## A fase está logo depois de uma porteira fechada?
func _gate_before(index: int) -> bool:
	var per := int(GameState.yard_path_rules().per_gate)
	return index % per == 0 and index > 0 and GameState.yard_gates_open() < index / per \
			and int(_path.stages[index - 1].stars) > 0


func _open_balloon(index: int, head: String, text: String, action: String, at: Vector2 = Vector2.INF) -> void:
	_close_balloon()
	var wide := 232.0
	var font := load(HomeUi.FONT) as Font
	var lines := maxi(1, int(roundf(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide - 52.0, 14).y / font.get_height(14)))) if text != "" else 0
	var high := 46.0 + lines * 19.0 + (61.0 if action != "" else 12.0)
	var spot := _spots[index] - Vector2(0, 34) if at == Vector2.INF else at
	var card := _plain("StageBalloon", Rect2(0, 0, wide, high + TAIL), _track)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("stage", index)
	# O bico do desenho fica à esquerda; espelha quando a fase está mais para a direita.
	var right := spot.x > _track.size.x * 0.52
	var beak := wide - 40.0 if right else 40.0
	card.position = Vector2(clampf(spot.x - beak, 5.0, _track.size.x - wide - 5.0), spot.y - high - TAIL)
	card.pivot_offset = Vector2(beak, high + TAIL)
	_balloon = card
	var paper := NinePatchRect.new()
	paper.texture = _art("balloon")
	paper.patch_margin_left = 150
	paper.patch_margin_right = 66
	paper.patch_margin_top = 66
	paper.patch_margin_bottom = 98
	paper.size = card.size / 0.4
	paper.scale = Vector2(-0.4 if right else 0.4, 0.4)
	paper.position.x = wide if right else 0.0
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(paper)
	HomeUi.text(card, head, Rect2(12, 16, wide - 24, 24), 18, Color("6e3b1a"), Palette.WOOD_INK, 0, "Head")
	if text != "":
		var body := HomeUi.text(card, text, Rect2(24, 41, wide - 48, lines * 19.0), 14, Color("7a5230"), Palette.WOOD_INK, 0, "Text")
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(wide - 48, 0)
		body.size = Vector2(wide - 48, lines * 19.0)
		body.position = Vector2(24, 41)
	if action != "":
		var play := _bare("StagePlay", Rect2(wide / 2.0 - 80.0, high - 61.0, 160, 50), card, _play.bind(index))
		_plank(play, "btn_green", Rect2(0, 0, 160, 50))
		HomeUi.text(play, action, Rect2(0, 0, 160, 46), 19, Color.WHITE, Color("2f6a17"), 6, "Text")
	if not Motion.reduced:
		card.scale = Vector2.ONE * 0.2
		card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# O balão e o toco inteiros à vista.
	var top := card.position.y + _track.position.y
	if top < HEAD:
		_slide_track(minf(0.0, _track.position.y + HEAD - top))
	elif top + high + 110.0 > _view.size.y:
		_slide_track(maxf(_view.size.y - _total, _track.position.y - (top + high + 110.0 - _view.size.y)))


func _close_balloon() -> void:
	if is_instance_valid(_balloon):
		_balloon.get_parent().remove_child(_balloon)
		_balloon.queue_free()
	_balloon = null


## Jogar a fase `index` (também é a porta dos testes).
func play_stage(index: int) -> void:
	_play(index)


func _play(index: int) -> void:
	if closing or _picked:
		return
	var stage: Dictionary = _path.stages[index]
	var kind_id := str(stage.kind)
	var problem := GameState.yard_error(kind_id)
	if problem == "":
		problem = GameState.yard_stage_error(kind_id, int(stage.level))
	if problem != "":
		Events.toast_requested.emit(problem)
		return
	Haptics.tap()
	_went = {"index": index, "stars": int(stage.stars), "here": int(_path.here), "total": int(_path.stars)}
	PlayBox.back_to_path = true
	_picked = true
	if Motion.reduced or not is_inside_tree():
		close(true)
		YardPlay.start(kind_id, "", int(stage.level))
		return
	# A fase cresce até cobrir a tela: a brincadeira abre por baixo dela.
	var cover := Panel.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffe39a"), 40, Color("a8642a"), 4))
	var from := _stages[index].global_position - global_position + Vector2(6, 6)
	cover.position = from
	cover.size = Vector2(68, 68)
	var mark := SeedBox.pic(cover, _art("ball" if kind_id == "ball" else "treats"), Rect2(12, 12, 44, 44), "Mark")
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	mark.pivot_offset = Vector2(22, 22)
	cover.z_index = 9
	cover.z_as_relative = false
	add_child(cover)
	var grow := create_tween().set_parallel(true)
	grow.tween_property(cover, "position", Vector2(-20, -20), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	grow.tween_property(cover, "size", size + Vector2(40, 40), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	grow.tween_property(mark, "scale", Vector2.ONE * 3.4, 0.3)
	grow.tween_property(mark, "rotation", TAU, 0.3)
	_slide_to(_host.size.y + 24.0, 0.3, false)
	await grow.finished
	if not is_inside_tree():
		return
	await get_tree().process_frame
	YardPlay.start(kind_id, "", int(stage.level))
	_leave(true)
	var fade := create_tween()
	fade.tween_property(cover, "modulate:a", 0.0, 0.2)
	fade.tween_callback(queue_free)


func _tap_gate(index: int) -> void:
	if _moved or closing or _picked:
		return
	var button := _gates[index]
	var state := str(button.get_meta("state"))
	if state == "open":
		return
	if _balloon != null and int(_balloon.get_meta("stage", -1)) == -2 - index:
		_close_balloon()
		return
	_close_balloon()
	if state != "ready":
		Haptics.tap()
		_rattle_gate(button)
		if state == "shut" and index == GameState.yard_gates_open():
			var missing := int(_path.gates[index].need) - int(_path.stars)
			_open_balloon(-2 - index, "Porteira do baú", ("Falta 1 estrela." if missing == 1 else "Faltam %d estrelas." % missing) + " Jogue de novo para ganhar mais.", "", _gate_spots[index] - Vector2(0, 40))
		else:
			_open_balloon(-2 - index, "Porteira do baú", GameState.open_yard_gate_error(index), "", _gate_spots[index] - Vector2(0, 40))
		return
	var result := GameState.open_yard_gate(index)
	if result.has("error"):
		Events.toast_requested.emit(str(result.error))
		return
	Haptics.success()
	var doors := button.get_node("Doors") as YardPathScene.Doors
	var chest := button.get_node("Chest") as TextureRect
	var origin := chest.global_position + chest.size / 2.0
	_refresh()
	if Motion.reduced:
		Events.items_gained.emit({}, int(result.coins), origin)
		_put_dog(_here())
		return
	# As duas folhas giram, o baú se encolhe, pula, abre e solta as moedas; o Tiro vai até a porteira.
	doors.open = 0.0
	chest.texture = _art("chest")
	chest.rotation = 0.0
	var tween := create_tween()
	tween.tween_property(doors, "open", 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(chest, "scale", Vector2(1.25, 0.75), 0.25)
	tween.tween_property(chest, "scale", Vector2(0.9, 1.2), 0.12)
	tween.parallel().tween_property(chest, "position:y", -26.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		chest.texture = _art("chest_open")
		_burst(_track.get_global_transform().affine_inverse() * origin - Vector2(0, 16), 16)
		Haptics.success()
		Events.items_gained.emit({}, int(result.coins), origin))
	tween.tween_property(chest, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(chest, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _walk_dog(_here()))


## Ainda fechada: as folhas tremem no trinco.
func _rattle_gate(button: Button) -> void:
	if Motion.reduced:
		return
	var doors := button.get_node("Doors") as YardPathScene.Doors
	create_tween().tween_method(func(p: float) -> void: doors.shake = absf(sin(p * PI * 4.0)) * (1.0 - p) * 2.0, 0.0, 1.0, 0.5)


## Estrelinhas que saltam de um ponto do caminho.
func _burst(at: Vector2, many: int) -> void:
	var spark := _pic("res://assets/sprites/ui/play/spark.png")
	for i in many:
		var one := SeedBox.pic(_track, spark, Rect2(at - Vector2(9, 9), Vector2(18, 18)))
		one.pivot_offset = Vector2(9, 9)
		var way := Vector2.from_angle(TAU * i / many + randf() * 0.4) * randf_range(26.0, 58.0)
		var fly := one.create_tween().set_parallel(true)
		fly.tween_property(one, "position", one.position + way, 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		fly.tween_property(one, "scale", Vector2.ZERO, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.chain().tween_callback(one.queue_free)


func _on_state() -> void:
	if closing or _picked or _track == null:
		return
	_refresh()


# --- A volta da brincadeira ---------------------------------------------------------------

## Voltou de uma fase: as estrelas novas saltam uma a uma, a conta sobe e o Tiro anda até a fase que abriu.
func _welcome_back() -> void:
	var went := _went
	_went = {}
	if went.is_empty():
		return
	var index := int(went.index)
	if index >= _stages.size():
		return
	var stars := int(_path.stages[index].stars)
	var before := int(went.stars)
	_scroll_to(_spots[index].y, true)
	if stars <= before:
		return
	_put_dog(mini(int(went.here), _stages.size() - 1))
	var fresh := _here()
	var unlocks := fresh > int(went.here) and fresh < _stages.size()
	if Motion.reduced:
		_put_dog(_here())
		_scroll_to(_stand(_here()).y, true)
		return
	var button := _stages[index]
	var count := _head.find_child("PathStars", true, false) as Label
	count.text = str(int(went.total))
	if unlocks:
		_dress(fresh, "lock")
		_glow.visible = false
	var tween := create_tween()
	tween.tween_interval(0.45)
	for star in range(before, stars):
		var one := button.get_node("Star_%d" % star) as Control
		_star(index, star, false)
		tween.tween_callback(func() -> void:
			_star(index, star, true)
			one.scale = Vector2.ONE * 2.4
			_burst(button.position + one.position + one.pivot_offset, 7)
			Haptics.tap()
			count.text = str(int(went.total) + star - before + 1)
			count.pivot_offset = count.size / 2.0
			count.scale = Vector2.ONE * 1.4
			var pop := one.create_tween().set_parallel(true)
			pop.tween_property(one, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(count, "scale", Vector2.ONE, 0.25))
		tween.tween_interval(0.26)
	tween.tween_callback(func() -> void:
		count.text = str(int(_path.stars))
		_walk_dog(_here(), unlocks))


func _walk_dog(to: int, unlocks: bool = false) -> void:
	var from := int(_dog.get_meta("at", to))
	if to == from or not is_instance_valid(_dog):
		_pulse_ready_gate()
		return
	_dog.set_meta("at", to)
	_dog_walks = true
	# Sai do lado do toco, segue a trilha pintada e para ao lado do próximo.
	var ends: Array[float] = []
	var sides: Array[Vector2] = []
	for i: int in [from, to]:
		var at := _way.get_closest_offset(_point(PART.way[int(PART.way_at[mini(i, _spots.size())])]))
		ends.append(at)
		sides.append(_stand(i) - _way.sample_baked(at))
	var walk := func(p: float) -> void:
		var side := sides[0].lerp(sides[1], p) * (0.25 + 0.75 * absf(p * 2.0 - 1.0))
		var feet := _way.sample_baked(lerpf(ends[0], ends[1], p), true) + side
		var step := feet.x - _dog.position.x - _dog.pivot_offset.x
		if absf(step) > 0.35:
			_dog.flip_h = step < 0.0
		_dog.position = feet - _dog.pivot_offset
	var tween := _dog.create_tween()
	tween.tween_method(walk, 0.0, 1.0, clampf(absf(ends[1] - ends[0]) / 120.0, 0.5, 2.2)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		_dog_walks = false
		_dog.texture = _pic(DOG % 0)
		if unlocks:
			_unlock(to)
		_pulse_ready_gate())
	_scroll_to(_stand(to).y, false)


## A fase nova: o cadeado estala e cai, o toco vira dourado e dá um pulo.
func _unlock(index: int) -> void:
	var button := _stages[index]
	var lock := button.get_node("LockIcon") as Padlock
	lock.open(func() -> void:
		if closing or not is_inside_tree():
			return
		_dress(index, "now")
		_place_glow()
		_burst(_spots[index], 12)
		Haptics.success()
		button.scale = Vector2(1.2, 0.8)
		button.create_tween().tween_property(button, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))


## Porteira que já dá para abrir chama a atenção.
func _pulse_ready_gate() -> void:
	for i in _gates.size():
		if str(_gates[i].get_meta("state")) == "ready":
			_scroll_to(_gate_spots[i].y, false)
			return


# --- Quadro a quadro e dedo -----------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	if closing or _track == null:
		return
	if _dog_walks:
		_dog_frame += delta * 14.0
		_dog.texture = _pic(DOG % (int(_dog_frame) % 9))
	if not Motion.reduced and _view.visible:
		for layer in _layers:
			layer.tick(delta)
		(_glow.material as ShaderMaterial).set_shader_parameter("clock", _age)
		if not _dog_walks:
			# Respira e, de vez em quando, dá um pulinho de quem quer brincar.
			var hop := clampf((fposmod(_age, 4.2) - 3.5) / 0.5, 0.0, 1.0)
			_dog.scale = Vector2(1.0, 1.0 + sin(_age * 3.2) * 0.035)
			_dog.position.y = _stand(int(_dog.get_meta("at", 0))).y - _dog.pivot_offset.y - sin(hop * PI) * 11.0
		for i in _stages.size():
			var icon := _stages[i].get_node("Icon") as Control
			if i == _shown:
				# A fase da vez quica: sobe, desce e amassa quando encosta.
				var jump := absf(sin(_age * 2.9))
				icon.position.y = 7.0 - jump * 13.0
				icon.scale = Vector2(1.0 + 0.16 * pow(1.0 - jump, 4.0), 1.0 - 0.16 * pow(1.0 - jump, 4.0))
				icon.rotation = sin(_age * 1.45) * 0.14
			else:
				icon.position.y = 7.0
				icon.scale = Vector2.ONE
				icon.rotation = sin(_age * 1.6 + i) * 0.05
		for gate in _gates:
			if str(gate.get_meta("state")) == "ready":
				(gate.get_node("Need") as Control).scale = Vector2.ONE * (1.0 + sin(_age * 5.0) * 0.06)
				(gate.get_node("Chest") as Control).rotation = sin(_age * 16.0) * 0.07 * maxf(0.0, sin(_age * 2.4))
		(_track.get_node("SoonSign") as Control).rotation = sin(_age * 1.3) * 0.035
		if is_instance_valid(_balloon) and _balloon.has_node("StagePlay"):
			(_balloon.get_node("StagePlay") as Control).rotation = sin(_age * 4.0) * 0.012
	if _drag == Vector2.INF and absf(_speed) > 4.0:
		_track.position.y = clampf(_track.position.y + _speed * delta, _view.size.y - _total, 0.0)
		_speed = lerpf(_speed, 0.0, minf(1.0, delta * 5.0))


## O dedo no caminho rola a trilha (no lugar de puxar a caixa para fechar).
func _input(event: InputEvent) -> void:
	if closing or _picked or _track == null or not _view.visible:
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_moved = false
			if _slider != null:
				_slider.kill()
			_speed = 0.0
			_drag = click.position if _view.get_global_rect().has_point(click.position) else Vector2.INF
		else:
			_drag = Vector2.INF
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _drag == Vector2.INF:
		return
	if not _moved and motion.position.distance_to(_drag) > SLOP:
		_moved = true
		_close_balloon()
	if _moved:
		_track.position.y = clampf(_track.position.y + motion.relative.y, _view.size.y - _total, 0.0)
		_speed = lerpf(_speed, motion.velocity.y, 0.5)


func _leave(immediate: bool) -> void:
	if Events.state_changed.is_connected(_on_state):
		Events.state_changed.disconnect(_on_state)
	super._leave(immediate)


func _on_resized() -> void:
	size = _host.size
	if not closing and not _picked:
		_place()
