extends "res://tests/praca_ch13_test.gd"
## Capturas do que o capítulo 13 ganhou: o tour do Para crescer, o petisco da Pipoca (Dar petisco e corações) e a Rua das
## flores no menu de passeios. NÃO é teste: roda SEM --headless, com --resolution 360x780 (ou 390x844, 412x915), e grava em
## build/screenshots/praca_ch13/. Falha (código 1) se o balão ou o alvo do guia saírem da tela, se o balão cobrir o alvo
## ou se o alvo apontado for invisível (as mesmas conferências do praca_ch13_test, que joga o capítulo inteiro).
##   godot --path game --resolution 360x780 -s res://tests/praca_ch13_shots.gd

var out := "praca_ch13"


func _initialize() -> void:
	label = "PRACA CH13 SHOTS"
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
