class_name YardStart
extends Control
## Começo da Bolinha, da Chuva de petiscos e do Show: a caixa de madeira com o nível, o desafio de hoje, as bolinhas
## (cestinhos, fantasias) e o Jogar. Sobe por cima do próprio campo, que espera parado atrás; tocar numa bolinha já troca a do Tiro.
## Só na primeira partida de cada abertura (nunca na aula, no "Jogar de novo" nem na Bolinha a dois).
## Desenho em docs/plans/menu_brincar/README.md.

signal picked(id: String)
signal play

const WIDTH := 352.0
const HEIGHT := 304.0
const BOTTOM := 8.0
const TILE := Vector2(76.0, 62.0)
const GAP := 6.0
const KINDS := {
	"ball": {"title": "Escolha a bolinha", "skins": "ball_skins", "now": "ball_skin", "use": "use_ball_skin", "see": "see_ball_skins",
		"progress": "ball_progress", "challenge": "ball_challenge"},
	"catch": {"title": "Escolha o cestinho", "skins": "rain_skins", "now": "rain_skin", "use": "use_rain_skin", "see": "see_rain_skins",
		"progress": "rain_progress", "challenge": "rain_challenge"},
	"show": {"title": "Escolha a fantasia", "skins": "show_hats", "now": "show_hat", "use": "use_show_hat", "see": "see_show_hats",
		"progress": "show_progress", "challenge": "show_challenge"},
}

var kind := "ball"
var stage_level := 1
var leaving := false
var _box: Control
var _line: Label
var _tiles: Dictionary = {}       # id -> botão
var _names: Dictionary = {}
var _fresh := false


static func make(which: String, level: int = 1) -> YardStart:
	var panel := YardStart.new()
	panel.stage_level = level
	panel.kind = which
	panel.name = "YardStart"
	return panel


## Quanto o campo sobe para o Tiro continuar à vista acima da caixa, com o chão em `floor_y` da tela.
func lift_for(floor_y: float, height: float) -> float:
	return maxf(0.0, floor_y - (height - HEIGHT - BOTTOM - 26.0))


## Enquanto a caixa está aberta, do placar só fica o X.
static func quiet(hud: Control, keep: Control, on: bool) -> void:
	for node: Node in hud.get_children():
		if node is CanvasItem and node != keep:
			(node as CanvasItem).self_modulate.a = 0.0 if on else 1.0
			(node as CanvasItem).modulate.a = 0.0 if on else 1.0


func _ask(what: String) -> Variant:
	return GameState.call(str(KINDS[kind][what]))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # o X da partida continua valendo
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_box = Control.new()
	_box.name = "StartBox"
	_box.size = Vector2(WIDTH, HEIGHT)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	PlayBox.wood(_box)
	PlayBox.title(_box, str(KINDS[kind].title), WIDTH / 2.0)
	_make_status()
	_make_tiles()
	var go := FrameCard.button("Começar" if kind == "show" else "Jogar", "green", 210.0, "StartPlay", _go)
	go.position = Vector2(roundf((WIDTH - 210.0) / 2.0), 240.0)
	go.size = go.custom_minimum_size
	go.pivot_offset = go.size / 2.0
	_box.add_child(go)
	resized.connect(_place)
	_place()
	if Motion.reduced:
		return
	var rest := _box.position.y
	_box.position.y = _height() + 24.0
	_box.create_tween().tween_property(_box, "position:y", rest, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var beat := go.create_tween().set_loops()
	beat.tween_property(go, "scale", Vector2.ONE * 1.04, 0.5).set_delay(0.8).set_trans(Tween.TRANS_SINE)
	beat.tween_property(go, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)


func _height() -> float:
	return size.y if size.y > 1.0 else get_viewport_rect().size.y


func _place() -> void:
	if leaving:
		return
	var width := size.x if size.x > 1.0 else get_viewport_rect().size.x
	_box.position = Vector2(roundf((width - WIDTH) / 2.0), _height() - HEIGHT - BOTTOM)


## Uma linha: em que nível está e o desafio de hoje.
func _make_status() -> void:
	var plate := Panel.new()
	plate.name = "StartStatus"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", SeedBox._pill(SeedBox.CREAM, 16, Color("cfae78"), 2))
	plate.position = Vector2(12, 28)
	plate.size = Vector2(WIDTH - 24.0, 38)
	_box.add_child(plate)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var progress: Dictionary = _ask("progress")
	var aim: Dictionary = {} if kind == "show" else YardGoal.of(kind, stage_level)
	var level := UiKit.hbox(6)
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := StepCardUi.wood("Mestre" if bool(progress.master) else ("Nível %d" % int(progress.level) if aim.is_empty() else str(aim.name)), 16)
	text.name = "StartLevel"
	level.add_child(text)
	if not aim.is_empty():
		level.add_child(YardGoal.icon(kind, aim, 26.0))
		level.move_child(level.get_child(-1), 0)
	elif not bool(progress.max):
		var bar := YardBallUi.Bar.new(12.0, 64.0)
		bar.name = "StartLevelBar"
		bar.ratio = float(progress.xp) / 100.0
		level.add_child(bar)
	row.add_child(level)
	var goal: Dictionary = _ask("challenge")
	var script: GDScript = {"ball": YardBallUi, "catch": YardRainUi, "show": TrickGameUi}[kind]
	row.add_child(script.challenge_line("Hoje", str(goal.kind if kind == "show" else goal.icon), int(goal.have), int(goal.need), bool(goal.done), 15))


func _make_tiles() -> void:
	var chosen := str(_ask("now"))
	var list: Array = _ask("skins")
	var left := roundf((WIDTH - TILE.x * 4.0 - GAP * 3.0) / 2.0)
	for i in list.size():
		var skin: Dictionary = list[i]
		var id := str(skin.id)
		var tile := _tile(skin)
		tile.position = Vector2(left + (i % 4) * (TILE.x + GAP), 74.0 + (i / 4) * (TILE.y + GAP))
		_box.add_child(tile)
		_tiles[id] = tile
		_names[id] = str(skin.name) if bool(skin.owned) else str(skin.how_text)
		_fresh = _fresh or bool(skin.new)
	_line = HomeUi.text(_box, "", Rect2(12, 211, WIDTH - 24.0, 24), 16, SeedBox.CREAM, Color("4a2510"), 4, "StartName")
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mark(chosen)


func _tile(skin: Dictionary) -> Button:
	var id := str(skin.id)
	var owned := bool(skin.owned)
	var tile := Button.new()
	tile.name = "Skin_" + id
	tile.focus_mode = Control.FOCUS_NONE
	tile.size = TILE
	tile.pivot_offset = TILE / 2.0
	tile.set_meta("owned", owned)
	var art: Control
	if kind == "ball":
		art = YardBallUi.picture(YardBallUi.ball(id), 46.0, "Art")
		art.size = Vector2(46, 46)
	elif kind == "show":
		art = YardBallUi.picture(TrickGameUi._art("hat_" + id), 48.0, "Art")
		art.size = Vector2(48, 48)
	else:
		art = YardRainUi.Basket.new(id, false, Vector2(60, 46))
		art.name = "Art"
		art.size = Vector2(60, 46)
	art.position = (TILE - art.size) / 2.0
	art.pivot_offset = art.size / 2.0
	if not owned:
		art.modulate = Color(0.24, 0.16, 0.12, 0.5)   # a sombra do que falta ganhar
	tile.add_child(art)
	if bool(skin.new):
		var badge := UiKit.spark(20)
		badge.name = "NewSkin"
		badge.position = Vector2(TILE.x - 19.0, -3.0)
		badge.size = Vector2(20, 20)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(badge)
	tile.button_down.connect(func() -> void: tile.scale = Vector2.ONE * 0.93)
	tile.button_up.connect(func() -> void: tile.scale = Vector2.ONE)
	tile.pressed.connect(_pick.bind(id))
	return tile


func _mark(chosen: String) -> void:
	for id: String in _tiles:
		var tile: Button = _tiles[id]
		var on := id == chosen
		tile.set_meta("selected", on)
		var style := SeedBox._pill(Color("ffe9a0") if on else (Color("fff6e0") if bool(tile.get_meta("owned")) else Color("d9c39c")), 14,
				Color("f5a81c") if on else Color("b98f56"), 4 if on else 2)
		for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			tile.add_theme_stylebox_override(phase, style)
	_line.text = str(_names.get(chosen, "Sem fantasia" if kind == "show" else ""))


func _pick(id: String) -> void:
	if leaving:
		return
	var tile: Button = _tiles[id]
	if not bool(tile.get_meta("owned")):
		# Ainda não é dele: treme e a linha diz como ganhar.
		Haptics.error()
		Motion.shake(tile.get_node("Art") as Control)
		_line.text = str(_names[id])
		return
	if kind == "show" and bool(tile.get_meta("selected")):
		id = "none"   # tocar de novo tira a fantasia
	if GameState.call(str(KINDS[kind].use), id) != "":
		return
	Haptics.tap()
	_mark(id)
	Motion.bounce(tile.get_node("Art") as Control)
	picked.emit(id)


func _go() -> void:
	if leaving:
		return
	Haptics.tap()
	leave()
	play.emit()


## Desce e some.
func leave() -> void:
	if leaving:
		return
	leaving = true
	name = "YardStartLeaving"
	if _fresh:
		_ask("see")
	if Motion.reduced or not is_inside_tree():
		queue_free()
		return
	for button: Node in _box.find_children("*", "Button", true, false):
		(button as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := _box.create_tween()
	tween.tween_property(_box, "position:y", _height() + 24.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
