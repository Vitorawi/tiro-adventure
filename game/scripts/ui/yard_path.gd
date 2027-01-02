class_name YardPath
extends PlayBox
## Caminho do quintal: a caixa de brincar do Sítio em forma de trilha de fases (docs/plans/caminho_quintal).
## Cada fase é a Bolinha ou a Chuva num nível; as patinhas da partida viram estrelas; a cada cinco fases, uma
## porteira pede estrelas e guarda um baú. As regras moram no `GameState.yard_path()`; aqui é só a tela.
## O chão é uma pintura por trecho (`PARTS`, arte de tools/caminho_quintal_art.py), uma em cima da outra: quintal, jardim,
## rio e pomar. Depois da última porteira o caminho entra na névoa. Trecho novo = uma pintura e as posições dela.
## Herda da `PlayBox` para valer tudo o que já olha `PlayBox.current()` (avisos, guia, câmera, abas).

const TALL := 640.0               # altura da caixa (encolhe em tela baixa)
const FOOT := ScreenBar.TALL                # barra de baixo
const FRAME := 0.27               # escala da moldura de madeira (peça de 1056 px)
const VIEW := 19.0                # onde a pintura começa, debaixo da madeira
const HEAD := 34.0                # onde o cabeçalho termina, por cima da pintura
const MIST := 128.0               # névoa por cima do último trecho pintado
const PAINT := 620.0              # quanto dos 700 de largura da pintura cabe na janela
const TAIL := 26.0                # bico do balão
const NODE := 82.0                # largura do toco (o dourado tem flores dos lados e passa um pouco)
const ART := "res://assets/sprites/ui/path/"
const JOIN := 100.0               # quanto o alto de um trecho se desmancha por cima do pé do seguinte
## Posições em cada pintura, em 700 x 1400, de baixo para cima: meio de cada fase, porteira (meio dos mourões, no chão), a
## trilha por onde o Tiro anda, o que balança no vento (meio, meia largura, meia altura; altura negativa = pendurado), a
## água que ondula (elipse) e quem mora ali (`YardPathScene`).
const WAY := [Vector2(370, 1395), Vector2(349, 1280), Vector2(350, 1188), Vector2(395, 1062), Vector2(458, 980), Vector2(392, 872), Vector2(302, 778),
		Vector2(365, 650), Vector2(464, 564), Vector2(400, 458), Vector2(302, 374), Vector2(350, 262), Vector2(418, 205), Vector2(371, 162)]
const WAY_MIRROR := [Vector2(370, 1395), Vector2(393, 1280), Vector2(392, 1188), Vector2(347, 1062), Vector2(284, 980), Vector2(350, 872), Vector2(440, 778),
		Vector2(377, 650), Vector2(278, 564), Vector2(342, 458), Vector2(440, 374), Vector2(392, 262), Vector2(324, 205), Vector2(371, 162)]
const WAY_AT := [2, 4, 6, 8, 10, 13]
const PARTS: Array[Dictionary] = [
	{"picture": "trecho1.webp", "way": WAY,
		"stages": [Vector2(350, 1180), Vector2(458, 972), Vector2(302, 770), Vector2(464, 556), Vector2(302, 366)],
		"sway": [Vector4(83, 40, 100, 75), Vector4(655, 495, 90, 125), Vector4(45, 748, 70, 80), Vector4(55, 1262, 95, 90), Vector4(150, 1320, 75, 65),
			Vector4(652, 1296, 80, 72)],
		"pond": Vector4(665, 1035, 125, 115),
		"rabbits": [[Vector2(540, 800), Vector2(604, 742)]], "frogs": [Vector2(556, 1150)], "ducks": [[Vector2(652, 1000), 16.0]],
		"flies": [[Vector2(170, 960), 0], [Vector2(560, 300), 2]]},
	{"picture": "trecho2.webp", "way": WAY_MIRROR,
		"stages": [Vector2(392, 1180), Vector2(284, 972), Vector2(440, 770), Vector2(278, 556), Vector2(440, 366)],
		"sway": [Vector4(640, 285, 80, 115), Vector4(635, 615, 80, 75), Vector4(70, 910, 115, 85), Vector4(60, 1290, 95, 80), Vector4(630, 1280, 95, 85)],
		"pond": Vector4(62, 298, 70, 38),
		"rabbits": [[Vector2(530, 1050), Vector2(596, 990)]], "frogs": [], "ducks": [],
		"flies": [[Vector2(560, 420), 4], [Vector2(150, 800), 2], [Vector2(590, 760), 0], [Vector2(130, 520), 4]]},
	{"picture": "trecho3.webp", "way": WAY,
		"stages": [Vector2(350, 1180), Vector2(458, 972), Vector2(312, 792), Vector2(464, 556), Vector2(302, 366)],
		"sway": [Vector4(45, 250, 90, -120), Vector4(45, 590, 60, 85), Vector4(50, 1245, 95, 80), Vector4(652, 1210, 65, 60)],
		"pond": Vector4(350, 680, 460, 330),
		"rabbits": [[Vector2(590, 440), Vector2(530, 380)]], "frogs": [Vector2(585, 1010)], "ducks": [[Vector2(180, 640), 34.0], [Vector2(500, 770), 20.0]],
		"flies": [[Vector2(140, 1020), 0], [Vector2(590, 330), 2]]},
	{"picture": "trecho4.webp", "way": WAY_MIRROR,
		"stages": [Vector2(392, 1180), Vector2(284, 972), Vector2(440, 770), Vector2(278, 556), Vector2(440, 366)],
		"sway": [Vector4(45, 260, 105, 125), Vector4(660, 520, 95, 125), Vector4(660, 920, 100, 110), Vector4(371, 108, 65, -24)],
		"pond": Vector4(0, 0, 1, 1),
		"rabbits": [[Vector2(120, 1080), Vector2(190, 1010)], [Vector2(530, 300), Vector2(590, 240)]], "frogs": [], "ducks": [],
		"flies": [[Vector2(560, 700), 0], [Vector2(150, 470), 4], [Vector2(170, 900), 2]]},
	{"picture": "trecho5.webp", "way": WAY_MIRROR,
		"stages": [Vector2(392, 1180), Vector2(284, 972), Vector2(440, 770), Vector2(278, 556), Vector2(440, 366)],
		"sway": [Vector4(70, 380, 120, 130), Vector4(660, 60, 100, 90), Vector4(650, 940, 80, 80), Vector4(60, 1180, 95, 100)],
		"pond": Vector4(0, 0, 1, 1),
		"rabbits": [[Vector2(540, 1120), Vector2(600, 1060)]], "frogs": [], "ducks": [], "leaves": true,
		"flies": [[Vector2(570, 620), 2]]},
	{"picture": "trecho6.webp", "way": WAY_MIRROR, "sky": Color("1b2f63"),
		"stages": [Vector2(392, 1180), Vector2(284, 972), Vector2(440, 770), Vector2(278, 556), Vector2(440, 366)],
		"sway": [Vector4(60, 480, 95, 90), Vector4(70, 1200, 95, 110)],
		"pond": Vector4(85, 990, 110, 95),
		"rabbits": [[Vector2(560, 560), Vector2(600, 500)]], "frogs": [Vector2(215, 1085)], "ducks": [], "glow": true, "flies": []}]
const GATE := Vector2(371, 158)   # a mesma em todos os trechos
const POSTS := 54.0
const PICS := "res://assets/sprites/ui/missions/"
const GRASS := Color("aeb03a")
const INK := Color("6e3b1a")
const WOOD := Color("8a4a1e")     # contorno de madeira do papel e das etiquetas
const PAPER := Color("fff3d6")
const NAMES := {"ball": "Bolinha", "catch": "Chuva de petiscos", "run": "Corrida"}
const MARKS := {"ball": "ball", "catch": "treats", "run": "run"}

## O que a pessoa foi jogar: na volta, as estrelas novas saltam e o Tiro anda até a fase que abriu.
static var _went := {}

var _high := TALL
var _view: Control                # janela arredondada do caminho
var _track: Control               # o caminho inteiro; anda para cima e para baixo
var _progress: YardProgress       # estrelas de cada canto e o que já ganhou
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
var _haze: YardPathScene.Haze
var _glow: ColorRect              # anéis de luz embaixo da fase da vez
var _way := Curve2D.new()
var _k := 0.5
var _slider: Tween
var _shown := -1                  # fase que tem o visual "da vez"
var _guide: PathGuide             # a Laís explica o caminho, as estrelas e o portão, uma coisa por visita
var _busy := false                # estrelas saltando, Tiro andando, portão abrindo: a conversa espera
var _asked: Panel                 # etiqueta "Missão" na fase ou no portão que a história pede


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
	_make_view()
	_make_progress()
	_make_frame()
	_make_head()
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
	if not Motion.reduced:
		_box.position.y = _host.size.y + 24.0
		_slide_to(_rest_y, 0.34, true)
	_guide = PathGuide.new()
	add_child(_guide)
	_guide.setup(self, _went.duplicate())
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


## Botão de madeira pintada (`btn_green`) do tamanho pedido: só o miolo estica.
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


## A barra de madeira de baixo, igual à da cozinha e à dos passeios: Caminho, Progresso e Sair.
func _make_foot() -> void:
	var bar := _plain("PathBar", Rect2(0, _high, WIDTH, FOOT), _box)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var wide := _host.size.x + 24.0
	var board := SeedBox.pic(bar, HomeUi.tex("tabbar"), Rect2((WIDTH - wide) / 2.0, 0, wide, FOOT), "Board")
	board.stretch_mode = TextureRect.STRETCH_SCALE
	var list: Array[Array] = [
		["PathTab", "Caminho", ART + "icon_path.png", _show_progress.bind(false)],
		["ProgressTab", "Progresso", ART + "icon_stars.png", _show_progress.bind(true)],
		["CloseBox", "Sair", KitchenPanel.KDIR + "tab_out.png", close]]
	for i in list.size():
		var one := _bare(str(list[i][0]), Rect2(0, 0, 84, 100), bar, list[i][3])
		_tabs[str(list[i][0])] = KitchenPanel.tab_face(one, {"id": "path", "text": list[i][1], "icon": list[i][2]})
	ScreenBar.place(_tabs.values().map(func(one: Dictionary) -> ScreenTab: return one.tab), WIDTH)
	_mark_tabs(false)


func _mark_tabs(progress: bool) -> void:
	for id: String in _tabs:
		var chosen := id == ("ProgressTab" if progress else "PathTab")
		(_tabs[id].tab as ScreenTab).set_on(chosen, true)
		if not Motion.reduced and chosen and is_inside_tree():
			var icon := _tabs[id].icon as Control
			icon.scale = Vector2.ONE * 0.8
			icon.create_tween().tween_property(icon, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_view() -> void:
	var frame := Panel.new()
	frame.name = "PathView"
	frame.position = Vector2(VIEW, VIEW)
	frame.size = Vector2(WIDTH - VIEW * 2.0, _high - VIEW * 2.0)
	frame.add_theme_stylebox_override("panel", SeedBox._pill(GRASS, 26, GRASS, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.clip_contents = true   # o recorte redondo só vale para o desenho: sem este, o dedo na barra acertava uma fase escondida atrás dela
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(frame)
	_view = frame


## A moldura de tábuas arredondadas, com folhas e flores só nos cantos: fica por cima da beirada da pintura.
func _make_frame() -> void:
	var wood := NinePatchRect.new()
	wood.name = "Frame"
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wood.texture = _art("frame")
	wood.patch_margin_left = 240
	wood.patch_margin_right = 240
	wood.patch_margin_top = 180
	wood.patch_margin_bottom = 310
	wood.scale = Vector2.ONE * FRAME
	wood.size = _box.size / FRAME
	wood.draw_center = false
	_box.add_child(wood)


## Papel creme com contorno de madeira: o cabeçalho e as etiquetas.
static func _paper(parent: Control, rect: Rect2, radius: int, edge: int, node_name: String) -> Panel:
	var sheet := Panel.new()
	sheet.name = node_name
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_theme_stylebox_override("panel", SeedBox._pill(PAPER, radius, WOOD, edge))
	sheet.position = rect.position
	sheet.size = rect.size
	parent.add_child(sheet)
	return sheet


## No alto: quantas estrelas já tem e quanto falta para a próxima porteira.
func _make_head() -> void:
	_head = _plain("PathHead", Rect2(34, -16, WIDTH - 68, 46), _box)
	var sheet := _paper(_head, Rect2(Vector2.ZERO, _head.size), 20, 3, "HeadPaper")
	var style := sheet.get_theme_stylebox("panel") as StyleBoxFlat
	style.shadow_color = Color(0.2, 0.08, 0.0, 0.3)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	# A estrela e o baú passam da beirada do papel.
	SeedBox.pic(_head, load("res://assets/sprites/ui/recipe_book/rb_tab_on.png") as Texture2D, Rect2(-20, -9, 65, 64), "Medal")
	SeedBox.pic(_head, _art("star"), Rect2(-7, 4, 39, 37), "Star")
	HomeUi.text(_head, "0", Rect2(44, 0, 36, 45), 22, INK, INK, 0, "PathStars")
	var bar_wide := _head.size.x - 84.0 - 50.0
	var goal := HomeUi.text(_head, "", Rect2(84, 4, bar_wide, 20), 14, INK, INK, 0, "PathGoal")
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var trough := Panel.new()
	trough.name = "GoalBar"
	trough.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trough.add_theme_stylebox_override("panel", SeedBox._pill(Color("b98550"), 6, Color("8a4a1e"), 1))
	trough.position = Vector2(84, 26)
	trough.size = Vector2(bar_wide, 12)
	_head.add_child(trough)
	var fill := Panel.new()
	fill.name = "Fill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffc531"), 6, Color("8a4a1e"), 1))
	fill.size = Vector2(0, 12)
	trough.add_child(fill)
	var chest := SeedBox.pic(_head, _art("chest"), Rect2(_head.size.x - 42, -8, 56, 52), "GoalChest")
	chest.pivot_offset = Vector2(28, 50)


func _make_progress() -> void:
	_progress = YardProgress.new()
	_progress.name = "PathProgress"
	_progress.position = _view.position
	_progress.size = _view.size
	_progress.visible = false
	_box.add_child(_progress)


func _show_progress(on: bool) -> void:
	if closing or _picked or _progress.visible == on:
		return
	_guide.stop()
	_close_balloon()
	_view.visible = not on
	_progress.visible = on
	if on:
		_progress.fill(_path, true)
	_mark_tabs(on)
	Haptics.tap()
	_guide.ask()


# --- O caminho ------------------------------------------------------------------------

func _fill() -> void:
	_path = GameState.yard_path()
	var wide := _view.size.x
	_k = wide / PAINT
	_total = MIST + (1400.0 * PARTS.size() - JOIN * (PARTS.size() - 1)) * _k
	_spots.clear()
	_gate_spots.clear()
	var way: Array[Vector2] = []
	for part in PARTS.size():
		for spot: Vector2 in PARTS[part].stages:
			_spots.append(_point(spot, part))
		_gate_spots.append(_point(GATE, part))
		for spot: Vector2 in PARTS[part].way:
			way.append(_point(spot, part))
	for i in way.size():
		var pull := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
		_way.add_point(way[i], -pull, pull)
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
	_dog = SeedBox.pic(_track, _pic(DogArt.mini(0)), Rect2(0, 0, 62, 54), "PathTiro")
	_dog.pivot_offset = Vector2(31, 50)
	_make_soon()
	_make_asked()
	_layer("air")
	_put_dog(_here())
	_refresh()
	_scroll_to(_stand(_here()).y, true)
	_pop_in()


## Onde começa a pintura do trecho `part` (0 é o de baixo).
func _part_top(part: int) -> float:
	return MIST + (PARTS.size() - 1 - part) * (1400.0 - JOIN) * _k


func _point(at: Vector2, part: int) -> Vector2:
	return Vector2(_view.size.x / 2.0 + (at.x - 350.0) * _k, _part_top(part) + at.y * _k)


## Uma camada em todos os trechos. O de baixo vai por último: o alto dele se desmancha por cima do seguinte.
func _layer(kind_of: String) -> void:
	for part in range(PARTS.size() - 1, -1, -1):
		var layer := YardPathScene.new()
		layer.name = "Scene_%s_%d" % [kind_of, part]
		layer.position.y = _part_top(part)
		layer.size = Vector2(_track.size.x, 1400.0 * _k)
		_track.add_child(layer)
		layer.setup(kind_of, _k, PARTS[part], part == PARTS.size() - 1, JOIN)
		_layers.append(layer)
	if kind_of == "land":
		_haze = YardPathScene.Haze.new()
		_haze.name = "Haze"
		_haze.size = Vector2(_track.size.x, MIST + 96.0 * _k)
		_haze.solid = MIST / _haze.size.y
		_haze.sky = PARTS[PARTS.size() - 1].get("sky", _haze.sky)
		_haze.puff = load("res://assets/sprites/ui/map/luz.png")
		_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_track.add_child(_haze)


## Onde o Tiro está: na última fase que abriu.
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
		tween.tween_interval(0.2 + (i % 5) * 0.07)
		tween.tween_property(button, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_stage(stage: Dictionary) -> Button:
	var index := int(stage.index)
	var button := _bare("Stage_%d" % index, Rect2(_spots[index] - Vector2(44, 40), Vector2(88, 90)), _track, Callable())
	button.pivot_offset = Vector2(44, 70)
	button.pressed.connect(_tap_stage.bind(index))
	SeedBox.pic(button, _art("node"), Rect2(3, 0, NODE, 68), "Disc")
	# Fase com objetivo mostra o que se junta ali: balão, pote, patinho...
	var goal := YardGoal.of(str(stage.kind), int(stage.level))
	var icon: Control
	if goal.is_empty():
		icon = SeedBox.pic(button, _art(str(MARKS[stage.kind])), Rect2(24, 7, 40, 40), "Icon")
	else:
		icon = YardGoal.icon(str(stage.kind), goal, 40.0)
		icon.name = "Icon"
		icon.position = Vector2(24, 7)
		button.add_child(icon)
	icon.pivot_offset = Vector2(20, 36)
	var lock := Padlock.put(button, Vector2(43, 27), 28.0)
	lock.shaded = true
	_paper(button, Rect2(28, 47, 32, 21), 10, 2, "Tag")
	HomeUi.text(button, str(index + 1), Rect2(28, 47, 32, 20), 15, INK, INK, 0, "Number")
	for star in 3:
		var one := SeedBox.pic(button, _art("star_empty"), Rect2(7.0 + star * 24.0, 70.0 + (4.0 if star == 1 else 0.0), 26, 25), "Star_%d" % star)
		one.pivot_offset = Vector2(13, 13)
	return button


## O visual do toco: "lock" (apagado e com cadeado), "now" (aro dourado) ou "open".
func _dress(index: int, look: String) -> void:
	var button := _stages[index]
	var disc := button.get_node("Disc") as TextureRect
	disc.texture = _art({"lock": "node_lock", "now": "node_now", "open": "node"}[look])
	disc.position = Vector2(-7.0, -4.0) if look == "now" else Vector2(4.0, 0.0)
	disc.size = Vector2(101, 76) if look == "now" else Vector2(NODE, 68)
	(button.get_node("Icon") as CanvasItem).visible = look != "lock"
	(button.get_node("LockIcon") as CanvasItem).visible = look == "lock"
	for part: String in ["Tag", "Number"]:
		(button.get_node(part) as CanvasItem).self_modulate.a = 0.6 if look == "lock" else 1.0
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
	doors.wide = POSTS * _k + 1.0
	doors.size = Vector2(240, 52)
	doors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(doors)
	# À esquerda, a tábua com a conta; à direita, o baú.
	var need := _plain("Need", Rect2(-3, 10, 82, 38), button)
	need.pivot_offset = Vector2(41, 38)
	_paper(need, Rect2(2, 3, 78, 32), 16, 3, "Paper")
	_plank(need, "btn_green", Rect2(0, 0, 82, 38)).name = "btn_green"
	SeedBox.pic(need, _art("star"), Rect2(7, 6, 25, 24), "Star")
	HomeUi.text(need, "", Rect2(29, 2, 48, 33), 16, INK, Color("2f6a17"), 0, "Count")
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
	_place_asked()
	for i in _gates.size():
		var gate: Dictionary = _path.gates[i]
		var button := _gates[i]
		var state := "open" if bool(gate.open) else ("ready" if bool(gate.ready) else "shut")
		button.set_meta("state", state)
		(button.get_node("Doors") as YardPathScene.Doors).open = 1.0 if state == "open" else 0.0
		var need := button.get_node("Need") as Control
		need.visible = state != "open"
		(need.get_node("btn_green") as CanvasItem).visible = state == "ready"
		(need.get_node("Paper") as CanvasItem).visible = state != "ready"
		(need.get_node("Star") as CanvasItem).visible = state != "ready"
		var count := need.get_node("Count") as Label
		count.text = "Abrir!" if state == "ready" else "%d/%d" % [mini(int(_path.stars), int(gate.need)), int(gate.need)]
		count.position = Vector2(17, 0) if state == "ready" else Vector2(29, 2)
		count.add_theme_color_override("font_color", Color.WHITE if state == "ready" else INK)
		count.add_theme_constant_override("outline_size", 5 if state == "ready" else 0)
		(button.get_node("Chest") as TextureRect).texture = _art("chest_open" if state == "open" else "chest")
	(_head.find_child("PathStars", true, false) as Label).text = str(int(_path.stars))
	var goal := _head.get_node("PathGoal") as Label
	var fill := _head.get_node("GoalBar/Fill") as Control
	var room := (_head.get_node("GoalBar") as Control).size.x
	var next := int(_path.next_gate)
	if next < 0 or next >= _gates.size():
		goal.text = "Portão aberto!"
		fill.size.x = room
	else:
		var need := int(_path.gates[next].need)
		var missing := need - int(_path.stars)
		goal.text = "Abra o portão!" if missing <= 0 else ("Falta 1 para o baú" if missing == 1 else "Faltam %d para o baú" % missing)
		var base := int(_path.gates[next - 1].need) if next > 0 else 0
		fill.size.x = room * clampf(float(int(_path.stars) - base) / maxf(1.0, float(need - base)), 0.0, 1.0)
	(_head.get_node("GoalChest") as TextureRect).texture = _art("chest_open" if next < 0 or next >= _gates.size() else "chest")
	_head.set_meta("goal", goal.text)


func _make_asked() -> void:
	_asked = Panel.new()
	_asked.name = "Asked"
	_asked.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_asked.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffd84a"), 13, SeedBox.INK, 2))
	_asked.size = Vector2(66, 25)
	_asked.pivot_offset = Vector2(33, 30)
	_track.add_child(_asked)
	HomeUi.text(_asked, "Missão", Rect2(0, 0, 66, 24), 14, SeedBox.INK)


## O que a missão da vez pede neste caminho: {"stage": fase} ou {"gate": portão}; {} = nada daqui.
static func asked_spot() -> Dictionary:
	for quest: String in GameState.progress.active_steps().values():
		for goal: Dictionary in Database.quests[quest].goals:
			var target := int(goal.get("target", 1))
			if GameState.goal_value(goal) >= target:
				continue
			if goal.get("key") == "path_stage":
				return {"stage": target - 1}
			if goal.get("key") == "path_gate":
				return {"gate": target - 1}
	return {}


func _place_asked() -> void:
	var spot := asked_spot()
	_asked.visible = not spot.is_empty()
	if spot.has("stage"):
		_asked.position = _spots[int(spot.stage)] + Vector2(-33, -74)
	elif spot.has("gate"):
		_asked.position = _gate_spots[int(spot.gate)] + Vector2(-33, -78)
	_asked.set_meta("rest", _asked.position.y)


## A luz fica embaixo da fase da vez ou da porteira que já pode abrir.
func _place_glow() -> void:
	var at := Vector2.INF
	if _shown >= 0:
		at = _spots[_shown] + Vector2(0, 14)
	for i in _gate_spots.size():
		if _shown < 0 and bool(_path.gates[i].ready):
			at = _gate_spots[i]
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


func _scroll_to(spot_y: float, at_once: bool, seconds: float = 0.45) -> void:
	var want := clampf(_view.size.y * 0.58 - spot_y, _view.size.y - _total, 0.0)
	if at_once:
		_track.position.y = want
	else:
		_slide_track(want, seconds)


func _slide_track(want: float, seconds: float = 0.45) -> void:
	_speed = 0.0
	if Motion.reduced or not is_inside_tree():
		_track.position.y = want
		return
	if _slider != null:
		_slider.kill()
	_slider = create_tween()
	_slider.tween_property(_track, "position:y", want, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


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
		_open_balloon(index, "Fase %d" % (index + 1), "Passe pelo portão primeiro." if _gate_before(index) else "Ganhe uma estrela na fase anterior.", "")
		return
	var action := "Jogar!" if int(stage.stars) == 0 else "De novo!"
	var goal := YardGoal.of(str(stage.kind), int(stage.level))
	if goal.is_empty():
		_open_balloon(index, str(NAMES[stage.kind]), str(stage.text), action)
	else:
		_open_balloon(index, str(goal.name), str(goal.how), action, Vector2.INF, goal)


## A fase está logo depois de uma porteira fechada?
func _gate_before(index: int) -> bool:
	var per := int(GameState.yard_path_rules().per_gate)
	return index % per == 0 and index > 0 and GameState.yard_gates_open() < index / per \
			and int(_path.stages[index - 1].stars) > 0


func _open_balloon(index: int, head: String, text: String, action: String, at: Vector2 = Vector2.INF, goal: Dictionary = {}) -> void:
	_close_balloon()
	var wide := 232.0
	var font := load(HomeUi.FONT) as Font
	var lines := maxi(1, int(roundf(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide - 52.0, 14).y / font.get_height(14)))) if text != "" else 0
	var needs := 0.0 if goal.is_empty() else 34.0
	var high := 46.0 + lines * 19.0 + needs + (61.0 if action != "" else 12.0)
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
	if not goal.is_empty():   # quanto pede cada estrela
		var left := wide / 2.0 - 103.0
		for i in 3:
			var long := 54.0 + i * 13.0
			var pill := _plain("Need_%d" % (i + 1), Rect2(left, 44.0 + lines * 19.0, long, 26), card)
			left += long + 5.0
			_paper(pill, Rect2(0, 0, long, 26), 13, 2, "Paper")
			for star in i + 1:
				SeedBox.pic(pill, _art("star"), Rect2(6.0 + star * 13.0, 4, 19, 18), "Star_%d" % star)
			HomeUi.text(pill, str(int(goal.need[i])), Rect2(23.0 + i * 13.0, 1, 26.0, 23), 15, INK, INK, 0, "Count")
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
	var mark := SeedBox.pic(cover, _art(str(MARKS[kind_id])), Rect2(12, 12, 44, 44), "Mark")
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
			_open_balloon(-2 - index, "Portão do baú", ("Falta 1 estrela." if missing == 1 else "Faltam %d estrelas." % missing) + " Jogue de novo para ganhar mais.", "", _gate_spots[index] - Vector2(0, 40))
		else:
			_open_balloon(-2 - index, "Portão do baú", GameState.open_yard_gate_error(index), "", _gate_spots[index] - Vector2(0, 40))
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
		_guide.ask()
		return
	_busy = true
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
	tween.tween_callback(func() -> void:
		_busy = false
		_walk_dog(_here())
		_guide.ask())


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
	if _progress.visible:
		_progress.fill(_path)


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
	_busy = true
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
		_busy = false
		_walk_dog(_here(), unlocks))


## O ponto da trilha ao lado da fase `index` (ou na última porteira).
func _trail(index: int) -> Vector2:
	var part := mini(index / 5, PARTS.size() - 1)
	return _point(PARTS[part].way[int(WAY_AT[index - part * 5])], part)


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
		var at := _way.get_closest_offset(_trail(i))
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
		_dog.texture = _pic(DogArt.mini(0))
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
		_dog.texture = _pic(DogArt.mini(int(_dog_frame)))
	if not Motion.reduced and _view.visible:
		# Só o que está na janela se mexe: o resto do caminho fica quieto.
		for layer in _layers:
			var top := layer.position.y + _track.position.y
			layer.visible = top < _view.size.y and top + layer.size.y > 0.0
			if layer.visible:
				layer.tick(delta)
		_haze.clock = _age
		if _haze.position.y + _haze.size.y + _track.position.y > 0.0:
			_haze.queue_redraw()
		(_glow.material as ShaderMaterial).set_shader_parameter("clock", _age)
		if not _dog_walks:
			# De vez em quando, dá um pulinho de quem quer brincar.
			var hop := clampf((fposmod(_age, 4.2) - 3.5) / 0.5, 0.0, 1.0)
			_dog.position.y = _stand(int(_dog.get_meta("at", 0))).y - _dog.pivot_offset.y - sin(hop * PI) * 11.0
		for i in _stages.size():
			var icon := _stages[i].get_node("Icon") as Control
			if i == _shown:
				# A fase da vez quica: sobe, desce e amassa quando encosta.
				var jump := absf(sin(_age * 2.9))
				icon.position.y = 7.0 - jump * 14.0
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
		if _asked.visible:
			var lift := absf(sin(_age * 2.4))
			_asked.position.y = float(_asked.get_meta("rest")) - lift * 5.0
			_asked.scale = Vector2(1.0 + 0.06 * pow(1.0 - lift, 4.0), 1.0 - 0.08 * pow(1.0 - lift, 4.0))
		(_track.get_node("SoonSign") as Control).rotation = sin(_age * 1.3) * 0.035
		if is_instance_valid(_balloon) and _balloon.has_node("StagePlay"):
			(_balloon.get_node("StagePlay") as Control).rotation = sin(_age * 4.0) * 0.012
	if _drag == Vector2.INF and absf(_speed) > 4.0:
		_track.position.y = clampf(_track.position.y + _speed * delta, _view.size.y - _total, 0.0)
		_speed = lerpf(_speed, 0.0, minf(1.0, delta * 5.0))


## O dedo no caminho rola a trilha (no lugar de puxar a caixa para fechar).
func _input(event: InputEvent) -> void:
	if closing or _picked or _track == null or not _view.visible or _guide.talking():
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
