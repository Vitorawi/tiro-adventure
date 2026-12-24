extends SceneTree
## Menus dos truques v3 (`TrickGameUi`): janela do Show, coleção de fantasias, caderno com o gesto novo, fim da aula, fim
## do show, "Fantasia nova!" e botões DEV. Mede tudo dentro da tela. `trick_menu_shots.gd` estende este e grava os PNGs.

const T0 := 1791936000.0
const AUDIT := "res://tests/helpers/window_audit.gd"

var state: Node
var main: Node
var host: Control
var ui: GDScript
var round_bot: GDScript
var failures := 0
var shooting := false
var again := 0
var closed := 0


func _initialize() -> void:
	create_timer(180).timeout.connect(func() -> void:
		push_error("TRICK MENU: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error("FALHOU: " + label)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


## Nas capturas grava o PNG; no teste não faz nada.
func shot(_name: String) -> void:
	pass


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	if not shooting:
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	ui = load("res://scripts/ui/trick_game_ui.gd")
	round_bot = load("res://tests/helpers/trick_round.gd")
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	_clear_modals()
	await _notebook()
	await _show_window()
	await _collection()
	await _lesson_end()
	await _show_end()
	await _dev()
	print("TRICK MENU: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"
	state.call("dev_content_day", 10)
	state.get("inventory").add("apple_biscuit", 8)
	for lesson: Dictionary in root.get_node("Database").get("week_tutorials"):
		state.get("week").tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")


func _clear_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _play() -> Dictionary:
	return state.get("week").play


func _find(node_name: String) -> Control:
	for node: Node in root.find_children(node_name, "", true, false):
		if not node.is_queued_for_deletion():
			return node as Control
	return null


func _label(node_name: String) -> String:
	var label := _find(node_name) as Label
	return label.text if label != null else "<sem %s>" % node_name


func _press(node_name: String) -> void:
	var button := _find(node_name) as Button
	check(button != null, "botão " + node_name)
	if button != null:
		button.pressed.emit()
	await frames(4)


func _audit(window: Control, name: String, under_hud: bool = false) -> void:
	check(window != null, name + ": janela aberta")
	if window == null:
		return
	for fail: String in load(AUDIT).call("audit", root, window, name):
		if under_hud and fail.contains("sob o HUD"):
			continue
		check(false, fail)
	for node: Node in window.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size.x <= 0.0 or not (control is Label or control is BaseButton):
			continue
		var rect := control.get_global_rect()
		if node.get_parent() is ScrollContainer or _scrolled(control):
			continue
		check(root.get_visible_rect().grow(1.0).encloses(rect), "%s: %s fora da tela (%s)" % [name, control.name, rect])


func _scrolled(control: Control) -> bool:
	var parent := control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


func _close_sheets() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(0.35).timeout


func _notebook() -> void:
	round_bot.call("lesson", state, "sit")
	_clear_modals()
	load("res://scripts/ui/trick_ui.gd").call("open_lessons")
	await create_timer(0.7).timeout
	_clear_modals()
	var card := _find("PurchaseCard")
	for id: String in ["sit", "paw", "lie_down"]:
		var line := _find("LessonCard_" + id)
		var chip := line.find_child("Gesture", true, false) as Control if line != null else null
		check(chip != null and chip.size.x >= 24.0, id + ": gesto no caderno")
	_audit(card.get("frame") as Control, "caderno")
	await shot("a_caderno")
	await _close_sheets()


func _show_window() -> void:
	load("res://scripts/ui/places.gd").call("open", "farm", "week_show")
	await create_timer(0.7).timeout
	_clear_modals()
	check(_find("ShowStart") == null and _find("Locked_ShowStart") != null, "sem os três truques o botão é bloqueado")
	check(_label("ShowReason") == "Aprenda Senta, Dá a pata e Deita", "motivo: " + _label("ShowReason"))
	await shot("b_show_bloqueado")
	await _close_sheets()
	round_bot.call("lesson", state, "paw")
	round_bot.call("lesson", state, "lie_down")
	_clear_modals()
	_play()["show_level"] = 4
	_play()["show_xp"] = 50
	_play()["show_best"] = 1240
	_play().erase("show_seen")
	load("res://scripts/ui/places.gd").call("open", "farm", "week_show")
	await create_timer(0.7).timeout
	_clear_modals()
	var card := _find("PurchaseCard")
	check(_label("ShowLevel") == "Nível 4" and _find("ShowLevelBar") != null, "nível: " + _label("ShowLevel"))
	check(_label("ShowRecord") == "Recorde: 1240", "recorde: " + _label("ShowRecord"))
	check(_find("ShowStage") != null and _find("ChallengeCount") != null and _find("ShowHatsNew") != null, "palco, desafio e selo")
	check(_find("ShowStart") != null and _find("ShowStart").size.y >= 44.0, "Começar o show")
	for node: Node in card.find_children("*", "ScrollContainer", true, false):
		var bar := (node as ScrollContainer).get_v_scroll_bar()
		check(bar.max_value - bar.page <= 1.0, "janela do show sem rolagem (%s)" % (bar.max_value - bar.page))
	_audit(card.get("frame") as Control, "show")
	await shot("c_show")


func _collection() -> void:
	await _press("ShowHats")
	await create_timer(0.6).timeout
	var card := _find("PurchaseCard")
	var grid := _find("HatGrid") as GridContainer
	check(grid != null and grid.columns == 4 and grid.get_child_count() == 8, "grade 4x2")
	check(_find("NewHatMark") != null, "fantasia nova marcada")
	_audit(card.get("frame") as Control, "fantasias")
	for tile: Node in grid.get_children():
		var caption := tile.find_child("Caption", true, false) as Label
		check((tile as Control).get_global_rect().grow(0.5).encloses(caption.get_global_rect()), "legenda dentro do quadrado: " + str(tile.name))
	await shot("d_fantasias")
	await _press("Hat_party")
	check(str(state.call("show_hat")) == "party" and _label("BigHatName") == "Festinha", "escolher a fantasia")
	var toasts: Array[String] = []
	var listen := func(text: String) -> void: toasts.append(text)
	root.get_node("Events").toast_requested.connect(listen)
	await _press("Hat_crown")
	root.get_node("Events").toast_requested.disconnect(listen)
	check(str(state.call("show_hat")) == "party" and toasts.size() == 1 and toasts[0].contains("10"), "bloqueada explica: " + str(toasts))
	await shot("e_fantasias_escolhida")
	await _press("Hat_none")
	check(str(state.call("show_hat")) == "none" and _label("BigHatName") == "Sem fantasia", "sem fantasia")
	await _press("Hat_bandana")
	await _press("HatsBack")
	await create_timer(0.6).timeout
	check(_find("ShowStart") != null and _find("ShowHatsNew") == null, "voltou ao show sem selo")
	await _close_sheets()


func _host() -> void:
	if host != null:
		host.queue_free()
		await frames(2)
	host = ColorRect.new()
	(host as ColorRect).color = Color("8cc56a")
	host.z_index = 4
	main.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.call("set_tabs_hidden", "trick_menu_test", true)
	main.call("set_hud_hidden", "trick_menu_test", true)


func _card(name: String, frame_name: String) -> void:
	var card := _find(frame_name)
	check(card != null and root.get_visible_rect().grow(0.5).encloses(card.get_global_rect()), name + ": cartão dentro da tela")
	_audit(card, name, true)
	await shot(name)


func _lesson_end() -> void:
	await _host()
	var result := {"stars": 3, "points": 18, "level": 2, "level_up": true, "learned": false, "have": 8, "need": 15, "results": []}
	ui.call("lesson_result", host, "sit", result, func() -> void: again += 1, func() -> void: closed += 1)
	await create_timer(1.0).timeout
	check(_label("ResultLevel") == "%s · 8/15" % load("res://scripts/ui/trick_ui.gd").call("level_name", "sit"), "nível do truque: " + _label("ResultLevel"))
	check(_find("LessonStars") != null and int(_find("LessonStars").get_meta("stars")) == 3 and _find("ResultTiro") != null, "estrelas e Tiro")
	await _card("f_fim_aula", "LessonResultFrame")
	await _press("LessonAgain")
	check(again == 1 and _find("LessonResult") == null, "De novo chama e fecha o cartão")
	var inventory: Variant = state.get("inventory")
	inventory.remove("apple_biscuit", inventory.count("apple_biscuit"))
	await _host()
	result.merge({"stars": 1, "level_up": false, "have": 4, "need": 8}, true)
	ui.call("lesson_result", host, "lie_down", result, func() -> void: again += 1, func() -> void: closed += 1)
	await create_timer(1.0).timeout
	var locked := _find("LessonAgain") as Button
	check(locked != null and str(locked.get_meta("reason", "")) == "Falta Biscoito ×1", "sem biscoito fica bloqueado")
	await _card("g_fim_aula_sem_biscoito", "LessonResultFrame")
	locked.pressed.emit()
	await frames(3)
	check(again == 1 and _find("LessonResult") != null, "bloqueado não recomeça")
	await _press("LessonDone")
	check(closed == 1 and _find("LessonResult") == null, "Fechar chama e tira o cartão")


func _outcome(extra: Dictionary) -> Dictionary:
	var result := {"score": 1020, "best": 1900, "new_record": false, "paws": 1, "played_level": 3, "level": 3, "level_up": false,
			"level_coins": 0, "first_today": true, "coins": 10, "show_coins": 10, "biscuits": 0, "photo": false, "xp_before": 20,
			"xp_after": 35, "xp_gain": 15, "missing": 600, "challenge": {"icon": "perfect", "before": 3, "after": 3, "need": 12, "done_now": false},
			"challenge_coins": 0, "new_hats": [], "master_now": false, "counts": {}}
	result.merge(extra, true)
	return result


func _end(name: String, extra: Dictionary, level: int = 3) -> void:
	await _host()
	_play()["show_level"] = level
	ui.call("show_result", host, _outcome(extra), func() -> void: again += 1, func() -> void: closed += 1)
	await create_timer(2.6).timeout
	await _card(name, "NewHatFrame" if _find("NewHatFrame") != null else "ShowResultFrame")


func _show_end() -> void:
	again = 0
	closed = 0
	await _end("h_fim_show_1_patinha", {})
	check(int(_find("ResultPaws").get_meta("paws")) == 1 and _label("ResultRecord") == "Recorde: 1900", "1 patinha e recorde")
	await _end("i_fim_show_perto", {"paws": 2, "score": 1540, "missing": 80, "first_today": false, "coins": 0,
			"challenge": {"icon": "perfect", "before": 3, "after": 9, "need": 12, "done_now": false}})
	check(_label("ResultMissing") == "Faltaram 80 para a 3ª patinha" and _find("ResultNote") != null and _find("ResultChallenge") != null, "perto e repetido")
	await _end("j_fim_show_subiu", {"paws": 3, "score": 1700, "missing": 0, "new_record": true, "level": 4, "level_up": true, "coins": 32,
			"biscuits": 3, "challenge": {"icon": "perfect", "before": 9, "after": 12, "need": 12, "done_now": true}}, 4)
	check(_label("LevelUpBanner") == "Nível 4: Fica!" and _label("ResultRecord") == "Novo recorde!", "faixa: " + _label("LevelUpBanner"))
	await _press("ShowAgain")
	check(again == 1 and _find("ShowResult") == null, "De novo chama e fecha")
	_play().erase("show_seen")
	_play()["show_hat"] = "bandana"
	await _end("k_fantasia_nova", {"paws": 3, "score": 1900, "missing": 0, "level": 5, "played_level": 4, "level_up": true, "new_hats": ["party", "tophat"]}, 5)
	check(_label("NewHatName") == "Festinha" and not (_find("ShowResultFrame") as Control).visible, "primeira fantasia nova")
	await _press("NewHatUse")
	await create_timer(0.6).timeout
	check(str(state.call("show_hat")) == "party" and _label("NewHatName") == "Cartola", "Usar e a próxima")
	await _press("NewHatLater")
	await create_timer(0.3).timeout
	check(_find("NewHatFrame") == null and (_find("ShowResultFrame") as Control).visible and str(state.call("show_hat")) == "party", "Depois volta ao resultado")
	await _end("l_fim_show_nivel_10", {"paws": 3, "score": 2600, "missing": 0, "level": 10, "played_level": 10}, 10)
	check(_find("ResultLevelBar") == null and _label("ResultLevel").begins_with("Mestre"), "nível 10: " + _label("ResultLevel"))
	await _press("ShowDone")
	check(closed == 1 and _find("ShowResult") == null, "Fechar")
	host.queue_free()
	host = null
	main.call("set_tabs_hidden", "trick_menu_test", false)
	main.call("set_hud_hidden", "trick_menu_test", false)
	await frames(3)


func _dev() -> void:
	var box := VBoxContainer.new()
	root.add_child(box)
	(load("res://scripts/ui/dev_panel.gd") as GDScript).call("_park", box)
	await frames(2)
	var found: Array[String] = []
	for node: Node in box.find_children("*", "Button", true, false):
		found.append((node as Button).text)
	check("Ganhar todas as fantasias" in found and "Novo desafio do Show" in found and "Deita" in found, "botões DEV dos truques")
	box.queue_free()
