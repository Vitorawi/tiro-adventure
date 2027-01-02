extends SceneTree
## Prancha do cachorro da cozinha e da lagoa com os pontos usados na tela (linha da bancada, chão, boca com a vara).
## godot --path game --resolution 1200x1500 -s res://tests/dog_poses_shots.gd -- --out=dog_poses


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var make := func(path: String) -> GDScript: return load("res://scripts/ui/%s.gd" % path) as GDScript
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1200, 1500)
	var board := Node2D.new()
	root.add_child(board)
	board.draw.connect(_draw.bind(board))
	var i := 0
	for pose: String in ((make.call("dog_poses") as GDScript).new("chef") as RefCounted).call("names"):
		var chef: Node2D = (make.call("cook_chef") as GDScript).new()
		board.add_child(chef)
		chef.set("size", 210.0)
		chef.position = Vector2(75 + (i % 8) * 150, 170 + (i / 8) * 190)
		chef.set("pose", pose)
		i += 1
	for k in 4:
		await process_frame
	RenderingServer.force_draw()
	var out := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/dog_poses")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join("prancha.png"))
	quit()


func _draw(board: Node2D) -> void:
	board.draw_rect(Rect2(0, 0, 1200, 1500), Color("a9cfe0"))
	for y: float in [170.0, 360.0]:
		board.draw_rect(Rect2(0, y, 1200, 20), Color("c98b4e"))
	var i := 0
	for pose: String in ((load("res://scripts/ui/dog_poses.gd") as GDScript).new("lake") as RefCounted).call("names"):
		if pose.ends_with("_blink") or pose.begins_with("tail_"):
			continue
		var pen: Variant = (load("res://scripts/ui/lake_pen.gd") as GDScript).new()
		pen.item = board
		var pup: Variant = (load("res://scripts/ui/lake_pup.gd") as GDScript).new()
		pup.place(258.0, 0.0)
		pup.reset("mouth" if pose.begins_with("pull") or pose in ["super", "drag"] else "holder", pose)
		pen.save()
		pen.move(10 + (i % 4) * 295, 380 + (i / 4) * 275)
		pup.draw(pen)
		pen.restore()
		i += 1
