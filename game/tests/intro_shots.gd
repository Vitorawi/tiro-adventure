extends SceneTree
## Capturas da chegada (caixa fechada, abrindo, carinho, patas na borda, pulo, pouso, caixa saindo). NÃO é teste.
## Rodar SEM --headless: & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/intro_shots.gd
## PNGs em build/screenshots/chegada/. Imprime FAIL se um alvo sair da tela ou a faixa sumir.

const FOLDER := "res://../build/screenshots/chegada/"
var main: Control
var intro: Control
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(100.0).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame


func _pointer(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _move(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _rect(node_name: String) -> Rect2:
	var node := intro.find_child(node_name, true, false) as Control
	return node.get_global_rect() if node != null and node.is_visible_in_tree() else Rect2()


## Foto de agora, sem esperar. `target` = alvo que tem de estar à vista ("" = nenhum).
func _save(shot_name: String, target: String = "") -> void:
	await RenderingServer.frame_post_draw
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	if target != "":
		var area := _rect(target)
		_check(area.has_area() and screen.encloses(area), "%s: alvo %s fora da tela (%s)" % [shot_name, target, str(area)])
	var strip := main.get("_hud").get("next_step") as Control
	_check(strip.is_visible_in_tree(), "%s: a faixa sumiu" % shot_name)
	var path := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%s_%dx%d.png" % [shot_name, image.get_width(), image.get_height()])


## Vai e vem com o dedo na cabeça até `done` valer.
func _rub(done: Callable) -> void:
	var centre := _rect("ArrivalHead").get_center()
	_pointer(centre, true)
	var way := 1.0
	for i in 60:
		if done.call():
			break
		_move(centre + Vector2(44.0 * way, 0.0))
		way = -way
		await process_frame
	_pointer(centre, false)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	root.get_node("Events").week_tutorial_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "chegada_descartavel.json")
	root.get_node("GameState").call("reset")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _wait(0.5)
	intro = main.get("_intro")
	if intro == null:
		print("FAIL: a chegada não abriu")
		quit(1)
		return
	main.find_child("PetScreen", true, false).set("preview_hour", 12)
	root.get_node("GameState").call("_changed")
	await _wait(2.2)  # fala na faixa, "Au!" e a mãozinha
	await _save("a_fechada", "ArrivalBox")
	var at := _rect("ArrivalBox").get_center()
	_pointer(at, true)
	_pointer(at, false)
	await _wait(0.65)
	await _save("b_tampa_voando")
	await _wait(1.6)
	await _save("c_orelhinhas", "ArrivalHead")
	await _rub(func() -> bool: return bool(intro.get("_half")))
	await _wait(0.45)
	await _save("d_metade", "ArrivalHead")
	await _rub(func() -> bool: return int(intro.get("state")) == 3)
	await _wait(0.75)
	await _save("e_patas_na_borda")
	await _wait(0.55)
	await _save("f_pulo")
	await _wait(0.65)
	await _save("g_pouso", "ArrivalTiro")
	await _wait(1.0)
	await _save("h_esse_e_o_tiro", "ArrivalTiro")
	await _wait(1.45)
	await _save("i_caixa_saindo")
	await _wait(1.5)
	_check(main.get("_intro") == null or not is_instance_valid(main.get("_intro")), "a chegada não terminou")
	await _save("j_home")
	print("CHEGADA SHOTS: ", "OK" if failures == 0 else "FAIL (%d)" % failures)
	quit(failures)
