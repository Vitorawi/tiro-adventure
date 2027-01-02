extends SceneTree
## Folha de conferência (não é teste): cada quadro dos clipes dos truques com uma fantasia. `-- --hat=party --out=pasta --phase=teething`.

func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := "res://../build/screenshots/trick_hats"
	var hats: Array = ["bandana"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--hat="):
			hats = arg.trim_prefix("--hat=").split(",")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var figure: GDScript = load("res://scripts/ui/tiro_figure.gd")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):
			(load("res://scripts/ui/dog_art.gd") as GDScript).set("phase", arg.trim_prefix("--phase="))
	var images: Dictionary = figure.call("art").images
	for hat: String in hats:
		var view := SubViewport.new()
		view.size = Vector2i(1800, 1700)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var back := ColorRect.new()
		back.color = Color("8fa06a")
		back.size = Vector2(1800, 1700)
		view.add_child(back)
		var row := 0
		for clip: String in ["sitdown", "give", "lie", "belly", "turn", "bark", "hop", "look", "bliss"]:
			var n := 0
			while images.has("%s_%d" % [clip, n]):
				var node: Node2D = figure.new("%s_%d" % [clip, n], hat, 0.95)
				node.position = Vector2(70 + (n % 13) * 138, 160 + (row + n / 13) * 130)
				view.add_child(node)
				n += 1
			row += 1 + (n - 1) / 13
		for i in 4:
			await process_frame
		view.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + "/" + hat + ".png"))
		view.queue_free()
	quit()
