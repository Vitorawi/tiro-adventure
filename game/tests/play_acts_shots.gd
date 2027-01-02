extends SceneTree
## Prancha das ceninhas do menu de brincar e de truques (`PlayActs`): uma linha por cena, oito momentos. Não é teste.
## xvfb-run godot --path game --resolution 1300x1400 -s res://tests/play_acts_shots.gd

const IDS := ["ball", "catch", "run", "air", "sit", "paw", "lie_down", "talk", "roll", "jump", "spin"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1300, 1400)
	var acts: Variant = load("res://scripts/ui/play_acts.gd").new()
	var sheet := Node2D.new()
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(sheet)
	sheet.draw.connect(func() -> void:
		sheet.draw_rect(Rect2(0, 0, 1300, 1400), Color("bfe0a0"))
		for row in IDS.size():
			for i in 8:
				acts.call("draw", sheet, IDS[row], 0.15 + i * 0.44, Transform2D(0.0, Vector2(i * 162.0, row * 126.0 + 8.0))))
	await process_frame
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/play_acts")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join("prancha.png"))
	quit()
