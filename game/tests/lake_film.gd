extends SceneTree
## Folha de quadros da pesca do jogo, para comparar com as do laboratório (`build/lab_ref/f_ref_*.jpg`). NÃO é teste.
## Rodar SEM --headless (desenha de verdade), dentro da worktree:
##   godot --path game --resolution 390x844 -s res://tests/lake_film.gd -- --cena=briga --peixe=pacu
## Opções: --cena=briga|chamar|lagoa|vara · --peixe=<id sem "fish_"> · --isca=bait_worm · --ajuda=float · --diff=0..2 · --seed=5 ·
## --bot=vitor|bom|medio|iniciante|parado · --passo=36 (quadros de 1/60 entre fotos) · --de=0 (quadros pulados antes) · --n=32 · --cols=8 ·
## --w=300 (largura de cada foto) · --ensina (primeira vez) · --calma (Menos animação) · --nome=<arquivo> · --solto=1 (fotos soltas).
## Sai em build/film/<nome>.jpg. Com o mesmo peixe, seed 5 e bot vitor a BRIGA é a mesma partida da folha do laboratório.

const OUT := "res://../build/film/"

var opts := {}
var bot: Object


func opt(key: String, fallback: Variant) -> Variant:
	return opts.get(key, fallback)


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var parts := arg.substr(2).split("=")
			opts[parts[0]] = parts[1] if parts.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var state: Node = root.get_node("GameState")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", opts.has("calma"))
	var scene_kind := str(opt("cena", "briga"))
	var fish := str(opt("peixe", "lambari"))
	var id := fish if fish.begins_with("legend_") else "fish_" + fish
	var seed_value := int(opt("seed", 5))
	var diff := float(opt("diff", 1.0))
	state.call("dev_lake_ready", int(opt("nivel", 5)), str(opt("vara", "angler_rod")), str(opt("isca", "bait_worm")), str(opt("ajuda", "")))
	for bait: String in ["bait_worm", "bait_dough", "bait_lure"]:
		state.inventory.add(bait, 12 - state.inventory.count(bait))
	var game_script: GDScript = load("res://scripts/ui/lake_game.gd")
	var game_opts := {"manual": true}
	if scene_kind in ["briga", "chamar"]:
		game_opts.merge({"trial": id, "trial_hooked": scene_kind == "briga", "trial_diff": diff, "trial_piece": str(opt("ajuda", "")), "seed": seed_value})
	var game: Control = game_script.call("open", root, game_opts)
	if OS.has_environment("SHOT_PHASE"): state.call("dev_set_phase", OS.get_environment("SHOT_PHASE"))
	await process_frame
	var known := {}
	if not opts.has("ensina"):
		for key in ["dropped", "called", "followed", "red_lake", "blue_lake", "fought", "blue", "red"]:
			known[key] = true
		known["calls"] = 9
		known["stops"] = 9
	for key: String in known:
		game.trial_lessons[key] = known[key]
		state.call("learn_lake", key, known[key])
	if scene_kind == "briga":
		var duel: GDScript = load("res://scripts/state/lake_duel.gd")
		game.run.plan.seed = seed_value
		game.run.duel = duel.new(id, {"seed": seed_value, "diff": diff, "help": str(opt("ajuda", ""))})
		game.scene.start_fight()
	bot = (load("res://tests/helpers/lake_bot.gd") as GDScript).new(str(opt("bot", "vitor")), game.scene)
	game.robot = func(run: Object) -> void: bot.think(run)
	var step := int(opt("passo", 36))
	var count := int(opt("n", 32))
	var cols := int(opt("cols", 8))
	var cell := int(opt("w", 300))
	var tall := roundi(cell * float(root.size.y) / root.size.x)
	var sheet := Image.create_empty(cols * (cell + 4), ceili(float(count) / cols) * (tall + 4), false, Image.FORMAT_RGB8)
	sheet.fill(Color.WHITE)
	if int(opt("de", 0)) > 0:
		await _go(game, int(opt("de", 0)))
	var single := opts.has("solto")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var name := str(opt("nome", "%s_%s" % [scene_kind, fish]))
	for i in count:
		await _go(game, step)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		if shot.get_format() != Image.FORMAT_RGB8:
			shot.convert(Image.FORMAT_RGB8)
		if single:
			shot.save_png(ProjectSettings.globalize_path(OUT + "%s_%02d.png" % [name, i]))
		shot.resize(cell, tall, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(0, 0, cell, tall), Vector2i((i % cols) * (cell + 4), (i / cols) * (tall + 4)))
	var path := ProjectSettings.globalize_path(OUT + name + ".jpg")
	sheet.save_jpg(path, 0.92)
	print("FILM ", path, " ", sheet.get_size())
	quit()


func _go(game: Control, frames: int) -> void:
	for i in frames:
		if not is_instance_valid(game):
			return
		game.call("advance", 1.0 / 60.0)
		bot.thaw(game.scene)
	await process_frame
	await process_frame
