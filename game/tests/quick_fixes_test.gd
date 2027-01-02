extends SceneTree
## Ajustes de 01/01/2027: atalhos DEV de estrelas (quintal, lagoa e caixa), balão do achado que fecha ao tocar fora, "Ir" de
## brincar com o menu aberto, texto longe do braço de quem fala e desenho das plaquinhas dentro do disco.
## Fotos: godot --path game --resolution 360x780 -s res://tests/quick_fixes_test.gd -- --shots

var failures := 0
var state: Node
var main: Control
var shots := "--shots" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Ajustes: " + message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func node(id: String) -> Control:
	return main.find_child(id, true, false) as Control


func tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame


func shot(id: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/quick_fixes/")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder + id + ".png")


func stat(key: String) -> int:
	return int(state.get("progress").stat(key))


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	load("res://scripts/ui/path_guide.gd").set("enabled", false)
	load("res://scripts/ui/home_pace.gd").set("enabled", false)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("dev_jump_to_chapter", 6)
	state.call("finish_home_tour")
	state.call("finish_food_lesson")
	state.call("finish_fishing_tutorial")
	for one: String in ["bar", "stars", "map", "grow", "fish", "rare", "rod"]:
		state.call("learn_lake", "t_" + one)
	for npc: String in ["bloblo", "lais", "merchant"]:
		state.get("progress").seen["npc_intro:" + npc] = true
	state.call("dev_grant_upgrade", "silo")
	state.call("dev_give_rod", "bamboo_rod")
	state.call("dev_fill_needs")
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 12)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.6)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	await _marks()
	await _bubble()
	await _play()
	await _lake()
	await _box()
	_panel()
	print("TEST: PASS" if failures == 0 else "TEST: FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


## Todo desenho de plaquinha cabe no disco, no Sítio e na Praça.
func _marks() -> void:
	main.call("_on_world_requested", "farm", "")
	await wait(2.0)
	var kind: GDScript = load("res://scripts/world/place_mark.gd")
	var seen := 0
	for mark: Node in root.find_children("Mark_*", "", true, false):
		var picture: Texture2D = mark.get("_picture")
		var image := picture.get_image()
		if image.is_compressed():
			image.decompress()
		var middle := Vector2(image.get_size()) / 2.0
		var far := 0.0
		for y in range(0, image.get_height(), 2):
			for x in range(0, image.get_width(), 2):
				if image.get_pixel(x, y).a > 0.25:
					far = maxf(far, middle.distance_to(Vector2(x, y)))
		far *= float(kind.get("ART")) / maxf(image.get_width(), image.get_height())
		check(far <= float(kind.get("DISC_R")), "%s: o desenho passa do disco (%.1f)" % [mark.name, far])
		seen += 1
	check(seen >= 10, "plaquinhas conferidas: %d" % seen)
	var farm: Control = main.get_node("%WorldsScreen").get("_views")["farm"]
	if shots:
		farm.call("point_at", "place:silo", 0.1)
		await wait(2.2)
	await shot("2_silo")


## O balão do achado some assim que se toca fora, e o toque nele ainda abre a coleção.
func _bubble() -> void:
	var begun := Time.get_ticks_usec()
	state.call("show_find", {"items": {"map_piece_1": 1}, "coins": 0, "label": "", "icon": "", "new": ["map_piece_1"], "origin": Vector2(180, 500)})
	print("abrir o balão: %.1f ms" % ((Time.get_ticks_usec() - begun) / 1000.0))
	await process_frame
	await process_frame
	check(node("FindBubble") != null, "o balão abre")
	if shots: await wait(0.8)
	await shot("1_achado")
	await tap(Vector2(20, 640))
	await wait(0.2)
	check(node("FindBubble") == null, "tocar fora fecha o balão na hora")


## Brincar: o Ir da home abre o caminho do quintal, e o atalho DEV dá as estrelas ali mesmo.
func _play() -> void:
	main.call("show_screen", &"pet")
	await wait(0.4)
	load("res://scripts/ui/places.gd").call("go", {"screen": "pet", "care": "ball"})
	await wait(0.9)
	check(node("PathTab") != null, "o Ir de brincar abre o menu")
	if node("PathTab") == null:
		return
	check(node("DevSkip") == null, "nenhum atalho DEV fora do menu")
	await shot("14_brincar")
	var before := stat("path_stars")
	state.call("dev_skip_stage", 3)
	await wait(0.1)
	check(stat("path_stars") == before + 3, "pular dá 3 estrelas (%d -> %d)" % [before, stat("path_stars")])
	check(node("PathTab") != null, "o caminho segue aberto")
	await wait(2.6)
	await shot("25_quintal")
	check(node("PathTab") != null, "e não fecha depois")
	for i in 9:
		if state.call("dev_skip_stage", 3).has("error"):
			state.call("open_yard_gate", state.call("yard_gates_open"))
	check(stat("path_gate") >= 1 and stat("path_stage") > 5, "pulando fases chega ao portão")
	load("res://scripts/ui/play_box.gd").call("close_current", true)
	await wait(0.3)


func _lake() -> void:
	var maker: GDScript = load("res://scripts/ui/lake_game.gd")
	maker.call("open", main)
	await wait(2.5)
	var game: Control = maker.get("current")
	check(str(game.get("phase")) == "map", "a lagoa abre no mapa")
	check(game.find_child("DevSkip", true, false) == null, "nenhum atalho DEV na lagoa")
	await shot("25_lagoa")
	state.get("fishing").stars.erase("fish_barrigudinho")
	state.call("_sync_path_stats")
	var before := stat("lake_stars")
	state.call("dev_skip_fish", 3, "fish_barrigudinho")
	check(stat("lake_stars") == before + 3, "o peixe chega com 3 estrelas (%d -> %d)" % [before, stat("lake_stars")])
	check(str(game.get("phase")) == "map", "continua no mapa")
	check(str(state.call("dev_skip_fish", 2, "", true).get("fish", "")) != "" and stat("lake_rare") == 1, "raro pelo atalho")
	await wait(2.5)
	await shot("25_lagoa_depois")
	# Fim da pesca: Continuar é o botão verde e volta ao mapa.
	game.call("new_round")
	await wait(0.3)
	game.set("outcome", state.call("dev_skip_fish", 1))
	check((game.get("outcome") as Dictionary).has("stars"), "resultado de pesca")
	game.call("_show_card")
	await wait(3.0)
	await shot("6_fim_estrelas")
	var go := game.find_child("ResultMap", true, false) as Button
	check(go != null and go.text == "Continuar", "há um Continuar no fim da pesca")
	if go != null:
		go.pressed.emit()
	await wait(0.3)
	check(str(game.get("phase")) == "map", "Continuar volta ao mapa")
	# O cartão antigo (lenda) tem os mesmos botões.
	game.call("new_round")
	var card: Control = load("res://scripts/ui/lake_result.gd").new()
	game.add_child(card)
	card.z_index = 60
	card.call("setup", game, state.call("dev_skip_fish", 1, "fish_lambari"))
	await wait(1.2)
	check((card.find_child("ResultMap", true, false) as Button) != null, "Continuar também no cartão antigo")
	await shot("6_fim_antigo")
	card.queue_free()
	game.call("leave")
	await wait(0.4)


func _box() -> void:
	state.get("progress").seen["npc_intro:merchant"] = true
	check(bool(state.call("box_open")), "a caixa chegou")
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")
	await wait(2.5)
	var board := node("BoxBoard")
	check(board != null, "a caixa abre")
	if board == null:
		return
	await shot("25_caixa")
	var before: int = state.call("box_stars")
	var closed := stat("box_closed")
	check(board.find_child("DevSkip", true, false) == null, "nenhum atalho DEV na caixa")
	check((board.find_child("BoxHelp", true, false) as Control).is_visible_in_tree(), "o ? está sempre à vista")
	# Prato que não encaixa neste pedido nem aparece na prateleira.
	var odd := "dish_petisco_arroz+peixe_1"
	root.get_node("Database").call("ensure_dish", odd)
	state.get("inventory").add(odd, 1)
	root.get_node("Events").state_changed.emit()
	await wait(0.4)
	check(not (state.call("box_barred", odd) as Dictionary).is_empty() and not (board.get("_cards") as Dictionary).has(odd), "prato que não encaixa não aparece")
	check(state.call("dev_fill_box", 6) == "", "pelo menu DEV")
	state.call("box_send")
	check(int(state.call("box_stars")) == before + 6 and stat("box_closed") == closed + 1, "a caixa vai com 6 estrelas")
	check(state.call("dev_fill_box", 1) == "" and int(state.call("box_send").stars) == 1, "e com 1 quando se quer")
	await wait(1.0)
	await shot("25_caixa_fechando")


func _panel() -> void:
	var panel: GDScript = load("res://scripts/ui/dev_panel.gd")
	panel.set("_page", "stars")
	var content: Control = panel.call("panel")
	root.add_child(content)
	check(content.find_children("*", "Button", true, false).size() > 20, "aba Estrelas do painel DEV")
	content.queue_free()
