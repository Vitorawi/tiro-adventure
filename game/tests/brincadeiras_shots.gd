extends SceneTree
## Capturas da Chuva de petiscos e da Corrida no quintal (arte do Scenario). Não é teste de regra: mede o que cabe na tela e grava PNGs.
## Rodar sem --headless: godot --path game --resolution 360x780 -s res://tests/brincadeiras_shots.gd -- --out=brincadeiras_v2

var state: Node
var main: Node
var failures := 0
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "brincadeiras_v2"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(90).timeout.connect(func() -> void:
		push_error("BRINCADEIRAS SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error("BRINCADEIRAS SHOTS: " + label)


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to
	event.relative = to - from
	root.push_input(event, true)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func open_mode(mode: String) -> Node:
	var old := main.get_node_or_null("YardPlay")
	if old != null: old.call("cancel")
	await process_frame
	_hide_modals()
	load("res://scripts/ui/yard_play.gd").call("start", mode)
	await pause(0.3)
	return main.get_node_or_null("YardPlay")


func aim_vector(target_id: String) -> Vector2:
	var rules: Dictionary = state.call("yard_rules")
	for target: Dictionary in rules.targets:
		if target.id == target_id:
			return (Vector2(target.at[0], target.at[1]) - Vector2(0.5, 0.82)) * float(rules.launch.drag) / float(rules.launch.range)
	return Vector2.ZERO


func screen_aim(game: Node, aim: Vector2) -> Array:
	var stage := game.find_child("YardStage", true, false) as Control
	var origin := stage.get_global_rect().position + (game.call("_origin") as Vector2)
	return [origin, origin - aim * stage.size]


## Medidas: botões ≥ 44 px, textos ≥ 12 px, tudo dentro da tela, Sair/Pula! acima da barra de abas.
func measure(game: Node, label: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	for node: Node in game.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree(): continue
		var rect := button.get_global_rect()
		check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "%s: %s menor que 44 (%s)" % [label, button.name, rect.size])
		check(screen.encloses(rect), "%s: %s fora da tela" % [label, button.name])
		check(rect.end.y <= float(root.size.y) - float(root.size.x) * 311.0 / 1080.0 + 1.0, "%s: %s sobre as abas" % [label, button.name])
	for node: Node in game.find_children("*", "Label", true, false):
		var text := node as Label
		if not text.is_visible_in_tree() or text.text == "": continue
		var px := text.get_theme_font_size("font_size")
		check(px >= 12, "%s: %s com %d px" % [label, text.name, px])
		var width := text.get_theme_font("font").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if text.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(width <= text.size.x + 2.0, "%s: %s cortado (%d > %d)" % [label, text.name, width, text.size.x])
		check(screen.encloses(text.get_global_rect()), "%s: %s fora da tela" % [label, text.name])


func stage_point(game: Node, frac: Vector2) -> Vector2:
	var stage := game.find_child("YardStage", true, false) as Control
	return stage.get_global_rect().position + frac * stage.size


func swipe(game: Node, dx: float) -> void:
	var at := stage_point(game, Vector2(0.5, 0.6))
	touch(at, true)
	drag(at, at + Vector2(dx, 0))
	await process_frame
	touch(at + Vector2(dx, 0), false)
	await process_frame


func _run() -> void:
	state = root.get_node("GameState")
	var events := root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.7)
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 10)
	main.call("show_screen", &"worlds")
	await pause(0.4)
	var rules: Dictionary = state.call("yard_rules")
	rules.catch.seconds = 12
	rules.run.seconds = 12
	rules.air.seconds = 14

	var game := await open_mode("catch")
	check(game != null, "a Chuva abriu")
	if game == null:
		quit(1)
		return
	await pause(1.0)
	measure(game, "chuva inicio")
	await shot("c1_chuva_inicio")
	var at := stage_point(game, Vector2(0.5, 0.8))
	touch(at, true)
	for i in 50:
		var x := 0.5 + 0.35 * sin(i * 0.12)
		drag(at, stage_point(game, Vector2(x, 0.8)))
		await process_frame
		await process_frame
	await pause(2.5)
	await shot("c2_chuva_meio")
	var deadline := Time.get_ticks_msec() + 15000
	while game.get("result").is_empty() and Time.get_ticks_msec() < deadline:
		drag(at, stage_point(game, Vector2(0.5 + 0.35 * sin(Time.get_ticks_msec() * 0.002), 0.8)))
		await process_frame
	touch(at, false)
	check(game.get("result").get("done", false), "a Chuva terminou")
	await pause(0.5)
	measure(game, "chuva fim")
	await shot("c3_chuva_fim")
	check(state.get("progress").stat("play_catch") == 1, "a Chuva conta para crescer")

	game = await open_mode("run")
	check(game != null, "a Corrida abriu")
	await pause(1.0)
	measure(game, "corrida inicio")
	await shot("r1_corrida_inicio")
	await swipe(game, -60)
	await pause(1.5)
	await swipe(game, 60)
	await pause(1.6)
	await shot("r2_corrida_meio")
	var tap := stage_point(game, Vector2(0.5, 0.6))
	touch(tap, true)
	await process_frame
	touch(tap, false)
	await pause(0.15)
	await shot("r3_corrida_pulo")
	deadline = Time.get_ticks_msec() + 15000
	while game.get("result").is_empty() and Time.get_ticks_msec() < deadline:
		await pause(0.6)
		await swipe(game, 60 if randf() < 0.5 else -60)
	check(game.get("result").get("done", false), "a Corrida terminou")
	await pause(0.5)
	measure(game, "corrida fim")
	await shot("r4_corrida_fim")
	check(state.get("progress").stat("play_run") == 1, "a Corrida conta para crescer")

	game = await open_mode("air")
	check(game != null, "o Pega no ar! abriu")
	await pause(1.0)
	measure(game, "pega inicio")
	await shot("a1_pega_inicio")
	# Jogador automático: pula meio pulo antes do ponto mais alto de cada coisa boa (ignora o sapato).
	var js := float(rules.air.jump_seconds)
	var jumped := {}
	var shot_air := false
	var shot_catch := false
	deadline = Time.get_ticks_msec() + 20000
	while game.get("result").is_empty() and Time.get_ticks_msec() < deadline:
		var now := float(game.get("_arc_t"))
		for item: Dictionary in game.get("_objs"):
			if item.get("bad", false) or item.done or jumped.has(item.peak): continue
			if now >= float(item.peak) - js * 0.5 - 0.02:
				jumped[item.peak] = true
				game.call("_air_jump")
				if not shot_air and float(item.t0) < now:
					shot_air = true
					await pause(js * 0.45)
					measure(game, "pega pulo")
					await shot("a2_pega_pulo")
		if not shot_catch and float(game.get("_chomp_until")) > now and game.get("_held") != "":
			shot_catch = true
			await shot("a3_pega_pegou")
		await process_frame
	check(game.get("result").get("done", false), "o Pega no ar! terminou")
	check(int(game.call("_arcade_score")) > 0, "o jogador automático pegou alguma coisa")
	await pause(0.5)
	measure(game, "pega fim")
	await shot("a4_pega_fim")
	check(state.get("progress").stat("play_air") == 1, "o Pega no ar! conta")
	print("BRINCADEIRAS SHOTS: %s" % ("PASS" if failures == 0 else "%d FALHAS" % failures))
	quit(1 if failures > 0 else 0)
