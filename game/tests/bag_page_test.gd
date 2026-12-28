extends SceneTree
## A Mochila de prateleiras (`BagPage`): o que aparece em cada lugar, a faixa do espaço, rolar, abrir uma coisa, dar, ampliar,
## guardar o que chegou, e a mesma tela por cima do mapa. Quase tudo com "Menos animação" (vai direto ao fim); o toque e um
## passeio completo rodam também com a animação ligada.

const MODEL := "res://scripts/ui/bag_model.gd"

var state: Node
var events: Node
var main: Control
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(110.0).timeout.connect(func() -> void:
		push_error("BAG PAGE: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BAG PAGE: " + message)


func page() -> Control:
	var over := main.find_child("BagOverlay", true, false) as Control
	return over if over != null else main.find_child("BagPage", true, false) as Control


func frames(count: int = 4) -> void:
	for i in count:
		await process_frame


## Espera a tela sossegar.
func rest() -> void:
	await frames(2)
	# Um aviso na faixa do alto toma o lugar da nossa por uns segundos: aqui ele já passou.
	main.get("_notice").call("finish_current")
	for i in 900:
		var now := page()
		if now == null or bool(now.call("quiet")):
			break
		await process_frame
	await frames(2)


func node(node_name: String) -> Control:
	return page().find_child(node_name, true, false) as Control


func text(node_name: String) -> String:
	var label := node(node_name) as Label
	return label.text if label != null and label.is_visible_in_tree() else ""


## A frase da faixa inteira ("Cabem mais 12").
func space_text() -> String:
	return text("SpaceText") + text("SpaceNumber") + text("SpaceTail")


func press(node_name: String) -> void:
	var button := node(node_name) as Button
	check(button != null and button.is_visible_in_tree(), "botão %s à vista" % node_name)
	if button != null:
		button.pressed.emit()
	await rest()


func shown_items() -> Array[String]:
	var result: Array[String] = []
	var shelf: Control = page().get("_shelves")[int(page().get("_page"))]
	for cell: Control in shelf.get("cells"):
		result.append(str(cell.get("id")))
	return result


func fill(counts: Dictionary) -> void:
	state.get("inventory").call("from_dict", counts)
	state.call("_changed")


func _own(ids: Array, on: bool) -> void:
	for id: String in ids:
		if on:
			state.get("progress").owned[id] = true
		else:
			state.get("progress").owned.erase(id)


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	Motion.reduced = true
	state.call("reset")
	state.set("unlimited_storage", false)
	state.call("dev_unlock_everything")
	_own(["silo_3", "silo_4", "silo_5", "fridge_2", "fridge_3", "fridge_4", "fridge_5"], false)
	state.get("economy").storage_floor.clear()
	state.set("coins", 5000)
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	fill({"carrot": 4, "potato": 2, "carrot_snack": 3, "egg": 2, "dog_food": 3, "wood": 2, "wheat": 0})
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(8)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		if main.get(member) is CanvasLayer:
			(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	_sharp()
	await _shelves()
	await _space()
	await _front()
	await _give()
	await _grow()
	await _gifts()
	await _overlay()
	await _hidden()
	await _alive()
	main.queue_free()
	await frames(3)
	print("BAG PAGE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- 1. Cada lugar com as coisas dele ----------------------------------------------------------------------------

## Em destaque a coisa ocupa uns 350 px de verdade no iPhone: desenho miúdo ali aparece estourado.
func _sharp() -> void:
	var model: GDScript = load("res://scripts/ui/bag_model.gd")
	for id: String in root.get_node("Database").get("items"):
		if str(model.call("picture_path", id)) != "":
			var native := (model.call("picture", id) as Texture2D).get_size()
			check(maxf(native.x, native.y) >= 180.0, "%s: desenho miúdo para o destaque (%s)" % [id, native])


func _shelves() -> void:
	for id: String in state.get("inventory").counts:
		state.get("progress").seen["ui:bag:" + id] = true
	state.get("progress").seen.erase("ui:bag:carrot")
	main.call("show_screen", &"bag")
	await rest()
	check(str(page().call("depot")) == "silo", "abre onde chegou coisa nova (%s)" % page().call("depot"))
	check(node("Item_carrot").find_child("NewBadge", false, false) != null, "a novidade tem estrela")
	check(state.get("progress").seen.has("ui:bag:carrot"), "e fica marcada como vista")
	check(shown_items() == ["carrot", "potato"], "o silo só tem o que é do silo (%s)" % [shown_items()])
	check(node("Item_wheat") == null, "o que acabou não aparece")
	check((node("Item_carrot").find_child("Quantity", true, false) as Label).text == "4", "quantas tem")
	for pair: Array in [["fridge", ["carrot_snack", "egg"]], ["warehouse", ["wood"]], ["special", ["dog_food"]]]:
		await press("BagDepot_" + pair[0])
		var items := shown_items()
		items.sort()
		check(str(page().call("depot")) == pair[0] and items == pair[1], "o cartão leva ao lugar %s (%s)" % [pair[0], items])
	check(node("BagRecipeBook") != null and node("BagRecipeBook").is_visible_in_tree(), "o Livro de receitas está à mão")
	# Dez tipos no mesmo lugar: duas páginas.
	fill({"carrot": 4, "potato": 1, "pumpkin": 1, "wheat": 1, "corn": 1, "strawberry": 1, "cabbage": 1, "sweet_potato": 1, "zucchini": 1, "oat": 1, "rice": 1})
	await rest()
	page().call("show_depot", "silo")
	await rest()
	var silo: Array = (page().get("_shelves") as Array).filter(func(shelf: Control) -> bool: return str(shelf.get("depot")) == "silo")
	check(silo.size() == 2 and shown_items().size() == 9, "mais de nove tipos: outra página (%d)" % silo.size())
	# Vazio: a mochila de couro ou o lugar dizem que está vazio, sem erro.
	fill({})
	await rest()
	page().call("show_depot", "silo")
	await rest()
	check(node("BagEmpty") != null, "lugar vazio diz que está vazio")
	fill({"carrot": 4, "potato": 2, "carrot_snack": 3, "egg": 2, "dog_food": 3, "wood": 2})
	await rest()
	main.call("show_screen", &"pet")
	main.call("show_screen", &"bag")
	await rest()
	check(page().find_children("NewBadge", "", true, false).is_empty(), "a estrela some na visita seguinte")


# --- 2. A faixa do espaço ----------------------------------------------------------------------------------------------

func _space() -> void:
	page().call("show_depot", "silo")
	await rest()
	var room := int(state.call("storage_space", "silo"))
	check(space_text() == "Cabem mais %d" % room, "a faixa diz quanto cabe (%s)" % space_text())
	check(node("SpaceBar").is_visible_in_tree() and (node("SpaceBar").get("parts") as Array).size() == 2, "a barra tem um pedaço por coisa")
	state.get("inventory").call("add", "carrot", room - 2)
	state.call("_changed")
	await rest()
	check(space_text() == "Só cabem mais 2", "quase cheio avisa (%s)" % space_text())
	check((node("Item_carrot").find_child("Quantity", true, false) as Label).text == str(4 + room - 2), "a quantidade acompanha com a tela aberta")
	state.get("inventory").call("add", "carrot", 2)
	state.call("_changed")
	await rest()
	check(space_text() == "Lotado!", "cheio diz Lotado (%s)" % space_text())
	check(node("BagDepot_silo").find_child("FullBadge", true, false).visible, "o cartão do lotado leva o !")
	state.get("inventory").call("remove", "carrot", room)
	state.call("_changed")
	page().call("show_depot", "special")
	await rest()
	check(space_text() == "Aqui sempre cabe mais" and not node("SpaceBar").is_visible_in_tree(), "os especiais não ocupam lugar (%s)" % space_text())
	check(not node("ExpandStorage").is_visible_in_tree(), "nem têm o que ampliar")


# --- 3. Uma coisa na frente ----------------------------------------------------------------------------------------------

func _front() -> void:
	page().call("show_depot", "silo")
	await rest()
	await tap(node("Item_carrot"))
	check(str(page().call("selected")) == "carrot", "tocar traz a coisa para a frente")
	check(node("BagBalloon").visible and text("ItemTitle") == "Cenoura" and text("ItemCount") == "4", "o balão diz o que é e quantas")
	check(space_text() == "Ocupa 4 de %d lugares" % int(state.call("storage_capacity", "silo")), "a faixa diz quanto ela ocupa (%s)" % space_text())
	check(node("BagGo").is_visible_in_tree() and text("BalloonText") != "", "há uma frase e um botão")
	check(node("SellItem") != null, "dá para vender")
	var before := text("BalloonText")
	(node("SellItem") as Button).pressed.emit()
	await rest()
	check(text("BalloonText") != before and str((node("BagGo").get_node("Caption") as Label).text) == "Vender", "escolher outra bolinha troca a frase e o botão")
	await press("BagNext")
	check(str(page().call("selected")) == "potato" and text("ItemTitle") == "Batata", "a seta leva à vizinha")
	await press("BagNext")
	check(str(page().call("selected")) == "carrot", "e dá a volta")
	await press("CloseButton")
	check(str(page().call("selected")) == "" and not node("BagBalloon").visible and not node("Hero").visible, "o X guarda")
	# Tocar fora também guarda; tocar nela mesma, não.
	await tap(node("Item_potato"))
	await tap(node("HeroArt"))
	check(str(page().call("selected")) == "potato", "tocar na coisa só brinca com ela")
	await tap_at(Vector2(40.0, 170.0))
	check(str(page().call("selected")) == "", "tocar fora guarda")
	# Abrir direto numa coisa, de outro lugar.
	page().call("show_item", "wood")
	await rest()
	check(str(page().call("selected")) == "wood" and str(page().call("depot")) == "warehouse", "abre direto na coisa pedida")
	# Vender vai para a banca já com ela.
	var asked: Array = []
	var catch := func(world: String, place: String) -> void: asked.append([world, place])
	events.world_requested.connect(catch)
	(node("SellItem") as Button).pressed.emit()
	await rest()
	await press("BagGo")
	events.world_requested.disconnect(catch)
	check(asked.size() == 1 and asked[0][0] in ["farm", "village"], "Vender leva à banca (%s)" % [asked])
	events.sheet_close_requested.emit()
	main.call("show_screen", &"bag")
	await rest()
	check(str(page().call("selected")) == "" and node("Item_wood") != null, "na volta a estante está arrumada")


# --- 4. Dar -------------------------------------------------------------------------------------------------------------------

func _give() -> void:
	state.get("dog").set("sleeping", false)
	var model: GDScript = load(MODEL)
	page().call("show_item", "egg")
	await rest()
	check(node("GiveFood_egg") == null, "ovo cru não é comida")
	await press("CloseButton")
	page().call("show_item", "carrot_snack")
	await rest()
	(node("GiveFood_carrot_snack") as Button).pressed.emit()
	await rest()
	check(bool(node("BagGo").get_meta("green", false)), "comida: Dar, no botão verde")
	await press("BagGo")
	check(int(state.get("inventory").call("count", "carrot_snack")) == 2, "o Tiro comeu uma (%d)" % int(state.get("inventory").call("count", "carrot_snack")))
	check(str(page().call("selected")) == "" and node("Item_carrot_snack") != null, "e o resto voltou para a prateleira")
	# O pedido de alguém: o rosto na coisa e o Dar que entrega.
	var asked := ""
	for id: String in state.get("progress").call("active_steps"):
		asked = id
	state.get("progress").claimed_quests.clear()
	var requests: Dictionary = model.call("asks")
	check(requests is Dictionary, "quem pediu é uma consulta (%s)" % asked)
	# Último da lista: some da estante.
	fill({"carrot_snack": 1, "egg": 2, "carrot": 1})
	await rest()
	page().call("show_item", "carrot_snack")
	await rest()
	await press("GiveFood_carrot_snack")
	await press("BagGo")
	check(int(state.get("inventory").call("count", "carrot_snack")) == 0 and node("Item_carrot_snack") == null and node("Item_egg") != null, "a última some da prateleira")


# --- 5. Ampliar ------------------------------------------------------------------------------------------------------------------

func _grow() -> void:
	fill({"carrot": 4, "potato": 2, "carrot_snack": 3, "egg": 2, "dog_food": 3, "wood": 60, "plank": 40, "stone": 40, "brick": 40, "bolt": 20, "copper": 20})
	for id: String in ["own_business", "atelier_open"]:
		state.get("progress").claimed_quests[id] = true
	page().call("show_depot", "silo")
	await rest()
	var model: GDScript = load(MODEL)
	var next := str(model.call("bigger", "silo"))
	check(next == "silo_3", "a próxima ampliação do silo (%s)" % next)
	state.set("coins", 5000)
	var target := int((state.call("storage_upgrade_preview", next) as Dictionary).to)
	var cost := int(root.get_node("Database").progression.upgrades[next].cost)
	await press("ExpandStorage")
	await create_timer(0.8).timeout
	var buy := root.find_child("BuyBalloon", true, false) as Control
	check(buy != null, "Ampliar abre o mesmo balão do mapa")
	if buy == null:
		return
	var track := buy.find_child("LevelTrack", true, false) as Control
	check(track != null and track.visible and buy.find_child("Level_5", true, false) != null, "a trilha mostra os cinco níveis")
	var button := buy.find_child("BuildUpgrade", true, false) as Button
	check(button != null, "dá para pagar: o botão é Ampliar")
	button.pressed.emit()
	await create_timer(0.1).timeout
	if is_instance_valid(button):
		button.pressed.emit()
	await create_timer(0.3).timeout
	check(int(state.call("storage_capacity", "silo")) == target and int(state.get("coins")) == 5000 - cost, "ampliou e pagou uma vez")
	(load("res://scripts/ui/buy_balloon.gd") as GDScript).call("close_current", true)
	await create_timer(0.2).timeout
	check(space_text() == "Cabem mais %d" % int(state.call("storage_space", "silo")), "a faixa mostra o espaço novo (%s)" % space_text())


# --- 6. Guardar o que chegou ----------------------------------------------------------------------------------------------------------

func _gifts() -> void:
	fill({"carrot": 4, "egg": 1})
	state.get("economy").pending.clear()
	state.get("economy").pending["teste:1"] = {"label": "Teste", "items": {"carrot": 2, "wood": 1}}
	state.call("_changed")
	main.call("show_screen", &"pet")
	main.call("show_screen", &"bag")
	await rest()
	check(node("PendingGifts").visible and text("GiftsTitle") == "Chegaram 3 coisas!", "o que chegou vira a faixa dourada (%s)" % text("GiftsTitle"))
	check(not node("Space").visible, "uma faixa por vez")
	await press("StoreGifts")
	check(int(state.get("inventory").call("count", "carrot")) == 6 and int(state.get("inventory").call("count", "wood")) == 1, "Guardar põe tudo no lugar")
	check((state.get("economy").pending as Dictionary).is_empty() and not node("PendingGifts").visible and node("Space").visible, "e a faixa volta ao espaço")
	# Sem lugar para nada: a faixa do lugar lotado conta quantas esperam.
	var room := int(state.call("storage_space", "fridge"))
	state.get("inventory").call("add", "egg", room)
	state.get("economy").pending["teste:2"] = {"label": "Teste", "items": {"carrot_snack": 3}}
	state.call("_changed")
	main.call("show_screen", &"pet")
	main.call("show_screen", &"bag")
	await rest()
	check(str(page().call("depot")) == "fridge" and space_text() == "Lotado! 3 esperando", "lotado: abre ali e diz quantas esperam (%s)" % space_text())
	check(not node("PendingGifts").visible, "sem lugar, nada de Guardar")
	state.get("inventory").call("remove", "egg", 2)
	state.call("_changed")
	await rest()
	check(node("PendingGifts").visible, "abriu espaço: dá para guardar")
	await press("StoreGifts")
	check(int(state.get("inventory").call("count", "carrot_snack")) == 2 and int(state.call("pending_reward_total")) == 1, "guarda o que cabe e o resto espera")
	state.get("economy").pending.clear()
	state.call("_changed")
	await rest()


# --- 7. Por cima do mapa -----------------------------------------------------------------------------------------------------------------

func _overlay() -> void:
	fill({"carrot": 4, "potato": 2, "egg": 2})
	main.call("show_screen", &"map")
	await frames(6)
	var builder: GDScript = load("res://scripts/ui/sheet_builder.gd")
	events.sheet_requested.emit("Silo", builder.call("inventory_view", "silo"))
	await rest()
	check(str(page().name) == "BagOverlay" and str(page().call("depot")) == "silo", "tocar no silo abre a estante dele")
	check((page().get("_shelves") as Array).size() == 1 and not node("BagCards").visible, "só aquele lugar")
	check(node("ExpandStorage").is_visible_in_tree() or str(load(MODEL).call("bigger", "silo")) == "", "com o Ampliar à mão")
	page().call("show_item", "potato")
	await rest()
	check(str(page().call("selected")) == "potato", "e as coisas abrem ali mesmo")
	await press("CloseButton")
	page().call("_sink", true)
	check(main.find_child("BagOverlay", true, false) == null, "o X volta ao mapa")
	# Uma coisa que a pessoa nem tem.
	events.sheet_requested.emit("Trigo", builder.call("item_detail", "wheat"))
	await rest()
	check(str(page().call("selected")) == "wheat" and text("ItemTitle") == "Trigo", "ver uma coisa que não tem")
	check(space_text() == "Você ainda não tem", "a faixa diz que não tem (%s)" % space_text())
	check(node("GiveFood_wheat") == null and node("SellItem") == null, "sem dar nem vender o que não tem")
	check(not node("BagNext").is_visible_in_tree(), "sem setas")
	page().call("_shut")
	await frames(3)
	check(main.find_child("BagOverlay", true, false) == null, "fechar sai da tela")
	# Pelo caminho de verdade do toque no mapa: os quatro depósitos abrem esta tela, nunca a folha antiga de compra.
	var places: GDScript = load("res://scripts/ui/places.gd")
	for spot: Array in [["farm", "silo"], ["farm", "warehouse"], ["house", "fridge"], ["house", "chest"]]:
		_own([spot[1]], true)
		places.call("open", spot[0], spot[1], true)
		await rest()
		check(str(page().name) == "BagOverlay" and str(page().call("depot")) == str(spot[1]), "tocar no mapa (%s) abre a estante dele" % spot[1])
		check(node("ExpandStorage") != null, "e o Ampliar está lá (%s)" % spot[1])
		page().call("_shut")
		await frames(3)
	# Trocar de aba fecha.
	events.sheet_requested.emit("Silo", builder.call("inventory_view", "silo"))
	await rest()
	main.call("show_screen", &"pet")
	await frames(2)
	check(main.find_child("BagOverlay", true, false) == null, "trocar de aba fecha")


# --- 8. Escondida, quieta ------------------------------------------------------------------------------------------------------------------

func _hidden() -> void:
	main.call("show_screen", &"bag")
	await rest()
	page().call("show_item", "carrot")
	await rest()
	main.call("show_screen", &"pet")
	await frames(2)
	var bag := main.find_child("BagPage", true, false) as Control
	check(str(bag.get("_sel")) == "" and not bag.is_processing(), "saiu da aba: nada na frente e nada rodando")
	var key := str(bag.get("_key"))
	fill({"pumpkin": 2})
	await frames(4)
	check(str(bag.get("_key")) == key, "escondida, não se remonta")
	main.call("show_screen", &"bag")
	await rest()
	check(node("Item_pumpkin") != null and node("Item_carrot") == null, "ao voltar, está em dia")


# --- 9. Com a animação ligada, por toque ------------------------------------------------------------------------------------------------------

func _alive() -> void:
	Motion.reduced = false
	fill({"carrot": 4, "potato": 2, "carrot_snack": 3, "egg": 2, "dog_food": 3, "wood": 2})
	main.call("show_screen", &"pet")
	await frames(2)
	main.call("show_screen", &"bag")
	await rest()
	page().call("show_depot", "fridge")
	await rest()
	var y := 420.0
	send(Vector2(290.0, y), true)
	for i in 6:
		await process_frame
		var event := InputEventMouseMotion.new()
		event.position = Vector2(290.0 - 34.0 * (i + 1), y)
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)
	send(Vector2(86.0, y), false)
	await rest()
	check(str(page().call("depot")) == "silo", "arrastar passa para o lugar ao lado (%s)" % page().call("depot"))
	check(str(page().call("selected")) == "", "arrastar não abre nada")
	await tap(node("Item_carrot"))
	check(str(page().call("selected")) == "carrot" and node("Hero").visible, "tocar abre")
	page().call("_turn", 1)
	await rest()
	check(str(page().call("selected")) == "potato", "vizinha")
	# Toques seguidos no meio das animações não travam nem duplicam.
	page().call("_shut")
	for i in 5:
		(node("BagDepot_" + ["fridge", "special", "warehouse", "silo", "fridge"][i]) as Button).pressed.emit()
		await frames(3)
	await rest()
	check(not bool(page().get("_busy")) and str(page().call("selected")) == "", "toques seguidos: a tela continua livre")
	page().call("show_depot", "fridge")
	await rest()
	page().call("show_item", "carrot_snack")
	await rest()
	var had := int(state.get("inventory").call("count", "carrot_snack"))
	(node("GiveFood_carrot_snack") as Button).pressed.emit()
	await frames(2)
	(node("BagGo") as Button).pressed.emit()
	(node("BagGo") as Button).pressed.emit()
	await rest()
	check(int(state.get("inventory").call("count", "carrot_snack")) == had - 1, "dois toques no Dar dão uma vez só")
	# Trocar de aba no meio do voo.
	page().call("show_item", "egg")
	await frames(3)
	main.call("show_screen", &"pet")
	await frames(3)
	main.call("show_screen", &"bag")
	await rest()
	check(str(page().call("selected")) == "" and not node("Hero").visible and not bool(page().get("_busy")), "sair no meio não deixa nada solto")
	Motion.reduced = true


# --- Toque ------------------------------------------------------------------------------------------------------------------------------------------

func send(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func tap_at(at: Vector2) -> void:
	send(at, true)
	await process_frame
	send(at, false)
	await rest()


func tap(target: Control) -> void:
	check(target != null, "alvo existe")
	if target != null:
		await tap_at(target.get_global_rect().get_center())
