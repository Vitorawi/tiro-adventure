class_name FarmHands
extends Control
## As mãos na horta: gestos, os dois botões de canto (regador e cesto), o tempo que falta e a compra do próximo
## canteiro. Filho da `RoomView` que tem canteiros. Contrato em docs/plans/horta/JOGO.md; números do protótipo.

const SLOP := 9.0
## O primeiro toque só age depois disto (ou ao mexer/soltar): assim dois dedos (pinça) não colhem sem querer.
const HOLD_ACT := 0.09
const STEP := 10.0
const BUTTON := Vector2(64, 65)
const BUTTON_GAP := 9.0  # folga até a barra de abas
const SIDE := 8.0
const TAG_SECONDS := 2.0
const INK := Color("5a2c12")
const CREAM := Color("fff3dc")
const SPARK_EVERY := 0.8
## Desenhos da caixa de sementes: esperam o Sítio assentar na tela e entram um de cada vez.
const ART_WAIT := 0.6
const ART_GAP := 0.05
## Quanto a conta do pedido espera o cesto (s), contado de novo a cada canteiro colhido.
const ASKER_WAIT := 4.0

var room: RoomView
var fx: FarmFx
var can_button: CornerButton
var basket_button: CornerButton

var _tag: TimeTag
var _buy: Control
var _buy_price: Button
var _sweep := {}  # gesto começado num canteiro
var _swallow := false
var _dragging := ""  # "can" ou "basket": ferramenta levada pelo botão
var _auto := false  # "todos" em andamento
var _warned := false
var _album := false
var _idle := 0.0
var _art: Array[Texture2D] = []  # segura na memória o que já foi carregado
var _art_todo := PackedStringArray()
var _art_in := ART_WAIT


func setup(host: RoomView) -> void:
	room = host
	name = "FarmHands"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 4
	fx = FarmFx.new()
	fx.name = "FarmFx"
	add_child(fx)
	fx.basket_home = func() -> Vector2: return _screen_of(basket_button.home_center())
	fx.bag_point = _bag_point
	fx.bag_arrive = _bag_arrive
	fx.asker_point = func() -> Vector2:
		var strip := _strip()
		return strip.waiting_at() if strip != null else Vector2.INF
	fx.asker_arrive = func() -> void:
		var strip := _strip()
		if strip != null:
			strip.caught()
	can_button = CornerButton.new()
	can_button.name = "CanButton"
	can_button.setup("tool_blue", "can", Rect2(4, 11, 56, 43))
	add_child(can_button)
	basket_button = CornerButton.new()
	basket_button.name = "BasketButton"
	basket_button.setup("tool_gold", "basket", Rect2(9, 9, 46, 46))
	add_child(basket_button)
	can_button.tapped.connect(water_all)
	can_button.drag_began.connect(_tool_began.bind("can"))
	can_button.drag_moved.connect(_tool_moved)
	can_button.drag_ended.connect(_tool_ended)
	basket_button.tapped.connect(reap_all)
	basket_button.drag_began.connect(_tool_began.bind("basket"))
	basket_button.drag_moved.connect(_tool_moved)
	basket_button.drag_ended.connect(_tool_ended)
	_tag = TimeTag.new()
	_tag.name = "TimeTag"
	add_child(_tag)
	_build_buy()
	_reset_art()


# --- Gestos -------------------------------------------------------------------------------

## true = o gesto é da horta; a câmera não mexe.
func handle(event: InputEvent, blocked: bool) -> bool:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index != MOUSE_BUTTON_LEFT:
			return false
		if button.pressed:
			return _press(button.global_position, blocked)
		if _swallow:
			_swallow = false
			return true
		if not _sweep.is_empty():
			_release(true)
			return true
		return false
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if _swallow:
			return true
		if _sweep.is_empty():
			return false
		if blocked:
			_cancel()
			return true
		_move(motion.global_position)
		return true
	return false


func _press(point: Vector2, blocked: bool) -> bool:
	_swallow = false
	_cancel()
	_swallow = false
	if blocked:
		return false
	close_sale()
	if _auto or _dragging != "":
		_swallow = true
		return true
	if SeedBox.is_open_for(room):
		var box := SeedBox.current()
		var loose := hit(point, true)
		if loose < 0 or _is_sale(loose):
			box.close()
			_swallow = true
			return true
		var view := room.plot_view(loose)
		if GameState.plot_status(loose) == "empty" or (view != null and view.fresh):
			box.aim_at(loose)
			Haptics.tap()
			_swallow = true
			return true
	var index := hit(point, false)
	if index < 0 or not (_ripe(index) or _dry(index)):
		return false
	_sweep = {"p": point, "p0": point, "mode": "", "done": false, "far": 0.0, "pending": true, "age": 0.0}
	_warned = false
	fx.sweeping = true
	return true


func _move(point: Vector2) -> void:
	var previous: Vector2 = _sweep.p
	var distance := point.distance_to(previous)
	if distance <= 0.0:
		return
	_sweep.far = maxf(float(_sweep.far), point.distance_to(_sweep.p0))
	if bool(_sweep.pending):
		if float(_sweep.far) <= 6.0:
			return
		_commit()
		previous = _sweep.p0
		distance = point.distance_to(previous)
	var steps := maxi(1, ceili(distance / STEP))
	for i in range(1, steps + 1):
		_touch(previous.lerp(point, float(i) / steps))
		if _sweep.is_empty():
			return
	if str(_sweep.mode) == "water":
		fx.can_to(point)
	_brush(point, point.x - previous.x)
	if str(_sweep.mode) == "reap" and bool(_sweep.done) and randf() < 0.5:
		fx.trail_spark(point)
	_sweep.p = point


func _commit() -> void:
	_sweep.pending = false
	_touch(_sweep.p0)


## O primeiro canteiro tocado diz o que o gesto faz (colher ou regar).
func _touch(point: Vector2) -> void:
	var index := hit(point, false)
	if index < 0:
		return
	if str(_sweep.mode) == "" and (_ripe(index) or _dry(index)):
		_sweep.mode = "reap" if _ripe(index) else "water"
	if str(_sweep.mode) == "reap" and _ripe(index):
		if _reap(index):
			_sweep.done = true
	elif str(_sweep.mode) == "water":
		fx.can_to(point)
		if _dry(index):
			if float(_sweep.far) > 6.0 and not _album:
				_album = true
				GameState.begin_album_water_drag()
			_sweep.done = true
			_water(index, point)


func _release(acts: bool) -> void:
	if acts and bool(_sweep.pending):
		_commit()
	var sweep := _sweep
	_end_tools()
	if acts and not bool(sweep.done) and float(sweep.far) < SLOP:
		var index := hit(sweep.p0, true)
		if index >= 0 and GameState.plot_status(index) == "growing":
			look(index)


## Para o gesto sem agir mais (segundo dedo, sala fechada).
func _cancel() -> void:
	if _sweep.is_empty():
		return
	_swallow = true
	_end_tools()


func _end_tools() -> void:
	_sweep = {}
	fx.can_away()
	fx.gesture_ended()
	if _album:
		_album = false
		GameState.end_album_water_drag()


func _brush(point: Vector2, vx: float) -> void:
	var world := room.screen_to_world(point)
	for index: int in room.plot_indices():
		var view := room.plot_view(index)
		if view == null:
			continue
		var delta := (view.center - world) / PlotView.px
		if absf(delta.x) < 30.0 and absf(delta.y - 16.0) < 32.0 and int(view.layers().stage) > 0:
			view.kick(clampf(vx * 1.8, -80, 80))


## Canteiro sob o ponto da tela (−1 = nenhum): losango do protótipo, ou o corpo de uma planta alta.
func hit(point: Vector2, loose: bool) -> int:
	var world := room.screen_to_world(point)
	var best := -1
	var best_score := 1.22 if loose else 1.16
	var indices := room.plot_indices()
	for index: int in indices:
		var view := room.plot_view(index)
		if view == null or (GameState.plot_status(index) == "locked" and not _is_sale(index)):
			continue
		var delta := (world - view.center) / PlotView.px
		var score := absf(delta.x) / 46.0 + absf(delta.y) / 25.0
		if score < best_score:
			best_score = score
			best = index
	if best >= 0:
		return best
	for index: int in indices:
		var view := room.plot_view(index)
		if view != null and view.hit_plant(world):
			return index
	return -1


func _is_sale(index: int) -> bool:
	return GameState.plot_status(index) == "locked" and GameState.plot_can_buy(index) and index == GameState.unlocked_plots


func _ripe(index: int) -> bool:
	return GameState.plot_status(index) == "ready"


func _dry(index: int) -> bool:
	var view := room.plot_view(index)
	return GameState.water_error(index) == "" and (view == null or not view.fresh)


func _water(index: int, point: Vector2) -> void:
	var view := room.plot_view(index)
	if view != null:
		view.wet_from(room.screen_to_world(point))
	fx.can_pour(0.42)
	if room.water_plot(index) == "":
		Haptics.tap()


## Colhe um canteiro; um aviso só por gesto quando o depósito está cheio.
func _reap(index: int) -> bool:
	var error := GameState.harvest_error(index)
	if error != "":
		var view := room.plot_view(index)
		if view != null:
			view.shake()
		if not _warned:
			_warned = true
			Events.toast_requested.emit(error)
		return false
	if not room.harvest_plot(index):
		return false
	if SeedBox.is_open_for(room):
		SeedBox.current().close()  # colher é outra tarefa: a faixa volta e mostra a conta do pedido
	return true


# --- Botões: tocar faz em todos; arrastar leva a ferramenta -------------------------------

func _targets(water: bool) -> Array[int]:
	var result: Array[int] = []
	for index: int in room.plot_indices():
		if (_dry(index) if water else _ripe(index)):
			result.append(index)
	result.sort_custom(func(a: int, b: int) -> bool:
		var pa := room.plot_center(a)
		var pb := room.plot_center(b)
		return pa.y < pb.y if pa.y != pb.y else pa.x < pb.x)
	return result


func _plot_screen(index: int) -> Vector2:
	return room.world_to_screen(room.plot_center(index))


## Canteiros fora da tela: a câmera vai até eles antes.
func _show_plots(indices: Array[int]) -> void:
	var area := Rect2(room.global_position + Vector2(20, 130), Vector2(room.size.x - 40, _tabs_top() - 180.0))
	var middle := Vector2.ZERO
	var outside := false
	for index in indices:
		middle += room.plot_center(index)
		outside = outside or not area.has_point(_plot_screen(index))
	if outside:
		await room._bring_into_view(middle / indices.size(), true)


func water_all() -> void:
	var list := _targets(true)
	if list.is_empty():
		can_button.wiggle()
		return
	if _auto:
		return
	_auto = true
	close_sale()
	await _show_plots(list)
	if not is_inside_tree():
		return
	if Motion.reduced:
		for index in list:
			_water(index, _plot_screen(index))
		_auto = false
		return
	fx.can_to(_plot_screen(list[0]))
	await _wait(0.14)
	for index in list:
		if not _alive():
			break
		var point := _plot_screen(index)
		fx.can_to(point)
		await _wait(0.12)
		if not _alive():
			break
		if _dry(index):
			_water(index, point)
		await _wait(0.12 if list.size() > 5 else 0.19)
	if is_inside_tree():
		await _wait(0.33)
		fx.can_away()
	_auto = false


func reap_all() -> void:
	var list := _targets(false)
	if list.is_empty():
		basket_button.wiggle()
		return
	if _auto:
		return
	_auto = true
	_warned = false
	close_sale()
	await _show_plots(list)
	if not is_inside_tree():
		return
	for index in list:
		if not _alive():
			break
		if _ripe(index):
			_reap(index)
		if not Motion.reduced:
			fx.sweeping = true
			await _wait(0.11)
	fx.gesture_ended()
	_auto = false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _alive() -> bool:
	return is_inside_tree() and is_visible_in_tree()


func _lift() -> Vector2:
	return Vector2(0, -30) if DisplayServer.is_touchscreen_available() else Vector2.ZERO


func _tool_began(point: Vector2, kind: String) -> void:
	_dragging = kind
	_warned = false
	close_sale()
	fx.sweeping = true
	var at := point + _lift()
	if kind == "can":
		fx.can_to(at)
		_album = true
		GameState.begin_album_water_drag()
	else:
		fx.grab_basket(at)


func _tool_moved(from: Vector2, to: Vector2) -> void:
	var steps := maxi(1, ceili(to.distance_to(from) / STEP))
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps) + _lift()
		var index := hit(at, true)
		if _dragging == "can":
			fx.can_to(at)
			if index >= 0 and _dry(index):
				_water(index, at)
		elif _dragging == "basket":
			fx.basket_hold = at + Vector2(26, 10)
			if index >= 0 and _ripe(index):
				_reap(index)


func _tool_ended() -> void:
	if _dragging == "basket":
		fx.drop_basket()
	_dragging = ""
	_end_tools()


# --- Tempo que falta ------------------------------------------------------------------------

## Etiqueta com o tempo que falta, por 2 segundos.
func look(index: int) -> void:
	if GameState.plot_status(index) != "growing":
		return
	close_sale()
	_tag.index = index
	_tag.icon = Database.produce_texture(str(GameState.plot(index).crop))
	_tag.left = TAG_SECONDS
	_tag.visible = true
	_place_tag()
	if not Motion.reduced:
		FarmFx.keys(_tag, _tag, "scale", [Vector2.ZERO, Vector2.ONE * 1.2, Vector2.ONE * 0.94, Vector2.ONE], [0.0, 0.6, 0.82, 1.0], 0.24)
	var view := room.plot_view(index)
	if view != null:
		view.kick(randf_range(-120, 120))
	Haptics.tap()


static func clock_text(seconds: float) -> String:
	var s := maxi(1, int(floorf(maxf(1.0, seconds))))
	if s >= 3600:
		return "%dh %02d" % [s / 3600, (s / 60) % 60]
	return "%d:%02d" % [s / 60, s % 60]


func _place_tag() -> void:
	var index := _tag.index
	if GameState.plot_status(index) != "growing":
		_tag.left = 0.0
		return
	_tag.set_text(clock_text(float(GameState.plot(index).ready_at) - GameState.now()))
	var at := _plot_screen(index) - global_position
	_tag.position = Vector2(clampf(at.x - _tag.size.x / 2.0, 4.0, size.x - _tag.size.x - 4.0), at.y + 19.0 * room._zoom * PlotView.px)
	_tag.pivot_offset = _tag.size / 2.0


# --- Abrir mais um canteiro ------------------------------------------------------------------

func _build_buy() -> void:
	_buy = Control.new()
	_buy.name = "FarmBuy"
	_buy.mouse_filter = Control.MOUSE_FILTER_STOP
	_buy.size = Vector2(344, 66)
	_buy.visible = false
	add_child(_buy)
	_picture(_buy, FarmFx.tex("balloon"), Rect2(-8, -8, 360, 82))
	_picture(_buy, load("res://assets/sprites/areas/farm/horta/bed.png") as Texture2D, Rect2(8, 7, 82, 51.6))
	var title := Label.new()
	title.name = "Title"
	title.text = "Mais um canteiro"
	title.theme = HomeUi.theme(17, INK)
	title.position = Vector2(98, 2)
	title.size = Vector2(120, 62)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_constant_override("line_spacing", -2)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buy.add_child(title)
	_buy_price = StepCardUi.go_button("0", _buy_now, load(HomeUi.DIR + "delivery_coin.png") as Texture2D)
	_buy_price.name = "BuyPlotButton"
	_buy_price.set_meta("art_height", 50.0)
	_buy.add_child(_buy_price)
	_buy_price.position = Vector2(226, 8)
	_buy_price.size = Vector2(108, 50)


func _picture(host: Control, texture: Texture2D, rect: Rect2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_SCALE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result


## Topo do que a horta põe no rodapé da tela (balão de compra ou botões de canto; INF sem nada): o aviso fica acima.
func screen_top() -> float:
	if _buy.visible:
		return _buy.global_position.y
	if can_button.shown or basket_button.shown:
		return global_position.y + can_button.rest.y - 10.0
	return INF


func open_sale() -> void:
	var index := GameState.unlocked_plots
	if not _is_sale(index):
		return
	Haptics.tap()
	var view := room.plot_view(index)
	if view != null:
		view.bump_sign()
	(_buy_price.find_child("GoText", true, false) as Label).text = str(GameState.plot_cost(index))  # o botão tem moeda: o texto é do rótulo
	var rest := _buy_position()
	_buy.position = rest
	_buy.visible = true
	_buy.modulate.a = 1.0
	if not Motion.reduced:
		_buy.modulate.a = 0.0
		create_tween().tween_property(_buy, "modulate:a", 1.0, 0.18)
		FarmFx.keys(_buy, _buy, "position", [rest + Vector2(0, 26), rest + Vector2(0, -4), rest], [0.0, 0.7, 1.0], 0.26)


func close_sale() -> void:
	_buy.visible = false


func _buy_position() -> Vector2:
	return Vector2((size.x - _buy.size.x) / 2.0, _tabs_top() - global_position.y - 10.0 - _buy.size.y)


func _buy_now() -> void:
	var index := GameState.unlocked_plots
	if not _is_sale(index):
		close_sale()
		return
	var pack := index < int(Database.farm.week_extra_until)
	var cost := GameState.plot_cost(index)
	var reason := ""
	if GameState.coins < cost:
		reason = "Faltam %d moedas" % (cost - GameState.coins)
	elif pack:
		reason = GameState.buy_shop_item_error("week_plot")
	if reason != "":
		Motion.shake(_buy)
		Events.toast_requested.emit(reason)
		return
	var view := room.plot_view(index)
	var next := room.plot_view(index + 1)
	if view != null:
		view.sale_leave()
	if next != null:
		next.wait_sale(0.9)
	close_sale()
	reason = GameState.buy_shop_item("week_plot") if pack else GameState.buy_plot(index)
	if reason != "":
		Events.toast_requested.emit(reason)
		return
	Haptics.big()
	if view != null:
		view.refresh()
		view.drop_in()


# --- Desenhos carregados antes ---------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and room != null:
		_reset_art()


## O Sítio apareceu: prepara a lista. Sumiu (outra aba, outro mundo, minijogo): devolve a memória.
func _reset_art() -> void:
	_art.clear()
	_art_todo.clear()
	_art_in = ART_WAIT
	if not is_visible_in_tree():
		return
	_art_todo = SeedBox.art_paths()
	if GameState.has_upgrade("orchard"):
		_art_todo.append_array(OrchardBox.art_paths())
	for file in PlotView.SOW_ART:
		_art_todo.append(PlotView.AREA + file + ".png")
	for file in FarmFx.SOW_ART:
		_art_todo.append(FarmFx.UI + file + ".png")


## Um desenho por vez e nunca com o dedo na tela: a caixa abre e a semente cai sem carregar nada na hora.
func _load_art(delta: float) -> void:
	if _art_todo.is_empty():
		return
	_art_in -= delta
	if _art_in > 0.0 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_art_in = ART_GAP
	_art.append(load(_art_todo[0]) as Texture2D)
	_art_todo.remove_at(0)


# --- Um quadro -------------------------------------------------------------------------------

## Topo da barra de abas na tela.
func _tabs_top() -> float:
	var host := room.main_host()
	if host != null:
		var art := host.find_child("TabBarArt", true, false) as Control
		if art != null and art.is_visible_in_tree():
			return art.global_position.y
	return room.global_position.y + room.size.y - 82.0


func _screen_of(local: Vector2) -> Vector2:
	return global_position + local


func _bag_point() -> Vector2:
	var host := room.main_host()
	if host == null:
		return Vector2.INF
	var bag := host.find_child("BagTab", true, false) as Button
	var faces: Variant = host.get("_faces")
	if bag == null or not bag.is_visible_in_tree() or not faces is Dictionary:
		return Vector2.INF
	var face: NavTab = (faces as Dictionary).get(&"bag")
	return bag.global_position + face.icon_center() if face != null else Vector2.INF


## A faixa do topo, onde fala quem pediu.
func _strip() -> NextStep:
	var host := room.main_host()
	var hud: Variant = host.get("_hud") if host != null else null
	return (hud as Hud).next_step if hud is Hud else null


## O pedido à vista na faixa quer algo do que acabou de sair da terra? A conta dele espera o cesto chegar lá.
## Chame no mesmo quadro da colheita, antes de a faixa se redesenhar.
func offer(items: Dictionary) -> void:
	var strip := _strip()
	if strip == null:
		return
	if fx.promised or strip.waiting_at().is_finite():
		fx.promised = true  # já prometeu: colheu mais, e o cesto leva tudo de uma vez
		strip.wait_more(ASKER_WAIT)
		return
	for id: String in items:
		if int(items[id]) > 0 and strip.wants(id).is_finite():
			fx.promised = true
			strip.expect(ASKER_WAIT)
			return


## Uma animação longa (o Tiro cavando) segura a conta da faixa até o achado aparecer.
func hold_strip(seconds: float) -> void:
	var strip := _strip()
	if strip != null and not strip.waiting_at().is_finite():
		strip.expect(seconds)


func _bag_arrive() -> void:
	var host := room.main_host()
	var faces: Variant = host.get("_faces") if host != null else null
	if faces is Dictionary:
		var face: NavTab = (faces as Dictionary).get(&"bag")
		if face != null:
			face.reward_arrived()


func _process(delta: float) -> void:
	if room == null or not is_visible_in_tree():
		if not _sweep.is_empty():
			_cancel()
			_swallow = false
		if _dragging != "":
			_tool_ended()
		close_sale()
		_tag.visible = false
		_tag.left = 0.0
		return
	_load_art(delta)
	if not _sweep.is_empty():
		if room._is_pinching() or room.tray_dragging:
			_cancel()
		elif bool(_sweep.pending):
			_sweep.age = float(_sweep.age) + delta
			if float(_sweep.age) >= HOLD_ACT:
				_commit()
	var boxed := SeedBox.is_open_for(room)
	var filling := fx.basket_filling()
	var waterable := 0
	var ready: Array[int] = []
	var views: Array[PlotView] = []
	for index: int in room.plot_indices():
		var view := room.plot_view(index)
		if view == null:
			continue
		views.append(view)
		view.set_boxed(boxed)
		view.set_plus_hidden(filling)
		if _ripe(index):
			ready.append(index)
		elif _dry(index):
			waterable += 1
	_layout_buttons()
	var hidden := boxed or _buy.visible
	var holding_can := _dragging == "can"
	var sweeping := not _sweep.is_empty() or _dragging != ""
	can_button.set_count(waterable, waterable > 0 and not holding_can)
	basket_button.set_count(ready.size(), ready.size() > 0 and not filling)
	can_button.set_shown(not hidden and (waterable > 0 or holding_can or (_auto and fx.can_shown())))
	basket_button.set_shown(not hidden and not fx.basket_leaving() and (ready.size() > 0 or filling))
	basket_button.set_hollow(fx.basket_filling(), fx.basket_visible())
	basket_button.set_hot(ready.size() > 0 and not filling and not sweeping)
	can_button.set_hot(waterable > 0 and ready.is_empty() and not sweeping)
	if _buy.visible and not _is_sale(GameState.unlocked_plots):
		close_sale()
	if _tag.left > 0.0 and not boxed:
		_tag.left -= delta
		_place_tag()
	_tag.visible = _tag.left > 0.0 and not boxed
	_idle += delta
	if _idle > SPARK_EVERY:
		_idle = 0.0
		if not ready.is_empty() and not Motion.reduced:
			var pick: int = ready[randi() % ready.size()]
			fx.spark(_plot_screen(pick) + Vector2(randf_range(-28, 28), -randf_range(6, 36)))


func _layout_buttons() -> void:
	var top := _tabs_top() - global_position.y - BUTTON_GAP - BUTTON.y
	can_button.rest = Vector2(SIDE, top)
	basket_button.rest = Vector2(size.x - SIDE - BUTTON.x, top)
	# O botão de recentralizar fica acima do lugar do cesto.
	var recenter := room._recenter
	if recenter != null:
		var bottom := top - 8.0 - room.size.y
		recenter.offset_bottom = bottom
		recenter.offset_top = bottom - 44.0


## Regador ou cesto no canto: sobe só quando serve.
class CornerButton extends Control:
	signal tapped
	signal drag_began(point: Vector2)
	signal drag_moved(from: Vector2, to: Vector2)
	signal drag_ended

	const LOW := 112.0

	var rest := Vector2.ZERO
	var count := 0
	var shown := false
	var _base: Texture2D
	var _icon: Texture2D
	var _icon_rect: Rect2
	var _lift := 1.0  # 0 = no lugar, 1 = escondido atrás da barra
	var _badge := 0.0
	var _hot := false
	var _hollow := false
	var _icon_hidden := false
	var _down := false
	var _press := Vector2.INF
	var _last := Vector2.ZERO
	var _drag := false
	var _clock := 0.0
	var _wiggle := 1.0
	var _tween: Tween
	var _badge_tween: Tween

	func setup(base: String, icon: String, icon_rect: Rect2) -> void:
		_base = FarmFx.tex(base)
		_icon = FarmFx.tex(icon)
		_icon_rect = icon_rect
		size = FarmHands.BUTTON
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		visible = false

	func home_center() -> Vector2:
		return rest + size / 2.0

	func set_shown(on: bool) -> void:
		if on == shown:
			return
		shown = on
		if _tween != null:
			_tween.kill()
		if on:
			visible = true
		mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
		if Motion.reduced or not is_inside_tree():
			_lift = 0.0 if on else 1.0
			visible = on
			return
		_tween = create_tween()
		var step := _tween.tween_property(self, "_lift", 0.0 if on else 1.0, 0.42 if on else 0.3)
		step.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
		if not on:
			_tween.tween_callback(func() -> void: visible = false)

	func set_count(value: int, badge: bool) -> void:
		if value > 0:
			count = value
		var target := 1.0 if badge else 0.0
		if is_equal_approx(float(get_meta("badge", -1.0)), target):
			return
		set_meta("badge", target)
		if _badge_tween != null:
			_badge_tween.kill()
		if Motion.reduced or not is_inside_tree():
			_badge = target
			return
		_badge_tween = create_tween()
		_badge_tween.tween_property(self, "_badge", target, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func set_hot(on: bool) -> void:
		_hot = on

	## Cesto na mão ou enchendo: o botão fica só com o lugar (quem desenha o cesto é o `FarmFx`).
	func set_hollow(hollow: bool, icon_hidden: bool) -> void:
		_hollow = hollow
		_icon_hidden = icon_hidden

	func wiggle() -> void:
		if not Motion.reduced:
			_wiggle = 0.0
			create_tween().tween_property(self, "_wiggle", 1.0, 0.42)

	func _process(delta: float) -> void:
		if not visible:
			return
		_clock += delta
		position = rest + Vector2(0, _lift * LOW)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press = button.global_position
				_last = button.global_position
				_drag = false
				_down = true
			elif _press.is_finite():
				_down = false
				_press = Vector2.INF
				if _drag:
					_drag = false
					drag_ended.emit()
				elif get_global_rect().grow(6.0).has_point(button.global_position):
					tapped.emit()
			accept_event()
			return
		var motion := event as InputEventMouseMotion
		if motion != null and _press.is_finite() and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var at := motion.global_position
			if not _drag:
				if at.distance_to(_press) < FarmHands.SLOP:
					return
				_drag = true
				drag_began.emit(at)
			drag_moved.emit(_last, at)
			_last = at
			accept_event()

	func _draw() -> void:
		var phase := fmod(_clock, 1.15) / 1.15
		var lift := 0.0
		var grow := 0.92 if _down else 1.0
		if _hot and not Motion.reduced:
			# pulinho 0 → 28% → 55% parado
			var k := sin(clampf(phase / 0.55, 0.0, 1.0) * PI)
			lift = -5.0 * k
			grow *= 1.0 + 0.06 * k
		var angle := 0.0
		if _wiggle < 1.0:
			angle = sin(_wiggle * TAU * 1.5) * deg_to_rad(5.0)
			lift -= 7.0 * sin(_wiggle * PI)
		var middle := size / 2.0
		draw_set_transform_matrix(Transform2D(angle, Vector2.ONE * grow, 0.0, middle + Vector2(0, lift)) * Transform2D(0.0, -middle))
		if _hot:
			var alpha := 0.25 + 0.75 * (1.0 - cos(phase * TAU)) / 2.0
			draw_texture_rect(FarmFx.tex("tool_halo"), Rect2(-10, -10, 84, 85), false, Color(1, 1, 1, alpha))
		if not _hollow:
			draw_texture_rect(_base, Rect2(-6, -6, 76, 77), false)
		if not _icon_hidden:
			var natural := _icon.get_size()
			var fit := minf(_icon_rect.size.x / natural.x, _icon_rect.size.y / natural.y)
			draw_texture_rect(_icon, Rect2(_icon_rect.get_center() - natural * fit / 2.0, natural * fit), false)
		if _badge > 0.01 and count > 0:
			var font := load(HomeUi.FONT) as Font
			var text := str(count)
			var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var wide := maxf(25.0, text_w + 16.0)
			var center := Vector2(size.x + 6.0 - wide / 2.0, 4.5)
			draw_set_transform_matrix(Transform2D(angle, Vector2.ONE * grow * _badge, 0.0, middle + Vector2(0, lift)) * Transform2D(0.0, -middle) * Transform2D(0.0, center))
			var style := StyleBoxFlat.new()
			style.bg_color = FarmHands.INK
			style.border_color = FarmHands.CREAM
			style.set_border_width_all(2)
			style.set_corner_radius_all(13)
			draw_style_box(style, Rect2(-wide / 2.0, -12.5, wide, 25))
			draw_string(font, Vector2(-text_w / 2.0, font.get_ascent(14) - font.get_height(14) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffcf6b"))
		draw_set_transform_matrix(Transform2D.IDENTITY)


## Pílula marrom com o legume e o tempo que falta.
class TimeTag extends Control:
	var index := -1
	var icon: Texture2D
	var left := 0.0
	var text := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		z_index = 2
		visible = false

	func set_text(value: String) -> void:
		var font := load(HomeUi.FONT) as Font
		var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		size = Vector2(5.0 + 20.0 + 4.0 + width + 9.0 + 4.0, 26.0)
		if value != text:
			text = value
			queue_redraw()

	func _draw() -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = FarmHands.INK
		style.border_color = FarmHands.CREAM
		style.set_border_width_all(2)
		style.set_corner_radius_all(13)
		draw_style_box(style, Rect2(Vector2.ZERO, size))
		if icon != null:
			var natural := icon.get_size()
			var fit := 20.0 / maxf(natural.x, natural.y)
			draw_texture_rect(icon, Rect2(Vector2(7, 13) + Vector2(10, 0) - natural * fit / 2.0, natural * fit), false)
		var font := load(HomeUi.FONT) as Font
		draw_string(font, Vector2(31, 13.0 + font.get_ascent(15) - font.get_height(15) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, FarmHands.CREAM)
