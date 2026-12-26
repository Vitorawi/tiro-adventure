class_name WorldSelector
extends Control
## O mapa vivo: os cinco lugares numa paisagem só, ligados pela estrada onde o Tirinho anda.
## Abre com a sala encolhendo dentro de uma roda de nuvens e fecha crescendo de volta, a partir do lugar escolhido.
## Desenho e medidas em `docs/plans/mapa/README.md`; peças em `scripts/ui/map/`.

signal chosen(world_id: String)
## Um lugar foi escolhido e o Tirinho saiu correndo para lá (o `chosen` vem quando ele chega).
signal heading(world_id: String)
signal closed
## Verdadeiro quando o mapa cobre a sala inteira: ela não precisa ser desenhada.
signal covering(on: bool)

const OPEN_TIME := 0.78
const LEAVE_TIME := 0.66
const RUN_PER_SECOND := 330.0
const DRAG := 9.0            # a partir daqui o dedo está puxando, não tocando
const SEEN := "map:"         # lugares que já apareceram abertos neste mapa

enum Phase {CLOSED, OPENING, OPEN, RUNNING, LEAVING}

var phase := Phase.CLOSED
var current := ""
var _clock := 0.0
var _ambient := 0.0
var _phase_at := 0.0
var _scale := 1.0
var _tall := 778.0       # altura da tela na medida da folha
var _top := 0.0          # onde a paisagem começa
var _pull := 0.0
var _pull_speed := 0.0
var _press := Vector2.INF
var _drag := 0.0
var _dragged := false
var _road: MapArt.Trail
var _run_time := 1.0
var _goal := ""
var _news_key := ""
var _shown: Array[String] = []
var _cards := {}
var _notices: Array[MapNotice] = []
var _buffer: BackBufferCopy
var _stage: Control
var _ground: MapGround
var _places: Control
var _sea: MapSea
var _top_layer: MapTop
var _notice_layer: Control
var _balloon: MapBalloon
var _back: BackButton
var _iris: MapIris


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(_layout)
	visibility_changed.connect(func() -> void:
		set_process(is_visible_in_tree())
		if not visible and phase != Phase.CLOSED: _shut())
	set_process(false)


## As peças só existem depois que o mapa é aberto pela primeira vez (e somem com `forget`).
func _build() -> void:
	_buffer = BackBufferCopy.new()
	_buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_buffer)
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_ground = MapGround.new()
	_stage.add_child(_ground)
	_places = _layer("Places")
	# De trás para a frente: quem está mais embaixo cobre quem está mais em cima.
	var order := MapArt.ids()
	order.reverse()
	for id: String in order:
		var card := WorldCard.new()
		card.setup(id)
		card.pressed.connect(_tap.bind(id))
		card.locked_pressed.connect(_tap)
		_places.add_child(card)
		_cards[id] = card
	_sea = MapSea.new()
	_stage.add_child(_sea)
	_top_layer = MapTop.new()
	_stage.add_child(_top_layer)
	_notice_layer = _layer("Notices")
	_balloon = MapBalloon.new()
	_balloon.go.connect(_go_locked)
	_stage.add_child(_balloon)
	_back = BackButton.new()
	_back.pressed.connect(leave)
	add_child(_back)
	_iris = MapIris.new()
	add_child(_iris)


func _layer(node_name: String) -> Control:
	var layer := Control.new()
	layer.name = node_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(layer)
	return layer


# --- Abrir e fechar ---

func open(world_id: String) -> void:
	if visible and phase != Phase.LEAVING:
		return
	if _stage == null:
		_build()
	current = world_id
	_phase_at = _clock
	_pull = 0.0
	_pull_speed = 0.0
	_drag = 0.0
	_press = Vector2.INF
	_goal = ""
	_balloon.close()
	_news_key = ""
	phase = Phase.OPEN if Motion.reduced else Phase.OPENING
	show()
	refresh(world_id)
	_top_layer.dog_at = MapArt.on_ring(world_id, MapArt.PLACES[world_id].foot)
	_top_layer.dog_left = MapArt.PLACES[world_id].foot > 90.0
	_top_layer.walking = false
	_layout()
	_step(0.0)
	if phase == Phase.OPEN:
		covering.emit(true)
	_greet_new_places()


## Está à vista e pronto para receber o toque (abrindo já conta).
func is_open() -> bool:
	return visible and phase in [Phase.OPENING, Phase.OPEN, Phase.RUNNING]


## O mapa ainda está fechando por cima da sala nova.
func is_leaving() -> bool:
	return visible and phase == Phase.LEAVING


## Volta para a sala de `current`, com a roda de nuvens.
func leave() -> void:
	if not visible or phase == Phase.LEAVING:
		return
	covering.emit(false)
	if Motion.reduced or not is_visible_in_tree():
		hide()
		return
	_balloon.close()
	phase = Phase.LEAVING
	_phase_at = _clock
	_step(0.0)


## Fecha na hora, sem movimento.
func dismiss() -> void:
	if visible:
		hide()


## Solta os desenhos da memória; o mapa se monta de novo na próxima vez.
func forget() -> void:
	if visible or _stage == null:
		return
	for part: Node in get_children():
		part.queue_free()
	_stage = null
	_cards.clear()
	_notices.clear()
	_news_key = ""
	MapArt.release()


func _shut() -> void:
	phase = Phase.CLOSED
	_balloon.close()
	_iris.visible = false
	covering.emit(false)
	closed.emit()


func refresh(world_id: String) -> void:
	if not visible or phase == Phase.LEAVING:
		return
	if phase != Phase.RUNNING:
		current = world_id
	_shown.clear()
	for id: String in _cards:
		var card: WorldCard = _cards[id]
		card.visible = not _hidden(id)
		card.refresh(world_id)
		if card.visible:
			_shown.append(id)
	_sea.visible = _shown.size() <= 2
	_top_layer.places_open = 0
	for id: String in _shown:
		if not (_cards[id] as WorldCard).disabled:
			_top_layer.places_open += 1
	_refresh_notices()


## O começo do jogo só tem a Casa e o Sítio: o resto espera embaixo das nuvens.
func _hidden(world_id: String) -> bool:
	return GameState.content_day() < 12 and Places.world_error(world_id) != ""


## Lugar que abriu desde a última vez: o cadeado cai na frente da pessoa.
func _greet_new_places() -> void:
	var first := not GameState.progress.seen.has(SEEN + "ready")
	var keys: Array[String] = []
	if first:
		keys.append(SEEN + "ready")
	var wait := 0.0 if Motion.reduced else OPEN_TIME + 0.35
	for id: String in _shown:
		if (_cards[id] as WorldCard).disabled or GameState.progress.seen.has(SEEN + id):
			continue
		keys.append(SEEN + id)
		if not first and not Motion.reduced:
			(_cards[id] as WorldCard).hold_closed()
			get_tree().create_timer(wait).timeout.connect(_celebrate.bind(id))
			wait += WorldCard.OPENING * 0.6
	if not keys.is_empty():
		GameState.mark_seen(keys)


func _celebrate(id: String) -> void:
	if not is_open():
		return
	(_cards[id] as WorldCard).play_opening()
	get_tree().create_timer(1.05).timeout.connect(func() -> void:
		if is_open():
			_top_layer.party(MapArt.center(id) + Vector2(0.0, -34.0))
			Haptics.success())


# --- Avisos ---

func _refresh_notices() -> void:
	var fresh := {}
	var key := ""
	for id: String in MapArt.ids():
		if _shown.has(id) and not (_cards[id] as WorldCard).disabled:
			var news := MapNews.of(id)
			if not news.is_empty():
				fresh[id] = news
				key += id + str(news)
	if key == _news_key:
		return
	for notice: MapNotice in _notices:
		notice.name = "Old"
		notice.queue_free()
		_notice_layer.remove_child(notice)
	_notices.clear()
	_news_key = key
	for id: String in fresh:
		for part: String in ["ready", "call"]:
			if fresh[id].has(part):
				var notice := MapNotice.new()
				notice.setup(id, fresh[id][part])
				notice.name = "Notice_%s_%s" % [id, part]
				notice.pressed.connect(_tap.bind(id))
				_notice_layer.add_child(notice)
				_notices.append(notice)
	_place_notices()  # nascem no lugar, sem um quadro no canto da tela


func _place_notices() -> void:
	var order := _shown_order()
	var cover := _balloon.area()
	for id: String in _shown:
		var mine: Array[MapNotice] = []
		var total := -12.0
		for notice: MapNotice in _notices:
			if notice.world_id == id:
				mine.append(notice)
				total += notice.width + 12.0
		if mine.is_empty():
			continue
		var card: WorldCard = _cards[id]
		var foot := MapArt.base(id)
		var x := clampf(foot.x, 12.0 + total / 2.0, 348.0 - total / 2.0) - total / 2.0
		var y := maxf(foot.y + _top - card.size.y - 11.0, 104.0)
		var rank := order.find(id)
		var grow := 1.0 if Motion.reduced else MapArt.spring(MapArt.part(_clock - _phase_at - 0.62 - rank * 0.08, 0.0, 0.4)) if phase in [Phase.OPENING, Phase.OPEN] else 1.0
		for notice: MapNotice in mine:
			var at := Vector2(x + notice.width / 2.0, y)
			notice.visible = not (cover.has_area() and cover.grow(4.0).intersects(Rect2(at - Vector2(notice.width / 2.0, 24.0), Vector2(notice.width, 60.0))))
			notice.place(at, grow, _ambient, rank * 1.3 + (0.8 if notice.calls else 0.0))
			x += notice.width + 12.0


## Do lugar de agora para os mais longe: é a ordem em que tudo brota.
func _shown_order() -> Array[String]:
	var all := MapArt.ids()
	var from := all.find(current)
	var order := _shown.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return absi(all.find(a) - from) < absi(all.find(b) - from))
	return order


# --- Cada quadro ---

func _process(delta: float) -> void:
	_step(minf(delta, 0.05))


func _step(delta: float) -> void:
	_clock += delta
	if not Motion.reduced:
		_ambient += delta
	_move_pull(delta)
	var since := _clock - _phase_at
	if phase == Phase.OPENING and since >= OPEN_TIME:
		phase = Phase.OPEN
		covering.emit(true)
	elif phase == Phase.LEAVING and since >= LEAVE_TIME:
		hide()
		return
	elif phase == Phase.RUNNING:
		_run(since)
		if not visible:
			return
	var amount := 1.0
	if phase == Phase.OPENING:
		amount = since / OPEN_TIME
	elif phase == Phase.LEAVING:
		amount = 1.0 - since / LEAVE_TIME
	_place_stage(amount)
	_ground.time = _ambient
	_ground.top = _top + _pull
	_ground.queue_redraw()
	var order := _shown_order()
	for id: String in _shown:
		var card: WorldCard = _cards[id]
		card.position = MapArt.base(id) + Vector2(-card.size.x / 2.0, _top + _pull - card.size.y)
		var wait := 0.22 + order.find(id) * 0.075
		card.advance(_clock, _ambient, MapArt.spring(MapArt.part(since, wait, wait + 0.4)) if phase == Phase.OPENING else 1.0)
	if _sea.visible:
		_sea.time = _ambient
		_sea.clock = _clock
		_sea.top = _top + _pull
		_sea.queue_redraw()
	_top_layer.clock = _clock
	_top_layer.time = _ambient
	_top_layer.top = _top + _pull
	_top_layer.queue_redraw()
	_balloon.advance(_clock)
	_place_notices()
	_back.arrive(amount if phase != Phase.OPEN else 1.0)


## A folha encaixa na tela pela largura (ou pela altura, na tela baixa) e cresce em volta do lugar ao abrir.
func _place_stage(amount: float) -> void:
	var rest := Vector2((size.x - MapArt.WIDTH * _scale) / 2.0, 0.0)
	var zoom := 1.0
	if amount < 1.0:
		var home := MapArt.center(current) + Vector2(0.0, _top - 14.0)
		_iris.spot = rest + home * _scale
		_iris.set_amount(amount)
		zoom = lerpf(2.5, 1.0, MapIris.eased(amount))
		_stage.position = _iris.hole() - home * _scale * zoom
	else:
		if _iris.visible:
			_iris.visible = false
		_stage.position = rest
	_buffer.visible = _iris.visible
	_stage.scale = Vector2.ONE * _scale * zoom
	var shown := Rect2(-_stage.position / _stage.scale, size / _stage.scale)
	_ground.view = shown


func _layout() -> void:
	if size.x < 1.0 or size.y < 1.0 or _stage == null:
		return
	_scale = minf(size.x / MapArt.WIDTH, size.y / MapArt.LOW)
	_tall = size.y / _scale
	_top = (_tall - MapArt.TALL) * 0.5 if _tall > MapArt.TALL else (_tall - MapArt.TALL) * 0.92
	_stage.size = Vector2(MapArt.WIDTH, _tall)


func _move_pull(delta: float) -> void:
	var goal := signf(_drag) * 34.0 * (1.0 - exp(-absf(_drag) / 90.0))
	if _press != Vector2.INF and _dragged:
		_pull = goal
		_pull_speed = 0.0
	elif absf(_pull) > 0.02 or absf(_pull_speed) > 0.5:
		_pull_speed += (-170.0 * _pull - 18.0 * _pull_speed) * delta
		_pull += _pull_speed * delta
	else:
		_pull = 0.0


# --- Toque ---

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_press = button.global_position
			_drag = 0.0
			_dragged = false
		else:
			if _press != Vector2.INF and not _dragged:
				_tap_empty(_to_sheet(button.global_position))
			_press = Vector2.INF
	elif event is InputEventMouseMotion and _press != Vector2.INF:
		_drag = ((event as InputEventMouseMotion).global_position.y - _press.y) / _scale
		_dragged = _dragged or absf(_drag) > DRAG


func _to_sheet(at: Vector2) -> Vector2:
	return _stage.get_global_transform().affine_inverse() * at


func _tap_empty(at: Vector2) -> void:
	for id: String in _shown:
		if (_cards[id] as WorldCard).get_rect().has_point(at):
			return
	if _balloon.visible:
		_balloon.close()
	elif phase == Phase.OPEN and _sea.covers(at):
		_sea.push(at)
		Haptics.tap()


func _tap(id: String) -> void:
	if _dragged or not phase in [Phase.OPENING, Phase.OPEN]:
		return
	var card: WorldCard = _cards[id]
	if card.is_opening():
		return
	Haptics.tap()
	if card.disabled:
		_explain(id)
		return
	card.bounce()
	_balloon.close()
	if id == current or Motion.reduced or phase != Phase.OPEN:
		chosen.emit(id)
		return
	_goal = id
	_road = MapArt.road(current, id)
	_run_time = clampf(_road.total / RUN_PER_SECOND, 0.6, 1.35)
	phase = Phase.RUNNING
	_phase_at = _clock
	heading.emit(id)


## O Tirinho corre pela estrada; perto do fim, o lugar se abre.
func _run(since: float) -> void:
	var u := since / _run_time
	var d := _road.total * MapArt.travel(u)
	var at := _road.at(d)
	var ahead := _road.at(d + 4.0)
	_top_layer.walking = u < 1.0
	_top_layer.walked = d
	if absf(ahead.x - at.x) > 0.6:
		_top_layer.dog_left = ahead.x < at.x
	_top_layer.dog_at = at
	_top_layer.puff(at + Vector2(0.0, 1.0))
	if u >= 0.8:
		current = _goal
		phase = Phase.OPEN
		chosen.emit(_goal)


## Lugar trancado: as nuvens deixam espiar e o balão conta como se chega.
func _explain(id: String) -> void:
	(_cards[id] as WorldCard).peek()
	if _balloon.visible and _balloon.world_id == id:
		return
	var route := Places.world_leash_route(id)
	var can_go := route != "" and Places.leash_route_error(route) == ""
	var text := str(Database.worlds[id].get("map_locked_hint", ""))
	if text == "":
		text = str(Places.unlock_hint(id).get("text", Places.world_error(id)))
	var art: Texture2D = MapArt.tex("coleira") if id != "village" else QuestArt.icon("@tiro")
	_balloon.open(id, MapArt.center(id) + Vector2(0.0, _top), text, art, can_go)


func _go_locked() -> void:
	var route := Places.world_leash_route(_balloon.world_id)
	if route == "" or Places.leash_route_error(route) != "":
		return
	dismiss()
	LeashWalk.start(route)


func _unhandled_key_input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed("ui_cancel"):
		leave()
		get_viewport().set_input_as_handled()


## A plaquinha "Voltar", no canto de cima.
class BackButton extends Button:
	const SIZE := Vector2(114.0, 54.0)
	const PX := 16
	const SIGN := preload("res://assets/sprites/ui/pen/sign_back.png")

	var _slide := 1.0

	func _init() -> void:
		name = "CloseSelector"
		size = SIZE
		custom_minimum_size = SIZE
		position = Vector2(6.0, 14.0)
		flat = true
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for state: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		Motion.press(self)

	## `amount`: quanto o mapa já abriu.
	func arrive(amount: float) -> void:
		var slide := 1.0 - MapArt.spring(MapArt.part(amount, 0.7, 1.0))
		if not is_equal_approx(slide, _slide):
			_slide = slide
			queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(-(SIZE.x + 20.0) * _slide, 0.0), -0.05 * _slide)
		draw_texture_rect(SIGN, Rect2(Vector2.ZERO, SIZE), false)
		MapArt.write(self, "Voltar", Vector2(77.0, 28.0), PX, Palette.WOOD_INK)
