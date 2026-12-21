extends SceneTree
## Primeira semana E10, com gestos no mapa, na entrega e em Cuidar.

var state: Node
var main: Node
var events: Node
var room: Control
var failures := 0
var screenshots := false


func _initialize() -> void:
	screenshots = "--screenshots" in OS.get_cmdline_user_args()
	Engine.max_fps = 60
	create_timer(90).timeout.connect(func() -> void:
		push_error("CART: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("CART: " + message)


func pause(seconds: float = 0.25) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	if not screenshots:
		return
	var toast := main.find_child("Toast", true, false) as Control
	var show_toast := toast.visible
	toast.hide()
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	toast.visible = show_toast
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/e10_cart")
	DirAccess.make_dir_recursive_absolute(folder)
	check(frame.save_png(folder.path_join("%dx%d_%s.png" % [frame.get_width(), frame.get_height(), name])) == OK, "captura " + name)


## Dia do teste (era o calendário antigo) -> capítulo da história em que o sistema abre: coop 4, Senta 5, lagoa 6,
## pomar 7, bolinha do quintal 9 e quintal 10 (a carroça abre no capítulo 4 e os pedidos são pratos). As variantes do quintal são escalonadas em memória por `week_play.days`.
const CHAPTER := {1: 1, 2: 5, 3: 6, 4: 7, 5: 9, 6: 10}
const STAGGER := {"ball": 1, "catch": 1, "fetch": 2, "run": 4, "squeak": 5, "lake": 6, "air": 6}


func day(number: int, hour: int = 9) -> void:
	state.call("dev_week_goto", number)
	state.call("dev_content_day", int(CHAPTER.get(number, 10)))
	var days: Dictionary = state.call("yard_rules").days
	# Este teste escalona as brincadeiras pelo dia: Corrida e Pega no ar! voltam a abrir por dia (hoje abrem por objeto).
	for gated: String in ["run", "air"]:
		(state.call("yard_rules").opens as Dictionary).erase(gated)
	for kind: String in STAGGER:
		days[kind] = state.call("content_day") if int(STAGGER[kind]) <= number else 99
	state.call("dev_week_hour", hour)
	state.call("update_week")


func hide_modals() -> void:
	for id: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(id)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func tap_point(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)


## A folha se refaz sozinha (LiveBox): o quadro vivo que tem `child`, não o que está saindo.
func _live_board(child: String) -> Node:
	for candidate: Node in main.find_children("CartBoard", "", true, false):
		if not candidate.is_queued_for_deletion() and candidate.find_child(child, true, false) != null:
			return candidate
	return main.find_child("CartBoard", true, false)


func tap(id: String, host: Node = null) -> void:
	var parent := main if host == null else host
	var button := parent.find_child(id, true, false) as Control
	check(button != null and button.is_visible_in_tree(), "controle " + id)
	if button != null:
		tap_point(button.get_global_rect().get_center())


func touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func gesture(overlay: Node, success: bool = true) -> void:
	var track := overlay.find_child("LessonTrack", true, false)
	var card: Dictionary = track.call("cards")[track.call("current_index")]
	var guard := 0
	while float(card.arrive) - float(track.get("time")) > 0.1 and guard < 400:
		track.call("tick", 0.05)
		guard += 1
	var kind := str(card.gesture)
	if not success:
		kind = "down" if kind != "down" else "up"
	var now := float(track.get("time"))
	var step := 0.0
	for points: PackedVector2Array in load("res://tests/helpers/gesture_samples.gd").call("strokes", kind):
		track.call("draw_stroke", points, now - 0.3 + step, now - 0.05 + step)
		step += 0.15


func cart_open() -> void:
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")


func stock(id: String) -> int:
	return state.get("inventory").count(id)


func coins() -> int:
	return int(state.get("coins"))


func run_farm_intro() -> void:
	day(1)
	var cloth: Dictionary = state.call("start_yard_round", "ball")
	check(not cloth.variant.fetch and not cloth.variant.squeak and not cloth.variant.lake, "dia 1: bolinha de pano no Quintal")
	state.call("cancel_yard_round", int(cloth.id))
	check(state.call("buy_shop_item", "week_plot") == "", "dia 1: canteiro pela banca da vovó")
	day(2, 12)
	check(state.call("buy_shop_item", "week_coop") == "", "dia 2: monta o galinheiro")
	check(state.call("plant", 8, "corn") == "", "planta milho no galinheiro")
	state.call("dev_finish_timers")
	check(not state.call("harvest", 8).is_empty(), "colhe o milho")
	state.call("dev_add_coins", 80)  # as duas galinhas se compram uma a uma: 30 + 50
	check(state.call("buy_animal", "chicken_white") == "" and state.call("buy_animal", "chicken_white") == "", "compra as duas galinhas")
	check(state.call("cook_many", "eggs", 2) == "", "o milho inicia um lote de ovos")
	state.call("dev_finish_timers")
	check(state.call("collect", "chicken_coop").get("egg") == 2, "recolhe ovos para encomenda")
	var inventory: Variant = state.get("inventory")
	inventory.add("apple_biscuit", 1)
	inventory.add("puppy_mash", 1)
	state.call("feed", "puppy_mash")
	check(state.call("start_trick_lesson", "sit") == "", "dia 2: abre aula com a vovó")
	var result: Dictionary
	for i in 10:
		result = state.call("trick_lesson_card", "sit", 2)
	check(result.get("level_up", false), "Senta aprendido na Aula")
	day(3)
	check(state.call("current_rod") == "bamboo_rod" and state.call("cast_error", "bait_worm", 1) == "", "dia 3: lagoa e vara de bambu")
	day(4)
	check(state.call("harvest_orchard", "apple") == "" and state.call("harvest_orchard", "banana") == "", "dia 4: colheita no pomar")
	check(state.call("yard_open", "run"), "dia 4: corrida no Quintal")


## Semente do Tiro em que o modelo sai nos pedidos de hoje (os três são sorteados por dia + semente).
func show_order(id: String) -> bool:
	for seed_value in range(1, 400):
		state.get("growth").taste_seed = seed_value
		if id in (state.call("cart_order_ids") as Array):
			return true
	return false


## Um prato que atende a linha do pedido, com as estrelas pedidas.
func dish_for(line: Dictionary, stars: int) -> String:
	var rules: Object = load("res://scripts/state/dish_rules.gd")
	for combo: Dictionary in rules.call("combinations", 11):
		var item: String = rules.call("make_id", str(combo.type), combo.ingredients, stars)
		if int(state.call("cart_line_stars", line, item)) > 0:
			return item
	return ""


func give_order(id: String, stars: int) -> void:
	var def: Dictionary = root.get_node("Database").get("progression").cart_catalog[id]
	for line: Dictionary in def.dishes:
		state.get("inventory").add(dish_for(line, stars), int(line.count))


func run_cart_rules() -> void:
	state.call("dev_content_day", 3)
	check(state.call("cart_order_ids").is_empty(), "sem pedidos no capítulo 3")
	check(state.call("buy_shop_item", "cart_ball") == "Continue a História", "compras fechadas no capítulo 3")
	day(5)
	check(show_order("cart_papinha"), "a papinha da vizinhança sai com alguma semente")
	var ids: Array = state.call("cart_order_ids")
	check(ids.size() == 3 and ids.has("cart_papinha"), "três pedidos no dia")
	var before := coins()
	check(state.call("fulfill_order", "cart_papinha") != "" and coins() == before, "sem prato preserva moedas")
	check(not state.call("bathe", true), "banho caprichado precisa de xampu")
	var inventory: Variant = state.get("inventory")
	inventory.add("puppy_mash", 1)
	var round_before: Dictionary = state.call("start_yard_round", "ball")
	check(round_before.variant.fetch and not round_before.variant.squeak, "sem empréstimo no dia 5")
	state.call("cancel_yard_round", int(round_before.id))
	check(state.call("cart_order_offer", "cart_papinha").get("tip") == 5, "Senta habilita gorjeta depois da aula")


func _run() -> void:
	if not screenshots:
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	events = root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("finish_fishing_tutorial")
	state.set("coins", 250)
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.6)
	hide_modals()
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await pause(1.0)
	hide_modals()
	for view: Node in get_nodes_in_group("room_views"):
		if view.get("room_id") == "farm":
			room = view as Control
	check(room != null, "Sítio pelo Mapa")
	if room == null:
		quit(1)
		return
	var cart := room.find_child("week_cart", true, false) as Sprite2D
	check(cart != null and not cart.visible, "carroça escondida no mapa antes do capítulo 4")
	if cart == null:
		quit(1)
		return
	run_farm_intro()
	run_cart_rules()
	check(cart.visible, "carroça aparece no portão")
	var cart_center := cart.transform * cart.get_rect().get_center()
	room.call("_tween_camera", cart_center, 0.79, 0.0)
	await pause()
	await shot("01_portao")
	hide_modals()
	room.call("close_tray")
	var art := cart.get_rect()
	var roof := cart.transform * (art.position + art.size * Vector2(0.5, 0.25))
	var board: Node
	var where: Vector2 = room.call("world_to_screen", roof)
	var motion := InputEventMouseMotion.new()
	motion.position = where
	motion.global_position = where
	root.push_input(motion, true)
	await process_frame
	for attempt in 3:
		hide_modals()
		tap_point(where)
		await pause(0.65)
		board = main.find_child("CartBoard", true, false)
		if board != null:
			break
	if board == null:
		print("CART MAP debug: point ", where, ", hover ", root.gui_get_hovered_control(), ", hit ", room.call("_hits", cart, roof - cart.position), ", cart ", cart.visible, ", active ", room.is_visible_in_tree())
	check(board != null, "toque na carroça abre a folha")
	if board == null:
		quit(1)
		return
	await shot("02_encomendas")
	# Pedido sem os pratos: no lugar do "Preparar" fica o Ir laranja, que leva ao fogão da Casa.
	var go_button := board.find_child("OrderGo", true, false) as Button
	check(go_button != null and go_button.text == "Ir", "pedido que falta prato mostra o Ir")
	var some_missing := ""
	for id: String in state.call("cart_order_ids"):
		if state.call("order_error", id) != "":
			some_missing = id
			break
	if some_missing != "":
		var target: Dictionary = load("res://scripts/ui/orders_ui.gd").call("_cart_target", state.call("cart_order_view", some_missing))
		check(str(target.get("world", "")) == "house", "Ir do pedido de prato vai para a Casa (fogão)")
	var before := coins()
	var egg_order := board.find_child("Order_cart_papinha", true, false)
	check(egg_order != null and egg_order.find_child("CartLine_0", true, false) != null, "o pedido mostra a linha do prato")
	tap("Order_cart_papinha", board)  # escolhe o pedido; a tábua de baixo entrega
	await pause()
	board = _live_board("DeliverOrder")
	tap("DeliverOrder", board)
	await pause()
	var overlay := main.get_node_or_null("CartTrick")
	check(overlay != null, "Entregar oferece Senta pela gorjeta")
	if overlay != null:
		await shot("03_gorjeta")
		tap("MealTrickAsk", overlay)
		await pause()
		gesture(overlay)
		await pause(1.15)
	check(coins() == before + 30 and stock("puppy_mash") == 0, "acertar paga 25 + 5 e baixa a papinha")
	before = coins()
	state.get("inventory").add("puppy_mash", 1)
	check(state.call("fulfill_order", "cart_papinha") == "Já entregue" and coins() == before and stock("puppy_mash") == 1, "recibo impede segunda entrega")
	var second := ""
	for id: String in state.call("cart_order_ids"):
		if id != "cart_papinha":
			second = id
			break
	check(state.call("fulfill_order", second) != "" and coins() == before, "sem os pratos o segundo pedido não entrega")
	give_order(second, 2)
	var def: Dictionary = root.get_node("Database").get("progression").cart_catalog[second]
	check(state.call("fulfill_order", second) == "" and coins() == before + roundi(float(def.coins) * 1.25), "duas estrelas pagam 25% a mais")
	await pause()
	board = main.find_child("CartBoard", true, false)
	if board == null:
		cart_open()
		await pause(0.5)
		board = main.find_child("CartBoard", true, false)
	check(board != null, "retorna ao quadro após o truque")
	if board == null:
		quit(1)
		return
	var offer: Dictionary = state.call("shop_pack", "cart_offer")
	var discounted: bool = offer.items.size() == 1 and int(offer.items.get("puppy_shampoo", 0)) == 1  # JSON dá 1.0
	var purchase := "Buy_cart_offer" if discounted else "Buy_cart_shampoo"
	var price := int(offer.price) if discounted else 30
	if discounted:
		check(board.find_child("Buy_cart_shampoo", true, false) == null, "oferta substitui o xampu a preço cheio")
	# Aba Comprar: o pacote escolhido vai para a tábua, que compra.
	tap("NotebookTab_buy", board)
	await pause()
	board = _live_board(purchase)
	var shampoo_button := board.find_child(purchase, true, false) as Control if board != null else null
	check(shampoo_button != null, "botão de compra no quadro da carroça")
	if shampoo_button == null:
		quit(1)
		return
	tap(purchase, board)
	await pause()
	board = _live_board("BuyItem")
	await shot("04_compras")
	before = coins()
	tap("BuyItem", board)
	await pause()
	check(coins() == before - price and stock("puppy_shampoo") == 1, "compra xampu pelo toque")
	check(state.call("buy_shop_item", "cart_bow") == "" and coins() == before - price - 45, "lacinho custa 45")
	check(state.call("equip", "yellow_bow") == "", "lacinho disponível para vestir no Caderninho")
	check(state.call("buy_shop_item", "cart_ball") == "" and stock("squeaky_ball") == 1 and coins() == before - price - 80, "bolinha custa 35 e entra na Mochila")
	check(state.call("buy_shop_item", "cart_ball") != "" and state.call("buy_shop_item", "cart_bow") != "", "acessórios só uma vez")
	var variant: Dictionary = state.call("start_yard_round", "ball")
	check(variant.variant.squeak and not variant.variant.lake, "Quintal usa a compra no dia 5")
	state.call("cancel_yard_round", int(variant.id))
	if not discounted:
		check(state.call("buy_shop_item", "cart_offer") == "", "compra oferta distinta do xampu")
	check(state.call("shop_daily_left", "cart_offer") == 0, "uma oferta com desconto por dia")
	check(state.call("buy_shop_item", "cart_offer") == "Volta amanhã", "oferta não vende duas vezes")
	var actual_stock := stock("puppy_shampoo")
	var ids_today: Array = state.call("cart_order_ids")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	check(state.call("cart_order_ids") == ids_today, "pedidos iguais após carregar")
	check(state.call("order_error", "cart_papinha") == "Já entregue" and state.call("shop_pack", "cart_offer") == offer and state.call("shop_daily_left", "cart_offer") == 0, "recibos e oferta persistem")
	check(state.get("progress").equipped.head == "yellow_bow" and stock("squeaky_ball") == 1, "compra e roupa persistem")
	var yesterday: int = state.call("cart_day")
	day(5, 23)
	state.call("dev_week_shift_hours", 7)  # o dia do Tiro vira às 6h (F02): 23h + 7 h
	check((state.call("cart_order_ids") as Array).size() == 3 and int(state.call("cart_day")) == yesterday + 1, "renova os três pedidos na virada civil")
	check(state.call("shop_daily_left", "cart_offer") == 1 and state.call("shop_pack", "cart_offer") != offer, "renova a oferta")
	check(state.call("buy_shop_item", "cart_offer", 1, yesterday) != "" and state.call("fulfill_order", (state.call("cart_order_ids") as Array)[0], {}, yesterday) != "", "interface antiga não compra nem entrega no novo dia")
	check(show_order("cart_fruit_snacks"), "os petiscos de fruta saem com alguma semente")
	give_order("cart_fruit_snacks", 1)
	before = coins()
	check(state.call("cart_order_offer", "cart_fruit_snacks").is_empty(), "cliente não oferece gesto desconhecido")
	check(state.call("fulfill_order", "cart_fruit_snacks") == "" and coins() == before + 55, "cliente recebe pedido mesmo sem aprender Dá a pata")
	day(6)  # a lagoa do Quintal vem depois da bolinha que apita, no quintal (capítulo 10)
	var lake: Dictionary = state.call("start_yard_round", "ball")
	check(lake.variant.lake and lake.variant.squeak, "lagoa abre no capítulo 6 e mantém a bolinha comprada")
	state.call("cancel_yard_round", int(lake.id))
	await pause(0.6)
	# A terceira encomenda da E11 abre Achado! antes de entrar no Quintal.
	hide_modals()
	load("res://scripts/ui/yard_play.gd").call("open")
	await pause(0.45)
	tap("YardBall")
	await pause(0.4)
	var yard := main.get_node_or_null("YardPlay")
	check(yard != null and yard.get("round_data").variant.squeak and yard.get("round_data").variant.lake, "Quintal abre com a bolinha comprada e a lagoa")
	if yard != null:
		await shot("08_quintal")
		tap("YardExit", yard)
		await pause()
	main.call("show_screen", &"pet")
	await pause(0.8)
	hide_modals()
	var pet := main.find_child("PetScreen", true, false)
	var animator: Node = pet.get("_animator")
	for tick in 60:
		if animator.get("_clip") == &"idle_breathe":
			break
		await pause(0.2)
	var bow := pet.find_child("PuppyBow", true, false) as Control
	check(bow != null and bow.is_visible_in_tree(), "lacinho aparece no filhote animado")
	await shot("05_lacinho")
	tap("CareButton")
	await pause()
	tap("Care_sponge")
	await pause()
	await shot("06_opcao_banho")
	var coat: int = state.get("growth").moments.get("coat", 0)
	state.get("dog").needs.hygiene = 10.0
	tap("BathShampoo")
	var bubbles := main.find_children("SoapBubble", "", true, false)
	check(not bubbles.is_empty(), "banho dispara bolhas")
	await pause(1.45)
	check(stock("puppy_shampoo") == actual_stock - 1, "um xampu consumido no banho")
	check(int(state.get("growth").moments.get("coat", 0)) == coat + 2, "banho caprichado dá dois momentos de Pelagem")
	check(animator.get("_clip") == &"bath", "reação Animaref do banho")
	await shot("07_banho")
	print("CART: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
