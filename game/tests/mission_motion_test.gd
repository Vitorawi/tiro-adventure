extends SceneTree
## O caminho e o prêmio (M3), quadro a quadro: entre o meio e a faixa há sempre uma pessoa, nunca duas; os prêmios pagam
## uma vez; as moedas batem no fim; tocar em tudo ou trocar de aba no meio não trava nem deixa nada pela metade.

var failures := 0
var state: Node
var main: Control
var strip: Control
var page: Control
var fx: Control
var dance: Node
var order := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("MOVIMENTO: " + message)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", false)
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_jump_to_chapter(4)
	state.dev_set_phase("puppy")
	state.finish_food_lesson()
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[lesson.id] = {"done": true}
	for phase: String in state.growth.ceremonies:
		state.growth.ceremonies[phase].seen = true
	for npc: String in root.get_node("Database").npcs:
		state.progress.seen["npc_intro:" + npc] = true
	state.set("coins", 100)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.8)
	strip = main.find_child("NextStep", true, false)
	fx = load("res://scripts/ui/mission_fx.gd").call("of", main)
	dance = load("res://scripts/ui/mission_dance.gd").call("of", main)
	await show(&"tasks")  # a tela nasce na primeira visita
	var only := ""
	for argument: String in OS.get_cmdline_user_args():
		only = argument.trim_prefix("--only=") if argument.begins_with("--only=") else only
	for case: Callable in [_way, _strip_one, _strip_many, _page_many, _box, _cut, _hurry, _fill]:
		if only != "" and not str(case.get_method()).trim_prefix("_") in only.split(","):
			continue
		await calm()
		await case.call()
		print("mission_motion_test: ", case.get_method(), " ok" if failures == 0 else " (falhas até aqui: %d)" % failures)
	main.queue_free()
	await wait(0.1)
	print("mission_motion_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


# --- ajudas ----------------------------------------------------------------------------

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shell() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		main.get(member).hide()


## Fecha o painel que o Ir abriu no lugar (fogão, banca, bandeja): com ele aberto a faixa não aparece.
func close_panels() -> void:
	for script: String in ["cook_panel", "frame_panel"]:
		(load("res://scripts/ui/%s.gd" % script) as GDScript).call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	for room: Node in main.find_children("*", "RoomView", true, false):
		room.call("close_tray")
	var dock: Object = (load("res://scripts/ui/farm_dock.gd") as GDScript).call("current")
	if dock != null:
		dock.call("close")


func calm() -> void:
	shell()
	close_panels()
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()
	for entry: Dictionary in load("res://scripts/ui/quest_board.gd").call("requests"):
		state.progress.seen["talk:" + str(entry.key)] = true
	state._changed()
	await wait(0.5)


func show(screen: StringName) -> void:
	shell()
	if screen == &"map":
		root.get_node("Events").world_requested.emit("farm", "")
		await wait(2.0)
	else:
		main.call("show_screen", screen)
		await wait(1.2)
	page = main.find_child("MissionPage", true, false)


func prize(npc: String, rewards: Dictionary, bone: bool = false) -> void:
	order += 1
	state._queue_prize({"id": "mov:%d" % order, "npc": npc, "bone": bone, "main": "x" if bone else "",
		"chapter": state.progress.chapter_index() if bone else 0, "rewards": rewards})
	state._changed()


func tap_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)


func button_of_strip() -> Vector2:
	return (strip.get("strip").call("button_rect") as Rect2).get_center()


func button_of_page() -> Vector2:
	return (page.find_child("BalloonGo", true, false) as Control).get_global_rect().get_center()


## Quantas pessoas há na tela agora (no meio, voando e na faixa) e onde está a que se vê.
func people() -> Dictionary:
	var found: Array[Rect2] = []
	var person := page.find_child("Person", true, false) as Control
	if person.is_visible_in_tree():
		found.append(person.get_global_rect())
	var box := fx.get_node("FlyingBox") as Control
	if box.visible:
		found.append(box.get_global_rect())
	var who := strip.find_child("StripWho", true, false) as Control
	if who.is_visible_in_tree() and (strip.get("strip").call("speaker_art") as Texture2D) != null:
		found.append(who.get_global_rect())
	return {"count": found.size(), "rect": found[0] if not found.is_empty() else Rect2()}


func look(context: String) -> void:
	print("mission_motion_test: %s: tela %s, faixa %s (vista %s, aviso %s, fala %s), botão %s, quem %s, dança %s" % [context,
		str(main.get("_current_screen")) + str((main.get("_row2_blockers") as Dictionary).keys()), strip.call("state"), strip.is_visible_in_tree(), strip.call("has_notice"), strip.call("has_voice"),
		strip.get("strip").call("button_rect"), strip.get("strip").call("speaker_art") != null, dance.call("playing")])


func at_rest(context: String) -> void:
	check(not bool(dance.call("playing")) and not bool(strip.get("dancing")) and not bool(page.get("dancing")), context + ": a dança acabou")
	var hud := main.get_node("TopBar")
	check(int(hud.get("_coins_held")) == 0, context + ": nenhuma moeda presa")
	check(not (fx.get_node("FlyingBox") as Control).visible, context + ": ninguém no ar")
	check(is_zero_approx(float(main.get("_bar_down"))), context + ": as abas no lugar (%.1f)" % float(main.get("_bar_down")))
	var scene := main.get_node_or_null("MissionBox") as Control
	check(scene == null or not scene.visible, context + ": a caixa grande fechou")
	await wait(0.45)
	check((main.find_child("WorldBar", true, false) as Control).modulate.a > 0.99, context + ": a pílula do mundo voltou")
	for chip: Node in fx.find_children("Prize_*", "Control", true, false):
		check(not (chip as Control).visible, context + ": prêmio esquecido no ar")


func until_rest(limit: float, poke: bool = false) -> float:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < limit * 1000.0:
		var scene := main.get_node_or_null("MissionBox") as Control
		if poke and scene != null and scene.visible:
			tap_at(Vector2(180.0, 500.0))
		if not bool(dance.call("playing")):
			break
		await process_frame
	return (Time.get_ticks_msec() - began) / 1000.0


# --- casos -----------------------------------------------------------------------------

## A ida e a volta: sempre uma pessoa, sem saltos.
func _way() -> void:
	await show(&"pet")
	await show(&"tasks")
	var goes := page.find_child("BalloonGo", true, false) as Control
	check(goes.is_visible_in_tree(), "o pedido tem o Ir")
	for way: String in ["ida", "volta"]:
		look(way)
		var before := people()
		check(int(before.count) == 1, "%s: começa com uma pessoa (%d)" % [way, before.count])
		if way == "ida":
			tap_at(button_of_page())
		else:
			main.call("show_screen", &"tasks")
		var last: Rect2 = before.rect
		var began := Time.get_ticks_msec()
		var clock := began
		while Time.get_ticks_msec() - began < 900:
			await process_frame
			var now := people()
			var passed := maxf(1.0, Time.get_ticks_msec() - clock)
			clock = Time.get_ticks_msec()
			check(int(now.count) == 1, "%s aos %d ms: %d pessoas" % [way, clock - began, now.count])
			var jump := (now.rect as Rect2).get_center().distance_to(last.get_center())
			check(jump < 40.0 + passed * 3.0, "%s aos %d ms: salto de %.0f px em %.0f ms" % [way, clock - began, jump, passed])
			last = now.rect
		check(main.get("_current_screen") == (&"map" if way == "ida" else &"tasks"), "%s: chegou" % way)
		if way == "ida":
			check(strip.is_visible_in_tree() and str(strip.call("state")) == "request", "o pedido está na faixa")
			await wait(1.6)
			close_panels()
			await wait(0.6)
	await at_rest("ida e volta")
	check(goes.is_visible_in_tree() and goes.scale.is_equal_approx(Vector2.ONE), "de volta, o balão inteiro")


## Uma pronta na faixa, tocando em tudo durante a dança.
func _strip_one() -> void:
	await show(&"map")
	prize("bloblo", {"coins": 15, "items": {"egg": 2}}, true)
	await wait(1.4)
	var coins: int = state.coins
	var shown := main.find_child("CoinsLabel", true, false) as Label
	look("uma na faixa")
	tap_at(button_of_strip())
	check(state.coins == coins + 15, "paga no toque")
	var began := Time.get_ticks_msec()
	var before := shown.text
	await wait(0.4)
	check(shown.text == before, "o número só anda quando a moeda chega (%s)" % shown.text)
	while bool(dance.call("playing")) and Time.get_ticks_msec() - began < 9000:
		tap_at(button_of_strip())
		tap_at(Vector2(100.0, 115.0))
		check((main.find_child("WorldBar", true, false) as Control).modulate.a < 0.6 or not _in_air() or Time.get_ticks_msec() - began < 700,
			"prêmio em cima da pílula do mundo")
		await process_frame
	await at_rest("uma na faixa")
	check(state.coins == coins + 15, "tocar em tudo não paga de novo (%d)" % (state.coins - coins))
	check(shown.text.replace(".", "").to_int() == state.coins, "a pílula bate com o jogo (%s de %d)" % [shown.text, state.coins])
	check(main.get("_current_screen") == &"map", "e ninguém saiu do lugar")
	await wait(0.6)
	check(strip.is_visible_in_tree() and str(strip.call("state")) == "request", "depois vem o pedido")


func _in_air() -> bool:
	for chip: Node in fx.find_children("Prize_*", "Control", true, false):
		if (chip as Control).visible and (chip as Control).modulate.a > 0.2:
			return true
	return false


func _strip_many() -> void:
	await show(&"pet")
	prize("bloblo", {"coins": 15}, true)
	prize("lais", {"coins": 40, "items": {"carrot": 3}})
	prize("merchant", {"coins": 10, "items": {"egg": 1}})
	await wait(1.4)
	var coins: int = state.coins
	tap_at(button_of_strip())
	tap_at(button_of_strip())
	var took := await until_rest(10.0)
	check(took > 2.0 and took < 8.0, "três na faixa duram %.1f s" % took)
	await at_rest("três na faixa")
	check(state.coins == coins + 65, "a soma uma vez (%d)" % (state.coins - coins))


func _page_many() -> void:
	await show(&"pet")
	prize("bloblo", {"coins": 15}, true)
	prize("lais", {"coins": 40, "items": {"carrot": 3}})
	prize("merchant", {"coins": 10, "items": {"egg": 1}})
	await show(&"tasks")
	var coins: int = state.coins
	tap_at(button_of_page())
	check(state.coins == coins + 65, "três na tela: paga no toque (%d)" % (state.coins - coins))
	var began := Time.get_ticks_msec()
	while bool(dance.call("playing")) and Time.get_ticks_msec() - began < 10000:
		tap_at(Vector2(180.0, 500.0))
		tap_at(Vector2(80.0, 640.0))
		check(int(people().count) <= 1, "uma pessoa por vez no meio")
		await process_frame
	await at_rest("três na tela")
	check(state.coins == coins + 65, "e uma vez só")
	await wait(1.0)
	var go := page.find_child("BalloonGo", true, false) as Control
	check(go.is_visible_in_tree() and go.modulate.a > 0.99 and go.scale.x > 0.9, "o próximo pedido com o botão inteiro")
	check(int(people().count) == 1 or page.get("_mid") == "tiro", "e alguém no meio")


## O último ossinho traz a caixinha: fecha, espera o toque, abre, mostra e a novidade fica na faixa.
func _box() -> void:
	await show(&"pet")
	var chapter: int = state.progress.chapter_index() + 1
	order += 1
	state._queue_prize({"id": "mov:%d" % order, "npc": "bloblo", "bone": true, "main": "x", "chapter": chapter, "rewards": {"coins": 10}})
	state._queue_prize({"id": "chapter:%d" % chapter, "kind": "chapter", "chapter": chapter, "npc": "bloblo", "rewards": {"coins": 30, "items": {"egg": 2}}})
	state._changed()
	await wait(1.4)
	var coins: int = state.coins
	tap_at(button_of_strip())
	var began := Time.get_ticks_msec()
	var scene: Control = null
	while Time.get_ticks_msec() - began < 9000:
		scene = main.get_node_or_null("MissionBox") as Control
		if scene != null and scene.visible and bool(scene.get("_waiting")):
			break
		await process_frame
	check(scene != null and scene.visible, "a caixinha veio para o meio")
	check(state.coins == coins + 10 and not state.chapter_box().is_empty(), "fechada, ainda não pagou")
	await wait(1.0)
	check(not state.chapter_box().is_empty(), "e espera o toque")
	tap_at(Vector2(60.0, 300.0))
	await process_frame
	check(state.coins == coins + 40 and state.chapter_box().is_empty(), "o toque abre e paga uma vez (%d)" % (state.coins - coins))
	tap_at(Vector2(60.0, 300.0))
	await wait(0.3)
	check(scene.visible, "o toque duplo não fecha o que saiu")
	# Quando o escuro sai, os prêmios ainda estão no ar: nada do quarto volta por baixo deles.
	var over: Array[String] = []
	var chips: Control = dance.get("_tray")
	while bool(dance.call("playing")) and Time.get_ticks_msec() - began < 20000:
		await process_frame
		for chip: Node in chips.find_children("Prize_*", "Control", true, false):
			if (chip as Control).is_visible_in_tree() and (chip as Control).modulate.a > 0.1:
				for id: String in ["AskBubble", "SideColumn"]:
					var under := main.find_child(id, true, false) as Control
					if under.is_visible_in_tree() and under.modulate.a > 0.35 and id not in over:
						over.append(id)
	check(over.is_empty(), "prêmio da caixinha com o quarto à vista embaixo: %s" % str(over))
	await until_rest(8.0)
	await wait(0.6)
	await at_rest("caixinha")
	check(str(strip.call("state")) == "news" and strip.is_visible_in_tree(), "a novidade fica na faixa, com Ir (%s)" % strip.call("state"))


## Trocar de aba no meio, em vários momentos: tudo termina no estado certo.
func _cut() -> void:
	for part: float in [0.05, 0.3, 0.8, 1.6, 2.4]:
		await calm()
		await show(&"pet")
		prize("bloblo", {"coins": 15, "items": {"egg": 1}}, true)
		prize("lais", {"coins": 40})
		await wait(1.3)
		var coins: int = state.coins
		var was: String = strip.call("state")
		tap_at(button_of_strip())
		await wait(part)
		main.call("show_screen", &"tasks")
		await wait(1.0)
		await at_rest("faixa cortada aos %.2f s" % part)
		check(state.coins == coins + 55, "cortada aos %.2f s, pagou uma vez (%d; a faixa era %s)" % [part, state.coins - coins, was])
		var go := page.find_child("BalloonGo", true, false) as Control
		check(go.is_visible_in_tree() and go.modulate.a > 0.99, "faixa cortada aos %.2f s: a tela de Missões inteira" % part)
		await calm()
		await show(&"tasks")
		prize("merchant", {"coins": 7, "items": {"egg": 1}}, true)
		await wait(1.0)
		tap_at(button_of_page())
		await wait(part)
		main.call("show_screen", &"pet")
		await wait(1.0)
		await at_rest("tela cortada aos %.2f s" % part)
		check(strip.is_visible_in_tree() and str(strip.call("state")) != "prize", "tela cortada aos %.2f s: a faixa no lugar" % part)
		await show(&"tasks")
		check(go.is_visible_in_tree() and go.modulate.a > 0.99 and (page.find_child("MissionBalloon", true, false) as Control).visible,
			"tela cortada aos %.2f s: reabre inteira" % part)


## Ir e voltar correndo: ninguém fica invisível, e o botão volta.
func _hurry() -> void:
	for gap: float in [0.05, 0.22, 0.3, 0.45]:
		await calm()
		await show(&"tasks")
		tap_at(button_of_page())
		await wait(gap)
		main.call("show_screen", &"tasks" if main.get("_current_screen") != &"tasks" else &"pet")
		await wait(gap)
		main.call("show_screen", &"map")
		await wait(1.6)
		close_panels()
		await wait(0.6)
		look("ida e volta em %.2f s" % gap)
		await at_rest("ida e volta em %.2f s" % gap)
		var who := strip.find_child("StripWho", true, false) as Control
		check(strip.is_visible_in_tree() and who.visible, "ida e volta em %.2f s: a pessoa na faixa" % gap)
		check((strip.get("strip").call("button_rect") as Rect2).has_area(), "ida e volta em %.2f s: com o botão" % gap)


## O que se colhe entra no pedido da faixa: a conta só anda quando chega.
func _fill() -> void:
	var art := load("res://scripts/ui/quest_art.gd") as GDScript
	var board := load("res://scripts/ui/quest_board.gd") as GDScript
	await show(&"map")
	var item := ""
	for chapter in range(5, 9):
		if item == "":
			state.dev_jump_to_chapter(chapter)
			await calm()
		for request: Dictionary in board.call("requests"):
			for id: String in root.get_node("Database").items:
				if item == "" and art.call("goal", request.steps[request.now].goal) == art.call("item", id):
					item = id
					board.call("follow", request.key)
	check(item != "", "há um pedido de alguma coisa que se colhe ou pega")
	state._changed()
	await wait(0.8)
	var spot: Vector2 = strip.call("wants", item)
	print("mission_motion_test: a faixa quer ", item, " em ", spot)
	check(spot.is_finite() and strip.get_global_rect().has_point(spot), "o próximo desenho por encher está na faixa")
	check(not (strip.call("wants", "week_oat_biscuit" if item != "week_oat_biscuit" else "carrot") as Vector2).is_finite(), "outra coisa vai para a Mochila")
	root.get_node("Events").items_gained.emit({item: 1}, 0, Vector2(180.0, 500.0))
	check(int(strip.get("_air")) == 1, "um no ar")
	state._changed()
	await wait(1.6)
	check(int(strip.get("_air")) == 0, "e chegou")
	board.call("follow", "")
