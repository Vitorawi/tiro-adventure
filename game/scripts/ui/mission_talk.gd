class_name MissionTalk
extends MissionPage
## A conversa no mapa: a mesma cena da tela de Missões (pessoa, balão, um botão) por cima do lugar, só com os assuntos
## de uma pessoa. A ordem: a apresentação (uma vez), o que ela tem para contar (pista de receita, fala do Álbum), o
## prêmio que ela tem para entregar, os pedidos dela e, sem nada aberto, a saudação. Embaixo, os lugares que ela cuida.
## Só existe aberta: tocar fora, trocar de aba, ir para algum lugar ou Esc fecha.
##
## `_sel` ganha três valores: "intro", "words" e "greet"; o resto é igual ao da tela.

const VEIL := Color("2a1206")
const VEIL_ALPHA := 0.45
const MAX_SERVICES := 4
const LABEL_PX := 13

static var _now: MissionTalk

var _who_id := ""
var _intro: Array[String] = []
var _words_to_say: Array[String] = []
var _row := Control.new()
var _tiles: Array[CareTile] = []
var _labels: Array[Label] = []
var _bar: CanvasItem
var _holding := false  # a linha 2 do HUD e a pílula do mundo estão recolhidas por causa da conversa
var _ending := false
var _told := ""  ## o pedido cuja história está sendo contada agora
var _outside := false  # o dedo desceu fora da pessoa e do balão


## Abre a conversa com alguém por cima da tela da vez. Quem conta a conversa (`talk_to`) é o `Places.open_npc`.
static func open(npc: String) -> MissionTalk:
	var main := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main") as Control
	if main == null or not Database.npcs.has(npc):
		return null
	if _now != null:
		_now._vanish()
	var talk := MissionTalk.new()
	talk._who_id = npc
	talk._prepare(main)
	_now = talk
	var host: Control = (main.get("_screens") as Dictionary)[main.get("_current_screen")]
	talk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	talk._hold(true)
	((main.get_node("TopBar") as Hud).next_step as NextStep).hand_over()
	host.add_child(talk)
	return talk


## Há casca (telas e faixa) para a conversa ficar por cima?
static func can_open() -> bool:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main") != null


static func current() -> MissionTalk:
	return _now if is_instance_valid(_now) else null


static func close_current() -> void:
	if current() != null:
		_now.close()


func _prepare(main: Control) -> void:
	name = "MissionTalk"
	# Por cima dos balões e dos efeitos do mundo, embaixo das abas (que vêm depois na árvore).
	z_as_relative = false
	z_index = Motion.WORLD_FX_Z
	_bar = main.find_child("WorldBar", true, false) as CanvasItem
	_home.visible = false
	var white := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	_soft.texture = ImageTexture.create_from_image(white)
	_soft.self_modulate = Color(VEIL, VEIL_ALPHA)
	var npc: Dictionary = Database.npcs[_who_id]
	if not GameState.progress.seen.has("npc_intro:" + _who_id):
		for line: String in npc.get("introduction", []):
			_intro.append_array(QuestBoard.talk(line))
	for text: String in [GameState.album_talk(_who_id), GameState.talk_hint(_who_id)]:
		if text != "":
			_words_to_say.append_array(QuestBoard.talk(text))
	_build_services()


## Recolhe (ou devolve) a linha 2 do HUD e a pílula do mundo: quem falava na faixa é a pessoa do meio.
func _hold(on: bool) -> void:
	if on == _holding:
		return
	_holding = on
	var main := get_tree().root.get_node_or_null("Main") if is_inside_tree() else (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main")
	if main != null:
		main.call("set_row2_blocker", "mission_talk", on)
	if is_instance_valid(_bar):
		_bar.visible = not on


# --- Abrir e fechar ----------------------------------------------------------------------------------------

func _ready() -> void:
	super()
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(func(_world: String, _place: String) -> void: close())
	Events.screen_requested.connect(func(_screen: StringName) -> void: close())


func _open() -> void:
	super()
	_anim.run(&"soft", 250, func(p: float) -> void: _soft.modulate.a = p, HomeAnim.EASE)
	for i in _tiles.size():
		_tiles[i].rise(190.0 + i * 45.0)
	_show_labels(true, 330.0)


## Fecha devagar: a pessoa e o balão descem, o véu clareia e o mapa volta.
func close() -> void:
	if _ending:
		return
	_ending = true
	MissionDance.of(self).cut(self)
	_end()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fold(false)
	_anim.run(&"bye", 210, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, _vanish)


## Devolve a faixa e a pílula; a partir daqui a conversa não conta mais como aberta.
func _end() -> void:
	_ending = true
	_mark_told()
	_hold(false)
	if _now == self:
		_now = null


func _vanish() -> void:
	_end()
	visible = false
	queue_free()


## Fechando, o que muda no jogo já não é com ela.
func _flush() -> void:
	if _ending:
		_queued = false
	else:
		super()


## A aba mudou por baixo dela.
func _close() -> void:
	super()
	_vanish()


func _exit_tree() -> void:
	_end()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _ending:
		get_viewport().set_input_as_handled()
		close()


## O Ir leva a outro lugar: a faixa volta primeiro, porque é nela que a pessoa pousa.
func _leave_to(leave: Callable) -> void:
	_end()
	_shield.visible = true
	MissionDance.of(self).go(self, func() -> void:
		_vanish()
		leave.call())


# --- O que ela diz -------------------------------------------------------------------------------------------

## Só o que é dela. A caixinha e as novidades são da faixa.
func _read() -> Dictionary:
	return {"requests": QuestBoard.of(_who_id), "box": {}, "news": {},
		"prizes": GameState.prizes_waiting().filter(func(entry: Dictionary) -> bool: return _owner(entry) == _who_id)}


func _first_choice(data: Dictionary) -> String:
	_star = ""
	if not _intro.is_empty():
		return "intro"
	return "words" if not _words_to_say.is_empty() else _next_choice(data)


func _next_choice(data: Dictionary) -> String:
	var prize := _prize_key(data)
	if prize != "":
		return prize
	# O pedido que a faixa está seguindo é o primeiro assunto, se for dela.
	var followed := str(QuestBoard.current().get("key", ""))
	if followed != "" and not _find(data.requests, followed).is_empty():
		return followed
	var front := _front(_who_id, data)
	return front if front != "" else "greet"


## A história de um pedido é contada uma vez só: saiu dela (Ir, fechar, outro pedido) depois de ler, na próxima já vem o
## que fazer. Tocar na pessoa conta de novo.
func _mark_told(keep: String = "") -> void:
	if _told == "" or _told == keep:
		return
	var key := "talk:" + _told
	_told = ""
	if not GameState.progress.seen.has(key):
		GameState.mark_seen.call_deferred([key] as Array[String])


func _request_view(entry: Dictionary) -> Dictionary:
	_mark_told(str(entry.key))
	if _talking(entry):
		_told = str(entry.key)
	return super(entry)


func _fallback(data: Dictionary) -> String:
	return _next_choice(data)


## No mapa a pessoa conta a história primeiro, uma vez só; depois vem o pedido.
func _talking(entry: Dictionary) -> bool:
	return super(entry) or (str(entry.talk) != "" and not GameState.progress.seen.has("talk:" + str(entry.key)))


func _telling() -> bool:
	return _sel in ["intro", "words"]


func _valid(data: Dictionary) -> bool:
	if _telling():
		return true
	if _sel == "greet":
		return (data.requests as Array).is_empty() and (data.prizes as Array).is_empty()
	return super(data)


## Nada corta a apresentação no meio: o prêmio de ter falado com ela vem depois.
func _resolve(data: Dictionary) -> void:
	if _telling():
		_remember(data)
	else:
		super(data)


func _view(data: Dictionary) -> Dictionary:
	if _telling():
		var pieces := _intro if _sel == "intro" else _words_to_say
		_piece = clampi(_piece, 0, pieces.size() - 1)
		return _person_view(_who_id, _content_of(_sel, _who_id, pieces[_piece], {"chat": true}))
	if _sel == "greet" or (_sel == "rest"):
		return _person_view(_who_id, _content_of("greet", _who_id, str(Database.npcs[_who_id].get("greeting", "Oi!")),
			{"chat": true, "more": false}))
	return super(data)


func _on_more() -> void:
	if _sel == "greet":
		_wave()
		return
	if not _telling():
		super()
		return
	var pieces := _intro if _sel == "intro" else _words_to_say
	if _piece + 1 < pieces.size():
		_piece += 1
		_apply(_read())
		return
	if _sel == "words":
		_words_to_say.clear()
	elif not _introduced():
		return
	_forget_talk()
	var data := _read()
	_sel = _first_choice(data)
	_remember(data)
	_apply(data)


## Fim da apresentação. Falso = a conversa acaba aqui (a Nina leva ao painel de passeios; o Guia volta ao Bosque).
func _introduced() -> bool:
	_intro.clear()
	GameState.mark_seen(["npc_intro:" + _who_id] as Array[String])
	var npc: Dictionary = Database.npcs[_who_id]
	var after: Dictionary = npc.get("after_intro", {})
	if not after.is_empty():
		_leave_to(func() -> void: Places.go.call_deferred(after))
		return false
	if bool(npc.get("close_after_intro", false)):
		close()
		return false
	return true


# --- Os lugares que ela cuida ---------------------------------------------------------------------------------

## Os lugares abertos de alguém: [{world, id, place}], na ordem do JSON.
static func services_of(npc: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var home := Database.npc_world(npc)
	for id: String in Database.npcs.get(npc, {}).get("services", []):
		var world := home
		var place: Dictionary = Database.worlds.get(home, {}).get("places", {}).get(id, {})
		if place.is_empty():
			# Personagem em dois mundos: vale o mundo que tem o lugar.
			for other: String in Database.worlds:
				if npc in Database.worlds[other].get("npcs", []) and Database.worlds[other].places.has(id):
					world = other
					place = Database.worlds[other].places[id]
					break
		if place.is_empty() or Places.place_error(place) != "" or Places.world_error(world) != "":
			continue  # lugar ou mundo ainda fechado (o Feirante no Sítio, antes da Vila)
		var upgrade := str(place.get("upgrade", ""))
		if upgrade == "" or GameState.has_upgrade(upgrade):
			result.append({"world": world, "id": id, "place": place})
	return result


func _build_services() -> void:
	_row.name = "TalkServices"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	move_child(_row, _shield.get_index())
	var tint: Color = QuestArt.look(_who_id).level
	for service: Dictionary in services_of(_who_id).slice(0, MAX_SERVICES):
		var icon := UiKit.ui_icon(str(service.place.get("icon", "")))
		var tile := CareTile.make(_anim, tint, icon, UiKit.is_pixel(icon))
		tile.name = "Service_" + str(service.id)
		if UiKit.is_pixel(icon):
			var picture := tile.find_child("CareIcon", true, false) as TextureRect
			picture.position = Vector2(16.0, 16.0)
			picture.size = Vector2(32.0, 32.0)
		tile.set_process(false)  # sem nível: a onda não anda
		var act := _open_service.bind(str(service.world), str(service.id))
		tile.pressed.connect(act)
		tile.gui_input.connect(_on_tile_input.bind(tile, act))
		_row.add_child(tile)
		_tiles.append(tile)
		var label := HomeUi.text(_row, str(service.place.get("name", service.id)), Rect2(0.0, 0.0, 88.0, 20.0), LABEL_PX,
			Palette.WOOD_CREAM, VEIL, 5, "ServiceName_" + str(service.id))
		_labels.append(label)


func _on_tile_input(event: InputEvent, tile: CareTile, act: Callable) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var was := tile.down
	tile.set_down(event.pressed)
	if not event.pressed and was and Rect2(Vector2.ZERO, tile.size).has_point(event.position):
		act.call()


func _open_service(world: String, place: String) -> void:
	if _ending or dancing:
		return
	Haptics.tap()
	close()
	Places.open(world, place)


func _place_services() -> void:
	if _layout.is_empty():
		return
	var count := _tiles.size()
	var gap := 26.0 if count < 4 else 24.0
	var width := count * CareTile.SIZE.x + maxi(0, count - 1) * gap
	# Colado no pé do balão: embaixo ficam o nome e, logo depois, as almofadas das abas.
	_row.position = Vector2(float(_layout.x0), float(_layout.faces_y) - 18.0)
	for i in count:
		var x := MissionLayout.WIDTH / 2.0 - width / 2.0 + i * (CareTile.SIZE.x + gap)
		_tiles[i].position = Vector2(x, 0.0)
		_labels[i].position = Vector2(x + CareTile.SIZE.x / 2.0 - 44.0, 61.0)


func _show_labels(on: bool, delay: float = 0.0) -> void:
	for label: Label in _labels:
		_anim.run(label, 160, func(p: float) -> void: label.modulate.a = p if on else 1.0 - p, HomeAnim.EASE, delay)


# --- O que muda na cena ---------------------------------------------------------------------------------------

func _place() -> void:
	super()
	_place_services()


## Sem fileira de rostos: ali ficam os lugares.
func _set_faces(_data: Dictionary) -> void:
	_faces.visible = false


## A trilha só aparece quando o Tirinho anda nela.
func _sync_road() -> void:
	road.visible = dancing and _holding


## O Ir de sempre não precisa de dedo aqui; o prêmio que espera, sim.
func _point() -> void:
	if bool(_content.get("gold", false)):
		super()
	else:
		_hand.rest()


## A dança acabou: se a caixinha tinha devolvido a faixa, ela se recolhe de novo.
func _dance_over() -> void:
	if _ending:
		return
	_hold(true)
	if _folded:
		for i in _tiles.size():
			_tiles[i].rise(i * 45.0)
		_show_labels(true, 140.0)
	super()


func clear_middle(flies: bool = false) -> void:
	super(flies)
	for tile: CareTile in _tiles:
		tile.fall(0.0)
	_show_labels(false)
	# A caixinha do capítulo: a fala dela sai na faixa.
	if dancing and not _ending:
		_hold(false)
		_sync_road()


## A novidade da caixinha pousa na faixa, com o Ir, e a conversa acaba.
func news_rect(_art: Texture2D) -> Rect2:
	return ((get_tree().root.get_node("Main/TopBar") as Hud).next_step as NextStep).strip.picture_home()


func put_news(_art: Texture2D) -> void:
	_end()


# --- Toques -------------------------------------------------------------------------------------------------

## Tocar na pessoa é com ela; em qualquer outro lugar fecha (na apresentação, só passa para a próxima fala).
func _pointer(event: InputEvent, source: String) -> void:
	if source == "page" and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _drag_from == "":
		var at: Vector2 = event.global_position - global_position
		var over := Rect2(person_rect().position - global_position, person_rect().size).has_point(at) \
			or (balloon.visible and Rect2(balloon.position, balloon.size).has_point(at))
		if not over:
			if not event.pressed and _outside:
				if _sel == "intro":
					_on_more()
				else:
					close()
			_outside = event.pressed
			return
		_outside = false
	super(event, source)
