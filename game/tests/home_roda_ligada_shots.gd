extends SceneTree
## Capturas da roda de comidas LIGADA na casca inteira (NÃO é teste). Rodar sem --headless:
##   godot --path game --resolution 360x780 -s res://tests/home_roda_ligada_shots.gd
## PNGs em build/screenshots/home_roda_ligada/.
const FOLDER := "res://../build/screenshots/home_roda_ligada/"

var state: Node
var db: Node
var main: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(100).timeout.connect(func() -> void:
		print("tempo esgotado")
		quit(1))


func _save(shot: String) -> void:
	await create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%s_%dx%d.png" % [shot, image.get_width(), image.get_height()])
	print("captura ", shot)


func _dish(type: String, ingredients: Array) -> String:
	return str((load("res://scripts/state/dish_rules.gd") as GDScript).call("make_id", type, ingredients, 1))


func _stock(count: int) -> void:
	var items := {"puppy_mash": 3}
	if count >= 3:
		items.merge({"vegetable_soup": 2, "carrot_snack": 1})
	if count > 3:
		for named: Dictionary in db.dishes.named:
			if items.size() >= count - 4: break
			items[_dish(str(named.type), named.ingredients)] = 2
		items.merge({"dog_food": 3, "strawberry_pop": 1, "frozen_carrot": 1, "growth_kibble": 1})
	state.inventory.from_dict(items)


func _fresh(with_lesson: bool) -> void:
	if main != null:
		main.queue_free()
		main = null
		await process_frame
		await process_frame
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.week.tutorial["arrival"] = {"done": true}
	state.growth.phase = "puppy"
	if with_lesson:
		db.week_story.food_lesson["quest"] = str(state.progress.current_main_quest())
	else:
		for lesson: Dictionary in db.week_tutorials:
			state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("dev_week_goto", 1)
	state.call("dev_week_hour", 10)
	state.call("update_week")
	if not with_lesson:
		state.finish_food_lesson()
		state.progress.stats["feed"] = 1
		for need: String in ["hunger", "happiness", "energy", "hygiene"]: state.dog.needs[need] = 60.0
		state.dog.updated_at = state.now()
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout


func _hide_cards() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			(layer as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")

	for count: int in [18, 3, 1]:
		await _fresh(false)
		_hide_cards()
		_stock(count)
		state.call("_changed")
		var tray := main.find_child("CareTray", true, false)
		tray.call("open_food_menu")
		await _save("roda_%02d" % count)
		if count == 18:
			tray.call("close_food_menu")
			await _save("fechada_volta_ao_normal")

	await _fresh(true)
	state.inventory.add("puppy_mash", 1)
	state.call("_changed")
	await _save("aula_comida_roda")
	quit(0)
