extends SceneTree
## Filme da tela do crescer para o Vitor ver no celular. NÃO é teste da suíte.
##   godot --path game --resolution 780x1688 --fixed-fps 60 -s res://tests/growth_page_film.gd -- --out=crescer_a --cena=abrir|pronto|pular
## Quadros em build/screenshots/<out>/f%05d.jpg; juntar com ffmpeg (H.264, yuv420p, faststart).

var state: Node
var main: Node
var folder := "res://../build/screenshots/crescer_film/"
var scene := "abrir"
var saved := 0
var hand: TextureRect


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
		if arg.begins_with("--cena="): scene = arg.trim_prefix("--cena=")
	_run.call_deferred()


func _hold(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path(folder) + "f%05d.jpg" % saved, 0.93)
		saved += 1


## O dedo chega, encosta (toque de verdade, pela árvore) e some.
func _tap(at: Vector2) -> void:
	hand.visible = true
	hand.modulate.a = 0.0
	hand.position = at + Vector2(24, 40)
	var tween := create_tween().set_parallel()
	tween.tween_property(hand, "modulate:a", 1.0, 0.15)
	tween.tween_property(hand, "position", at + Vector2(-14, -4), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _hold(0.36)
	hand.scale = Vector2.ONE * 0.88
	for down: bool in [true, false]:
		var touch := InputEventMouseButton.new()
		touch.button_index = MOUSE_BUTTON_LEFT
		touch.pressed = down
		touch.position = at
		touch.global_position = at
		root.push_input(touch, true)
		await _hold(0.07)
	hand.scale = Vector2.ONE
	create_tween().tween_property(hand, "modulate:a", 0.0, 0.2)
	await _hold(0.22)
	hand.visible = false


func _page() -> Control:
	return main.find_child("GrowthPanel", true, false) as Control


func _at(id: String) -> Vector2:
	return (_page().call("tile", id) as Control).get_global_rect().get_center()


func _done(ids: Array) -> void:
	var map := {}
	for id: String in ids: map[id] = true
	state.get("growth").done = {"teething": map}
	state.call("_changed")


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
	hand = TextureRect.new()
	hand.texture = load("res://assets/sprites/ui/cook_together/hand.png")
	hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand.size = Vector2(54, 62)
	hand.z_index = 100
	hand.visible = false
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(hand)
	var script: GDScript = load("res://scripts/ui/growth_page.gd")
	var ui: GDScript = load("res://scripts/ui/growth_ui.gd")
	state.call("dev_set_phase", "puppy")
	if scene == "abrir":
		var ready := ["days", "dishes", "key_egg", "play", "invented"]
		_done(ready)
		for id: String in ready: script.get("fresh").append(id)
		ui.call("open")
		await _hold(5.0)
		await _tap(_at("key_fish"))
		await _hold(1.3)
	elif scene == "pular":
		# Um dia já foi dado com comida; as estrelas pagam os outros dois, um de cada vez.
		state.call("finish_food_lesson")
		state.call("_dev_path", "path_stars", 9)
		state.call("_sync_path_stats")
		state.get("progress").stats["well_fed_day"] = 1
		_done(["key", "dishes", "star_dish", "key_egg", "key_fruit", "tricks"])
		ui.call("open")
		await _hold(2.0)
		# Ainda não dá: diz quantas faltam e leva a jogar.
		await _tap(_at("days"))
		await _hold(1.8)
		state.call("_dev_path", "path_stars", 32)
		state.call("_sync_path_stats")
		state.call("_changed")
		await _hold(1.6)
		for turn in 2:
			if turn > 0:
				await _tap(_at("days"))
				await _hold(1.5)
			var button := _page().find_child("SkipDay", true, false) as Control
			if button == null:
				print("FAIL: sem o botão: ", state.call("star_paw_error"))
				break
			await _tap(button.get_global_rect().get_center())
			await _hold(2.9)
		await _hold(1.0)
	else:
		_done(["key", "days", "dishes", "star_dish", "invented", "key_egg", "key_fruit", "key_fish", "stars", "tricks", "sit_good"])
		for id: String in ["star_dish", "key_fruit", "key_fish", "stars", "sit_good"]: script.get("fresh").append(id)
		ui.call("open")
		await _hold(6.4)
	print("quadros: ", saved)
	quit()
