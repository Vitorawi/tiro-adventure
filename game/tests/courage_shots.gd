extends SceneTree
## Capturas da régua de coragem (etapa 00 de Praça e mata). Rode SEM --headless, com --resolution 360x780 (390x844, 412x915).
## Grava em build/screenshots/praca_00/. Falha se um medalhão sair da régua.
var state: Node
var main: Node
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var size := root.get_visible_rect().size
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/praca_00/")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder + "%dx%d_%s.png" % [int(size.x), int(size.y), name])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	main.get_node("Celebration").hide()
	var ui: GDScript = load("res://scripts/ui/courage_ui.gd")
	var width := minf(root.get_visible_rect().size.x - 40.0, 340.0)
	var layer := CanvasLayer.new()
	layer.layer = 40
	root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color("f4e4c1")
	back.size = root.get_visible_rect().size
	layer.add_child(back)
	var y := 90.0
	var previous := 0
	for points: int in [0, 5, 16, 47, 70]:
		state.get("progress").stats["courage"] = points
		var bar: Control = ui.call("bar", width)
		bar.position = Vector2(20, y)
		layer.add_child(bar)
		y += 90.0
		await create_timer(0.1).timeout
		for medal: Control in bar.find_children("CourageMedal_*", "Control", true, false):
			var rect := medal.get_global_rect()
			if rect.position.x < bar.global_position.x - 1 or rect.end.x > bar.global_position.x + width + 1:
				failures.append("medalhão fora da régua com %d pontos: %s" % [points, medal.name])
		previous = points
	await shot("a_reguas")
	layer.queue_free()
	state.get("progress").stats["courage"] = 16
	root.get_node("Events").emit_signal("courage_level_up", 2)
	await shot("b_aviso_dourado")
	if failures.is_empty():
		print("COURAGE SHOTS: OK")
		quit(0)
	else:
		for failure in failures:
			print("FAIL ", failure)
		quit(1)
