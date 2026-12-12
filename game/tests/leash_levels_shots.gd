extends SceneTree
## Capturas dos níveis do Passear junto: nível 1 e 8 da mesma rota, selo "Nv." no topo, menu de passeios com níveis e coroinha,
## cartão "Subiu para o nível N!" e cartão sem subir. Não é teste de regra.
##   godot --path game --resolution 360x780 -s res://tests/leash_levels_shots.gd -- --out=leash_levels

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var state: Node
var main: Node
var db: Node
var rules: GDScript
var leash: GDScript
var bot: GDScript
var folder := ""
var done := {}


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "leash_levels"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(300).timeout.connect(func() -> void:
		push_error("LEASH LEVELS SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	for toast_name: String in ["Toast", "MomentNotice"]:
		var toast := main.find_child(toast_name, true, false)
		if toast != null:
			toast.hide()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func game() -> Control:
	return leash.call("running") as Control


func fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk", "trail_guide", "lookout_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	state.get("progress").stats["leash_walk"] = 6
	for route: String in ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]:
		state.get("progress").stats["leash_walk:" + route] = 1
	state.call("dev_add_courage", 120)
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


func tick(walk: Control) -> void:
	state.set("test_time", float(state.get("test_time")) + DT)
	var clock := float(walk.get("_clock"))
	var duration := float(walk.get("_duration"))
	if str(walk.get("state")) == "dig":
		walk.call("press")
		walk.call("release")
	elif str(walk.get("state")) == "walk":
		for event: Dictionary in walk.get("_events"):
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


func go(walk: Control, until: float) -> void:
	var guard := 0
	while is_instance_valid(walk) and float(walk.get("_clock")) < until and guard < 6000:
		guard += 1
		tick(walk)
	await pause(0.1)


func at_level(route: String, level: int, until: float, name: String) -> void:
	fresh()
	(state.get("park") as RefCounted).get("leash_level")[route] = level
	var walk := await open(route)
	await go(walk, until)
	await shot(name)
	walk.call("cancel")
	await pause(0.1)


## Fecha a rodada com um relatório forjado do plano (perfeito ou sem apertar), para fotografar o cartão de resultado.
func finish_with(walk: Control, mode: String, name: String) -> void:
	var plan: Dictionary = walk.get("plan")
	var report: Dictionary = rules.call("report_for", plan, db.get("leash"), mode, 50.0)
	walk.set("_results", report.results)
	(walk.get("_powers") as Array).assign(report.powers)
	(walk.get("_dug") as Array).assign(report.dug)
	(walk.get("_held") as Array).assign(report.held)
	(walk.get("_greeted") as Array).assign(report.greeted)
	walk.set("_elapsed", 50.0)
	state.set("test_time", float(state.get("test_time")) + 50.0)
	quiet_off()
	walk.call("complete")
	await pause(1.8)
	await shot(name)
	var close := main.find_child("CloseResult", true, false) as Button
	if close != null:
		close.pressed.emit()
	await pause(0.5)


func quiet_off() -> void:
	main.set("_modal_queue", [] as Array[Callable])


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
	fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	quiet()
	# Menu de passeios com medalhões de todas as faixas (Mirante na lista, depois de jogado).
	fresh()
	var levels: Dictionary = (state.get("park") as RefCounted).get("leash_level")
	levels["park_loop"] = 2
	levels["flower_street"] = 5
	levels["sunset_walk"] = 8
	levels["park_lookout"] = 10
	var best: Dictionary = (state.get("park") as RefCounted).get("leash_best")
	best["park_loop"] = 2
	best["flower_street"] = 3
	best["sunset_walk"] = 1
	best["park_lookout"] = 3
	var panel: Control = load("res://scripts/ui/walks_ui.gd").call("build")
	root.get_node("Events").emit_signal("sheet_requested", "Passeios", panel)
	await pause(0.8)
	await shot("a_menu_medalhoes_topo")
	var scroll := main.find_child("WalksScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = 100000
		await pause(0.4)
		await shot("b_menu_medalhoes_fim_mirante")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await pause(0.5)
	# Painel de níveis: 1, 6 e 10 (Mestre).
	var ui: GDScript = load("res://scripts/ui/leash_level_ui.gd")
	for entry: Array in [[1, "c_painel_nivel_1"], [6, "d_painel_nivel_6"], [10, "e_painel_nivel_10_mestre"]]:
		fresh()
		(state.get("park") as RefCounted).get("leash_level")["park_loop"] = int(entry[0])
		(state.get("park") as RefCounted).get("leash_best")["park_loop"] = 2
		(state.get("park") as RefCounted).get("leash_record")["park_loop"] = {"score": 412, "combo": 9}
		ui.call("open_panel", "park_loop")
		await pause(1.0)
		await shot(str(entry[1]))
		if int(entry[0]) == 6:
			var ps := main.find_child("PurchaseScroll", true, false) as ScrollContainer
			if ps != null:
				ps.scroll_vertical = 100000
				await pause(0.3)
				await shot("d2_painel_nivel_6_rolado")
		root.get_node("Events").emit_signal("sheet_close_requested")
		await pause(0.5)
	# Faixa de início com a novidade (nível 4: +1 susto) e balão da 3ª patinha.
	fresh()
	(state.get("park") as RefCounted).get("leash_level")["park_loop"] = 4
	var walk := await open("park_loop")
	await shot("f_faixa_de_inicio_nivel_4")
	await finish_game()
	fresh()
	(state.get("park") as RefCounted).get("leash_level")["park_loop"] = 3
	walk = await open("park_loop")
	var specs: Array = []
	for n in 14:
		specs.append({"s": 2.6 + 1.1 * n, "kind": "obstacle", "fam": "low"})
	inject(walk, specs)
	var guard := 0
	while not bool(walk.get("_three_said")) and guard < 3000:
		guard += 1
		tick(walk)
	await pause(0.12)
	await shot("g_balao_3_patinhas")
	await finish_game()
	# Mesma rota, mesmo instante: nível 1 e nível 8.
	await at_level("forest_trail", 1, 14.0, "h_trilha_nivel_1")
	await at_level("forest_trail", 8, 14.0, "i_trilha_nivel_8")
	# Cartão: subiu de nível (3 patinhas) e cartão sem subir.
	fresh()
	(state.get("park") as RefCounted).get("leash_level")["park_loop"] = 2
	walk = await open("park_loop")
	await finish_with(walk, "perfect", "j_cartao_subiu_de_nivel")
	fresh()
	(state.get("park") as RefCounted).get("leash_level")["park_loop"] = 2
	walk = await open("park_loop")
	await finish_with(walk, "none", "k_cartao_sem_subir")
	fresh()
	(state.get("park") as RefCounted).get("leash_level")["forest_trail"] = 4
	walk = await open("forest_trail")
	await finish_with(walk, "perfect", "l_cartao_nivel_5_com_achado")
	print("LEASH LEVELS SHOTS: ok em ", folder)
	quit(0)
