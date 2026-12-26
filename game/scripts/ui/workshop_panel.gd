class_name WorkshopPanel
extends KitchenPanel
## A oficina: a tela única de todas as estações de fazer coisas (bancada, ateliê, costura, moinho, queijaria e
## liquidificador), com a mesma casca, varal, caixa de cartões e régua da cozinha. Desenho em docs/plans/oficina_natureza.
##
## No meio, quem ajuda atrás da mesa e, ao lado, a ficha do projeto (`WorkshopSheet`): um quadradinho por tipo de coisa e UM
## botão com o próximo passo. Se falta uma peça que se faz aqui, o botão entra nela e volta sozinho ao projeto.
## Na mesa (`WorkshopBench`) a peça nasce a lápis e ganha cor. Regra única: lápis é o que falta, cor é o que já tem.
## Só mostra e chama o `GameState` (`cook_many`, `collect`).
##
## Nós para teste: `Order_<id>`, `Slot_<i>` (meta `state`), `Dish_<receita>` (metas `selected`, `ok`, `locked`),
## `DetailName`, `Ingredient_<item>` (metas `ok`, `have`), `QueueButton`, `MakeAllButton`, `BackProject`, `Station_<id>`, `CloseButton`.

const ART_DIR := "res://assets/sprites/ui/workshop/"
const SCENE := Vector2(1236, 1024)
const TABLE := 668.0  # beirada de trás da mesa na cena
const FRONT := 850.0  # beirada da frente
const FLOOR := 940.0  # onde a caixa começa a cobrir
const SHORT := {"sewing": "Costura"}
const PEOPLE := {"workbench": "bloblo", "mill": "bloblo", "dairy": "bloblo", "blender": "lais", "atelier": "artisan", "sewing": "nina"}
const HELLO: Array[String] = ["Oi!", "Vamos fazer?", "Capricha!"]

var trail: Array[String] = []  # projetos de que o escolhido é um pedaço
var wanted := 1  # quantos o projeto de cima pede

var _sheet := WorkshopSheet.new()
var _bench := WorkshopBench.new()
var _helper: TextureRect
var _table: TextureRect
var _floor := ColorRect.new()
var _helper_box := Rect2()
var _nod := 9.0
var _mesa := 290.0
var _front := 368.0
var _back_wait := 0
var _made_ranks: Dictionary = {}


static func art_of(item: String) -> Texture2D:
	if item == "":
		return null
	var own := "res://assets/sprites/ui/bag/item_%s.png" % item
	return load(own) as Texture2D if ResourceLoader.exists(own) else KitchenOrders.item_icon(item)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:  # peças da cozinha que a oficina não usa
		for node: Node in [_queue, _card, _pot, _pot_hit, _chef_hit, _shade, _skills]:
			if is_instance_valid(node) and node.get_parent() == null:
				node.free()


# --- Montagem ----------------------------------------------------------------------------

func _make() -> void:
	add_child(_anim)
	_group(_canvas, self, "Canvas")
	_group(_place, _canvas, "Place")
	_floor.name = "Floor"
	_floor.color = Color("6d3c1a")
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place.add_child(_floor)
	_bg = SeedBox.pic(_place, null, Rect2(), "Backdrop")
	_helper = SeedBox.pic(_place, null, Rect2(), "Helper")
	_table = SeedBox.pic(_place, null, Rect2(), "Table")
	for node: TextureRect in [_bg, _helper, _table]:
		node.stretch_mode = TextureRect.STRETCH_SCALE
	_helper.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(_helper, func() -> void:
		_nod = 0.0
		_say(HELLO.pick_random()))
	_group(_rail, _canvas, "Orders")
	_rail.picked.connect(pick_order)
	_sheet.name = "Recipe"
	_sheet.unit_pressed.connect(_tap_unit)
	_canvas.add_child(_sheet)
	_bench.name = "Queue"
	_bench.pressed.connect(_tap_slot)
	_bench.struck.connect(_on_struck)
	_canvas.add_child(_bench)
	_make_box()
	_pager.maker = func() -> PageCard: return WorkshopCard.new()
	_make_bar()
	_say_box = Balloon.new()
	_canvas.add_child(_say_box)
	_fx.name = "Air"
	_canvas.add_child(_fx)
	_ghost = SeedBox.pic(_canvas, null, Rect2(0, 0, 64, 60), "Ghost")
	_ghost.visible = false
	_dress_scene()


func _dress_scene() -> void:
	_bench.station = station_id
	var file := ART_DIR + "scene_%s.webp" % station_id
	var scene := load(file if ResourceLoader.exists(file) else ART_DIR + "scene_workbench.webp") as Texture2D
	_bg.texture = scene
	var strip := AtlasTexture.new()
	strip.atlas = scene
	strip.region = Rect2(0, TABLE - 4.0, SCENE.x, SCENE.y - TABLE + 4.0)
	_table.texture = strip
	_helper.texture = QuestArt.person(str(PEOPLE.get(station_id, "bloblo")))


## Estações deste mundo que a pessoa já tem: a régua passa de uma para a outra sem sair da tela.
func _stations() -> Array[String]:
	var result: Array[String] = []
	for object: Dictionary in Database.room(str(room.room_id)).get("objects", []):
		var id := str(object.get("station", ""))
		if id != "" and id != "stove" and id not in result and str(Database.stations.get(id, {}).get("kind", "")) != "animal" and GameState.has_upgrade(id):
			result.append(id)
	if station_id not in result:
		result.push_front(station_id)
	return result


func _tab_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: String in _stations():
		list.append({"id": id, "node": "Station_" + id, "text": str(SHORT.get(id, Database.stations[id].name)), "icon": ART_DIR + "disc_%s.png" % id})
	list.append({"id": "out", "node": "CloseButton", "text": "Sair", "icon": KDIR + "tab_out.png"})
	return list


## As habilidades moram na cozinha: o "Ver" do aviso sai da oficina e abre lá.
func go_skills(on: bool) -> void:
	if not on or closing:
		return
	close(true)
	RecipeBookUi.open_kitchen("skills")


func _mark_tabs() -> void:
	for id: String in _tabs:
		var chosen := id == station_id
		(_tabs[id].on as Control).visible = chosen
		(_tabs[id].off as Control).visible = not chosen
		var button := _tabs[id].button as Button
		button.set_meta("selected", chosen)
		# quantas coisas prontas esperam nas outras mesas
		var ready := 0
		if id != "out" and not chosen:
			ready = GameState.station(id).queue.filter(func(entry: Dictionary) -> bool: return float(entry.ready_at) <= GameState.now()).size()
		var badge := (_tabs[id].face as Control).get_node_or_null("Ready") as Panel
		if badge == null and ready > 0:
			badge = HomeUi.patch(_tabs[id].face as Control, Rect2(58, 0, 20, 20), Color("2b9946"), 10)
			badge.name = "Ready"
			HomeUi.text(badge, "", Rect2(0, 0, 20, 19), 13, Color.WHITE, INK, 0, "Text")
		if badge != null:
			badge.visible = ready > 0
			(badge.get_node("Text") as Label).text = str(ready)


func _on_tab(id: String) -> void:
	if _busy or closing or id == station_id:
		return
	Haptics.tap()
	if id == "out":
		close()
		return
	var step := 1.0 if _stations().find(id) > _stations().find(station_id) else -1.0
	station_id = id
	_run += 1
	_back_wait = 0
	trail.clear()
	selected = ""
	goal = ""
	_made_ranks.clear()
	_cached.clear()
	_read()
	_open_focus("")
	_dress_scene()
	_sync_few()
	_apply_layout()
	_refresh_everything(false)
	_mark_tabs()
	_pager.enter(0.05)
	_anim.run(&"swap", 320, func(p: float) -> void:
		_place.position.x = step * 70.0 * (1.0 - p)
		_place.modulate.a = 0.25 + 0.75 * p, HomeAnim.EASE_OUT)
	_anim.run(&"card", 320, func(p: float) -> void: _sheet.position.x = _card_x() + 200.0 * (1.0 - p), RISE)


# --- Medidas ------------------------------------------------------------------------------

func _sync_few() -> void:
	_few = _dishes().size() <= FEW


func _apply_layout() -> void:
	if closing or _bg == null or size.x < 1.0 or size.y < 1.0:
		return
	var zoom := minf(size.x / WIDE, size.y / MIN_TALL)
	_v = size / zoom
	_canvas.scale = Vector2.ONE * zoom
	_canvas.size = _v
	var cx := _v.x / 2.0
	var rows := 1 if _few else 2
	var box_h := 9.0 + rows * 107.0 + CardPager.TOP + (10.0 if _few else 22.0)
	_bar_y = _v.y - 78.0
	_box_y = _bar_y - box_h
	var stage := _box_y + 4.0
	var k := stage / FLOOR
	var kx := maxf(k, _v.x / SCENE.x)  # tela quase quadrada: a cena alarga um pouco, a mesa não sobe
	_mesa = stage - (FLOOR - TABLE) * k
	_front = stage - (FLOOR - FRONT) * k
	_queue_y = _mesa
	_place.size = _v
	_bg.size = SCENE * Vector2(kx, k)
	_bg.position = Vector2(clampf(cx - 82.0 - 594.0 * kx, _v.x - SCENE.x * kx, 0.0), stage - FLOOR * k)
	_table.size = Vector2(SCENE.x * kx, (SCENE.y - TABLE + 4.0) * k)
	_table.position = _bg.position + Vector2(0, (TABLE - 4.0) * k)
	_floor.position = Vector2(0, _table.position.y + _table.size.y - 2.0)
	_floor.size = Vector2(_v.x, maxf(0.0, _v.y - _floor.position.y))
	var top := 100.0 if not orders.is_empty() else 40.0
	var tall := clampf(_mesa - 78.0, 150.0, 226.0)
	var person := _helper.texture.get_size() if _helper.texture != null else Vector2(1, 1)
	_helper_box = Rect2(cx - 96.0 - tall * person.x / person.y / 2.0, _mesa + 14.0 - tall, tall * person.x / person.y, tall)
	_place_helper(0.0)
	_sheet.set_tall(clampf(_mesa - 4.0 - top, 176.0, 226.0))
	_sheet.position = Vector2(_card_x(), _mesa - 4.0 - _sheet.size.y)
	_bench.layout(_v.x, _mesa, _front)
	_rail.size = Vector2(_v.x, 98)
	_rail.queue_redraw()
	_place_box(box_h, 0.0)
	_bar_box.position = Vector2(0, _bar_y)
	_bar_art.size = Vector2(_v.x, 112)
	var count := _tabs.size()
	var gap := minf(104.0, (_v.x - 8.0) / count)
	var i := 0
	for id: String in _tabs:
		var button := _tabs[id].button as Control
		button.size.x = minf(TAB_W, gap)  # com muitas estações, cada toque fica só com a sua
		button.pivot_offset = button.size / 2.0
		button.position = Vector2(cx + (i - (count - 1) / 2.0) * gap - button.size.x / 2.0, 3)
		(_tabs[id].face as Control).position.x = (button.size.x - TAB_W) / 2.0
		i += 1
	_fx.size = _v
	_place_say()


func _place_box(box_h: float, _none: float) -> void:
	_box.position = Vector2(_v.x / 2.0 - 178.0, _box_y)
	_box.size = Vector2(356, box_h + 14.0)
	_wood.texture = SeedBox.art("box1" if _few else "box2")
	_wood.size = _box.size
	_chips.visible = false
	_pager.rows = 1 if _few else 2
	_pager.cols = 3
	_pager.card_size = WorkshopCard.BOX
	_pager.prefix = "Dish_"
	_pager.position = Vector2(9, 8)
	_pager.size = Vector2(338, CardPager.TOP + _pager.rows * 107.0 + 4.0)
	_pager.dots_y = _pager.size.y - 21.0
	_pager.layout()
	_empty_text.position = Vector2(20, 9)
	_empty_text.size = Vector2(316, _pager.size.y)


func _place_say() -> void:
	if _say_box == null or _say_box.label.text == "":
		return
	var plan := HomeText.fit(_say_box.label, _say_box.label.text, 138.0, [16, 15, 14] as Array[int], 2)
	var box := Vector2(float(plan.width) + 26.0, HomeText.height_of(int(plan.lines), int(plan.px)) + 12.0)
	_say_box.size = box
	_say_box.position = Vector2(clampf(_helper_box.get_center().x - box.x * 0.45, _v.x / 2.0 - 176.0, _v.x / 2.0 - 12.0 - box.x), maxf(98.0 if not orders.is_empty() else 14.0, _helper_box.position.y - box.y - 2.0))
	_say_box.pivot_offset = Vector2(box.x * 0.45, box.y + 8.0)
	_say_box.label.position = Vector2(13, 5)
	_say_box.label.size = box - Vector2(26, 12)
	_say_box.queue_redraw()


## A lição fala no balão de quem ajuda e fica à vista até a pessoa fazer. Uma resposta ao toque passa na frente por um
## instante e a frase volta em seguida (o guia chama a cada quadro).
func guide_say(text: String) -> void:
	if text == "":
		guide_hush()
		return
	if text == _guided and (_say_box.label.text == text or _say_box.modulate.a > 0.01):
		return
	_guided = text
	_anim.stop(&"say")
	_say_box.label.text = text
	_say_box.scale = Vector2.ONE
	_say_box.modulate.a = 1.0
	_place_say()


func guide_hush() -> void:
	if _guided != "" and _say_box.label.text == _guided:
		_say_box.modulate.a = 0.0
	_guided = ""


func _place_helper(delta: float) -> void:
	_nod += delta
	var bend := 0.0
	if not Motion.reduced:
		bend = sin(Time.get_ticks_msec() / 480.0) * 0.008
		if _nod < 0.5:
			bend -= absf(sin(_nod / 0.5 * PI * 2.0)) * 0.03
	_helper.size = _helper_box.size
	_helper.pivot_offset = Vector2(_helper_box.size.x / 2.0, _helper_box.size.y)
	_helper.position = _helper_box.position
	_helper.scale = Vector2(1.0 - bend * 0.5, 1.0 + bend)


func _arrive() -> void:
	if Motion.reduced:
		_arrived = true
		_pause_screens(true)
		return
	var down := _v.y - _box_y + 60.0
	_anim.run(&"arrive", 520, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void:
		_arrived = true
		_pause_screens(true))
	_anim.run(&"place", 300, func(p: float) -> void:
		modulate.a = minf(1.0, p * 1.5)
		_place.pivot_offset = Vector2(_v.x / 2.0, _mesa)
		_place.scale = Vector2.ONE * lerpf(1.12, 1.0, p), [0.2, 0.8, 0.3, 1.0])
	_anim.run(&"box", 420, func(p: float) -> void: _box.position.y = _box_y + down * (1.0 - p), RISE)
	_anim.run(&"bench", 260, func(p: float) -> void: _bench.modulate.a = p, HomeAnim.EASE_OUT, 160.0)
	_anim.run(&"card", 380, func(p: float) -> void: _sheet.position.x = _card_x() + 200.0 * (1.0 - p), RISE, 120.0)
	_anim.run(&"rail", 300, func(p: float) -> void: _rail.position.y = -110.0 * (1.0 - p), HomeAnim.EASE_OUT, 80.0)
	_anim.run(&"bar", 400, func(p: float) -> void: _bar_box.position.y = _bar_y + 130.0 * (1.0 - p), RISE, 90.0)
	_pager.enter(0.2)


func close(immediate: bool = false) -> void:
	var was := closing
	super(immediate)
	if not was and not immediate and not Motion.reduced and is_inside_tree():
		_anim.run(&"card", 220, func(p: float) -> void: _sheet.position.x = _card_x() + 200.0 * p, AWAY)


# --- Dados --------------------------------------------------------------------------------

func _read() -> void:
	_cached.clear()
	orders = WorkshopOrders.list(station_id)


func _needs(order: Dictionary) -> bool:
	return int(order.have) + WorkshopOrders.making(station_id, order) < int(order.need)


func _specific(_order: Dictionary) -> bool:
	return true


## O "Ir" de uma missão abre a receita certa; sem ele, o primeiro pedido, depois o que já dá para fazer.
func _open_focus(focus: String) -> void:
	var want := focus.trim_prefix("recipe:")
	trail.clear()
	wanted = 1
	if not _entry(want).is_empty():
		selected = want
	else:
		var list := _dishes()
		selected = str(list[0].id) if not list.is_empty() else ""
	goal = _goal_for(_entry(selected))


## Na ordem: o que pediram, o que dá para fazer, o que falta material e o trancado. Fica parada enquanto a pessoa mexe.
func _dishes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var index := 0
	for entry: Dictionary in _entries():
		index += 1
		var id := str(entry.id)
		if not _made_ranks.has(id):
			_made_ranks[id] = index + (4000 if bool(entry.locked) else (0 if not _wanted_by(entry).is_empty() else (1000 if _missing_items(entry).is_empty() else 2000)))
		result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(_made_ranks[str(a.id)]) < int(_made_ranks[str(b.id)]))
	return result


## Que parte do material já está à mão (0 a 1): é quanto do desenho a lápis já ganhou cor.
func part_of(entry: Dictionary) -> float:
	var have := 0
	var need := 0
	var inputs: Dictionary = entry.get("inputs", {})
	for item: String in inputs:
		need += int(inputs[item])
		have += mini(int(inputs[item]), GameState.inventory.count(item))
	return float(have) / maxf(1.0, need)


func _is_full() -> bool:
	return GameState.station(station_id).queue.size() >= GameState.station_slots(station_id)


func _has_ready() -> bool:
	return _bench.slots.any(func(slot: WorkshopBench.Slot) -> bool: return slot.state() == "ready")


# --- Atualização --------------------------------------------------------------------------

func flush() -> void:
	_dirty = false
	var had := not orders.is_empty()
	_read()
	if had == orders.is_empty():
		_apply_layout()  # o varal apareceu ou sumiu: a ficha muda de altura
	if goal != "" and (order_of(goal).is_empty() or not _needs(order_of(goal))):
		goal = _goal_for(_entry(selected))
	_refresh_everything(true)


func _refresh_everything(animate: bool) -> void:
	if _tabs.size() != _tab_list().size():
		_make_tabs()
		_apply_layout()
	_mark_tabs()
	_refresh_cards()
	_refresh_slots()
	_refresh_rail(animate)
	_refresh_card(animate)


func _refresh_rail(animate: bool) -> void:
	if _rail_wait > 0:
		return  # uma peça ainda está voando até o bilhete
	_rail.fill(orders, goal, {}, animate)


func _refresh_cards() -> void:
	var list: Array[Dictionary] = []
	for entry: Dictionary in _dishes():
		var asked := _wanted_by(entry)
		var can := _missing_items(entry).is_empty() and not bool(entry.locked)
		list.append({"id": str(entry.id), "icon": art_of(str(entry.output)), "name": str(entry.name), "part": part_of(entry), "can": can, "locked": bool(entry.locked),
			"count": GameState.inventory.count(str(entry.output)), "selected": str(entry.id) == selected, "face": KitchenOrders.face(str(asked.who)) if not asked.is_empty() else null})
	_pager.fill(list, _pager_key != station_id)
	_pager_key = station_id
	_empty_text.text = "Nada por aqui ainda" if list.is_empty() else ""


func _refresh_slots() -> void:
	var shown: Array[Dictionary] = []
	for info: Dictionary in _slot_states():
		if str(info.state) != "locked":
			shown.append(info)
		elif _upgrade_open(str(info.upgrade)):  # só a próxima vaga, e só quando já dá para comprar
			shown.append(info)
			break
		else:
			break
	if not shown.any(func(info: Dictionary) -> bool: return str(info.state) == "busy"):
		for info: Dictionary in shown:
			if str(info.state) == "queued":
				info["state"] = "busy"
				break
	var entry := _entry(selected)
	var ghost := {}
	if not entry.is_empty() and not bool(entry.locked):
		var can := GameState.cook_max(selected)
		ghost = {"icon": art_of(str(entry.output)), "count": maxi(1, mini(can, wanted)), "alpha": 0.7 if can > 0 else 0.42}
	var before := _bench.slots.size()
	_bench.fill(shown, ghost)
	if before != shown.size():
		_bench.layout(_v.x, _mesa, _front)


func _process(delta: float) -> void:
	if closing:
		return
	if not is_instance_valid(room) or not GameState.has_upgrade(station_id) or _selector_open():
		close(true)
		return
	if _arrived:
		_pause_screens(true)
	_place_helper(delta)
	_bench.advance(delta)
	if _dirty and not _busy:
		flush()
	_tick += delta
	if _tick < TICK:
		return
	_tick = 0.0
	for i in _bench.slots.size():
		if _bench.slots[i].state() in ["busy", "queued"] and _bench.slots[i].remaining() <= 0.0:
			_refresh_slots()
			_refresh_card(true)
			_fx.sparks(_bench.point(i), 9, 34.0)
			_nod = 0.0
			break


func _on_struck(point: Vector2, kind: String) -> void:
	if _nod > 0.5 and kind in ["hammer", "saw"]:
		_nod = 0.1
	if kind == "needle" or kind == "shuttle":
		return
	_fx.splash(point, Color("f3d9a4") if kind != "spoon" else Color("fffaf0"), 2)


# --- A ficha ------------------------------------------------------------------------------

func _refresh_card(animate: bool = false) -> void:
	_sheet.dress(_sheet_view(), animate)


func _sheet_view() -> Dictionary:
	var entry := _entry(selected)
	if entry.is_empty():
		return {"name": "Escolha um projeto"}
	var units: Array[Dictionary] = []
	var inputs: Dictionary = entry.get("inputs", {})
	for item: String in inputs:
		units.append({"id": item, "icon": art_of(item), "name": Database.item_name(item), "need": int(inputs[item]), "have": mini(int(inputs[item]), GameState.inventory.count(item))})
	var view := {"name": str(entry.name), "icon": art_of(str(entry.output)), "part": 0.0 if bool(entry.locked) else part_of(entry), "time": TimeText.short(int(entry.seconds)), "units": units}
	if not trail.is_empty():
		var up := _entry(trail.back())
		view["back"] = {"icon": art_of(str(up.output)), "part": part_of(up), "run": go_back}
	view.merge(_step(entry), true)
	return view


## O próximo passo deste projeto, num botão só.
func _step(entry: Dictionary) -> Dictionary:
	if bool(entry.locked):
		return {"main": {"text": "Como abrir", "kind": "go", "run": func() -> void: TaskHelp.open("recipe", selected)}}
	var missing := _missing_items(entry)
	if not missing.is_empty():
		var item := missing[0]
		var maker := maker_of(item)
		var title := Database.item_name(item).to_lower()
		if maker != "":
			var making := WorkshopOrders.making(station_id, {"food": {"items": [item]}})
			if making >= missing.count(item):
				return _when_full() if _has_ready() else {"main": {"text": "Fazendo " + title, "kind": "off", "run": _patience}}
			return {"main": {"text": "Fazer " + title, "kind": "go", "icon": art_of(item), "run": into.bind(item)}}
		return {"main": {"text": _way_text(item), "kind": "go", "icon": art_of(item), "run": fetch.bind(item)}}
	if _is_full():
		return _when_full()
	if str(entry.error) != "":
		return {"main": {"text": str(entry.error), "kind": "off", "run": func() -> void: _sheet.shake()}}
	var many := GameState.cook_max(selected)
	var now := clampi(wanted, 1, maxi(1, many))
	var verb := str(Database.stations[station_id].get("action_label", "Fazer"))
	if verb == "Cozinhar":
		verb = "Fazer"
	var tool := "saw" if station_id == "workbench" and str(entry.output) in WorkshopBench.SAWN else str(WorkshopBench.TOOLS.get(station_id, "spoon"))
	var step := {"gold": true, "main": {"text": verb if now == 1 else "%s %d" % [verb, now], "kind": "claim", "icon": KitchenFx.art(ART_DIR + "tool_%s.png" % tool), "run": make.bind(now)}}
	if many > now:
		step["side"] = {"text": "×%d" % many, "run": make.bind(many)}
	return step


func _when_full() -> Dictionary:
	if _has_ready():
		return {"main": {"text": "Pegar", "kind": "claim", "run": _collect}}
	return {"main": {"text": "Mesa cheia", "kind": "off", "run": _patience}}


func _patience() -> void:
	_sheet.shake()
	for i in _bench.slots.size():
		if _bench.slots[i].state() == "busy":
			_bench.hop(i)
			_say("Falta %s!" % TimeText.short(ceili(_bench.slots[i].remaining())))
			return


## Receita liberada desta mesma mesa que dá o item.
func maker_of(item: String) -> String:
	var id := WorkshopOrders.recipe_of(station_id, item)
	return id if id != "" and not _entry(id).is_empty() and not bool(_entry(id).locked) else ""


func _way_text(item: String) -> String:
	if Database.crops.has(item):
		return "Ir à horta"
	var place := str(_way(item).get("place", ""))
	return ("Comprar " if place.begins_with("shop") else "Buscar ") + Database.item_name(item).to_lower()


func _way(item: String) -> Dictionary:
	var inputs: Dictionary = _entry(selected).get("inputs", {})
	var help := TaskHelp.describe("item", item, int(inputs.get(item, 1)))
	var target: Dictionary = help.get("next_target", help.get("target", {}))
	return target if not target.is_empty() else {"screen": "tasks"}


## Leva aonde o material nasce.
func fetch(item: String) -> void:
	if Database.crops.has(item):
		super(item)
		return
	Places.go(_way(item))


func _tap_unit(item: String) -> void:
	if _busy:
		return
	Haptics.tap()
	if item not in _missing_items(_entry(selected)):
		_say(Database.item_name(item) + "!")
	elif bool(_entry(selected).locked):
		_say("Ainda não!")
	elif maker_of(item) != "":
		into(item)
	else:
		fetch(item)


## Entra no pedaço que falta (a tábua do caixote) e lembra de voltar.
func into(item: String) -> void:
	var left := _missing_items(_entry(selected)).count(item) - WorkshopOrders.making(station_id, {"food": {"items": [item]}})
	var maker := maker_of(item)
	trail.append(selected)
	_choose(maker, maxi(1, ceili(float(left) / maxf(1.0, float(Database.recipes[maker].get("qty", 1))))))
	_pager.show_id(maker)


func go_back() -> void:
	if trail.is_empty():
		return
	Haptics.tap()
	var up: String = trail.pop_back()
	_choose(up, 1)
	_pager.show_id(up)


func _choose(id: String, amount: int = 1) -> void:
	selected = id
	wanted = amount
	_back_wait += 1
	goal = _goal_for(_entry(id))
	_refresh_cards()
	_refresh_slots()
	_refresh_rail(false)
	_refresh_card(true)


func _on_card(id: String) -> void:
	if _busy:
		return
	Haptics.tap()
	var card := _pager.card(id)
	if bool(_entry(id).locked):
		card.wiggle()
	else:
		card.squash()
	if id != selected:
		trail.clear()
		_choose(id)


func pick_order(id: String) -> void:
	var order := order_of(id)
	if _busy or order.is_empty():
		return
	Haptics.tap()
	if KitchenOrders.ready(order):
		Places.go(order.go)
		close(true)
		return
	var target := str(order.focus).trim_prefix("recipe:")
	if _entry(target).is_empty():
		_say("Ainda vou aprender!")
		return
	trail.clear()
	_choose(target)
	goal = id
	_refresh_rail(false)
	_pager.show_id(target)
	_say(_for_whom(order).replace("para mim", "para o Tiro"))


# --- Fazer e pegar ------------------------------------------------------------------------

func make(count: int = 1) -> void:
	if _busy:
		return
	var entry := _entry(selected)
	if entry.is_empty():
		return
	var first := GameState.station(station_id).queue.size()
	var from := {}
	for item: String in entry.get("inputs", {}):
		from[item] = _sheet.unit_point(item)
	var error := GameState.cook_many(selected, clampi(count, 1, maxi(1, GameState.cook_max(selected))))
	if error != "":
		Events.toast_requested.emit(error)
		_sheet.shake()
		return
	Haptics.success()
	_nod = 0.0
	var made := GameState.station(station_id).queue.size() - first
	wanted = maxi(1, wanted - made)
	flush()
	for lot in made:
		_fly_in(entry, first + lot, from, lot * 0.16)
	if not trail.is_empty() and WorkshopOrders.making(station_id, {"food": {"items": [str(entry.output)]}}) >= _missing_items(_entry(trail.back())).count(str(entry.output)):
		_back_wait += 1
		var ticket := _back_wait
		get_tree().create_timer(0.15 if Motion.reduced else 0.85).timeout.connect(func() -> void:
			if not closing and ticket == _back_wait and not trail.is_empty():
				go_back())


## O material sai dos quadradinhos da ficha e cai no lugar da mesa.
func _fly_in(entry: Dictionary, index: int, from: Dictionary, delay: float) -> void:
	if index >= _bench.slots.size():
		return
	var slot := _bench.slots[index]
	var to := _bench.point(index)
	slot.held = true
	var pieces: Array[String] = []
	for item: String in entry.inputs:
		for i in mini(3, int(entry.inputs[item])):
			pieces.append(item)
	for i in pieces.size():
		var last := i == pieces.size() - 1
		_fx.toss(art_of(pieces[i]), from[pieces[i]], to, {"px": 34.0, "end": 0.7, "up": 34.0, "turn": 40.0, "ms": 340.0, "delay": delay + i * 0.05}, func() -> void:
			if is_instance_valid(slot) and last:
				slot.held = false
				_fx.puff(to, 34.0, -18.0)
				_refresh_slots())


func _tap_slot(index: int) -> void:
	if _busy:
		return
	var slot := _bench.slots[index]
	if slot.state() != "free":
		_bench.hop(index)
		Haptics.tap()
	match slot.state():
		"locked": _open_upgrade(str(slot.info.upgrade), slot)
		"busy": _say("Falta %s!" % slot.press_time())
		"queued": _say("Espera a vez!")
		"ready": _collect()
		"free": _say("Cabe mais um!")


## Recolhe o que está pronto: cada peça voa para o bilhete de quem pediu, para a ficha que espera por ela ou para a caixa.
func _collect() -> void:
	var done: Array[Dictionary] = []
	for i in _bench.slots.size():
		if _bench.slots[i].state() == "ready":
			done.append({"item": str(_bench.slots[i].info.output), "from": _bench.point(i)})
	var before := GameState.station(station_id).queue.size()
	var got := GameState.collect(station_id)
	if got.is_empty() and GameState.station(station_id).queue.size() == before:
		return  # sem espaço: o aviso do jogo já diz onde
	Haptics.success()
	_nod = 0.0
	var run := _run
	_read()
	for i in done.size():
		var info := done[i]
		var item := str(info.item)
		var icon := art_of(item)
		_fx.sparks(info.from, 7, 30.0)
		var target := ""
		for order: Dictionary in orders:
			if WorkshopOrders.serves(order, item):
				target = str(order.id)
				break
		var unit := _sheet.unit_point(item)
		if unit != Vector2.INF:
			_fx.toss(icon, info.from, unit, {"px": 64.0, "end": 0.55, "turn": 0.0, "up": 40.0, "ms": 430.0, "delay": i * 0.09}, _sheet.bump)
		elif target != "":
			_rail_wait += 1
			_fx.toss(icon, info.from, _rail.dish_point(target), {"px": 64.0, "end": 0.6, "turn": 0.0, "up": 30.0, "ms": 460.0, "delay": i * 0.09}, func() -> void:
				_rail_wait -= 1
				if run == _run:
					_refresh_rail(true)
					_fx.sparks(_rail.dish_point(target), 8, 30.0))
		else:
			_fx.toss(icon, info.from, Vector2(_v.x / 2.0, _box_y + 50.0), {"px": 64.0, "end": 0.6, "turn": 0.0, "up": 44.0, "ms": 420.0, "delay": i * 0.09})
	flush()
