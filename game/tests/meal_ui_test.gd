extends SceneTree
## Telas do relógio de refeições (primeira semana, E01c): reloginho, balão, folha Hoje, Deixar pronto.
##   godot --headless --path game -s res://tests/meal_ui_test.gd
var _failures: int = 0
var state: Node
var main: Node


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150).timeout.connect(func() -> void: quit(1))


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _words(node: Node) -> String:
	var all := ""
	for label: Label in node.find_children("*", "Label", true, false): all += label.text + "\n"
	return all


## Quanto daquela metade da patinha está pintada (0 ou 1).
func _half(panel: Control, period: String) -> float:
	return float(panel.get("_halves").get(period, 0.0))


## Toca até a conversa acabar.
func _talk(panel: Control) -> void:
	var talk: Control = panel.get("talk")
	for i in 12:
		if not bool(talk.call("running")): return
		talk.call("advance")
		await process_frame


func _at(day: int, hour: int) -> void:
	state.call("dev_week_goto", day)
	state.call("dev_week_hour", hour)
	state.call("update_week")


func _run() -> void:
	state = root.get_node("GameState")
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	if not load("res://scripts/util/build_info.gd").call("is_dev"):
		print("MEAL UI TEST: PASS (pulado fora da versão dev)")
		quit(0)
		return
	state.call("reset")
	state.get("progress").seen["intro"] = true
	load("res://scripts/ui/motion.gd").set("reduced", true)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	var meal_ui: GDScript = load("res://scripts/ui/meal_ui.gd")
	_at(3, 9)
	await create_timer(0.3).timeout
	var clock := main.find_child("MealDay", true, false) as Button
	_check(clock != null and str(clock.get_parent().name) == "RoomThings" and clock.size.x >= 44.0 and clock.size.y >= 44.0, "O comedouro mora no quarto, com alvo de toque")
	_check(main.find_child("MealClock", true, false) == null, "O reloginho antigo saiu")
	var bubble := main.find_child("MealBubble", true, false) as Button
	_at(3, 12)
	await create_timer(0.4).timeout
	_check(str(meal_ui.call("asking_period")) == "sun", "12 h: a comidinha do dia está pedindo")
	_check(bubble != null and bubble.visible, "O balão pede a comidinha")
	_check(str(clock.get_meta("state")) == "asking", "Potinho avisa")
	_check(str(clock.find_child("Disc_sun", true, false).get_meta("state")) == "open", "12 h: o selo mostra o sol pedindo")
	state.get("progress").stats["arrival_box"] = 1  # partida da história nova, com a aula da comida já feita
	state.get("week").food_lesson = true
	# A tela Dia e noite: a primeira vez a Laís explica (sem dar nada), no toque da pessoa.
	meal_ui.call("open_today")
	await create_timer(0.3).timeout
	var panel := main.find_child("TodayPanel", true, false) as Control
	_check(panel != null and bool(panel.call("teaching")), "Nunca viu: a tela se explica")
	_check(not (panel.find_child("Slot_moon", true, false) as Control).is_visible_in_tree() and (panel.find_child("Slot_sun", true, false) as Control).is_visible_in_tree(), "A conversa começa só com o dia")
	await _talk(panel)
	_check(state.get("week").tutorial.get("meal_day", {}).get("done", false) and int(state.get("progress").call("stat", "well_fed_day")) == 0, "Vista uma vez, sem ganhar patinha")
	_check(main.find_child("TodayScreen", true, false) != null, "Rever não fecha a tela")
	var row := panel.find_child("Slot_sun", true, false)
	_check(row != null and str(row.get_meta("state")) == "open", "Dia: aberto")
	var night := panel.find_child("Slot_moon", true, false)
	_check(night != null and str(night.get_meta("state")) == "soon", "A noite ainda vai começar")
	_check(row.find_child("Dream*", true, false) != null and _words(night).contains("Só às 16h"), "Cada lado diz o seu estado: %s / %s" % [_words(row), _words(night)])
	_check(_half(panel, "sun") == 0.0 and _half(panel, "moon") == 0.0, "A patinha do dia ainda vazia")
	_check(panel.find_child("GiveFood", true, false) != null and panel.find_child("StoreCard", true, false) == null, "Com fome: um botão só, Dar comida")
	_check(panel.find_child("GrowthLink", true, false) != null, "A fila das patinhas para crescer")
	(main.find_child("TodayScreen", true, false).find_child("CloseButton", true, false) as Button).pressed.emit()
	await create_timer(0.3).timeout
	meal_ui.call("open_today")
	await create_timer(0.3).timeout
	panel = main.find_child("TodayPanel", true, false) as Control
	_check(not bool(panel.call("teaching")), "Na segunda vez ela não repete")
	(main.find_child("TodayScreen", true, false).find_child("MealHelp", true, false) as Button).pressed.emit()
	await create_timer(0.2).timeout
	_check(bool(panel.call("teaching")), "O ? repete a conversa")
	await _talk(panel)
	(panel.find_child("GiveFood", true, false) as Button).pressed.emit()
	await create_timer(0.5).timeout
	_check(main.find_child("TodayScreen", true, false) == null and bool(main.find_child("PetScreen", true, false).get("_care").call("food_open")), "Dar comida leva à roda de comidas")
	root.get_node("Events").sheet_close_requested.emit()
	# Deixar pronto: com fome a comida vai para ele; com ✓ na metade a refeição vira escolha.
	_at(3, 9)
	state.get("inventory").call("add", "puppy_mash", 1)
	_check(str(state.call("store_meal_error", "puppy_mash")) != "" and not bool(state.call("meal_ask_allowed", "puppy_mash")), "Com fome: sem pergunta, dá agora")
	_at(3, 12)
	_check(bool(state.call("feed", "puppy_mash")), "Comidinha do dia dada")
	_check(str(meal_ui.call("asking_period")) == "" and str(meal_ui.call("fed_text")) == "Barriga cheia!", "Já comeu: não pede e diz que a barriga está cheia")
	state.get("inventory").call("add", "puppy_mash", 1)
	_check(bool(state.call("meal_ask_allowed", "puppy_mash")), "Com ✓ na metade: aparece a pergunta")
	var tray := main.find_child("PetCareTray", true, false)
	if tray == null:
		for node in main.find_children("*", "Control", true, false):
			if node.has_method("open_food_menu"):
				tray = node
				break
	_check(tray != null, "Bandeja de cuidados existe")
	var pet := main.find_child("PetScreen", true, false)
	var feeder: Control = pet.get("feeder")
	feeder.call("offer", "puppy_mash")
	await create_timer(0.3).timeout
	var store := main.find_child("StoreMeal", true, false) as Button
	_check(bool(feeder.call("offering")) and store != null and store.is_visible_in_tree() and store.text == "Guardar", "Plaquinha Guardar na tigela")
	_check(store.size.y >= 44.0 and store.get_global_rect().position.x >= 0.0 and store.get_global_rect().end.x <= root.get_visible_rect().size.x, "Plaquinha dentro da tela: " + str(store.get_global_rect()))
	_check(str(meal_ui.call("target_phrase", state.call("meal_next_target"))) == "a noite", "De dia a comida guardada vai para a noite")
	store.pressed.emit()
	await create_timer(0.6).timeout
	_check(not state.call("stored_meal").is_empty(), "Refeição guardada")
	_check(not store.visible and not bool(feeder.call("offering")), "A plaquinha some depois de guardar")
	_check((feeder.find_child("Cloth_moon", true, false) as Control).visible and not (feeder.find_child("Cloth_sun", true, false) as Control).visible, "Paninho na tigela da lua")
	meal_ui.call("open_today")
	await create_timer(0.3).timeout
	var today := main.find_child("TodayPanel", true, false) as Control
	_check(str(today.find_child("Slot_moon", true, false).get_meta("state")) == "stored" and today.find_child("StoredLabel", true, false) != null, "Mostra a comida guardada para a noite")
	_check(_words(today.find_child("Slot_moon", true, false)).contains("Come às 16h"), "A noite diz quando ele come")
	_check(_half(today, "sun") == 1.0 and _half(today, "moon") == 0.0, "Comeu de dia: meia patinha")
	(today.find_child("CancelStored", true, false) as Button).pressed.emit()
	await create_timer(0.2).timeout
	_check(state.call("stored_meal").is_empty() and str(today.find_child("Slot_moon", true, false).get_meta("state")) == "soon", "Tirar devolve à Mochila e a tela acompanha")
	(today.find_child("StoreNow_puppy_mash", true, false) as Button).pressed.emit()
	await create_timer(0.2).timeout
	_check(not state.call("stored_meal").is_empty(), "Tocar num prato deixa pronto")
	state.call("cancel_stored_meal", "")
	(main.find_child("TodayScreen", true, false).find_child("CloseButton", true, false) as Button).pressed.emit()
	await create_timer(0.3).timeout
	# Os selos e o contorno verde da guia antiga saíram com ela (a roda de comidas tem teste próprio).
	state.get("inventory").call("add", "fish_mash", 1)
	_at(4, 12)
	tray.call("refresh")
	await create_timer(0.3).timeout
	_check(bool(state.call("feed", "fish_mash")), "Dá a refeição")
	tray.call("refresh")
	await create_timer(0.3).timeout
	# Dia completo: só ao vivo e com o jogo aberto; a aula e o relógio fechado não mostram.
	_at(5, 12)
	state.call("feed", "puppy_mash")
	state.get("inventory").call("add", "puppy_mash", 1)
	_at(5, 17)
	main.set("_modal_queue", [] as Array[Callable])
	state.call("feed", "puppy_mash")
	_check(not meal_ui.call("live_paw", 5).is_empty() and not (meal_ui.call("live_paw", 5) as Dictionary).from_bowl, "A patinha de agora é ao vivo")
	_check((main.get("_modal_queue") as Array).is_empty(), "A patinha ao vivo não abre tela (só aviso)")
	var notice: Object = main.get("_notice")
	var texts: Array[String] = [str((notice.get("_current") as Dictionary).get("text", ""))]
	for waiting: Dictionary in notice.get("_queue"): texts.append(str(waiting.get("text", "")))
	_check("Dia completo! +1 patinha" not in texts, "A patinha ao vivo não vira pílula de texto (o aviso é a patinha voando ao potinho)")
	var pot := main.find_child("MealDay", true, false) as Control
	if pot != null and pot.is_visible_in_tree() and not Motion.reduced:
		_check(main.find_child("DayPawFly", true, false) != null, "A patinha ao vivo voa até o potinho do HUD")
	main.set("_modal_queue", [] as Array[Callable])
	# Patinha de um dia fechado (o jogo estava fechado): vazio.
	state.get("week").days["4"] = {"paw": true, "sun": {"on_time": true, "at": 1.0, "item": "puppy_mash"}, "moon": {"on_time": true, "at": 2.0, "item": "puppy_mash", "stored": true}}
	_check((meal_ui.call("live_paw", 4) as Dictionary).is_empty(), "Patinha do jogo fechado não é ao vivo (o Bom dia conta)")
	# Aviso do ✓ ao vivo com a outra metade pendente.
	_at(6, 12)
	state.get("inventory").call("add", "puppy_mash", 2)
	state.call("feed", "puppy_mash")
	_check(str(meal_ui.call("counted_notice", "sun")) == "Comidinha do dia feita", "Aviso da comidinha de dia")
	_at(7, 17)
	state.call("feed", "puppy_mash")
	_check(str(meal_ui.call("counted_notice", "moon")) == "Comidinha da noite feita", "Aviso da comidinha de noite")
	print("MEAL UI TEST: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
