extends SceneTree
## Capturas do "Cozinhar junto" v3 (abertura, cada gesto com demonstração/espera/hora certa, mexer, troca, despejo, creme,
## pinça, peça dourada, tampa, cartões, pausa) e a sequência do Tiro. NÃO é teste. Rodar SEM --headless, por resolução:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/cook_together_shots.gd -- [--only=carrot,tiro]
## PNGs em build/screenshots/cook_v3/<largura>x<altura>/. Não grava o save pessoal.

const Bot := preload("res://tests/helpers/cook_play_bot.gd")
const FOLDER := "res://../build/screenshots/cook_v3/"
var state: Node
var main: Control
var together: Script
var only: PackedStringArray = []
var sub := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()
	create_timer(300).timeout.connect(func() -> void: quit(1))


func wanted(id: String) -> bool:
	return only.is_empty() or id in only


func game() -> Control:
	return together.call("current") as Control


func shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(FOLDER + "%dx%d/" % [image.get_width(), image.get_height()])
	DirAccess.make_dir_recursive_absolute(path)
	image.save_png(path + name + ".png")


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


## Anda o minigame até a condição (com o robô, se `play`); devolve false se não chegou.
func until(condition: Callable, play: bool = true, seconds: float = 40.0) -> bool:
	var current := game()
	var brain: RefCounted = current.get_meta("brain")
	current.set("robot", func(run: RefCounted, dt: float) -> void: brain.call("tick", run, dt)) if play else current.set("robot", Callable())
	var t := 0.0
	while t < seconds:
		if condition.call(current.get("run")):
			current.set("robot", Callable())
			return true
		current.call("advance", 1.0 / 120.0)
		t += 1.0 / 120.0
	current.set("robot", Callable())
	print("  FALHOU: condição não chegou")
	return false


func wait_game(seconds: float) -> void:
	var current := game()
	for i in int(seconds * 60.0):
		current.call("advance", 1.0 / 60.0)


func open(items: Array, output: String, name: String, key: String, first_time: bool) -> Control:
	if game() != null:
		game().call("cancel")
	await process_frame
	var seen: Dictionary = state.get("progress").seen
	for gesture: String in ["slice", "egg", "pull", "pumpkin", "seeds", "corn", "hold", "stir", "turn", "pour", "cream", "drop"]:
		if first_time:
			seen.erase("ui:cook_" + gesture)
		else:
			seen["ui:cook_" + gesture] = true
	together.call("open", main, {"name": name, "output": output, "items": items, "mastery_key": key,
		"cook": func(_s: int, _t: bool) -> String: return "sem registro"})
	var current := game()
	current.set("manual", true)
	current.set_meta("brain", Bot.brain(2, 7))
	await process_frame
	return current


func start(current: Control) -> void:
	current.call("_begin")
	wait_game(0.2)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	together = load("res://scripts/ui/cook_together.gd")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", 3)
	state.call("_mark_all_seen")
	state.call("dev_set_phase", (OS.get_environment("SHOT_PHASE") if OS.has_environment("SHOT_PHASE") else "puppy"))
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	_hide_modals()
	if wanted("carrot"):
		await _carrot()
	if wanted("pieces"):
		await _other_gestures()
	if wanted("designs"):
		await _designs()
	if wanted("tiro"):
		await _tiro()
	print("COOK SHOTS OK")
	quit(0)


func _carrot() -> void:
	var current := await open(["carrot", "potato"], "puppy_mash", "Papinha de cenoura e batata", "recipe:puppy_mash", true)
	await create_timer(1.5).timeout
	await shot("01_abertura")
	start(current)
	wait_game(1.2)
	await shot("02_picar_demo")
	current = await open(["carrot", "potato"], "puppy_mash", "Papinha de cenoura e batata", "recipe:puppy_mash", false)
	start(current)
	wait_game(0.8)
	await shot("03_picar_espera")
	await until(func(run: RefCounted) -> bool: return run.call("go") and run.get("hit") >= 2, true)
	wait_game(0.1)
	await shot("04_picar_agora")
	await until(func(run: RefCounted) -> bool: return run.get("hit") == 5 and run.get("anim") < 0.6, true)
	await shot("05_picar_quase")
	await until(func(run: RefCounted) -> bool: return run.get("at") == 1 and run.get("hit") == 2, true)
	await shot("06_picar_batata")
	await until(func(run: RefCounted) -> bool: return run.get("stage") == 1 and run.get("trans") < 0.25)
	await shot("07_transicao")
	await until(func(run: RefCounted) -> bool: return run.get("stir_t") > 1.6)
	await shot("08_mexer_verde")
	await until(func(run: RefCounted) -> bool: return not (run.get("turn") as Dictionary).is_empty())
	wait_game(0.15)
	await shot("09_mexer_trocou")
	await until(func(run: RefCounted) -> bool: return run.get("stage") == 2 and run.get("trans") <= 0.0 and run.get("level_fill") > 0.3)
	await shot("10_despejo")
	await until(func(run: RefCounted) -> bool: return run.get("level_fill") > 0.64)
	await shot("11_despejo_verde")
	await until(func(run: RefCounted) -> bool: return run.get("pstep") == "cream")
	wait_game(0.3)
	await shot("12_creme_comeco")
	await until(func(run: RefCounted) -> bool: return run.get("pstep") == "cream" and run.get("path_at") > 90)
	await shot("13_creme_meio")
	await until(func(run: RefCounted) -> bool: return run.get("pstep") == "drop" and run.get("load_t") <= 0.0 and run.get("piece") == 2)
	await shot("14_pinca")
	await until(func(run: RefCounted) -> bool: return run.call("gold") and run.get("load_t") <= 0.0)
	await shot("15_dourada")
	await until(func(run: RefCounted) -> bool: return run.get("pstep") == "present" and run.get("pres") > 0.45)
	await shot("16_tampa")
	await until(func(run: RefCounted) -> bool: return run.get("pstep") == "present" and run.get("pres") > 1.02)
	await shot("17_tampa_erguida")
	await until(func(run: RefCounted) -> bool: return run.get("done"))
	wait_game(0.4)
	await create_timer(2.2).timeout
	await shot("18_cartao_3estrelas")
	# Cartão com nota baixa (robô lento).
	current = await open(["carrot", "potato"], "puppy_mash", "Papinha de cenoura e batata", "recipe:puppy_mash", false)
	current.set_meta("brain", Bot.brain(0, 3))
	start(current)
	await until(func(run: RefCounted) -> bool: return run.get("done"), true, 120.0)
	wait_game(0.4)
	await create_timer(2.2).timeout
	await shot("19_cartao_baixo")
	current = await open(["carrot", "potato"], "puppy_mash", "Papinha de cenoura e batata", "recipe:puppy_mash", false)
	start(current)
	wait_game(0.8)
	current.call("pause")
	await create_timer(1.0).timeout
	await shot("20_pausa")


func _other_gestures() -> void:
	var current := await open(["egg", "pumpkin"], "puppy_mash", "Papinha de ovo e abóbora", "", true)
	start(current)
	wait_game(1.2)
	await shot("30_ovo_demo")
	current.get("run").get("seen")["egg"] = true
	wait_game(0.4)
	await shot("31_ovo_espera")
	await until(func(run: RefCounted) -> bool: return run.get("hit") == 2)
	wait_game(1.2)
	await shot("32_ovo_puxe")
	await until(func(run: RefCounted) -> bool: return run.get("hit") >= 3 and run.get("open_anim") < 0.2)
	await shot("33_ovo_aberto")
	await until(func(run: RefCounted) -> bool: return run.get("at") == 1 and run.get("inn") <= 0.0)
	wait_game(1.0)
	await shot("34_abobora")
	await until(func(run: RefCounted) -> bool: return run.get("at") == 1 and run.get("hit") == 1)
	wait_game(0.3)
	await shot("35_sementes")
	current = await open(["corn", "banana"], "dish_mingau_banana+milho_1", "Mingau de milho e banana", "", true)
	start(current)
	wait_game(1.2)
	await shot("36_milho_demo")
	await until(func(run: RefCounted) -> bool: return run.get("hit") == 2)
	await shot("37_milho_meio")
	await until(func(run: RefCounted) -> bool: return run.get("at") == 1 and run.get("hit") == 2)
	await shot("38_banana")
	current = await open(["oat", "rice", "strawberry"], "puppy_mash", "Mingau de aveia e arroz", "", true)
	start(current)
	wait_game(1.0)
	await shot("39_aveia_demo")
	current.get("run").get("seen")["hold"] = true
	await until(func(run: RefCounted) -> bool: return run.get("pouring") and run.get("fill") > 0.3)
	await shot("40_aveia_enchendo")
	await until(func(run: RefCounted) -> bool: return run.get("fill") > 0.6)
	await shot("41_aveia_solte")
	await until(func(run: RefCounted) -> bool: return run.get("at") == 2 and run.get("hit") == 1)
	await shot("42_item_qualquer")
	current = await open(["milk", "zucchini", "sweet_potato"], "puppy_mash", "Creme de leite e abobrinha", "", false)
	start(current)
	await until(func(run: RefCounted) -> bool: return run.get("fill") > 0.4)
	await shot("43_leite")
	await until(func(run: RefCounted) -> bool: return run.get("at") == 1 and run.get("hit") == 3)
	await shot("44_abobrinha")
	await until(func(run: RefCounted) -> bool: return run.get("at") == 2 and run.get("hit") == 3)
	await shot("45_batata_doce")


func _designs() -> void:
	for entry: Array in [["dish_sopinha_cenoura+batata_1", "bone"], ["dish_mingau_aveia+banana_1", "paw"], ["puppy_mash", "face"]]:
		var current := await open(["carrot"], entry[0], "Prato", "", false)
		start(current)
		current.get("run").call("_enter_stage", 2)
		var run: RefCounted = current.get("run")
		await until(func(r: RefCounted) -> bool: return r.get("pstep") == "present", true, 60.0)
		run.set("pres", 0.0)
		run.set("pstep", "end")
		run.set("wait", 9.0)
		wait_game(1.6)
		await shot("50_desenho_%s" % entry[1])


## Quadros do Tiro: entrada, piscar, rir, festa e apontar. O chef está sempre no mesmo lugar.
func _tiro() -> void:
	var current := await open(["carrot", "potato"], "puppy_mash", "Papinha", "recipe:puppy_mash", false)
	start(current)
	var chef: Node2D = current.get("chef")
	chef.call("enter")
	for i in 10:  # sobe por trás da mesa e põe as patas nela
		current.call("advance", 0.04)
		await shot("tiro_e%d_entrada" % i)
	wait_game(2.5)
	var index := 0
	for sequence: Array in [["idle", ""], ["blink", "blink"], ["laugh", "laugh"], ["party", "party"], ["point", "point"]]:
		if sequence[1] == "blink":
			chef.set("_blink_in", 0.0)
		elif sequence[1] != "":
			chef.call("react", sequence[1])
		for i in 6:
			current.call("advance", 0.05)
			await shot("tiro_%02d_%s_%s" % [index, sequence[0], chef.get("pose")])
			index += 1
		wait_game(1.5)
