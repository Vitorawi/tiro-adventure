extends SceneTree
## Cadeias reais: alimentação, capacidade, tempo offline, coleta única e processamento.

var failures: int = 0
var state: Node
var main: Node


## Os bichos vivos de um cercado do Sítio ("hens", "chicks" ou "cows").
func _yard(farm: Control, kind: String) -> Array:
	return ((farm.get("_life") as Node).get("critters").get("herd") as Node).get(kind)


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Animais: " + message)


func _run() -> void:
	# Consulta das salas sem esperar a viagem; a animação tem teste próprio em world_selector_test.
	Motion.reduced = true
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	var before: Dictionary = state.call("to_dict").duplicate(true)
	check(state.call("cook", "eggs") != "", "Não alimenta sem galinheiro")
	check(state.call("plant", 0, "corn") != "", "Milho espera o galinheiro")
	check(state.call("to_dict") == before, "Falhas não consomem itens/progresso")
	state.call("dev_content_day", 18)  # Praça e mata: curral, moinho e queijaria ficam depois do capítulo 17
	state.call("dev_grant_upgrade", "workbench")  # a bancada vinha de dev_jump_to_chapter (alvo do capítulo)
	state.call("dev_set_phase", "teething")
	state.call("dev_week_goto", 2)
	state.call("dev_complete_quest", "farm_deed")
	state.call("dev_grant_upgrade", "farm")
	state.call("dev_add_coins", 3000)
	state.set("unlimited_storage", true)
	state.call("dev_add_items", 20)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.call("_on_world_requested", "farm", "")
	await _settle()
	var farm: Control = main.find_child("World_farm", true, false)
	check(farm.find_child("chicken_coop", true, false).get_node("PurchaseMarker").visible, "Balão de compra no lote do galinheiro")
	check(farm.find_children("PurchaseMarker", "", true, false).all(func(mark: Node) -> bool: return not str(mark.get_parent().name).begins_with("hen_")), "Não mostra marcador duplicado nas galinhas")
	var planks: int = state.get("inventory").count("plank")
	state.get("inventory").remove("plank", planks)
	var lacking: Dictionary = state.call("to_dict").duplicate(true)
	check(state.call("buy_upgrade", "chicken_coop") != "", "Galinheiro só é comprado em kit")
	check(state.call("to_dict") == lacking, "Sem tábuas não cobra nem entrega presente")
	state.get("inventory").add("plank", planks)
	var construction_coins: int = state.get("coins")
	var buy_error: String = state.call("buy_shop_item", "week_coop")
	check(buy_error == "", "Comprar galinheiro: " + buy_error)
	check(state.get("coins") == construction_coins - 40 and state.get("inventory").count("plank") == planks, "Kit cobra moedas e devolve 20")
	state.call("dev_grant_upgrade", "chicken_coop_2")  # as ampliações têm teste próprio em animals_slots_test
	check(not farm.find_child("chicken_coop", true, false).get_node("PurchaseMarker").visible, "Compra tira o balão de compra")
	check(state.call("animal_count", "chicken_coop") == 0, "O kit traz o galinheiro vazio")
	state.call("_changed")
	check(_yard(farm, "hens").is_empty(), "Sem galinha no mapa antes de comprar")
	check(state.call("cook_error", "eggs") != "", "Sem galinhas ainda não produz ovos")
	check(state.call("buy_animal", "chicken_brown") != "", "Ruiva espera 8 ovos")
	var purchased: Dictionary = state.call("to_dict").duplicate(true)
	check(state.call("buy_shop_item", "week_coop") != "", "Não recompra abrigo")
	check(state.call("to_dict") == purchased, "Recompra não duplica presente nem cobra")
	var saved_coins: int = state.get("coins")
	state.set("coins", 0)
	check(state.call("buy_animal", "chicken_white") != "" and state.call("animal_count", "chicken_coop") == 0, "Falta de moedas não entrega animal")
	state.set("coins", saved_coins)
	var animal_shop: Control = load("res://scripts/ui/sheet_builder.gd").call("animal_shop", "chicken_coop")
	root.add_child(animal_shop)
	await process_frame
	var buy_button: Button
	buy_button = animal_shop.find_child("Buy_chicken_white", true, false) as Button  # galinha branca: 30 moedas
	check(buy_button != null and not buy_button.disabled, "Loja permite comprar animal disponível")
	check(state.call("animal_count", "chicken_coop") == 0, "Abrir loja não entrega galinha")
	if buy_button: buy_button.pressed.emit()
	check(state.call("animal_count", "chicken_coop") == 1, "Primeira compra na loja entrega exatamente uma galinha")
	await process_frame
	await process_frame
	check(_yard(farm, "hens").size() == 1, "Mapa mostra só a galinha comprada")
	animal_shop.queue_free()
	await process_frame
	check(state.get("coins") == saved_coins - 30, "Primeira compra cobra exatamente 30 moedas")
	var dog: Node2D = farm.get("_dog")
	check(not (farm.call("find_path", dog.position, (farm.find_child("chicken_coop", true, false) as Sprite2D).get_meta("approach")) as PackedVector2Array).is_empty(), "Animais acessíveis sem comprar estufa/pomar")
	check(not state.call("has_upgrade", "greenhouse"), "Comprar o galinheiro não libera outras expansões")
	check(state.call("plant", 0, "corn") == "", "Plantar alimento das galinhas")
	state.call("dev_finish_timers")
	check(state.call("harvest", 0).get("corn", 0) == 6, "Milho rende seis unidades")
	var corn: int = state.get("inventory").count("corn")
	check(state.call("cook_error", "eggs") == "", "UI e ação podem alimentar")
	check(state.call("cook", "eggs") == "", "Alimentar galinhas")
	check(state.get("inventory").count("corn") == corn - 2, "Consome o milho uma vez")
	check(state.call("cook", "eggs") != "", "A única galinha já está comendo")
	check(state.get("inventory").count("corn") == corn - 2, "Sem galinha livre não consome comida")
	check((state.call("collect", "chicken_coop") as Dictionary).is_empty(), "Não antecipa ovos")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	check(state.call("station", "chicken_coop").queue.size() == 1, "Alimentação sobrevive ao save")
	check(state.call("buy_animal", "chicken_brown") != "", "Esperar timer não libera variedade antes de recolher")
	state.call("dev_advance_time", 900)
	check(state.call("collect", "chicken_coop").get("egg", 0) == 2, "Ovos terminam offline")
	check((state.call("collect", "chicken_coop") as Dictionary).is_empty(), "Não duplica coleta")
	check(state.call("buy_animal", "chicken_brown") != "", "Dois ovos ainda não liberam a ruiva (precisa de 8)")
	_produce("chicken_coop", "eggs", 900, "egg", 8)
	check(state.call("buy_animal", "chicken_brown") == "", "Oito ovos liberam ruiva")
	check(state.call("cook_many", "eggs", 2) == "", "Alimentar duas galinhas")
	state.call("dev_finish_timers")
	check(state.call("collect", "chicken_coop").get("egg", 0) == 4, "Quantidade acompanha animais alimentados")
	check(state.call("buy_animal", "chicken_black") != "", "Preta espera 24 ovos")
	_produce("chicken_coop", "eggs", 900, "egg", 24)
	check(state.call("buy_animal", "chicken_black") == "", "Terceira variedade")
	check(state.call("buy_animal", "chicken_brown") == "", "Quarta galinha")
	var full_save: Dictionary = state.call("to_dict").duplicate(true)
	check(state.call("buy_animal", "chicken_brown") != "", "Respeita quatro vagas")
	check(state.call("to_dict") == full_save, "Compra recusada não cobra moedas")
	check(state.call("buy_upgrade", "cow_barn") == "", "Comprar curral")
	check(state.call("animal_count", "cow_barn") == 0, "Curral chega vazio")
	check(state.call("buy_animal", "cow_white") == "", "Comprar a primeira vaca")
	check(state.call("buy_animal", "cow_brown") != "", "Caramelo espera leite")
	check(state.call("cook", "milk") == "", "Alimentar vacas")
	state.call("dev_advance_time", 1800)
	check(state.call("collect", "cow_barn").get("milk", 0) == 2, "Vacas dão leite")
	check(state.call("buy_animal", "cow_brown") != "", "Dois leites ainda não liberam a caramelo (precisa de 8)")
	check(state.call("buy_upgrade", "mill") == "", "Comprar moinho")
	check(state.call("cook", "flour") == "", "Moer trigo")
	state.call("dev_advance_time", 300)
	check(state.call("collect", "mill").get("flour", 0) == 2, "Moinho dá farinha")
	check(state.call("has_upgrade", "workbench"), "Bancada precede abrigos")
	farm.call("_on_object_tapped", "place:mill")
	await _settle()
	var sheet: Control = main.find_child("Sheet", true, false)
	var cook_script: Script = load("res://scripts/ui/cook_panel.gd")
	var mill_panel: Control = cook_script.call("current")
	check(mill_panel != null and str(mill_panel.get("station_id")) == "mill" and mill_panel.find_child("Dish_flour", true, false) != null, "Toque no moinho abre seu painel, sem exigir bancada")
	cook_script.call("close_current", true)
	root.get_node("Events").emit_signal("sheet_close_requested")
	check(state.call("buy_upgrade", "dairy") == "", "Comprar queijaria")
	var milk: int = state.get("inventory").count("milk")
	check(state.call("cook", "cheese") == "", "Fazer queijo")
	check(state.get("inventory").count("milk") == milk - 2, "Queijo consome leite")
	state.call("dev_advance_time", 1200)
	check(state.call("collect", "dairy").get("cheese", 0) == 1, "Queijaria dá queijo")
	await process_frame
	await process_frame
	check(_yard(farm, "cows").size() == state.call("animal_count", "cow_barn"), "Vacas aparecem no mapa")
	check(_yard(farm, "hens").size() == state.call("animal_count", "chicken_coop"), "Cada galinha comprada aparece no mapa")
	check(_yard(farm, "chicks").size() == 3, "Com duas galinhas, os pintinhos aparecem")
	check(_yard(farm, "hens").any(func(hen: Node) -> bool: return hen.get("color") == "brown"), "Variedade correta no mapa")
	_produce("cow_barn", "milk", 1800, "milk", 8)
	check(state.call("buy_animal", "cow_brown") == "", "Comprar vaca caramelo")
	check(state.call("cook_many", "milk", 2) == "", "Alimentar duas vacas")
	state.call("dev_finish_timers")
	check(state.call("collect", "cow_barn").get("milk", 0) == 4, "Duas vacas dão 4 leites")
	check(state.call("buy_animal", "cow_spotted") != "", "Malhada espera 24 leites")
	state.call("dev_grant_upgrade", "cow_barn_2")
	_produce("cow_barn", "milk", 1800, "milk", 24)
	check(state.call("buy_animal", "cow_spotted") == "", "Comprar vaca malhada")
	var herd_save: Dictionary = state.call("to_dict").duplicate(true)
	state.call("from_dict", JSON.parse_string(JSON.stringify(herd_save)))
	check(state.call("animal_count", "cow_barn") == 3, "Rebanho salvo")
	check(state.call("animal_count", "chicken_coop") == 4, "Galinhas salvas")
	state.set("coins", 0)
	check(state.call("buy_animal", "cow_white") != "", "Compra inválida não altera rebanho")
	state.call("from_dict", herd_save)
	# Uma compra durante o timer só conta no lote seguinte.
	state.get("animals").erase("chicken_black")
	check(state.call("cook_many", "eggs", 3) == "", "Começar lotes com três galinhas")
	check(state.call("buy_animal", "chicken_black") == "", "Comprar a quarta durante produção")
	state.call("dev_finish_timers")
	check(state.call("collect", "chicken_coop").get("egg", 0) == 6, "Animal novo não aumenta lote em andamento")
	state.call("from_dict", herd_save)
	state.call("dev_unlock_everything")
	state.set("unlimited_storage", true)
	state.call("dev_add_items", 20)
	await create_timer(2.2).timeout
	main.get_node("Celebration").hide()
	await process_frame
	await process_frame
	farm.call("_zoom_at", farm.size / 2, 0.32)
	await _settle()
	_shot("animals_farm_overview")
	load("res://scripts/ui/sheet_builder.gd").call("open_animal_shop", "cow_barn")
	await _settle()
	_shot("animals_shop")
	root.get_node("Events").emit_signal("sheet_close_requested")
	state.call("cook", "eggs")
	state.call("cook", "milk")
	main.call("_on_world_requested", "farm", "recipe:eggs")
	await create_timer(1.2).timeout
	_shot("animals_feed")
	root.get_node("Events").emit_signal("sheet_close_requested")
	main.call("_on_world_requested", "farm", "recipe:cheese")
	await create_timer(1.2).timeout
	_shot("animals_dairy")
	root.get_node("Events").emit_signal("sheet_close_requested")
	load("res://scripts/ui/game_manual.gd").call("open_item", "milk")
	await _settle()
	_shot("animals_manual_milk")
	main.queue_free()
	await process_frame
	print("ANIMALS TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)


## Produz lotes reais (alimentar, esperar, recolher) até o contador `produce:<item>` chegar à meta.
func _produce(station: String, recipe: String, seconds: int, item: String, target: int) -> void:
	var guard := 0
	while state.get("progress").stat("produce:" + item) < target and guard < 20:
		guard += 1
		state.call("dev_add_items", 20)
		if state.call("cook_many", recipe, maxi(1, int(state.call("cook_max", recipe)))) != "":
			break
		state.call("dev_advance_time", seconds)
		state.call("collect", station)


func _shot(file_name: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		var folder := ProjectSettings.globalize_path("res://../build/screenshots/")
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png(folder + file_name + ".png")


func _settle() -> void:
	for _frame in 6:
		await process_frame
