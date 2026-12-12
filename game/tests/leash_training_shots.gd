extends SceneTree
## Capturas do TREINO na coleira e do começo calmo da Praça: cada lição congelada com a mão, o Tiro no alto do pulo duplo,
## agachado sob o varal, o misturado, o cartão final, o primeiro passeio e o passeio da Volta na praça com a dica do susto.
## Não é teste de regra. Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/leash_training_shots.gd -- --out=leash_training [--gif]
## `--gif` grava quadros de cada lição em <out>/gif_<lição>/ (junte com tools/leash_gif.py).

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var state: Node
var main: Node
var db: Node
var leash: GDScript
var bot: GDScript
var folder := ""
var gif := false
var recording := ""
var rec_n := 0
var done := {}
var failures := 0


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "leash_training"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--gif":
			gif = true
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(600).timeout.connect(func() -> void:
		push_error("LEASH TRAINING SHOTS: tempo excedido")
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
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash"]:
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


## Um passo (e, gravando, um quadro do GIF a cada 2).
func step(walk: Control) -> void:
	state.set("test_time", float(state.get("test_time")) + DT)
	walk.call("tick", DT)
	if recording != "":
		rec_n += 1
		if rec_n % 2 == 0:
			await RenderingServer.frame_post_draw
			var dir := folder.path_join("gif_" + recording)
			DirAccess.make_dir_recursive_absolute(dir)
			root.get_texture().get_image().save_png(dir.path_join("f_%04d.png" % (rec_n / 2)))


func until(walk: Control, wanted: String, wait: String = "", limit: int = 1500) -> void:
	var guard := 0
	while is_instance_valid(walk) and guard < limit:
		guard += 1
		if str(walk.get("state")) == wanted and (wait == "" or str(walk.get("_tut_wait")) == wait):
			return
		await step(walk)


func play_stage(walk: Control, until_stage: int, peak_shot: String = "") -> void:
	var guard := 0
	var best := 0.0
	var shot_done := false
	while is_instance_valid(walk) and guard < 9000 and int((walk.get("_train") as Dictionary).get("stage", 0)) < until_stage and str(walk.get("state")) != "training_done":
		guard += 1
		var wait := str(walk.get("_tut_wait"))
		if str(walk.get("state")) == "tutorial":
			await pause(0.35)
			if wait == "duck":
				walk.call("swipe_down")
			else:
				walk.call("press")
				walk.call("release")
		elif str(walk.get("state")) == "walk":
			var clock := float(walk.get("_clock"))
			for event: Dictionary in walk.get("_events"):
				if str((walk.get("_ev") as Dictionary)[int(event.i)].phase) == "done":
					continue
				var acts: Array = bot.call("actions", event, float(walk.get("_duration")))
				for n in acts.size():
					var key := "%d:%d:%d" % [int(event.i), n, int(float(event.t) * 1000.0)]
					if not done.has(key) and clock >= float(acts[n].t) - 0.001:
						done[key] = true
						if str(acts[n].act) == "swipe":
							walk.call("swipe_down")
						else:
							walk.call("press")
							walk.call("release")
		await step(walk)
		var h := float(walk.get("_h"))
		if peak_shot != "" and not shot_done:
			if h > best:
				best = h
			elif best > 1.5 and h < best - 0.05:
				shot_done = true
				await shot(peak_shot)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	leash = load("res://scripts/ui/leash_walk.gd")
	bot = load("res://tests/helpers/leash_bot.gd")
	Motion.reduced = false
	await pause(0.3)
	fresh(0, true)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	quiet()
	# --- Treino ---
	leash.call("open", main, "training", {"manual": true, "training": true})
	await pause(0.4)
	var walk := game()
	if walk == null:
		push_error("LEASH TRAINING SHOTS: o treino não abriu")
		quit(1)
		return
	if gif:
		recording = "jump"
	await until(walk, "tutorial", "jump")
	await pause(0.3)
	await step(walk)
	await shot("a_pular_congelado")
	walk.call("press")
	walk.call("release")
	for n in 12:
		await step(walk)
	await shot("b_pular_no_ar")
	await play_stage(walk, 1)
	recording = ""
	if gif:
		recording = "duck"
	await until(walk, "tutorial", "duck")
	await pause(0.3)
	await step(walk)
	await shot("c_agachar_congelado")
	walk.call("swipe_down")
	for n in 6:
		await step(walk)
	await shot("d_agachado_sob_o_varal")
	await play_stage(walk, 2)
	recording = ""
	if gif:
		recording = "double"
	await until(walk, "tutorial", "double")
	await pause(0.3)
	await step(walk)
	await shot("e_duplo_congelado_1")
	walk.call("press")
	walk.call("release")
	await until(walk, "tutorial", "double2")
	await pause(0.3)
	await step(walk)
	await shot("f_duplo_congelado_2_no_ar")
	walk.call("press")
	walk.call("release")
	var best := 0.0
	for n in 60:
		await step(walk)
		best = maxf(best, float(walk.get("_h")))
		if n == 14:
			await shot("g_duplo_no_alto")
	print("altura máxima do pulo duplo: ", best)
	await play_stage(walk, 3)
	recording = ""
	# Misturado: um quadro no meio.
	var seen := 0
	var guard := 0
	while int((walk.get("_train") as Dictionary).get("stage", 0)) == 3 and str(walk.get("state")) != "training_done" and guard < 5000:
		guard += 1
		await play_stage(walk, 4)
		break
	await until(walk, "training_done", "", 200)
	await pause(0.3)
	await step(walk)
	await shot("i_cartao_final")
	walk.call("cancel")
	await pause(0.2)
	# --- Primeiro passeio calmo ---
	fresh(0, true)
	state.get("progress").stats["leash_training"] = 1
	quiet()
	leash.call("open", main, "to_park", {"manual": true})
	await pause(0.4)
	walk = game()
	if walk != null:
		done.clear()
		var shots := 0
		var n := 0
		while is_instance_valid(walk) and n < 400 and shots < 2:
			n += 1
			var clock := float(walk.get("_clock"))
			for event: Dictionary in walk.get("_events"):
				var acts: Array = bot.call("actions", event, float(walk.get("_duration")))
				for k in acts.size():
					var key := "%d:%d" % [int(event.i), k]
					if not done.has(key) and clock >= float(acts[k].t) - 0.001:
						done[key] = true
						if str(acts[k].act) == "swipe":
							walk.call("swipe_down")
						else:
							walk.call("press")
							walk.call("release")
			await step(walk)
			if n == 150 or n == 300:
				shots += 1
				await shot("j_primeiro_passeio_%d" % shots)
		if is_instance_valid(walk):
			walk.call("cancel")
		await pause(0.2)
	# --- Volta na praça: primeira vez do cheiro e do susto ---
	fresh(1, false)
	state.get("progress").claimed_quests["park_first_walk"] = true
	state.get("progress").stats["leash_training"] = 1
	state.get("progress").stats["leash_walk:to_park"] = 1
	state.call("dev_add_courage", 6)
	quiet()
	leash.call("open", main, "park_loop", {"manual": true})
	await pause(0.4)
	walk = game()
	if walk != null:
		await until(walk, "tutorial", "hint", 3000)
		await pause(0.3)
		await step(walk)
		await shot("k_dica_primeira_vez_1")
		walk.call("press")
		walk.call("release")
		await until(walk, "walk", "", 20)
		var left := 0
		while is_instance_valid(walk) and left < 3 and str(walk.get("_hint_id")) != "scare":
			left += 1
			await until(walk, "tutorial", "hint", 3000)
			await pause(0.2)
			await step(walk)
			if str(walk.get("_hint_id")) == "scare":
				break
			walk.call("press")
			walk.call("release")
		await shot("l_dica_do_susto")
		walk.call("cancel")
		await pause(0.2)
	print("LEASH TRAINING SHOTS: pronto em ", folder)
	quit(0)
