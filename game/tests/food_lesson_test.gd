extends SceneTree
## F02 Parte B do "Novo fluxo": lição do painel de crescimento, aula da comida nas três faixas de hora (a primeira patinha
## é garantida), cartela de patinhas, Boa noite do dia 1 e Bom dia do dia 2 (registrados sem cartão), lanche,
## fome, "?" e a página do Manual. Joga pelas ações reais; os cartões saem da casca.
##   godot --headless --path game -s res://tests/food_lesson_test.gd
var failures := 0
var state: Node
var db: Node
var main: Control
var quest_id := ""


func _initialize() -> void:
	_run.call_deferred()
	create_timer(260).timeout.connect(func() -> void:
		push_error("FOOD LESSON: tempo esgotado")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FOOD LESSON: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func node(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func shown(node_name: String) -> bool:
	var control := node(node_name)
	return control != null and control.is_visible_in_tree()


## Algum nÃ³ com esse nome estÃ¡ na tela (o painel Crescer tem um detalhe por passo, todos com os mesmos nomes).
func any_shown(node_name: String) -> bool:
	for found: Node in main.find_children(node_name, "Control", true, false):
		if (found as Control).is_visible_in_tree():
			return true
	return false


func at(day: int, hour: int) -> void:
	state.call("dev_week_goto", day)
	state.call("dev_week_hour", hour)
	state.call("update_week")


func guide() -> Node:
	return main.find_child("LessonGuide", true, false)


func guide_text() -> String:
	return str(guide().get("_text"))


## A frase que está na faixa do topo ("" = nenhuma).
func voice() -> String:
	return str(main.get("_hud").next_step.get("_voice").get("text", ""))


## Nada escurece, sem "Pular" nem "Entendi", e a frase em um lugar só.
func clean(label: String) -> void:
	check(main.find_children("Veil_*", "ColorRect", true, false).is_empty(), label + "sem véu")
	check(["LessonSkip", "LessonNext", "TutorialSkip", "TutorialAccept"].all(func(id: String) -> bool: return node(id) == null), label + "sem Pular nem Entendi")
	check((voice() == guide_text()) != shown("LessonHint"), label + "a fala na faixa ou no balãozinho (%s / %s)" % [voice(), shown("LessonHint")])


## Espera `seconds` de relógio de teste.
func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Save novo na caixinha, com o passo da aula preso ao passo atual (`welcome`), a mochila com uma papinha e o relógio na hora.
func fresh(hour: int, with_meal: bool, phase: String = "puppy") -> void:
	if main != null:
		main.queue_free()
		main = null
		await frames(2)
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.week.tutorial["arrival"] = {"done": true}
	load("res://tests/helpers/strip_player.gd").calma(state)  # sem prêmio esperando na faixa, as aulas não têm por que aguardar
	state.inventory.remove("puppy_mash", state.inventory.count("puppy_mash"))  # a papinha só quando o caso pede
	state.growth.phase = phase
	state.progress.seen["ui:growth_list"] = true  # a lista nova do Filhotinho tem teste próprio
	state.inventory.remove("puppy_mash", state.inventory.count("puppy_mash"))  # a da caixinha: aqui quem põe comida é o teste
	quest_id = str(state.progress.current_main_quest())
	db.week_story.food_lesson["quest"] = quest_id
	at(1 if hour >= 6 else 2, hour)  # madrugada (3h) é a lua do dia anterior do Tiro
	if with_meal:
		state.inventory.add("puppy_mash", 1)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await wait(0.8)


func dismiss_cards() -> void:
	for card_name: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var layer: Variant = main.get(card_name)
		if layer is CanvasItem and (layer as CanvasItem).visible:
			(layer as CanvasItem).hide()
		elif layer is CanvasLayer and (layer as CanvasLayer).visible:
			(layer as CanvasLayer).hide()


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	Motion.reduced = true
	var original_quest: String = str(db.week_story.food_lesson.quest)

	_data_and_rules()
	await fresh(12, false)
	check(not shown("MealDay"), "antes da aula o potinho não aparece")
	check(guide() != null and str(guide().get("kind")) == "", "sem comida na Mochila a aula não começa")
	check(not state.food_lesson_startable(), "sem refeição na Mochila a aula não começa")
	state.inventory.add("puppy_mash", 1)
	check(state.food_lesson_startable(), "com o passo da aula e uma refeição, ela pode começar")

	for hour: int in [10, 22, 3]:
		await _lesson(hour)

	await _new_lessons()
	await _evening_and_morning()
	await _hunger_snack_review()
	db.week_story.food_lesson["quest"] = original_quest
	check(db.quests.has(original_quest), "a aula está presa a um passo que existe (%s)" % original_quest)
	print("FOOD LESSON TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures else 0)


# --- Regras sem tela ---------------------------------------------------------------------------

func _data_and_rules() -> void:
	var story: Dictionary = db.week_story.food_lesson
	check(str(story.feed) != "" and str(story.bowls) != "", "duas falas antes da tela Dia e noite")
	for half: String in ["sun", "moon"]:
		var talk: Dictionary = db.week_story.day_lesson[half]
		check(["first", "first_done", "other", "clock", "paw", "gift", "why"].all(func(key: String) -> bool: return str(talk.get(key, "")).length() in range(8, 56)), "falas curtas da conversa (%s)" % half)
	check(not story.has("branch") and not state.has_method("food_lesson_branch"), "saíram as três versões por hora")
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	for row: Array in [[12, "sun"], [6, "sun"], [15, "sun"], [16, "moon"], [23, "moon"], [2, "moon"], [5, "moon"]]:
		at(1, int(row[0]))
		check(str(state.call("meal_period_now")) == row[1], "metade às %dh = %s" % [row[0], row[1]])
	# A primeira patinha é garantida a qualquer hora, uma vez só.
	for hour: int in [3, 9, 12, 16, 23]:
		state.call("reset")
		state.call("finish_week_arrival")
		state.call("finish_home_tour")
		at(1, hour)
		check(state.grant_lesson_paw("puppy_mash"), "patinha da aula às %dh" % hour)
		check(not state.grant_lesson_paw("puppy_mash"), "a patinha da aula não repete (%dh)" % hour)
		check(state.well_fed_days() == 1 and state.progress.stat("well_fed_day") == 1, "uma patinha contada (%dh)" % hour)
		var stamps: Array = state.paw_stamps()
		check(stamps.size() == 1 and stamps[0].kind == "paw" and stamps[0].arrival and stamps[0].item == "puppy_mash", "carimbo do dia da chegada (%dh)" % hour)
	# Refeição na hora registra a patinha por baixo; a aula só completa.
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	at(1, 9)
	state.inventory.add("puppy_mash", 1)
	check(state.feed("puppy_mash") and not state.meal_info().paw, "antes da aula a papinha não registra ✓")
	state.set_food_lesson_step(3)
	state.inventory.add("puppy_mash", 1)
	check(state.feed("puppy_mash") and state.meal_info().paw, "com a aula rodando: uma papinha já vale a patinha do dia da chegada")
	check(not state.grant_lesson_paw("puppy_mash") and state.well_fed_days() == 1, "a aula não duplica a patinha do dia da chegada")
	# Cartela: dia sem patinha vira carimbo tracejado vazio, sem consumir o espaço da patinha.
	state.week.days["2"] = {"missed": true}
	var stamps2: Array = state.paw_stamps()
	check(stamps2.size() == 2 and stamps2[1].kind == "missed", "dia sem patinha é um carimbo vazio")
	state.week.days.erase("2")
	# Próxima refeição: de dia sem ✓ pede a comidinha; com ✓ falta a da noite.
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	at(1, 9)
	var next: Dictionary = state.next_meal_in()
	check(next.period == "sun" and next.open and int(next.seconds) == 0, "9h sem ✓: a comidinha do dia está aberta (%s)" % [next])
	state.dev_week_meal("sun")
	next = state.next_meal_in()
	check(next.period == "moon" and not next.open and int(next.seconds) >= 7 * 3600 - 120 and int(next.seconds) <= 7 * 3600 + 60, "9h com ✓: a noite em 7 h (%s)" % [next])
	state.week.food_lesson = true
	at(1, 16)
	next = state.next_meal_in()
	check(next.period == "moon" and next.open, "16h sem ✓: a comidinha da noite está aberta")
	state.dev_week_meal("moon")
	check(state.next_meal_in().period == "sun" and not state.next_meal_in().open, "noite com ✓: amanhã cedo tem mais")
	var deal: Dictionary = state.first_deal_when()
	check(deal.when == "amanhã" and int(deal.hour) == 6, "o primeiro combinado começa amanhã às 6h")
	# O passo real da aula: só vira a vez dele depois da chegada e com refeição na Mochila.
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	var real_quest := str(db.week_story.food_lesson.quest)
	check(not state.food_lesson_startable(), "no começo (caixinha) a aula não começa")
	var guard := 0
	while str(state.progress.current_main_quest()) != real_quest and str(state.progress.current_main_quest()) != "" and guard < 80:
		state.progress.claimed_quests[str(state.progress.current_main_quest())] = true
		guard += 1
	state.inventory.add("puppy_mash", 1)
	check(str(state.progress.current_main_quest()) == real_quest and state.food_lesson_startable(), "no passo %s e com a papinha, a aula pode começar" % real_quest)
	state.progress.claimed_quests[real_quest] = true
	check(not state.food_lesson_startable() and state.food_lesson_done(), "pegar o passo encerra a aula (saves que já passaram dele)")
	# Tiro não dorme sozinho com o passo da comida ativo (consulta da Parte A).
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	while str(state.progress.current_main_quest()) != real_quest and str(state.progress.current_main_quest()) != "" and guard < 160:
		state.progress.claimed_quests[str(state.progress.current_main_quest())] = true
		guard += 1
	check(state.food_step_active() and not state.auto_sleep_allowed(), "o passo da comida está ativo: não dorme sozinho")


# --- A aula, toque a toque --------------------------------------------------------------------

func _lesson(hour: int) -> void:
	await fresh(hour, true)
	var label := "(%dh) " % hour
	check(guide() != null and str(guide().get("kind")) == "food" and int(guide().get("beat")) == 1, label + "a aula começa no toque 1")
	check(state.food_lesson_running() and shown("MealDay"), label + "o potinho aparece na aula")
	check(guide().visible and voice() == guide_text(), label + "a fala na faixa")
	clean(label)
	check(guide_text() == "Leve a papinha até a boquinha dele.", label + "fala 1: " + guide_text())
	check(not state.food_lesson_done() and state.progress.stat("feed") == 0, label + "nada de patinha antes de dar a papinha")
	check(state.dog.get_need("hunger", state.now()) <= 25.0, label + "o Tiro começa com fome (Barriga %d)" % int(state.dog.get_need("hunger", state.now())))
	var expected_half: String = "sun" if hour >= 6 and hour < 16 else "moon"
	check(str(state.meal_period_now()) == expected_half, label + "a metade é " + expected_half)
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var hud_bottom: float = 128.0
	check(guide().get("_target").position.y >= 0.0 and (guide().get("_target") as Rect2).has_area(), label + "a mão tem alvo")
	# Toque 1: arrastar a papinha (a aula abre o cardápio). Só se arrasta.
	await wait(0.8)
	check(shown("Care_puppy_mash"), label + "toque 1: a papinha no cardápio")
	var hand := node("TutorialHand")
	check(hand != null and hand.visible, label + "a mao do arrasto aparece (visivel=%s pos=%s)" % [hand.visible if hand else false, hand.global_position if hand else Vector2.ZERO])
	check(not state.meal_info().paw, label + "ainda sem patinha")
	check(state.feed("puppy_mash"), label + "dar a papinha")
	await wait(0.3)
	check(int(guide().get("beat")) == 1 and not guide().visible, label + "enquanto ele come, nada aparece")
	for i in 40:  # a conversa só vem quando ele termina
		if int(guide().get("beat")) == 2: break
		await wait(0.25)
	await wait(0.2)
	# Toque 2: a Laís convida para as tigelas; a tela Dia e noite conta o resto, fala por fala.
	check(int(guide().get("beat")) == 2 and guide_text() == str(db.week_story.food_lesson.bowls), label + "depois de comer, as tigelas: " + guide_text())
	check(voice() == guide_text(), label + "na faixa")
	clean(label)
	check((guide().get("_target") as Rect2).intersects(node("MealDay").get_global_rect()), label + "a mão aponta as tigelas")
	(node("MealDay") as Button).pressed.emit()
	await wait(0.4)
	var page := node("TodayPanel")
	check(page != null and str(page.get("lesson")) == "first" and bool(page.call("teaching")), label + "a tela abre explicando")
	check(not guide().visible, label + "o guia dá lugar à conversa")
	var other: String = "moon" if expected_half == "sun" else "sun"
	check(page.find_child("Slot_" + expected_half, true, false).visible and not page.find_child("Slot_" + other, true, false).visible, label + "começa pela metade de agora")
	check(not page.find_child("DaySheet", true, false).visible, label + "sem a folha: uma coisa por vez")
	var talk: Control = page.get("talk")
	var count := 0
	while bool(talk.call("running")) and count < 12:
		var index := int(talk.get("index"))
		await wait(0.3)
		check(bool(talk.call("running")) and int(talk.get("index")) == index, label + "a fala %d espera a pessoa" % index)
		talk.call("advance")
		count += 1
	check(count == 6, label + "seis falas curtas (%d)" % count)
	check(bool(state.meal_info().paw) and state.progress.stat("well_fed_day") == 1, label + "a primeira patinha é garantida a qualquer hora")
	check(main.find_child("DayComplete", true, false) == null, label + "sem o cartão Dia completo!")
	await wait(0.4)
	check(state.food_lesson_done() and state.week.food_lesson and str(guide().get("kind")) == "", label + "a aula termina")
	check(node("TodayScreen") == null and shown("MealDay"), label + "a tela fecha e a história continua")
	check(not state.dog.sleeping, label + "a aula não manda mais dormir, a qualquer hora")


# --- Lições novas: potinho, tigela e sobremesa (cada uma dispara uma vez) ------------------------------

func _new_lessons() -> void:
	await fresh(12, true)
	for lesson: Dictionary in db.week_tutorials:
		if str(lesson.id) not in ["meal_day", "bowl"]:
			state.week.tutorial[str(lesson.id)] = {"done": true}  # só as lições novas estão em jogo
	state.finish_food_lesson()
	state.progress.claimed_quests["first_meal"] = true  # as duas lições ficam presas ao passo da aula (`after_quest`)
	state.inventory.add("puppy_mash", 4)
	var week_tutorial := main.find_child("WeekTutorial", true, false)
	state.week.tutorial["meal_day"] = {"done": true}
	# Primeira sobremesa: a metade já tem ✓.
	var toasts: Array[String] = []
	var catcher := func(text: String) -> void: toasts.append(text)
	root.get_node("Events").tiro_said.connect(catcher)
	state.feed("puppy_mash")
	state.feed("puppy_mash")
	check(toasts.any(func(x: String) -> bool: return x.begins_with("Sobremesa!")), "a sobremesa avisa que não vale patinha (%s)" % [toasts])
	root.get_node("Events").tiro_said.disconnect(catcher)
	# Tigela: a mão vai no botão verde da pergunta, uma vez só.
	var feeder: Control = main.find_child("PetScreen", true, false).get("feeder")
	load("res://tests/helpers/strip_player.gd").calma(state)  # prêmio à vista segura as lições por 8 s
	dismiss_cards()
	main.set("_modal_queue", [] as Array[Callable])
	feeder.call("offer", "puppy_mash")
	await wait(7.0)  # ele acabou de comer: a lição espera a animação
	check(shown("StoreMeal") and str(week_tutorial.get("active")) == "bowl", "a lição da tigela aponta o Guardar (%s)" % str(week_tutorial.get("active")))
	check((week_tutorial.get("_anchor_rect") as Rect2).intersects(node("StoreMeal").get_global_rect()), "a mão está na plaquinha")
	(node("StoreMeal") as Button).pressed.emit()
	await wait(0.8)
	check(state.week.tutorial.get("bowl", {}).get("done", false) and state.progress.stat("meal_stored") == 1, "guardar conclui a lição da tigela")
	state.cancel_stored_meal("")
	feeder.call("offer", "puppy_mash")
	await wait(1.4)
	check(not (week_tutorial.visible and str(week_tutorial.get("active")) == "bowl"), "a lição da tigela não volta")
	root.get_node("Events").sheet_close_requested.emit()
	await wait(0.4)


# --- Boa noite do dia 1 e Bom dia do dia 2 -------------------------------------------------------

func _evening_and_morning() -> void:
	await fresh(15, true)
	db.week_story.food_lesson["quest"] = "lais_photo"
	state.week.food_lesson = true
	state.progress.claimed_quests["lais_bed"] = true  # fim da casa (Ato 1)
	state.grant_lesson_paw("puppy_mash")
	state.inventory.add("puppy_mash", 2)
	at(1, 23)
	var night: Array = state.week_card_candidates().filter(func(c: Dictionary) -> bool: return c.kind == "night")
	check(night.size() == 1, "Boa noite do dia 1 disponível à noite")
	var report: Dictionary = state.take_week_card(night[0])
	check(report.arrival and report.first_night and report.deal.when == "amanhã" and int(report.deal.hour) == 6, "combinado: começa amanhã, de dia (6h)")
	check(not report.has("reminder_offer"), "sem oferta de aviso")
	var report_again: Dictionary = state.take_week_card({"kind": "night", "day": 1, "civil": int(night[0].civil)})
	check(report_again.is_empty(), "a noite não se repete")
	await wait(0.5)
	check(not main.get("_celebration").visible, "Boa noite do dia 1: nada na tela")
	# Bom dia do dia 2: o combinado de verdade e a dica da tampinha.
	at(2, 9)
	var morning: Array = state.week_card_candidates().filter(func(c: Dictionary) -> bool: return c.kind == "morning")
	check(morning.size() == 1, "Bom dia do dia 2")
	var morning_report: Dictionary = state.take_week_card(morning[0])
	check(morning_report.first_day and morning_report.before_lunch and not morning_report.has("offer") and not morning_report.has("still_weak"), "primeiro dia de verdade, de manhã")
	await wait(0.5)
	check(not main.get("_celebration").visible, "Bom dia: nenhum cartão")
	# De dia sem ✓ a comida vai para ele; com ✓ dá para deixar a da noite na tigela da folha Hoje.
	state.inventory.add("puppy_mash", 1)
	check(state.store_meal_error("puppy_mash") == "Ele está com fome: dê agora", "com fome a tigela não aceita")
	check(state.feed("puppy_mash"), "Dá a comidinha do dia")
	await wait(1.0)  # o passo que a comida cumpre se entrega sozinho (e fecha a folha aberta): espera passar
	dismiss_cards()
	state.week.tutorial["meal_day"] = {"done": true}
	load("res://scripts/ui/meal_ui.gd").call("open_today")
	await wait(0.5)
	check(shown("StoreNow_puppy_mash") and shown("PawCard"), "Dia e noite: um toque guarda a papinha")
	var before: int = state.stored_meals().size()
	(node("StoreNow_puppy_mash") as Button).pressed.emit()
	await frames(3)
	check(state.stored_meals().size() == before + 1 and state.stored_meals()[0].period == "moon", "a papinha foi para a noite de hoje")
	check(shown("StoredCard"), "a tigela mostra o que ficou guardado")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(2)
	at(2, 16)
	check(state.served_notes().size() == 1 and state.meals_on_time(2) == 2, "o Tiro comeu sozinho às 16h")
	var served: Dictionary = state.served_notes()[0]
	check(served.period == "moon" and int(served.hour) == 16 and int(served.minute) == 0, "recado: comeu às 16h")
	state.progress.claimed_quests["lais_bed"] = true  # fim da casa (Ato 1)
	state.mark_served_notes_seen()
	check(state.served_notes().is_empty(), "o recado é mostrado uma vez")
	db.week_story.food_lesson["quest"] = quest_id


# --- Fome, lanche, "?" e Manual -----------------------------------------------------------------

func _hunger_snack_review() -> void:
	await fresh(9, false)
	db.week_story.food_lesson["quest"] = "lais_photo"
	state.week.food_lesson = true
	for quest: String in ["welcome", "lais_feed"]:  # depois da aula a Comida já está liberada
		state.progress.claimed_quests[quest] = true
	at(2, 9)
	main.call("show_screen", &"pet")
	await wait(0.5)
	check(shown("MealBubble"), "de dia sem ✓ o balão pede comida")
	at(2, 12)
	await wait(0.5)
	check(str(root.get_node("Database").call("item_name", "puppy_mash")) != "" and shown("MealBubble"), "o balão Hora da comidinha continua")
	state.inventory.add("puppy_mash", 1)
	check(state.feed("puppy_mash"), "comidinha do dia")
	await wait(0.5)
	check(not shown("MealBubble"), "período feito: o balão para de pedir")
	var meal_ui: Script = load("res://scripts/ui/meal_ui.gd")
	check(str(meal_ui.call("fed_text")) == "Barriga cheia!", "tocar nele diz que a barriga está cheia")
	at(2, 19)
	state.inventory.add("puppy_mash", 1)
	state.feed("puppy_mash")
	check(str(meal_ui.call("fed_text")) == "Barriga cheia!", "à noite: amanhã cedo tem mais")
	# Lanche: balão curto na primeira vez, e só nela.
	var toasts: Array[String] = []
	var catcher := func(text: String) -> void: toasts.append(text)
	root.get_node("Events").tiro_said.connect(catcher)
	var snack := ""
	for id: String in ["oat_biscuit", "apple_biscuit", "carrot_snack"]:
		if db.items.has(id) and db.items[id].has("feed"):
			snack = id
			break
	check(snack != "", "há um lanche no jogo para provar")
	state.inventory.add(snack, 2)
	check(state.feed(snack), "dar o primeiro petisco")
	check(toasts.any(func(t: String) -> bool: return t.begins_with("Petisco é lanche")), "balão: lanche não é refeição (%s)" % [toasts])
	toasts.clear()
	check(state.feed(snack), "dar o segundo petisco")
	check(not toasts.any(func(t: String) -> bool: return t.begins_with("Petisco é lanche")), "só na primeira vez")
	root.get_node("Events").tiro_said.disconnect(catcher)
	# "?" da folha Hoje e da linha das patinhas, e a página do Manual.
	state.week.tutorial["meal_day"] = {"done": true}
	load("res://scripts/ui/meal_ui.gd").call("open_today")
	await wait(0.5)
	check(shown("MealHelp"), "a tela Dia e noite tem o ?")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(2)
	load("res://scripts/ui/growth_ui.gd").call("open", "days")
	await wait(0.6)
	check(shown("GrowthReq_days") and str(node("GrowthNextCard").get_meta("step")) == "days", "o crescimento abre no pedido das patinhas")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(2)
	var manual: Control = load("res://scripts/ui/week_tutorial.gd").call("manual_body", {"tutorial": "food"}, func() -> void: pass)
	root.add_child(manual)
	check(manual.find_child("TutorialReview_food", true, false) != null and manual.find_child("MealReview", true, false) != null, "Manual: página Comida e crescimento com o desenho")
	manual.queue_free()
	var lessons: Array = db.week_tutorials
	var ids: Array = lessons.map(func(row: Dictionary) -> String: return str(row.id))
	check(ids.count("food") == 1 and not ids.has("clock") and not ids.has("weak") and bool(lessons[ids.find("food")].get("native", false)),
		"lições do relógio e do dia fraco saíram; a da comida segue nativa (dada pela aula)")
	db.week_story.food_lesson["quest"] = quest_id
