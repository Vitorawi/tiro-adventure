extends SceneTree
## Telas em volta da Chuva de petiscos (`YardRainUi`): cartão do quintal, coleção de cestinhos, fim da partida em cada
## caso, "Cestinho novo!" e botões DEV. Mede tudo dentro da tela. `yard_rain_menu_shots.gd` estende este e grava os PNGs.

const T0 := 1791936000.0
const AUDIT := "res://tests/helpers/window_audit.gd"

var state: Node
var main: Node
var host: Control
var ui: GDScript
var failures := 0
var shooting := false
var again := 0
var closed := 0


func _initialize() -> void:
	create_timer(180).timeout.connect(func() -> void:
		push_error("YARD RAIN MENU: tempo excedido")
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
	ui = load("res://scripts/ui/yard_rain_ui.gd")
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	_clear_modals()
	await _menu()
	await _collection()
	await _end_cases()
	await _dev()
	print("YARD RAIN MENU: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"
	state.call("dev_content_day", 15)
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


func _screen() -> Rect2:
	return root.get_visible_rect()


## Janela inteira dentro da tela, textos, alvos e um só verde (`under_hud`: o fim da partida esconde o HUD).
func _audit(window: Control, name: String, under_hud: bool = false) -> void:
	var fails: Array = load(AUDIT).call("audit", root, window, name)
	for fail: String in fails:
		if under_hud and fail.contains("sob o HUD"):
			continue
		check(false, fail)
	if window == null:
		return
	for node: Node in window.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size.x <= 0.0 or not (control is Label or control is BaseButton):
			continue
		var rect := control.get_global_rect()
		check(_screen().grow(1.0).encloses(rect), "%s: %s fora da tela (%s)" % [name, control.name, rect])
		check(window.get_global_rect().grow(6.0).encloses(rect), "%s: %s fora da janela (%s em %s)" % [name, control.name, rect, window.get_global_rect()])


func _open_menu() -> Control:
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(0.35).timeout
	load("res://scripts/ui/places.gd").call("open", "farm", "week_yard")
	await create_timer(0.7).timeout
	return _find("PurchaseCard")


func _menu() -> void:
	# Antes do capítulo 10 o quintal nem abre: não há cartão trancado para ver.
	state.call("dev_content_day", 5)
	await _open_menu()
	check(_find("RainSkins") == null and _find("RainLevel") == null, "trancada não mostra coleção nem nível")
	check(_find("YardMenu") == null, "o menu do quintal não abre antes de a história chegar")
	state.call("dev_content_day", 15)
	_play()["rain_level"] = 4
	_play()["rain_xp"] = 50
	_play()["rain_challenge"] = {"day": int(state.call("week_day_number")), "kind": "pot", "have": 12, "done": false}
	var card := await _open_menu()
	check(_label("RainLevel") == "Nível 4", "nível no cartão: " + _label("RainLevel"))
	check(_find("RainLevelBar") != null, "barra no cartão")
	check(_label("ChallengeCount") != "", "desafio no cartão")
	var skins := _find("RainSkins")
	check(skins != null and skins.size.x >= 44.0 and skins.size.y >= 44.0, "botão Cestinhos >= 44")
	check(_find("RainSkinsNew") != null, "selo de cestinho novo (nível 4 já dá o chapéu)")
	var rain := _find("YardCatch")
	var ball := _find("YardBall")
	check(rain != null and ball != null and rain.size.is_equal_approx(ball.size) and is_equal_approx(rain.global_position.y, ball.global_position.y),
			"cartão do tamanho e alinhado com o da Bolinha")
	var ball_level := ball.find_child("BallLevel", true, false) as Control
	check(is_equal_approx(ball_level.global_position.y, _find("RainLevel").global_position.y), "linhas de nível na mesma altura")
	_audit(card.get("frame") as Control, "menu")
	await shot("a_menu")
	_play()["rain_challenge"] = {"day": int(state.call("week_day_number")), "kind": "tower", "have": 2, "done": true}
	await _open_menu()
	check(_find("ChallengeDone") != null, "desafio pronto mostra o visto")
	await shot("b_menu_desafio_pronto")


func _collection() -> void:
	_play()["rain_level"] = 4
	_play().erase("rain_seen")
	await _open_menu()
	await _press("RainSkins")
	await create_timer(0.6).timeout
	var card := _find("PurchaseCard")
	check(_find("RainCollection") != null, "coleção aberta")
	var grid := _find("RainGrid") as GridContainer
	check(grid != null and grid.columns == 4 and grid.get_child_count() == 8, "grade 4x2")
	check(_find("NewSkin") != null, "cestinho novo marcado")
	_audit(card.get("frame") as Control, "colecao")
	for tile: Node in grid.get_children():
		var caption := tile.find_child("Caption", true, false) as Label
		check((tile as Control).get_global_rect().grow(0.5).encloses(caption.get_global_rect()), "legenda dentro do quadrado: " + str(tile.name))
	await shot("c_colecao")
	check((state.call("rain_skins") as Array).all(func(skin: Dictionary) -> bool: return not bool(skin["new"])), "novos vistos")
	await _press("Skin_straw")
	check(str(state.call("rain_skin")) == "straw", "usar o chapéu")
	check(_label("BigBasketName") == "Chapéu de palha" and str(_find("BigBasket").get("skin")) == "straw", "cestinho grande mudou")
	var toasts: Array[String] = []
	var listen := func(text: String) -> void: toasts.append(text)
	root.get_node("Events").toast_requested.connect(listen)
	await _press("Skin_crown")
	root.get_node("Events").toast_requested.disconnect(listen)
	check(str(state.call("rain_skin")) == "straw" and toasts.size() == 1 and toasts[0].contains("10"), "bloqueado explica: " + str(toasts))
	await create_timer(0.3).timeout
	await shot("d_colecao_escolhido")
	await _press("RainSkinsBack")
	await create_timer(0.6).timeout
	check(_find("YardCatch") != null and _find("RainSkinsNew") == null, "voltou ao quintal sem selo")
	await shot("e_menu_com_chapeu")
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(0.4).timeout


func _outcome(extra: Dictionary) -> Dictionary:
	var result := {"done": true, "rewarded": true, "happiness": 12, "smart": 1, "coins": 8, "score": 1020, "record": 0, "new_record": false,
			"paws": 1, "level": 3, "played_level": 3, "level_up": false, "level_coins": 0, "xp_before": 20, "xp_after": 35, "xp_gain": 15,
			"missing": 480, "challenge": {"before": 3, "after": 3, "need": 30, "done_now": false}, "challenge_coins": 0,
			"new_skins": [], "master_now": false, "pot": 14, "deliveries": 4}
	result.merge(extra, true)
	return result


func _end(name: String, extra: Dictionary, level: int = 3, xp: int = 35) -> Control:
	if host != null:
		host.queue_free()
		await frames(2)
	_play()["rain_level"] = level
	_play()["rain_xp"] = xp
	_play()["rain_challenge"] = {"day": int(state.call("week_day_number")), "kind": "pot", "have": 18, "done": false}
	_play()["best_catch"] = 1900
	_play()["rain_v"] = 1
	host = ColorRect.new()
	(host as ColorRect).color = Color("8cc56a")
	host.z_index = 4
	main.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.call("set_tabs_hidden", "rain_menu_test", true)
	main.call("set_hud_hidden", "rain_menu_test", true)
	ui.call("open_end", host, _outcome(extra), func() -> void: again += 1, func() -> void: closed += 1)
	await create_timer(2.6).timeout
	var card := _find("NewBasketFrame")
	if card == null:
		card = _find("RainResultFrame")
	check(card != null, name + ": cartão aberto")
	if card != null:
		check(_screen().grow(0.5).encloses(card.get_global_rect()), "%s: cartão dentro da tela (%s)" % [name, card.get_global_rect()])
	_audit(card, name, true)
	await shot(name)
	return card


func _end_cases() -> void:
	await _end("f_fim_1_patinha", {})
	check(int(_find("ResultPaws").get_meta("paws")) == 1, "1 patinha")
	check(_find("ResultMissing") == null and _label("ResultRecord") == "Recorde: 1900", "longe da patinha mostra o recorde")
	check(_find("ResultChallenge") == null, "desafio parado não aparece")
	await _end("g_fim_2_patinhas_perto", {"paws": 2, "score": 1430, "missing": 70, "challenge": {"before": 3, "after": 18, "need": 30, "done_now": false}})
	check(_label("ResultMissing") == "Faltaram 70 para a 3ª patinha", "perto: " + _label("ResultMissing"))
	check(_find("ResultChallenge") != null, "desafio que andou aparece")
	await _end("h_fim_3_patinhas_subiu", {"paws": 3, "score": 1620, "missing": 0, "new_record": true, "level": 4, "level_up": true, "level_coins": 12,
			"coins": 30, "challenge": {"before": 18, "after": 30, "need": 30, "done_now": true}, "rewarded": true}, 4, 0)
	check(_label("LevelUpBanner") == "Nível 4: Lá vem a bota!", "faixa: " + _label("LevelUpBanner"))
	check(_label("ResultRecord") == "Novo recorde!", "novo recorde")
	await _press("RainAgain")
	check(again == 1 and _find("RainResult") == null, "Jogar de novo chama e fecha o cartão")
	await _end("i_fim_sem_premio", {"rewarded": false, "happiness": 0, "smart": 0, "coins": 0, "paws": 0, "score": 300, "missing": 640})
	check(_label("ResultNote") == "Só por diversão neste período.", "nota sem prêmio")
	await _press("RainClose")
	check(closed == 1 and _find("RainResult") == null, "Fechar chama e tira o cartão")
	_play().erase("rain_seen")
	_play()["rain_skin"] = "wicker"
	await _end("j_cestinho_novo", {"paws": 3, "score": 1700, "missing": 0, "level": 5, "played_level": 4, "level_up": true, "new_skins": ["straw", "bucket"]}, 5, 0)
	check(_label("NewBasketName") == "Chapéu de palha", "primeiro cestinho novo")
	check(not (_find("RainResultFrame") as Control).visible, "resultado escondido atrás do cestinho")
	await _press("NewBasketUse")
	await create_timer(0.7).timeout
	check(str(state.call("rain_skin")) == "straw", "Usar escolhe")
	check(_label("NewBasketName") == "Baldinho", "segundo cestinho novo")
	_audit(_find("NewBasketFrame"), "segundo", true)
	await shot("k_cestinho_novo_2")
	await _press("NewBasketLater")
	await create_timer(0.3).timeout
	check(_find("NewBasketFrame") == null and (_find("RainResultFrame") as Control).visible, "fila acabou: volta o resultado")
	check(str(state.call("rain_skin")) == "straw", "Depois não troca")
	check((state.call("rain_skins") as Array).all(func(skin: Dictionary) -> bool: return not bool(skin["new"])), "vistos ao fechar a fila")
	await _end("l_fim_nivel_10", {"paws": 3, "score": 2300, "missing": 0, "level": 10, "played_level": 10}, 10, 0)
	check(_find("ResultLevelBar") == null and _label("ResultLevel") == "Mestre: %d pontos" % int(load("res://scripts/state/yard_rain.gd").call("data").progress.master_score), "nível 10: " + _label("ResultLevel"))
	_play()["rain_master"] = true
	await _end("m_fim_mestre", {"paws": 3, "score": 2600, "missing": 0, "level": 10, "played_level": 10, "master_now": true,
			"new_skins": ["galaxy"], "new_record": true}, 10, 0)
	check(_label("NewBasketName") == "Galáxia", "mestre ganha a Galáxia")
	await _press("NewBasketLater")
	await create_timer(0.4).timeout
	check(_label("ResultLevel") == "Mestre dos petiscos!", "mestre: " + _label("ResultLevel"))
	await shot("n_fim_mestre_resultado")
	host.queue_free()
	host = null
	main.call("set_tabs_hidden", "rain_menu_test", false)
	main.call("set_hud_hidden", "rain_menu_test", false)
	await frames(3)


func _dev() -> void:
	state.call("dev_rain_ready", 7)
	check(int(state.call("yard_rain_level")) == 7 and bool(state.call("yard_open", "catch")), "DEV abre no nível")
	state.call("dev_rain_all_skins")
	check((state.call("rain_skins") as Array).all(func(skin: Dictionary) -> bool: return bool(skin.owned)), "DEV dá todos os cestinhos")
	var before := str(state.call("rain_challenge").kind)
	state.call("dev_rain_new_challenge")
	check(str(state.call("rain_challenge").kind) != before, "DEV troca o desafio")
	var box := VBoxContainer.new()
	root.add_child(box)
	(load("res://scripts/ui/dev_panel.gd") as GDScript).call("_park", box)
	await frames(2)
	var found: Array[String] = []
	for node: Node in box.find_children("*", "Button", true, false):
		found.append((node as Button).text)
	check("Ganhar todos os cestinhos" in found and "Novo desafio da Chuva" in found, "botões DEV da Chuva")
	box.queue_free()
