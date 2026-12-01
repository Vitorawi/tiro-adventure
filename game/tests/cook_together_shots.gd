extends SceneTree
## Capturas do "Cozinhar junto" (Picar, Mexer, Servir, Prato pronto) com medidas que imprimem FALHOU. NÃO é teste.
## Rodar SEM --headless, por resolução:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/cook_together_shots.gd -- --out=e04_cook_together
## PNGs em build/screenshots/<out>/cook_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var main: Control
var together: Script
var folder := "res://../build/screenshots/e04_cook_together/"
var failures := 0
var _last := Vector2.ZERO


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(240).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FALHOU: ", message)


func game() -> Control:
	return together.call("current") as Control


func at(point: Vector2) -> Vector2:
	return (game().call("to_screen", point) as Vector2) + game().global_position


func press(point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at(point)
	click.global_position = click.position
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(click, true)


func release(point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = false
	click.position = at(point)
	click.global_position = click.position
	root.push_input(click, true)


func move(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at(point)
	motion.global_position = motion.position
	motion.relative = motion.position - _last
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_last = motion.position
	root.push_input(motion, true)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	for hidden_name: String in ["Notice", "Toast", "MomentNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra:
			extra.hide()


func shot(shot_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "cook_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	_measure(shot_name)


func _measure(label: String) -> void:
	var current := game()
	if current == null:
		return
	var screen := root.get_visible_rect().size
	for node_name: String in ["SkipButton"]:
		var node := current.find_child(node_name, true, false) as Control
		if node == null:
			continue
		var rect := Rect2(node.global_position, node.size)
		_check(rect.size.x >= 43.5 and rect.size.y >= 43.5, "[%s] %s menor que 44 px (%s)" % [label, node_name, rect.size])
		_check(Rect2(Vector2.ZERO, screen).encloses(rect), "[%s] %s fora da tela" % [label, node_name])
	var hotspots: Array[Rect2] = [Rect2(24, 348, 150, 112)]
	if str(current.get("phase")).trim_prefix("pause_") == "picar":
		hotspots = [current.get("_board") as Rect2]
	for spot in hotspots:
		var corner: Vector2 = current.call("to_screen", spot.end)
		_check(corner.x <= screen.x + 0.5 and corner.y <= screen.y + 0.5, "[%s] área de jogo passa da tela" % label)
	for label_node in current.find_children("*", "Label", true, false):
		var text := label_node as Label
		if text.text == "" or not text.is_visible_in_tree():
			continue
		var rect := Rect2(text.global_position, text.size)
		_check(rect.position.x >= -0.5 and rect.end.x <= screen.x + 0.5, "[%s] texto fora da tela: %s" % [label, text.text])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	together = load("res://scripts/ui/cook_together.gd")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", 3)
	state.call("_mark_all_seen")
	state.call("dev_set_phase", "puppy")  # Filhotinho: cabeça ilustrada e suave
	state.set("coins", 5000)
	state.get("inventory").call("from_dict", {})
	for item: String in ["carrot", "potato", "pumpkin", "egg"]:
		state.get("inventory").call("add", item, 6)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	_hide_modals()
	var chosen := {"carrot": 1, "potato": 1}
	var spec := {"name": "Papinha de cenoura e batata", "output": "puppy_mash", "items": ["carrot", "potato"],
		"check": func() -> String: return state.call("cook_invented_error", chosen, "papinha"),
		"cook": func(stars: int, together_flag: bool) -> String: return state.call("cook_invented", chosen, "papinha", stars, together_flag)}
	together.call("open", main, spec)
	for i in 4:
		await process_frame
	var playing := game()
	await shot("1_picar_inicio")
	for n in 2:
		var x: float = float(playing.call("guide_x"))
		var y: float = float(playing.call("strip_center_y"))
		press(Vector2(x, y - 20.0))
		move(Vector2(x, y))
		move(Vector2(x, y + 60.0))
		release(Vector2(x, y + 60.0))
	await shot("2_picar_cortes")
	# terceiro corte: fecha a cenoura; os cubinhos chegam à tigela e a batata (faixa de reserva) entra
	var x3: float = float(playing.call("guide_x"))
	var y3: float = float(playing.call("strip_center_y"))
	press(Vector2(x3, y3 - 20.0))
	move(Vector2(x3, y3))
	move(Vector2(x3, y3 + 60.0))
	release(Vector2(x3, y3 + 60.0))
	playing.call("tick", 0.5)
	await shot("2b_picar_cubos")
	var guard := 0
	while str(playing.get("phase")) == "picar" and guard < 20:
		var x: float = float(playing.call("guide_x"))
		var y: float = float(playing.call("strip_center_y"))
		press(Vector2(x, y - 20.0))
		move(Vector2(x, y))
		move(Vector2(x, y + 60.0))
		release(Vector2(x, y + 60.0))
		guard += 1
	playing.call("tick", 0.6)
	await shot("3_mexer_inicio")
	var center: Vector2 = playing.call("stir_center")
	var radius: float = playing.call("stir_radius")
	var angle := -PI / 2.0
	press(center + Vector2(cos(angle), sin(angle)) * radius)
	for i in 36:
		angle += 0.3
		move(center + Vector2(cos(angle), sin(angle)) * radius)
		playing.call("tick", 0.1)
	await shot("4_mexer_no_ponto")
	var spin := 0
	while str(playing.get("phase")) == "mexer" and spin < 300:
		spin += 1
		angle += 0.3
		move(center + Vector2(cos(angle), sin(angle)) * radius)
		playing.call("tick", 0.1)
	_check(spin < 300, "o Mexer terminou (anel %s, zona %s)" % [playing.get("ring"), playing.get("stir_zone_now")])
	release(center)
	playing.call("tick", 0.6)
	await shot("5_servir_inicio")
	playing.set("servir_target", 0.72)
	var spot := Vector2(180, 420)
	press(spot)
	for n in 20:
		playing.call("tick", 0.05)  # ~0,32 de nível: despejando, a linha ainda não acendeu
	await shot("6_servir_despejando")
	var guard2 := 0
	while not bool(playing.get("_in_band")) and guard2 < 100:
		playing.call("tick", 0.02)
		guard2 += 1
	playing.call("tick", 0.15)
	await shot("7_servir_na_linha")
	while float(playing.get("servir_level")) < 0.72 and guard2 < 300:
		playing.call("tick", 0.02)
		guard2 += 1
	release(spot)
	playing.call("tick", 0.9)
	await shot("7b_servir_enfeite")
	playing.call("tick", 0.6)
	for i in 6:
		await process_frame
	await shot("8_prato_pronto")
	print("COOK TOGETHER SHOTS: ", "OK" if failures == 0 else "%d falha(s)" % failures)
	quit(0 if failures == 0 else 1)
