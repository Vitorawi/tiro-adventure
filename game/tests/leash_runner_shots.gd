extends SceneTree
## Capturas do Passear junto como RUNNER: cada família de obstáculo com a ação certa, pulo duplo, abaixar, poderes, empolgado,
## osso dourado, as dicas de primeira vez, o tema de cada rota, "Novo recorde!" e o cartão de resultado. Não é teste de regra.
## Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/leash_runner_shots.gd -- --out=leash_runner [--gif]
## `--gif` grava ~8 s da Trilha em <out>/gif/ (junte com tools/leash_gif.py).

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var state: Node
var main: Node
var db: Node
var rules: GDScript
var leash: GDScript
var bot: GDScript
var folder := ""
var gif := false
var done := {}
var failures := 0


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "leash_runner"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--gif":
			gif = true
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(420).timeout.connect(func() -> void:
		push_error("LEASH RUNNER SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func game() -> Control:
	return leash.call("running") as Control


func fresh(walks: int, hints_seen: bool) -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk", "trail_guide", "lookout_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	state.get("progress").stats["leash_walk"] = walks
	if hints_seen:
		state.call("dev_skip_leash_hints")
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))
	done.clear()


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func open(route: String) -> Control:
	state.get("dog").needs["energy"] = 100.0
	quiet()
	leash.call("open", main, route, {"manual": true})
	await pause(0.3)
	return game()


func finish_game() -> void:
	if game() != null:
		game().call("cancel")
	await pause(0.1)


## Põe um plano à mão (segundos de jogo): cada spec = {s, kind, need, fam?, shape?, id?}.
func inject(walk: Control, specs: Array) -> void:
	var dur := float(walk.get("_duration"))
	var events: Array = []
	for spec: Dictionary in specs:
		var event := {"t": float(spec.s) / dur, "kind": str(spec.kind), "id": str(spec.get("id", "puddle")), "need": str(spec.get("need", "jump"))}
		for key: String in ["fam", "shape"]:
			if spec.has(key):
				event[key] = spec[key]
		events.append(event)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	var phases := {}
	for i in events.size():
		events[i]["i"] = i
		phases[i] = {"phase": "wait"}
	var plan: Dictionary = walk.get("plan")
	plan["events"] = events
	walk.set("_events", events)
	walk.set("_ev", phases)
	walk.set("_first", 0)
	var total: Dictionary = rules.call("tally", plan, rules.call("report_for", plan, db.get("leash"), "perfect"), db.get("leash"))
	walk.set("_max_total", maxi(1, int(total.max_score)))
	walk.set("_live", {"score": 0, "max_score": 0, "max_combo": 0})


func tick(walk: Control, skip: Array = []) -> void:
	state.set("test_time", float(state.get("test_time")) + DT)
	var clock := float(walk.get("_clock"))
	var duration := float(walk.get("_duration"))
	if str(walk.get("state")) == "tutorial" and str(walk.get("_tut_wait")) == "hint":
		return
	if str(walk.get("state")) == "dig":
		walk.call("press")
		walk.call("release")
	elif str(walk.get("state")) == "walk":
		for event: Dictionary in walk.get("_events"):
			if int(event.i) in skip:
				continue
			var acts: Array = bot.call("actions", event, duration)
			for n in acts.size():
				var key := "%d:%d" % [int(event.i), n]
				if not done.has(key) and clock >= float(acts[n].t) - 0.001:
					done[key] = true
					if str(acts[n].act) == "swipe":
						walk.call("swipe_down")
					else:
						walk.call("press")
						walk.call("release")
	walk.call("tick", DT)


func go(walk: Control, until: float, skip: Array = []) -> void:
	var guard := 0
	while is_instance_valid(walk) and float(walk.get("_clock")) < until and guard < 6000:
		guard += 1
		tick(walk, skip)
	await pause(0.05)


func scene(name: String, specs: Array, at: float, walks: int = 3, route: String = "park_loop", skip: Array = []) -> Control:
	fresh(walks, true)
	var walk := await open(route)
	inject(walk, specs)
	await go(walk, at, skip)
	await pause(0.08)
	await shot(name)
	return walk


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	rules = load("res://scripts/state/leash_rules.gd")
	leash = load("res://scripts/ui/leash_walk.gd")
	bot = load("res://tests/helpers/leash_bot.gd")
	fresh(3, true)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	quiet()
	# Famílias de obstáculo: a poucos instantes de cada um (ação certa visível no selo).
	await scene("a1_baixo_pule", [{"s": 4.0, "kind": "obstacle", "fam": "low", "id": "puddle"}], 3.3)
	await finish_game()
	await scene("a2_alto_pule_duas_vezes", [{"s": 4.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}], 3.3)
	await finish_game()
	await scene("a3_alto_ar_abaixe", [{"s": 4.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "clothesline"}], 3.4)
	await finish_game()
	# Pulo duplo passando o banco.
	await scene("b1_pulo_duplo_no_banco", [{"s": 4.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}], 3.95)
	await finish_game()
	await scene("b2_abaixado_no_varal", [{"s": 4.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "clothesline"}], 3.9)
	await finish_game()
	# Petiscos em escada e túnel.
	await scene("c1_petiscos_escada", [{"s": 4.0, "kind": "treat", "shape": "stairs", "need": "double"}], 3.2)
	await finish_game()
	await scene("c2_petiscos_tunel", [{"s": 4.0, "kind": "treat", "shape": "tunnel", "need": "duck"}], 3.2)
	await finish_game()
	# Osso dourado e poderes.
	await scene("d1_osso_dourado", [{"s": 4.0, "kind": "bone", "need": "double", "id": "bone_gold"}], 3.1)
	await finish_game()
	for id: String in ["magnet", "bandana", "turbo"]:
		await scene("e_poder_" + id + "_a_vista", [{"s": 4.0, "kind": "power", "id": id}], 3.2)
		await finish_game()
	var walk := await scene("e1_ima_ativo", [{"s": 3.0, "kind": "power", "id": "magnet"}, {"s": 5.5, "kind": "treat", "shape": "arc"}], 4.6)
	await finish_game()
	walk = await scene("e2_bandana_vestida", [{"s": 3.0, "kind": "power", "id": "bandana"}, {"s": 7.0, "kind": "obstacle", "fam": "low"}], 4.2)
	await finish_game()
	walk = await scene("e3_turbo_empolgado", [{"s": 3.0, "kind": "power", "id": "turbo"}, {"s": 5.0, "kind": "obstacle", "fam": "low"}, {"s": 6.5, "kind": "treat", "shape": "arc"}], 4.4)
	await finish_game()
	# Recorde ao vivo.
	fresh(3, true)
	(state.get("park") as RefCounted).get("leash_record")["park_loop"] = {"score": 5, "combo": 1}
	walk = await open("park_loop")
	inject(walk, [{"s": 3.0, "kind": "obstacle", "fam": "low"}, {"s": 4.5, "kind": "obstacle", "fam": "low"}, {"s": 6.0, "kind": "obstacle", "fam": "low"}])
	await go(walk, 4.9)
	await shot("f_novo_recorde")
	await finish_game()
	# Dicas de primeira vez.
	var hint_specs := {
		"g1_dica_pulo_duplo": [{"s": 4.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}],
		"g2_dica_abaixar": [{"s": 4.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "low_branch"}],
		"g3_dica_poder": [{"s": 4.0, "kind": "power", "id": "magnet"}],
		"g4_dica_osso": [{"s": 4.0, "kind": "bone", "need": "double", "id": "bone_gold"}]}
	for name: String in hint_specs:
		fresh(3, false)
		walk = await open("park_loop")
		inject(walk, hint_specs[name])
		var guard := 0
		while str(walk.get("state")) != "tutorial" and guard < 600:
			guard += 1
			tick(walk)
		await pause(0.3)
		await shot(name)
		await finish_game()
	# Tema de cada rota (plano de verdade, o bot joga até o primeiro obstáculo na tela).
	for route: String in ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]:
		fresh(5, true)
		state.call("dev_add_courage", 120)
		walk = await open(route)
		var target := -1
		for event: Dictionary in walk.get("_events"):
			if str(event.kind) == "obstacle" and str(event.get("fam", "")) == "air" and float(event.t) > 0.1:
				target = int(event.i)
				break
		if target < 0:
			for event: Dictionary in walk.get("_events"):
				if str(event.kind) == "obstacle":
					target = int(event.i)
					break
		var at := float((walk.get("_events") as Array)[target].t) * float(walk.get("_duration")) - 1.4
		await go(walk, at)
		await pause(0.1)
		await shot("h_tema_" + route)
		await finish_game()
	# Resultado com pontos e recorde.
	fresh(3, true)
	state.call("dev_add_courage", 120)
	walk = await open("forest_trail")
	var guard2 := 0
	while is_instance_valid(walk) and not bool(walk.get("finished")) and guard2 < 9000:
		guard2 += 1
		tick(walk)
	await pause(1.6)
	await shot("i_resultado_pontos_e_recorde")
	var close := main.find_child("CloseResult", true, false) as Button
	if close != null:
		close.pressed.emit()
	await pause(0.5)
	if gif:
		fresh(3, true)
		state.call("dev_add_courage", 120)
		walk = await open("forest_trail")
		var gif_dir := folder.path_join("gif")
		DirAccess.make_dir_recursive_absolute(gif_dir)
		for i in 120:
			for n in 2:
				tick(walk)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(gif_dir.path_join("f_%04d.png" % i))
			if not is_instance_valid(walk) or bool(walk.get("finished")):
				break
		await finish_game()
	print("LEASH RUNNER SHOTS: ok em ", folder)
	quit(0 if failures == 0 else 1)
