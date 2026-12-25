class_name BuyBalloon
extends Control
## Comprar sem janela. A câmera chega perto, a coisa à venda aparece flutuando no lugar dela (`BuyGhost`) e o balão das
## Missões sobe embaixo: nome, uma frase, o que se ganha, o que custa e UM botão. Comprou: as moedas saem do contador, a
## tábua e a pedra saem do balão, tudo entra na coisa e ela cai de verdade, com poeira. Nada escurece e nada tapa o lugar.
##
## Três jeitos, escolhidos sozinhos em `open`:
## - "world": a construção está nesta sala. Várias à venda: as setas (ou arrastar o balão) passam de uma para a outra;
## - "ui": aberto por um espaço trancado dentro de um painel (`from`): o balão aponta para ele e o painel continua ali;
## - "stage": sem o lugar à vista (Mochila, outro mundo): o desenho grande fica em cima do balão.
## Só mostra: preço, requisito e cobrança são do `GameState`; os textos, do `BuyInfo`.

const Z := 7
const GAP := 10.0          # do balão até as abas
const TAIL_ROOM := 34.0    # do pé da coisa até o balão (rabinho, nome e plaquinha)
const SIDE := 26.0
const COIN_STEP := 46.0
const STAY := 820.0        # quanto se admira a coisa nova antes de a câmera voltar
const TAP_SLOP := 12.0
const TURN := 44.0
const LOCK := preload("res://assets/sprites/ui/home/farm_lock.png")
const DONE := preload("res://assets/sprites/ui/home/step_done.png")

static var _now: BuyBalloon

var offer := ""            # a construção da vez
var info: Dictionary = {}
var mode := "stage"
var closing := false
var paid := false
var balloon := MissionBalloon.new()
var _anim := HomeAnim.new()
var _main: Control
var _room: RoomView
var _ghost: BuyGhost
var _from: Control
var _spots: Array[String] = []
var _pick := 0             # o que falta escolhido (selo)
var _stage := Control.new()
var _piece := TextureRect.new()
var _soft := TextureRect.new()
var _go: Button
var _bar: CanvasItem
var _press := Vector2.INF
var _drag := 0.0
var _flying := 0
var _queued := false


## Abre (ou troca) a compra. `from` = o espaço tocado dentro de um painel. Null sem a casca do jogo (teste isolado).
static func open(id: String, from: Control = null) -> BuyBalloon:
	var main := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main") as Control
	if main == null or not Database.progression.upgrades.has(id):
		return null
	if current() != null and _now.mode == "world" and not _now.paid and from == null and _now._can_turn(id):
		_now.turn_to(id)
		return _now
	if is_instance_valid(_now):
		_now._vanish()
	var view := BuyBalloon.new()
	view._main = main
	view._from = from
	if from == null:
		Events.sheet_close_requested.emit()  # a folha de onde veio sai: a compra acontece no lugar
	_now = view
	main.add_child(view)
	view._begin(id)
	return view


static func current() -> BuyBalloon:
	return _now if is_instance_valid(_now) and not _now.closing else null


static func close_current(immediate: bool = false) -> void:
	if is_instance_valid(_now):
		if immediate:
			_now._vanish()
		else:
			_now.close()


func _init() -> void:
	name = "BuyBalloon"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = Z
	z_as_relative = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_anim)
	_stage.name = "BuyStage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.visible = false
	add_child(_stage)
	for picture: TextureRect in [_soft, _piece]:
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(picture)
	_piece.name = "BuyPiece"
	_piece.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(balloon)
	_go = balloon.find_child("BalloonGo", true, false) as Button
	balloon.action.connect(_on_action)
	balloon.turned.connect(_turn)
	balloon.slot_tapped.connect(_on_slot)
	balloon.prize_tapped.connect(_on_gain)
	balloon.gui_input.connect(_on_balloon_input)


func _ready() -> void:
	Events.state_changed.connect(_on_state)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(_on_world)
	Events.screen_requested.connect(_on_screen)


func _exit_tree() -> void:
	_release()
	if _now == self:
		_now = null


## O HUD, a faixa e as abas continuam valendo o toque; o resto da tela é do balão (tocar fora fecha).
func _has_point(point: Vector2) -> bool:
	return not closing and not paid and point.y > _top() - 8.0 and point.y < _tabs_top()


# --- Onde fica ------------------------------------------------------------------------------------------

func _view() -> Vector2:
	return get_viewport_rect().size


func _tabs_top() -> float:
	var art := _main.find_child("TabBarArt", true, false) as Control
	return art.global_position.y if art != null and art.is_visible_in_tree() else _view().y - 12.0


## Fim da faixa do alto com a plaquinha (ou do HUD, sem ela).
func _top() -> float:
	var hud := _main.get_node_or_null("TopBar") as Hud
	if hud == null or not hud.visible:
		return 12.0
	var strip := hud.next_step as Control
	return strip.get_global_rect().end.y + 14.0 if strip != null and strip.is_visible_in_tree() else 78.0


func _balloon_at() -> Vector2:
	var x := roundf((_view().x - MissionBalloon.SIZE.x) / 2.0)
	var low := _tabs_top() - GAP - MissionBalloon.SIZE.y
	if mode == "ui" and is_instance_valid(_from):
		var under := _from.get_global_rect().end.y + 30.0
		return Vector2(x, minf(under, low))
	return Vector2(x, low)


## O espaço livre entre a faixa e o balão, onde a coisa aparece.
func _show_area() -> Rect2:
	var top := _top() + 10.0
	var bottom := _balloon_at().y - TAIL_ROOM
	return Rect2(SIDE, top, _view().x - SIDE * 2.0, maxf(60.0, bottom - top))


# --- Abrir ----------------------------------------------------------------------------------------------

func _begin(id: String) -> void:
	_room = _visible_room()
	mode = "ui" if is_instance_valid(_from) and _from.is_visible_in_tree() else "stage"
	var target := _room.buy_sprite(BuyInfo.base_of(id)) if _room != null else null
	if mode == "stage" and target != null and (target.visible or target.has_meta("hidden_by")):
		mode = "world"
	Haptics.tap()
	if mode == "world":
		_room.close_tray()
		_room.clear_pointer()
		_room.set_process_input(false)
		_room.hush_balloons(true)
		_bar = _main.find_child("WorldBar", true, false) as CanvasItem
		_fade_bar(false)
		_spots = _room.buy_spots()
	_set_offer(id)
	balloon.position = _balloon_at()
	balloon.set_content(_content(), "enter:%d" % (170 if mode == "world" else 60))
	_name_button()
	match mode:
		"world":
			_show_piece(120.0)
		"ui":
			_point_at_slot()
		_:
			_show_stage()


## A sala à vista, sem nada por cima.
func _visible_room() -> RoomView:
	if _main.get("_current_screen") != &"map":
		return null
	var worlds := _main.find_child("WorldsScreen", true, false) as Control
	if worlds == null or worlds.call("is_map_open") or worlds.call("is_traveling"):
		return null
	return (worlds.get("_views") as Dictionary).get(worlds.get("current_world")) as RoomView


func _fade_bar(on: bool) -> void:
	if not is_instance_valid(_bar):
		return
	var bar := _bar
	var from := bar.modulate.a
	_anim.run(&"bar", 170.0, func(p: float) -> void: bar.modulate.a = lerpf(from, 1.0 if on else 0.0, p), HomeAnim.EASE)


func _set_offer(id: String) -> void:
	offer = id
	info = BuyInfo.of(id)
	_pick = _first_missing()
	set_meta("purchase", id)


func _first_missing() -> int:
	for i in info.needs.size():
		if not info.needs[i].done:
			return i
	return 0


## A câmera chega e a coisa aparece no lugar dela.
func _show_piece(delay: float) -> void:
	var target := _room.buy_sprite(BuyInfo.base_of(offer))
	var already := GameState.has_upgrade(BuyInfo.base_of(offer))
	_room.frame_spot(BuyGhost.bounds_of(target), _show_area())
	_ghost = BuyGhost.make(_room, target, already, _room.buy_covers(offer))
	_ghost.arrive(delay)
	set_process(true)


## O balão aponta para o espaço tocado.
func _point_at_slot() -> void:
	balloon.aim(_from.get_global_rect().get_center().x - balloon.position.x)
	Motion.bounce(_from)
	set_process(false)


## Sem o lugar à vista: um degradê suave sobe do pé da tela e a coisa fica em cima do balão.
func _show_stage() -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	fade.colors = PackedColorArray([Color(1.0, 0.93, 0.78, 0.0), Color(1.0, 0.93, 0.78, 0.86), Color(1.0, 0.87, 0.66, 0.97)])
	var paper := GradientTexture2D.new()
	paper.gradient = fade
	paper.fill_to = Vector2(0.0, 1.0)
	paper.width = 4
	paper.height = 128
	_soft.texture = paper
	_soft.stretch_mode = TextureRect.STRETCH_SCALE
	var area := _show_area()
	var foot := balloon.position.y + 6.0
	var art := _stage_art()
	_piece.texture = art
	_piece.texture_filter = UiKit.filter_for(art)
	var high := minf(190.0, area.size.y * 0.8)
	_piece.size = Vector2(area.size.x, high)
	_piece.position = Vector2(area.position.x, foot - high)
	_piece.pivot_offset = Vector2(area.size.x / 2.0, high)
	_soft.position = Vector2(0.0, _piece.position.y - 70.0)
	_soft.size = Vector2(_view().x, _tabs_top() + 24.0 - _soft.position.y)
	_stage.visible = true
	_anim.run(&"soft", 220.0, func(p: float) -> void: _soft.modulate.a = p, HomeAnim.EASE)
	_anim.run(&"piece", 380.0, func(p: float) -> void:
		var at := [0.0, 0.55, 0.8, 1.0]
		_piece.scale = Vector2(float(HomeAnim.keys(at, [0.1, 1.1, 0.96, 1.0], p)), float(HomeAnim.keys(at, [0.1, 1.16, 0.94, 1.0], p))), HomeAnim.EASE_OUT, 110.0)


## O desenho da construção no mapa; sem ele, o ícone grande.
func _stage_art() -> Texture2D:
	var base := BuyInfo.base_of(offer)
	var world := str(Database.progression.upgrades[offer].get("world", ""))
	var room_id := str(Database.worlds.get(world, {}).get("room", ""))
	if room_id != "":
		for data: Dictionary in Database.room(room_id).get("objects", []):
			if str(data.get("upgrade", "")) == base and not data.has("animal_station"):
				return load(str(data.sprite)) as Texture2D
	return QuestArt.icon(str(Database.progression.upgrades[offer].get("icon", "")))


# --- O que o balão diz ------------------------------------------------------------------------------------

func _content() -> Dictionary:
	var result := {"key": offer, "name": info.name, "prizes": info.gains, "text": info.say, "btn": "", "btn_text": ""}
	if _spots.size() > 1 and offer in _spots:
		result.merge({"index": _spots.find(offer) + 1, "total": _spots.size()})
	var needs: Array = info.needs
	match str(info.state):
		"owned":
			result.merge({"text": "Já é seu!", "icon": DONE}, true)
		"locked":
			result.merge({"text": info.reason, "icon": LOCK, "btn": "go", "btn_text": "Ir"}, true)
		"ready":
			result.merge({"btn": "give", "btn_text": info.verb, "btn_cost": info.cost}, true)
			needs = needs.filter(func(need: Dictionary) -> bool: return need.kind != "coins")
		"missing":
			result.merge({"text": BuyInfo.missing_text(needs[_pick]) if not needs[_pick].done else _have_text(needs[_pick]), "btn": "go", "btn_text": "Ir"}, true)
	if info.state in ["ready", "missing"]:
		if needs.size() == 1:
			result.merge({"icon": needs[0].icon, "have": needs[0].have, "need": needs[0].need})
		elif needs.size() > 1:
			result["slots"] = needs
			result["now"] = _pick if info.state == "missing" else -1
	return result


func _have_text(need: Dictionary) -> String:
	return "Moedas: tudo certo!" if need.kind == "coins" else "%s: tudo certo!" % Database.item_name(str(need.id))


## O botão muda de nome com o que faz: `BuildUpgrade` compra (é ele que o guia procura) e `BuyWay` leva até o que falta.
func _name_button() -> void:
	_go.name = "BuildUpgrade" if info.state == "ready" else "BuyWay"


func _on_state() -> void:
	if closing or paid or _queued:
		return
	_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_queued = false
	if closing or paid or not is_inside_tree():
		return
	var before := _pick
	info = BuyInfo.of(offer)
	if info.state == "missing" and (before >= info.needs.size() or info.needs[before].done):
		_pick = _first_missing()
	balloon.set_content(_content())
	_name_button()


func _on_slot(index: int) -> void:
	if info.state != "missing" or index >= info.needs.size() or index == _pick:
		return
	_pick = index
	Haptics.tap()
	balloon.phrase(_content().text)


## Tocar na plaquinha diz o nome do que sai dali.
func _on_gain() -> void:
	var names: PackedStringArray = []
	for gain: Dictionary in info.gains:
		if str(gain.name) != "":
			names.append(str(gain.name))
	if not names.is_empty():
		balloon.phrase(", ".join(names))


# --- Uma compra, várias à venda ----------------------------------------------------------------------------

func _can_turn(id: String) -> bool:
	return id == offer or (_room != null and _room.is_visible_in_tree() and _room.buy_sprite(BuyInfo.base_of(id)) != null)


func _turn(direction: int) -> void:
	if _spots.size() < 2 or paid or closing:
		return
	turn_to(_spots[posmod(_spots.find(offer) + direction, _spots.size())], direction)


## A câmera desliza até a outra e o balão troca de assunto pelo lado.
func turn_to(id: String, direction: int = 0) -> void:
	if id == offer:
		if _ghost != null:
			_ghost.hop()
		return
	Haptics.tap()
	if direction == 0:
		direction = 1 if _spots.find(id) >= _spots.find(offer) else -1
	if is_instance_valid(_ghost):
		var old := _ghost
		old.leave(old.queue_free)
	_set_offer(id)
	balloon.set_content(_content(), "deal:%d" % direction)
	_name_button()
	_show_piece(140.0)


# --- Toques -----------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if event.pressed:
		_press = event.position
	elif _press.is_finite():
		var still := _press.distance_to(event.position) < TAP_SLOP
		_press = Vector2.INF
		if still and is_instance_valid(_ghost) and _screen_rect().has_point(event.position):
			_ghost.hop()
			Haptics.tap()
		else:
			close()


## Arrastar o balão para o lado traz a próxima.
func _on_balloon_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag = 0.0
		elif absf(_drag) > TURN:
			_turn(-1 if _drag > 0.0 else 1)
		balloon.accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag += event.relative.x


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not closing:
		get_viewport().set_input_as_handled()
		close()


func _on_action(kind: String) -> void:
	if closing or paid:
		return
	if kind == "give":
		_buy()
	else:
		var target := BuyInfo.way(offer, info.needs[_pick] if info.state == "missing" else {})
		close()
		Places.go.call_deferred(target)


## Outra folha abriu. (Outra compra chega aqui pela `Sheet`, que já trocou a daqui.)
func _on_sheet(_title: String, content: Control) -> void:
	if not is_instance_valid(content) or not content.has_meta("purchase"):
		close()


func _on_world(_world: String, _place: String) -> void:
	close()


func _on_screen(_screen: StringName) -> void:
	close()


# --- Comprar ----------------------------------------------------------------------------------------------

func _buy() -> void:
	# De onde cada coisa sai, antes de o balão mudar.
	var materials: Array[Dictionary] = info.needs.filter(func(need: Dictionary) -> bool: return need.kind == "item")
	var points := balloon.give_points(materials.size())
	if materials.size() > 1:
		for i in materials.size():
			points[i] = balloon.rect_of("Slot_%d" % i).get_center()
	var coin_from := _coin_source()
	paid = true  # a sala e o balão não acompanham a mudança de estado no meio da festa
	var error := GameState.buy_upgrade(offer)
	if error != "":
		paid = false
		Motion.shake(balloon)
		balloon.phrase(error)
		return
	Haptics.success()
	if mode == "world":
		_room.hush_balloons(true, true)  # os que a compra acabou de acender também esperam
	balloon.take_buttons_away()
	if not materials.is_empty():
		balloon.hide_pictures()
	_fold_balloon.call_deferred()
	if Motion.reduced:
		_landed()
		return
	var fx := MissionFx.of(self)
	var order := 0
	for i in materials.size():
		for unit in clampi(int(materials[i].need), 1, 4):
			_send(fx, materials[i].icon, points[i], 34.0, 30.0 + order * 70.0)
			order += 1
	var coins := 0 if int(info.cost) == 0 else clampi(roundi(int(info.cost) / 8.0), 5, 12)
	for i in coins:
		_send(fx, QuestArt.icon("coin"), coin_from, 26.0, i * COIN_STEP)
	if _flying == 0:
		_all_in.call_deferred()


## As moedas saem do contador; dentro da cozinha (HUD escondido), do botão.
func _coin_source() -> Vector2:
	var hud := _main.get_node_or_null("TopBar") as Hud
	return hud.coins_target() if hud != null and hud.visible else _go.get_global_rect().get_center()


func _send(fx: MissionFx, art: Texture2D, from: Vector2, px: float, delay: float) -> void:
	_flying += 1
	var spread := Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * 22.0
	fx.fly(art, from, _goal() + spread, px, 470.0, 34.0, _one_in, delay)


## Onde tudo entra: o meio da coisa (com a câmera já parada) ou o espaço tocado.
func _goal() -> Vector2:
	match mode:
		"world":
			return _screen_rect().get_center()
		"ui":
			return _from.get_global_rect().get_center() if is_instance_valid(_from) else balloon.position
	return _piece.get_global_rect().get_center()


func _one_in() -> void:
	_flying -= 1
	if closing:
		return
	if is_instance_valid(_ghost):
		_ghost.hit()
	elif mode == "stage":
		_nudge()
	if _flying == 0:
		_all_in()


func _nudge() -> void:
	_anim.run(&"piece", 150.0, func(p: float) -> void: _piece.scale = Vector2(1.0 + 0.06 * sin(p * PI), 1.0 - 0.06 * sin(p * PI)), HomeAnim.LINEAR)


func _all_in() -> void:
	if closing:
		return
	if is_instance_valid(_ghost):
		_ghost.drop(_landed)
	else:
		_landed()


## Ela bateu no chão: é sua.
func _landed() -> void:
	if closing or not is_inside_tree():
		return
	Haptics.big()
	var fx := MissionFx.of(self)
	var at := _goal()
	fx.sparks(at, 10, 92.0 if mode != "ui" else 44.0)
	fx.sparks(at, 6, 50.0 if mode != "ui" else 28.0)
	if mode == "stage":
		_anim.run(&"piece", 520.0, func(p: float) -> void:
			var keys := [0.0, 0.16, 0.4, 0.64, 1.0]
			_piece.scale = Vector2(float(HomeAnim.keys(keys, [1.0, 1.2, 0.93, 1.04, 1.0], p)), float(HomeAnim.keys(keys, [1.0, 0.78, 1.12, 0.97, 1.0], p))), HomeAnim.EASE_OUT)
	_anim.run(&"stay", STAY, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, close)


func _fold_balloon() -> void:
	_anim.run(&"fold", 150.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, balloon.leave)


# --- Fechar -----------------------------------------------------------------------------------------------

func close() -> void:
	if closing:
		return
	closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anim.stop(&"stay")
	balloon.leave()
	_fade_bar(true)
	if is_instance_valid(_room) and mode == "world":
		_room.set_process_input(true)
		_room.hush_balloons(false)
		if _room.is_visible_in_tree():
			_room.unframe_plots()
	if is_instance_valid(_ghost) and not _ghost.landed:
		_ghost.leave(_ghost.queue_free)
	elif is_instance_valid(_ghost):
		_ghost.queue_free()
	if _stage.visible:
		_anim.run(&"soft", 190.0, func(p: float) -> void: _stage.modulate.a = 1.0 - p, HomeAnim.EASE)
	_anim.run(&"bye", 230.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, _vanish)


## Sai já, sem animação (outra aba, outra compra).
func _vanish() -> void:
	closing = true
	_release()
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	if _now == self:
		_now = null
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


func _release() -> void:
	if is_instance_valid(_bar):
		_bar.modulate.a = 1.0
	if is_instance_valid(_room) and mode == "world":
		_room.set_process_input(true)
		if not closing or _room.is_inside_tree():
			_room.hush_balloons(false)


# --- Um quadro --------------------------------------------------------------------------------------------

func _screen_rect() -> Rect2:
	if not is_instance_valid(_room):
		return Rect2(balloon.position, Vector2.ZERO)
	var bounds := BuyGhost.bounds_of(_room.buy_sprite(BuyInfo.base_of(offer)))
	return Rect2(_room.world_to_screen(bounds.position), bounds.size * _room.zoom())


## O rabinho acompanha a coisa enquanto a câmera anda.
func _process(_delta: float) -> void:
	if mode != "world" or closing or not is_instance_valid(_room):
		return
	balloon.aim(_screen_rect().get_center().x - balloon.position.x)
