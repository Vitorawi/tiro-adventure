extends "res://tests/praca_ch17_test.gd"
## Capturas do que o capítulo 17 ganhou: Rola, Tiro!, o mirante, Tudo pronto? e a cerimônia do Aventureiro. NÃO é teste: roda SEM
## --headless, com --resolution 360x780 (ou 390x844, 412x915), e grava em build/screenshots/praca_ch17/. Falha (código 1) se o balão
## ou o alvo do guia saírem da tela, se o balão cobrir o alvo ou se o alvo for invisível (as mesmas conferências do praca_ch17_test).
##   godot --path game --resolution 360x780 -s res://tests/praca_ch17_shots.gd

var out := "praca_ch17"


func _initialize() -> void:
	label = "PRACA CH17 SHOTS"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	super._initialize()


func _shot(name: String) -> void:
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(dir)
	var image := root.get_texture().get_image()
	var safe := name.replace(" ", "_").replace("(", "").replace(")", "").replace("í", "i")
	image.save_png(dir.path_join("%s_%dx%d.png" % [safe, image.get_width(), image.get_height()]))
