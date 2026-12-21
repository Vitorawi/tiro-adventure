extends "res://tests/friends_club_test.gd"
## Capturas de "A turma da Praça": botão do mapa (com e sem selo), tela Amigos (começo, meio, vontade com estrelas, cartão
## aberto), bandeja do cachorro, fogão aberto no prato conhecido e no desconhecido e a missão em Pessoas. NÃO é teste de
## regra: roda SEM --headless, com --resolution 360x780 (ou 390x844, 412x915), e grava em build/screenshots/turma/.
## Falha (código 1) se algo sair da tela, o alvo tiver menos de 44 px, o texto menos de 12 px ou o botão cobrir o HUD.
##   godot --path game --resolution 360x780 -s res://tests/turma_shots.gd

var out := "turma"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	_shots.call_deferred()
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("TURMA SHOTS: tempo excedido")
		quit(1))


func _shot(name: String) -> void:
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(dir)
	var image := root.get_texture().get_image()
	image.save_png(dir.path_join("%s_%dx%d.png" % [name, image.get_width(), image.get_height()]))


## Mede a tela aberta: dentro da tela, alvos >= 44, texto >= 12, nada sob o HUD.
func _audit(label: String) -> void:
	var view := root.get_visible_rect()
	var panel := main.find_child("FriendsScreen", true, false) as Control
	if panel != null:
		for node: Node in panel.find_children("*", "Control", true, false):
			var control := node as Control
			if not control.is_visible_in_tree():
				continue
			var rect := control.get_global_rect()
			var area := panel.find_child("FrameScroll", true, false) as Control
			if area != null and not area.get_global_rect().encloses(rect.grow(-2.0)):
				continue  # rolado para fora da janela do painel: só mede o que está à vista
			if control is Button and (str(control.name).begins_with("GiveFriend_") or str(control.name).begins_with("CookFriend_")):
				check(rect.size.y >= 44.0 and rect.size.x >= 44.0, "%s: %s com alvo de 44+ (%s)" % [label, control.name, rect.size])
				check(view.encloses(rect.grow(-1.0)), "%s: %s dentro da tela (%s)" % [label, control.name, rect])
			if control is Label and (control as Label).text != "":
				var size_px := (control as Label).get_theme_font_size("font_size")
				check(size_px >= 12, "%s: texto %s com %d px" % [label, str(control.name), size_px])
	var button := main.find_child("FriendsButton", true, false) as Control
	if button != null and button.is_visible_in_tree():
		var rect := button.get_global_rect()
		check(view.encloses(rect.grow(-1.0)) and rect.size.x >= 44.0 and rect.size.y >= 44.0, "%s: botão Amigos dentro da tela e com 44+ (%s)" % [label, rect])
		check(rect.position.y >= 96.0, "%s: o botão não cobre o HUD (%s)" % [label, rect])


func _shots() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	rules = load("res://scripts/state/leash_rules.gd")
	Motion.reduced = true
	_fresh()
	_progress().stats.erase("friend_met:fred")
	_progress().stats.erase("friend_met:mel")
	_progress().stats.erase("friend_met:bolota")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	main.call("_on_world_requested", "park", "")
	await create_timer(1.4).timeout
	_quiet()
	_audit("a")
	await _shot("a_praca_botao_sem_selo")
	_inventory().add(str(state.call("friend_like_item", "pipoca")), 1)
	state.call("_changed")
	await create_timer(0.6).timeout
	_audit("b")
	await _shot("b_praca_botao_com_selo")
	# Tela no começo: só a Pipoca conhecida.
	var friends_button: Control = null
	for i in 20:  # a barra do mapa pode levar um instante a refazer (visto uma vez em 412x915): espera até 5 s
		friends_button = main.find_child("FriendsButton", true, false) as Control
		if friends_button != null and friends_button.is_visible_in_tree():
			break
		await create_timer(0.25).timeout
	check(friends_button != null, "o botão Amigos está na barra")
	if friends_button == null:
		return
	await _tap(friends_button)
	await create_timer(0.9).timeout
	_audit("c")
	await _shot("c_tela_comeco")
	# Cartão aberto: o próximo prêmio.
	await _tap(main.find_child("FriendTap_pipoca", true, false) as Control)
	await create_timer(0.6).timeout
	_audit("d")
	await _shot("d_cartao_aberto")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(4)
	# No meio: Pipoca pode ganhar (Dar), Fred conhecido sem o prato (Cozinhar), Mel com vontade de 2 estrelas (só tem de 1) e
	# o Bolota já ganhou nesta janela (espera).
	for id: String in ["fred", "mel", "bolota"]:
		_progress().stats["friend_met:" + id] = 1
	_gifts("mel", 2)
	_gifts("bolota", 2)
	_inventory().add("dish_biscoito_aveia+maca_1", 1)
	var entry: Dictionary = state.get("friend_state").entry("bolota").duplicate(true)
	entry["last_window"] = state.call("friend_window")
	state.get("friend_state").friends["bolota"] = entry
	state.call("_changed")
	await create_timer(0.8).timeout
	(load("res://scripts/ui/friends_ui.gd") as GDScript).call("open")
	await create_timer(0.9).timeout
	_audit("e")
	await _shot("e_tela_meio_dar_cozinhar_espera")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(4)
	# Vontade com estrelas à vista (3ª vontade da Pipoca e do Fred).
	_gifts("pipoca", 2)
	_gifts("fred", 2)
	state.call("_changed")
	(load("res://scripts/ui/friends_ui.gd") as GDScript).call("open")
	await create_timer(0.9).timeout
	_audit("f")
	await _shot("f_vontade_com_estrelas")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(4)
	# Bandeja ao tocar no cachorro.
	_gifts("pipoca", 0)
	_inventory().add(str(state.call("friend_like_item", "pipoca")), 1)
	state.call("_changed")
	await create_timer(0.6).timeout
	(load("res://scripts/ui/friend_ui.gd") as GDScript).call("open", "pipoca")
	await create_timer(0.9).timeout
	await _shot("g_bandeja_do_cachorro")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(4)
	# Fogão: prato conhecido e desconhecido (a Pipoca com a 2ª vontade: salada de fruta).
	_gifts("pipoca", 1)
	_inventory().add("apple", 1)
	state.call("_changed")
	(load("res://scripts/ui/friends_ui.gd") as GDScript).call("cook", "pipoca")
	await create_timer(4.5).timeout
	root.get_node("Events").emit_signal("sheet_close_requested")
	await _shot("h_fogao_prato_desconhecido")
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("close_current", true)
	state.get("week").dishes["dish:petisco:maca+banana"] = {"stars": 1, "made": 1, "day": 1}
	state.call("_changed")
	await _open_cook("dish:petisco:maca+banana")
	await _shot("i_fogao_prato_conhecido")
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("close_current", true)
	# Missão da turma em Pessoas.
	main.call("show_screen", &"tasks")
	await create_timer(0.8).timeout
	_quiet()
	var tab := main.find_child("NotebookTab_characters", true, false) as BaseButton
	if tab != null:
		tab.pressed.emit()
		await create_timer(0.8).timeout
	await _shot("j_missao_em_pessoas")
	print("TURMA SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
