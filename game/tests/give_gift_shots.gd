extends "res://tests/give_gift_test.gd"
## Capturas do botão "Dar" e do cartão do presente. NÃO é teste: roda SEM --headless, com --resolution 360x780 (ou 390x844,
## 412x915) e grava em build/screenshots/give_gift/<largura>x<altura>/. Falha se o botão Dar sobrepuser a cabeça, o desejo, a
## fome, as fotos, o caderninho, o Álbum ou o Cuidar, se sair da tela ou tiver alvo < 44 (as conferências do give_gift_test).
##   godot --path game --resolution 360x780 -s res://tests/give_gift_shots.gd


func _initialize() -> void:
	label = "GIVE GIFT SHOTS"
	super._initialize()


func _shot(name: String) -> void:
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/give_gift/%dx%d" % [image.get_width(), image.get_height()])
	DirAccess.make_dir_recursive_absolute(dir)
	image.save_png(dir.path_join(name + ".png"))


func _crowd() -> void:
	state.call("dev_refresh_wishes")
	state.call("dev_week_hour", 12)
	state.get("week").days.clear()  # sem refeição feita hoje: a tigela e o balão da fome acendem
	state.call("dev_take_photo", "h_arrival", 1)
	state.call("feature_photo", "h_arrival")
	state.call("_changed")
	await frames(8)
