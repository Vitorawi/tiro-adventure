extends SceneTree
## O tutorial das brincadeiras, com toque de verdade: a Laís explica o caminho do quintal (`PathGuide`) e o atalho de pular
## dias na tela de crescer. Com `-- --shots` grava fotos e com `-- --movie` os quadros do filme, em
## build/screenshots/path_guide (sem --headless: xvfb-run godot --fixed-fps 60 --resolution 360x780).

const PATH := "res://scripts/ui/yard_path.gd"

var main: Node
var state: Node
var folder := ""
var shots := false
var movie := false
var frame := 0
var failures := 0
var said: Array[String] = []


func _initialize() -> void:
	shots = "--shots" in OS.get_cmdline_user_args()
	movie = "--movie" in OS.get_cmdline_user_args()
	folder = ProjectSettings.globalize_path("res://../build/screenshots/path_guide")
	if shots or movie: DirAccess.make_dir_recursive_absolute(folder)
	create_timer(900 if shots or movie else 200).timeout.connect(func() -> void:
		print("FAIL: tempo esgotado")
		quit(1))
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)


func roll(seconds: float) -> void:
	var drawn := shots or movie
	for i in int(ceil(seconds * 30.0)):
		if drawn: RenderingServer.render_loop_enabled = false
		await process_frame
		if drawn: RenderingServer.render_loop_enabled = movie
		await process_frame
		if movie:
			root.get_texture().get_image().save_jpg(folder.path_join("f_%05d.jpg" % frame), 0.93)
			frame += 1


func shot(label: String) -> void:
	if not shots: return
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_jpg(folder.path_join("%dx%d_%s.jpg" % [image.get_width(), image.get_height(), label]), 0.92)


func tap_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = down
		root.push_input(click, true)
		await process_frame


func path() -> Node:
	return load("res://scripts/ui/play_box.gd").call("current")


func guide() -> Node:
	return path().get("_guide") if path() != null else null


func talk_of(host: Node) -> Node:
	return host.get("talk") if host != null else null


## Passa as falas da conversa `which`, tocando onde a mãozinha mostra (ou em qualquer lugar). Uma foto de cada.
func hear(host: Node, which: String, beats: int, last_wait := 0.5) -> void:
	for wait in 90:
		if host != null and str(host.get("lesson")) == which and bool(talk_of(host).call("running")): break
		await roll(0.1)
	check(host != null and str(host.get("lesson")) == which, "devia estar contando '%s', está em '%s'" % [which, host.get("lesson") if host != null else "nada"])
	if host == null or str(host.get("lesson")) != which: return
	var talk := talk_of(host)
	check((talk.get("_beats") as Array).size() == beats, "%s: %d falas, esperava %d" % [which, (talk.get("_beats") as Array).size(), beats])
	for i in beats:
		for wait in 90:
			if bool(talk.call("ready_for_tap")): break
			await roll(0.1)
		await roll(0.9 if not movie else 1.5)
		var text := str(talk.get("_beats")[i].text)
		said.append(text)
		check(text.length() <= 44 and not text.contains("{"), "fala comprida ou sem trocar: " + text)
		check(int(talk.get("index")) == i, "%s: a fala %d passou sozinha" % [which, i])
		var strip := (talk.get("strip") as Control).get_global_rect()
		var screen := root.get_visible_rect()
		check(screen.encloses(strip), "%s: a faixa sai da tela" % which)
		var target: Rect2 = talk.call("target_rect")
		if target.has_area():
			check(screen.encloses(target) and not strip.intersects(target), "%s %d: o alvo está coberto ou fora da tela" % [which, i])
			if i == 0 or not movie:  # tocar fora não passa onde só vale o alvo
				pass
		await shot("%s%s_%d" % ["crescer_" if host != guide() else "", which, i + 1])
		await tap_at(target.get_center() if target.has_area() else Vector2(screen.size.x * 0.5, screen.size.y * 0.5))
		await roll(0.1)
	await roll(last_wait)


## Como se tivesse voltado da fase `index` com `stars` estrelas novas.
func come_back(index: int, stars: Dictionary) -> void:
	var box := path()
	if box != null:
		box.call("close", true)
		await roll(0.1)
	var before: Dictionary = state.call("yard_path")
	var script := load(PATH) as GDScript
	script.set("_went", {"index": index, "stars": int(before.stages[index].stars), "here": int(before.here), "total": int(before.stars)})
	state.week.play["path_stars"] = stars
	state.week.play["ball_level"] = 1 + stars.keys().filter(func(key: String) -> bool: return key.begins_with("ball")).size()
	state.week.play["rain_level"] = 1 + stars.keys().filter(func(key: String) -> bool: return key.begins_with("catch")).size()
	state.call("_sync_path_stats")
	root.get_node("Events").state_changed.emit()
	load("res://scripts/ui/yard_play.gd").call("menu")
	await roll(0.1)


func quiet(which: String) -> void:
	await roll(2.6)
	check(guide() == null or str(guide().get("lesson")) == "", which)


func _run() -> void:
	state = root.get_node("GameState")
	root.get_node("Events").state_changed.disconnect(Callable(root.get_node("SaveManager"), "_schedule_save"))
	root.size = Vector2i(root.size.x if shots or movie else 360, root.size.y if shots or movie else 780)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "puppy"
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.7).timeout
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 10)
	for mark: String in ["npc_intro:bloblo", "ui:growth_list", "yard_ball_tutorial", "yard_rain_tutorial"]:
		state.get("progress").seen[mark] = true
	state.week.play.erase("path_stars")
	state.get("progress").stats["arrival_box"] = 1
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()
	root.get_node("Events").world_requested.emit("farm", "")
	for i in 70:
		await create_timer(0.1).timeout
	# 1. A primeira vez: o caminho, os tocos, a fase 1 e as estrelas; o último toque já começa a brincadeira.
	load("res://scripts/ui/yard_play.gd").call("menu")
	await hear(guide(), "first", 4, 1.4)
	var yard: Node = load("res://scripts/ui/yard_play.gd").get("current")
	check(yard != null and is_instance_valid(yard), "o Jogar da conversa devia abrir a brincadeira")
	check(state.progress.seen.has("path:first"), "a primeira conversa ficou guardada")
	if yard != null and is_instance_valid(yard):
		await shot("first_5_jogo")
		load("res://scripts/ui/play_box.gd").set("back_to_path", false)
		yard.call("cancel")
	await roll(0.5)
	# 2. Voltou sem estrela: só um empurrãozinho, uma vez.
	await come_back(0, {})
	await hear(guide(), "retry", 1)
	check(path().get("_balloon") != null, "tocar na fase abre o balão")
	# 3. Com as primeiras estrelas: a fase 2 abriu, dá para repetir e o portão pede 12.
	await come_back(0, {"ball:1": 2})
	await hear(guide(), "stars", 4)
	check(path().get("_balloon") != null, "o fim da conversa abre o balão da fase 2")
	# 4. Na outra visita: para que servem as estrelas.
	await come_back(1, {"ball:1": 2, "catch:1": 2})
	await hear(guide(), "grow", 2)
	await come_back(2, {"ball:1": 2, "catch:1": 2, "ball:2": 1})
	await quiet("sem novidade, ninguém fala")
	# 5. O portão.
	await come_back(3, {"ball:1": 3, "catch:1": 3, "ball:2": 3, "catch:2": 3})
	await hear(guide(), "gate", 1, 0.2)
	await hear(guide(), "garden", 2)
	check(int(state.call("yard_gates_open")) == 1, "o portão abriu de verdade")
	# 6. A aba Progresso.
	await tap_at((main.find_child("ProgressTab", true, false) as Control).get_global_rect().get_center())
	await hear(guide(), "progress", 2)
	# 7. Estrelas que dão para pular um dia: a carinha leva ao Crescimento, que mostra o atalho.
	await come_back(6, {"ball:1": 3, "catch:1": 3, "ball:2": 3, "catch:2": 3, "ball:3": 2, "catch:3": 2})
	check(str(state.call("star_paw_error")) == "", "devia dar para pular: " + str(state.call("star_paw_error")))
	var total := int(state.progress.stat("play_stars"))
	await hear(guide(), "skip", 2, 1.2)
	var page: Node = load("res://scripts/ui/growth_page.gd").call("current")
	check(page != null, "a carinha abre o Crescimento")
	if page != null:
		await hear(page, "skip", 3, 0.6)
		var skip := page.find_child("SkipDay", true, false) as Control
		check(skip != null, "o atalho fica aberto no fim da conversa")
		var days := int(state.progress.stat("well_fed_day"))
		await shot("skip_fim")
		if skip != null:
			await roll(0.6)
			await tap_at(skip.get_global_rect().get_center())
			await roll(2.2)
			await shot("skip_pulou")
			check(int(state.progress.stat("well_fed_day")) == days + 1, "pulou um dia")
			check(int(state.progress.stat("play_stars")) == total, "o total de estrelas não desce")
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	await roll(0.4)
	# 8. Quem já jogava não ouve o começo de novo.
	for key: String in state.progress.seen.keys():
		if str(key).begins_with("path:"): state.progress.seen.erase(key)
	state.progress.seen["path:grow"] = true
	load("res://scripts/ui/yard_play.gd").call("menu")
	await quiet("quem já tem estrelas não ouve o começo")
	print("\n".join(said))
	print("TEST: PASS" if failures == 0 else "TEST: FAIL (%d)" % failures)
	if shots or movie: RenderingServer.render_loop_enabled = true
	quit(1 if failures > 0 else 0)
