extends SceneTree
## A tela de crescimento (`GrowthPage`): o que ela mostra em cada fase, o toque nos pedidos, o Dar, o Crescer e as quatro
## conversas da Laís (que esperam o toque da pessoa). Fixtures só no processo isolado do teste.
##   godot --headless --path game -s res://tests/growth_ui_test.gd
var failures := 0
var state: Node
var db: Node
var ui: Script
var guide: Script
var main: Control

func _initialize() -> void:
	_run.call_deferred()
	create_timer(170.0).timeout.connect(func() -> void: quit(1))

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Growth UI: " + message)

func frames(n: int = 6) -> void:
	for i in n: await process_frame

func click_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_final_transform() * at
		root.push_input(event)
	await frames()

func click(node: Control) -> void:
	await click_at(node.get_global_transform_with_canvas() * (node.size * 0.5))

func page() -> Control:
	return main.find_child("GrowthPanel", true, false) as Control

func piece(node_name: String) -> Control:
	var from := main.find_child("GrowthScreen", true, false) as Control  # a página e a barra de baixo
	return from.find_child(node_name, true, false) as Control if from != null else null

func words(node: Node) -> String:
	var all := ""
	for label: Label in node.find_children("*", "Label", true, false): all += label.text + "\n"
	return all

## O que o quadro do alto diz ("Faltam 7 para crescer").
func count_text() -> String:
	return str(piece("GrowthCount").get_meta("text", ""))

func open(select: String = "") -> void:
	ui.call("open", select)
	await frames()

func phase_defs() -> Array:
	return db.get("growth").phases

## Cumpre os pedidos da próxima fase, menos `left`.
func done_all_but(next: String, left: Array) -> void:
	var marks := {}
	for phase: Dictionary in phase_defs():
		if str(phase.id) != next: continue
		for req: Dictionary in phase.requirements:
			if str(req.id) not in left: marks[str(req.id)] = true
	state.get("growth").done = {next: marks}
	state.call("_changed")

func _run() -> void:
	root.size = Vector2i(360, 780)
	root.content_scale_size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	ui = load("res://scripts/ui/growth_ui.gd")
	guide = load("res://scripts/ui/lesson_guide.gd")
	Motion.reduced = true
	state.call("reset")
	state.get("progress").seen.intro = true
	main = load("res://scenes/main/main.tscn").instantiate()
	main.set("_gift_check_pending", true)  # o cartão "Dar ao Tiro" não é assunto deste teste
	root.add_child(main)
	await frames(8)
	for member: String in ["_celebration", "_welcome", "_walk_result"]: main.get(member).hide()
	main.set("_modal_queue", [] as Array[Callable])
	if "--only=lessons" not in OS.get_cmdline_user_args():
		await _every_phase()
		await _touch_and_help()
		await _give_and_grow()
	await _lessons()
	main.queue_free()
	await frames()
	print("GROWTH_UI TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)


# --- Toda fase ------------------------------------------------------------------------------------

func _every_phase() -> void:
	for phase: Dictionary in phase_defs():
		var id := str(phase.id)
		state.call("dev_set_phase", id)
		await open()
		var info: Dictionary = state.call("growth_info")
		check(page() != null and main.find_children("GrowthScreen", "", true, false).size() == 1, "abre a página: " + id)
		check(not (main.get("_hud") as Control).is_visible_in_tree() and not bool(main.get_node("Sheet").call("is_open")), "página inteira, sem o HUD em cima: " + id)
		check(piece("CurrentDog") != null and piece("CloseButton") != null and piece("GrowthHistoryButton") != null, "cena e botões: " + id)
		check((piece("NextSilhouette") != null) == (not info.next.is_empty() or not state.call("silk_info").is_empty()), "o Tiro maior só quando há um próximo: " + id)
		for req: Dictionary in info.requirements:
			if req.type == "given": continue
			var how := str(ui.call("how", req, ui.call("step_view", req)))
			check(how.length() >= 8 and how.length() <= 62, "frase curta de como fazer %s/%s: %s" % [id, req.id, how])
			var tile := piece("GrowthReq_" + str(req.id))
			check(tile != null and tile.size.x >= 44.0 and tile.size.y >= 44.0, "quadradinho %s/%s" % [id, req.id])
			check(tile == null or tile.get_global_rect().end.y <= float(page().get("_bottom")) + 1.0, "sem rolagem: %s/%s acima das abas" % [id, req.id])
			var help: Dictionary = load("res://scripts/ui/task_help.gd").call("describe", "growth_req", str(req.id))
			check(str(help.action) != "" and not help.target.is_empty(), "pedido com ação e destino: %s/%s" % [id, req.id])
		if not info.requirements.is_empty():
			check(count_text().contains("para crescer"), "a placa diz quantos faltam: " + id)
			check(piece("GrowthNextCard") == null, "abre mostrando todos os pedidos, sem escolher um: " + id)
			await click(piece("GrowthReq_" + str(info.requirements[0].id)))
			check(piece("GrowthNextCard") != null and (piece("GrowthNextAction") != null or piece("GrowthNextCard").find_children("GiveGrowth_*", "", true, false).size() == 1), "tocar mostra como fazer, com um botão: " + id)
	(piece("GrowthHistoryButton") as Button).pressed.emit()
	await frames()
	check(main.find_child("GrowthHistory", true, false) != null, "a caderneta abre da página")
	root.get_node("Events").sheet_close_requested.emit()
	await frames()


# --- Toque ----------------------------------------------------------------------------------------

func _touch_and_help() -> void:
	state.call("dev_set_phase", "puppy")
	state.get("growth").phase_dishes = {"papinha:cenoura": {"type": "papinha", "ingredients": ["cenoura"], "meal": true}, "petisco:cenoura": {"type": "petisco", "ingredients": ["cenoura"], "meal": false}}
	done_all_but("teething", ["dishes", "tricks"])
	await open()
	check(count_text().contains("Faltam 2"), "Faltam 2 para crescer")
	check(is_equal_approx(float(page().call("painted")), 10.25 / 12.0), "o próximo Tiro ganha cor com o que já foi feito, e um pouco com o que está no meio")
	check(piece("GrowthReq_key").get_meta("done") and piece("GrowthReq_key").find_child("StepCheck", true, false) != null, "feito = verde com check")
	check(not piece("GrowthReq_dishes").get_meta("done"), "o que falta fica branco")
	await click(piece("GrowthReq_dishes"))
	var card := piece("GrowthNextCard")
	check(str(card.get_meta("step")) == "dishes" and words(card).contains("2/8"), "tocar troca o pedido do cartão: " + words(card))
	check((piece("GrowthNextAction") as Button).get_meta("caption") == "Cozinhar", "o botão diz o que fazer")
	await click(piece("GrowthReq_key"))
	check(words(piece("GrowthNextCard")).contains("Feito!") and piece("GrowthNextAction") == null, "tocar num feito só comemora")
	await click(piece("GrowthReq_dishes"))
	check(str(piece("GrowthNextCard").get_meta("step")) == "dishes", "e volta para o que falta")
	# Um pedido cumprido com a tela aberta se carimba na hora.
	(state.get("growth").done.teething as Dictionary)["tricks"] = true
	state.call("_changed")
	await frames()
	check(piece("GrowthReq_tricks").get_meta("done") and count_text().contains("Falta 1"), "o carimbo entra na mesma tela")
	await click(piece("CloseButton"))
	await frames()
	check(page() == null and (main.get("_hud") as Control).is_visible_in_tree(), "o X fecha e o HUD volta")


# --- Dar e crescer --------------------------------------------------------------------------------

func _give_and_grow() -> void:
	state.call("dev_set_phase", "newborn")
	var original: Array = phase_defs()[1].requirements.duplicate(true)
	phase_defs()[1].requirements = [{"id": "fixture_key", "type": "deliver", "item": "stick", "qty": 2, "label": "Chave de teste", "how": "Dê dois gravetos a ele."}]
	state.get("growth").done = {}
	state.get("inventory").add("stick", 1)
	await open()
	var before: int = state.get("inventory").count("stick")
	await click(piece("GrowthReq_fixture_key"))
	check(piece("GiveGrowth_stick") != null, "com o item na mão o botão é o Dar")
	await click(piece("GiveGrowth_stick"))
	check(state.get("inventory").count("stick") == before - 1 and page() != null, "Dar consome um e a tela fica")
	check(words(piece("GrowthNextCard")).contains("1/2"), "a entrega parcial aparece")
	state.get("inventory").add("stick", 1)
	state.call("_changed")
	var model: GDScript = load("res://scripts/ui/bag_model.gd")
	var acts: Array = model.call("acts", "stick", (model.call("asks") as Dictionary).get("stick", {}))
	check(acts.any(func(act: Dictionary) -> bool: return act.node == "GiveGrowth_stick" and bool(act.green)), "Dar na Mochila")
	load("res://scripts/ui/growth_ui.gd").call("give", "stick")
	await frames()
	if page() == null: await open()
	check(piece("GrowButton") != null and piece("GrowthNextCard") == null, "tudo feito: só o Crescer!")
	check(count_text().contains("Pronto para crescer"), "e a placa avisa")
	check(state.call("deliver_growth", "stick") != "", "entrega repetida não consome")
	await click(piece("GrowButton"))
	check(state.get("growth").phase == "puppy" and main.get("_growth_queued").has("puppy"), "o Crescer! muda a fase e chama a cerimônia")
	phase_defs()[1].requirements = original
	for phase: String in state.get("growth").ceremonies: state.get("growth").ceremonies[phase]["seen"] = true  # a cerimônia tem teste próprio
	main.get("_modal_queue").clear()
	root.get_node("Events").sheet_close_requested.emit()
	await frames()


# --- As conversas ---------------------------------------------------------------------------------

func story_at(step: String) -> void:
	state.get("progress").claimed_quests = {}
	for chapter in range(1, 26):
		for id: String in state.get("progress").call("main_quests", chapter):
			if id == step: return
			state.get("progress").claimed_quests[id] = true

## Toca até o fim e devolve as falas, na ordem.
func talk_through(label: String) -> Array[String]:
	var talk: Control = page().get("talk")
	var lines: Array[String] = []
	while bool(talk.call("running")):
		var index := int(talk.get("index"))
		lines.append(words(talk.get("strip")).strip_edges())
		await click_at(Vector2(180, 330))
		check(int(talk.get("index")) == index, label + ": toque apressado não pula a fala %d" % index)
		await create_timer(3.0).timeout
		check(bool(talk.call("running")) and int(talk.get("index")) == index, label + ": a fala %d espera a pessoa" % index)
		var spot: Rect2 = talk.call("target_rect")
		if spot.has_area():
			await click_at(Vector2(20, 330))
			check(int(talk.get("index")) == index, label + ": aqui só vale tocar onde a mãozinha mostra")
		await click_at(spot.get_center() if spot.has_area() else Vector2(180, 330))
		if lines.size() > 9: break
	return lines

func _lessons() -> void:
	var progress: Object = state.get("progress")
	progress.stats["arrival_box"] = 1
	state.get("week").food_lesson = true
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]: main.get(member).hide()  # nada por cima da página
	main.get("_modal_queue").clear()
	# Primeira aula: o Tiro de hoje, a sombra do maior, os pedidos, o carimbo e só então o Crescer!.
	state.call("dev_set_phase", "newborn")
	done_all_but("puppy", [])
	story_at("lais_growth")
	progress.stats.erase("growth_lesson")
	state.get("week").tutorial.erase("growth_lesson")
	check(str(guide.call("growth_lesson_due")) == "first", "no passo da história a primeira abertura explica")
	await open()
	check(piece("NextSilhouette") == null or not piece("NextSilhouette").is_visible_in_tree(), "começa só com o Tiro de hoje")
	check(piece("GrowButton") == null, "o Crescer! ainda não apareceu")
	var said := await talk_through("primeira aula")
	check(said.size() == 5, "cinco falas curtas (%d)" % said.size())
	check(state.get("week").tutorial.get("growth_lesson", {}).get("done", false) and progress.claimed_quests.has("lais_growth"), "a aula cumpre o passo")
	await frames()
	check(piece("GrowButton") != null, "agora sim o Crescer!")
	root.get_node("Events").sheet_close_requested.emit()
	await frames()
	await open()
	check(not bool(page().call("teaching")), "não repete")
	root.get_node("Events").sheet_close_requested.emit()
	await frames()
	# A lista nova do Filhotinho: a pessoa toca num pedido.
	state.call("dev_set_phase", "puppy")
	progress.seen.erase("ui:growth_list")
	await open()
	check(str(page().get("lesson")) == "list", "Filhotinho: a lista nova é apresentada")
	said = await talk_through("lista nova")
	check(said.size() == 4 and progress.seen.has("ui:growth_list"), "quatro falas, uma vez só")
	root.get_node("Events").sheet_close_requested.emit()
	await frames()
