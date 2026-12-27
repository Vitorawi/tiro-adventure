extends SceneTree
## A tela de Missões (M2b) com toque real em 360×780: abrir, trocar de pessoa e de pedido, fala, selos, Ir, Dar,
## Pegar, Pegar tudo, caixinha, novidade, nada aberto, mudança com a tela aberta, toque duplo e tela escondida.

var failures := 0
var state: Node
var events: Node
var db: Node
var board: GDScript
var motion: GDScript
var main: Control
var screen: Control
var page: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error("MISSION PAGE: " + context)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	events = root.get_node("Events")
	db = root.get_node("Database")
	board = load("res://scripts/ui/quest_board.gd")
	motion = load("res://scripts/ui/motion.gd")
	motion.set("reduced", true)
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(6)
	screen = main.find_child("TasksScreen", true, false)
	check(screen.get_child_count() == 0, "a página nasce só quando a aba abre")
	for case: Callable in [_first, _people, _cards, _talk, _slots, _give, _claim, _box, _news, _live, _relay, _outside, _drag_lost, _rush, _rest, _hidden]:
		await case.call()
		board.follow("")
	motion.set("reduced", false)
	main.queue_free()
	await frames(4)
	print("mission_page_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


# --- ajudas ------------------------------------------------------------------------------------------------

func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Deixa o bloqueio de toque duplo passar.
func settle() -> void:
	await wait(0.4)


func quiet() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()
	state._changed()


## A casca sem lições nem cartões em cima: o teste é da aba.
func clear_shell() -> void:
	events.sheet_close_requested.emit()
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		if main.get(member) != null:
			main.get(member).hide()
	for node: Node in main.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script != null and script.resource_path.ends_with("week_tutorial.gd"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
			if node is CanvasLayer or node is CanvasItem:
				node.set("visible", false)


func at_chapter(chapter: int) -> void:
	main.call("show_screen", &"pet")
	await frames()
	state.reset()
	state.dev_jump_to_chapter(chapter - 1)
	if chapter >= 12:
		state.dev_set_phase("teething")
	quiet()
	await frames()
	clear_shell()


func open() -> void:
	clear_shell()
	main.call("show_screen", &"tasks")
	await frames(4)
	page = screen.find_child("MissionPage", true, false)
	await settle()


func close() -> void:
	main.call("show_screen", &"pet")
	await frames()


## Toca no meio da tela enquanto a caixinha grande está aberta e espera a dança dos prêmios acabar.
func dance_done(limit: float = 14.0) -> void:
	var until := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < until:
		var box := main.get_node_or_null("MissionBox") as Control
		if box != null and box.visible:
			await wait(0.65)
			await tap_at(Vector2(root.size) / 2.0)
		elif not bool(page.get("dancing")):
			break
		await process_frame
	check(not bool(page.get("dancing")), "a dança acaba")
	await frames(4)


func balloon() -> Control:
	return page.find_child("MissionBalloon", true, false)


func content() -> Dictionary:
	return page.get("_content")


func text() -> String:
	return (balloon().find_child("BalloonText", true, false) as Label).text.replace("\n", " ")


func part(node_name: String) -> Control:
	return page.find_child(node_name, true, false) as Control


func mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)


func tap_at(at: Vector2) -> void:
	mouse(at, true)
	await frames(1)
	mouse(at, false)
	await frames(3)


func tap(node_name: String) -> void:
	var node := part(node_name)
	check(node != null and node.is_visible_in_tree(), "falta o botão " + node_name)
	if node != null:
		await tap_at(node.get_global_rect().get_center())


## Dois toques seguidos no mesmo ponto (o botão pode já ter sumido no segundo).
func twice(node_name: String) -> void:
	var node := part(node_name)
	check(node != null and node.is_visible_in_tree(), "falta o botão " + node_name)
	if node != null:
		var at := node.get_global_rect().get_center()
		await tap_at(at)
		await tap_at(at)


func drag(from: Vector2, to: Vector2) -> void:
	mouse(from, true)
	await frames(1)
	for i in range(1, 7):
		var event := InputEventMouseMotion.new()
		event.position = from.lerp(to, i / 6.0)
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)
		await frames(1)
	mouse(to, false)
	await frames(3)


func count_nodes() -> int:
	return page.find_children("*", "", true, false).size()


## Cumpre os objetivos como o jogo faria (o atalho DEV paga na hora, sem prêmio nem caixinha).
func satisfy(id: String) -> void:
	var line: String = state.progress.quest_line(id)
	for goal: Dictionary in db.quests[id].goals:
		var key := str(goal.get("key", ""))
		var target := int(goal.get("target", 1))
		match str(goal.type):
			"stat":
				var base := 0
				if goal.get("fresh", false):
					base = int(state.progress.steps.get(line, {}).get("base", {}).get(key, state.progress.stat(key)))
				state.progress.stats[key] = maxi(state.progress.stat(key), base + target)
			"owned": state._grant_upgrade(key)
			"week_delivered": state.growth.delivered["puppy"] = {key: target}
			"week_plots": state.unlocked_plots = target
			"quest": satisfy(key)
			"deliver", "have": state.inventory.add(key, target)
			"growth": state.growth.phase = key
			"courage": state.progress.stats["courage"] = target
			"cart_dish": state.inventory.add(str(db.recipes[goal.recipe].output), target)
			_: check(false, "%s: objetivo que o teste não sabe cumprir (%s)" % [id, goal.type])


func complete(id: String) -> void:
	satisfy(id)
	state._changed()


## Passa a fala até o cartão do pedido.
func skip_talk() -> void:
	for i in 12:
		if not bool(content().get("chat", false)):
			return
		await tap("BalloonMore")


func request_with(check_entry: Callable) -> Dictionary:
	for entry: Dictionary in board.requests():
		if check_entry.call(entry):
			return entry
	return {}


# --- casos -------------------------------------------------------------------------------------------------

func _first() -> void:
	await at_chapter(1)
	clear_shell()
	var started := Time.get_ticks_usec()
	main.call("show_screen", &"tasks")
	var cost := (Time.get_ticks_usec() - started) / 1000.0
	await frames(4)
	print("abrir a aba pela primeira vez: %.1f ms" % cost)
	page = screen.find_child("MissionPage", true, false)
	await settle()
	check(page != null, "a aba cria a página")
	if page == null:
		quit(1)
		return
	check(content().key == "quest:welcome" and balloon().visible, "um pedido: %s" % str(content().get("key")))
	check(not part("MissionFaces").visible, "com uma pessoa só a fileira não aparece")
	check(not page.is_processing() or motion.get("reduced") == false, "com Menos animação a tela fica parada")
	check(part("Person").visible, "a Laís está no meio")
	check(page.get_viewport().snap_2d_transforms_to_pixel == false, "sem encaixe no pixel nesta aba")
	await close()
	started = Time.get_ticks_usec()
	main.call("show_screen", &"tasks")
	print("reabrir a aba: %.1f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	await frames()
	var nodes := count_nodes()
	await wait(1.2)
	check(count_nodes() == nodes, "tela parada não cria nós")
	await close()


func _people() -> void:
	await at_chapter(3)
	await open()
	var people: Array = board.people()
	check(people.size() > 1 and part("MissionFaces").visible, "há mais de uma pessoa: %s" % str(people))
	var here: String = page.get("_npc")
	var other := ""
	for npc: String in people:
		if npc != here:
			other = npc
	await tap("Face_" + other)
	await settle()
	check(page.get("_npc") == other and board.request(str(content().key)).npc == other, "o rosto troca a pessoa: %s" % other)
	# Arrastar a pessoa volta para outra.
	var at: Vector2 = Vector2(180, part("MissionBalloon").global_position.y - 120)
	await drag(at, at + Vector2(-120, 0))
	await settle()
	check(page.get("_npc") != other, "arrastar a pessoa troca de pessoa")
	check(is_zero_approx(part("PersonSway").position.x), "a pessoa volta ao lugar")
	var nodes := count_nodes()
	await drag(at, at + Vector2(20, 0))
	await settle()
	check(count_nodes() == nodes, "arrasto curto não muda nada")
	screen.call("choose_character", other)
	await frames()
	check(page.get("_npc") == other, "choose_character mostra a pessoa")
	await close()


## Pedidos demais para a tábua: a fila anda com o dedo, sem escolher, e o cartão escolhido vem para a vista.
func _many_cards() -> void:
	var shelf: Control = (load("res://scripts/ui/mission_shelf.gd") as GDScript).new()
	page.add_child(shelf)
	shelf.position = part("MissionShelf").position
	var got: Array[String] = []
	shelf.connect("picked", func(key: String) -> void: got.append(key))
	var list: Array[Dictionary] = []
	for i in 10:
		list.append({"key": "x%d" % i, "icon": null, "level": 0.0, "ready": false, "story": false})
	shelf.call("set_requests", list, "x0")
	await settle()
	var seen: Rect2 = (shelf.find_child("View", true, false) as Control).get_global_rect()
	var last: Control = shelf.find_child("Request_x9", true, false)
	check(last.size.x >= 44.0, "cartão com largura de dedo")
	check(not seen.encloses(last.get_global_rect()), "com dez pedidos o último começa fora da vista")
	var at := (shelf.find_child("Request_x5", true, false) as Control).get_global_rect().get_center()
	await drag(at, at + Vector2(-220, 0))
	await settle()
	check(got.is_empty() and seen.encloses(last.get_global_rect()), "arrastar anda com a fila e não escolhe")
	await tap_at(last.get_global_rect().get_center())
	check(got == ["x9"], "tocar no último escolhe")
	shelf.call("set_requests", list, "x0")
	shelf.call("set_requests", list, "x9")
	await settle()
	check(seen.encloses(last.get_global_rect()), "o escolhido fica à vista")
	shelf.queue_free()


func _cards() -> void:
	await at_chapter(16)
	await open()
	var cards: Array = board.of("bloblo")
	check(cards.size() >= 2, "a vovó tem vários pedidos no capítulo 16")
	if page.get("_npc") != "bloblo":
		await tap("Face_bloblo")
	await settle()
	await skip_talk()
	await settle()
	var first: String = content().key
	check(part("MissionShelf").visible and part("Cards").get_child_count() == cards.size(), "a prateleira tem um cartão por pedido")
	var third: String = cards[2].key
	await tap("Request_" + third.replace(":", "_"))
	await settle()
	check(content().key == third and page.get("_npc") == "bloblo", "tocar no cartão traz aquele pedido")
	await skip_talk()
	await settle()
	await tap("Request_" + first.replace(":", "_"))
	await settle()
	check(content().key == first, "tocar no primeiro cartão volta a ele")
	await _many_cards()
	var rect := balloon().get_global_rect()
	var at := Vector2(rect.get_center().x, rect.position.y + 30)
	await drag(at, at + Vector2(-100, 0))
	await settle()
	check(content().key != first, "arrastar o balão troca o pedido")
	check(balloon().position == (page.get("_layout") as Dictionary).balloon, "o balão volta ao lugar")
	# A plaquinha diz os nomes e a frase volta.
	await skip_talk()
	await settle()
	var phrase := text()
	if part("BalloonPrize").visible:
		await tap("BalloonPrize")
		check(text() != phrase, "a plaquinha diz o que se ganha: " + text())
		await wait(2.2)
		check(text() == phrase, "e a frase volta: " + text())
	await close()


func _talk() -> void:
	await at_chapter(16)
	await open()
	var entry := request_with(func(row: Dictionary) -> bool: return str(row.talk).length() > 95 and not state.progress.seen.has("talk:" + str(row.key)))
	if entry.is_empty():
		entry = request_with(func(row: Dictionary) -> bool: return str(row.talk) != "")
	check(not entry.is_empty(), "há um pedido com fala")
	state.progress.seen.erase("talk:" + str(entry.key))
	page.call("show_request", str(entry.key))
	await settle()
	var pieces: Array = board.talk(str(entry.talk))
	check(bool(content().chat) and text() == pieces[0] and part("BalloonMore").visible, "fala em pedaços: " + text())
	for i in pieces.size():
		await tap("BalloonMore")
		await settle()
	check(not bool(content().chat) and part("BalloonGo").visible, "acabou a fala, vem o pedido")
	check(state.progress.seen.has("talk:" + str(entry.key)), "a fala fica vista")
	await close()
	await open()
	page.call("show_request", str(entry.key))
	await settle()
	check(not bool(content().chat), "fala uma vez só")
	var at := Vector2(180, balloon().global_position.y - 120)
	await tap_at(at)
	await settle()
	check(bool(content().chat), "tocar na pessoa repete a fala")
	await close()


func _slots() -> void:
	var found := {}
	for chapter: int in [16, 14, 13, 3, 2, 17, 12]:
		await at_chapter(chapter)
		found = request_with(func(row: Dictionary) -> bool:
			return row.steps.size() > 1 and row.steps.filter(func(step: Dictionary) -> bool: return not step.done).size() > 1)
		if not found.is_empty():
			break
	check(not found.is_empty(), "há um pedido com mais de um passo")
	if found.is_empty():
		return
	await open()
	page.call("show_request", str(found.key))
	await settle()
	await skip_talk()
	await settle()
	var other := -1
	for step: Dictionary in found.steps:
		if not step.done and step.index != found.now:
			other = step.index
			break
	check(part("BalloonSlots").visible, "missão com passos mostra os selos")
	await tap("Slot_%d" % other)
	await settle()
	check(text() == found.steps[other].text and int(content().now) == other, "o selo troca a frase: " + text())
	var expected: Dictionary = board.target(found, other)
	await tap("BalloonGo")
	await frames(4)
	check(board.following() == str(found.key), "Ir segue o pedido")
	check(expected.is_empty() or main.get("_current_screen") != &"tasks" or bool(main.find_child("Sheet", true, false).call("is_open")),
		"Ir leva ao lugar do passo escolhido: %s" % str(expected))
	clear_shell()
	await close()


func _give() -> void:
	await at_chapter(3)
	for id: String in state.progress.line_quests("bloblo"):
		if id == "bloblo_stew":
			break
		state.dev_complete_quest(id)
	var goal: Dictionary = db.quests.bloblo_stew.goals[0]
	state.inventory.add(str(goal.key), int(goal.get("target", 1)) - state.inventory.count(str(goal.key)))
	quiet()
	await frames()
	await open()
	page.call("show_request", "quest:bloblo_stew")
	await settle()
	await skip_talk()
	await settle()
	check(str(content().btn) == "give" and part("BalloonGo").visible, "com tudo na mão o botão é Dar: %s" % str(content().btn))
	var coins: int = state.coins
	var pay := int(db.quests.bloblo_stew.rewards.get("coins", 0))
	await twice("BalloonGo")
	await frames(4)
	check(state.progress.claimed_quests.has("bloblo_stew") and state.coins == coins + pay, "Dar entrega e paga uma vez: %d" % (state.coins - coins))
	check(state.prizes_waiting().is_empty() and content().key != "quest:bloblo_stew", "sem segundo Pegar, vem o próximo")
	# A coleira: presente do Tiro, dado na tela dele.
	await at_chapter(12)
	if state.inventory.count("first_leash") == 0:
		state.inventory.add("first_leash")
		state._changed()
	await open()
	page.call("show_request", "quest:park_leash")
	await settle()
	await skip_talk()
	await settle()
	check(str(content().btn) == "give", "a coleira é Dar")
	await tap("BalloonGo")
	await frames(6)
	check(main.get("_current_screen") == &"pet" and state.inventory.count("first_leash") == 0, "Dar leva ao Tiro e entrega")
	clear_shell()
	quiet()


func _claim() -> void:
	await at_chapter(3)
	state._queue_prize({"id": "test:a", "npc": "lais", "rewards": {"coins": 7}})
	state._changed()
	await open()
	check(bool(content().gold) and content().key == "prize:test:a" and text() == "Completou!", "o prêmio vem primeiro: %s" % str(content().key))
	check(part("Rays").visible, "raios atrás do dourado")
	var coins: int = state.coins
	await twice("BalloonGo")
	await frames(4)
	check(state.coins == coins + 7 and state.prizes_waiting().is_empty(), "Pegar paga uma vez: %d" % (state.coins - coins))
	check(not bool(content().gold) and not part("Rays").visible, "depois vem o pedido")
	# Várias: um botão só, e as pessoas se revezam.
	await close()
	state._queue_prize({"id": "test:b", "npc": "lais", "rewards": {"coins": 5}})
	state._queue_prize({"id": "test:c", "npc": "bloblo", "rewards": {"coins": 6}})
	state._queue_prize({"id": "test:d", "npc": "bloblo", "bone": true, "rewards": {"coins": 4}})
	state._changed()
	await open()
	check(content().key == "*" and text() == "3 prontas!" and str(content().btn_text) == "Pegar tudo", "várias num balão só: " + text())
	for npc: String in ["lais", "bloblo"]:
		var tile: Control = part("Face_" + npc)
		check(tile != null and tile.get_meta("ready") and not tile.get("hot"), "rosto pronto sem pulsar: " + npc)
	if page.get("_npc") != "bloblo":
		await tap("Face_bloblo")
		check(page.get("_npc") == "bloblo" and content().key == "*", "tocar em quem também está pronto troca a pessoa")
	coins = state.coins
	await settle()
	await twice("BalloonGo")
	await frames(4)
	check(state.coins == coins + 15 and state.prizes_waiting().is_empty(), "Pegar tudo paga uma vez: %d" % (state.coins - coins))
	await close()


func _box() -> void:
	await at_chapter(12)
	var steps: Array = state.progress.main_quests(12)
	var last := str(steps.back())
	for id: String in steps:
		if id != last:
			state.dev_complete_quest(id)
	quiet()
	await frames()
	await open()
	complete(last)
	await frames(4)
	clear_shell()  # a casca ainda abre o cartão de capítulo por cima (main.gd, fora desta etapa)
	if not state.prizes_waiting().is_empty():
		await settle()
		await tap("BalloonGo")
		await frames(4)
	check(not state.chapter_box().is_empty(), "há caixinha")
	check(content().key == "box" and str(content().btn) == "open" and text() == "Fim do capítulo!", "a caixinha no meio: %s" % str(content().key))
	await settle()
	await tap("BalloonGo")
	await frames(4)
	check(state.chapter_box().is_empty(), "Abrir abre a caixinha")
	check((main.get_node("MissionBox") as Control).visible, "a caixa grande no meio, até um toque")
	await dance_done()
	check(str(content().key).begins_with("news:"), "e vem a novidade: %s" % str(content().key))
	await close()


func _news() -> void:
	await at_chapter(12)
	state.news.assign(["chapter:11"])
	state._changed()
	await open()
	check(content().key == "news:chapter:11" and str(content().name) == "Novo!" and part("Person").visible, "novidade no meio: %s" % str(content().key))
	check(part("Person").size.y <= 212.5 and part("Person").size.x <= 300.5, "desenho até 212 de altura: %s" % str(part("Person").size))
	await tap("BalloonGo")
	await frames(6)
	check(state.news.is_empty(), "Ir dispensa a novidade")
	check(main.get("_current_screen") != &"tasks", "e leva ao lugar")
	clear_shell()
	await close()
	state.news.assign(["chapter:11"])
	state._changed()
	await open()
	var npc: String = board.people()[0]
	await tap("Face_" + npc)
	await settle()
	check(state.news.is_empty() and page.get("_npc") == npc, "trocar de rosto também dispensa")
	await close()
	# Fechar a aba: vista de relance fica; vista por 1,5 s sai.
	state.news.assign(["chapter:11"])
	state._changed()
	await open()
	await close()
	check(not state.news.is_empty(), "de relance a novidade fica")
	await open()
	await wait(1.6)
	await close()
	check(state.news.is_empty(), "fechar a aba com a novidade vista dispensa")


## O jogo muda com a tela aberta.
func _live() -> void:
	await at_chapter(2)
	await open()
	var entry := request_with(func(row: Dictionary) -> bool:
		var goal: Dictionary = row.steps[row.now].goal
		return row.quest != "" and goal.type == "stat" and int(goal.get("target", 1)) > 1 and row.steps.size() == 1)
	if entry.is_empty():
		await close()
		await at_chapter(3)
		await open()
		entry = request_with(func(row: Dictionary) -> bool:
			return row.quest != "" and row.steps[row.now].goal.type == "stat" and int(row.steps[row.now].need) > 1)
	check(not entry.is_empty(), "há um pedido com contagem")
	page.call("show_request", str(entry.key))
	await settle()
	await skip_talk()
	await settle()
	var nodes := count_nodes()
	var have: int = content().have
	var counter := str(entry.steps[entry.now].goal.key)
	state.progress.stats[counter] = int(state.progress.stats.get(counter, 0)) + 1
	state._changed()
	await frames(4)
	check(int(content().have) == have + 1 and content().key == entry.key, "a conta anda: %d -> %d" % [have, int(content().have)])
	check(count_nodes() == nodes, "sem nós novos")
	state.progress.stats[counter] = int(state.progress.stats[counter]) + 50
	state._changed()
	await frames(4)
	var npc := str(entry.npc)
	if state.prizes_waiting().is_empty():
		check(content().key != entry.key or str(content().btn) == "give", "completou: sai da lista")
	else:
		check(bool(content().gold), "completou: balão dourado (%s)" % str(content().key))
		await settle()
		await tap("BalloonGo")
		await frames(4)
		check(content().key != entry.key and (page.get("_npc") == npc or board.request(str(content().key)).kind == "story"
			or str(content().key) == "box" or str(content().key).begins_with("news:")), "depois do Pegar: %s" % str(content().key))
	# Lição falando: a faixa do alto toma o lugar da trilha.
	var next: Control = main.find_child("NextStep", true, false)
	check(part("MissionRoad").visible, "a trilha à vista")
	events.notice_requested.emit("gold", "O Tiro está Curioso!", "")
	await frames(4)
	check(next.visible and not part("MissionRoad").visible, "com a faixa do HUD falando, a trilha some")
	next.visible = false
	check(part("MissionRoad").visible, "e volta")
	await close()


func _relay() -> void:
	await at_chapter(3)
	state._queue_prize({"id": "test:e", "npc": "lais", "rewards": {"coins": 5}})
	state._queue_prize({"id": "test:f", "npc": "bloblo", "rewards": {"coins": 6}})
	state._changed()
	motion.set("reduced", false)
	await open()
	var first: String = page.get("_npc")
	var nodes := count_nodes()
	await wait(3.3)
	check(page.get("_npc") != first and content().key == "*", "as pessoas se revezam: %s" % str(page.get("_npc")))
	var tag: Label = balloon().find_child("BalloonName", true, false).find_child("Name", false, false)
	check(tag.text == str(load("res://scripts/ui/quest_art.gd").look(page.get("_npc")).tag), "a etiqueta acompanha: " + tag.text)
	check(part("BalloonGo").visible and count_nodes() == nodes, "o balão fica")
	await close()
	var npc: String = page.get("_npc")
	await wait(3.0)
	check(page.get("_npc") == npc and (page.get("_relay") as Timer).is_stopped(), "escondida, o revezamento para")
	motion.set("reduced", true)
	quiet()


## A faixa do alto abre a aba já num pedido, mesmo antes de a página nascer.
func _outside() -> void:
	await at_chapter(3)
	state._queue_prize({"id": "test:h", "npc": "lais", "rewards": {"coins": 2}})
	state._changed()
	await open()
	await close()
	var other := str(board.of("bloblo")[0].key)
	screen.call("show_request", other)
	await open()
	check(content().key == other, "abre no pedido pedido: %s" % str(content().key))
	screen.call("show_request", "prizes")
	await frames()
	check(content().key == "prize:test:h", "\"prizes\" leva aos prêmios: %s" % str(content().key))
	screen.call("show_request", "quest:nao_existe")
	await frames()
	check(content().key == "prize:test:h", "pedido que sumiu não muda nada")
	await close()
	quiet()
	# Página ainda por nascer.
	page.free()
	screen.set("_page", null)
	screen.call("show_request", other)
	await open()
	check(page != null and content().key == other, "vale antes de a página nascer")
	await close()


## A aba some (ou o app perde o foco) no meio de um arrasto.
func _drag_lost() -> void:
	await at_chapter(3)
	await open()
	var at := Vector2(180, balloon().global_position.y - 120)
	mouse(at, true)
	await frames(1)
	var event := InputEventMouseMotion.new()
	event.position = at + Vector2(-90, 0)
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)
	await frames(2)
	check(part("PersonSway").position.x < -20.0, "a pessoa segue o dedo")
	main.call("show_screen", &"pet")
	await frames()
	mouse(at + Vector2(-90, 0), false)
	await open()
	check(is_zero_approx(part("PersonSway").position.x) and balloon().position == (page.get("_layout") as Dictionary).balloon,
		"voltou tudo ao lugar")
	# Soltar fora da tela.
	var here: String = page.get("_npc")
	await drag(at, Vector2(-60, -40))
	await settle()
	check(is_zero_approx(part("PersonSway").position.x) and page.get("_npc") != here, "soltar fora da tela conta e volta")
	await close()


## Com o relógio real: Pegar no meio de um revezamento, e completar, pegar e abrir em seguida.
func _rush() -> void:
	motion.set("reduced", false)
	await at_chapter(3)
	state._queue_prize({"id": "test:i", "npc": "lais", "rewards": {"coins": 5}})
	state._queue_prize({"id": "test:j", "npc": "bloblo", "rewards": {"coins": 6}})
	state._changed()
	await open()
	await wait(0.5)
	var first: String = page.get("_npc")
	for i in 400:
		if page.get("_npc") != first:
			break
		await process_frame
	await wait(0.06)  # uma pessoa descendo
	await tap("BalloonGo")
	await frames(2)
	check(state.prizes_waiting().is_empty(), "pegou no meio do revezamento")
	await dance_done()
	await wait(0.8)
	await _matches("depois do revezamento")
	await close()
	await at_chapter(12)
	var steps: Array = state.progress.main_quests(12)
	for id: String in steps.slice(0, -1):
		state.dev_complete_quest(id)
	quiet()
	await open()
	complete(str(steps.back()))
	await frames(2)
	for i in 4:
		await wait(0.42)
		clear_shell()
		if not bool(content().get("gold", false)):
			break
		await tap("BalloonGo")
		await dance_done()
	await wait(1.0)
	check(state.chapter_box().is_empty() and state.prizes_waiting().is_empty(), "pegou e abriu em sequência")
	await _matches("depois da caixinha")
	await close()
	motion.set("reduced", true)


## O que está na tela bate com o que o quadro diz que vem agora.
func _matches(context: String) -> void:
	var line: Dictionary = board.line(false)
	var key := str(content().get("key", ""))
	var person := part("Person")
	var mid: String = page.get("_mid")
	var npc: String = page.get("_npc")
	print(context, ": linha ", line.get("state", ""), " / tela ", key, " / meio ", mid)
	match str(line.get("state", "")):
		"box": check(key == "box", context + ": devia ser a caixinha")
		"prize": check(key == "*" or key.begins_with("prize:"), context + ": devia ser o prêmio")
		"news": check(key.begins_with("news:"), context + ": devia ser a novidade")
		_: check(not bool(content().gold) and (key == "rest" or not board.request(key).is_empty()), context + ": devia ser um pedido")
	if mid == "tiro":
		check(part("Tiro").visible and not person.visible, context + ": o Tiro no meio")
	else:
		var art: Texture2D = person.get("texture")
		check(person.visible and art == page.get("_mid_art") and is_equal_approx(person.position.y, (person.get_meta("home") as Vector2).y),
			context + ": a pessoa no lugar")
		if mid != "news":
			check(mid == npc and art == load("res://scripts/ui/quest_art.gd").person(npc), context + ": a pessoa é a do balão")
	if part("MissionFaces").visible and not key.begins_with("news:") and key != "rest":
		var tile: Control = part("Face_" + npc)
		check(tile != null and tile.visible, context + ": o rosto de quem está no meio")


func _rest() -> void:
	await at_chapter(1)
	for id: String in db.quests:
		state.progress.claimed_quests[id] = true
	state._changed()
	quiet()
	for i in 4:
		for entry: Dictionary in board.requests():
			if entry.kind == "weekly":
				state.progress.routines["weekly"]["claimed"][str(entry.key).trim_prefix("weekly:")] = true
			elif entry.key == "today":
				state.week.routine["today"]["paid"] = true
			elif entry.key == "challenge":
				state.week.story_challenge = {"day": state.week_day(), "count": 99}
			elif entry.key == "recipe":
				state.week.recipe_book["daily"] = {"day": int(state.recipe_ingredient_day().day)}
		state._changed()
		quiet()
	await frames()
	check(board.requests().is_empty(), "sem pedidos: %s" % str(board.requests().map(func(row: Dictionary) -> String: return str(row.key))))
	await open()
	check(content().key == "rest" and text() == "Tudo feito por hoje!" and str(content().btn_text) == "Brincar", "nada aberto: %s" % str(content().key))
	var tiro := part("Tiro")
	check(tiro != null and tiro.visible and not part("Person").visible, "o Tiro no meio")
	var animator: Node = page.get("_animator")
	var home: Object = load("res://scripts/ui/pet_animator.gd").get("home")
	check(home != animator, "não toma o lugar do Tiro da home")
	check(not part("MissionFaces").visible, "sem rostos")
	await tap("BalloonGo")
	await frames(4)
	check(main.get("_current_screen") == &"pet" and animator.process_mode == Node.PROCESS_MODE_DISABLED, "Brincar vai ao Tiro e o daqui para")


func _hidden() -> void:
	await at_chapter(3)
	await open()
	await close()
	check(not page.is_processing(), "escondida não processa")
	var before := content().duplicate()
	var nodes := count_nodes()
	state._queue_prize({"id": "test:g", "npc": "nina", "rewards": {"coins": 3}})
	state._changed()
	await frames(4)
	check(content() == before and count_nodes() == nodes, "escondida não trabalha")
	await open()
	check(bool(content().gold), "ao voltar mostra o que mudou")
	quiet()
	await close()
