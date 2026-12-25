extends SceneTree
## Prancha das quatro abas (home nova, E6): Tiro, Mapa, Missões e Mochila lado a lado, uma linha por coisa que o jogo
## tem a dizer (pedido, prêmio, presente, novidade e aviso). NÃO é teste.
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/home_tabs_shots.gd -- [--out=home_e6]
## Telas em build/screenshots/<out>/<largura>/ e a prancha em <out>/prancha_<largura>.png. Repetir em 390x844 e 412x915.

const STATES := [["pedido", "Pedido"], ["premio", "Prêmio"], ["presente", "Presente"], ["novidade", "Novidade"], ["aviso", "Aviso"]]
const TABS := [[&"pet", "Tiro"], [&"map", "Mapa"], [&"tasks", "Missões"], [&"bag", "Mochila"]]
const SHOWN := 300.0  # largura de cada tela na prancha
const GAP := 16.0
const SIDE := 120.0
const TOP := 52.0

var state: Node
var main: Control
var folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--%s=" % name):
			return argument.get_slice("=", 1)
	return fallback


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	var out := ProjectSettings.globalize_path("res://").path_join("../build/screenshots").path_join(_arg("out", "home_e6")).simplify_path()
	folder = out.path_join(str(root.size.x))
	DirAccess.make_dir_recursive_absolute(folder)
	_setup()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _wait(1.0)
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		main.get(member).hide()
	var shots: Dictionary = {}
	for entry: Array in STATES:
		await _enter_state(str(entry[0]))
		for tab: Array in TABS:
			shots["%s_%s" % [entry[0], tab[0]]] = await _shot(str(entry[0]), tab[0])
	await _board(shots, out.path_join("prancha_%d.png" % root.size.x))
	await _idle_shot()
	print("home_tabs_shots: ", out)
	quit()


## Capítulo 5, filhote, sem lições nem cerimônias na frente, com um pouco de cada coisa na Mochila.
func _setup() -> void:
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_jump_to_chapter(4)
	state.dev_set_phase("puppy")
	state.finish_food_lesson()
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[lesson.id] = {"done": true}
	for phase: String in state.growth.ceremonies:
		state.growth.ceremonies[phase].seen = true
	for npc: String in root.get_node("Database").npcs:
		state.progress.seen["npc_intro:" + npc] = true
	for item: String in ["carrot", "potato", "egg"]:
		if root.get_node("Database").items.has(item):
			state.inventory.add(item, 4)
	state.progress.stats["harvest:carrot"] = 4  # a primeira colheita abre a Mochila
	for id: String in root.get_node("Database").quests:
		state.progress.seen["talk:quest:" + id] = true  # a fala de apresentação de cada pedido já passou
	state.set("coins", 308)


func _enter_state(id: String) -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()
	state.inventory.remove("chew_ring", state.inventory.count("chew_ring"))
	match id:
		"premio":
			state.call("_queue_prize", {"id": "foto:1", "npc": "bloblo", "bone": true, "main": "week_hen", "chapter": 5,
				"rewards": {"coins": 15, "items": {"egg": 1}}})
		"presente":
			state.inventory.add("chew_ring", 1)
		"novidade":
			state.news.append("chapter:5")
	state.call("_changed")
	await _wait(0.4)


func _shot(id: String, tab: StringName) -> Image:
	var notice: Object = main.get("_notice")
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	if tab == &"map":
		root.get_node("Events").world_requested.emit("farm", "")
		await _wait(1.8)
	else:
		main.call("show_screen", tab)
		await _wait(1.2)
	if id == "aviso":
		notice.notify("info", "Colheu 3 Cenouras", root.get_node("Database").item_icon("carrot"))
		await _wait(0.9)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%s_%s.png" % [id, tab]))
	return image


## Quinze segundos parada no Mapa: a mãozinha no Ir.
func _idle_shot() -> void:
	await _enter_state("pedido")
	root.get_node("Events").world_requested.emit("farm", "")
	await _wait(1.8)
	main.find_child("WorldsScreen", true, false).call("advance_idle", 16.0)
	for i in 3:
		await _wait(0.35)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("parada_map_%d.png" % i))


func _board(shots: Dictionary, path: String) -> void:
	var tall := roundf(SHOWN * root.size.y / root.size.x)
	var view := SubViewport.new()
	view.size = Vector2i(int(SIDE + (SHOWN + GAP) * TABS.size() + GAP), int(TOP + (tall + GAP) * STATES.size() + GAP))
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var paper := ColorRect.new()
	paper.color = Color("fff6e4")
	paper.size = Vector2(view.size)
	view.add_child(paper)
	for column in TABS.size():
		_word(paper, str(TABS[column][1]), Rect2(SIDE + (SHOWN + GAP) * column, 8.0, SHOWN, 36.0))
	for row in STATES.size():
		var y := TOP + (tall + GAP) * row
		_word(paper, str(STATES[row][1]), Rect2(4.0, y, SIDE - 8.0, 60.0))
		for column in TABS.size():
			var picture := TextureRect.new()
			picture.texture = ImageTexture.create_from_image(shots["%s_%s" % [STATES[row][0], TABS[column][0]]])
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			picture.position = Vector2(SIDE + (SHOWN + GAP) * column, y)
			picture.size = Vector2(SHOWN, tall)
			paper.add_child(picture)
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)


func _word(parent: Control, text: String, rect: Rect2) -> void:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", load("res://assets/fonts/font_wood.tres"))
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color("5a3214"))
	parent.add_child(label)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
