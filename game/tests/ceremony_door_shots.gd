extends SceneTree
## Capturas e medidas da cerimônia de crescimento (fotos do caminho e da caixa do fim). NÃO é teste da suíte.
##   godot --path game --resolution 360x780 --fixed-fps 60 -s res://tests/ceremony_door_shots.gd -- [--out=ceremony_door] [--phase=puppy]
## PNGs em build/screenshots/<out>/<largura>x<altura>/. FALHA se: a sala não cobre a tela; as patas ou a cabeça do Tiro
## saem da tela ou somem atrás da faixa; a caixa sai da área livre; texto < 12 px ou cortado; botão < 44; a animação
## dura menos de 6 s ou mais de 13 s; ou o toque não pula para a caixa.

var failures := 0
var out := "ceremony_door"
var phase := "puppy"
var folder := ""
var state: Node
var main: Node


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--phase="): phase = arg.trim_prefix("--phase=")
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("CEREMONY DOOR: " + message)


func shot(file: String) -> void:
	# Só desenha o que vai para a foto (exige --fixed-fps; tirar daqui se o jogo ganhar partículas de GPU).
	RenderingServer.render_loop_enabled = true
	for i in 3: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + file + ".png")
	RenderingServer.render_loop_enabled = false


func grow() -> CanvasLayer:
	var phases: Array = root.get_node("Database").get("growth").phases
	for i in range(1, phases.size()):
		if str(phases[i].id) == phase: state.call("dev_set_phase", str(phases[i - 1].id))
	state.call("dev_complete_growth_reqs")
	state.call("grow")
	main.set("_modal_queue", [] as Array[Callable])
	var ceremony: CanvasLayer = main.get("_growth_ceremony")
	ceremony.call("open", phase)
	return ceremony


func audit_scene(ceremony: CanvasLayer, where: String) -> void:
	var screen := root.get_visible_rect()
	var room := ceremony.find_child("CeremonyRoom", true, false) as Node2D
	var dog := ceremony.find_child("CeremonyDog", true, false) as Node2D
	var art: Sprite2D = dog.get("art")
	var area := Rect2(art.global_position, art.texture.get_size() * art.global_scale)
	if not bool(dog.get("drawn")):  # o desenho parado das outras fases tem margem transparente: vale a altura dele
		var tall: float = float(dog.get("height")) * room.scale.x
		area = Rect2(dog.global_position - Vector2(tall * 0.5, tall + float(dog.get("lift")) * room.scale.x), Vector2(tall, tall))
	check(Rect2(room.global_position, Vector2(1088, 2352) * room.global_scale).grow(1.0).encloses(screen), where + ": sobra fundo sem sala")
	check(screen.encloses(area), where + ": o Tiro sai da tela " + str(area))
	check(area.position.y > 150.0, where + ": a faixa cobre o Tiro")


func audit_box(ceremony: CanvasLayer) -> void:
	var box := ceremony.find_child("CeremonyBox", true, false) as Control
	var rect := box.get_global_rect()
	var free: Vector2 = load("res://scripts/ui/frame_card.gd").call("area")
	check(rect.position.x >= 7.0 and rect.end.x <= root.get_visible_rect().size.x - 7.0, "caixa encosta na borda " + str(rect))
	check(rect.position.y >= free.x - 1.0 and rect.end.y <= free.y + 1.0, "caixa fora da área livre %s %s" % [rect, free])
	check(rect.encloses((ceremony.find_child("CeremonyView", true, false) as Control).get_global_rect()), "foto fora da caixa")
	for label: Label in box.find_children("*", "Label", true, false):
		if label.text == "": continue
		var px := label.get_theme_font_size("font_size")
		check(px >= 12, "%s com %d px" % [label.name, px])
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= label.size.x + 1.0, "texto cortado: " + label.text)
		check(rect.grow(-16.0).encloses(label.get_global_rect()), "texto perto da borda: " + label.text)
	for id: String in ["CloseCeremony", "CloseButton"]:
		var button := ceremony.find_child(id, true, false) as Control
		check(button.size.x >= 44.0 and button.size.y >= 44.0, id + " pequeno")
	for bit in 2:
		var mark := "old" if bit == 0 else "new"
		check(float(ceremony.get("_mark_lines").get(mark, 0.0)) == 1.0, "marca " + mark)


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for i in 30: await process_frame
	var screen := root.get_visible_rect().size
	folder = ProjectSettings.globalize_path("res://../build/screenshots/%s/%dx%d/" % [out, screen.x, screen.y])
	DirAccess.make_dir_recursive_absolute(folder)
	var ceremony := grow()
	var seen := ""
	var count := 0
	while ceremony.get("stage_name") != "card" and count < 60 * 15:
		await process_frame
		count += 1
		var now: String = ceremony.get("stage_name")
		if count % 15 == 0 and count > 30 and now != "card": audit_scene(ceremony, "%s %.1f s" % [now, count / 60.0])
		if now != seen:
			seen = now
			if now in ["mark_old", "mark_new", "hold"]: await shot("%d_%s" % [count, now])
	check(count > 360 and count < 780, "duração %.1f s" % (count / 60.0))
	print("duração da animação: %.1f s" % (count / 60.0))
	for i in 130: await process_frame
	audit_box(ceremony)
	await shot("z_caixa")
	(ceremony.find_child("CloseCeremony", true, false) as Button).pressed.emit()
	check(not ceremony.visible, "fecha")
	# O toque pula para a caixa de qualquer passo.
	for wait: int in [20, 100, 330]:
		state.get("growth").ceremonies.erase(phase)
		ceremony = grow()
		for i in wait: await process_frame
		check(ceremony.get("stage_name") != "card", "ainda na animação")
		var touch := InputEventMouseButton.new()
		touch.button_index = MOUSE_BUTTON_LEFT
		touch.pressed = true
		touch.position = Vector2(180, 400)
		root.push_input(touch, true)
		for i in 90: await process_frame
		check(ceremony.get("stage_name") == "card", "toque não pulou (%d)" % wait)
		audit_box(ceremony)
		ceremony.call("_close")
	RenderingServer.render_loop_enabled = true
	print("CEREMONY DOOR: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
