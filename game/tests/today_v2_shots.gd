extends SceneTree
## Capturas e medidas da folha "Hoje" redesenhada (linha do dia, ação, cartela). NÃO é teste.
## Rodar SEM --headless, uma vez por resolução:
##   godot --path game --resolution 360x780 -s res://tests/today_v2_shots.gd
## PNGs em build/screenshots/today_v2/. Imprime FAIL (com o nome do nó) se algo sair da tela/do cartão, texto < 12 px,
## botão < 44, "✓" em texto, cartela quebrando linha ou cartões de tamanhos diferentes.
const FOLDER := "res://../build/screenshots/today_v2/"
const CARDS := ["Slot_sun", "Slot_moon", "StoredCard", "StoreCard", "PawCardBox", "DayTimeline", "DayDone"]
var main: Node
var state: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(300).timeout.connect(func() -> void:
		print("tempo esgotado")
		quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _path() -> String:
	var path := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	return path


func _save(shot_name: String) -> void:
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(_path() + "%s_%dx%d.png" % [shot_name, image.get_width(), image.get_height()])


func _at(day: int, hour: int) -> void:
	state.call("dev_week_goto", day)
	state.call("dev_week_hour", hour)
	state.call("update_week")


func _hide_cards() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			(layer as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _card_of(node: Node) -> Control:
	var up := node.get_parent()
	while up != null:
		if str(up.name) in CARDS:
			return up as Control
		up = up.get_parent()
	return null


func _open(label: String) -> void:
	_hide_cards()
	load("res://scripts/ui/meal_ui.gd").call("open_today")
	await create_timer(0.8).timeout
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var panel := main.find_child("TodayScreen", true, false) as Control
	_check(panel != null, label + ": a tela Hoje não abriu")
	if panel == null:
		return
	_check(not bool(main.get_node("Sheet").call("is_open")), label + ": ainda abre como folha")
	var area := panel.find_child("FrameArea", true, false) as Control
	var geo: Variant = panel.get("geo")
	var rect := area.get_global_rect()
	var frame := panel.find_child("Frame", true, false) as Control
	_check(screen.encloses(rect), label + ": conteúdo fora da tela " + str(rect))
	_check(rect.position.y >= 100.0, label + ": conteúdo sob o HUD " + str(rect.position.y))
	_check(frame != null and absf(frame.get_global_rect().get_center().x - screen.size.x / 2.0) < 1.5, label + ": moldura assimétrica")
	_check(absf((rect.position.x - float(geo.cream_l)) - (float(geo.cream_r) - rect.end.x)) < 1.5, label + ": conteúdo assimétrico " + str(rect))
	_check(rect.position.x >= float(geo.cream_l) and rect.end.x <= float(geo.cream_r) and rect.end.y <= float(geo.cream_bot) + 0.5, label + ": conteúdo fora do miolo creme")
	var tabs := main.find_child("TabBarArt", true, false) as Control
	_check(tabs == null or rect.end.y <= tabs.get_global_rect().position.y, label + ": conteúdo sob as abas")
	var scroll := panel.find_child("FrameScroll", true, false) as ScrollContainer
	var bar_v := scroll.get_v_scroll_bar()
	var rolls := bar_v.max_value - bar_v.page > 1.0
	# Com a linha "Deixar pronto" ou a tigela cheia o conteúdo passa do miolo e rola por dentro (a barra fina aparece); sem elas cabe inteiro.
	_check(not rolls or panel.find_child("StoreCard", true, false) != null or panel.find_child("StoredCard", true, false) != null, "%s: Hoje rola sem precisar (%d de %d)" % [label, int(bar_v.max_value), int(bar_v.page)])
	for button: Node in panel.find_children("*", "Button", true, false):
		var bc := button as Control
		if bc.is_visible_in_tree() and (bc.size.x < 43.9 or bc.size.y < 43.9):
			_check(false, "%s: botão %s pequeno" % [label, bc.name])
		if bc.is_visible_in_tree() and (bc.get_global_rect().position.x < 4.0 or bc.get_global_rect().end.x > screen.size.x):
			_check(String(bc.name) == "CloseButton", "%s: botão %s fora da tela" % [label, bc.name])
	var panel_node := panel.find_child("TodayPanel", true, false) as Control
	_check(panel_node != null, label + ": sem TodayPanel")
	if panel_node == null:
		return
	for node: Node in panel_node.find_children("*", "", true, false):
		if not (node is Control) or not (node as Control).is_visible_in_tree():
			continue
		var control := node as Control
		var grect := control.get_global_rect()
		if control is Label:
			var text := (control as Label).text
			var size_px := control.get_theme_font_size("font_size")
			_check(size_px >= 12, "%s: %s com fonte %d" % [label, control.name, size_px])
			_check(not text.contains("✓") and not text.contains("★") and not text.contains("→"), "%s: %s com glifo sem garantia" % [label, control.name])
			if str(control.name) in ["SlotName", "SlotState", "PawGoal", "StoredLabel", "StoreTitle", "DayDoneText"]:
				_check(size_px >= 14, "%s: %s menor que 14 px" % [label, control.name])
			if text.strip_edges() != "":
				_check(screen.encloses(grect), "%s: %s fora da tela" % [label, control.name])
				var lines := (control as Label).get_line_count()
				var line_h := (control as Label).get_line_height()
				_check(lines * line_h <= control.size.y + 2.0, "%s: texto cortado em %s" % [label, control.name])
		elif control is Button:
			_check(control.size.y >= 43.9 and control.size.x >= 43.9, "%s: botão %s pequeno %s" % [label, control.name, control.size])
			_check(screen.encloses(grect), "%s: botão %s fora da tela" % [label, control.name])
		elif control is TextureRect:
			var card := _card_of(control)
			if card != null:
				var inner := card.get_global_rect().grow(-4.0)
				_check(inner.encloses(grect.grow(-0.5)) or str(control.name) == "TimelineBar", "%s: ícone %s a menos de 4 px da borda do cartão %s" % [label, control.name, card.name])
	# Borda de baixo de qualquer cartão a >= 8 px do fim da folha visível.
	var floor_y := rect.end.y
	for node: Node in panel_node.find_children("*", "PanelContainer", true, false):
		var pc := node as Control
		if pc.is_visible_in_tree() and str(pc.name) in CARDS and not rolls:
			_check(pc.get_global_rect().end.y <= floor_y + 0.5, "%s: cartão %s passa do fim do miolo (%.0f > %.0f)" % [label, pc.name, pc.get_global_rect().end.y, floor_y])
	for node: Node in panel_node.find_children("*", "Button", true, false):
		var btn := node as Button
		if btn.is_visible_in_tree() and btn.text != "":
			var font := btn.get_theme_font("font")
			var fpx := btn.get_theme_font_size("font_size")
			var tw := font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fpx).x
			var iw := 0.0
			if btn.icon != null:
				iw = minf(float(btn.icon.get_width()), float(btn.get_theme_constant("icon_max_width"))) + float(btn.get_theme_constant("h_separation"))
			_check(tw + iw + 16.0 <= btn.size.x, "%s: texto do botão %s com folga < 8 px (%.0f+%.0f de %.0f)" % [label, btn.name, tw, iw, btn.size.x])
	var sun := panel_node.find_child("Slot_sun", true, false) as Control
	var moon := panel_node.find_child("Slot_moon", true, false) as Control
	if sun != null and moon != null:
		_check(absf(sun.size.x - moon.size.x) < 1.6 and absf(sun.size.y - moon.size.y) < 1.6, "%s: cartões do sol e da lua diferentes (%s x %s)" % [label, sun.size, moon.size])
	var cells := panel_node.find_children("PawSlot_*", "", true, false)
	if not cells.is_empty():
		var y0 := (cells[0] as Control).global_position.y
		var wide := (cells[0] as Control).size
		for cell: Node in cells:
			_check(absf((cell as Control).global_position.y - y0) < 1.0, label + ": cartela quebrou linha em " + str(cell.name))
			_check(absf((cell as Control).size.x - wide.x) < 1.5, label + ": casa de largura diferente " + str(cell.name))
			_check(cell.find_child("StampDish", true, false) != null or str(cell.get_meta("state")) not in ["paw", "bonus"], label + ": casa ganha sem ícone " + str(cell.name))
	var marker := panel_node.find_child("NowMarker", true, false) as Control
	var bar := panel_node.find_child("TimelineBar", true, false) as Control
	if marker != null and bar != null:
		_check(bar.get_global_rect().grow(8.0).encloses(marker.get_global_rect()), label + ": marcador fora da linha do dia")
	await _save(label)
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(0.4).timeout


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "today_v2_descartavel.json")
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("progress").seen["snack_note"] = true
	load("res://scripts/ui/motion.gd").set("reduced", true)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_cards()
	var inventory: Object = state.get("inventory")
	for id: String in ["puppy_mash", "fish_mash", "egg_mash", "banana_mash"]:
		inventory.call("add", id, 14)

	# Antes da aula da comida (a folha existe mesmo sem o relógio).
	_at(1, 10)
	await _open("a0_antes_da_aula")
	state.call("finish_food_lesson")
	# Dia da chegada.
	_at(1, 12)
	await _open("a1_chegada_com_fome")
	state.call("feed", "puppy_mash")
	await create_timer(0.4).timeout
	_at(1, 17)
	await _open("a2_chegada_feito")
	# Dias seguintes.
	_at(5, 9)
	await _open("b1_manha_com_fome")
	state.call("feed", "puppy_mash")
	_at(5, 12)
	await _open("b2_dia_feito")
	_at(5, 17)
	await _open("b3_noite_com_fome")
	_at(6, 9)
	state.call("feed", "fish_mash")
	state.call("store_meal", "puppy_mash")
	await _open("b4_noite_na_tigela")
	state.call("cancel_stored_meal", "")
	_at(7, 12)
	state.call("feed", "puppy_mash")
	_at(7, 18)
	state.call("feed", "egg_mash")
	await create_timer(0.4).timeout
	await _open("b5_dia_completo")
	_at(8, 3)
	await _open("b6_madrugada")
	_at(8, 15)
	await _open("b7_perto_das_16h")
	# Cartela com casas especiais: chegada, aula, extra.
	var week: Object = state.get("week")
	var days: Dictionary = week.get("days")
	days["2"] = {"sun": {"at": 0.0, "on_time": true, "item": "lesson", "lesson": true}, "paw": true}
	week.get("bonus_paws")["3"] = 1
	_at(9, 12)
	await _open("c1_casas_especiais")
	print("FALHAS: ", failures)
	quit(1 if failures > 0 else 0)
