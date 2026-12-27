extends SceneTree
## Capturas e filme do Caderno do Tiro (`NotebookScreen`). NÃO é teste da suíte, mas FALHA (código 1) se a tela sair torta.
## Rodar SEM --headless, na resolução desejada:
##   godot --path game --resolution 360x780 --fixed-fps 60 -s res://tests/caderno_shots.gd -- --out=caderno [--only=mundo,tiro]
## Partes: comeco, mundo, folhas, novidade, tiro, ajuda. Com --movie depois do --, grava os quadros de uma
## visita inteira em <out>/filme/ (monte com tools/quadros_video.py). Não grava o save pessoal.

var state: Node
var main: Control
var folder := "res://../build/screenshots/caderno/"
var only: Array[String] = []
var movie := false
var recording := false
var frames := 0
var finger: Panel
var failures := 0
var current := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only.assign(arg.trim_prefix("--only=").split(","))
		elif arg == "--movie":
			movie = true
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("CADERNO SHOTS: tempo excedido em " + current)
		quit(1))


func _fail(message: String) -> void:
	failures += 1
	push_error("CADERNO SHOTS [%s]: %s" % [current, message])


func screen() -> Control:
	return main.find_child("NotebookScreen", true, false) as Control


func part(node_name: String) -> Control:
	return screen().find_child(node_name, true, false) as Control


## Fora do filme, os quadros do meio não são desenhados (só valem com `--fixed-fps`): fica bem mais rápido.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = movie
	await create_timer(seconds).timeout


func shot(shot_name: String, before: float = 0.3) -> void:
	current = shot_name
	await wait(before)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	_audit()


## Nada de botão fora da tela nem de texto cortado.
func _audit() -> void:
	if screen() == null:
		return
	var view := Rect2(Vector2.ZERO, screen().size)
	for node: Node in screen().find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text == "" or label.modulate.a < 0.1:
			continue
		var font := label.get_theme_font("font")
		var px := label.get_theme_font_size("font_size")
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF and font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x + 1.5:
			_fail("texto maior que o lugar: %s (%s)" % [label.text, label.get_parent().name])
		var box := label.get_global_transform() * Rect2(Vector2.ZERO, label.size)
		if (box.position.x < -1.0 or box.end.x > view.end.x + 1.0) and box.intersects(view) and not _clipped(label):
			_fail("texto saindo da tela: %s" % label.text)
		if bool(label.get_meta("lines_over", false)):
			_fail("texto com linha demais: %s" % label.text.replace("\n", " "))
	_audit_seats(view)


## A tela cobre o celular inteiro (sem tira vazia do lado) e o que está numa faixa da folha não passa da beirada dela.
func _audit_seats(view: Rect2) -> void:
	var canvas := screen().get("_canvas") as Control
	var covered := canvas.get_global_transform() * Rect2(Vector2.ZERO, canvas.size)
	if not covered.grow(1.0).encloses(screen().get_global_transform() * view):
		_fail("a tela não cobre o celular: %s" % covered)
	for paper: Node in screen().find_children("RowPaper", "", true, false):
		var row := paper.get_parent() as Control
		for thing: Node in row.find_children("*", "Control", true, false):
			var item := thing as Control
			if item is Button or not item.is_visible_in_tree():
				continue
			var wide := item.size.x
			var left := 0.0
			if item is Label:  # vale a letra, não a caixa dela
				var font := item.get_theme_font("font")
				wide = font.get_multiline_string_size((item as Label).text, HORIZONTAL_ALIGNMENT_LEFT, -1, item.get_theme_font_size("font_size")).x
				left = (item.size.x - wide) * [0.0, 0.5, 1.0, 0.0][(item as Label).horizontal_alignment]
			var x := (item.global_position.x - row.global_position.x) / canvas.scale.x + left
			if x < -0.5 or x + wide > row.size.x + 0.5:
				_fail("passou da faixa: %s em %s (%.0f a %.0f de %.0f)" % [item.name, row.name, x, x + wide, row.size.x])


## Dentro de uma fileira ou caixa que rola, passar da beirada é o normal.
func _clipped(node: Node) -> bool:
	var up := node.get_parent()
	while up is Control and up != screen():
		if (up as Control).clip_contents:
			return true
		up = up.get_parent()
	return false


func tap(node: Control) -> void:
	if node == null:
		_fail("não achei onde tocar")
		return
	await touch(node.get_global_transform() * (node.size / 2.0))


func touch(at: Vector2) -> void:
	if finger != null:
		finger.position = at - finger.size / 2.0
		finger.show()
		await wait(0.12)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await wait(0.08 if movie else 0.03)
	if finger != null:
		finger.hide()


func swipe(from: Vector2, to: Vector2, seconds: float = 0.35) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	press.global_position = from
	root.push_input(press, true)
	var steps := 12
	for i in steps:
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = from.lerp(to, (i + 1.0) / steps)
		move.global_position = move.position
		move.relative = (to - from) / steps
		root.push_input(move, true)
		if finger != null:
			finger.position = move.position - finger.size / 2.0
			finger.show()
		await wait(seconds / steps)
	press = press.duplicate()
	press.pressed = false
	press.position = to
	press.global_position = to
	root.push_input(press, true)
	if finger != null:
		finger.hide()


func open(where: String = "") -> void:
	load("res://scripts/ui/notebook/notebook_screen.gd").call("open", where)
	await wait(3.4)


func shut() -> void:
	load("res://scripts/ui/notebook/notebook_screen.gd").call("close_current", true)
	await process_frame


func wants(which: String) -> bool:
	return only.is_empty() or which in only


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "caderno_shots_descartavel.json")
	state = root.get_node("GameState")
	Motion.reduced = false
	state.call("reset")
	state.get("progress").seen["intro"] = true
	if wants("comeco") and not movie:
		state.call("_mark_all_seen")
		main = load("res://scenes/main/main.tscn").instantiate()
		root.add_child(main)
		await wait(1.0)
		_hide_modals()
		await open()
		await shot("a_comeco")
		shut()
		main.queue_free()
		await process_frame
		state.call("reset")
	state.call("dev_start_praca")
	state.call("_mark_all_seen")
	state.call("_seed_notebook")
	state.get("notebook").opened = 3
	state.call("see_in_notebook", load("res://scripts/ui/notebook/notebook_model.gd").call("fresh"), true)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	_hide_modals()
	if movie:
		await _movie()
	else:
		await _parts()
	print("CADERNO SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _parts() -> void:
	if wants("abrir"):
		load("res://scripts/ui/notebook/notebook_screen.gd").call("open", "")
		for t: float in [0.45, 0.3, 0.3, 0.3, 0.3]:
			await shot("aa_abrir_%d" % Time.get_ticks_msec(), t)
		shut()
	if wants("mundo"):
		await open("place:horta")
		await shot("b_horta")
		await tap(part("Card_carrot"))
		await shot("c_cenoura", 2.0)
		await tap(part("Card_wheat"))
		await shot("d_trigo_a_lapis", 2.0)
		for id: String in ["criacoes", "lagoa", "bancada", "natureza", "passeios", "vila", "feira", "tesouros", "presentes", "amigos"]:
			var disc := part("Disc_" + id)
			disc.emit_signal("pressed") if disc is Button else screen().call("_open_place", id)
			await shot("e_" + id, 1.8)
		shut()
	if wants("folhas"):  # uma de cada feitio: bicho, coisa larga, coisa alta, gente, amigo, com e sem preço
		state.get("inventory").call("add", "milk", 12)
		await open("place:criacoes")
		await shot("f_criacoes")
		for id: String in ["&chicken_white", "&cow_spotted", "milk", "fish_traira", "carrot", "carrot_seed", "lantern", "plank", "stone",
				"map_piece_2", "week_bed_cloth", "@bloblo", "@artisan", "@guide", "courage_medal", "!pipoca", "chew_ring", "iron_band"]:
			screen().call("go", "item:" + id)
			await shot("f_" + id.trim_prefix("&").trim_prefix("@").trim_prefix("!"), 2.4)
		shut()
	if wants("tiro"):
		await open("tiro")
		await shot("t_truques")
		screen().call("go", "tiro:truques:spin")
		await shot("t_truque_da_nina", 2.4)
		screen().call("_open_group", "roupas")
		await shot("t_roupas", 2.0)
		screen().call("_open_group", "diario")
		await shot("t_diario", 2.0)
		screen().call("_open_group", "medalhas")
		await shot("t_medalhas", 2.0)
		screen().call("go", "tiro:medalhas:lunches")
		await shot("t_medalha", 2.0)
		shut()
	if wants("lagoa"):
		state.call("give_rod", "bamboo_rod")
		state.get("fishing").records["fish_lambari"] = {"best_cm": 12.5, "best_class": "large", "count": 3, "gigantes": 1, "perfects": 2, "first_at": 1.0}
		state.get("inventory").call("add", "fish_lambari", 3)
		await open("place:lagoa")
		await shot("l_lagoa", 5.0)
		screen().call("go", "item:fish_lambari")
		await shot("l_lambari", 3.0)
		await tap(part("FishRecord"))
		await shot("l_almanaque", 1.5)
		load("res://scripts/ui/fish_almanac.gd").call("close")
		await wait(0.3)
		if screen() == null: print("FALHA: o caderno fechou com o almanaque")
		shut()
	if wants("ajuda"):
		await open("help")
		for i in 6:
			screen().call("_open_help", i)
			await shot("u_ajuda_%d" % i, 2.4)
		shut()
	if wants("tudo"):  # jogo adiantado: roupas de missões antigas e nada trancado
		state.call("dev_unlock_everything")
		state.call("dev_grant_cosmetics")
		await open("tiro")
		screen().call("_open_group", "roupas")
		await shot("z_roupas", 5.0)
		for id: String in ["farm_ribbon", "merchant_apron", "red_scarf"]:
			screen().call("go", "tiro:roupas:" + id)
			await shot("z_" + id, 3.0)
		shut()
	if wants("novidade"):
		_discover()
		load("res://scripts/ui/notebook/notebook_screen.gd").call("open", "")
		await shot("w_nova_1", 2.2)
		for i in 5:
			await shot("w_nova_%d" % (i + 2), 0.4)
		screen().call("_open_place", "tesouros")
		await shot("w_premio", 2.0)
		await tap(part("ClaimFind_farm_set"))
		await shot("w_premio_pego", 0.5)
		await wait(5.5)
		await tap(part("Notes").get_child(0) as Control)
		await shot("w_bilhete", 1.6)
		shut()


## Coisas que ele acabou de achar, para ver a novidade chegar.
func _discover() -> void:
	state.get("inventory").call("add", "wheat", 2)
	state.get("inventory").call("add", "stone", 3)
	for id: String in ["old_horseshoe", "hen_feather", "grandma_button", "old_coin"]:
		state.get("inventory").call("add", id, 1)
		state.get("progress").stats["find_item:" + id] = 1


# --- O filme ---------------------------------------------------------------------------------------------------------

## Uma visita inteira, com o dedo à vista: `--resolution 720x1560 --fixed-fps 30 ... -- --movie --out=filme_caderno`.
func _movie() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var look := StyleBoxFlat.new()
	look.bg_color = Color(1.0, 1.0, 1.0, 0.55)
	look.border_color = Color(0.25, 0.12, 0.05, 0.55)
	look.set_border_width_all(2)
	look.set_corner_radius_all(20)
	finger = Panel.new()
	finger.size = Vector2(40.0, 40.0)
	finger.add_theme_stylebox_override("panel", look)
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finger.hide()
	layer.add_child(finger)
	main.call("show_screen", &"pet")
	_discover()
	await wait(2.0)
	_hide_modals()
	for i in 200:  # os avisos do começo passam antes de gravar
		main.get("_notice").call("finish_current")
		await process_frame
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.frame_post_draw.connect(func() -> void:
		if recording:
			root.get_texture().get_image().save_jpg(path + "q_%05d.jpg" % frames, 0.92)
			frames += 1)
	recording = true
	await _visit()
	recording = false
	print("filme: %d quadros" % frames)


func _visit() -> void:
	await wait(1.0)
	await tap(main.find_child("ManualButton", true, false) as Control)
	await wait(7.0)  # abre, e o que ele achou ganha cor
	await tap(part("Card_carrot"))
	await wait(2.4)
	await tap(part("Card_wheat"))  # novidade: o pincel passa
	await wait(4.2)
	await tap(part("Card_pumpkin"))  # ainda a lápis
	await wait(2.6)
	await tap(part("Disc_criacoes"))
	await wait(2.6)
	await tap(part("Disc_lagoa"))
	await wait(2.6)
	screen().call("_open_place", "tesouros")
	await wait(2.4)
	await tap(part("Card_old_horseshoe"))
	await wait(4.2)
	await tap(part("Disc_tesouros"))
	await wait(2.2)
	if part("ClaimFind_farm_set") != null:
		await tap(part("ClaimFind_farm_set"))
		await wait(5.0)
	await tap(part("Tab_tiro"))
	await wait(3.0)
	await tap(part("Disc_roupas"))
	await wait(2.8)
	await tap(part("Tab_ajuda"))
	await wait(4.0)
	await tap(part("Help_pescar"))
	await wait(5.0)
	await tap(part("Tab_sair"))
	await wait(1.5)
