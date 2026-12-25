extends SceneTree
## Etapa 08: bandeja nas estações, criações e Natureza (modo "pick" da ActionTray).
## Usa a Casa, o Sítio, a Natureza e a Praça de verdade (main.tscn), sem SaveManager.
## --headless --path game -s res://tests/station_tray_test.gd

var failures := 0
var state: Node
var events: Node
var main: Control
var tray_script: Script
var places: Script
var toasts: Array[String] = []
var sheet_titles: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("STATION TRAY: " + message)


## Bandeja aberta agora (null se não há ou se está fechando).
func tray() -> Control:
	var current: Variant = tray_script.get("current")
	if current is Control and is_instance_valid(current) and not bool((current as Control).get("closing")):
		return current as Control
	return null


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func enter(world: String) -> Control:
	main.call("_on_world_requested", world, "")
	main.call("show_screen", &"map")
	await frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var room: Control = main.find_child("World_" + world, true, false)
	room.call("_animate_objects")
	return room


## Toca no sprite do objeto como o jogador faria e espera a bandeja ganhar layout.
func tap(room: Control, action: String, object_id: String) -> Control:
	room.call("close_tray")
	room.call("_on_object_tapped", action, room.find_child(object_id, true, false))
	if cook_open(room):
		# Fogão e estações de fazer coisas abrem o painel v2 (CookPanel, cook_panel_test/station_panel_shots); estes casos
		# testam a bandeja comum (que segue nas criações): troca por ela.
		var station := str(load("res://scripts/ui/cook_panel.gd").call("current").get("station_id"))
		await open_generic_stove(room, "", station)
	var pen: Variant = load("res://scripts/ui/pen/pen_screen.gd").call("current")
	if pen != null:
		# O galinheiro tem tela própria (PenScreen, pen_test); a bandeja comum das criações segue no curral e é o que se testa aqui.
		var shelter := str((pen as Node).get("station"))
		(pen as Node).call("close", true)
		await frames()
		var home: Node = room.call("station_sprite", shelter)
		load("res://scripts/ui/station_tray.gd").call("station", room, shelter, room.call("object_anchor", home))
	await frames()
	return tray()


func cook_open(room: Control) -> bool:
	return load("res://scripts/ui/cook_panel.gd").call("is_open_for", room)


## Fecha a cozinha nova (se aberta) e abre a bandeja comum no fogão, com a receita pedida já escolhida.
func open_generic_stove(room: Control, focus: String, station: String = "stove") -> void:
	load("res://scripts/ui/cook_panel.gd").call("close_current", true)
	var home: Node = room.call("station_sprite", station)
	load("res://scripts/ui/station_tray.gd").call("station", room, station, room.call("object_anchor", home), focus)
	await frames()


func buttons(node: Node, found: Array[Button] = []) -> Array[Button]:
	if node is Button:
		found.append(node as Button)
	for child in node.get_children():
		buttons(child, found)
	return found


func primaries(current: Control) -> int:
	var count := 0
	for button in buttons(current):
		if button.theme_type_variation == &"PrimaryButton" or bool(button.get_meta("wood_primary", false)):
			count += 1
	return count


func press(current: Control, node_name: String) -> Button:
	var button := current.call("find_in_panel", node_name) as Button
	check(button != null, "botão %s existe" % node_name)
	if button:
		button.pressed.emit()
	return button


func reset_world_state() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	state.set("animals", {})
	state.call("finish_fishing_tutorial")  # a aula da pesca começa sozinha no Sítio e fecha bandeja/mexe na câmera


func add(item: String, amount: int) -> void:
	state.get("inventory").call("add", item, amount)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	tray_script = load("res://scripts/ui/action_tray.gd")
	places = load("res://scripts/ui/places.gd")
	Motion.reduced = true
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	events.sheet_requested.connect(func(title: String, _content: Control) -> void: sheet_titles.append(title))
	reset_world_state()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	if "--scroll-shots" in OS.get_cmdline_user_args():
		await _test_recipe_scroll()
		print("RECIPE SCROLL UI: ", "PASS" if failures == 0 else "FAIL")
		quit(0 if failures == 0 else 1)
		return
	if "--ingredient-shots" in OS.get_cmdline_user_args():
		await _test_missing_ingredients()
		print("INGREDIENT TRAY UI: ", "PASS" if failures == 0 else "FAIL")
		quit(0 if failures == 0 else 1)
		return
	if "--spacing-shots" in OS.get_cmdline_user_args():
		await _test_roomy_station()
		print("STATION SPACING UI: ", "PASS" if failures == 0 else "FAIL")
		quit(0 if failures == 0 else 1)
		return
	if "--route-shots" in OS.get_cmdline_user_args():
		await _test_nature()
		print("NATURE ROUTE UI: ", "PASS" if failures == 0 else "FAIL")
		quit(0 if failures == 0 else 1)
		return
	if "--food-shots" in OS.get_cmdline_user_args():
		await _test_growth_food_focus()
		print("GROWTH FOOD TRAY UI: ", "PASS" if failures == 0 else "FAIL")
		quit(0 if failures == 0 else 1)
		return

	await _test_recipe_scroll()
	await _test_tray_below_object()
	await _test_stove_cooks()
	await _test_full_queue()
	await _test_missing_ingredients()
	await _test_collect_without_opening()
	await _test_blender_and_focus()
	await _test_see_all()
	await _test_growth_food_focus()
	await _test_roomy_station()
	await _test_coop()
	await _test_animal_spaces()
	await _test_nature()
	await _test_sewing()
	await _test_outside_closes()

	print("STATION TRAY TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Eventos roteados pelo viewport, sem chamar os métodos de gesto da bandeja.
func recipe_pointer(point: Vector2, kind: String, touch: bool) -> void:
	point = root.get_final_transform() * point
	var event: InputEvent
	if touch:
		if kind == "move":
			var drag := InputEventScreenDrag.new()
			drag.position = point
			event = drag
		else:
			var finger := InputEventScreenTouch.new()
			finger.position = point
			finger.pressed = kind == "down"
			event = finger
	else:
		if kind == "move":
			var motion := InputEventMouseMotion.new()
			motion.position = point
			motion.global_position = point
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			event = motion
		else:
			var button := InputEventMouseButton.new()
			button.position = point
			button.global_position = point
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = kind == "down"
			event = button
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if touch:
		# Simula também o mouse duplicado produzido pelas plataformas de toque.
		var duplicate: InputEventMouse
		if kind == "move":
			var mouse := InputEventMouseMotion.new()
			mouse.button_mask = MOUSE_BUTTON_MASK_LEFT
			duplicate = mouse
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = kind == "down"
			duplicate = mouse
		duplicate.position = point
		duplicate.global_position = point
		duplicate.device = InputEvent.DEVICE_ID_EMULATION
		Input.parse_input_event(duplicate)
		Input.flush_buffered_events()
	await frames(2)


func recipe_shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/recipes_slider_fluid")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join("%s_%d.png" % [label, root.size.x]))


## Interface 2: a grade das receitas não rola na horizontal. Com mais de 8 receitas ela mostra 2 linhas e rola só
## na vertical (ajustes, etapa 04: a bandeja fica baixa para não cobrir o fogão).
func _test_recipe_scroll() -> void:
	reset_world_state()
	var house := await enter("house")
	var current := await tap(house, "place:stove", "stove")
	await frames(8)
	check(current != null, "fogão abre")
	if current == null:
		return
	check(current.call("find_in_panel", "RecipeScroll") == null, "sem faixa horizontal de receitas")
	var ids: Array = current.call("entry_ids")
	var scroll := current.call("find_in_panel", "Scroll") as ScrollContainer
	if ids.size() > 8:
		check(scroll != null, "mais de 8 receitas: grade rola na vertical")
		if scroll:
			check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "nunca rola na horizontal")
			check(scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "rola na vertical")
			var tile: Vector2 = (load("res://scripts/ui/action_tray.gd") as Script).get_script_constant_map()["PICK_TILE"]
			check(scroll.custom_minimum_size.y < tile.y * 2.5 and scroll.custom_minimum_size.y >= tile.y * 1.5, "altura de 1,5 a 2 linhas (%.0f)" % scroll.custom_minimum_size.y)
	else:
		check(scroll == null, "até 8 receitas: grade inteira, sem rolagem")
	var first: Control = current.call("item_node", str(ids[0]))
	var last: Control = current.call("item_node", str(ids[ids.size() - 1]))
	var box: Control = current.get("_box")
	check(first != null and last != null and box.get_global_rect().encloses(first.get_global_rect()), "primeira receita dentro da bandeja")
	house.call("close_tray")


## Ajustes, etapa 04: o objeto sobe ao terço de cima e a bandeja abre embaixo dele, sem cobri-lo (fogão,
## liquidificador, bancada). O retângulo da bandeja nunca cruza o do sprite e a grade mostra no máximo 2 linhas.
func _test_tray_below_object() -> void:
	reset_world_state()
	var cases := [["house", "place:stove", "stove"], ["house", "place:blender", "blender"], ["farm", "place:workbench", "workbench"]]
	for entry: Array in cases:
		var room := await enter(str(entry[0]))
		room.call("recenter")
		await frames(4)
		var current := await tap(room, str(entry[1]), str(entry[2]))
		await frames(6)
		check(current != null, "%s abre a bandeja" % entry[2])
		if current == null:
			continue
		var sprite := room.find_child(str(entry[2]), true, false) as Sprite2D
		var anchor: Dictionary = room.call("object_anchor", sprite)
		var object_rect := Rect2(room.call("world_to_screen", anchor.top), Vector2.ZERO).expand(room.call("world_to_screen", anchor.below))
		var panel_rect: Rect2 = (current.get("_panel") as Control).get_global_rect()
		# Madeira ilustrada: a bandeja fica presa embaixo (altura do conteúdo), sem seguir o objeto; só a grade rola.
		var nav_bar := main.find_child("TabBar", true, false) as Control
		check(panel_rect.position.y >= 119.0 and panel_rect.end.y <= nav_bar.global_position.y, "%s: bandeja entre o HUD e as abas %s" % [entry[2], panel_rect])
		var body := current.call("find_in_panel", "TrayBodyScroll") as ScrollContainer
		check(body != null and (root.get_visible_rect().size.x > 450.0 or body.get_v_scroll_bar().max_value <= body.get_v_scroll_bar().page + 1.0), "%s: só a grade rola, o corpo da bandeja não (%.0f > %.0f, tela %s, bandeja %s)" % [entry[2], body.get_v_scroll_bar().max_value, body.get_v_scroll_bar().page, root.get_visible_rect().size, panel_rect])
		var grid := current.call("find_in_panel", "Scroll") as ScrollContainer
		var tile: Vector2 = (load("res://scripts/ui/action_tray.gd") as Script).get_script_constant_map()["PICK_TILE"]
		check(grid == null or grid.custom_minimum_size.y < tile.y * 2.5, "%s: grade com no máximo 2 linhas" % entry[2])
		room.call("close_tray")
		await frames(3)


func _test_animal_spaces() -> void:
	reset_world_state()
	state.set("animals", {"chicken_brown": 1})
	add("corn", 20)
	check(state.call("cook", "eggs") == "", "alimenta a galinha ruiva")
	check(state.call("buy_animal", "chicken_white") == "" and state.call("buy_animal", "chicken_white") == "", "compra duas galinhas durante o lote")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	var farm := await enter("farm")
	var current := await tap(farm, "place:chicken_coop", "chicken_coop")
	var herd: Control = current.call("find_in_panel", "AnimalPen")
	check(herd != null and herd.get_child_count() == 4 and herd.find_child("AnimalSpaceLocked_3", true, false) != null, "três animais e um lugar livre para comprar")
	for i in 3:
		var dot: Control = current.call("find_in_panel", "Slot_%d" % i)
		check(dot != null and dot.get_parent().get_parent().name == "Animal_%d" % i, "estado dentro da ficha do animal %d" % i)
		check(dot.get("state") == ("busy" if i == 2 else "feed"), "só a ruiva alimentada produz; novas ficam livres (ração apagada) após recarga")
	var buy: Button = current.call("find_in_panel", "AnimalSpaceLocked_3")
	check(buy != null, "o lugar livre compra animais")
	check(current.call("find_in_panel", "BuyAnimals") == null, "sem o rodapé Comprar animais")
	sheet_titles.clear()
	buy.pressed.emit()
	await frames()
	check(sheet_titles == ["Comprar animais"], "a ficha do lugar livre abre a loja sem Ver tudo")
	events.emit_signal("sheet_close_requested")
	state.call("dev_finish_timers")
	check(state.call("collect", "chicken_coop").get("egg", 0) == 2, "animais novos não duplicam a produção antiga")
	check(state.call("cook_many", "eggs", 3) == "", "próxima alimentação inclui as três")
	current = await tap(farm, "place:chicken_coop", "chicken_coop")
	for i in 3:
		check(current.call("find_in_panel", "Slot_%d" % i).get("state") == "busy", "três espaços ocupados na nova alimentação")
	state.call("dev_finish_timers")
	await frames()
	for i in 3:
		check(current.call("find_in_panel", "Slot_%d" % i).get("state") == "ready", "cada animal tem produto pronto")
	check(state.call("collect", "chicken_coop").get("egg", 0) == 6, "três animais entregam seis ovos uma vez")
	farm.call("close_tray")


# --- 1. fogão: escolher a receita e cozinhar sem sair do mapa -------------------------------

func _test_stove_cooks() -> void:
	reset_world_state()
	var house := await enter("house")
	add("carrot", 4)
	toasts.clear()
	sheet_titles.clear()
	var current := await tap(house, "place:stove", "stove")
	check(current != null, "tocar no fogão abre a bandeja")
	if current == null:
		return
	check(bool(current.get("pick")), "bandeja no modo pick")
	check(sheet_titles.is_empty(), "nenhum painel grande abriu")
	check(current.get_parent() == house, "bandeja é filha da sala")
	check(current.get("selected") == "carrot_snack", "começa na primeira receita disponível")
	var ids: Array = current.call("entry_ids")
	check(ids.size() >= 3 and ids[0] == "carrot_snack", "receitas do fogão em grade (%d)" % ids.size())
	var box: Control = current.get("_box")
	check(is_equal_approx(box.size.x, minf(house.size.x - 16.0, 420.0)), "largura da sala menos 8 px de cada lado (%.0f)" % box.size.x)
	check(box.position.y >= 119.0, "bandeja não fica sob o HUD (y %.0f)" % box.position.y)
	check(Rect2(Vector2.ZERO, house.size).encloses(Rect2(box.position, box.size)), "bandeja inteira dentro da sala")
	var close_button: Control = current.call("find_in_panel", "CloseTray")
	check(box.get_global_rect().encloses(close_button.get_global_rect()), "fechar fica dentro da bandeja")
	check(primaries(current) == 1, "um único botão principal (%d)" % primaries(current))
	check(current.call("find_in_panel", "Slot_0") != null, "bolinha da vaga 1 no cabeçalho")
	var cook := current.call("find_in_panel", "Cook") as Button
	check(cook != null and not cook.disabled and cook.text == "Cozinhar", "botão Cozinhar habilitado (%s)" % (cook.text if cook else "?"))
	check(not close_button.get_global_rect().intersects(cook.get_global_rect()), "fechar não cobre o botão de ação")
	var slot_before: Control = current.call("find_in_panel", "Slot_0")
	check(slot_before.get("state") == "empty", "vaga 1 começa vazia")
	press(current, "Cook")
	await frames()
	check(state.get("inventory").call("count", "carrot") == 2, "cenouras descontadas uma vez (%d)" % state.get("inventory").call("count", "carrot"))
	check((state.call("station", "stove").queue as Array).size() == 1, "uma receita na fila")
	check(tray() == current, "a bandeja continua aberta")
	var slot: Control = current.call("find_in_panel", "Slot_0")
	check(slot != null and slot.get("state") == "busy", "bolinha 1 ocupada")
	check(current.get("selected") == "carrot_snack", "a receita continua selecionada")
	check(toasts.is_empty(), "cozinhar não gera aviso de erro")
	# Selecionar outra receita muda o detalhe e lembra a escolha.
	current.call("tap_item", "vegetable_soup")
	await frames()
	check(current.get("selected") == "vegetable_soup", "tocar numa receita só a seleciona")
	check((state.call("station", "stove").queue as Array).size() == 1, "selecionar não cozinha")
	check((current.call("find_in_panel", "RecipeName") as Label).text == root.get_node("Database").call("item_name", "vegetable_soup"), "detalhe mostra a receita escolhida")
	house.call("close_tray")
	var again := await tap(house, "place:stove", "stove")
	check(again != null and again.get("selected") == "vegetable_soup", "a última receita escolhida volta selecionada")
	house.call("close_tray")


# --- 2. fila cheia -------------------------------------------------------------------------

func _test_full_queue() -> void:
	reset_world_state()
	var house := await enter("house")
	add("carrot", 100)
	var slots: int = state.call("station_slots", "stove")
	for i in slots:
		check(state.call("cook", "carrot_snack") == "", "enche a fila (%d)" % i)
	var current := await tap(house, "place:stove", "stove")
	check(current != null, "bandeja abre com a fila cheia")
	if current == null:
		return
	var cook := current.call("find_in_panel", "Cook") as Button
	check(cook == null, "fila cheia: sem botão verde")
	var hint := current.call("find_in_panel", "LockHint") as Control
	check(hint != null, "fila cheia: o verde vira lock_hint")
	var reason := hint.find_children("*", "Label", true, false) if hint else []
	check(not reason.is_empty() and (reason[0] as Label).text == state.call("cook_error", "carrot_snack") and (reason[0] as Label).text == "Fila cheia", "o aviso mostra o motivo")
	var carrots_before: int = state.get("inventory").call("count", "carrot")
	check(state.call("cook", "carrot_snack") == "Fila cheia", "o GameState também recusa com a fila cheia")
	check(state.get("inventory").call("count", "carrot") == carrots_before, "nada é descontado com a fila cheia")
	house.call("close_tray")


# --- 3. faltam ingredientes: esmaecer sem cadeado e "Como fazer" ---------------------------

func _test_missing_ingredients() -> void:
	reset_world_state()
	var house := await enter("house")
	var current := await tap(house, "place:stove", "stove")
	check(current != null, "bandeja abre sem ingredientes")
	if current == null:
		return
	var item: Control = current.call("item_node", "carrot_snack")
	var badge := item.find_child("Badge", true, false) as Label
	check(badge == null, "falta de ingredientes não cria exclamação de missão na receita")
	check((item.get_node("Visual/Picture") as Control).modulate.a < 1.0, "receita sem ingredientes fica esmaecida")
	check(item.find_child("LockIcon", true, false) == null, "ingredientes faltantes não exibem cadeado")
	var cook := current.call("find_in_panel", "Cook") as Button
	var hint := current.call("find_in_panel", "LockHint") as Control
	var reason := hint.find_children("*", "Label", true, false) if hint else []
	check(cook == null and not reason.is_empty() and (reason[0] as Label).text == state.call("cook_error", "carrot_snack") and (reason[0] as Label).text.begins_with("Falta "), "lock_hint mostra o que falta")
	var chips := current.call("find_in_panel", "Ingredients") as Control
	check(chips != null and chips.get_child_count() > 0 and chips.get_child(0) is Button, "ingrediente que falta é chip tocável")
	sheet_titles.clear()
	if chips != null and chips.get_child_count() > 0:
		(chips.get_child(0) as Button).pressed.emit()
		await frames()
	check(not sheet_titles.is_empty(), "o chip abre o \"Como fazer\" (%s)" % str(sheet_titles))
	events.sheet_close_requested.emit()
	await frames()
	# Ingredientes continuam atualizando a ação, sem aviso de missão.
	var reopened := await tap(house, "place:stove", "stove")
	add("carrot", 2)
	state.call("_changed")
	await frames()
	var badge_now := reopened.call("item_node", "carrot_snack").find_child("Badge", true, false) as Label
	check(badge_now == null, "receita com ingredientes também fica sem exclamação")
	var now_item: Control = reopened.call("item_node", "carrot_snack")
	check(is_equal_approx((now_item.get_node("Visual/Picture") as Control).modulate.a, 1.0) and now_item.find_child("Missing", true, false) == null, "ingredientes recebidos retiram o esmaecimento na hora")
	if "--ingredient-shots" in OS.get_cmdline_user_args():
		var folder := ProjectSettings.globalize_path("res://../build/screenshots/recipe_ingredients")
		DirAccess.make_dir_recursive_absolute(folder)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("ingredients_arrived.png"))
	house.call("close_tray")


# --- 4. pronto: tocar só pega -------------------------------------------------------------

func _test_collect_without_opening() -> void:
	reset_world_state()
	var house := await enter("house")
	add("carrot", 4)
	check(state.call("cook", "carrot_snack") == "", "cozinha um petisco")
	state.call("dev_finish_timers")
	var snacks: int = state.get("inventory").call("count", "carrot_snack")
	var current := await tap(house, "place:stove", "stove")
	check(state.get("inventory").call("count", "carrot_snack") == snacks + 1, "o toque pega o petisco pronto")
	check(state.call("station", "stove").ready_count(state.call("now")) == 0, "nada pronto sobrando")
	check(current == null, "coletar no mapa não abre bandeja")
	house.call("close_tray")


# --- 5. liquidificador (outra estação do mesmo lugar) e "Ir" com receita ------------------------

func _test_roomy_station() -> void:
	reset_world_state()
	state.get("progress").owned.erase("stove_queue_2")
	state.get("progress").owned.erase("stove_queue_3")
	add("carrot", 4)
	add("potato", 4)
	var house := await enter("house")
	places.call("run", "house", "recipe:puppy_mash")
	await frames(12)
	check(cook_open(house), "o Ir do fogão abre a cozinha nova")
	await open_generic_stove(house, "puppy_mash")
	var current := tray()
	check(current != null, "fogão abre no caso da foto")
	if current == null: return
	var body := current.call("find_in_panel", "TrayBodyScroll") as ScrollContainer
	check(body != null, "conteúdo tem rolagem quando necessário")
	var cook := current.call("find_in_panel", "Cook") as Button
	var footer := current.call("find_in_panel", "SeeAll") as Button
	var quantity := (current.call("find_in_panel", "Quantity") as Node).find_child("Plus", true, false) as Button
	check(quantity != null and not quantity.disabled, "caso da foto permite dois lotes")
	var nav := main.find_child("TabBar", true, false) as Control
	for button: Button in [cook, footer]:
		check(button != null, "ações existem")
		if button:
			check(button.get_global_rect().end.y <= nav.global_position.y - 4, "ação acima das abas: " + button.name)
			check(not body.is_ancestor_of(button), "ação permanece fixa fora da rolagem: " + button.name)
	check(cook != null and not cook.disabled, "Cozinhar acessível com ingredientes e vagas")
	var panel: Control = current.get("_box")
	check(panel.position.y >= 119 and panel.get_global_rect().end.y < nav.global_position.y, "painel cabe entre HUD e abas")
	check(current.call("find_in_panel", "RecipeScroll") == null, "receitas em grade, sem faixa horizontal")
	if "--spacing-shots" in OS.get_cmdline_user_args():
		(main.get("_toast") as Control).hide()
		var folder := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/station_spacing").simplify_path()
		DirAccess.make_dir_recursive_absolute(folder)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("stove_%d.png" % root.size.x))
	if quantity:
		await frames(4)
		check(quantity.get_global_rect().end.y < nav.global_position.y, "a quantidade fica fixa acima das abas")
		check(cook.get_global_rect().end.y < nav.global_position.y and footer.get_global_rect().end.y < nav.global_position.y, "ações acima das abas")
	if quantity: quantity.pressed.emit()
	await frames(8)
	cook = current.call("find_in_panel", "Cook") as Button
	check(cook != null and not cook.disabled and "×2" in cook.text, "seletor atualiza botão fixo para dois lotes")
	if cook: cook.pressed.emit()
	await frames(8)
	check((state.call("station", "stove").queue as Array).size() == 2, "botão fixo cozinha dois lotes de verdade")
	footer = current.call("find_in_panel", "SeeAll") as Button
	sheet_titles.clear()
	if footer: footer.pressed.emit()
	await frames(4)
	check(not sheet_titles.is_empty(), "Ver tudo continua abrindo o painel completo")
	events.emit_signal("sheet_close_requested")
	house.call("close_tray")


func _test_growth_food_focus() -> void:
	reset_world_state()
	state.get("growth").phase = "teething"
	state.get("growth").done.erase("explorer")
	state.get("progress").stats.erase("feed:growth_kibble")
	state.get("growth").phase_stats.clear()
	var house := await enter("house")
	var stations_ui: Script = load("res://scripts/ui/station_tray.gd")
	var ids: Array = stations_ui.call("recipe_ids", "stove")
	check(ids[0] == "growth_kibble", "comida do próximo crescimento vem primeiro")
	check(stations_ui.call("recipe_ids", "stove", "vegetable_soup")[0] == "vegetable_soup", "Ir explícito tem prioridade sobre crescimento")
	add("corn", 20)
	add("carrot", 20)
	add("egg", 8)
	for i in state.call("station_slots", "stove"):
		check(state.call("cook", "carrot_snack") == "", "enche fila sem usar comida de crescimento")
	var help: Script = load("res://scripts/ui/task_help.gd")
	var data: Dictionary = help.call("describe", "growth_req", "meals")
	check(data.target.get("place") == "recipe:growth_kibble", "ajuda com fila cheia mantém receita")
	# Percorre o mesmo destino do botão da ajuda até a bandeja real.
	places.call("run", "house", str(data.target.place))
	await frames(8)
	check(cook_open(house) and load("res://scripts/ui/cook_panel.gd").call("current").selected == "growth_kibble", "o Ir abre a cozinha nova já com a receita")
	await open_generic_stove(house, "growth_kibble")
	var current := tray()
	check(current != null, "ajuda abre bandeja do fogão")
	if current == null: return
	check(current.get("selected") == "growth_kibble" and current.call("entry_ids")[0] == "growth_kibble", "receita pedida já selecionada e visível na primeira posição")
	check(current.call("find_in_panel", "Scroll") != null or (current.call("entry_ids") as Array).size() <= 8, "receitas extras rolam na vertical dentro da grade")
	check(current.call("find_in_panel", "Cook") == null and current.call("find_in_panel", "LockHint") != null, "fila cheia continua impedindo produção")
	var panel: Control = current.get("_box")
	check(Rect2(Vector2.ZERO, house.size).encloses(Rect2(panel.position, panel.size)), "receita focada e dica cabem na tela")
	check((state.call("station", "stove").queue as Array).size() == state.call("station_slots", "stove"), "navegar não inicia outra produção")
	if "--food-shots" in OS.get_cmdline_user_args():
		var folder := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/growth_food_focus").simplify_path()
		DirAccess.make_dir_recursive_absolute(folder)
		(main.get("_toast") as Control).hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("stove_%d.png" % root.size.x))
		house.call("close_tray")
		help.call("open", "growth_req", "meals")
		await frames(8)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("help_%d.png" % root.size.x))
		events.emit_signal("sheet_close_requested")
	house.call("close_tray")
	# Concluído o pedido de comida, a estação volta à ordem comum.
	state.get("growth").phase = "adult"
	check(stations_ui.call("recipe_ids", "stove")[0] == "carrot_snack", "sem refeição pendente a ordem normal volta")


func _test_blender_and_focus() -> void:
	reset_world_state()
	var house := await enter("house")
	add("strawberry", 6)
	var current := await tap(house, "place:blender", "blender")
	check(current != null, "tocar no liquidificador abre a bandeja dele")
	if current == null:
		return
	var ids: Array = current.call("entry_ids")
	check("strawberry_pop" in ids and not ("carrot_snack" in ids), "a bandeja é da estação do sprite tocado")
	var cook := current.call("find_in_panel", "Cook") as Button
	check(cook != null and cook.text == "Cozinhar", "liquidificador também cozinha")
	house.call("close_tray")
	# "Ir" de missão com receita: abre a bandeja da estação com a receita selecionada.
	add("carrot", 4)
	sheet_titles.clear()
	places.call("run", "house", "recipe:vegetable_soup")
	await frames()
	check(cook_open(house), "Ir com receita do fogão abre a cozinha nova")
	await open_generic_stove(house, "vegetable_soup")
	var focused := tray()
	check(focused != null, "\"Ir\" com receita abre a bandeja")
	check(focused != null and focused.get("selected") == "vegetable_soup", "com a receita já selecionada")
	check(sheet_titles.is_empty(), "sem painel grande")
	house.call("close_tray")


# --- 6. Ver tudo -----------------------------------------------------------------------------

func _test_see_all() -> void:
	reset_world_state()
	var house := await enter("house")
	var current := await tap(house, "place:stove", "stove")
	check(current != null, "bandeja do fogão")
	if current == null:
		return
	sheet_titles.clear()
	press(current, "SeeAll")
	await frames()
	check(sheet_titles == ["Fogão"], "\"Ver tudo\" abre o painel antigo do fogão (%s)" % str(sheet_titles))
	check(tray() == null, "e a bandeja fecha")
	events.emit_signal("sheet_close_requested")
	await frames()


# --- 7. galinheiro --------------------------------------------------------------------------

func _test_coop() -> void:
	reset_world_state()
	var farm := await enter("farm")
	var current := await tap(farm, "place:chicken_coop", "chicken_coop")
	check(current != null, "tocar no galinheiro abre a bandeja")
	if current == null:
		return
	var buy := current.call("find_in_panel", "AnimalAction") as Button
	check(buy != null and buy.text.begins_with("Comprar galinha"), "sem animais: Comprar galinha (%s)" % (buy.text if buy else "?"))
	check(current.call("find_in_panel", "EmptyShelter") != null and current.call("find_in_panel", "AnimalSpaceLocked_0") != null, "convite e lugares livres para comprar")
	check(current.call("item_count") == 0, "abrigo vazio não tem ração")
	check(primaries(current) == 1, "um único botão principal")
	sheet_titles.clear()
	if buy:
		buy.pressed.emit()
		await frames()
	check(sheet_titles == ["Comprar animais"], "o botão abre a loja de animais (%s)" % str(sheet_titles))
	events.emit_signal("sheet_close_requested")
	await frames()
	# Com uma galinha: produto selecionável, tempo e ingredientes; Alimentar executa.
	check(state.call("buy_animal", "chicken_white") == "", "compra uma galinha")
	add("corn", 10)
	current = await tap(farm, "place:chicken_coop", "chicken_coop")
	check(current != null and current.call("item_count") == 0 and current.get("pick"), "uma receita só: sem seletor, só o cercadinho")
	if current == null:
		return
	check(current.call("find_in_panel", "AnimalPen") != null and current.call("find_in_panel", "AnimalCount") != null, "cercadinho e contagem 1/N")
	check(current.call("find_in_panel", "AnimalInfo") != null and current.call("find_in_panel", "AnimalHave") != null, "linha de informação com a ração do jogador")
	check(current.call("find_in_panel", "AnimalSpaceLocked_1") != null, "lugar livre da segunda galinha")
	var action: Button = current.call("find_in_panel", "AnimalAction")
	check(action != null and action.text == "Alimentar" and not action.disabled, "botão Alimentar disponível")
	check(state.get("inventory").call("count", "corn") == 10, "só olhar não gasta milho")
	action.pressed.emit()
	check(state.get("inventory").call("count", "corn") == 8, "alimentar consome o milho uma vez (%d)" % state.get("inventory").call("count", "corn"))
	check((state.call("station", "chicken_coop").queue as Array).size() == 1, "uma alimentação na fila")
	check(tray() == current, "a bandeja fica um instante")
	check(not current.get("options").has("auto_close"), "receita permanece aberta para consulta")
	await frames()
	check(current.call("find_in_panel", "Slot_0") != null and current.call("find_in_panel", "Slot_0").get("state") == "busy", "a bolinha da produção acende")
	var panel_box: Control = current.get("_box")
	check(not (current.get("_arrow") as Control).visible and panel_box.get_global_rect().end.y <= (main.find_child("TabBar", true, false) as Control).global_position.y, "bandeja presa acima das abas, sem seta, depois de alimentar")
	await create_timer(1.8).timeout
	check(tray() == current, "bandeja permanece aberta como as outras estações")
	# Uma galinha individual faz o mesmo que o abrigo.
	var hen: Node = farm.find_child("hen_1", true, false)
	if hen != null and hen.visible:
		farm.call("close_tray")
		farm.call("_on_object_tapped", "place:chicken_coop", hen)
		await frames()
		var inside: Variant = load("res://scripts/ui/pen/pen_screen.gd").call("current")
		check(inside != null and str((inside as Node).get("station")) == "chicken_coop", "tocar numa galinha entra no galinheiro")
		if inside != null:
			(inside as Node).call("close", true)
			await frames()
	farm.call("close_tray")


# --- 8. Natureza ---------------------------------------------------------------------------

func _test_nature() -> void:
	reset_world_state()
	var progress: Object = state.get("progress")
	progress.nature_xp.clear()
	for id in ["forest_level_2", "forest_level_3", "trees_slot_2", "trees_slot_3"]:
		progress.owned.erase(id)
	check(progress.call("nature_level", "trees") == 1, "Bosque no nível 1 (%d)" % progress.call("nature_level", "trees"))
	var nature := await enter("nature")
	nature.call("close_tray")
	sheet_titles.clear()
	nature.call("_on_object_tapped", "place:trees")
	await frames()
	var current := tray()
	check(current != null, "tocar no Bosque abre a bandeja")
	if current == null:
		return
	check(sheet_titles.is_empty(), "sem painel grande")
	check(bool(current.get("pick")), "modo pick")
	check(current.call("find_in_panel", "LevelRing") != null, "anel de XP do nível")
	check((current.call("find_in_panel", "NatureLevel") as Label).text == "Nível 1", "mostra o nível do local")
	check(current.call("find_in_panel", "LevelsHelp") != null, "\"?\" dos níveis")
	var locked: String = ""
	for id: String in current.call("entry_ids"):
		if str(current.get("entries")[(current.call("entry_ids") as Array).find(id)].get("error", "")) != "":
			locked = id
	check(locked != "", "há um material bloqueado pelo nível com 0 XP")
	if locked != "":
		current.call("tap_item", locked)
		await frames()
		check(current.call("find_in_panel", "RequiredLevel_" + locked) != null, "o detalhe mostra o cadeado com o nível")
		check(current.call("find_in_panel", "Material_" + locked) == null, "sem botão para o material bloqueado")
		check((current.call("item_node", locked).find_child("CaptionLabel", true, false) as Label).text.begins_with("Nível"), "legenda do bloqueado = Nível N")
	current.call("tap_item", "wood")
	await frames()
	check(primaries(current) == 1, "um único botão principal")
	check(state.call("gathering_entry", "trees", 0).is_empty(), "vaga 1 livre antes")
	press(current, "Material_wood")
	await frames()
	check(not state.call("gathering_entry", "trees", 0).is_empty(), "\"Buscar\" começa a coleta na vaga 1")
	check(tray() == current, "a bandeja continua aberta")
	var gather: Variant = current.call("find_in_panel", "GatherItem_trees_0")
	check(gather != null, "GatherItem_trees_0 no cabeçalho")
	# Pronto: tocar de novo só recolhe.
	state.call("dev_finish_timers")
	var wood: int = state.get("inventory").call("count", "wood")
	nature.call("close_tray")
	nature.call("_on_object_tapped", "place:trees")
	await frames()
	check(state.get("inventory").call("count", "wood") > wood, "o toque recolhe a coleta pronta")
	check(tray() == null, "Natureza: coleta não abre bandeja")
	nature.call("close_tray")
	# O Ir de missões/ingredientes abre a mesma bandeja, com o material pedido selecionado.
	for entry: Array in [["woodcutting", "wood"], ["quarry", "stone"]]:
		sheet_titles.clear()
		places.call("run", "nature", "route:" + str(entry[0]))
		await frames(8)
		current = tray()
		check(current != null and sheet_titles.is_empty(), "Ir da rota %s usa bandeja, sem painel antigo" % str(entry[0]))
		if current != null:
			check(str(current.get("selected")) == str(entry[1]), "Ir seleciona " + str(entry[1]))
			check(load("res://scripts/ui/nature_ui.gd").call("best_route", str(entry[1])) == str(entry[0]), "Ir mantém a duração da rota pedida")
			check(current.call("find_in_panel", "Material_" + str(entry[1])) != null, "detalhe do material já aberto")
			check(primaries(current) == 1, "rota com uma ação principal")
			if "--route-shots" in OS.get_cmdline_user_args():
				var folder := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/route_tray").simplify_path()
				DirAccess.make_dir_recursive_absolute(folder)
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(folder.path_join("%s_%d.png" % [entry[1], root.size.x])) == OK, "captura da rota")
		nature.call("close_tray")
	await enter("house")
	sheet_titles.clear()
	events.emit_signal("world_requested", "nature", "route:quarry")
	await create_timer(1.0).timeout
	await frames(8)
	check(tray() != null and str(tray().get("selected")) == "stone" and sheet_titles.is_empty(), "viagem pelo Ir também termina na bandeja de pedra")
	nature.call("close_tray")
	# Local fechado: continua abrindo o painel/compra.
	progress.owned.erase("cave_open")
	progress.nature_xp.erase("rocks")
	check(progress.call("nature_level", "rocks") == 0, "Caverna fechada")
	sheet_titles.clear()
	nature.call("_on_object_tapped", "place:rocks")
	await frames()
	check(tray() == null and not sheet_titles.is_empty(), "local fechado abre o painel de compra, não a bandeja")
	sheet_titles.clear()
	places.call("run", "nature", "route:quarry")
	await frames()
	check(tray() == null and not sheet_titles.is_empty(), "Ir para rota da caverna fechada mantém orientação de desbloqueio")
	events.emit_signal("sheet_close_requested")
	await frames()


# --- 9. mesa de costura -----------------------------------------------------------------------

func _test_sewing() -> void:
	reset_world_state()
	var park := await enter("park")
	var table: Node = park.find_child("sewing_table", true, false)
	if table == null or not state.call("has_upgrade", "sewing"):
		check(false, "mesa de costura no mapa e comprada")
		return
	sheet_titles.clear()
	await tap(park, "place:petshop", "petshop")
	var shop: Variant = (load("res://scripts/ui/buy_balloon.gd") as GDScript).call("current")
	check(tray() == null and shop != null and shop.get("shop") == "petshop", "loja abre as compras no lugar, separadas da costura")
	events.emit_signal("sheet_close_requested")
	await frames()
	var current := await tap(park, "place:sewing", "sewing_table")
	check(current != null, "tocar na mesa de costura abre a bandeja")
	if current == null:
		return
	var ids: Array = current.call("entry_ids")
	check("sew_flower_crown" in ids, "receitas de costura em grade")
	var cook := current.call("find_in_panel", "Cook") as Button
	var sew_hint := current.call("find_in_panel", "LockHint") as Control
	var sew_reason := sew_hint.find_children("*", "Label", true, false) if sew_hint else []
	var sew_text := cook.text if cook else (str((sew_reason[0] as Label).text) if not sew_reason.is_empty() else "?")
	check(sew_text in ["Costurar", "Você já tem"] or sew_text.begins_with("Falta "), "verbo da costura (%s)" % sew_text)
	park.call("close_tray")


# --- 10. fechar ---------------------------------------------------------------------------------

func _test_outside_closes() -> void:
	reset_world_state()
	var house := await enter("house")
	var current := await tap(house, "place:stove", "stove")
	check(current != null, "bandeja do fogão")
	if current == null:
		return
	check(current.call("find_in_panel", "CloseTray") != null, "✕ pequeno no canto")
	press(current, "CloseTray")
	await frames()
	check(tray() == null, "o ✕ fecha")
	current = await tap(house, "place:stove", "stove")
	events.emit_signal("sheet_requested", "Qualquer", Control.new())
	await frames()
	check(tray() == null, "abrir um painel fecha a bandeja")
	events.emit_signal("sheet_close_requested")
	current = await tap(house, "place:stove", "stove")
	house.call("recenter")
	house.call("_camera_changed")
	await frames()
	check(tray() == null, "mexer na câmera fecha a bandeja")
	var other := await tap(house, "place:stove", "stove")
	var third := await tap(house, "place:blender", "blender")
	check(third != null and third != other, "só uma bandeja por vez")
	house.call("close_tray")
