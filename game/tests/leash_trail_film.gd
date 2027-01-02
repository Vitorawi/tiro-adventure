extends "res://tests/leash_run_shots.gd"
## Filme da Trilha do Bosque: um passeio do nível 5 jogado pelo robô.
## Não é teste. Rodar SEM --headless e montar com ffmpeg (30 quadros por segundo):
##   godot --path game --resolution 590x1278 --fixed-fps 60 -s res://tests/leash_trail_film.gd -- --out=<pasta absoluta>

const FILM_LEVEL := 5
const TRAIL_IDS := ["mata_saida", "mata_redes", "mata_ninhos", "mata_toco", "mata_osso_cogumelo", "mata_cheiro_troncos", "mata_fred",
		"mata_coruja", "mata_tres_cogumelos", "mata_chegada"]

var _dir := "user://trail_film"
var _shot := 0


func _moments() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_dir = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_dir)
	state.get("growth").phase = "teething"   # quem passeia é o Dentinhos
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	((root.get_node("Database").get("walks") as Dictionary).walks.forest_trail as Dictionary).erase("requirements")
	state.get("progress").stats["leash_walk:forest_trail"] = 3
	(state.get("park") as RefCounted).get("leash_level")["forest_trail"] = FILM_LEVEL
	# Os avisos do que a trilha abre passam antes, sem gravar.
	state.call("_sync_auto_grants")
	state.call("_mark_all_seen")
	RenderingServer.render_loop_enabled = false  # precisa de --fixed-fps; tirar se o jogo ganhar partículas de GPU
	for i in 60 * 12:
		await process_frame
	var plan: Dictionary = course.call("plan_from_ids", "forest_trail", TRAIL_IDS, FILM_LEVEL, {"seed": 3, "friend": "fred"})
	plan["id"] = "film"
	plan["route"] = "forest_trail"
	var walk: Control = (load("res://scripts/ui/leash_run.gd") as GDScript).new()
	walk.set("route", "forest_trail")
	walk.set("plan", plan)
	walk.set("manual", true)
	walk.name = "LeashWalk"
	main.add_child(walk)
	for i in 40:
		await process_frame
	walk.set_process(false)
	var inputs: Array = (bot.call("solve", walk.get("plan"), walk.call("world_data"), 40) as Dictionary).inputs
	var cursor := [0]
	var guard := 0
	while guard < 60 * 60 and str(walk.get("state")) != "ending":
		guard += 2
		for k in 2:
			if str(walk.get("state")) != "ending":
				_apply(walk, inputs, cursor)
				_tick(walk)
		await _film()
	print("filme: %d quadros" % _shot)
	await _close(walk)


## Um quadro do filme (1/30 s de jogo: dois passos de 1/60).
func _film() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [_dir, _shot], 0.92)
	_shot += 1


func _rescue() -> void:
	pass
