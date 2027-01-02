extends "res://tests/screens_together_test.gd"
## Mapa das telas do começo até Dentinhos: abre cada uma, fotografa e mede o que há no alto e na barra de baixo. NÃO é teste.
## xvfb-run -a godot --path game --resolution 360x780 -s res://tests/screen_map_shots.gd -- [--only=a,b] [--out=mapa_telas] [--list]
## Tela nova: uma linha em `_cases()`. Medidas em build/screenshots/<out>/medidas.json.

var folder := ""
var measures: Dictionary = {}


func _initialize() -> void:
	load(UI + "path_guide.gd").set("enabled", false)
	_shoot.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for text: String in OS.get_cmdline_user_args():
		if text.begins_with("--%s=" % name):
			return text.get_slice("=", 1)
	return fallback


func _place(world: String, id: String) -> Callable:
	return func() -> void:
		await _travel(world)
		ui("places").call("open", world, id)


func _travel(place: String) -> void:
	events.world_requested.emit(place, "")
	await until(func() -> bool:
		var worlds := main.find_child("WorldsScreen", true, false)
		return worlds.get("current_world") == place and not bool(worlds.call("is_traveling")), 5.0)


func _room(world: String) -> Node:
	return main.find_child("World_" + world, true, false)


func _tray() -> Node:
	return main.find_child("PetCareTray", true, false)


func _press(node_name: String) -> void:
	var button := main.find_child(node_name, true, false) as Button
	if button == null:
		print("  sem o botão ", node_name)
		return
	button.pressed.emit()


func _party() -> Node:
	return main.get("_celebration")


func _stage(index: int) -> Callable:
	return func() -> void:
		await _travel("farm")
		ui("places").call("open", "farm", "week_yard")
		await wait(0.8)
		ui("play_box").call("current").call("play_stage", index)


func _named(id: String) -> Callable:
	return func() -> void: await open(id)


## nome: como abrir
func _cases() -> Dictionary:
	return {
		"aba_tiro": func() -> void: main.call("show_screen", &"pet"),
		"aba_mapa_casa": func() -> void: await _travel("house"),
		"aba_mapa_sitio": func() -> void: await _travel("farm"),
		"aba_mapa_vale": func() -> void:
			await _travel("farm")
			main.find_child("WorldsScreen", true, false).call("show_map"),
		"aba_missoes": func() -> void: main.call("show_screen", &"tasks"),
		"aba_mochila": func() -> void: main.call("show_screen", &"bag"),
		"mochila_item": func() -> void:
			main.call("show_screen", &"bag")
			await wait(0.3)
			main.find_child("BagScreen", true, false).call("show_item", "carrot"),
		"crescimento": _named("Crescimento"),
		"dia_e_noite": _named("Dia e noite"),
		"caderninho": _named("Caderninho"),
		"album": _named("Álbum"),
		"livro_receitas": _named("Livro de receitas"),
		"deposito_silo": _named("Mochila por cima"),
		"compra_construcao": _named("compra"),
		"banca_vovo": _named("banca"),
		"galinheiro": _named("galinheiro"),
		"caminho_quintal": _named("brincar"),
		"caminho_progresso": func() -> void:
			await open("brincar")
			await wait(0.5)
			_press("ProgressTab"),
		"pomar": _named("pomar"),
		"conversa": _named("conversa"),
		"fogao": _named("fogão"),
		"fogao_nomes": func() -> void:  # nomes de três linhas, com rostinho e estrelas
			var known: Dictionary = state.get("week").dishes
			known.clear()
			for item: String in ["potato", "pumpkin", "carrot", "corn", "oat", "banana"]:
				state.get("inventory").call("add", item, 6)
			for one: String in ["petisco:batata+abobora", "biscoito:batata+abobora", "sopinha:cenoura+batata+abobora", "mingau:aveia+banana", "papinha:batata+abobora", "petisco:abobora+milho"]:
				known["dish:" + one] = {"stars": 1 + known.size() % 3, "made": 2, "day": 1}
				state.get("progress").stats["feed:dish_" + one.replace(":", "_") + "_1"] = 1
				state.get("growth").tastes["dish_" + one.replace(":", "_") + "_1"] = ["liked", "odd", "grimace"][known.size() % 3]
			await open("fogão"),
		"caderneta": func() -> void: ui("growth_ui").call("history"),
		"fogao_inventar": func() -> void:
			await open("fogão")
			await wait(0.4)
			ui("cook_panel").call("current").call("_go_tab", true),
		"fogao_habilidades": func() -> void:
			await open("fogão")
			await wait(0.4)
			ui("cook_panel").call("current").call("go_skills", true),
		"bancada": func() -> void:
			await _travel("farm")
			_station("farm", "workbench"),
		"feirante_caixa": _place("farm", "week_cart"),
		"palco_truques": func() -> void:
			await _travel("farm")
			ui("trick_ui").call("open"),
		"sementes": func() -> void:
			await _travel("farm")
			_room("farm").call("open_plot_tray", 1, "", true),
		"roda_comida": func() -> void:
			main.call("show_screen", &"pet")
			await wait(0.5)
			_find_method("open_food_menu").call("open_food_menu"),
		"roda_banho": func() -> void:
			state.get("inventory").call("add", "puppy_shampoo", 2)
			main.call("show_screen", &"pet")
			await wait(0.5)
			_find_method("open_bath_menu").call("open_bath_menu"),
		"escolha_brincar": func() -> void:
			state.call("dev_set_phase", "teething")
			main.call("show_screen", &"pet")
			await wait(0.5)
			_find_method("open_play_choice").call("open_play_choice"),
		"lagoa_mapa": func() -> void:
			state.call("finish_fishing_tutorial")
			for one: String in ["bar", "stars", "map", "grow", "fish", "rare", "rod"]:
				state.call("learn_lake", "t_" + one)
			state.call("dev_give_rod", "bamboo_rod")
			state.get("inventory").call("add", "bait_worm", 9)
			await _travel("farm")
			ui("lake_game").call("open", main),
		"almanaque_peixe": func() -> void:
			state.call("note_almanac_open")
			ui("fish_almanac").call("open", main, "fish_tilapia"),
		"almanaque": func() -> void: ui("fish_almanac").call("open", main),
		"bolinha_inicio": _stage(0),
		"bolinha_jogo": func() -> void:
			await (_stage(0) as Callable).call()
			await wait(0.6)
			var game := ui("yard_play").get("current") as Node
			if game == null:
				game = _find_method("skip_start")
			game.call("skip_start"),
		"chuva_inicio": func() -> void:
			state.call("dev_rain_ready", 1)
			await (_stage(1) as Callable).call(),
		"aula_truque": func() -> void:
			state.call("dev_lesson_ready", "sit")
			ui("trick_lesson").call("open", main, "sit"),
		"show_truques": func() -> void:
			state.call("dev_show_ready", 2)
			ui("trick_lesson").call("open_show", main, 0),
		"cozinhar_junto": func() -> void:
			ui("cook_together").call("open", main, {"name": "Sopinha", "output": "vegetable_soup", "items": ["carrot", "potato"], "mastery_key": "", "cook": func(_s: int, _t: bool) -> String: return "x"}),
		"almoco": func() -> void: ui("farewell_page").call("open"),
		"configuracoes": func() -> void: ui("settings_panel").call("open"),
		"como_fazer": func() -> void: ui("task_help").call("open", "item", "pumpkin"),
		"capitulos": func() -> void: ui("story_book").call("open"),
		"lugares": func() -> void:
			await _travel("farm")
			events.sheet_requested.emit("Lugares", ui("places").call("world_list", "farm")),
		"cartao_capitulo": func() -> void: _party().call("show_chapter", 3, ["world:farm"] as Array[String]),
		"cartao_para_tiro": func() -> void:
			state.get("inventory").call("add", "chew_ring", 1)
			_party().call("show_for_tiro", "chew_ring"),
		"cartao_presente": func() -> void: _party().call("show_gift", "chew_ring", "bloblo"),
		"cartao_truque": func() -> void: _party().call("show_trick", "sit"),
		"cerimonia": func() -> void:
			state.call("dev_set_phase", "teething")
			main.get("_growth_ceremony").call("open", "teething")
			await wait(0.4)
			main.get("_growth_ceremony").call("show_card"),
		"achado_faro": func() -> void:
			await _travel("farm")
			ui("find_bubble").call("open", main, {"item": "stone", "find": "", "origin": Vector2(180, 420), "name": "Pedrinha"}),
		"aviso_info_tiro": _notice("pet", "info", "Guardado na Mochila"),
		"aviso_erro_tiro": _notice("pet", "error", "Faltam 20 moedas"),
		"aviso_erro_sitio": _notice("map", "error", "Silo cheio"),
		"aviso_ouro_sitio": _notice("map", "gold", "Nível novo na cozinha!"),
		"aviso_erro_mochila": _notice("bag", "error", "Silo cheio"),
		"aviso_erro_missoes": _notice("tasks", "error", "Silo cheio"),
		"aviso_erro_no_fogao": func() -> void:
			await open("fogão")
			await wait(0.4)
			events.notice_requested.emit("error", "Falta 1 batata", ""),
		"aviso_erro_na_banca": func() -> void:
			await open("banca")
			await wait(0.4)
			events.notice_requested.emit("error", "Faltam 20 moedas", ""),
		"aviso_ouro_na_banca": func() -> void:
			await open("banca")
			await wait(0.4)
			events.notice_requested.emit("gold", "Mestre da sopinha!", ""),
		"ferramentas_dev": func() -> void: events.sheet_requested.emit("Ferramentas DEV", ui("dev_panel").call("panel")),
	}


func _notice(tab: String, kind: String, text: String) -> Callable:
	return func() -> void:
		if tab == "map":
			await _travel("farm")
		else:
			main.call("show_screen", StringName(tab))
		await wait(0.5)
		events.notice_requested.emit(kind, text, "")


func _find_method(method: String, from: Node = null) -> Node:
	var start: Node = from if from != null else main
	for child: Node in start.get_children():
		if child.has_method(method):
			return child
		var found := _find_method(method, child)
		if found != null:
			return found
	return null


func _shoot() -> void:
	folder = ProjectSettings.globalize_path("res://../build/screenshots/%s/" % _arg("out", "mapa_telas"))
	DirAccess.make_dir_recursive_absolute(folder)
	var only := _arg("only", "")
	var first := true
	for id: String in _cases():
		if only != "" and id not in only.split(","):
			continue
		if main != null:
			main.free()
		if first:
			await _setup()
		else:
			await _again()
		first = false
		Motion.reduced = false
		screens = _screens()
		state.call("_grant_upgrade", "workbench")
		state.get("progress").stats["talk:merchant"] = 1
		await (_cases()[id] as Callable).call()
		await wait(1.1 if id.begins_with("aviso") else 2.2)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder + id + ".png")
		measures[id] = _measure()
		print(id, " ok")
	FileAccess.open(folder + "medidas.json", FileAccess.WRITE).store_string(JSON.stringify(measures, " "))
	quit()


## Como o `_setup` do teste, mas sem mexer de novo no SaveManager (que já saiu).
func _again() -> void:
	var stub := Node.new()
	stub.name = "SaveManager"
	root.add_child(stub)
	await _setup()


## Botões visíveis, com nome, texto e retângulo, e o que a casca mostra.
func _measure() -> Dictionary:
	var list: Array = []
	_collect(root, list)
	return {"hud": (main.get("_hud") as Control).is_visible_in_tree(), "hud_blockers": (main.get("_hud_blockers") as Dictionary).keys(),
		"tab_blockers": (main.get("_tab_blockers") as Dictionary).keys(), "buttons": list}


func _collect(node: Node, list: Array) -> void:
	for child: Node in node.get_children():
		if child is CanvasLayer and not (child as CanvasLayer).visible:
			continue
		if child is CanvasItem and not (child as CanvasItem).visible:
			continue
		if child is BaseButton:
			var box := (child as Control).get_global_rect()
			if box.intersects(Rect2(0, 0, root.size.x, root.size.y)):
				list.append([str(child.name), str(child.get("text")), roundi(box.position.x), roundi(box.position.y), roundi(box.size.x), roundi(box.size.y)])
		_collect(child, list)
