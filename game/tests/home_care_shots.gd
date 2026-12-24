extends SceneTree
## Capturas da home nova, parte 2 (NÃO é teste). SEM --headless:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/home_care_shots.gd [-- --only=a,b]
## PNGs em build/screenshots/home_e1a_cuidados/<largura>_<caso>.png. Não grava o save pessoal.

const FOLDER := "res://../build/screenshots/home_e1a_cuidados/"

var state: Node
var main: Control
var only: PackedStringArray = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	_run.call_deferred()
	create_timer(100).timeout.connect(func() -> void: quit(1))


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func node(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var modal: Variant = main.get(member)
		if modal is CanvasLayer:
			(modal as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var guide := node("WeekTutorial")
	if guide != null:
		guide.set_process(false)
		guide.hide()
	var notice := node("Toast")
	if notice != null:
		notice.hide()
	node("MoodBubble").hide()
	node("PetScreen").call("_sync_ask")


func shot(tag: String, seconds: float = 1.6, hush: bool = true) -> void:
	if not only.is_empty() and tag not in only:
		return
	await wait(0.3)
	if hush:
		quiet()
	await wait(seconds)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%d_%s.png" % [image.get_width(), tag])
	print(tag)


func home() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	for child: Node in main.get_children():
		if str(child.name).begins_with("Popover"):
			child.queue_free()
	main.call("show_screen", &"pet")
	await wait(0.2)


func needs(value: float, extra: Dictionary = {}) -> void:
	for id: String in ["hunger", "happiness", "energy", "hygiene"]:
		state.call("dev_set_need", id, float(extra.get(id, value)))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	saver.get_parent().remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.call("dev_belly_clock", false)
	state.get("progress").seen.intro = true
	state.get("inventory").call("from_dict", {"dog_food": 8})
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	var pet := node("PetScreen")
	pet.set("preview_hour", 12)
	(main.get("_hud").get("dev_button") as Control).visible = false
	var tray := node("CareTray")
	var wide := root.size.x > 400
	state.call("dev_take_photo", "h_arrival", 3)
	state.call("feed", "dog_food")  # sem isso a hora da refeição ganha de todos os outros pedidos
	needs(75.0, {"energy": 55.0, "hygiene": 40.0})
	await home()
	await shot("01_normal")
	if not wide:
		state.get("inventory").call("add", "basic_brush", 1)
		state.call("_changed")
		await shot("02_cinco_botoes")
		state.get("inventory").call("remove", "basic_brush", 1)
		needs(75.0, {"hygiene": 15.0})
		await shot("03_pede_banho")
		needs(75.0, {"happiness": 15.0})
		await shot("04_pede_brincar")
		needs(75.0, {"energy": 10.0})
		await shot("05_pede_dormir")
		needs(75.0, {"hunger": 10.0})
		await shot("06_pede_comida")
		needs(70.0)
		tray.call("choose_care", "sponge")
		await shot("07_opcoes_banho", 1.0, false)
		tray.call("close_food_menu")
		needs(80.0)
		pet.call("say", "Que carinho gostoso!", 6.0)
		await shot("08_fala", 0.8, false)
	tray.call("open_food_menu")
	await shot("09_comida", 1.4, false)
	tray.call("close_food_menu")
	needs(70.0)
	state.call("set_sleeping", true)
	pet.set("preview_hour", 21)
	await shot("10_noite", 2.6)
	state.call("set_sleeping", false)
	pet.set("preview_hour", 12)
	if wide:
		quit(0)
		return
	await wait(1.6)
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_seal_photo", "h_arrival")
	needs(80.0)
	await home()
	await shot("11_carta_fechada")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.get("progress").stats["arrival_box"] = 1
	needs(50.0)
	await home()
	await shot("12_um_botao")
	state.get("progress").claimed_quests["welcome"] = true
	state.get("progress").claimed_quests["lais_feed"] = true
	state.get("progress").claimed_quests["lais_bath"] = true
	state.call("_changed")
	await shot("13_tres_botoes")
	state.call("reset")
	state.call("dev_start_teething")
	state.call("dev_belly_clock", false)
	needs(90.0)
	await home()
	await shot("14_pede_crescer")
	var growth: Object = state.get("growth")
	(growth.get("delivered") as Dictionary).get("teething", {}).erase("chew_ring")
	(growth.get("done") as Dictionary).get("teething", {}).erase("key")
	(state.get("inventory") as Object).call("add", "chew_ring", 1)
	state.call("_changed")
	await shot("15_pede_presente")
	state.call("reset")
	state.call("dev_start_praca")
	state.call("dev_belly_clock", false)
	needs(90.0)
	await home()
	state.call("dev_refresh_wishes")
	await shot("16_tiro_pixel_desejo", 2.0)
	var walk: Object = state.get("walk_state")
	(state.get("inventory") as Object).call("add", "stick", 500)
	walk.set("pending_return", {"id": "park_loop", "left": {"stick": 2}, "result_shown": true})
	state.call("_changed")
	state.get("wishes").current = {}
	await shot("17_pede_achados")
	walk.set("pending_return", {})
	walk.set("current", {"id": "park_loop", "ready_at": 9999999999.0, "seed": 42})
	state.call("_changed")
	await shot("18_passeio", 2.0)
	quit(0)
