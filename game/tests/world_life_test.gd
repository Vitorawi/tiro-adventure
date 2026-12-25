extends SceneTree
## Construções/expansões e reações a ações reais do GameState, sem gravar save pessoal.

var failures: int = 0
var state: Node
var main: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Vida no mundo: " + message)


func _run() -> void:
	# Consulta das salas sem esperar a viagem; a animação tem teste próprio em world_selector_test.
	Motion.reduced = true
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	# Relógio fixo ao meio-dia local: sem foto noturna, desejo ou janela de amigos dependendo da hora real.
	state.set_script(load("res://tests/helpers/economy_clock.gd"))
	state.call("set_clock", 1792411200.0 + 3.0 * 3600.0)
	state.call("reset")
	state.call("dev_complete_quest", "bloblo_meet")  # vovó Bloblo já emprestou o canteiro
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.call("_on_world_requested", "farm", "")
	await create_timer(0.4).timeout
	var farm: Control = main.find_child("World_farm", true, false)
	var dog: Node2D = farm.get("_dog")
	var greenhouse: Sprite2D = farm.find_child("greenhouse", true, false)
	var orchard: Sprite2D = farm.find_child("orchard", true, false)
	check(greenhouse.self_modulate.a == 0.0, "Construções ainda não compradas invisíveis")
	# Antes do capítulo do pomar fica a árvore pintada com a plaquinha de cadeado; a macieira com cerca só depois.
	check(orchard.self_modulate.a == 0.0 and farm.find_child("sign_orchard", true, false).visible, "Pomar trancado: árvore com cadeado")
	var gh_sign: Sprite2D = farm.find_child("sign_greenhouse", true, false)
	var sale: int = state.get("unlocked_plots")
	check(gh_sign != null and farm.call("plot_view", sale).call("layers").sign, "Placas de compra existem (estufa e canteiro à venda)")
	_shot("farm_expansion_start")
	var nav: AStarGrid2D = farm.get("_nav")
	var gh_solid := Vector2i((greenhouse.position - Vector2(0, 30)) / 8.0)
	check(nav.is_point_solid(gh_solid), "Tiro não entra no chão da estufa (nem fechada)")
	# Colheita real e caminho da reação: deve continuar contornando canteiros.
	check(state.call("plant", 1, "carrot") == "", "Plantar cenoura")
	state.get("plots")[1].ready_at = 0.0
	check(not (state.call("harvest", 1) as Dictionary).is_empty(), "Colher cenoura")
	check(dog.get_meta("last_reaction", "") == &"harvest", "Tiro reage à colheita")
	var before_walk := dog.position
	# Espera por condição (com limite), não por tempo fixo: o portão roda três processos ao mesmo tempo.
	var waited := 0
	while dog.position.distance_to(before_walk) <= 1.0 and waited < 180:
		await process_frame
		waited += 1
	check(dog.position.distance_to(before_walk) > 1.0, "Tiro interrompe o passeio e se aproxima da colheita")
	# O filhote é desenhado quadro a quadro também no Sítio (sem sprite): confere o gesto pedido e o que ele desenha.
	var deadline := Time.get_ticks_msec() + 10000
	while str(dog.get("_action")) != "eat" and Time.get_ticks_msec() < deadline:
		await create_timer(0.1).timeout
	check(str(dog.get("_action")) == "eat", "Tiro chega e cheira a colheita")
	var figure: Node2D = dog.get("_figure")
	check(dog.get("_sprite") == null and figure != null and str(figure.call("current_pose")) == "sniff", "filhote fareja a colheita no desenho quadro a quadro")
	if "--screenshots" in OS.get_cmdline_user_args():
		await create_timer(1.1).timeout
		_shot("tiro_harvest_reaction")
	state.call("dev_grant_upgrade", "farm")
	state.call("dev_set_phase", "explorer")
	state.call("dev_add_coins", 2000)
	state.set("unlimited_storage", true)
	state.call("dev_add_items", 20)
	check(state.call("buy_upgrade", "greenhouse") == "", "Comprar estufa abre a expansão pela ação real")
	check(dog.get_meta("last_reaction", "") == &"build", "Tiro comemora a construção")
	check(greenhouse.self_modulate.a == 1.0, "Compra revela estufa imediatamente")
	check(not state.call("has_upgrade", "orchard"), "Comprar estufa não libera o pomar")
	# Um save com compras antigas também revela as novas construções/áreas.
	state.call("dev_unlock_everything")
	state.get("animals")["chicken_white"] = 1
	state.call("dev_add_coins", 3000)
	for id: String in root.get_node("Database").get("animals"):
		if int(state.get("animals").get(id, 0)) > 0:
			continue  # Abrigos já entregaram o primeiro animal.
		check(state.call("buy_animal", id) == "", "Comprar variedades para conferir caminhos")
	await create_timer(2.2).timeout
	main.get_node("Celebration").hide()
	await process_frame
	await process_frame
	check(greenhouse.self_modulate.a == 1.0 and orchard.self_modulate.a == 1.0, "Construções compradas aparecem")
	check(not gh_sign.visible, "Placa de compra some depois da compra")
	check(nav.is_point_solid(gh_solid), "Estufa comprada continua ocupando o chão")
	var bloblo_point := Vector2((farm.get("_room") as Dictionary).points.npc_bloblo[0], (farm.get("_room") as Dictionary).points.npc_bloblo[1])
	check(not (farm.call("find_path", dog.position, bloblo_point) as PackedVector2Array).is_empty(), "Casa é alcançável")
	farm.call("_zoom_at", farm.size / 2.0, 0.3)
	await create_timer(0.3).timeout
	_shot("farm_expansion_built")
	farm.call("point_at", "place:orchard")
	await create_timer(0.3).timeout
	_shot("farm_orchard_focus")
	var bench: Sprite2D = farm.find_child("workbench", true, false)
	check(bench.self_modulate.a == 1.0, "Bancada aparece")
	state.set("unlimited_storage", true)
	state.call("dev_add_items", 20)
	check(state.call("cook", "plank") == "", "Produzir tábua")
	state.call("dev_finish_timers")
	farm.call("_animate_objects")
	check(dog.get_meta("last_reaction", "") == &"ready", "Tiro percebe estação pronta")
	check(not (state.call("collect", "workbench") as Dictionary).is_empty(), "Recolher tábua")
	check(dog.get_meta("last_reaction", "") == &"collect", "Tiro comemora a coleta")
	main.call("_on_world_requested", "house", "")
	await create_timer(0.3).timeout
	var house: Control = main.find_child("World_house", true, false)
	_shot("house_buildings")
	main.call("_on_world_requested", "village", "")
	await create_timer(0.3).timeout
	var village: Control = main.find_child("World_village", true, false)
	check(village.find_child("stall_extension", true, false).self_modulate.a == 1.0, "Banca extra aparece")
	check(village.find_child("atelier_station", true, false).self_modulate.a == 1.0, "Oficina da Laís aparece")
	_shot("village_buildings")
	for room: Control in [farm, house, village]:
		_check_paths(room)
	# Caminha do Tiro: presente grátis, e o Tiro passa a dormir nela (no chão).
	state.get("progress").owned.erase("dog_bed")  # dev_unlock_everything já comprou
	state.call("dev_add_coins", 0)  # só para emitir state_changed
	await process_frame
	var house_dog: Node2D = house.get("_dog")
	check(not (house_dog.get("sleep_point") as Vector2).is_equal_approx(house.call("_point", "bed_sleep")), "Sem caminha, o Tiro não dorme nela")
	state.get("inventory").call("remove", "bed_gift", int(state.get("inventory").call("count", "bed_gift")))  # dev_add_items deu 20
	check(state.call("upgrade_error", "dog_bed") != "", "Caminha exige o presente")
	state.get("inventory").call("add", "bed_gift", 1)
	var coins_before: int = state.get("coins")
	check(state.call("buy_upgrade", "dog_bed") == "", "Comprar a caminha com o presente")
	check(state.get("coins") == coins_before, "Caminha não custa moedas")
	check(state.get("inventory").call("count", "bed_gift") == 0, "Comprar consome o presente")
	check((house_dog.get("sleep_point") as Vector2).is_equal_approx(house.call("_point", "bed_sleep")), "Com caminha, sleep_point = bed_sleep")
	check(house.find_child("dog_bed", true, false).self_modulate.a == 1.0, "Caminha aparece na casa")
	_shot("house_bed")
	# Dormindo/fora do mapa não reage nem acorda por causa de uma produção.
	state.call("set_sleeping", true)
	var village_dog: Node = village.get("_dog")
	var before: Variant = village_dog.get_meta("last_reaction", "")
	village_dog.call("react_at", &"build", Vector2(300, 220))
	check(village_dog.get_meta("last_reaction", "") == before, "Não acorda o Tiro para comemorar")
	state.call("set_sleeping", false)
	main.call("show_screen", &"pet")
	# A referência vem DEPOIS de trocar de tela e assentar: acordar e abrir o Tiro ainda dispara eventos reais.
	for i: int in 4: await process_frame
	var hidden_before: Variant = village_dog.get_meta("last_reaction", "")
	village_dog.call("react_at", &"happy", Vector2(300, 220))
	check(village_dog.get_meta("last_reaction", "") == hidden_before, "Não reage em mapa oculto")
	main.queue_free()
	await process_frame
	print("WORLD LIFE TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)


## Verifica os segmentos completos após todas as construções estarem no chão.
func _check_paths(room: Control) -> void:
	var data: Dictionary = root.get_node("Database").call("room", room.get("room_id"))
	var obstacles: Array[PackedVector2Array] = []
	for object: Dictionary in data.objects:
		# Obra comunitária ainda não começada não ocupa o chão (só a marcação translúcida).
		# Lembrança da Casa ainda não ganha (troféu de lenda) também não.
		var waiting: bool = object.get("requirements", {}).has("house") and not bool(root.get_node("GameState").call("house_has", str(object.id)))
		if object.has("footprint") and not object.has("project") and not waiting:
			obstacles.append(_polygon(object.footprint))
	for obstacle: Dictionary in data.get("obstacles", []):
		obstacles.append(_polygon(obstacle.polygon))
	var dog: Node2D = room.get("_dog")
	var start := dog.position
	for attempt in 60:
		var target: Vector2 = room.call("random_floor_point", start)
		var path: PackedVector2Array = room.call("find_path", start, target)
		check(not path.is_empty(), "Destino continua alcançável depois das compras")
		for i in range(1, path.size()):
			var steps := maxi(1, ceili(path[i - 1].distance_to(path[i])))
			for step in range(steps + 1):
				var point := path[i - 1].lerp(path[i], float(step) / steps)
				for area: PackedVector2Array in obstacles:
					check(not room.get_script().call("point_in_polygon", point, area), "Caminho contorna construções compradas em " + str(room.get("room_id")))
		start = target


func _polygon(values: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for value: Array in values:
		result.append(Vector2(value[0], value[1]))
	return result


func _shot(file_name: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		var folder := ProjectSettings.globalize_path("res://../build/screenshots/")
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png(folder + file_name + ".png")
