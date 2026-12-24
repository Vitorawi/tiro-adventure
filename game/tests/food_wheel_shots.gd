extends SceneTree
## Capturas da roda de comidas sobre o quarto, com o Tiro. NÃO é teste; rodar SEM --headless:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/food_wheel_shots.gd [-- --only=18]
## PNGs em build/screenshots/home_e1a_roda/<largura>_<caso>.png. Não grava o save pessoal.
var state: Node
var database: Node
var wheel: Control
var world: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(100).timeout.connect(func() -> void: quit(1))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _stock(items: Dictionary) -> void:
	var inventory: RefCounted = state.get("inventory")
	for id: String in database.get("items"):
		var have := int(inventory.call("count", id))
		if have > 0:
			inventory.call("remove", id, have)
	for id: String in items:
		inventory.call("add", id, int(items[id]))


func _dish(type: String, ingredients: Array) -> String:
	return str((load("res://scripts/state/dish_rules.gd") as GDScript).call("make_id", type, ingredients, 1))


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../build/screenshots/home_e1a_roda/")
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%d_%s.png" % [image.get_width(), tag])


func _show(items: Dictionary) -> void:
	_stock(items)
	var pantry: GDScript = load("res://scripts/ui/pantry.gd")
	var list: Array = pantry.call("entries")
	wheel.call("close")
	await _wait(0.6)
	wheel.call("setup", list, pantry.call("best", list))
	wheel.call("open")
	create_tween().tween_property(world, "position:y", -float(wheel.get("lift")), 0.4)
	await _wait(1.6)


func _event(at: Vector2, pressed: Variant) -> void:
	var event: InputEventMouse
	if pressed == null:
		event = InputEventMouseMotion.new()
	else:
		event = InputEventMouseButton.new()
		(event as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
		(event as InputEventMouseButton).pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _run() -> void:
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	await _wait(0.3)
	state = root.get_node("GameState")
	database = root.get_node("Database")
	state.call("reset")
	state.call("finish_food_lesson")
	root.snap_2d_transforms_to_pixel = false  # como a aba Tiro

	world = Control.new()
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(world)
	var room: Control = (load("res://scripts/ui/pet_backdrop.gd") as GDScript).new()
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.add_child(room)
	var dog := TextureRect.new()
	dog.texture = load("res://assets/sprites/characters/tiro_pet_puppy_illustrated/idle_breathe/frame_00.png")
	dog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dog.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var picture := dog.texture.get_image()
	var used := picture.get_used_rect()
	var scale := 274.0 / used.size.y
	dog.size = Vector2(picture.get_size()) * scale
	var view := root.get_visible_rect().size
	dog.position = Vector2(view.x / 2.0, view.y - 182.0) - Vector2(used.get_center().x, used.end.y) * scale
	world.add_child(dog)
	# A tábua das abas fica na tela com a roda aberta (só os botões somem): os tipos ficam em cima dela.
	var bar := TextureRect.new()
	bar.texture = load("res://assets/sprites/ui/home/home_tabbar.png")
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.stretch_mode = TextureRect.STRETCH_SCALE
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bar.size = Vector2(view.x, roundf(view.x * 311.0 / 1080.0))
	bar.position = Vector2(0, view.y - bar.size.y)
	bar.z_index = 5
	world.get_parent().add_child(bar)
	wheel = (load("res://scripts/ui/food_wheel.gd") as GDScript).new()
	root.add_child(wheel)
	await _wait(0.2)

	var many := {}
	for named: Dictionary in database.get("dishes").named:
		if many.size() >= 14: break
		many[_dish(str(named.type), named.ingredients)] = 2
	many.merge({"dog_food": 3, "strawberry_pop": 1, "frozen_carrot": 1, "growth_kibble": 1})
	var fav := str(state.call("favorite_food"))
	state.get("growth").tastes[many.keys()[0]] = "liked"
	state.get("growth").tastes[fav] = "loved"

	if only == "18":
		await _show(many)
		await _shot("18")
		quit()
		return
	await _show({})
	await _shot("0")
	await _show({"puppy_mash": 1})
	await _shot("1")
	await _show({"puppy_mash": 2, "vegetable_soup": 1, "carrot_snack": 1})
	await _shot("3")
	await _show(many)
	await _shot("18")
	var card := wheel.find_child("Care_" + str(wheel.call("front_item")), true, false) as Control
	var from := card.get_global_transform() * Vector2(56, 67)
	_event(from, true)
	for i in 6:
		await _wait(0.03)
		_event(from.lerp(Vector2(230, 420), (i + 1) / 6.0), null)
	await _wait(0.3)
	await _shot("18_arrasto")
	_event(Vector2(20, 100), null)
	_event(Vector2(20, 100), false)
	await _wait(0.4)
	var chip := wheel.find_child("Type_petisco", true, false) as Control
	_event(chip.get_global_rect().position + Vector2(28, 30), true)
	_event(chip.get_global_rect().position + Vector2(28, 30), false)
	await _wait(1.3)
	await _shot("18_outro_tipo")
	quit()
