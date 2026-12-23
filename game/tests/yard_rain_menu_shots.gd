extends "res://tests/yard_rain_menu_test.gd"
## Capturas das telas em volta da Chuva de petiscos (mesmo roteiro do teste). Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/yard_rain_menu_shots.gd
## Saída: build/screenshots/chuva_v3/menu/.

var folder := ""


func _initialize() -> void:
	shooting = true
	folder = ProjectSettings.globalize_path("res://../build/screenshots/chuva_v3/menu")
	DirAccess.make_dir_recursive_absolute(folder)
	super._initialize()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))
