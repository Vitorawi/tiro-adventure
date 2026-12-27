extends SceneTree
## Capturas e medidas da Mochila de prateleiras (`BagPage`). NÃO é teste da suíte, mas FALHA (código 1) se a tela sair torta.
## Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/bag_shots.gd -- --out=mochila [--only=cheia,item]
## Partes: comeco, cheia, item, ampliar, lotado, presentes, mapa. Com `--fixed-fps 30` antes do -s e --movie depois do --, grava
## os quadros de uma visita inteira em <out>/filme/ (monte com tools/quadros_video.py). PNGs em build/screenshots/<out>/bag_<largura>x<altura>_<tela>.png.
## Não grava o save pessoal.

const PARTS: Array[String] = ["comeco", "cheia", "item", "ampliar", "lotado", "presentes", "mapa"]

var state: Node
var db: Node
var main: Control
var folder := "res://../build/screenshots/mochila/"
var only: Array[String] = []
var movie := false
var frames := 0
var recording := false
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
	create_timer(240.0 if movie else 80.0).timeout.connect(func() -> void:
		push_error("BAG SHOTS: tempo excedido em " + current)
		quit(1))


func _fail(message: String) -> void:
	failures += 1
	push_error("BAG SHOTS [%s]: %s" % [current, message])


func page() -> Control:
	var over := main.find_child("BagOverlay", true, false) as Control
	return over if over != null else main.find_child("BagPage", true, false) as Control


## Espera a tela sossegar (no computador lento os quadros demoram).
func rest(extra: float = 0.1) -> void:
	for i in 400:
		await process_frame
		var now := page()
		if now == null or bool(now.call("quiet")):
			break
	await create_timer(extra).timeout


func shot(shot_name: String, wait: float = 0.15) -> void:
	current = shot_name
	await rest(wait)
	for i in 12:  # os avisos do que a preparação mudou não fazem parte da tela
		if str(main.get("_notice").call("showing")) == "":
			break
		main.get("_notice").call("finish_current")
		await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "bag_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	_audit()


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


func fill(counts: Dictionary) -> void:
	for id: String in counts.keys():
		if not db.get("items").has(id):
			counts.erase(id)
	state.get("inventory").call("from_dict", counts)
	state.call("_changed")


func open_bag() -> void:
	_hide_modals()
	main.call("show_screen", &"pet")
	await create_timer(0.1).timeout
	main.call("show_screen", &"bag")
	await process_frame


func wants(part: String) -> bool:
	return only.is_empty() or part in only


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "bag_shots_descartavel.json"))
	state = root.get_node("GameState")
	db = root.get_node("Database")
	Motion.reduced = false
	state.call("reset")
	state.set("unlimited_storage", false)
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	if wants("comeco") and not movie:
		fill({"carrot": 6, "potato": 2, "egg": 3, "wood": 4, "stick": 2, "dog_food": 5})
		for id: String in ["egg", "wood"]:
			state.get("progress").seen.erase("ui:bag:" + id)
		await open_bag()
		await shot("a_comeco")
	_rich()
	if movie:
		current = "filme"
		await _movie()
		print("BAG SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
		quit(0 if failures == 0 else 1)
		return
	if wants("cheia"):
		await _cheia()
	if wants("item"):
		await _item()
	if wants("ampliar"):
		await _ampliar()
	if wants("lotado"):
		await _lotado()
	if wants("presentes"):
		await _presentes()
	if wants("mapa"):
		await _mapa()
	print("BAG SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Tudo liberado, com silo e geladeira ainda por ampliar.
func _rich() -> void:
	state.call("dev_unlock_everything")
	state.set("unlimited_storage", false)
	state.set("coins", 4505)
	for upgrade: String in ["silo_3", "silo_4", "silo_5", "fridge_4", "fridge_5", "warehouse_4", "warehouse_5"]:
		state.get("progress").owned.erase(upgrade)
	state.get("economy").storage_floor.clear()
	var counts := {
		"carrot_snack": 8, "carrot": 14, "pumpkin": 3, "potato": 9, "wheat": 5, "corn": 4, "strawberry": 6, "egg": 5, "milk": 3,
		"cheese": 2, "pumpkin_mash": 4, "vegetable_soup": 2, "apple_biscuit": 5, "strawberry_juice": 2, "apple": 4,
		"treat_box": 3, "bed_gift": 1, "stick": 9, "ribbon": 4, "wood": 12, "stone": 9, "copper": 6, "plank": 7, "brick": 4,
		"fiber": 8, "dog_food": 12, "bolt": 6, "old_coin": 1, "lost_ball": 2, "pinecone": 3, "iron_band": 2, "bait_worm": 7,
		"carrot_seed": 1, "fish_carp": 2}
	var dish: String = "dish_papinha_pumpkin+potato_2"
	if db.call("ensure_dish", dish):
		counts[dish] = 3
	fill(counts)


func _cheia() -> void:
	for id: String in ["carrot", "milk"]:
		state.get("progress").seen.erase("ui:bag:" + id)
	await open_bag()
	await rest(0.5)
	page().call("show_depot", "fridge")
	await shot("b_geladeira")
	await swipe(-1)
	await rest(0.5)
	await shot("c_geladeira_2")
	for pair: Array in [["silo", "d_silo"], ["warehouse", "e_armazem"], ["chest", "f_bau"], ["special", "g_especiais"]]:
		page().call("show_depot", pair[0])
		await rest(0.3)
		await shot(pair[1])


func _item() -> void:
	await open_bag()
	page().call("show_depot", "silo")
	await rest()
	await tap_item("carrot")
	await rest(1.2)
	await shot("h_cenoura")
	page().call("_turn", 1)
	await rest(0.8)
	await shot("i_vizinho")
	page().call("_shut")
	await rest(0.4)
	await shot("j_de_volta")
	page().call("show_depot", "fridge")
	await rest()
	await tap_item("carrot_snack")
	await shot("k_comida", 0.7)
	(page().find_child("GiveFood_carrot_snack", true, false) as Button).pressed.emit()
	await create_timer(0.3).timeout
	(page().find_child("BagGo", true, false) as Button).pressed.emit()
	await create_timer(1.4).timeout
	await rest(0.4)
	await shot("l_depois_de_dar")
	page().call("show_depot", "special")
	await rest()
	var cells: Array = page().get("_shelves")[int(page().get("_page"))].get("cells")
	if not cells.is_empty():
		await tap_item(str(cells[0].get("id")))
		await shot("m_especial", 0.5)
		page().call("_shut")
		await rest()
	for pair: Array in [["carrot_seed", "w_semente"], ["fish_carp", "x_peixe"]]:  # os que já estouraram no iPhone
		page().call("show_item", pair[0])
		await shot(pair[1], 0.8)
		page().call("_shut")
		await rest()


func _ampliar() -> void:
	await open_bag()
	page().call("show_depot", "silo")
	await rest()
	(page().find_child("ExpandStorage", true, false) as Button).pressed.emit()
	await rest(0.7)
	await shot("n_ampliar")
	(root.find_child("BuildUpgrade", true, false) as Button).pressed.emit()
	await create_timer(0.6).timeout
	await rest(0.8)
	await shot("o_ampliado")


func _lotado() -> void:
	var space := int(state.call("storage_space", "fridge"))
	state.get("inventory").call("add", "egg", maxi(0, space - 3))
	state.call("_changed")
	await open_bag()
	page().call("show_depot", "fridge")
	await shot("p_quase_cheia")
	state.get("inventory").call("add", "egg", 3)
	state.call("_grant_automatic", "customer:lais:3", {"coins": 0, "items": {"carrot_snack": 3}})
	state.call("_changed")
	await rest(0.4)
	await open_bag()
	await shot("q_lotada", 0.5)
	state.get("economy").pending.clear()
	state.get("inventory").call("remove", "egg", space)
	state.call("_changed")


func _presentes() -> void:
	state.call("_grant_automatic", "customer:lais:1", {"coins": 0, "items": {"carrot": 2000}})
	state.get("economy").pending.clear()
	state.get("economy").pending["teste"] = {"label": "Teste", "items": {"apple": 2, "wood": 3, "stick": 2, "corn": 1}}
	state.call("_changed")
	await open_bag()
	await shot("r_chegaram", 0.5)
	(page().find_child("StoreGifts", true, false) as Button).pressed.emit()
	await create_timer(1.2).timeout
	await rest(0.6)
	await shot("s_guardadas")


func _mapa() -> void:
	main.call("show_screen", &"pet")
	await create_timer(0.2).timeout
	var builder: GDScript = load("res://scripts/ui/sheet_builder.gd")
	root.get_node("Events").emit_signal("sheet_requested", "Silo", builder.call("inventory_view", "silo"))
	await shot("t_silo_no_mapa", 0.5)
	await tap_item("corn")
	await shot("u_item_no_mapa", 0.5)
	root.get_node("Events").emit_signal("sheet_requested", "Queijo", builder.call("item_detail", "golden_stew"))
	await shot("v_coisa_que_nao_tem", 0.6)
	(page().find_child("BagBalloon", true, false).find_child("CloseButton", true, false) as Button).pressed.emit()
	await create_timer(0.5).timeout
	if main.find_child("BagOverlay", true, false) != null:
		_fail("o X não fechou a tela por cima do mapa")


# --- Gestos (toque de verdade, pela janela) -----------------------------------------------------------------------

func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _drag_to(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func tap_item(id: String) -> void:
	var cell := page().find_child("Item_" + id, true, false) as Control
	if cell == null:
		_fail("não achei " + id)
		return
	var at := cell.get_global_rect().position + Vector2(cell.size.x / 2.0, 50.0)
	_mouse(at, true)
	await create_timer(0.06).timeout
	_mouse(at, false)
	await process_frame


func swipe(direction: int) -> void:
	var y := 420.0
	var from := root.get_visible_rect().size.x / 2.0 - direction * 110.0
	_mouse(Vector2(from, y), true)
	for i in 9:
		await process_frame
		_drag_to(Vector2(from + direction * 26.0 * (i + 1), y))
	_mouse(Vector2(from + direction * 234.0, y), false)
	await process_frame


# --- O filme ---------------------------------------------------------------------------------------------------------

## Uma visita inteira, com o dedo à vista. Rode com `--fixed-fps 30`: cada quadro vale 1/30 s, por mais lento que grave.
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
	finger.pivot_offset = finger.size / 2.0
	finger.add_theme_stylebox_override("panel", look)
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finger.modulate.a = 0.0
	layer.add_child(finger)
	fill({"carrot_snack": 8, "carrot": 14, "pumpkin": 9, "potato": 9, "wheat": 8, "corn": 5, "strawberry": 6, "egg": 5, "milk": 3,
		"cheese": 2, "pumpkin_mash": 4, "vegetable_soup": 2, "apple_biscuit": 5, "strawberry_juice": 2, "stick": 9, "ribbon": 4, "wood": 12,
		"stone": 9, "copper": 6, "plank": 7, "brick": 4, "fiber": 8, "dog_food": 12, "bolt": 6, "old_coin": 1, "lost_ball": 2})
	for id: String in state.get("inventory").counts:
		state.get("progress").seen["ui:bag:" + id] = true
	_hide_modals()
	main.call("show_screen", &"pet")
	for i in 400:
		main.get("_notice").call("finish_current")
		await process_frame
	recording = true
	_film()
	await _pause(0.4)
	await _finger_tap(main.find_child("BagTab", true, false))
	await _pause(1.3)
	await _finger_swipe(-1)
	await _pause(1.1)
	await _finger_tap(page().find_child("Item_carrot", true, false).get("picture"))
	await _pause(1.3)
	await _finger_tap(page().find_child("SellItem", true, false))
	await _pause(0.7)
	await _finger_tap(page().find_child("BagNext", true, false))
	await _pause(1.5)
	await _finger_tap(page().find_child("BagBalloon", true, false).find_child("CloseButton", true, false))
	await _pause(0.9)
	await _finger_tap(page().find_child("BagDepot_fridge", true, false))
	await _pause(0.9)
	await _finger_tap(page().find_child("Item_carrot_snack", true, false).get("picture"))
	await _pause(1.1)
	await _finger_tap(page().find_child("GiveFood_carrot_snack", true, false))
	await _pause(0.8)
	await _finger_tap(page().find_child("BagGo", true, false))
	await _pause(2.4)
	await _finger_tap(page().find_child("BagDepot_silo", true, false))
	await _pause(1.0)
	await _finger_tap(page().find_child("ExpandStorage", true, false))
	await _pause(1.4)
	await _finger_tap(root.find_child("BuildUpgrade", true, false))
	await _pause(3.2)
	state.get("economy").pending["filme"] = {"label": "Filme", "items": {"apple": 2, "wood": 3, "stick": 2, "potato": 1}}
	state.call("_changed")
	await _pause(1.2)
	await _finger_tap(page().find_child("StoreGifts", true, false))
	await _pause(3.0)
	recording = false
	await process_frame


func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func _finger_at(at: Vector2, seconds: float) -> void:
	var from := finger.position
	var to := at - finger.size / 2.0
	if finger.modulate.a <= 0.0:
		from = to + Vector2(30.0, 60.0)
	var steps := maxi(1, roundi(seconds * 30.0))
	for i in steps:
		var p := smoothstep(0.0, 1.0, (i + 1.0) / steps)
		finger.position = from.lerp(to, p)
		finger.modulate.a = minf(1.0, finger.modulate.a + 0.2)
		await process_frame


func _finger_tap(target: Control) -> void:
	if target == null or not target.is_visible_in_tree():
		_fail("o filme não achou onde tocar")
		return
	var at := target.get_global_rect().get_center()
	await _finger_at(at, 0.35)
	finger.scale = Vector2.ONE * 0.8
	_mouse(at, true)
	for i in 3: await process_frame
	_mouse(at, false)
	finger.scale = Vector2.ONE
	for i in 6:
		finger.modulate.a = maxf(0.0, finger.modulate.a - 0.2)
		await process_frame


func _finger_swipe(direction: int) -> void:
	var y := root.get_visible_rect().size.y * 0.42
	var from := root.get_visible_rect().size.x / 2.0 - direction * 105.0
	await _finger_at(Vector2(from, y), 0.35)
	_mouse(Vector2(from, y), true)
	for i in 10:
		await process_frame
		var at := Vector2(from + direction * 21.0 * (i + 1), y)
		finger.position = at - finger.size / 2.0
		_drag_to(at)
	_mouse(Vector2(from + direction * 210.0, y), false)
	finger.modulate.a = 0.0


func _film() -> void:
	var path := ProjectSettings.globalize_path(folder) + "filme/"
	DirAccess.make_dir_recursive_absolute(path)
	for old: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + old)
	while recording:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(path + "q_%05d.jpg" % frames, 0.92)
		frames += 1
	print("filme: %d quadros" % frames)


# --- Medidas ------------------------------------------------------------------------------------------------------------

func _audit() -> void:
	var view := root.get_visible_rect()
	var now := page()
	if now == null or not now.is_visible_in_tree():
		_fail("a Mochila não está à vista")
		return
	var greens := 0
	for node: Node in now.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.modulate.a < 0.05 or _faded(control, now):
			continue
		var rect := control.get_global_rect()
		if not rect.intersects(view) or rect.size.x <= 0.0:
			continue
		if control is Button and not control.name.begins_with("Item_"):
			if rect.size.x < 43.5 or rect.size.y < 43.5:
				_fail("alvo pequeno: %s %s" % [control.name, rect.size])
			if rect.position.x < -0.5 or rect.end.x > view.end.x + 0.5:
				_fail("%s sai dos lados %s" % [control.name, rect])
			if bool(control.get_meta("green", false)):
				greens += 1
		if control is Label:
			_audit_label(control as Label)
	if greens > 1:
		_fail("%d botões verdes" % greens)
	var cells := now.find_children("Item_*", "", true, false).filter(func(node: Node) -> bool:
		var cell := node as Control
		return cell.is_visible_in_tree() and cell.modulate.a > 0.05 and not _faded(cell, now) and view.encloses((node as Control).get_global_rect().grow(-2.0)))
	for i in cells.size():
		for j in range(i + 1, cells.size()):
			var a := (cells[i] as Control).find_child("ItemName", false, false) as Label
			var b := (cells[j] as Control).find_child("ItemName", false, false) as Label
			if a.get_global_rect().grow(-0.5).intersects(b.get_global_rect()):
				_fail("nomes encostados: %s e %s" % [a.text, b.text])


func _faded(control: Control, top: Node) -> bool:
	var node := control.get_parent()
	while node != null and node != top:
		if node is CanvasItem and (node as CanvasItem).modulate.a < 0.05:
			return true
		node = node.get_parent()
	return false


func _audit_label(label: Label) -> void:
	if label.text == "":
		return
	var px := label.get_theme_font_size("font_size")
	if px < 12:
		_fail("texto de %d px: '%s'" % [px, label.text])
	var font := label.get_theme_font("font")
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var wide := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if label.clip_text and wide > label.size.x + 1.0:
			_fail("texto cortado: '%s' (%.0f em %.0f)" % [label.text, wide, label.size.x])
		return
	for word: String in label.text.split(" "):
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x + 1.0:
			_fail("palavra quebrada: '%s' em %d px ('%s')" % [word, label.size.x, label.text])
	if label.max_lines_visible > 0 and label.get_line_count() > label.max_lines_visible:
		_fail("texto com reticências: '%s'" % label.text)
