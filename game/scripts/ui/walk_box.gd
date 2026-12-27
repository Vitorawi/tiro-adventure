class_name WalkBox
extends Control
## Menu de passeios: uma caixa de madeira bem redonda sobe por cima da Praça, sem escurecer.
## Em cima, o lugar escolhido com a Laís e o Tiro correndo; no meio, os dez níveis e os botões (os mesmos da cozinha);
## embaixo, os nove passeios de uma vez, cada um com o Tiro correndo lá, e a barra Treinar · Diário · Sair no lugar das
## abas. Tocar num cartão só troca o palco: quem começa o passeio é o botão.
## Abre pelo pedido de sempre (`Events.sheet_requested` com `WalksUi.build()`): a `Sheet` chama `open_in_shell`.
## Desenho e regras em docs/plans/passeios_menu/README.md.

const LevelUi := preload("res://scripts/ui/leash_level_ui.gd")
const WIDTH := 352.0
const HEIGHT := 530.0             # o tamanho do desenho da caixa (BOX em tools/passeios_menu_art.py)
const BAR := 78.0                 # a barra de baixo, no lugar das abas
const SIDE := 20.0
const INNER := WIDTH - SIDE * 2.0
const SLOP := 12.0
const PULL := 60.0                # puxou isto para baixo: fecha
const KEY := "walk_box"
const TITLE := "Vamos passear?"
const STAGE := Rect2(SIDE, 26, INNER, 127)
const STAGE_ROUND := 24.0
const INFO := Rect2(SIDE, 161, INNER, 83)
const ACTIONS := Rect2(SIDE, 253, INNER, 48)
const GRID_Y := 311.0
const CARD := Vector2(98, 60)
const CARD_GAP := Vector2(9, 7)
const CARD_ROUND := 20
const TRACK_Y := 30.0             # meio da régua dos níveis, dentro do balão
const LINE_Y := 50.0              # a linha de baixo da régua
const CARD_SPEED := 30.0          # px por segundo que o chão passa nos cartões
const CARD_STRIDE := 25.0
const LEVELS := 10
const DIARY_TITLE := "Diário de passeios"
const DIARY_H := 288.0            # altura do livro do diário, antes da escala
const DIARY_K := 0.94
const DIARY_Y := 21.0
const INK := CookV2.INK
const SOFT := CookV2.INK_SOFT
const NONE := Color(0, 0, 0, 0)
const HONEY := Color8(246, 190, 70)
const TRACK_OFF := Color8(222, 200, 164)
const TRACK_EDGE := Color8(122, 74, 38)

static var _current: WalkBox

var closing := false
var selected := ""                # passeio no palco
var level_shown := 0              # nível tocado na trilha (0 = o de agora)
var _asked := ""                  # caminho pedido por quem abriu
var _host: Control
var _main: Node
var _room: RoomView
var _box: Control
var _stage: WalkStage
var _over: Control                # nome, selos e achados por cima do palco
var _info: Control
var _acts: Control
var _foot: Control
var _bar_art: TextureRect
var _cards := {}                  # rota -> Button
var _scenes := {}                 # rota -> WalkStage.Backdrop do cartão
var _ran := 0.0                   # px que os cartões já andaram
var _pending: Array[String] = []  # cartões que ainda esperam o desenho, um por quadro
var _time_label: Label
var _ring: RingProgress
var _said := ""                   # frase da vez no lugar da linha dos níveis
var _rest_y := 0.0
var _slide: Tween
var _press := Vector2.INF
var _pull := 0.0
var _moved := false
var _bar: CanvasItem
var _bar_was := false
var _age := 0.0
var _tick := 0.0
var _dirty := false
var _diary: WalkDiaryBook         # o diário aberto no lugar do palco (null = menu de passeios)
var _diary_id := ""               # a folha à vista
var _first_fresh := {}            # primeira vez no diário: o que ainda vai ganhar cor em cada folha


## `route` = já aberta naquele caminho ("" = o melhor da vez).
static func make(route: String = "", diary: bool = false) -> WalkBox:
	var box := WalkBox.new()
	box._asked = route
	box._build()
	if diary:
		box.open_diary(true)
	return box


static func current() -> WalkBox:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	if current() != null:
		_current.close(immediate)


## Topo da caixa na tela (com o título): o aviso e a fala do guia ficam acima disto.
func screen_top() -> float:
	return (_host.global_position.y if _host != null else 0.0) + _rest_y - 22.0


## Põe a caixa por cima da tela à vista. `false` = sem a casca (teste isolado): quem chamou a hospeda.
func open_in_shell() -> bool:
	var shell := ShopV2.main_node() as Control
	if shell == null:
		return false
	for other: String in ["FramePanel", "CookPanel", "RecipeBookPanel", "NotebookScreen", "MarketStall"]:
		_close_other(other)
	Events.sheet_close_requested.emit()
	if is_instance_valid(_current):
		_current.free()
	_current = self
	_host = shell
	_main = shell
	for node: Node in shell.get_tree().get_nodes_in_group("room_views"):
		if node is RoomView and (node as RoomView).is_visible_in_tree():
			_room = node
	if _room != null:
		_room.close_tray()
	z_index = 7
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_host.add_child(self)
	size = _host.size
	_place()
	_main.call("set_row2_blocker", KEY, true)
	_main.call("set_tabs_down", true)
	_look(true)
	_host.resized.connect(_on_resized)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(_on_world)
	if Motion.reduced:
		while not _pending.is_empty():
			_load_next()
	else:
		_box.position.y = _host.size.y + 24.0
		_slide_to(_rest_y, 0.34, true)
	return true


static func _close_other(kind: String) -> void:
	match kind:
		"FramePanel":
			FramePanel.close_current(true)
		"CookPanel":
			CookPanel.close_current(true)
		"RecipeBookPanel":
			RecipeBookPanel.close_current(true)
		"NotebookScreen":
			NotebookScreen.close_current(true)
		"MarketStall":
			MarketStall.close_current(true)


func _build() -> void:
	name = "WalkBox"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(WIDTH, HEIGHT + 30.0 + BAR)
	_box = Control.new()
	_box.name = "WalksBoard"
	_box.size = Vector2(WIDTH, HEIGHT)
	_box.position = Vector2(0, 30)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	SeedBox.pic(_box, load("res://assets/sprites/ui/walks/box.webp") as Texture2D, Rect2(0, 0, WIDTH, HEIGHT), "Wood")
	_stage = WalkStage.new()
	_box.add_child(_stage)
	_stage.setup(STAGE, STAGE_ROUND)
	_over = _layer("StageNotes", STAGE)
	_info = _layer("WalkInfo", INFO)
	_acts = _layer("WalkActions", ACTIONS)
	for id: String in routes():
		_pending.append(id)
		_add_card(id, _cards.size())
	_make_bar()
	PlayBox.title(_box, TITLE, WIDTH / 2.0 - 12.0)
	selected = _first_choice()
	_refresh()
	Events.state_changed.connect(_on_state)


func _layer(node_name: String, rect: Rect2) -> Control:
	var layer := Control.new()
	layer.name = node_name
	layer.position = rect.position
	layer.size = rect.size
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(layer)
	return layer


func _place() -> void:
	_rest_y = _host.size.y - BAR - HEIGHT
	_box.position = Vector2(roundf((_host.size.x - WIDTH) / 2.0), _rest_y)
	_place_bar(_host.size.x)


## Na Praça a câmera chega perto do portão, por cima da caixa.
func _look(on: bool) -> void:
	if on:
		if _room == null:
			return
		_bar = _host.find_child("WorldBar", true, false) as CanvasItem
		if _bar != null:
			_bar_was = _bar.visible
			_bar.visible = false
		var gate := _room.zone_bounds("place:walk")
		if gate.size.x > 0.0:
			var top := _host.global_position.y + Hud.ROW2_TOP
			_room.frame_spot(gate, Rect2(_host.global_position.x + 16.0, top, _host.size.x - 32.0, maxf(60.0, screen_top() - top - 6.0)))
		_room.hush_balloons(true)
	elif is_instance_valid(_room):
		_room.unframe_plots()
		_room.hush_balloons(false)
		if is_instance_valid(_bar) and _bar_was:
			_bar.visible = true
		_bar = null


# --- Quais passeios e como estão -----------------------------------------------------

## Os nove, dos que abrem primeiro aos últimos (a ordem do walks.json não é a de abrir).
static func routes() -> Array[String]:
	var ordered: Array[String] = []
	for id: String in Database.walks.get("order", []):
		ordered.append(id)
	return ordered


static func has_leash(id: String) -> bool:
	return not (GameState.walk_def(id).get("leash", {}) as Dictionary).is_empty()


## Por que o caminho ainda não abriu ("" = aberto). O Mirante só abre quando a história leva o Tiro até lá.
static func lock_reason(id: String) -> String:
	var reason := GameState.walk_lock_error(id)
	if reason == "" and bool(GameState.walk_def(id).get("list_after_junto", false)) and id != "forest_trail" \
			and not GameState.walk_listed_later(id) and not GameState.leash_required(id):
		return "Continue a História"
	return reason


## O que o palco mostra ao abrir: o passeio que está acontecendo, o pedido, o caminho novo mais longo ou o primeiro.
func _first_choice() -> String:
	if GameState.walk_ready():
		var back := str(GameState.walk_result_view().get("id", ""))
		if _cards.has(back):
			return back
	if GameState.walk_state.active() and _cards.has(str(GameState.walk_state.current.id)):
		return str(GameState.walk_state.current.id)
	if _asked != "" and _cards.has(_asked):
		return _asked
	if WalksUi.focus_route != "" and _cards.has(WalksUi.focus_route):
		return WalksUi.focus_route
	var open: Array[String] = []
	for id: String in routes():
		if lock_reason(id) == "":
			open.append(id)
	var newest := ""
	var first := ""
	for id in open:
		if not has_leash(id) or GameState.leash_walk_error(id) != "":
			continue
		if first == "":
			first = id
		if GameState.progress.stat("leash_walk:" + id) == 0:
			newest = id
	if newest != "":
		return newest
	if first != "":
		return first
	return open[0] if not open.is_empty() else routes()[0]


func _on_state() -> void:
	_dirty = true


func choose(id: String) -> void:
	if closing or not _cards.has(id):
		return
	selected = id
	level_shown = 0
	_said = ""
	_refresh()


func _refresh() -> void:
	_dirty = false
	if _diary != null:
		_refresh_diary()
		return
	_time_label = null
	_ring = null
	for layer: Control in [_over, _info, _acts, _foot]:
		for child in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
	var reason := lock_reason(selected)
	var out := _walking_here()
	_stage.show_route(selected, reason == "", has_leash(selected) and not out, WalksUi.chosen_buddy() if has_leash(selected) and not out else "")
	_fill_over(reason, out)
	if out:
		_fill_out()
	elif _baggage_here():
		_fill_baggage()
	else:
		if reason != "":
			_fill_locked(reason)
		elif has_leash(selected):
			_fill_levels()
		else:
			_fill_alone()
		_fill_actions(reason)
	_fill_foot()
	for id: String in _cards:
		_dress_card(id)


func _walking_here() -> bool:
	return GameState.walk_state.active() and not GameState.walk_ready() and str(GameState.walk_state.current.get("id", "")) == selected


func _baggage_here() -> bool:
	return GameState.walk_ready() and str(GameState.walk_result_view().get("id", selected)) == selected


# --- Palco ---------------------------------------------------------------------------

func _fill_over(reason: String, out: bool) -> void:
	var data := GameState.walk_def(selected)
	var title := HomeUi.text(_over, str(data.get("name", "")), Rect2(17, 8, INNER - 84.0, 28), 20, Color.WHITE, Color("5c3216"), 7, "WalkName")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ink(title, reason != "")
	var time := chip(_over, Vector2(15, 38), clock_icon(), TimeText.short(int(data.get("seconds", 0))), "neutral", "WalkMinutes")
	chip(_over, Vector2(19.0 + time.size.x, 38), Database.need_icon("energy"), str(int(data.get("energy", 0))), "neutral", "WalkEnergy")
	if reason != "":
		Padlock.put(_over, Vector2(INNER - 36.0, 34), 40.0).alive = true
		return
	if has_leash(selected):
		var level := GameState.leash_level(selected)
		var medal: Control = LevelUi.medal(level, 50.0, "LevelMedal_" + selected)
		medal.position = Vector2(INNER - 62.0, 8)
		medal.pivot_offset = medal.size / 2.0
		_over.add_child(medal)
		var best := paws(_over, Vector2(16, STAGE.size.y - 28.0), int(GameState.park.leash_best.get(selected, 0)), 18.0, "LeashBest_" + selected, 1.0)
		best.visible = GameState.progress.stat("leash_walk:" + selected) > 0
		if not out:
			_buddy_button()


## Quem vai junto: um toque troca de amigo e ele aparece andando no palco.
func _buddy_button() -> void:
	var ids := GameState.leash_buddies()
	if ids.is_empty():
		return
	var chosen := WalksUi.chosen_buddy()
	var button := _plain("LeashBuddy", Rect2(INNER - 61.0, 64, 48, 48), _next_buddy)
	button.set_meta("chosen", chosen)
	_over.add_child(button)
	var disc := Panel.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_theme_stylebox_override("panel", SeedBox._pill(SeedBox.CREAM if chosen != "" else Color(1, 0.96, 0.86, 0.82), 20, HONEY if chosen != "" else Color("a8733f"), 3))
	disc.position = Vector2(4, 4)
	disc.size = Vector2(40, 40)
	button.add_child(disc)
	if chosen != "":
		var face := SeedBox.pic(button, load(str(GameState.friend_def(chosen).portrait)) as Texture2D, Rect2(8, 8, 32, 32), "Portrait")
		face.texture_filter = UiKit.filter_for(face.texture)
	else:
		var paw := SeedBox.pic(button, UiKit.ui_icon("find_paw"), Rect2(12, 12, 24, 24), "Paw")
		paw.modulate = Color(1, 1, 1, 0.75)
		HomeUi.text(button, "+", Rect2(27, 24, 20, 22), 20, Color.WHITE, Color("5c3216"), 6)


func _next_buddy() -> void:
	var ids := GameState.leash_buddies()
	var at := ids.find(WalksUi.chosen_buddy())
	var next := "" if at == ids.size() - 1 else str(ids[at + 1])
	Haptics.tap()
	level_shown = 0
	_said = GameState.leash_buddy_text(next) if next != "" else "Só você e o Tiro"
	WalksUi.choose_buddy(next)
	_refresh()


# --- Níveis, espera e caminhos fechados ------------------------------------------------

## O balão creme das falas, com a beira marrom e a sombrinha.
func _paper() -> void:
	const PAD := SpeakerStrip.BALLOON_PAD
	var card := NinePatchRect.new()
	card.name = "Paper"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.texture = HomeUi.tex("nova_strip")
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		card.set_patch_margin(side, SpeakerStrip.BALLOON_MARGIN)
	card.position = -Vector2.ONE * PAD
	card.size = (INFO.size + Vector2.ONE * PAD * 2.0) * 3.0
	card.scale = Vector2.ONE / 3.0
	_info.add_child(card)


## Os dez níveis de uma vez, uma patinha em cada: feitas coloridas, a de agora maior e as que faltam em creme, presas numa
## régua que enche até a de agora; embaixo, uma linha só.
func _fill_levels() -> void:
	_paper()
	var level := GameState.leash_level(selected)
	var path := ShopV2.plain(_info, "LevelTrack_" + selected, Rect2(0, 0, INNER, 54))
	path.set_meta("level", level)
	var gap := (INNER - 28.0) / LEVELS
	path.draw.connect(func() -> void:
		var rail := Rect2(14.0 + gap * 0.5, TRACK_Y - 6.0, gap * (LEVELS - 1), 13)
		path.draw_style_box(SeedBox._pill(TRACK_OFF, 7, TRACK_EDGE, 2), rail)
		rail.size.x *= (level - 1.0) / (LEVELS - 1)
		if level > 1:
			path.draw_style_box(SeedBox._pill(HONEY, 7, TRACK_EDGE, 2), rail))
	var now: Button
	for n in range(1, LEVELS + 1):
		var state := "done" if n < level else ("current" if n == level else "next")
		var button := _plain("Level_%d" % n, Rect2(14.0 + gap * (n - 1), 8, gap, 46), _tap_level.bind(n))
		button.set_meta("state", state)
		button.set_meta("selected", n == level_shown)
		path.add_child(button)
		var px := 42.0 if state == "current" else (32.0 if n == level_shown else 27.0)
		var medal: Control = LevelUi.medal(n, px, "Medal", Callable(), state == "next")
		medal.position = Vector2(gap / 2.0, TRACK_Y - 8.0) - Vector2(px, px) / 2.0
		medal.pivot_offset = Vector2(px, px) / 2.0
		button.add_child(medal)
		if state == "current":
			now = button
			if not Motion.reduced and is_inside_tree():
				var pulse := medal.create_tween().set_loops()
				pulse.tween_property(medal, "scale", Vector2.ONE * 1.08, 0.55).set_trans(Tween.TRANS_SINE)
				pulse.tween_property(medal, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)
	now.move_to_front()  # a maior passa um pouco por cima das vizinhas
	_level_line(level)


func _level_line(level: int) -> void:
	var line := Rect2(16, LINE_Y, INNER - 32.0, 26)
	if _said != "":
		lbl(_info, _said, line, 14, "LeashBuddyText", INK, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
		return
	var n := level_shown
	if n == 0 or n == level:
		var record: Dictionary = GameState.park.leash_record.get(selected, {})
		if n == level and int(record.get("score", 0)) > 0:
			var combo := int(record.get("combo", 0))
			var half := line.size.x / 2.0
			lbl(_info, "Recorde %d" % int(record.score), Rect2(line.position, Vector2(half - 6.0, 26)), 14, "LevelRecord", INK, HORIZONTAL_ALIGNMENT_RIGHT)
			lbl(_info, "Combo ×%d" % combo, Rect2(line.position.x + half + 6.0, LINE_Y, half - 6.0, 26), 14, "LevelCombo", INK)
			return
		if level >= LEVELS:
			lbl(_info, str(Database.leash.texts.get("level_max", "Mestre do caminho!")), line, 15, "LevelHow", INK, HORIZONTAL_ALIGNMENT_CENTER)
			return
		n = level + 1
		var how := ShopV2.plain(_info, "LevelHow", Rect2(16, LINE_Y, 200, 26))
		how.set_meta("level", n)
		paws(how, Vector2(0, 3), 3, 19.0, "HowPaws", 1.0)
		lbl(how, "= nível %d" % n, Rect2(66, 0, 100, 26), 15, "Text", INK)
		var gift := gift_chips(_info, Vector2.ZERO, selected, n, "LevelGoal_" + selected)
		gift.position = Vector2(INNER - 16.0 - gift.size.x, LINE_Y)
		return
	var right := 16.0
	if n > level:
		var gift := gift_chips(_info, Vector2.ZERO, selected, n, "LevelGift")
		gift.position = Vector2(INNER - 16.0 - gift.size.x, LINE_Y)
		right += gift.size.x + 6.0
	lbl(_info, "Nível %d: %s" % [n, level_text(selected, n)], Rect2(16, LINE_Y, INNER - 16.0 - right, 26), 14, "LevelChange_%d" % n, INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)


## O que muda naquele nível, em poucas palavras.
static func level_text(route: String, n: int) -> String:
	var text := "o começo" if n == 1 else str(LevelUi.change_line(n))
	if LeashCourse.has_route(route):
		text = str(LeashCourse.level_cfg(n, LeashCourse.data(), route).get("text", text))
	text = text.trim_prefix("Novo: ").trim_suffix("!")
	return text.left(1).to_lower() + text.substr(1)


func _tap_level(n: int) -> void:
	if _moved or closing:
		return
	Haptics.tap()
	_said = ""
	level_shown = 0 if level_shown == n else n
	_refresh()


## Caminho em que o Tiro vai sozinho: o que ele pode trazer.
func _fill_alone() -> void:
	_paper()
	lbl(_info, "Aqui ele vai sozinho e pode trazer:", Rect2(16, 9, INNER - 32.0, 22), 14, "AloneText", INK, HORIZONTAL_ALIGNMENT_CENTER)
	_find_row(32.0)


func _find_row(y: float) -> void:
	var finds := WalksUi._finds(selected)
	var count := mini(finds.size(), 7)
	var x := (INNER - count * 42.0 + 2.0) / 2.0
	for i in count:
		var entry := finds[i]
		var cell := _plain("Find_" + str(entry.id), Rect2(x + i * 42.0, y, 40, 44), func() -> void:
			Events.toast_requested.emit(str(entry.name) if bool(entry.have) else "Ele ainda não achou"))
		_info.add_child(cell)
		var icon := entry.icon as Texture2D
		if bool(entry.have):
			var picture := SeedBox.pic(cell, icon, Rect2(4, 6, 32, 32), "Icon")
			picture.texture_filter = UiKit.filter_for(icon)
		else:
			SketchPic.new(cell, Rect2(4, 6, 32, 32), "Icon").dress(icon, 0.0)


## Caminho fechado: quanto falta, em barra; sem número para mostrar, os achados que esperam lá.
func _fill_locked(reason: String) -> void:
	_paper()
	var needs: Dictionary = GameState.walk_def(selected).get("requirements", {})
	if needs.has("courage_level") and GameState.courage_level() < int(needs.courage_level) or needs.has("courage") and GameState.courage() < int(needs.courage):
		var strip := ShopV2.plain(_info, "CourageStrip", Rect2(8, 11, INNER - 16.0, 66))
		var bar := CourageUi.bar(INNER - 28.0)
		bar.position = Vector2(6, 2)
		strip.add_child(bar)
		return
	var walks := int((needs.get("stats", {}) as Dictionary).get("walk", 0))
	if walks > 0 and GameState.progress.stat("walk") < walks:
		var have := GameState.progress.stat("walk")
		lbl(_info, "Passeios: %d de %d" % [have, walks], Rect2(16, 13, INNER - 32.0, 24), 16, "WalkCount", INK, HORIZONTAL_ALIGNMENT_CENTER)
		var bar := ShopV2.plain(_info, "WalkCountBar", Rect2(28, 45, INNER - 56.0, 18))
		bar.draw.connect(func() -> void:
			bar.draw_style_box(SeedBox._pill(TRACK_OFF, 9, Color("b98a55"), 2), Rect2(Vector2.ZERO, bar.size))
			bar.draw_style_box(SeedBox._pill(HONEY, 9, Color("b98a55"), 2), Rect2(0, 0, maxf(18.0, bar.size.x * have / walks), bar.size.y)))
		return
	lbl(_info, "O que espera ele lá:", Rect2(16, 9, INNER - 32.0, 22), 14, "AloneText", INK, HORIZONTAL_ALIGNMENT_CENTER)
	_find_row(32.0)
	_info.set_meta("reason", reason)


# --- Passeando e bagagem ---------------------------------------------------------------

func _fill_out() -> void:
	_paper()
	var ring := RingProgress.new()
	ring.name = "WalkSlot"
	ring.thickness = 6.0
	ring.color = HONEY
	ring.track = TRACK_OFF
	ring.size = Vector2(58, 58)
	ring.position = Vector2(58, 14)
	_info.add_child(ring)
	_ring = ring
	SeedBox.pic(_info, clock_icon(), Rect2(74, 30, 26, 26), "Clock")
	lbl(_info, "Ele volta em", Rect2(132, 14, 160, 22), 14, "WalkOut", SOFT)
	_time_label = lbl(_info, "", Rect2(132, 34, 160, 38), 26, "WalkTime", INK)
	_show_time()
	var armed := GameState.now() < WalksUi._armed_until()
	button(_acts, "CancelWalk", "Toque de novo" if armed else "Chamar de volta", Rect2(Vector2.ZERO, ACTIONS.size), _call_back, false)


func _show_time() -> void:
	if not is_instance_valid(_time_label):
		return
	var entry: Dictionary = GameState.walk_state.current
	if entry.is_empty():
		return
	var remaining := GameState.walk_remaining()
	_time_label.text = TimeText.short(remaining)
	_ring.progress = clampf(1.0 - remaining / maxf(1.0, float(entry.ready_at) - float(entry.started_at)), 0.0, 1.0)


func _call_back() -> void:
	if GameState.now() < WalksUi._armed_until():
		WalksUi._arm(0.0)
		GameState.cancel_walk()
		Events.toast_requested.emit("Tiro voltou para casa")
	else:
		WalksUi._arm(GameState.now() + 4.0)
		Events.toast_requested.emit("Sem prêmio se voltar agora. Toque de novo.")
	_refresh()


## O Tiro já voltou e algo não coube: fica seguro aqui até haver espaço.
func _fill_baggage() -> void:
	_paper()
	var left: Dictionary = GameState.walk_state.baggage_left()
	lbl(_info, "Ele voltou! Falta guardar:" if GameState.walk_baggage_error() == "" else "Sem espaço! Falta guardar:", Rect2(16, 11, INNER - 32.0, 22), 15, "BaggageTitle", INK, HORIZONTAL_ALIGNMENT_CENTER)
	var strip := ShopV2.plain(_info, "BaggageChips", Rect2(0, 43, INNER, 30))
	var x := 0.0
	for item_id: String in left:
		var one := chip(strip, Vector2(x, 0), Database.item_icon(item_id), "×%d" % int(left[item_id]), "neutral", "Baggage_" + item_id, 14, 30.0)
		x += one.size.x + 5.0
	var shrink := minf(1.0, (INNER - 32.0) / maxf(1.0, x - 5.0))
	strip.scale = Vector2.ONE * shrink
	strip.position.x = (INNER - (x - 5.0) * shrink) / 2.0
	var error := GameState.walk_baggage_error()
	var full := Rect2(Vector2.ZERO, ACTIONS.size)
	if error == "":
		button(_acts, "CollectWalk", "Guardar achados", full, func() -> void: GameState.claim_walk_baggage(), true)
		return
	var depot := GameState.walk_baggage_depot()
	if depot == "":
		button(_acts, "BaggageBlocked", error, full, func() -> void: Events.toast_requested.emit(error), false, error)
		return
	var data: Dictionary = Database.progression.storage[depot]
	button(_acts, "GoDepot", "Abrir " + GameState.storage_name(depot), full, func() -> void:
		Events.sheet_close_requested.emit()
		Events.world_requested.emit(str(data.get("world", "house")), str(data.get("place", ""))), true)


# --- Botões -----------------------------------------------------------------------------

## Passear junto (o verde) e Deixar ir sozinho; bloqueado diz o motivo e tocar explica.
func _fill_actions(reason: String) -> void:
	var id := selected
	var leash := has_leash(id)
	var help := func() -> void: TaskHelp.open("walk", id)
	if reason != "":
		button(_acts, ("Locked_LeashGo_" if leash else "Locked_Walk_") + id, reason, Rect2(Vector2.ZERO, ACTIONS.size), help, false, reason)
		return
	var required := GameState.leash_required(id)
	var error := GameState.walk_error(id)
	var junto_error := GameState.leash_walk_error(id) if leash else ""
	var slots: Array[String] = []
	if leash and (junto_error == "" or junto_error != error or required):
		slots.append("junto")
	if not required:
		slots.append("deixar")
	var first := INNER - 8.0 - 104.0 if slots.size() == 2 else INNER
	var x := 0.0
	for index in slots.size():
		var wide := first if index == 0 else INNER - 8.0 - first
		var rect := Rect2(x, 0, wide, ACTIONS.size.y)
		x += wide + 8.0
		if slots[index] == "junto":
			if junto_error != "":
				button(_acts, "Locked_LeashGo_" + id, junto_error, rect, help, false, junto_error)
				continue
			var go := button(_acts, "LeashGo_" + id, "Passear junto", rect, func() -> void:
				if not _moved:
					LeashWalk.start(id, WalksUi.chosen_buddy()), true)
			if GameState.leash_courage_ready():
				SeedBox.pic(go, CourageUi.ready_texture(), Rect2(wide - 22.0, -10, 28, 28), "CourageReady")
		elif error != "":
			var tired := float(GameState.dog.needs.energy) < int(GameState.walk_def(id).get("energy", 0))
			button(_acts, "Locked_StartWalk_" + id, error, rect, help, false, error, Database.need_icon("energy") if tired else null)
		else:
			var caption := "Deixar · " + TimeText.short(int(GameState.walk_def(id).seconds)) if leash else "Passear"
			var beside := slots.size() == 2  # ao lado do verde: relógio em cima e a palavra embaixo, como o Junto da cozinha
			button(_acts, "StartWalk_" + id, caption, rect, _let_go.bind(id), not leash, "", clock_icon() if beside else null, "Deixar" if beside else "")


func _let_go(id: String) -> void:
	if _moved or closing:
		return
	var failure := GameState.start_walk(id)
	if failure != "":
		Events.toast_requested.emit(failure)
	else:
		Events.sheet_close_requested.emit()


## A barra de baixo, com os mesmos botões redondos da cozinha e do Livro.
func _make_bar() -> void:
	var bar := _layer("WalksBar", Rect2(0, HEIGHT, WIDTH, BAR))
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar_art = SeedBox.pic(bar, HomeUi.tex("tabbar"), Rect2(), "Board")
	_bar_art.stretch_mode = TextureRect.STRETCH_SCALE
	_foot = ShopV2.plain(bar, "WalksHeader", Rect2(0, 0, WIDTH, BAR))
	_place_bar(WIDTH)


## A madeira da barra vai de ponta a ponta da tela; os botões ficam no meio.
func _place_bar(wide: float) -> void:
	_bar_art.position.x = (WIDTH - wide) / 2.0
	_bar_art.size = Vector2(wide, 112)


## Treinar e Diário só quando existem; Sair sempre.
func _fill_foot() -> void:
	const PICS := "res://assets/sprites/ui/missions/"
	var list: Array[Array] = []
	if _diary != null:
		list.append(["DiaryBack", "Passeios", PICS + "leash.png", close_diary])
		if WalkDiaryPage.legend_open():
			list.append(["DiaryLegend", "Lendário", PICS + "trophy.png", func() -> void: turn_diary(WalkDiaryBook.LEGEND)])
	elif GameState.leash_training_done():
		list.append(["TrainingGo", "Treinar", PICS + "leash.png", func() -> void: LeashWalk.start_training()])
	if _diary == null and GameState.progress.feature_unlocked("walk_diary"):
		list.append(["WalkDiaryButton", "Diário", PICS + "photo.png", open_diary])
	list.append(["CloseBox", "Sair", KitchenPanel.KDIR + "tab_out.png", close])
	const STEP := 104.0
	for i in list.size():
		var x := WIDTH / 2.0 + (i - (list.size() - 1) / 2.0) * STEP - KitchenPanel.TAB_W / 2.0
		var one := _plain(str(list[i][0]), Rect2(x, 3, KitchenPanel.TAB_W, 74), list[i][3])
		_foot.add_child(one)
		(KitchenPanel.tab_face(one, {"id": "walk", "text": list[i][1], "icon": list[i][2]}).on as Control).visible = false
		if str(list[i][0]) == "WalkDiaryButton" and WalkDiaryBook.any_new():
			Marks.pin_novelty(one, Vector2(KitchenPanel.TAB_W - 14.0, 12), 24.0)


# --- O diário ------------------------------------------------------------------------------

## O livro toma o lugar do palco; os nove cartões continuam ali e viram o índice dele.
func open_diary(at_once: bool = false) -> void:
	if _diary != null or closing:
		return
	_diary = WalkDiaryBook.new()
	_diary.build(DIARY_H)
	_diary.scale = Vector2.ONE * DIARY_K
	_diary.beside = _beside
	_diary.acted.connect(_on_diary_act)
	_diary.settled.connect(func(view: Dictionary, _finger: bool) -> void: _on_page(str(view.id)))
	_box.add_child(_diary)
	_box.move_child(_diary, (_cards[routes()[0]] as Node).get_index())  # a fitinha do livro passa por trás dos cartões
	if not GameState.progress.seen.has(WalkDiaryBook.OPENED):
		# Quem já passeava: a cor entra folha por folha, sem encher os cartões de flores.
		var all: Array[String] = routes()
		for id in all:
			_first_fresh[id] = WalkDiaryBook.fresh_finds(id)
		WalkDiaryBook.mark_finds(all)
	_diary_id = selected
	_menu_visible(false)
	at_once = at_once or Motion.reduced or not is_inside_tree()
	_diary.show_now(_diary_view(selected))
	if at_once:
		_pose_diary(1.0)
		_diary.page.enter.call_deferred(_diary.anim)
	else:
		_pose_diary(0.0)
		_diary.modulate.a = 0.0
		_diary.anim.run("fade", 130, func(p: float) -> void: _diary.modulate.a = p)
		_diary.anim.run("open", 560, _pose_diary, HomeAnim.EASE_IN_OUT, 170, func() -> void: _diary.page.enter(_diary.anim))
	WalkDiaryBook.mark_finds([_diary_id] as Array[String])
	_refresh()


## Volta ao menu, no passeio da folha que estava aberta.
func close_diary() -> void:
	if _diary == null or closing:
		return
	_drop_tip()
	_diary.queue_free()
	_diary = null
	NotebookBook.dragging = false
	_first_fresh.clear()
	_menu_visible(true)
	level_shown = 0
	_said = ""
	_refresh()
	if is_inside_tree() and not Motion.reduced:
		for layer: Control in [_stage, _over, _info, _acts]:
			Motion.fade_in(layer)


func diary_open() -> bool:
	return _diary != null


func _menu_visible(on: bool) -> void:
	for layer: Control in [_stage, _over, _info, _acts]:
		layer.visible = on
	_stage.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var old := _box.get_node_or_null("BoxTitle")
	if old != null:
		_box.remove_child(old)
		old.queue_free()
	PlayBox.title(_box, TITLE if on else DIARY_TITLE, WIDTH / 2.0 - (12.0 if on else 0.0))


## 0 = livro fechado no meio da caixa, 1 = aberto.
func _pose_diary(p: float) -> void:
	_diary.set_open(p)
	_diary.position = Vector2((WIDTH - NotebookBook.WIDE * DIARY_K) / 2.0 - (1.0 - p) * NotebookBook.SPINE / 2.0 * DIARY_K, DIARY_Y)


func _diary_view(id: String, arriving: bool = true) -> Dictionary:
	var view := WalkDiaryBook.view_of(id)
	view.arriving = arriving
	if _first_fresh.has(id):
		view.fresh = _first_fresh[id]
	return view


static func diary_order() -> Array[String]:
	var list := routes()
	if WalkDiaryPage.legend_open():
		list.append(WalkDiaryBook.LEGEND)
	return list


func _beside(dir: int) -> Dictionary:
	_drop_tip()
	var order := diary_order()
	var at := order.find(str(_diary.page.view.id)) + dir
	return _diary_view(order[at]) if at >= 0 and at < order.size() else {}


func turn_diary(id: String) -> void:
	if _diary == null or closing or id == _diary_id:
		return
	var order := diary_order()
	_diary.turn_to(_diary_view(id), 1 if order.find(id) > order.find(_diary_id) else -1)
	_look_at(id)


func _look_at(id: String) -> void:
	_drop_tip()
	_diary_id = id
	if _cards.has(id):
		selected = id
	for route: String in _cards:
		_dress_card(route)


## A folha assentou: o que era novidade nela já foi visto.
func _on_page(id: String) -> void:
	if closing:
		return
	_first_fresh.erase(id)
	_look_at(id)
	WalkDiaryBook.mark_finds([id] as Array[String])


## Só refaz a folha se algo dela mudou (o jogo avisa mudanças o tempo todo).
func _refresh_diary() -> void:
	_fill_foot_again()
	for id: String in _cards:
		_dress_card(id)
	if _diary.turning() or _diary.page == null:
		return
	var view := _diary_view(_diary_id, false)
	if str(view.seal) != str(_diary.page.view.seal):
		_diary.show_now(view)


func _fill_foot_again() -> void:
	for child in _foot.get_children():
		_foot.remove_child(child)
		child.queue_free()
	_fill_foot()


func _drop_tip() -> void:
	var tip := _box.get_node_or_null("FindTip")
	if tip != null:
		_box.remove_child(tip)
		tip.queue_free()


## Tocou num achado: o nome sobe por cima dele e some sozinho.
func _on_diary_act(kind: String, value: Variant) -> void:
	if kind != "say":
		return
	_drop_tip()
	var from := _diary.find_child(str(value.node), true, false) as Control
	if from == null:
		return
	Haptics.tap()
	NotebookKit.squash(from.get_node("Icon") as Control, 1.14)
	var text := str(value.text)
	var wide := minf(WIDTH - 40.0, ceilf((load(HomeUi.FONT) as Font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 28.0)
	var tip := Panel.new()
	tip.name = "FindTip"
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_theme_stylebox_override("panel", SeedBox._pill(Color("6e3b1a"), 15, SeedBox.CREAM, 2))
	tip.size = Vector2(wide, 31)
	var spot := _box.get_global_transform().affine_inverse() * from.get_global_transform() * Vector2(from.size.x / 2.0, 0)
	tip.position = Vector2(clampf(spot.x - wide / 2.0, SIDE, WIDTH - SIDE - wide), maxf(24.0, spot.y - 25.0))
	_box.add_child(tip)
	HomeUi.text(tip, text, Rect2(0, 0, wide, 30), 15, SeedBox.CREAM)
	if not is_inside_tree():
		return
	var life := tip.create_tween()
	life.tween_interval(1.5)
	life.tween_property(tip, "modulate:a", 0.0, 0.2)
	life.tween_callback(tip.queue_free)


## Nome por cima da cena: claro na colorida, tinta escura no papel do caminho a lápis.
static func _ink(title: Label, pencil: bool) -> void:
	title.add_theme_color_override("font_color", Color("6b4a30") if pencil else Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color("fff6e0") if pencil else Color("5c3216"))


# --- Os nove cartões ----------------------------------------------------------------------

func _add_card(id: String, index: int) -> void:
	var at := Vector2(SIDE + (index % 3) * (CARD.x + CARD_GAP.x), GRID_Y + floorf(index / 3.0) * (CARD.y + CARD_GAP.y))
	var card := _plain("WalkCard_" + id, Rect2(at, CARD), _tap_card.bind(id))
	card.pivot_offset = CARD / 2.0
	_box.add_child(card)
	_cards[id] = card
	var back := Panel.new()
	back.name = "Edge"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.size = CARD
	card.add_child(back)
	var scene := ColorRect.new()
	scene.name = "Scene"
	scene.color = Color(1, 1, 1, 1)
	scene.visible = false
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.position = Vector2(3, 3)
	scene.size = CARD - Vector2(6, 6)
	var view := WalkStage.Backdrop.new(scene.size, CARD_ROUND - 4.0)
	scene.material = view.paint
	_scenes[id] = view
	card.add_child(scene)
	var dog := SeedBox.pic(card, null, Rect2(CARD.x / 2.0 - 21.0, 9, 42, 34), "Dog")
	dog.visible = false
	var title := HomeUi.text(card, str(GameState.walk_def(id).get("short", GameState.walk_def(id).get("name", ""))), Rect2(2, CARD.y - 26.0, CARD.x - 4.0, 22), 15, Color.WHITE, Color("5c3216"), 6, "WalkName")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var marks := Control.new()
	marks.name = "Marks"
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(marks)


## Contorno do escolhido, lápis do fechado e a marca do canto (medalha, cadeado, passeando ou novo).
func _dress_card(id: String) -> void:
	var card := _cards[id] as Button
	var reason := lock_reason(id)
	var walked := GameState.progress.stat("walk:" + id) + GameState.progress.stat("leash_walk:" + id) > 0
	var out := GameState.walk_state.active() and str(GameState.walk_state.current.get("id", "")) == id
	var on := id == (selected if _diary == null else _diary_id)
	var found := Vector2i.ZERO if _diary == null else WalkDiaryPage.count(id)
	var fresh := _diary != null and not WalkDiaryBook.fresh_finds(id).is_empty()
	var seal := "%s|%s|%s|%s|%d|%s|%s" % [reason, walked, out, on, GameState.leash_level(id), found, fresh]
	if str(card.get_meta("seal", "")) == seal:
		return
	var was_on := bool(card.get_meta("selected", false))
	card.set_meta("seal", seal)
	card.set_meta("selected", on)
	card.set_meta("reason", reason)
	(card.get_node("Edge") as Panel).add_theme_stylebox_override("panel", SeedBox._pill(Color("fff3d6"), CARD_ROUND, Color("ffc93f") if on else Color("8a5a30"), 4 if on else 2))
	(_scenes[id] as WalkStage.Backdrop).paint.set_shader_parameter("pencil", 1.0 if reason != "" else 0.0)
	out = out and _diary == null
	(card.get_node("Dog") as Control).visible = reason == "" and not out
	_ink(card.get_node("WalkName") as Label, reason != "")
	var marks := card.get_node("Marks")
	for child in marks.get_children():
		marks.remove_child(child)
		child.queue_free()
	if out:
		var ring := RingProgress.new()
		ring.name = "OutNow"
		ring.thickness = 4.0
		ring.color = HONEY
		ring.track = SeedBox.CREAM
		ring.custom_minimum_size = Vector2(28, 28)
		ring.size = Vector2(28, 28)
		ring.position = Vector2(CARD.x - 33.0, 5)
		ring.progress = 0.7
		marks.add_child(ring)
		SeedBox.pic(marks, clock_icon(), Rect2(CARD.x - 27.0, 11, 16, 16), "Clock")
	elif reason != "":
		Padlock.put(marks, Vector2(CARD.x / 2.0, 20), 24.0).alive = on
	elif _diary != null:
		_count_mark(marks, found)
		if fresh:
			Marks.pin_novelty(marks, Vector2(12, 12), 24.0)
	else:
		if has_leash(id):
			var medal: Control = LevelUi.medal(GameState.leash_level(id), 28.0, "CardLevel")
			medal.position = Vector2(CARD.x - 35.0, 5)
			marks.add_child(medal)
		if not walked:
			Marks.pin_novelty(marks, Vector2(12, 12), 24.0)
	if on and not was_on and is_inside_tree() and not Motion.reduced:
		Motion.bounce(card)


## Quantos achados daquele passeio já vieram; dourado quando vieram todos.
func _count_mark(marks: Node, found: Vector2i) -> void:
	var full := found.x >= found.y
	var pill := Panel.new()
	pill.name = "FoundCount"
	pill.set_meta("found", found)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", SeedBox._pill(HONEY if full else SeedBox.CREAM, 10, Color("8a5a30"), 1))
	pill.size = Vector2(34, 21)
	pill.position = Vector2(CARD.x - 41.0, 6)
	marks.add_child(pill)
	HomeUi.text(pill, "%d/%d" % [found.x, found.y], Rect2(0, 0, 34, 20), 14, INK)


func _tap_card(id: String) -> void:
	if _moved or closing:
		return
	Haptics.tap()
	if _diary != null:
		if _diary.is_inside_tree() and not _diary.anim.busy("open"):
			turn_diary(id)
		return
	if lock_reason(id) != "":
		Padlock.swing_inside(_cards[id])
	choose(id)


func _load_next() -> void:
	var id: String = _pending.pop_front()
	(_scenes[id] as WalkStage.Backdrop).show(id, "card")
	((_cards[id] as Button).get_node("Scene") as Control).visible = true
	_run_card(id, 0.0)


## Nos cartões abertos o lugar passa e o Tiro corre; cada um começa a passada num ponto.
func _run_card(id: String, distance: float) -> void:
	var card := _cards[id] as Button
	if bool(card.get_meta("reason", "") != ""):
		return
	(_scenes[id] as WalkStage.Backdrop).advance(distance)
	var dog := card.get_node("Dog") as TextureRect
	if dog.visible:
		dog.texture = WalkStage.dog_frame(_ran + _cards.keys().find(id) * 11.0, CARD_STRIDE)


# --- Peças ----------------------------------------------------------------------------------

## Botão sem desenho próprio, que encolhe um pouco no toque.
func _plain(node_name: String, rect: Rect2, action: Callable) -> Button:
	var result := Button.new()
	result.name = node_name
	result.focus_mode = Control.FOCUS_NONE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		result.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	result.position = rect.position
	result.size = rect.size
	result.pivot_offset = rect.size / 2.0
	result.button_down.connect(func() -> void: result.scale = Vector2.ONE * 0.95)
	result.button_up.connect(func() -> void: result.scale = Vector2.ONE)
	result.pressed.connect(func() -> void:
		if not _moved and not closing:
			action.call())
	return result


static func clock_icon() -> Texture2D:
	return load(HomeUi.DIR + "station_clock.png") as Texture2D


static func lbl(parent: Node, value: String, rect: Rect2, px: int, node_name: String, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, lines: int = 1, min_px: int = 12) -> Label:
	return ShopV2.label(parent, value, rect, px, node_name, color, align, lines, min_px)


## Pílula com ícone e texto curto.
static func chip(parent: Node, pos: Vector2, icon: Texture2D, text: String, tone: String = "neutral", node_name: String = "Chip", px: int = 13, h: float = 25.0) -> Control:
	var wide := CookPanel.text_width(text, px) + 1.0
	var pic := h * 0.68 if icon != null else 0.0
	var holder := ShopV2.plain(parent, node_name, Rect2(pos, Vector2(ceilf(16.0 + pic + (4.0 if icon != null else 0.0) + wide), h)))
	var back := Panel.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffd76a") if tone == "gold" else Color("fff3d6"), int(h / 2.0), Color("c98a2c") if tone == "gold" else Color("c9a06c"), 2))
	back.size = holder.size
	holder.add_child(back)
	if icon != null:
		var picture := SeedBox.pic(holder, icon, Rect2(7, (h - pic) / 2.0, pic, pic), "Icon")
		picture.texture_filter = UiKit.filter_for(icon)
	lbl(holder, text, Rect2(8.0 + pic + (4.0 if icon != null else 0.0), 0, wide + 2.0, h), px, "Text", INK)
	return holder


## Três patinhas (`lit` acesas) lado a lado; meta `paws`.
static func paws(parent: Node, pos: Vector2, lit: int, px: float, node_name: String, gap: float) -> Control:
	var row := ShopV2.plain(parent, node_name, Rect2(pos, Vector2(3.0 * px + 2.0 * gap, px)))
	row.set_meta("paws", lit)
	for i in 3:
		SeedBox.pic(row, CourageUi.paw_texture(i < lit), Rect2(i * (px + gap), 0, px, px), "Paw_%d" % i)
	return row


## Presente do nível `n`: moedas e, em alguns, um achado.
static func gift_chips(parent: Node, pos: Vector2, route: String, n: int, node_name: String) -> Control:
	var gift := GameState.leash_level_gift(route, n)
	var holder := ShopV2.plain(parent, node_name, Rect2(pos, Vector2(10, 25)))
	var piece := chip(holder, Vector2.ZERO, StepCardUi.tex("coin"), "+%d" % int(gift.coins), "gold", "Coins")
	var x := piece.size.x
	for item_id: String in gift.get("items", {}):
		x += 4.0 + chip(holder, Vector2(x + 4.0, 0), Database.item_icon(item_id), "×%d" % int(gift["items"][item_id]), "neutral", "GiftItem_" + item_id).size.x
	holder.size.x = x
	return holder


## Botão grande, igual aos da cozinha: verde (o único da tela), laranja ou apagado com o motivo. Com `short`, o ícone fica
## em cima e a palavra curta embaixo (o botão menor, ao lado do verde).
func button(parent: Node, node_name: String, caption: String, rect: Rect2, action: Callable, primary: bool, reason: String = "", icon: Texture2D = null, short: String = "") -> Button:
	var result := _plain(node_name, rect, action)
	parent.add_child(result)
	var kind := "off" if reason != "" else ("claim" if primary else "go")
	var plate := KitchenRecipe.Plate.new()
	result.add_child(plate)
	plate.dress(KitchenFx.art(HomeUi.DIR + {"claim": "mission_claim", "go": "mission_go", "off": "step_go_locked"}[kind] + ".png"), rect.size)
	var edge: Color = {"claim": Color("2f6a08"), "go": Color("8a3c02"), "off": Color("6b5f50")}[kind]
	if primary and reason == "":
		result.set_meta("wood_primary", true)
	if short != "":
		SeedBox.pic(result, icon, Rect2(rect.size.x / 2.0 - 10.0, 4, 20, 20), "Icon")
		HomeUi.text(result, short, Rect2(0, 23, rect.size.x, 19), 15, Color.WHITE, edge, 5, "Text")
	else:
		var left := 8.0
		if reason != "":
			result.set_meta("reason", reason)
			if icon != null:
				SeedBox.pic(result, icon, Rect2(12, rect.size.y / 2.0 - 14.0, 24, 24), "Icon").texture_filter = UiKit.filter_for(icon)
			else:
				Padlock.put(result, Vector2(24, rect.size.y / 2.0 - 2.0), 24.0)
			left = 38.0
		var label := HomeUi.text(result, caption, Rect2(left, 0, rect.size.x - left - 8.0, rect.size.y - 5.0), 19, Color.WHITE, edge, 5, "Text")
		label.theme = HomeUi.theme(int(HomeText.fit(label, caption, label.size.x, [19, 18, 17, 16, 15, 14, 13, 12] as Array[int], 1).px), Color.WHITE, edge, 5)
	result.text = caption  # só para quem lê o botão: quem aparece é o rótulo de cima
	result.clip_text = true
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color", "font_outline_color"]:
		result.add_theme_color_override(key, NONE)
	result.add_theme_constant_override("outline_size", 0)
	return result


# --- Abrir, puxar e fechar ------------------------------------------------------------------

func _slide_to(y: float, seconds: float, bounce: bool) -> Tween:
	if is_instance_valid(_slide):
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(_box, "position:y", y, seconds).set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT if bounce else Tween.EASE_IN)
	return _slide


func _process(delta: float) -> void:
	_age += delta
	if closing:
		return
	if not _pending.is_empty():
		_load_next()
	if _room != null and (not is_instance_valid(_room) or not _room.is_visible_in_tree()):
		close(true)
		return
	if not Motion.reduced:
		var distance := minf(delta, 0.05) * CARD_SPEED
		_ran += distance
		for id: String in _cards:
			if id not in _pending:
				_run_card(id, distance)
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		_show_time()
	if _dirty:
		if _diary == null and GameState.walk_ready() != (_info.find_child("BaggageTitle", false, false) != null):
			selected = _first_choice()
		_refresh()


func close(immediate: bool = false) -> void:
	if closing or _host == null:
		return
	immediate = immediate or Motion.reduced or not is_inside_tree()
	_leave(immediate)
	if immediate:
		queue_free()
		return
	for node: Node in _box.find_children("*", "Button", true, false):
		(node as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slide_to(_host.size.y + 24.0, 0.2, false).tween_callback(queue_free)


## Devolve a tela como estava: faixa, abas, câmera e balões.
func _leave(immediate: bool) -> void:
	closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "WalkBoxClosing"
	_box.name = "WalksBoardClosing"
	for connection: Array in [[Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, close], [Events.world_requested, _on_world], [Events.state_changed, _on_state]]:
		if (connection[0] as Signal).is_connected(connection[1]):
			(connection[0] as Signal).disconnect(connection[1])
	if is_instance_valid(_host) and _host.resized.is_connected(_on_resized):
		_host.resized.disconnect(_on_resized)
	if is_instance_valid(_main):
		_main.call("set_row2_blocker", KEY, false)
		_main.call("set_tabs_down", false, immediate)
	_look(false)


func _exit_tree() -> void:
	closing = true
	if _current == self:
		_current = null
	WalkStage.release()


func _on_sheet(_title: String, _node: Control) -> void:
	close(true)


func _on_world(_world: String, _place_id: String) -> void:
	close(true)


func _on_resized() -> void:
	size = _host.size
	if not closing:
		_place()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_step_back()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _host != null and key != null and key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_step_back()


## Voltar: do diário para os passeios, dos passeios para o mapa.
func _step_back() -> void:
	if _diary != null:
		close_diary()
	else:
		close()


## Tocar fora da caixa fecha.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _host != null and click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not click.pressed and _age > 0.25 and not _moved:
			close()


## Puxar a caixa para baixo acompanha o dedo; passou de `PULL`, fecha.
func _input(event: InputEvent) -> void:
	if closing or _host == null:
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_moved = false
			_press = click.position if _box.get_global_rect().grow_individual(0, 20, 0, 0).has_point(click.position) else Vector2.INF
			return
		if _press != Vector2.INF and _pull > 0.0:
			if _pull > PULL:
				close()
			else:
				_slide_to(_rest_y, 0.2, true)
		_press = Vector2.INF
		_pull = 0.0
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _press == Vector2.INF:
		return
	if motion.position.distance_to(_press) > SLOP and not _moved:
		_moved = true
		var way := motion.position - _press
		if _diary != null and absf(way.x) > absf(way.y):
			_press = Vector2.INF  # o dedo está virando a folha, não puxando a caixa
			return
	if _moved:
		_pull = maxf(0.0, motion.position.y - _press.y - SLOP)
		if is_instance_valid(_slide):
			_slide.kill()
		_box.position.y = _rest_y + _pull
