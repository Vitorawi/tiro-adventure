extends SceneTree
## A faixa ligada ao jogo (M1B, partes 1 e 3): a ordem do que ela diz, Pegar/Abrir/Dar/Ir com toque de verdade e uma vez
## só, onde ela aparece em cada aba e o que ela espera. Casca real; `Motion.reduced` ligado, menos no caso de animação.

var failures := 0
var state: Node
var events: Node
var main: Control
var strip: Control
var board: GDScript
var motion: GDScript
var heard: Array = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("STRIP_PRIZE: " + message)


func _wait(frames := 4) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	motion = load("res://scripts/ui/motion.gd")
	motion.set("reduced", true)
	board = load("res://scripts/ui/quest_board.gd")
	root.size = Vector2i(360, 780)
	_setup()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(8)
	strip = main.find_child("NextStep", true, false)
	events.world_requested.connect(func(world: String, _place: String) -> void: heard.append("world:" + world))
	events.screen_requested.connect(func(id: StringName) -> void: heard.append("screen:" + str(id)))
	for case: Callable in [_order, _take_one, _take_all, _overflow, _elsewhere, _tabs, _news, _give, _gift, _box, _follow,
			_relay, _calm_voice, _hand, _widths, _animated]:
		await _fresh()
		await case.call()
	motion.set("reduced", false)
	print("strip_prize_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


# --- preparação ----------------------------------------------------------------------

## Capítulo 5, filhote, sem lições nem cerimônias na frente.
func _setup() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	for npc: String in root.get_node("Database").npcs:  # sem a apresentação abrindo sozinha no Sítio
		state.get("progress").seen["npc_intro:" + npc] = true
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_jump_to_chapter", 4)
	state.call("dev_set_phase", "puppy")
	state.call("finish_food_lesson")
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.get("week").tutorial[lesson.id] = {"done": true}
	for phase: String in state.get("growth").ceremonies:
		state.get("growth").ceremonies[phase].seen = true
	state.get("prizes").reset()
	state.get("news").clear()
	state.set("coins", 100)
	board.call("follow", "")


func _fresh() -> void:
	events.emit_signal("sheet_close_requested")
	main.call("set_hud_hidden", "teste", false)
	_setup()
	var notice: Object = main.get("_notice")
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.call("show_screen", &"pet")
	strip.call("clear_voice")
	strip.set("_tapped_at", -10000)
	state.call("_changed")
	await _wait(6)
	main.call("_check_row2")
	await _wait()
	heard.clear()


func _queue(id: String, npc: String, rewards: Dictionary, extra: Dictionary = {}) -> void:
	var entry := {"id": id, "npc": npc, "rewards": rewards}
	entry.merge(extra, true)
	state.call("_queue_prize", entry)
	state.call("_changed")
	await _wait(6)


func _show(screen: StringName) -> void:
	if screen == &"map":
		events.emit_signal("world_requested", "farm", "")
		await create_timer(0.9).timeout
		heard.clear()
	else:
		main.call("show_screen", screen)
	await _wait(6)
	main.call("_check_row2")
	await _wait()


func _part(node_name: String) -> Control:
	return strip.find_child(node_name, true, false) as Control


func _text() -> String:
	return (_part("StepText") as Label).text.replace("\n", " ")


func _name() -> String:
	return (_part("StepName") as Label).text if _part("StripTag").visible else ""


func _button() -> String:
	for node_name: String in ["StepGo", "StepClaim", "StepGive", "StepOpen", "StepHelp", "VoiceNext"]:
		if _part(node_name).visible:
			return node_name
	return ""


func _caption() -> String:
	var button := _button()
	return "" if button == "" else (_part(button).get_node("Caption") as Label).text


func _expect(context: String, button: String, caption: String, text: String, who: String) -> void:
	check(strip.is_visible_in_tree(), context + ": a faixa aparece")
	check(_button() == button and _caption() == caption, "%s: botão %s \"%s\" (veio %s \"%s\")" % [context, button, caption, _button(), _caption()])
	check(_text() == text, "%s: frase \"%s\" (veio \"%s\")" % [context, text, _text()])
	check(_name() == who, "%s: quem fala \"%s\" (veio \"%s\")" % [context, who, _name()])


## Toque de verdade num ponto da tela (mouse, como o toque emulado chega ao jogo).
func _tap_at(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await _wait()


func _tap_button() -> void:
	var button := _button()
	check(button != "", "há botão para tocar")
	if button != "":
		await _tap_at(_part(button).get_global_rect().get_center())


## O meio da faixa, fora do botão.
func _body() -> Vector2:
	return strip.get_global_rect().position + Vector2(130.0, 40.0)


func _coins() -> int:
	return int(state.get("coins"))


func _tag_of(npc: String) -> String:
	return str(root.get_node("Database").npcs[npc].get("strip", {}).get("tag", root.get_node("Database").npcs[npc].name))


# --- casos ----------------------------------------------------------------------------

## Tabela da seção 1, do fundo para a frente: pedido, novidade, presente, prêmio, caixinha.
func _order() -> void:
	var entry: Dictionary = board.call("current")
	check(strip.call("state") == "request" and not entry.is_empty(), "começa no pedido (veio %s)" % strip.call("state"))
	if not entry.is_empty():
		var give: bool = entry.give
		_expect("pedido", "StepGive" if give else ("StepHelp" if (board.call("target", entry) as Dictionary).is_empty() else "StepGo"),
			_caption(), str(entry.steps[entry.now].text), str(QuestArt_tag(str(entry.npc))))
	state.get("news").append("chapter:4")
	state.call("_changed")
	await _wait(6)
	_expect("novidade", "StepGo", "Ir", str(state.call("news_now").text), "")
	state.get("inventory").add("chew_ring", 1)
	state.call("_changed")
	await _wait(6)
	check(strip.call("state") == "news" and _text() != "É para o Tiro!", "na aba Tiro o presente não entra na faixa (veio %s)" % strip.call("state"))
	await _show(&"map")
	_expect("presente no Mapa", "StepGive", "Dar", "É para o Tiro!", "")
	await _queue("foto:1", "bloblo", {"coins": 15}, {"bone": true, "main": "week_hen", "chapter": 5})
	_expect("prêmio", "StepClaim", "Pegar", "Completou!", _tag_of("bloblo"))
	await _queue("chapter:6", "lais", {"coins": 20}, {"kind": "chapter", "chapter": 6})
	_expect("caixinha", "StepOpen", "Abrir", "Fim do capítulo!", _tag_of("lais"))


func QuestArt_tag(npc: String) -> String:
	return str((load("res://scripts/ui/quest_art.gd") as GDScript).call("look", npc).tag) if npc == "tiro" else _tag_of(npc)


func _take_one() -> void:
	await _queue("foto:1", "bloblo", {"coins": 15})
	var coins := _coins()
	var point := _part("StepClaim").get_global_rect().get_center()
	await _tap_at(point)
	await _tap_at(point)
	check(_coins() == coins + 15, "Pegar com toque duplo paga uma vez (%d)" % (_coins() - coins))
	check((state.call("prizes_waiting") as Array).is_empty(), "nada ficou esperando")
	check(heard.is_empty(), "o segundo toque não aciona o que nasceu no lugar (%s)" % str(heard))
	await create_timer(0.6).timeout
	await _queue("foto:2", "bloblo", {"coins": 7})
	coins = _coins()
	point = _body()
	await _tap_at(point)
	await _tap_at(point)
	check(_coins() == coins + 7, "toque no corpo da dourada paga uma vez (%d)" % (_coins() - coins))
	check(heard.is_empty(), "e o segundo toque no corpo não abre Missões (%s)" % str(heard))


func _take_all() -> void:
	state.set("unlimited_storage", true)  # o cesto do atalho já vem cheio de prêmios
	await _queue("foto:1", "bloblo", {"coins": 15})
	await _queue("foto:2", "lais", {"coins": 40, "items": {"carrot": 3}})
	await _queue("foto:3", "merchant", {"coins": 10, "items": {"egg": 1}})
	_expect("três prêmios", "StepClaim", "Pegar tudo", "3 prontas!", _name())
	var coins := _coins()
	var carrots: int = state.get("inventory").count("carrot")
	var eggs: int = state.get("inventory").count("egg")
	var point := _part("StepClaim").get_global_rect().get_center()
	await _tap_at(point)
	await _tap_at(point)
	check(_coins() == coins + 65, "Pegar tudo paga a soma uma vez (%d)" % (_coins() - coins))
	check(state.get("inventory").count("carrot") == carrots + 3 and state.get("inventory").count("egg") == eggs + 1, "e os itens")
	state.set("unlimited_storage", false)
	check((state.call("prizes_waiting") as Array).is_empty() and strip.call("state") != "prize", "a dourada saiu")


func _overflow() -> void:
	var inventory: Object = state.get("inventory")
	var depot := str(state.call("storage_of", "carrot"))
	inventory.add("carrot", int(state.call("storage_capacity", depot)))
	var carrots: int = inventory.count("carrot")
	await _queue("foto:1", "bloblo", {"coins": 5, "items": {"carrot": 3}})
	var coins := _coins()
	await _tap_button()
	check(_coins() == coins + 5 and inventory.count("carrot") == carrots, "o que cabe entra; o que não cabe não estoura o depósito")
	check(not (state.get("economy").pending as Dictionary).is_empty(), "o resto vira Presentes para guardar")
	check((state.call("prizes_waiting") as Array).is_empty(), "o prêmio não fica na faixa")


## Prêmio no Mapa, com folha aberta e num minijogo de tela cheia.
func _elsewhere() -> void:
	await _show(&"map")
	await _queue("foto:1", "bloblo", {"coins": 3})
	check(strip.is_visible_in_tree() and _button() == "StepClaim", "prêmio no Mapa (%s, %s)" % [strip.call("state"), _button()])
	var coins := _coins()
	await _tap_button()
	check(_coins() == coins + 3, "pega no Mapa")
	await _show(&"pet")
	var content := Control.new()
	content.custom_minimum_size.y = 120.0
	events.emit_signal("sheet_requested", "Folha", content)
	await _wait(8)
	await _queue("foto:2", "bloblo", {"coins": 4})
	check(not strip.is_visible_in_tree(), "com folha aberta a faixa espera")
	check(strip.get("_party_key") == "", "sem festa escondida")
	events.emit_signal("sheet_close_requested")
	await create_timer(0.3).timeout
	main.call("_check_row2")
	await _wait(8)
	check(strip.is_visible_in_tree() and _button() == "StepClaim" and strip.get("_party_key") == "prizes", "ao fechar a folha ela aparece e festeja")
	await _tap_button()
	await create_timer(0.6).timeout
	main.call("set_hud_hidden", "teste", true)
	await _wait(8)
	await _queue("foto:3", "bloblo", {"coins": 4})
	check(not strip.is_visible_in_tree() and strip.get("_party_key") == "", "no minijogo a festa espera")
	main.call("set_hud_hidden", "teste", false)
	await create_timer(0.3).timeout
	main.call("_check_row2")
	await _wait(8)
	check(strip.is_visible_in_tree() and _button() == "StepClaim" and strip.get("_party_key") == "prizes", "na volta do minijogo, dourada e festa")


func _tabs() -> void:
	var notice: Object = main.get("_notice")
	await _queue("foto:1", "bloblo", {"coins": 3})
	await _show(&"tasks")
	check(not strip.is_visible_in_tree(), "em Missões a linha não aparece")
	notice.notify("info", "Aviso em Missões")
	await _wait(6)
	check(notice.node_on_screen() == strip and strip.is_visible_in_tree() and _text() == "Aviso em Missões", "mas o aviso usa a faixa")
	notice.finish_current()
	await _wait(8)
	check(not strip.is_visible_in_tree(), "e ela some depois do aviso")
	strip.call("show_voice", "bloblo", "Uma fala de lição", "next")
	await create_timer(0.5).timeout  # a casca reabre a linha 2 no relógio de 0,2 s
	check(strip.is_visible_in_tree() and _button() == "VoiceNext" and _text() == "Uma fala de lição", "a fala da lição também")
	strip.call("clear_voice")
	await _wait(8)
	await _show(&"bag")
	check(not strip.is_visible_in_tree(), "na Mochila nada")
	notice.notify("info", "Aviso na Mochila")
	await _wait(6)
	check(notice.node_on_screen() == strip and strip.is_visible_in_tree(), "o aviso sai na faixa")
	notice.finish_current()


func _add_news() -> void:
	state.get("news").append("chapter:4")
	state.call("_changed")
	await _wait(6)


func _news() -> void:
	await _add_news()
	check(strip.call("state") == "news", "novidade à vista")
	await _tap_button()
	check((state.get("news") as Array).is_empty(), "Ir dispensa a novidade")
	check(not heard.is_empty(), "e leva a algum lugar")
	await _fresh()
	await _add_news()
	await _show(&"bag")
	check(not (state.get("news") as Array).is_empty(), "sair antes de 1,5 s não dispensa")
	await _show(&"pet")
	strip.set("_since", int(strip.get("_since")) - 2000)
	await _show(&"bag")
	check((state.get("news") as Array).is_empty(), "sair depois de 1,5 s à vista dispensa")
	await _show(&"pet")
	await _add_news()
	var timer: Timer = strip.get("_news_time")
	check(timer.wait_time == 12.0 and not timer.is_stopped(), "a novidade tem 12 s")
	timer.timeout.emit()
	await _wait(8)
	check((state.get("news") as Array).is_empty() and strip.call("state") == "request", "sem toque, passa a vez ao pedido")


## Dar entrega o que o pedido quer e já paga.
func _give() -> void:
	var progress: Object = state.get("progress")
	for i in 12:
		var active := str(progress.current_line_quest("bloblo"))
		if active == "bloblo_stew" or active == "":
			break
		state.call("dev_complete_quest", active)
	state.get("prizes").reset()
	state.get("news").clear()
	state.get("inventory").add("vegetable_soup", 1)
	board.call("follow", "quest:bloblo_stew")
	state.call("_changed")
	await _wait(8)
	_expect("entrega", "StepGive", "Dar", str(root.get_node("Database").quests.bloblo_stew.goals[0].label), _tag_of("bloblo"))
	var coins := _coins()
	var soups: int = state.get("inventory").count("vegetable_soup")
	var point := _part("StepGive").get_global_rect().get_center()
	await _tap_at(point)
	await _tap_at(point)
	check(progress.claimed_quests.has("bloblo_stew"), "Dar conclui a entrega")
	check(state.get("inventory").count("vegetable_soup") == soups - 1, "tira o ensopado uma vez")
	check(_coins() == coins + 15 and (state.call("prizes_waiting") as Array).is_empty(), "e paga na hora, uma vez (%d)" % (_coins() - coins))


## O presente que ninguém está pedindo leva à aba Tiro e é entregue.
func _gift() -> void:
	state.get("inventory").add("chew_ring", 1)
	await _show(&"map")
	state.call("_changed")
	await _wait(8)
	check(strip.call("state") == "gift", "presente no Mapa (veio %s)" % strip.call("state"))
	if strip.call("state") != "gift":
		return
	await _tap_button()
	await _wait(10)
	check(main.get("_current_screen") == &"pet", "Dar leva à aba Tiro")
	check(state.get("inventory").count("chew_ring") == 0 and (state.call("deliverable_gifts") as Array).is_empty(), "e entrega")


func _box() -> void:
	var progress: Object = state.get("progress")
	var chapter: int = progress.chapter_index()
	for id: String in progress.main_quests(chapter):
		if not progress.claimed_quests.has(id):
			state.call("_finish_quest", id)
	state.call("_changed")
	await create_timer(0.7).timeout
	check(progress.chapter_index() > chapter, "o capítulo fechou")
	check((main.get("_modal_queue") as Array).is_empty() and not (main.get("_celebration") as CanvasLayer).visible
		and main.get_node_or_null("QuestReward") == null, "nenhum cartão abre no fim do capítulo")
	if not (state.call("prizes_waiting") as Array).is_empty():
		check(strip.call("state") == "prize", "primeiro os prêmios, a caixinha espera")
		await _tap_button()
		await create_timer(0.6).timeout
	var box: Dictionary = state.call("chapter_box")
	check(not box.is_empty() and strip.call("state") == "box", "depois a caixinha (veio %s)" % strip.call("state"))
	if box.is_empty():
		return
	var coins := _coins()
	var reward := int(box.rewards.get("coins", 0))
	var point := _part("StepOpen").get_global_rect().get_center()
	await _tap_at(point)
	await _tap_at(point)
	check(_coins() == coins + reward and (state.call("chapter_box") as Dictionary).is_empty(), "Abrir paga uma vez (%d de %d)" % [_coins() - coins, reward])
	# A caixa grande fica aberta até um toque (M3, seção 6); o toque duplo de quem abriu não a fecha.
	var scene := main.get_node("MissionBox") as Control
	check(scene.visible, "a caixa grande à vista")
	await create_timer(0.7).timeout
	await _tap_at(Vector2(root.size) / 2.0)
	await _wait(6)
	check(not scene.visible, "um toque fecha")
	check((state.get("news") as Array).has("chapter:%d" % chapter) and strip.call("state") == "news", "e a novidade do próximo capítulo entra")


func _follow() -> void:
	var story: Dictionary = board.call("story")
	var extra: Dictionary = {}
	for entry: Dictionary in board.call("requests"):
		if entry.kind == "extra":
			extra = entry
			break
	check(not extra.is_empty() and not story.is_empty(), "há história e um pedido extra")
	if extra.is_empty() or story.is_empty():
		return
	board.call("follow", extra.key)
	state.call("_changed")
	await _wait(8)
	check(_text() == str(extra.steps[extra.now].text), "a faixa segue o pedido escolhido (\"%s\")" % _text())
	state.call("_finish_quest", str(extra.quest))
	state.call("_changed")
	await _wait(8)
	if strip.call("state") == "prize":
		await _tap_button()
		await create_timer(0.6).timeout
	while strip.call("state") == "news":
		state.get("news").clear()
		state.call("_changed")
		await _wait(6)
	check(board.call("following") == "" and strip.call("state") == "request", "pago, o seguir acaba")
	var now: Dictionary = board.call("story")
	check(_text() == str(now.steps[now.now].text), "e volta para a história (\"%s\")" % _text())


func _relay() -> void:
	for pair: Array in [["foto:1", "bloblo"], ["foto:2", "lais"], ["foto:3", "merchant"]]:
		await _queue(pair[0], pair[1], {"coins": 1})
	check(not (strip.get("_relay") as Timer).is_stopped(), "com três pessoas o revezamento corre")
	var seen: Array[String] = [_name()]
	for i in 3:
		strip.call("_on_relay")
		await _wait(6)
		seen.append(_name())
		check(strip.find_children("StepPicture", "TextureRect", true, false).size() == 1 and _part("StepBust").is_visible_in_tree(), "uma pessoa só de cada vez")
	check(seen[0] == seen[3] and seen[0] != seen[1] and seen[1] != seen[2] and seen[0] != seen[2], "as três se revezam (%s)" % str(seen))
	check(_text() == "3 prontas!", "a frase não muda")


func _calm_voice() -> void:
	await _queue("foto:1", "bloblo", {"coins": 3})
	check((main.get("_modal_queue") as Array).is_empty() and bool(main.call("story_card_pending")), "as lições esperam a dourada recente")
	strip.set("_since", int(strip.get("_since")) - 9000)
	check(not bool(main.call("story_card_pending")), "passados 8 s, não esperam mais")
	strip.call("show_voice", "lais", "Agora a minha vez", "next")
	await _wait(8)
	check(_text() == "Agora a minha vez" and _button() == "VoiceNext", "a fala tem a vez dela")
	strip.call("clear_voice")
	await _wait(8)
	check(_button() == "StepClaim" and _text() == "Completou!", "e o prêmio volta")


func _hand() -> void:
	var seen: Dictionary = state.get("progress").seen
	for turn in range(1, 5):
		check(seen.has("ui:prize_hand:%d" % turn) == false or turn > 1, "começa sem mãozinha contada")
		await _queue("mao:%d" % turn, "bloblo", {"coins": 1})
		check(bool(strip.get("_hand_on")) == (turn <= 3), "%dª vez: mãozinha %s" % [turn, "sim" if turn <= 3 else "não"])
		state.call("take_prizes")
		await create_timer(0.3).timeout
	check(seen.has("ui:prize_hand:3") and not seen.has("ui:prize_hand:4"), "só três vezes contadas")


func _widths() -> void:
	for size: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = size
		await _show(&"map")
		await _queue("larg:%d" % size.x, "merchant", {"coins": 65, "items": {"carrot": 3, "egg": 2}})
		for gold: bool in [true, false]:
			check(strip.is_visible_in_tree(), "%d: faixa no Mapa" % size.x)
			var mine := strip.get_global_rect()
			check(mine.position.x >= 0.0 and mine.end.x <= size.x + 0.5, "%d: faixa dentro da tela %s" % [size.x, mine])
			var others: Array[Node] = [main.find_child("MapButton", true, false), main.find_child("PlacesButton", true, false)]
			var plate := _part("StripPrize")
			if plate.visible:
				var tag := _part("StripTag")
				check(not tag.visible or not tag.get_global_rect().intersects(plate.get_global_rect()), "%d: plaquinha na etiqueta" % size.x)
				others.append_array([main.find_child("ManualButton", true, false), main.find_child("AlbumButton", true, false)])
			var faces := main.find_child("NpcRow", true, false)
			if faces != null:
				others.append_array(faces.get_children())
			for node: Node in others:
				var other := node as Control
				if other != null and other.is_visible_in_tree():
					check(not other.get_global_rect().intersects(mine) and not (plate.visible and other.get_global_rect().intersects(plate.get_global_rect())),
						"%d: faixa encosta em %s (%s)" % [size.x, other.name, "dourada" if gold else "pedido"])
			state.call("take_prizes")
			await create_timer(0.3).timeout
	root.size = Vector2i(360, 780)
	await _wait(8)


## Com animação: a festa, o toque no botão que pulsa e o pagamento único.
func _animated() -> void:
	motion.set("reduced", false)
	await _queue("vivo:1", "bloblo", {"coins": 9})
	await create_timer(1.3).timeout
	check(strip.is_visible_in_tree() and _button() == "StepClaim" and strip.scale == Vector2.ONE, "dourada no lugar depois da festa")
	var coins := _coins()
	var point := _part("StepClaim").get_global_rect().get_center()
	await _tap_at(point)
	await _tap_at(point)
	check(_coins() == coins + 9, "com animação paga no toque")
	for i in 600:
		if not bool(strip.get("dancing")):
			break
		await process_frame
	check(not bool(strip.get("dancing")), "a dança do prêmio acaba")
	check(_coins() == coins + 9, "com animação também paga uma vez (%d)" % (_coins() - coins))
	motion.set("reduced", true)
