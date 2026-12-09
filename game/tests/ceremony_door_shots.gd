extends SceneTree
## Capturas e MEDIDAS da cerimônia "Marca na porta" (GrowthCeremony). NÃO é teste da suíte, mas imprime FAIL e sai com 1 se a
## geometria falhar. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/ceremony_door_shots.gd -- --out=ceremony_door
## Grava build/screenshots/<out>/<largura>x<altura>/f_<n>_<cena>.png (um quadro a cada ~0,1 s da animação), os quadros-chave
## k_<cena>.png e o cartão final card.png. Também confere: pular tocando, texto >= 12 px (placa >= 14), nada fora da tela,
## imagens sem distorção, nenhum botão na animação e um só botão verde no cartão.

var folder := "res://../build/screenshots/ceremony_door/"
var state: Node
var main: Control
var failures := 0
var tag := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(240).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: [%s] %s" % [tag, message])


func _frames(n: int = 4) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	image.save_png(path)


func _measure_scene(ceremony: CanvasLayer) -> void:
	var screen := root.get_visible_rect().size
	var scene := ceremony.find_child("CeremonyScene", true, false) as Control
	if scene == null:
		return
	for node_name: String in ["CeremonyPlate", "CeremonyTag_old", "CeremonyTag_new", "CeremonyHint"]:
		var node := scene.find_child(node_name, true, false) as Control
		if node == null or node.scale.x < 0.99:
			continue
		var rect := node.get_global_rect()
		if node_name == "CeremonyHint":
			_check(rect.position.x >= -0.5 and rect.end.x <= screen.x + 0.5, "%s sai dos lados (%s)" % [node_name, rect])
		else:
			_check(rect.position.x >= -0.5 and rect.end.x <= screen.x + 0.5 and rect.position.y >= -0.5 and rect.end.y <= screen.y + 0.5, "%s fora da tela (%s)" % [node_name, rect])
	for node: Node in scene.find_children("*", "", true, false):
		var control := node as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if control is Label and (control as Label).text != "":
			var label := control as Label
			var px := label.get_theme_font_size("font_size")
			_check(px >= 12, "texto %s com %d px (< 12)" % [label.name, px])
			if String(label.name) == "CeremonyTitle":
				_check(px >= 14, "título da placa com %d px (< 14)" % px)
			_check(not label.text.contains("✓"), "glifo ✓ em texto")
		_check(not (control is BaseButton), "botão na animação: %s" % control.name)
		if control is TextureRect:
			var picture := control as TextureRect
			if picture.texture != null and picture.stretch_mode == TextureRect.STRETCH_SCALE and picture.size.y > 0.0:
				var want := float(picture.texture.get_width()) / float(picture.texture.get_height())
				var got := picture.size.x / picture.size.y
				_check(absf(got / want - 1.0) <= 0.01, "imagem %s distorcida (%.3f x %.3f)" % [picture.name, got, want])
	var dog := scene.find_child("CeremonyDog", true, false) as Control
	if dog != null and dog.modulate.a > 0.5:
		var dr := dog.get_global_rect()
		var center := dr.position + dog.pivot_offset * 0.0 + Vector2(dr.size.x / 2.0, dr.size.y / 2.0)
		_check(center.x > 0.0 and center.x < screen.x and center.y > 0.0 and center.y < screen.y, "Tiro fora da tela %s" % center)


## Roda a animação capturando quadros; devolve o instante (ms) em que o cartão apareceu.
## Quadros-chave k_<cena>.png: um instante dentro de cada cena (marcas: com a mão e a etiqueta à vista), ou o último quadro dela.
func _record(folder_path: String, save_frames: bool) -> int:
	var started := Time.get_ticks_msec()
	var index := 0
	var ceremony: CanvasLayer = main.get("_growth_ceremony")
	var last_stage := ""
	var stage_started := started
	var keyed: Dictionary = {}
	var last_path := ""
	while main.find_child("CloseCeremony", true, false) == null and Time.get_ticks_msec() - started < 15000:
		await process_frame
		var now := Time.get_ticks_msec()
		var elapsed := now - started
		if elapsed >= index * 100:
			var stage := str(ceremony.get("stage_name"))
			if stage != last_stage:
				if last_stage != "" and not keyed.has(last_stage) and last_path != "":
					DirAccess.copy_absolute(ProjectSettings.globalize_path(last_path), ProjectSettings.globalize_path("%sk_%s.png" % [folder_path, last_stage]))
					keyed[last_stage] = true
				stage_started = now
			if save_frames:
				last_path = "%sf_%03d_%s.png" % [folder_path, index, stage]
				await _shot(last_path)
				var limit := 800 if stage.begins_with("mark") else 500
				if not keyed.has(stage) and now - stage_started >= limit:
					keyed[stage] = true
					await _shot("%sk_%s.png" % [folder_path, stage])
			if index % 4 == 0:
				_measure_scene(ceremony)
			last_stage = stage
			index += 1
	return Time.get_ticks_msec() - started


func _grow(from_phase: String) -> void:  # abre a cerimônia (espera a fila modal liberar)
	state.call("dev_set_phase", from_phase)
	state.call("dev_complete_growth_reqs")
	var grown: Variant = state.call("grow")
	print("  grow(", from_phase, ") -> [", grown, "] fase=", state.get("growth").phase)
	main.call("_check_growth_ceremonies")
	var ceremony: CanvasLayer = main.get("_growth_ceremony")
	for i in 80:
		main.call("_check_growth_ceremonies")
		main.call("_flush_modals")
		if ceremony.visible:
			break
		await create_timer(0.05).timeout


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	var size := root.get_visible_rect().size
	var window := DisplayServer.window_get_size()
	tag = "%dx%d" % [window.x, window.y]
	var base := "%s%s/" % [folder, tag]
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _frames()
	# Filhotinho -> Dentinhos: a animação inteira, sem toque.
	await _grow("puppy")
	await _frames(2)
	var took := await _record(base, true)
	print("  animação até o cartão: %.1f s" % (took / 1000.0))
	_check(took >= 5500 and took <= 9500, "duração fora de 6-8 s (%d ms)" % took)
	await create_timer(0.8).timeout
	await _shot(base + "card.png")
	var ceremony: CanvasLayer = main.get("_growth_ceremony")
	var card := ceremony.find_child("ModalCard", true, false) as Control
	var tab_node := main.find_child("TabBarArt", true, false) as Control
	var tab_top := tab_node.get_global_rect().position.y if tab_node != null else -1.0
	for failure: String in load("res://tests/helpers/window_audit.gd").call("audit", root, card.get("panel"), "card_" + tag, tab_top):
		failures += 1
		print("  FAIL: ", failure)
	_check(ceremony.find_child("BeforeAfter", true, false) != null and ceremony.find_child("HeightMark", true, false) != null, "cartão sem antes/depois e régua")
	var button := main.find_child("CloseCeremony", true, false) as Button
	_check(button != null, "falta o botão Que lindo!")
	if button:
		button.pressed.emit()
	await _frames()
	_check(state.get("growth").ceremonies["teething"].seen, "recibo visto depois de fechar")
	main.set("_modal_queue", [] as Array[Callable])
	main.get("_celebration").hide()
	await create_timer(1.5).timeout
	main.get("_celebration").hide()
	# Pular: tocar adianta para o cartão.
	await _grow("teething")
	await _frames(2)
	await create_timer(1.2).timeout
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = size / 2.0
	print("  antes do toque: visivel=", main.get("_growth_ceremony").visible, " cena=", main.get("_growth_ceremony").get("stage_name"), " skip=", main.get("_growth_ceremony").get("_skip"))
	root.push_input(press, true)
	await _frames(2)
	print("  depois: skip=", main.get("_growth_ceremony").get("_skip"), " cena=", main.get("_growth_ceremony").get("stage_name"))
	var skipped := 0
	while main.find_child("CloseCeremony", true, false) == null and skipped < 40:
		await create_timer(0.05).timeout
		skipped += 1
	_check(main.find_child("CloseCeremony", true, false) != null and skipped < 20, "tocar não pulou para o cartão")
	await create_timer(0.6).timeout
	await _shot(base + "card_skip.png")
	(main.find_child("CloseCeremony", true, false) as Button).pressed.emit()
	await _frames()
	print("CEREMONY DOOR SHOTS (%s): %s" % [tag, "OK" if failures == 0 else "%d FAIL" % failures])
	quit(0 if failures == 0 else 1)
