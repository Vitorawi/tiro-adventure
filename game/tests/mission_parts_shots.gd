extends SceneTree
## Vitrine das peças da tela de Missões (M2a), com os dados das fotos-alvo. NÃO é teste.
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/mission_parts_shots.gd
## PNGs em build/screenshots/mission_parts/<largura>x<altura>/ (em 2x, como as fotos-alvo). Prancha alvo × jogo:
## py -I build/missoes_jogo/prancha_pecas.py

const OUT := "res://../build/screenshots/mission_parts/"
const SIZES: Array[Vector2i] = [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	root.get_node("GameState").call("reset")
	root.get_node("GameState").call("dev_set_phase", "puppy")
	load("res://scripts/ui/motion.gd").set("reduced", true)
	var stage: GDScript = load("res://tests/helpers/mission_stage.gd")
	for size: Vector2i in SIZES:
		var view := SubViewport.new()
		view.size = size * 2
		view.size_2d_override = size
		view.size_2d_override_stretch = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		root.add_child(view)
		var folder := ProjectSettings.globalize_path(OUT) + "%dx%d/" % [size.x, size.y]
		DirAccess.make_dir_recursive_absolute(folder)
		for id: String in stage.get("NAMES"):
			var board: Control = stage.call("build", Vector2(size))
			view.add_child(board)
			stage.call("show", board, id)
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png(folder + id + ".png")
			board.free()
		view.free()
	print("vitrine pronta")
	quit()
