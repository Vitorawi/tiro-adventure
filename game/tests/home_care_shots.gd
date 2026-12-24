extends SceneTree
## Capturas da home nova: botões da direita e o quarto (NÃO é teste). SEM --headless:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/home_care_shots.gd [-- --only=a,b]
## PNGs em build/screenshots/home_botoes/<largura>_<caso>.png. Não grava o save pessoal.

const FOLDER := "res://../build/screenshots/home_botoes/"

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
	state.call("dev_start_teething")
	state.call("dev_belly_clock", false)
	state.call("dev_week_hour", 12)
	state.call("update_week")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	var pet := node("PetScreen")
	pet.set("preview_hour", 12)
	(main.get("_hud").get("dev_button") as Control).visible = false
	var wide := root.size.x > 400
	state.call("finish_album_tutorial")
	state.call("dev_take_photo", "h_arrival", 3)
	state.get("inventory").call("add", "puppy_mash", 3)
	needs(75.0)
	await home()
	await shot("01_dia")
	if wide:
		quit(0)
		return
	state.call("set_sleeping", true)
	pet.set("preview_hour", 21)
	await shot("02_noite_dormindo", 2.6)
	state.call("set_sleeping", false)
	await shot("03_noite_acordado", 2.4)
	pet.set("preview_hour", 12)
	node("CareTray").call("open_food_menu")
	await shot("04_roda", 1.6, false)
	node("CareTray").call("close_food_menu")
	await wait(1.2)
	var walk: Object = state.get("walk_state")
	walk.set("current", {"id": "park_loop", "ready_at": 9999999999.0, "seed": 42})
	state.call("_changed")
	await shot("05_passeio", 2.0)
	walk.set("current", {})
	state.call("reset")
	state.get("progress").seen.intro = true
	needs(80.0)
	await home()
	await shot("06_so_caderninho")
	quit(0)
