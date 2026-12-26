extends SceneTree
## O mapa vivo de verdade: cinco lugares, toque único, trancados que explicam no balão e viagem com o painel esperando a nuvem.

var failures: int = 0
var main: Control
var worlds: Control
var selector: Control
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("WORLD_SELECTOR: " + message)


func frames() -> void:
	for i in 4: await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames()
	worlds = main.find_child("WorldsScreen", true, false)
	selector = worlds.get_node("%MapView")
	check(root.get_node("Database").get("worlds").keys() == ["house", "farm", "village", "park", "nature"], "lista acompanha abertura: Casa, Sítio, Vila, Praça e Natureza")
	check(selector.z_index > 5 and selector.z_index < 8, "seletor cobre indicadores do mundo e fica abaixo do HUD")
	main.call("_on_tab_pressed", &"map")
	check(not worlds.call("is_map_open"), "Primeira entrada na aba mostra a Casa")
	main.call("_on_tab_pressed", &"map")
	await frames()
	check(worlds.call("is_map_open") and worlds.get_node("%WorldView").visible, "Seletor sobre o mundo visível")
	check(not main.find_child("HudRow2", true, false).visible, "folha de mundos não compete com o próximo passo")
	var nature: Button = worlds.find_child("WorldCard_nature", true, false)
	check(nature.disabled, "Natureza bloqueada no começo")
	var places: Script = load("res://scripts/ui/places.gd")
	var hint: Dictionary = places.call("unlock_hint", "nature")
	check(str(hint.text) == "Pela trilha atrás do mirante da Praça" and hint.icon != null, "Natureza mostra a dica da trilha e um ícone")
	check(places.call("world_error", "farm") == "", "Sítio disponível no dia 1")
	hint = places.call("unlock_hint", "park")
	check(str(hint.text).contains("A primeira coleira"), "park: dica da coleira (%s)" % str(hint.text))
	# Praça e mata: antes do capítulo 12 só aparecem os mundos abertos (Casa e Sítio).
	for world: String in ["village", "park", "nature"]:
		check(not (worlds.find_child("WorldCard_" + world, true, false) as Control).visible, world + " escondida antes do capítulo 12")
	await _check_list("locked")
	# No capítulo 12 entram os trancados: Praça (Passear junto), Vila (capítulo 18) e Natureza (trilha).
	var db_quests: Dictionary = root.get_node("Database").get("quests")
	for id: String in db_quests:
		if db_quests[id].get("kind", "") == "main" and int(db_quests[id].get("chapter", 0)) <= 11:
			state.get("progress").claimed_quests[id] = true
	state.call("_changed")
	worlds.call("show_map")
	await frames()
	var locked_card: Button = worlds.find_child("WorldCard_village", true, false)
	check(locked_card.visible and locked_card.disabled and (locked_card.find_child("WorldLock", true, false) as Control).visible, "village: trancada com cadeado no capítulo 12")
	locked_card.emit_signal("locked_pressed", "village")
	await frames()
	check(_balloon().visible and _words() == "Depois que o Tiro virar Aventureiro", "village: o balão explica (%s)" % _words())
	check(not _go().visible, "village: sem Ir, porque ainda não há o que fazer")
	for world: String in ["park", "nature"]:
		var card: Button = worlds.find_child("WorldCard_" + world, true, false)
		check(card.visible and card.disabled, world + ": visível e trancada até a coleira/trilha")
	state.get("progress").claimed_quests["park_leash"] = true
	state.get("progress").stats["leash_training"] = 1  # a caminhada até a Praça abre a Praça
	state.call("_changed")
	await frames()
	check(not (worlds.find_child("WorldCard_park", true, false) as Button).disabled and (worlds.find_child("WorldCard_nature", true, false) as Button).disabled and locked_card.disabled, "depois do passo 2 só a Praça entra")
	locked_card.emit_signal("locked_pressed", "village")
	await frames()
	check(worlds.get("current_world") == "house" and worlds.call("is_map_open"), "village: lugar fechado não permite viajar")
	(worlds.find_child("WorldCard_nature", true, false) as Node).emit_signal("locked_pressed", "nature")
	await frames()
	check(_balloon().get("world_id") == "nature", "tocar em outro lugar trancado leva o balão para ele")
	await _check_list("chapter12")
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	_hide_modals()
	worlds.call("show_map")
	await frames()
	var farm: Button = worlds.find_child("WorldCard_farm", true, false)
	await _tap(farm.get_global_rect().get_center())
	await frames()
	check(worlds.get("current_world") == "farm" and not worlds.call("is_map_open"), "Um toque real no cartão viaja e fecha")
	if worlds.get("current_world") != "farm":
		main.queue_free()
		await process_frame
		quit(1)
		return
	main.call("_on_tab_pressed", &"pet")
	main.call("_on_tab_pressed", &"map")
	check(worlds.get("current_world") == "farm" and not worlds.call("is_map_open"), "Aba retoma o último mundo da sessão")
	worlds.call("show_map")
	await frames()
	check(farm.get("here") == true and (worlds.find_child("WorldCard_house", true, false) as Node).get("here") == false, "o nome do lugar atual fica dourado")
	await _check_list("open")
	await _tap(selector.global_position + Vector2(selector.size.x / 2.0, 90))
	check(worlds.call("is_map_open"), "toque na paisagem não fecha o mapa")
	(selector.find_child("CloseSelector", true, false) as Button).pressed.emit()
	await frames()
	check(not worlds.call("is_map_open"), "Voltar fecha o mapa")
	check((main.find_child("World_farm", true, false) as Node).is_processing_input(), "Fechar restaura pinça da sala")
	worlds.call("show_map")
	await frames()
	selector.call("_unhandled_key_input", InputEventKey.new())
	check(worlds.call("is_map_open"), "outra tecla não fecha")
	worlds.call("close_map")
	await frames()
	check(not worlds.call("is_map_open"), "a aba também fecha o mapa")
	# O Ir funciona imediato em movimento reduzido, preservando a seta e o atraso do painel.
	root.get_node("Events").emit_signal("world_requested", "village", "market")
	check(worlds.get("current_world") == "village", "Ir troca imediatamente com movimento reduzido")
	await create_timer(1.1).timeout
	var stall: GDScript = load("res://scripts/ui/market_stall.gd")
	check(stall.call("current") != null, "Ir abre a banca após apontar")
	stall.call("close_current")
	root.get_node("Events").emit_signal("sheet_close_requested")
	# Com movimento ligado, a troca só ocorre coberta e o destino espera o final.
	Motion.reduced = false
	root.get_node("Events").emit_signal("world_requested", "farm", "workbench")
	check(worlds.get("current_world") == "village", "Mundo anterior permanece durante a entrada das nuvens")
	await create_timer(0.42).timeout
	check(worlds.get("current_world") == "farm", "Mundo troca sob a nuvem")
	check(not main.get_node("Sheet").call("is_open"), "Painel espera as nuvens")
	var tray_script: Script = load("res://scripts/ui/action_tray.gd")
	check(tray_script.get("current") == null, "Bandeja também espera as nuvens")
	var cover: Control = worlds.find_child("CloudCover", true, false)
	check(main.get_node("TopBar").z_index > cover.z_index and main.get_node("Layout/TabBar").z_index > cover.z_index, "HUD e abas ficam acima da cobertura")
	# Além da viagem/seta, a bandeja espera a câmera levar a estação à área confortável.
	var cook_script: Script = load("res://scripts/ui/cook_panel.gd")
	check(cook_script.call("current") == null, "Painel da estação também espera as nuvens")
	var tray_deadline := Time.get_ticks_msec() + 4000
	while cook_script.call("current") == null and Time.get_ticks_msec() < tray_deadline:
		await process_frame
	var destination_panel: Control = cook_script.call("current")
	check(destination_panel != null and str(destination_panel.get("station_id")) == "workbench" and destination_panel.find_child("Dish_plank", true, false) != null, "Painel da Bancada abre após a viagem, a seta e o enquadramento")
	cook_script.call("close_current", true)
	check(not main.get_node("Sheet").call("is_open"), "Destino de produção dispensa painel grande")
	check(not worlds.find_child("CloudCover", true, false).visible, "Nuvens saem completamente")
	Motion.reduced = true
	# Um pedido novo substitui o destino anterior, sem painel atrasado do mundo antigo.
	root.get_node("Events").emit_signal("sheet_close_requested")
	worlds.call("enter", "village", "market")
	worlds.call("enter", "house", "")
	await create_timer(1.0).timeout
	check(worlds.get("current_world") == "house" and not main.get_node("Sheet").call("is_open"), "Viagem substituída cancela o painel anterior")
	check(tray_script.get("current") == null, "Trocar de mundo fecha a bandeja anterior")
	main.queue_free()
	await process_frame
	Motion.reduced = false
	print("WORLD_SELECTOR TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)


func _tap(point: Vector2) -> void:
	_hide_modals()
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * point
	root.push_input(motion)
	await frames()
	_hide_modals()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_final_transform() * point
		event.global_position = event.position
		root.push_input(event)
		await frames()


func _check_list(phase: String) -> void:
	for viewport: Vector2i in [Vector2i(360, 640), Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = viewport
		await frames()
		var screen := Rect2(Vector2.ZERO, main.size)
		var tabs_top: float = main.get_node("Layout/TabBar").global_position.y
		var cards: Array[Node] = selector.find_children("WorldCard_*", "Button", true, false)
		check(cards.size() == 5, "cinco lugares num mapa só")
		var expected := 2 if phase == "locked" else 5
		var shown: Array[Control] = []
		for card: Control in cards:
			if card.visible:
				shown.append(card)
		check(shown.size() == expected, "%d lugares visíveis na fase %s" % [expected, phase])
		for card: Control in shown:
			var rect := card.get_global_rect()
			check(screen.grow(12.0).encloses(rect) and rect.position.y >= 60.0 and rect.end.y <= tabs_top + 4.0, "lugar inteiro entre o alto e as abas em %s: %s %s" % [viewport, card.name, rect])
			check(rect.size.x >= 64.0 and rect.size.y >= 64.0, "alvo de toque grande")
			for other: Control in shown:
				if other != card:
					check(not other.get_global_rect().has_point(rect.get_center()), "%s: o meio dele é só dele (%s)" % [card.name, other.name])
		for notice: Control in selector.find_children("Notice_*", "Button", true, false):
			if notice.visible:
				check(screen.encloses(notice.get_global_rect().grow(-6.0)), "aviso cabe na tela em %s: %s" % [viewport, notice.name])
		check((selector.find_child("CloseSelector", true, false) as Control).get_global_rect().size.y >= 44.0, "Voltar tem alvo de 44")
		check(selector.find_children("*", "ScrollContainer", true, false).is_empty(), "o mapa inteiro cabe sem rolagem")


func _balloon() -> Control:
	return selector.get("_balloon")


func _words() -> String:
	return str(_balloon().find_child("WorldHint", true, false).get("text"))


func _go() -> Control:
	return _balloon().find_child("WorldGo", true, false)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
