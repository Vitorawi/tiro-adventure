extends "res://tests/praca_ch14_test.gd"
## Capturas do que o capítulo 14 ganhou: o petisco do Fred, o tour do Bosque e a busca de madeira. NÃO é teste: roda SEM --headless,
## com --resolution 360x780 (ou 390x844, 412x915), e grava em build/screenshots/praca_ch14/. Falha (código 1) se o balão ou o alvo do
## guia saírem da tela, se o balão cobrir o alvo ou se o alvo for invisível (as mesmas conferências do praca_ch14_test).
##   godot --path game --resolution 360x780 -s res://tests/praca_ch14_shots.gd

var out := "praca_ch14"


func _initialize() -> void:
	label = "PRACA CH14 SHOTS"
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


func _snap(name: String) -> void:
	await _shot(name)


## Igual ao da base, mas fotografa o cartão do passo (Nina abrindo a trilha) antes do Ir.
func _pill_go(lesson: String = "") -> void:
	main.call("show_screen", &"pet")
	await create_timer(0.6).timeout
	_quiet()
	# A pílula não tem mais mão: nenhuma lição pode apontar para ela.
	var pill := main.find_child("NextStep", true, false) as Control
	var tutorial := main.find_child("WeekTutorial", true, false)
	if pill != null and tutorial != null and tutorial.visible and str(tutorial.get("active")) != "" and not _points_at_go(tutorial):
		check(not (tutorial.get("_anchor_rect") as Rect2).intersects(pill.get_global_rect()), "o guia não aponta a pílula (%s)" % lesson)
	var button := main.find_child("NextStep", true, false) as Button
	if button == null:
		return
	button.pressed.emit()
	await create_timer(0.5).timeout
	var speech := main.find_child("StepSpeech", true, false)
	if speech != null and str(speech.get("text")).contains("trilha"):
		await _shot("trilha_nina_cartao")
	var go := main.find_child("StepCardGo", true, false) as Button
	if go != null:
		go.pressed.emit()
	await create_timer(0.8).timeout
