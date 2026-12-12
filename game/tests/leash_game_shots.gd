extends SceneTree
## Capturas do Passear junto "Pula e segura": o tutorial passo a passo, o pulo na poça, os petiscos pegos, o combo, o cheiro,
## o aviso do susto, o susto segurado e o perdido, as patinhas acendendo e a volta do passeio. Não é teste de regra.
## Rodar SEM --headless, uma resolução por vez (o tamanho real entra no nome do arquivo):
##   godot --path game --resolution 360x780 -s res://tests/leash_game_shots.gd -- --out=leash_game
## Com `--gif` grava também ~6 s de jogo de verdade (15 quadros por segundo) em <out>/gif/ (junte com tools/leash_gif.py).

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var state: Node
var main: Node
var db: Node
var leash: GDScript
var folder := ""
var gif := false
var failures := 0
var tapped := {}
var holding := false


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "leash_game"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--gif":
			gif = true
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(300).timeout.connect(func() -> void:
		push_error("LEASH GAME SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func shot(name: String) -> void:
	var g := game()
	if g != null:
		print(name, " relógio=%.2f estado=%s pontos=%d" % [float(g.get("_clock")), str(g.get("state")), int(g.call("live_score"))])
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
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	rest()
	tapped.clear()
	holding = false


func rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func open(route: String) -> Control:
	rest()
	quiet()
	tapped.clear()
	holding = false
	leash.call("open", main, route, {"manual": true})
	await pause(0.3)
	return game()


func finish_game() -> void:
	if game() != null:
		game().call("cancel")
	await frames(2)


## Um passo do jogo + relógio de parede; o bot (se `perfect`) toca no instante ideal, segura nos sustos e cava os cheiros.
func tick(walk: Control, perfect: bool = true, dt: float = DT) -> void:
	state.set("test_time", float(state.get("test_time")) + dt)
	if perfect:
		_bot(walk)
	walk.call("tick", dt)


func _bot(walk: Control) -> void:
	var clock := float(walk.get("_clock"))
	var duration := float(walk.get("_duration"))
	var lead := float(db.get("leash").game.lead)
	var warn := float(db.get("leash").warn_seconds)
	var hold_for := float(db.get("leash").hold_seconds)
	var want_hold := false
	var want_tap := false
	var events_list: Array = walk.get("_events")
	var phases: Dictionary = walk.get("_ev")
	match str(walk.get("state")):
		"walk":
			for i in range(int(walk.get("_first")), events_list.size()):
				var event: Dictionary = events_list[i]
				var t := float(event.t) * duration
				var phase := str((phases[i] as Dictionary).phase)
				if str(event.kind) in ["obstacle", "treat"] and not tapped.has(i) and clock >= t - lead - 0.01 and clock <= t - lead + 0.1:
					want_tap = true
					tapped[i] = true
				elif str(event.kind) in ["scare", "story"] and phase != "done" and clock >= t - warn + 0.05 and clock <= t + hold_for + 0.1:
					want_hold = true
		"dig":
			want_tap = true
		"standoff":
			want_hold = true
		"tutorial":
			var wait := str(walk.get("_tut_wait"))
			want_tap = wait in ["jump", "treat"]
			want_hold = wait == "scare"
	if want_tap:
		if holding:
			walk.call("release")
			holding = false
		walk.call("press")
		walk.call("release")
	elif want_hold != holding:
		walk.call("press") if want_hold else walk.call("release")
		holding = want_hold


## Joga até a condição valer (máx. `limit` segundos de jogo).
func drive(walk: Control, cond: Callable, limit: float = 60.0, perfect: bool = true) -> bool:
	var spent := 0.0
	while is_instance_valid(walk) and spent < limit and not cond.call():
		spent += DT
		tick(walk, perfect)
	return is_instance_valid(walk) and cond.call()


## O próximo evento daquele tipo que ainda não chegou (o plano muda a cada rodada: nada de supor a ordem).
func first_event(walk: Control, kind: String) -> int:
	for event: Dictionary in walk.get("_events"):
		if str(event.kind) == kind and phase_of(walk, int(event.i)) == "wait":
			return int(event.i)
	return -1


func phase_of(walk: Control, index: int) -> String:
	return str(((walk.get("_ev") as Dictionary)[index] as Dictionary).phase)


func close_result() -> void:
	var close := main.find_child("CloseResult", true, false) as Button
	if close != null:
		close.pressed.emit()
	await pause(0.5)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	leash = load("res://scripts/ui/leash_walk.gd")
	fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	quiet()
	await tutorial_shots()
	await game_shots()
	if gif:
		await record_gif()
	print("LEASH GAME SHOTS: ok em ", folder)
	quit(0 if failures == 0 else 1)


## Os passos do tutorial, cada um parado no instante em que o jogo espera a ação.
func tutorial_shots() -> void:
	fresh()
	state.get("park").leash_tutorial = 0
	var walk := await open("to_park")
	if walk == null:
		failures += 1
		return
	var steps: Array = [["jump", "a1_tutorial_pular"], ["treat", "a2_tutorial_petisco"], ["scent", "a3_tutorial_cheiro"], ["scare", "a4_tutorial_susto"]]
	for entry: Array in steps:
		var wait := str(entry[0])
		var ok := drive(walk, func() -> bool: return str(walk.get("_tut_wait")) == wait, 60.0)
		if not ok:
			failures += 1
			push_error("tutorial: não chegou em " + wait)
			break
		await pause(0.25)
		await shot(str(entry[1]))
		# Faz a ação certa e segue.
		if wait == "scare":
			drive(walk, func() -> bool: return str(walk.get("_tut_wait")) == "" and str(walk.get("state")) == "walk", 5.0)
			await pause(0.2)
			await shot("a4b_tutorial_susto_segurando")
		else:
			drive(walk, func() -> bool: return str(walk.get("_tut_wait")) == "", 5.0)
	drive(walk, func() -> bool: return str(walk.get("_tut_wait")) == "end", 60.0)
	await pause(0.3)
	await shot("a5_tutorial_fim")
	await finish_game()


func shots_treats(walk: Control, lead: float, duration: float) -> void:
	var treat := first_event(walk, "treat")
	if treat < 0:
		treat = first_event(walk, "treat")
	var t_treat := float((walk.get("_events") as Array)[treat].t) * duration
	drive(walk, func() -> bool: return float(walk.get("_clock")) >= t_treat - lead + 0.15, 40.0)
	await pause(0.1)
	await shot("c_petiscos_no_ar")
	drive(walk, func() -> bool: return phase_of(walk, treat) == "done", 10.0)
	await pause(0.1)
	await shot("c2_petiscos_pegos")
	# Combo ×2 (três acertos seguidos).
	drive(walk, func() -> bool: return int(walk.call("combo_mult")) >= 2, 40.0)
	await pause(0.15)
	await shot("d_combo")


func game_shots() -> void:
	fresh()
	state.call("dev_add_courage", 6)
	var walk := await open("park_loop")
	if walk == null:
		failures += 1
		return
	var duration := float(walk.get("_duration"))
	var lead := float(db.get("leash").game.lead)
	# Pulo na poça: no apogeu, em cima do obstáculo.
	var obstacle := first_event(walk, "obstacle")
	var t_obstacle := float((walk.get("_events") as Array)[obstacle].t) * duration
	drive(walk, func() -> bool: return float(walk.get("_clock")) >= t_obstacle - lead + 0.12, 40.0)
	await pause(0.1)
	await shot("b_pulo_no_obstaculo")
	drive(walk, func() -> bool: return phase_of(walk, obstacle) == "done", 10.0)
	await pause(0.1)
	await shot("b2_perfeito")
	var first_scare := first_event(walk, "scare")
	var first_treat := first_event(walk, "treat")
	var scare_first := float((walk.get("_events") as Array)[first_scare].t) < float((walk.get("_events") as Array)[first_treat].t)
	if scare_first:
		# Aviso de susto.
		var scare := first_event(walk, "scare")
		drive(walk, func() -> bool: return phase_of(walk, scare) == "warn", 60.0)
		await pause(0.1)
		await shot("f_aviso_do_susto")
		# Susto segurado (o bot segura): no meio dos 1,2 s.
		drive(walk, func() -> bool: return phase_of(walk, scare) == "hold", 10.0)
		drive(walk, func() -> bool: return float(walk.call("_hold_fraction")) >= 0.5, 10.0)
		await pause(0.1)
		await shot("g_susto_segurado")
		drive(walk, func() -> bool: return phase_of(walk, scare) == "done", 10.0)
		await pause(0.1)
		await shot("g2_bom_garoto")
		await shots_treats(walk, lead, duration)
	else:
		await shots_treats(walk, lead, duration)
		# Aviso de susto.
		var scare := first_event(walk, "scare")
		drive(walk, func() -> bool: return phase_of(walk, scare) == "warn", 60.0)
		await pause(0.1)
		await shot("f_aviso_do_susto")
		# Susto segurado (o bot segura): no meio dos 1,2 s.
		drive(walk, func() -> bool: return phase_of(walk, scare) == "hold", 10.0)
		drive(walk, func() -> bool: return float(walk.call("_hold_fraction")) >= 0.5, 10.0)
		await pause(0.1)
		await shot("g_susto_segurado")
		drive(walk, func() -> bool: return phase_of(walk, scare) == "done", 10.0)
		await pause(0.1)
		await shot("g2_bom_garoto")
	# Cheiro: o Tiro para e fareja.
	drive(walk, func() -> bool: return str(walk.get("state")) == "dig", 40.0)
	await pause(0.15)
	await shot("e_cheiro_toque_rapido")
	# Patinhas acendendo: joga o resto até 3 acesas e fotografa quando passa a segunda.
	drive(walk, func() -> bool: return int(walk.call("lit_paws")) >= 2, 60.0)
	await pause(0.15)
	await shot("h_patinhas_acendendo")
	drive(walk, func() -> bool: return not is_instance_valid(walk) or bool(walk.get("finished")), 120.0)
	await pause(1.6)
	await shot("i_resultado_perfeito")
	await close_result()
	# Susto perdido: não aperta nada.
	fresh()
	walk = await open("park_loop")
	if walk == null:
		failures += 1
		return
	var scare := first_event(walk, "scare")
	var obstacle_two := first_event(walk, "obstacle")
	drive(walk, func() -> bool: return phase_of(walk, obstacle_two) == "done", 60.0, false)
	await pause(0.12)
	await shot("j_tropeco_na_poca")
	drive(walk, func() -> bool: return phase_of(walk, scare) == "done", 60.0, false)
	await pause(0.12)
	await shot("k_susto_perdido")
	drive(walk, func() -> bool: return not is_instance_valid(walk) or bool(walk.get("finished")), 120.0, false)
	await pause(1.6)
	await shot("l_resultado_sem_apertar")
	await close_result()


## ~15 fps de uma rodada de verdade (bot jogando bem) para o GIF: do começo até uns 6 s depois do primeiro cheiro.
func record_gif() -> void:
	fresh()
	var walk := await open("park_loop")
	if walk == null:
		return
	var gif_dir := folder.path_join("gif")
	DirAccess.make_dir_recursive_absolute(gif_dir)
	var index := 0
	for i in 140:
		for n in 2:
			tick(walk, true, 1.0 / 30.0)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(gif_dir.path_join("f_%04d.png" % index))
		index += 1
		if not is_instance_valid(walk) or bool(walk.get("finished")):
			break
	await finish_game()
