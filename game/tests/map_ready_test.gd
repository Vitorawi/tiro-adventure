extends SceneTree
## O que aparece no mapa do Sítio já dá para usar: o quintal de brincadeiras só surge no capítulo 10 e o palco de truques só
## depois dos biscoitos, os dois com a novidade na faixa ("O quintal abriu!" + Ir). Toque de verdade.
## Com `--shots[=pasta]` (sem --headless) grava os estados em build/screenshots/<pasta>.

const Talk := preload("res://tests/helpers/talk.gd")

var failures := 0
var state: Node
var db: Node
var main: Control
var room: Control
var strip: Control
var places: GDScript
var shots := ""


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("MAPA PRONTO: " + message)


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots"):
			shots = argument.get_slice("=", 1) if "=" in argument else "quintal"
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	if shots == "":
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	db = root.get_node("Database")
	places = load("res://scripts/ui/places.gd")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", shots == "")
	_data()
	_mark("dados")
	await _open_farm()
	_mark("Sítio aberto")
	if room != null:
		await _chapters()
		_mark("capítulos")
		await _announce_yard()
		_mark("quintal")
		await _announce_stage()
		_mark("palco")
	print("map_ready_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _mark(part: String) -> void:
	print("  %5.1f s  %s" % [Time.get_ticks_msec() / 1000.0, part])


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func snap(label: String) -> void:
	if shots == "":
		return
	await wait(1.0)
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/%d" % [shots, root.size.x])
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func _strip_state() -> String:
	return "%s, à vista %s/%s, saindo %s, tipo %s, fala %s, bloqueios %s, folha %s" % [str((strip.get("_line") as Dictionary).get("key", "")), strip.visible, strip.is_visible_in_tree(), strip.get("_leaving"), strip.get("_kind"), str((strip.get("_voice") as Dictionary).get("text", "")), str(main.get("_row2_blockers")), str(main.get_node("Sheet").call("is_open"))]


func quiet() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		main.get(member).hide()


func tap(node: Control, context: String) -> void:
	check(node != null and node.is_visible_in_tree(), "falta à vista: " + context)
	if node == null or not node.is_visible_in_tree():
		return
	var at := node.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await process_frame


func take_all() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()


func close_panels() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	(load("res://scripts/ui/frame_panel.gd") as GDScript).call("close_current")


func seen(id: String) -> bool:
	return (room.find_child(id, true, false) as Sprite2D).visible


func focus(id: String) -> void:
	var sprite := room.find_child(id, true, false) as Sprite2D
	room.call("_tween_camera", sprite.transform * sprite.get_rect().get_center(), 0.62, 0.0)
	await wait(0.2)


# --- dados: a etapa do mapa acompanha a regra que abre ----------------------------------------------------

func _object(id: String) -> Dictionary:
	for data: Dictionary in db.room("farm").objects:
		if data.id == id:
			return data
	return {}


func _data() -> void:
	var opens := int(db.growth.week_play.days.ball)
	check(int(_object("week_yard").get("requirements", {}).get("story_day", 0)) == opens, "o desenho do quintal surge no capítulo da Bolinha (%d)" % opens)
	check(int(db.worlds.farm.places.week_yard.get("requirements", {}).get("story_day", 0)) == opens, "o lugar também")
	# O que a caixinha de um capítulo anuncia com um Ir próprio precisa abrir no primeiro passo do capítulo seguinte.
	state.reset()
	for index in range(1, 11):
		var go: Dictionary = db.progression.chapters[index - 1].get("opens", {}).get("go", {})
		if str(go.get("world", "")) != "farm":
			continue
		state.dev_content_day(index + 1)
		check(places.call("place_error", db.worlds.farm.places[go.place]) == "", "caixinha do capítulo %d leva a algo aberto" % index)


func _open_farm() -> void:
	state.reset()
	state.dev_jump_to_chapter(2)
	state.progress.seen["intro"] = true
	state.progress.seen["npc_intro:bloblo"] = true
	for lesson: Dictionary in db.week_tutorials:
		state.week.tutorial[lesson.id] = {"done": true}
	take_all()
	state.news.clear()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await wait(0.6)
	quiet()
	strip = main.get_node("TopBar").get("next_step")
	main.call("_on_world_requested", "farm", "")
	await wait(1.6)
	quiet()
	for view: Node in get_nodes_in_group("room_views"):
		if view.get("room_id") == "farm":
			room = view as Control
	check(room != null and room.is_visible_in_tree(), "Sítio aberto")
	if Talk.current() != null:
		Talk.close()  # uma conversa aberta no mapa recolhe a faixa
		await wait(0.8)


## Capítulo a capítulo: todo lugar desenhado (sem compra) abre ao toque, e o quintal só existe com brincadeira aberta.
func _chapters() -> void:
	for chapter: int in [2, 4, 5, 6, 10]:
		state.dev_content_day(chapter)
		state.news.clear()
		await process_frame
		check(seen("week_yard") == state.yard_open("ball"), "capítulo %d: quintal à vista = %s, brincadeira aberta = %s" % [chapter, seen("week_yard"), state.yard_open("ball")])
		check(seen("week_yard") == (chapter >= 5), "capítulo %d: quintal só a partir do 5" % chapter)
		check(seen("week_training") == (chapter >= 6), "capítulo %d: palco só depois dos biscoitos do capítulo 5" % chapter)
		for sprite: Sprite2D in room.get("_objects"):
			var action := str(_object(sprite.name).get("action", ""))
			if not sprite.visible or not action.begins_with("place:") or _object(sprite.name).has("upgrade"):
				continue
			check(places.call("place_error", db.worlds.farm.places[action.trim_prefix("place:")]) == "", "capítulo %d: %s está no mapa e não abre" % [chapter, sprite.name])
		if shots != "" and chapter in [2, 9]:
			await focus("week_yard")
			await snap("mapa_capitulo_%02d" % chapter)
			if chapter == 2:
				# Como era: o quintal inteiro à vista desde a chegada, com tudo trancado.
				var yard := room.find_child("week_yard", true, false) as Sprite2D
				yard.visible = true
				await snap("mapa_capitulo_02_antes")
				yard.visible = false


## Capítulo 5: primeiro os biscoitos; com eles prontos, "O palco abriu!" e o palco aparece.
func _announce_stage() -> void:
	load("res://scripts/ui/play_box.gd").call("close_current", true)
	await wait(0.4)
	state.dev_content_day(4)
	state.news.clear()
	for id: String in state.progress.main_quests(4):
		state.progress.claimed_quests[id] = true
	state._changed()
	state.dev_content_day(5)
	take_all()
	check(not seen("week_training"), "capítulo 5: sem biscoito, sem palco")
	check(str(state.trick_lesson_error("sit")) != "" and state.trick_lesson_cookies().is_empty(), "e a aula pediria um biscoito")
	state.news.clear()
	state.progress.claimed_quests["week_fetch"] = true
	state._count("week_oat_biscuit", 3)
	state._changed()
	take_all()
	await wait(0.5)
	check(state.progress.current_main_quest() == "week_sit", "com os biscoitos, o passo é o Senta (%s)" % state.progress.current_main_quest())
	check(seen("week_training"), "o palco aparece")
	check(str(state.news_now().get("text", "")) == "O palco abriu!", "a faixa anuncia o palco: %s" % str(state.news_now()))
	await focus("week_training")
	await snap("palco_abriu")
	await tap(strip.find_child("StepGo", true, false), "Ir do palco (faixa: %s)" % _strip_state())
	await wait(1.8)
	check(main.find_child("TrickNotebook", true, false) != null, "o Ir abre o caderno de truques")
	check(state.news_now().is_empty(), "a novidade do palco não volta")
	close_panels()
	await wait(0.4)


## Capítulo 4 → 5 de verdade: a caixinha traz "O quintal abriu!", o quintal aparece e o Ir abre as brincadeiras.
func _announce_yard() -> void:
	state.dev_content_day(4)
	for id: String in state.progress.main_quests(4).slice(0, -1):
		state.progress.claimed_quests[id] = true
	state.news.clear()
	state._changed()
	await wait(0.3)
	check(not seen("week_yard"), "ainda não no fim do capítulo 4")
	check(state.progress.current_main_quest() == "week_egg_dish", "falta o prato com ovo")
	places.call("open", "farm", "week_yard")
	await wait(0.3)
	check(main.find_child("YardMenu", true, false) == null, "o menu não abre antes da hora")
	await wait(3.5)  # o aviso usa a mesma faixa da novidade
	state.dev_set_phase("puppy")
	state._note_fed_dish("egg_mash")
	state._changed()
	take_all()
	await wait(0.5)
	check(state.progress.chapter_index() == 5 and state.progress.current_main_quest() == "week_fetch", "capítulo 5 começa na bolinha")
	check(seen("week_yard"), "o quintal aparece no Sítio")
	check(str(state.news_now().get("text", "")) == "O quintal abriu!", "a faixa anuncia: %s" % str(state.news_now()))
	quiet()
	await focus("week_yard")
	await snap("quintal_abriu")
	await tap(strip.find_child("StepGo", true, false), "Ir do quintal (faixa: %s)" % _strip_state())
	await wait(2.2)
	check(main.find_child("YardMenu", true, false) != null, "o Ir abre as brincadeiras")
	check(state.yard_error("ball") == "" and state.yard_error("catch") == "", "e a Bolinha e a Chuva já dão para jogar")
	await snap("brincadeiras")
