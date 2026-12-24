extends SceneTree
## Capturas e medidas da Mochila v2. NÃO é teste da suíte, mas FALHA (código 1) se a tela sair torta.
## Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/bag_shots.gd -- --out=bag_v2
## PNGs em build/screenshots/<out>/bag_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var db: Node
var main: Node
var folder := "res://../build/screenshots/bag_v2/"
var failures := 0
var current := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("BAG SHOTS: tempo excedido")
		quit(1))


func _fail(message: String) -> void:
	failures += 1
	push_error("BAG SHOTS [%s]: %s" % [current, message])


func shot(shot_name: String, wait: float = 0.5) -> void:
	await create_timer(wait).timeout
	# Avisos de momento ("O Tiro está ...") não fazem parte da tela.
	for node_name: String in ["Toast", "MomentNotice"]:
		var notice := main.find_child(node_name, true, false) as CanvasItem
		if notice != null:
			notice.hide()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "bag_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	current = shot_name


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


func _fill(counts: Dictionary) -> void:
	state.get("inventory").call("from_dict", counts)
	state.call("_changed")


func _open_bag() -> Node:
	_hide_modals()
	main.call("show_screen", &"pet")
	await create_timer(0.1).timeout
	main.call("show_screen", &"bag")
	await create_timer(0.2).timeout
	return main.find_child("BagScreen", true, false).find_child("InventoryList", true, false)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "bag_shots_descartavel.json"))
	state = root.get_node("GameState")
	db = root.get_node("Database")
	Motion.reduced = true
	# a) Jogo novo: poucos itens e nenhum prédio (Despensa, Cesto, Sacola, Pilha).
	state.call("reset")
	state.set("unlimited_storage", false)
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	_fill({"carrot": 6, "potato": 2, "egg": 3, "wood": 4, "stick": 2, "dog_food": 5})
	state.get("progress").seen.erase("ui:bag:egg")
	state.get("progress").seen.erase("ui:bag:wood")
	await _open_bag()
	await shot("a_comeco")
	_audit(main.find_child("BagScreen", true, false))
	# b) Tudo liberado, muitos itens.
	state.call("dev_unlock_everything")
	state.set("unlimited_storage", false)
	state.set("coins", 4505)
	# Silo e geladeira com ampliação por comprar, para o "Ampliar" aparecer.
	for upgrade: String in ["silo_3", "silo_4", "silo_5", "fridge_4", "fridge_5"]:
		state.get("progress").owned.erase(upgrade)
	state.get("economy").storage_floor.clear()
	var counts := {
		"carrot_snack": 8, "carrot": 14, "pumpkin": 12, "potato": 9, "wheat": 20, "corn": 14, "strawberry": 6, "egg": 11, "milk": 7,
		"flour": 3, "cheese": 2, "pumpkin_mash": 4, "vegetable_soup": 2, "apple_biscuit": 5, "strawberry_juice": 2, "apple": 4,
		"treat_box": 3, "bed_gift": 1, "stick": 9, "ribbon": 4, "wood": 30, "stone": 12, "copper": 6, "plank": 17, "brick": 4,
		"fiber": 8, "dog_food": 12, "bolt": 6, "old_coin": 1, "lost_ball": 2, "pinecone": 3, "iron_band": 2}
	var dish: String = "dish_papinha_pumpkin+potato_2"
	if db.call("ensure_dish", dish):
		counts[dish] = 3
	for id: String in counts.keys():
		if not db.get("items").has(id):
			counts.erase(id)
	_fill(counts)
	for id: String in ["carrot", "milk"]:
		state.get("progress").seen.erase("ui:bag:" + id)
	var list: Node = await _open_bag()
	await shot("b_tudo")
	_audit(main.find_child("BagScreen", true, false))
	_rows_visible()
	var scroll := main.find_child("BagScreen", true, false).find_child("Scroll", true, false) as ScrollContainer
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await shot("c_tudo_rolado")
	_audit(main.find_child("BagScreen", true, false))
	for pair: Array in [["fridge", "d_geladeira"], ["silo", "e_silo"], ["special", "f_especiais"]]:
		list.call("choose_storage", pair[0])
		await shot(pair[1])
		_audit(main.find_child("BagScreen", true, false))
		list.call("choose_storage", pair[0])
		await create_timer(0.15).timeout
	# g) Presentes: cabem (fechado e aberto) e depois bloqueado.
	state.call("_grant_automatic", "customer:lais:1", {"coins": 20, "items": {"carrot": 200}})
	state.call("_grant_automatic", "customer:lais:2", {"coins": 25, "items": {"wood": 300, "stick": 4}})
	state.get("inventory").call("remove", "carrot", 20)
	state.get("inventory").call("remove", "wood", 10)
	state.call("_changed")
	list = await _open_bag()
	if main.find_child("StoreGifts", true, false) == null:
		_fail("com espaço, o Guardar não apareceu")
	await shot("g_presentes")
	_audit(main.find_child("BagScreen", true, false))
	list.call("toggle_gifts")
	await shot("h_presentes_aberto")
	_audit(main.find_child("BagScreen", true, false))
	list.call("toggle_gifts")
	state.get("economy").pending.clear()
	var space := int(state.call("storage_space", "fridge"))
	state.get("inventory").call("add", "egg", maxi(0, space))
	state.call("_grant_automatic", "customer:lais:3", {"coins": 0, "items": {"carrot_snack": 3}})
	state.call("_changed")
	list = await _open_bag()
	if main.find_child("GiftsBlocked", true, false) == null:
		_fail("sem espaço, o aviso bloqueado não apareceu")
	await shot("i_presentes_bloqueado")
	_audit(main.find_child("BagScreen", true, false))
	# j) Folha do silo aberta do mapa.
	state.get("economy").pending.clear()
	state.call("_changed")
	main.call("show_screen", &"pet")
	await create_timer(0.2).timeout
	var view: Control = load("res://scripts/ui/sheet_builder.gd").call("inventory_view", "silo")
	root.get_node("Events").emit_signal("sheet_requested", "Silo", view)
	await shot("j_folha_do_silo", 0.8)
	_audit(view, false)
	print("BAG SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- Medidas -----------------------------------------------------------------------------------------

func _rect(node: Node) -> Rect2:
	return (node as Control).get_global_rect()


func _audit(screen: Node, bag: bool = true) -> void:
	var view := root.get_visible_rect()
	var clip := view
	if bag:
		var scroll := screen.find_child("Scroll", true, false) as ScrollContainer
		clip = scroll.get_global_rect()
		var art := main.find_child("TabBarArt", true, false) as Control
		if clip.end.y > art.get_global_rect().position.y + 0.5:
			_fail("a lista passa por baixo das abas (%s)" % clip)
		var filters := screen.find_child("BagFilters", true, false) as Control
		var column := filters.get_global_rect()
		var previous := -100.0
		for cell: Node in filters.get_children():
			var rect := _rect(cell)
			if rect.position.x < column.position.x - 0.5 or rect.end.x > column.end.x + 0.5:
				_fail("%s fora da coluna (%s / %s)" % [cell.name, rect, column])
			if rect.position.x < previous + 1.0:
				_fail("%s encosta na bolinha anterior" % cell.name)
			previous = rect.end.x
			var label := cell.find_child("Name", false, false) as Label
			if label.get_minimum_size().x > label.size.x + 0.5:
				_fail("nome cortado em %s: %s" % [cell.name, label.text])
		var book := screen.find_child("BagRecipeBook", true, false) as Control
		if book != null and book.is_visible_in_tree():
			if not view.encloses(_rect(book)):
				_fail("livro de receitas fora da tela %s" % _rect(book))
			for hud: String in ["HudAvatar", "HudProfile", "CoinsPill", "SettingsButton"]:
				var other := main.find_child(hud, true, false) as Control
				if other != null and other.is_visible_in_tree() and _rect(other).intersects(_rect(book)):
					_fail("livro de receitas sobre %s (%s / %s)" % [hud, _rect(book), _rect(other)])
			if _rect(book).end.y > column.position.y + 0.5:
				_fail("livro de receitas sobre os filtros")
	var greens := 0
	var tile_size := Vector2.ZERO
	for node: Node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		if bag and not rect.intersects(view):
			continue
		if control.has_meta("wood_primary"):
			greens += 1
		if control is BaseButton:
			if rect.size.x < 43.5 or rect.size.y < 43.5:
				_fail("alvo pequeno: %s %s" % [control.name, rect.size])
			if rect.position.x < -0.5 or rect.end.x > view.end.x + 0.5:
				_fail("%s sai dos lados %s" % [control.name, rect])
		if String(control.name).begins_with("Item_"):
			if tile_size == Vector2.ZERO:
				tile_size = control.size
			elif not control.size.is_equal_approx(tile_size):
				_fail("quadradinhos diferentes: %s %s vs %s" % [control.name, control.size, tile_size])
		if control is Label:
			_audit_label(control as Label)
	if greens > 1:
		_fail("%d botões verdes" % greens)


func _audit_label(label: Label) -> void:
	if label.text == "":
		return
	var px := label.get_theme_font_size("font_size")
	if px < 12:
		_fail("texto de %d px: '%s'" % [px, label.text])
	var font := label.get_theme_font("font")
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		if label.get_minimum_size().x > label.size.x + 1.0:
			_fail("texto cortado: '%s' (%s em %s)" % [label.text, label.get_minimum_size().x, label.size.x])
		return
	for word: String in label.text.split(" "):
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x + 1.0:
			_fail("palavra quebrada: '%s' em %d px ('%s')" % [word, label.size.x, label.text])
	if label.max_lines_visible > 0 and label.get_line_count() > label.max_lines_visible:
		_fail("texto com reticências: '%s'" % label.text)


## Quantas fileiras de quadradinhos aparecem, ao menos em parte, na área que rola.
func _rows_visible() -> void:
	var screen := main.find_child("BagScreen", true, false)
	var clip := _rect(screen.find_child("Scroll", true, false))
	var rows := {}
	for node: Node in screen.find_children("Item_*", "", true, false):
		var rect := _rect(node)
		if rect.intersects(clip) and rect.position.y < clip.end.y - 8.0:
			rows[roundi(rect.position.y)] = true
	print("  %s fileiras visíveis: %d" % [root.get_visible_rect().size, rows.size()])
	if root.get_visible_rect().size.y >= 770.0 and rows.size() < 4:
		_fail("só %d fileiras de itens à vista" % rows.size())
