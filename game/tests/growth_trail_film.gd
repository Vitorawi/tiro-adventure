extends SceneTree
## Filme e fotos da trilha do crescer. NÃO é teste da suíte.
##   godot --path game --resolution 390x844 --fixed-fps 60 -s res://tests/growth_trail_film.gd -- --out=trilha [--every=6] [--cena=abrir|pronto|cinco|fome]
## Quadros em build/screenshots/<out>/f%05d.jpg (`--every=N` guarda um a cada N).

var state: Node
var main: Node
var trail: Control
var folder := "res://../build/screenshots/trilha/"
var every := 1
var scene := "abrir"
var frame := 0
var saved := 0
var hand: TextureRect


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
		if arg.begins_with("--every="): every = int(arg.trim_prefix("--every="))
		if arg.begins_with("--cena="): scene = arg.trim_prefix("--cena=")
	_run.call_deferred()


class Page:
	extends Control
	var trail: Control
	func place(area: Vector2, bottom: float) -> void:
		size = area
		if trail.get_parent() == null:
			add_child(trail)
			trail.call("place", Vector2(area.x, bottom))
			trail.call("intro")


func _hold(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await process_frame
		await RenderingServer.frame_post_draw
		if frame % every == 0:
			var image := root.get_texture().get_image()
			image.save_jpg(ProjectSettings.globalize_path(folder) + "f%05d.jpg" % saved, 0.93)
			saved += 1
		frame += 1


## O dedo aparece, encosta e some; o toque de verdade sai no meio.
func _tap(at: Vector2, act: Callable) -> void:
	hand.visible = true
	hand.modulate.a = 0.0
	var tween := create_tween()
	hand.position = at + Vector2(26, 40)
	tween.set_parallel()
	tween.tween_property(hand, "modulate:a", 1.0, 0.15)
	tween.tween_property(hand, "position", at + Vector2(-8, 0), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _hold(0.36)
	hand.scale = Vector2.ONE * 0.88
	act.call()
	await _hold(0.14)
	hand.scale = Vector2.ONE
	var out := create_tween()
	out.tween_property(hand, "modulate:a", 0.0, 0.22)
	await _hold(0.24)
	hand.visible = false


func _stone(id: String) -> Vector2:
	var stone: Control = trail.get("_stones")[id]
	return stone.get_global_rect().get_center()


func _data(phase: String, target: String, done: Array, amounts: Dictionary, now: String) -> Dictionary:
	state.call("dev_set_phase", phase)
	var ui: GDScript = load("res://scripts/ui/growth_ui.gd")
	var info: Dictionary = state.call("growth_info")
	var steps: Array[Dictionary] = []
	for req: Dictionary in info.requirements:
		var view: Dictionary = ui.call("step_view", req)
		var need := int(view.need)
		steps.append({"id": str(req.id), "icon": ui.call("step_art", req), "title": view.title, "text": str(ui.call("how", req, view)).split(" Tipos")[0], "need": need,
			"have": need if done.has(str(req.id)) else int(amounts.get(str(req.id), 0)), "done": done.has(str(req.id)),
			"button": view.get("action_short", view.action), "green": false})
	var opens: Array = info.next.get("unlocks_text", [])
	var prize := "" if opens.is_empty() else str(opens[0]).split(" · ")[0]
	return {"phase": phase, "next": target, "next_name": info.next.get("name", ""), "prize": prize, "steps": steps, "now": now}


## Dia e noite com fome: ele sonha com comida, cutuca a tigela vazia, late; depois come e a tigela enche.
func _hungry() -> void:
	for id: String in ["puppy_mash", "fish_mash", "dish_sopinha_abobora+cenoura+ovo_2"]: state.get("inventory").call("add", id, 3)
	state.call("dev_set_phase", "puppy")
	state.call("finish_food_lesson")
	state.call("dev_week_goto", 4)
	state.call("dev_week_hour", 9)
	state.call("update_week")
	load("res://scripts/ui/meal_ui.gd").call("open_today")
	await _hold(9.0)
	state.call("feed", "puppy_mash")
	await _hold(3.0)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer: (node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	if scene == "fome":
		await _hungry()
		print("quadros: ", saved)
		quit()
		return
	trail = load("res://scripts/ui/growth_trail.gd").new()
	var data: Dictionary
	match scene:
		"cinco": data = _data("newborn", "puppy", ["feed", "bath"], {}, "play")
		"pronto": data = _data("puppy", "teething", ["key", "days", "dishes", "star_dish", "invented", "key_egg", "key_fruit", "key_fish", "play", "catch", "tricks"], {"sit_good": 1}, "sit_good")
		_: data = _data("puppy", "teething", ["key", "star_dish", "key_egg", "catch"], {"days": 3, "dishes": 5, "play": 5, "tricks": 1}, "invented")
	trail.call("setup", data)
	var page := Page.new()
	page.trail = trail
	hand = TextureRect.new()
	hand.texture = load("res://assets/sprites/ui/cook_together/hand.png")
	hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand.size = Vector2(54, 62)
	hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand.z_index = 100
	hand.visible = false
	hand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(hand)
	load("res://scripts/ui/frame_panel.gd").call("open", {"name": "GrowthScreen", "page": page})
	if scene == "cinco":
		await _hold(4.0)
	elif scene == "pronto":
		await _hold(3.0)
		trail.call("complete", "sit_good")
		await _hold(4.2)
	else:
		await _hold(3.4)
		await _tap(_stone("play"), func() -> void: trail.call("choose", "play"))
		await _hold(1.3)
		await _tap(Vector2(root.get_visible_rect().size.x / 2.0, 90), func() -> void: trail.call("choose", "next"))
		await _hold(1.5)
		await _tap(_stone("invented"), func() -> void: trail.call("choose", "invented"))
		await _hold(1.0)
		trail.call("complete", "invented")
		await _hold(3.2)
	print("quadros: ", saved)
	quit()
