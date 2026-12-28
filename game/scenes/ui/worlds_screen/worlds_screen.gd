extends Control
## Aba Mapa: mundo atual (WorldView) e o mapa vivo dos cinco lugares por cima (MapView, `WorldSelector`).
##
## Os mundos vêm de data/worlds.json. Mundo com "room" vira uma sala (RoomView:
## casa, sítio); sem "room" vira uma tela com a imagem "banner" + cartões dos
## personagens e lugares. O mundo ocupa a tela toda (o HUD flutua por cima); a barra do mundo
## mostra o adesivo do lugar (abre o mapa), o botão "Lugares" e os rostos dos
## personagens dali (com selo quando há missão), para nunca ser preciso adivinhar onde tocar.

const ROOM_SCENE := preload("res://scenes/levels/room/room.tscn")
const TRANSITION_SCENE := preload("res://scenes/ui/world_transition/world_transition.tscn")
## Segundos com a seta à vista antes de abrir o painel do destino.
const POINT_DELAY := 0.8
## Barra do mundo: margem lateral e altura (na linha 2 do HUD, que começa em 76).
const BAR_MARGIN := 10.0
const BAR_TOP := Hud.ROW2_TOP
## Fora da aba há este tempo, os desenhos do mapa saem da memória.
const FORGET_MAP := 45.0
## Folga entre os efeitos da praça montados na tela do Tiro: um por vez, sem ninguém notar.
const EFFECT_GAP := 0.6
const WARM_WORLDS: Array[String] = ["farm", "park"]

var current_world := "house"
var _views: Dictionary = {}  # world_id -> Control (criado na primeira visita e mantido)
var _thumbs: Dictionary = {}  # world_id -> Texture2D (miniatura do cartão do mapa)
var _header_key := ""
var _header_stale := false
var _idle := 0.0
var _hinted: Dictionary = {}  # passos que já ganharam a seta da dica parada
var _transition: WorldTransition
var _visit: int = 0  # invalida setas/painéis de uma viagem substituída por outra
var _opening := -1  # a visita que está para abrir um lugar
var _heading := ""  # mundo que a pessoa acabou de escolher no mapa: o que falta dele chega sem folga
var _warming := false


func _ready() -> void:
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			GameState.note_world_visit(current_world)
			if _header_stale: _refresh_header()
			_warm_map()
		else:
			get_tree().create_timer(FORGET_MAP).timeout.connect(_forget_map))
	_build_world_bar()
	%MapButton.pressed.connect(show_map)
	%MapView.chosen.connect(enter)
	%MapView.heading.connect(func(world_id: String) -> void: _heading = world_id)
	%MapView.closed.connect(_resume_room_input)
	# Com o mapa cobrindo tudo, a sala atrás dele não precisa ser desenhada.
	%MapView.covering.connect(func(on: bool) -> void: %WorldHolder.visibility_layer = 0 if on else 1)
	# A pílula do mundo e os rostos não aparecem atrás do seletor.
	%MapView.visibility_changed.connect(func() -> void:
		var bar := find_child("WorldBar", true, false)
		if bar: bar.visible = not %MapView.visible)
	_transition = TRANSITION_SCENE.instantiate()
	add_child(_transition)
	Events.state_changed.connect(_refresh_header)
	Events.state_changed.connect(func() -> void:
		if is_map_open(): %MapView.refresh(current_world))
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_refresh_header)
	timer.timeout.connect(_refresh_button)
	timer.timeout.connect(func() -> void:
		if is_map_open(): %MapView.refresh(current_world))
	add_child(timer)
	enter(current_world)
	_warm_ahead()


## Quantos mundos o jogador já pode visitar. Com um só (Ato 1: só a Casa) não há o que escolher: sem pílula nem seletor.
func open_world_count() -> int:
	var total := 0
	for world_id: String in Database.worlds:
		if Places.world_error(world_id) == "":
			total += 1
	return total


func show_map() -> void:
	if is_traveling(): return
	if open_world_count() <= 1: return
	Events.sheet_close_requested.emit()
	_suspend_room_input()
	%MapView.open(current_world)


func close_map() -> void:
	%MapView.leave()


## Vai carregando os desenhos do mapa, um por vez, enquanto a pessoa olha a sala.
func _warm_map() -> void:
	while is_visible_in_tree() and open_world_count() > 1 and MapArt.warm_next():
		await get_tree().create_timer(0.05).timeout
	_warm_rooms()


## Os mundos cheios, na ordem em que se preparam: os desenhos chegam antes, um por vez e com folga entre eles. Com o mapa
## aberto, a sala inteira se monta atrás dele, e escolher o mundo só mostra o que já está pronto.
func _warm_rooms() -> void:
	if _warming: return
	_warming = true
	var warm := WorldWarm.new()
	add_child(warm)
	move_child(warm, 0)
	while is_visible_in_tree():
		var todo := WARM_WORLDS.filter(_is_pending)
		if _heading in todo: todo = [_heading]
		if todo.is_empty(): break
		if todo.any(warm.step):
			await _breath(0.1)
			continue
		await _breath(0.3)
		if is_map_open() and _is_pending(todo[0]) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_add_view(todo[0])
			_views[todo[0]].visible = false
			_views[todo[0]].set_process_input(false)
	warm.queue_free()
	_warming = false
	_heading = ""


## Mundo cheio que já dá para visitar e ainda não foi montado.
func _is_pending(world_id: String) -> bool:
	return not _views.has(world_id) and Places.world_error(world_id) == ""


func _breath(seconds: float) -> void:
	if _heading in WARM_WORLDS:
		await get_tree().process_frame
	else:
		await get_tree().create_timer(seconds).timeout


## Na tela do Tiro, assim que cada mundo cheio pode ser visitado: os efeitos dos dois e os desenhos do Sítio, que é para
## onde o "Ir" mais leva sem passar pelo mapa.
func _warm_ahead() -> void:
	var layer := CanvasLayer.new()  # não some junto com esta aba
	layer.layer = -10
	add_child(layer)
	var warm := WorldWarm.new()
	layer.add_child(warm)
	var todo: Array = WARM_WORLDS.duplicate()
	while not todo.is_empty():
		var open := todo.filter(func(id: String) -> bool: return Places.world_error(id) == "")
		await get_tree().create_timer(5.0 if open.is_empty() else EFFECT_GAP).timeout
		if open.is_empty(): continue
		var id: String = open[0]
		var more := warm.step(id) if id == "farm" and _is_pending(id) else warm.step_effects(id)
		if not more: todo.erase(id)
	await get_tree().process_frame
	await get_tree().process_frame
	layer.queue_free()


func _forget_map() -> void:
	if not is_visible_in_tree():
		%MapView.forget()
		WorldWarm.cool("park")


func _suspend_room_input() -> void:
	for view: Control in _views.values():
		view.set_process_input(false)
		if view is RoomView: view.call("_stop_camera")


func _resume_room_input() -> void:
	if is_traveling(): return
	for view: Control in _views.values():
		view.set_process_input(true)


## A viagem entre mundos (nuvens) está acontecendo: a linha 2 do HUD espera.
func is_traveling() -> bool:
	return _transition != null and (_transition.busy or %MapView.is_leaving())


## O "Ir" já mostrou onde fica e o lugar abre em um instante: nenhuma fala nova entra nesse meio-tempo.
func is_opening_place() -> bool:
	return _opening == _visit


func is_map_open() -> bool:
	return %MapView.is_open()


## Reserva espaço para o aviso abaixo da pílula e dos rostos, sem cobrir os botões do mapa.
func toast_top() -> float:
	# Com o seletor aberto os controles medidos ficam atrás dele.
	if not is_visible_in_tree() or not %WorldView.visible or is_map_open():
		return 0.0
	var bottom: float = maxf(%MapButton.get_global_rect().end.y, Hud.HEIGHT)
	if %NpcRow.visible:
		bottom = maxf(bottom, %NpcRow.get_global_rect().end.y)
	return bottom + 8.0


## Onde o mundo mora: é o que cresce quando o lugar se abre (`MissionDance.reveal`).
func world_holder() -> Control:
	return %WorldHolder


## Entra no mundo; `place` opcional abre um lugar ("stove"), personagem ("npc:bloblo")
## ou compra ("buy:oven") assim que chegar.
func enter(world_id: String, place: String = "") -> void:
	if not Database.worlds.has(world_id):
		return
	var reason := Places.world_error(world_id)
	if reason != "":
		Events.toast_requested.emit("Ainda não: " + reason)
		show_map()
		return
	_visit += 1
	var visit := _visit
	# Durante a nuvem, o pedido mais recente espera a troca atual e então segue.
	while is_traveling():
		await get_tree().process_frame
		if visit != _visit: return
	var animate := world_id != current_world and is_visible_in_tree() and not Motion.reduced
	if is_map_open() and is_visible_in_tree() and not Motion.reduced:
		# Do mapa, a sala nova já está pronta atrás dele e cresce de dentro do lugar escolhido.
		Events.sheet_close_requested.emit()
		_switch_world(world_id)
		_suspend_room_input()
		%MapView.current = world_id
		%MapView.leave()
		while %MapView.is_leaving():
			await get_tree().process_frame
		if visit != _visit: return
		await _point_destination(world_id, place, visit)
		return
	%MapView.dismiss()
	if animate:
		Events.sheet_close_requested.emit()
		_suspend_room_input()
		await _transition.travel(_switch_world.bind(world_id))
		_resume_room_input()
	else:
		_switch_world(world_id)
	if visit != _visit: return
	await _point_destination(world_id, place, visit)


func _switch_world(world_id: String) -> void:
	var perf := PerfRecorder.begin()
	var entering := current_world != world_id or not _views.has(world_id) or not is_visible_in_tree()
	current_world = world_id
	GameState.note_screen_opened(world_id)
	if is_visible_in_tree(): GameState.note_world_visit(world_id)
	var fresh_view := not _views.has(world_id)
	if fresh_view:
		_add_view(world_id)
		if is_traveling(): _views[world_id].set_process_input(false)
	for id: String in _views:
		_views[id].visible = id == world_id
	%WorldView.show()
	if entering: _views[world_id].present_labels()
	_header_key = ""
	_refresh_header()
	PerfRecorder.end("worlds.switch_world", perf)
	PerfRecorder.mark("switch_world", world_id)


func _add_view(world_id: String) -> void:
	_views[world_id] = _build_world(world_id)
	%WorldHolder.add_child(_views[world_id])
	WorldWarm.cool(world_id)


func _point_destination(world_id: String, place: String, visit: int) -> void:
	if place == "":
		return
	await get_tree().process_frame  # a sala nova recentraliza a câmera no próximo quadro
	if visit != _visit or not is_visible_in_tree(): return
	var room := _views[world_id] as RoomView
	if place == "find":
		if room: room.point_at("find")
		return
	# "look:<ação>": só a seta, sem abrir o painel (o jogador toca por conta própria).
	if place.begins_with("look:"):
		if room:
			room.point_at(Places.highlight_action(place.trim_prefix("look:")))
		return
	# "Ir": a seta mostra ONDE fica a coisa e o painel abre logo depois.
	if room and room.point_at(Places.highlight_action(place)):
		_opening = visit
		get_tree().create_timer(POINT_DELAY).timeout.connect(func() -> void:
			if _opening == visit: _opening = -1
			if visit == _visit and current_world == world_id and is_visible_in_tree() and not is_map_open():
				Places.run(world_id, place))
	else:
		Places.run.call_deferred(world_id, place)


func _build_world(world_id: String) -> Control:
	var world: Dictionary = Database.worlds[world_id]
	var view: Control
	if world.get("room", "") != "":
		var room: RoomView = ROOM_SCENE.instantiate()
		room.room_id = world.room
		room.world_id = world_id
		view = room
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var margin := MarginContainer.new()
		margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side: String in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 10)
		var box := UiKit.vbox(8)
		var banner := _thumbnail(world_id, 200)
		if banner:
			box.add_child(banner)
		box.add_child(UiKit.label(world.get("description", ""), &"SmallLabel"))
		box.add_child(Places.world_list(world_id))
		margin.add_child(box)
		scroll.add_child(margin)
		view = scroll
	view.name = "World_" + world_id
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return view


func _open_places() -> void:
	Events.sheet_requested.emit("Lugares", Places.world_list(current_world))


## Barra flutuante do mundo, abaixo do HUD: pílula do mundo + lista de lugares (esquerda) e os
## rostos dos personagens dali (direita, em coluna). O contêiner ignora o mouse: arrastar o mundo
## continua funcionando fora das peças.
func _build_world_bar() -> void:
	var bar := Control.new()
	bar.name = "WorldBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.z_index = 2
	%WorldView.add_child(bar)
	var left := HBoxContainer.new()
	left.name = "BarLeft"
	left.add_theme_constant_override("separation", 6)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.position = Vector2(4.0, BAR_TOP - 4.0)
	bar.add_child(left)
	var pill := WorldPill.new()
	pill.name = "MapButton"
	left.add_child(pill)
	pill.owner = self
	pill.unique_name_in_owner = true
	var places := NpcFace.wood_button("list", _open_places)
	places.name = "PlacesButton"
	places.anchor_left = 1.0
	places.anchor_right = 1.0
	places.offset_left = -(BAR_MARGIN + NpcFace.SIZE)
	places.offset_right = -BAR_MARGIN
	places.offset_top = BAR_TOP
	places.offset_bottom = BAR_TOP + NpcFace.SIZE
	bar.add_child(places)  # fica embaixo dos rostos, na coluna da direita
	places.owner = self
	places.unique_name_in_owner = true
	var title := Label.new()  # só guarda o nome do mundo (testes e leitores de tela); não aparece
	title.name = "WorldTitle"
	title.visible = false
	bar.add_child(title)
	title.owner = self
	title.unique_name_in_owner = true
	var faces := VBoxContainer.new()
	faces.name = "NpcRow"
	faces.add_theme_constant_override("separation", 8)
	faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faces.anchor_left = 1.0
	faces.anchor_right = 1.0
	faces.offset_left = -(BAR_MARGIN + NpcFace.SIZE + 8.0)  # 8 a mais: o selo passa um pouco do círculo
	faces.offset_right = -BAR_MARGIN
	faces.offset_top = BAR_TOP
	faces.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.add_child(faces)
	faces.owner = self
	faces.unique_name_in_owner = true


## Com a faixa do alto à vista, a pílula do mundo e os rostos descem para dar lugar a ela. É a folga de verdade: do fim da
## faixa com a plaquinha do prêmio (y 158; a dourada e a fala acabam antes, e a barra não fica pulando entre elas) até o
## "!" do primeiro rosto, que sobe 6 px do disco, ficam 8 px livres.
const STRIP_ROOM := 72.0
const HUD_BOTTOM := 86.0  # onde o HUD acaba sem a faixa
const SECRET_ROOM := 6.0  # o selo "Segredo" sobe mais que o "!"
var _strip_room := false
var _strip_extra := 0.0  # o que a faixa cresceu para baixo (fala comprida)
var _strip_target := 0.0
var _strip_tween: Tween


func set_strip_room(on: bool, extra: float = 0.0) -> void:
	_strip_room = on
	_strip_extra = extra
	var bar := %WorldView.get_node("WorldBar") as Control
	var target := 0.0
	if on:
		var first := %NpcRow.get_child(0) as NpcFace if %NpcRow.get_child_count() > 0 else null
		target = STRIP_ROOM + extra + (SECRET_ROOM if first != null and first.badge == "secret" else 0.0)
	if is_equal_approx(target, _strip_target):
		return
	_strip_target = target
	if _strip_tween:
		_strip_tween.kill()
	if Motion.reduced or not is_visible_in_tree():
		_place_bar(target)
		return
	_strip_tween = create_tween()
	_strip_tween.tween_method(_place_bar, bar.offset_top, target, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _place_bar(top: float) -> void:
	var bar := %WorldView.get_node("WorldBar") as Control
	bar.offset_top = top
	bar.offset_bottom = top
	RoomView.head_room = HUD_BOTTOM + top


## Nome do mundo na pílula e os rostos dos personagens (selo "!" = missão nova, check = pronta).
## Só refaz se algo mudou (refazer com o dedo na tela "engoliria" o toque).
func _refresh_header() -> void:
	var perf := PerfRecorder.begin()
	# Aba escondida (Tiro, Missões, Mochila): não refaz o cabeçalho; ao reaparecer ele se atualiza.
	if not is_visible_in_tree() and not _header_key.is_empty():
		_header_stale = true
		PerfRecorder.end("worlds.header", perf)
		return
	_header_stale = false
	_refresh_header_inner()
	PerfRecorder.end("worlds.header", perf)


## O selinho do botão do mapa: algo pronto em outro lugar.
func _refresh_button() -> void:
	if %WorldView.is_visible_in_tree() and (%MapButton as Control).visible and not is_map_open():
		(%MapButton as WorldPill).set_news(MapNews.elsewhere(current_world))


func _refresh_header_inner() -> void:
	var world: Dictionary = Database.worlds.get(current_world, {})
	var worlds := open_world_count()
	var key := "%s|%d" % [current_world, worlds]
	var npcs := Places.visible_npcs(current_world)
	var active := Places.active_step_set()
	for npc_id: String in npcs:
		key += "|%s:%s" % [npc_id, Places.npc_badge(npc_id, active)]
	# Botão da turma (patinha): só na Praça e depois de conhecer o primeiro amigo; o "!" avisa que alguém pode ganhar presente.
	var friends_on := current_world == "park" and FriendsUi.available()
	if friends_on:
		key += "|friends:%d" % GameState.friends_gift_ready().size()
	if key == _header_key:
		return
	_header_key = key
	%WorldTitle.text = world.get("name", "")
	(%MapButton as WorldPill).set_world(current_world)
	(%MapButton as Control).visible = worlds > 1
	_refresh_button()
	for child in %NpcRow.get_children():
		%NpcRow.remove_child(child)  # sai da árvore já: um botão novo com o mesmo nome (Amigos) não ganha número no nome
		child.queue_free()
	%NpcRow.visible = not npcs.is_empty() or friends_on
	for npc_id: String in npcs:
		var face := NpcFace.new()
		face.pressed.connect(Places.open_npc.bind(npc_id))
		%NpcRow.add_child(face)
		face.setup(npc_id, Places.npc_badge(npc_id, active))
		Motion.pop_in(face)
	if friends_on:
		var friends_button := FriendsUi.button(FriendsUi.open)
		%NpcRow.add_child(friends_button)
		Motion.pop_in(friends_button)
	# O botão Lugares desce para baixo dos rostos (nunca sobrepõe).
	var faces_count := npcs.size() + (1 if friends_on else 0)
	var places_top := BAR_TOP + faces_count * (NpcFace.SIZE + 8.0)
	%PlacesButton.offset_top = places_top
	%PlacesButton.offset_bottom = places_top + NpcFace.SIZE
	set_strip_room(_strip_room, _strip_extra)  # o selo do primeiro rosto pode ter mudado


# --- Mapa ----------------------------------------------------------------------

## Miniatura do mundo: "banner" ou o fundo da sala, cortada para caber na largura.
func _thumbnail(world_id: String, height: int) -> TextureRect:
	if not _thumbs.has(world_id):
		var world: Dictionary = Database.worlds[world_id]
		var path: String = world.get("banner", "")
		if path == "" and world.get("room", "") != "":
			path = Database.room(world.room).get("background", "")
		_thumbs[world_id] = load(path) if path != "" and ResourceLoader.exists(path) else null
	if _thumbs[world_id] == null:
		return null
	var rect := TextureRect.new()
	rect.texture = _thumbs[world_id]
	rect.custom_minimum_size = Vector2(0, height)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.clip_contents = true
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# --- Dica parada --------------------------------------------------------------------
# Sem toque por `idle_hint_seconds` nos primeiros capítulos: a mãozinha no Ir da faixa. Sem Ir à vista (botão Ver, faixa
# vazia), a seta sozinha no alvo do passo ativo, sem abrir painel. Uma vez por pedido (memória, não vai para o save).

func _process(delta: float) -> void:
	if is_visible_in_tree() and %WorldView.visible and not is_map_open() and not _transition.busy:
		advance_idle(delta)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_idle = 0.0


## Soma tempo parado e ajuda quando passa do limite. Público para os testes.
func advance_idle(seconds: float) -> void:
	_idle += seconds
	var settings: Dictionary = Database.progression.settings
	if _idle < float(settings.get("idle_hint_seconds", 15)):
		return
	_idle = 0.0  # olha uma vez; de novo, só depois de outro tanto parado
	if GameState.progress.chapter_index() > int(settings.get("idle_hint_max_chapter", 4)):
		return
	if BuyBalloon.current() != null:
		return  # comprando: o balão já diz o que fazer
	if GuideHand.pointing(get_tree()):
		return  # já há uma mãozinha na tela (a do guia, a do Pegar): nunca duas ajudas ao mesmo tempo
	var strip := get_tree().root.find_child("NextStep", true, false) as NextStep
	if strip != null and strip.hint_go():
		return
	var room := _views.get(current_world) as RoomView
	if room == null:
		return
	var steps := GameState.progress.active_steps()
	var order: Array = []
	if steps.has("main"):
		order.append(steps["main"])
	for line: String in steps:
		if line != "main":
			order.append(steps[line])
	for quest_id: String in order:
		if _hinted.has(quest_id):
			continue
		var target := Places.quest_target(quest_id)
		if str(target.get("world", "")) != current_world or str(target.get("place", "")) == "":
			continue
		_hinted[quest_id] = true
		room.point_at(Places.highlight_action(str(target.place)))
		return
