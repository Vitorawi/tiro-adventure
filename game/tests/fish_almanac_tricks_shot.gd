extends SceneTree
## Folha com todos os desenhos de truque do almanaque (chamar e vencer), para conferir um a um. Não é teste.
## --path game --resolution 960x780 -s res://tests/fish_almanac_tricks_shot.gd -- --at=0.35


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var at := 0.35
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--at="):
			at = float(arg.trim_prefix("--at="))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1260, 900)
	var trick: GDScript = load("res://scripts/ui/fish_almanac_trick.gd")
	var art: GDScript = load("res://scripts/ui/lake_art.gd")
	var back := ColorRect.new()
	back.color = Color("f6e6c4")
	back.size = Vector2(1260, 900)
	root.add_child(back)
	var list: Array = []
	for key: String in trick.get_script_constant_map().CALLS:
		list.append(["call", key])
	for key: String in trick.get_script_constant_map().FIGHTS:
		list.append(["fight", key])
	for i in list.size():
		var cell := Vector2((i % 4) * 314 + 4, (i / 4) * 98 + 2)
		var bg := ColorRect.new()
		bg.color = Color("a9dcf5") if list[i][0] == "call" else Color("fbd9a0")
		bg.position = cell
		bg.size = Vector2(308, 94)
		root.add_child(bg)
		var label := Label.new()
		label.text = "%s %s" % list[i]
		label.position = cell + Vector2(196, 4)
		label.add_theme_color_override("font_color", Color.BLACK)
		var node: Control = trick.new()
		node.position = cell
		node.size = Vector2(195, 90)
		root.add_child(node)
		root.add_child(label)
		node.call("setup", list[i][0], list[i][1], art.call("tex", "fish_tucunare"), art.call("tex", "bait_lure"), false, [])
		node.set("clock", at * 2.0)
		node.queue_redraw()
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../build/screenshots/pesca_v2/almanaque/")
	DirAccess.make_dir_recursive_absolute(path)
	root.get_texture().get_image().save_png(path + "truques_%02d.png" % roundi(at * 100))
	quit()
