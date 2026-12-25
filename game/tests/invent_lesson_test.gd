extends SceneTree
## Aula do Inventar (WeekTutorial "invent"): a mão aponta um ingrediente da caixa, depois outro que combina e, com o
## prato montado, o botão Junto do cartão. Nada fica escondido atrás do véu.
## --headless --path game -s res://tests/invent_lesson_test.gd

var failures := 0
var state: Node
var main: Control
var cook: Script


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("INVENT LESSON: " + message)


func frames(count: int = 4) -> void:
	for i in count:
		await process_frame


func node(node_name: String) -> Control:
	var panel := cook.call("current") as Control
	return panel.find_child(node_name, true, false) as Control if panel != null else null


func tap(target: Control) -> void:
	if target is Button:
		(target as Button).pressed.emit()
		return
	var hit := target.get_node_or_null("Hit") as Control
	if hit != null:
		target = hit
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = target.size / 2.0
		target.gui_input.emit(click)


func lesson() -> Dictionary:
	for each: Dictionary in root.get_node("Database").get("week_tutorials"):
		if each.id == "invent":
			return each
	return {}


func located(guide: Node) -> Dictionary:
	return guide.call("_locate", lesson())


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	cook = load("res://scripts/ui/cook_panel.gd")
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", 8)
	state.call("_mark_all_seen")
	state.get("week").tutorial["arrival"] = {"done": true}  # semana em andamento: a aula do Inventar vale
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	for item: String in ["carrot", "potato", "sweet_potato", "pumpkin"]:
		state.get("inventory").call("add", item, 3)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames()
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await frames()
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var house := main.find_child("World_house", true, false) as Control
	house.call("close_tray")
	house.call("open_station_tray", "stove", "")
	await frames()
	tap(node("InventHalf"))
	await frames()
	var guide := main.find_child("WeekTutorial", true, false)
	check(guide != null, "WeekTutorial existe")
	var panel := cook.call("current") as Control
	check(bool(panel.get("invent_mode")), "a aba Inventar abre")
	var spot := located(guide)
	check(str(spot.get("target", "")) == "@inv_slot", "primeiro a mão aponta um ingrediente da caixa: %s" % [spot])
	var first: Rect2 = guide.call("_target", "@inv_slot")
	var stocked := ["carrot", "potato", "sweet_potato", "pumpkin"].filter(func(item: String) -> bool:
		var cell := node("InvCell_" + item)
		return cell != null and cell.get_global_rect().get_center().distance_to(first.get_center()) < 4.0)
	check(first.has_area() and stocked.size() == 1, "o alvo é um cartão com estoque %s" % [stocked])
	panel.call("put", "cenoura")
	await create_timer(0.5).timeout
	spot = located(guide)
	check((panel.get("picks") as Array) == ["cenoura"], "o ingrediente entrou na panela")
	check(str(spot.get("target", "")) in ["@inv_picker", "@inv_cook"], "depois a mão pede mais um, ou já manda cozinhar: %s" % [spot])
	panel.call("put", "batata")
	await create_timer(0.5).timeout
	spot = located(guide)
	check(str(spot.get("target", "")) == "@inv_cook", "prato montado: a mão vai para Cozinhar junto: %s" % [spot])
	check((guide.call("_target", "@inv_cook") as Rect2).intersects(node("InvCookButton").get_global_rect()), "o alvo é o botão Junto")
	print("INVENT LESSON TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
