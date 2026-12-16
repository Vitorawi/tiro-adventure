extends SceneTree
## Capturas do Passear junto v3 (corrida sem paradas): uma rodada comum de ponta a ponta com o robô perfeito, com quadros para
## GIF (de ~10 s a ~34 s do plano) e fotos nos momentos novos: achado pego agachado, poça comprida, bola e passarinho rápidos,
## susto segurado, "Reta final!" e a descida rápida. Não é teste de regra.
## Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/leash_v3_shots.gd -- --out=leash_v3 [--route=forest_trail --level=6 --seed=3]
## Os quadros do GIF vão para <out>/gif_<largura>/ (junte com tools/leash_gif.py).

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var state: Node
var main: Node
var db: Node
var leash: GDScript
var bot: GDScript
var folder := ""
var route := "forest_trail"
var level := 6
var seed_value := 3
var done := {}
var taken := {}


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "leash_v3"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--route="):
			route = arg.trim_prefix("--route=")
		elif arg.begins_with("--level="):
			level = int(arg.trim_prefix("--level="))
		elif arg.begins_with("--seed="):
			seed_value = int(arg.trim_prefix("--seed="))
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(600).timeout.connect(func() -> void:
		push_error("LEASH V3 SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	leash = load("res://scripts/ui/leash_walk.gd")
	bot = load("res://tests/helpers/leash_bot.gd")
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk", "trail_fred_treat", "lookout_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	state.get("progress").stats["leash_walk"] = 6
	state.get("progress").stats["leash_walk:" + route] = 3  # a primeira vez no caminho é sempre nível 1
	state.get("progress").stats["leash_training"] = 1
	state.set("test_time", T0 + seed_value * 60.0)  # o horário decide o percurso
	state.call("dev_add_courage", 120)
	state.call("dev_skip_leash_hints")
	(state.get("park") as RefCounted).get("leash_level")[route] = level
	(db.get("walks").walks.park_loop.leash as Dictionary).erase("first")
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	leash.call("open", main, route, {"manual": true})
	await pause(0.3)
	var walk := leash.call("running") as Control
	var width := root.get_visible_rect().size.x
	var gif_dir := folder.path_join("gif_%d" % int(width))
	DirAccess.make_dir_recursive_absolute(gif_dir)
	var events: Array = walk.get("_events")
	var duration := float(walk.get("_duration"))
	var frame := 0
	var guard := 0
	var last_dug := 0
	while is_instance_valid(walk) and not bool(walk.get("finished")) and str(walk.get("state")) != "ending" and guard < 4000:
		guard += 1
		state.set("test_time", float(state.get("test_time")) + DT)
		bot.call("apply_due", walk, float(walk.get("_clock")), done, [], true, true)
		walk.call("tick", DT)
		if not is_instance_valid(walk):
			break
		var clock := float(walk.get("_clock"))
		if clock >= 10.0 and clock <= 34.0 and guard % 2 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(gif_dir.path_join("f_%04d.png" % frame))
			frame += 1
		await _stills(walk, events, duration, clock, last_dug)
		last_dug = (walk.get("_dug") as Array).size()
	print("LEASH V3 SHOTS: ", frame, " quadros e ", taken.size(), " fotos em ", folder, " (rota ", route, ", nível ", level, ")")
	if is_instance_valid(walk):
		walk.call("cancel")
	quit(0)


## Fotos nos instantes novos (cada uma uma vez).
func _stills(walk: Control, events: Array, duration: float, clock: float, last_dug: int) -> void:
	if (walk.get("_dug") as Array).size() > last_dug and not taken.has("achado"):
		taken["achado"] = true
		await save("a_achado_pego_agachado")
	if bool(walk.call("final_stretch")) and not taken.has("final") and clock >= duration * 0.82:
		taken["final"] = true
		await save("b_reta_final")
	for i in events.size():
		var event: Dictionary = events[i]
		var t := float(event.t) * duration
		var key := "%s_%s" % [event.kind, event.get("fam", "")]
		if str((walk.get("_ev") as Dictionary)[i].phase) != "wait" and str(event.kind) != "scare":
			continue
		if str(event.kind) == "obstacle" and bool(event.get("fast", false)) and absf(clock - (t - 0.55)) < 0.04 and not taken.has("fast" + str(event.fam)):
			taken["fast" + str(event.fam)] = true
			await save("c_rapido_" + str(event.fam))
		if str(event.kind) == "obstacle" and str(event.fam) == "wide" and absf(clock - (t - 0.5)) < 0.04 and not taken.has("wide"):
			taken["wide"] = true
			await save("d_poca_comprida")
		if str(event.kind) == "scent" and absf(clock - (t - 0.4)) < 0.04 and not taken.has("brilho"):
			taken["brilho"] = true
			await save("e_achado_brilhando")
		if str(event.kind) == "scare" and clock >= t + 0.3 and clock <= t + 0.4 and not taken.has("susto"):
			taken["susto"] = true
			await save("f_susto_segurado")
