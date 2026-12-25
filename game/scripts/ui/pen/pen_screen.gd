class_name PenScreen
extends Control
## A tela do abrigo (hoje o galinheiro; o curral entra com um bloco em `data/pens.json` e um animal novo). Ocupa o lugar do mapa:
## o contador de moedas, a faixa do pedido e as abas continuam. Tocar é tudo: balde = milho para todas, galinha com fome = só ela,
## ninho com ovo (ou o dedo passando por vários) = pega, cesto = pega tudo, ninho vazio = a galinha nova aparece ali e um botão compra.
## Contrato e medidas: docs/plans/galinheiro/README.md. Nós (testes): `PenYard`, `PenFeed`, `PenBasket`, `PenBack`, `PenBalloon`.

const OPEN_MS := 480.0
const CLOSE_MS := 210.0
const APPROACH := 0.3
const LOADS := 4  ## desenhos por quadro enquanto a câmera chega
const ZOOM := 1.5
const HAND_AFTER := 2.6
const BUTTON := Vector2(64, 65)

static var _current: PenScreen

var station := ""
var spec: Dictionary = {}
var yard: PenYard
var fx: PenFx
var feed_button: FarmHands.CornerButton
var basket_button: FarmHands.CornerButton
var back_button: BackSign
var balloon: PenBalloon
var hand: GuideHand
var handful: Handful
var phase := "loading"  ## loading | open | closing

var shop_spot := -1  ## loja aberta neste lugar
var shop_at := 0
var candidate: PenHen
var _no_feed := false

var _room: RoomView
var _main: Control
var _anim := HomeAnim.new()
var _stage := Node2D.new()
var _todo: Array[String] = []
var _kept: Array[Texture2D] = []
var _age := 0.0
var _origin := Vector2.ZERO
var _unit := 1.0
var _cam := {"at": Vector2(180, 390), "zoom": 1.0}
var _press := Vector2.INF
var _sweeping := false
var _drag := false
var _swept: Dictionary = {}
var _scoop := Vector2.INF  ## punhado de milho no dedo
var _idle := 0.0
var _back_camera := {}
var _resting := false
var _counts: Array[int] = [0, 0, 0]  ## milho, com fome, prontos
var _count_in := 0.0
var _bucket: Texture2D
var _bucket_empty: Texture2D


# --- Abrir e fechar ----------------------------------------------------------------------------

## Este abrigo tem tela própria?
static func handles(station_id: String) -> bool:
	return Database.pens.has(station_id)


## O desenho de UM produto deste abrigo (um ovo), para o que voa no mapa.
static func unit_art(station_id: String) -> Texture2D:
	var arts: Array = (Database.pens[station_id] as Dictionary).get("eggs", {}).values()
	return load(PenHen.DIR + str(arts[0]) + ".png") as Texture2D if not arts.is_empty() else null


static func current() -> PenScreen:
	return _current if is_instance_valid(_current) and not _current.is_queued_for_deletion() and _current.phase != "closing" else null


static func close_current(at_once: bool = false) -> void:
	if current() != null:
		_current.close(at_once)


static func open_for(room: RoomView, station_id: String, home: Node2D = null) -> PenScreen:
	var open := current()
	if open != null:
		if open.station == station_id:
			open.nudge()
			return open
		open.close(true)
	var screen := PenScreen.new()
	screen.name = "PenScreen"
	screen.station = station_id
	screen.spec = Database.pens[station_id]
	screen._room = room
	screen._main = room.main_host()
	_current = screen
	var layout := screen._main.get_node_or_null("Layout") if screen._main != null else null
	if layout != null:
		# Entre as telas e a barra de abas: o toque nas abas e na faixa do pedido (que vêm depois na árvore) continua delas.
		layout.add_child(screen)
		layout.move_child(screen, layout.get_node("Screens").get_index() + 1)
	else:
		(screen._main if screen._main != null else room as Control).add_child(screen)
	if home != null and not Motion.reduced:
		screen._approach(home)
	if Motion.reduced:
		screen._start()
	return screen


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	z_index = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_anim)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for file: String in ["nest", "nest_front", "egg_white", "egg_brown", "bucket", "bucket_empty", "corn", "grain", "feather", "sign", "shadow"]:
		_todo.append("%s%s.png" % [PenHen.DIR, file])
	_todo.append("%s%s.webp" % [PenHen.DIR, str(spec.get("back", "yard"))])
	for breed in AnimalShopUi.animal_ids(station):
		_todo.append_array(PenHen.art_paths(breed))


## A câmera do mapa chega perto do abrigo enquanto os desenhos entram.
func _approach(home: Node2D) -> void:
	_back_camera = {"at": (_room.size / 2.0 - _room._content.position) / _room._zoom, "zoom": _room._zoom}
	_room._tween_camera(home.position - Vector2(0, 40), maxf(_room._zoom * 1.35, 1.25), APPROACH + 0.12)


func _start() -> void:
	while not _todo.is_empty():
		_load_one()
	phase = "open"
	_build()
	_layout()
	resized.connect(_layout)
	back_button.arrive()
	if Motion.reduced:
		return
	modulate.a = 0.0
	_anim.run(self, 170, func(p: float) -> void: modulate.a = p)
	_anim.run(&"open", OPEN_MS, func(p: float) -> void:
		_stage.scale = Vector2.ONE * lerpf(1.22, 1.0, p)
		_stage.position = size / 2.0 * (1.0 - _stage.scale.x), [0.2, 0.8, 0.3, 1.0], 0.0, _rest_room.bind(true))
	get_tree().create_timer(0.34).timeout.connect(func() -> void:
		if phase == "open" and is_inside_tree():
			yard.greet())


## Com o quintal por cima, o mapa descansa: não desenha nem anda.
func _rest_room(on: bool) -> void:
	if on == _resting:
		return
	_resting = on
	if is_instance_valid(_room):
		_room.visible = not on


func _load_one() -> void:
	_kept.append(load(_todo.pop_back()) as Texture2D)


func close(at_once: bool = false) -> void:
	if phase == "closing":
		return
	var was := phase
	phase = "closing"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hand != null:
		hand.rest()
	_rest_room(false)
	if not _back_camera.is_empty() and is_instance_valid(_room) and _room.is_visible_in_tree():
		_room._tween_camera(_back_camera.at, float(_back_camera.zoom), 0.28)
	if at_once or Motion.reduced or was == "loading":
		queue_free()
		return
	fx.clear()
	_anim.run(&"open", CLOSE_MS, func(p: float) -> void:
		_stage.scale = Vector2.ONE * lerpf(1.0, 1.14, p)
		_stage.position = size / 2.0 * (1.0 - _stage.scale.x)
		modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, queue_free)


## O destino do "Ir" é aqui mesmo?
func answers(world_id: String, place: String) -> bool:
	if not is_instance_valid(_room) or _room.world_id != world_id:
		return false
	var home: Dictionary = Database.worlds.get(world_id, {}).get("places", {}).get(place, {})
	return place == "recipe:" + str(spec.recipe) or str(home.get("panel", "")) in ["station:" + station, "stations:" + station]


## O "Ir" da faixa com a tela já aberta: mostra o que fazer agora.
func nudge() -> void:
	if phase != "open":
		return
	_idle = HAND_AFTER
	if feed_button.shown:
		feed_button.wiggle()
	if basket_button.shown:
		basket_button.wiggle()
	if yard.free_spot() >= 0:
		yard.spots[yard.free_spot()].sign_board.bump()


# --- Montagem ----------------------------------------------------------------------------------

func _build() -> void:
	add_child(_stage)
	fx = PenFx.new()
	fx.name = "PenFx"
	fx.basket_home = func() -> Vector2: return global_position + basket_button.home_center()
	fx.bag_point = _bag_point
	fx.bag_arrive = _bag_arrive
	fx.asker_point = func() -> Vector2:
		var strip := _strip()
		return strip.waiting_at() if strip != null else Vector2.INF
	fx.asker_arrive = func() -> void:
		if _strip() != null:
			_strip().caught()
	yard = PenYard.new()
	yard.name = "PenYard"
	_stage.add_child(yard)
	add_child(fx)
	yard.setup(station, fx, to_screen)
	_bucket = load(PenHen.DIR + "bucket.png")
	_bucket_empty = load(PenHen.DIR + "bucket_empty.png")
	feed_button = _corner("PenFeed", "tool_gold", _bucket, Rect2(10, 7, 45, 49))
	feed_button.tapped.connect(feed_all)
	feed_button.drag_began.connect(_scoop_began)
	feed_button.drag_moved.connect(_scoop_moved)
	feed_button.drag_ended.connect(_scoop_ended)
	basket_button = _corner("PenBasket", "tool_gold", FarmFx.tex("basket"), Rect2(9, 9, 46, 46))
	basket_button.tapped.connect(reap_all)
	basket_button.drag_began.connect(func(point: Vector2) -> void:
		fx.sweeping = true
		fx.grab_basket(point)
		_swept.clear())
	basket_button.drag_moved.connect(func(_from: Vector2, to: Vector2) -> void:
		fx.basket_hold = to
		_sweep_at(to_yard(to + Vector2(0, -16))))
	basket_button.drag_ended.connect(func() -> void:
		fx.drop_basket()
		fx.gesture_ended())
	back_button = BackSign.new()
	back_button.name = "PenBack"
	add_child(back_button)
	back_button.pressed.connect(close)
	balloon = PenBalloon.new()
	balloon.setup(_anim)
	add_child(balloon)
	balloon.action.connect(_on_balloon)
	balloon.turned.connect(turn_shop)
	balloon.closed.connect(close_shop)
	handful = Handful.new()
	handful.name = "PenHandful"
	add_child(handful)
	hand = GuideHand.new()
	hand.name = "PenHand"
	hand.z_index = 3
	add_child(hand)
	Events.state_changed.connect(_on_state)


func _corner(node_name: String, base: String, icon: Texture2D, rect: Rect2) -> FarmHands.CornerButton:
	var button := FarmHands.CornerButton.new()
	button.name = node_name
	button.setup(base, "basket", rect)
	button._icon = icon
	add_child(button)
	return button


## O quintal tem 360 de largura e enche a altura; em tela larga o cenário continua para os lados.
func _layout() -> void:
	if yard == null or size.x < 2.0:
		return
	_unit = clampf(size.y / 780.0, 0.86, 1.6)
	if 360.0 * _unit > size.x:
		_unit = size.x / 360.0
	_origin = Vector2((size.x - 360.0 * _unit) / 2.0, (size.y - 780.0 * _unit) * 0.55)
	_place_camera()
	var top := _tabs_top() - 9.0 - BUTTON.y
	feed_button.rest = Vector2(9.0, top)
	basket_button.rest = Vector2(size.x - 9.0 - BUTTON.x, top)
	back_button.position = _pill_place()
	if balloon.visible and not _anim.busy(balloon):
		balloon.position = _balloon_rest()


func _place_camera() -> void:
	var zoom := float(_cam.zoom)
	var at: Vector2 = _cam.at
	# No meio da parte livre: abaixo da faixa e acima do balão.
	var middle := Vector2(size.x / 2.0, _origin.y + 390.0 * _unit)
	yard.scale = Vector2.ONE * _unit * zoom
	yard.position = middle - at * _unit * zoom
	if zoom <= 1.001:
		yard.position = _origin


func to_screen(point: Vector2) -> Vector2:
	return yard.get_global_transform_with_canvas() * point


func to_yard(point: Vector2) -> Vector2:
	return yard.get_global_transform_with_canvas().affine_inverse() * point


func _tabs_top() -> float:
	if _main != null:
		var art := _main.find_child("TabBarArt", true, false) as Control
		if art != null and art.is_visible_in_tree():
			return art.global_position.y - global_position.y
	return size.y - 100.0


## A pílula "Sítio" do mapa vira a volta, no mesmo lugar.
## A plaquinha fica no lugar da pílula do mundo, com as tábuas na mesma altura.
func _pill_place() -> Vector2:
	if _main != null:
		var pill := _main.find_child("MapButton", true, false) as Control
		if pill != null and pill.is_visible_in_tree():
			return pill.global_position - global_position + Vector2(-5.0, -8.0)
	return Vector2(5.0, 150.0)


## Onde o aviso de baixo pode terminar (y da tela): acima do balão aberto.
func notice_limit() -> float:
	return balloon.global_position.y - 4.0 if balloon != null and balloon.visible else INF


func _balloon_rest() -> Vector2:
	return Vector2((size.x - PenBalloon.SIZE.x) / 2.0, _tabs_top() - PenBalloon.SIZE.y - 12.0)


# --- Milho -------------------------------------------------------------------------------------

## Um toque no balde: todas as que estão com fome (até onde o milho dá).
func feed_all() -> void:
	_feed(yard.hungry())


func feed_one(i: int, at: Vector2 = Vector2.INF) -> void:
	_feed([i], at)


func _feed(who: Array[int], at: Vector2 = Vector2.INF) -> void:
	_touched()
	if who.is_empty():
		return
	var recipe := str(spec.recipe)
	var fed: Array[int] = []
	var reason := ""
	for i in who:
		reason = GameState.cook_animal(recipe, yard.slot_of(i))
		if reason != "":
			break
		fed.append(i)
	if fed.is_empty():
		if GameState.inventory.count(str(spec.feed)) < int(GameState.recipe_inputs(recipe).get(str(spec.feed), 1)):
			_out_of_feed()
		else:
			Events.toast_requested.emit(reason)
		return
	Haptics.success()
	feed_button.wiggle()
	yard.feast(fed, _scoop if _scoop.is_finite() else global_position + feed_button.home_center(), at)
	_refresh_buttons()


## Acabou o milho: elas reclamam e o balão leva para a horta.
func _out_of_feed() -> void:
	Haptics.error()
	feed_button.wiggle()
	for i in yard.hungry():
		if not yard.hens[i].busy():
			yard.talk(i)
			break
	close_shop()
	_no_feed = true
	var text: Dictionary = spec.get("no_feed", {})
	balloon.put({"title": str(text.get("title", "")), "text": str(text.get("button", "Ir")), "tone": "go"})
	balloon.enter(_balloon_rest())


# O punhado que sai do balde no dedo: solta perto de uma galinha e só ela come.

func _scoop_began(point: Vector2) -> void:
	_touched()
	if GameState.inventory.count(str(spec.feed)) <= 0:
		_out_of_feed()
		return
	_scoop = point
	handful.hold(point - global_position)
	Haptics.tap()


func _scoop_moved(_from: Vector2, to: Vector2) -> void:
	if not _scoop.is_finite():
		return
	_scoop = to
	handful.hold(to - global_position)


func _scoop_ended() -> void:
	if not _scoop.is_finite():
		return
	var at := to_yard(_scoop + Handful.LIFT)
	var best := -1
	for i in yard.hungry():
		if best < 0 or yard.hens[i].position.distance_squared_to(at) < yard.hens[best].position.distance_squared_to(at):
			best = i
	if at.y > PenYard.FAR_Y - 90.0 and _scoop.y < _tabs_top() - 70.0 and best >= 0:
		_feed([best], at)
	_scoop = Vector2.INF
	handful.visible = false


# --- Ovos --------------------------------------------------------------------------------------

func reap(i: int) -> void:
	if yard.state_of(i) != "ready":
		return
	_touched()
	var before := GameState.inventory.count(str(spec.product))
	GameState.collect(station, yard.slot_of(i))
	var got := GameState.inventory.count(str(spec.product)) - before
	if got > 0:
		_offer({str(spec.product): got})
		Haptics.tap()
	yard.reaped(i, got)
	_refresh_buttons()


func reap_all() -> void:
	_touched()
	var line := yard.ready_spots()
	for k in line.size():
		if k > 0 and not Motion.reduced:
			await get_tree().create_timer(0.13).timeout
			if phase != "open" or not is_inside_tree():
				return
		reap(line[k])


func _sweep_at(point: Vector2) -> void:
	var i := yard.spot_at(point)
	if i < 0:
		i = yard.hen_at(point)
	if i >= 0 and not _swept.has(i) and yard.state_of(i) == "ready":
		_swept[i] = true
		reap(i)


# --- Comprar -----------------------------------------------------------------------------------

func breeds() -> Array[String]:
	return AnimalShopUi.animal_ids(station)


func open_shop(i: int) -> void:
	_touched()
	if yard.free_spot() < 0:
		return
	if shop_spot >= 0:
		return
	Haptics.tap()
	_no_feed = false
	shop_spot = yard.free_spot()
	yard.quiet = true
	yard.refresh()
	# Já abre na que dá para levar: a mais nova liberada que ainda não tem, senão a primeira.
	shop_at = 0
	for k in breeds().size():
		var id := breeds()[k]
		if GameState.requirement_error(Database.animals[id].get("requirements", {})) == "" and id not in yard.order:
			shop_at = k
			break
	_call_candidate(0)
	_show_offer()
	balloon.enter(_balloon_rest())
	var spot := yard.spots[shop_spot].position
	_camera(Vector2(spot.x + yard.spots[shop_spot].side * 34.0, spot.y - 14.0), ZOOM)


func close_shop() -> void:
	if balloon == null:
		return
	balloon.leave()
	_no_feed = false
	if shop_spot < 0:
		return
	shop_spot = -1
	yard.quiet = false
	if candidate != null:
		_send_away(candidate, 1.0 if candidate.position.x > 180.0 else -1.0)
		candidate = null
	yard.refresh()
	_camera(Vector2(180, 390), 1.0)


func turn_shop(direction: int) -> void:
	_touched()
	if shop_spot < 0:
		return
	var n := breeds().size()
	shop_at = posmod(shop_at + direction, n)
	if candidate != null:
		_send_away(candidate, -direction)
	_call_candidate(direction)
	_show_offer()
	balloon.hop(direction)
	Haptics.tap()


func _camera(at: Vector2, zoom: float) -> void:
	var from_at: Vector2 = _cam.at
	var from_zoom := float(_cam.zoom)
	_anim.run(&"camera", 430, func(p: float) -> void:
		_cam.at = from_at.lerp(at, p)
		_cam.zoom = lerpf(from_zoom, zoom, p)
		_move_camera(), [0.4, 0.05, 0.3, 1.0])


## Entre as duas posições o ponto do meio anda junto com o zoom, sem salto no começo nem no fim.
func _move_camera() -> void:
	var zoom := float(_cam.zoom)
	var k := clampf((zoom - 1.0) / (ZOOM - 1.0), 0.0, 1.0)
	var at: Vector2 = _cam.at
	yard.scale = Vector2.ONE * _unit * zoom
	var free_middle := (_pill_place().y + 20.0 + _balloon_rest().y) / 2.0
	var focus := Vector2(size.x / 2.0, lerpf(_origin.y + 390.0 * _unit, free_middle, k))
	yard.position = focus - at * _unit * zoom


## A candidata entra andando e para na frente do ninho vazio.
func _call_candidate(direction: int) -> void:
	var id := breeds()[shop_at]
	var hen := PenHen.new()
	hen.name = "Candidate_" + id
	yard.spots[shop_spot].get_parent().add_child(hen)
	hen.dress(id)
	hen.curious = false
	hen.shade = GameState.requirement_error(Database.animals[id].get("requirements", {})) != ""
	var place := yard.offer_point(shop_spot)
	hen.size_now = PenYard.depth(place.y)
	var side := float(direction) if direction != 0 else (-1.0 if place.x < 180.0 else 1.0)
	if Motion.reduced:
		hen.position = place
		hen.facing = -yard.spots[shop_spot].side
	else:
		hen.position = place + Vector2(side * 150.0, 0)
		hen.then({"do": "walk", "to": place, "run": true})
		hen.then({"do": "face", "to": -yard.spots[shop_spot].side})
		if not hen.shade:
			hen.then({"do": "joy", "n": 1})
	candidate = hen


func _send_away(hen: PenHen, direction: float) -> void:
	if Motion.reduced:
		hen.queue_free()
		return
	hen.halt()
	hen.then({"do": "walk", "to": hen.position + Vector2(direction * 170.0, 0), "run": true, "done": hen.queue_free})


func _show_offer() -> void:
	var id := breeds()[shop_at]
	var animal: Dictionary = Database.animals[id]
	var data := {"title": str(animal.name), "at": shop_at, "count": breeds().size(), "price": GameState.animal_price(id)}
	var produced: Dictionary = (animal.get("requirements", {}) as Dictionary).get("produced", {})
	for item: String in produced:
		var have := GameState.progress.stat("produce:" + item)
		if have < int(produced[item]):
			data.merge({"reason": "Pegue %d de %d" % [have, int(produced[item])], "have": have, "need": int(produced[item]), "reason_icon": load(PenHen.DIR + "egg_white.png") if item == "egg" else Database.item_icon(item)}, true)
	if not data.has("reason") and GameState.requirement_error(animal.get("requirements", {})) != "":
		data.reason = GameState.requirement_error(animal.get("requirements", {}))
	if not data.has("reason") and GameState.coins < GameState.animal_price(id):
		data.merge({"reason": "Faltam %d" % (GameState.animal_price(id) - GameState.coins), "have": GameState.coins, "need": GameState.animal_price(id),
			"reason_icon": load("res://assets/sprites/ui/missions/coin.png")}, true)
	balloon.put(data)


func _on_balloon() -> void:
	if _no_feed:
		var go := str((spec.get("no_feed", {}) as Dictionary).get("go", ""))
		close()
		if go != "":
			Places.run("farm", go)
		return
	buy()


func buy() -> void:
	_touched()
	if shop_spot < 0 or candidate == null:
		return
	var id := breeds()[shop_at]
	var spot := yard.spots[shop_spot]
	var at := shop_spot
	var hen := candidate
	# O estado muda agora; a cena corre atrás.
	yard.quiet = false
	candidate = null
	shop_spot = -1
	var error := GameState.buy_animal_error(id)
	if error != "":
		yard.quiet = true
		candidate = hen
		shop_spot = at
		balloon.nudge()
		Events.toast_requested.emit(error)
		return
	yard.move_in(at, hen)
	error = GameState.buy_animal(id)
	Haptics.big()
	balloon.leave()
	hen.shade = false
	hen.halt()
	var counter := _coins_point()
	if counter.is_finite() and not Motion.reduced:
		fx.pay(counter, to_screen(hen.middle()), 6)
	if Motion.reduced:
		hen.position = yard.stand_point(at)
		_camera(Vector2(180, 390), 1.0)
		yard.refresh()
		return
	# Pula para o ninho, bate as asas, solta penas e corações, e volta para o chão pedindo milho.
	hen.then({"do": "wait", "time": 0.42})
	hen.then({"do": "run", "call": func() -> void:
		fx.feathers(to_screen(hen.middle()), 12)
		fx.hearts(to_screen(hen.crown()), 5)
		yard.talk(at)})
	hen.then({"do": "hop", "to": spot.position, "high": 62.0, "time": 0.56})
	hen.then({"do": "run", "call": func() -> void:
		fx.dust(to_screen(spot.position + Vector2(0, 8)))
		Haptics.tap()})
	hen.then({"do": "joy", "n": 2})
	hen.then({"do": "run", "call": func() -> void: _camera(Vector2(180, 390), 1.0)})
	hen.then({"do": "hop", "to": yard.stand_point(at), "high": 22.0, "time": 0.36, "done": yard.settled.bind(at)})
	yard.refresh()


func open_growth(id: String) -> void:
	_touched()
	Haptics.tap()
	Events.sheet_requested.emit(str(Database.progression.upgrades[id].name), ProgressionUi.purchase(id))


func _coins_point() -> Vector2:
	var hud: Variant = _main.get("_hud") if _main != null else null
	return (hud as Hud).coins_target() if hud is Hud and (hud as Hud).coins_label.is_visible_in_tree() else Vector2.INF


# --- Toque -------------------------------------------------------------------------------------

func _touched() -> void:
	_idle = 0.0


func _gui_input(event: InputEvent) -> void:
	if phase != "open":
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_begin(button.global_position)
		else:
			_end(button.global_position)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT and _press.is_finite():
		if _press.distance_to(motion.global_position) > 10.0:
			_drag = true
		if _sweeping:
			fx.trail_spark(motion.global_position)
			_sweep_at(to_yard(motion.global_position))
		accept_event()


func _begin(point: Vector2) -> void:
	_touched()
	_press = point
	_drag = false
	_swept.clear()
	if shop_spot >= 0 or balloon.visible:
		return
	# Ovo pega no aperto do dedo; o dedo que continua passa pelos outros ninhos.
	var at := to_yard(point)
	var i := yard.spot_at(at)
	if i < 0 or yard.state_of(i) != "ready":
		i = yard.hen_at(at)
	if i >= 0 and yard.state_of(i) == "ready":
		_sweeping = true
		fx.sweeping = true
		_sweep_at(at)
		if not _swept.has(i):
			_swept[i] = true
			reap(i)


func _end(point: Vector2) -> void:
	var tapped := _press.is_finite() and not _drag and not _sweeping
	_press = Vector2.INF
	if _sweeping:
		_sweeping = false
		fx.gesture_ended()
		return
	if not tapped:
		return
	if balloon.visible:
		if candidate != null and candidate.hit(to_yard(point)):
			candidate.smile()
			if not candidate.busy() and not candidate.shade:
				candidate.then({"do": "joy", "n": 1})
			return
		close_shop()
		return
	var at := to_yard(point)
	var i := yard.hen_at(at)
	var spot := yard.spot_at(at)
	if i < 0 and spot >= 0:
		if yard.spots[spot].kind == "nest":
			open_shop(spot)
			return
		if yard.spots[spot].kind == "grow":
			yard.spots[spot].sign_board.bump()
			open_growth(str(yard.growth().get("id", "")))
			return
		i = spot
	if i < 0 or i >= yard.order.size():
		return
	if yard.state_of(i) == "hungry" and yard.look[i] != "feast":
		feed_one(i)
	else:
		Haptics.tap()
		yard.pet(i)


# --- Um quadro ---------------------------------------------------------------------------------

func _on_state() -> void:
	if phase != "open":
		return
	yard.refresh()
	_refresh_buttons()
	if shop_spot >= 0:
		_show_offer()


func _refresh_buttons(recount: bool = true) -> void:
	if recount:
		_counts = [GameState.inventory.count(str(spec.feed)), yard.hungry().size(), yard.ready_spots().size()]
		_count_in = 0.15
	var stock := _counts[0]
	var hungry := _counts[1]
	var ready := _counts[2]
	var free := not balloon.visible or _anim.busy(balloon) and shop_spot < 0 and not _no_feed
	var calm := free and shop_spot < 0 and not _no_feed
	feed_button.set_shown(calm and (hungry > 0 or _scoop.is_finite()))
	feed_button.set_count(maxi(stock, 0), stock > 0)
	feed_button._icon = _bucket if stock > 0 else _bucket_empty
	basket_button.set_count(ready, ready > 0 and not fx.basket_filling())
	basket_button.set_shown(calm and not fx.basket_leaving() and (ready > 0 or fx.basket_filling()))
	basket_button.set_hollow(fx.basket_filling(), fx.basket_visible())
	basket_button.set_hot(ready > 0 and not fx.basket_filling() and not _sweeping)
	feed_button.set_hot(hungry > 0 and stock > 0 and ready == 0 and not _scoop.is_finite())


func _process(delta: float) -> void:
	if phase == "loading":
		_age += delta
		for k in LOADS:
			if not _todo.is_empty():
				_load_one()
		if _todo.is_empty() and _age >= APPROACH:
			_start()
		return
	if phase != "open":
		return
	_count_in -= delta
	_refresh_buttons(_count_in <= 0.0)
	back_button.position = _pill_place()
	_offer_hand(delta)


## Parou sem saber o que fazer: a mãozinha mostra o toque da vez (só nas primeiras vezes).
func _offer_hand(delta: float) -> void:
	# Um gesto por vez: com prêmio esperando na faixa, a mãozinha de lá aponta o Pegar.
	var gold := _strip() != null and _strip().state() in ["box", "prize"]
	if _press.is_finite() or balloon.visible or gold or _main != null and bool(_main.call("story_card_pending")):
		_idle = 0.0
		hand.rest()
		return
	_idle += delta
	if _idle < HAND_AFTER:
		hand.rest()
		return
	var known := GameState.progress.stat("queued:" + str(spec.recipe)) >= 3
	if basket_button.shown and yard.ready_spots().size() > 0:
		if GameState.progress.stat("produce:" + str(spec.product)) < 3:
			hand.tap(func() -> Vector2: return to_screen(yard.spots[yard.ready_spots()[0]].egg_point()) - global_position if not yard.ready_spots().is_empty() else Vector2.INF)
			return
	elif feed_button.shown and not known:
		hand.tap(func() -> Vector2: return feed_button.position + BUTTON / 2.0)
		return
	elif yard.order.is_empty():
		hand.tap(func() -> Vector2: return to_screen(yard.spots[0].position + Vector2(0, 6)) - global_position)
		return
	hand.rest()


# --- Casca: Mochila e faixa --------------------------------------------------------------------

func _strip() -> NextStep:
	var hud: Variant = _main.get("_hud") if _main != null else null
	return (hud as Hud).next_step if hud is Hud else null


func _bag_point() -> Vector2:
	var bag := _main.find_child("BagTab", true, false) as Button if _main != null else null
	var faces: Variant = _main.get("_faces") if _main != null else null
	if bag == null or not bag.is_visible_in_tree() or not faces is Dictionary:
		return Vector2.INF
	var face: NavTab = (faces as Dictionary).get(&"bag")
	return bag.global_position + face.icon_center() if face != null else Vector2.INF


func _bag_arrive() -> void:
	var faces: Variant = _main.get("_faces") if _main != null else null
	if faces is Dictionary and (faces as Dictionary).get(&"bag") != null:
		((faces as Dictionary).get(&"bag") as NavTab).reward_arrived()


## O pedido da faixa quer ovos? A conta dele espera o cesto chegar lá (igual à horta).
func _offer(items: Dictionary) -> void:
	var strip := _strip()
	if strip == null or Motion.reduced:
		return
	if fx.promised or strip.waiting_at().is_finite():
		fx.promised = true
		strip.wait_more(FarmHands.ASKER_WAIT)
		return
	for id: String in items:
		if int(items[id]) > 0 and strip.wants(id).is_finite():
			fx.promised = true
			strip.expect(FarmHands.ASKER_WAIT)
			return


func _exit_tree() -> void:
	_rest_room(false)
	if _current == self:
		_current = null


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and phase == "open":
		if balloon.visible:
			close_shop()
		else:
			close()
		get_viewport().set_input_as_handled()


## O punhado de milho acima do dedo (o dedo não tampa).
class Handful extends Node2D:
	const LIFT := Vector2(0, -40)
	const HEAP: Array[Vector2] = [Vector2(-13, 5), Vector2(-4, 8), Vector2(6, 7), Vector2(14, 4), Vector2(-9, -3), Vector2(1, -1), Vector2(10, -4), Vector2(-2, -10), Vector2(5, -11)]
	var _grain: Texture2D
	var _sway := 0.0

	func _init() -> void:
		visible = false
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_grain = load(PenHen.DIR + "grain.png")

	func hold(at: Vector2) -> void:
		_sway = clampf(_sway + (at.x + LIFT.x - position.x) * 0.02, -0.5, 0.5) if visible else 0.0
		position = at + LIFT
		visible = true

	func _process(delta: float) -> void:
		if visible:
			_sway = move_toward(_sway, 0.0, delta * 2.0)
			rotation = _sway

	func _draw() -> void:
		for i in HEAP.size():
			draw_set_transform(HEAP[i], i * 0.9)
			draw_texture_rect(_grain, Rect2(-6.5, -6.5, 13, 13 * _grain.get_size().y / _grain.get_size().x), false)


## Plaquinha de madeira em seta, com a casinha da vovó: a volta para o Sítio.
class BackSign extends Button:
	const SIZE := Vector2(127.0, 60.0)
	const PAPER := Vector2(86.0, 31.0)  # meio da parte vazia do papel
	const FONT_PX := 18

	var _art: Texture2D
	var _slide := 0.0  # 1 = ainda fora da tela, à esquerda

	func _init() -> void:
		custom_minimum_size = SIZE
		size = SIZE
		flat = true
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_art = load(PenHen.DIR + "sign_back.png") as Texture2D
		for state: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		Motion.press(self)

	## Entra deslizando da beirada, com um balancinho no fim.
	func arrive() -> void:
		if Motion.reduced:
			return
		_set_slide(1.0)
		create_tween().tween_method(_set_slide, 1.0, 0.0, 0.42).set_delay(0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _set_slide(value: float) -> void:
		_slide = value
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(-(SIZE.x + 24.0) * _slide, 0.0), -0.05 * _slide)
		draw_texture_rect(_art, Rect2(Vector2.ZERO, SIZE), false)
		var font := load(HomeUi.FONT) as Font
		var wide := font.get_string_size("Sítio", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX).x
		var base := PAPER.y + (font.get_ascent(FONT_PX) - font.get_descent(FONT_PX)) / 2.0
		draw_string(font, Vector2(PAPER.x - wide / 2.0, base), "Sítio", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, Palette.WOOD_INK)
