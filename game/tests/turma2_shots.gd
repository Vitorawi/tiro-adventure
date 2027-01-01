extends "res://tests/turma_shots.gd"
## Capturas da turma, parte 2 (Paçoca e Nuvem, ajustes das telas). NÃO é teste de regra: roda SEM --headless, com
## --resolution 360x780 (ou 390x844, 412x915), e grava em build/screenshots/turma2/ (uma resolução por vez).
## Falha (código 1) se algo sair da tela, o alvo tiver menos de 44 px, o texto menos de 12 px ou o botão cobrir o HUD.
##   godot --path game --resolution 360x780 -s res://tests/turma2_shots.gd


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	out = "turma2"
	_shots2.call_deferred()
	create_timer(420.0).timeout.connect(func() -> void:
		push_error("TURMA2 SHOTS: tempo excedido")
		quit(1))


func _boot() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	rules = load("res://scripts/state/leash_rules.gd")
	Motion.reduced = true
	root.get_node("Events").connect("notice_requested", func(kind: String, text: String, _icon: String) -> void: notices.append("%s|%s" % [kind, text]))


## Espera o botão Amigos aparecer na Praça (até 6 s): a troca de mundo termina a viagem antes de montar a barra.
func _wait_button() -> Control:
	for i in 24:
		var button := main.find_child("FriendsButton", true, false) as Control
		if button != null and button.is_visible_in_tree():
			return button
		await create_timer(0.25).timeout
	return null


func _park(look: String = "") -> void:
	main.call("_on_world_requested", "park", look)
	await create_timer(1.6).timeout
	_quiet()
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(4)


## Foto logo depois de arrumar a rolagem (a lista de Missões refaz a cada segundo e volta ao topo).
func _shot_now(name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(dir)
	var image := root.get_texture().get_image()
	image.save_png(dir.path_join("%s_%dx%d.png" % [name, image.get_width(), image.get_height()]))


func _close() -> void:
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(5)


func _shots2() -> void:
	_boot()
	_fresh()
	_gifts("pipoca", 5)
	_gifts("fred", 3)
	_progress().claimed_quests["park_treat"] = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	# 1. A Paçoca chega: aviso dourado e ela anda na Praça.
	notices.clear()
	state.call("_changed")
	await _park()
	_inventory().add(str(state.call("friend_like_item", "pipoca")), 1)
	state.call("give_friend", "pipoca")
	await create_timer(0.9).timeout
	await _shot("a0_aviso_trouxe_uma_amiga")
	await _park("look:friend:pacoca")
	check("pacoca" in state.call("friends_present"), "a Paçoca está na Praça")
	await _wait_button()
	_audit("a")
	await _shot("a_praca_pacoca_andando")
	# 2. Tela com 4 conhecidos + os "???" dos dois que ainda vêm.
	for id: String in ["mel", "bolota"]:
		_progress().stats["friend_met:" + id] = 1
	_gifts("mel", 3)
	_gifts("bolota", 1)
	state.call("_changed")
	(load("res://scripts/ui/friends_ui.gd") as GDScript).call("open")
	await create_timer(1.0).timeout
	_audit("b")
	await _shot("b_tela_4_e_interrogacoes")
	var scroll_b := main.find_child("FrameScroll", true, false) as ScrollContainer
	if scroll_b != null:
		scroll_b.scroll_vertical = 2000
		await create_timer(0.5).timeout
		await _shot("b2_interrogacoes_no_fim")
	await _close()
	# 3. O Nuvem chega depois do Fred ♥♥♥.
	_progress().stats["friend_met:pacoca"] = 1
	_gifts("pacoca", 2)
	_gifts("fred", 6)
	state.call("_changed")
	await _park("look:friend:nuvem")
	await _shot("c_praca_nuvem_andando")
	# 4. Tela com os seis.
	_progress().stats["friend_met:nuvem"] = 1
	_gifts("nuvem", 1)
	_inventory().add(str(state.call("friend_like_item", "pacoca")), 1)
	state.call("_changed")
	(load("res://scripts/ui/friends_ui.gd") as GDScript).call("open")
	await create_timer(1.0).timeout
	_audit("d")
	await _shot("d_tela_com_os_seis")
	var scroll := main.find_child("FrameScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = 2000
		await create_timer(0.5).timeout
		await _shot("d2_tela_com_os_seis_fim")
	await _close()
	# 5. Bandeja nova ao tocar no cachorro (Paçoca: Dar + Brincar; Nuvem: Cozinhar).
	_inventory().counts.clear()
	_advance(3.0 * 3600.0 + 60.0)
	state.call("_changed")
	var visitor: String = state.call("friends_present").back()
	await _park("look:friend:" + visitor)
	(load("res://scripts/ui/friend_ui.gd") as GDScript).call("open", visitor)
	await create_timer(1.0).timeout
	await _shot("e_bandeja_%s_cozinhar" % visitor)
	await _close()
	_inventory().add(str(state.call("friend_like_item", visitor)), 1)
	state.call("_changed")
	await _park("look:friend:" + visitor)
	(load("res://scripts/ui/friend_ui.gd") as GDScript).call("open", visitor)
	await create_timer(1.0).timeout
	await _shot("e2_bandeja_%s_dar" % visitor)
	await _close()
	# 6. Fogão num prato desconhecido com ingrediente faltando.
	_gifts("pipoca", 7)  # volta à 2ª vontade (os corações só sobem: a Paçoca continua apresentada)
	_inventory().add("apple", 1)
	state.call("_changed")
	(load("res://scripts/ui/friends_ui.gd") as GDScript).call("cook", "pipoca")
	await create_timer(4.5).timeout
	root.get_node("Events").emit_signal("sheet_close_requested")
	await _shot("f_fogao_ingrediente_faltando")
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("close_current", true)
	await frames(4)
	# 7. Passeio em dupla com cada um.
	_progress().stats["leash_training"] = 1
	_progress().stats["leash_walk:to_park"] = 1
	_progress().stats["leash_walk:park_loop"] = 2
	_gifts("pacoca", 3)
	_gifts("nuvem", 3)
	for buddy: String in ["pacoca", "nuvem"]:
		state.get("dog").needs["energy"] = 100.0
		state.get("dog").updated_at = float(state.get("test_time"))
		print("DBG walk ", buddy, " err=", state.call("leash_walk_error", "park_loop"), " buddy=", state.call("leash_buddy_error", buddy), " hearts=", state.call("friend_hearts", buddy), " courage=", state.call("courage_level"))
		var walk: Object = (load("res://scripts/ui/leash_walk.gd") as GDScript).call("start", "park_loop", buddy)
		await create_timer(4.0).timeout
		await _shot("g_passeio_em_dupla_" + buddy)
		if is_instance_valid(walk):
			walk.call("cancel")
		await frames(6)
	# 8. Bolinha a dois com a Paçoca.
	state.get("dog").needs["energy"] = 100.0
	_progress().stats["leash_training"] = 1
	_inventory().counts.clear()
	_advance(3.0 * 3600.0 + 60.0)
	_inventory().add(str(state.call("friend_like_item", "pacoca")), 1)  # o prato dela a chama para a Praça
	state.call("_changed")
	print("DBG duo ", state.call("play_duo_error", "pacoca"), " present=", state.call("friends_present"))
	(load("res://scripts/ui/yard_play.gd") as GDScript).call("start", "ball", "pacoca")
	await create_timer(2.5).timeout
	await _shot("h_bolinha_a_dois_pacoca")
	var yard: Object = (load("res://scripts/ui/yard_play.gd") as GDScript).get("current")
	if is_instance_valid(yard):
		yard.call("cancel")
	await frames(6)
	# 9. Visita na Casa.
	_gifts("pacoca", 6)
	var since: float = state.get("test_time")
	state.set("test_time", since + 28801.0)
	state.call("update_friend_visits", since)
	for id: String in ["pipoca", "fred", "mel", "bolota", "nuvem"]:  # só a Paçoca visita: confere a escala dela na Casa
		var visit: Dictionary = state.get("friend_state").entry(id).duplicate(true)
		visit["visit_pending"] = false
		state.get("friend_state").friends[id] = visit
	var mine: Dictionary = state.get("friend_state").entry("pacoca").duplicate(true)
	mine["visit_pending"] = true
	state.get("friend_state").friends["pacoca"] = mine
	state.call("_changed")
	main.call("_on_world_requested", "house", "look:friend_visit:pacoca")
	await create_timer(2.0).timeout
	_quiet()
	await _shot("i_visita_na_casa")
	# 10. Linha da Nina em Pessoas.
	main.call("show_screen", &"tasks")
	await create_timer(0.8).timeout
	_quiet()
	var tab := main.find_child("NotebookTab_characters", true, false) as BaseButton
	if tab != null:
		tab.pressed.emit()
		await create_timer(0.8).timeout
	var card := main.find_child("LineCard_turma", true, false) as Control
	check(card != null, "a linha da turma aparece em Pessoas")
	if card != null:
		var holder: Node = card.get_parent()
		while holder != null and not (holder is ScrollContainer):
			holder = holder.get_parent()
		if holder != null:
			(holder as ScrollContainer).ensure_control_visible(card)
			await create_timer(0.5).timeout
	await _shot("j_linha_da_nina")
	var screen_node := main.find_child("TasksScreen", true, false)
	print("DBG tasks=", screen_node)
	if screen_node != null:
		screen_node.call("choose_line", "turma")
		await create_timer(0.8).timeout
		var detail := main.find_child("LineDetail_turma", true, false) as Control
		check(detail != null, "o detalhe da linha da turma abre")
		var holder2: Node = detail.get_parent() if detail != null else null
		while holder2 != null and not (holder2 is ScrollContainer):
			holder2 = holder2.get_parent()
		print("DBG detail rect=", detail.get_global_rect() if detail != null else "nulo", " holder=", holder2.name if holder2 != null else "nenhum", " sv=", (holder2 as ScrollContainer).scroll_vertical if holder2 != null else -1, " page=", (holder2 as ScrollContainer).get_v_scroll_bar().max_value if holder2 != null else -1)
		if holder2 != null:
			(holder2 as ScrollContainer).ensure_control_visible(detail)
			(holder2 as ScrollContainer).scroll_vertical += 60
		await frames(2)
		await _shot_now("j2_linha_da_nina_detalhe")
	# 11. Turma completa: lenço no Tiro (Dentinhos e adulto) e a foto no Álbum.
	state.set("unlimited_storage", true)
	for id: String in ["pipoca", "fred", "mel", "bolota", "pacoca"]:
		_gifts(id, 6)
	_gifts("nuvem", 5)
	_advance(3.0 * 3600.0 + 60.0)
	state.call("sync_friend_window")
	_inventory().add(str(state.call("friend_like_item", "nuvem")), 1)
	state.call("give_friend", "nuvem")
	for i in 6:
		state.call("_changed")
	state.call("equip", "friends_scarf")
	for phase: String in ["teething", "adult"]:
		state.get("growth").phase = phase
		state.call("_changed")
		main.call("show_screen", &"pet")
		await create_timer(1.5).timeout
		_quiet()
		await _shot("k_tiro_lenco_" + phase)
	var album: Script = load("res://scripts/ui/album_screen.gd")
	album.call("open", "friends")
	await create_timer(1.2).timeout
	_quiet()
	await _shot("l_album_amigos")
	album.call("open", "a_whole_turma")
	await create_timer(1.2).timeout
	await _shot("l2_foto_da_turma")
	print("TURMA2 SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
