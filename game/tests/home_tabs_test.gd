extends SceneTree
## Home nova, E6: as quatro abas com a mesma faixa e o mesmo jeito de avisar. Nada encosta na faixa do Mapa (nas três
## larguras), a mãozinha no Ir para quem fica parado, onde o aviso sai em cada aba e o que cada selo quer dizer.
## Casca real; `Motion.reduced` ligado, menos no caso de animação.

const SIZES: Array[Vector2i] = [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]
const ROOM := 8.0  # folga pedida entre a faixa (com a plaquinha) e a pílula, os rostos e os selos deles

var failures := 0
var state: Node
var events: Node
var db: Node
var main: Control
var strip: Control
var worlds: Control
var notice: Object
var board: GDScript
var motion: GDScript
var seen: Dictionary = {}  # que feitios de faixa foram medidos


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME_TABS: " + message)


func _wait(frames := 4) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	db = root.get_node("Database")
	motion = load("res://scripts/ui/motion.gd")
	motion.set("reduced", true)
	board = load("res://scripts/ui/quest_board.gd")
	root.size = SIZES[0]
	_setup()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(8)
	strip = main.find_child("NextStep", true, false)
	worlds = main.find_child("WorldsScreen", true, false)
	notice = main.get("_notice")
	for case: Callable in [_room, _room_moves, _idle, _idle_arrow, _notices, _badges, _lessons]:
		await _fresh()
		await case.call()
	motion.set("reduced", false)
	print("HOME TABS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


# --- preparação ----------------------------------------------------------------------

## Capítulo 5, filhote, sem lições nem cerimônias na frente.
func _setup() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	for npc: String in db.npcs:  # sem a apresentação abrindo sozinha no Sítio
		state.get("progress").seen["npc_intro:" + npc] = true
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_jump_to_chapter", 4)
	state.call("dev_set_phase", "puppy")
	state.call("finish_food_lesson")
	for lesson: Dictionary in db.week_tutorials:
		state.get("week").tutorial[lesson.id] = {"done": true}
	for phase: String in state.get("growth").ceremonies:
		state.get("growth").ceremonies[phase].seen = true
	state.get("prizes").reset()
	state.get("news").clear()
	board.call("follow", "")


func _fresh() -> void:
	events.emit_signal("sheet_close_requested")
	_setup()
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	strip.call("clear_voice")
	# O relógio da parada corre sozinho no Mapa: cada caso começa do zero.
	(strip.get("_hinted") as Dictionary).clear()
	strip.set("_hint", "")
	worlds.set("_idle", 0.0)
	main.call("show_screen", &"pet")
	state.call("_changed")
	await _settle()


func _settle() -> void:
	await _wait(6)
	main.call("_check_row2")
	await _wait()


func _changed() -> void:
	state.call("_changed")
	await _settle()


func _go(world: String) -> void:
	events.emit_signal("world_requested", world, "")
	await create_timer(0.7).timeout
	await _settle()
	check(main.get("_current_screen") == &"map" and worlds.get("current_world") == world, "chegou em %s" % world)


func _show(screen: StringName) -> void:
	main.call("show_screen", screen)
	await _settle()


func _queue(id: String, npc: String, rewards: Dictionary, extra: Dictionary = {}) -> void:
	var entry := {"id": id, "npc": npc, "rewards": rewards}
	entry.merge(extra, true)
	state.call("_queue_prize", entry)
	await _changed()


func _part(node_name: String) -> Control:
	return strip.find_child(node_name, true, false) as Control


func _press(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await _wait()


# --- 1. Nada encosta na faixa do Mapa -------------------------------------------------

## O que mora embaixo da faixa: a pílula, o botão dos lugares, os rostos e o que cada rosto carrega (selo).
func _neighbors() -> Dictionary:
	var result := {}
	for id: String in ["MapButton", "PlacesButton"]:
		var node := main.find_child(id, true, false) as Control
		if node.is_visible_in_tree():
			result[id] = node.get_global_rect()
	for face: Node in main.find_child("NpcRow", true, false).get_children():
		if not (face as Control).is_visible_in_tree():
			continue
		result[str(face.name)] = (face as Control).get_global_rect()
		for badge: Node in face.get_children():
			if badge is Control and (badge as Control).is_visible_in_tree():
				result["selo de " + str(face.name)] = (badge as Control).get_global_rect().merge(result.get("selo de " + str(face.name), (badge as Control).get_global_rect()))
	return result


## As peças da faixa, com a arte que passa da plaquinha.
func _pieces() -> Dictionary:
	var result := {"faixa": strip.get_global_rect()}
	for id: String in ["StripPrize", "StripTag", "StripGlow"]:
		var node := _part(id)
		if node.is_visible_in_tree():
			var art := node.get_node_or_null("Art") as Control
			result[id] = node.get_global_rect() if art == null else art.get_global_transform() * Rect2(Vector2.ZERO, art.size)
	return result


func _measure(context: String) -> void:
	check(strip.is_visible_in_tree(), context + ": a faixa aparece")
	var pieces := _pieces()
	var neighbors := _neighbors()
	check(neighbors.has("PlacesButton") and neighbors.size() >= 3, "%s: há vizinhos para medir (%s)" % [context, neighbors.keys()])
	var screen := Rect2(Vector2.ZERO, main.size)
	for id: String in pieces:
		for other: String in neighbors:
			var a: Rect2 = pieces[id]
			var b: Rect2 = neighbors[other]
			check(not a.intersects(b), "%s: %s encosta em %s (%s × %s)" % [context, id, other, a, b])
			check(b.position.y - a.end.y >= ROOM - 0.6, "%s: folga de %s até %s é %.1f" % [context, id, other, b.position.y - a.end.y])
	var names := neighbors.keys()
	for i in names.size():
		check(screen.encloses((neighbors[names[i]] as Rect2).grow(-0.5)), "%s: %s fora da tela" % [context, names[i]])
		for j in range(i + 1, names.size()):
			if str(names[j]).ends_with(str(names[i])):
				continue  # o selo mora no canto do próprio rosto
			check(not (neighbors[names[i]] as Rect2).grow(-0.5).intersects(neighbors[names[j]]), "%s: %s em cima de %s" % [context, names[i], names[j]])
	seen["linhas:%d" % (_part("StepText") as Label).text.split("\n").size()] = true
	if pieces.has("StripPrize"): seen["plaquinha"] = true
	if pieces.has("StripGlow"): seen["dourada"] = true
	if strip.size.y > 58.5: seen["alta"] = true


func _room() -> void:
	for size: Vector2i in SIZES:
		root.size = size
		await _wait(6)
		for world: String in ["farm", "park"]:
			await _go(world)
			if world == "park" and worlds.get("current_world") != "park":
				continue
			var at := "%d %s" % [size.x, world]
			for entry: Dictionary in board.call("requests"):
				board.call("follow", str(entry.key))
				await _changed()
				_measure("%s, pedido \"%s\"" % [at, (_part("StepText") as Label).text.replace("\n", " ")])
			board.call("follow", "")
			state.get("news").append("chapter:4")
			await _changed()
			check(strip.call("state") == "news", at + ": novidade à vista (veio %s)" % strip.call("state"))
			_measure(at + ", novidade")
			state.get("news").clear()
			state.get("inventory").add("chew_ring", 1)
			await _changed()
			check(strip.call("state") == "gift", at + ": presente à vista (veio %s)" % strip.call("state"))
			_measure(at + ", presente")
			state.get("inventory").remove("chew_ring", 1)
			await _queue("faixa:1", "bloblo", {"coins": 15, "items": {"egg": 2}}, {"bone": true})
			_measure(at + ", dourada")
			await _queue("faixa:2", "lais", {"coins": 40, "items": {"carrot": 3}})
			_measure(at + ", várias")
			state.get("prizes").reset()
			await _changed()
			notice.notify("error", "Falta espaço no Silo: abra lugar para 3 Cenouras")
			await _settle()
			check(notice.node_on_screen() == strip, at + ": o aviso usa a faixa")
			_measure(at + ", aviso")
			notice.finish_current()
			strip.call("show_voice", "bloblo", "Uma fala bem comprida, dessas que nem no menor tamanho cabem em duas linhas da faixa, só para medir", "next")
			await _settle()
			_measure(at + ", fala comprida")
			strip.call("clear_voice")
			await _settle()
			# O selo mais alto de todos, no primeiro rosto da coluna.
			var face := main.find_child("NpcRow", true, false).get_child(0)
			face.call("setup", face.get("npc_id"), "secret")
			main.call("_sync_strip_room")
			await _wait()
			_measure(at + ", selo Segredo")
			worlds.set("_header_key", "")
			worlds.call("_refresh_header")
			await _wait()
			if world == "farm":
				await _unlock_park()
	for kind: String in ["linhas:1", "linhas:2", "plaquinha", "dourada", "alta"]:
		check(seen.has(kind), "a medida passou por: " + kind)
	root.size = SIZES[0]
	await _wait(6)


## A Praça com gente: a Nina e o botão da turma.
func _unlock_park() -> void:
	state.get("progress").stats["leash_training"] = 1
	for id: String in db.quests:
		if str(db.quests[id].get("kind", "")) == "main" and int(db.quests[id].get("chapter", 99)) <= 13:
			state.get("progress").claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["friend_met:pipoca"] = 1
	state.get("prizes").reset()
	state.get("news").clear()
	state.call("_mark_all_seen")
	await _changed()


## Sem faixa a barra sobe; com animação ela chega ao lugar certo e volta.
func _room_moves() -> void:
	await _go("farm")
	motion.set("reduced", false)
	var bar := worlds.find_child("WorldBar", true, false) as Control
	var down := bar.offset_top
	check(down >= 66.0, "com a faixa a barra desce (%.0f)" % down)
	strip.set("shown_on_screen", false)
	await create_timer(0.8).timeout
	check(not strip.visible and is_zero_approx(bar.offset_top), "sem a faixa ela sobe (%.0f)" % bar.offset_top)
	strip.set("shown_on_screen", true)
	await create_timer(0.8).timeout
	check(is_equal_approx(bar.offset_top, down), "e desce de novo (%.0f)" % bar.offset_top)
	_measure("depois da animação")
	motion.set("reduced", true)


# --- 2. Parada no Mapa ----------------------------------------------------------------

func _hand_shown() -> bool:
	var hand := strip.get_node_or_null("PrizeHand") as Control
	return hand != null and hand.is_visible_in_tree()


func _arrow() -> bool:
	var room := main.find_child("World_" + str(worlds.get("current_world")), true, false)
	return room != null and room.get("_pointer") != null and is_instance_valid(room.get("_pointer"))


## Um pedido cujo botão é Ir, seguido na faixa; "" se não houver outro além dos que já foram.
func _follow_go(used: Array) -> String:
	for entry: Dictionary in board.call("requests"):
		if entry.give or (board.call("target", entry) as Dictionary).is_empty() or str(entry.key) in used:
			continue
		board.call("follow", str(entry.key))
		await _changed()
		if _part("StepGo").is_visible_in_tree():
			return str(entry.key)
	return ""


func _idle() -> void:
	await _go("farm")
	var first := await _follow_go([])
	check(first != "", "há um pedido com Ir")
	worlds.set("_idle", 0.0)
	worlds.call("advance_idle", 5.0)
	await _wait()
	check(not _hand_shown(), "5 s: ainda nada")
	worlds.call("advance_idle", 11.0)
	await _wait()
	check(_hand_shown() and not _arrow(), "15 s: a mãozinha no Ir, sem seta")
	if _hand_shown():
		var tip: Vector2 = strip.get_node("PrizeHand").get("position") + Vector2(27.0, 3.0) + strip.global_position
		check(_part("StepGo").get_global_rect().has_point(tip), "a ponta do dedo cai no Ir (%s em %s)" % [tip, _part("StepGo").get_global_rect()])
		var palm := (strip.get_node("PrizeHand") as Control).get_global_rect().grow(-4.0)
		for face: Node in main.find_child("NpcRow", true, false).get_children():
			check(not palm.intersects((face as Control).get_global_rect()), "a mão não tapa o rosto (%s)" % face.name)
	await _changed()
	check(_hand_shown(), "o jogo mudar por baixo não apaga a mão")
	await _press(Vector2(180.0, 500.0))
	check(not _hand_shown(), "o próximo toque apaga")
	await create_timer(2.8).timeout
	check(not _hand_shown(), "e ela não volta sozinha")
	worlds.call("advance_idle", 16.0)
	await _wait()
	check(not _hand_shown() and not _arrow(), "uma vez por pedido")
	events.emit_signal("sheet_close_requested")
	await _settle()
	var second := await _follow_go([first])
	check(second != "", "há um segundo pedido com Ir")
	worlds.call("advance_idle", 16.0)
	await _wait()
	check(_hand_shown(), "pedido novo, ajuda nova")
	# Prêmio que chega toma o lugar: a mão do Ir sai junto com o Ir (a do Pegar só vem depois de 2,3 s).
	await _queue("parada:1", "bloblo", {"coins": 3})
	check(_part("StepClaim").is_visible_in_tree() and not _hand_shown(), "a dourada chegou: a mão do Ir sai")


## Sem Ir à vista a seta de sempre continua; com a mãozinha de uma lição na tela, nenhuma das duas.
func _idle_arrow() -> void:
	var quest := str(state.get("progress").current_main_quest())
	var places := load("res://scripts/ui/places.gd") as GDScript
	var target: Dictionary = places.call("quest_target", quest)
	await _go(str(target.get("world", "farm")))
	strip.set("shown_on_screen", false)
	await _wait()
	(worlds.get("_hinted") as Dictionary).clear()
	var other: Control = (load("res://scripts/ui/guide_hand.gd") as GDScript).new()
	main.add_child(other)
	other.call("tap", Vector2(180.0, 400.0), 0.0)
	await _wait()
	worlds.call("advance_idle", 16.0)
	await _wait()
	check(other.is_visible_in_tree() and not _arrow() and not _hand_shown(), "com a mãozinha do guia na tela, nenhuma outra ajuda")
	other.free()
	worlds.call("advance_idle", 16.0)
	await _wait()
	check(_arrow() and not _hand_shown(), "sem Ir à vista, a seta de sempre (%s)" % str(target))
	strip.set("shown_on_screen", true)


# --- 3. Onde o aviso sai --------------------------------------------------------------

func _notices() -> void:
	for id: String in ["fridge", "silo", "warehouse", "chest"]:
		state.get("progress").owned[str(db.progression.storage[id].building)] = true
	for item: String in ["carrot", "carrot_seed", "wood", "stick", "egg", "potato"]:
		if db.items.has(item):
			state.get("inventory").add(item, 3)
	await _changed()
	for size: Vector2i in SIZES:
		root.size = size
		await _wait(6)
		await _show(&"map")
		notice.notify("info", "Aviso no Mapa")
		await _settle()
		check(notice.node_on_screen() == strip and strip.get_global_rect().end.y < 200.0, "%d: no Mapa o aviso sai em cima" % size.x)
		notice.finish_current()
		await _show(&"bag")
		check(not strip.is_visible_in_tree(), "%d: na Mochila não há faixa" % size.x)
		var list := main.find_child("BagScreen", true, false).get("_list") as Object
		var measured := 0
		for depot: String in ["fridge", "silo", "warehouse", "chest"]:
			list.call("choose_storage", depot)
			await _settle()
			var expand := main.find_child("ExpandStorage", true, false) as Control
			for text: String in ["Aviso na Mochila", "Um aviso bem mais comprido, que precisa de duas linhas para caber"]:
				notice.notify("info", text)
				await _settle()
				var toast: Control = main.get_node("Toast")
				check(notice.node_on_screen() == toast and not strip.is_visible_in_tree(), "%d: na Mochila o aviso sai embaixo" % size.x)
				var rect := toast.get_global_rect()
				check(rect.end.y <= (main.find_child("BagTab", true, false) as Control).get_global_rect().position.y, "%d: acima da barra de abas (%s)" % [size.x, rect])
				if expand != null and expand.is_visible_in_tree():
					measured += 1
					check(not rect.intersects(expand.get_global_rect()), "%d: o aviso não cobre Ampliar (%s, %s)" % [size.x, depot, expand.get_global_rect()])
				notice.finish_current()
			list.call("choose_storage", depot)  # de volta a Tudo
		check(measured > 0, "%d: havia um Ampliar para medir" % size.x)
	root.size = SIZES[0]
	await _wait(6)


# --- 4. Um selo, um sentido -----------------------------------------------------------

## O que cada selo mostra na aba aberta agora: {pet, map, tasks, bag} = "" (apagado), "•" ou o número.
func _marks() -> Dictionary:
	main.call("_refresh_tasks_badge")
	var result := {}
	for pair: Array in [["pet", "_pet_dot"], ["map", "_map_badge"], ["tasks", "_tasks_badge"], ["bag", "_bag_dot"]]:
		var mark := main.get(pair[1]) as Label
		result[pair[0]] = "" if not mark.visible else (mark.text if mark.text != "" else "•")
	return result


## Confere o selo `tab` nas quatro abas: `want` nas outras três, apagado na própria.
func _expect(tab: String, want: String, context: String) -> void:
	for screen: String in ["pet", "map", "tasks", "bag"]:
		await _show(StringName(screen))
		check(main.get("_current_screen") == StringName(screen), "%s: a aba %s abre" % [context, screen])
		var got := str(_marks()[tab])
		var right := "" if screen == tab else want
		check(got == right, "%s: selo de %s com a aba %s aberta é \"%s\" (veio \"%s\")" % [context, tab, screen, right, got])


func _badges() -> void:
	state.set("unlimited_storage", false)
	state.get("inventory").from_dict({})
	for world: String in state.get("finds").worlds:
		state.get("finds").worlds[world].pending = 0
		state.get("finds").worlds[world].next_at = state.call("now") + 99999
	for plot: Dictionary in state.get("plots"):
		plot.crop = ""
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("dog").sleeping = true  # dormindo ele não pede comidinha
	state.get("progress").stats.erase("open:album")  # e o Álbum ainda não avisa das fotos
	await _show(&"map")
	var before := _marks()
	check(before.pet == "" and before.map == "" and before.tasks == "" and before.bag == "", "nada pedindo nem pronto: nenhum selo (%s)" % str(before))
	# Mapa: quantas coisas prontas para pegar.
	var past: float = state.call("now") - 10.0
	for i in 2:
		state.get("plots")[i] = {"crop": "carrot", "planted_at": past - 100.0, "ready_at": past}
	await _expect("map", "2", "duas cenouras prontas")
	check(_marks().tasks == "" and _marks().bag == "", "colheita não acende Missões nem Mochila")
	for i in 2:
		state.get("plots")[i].crop = ""
	await _expect("map", "", "nada pronto")
	# Missões: quantos prêmios esperando.
	await _queue("selo:1", "bloblo", {"coins": 3})
	await _queue("selo:2", "lais", {"coins": 3})
	await _expect("tasks", "2", "dois prêmios esperando")
	check(_marks().map == "", "prêmio não acende o Mapa")
	state.get("prizes").reset()
	await _changed()
	await _expect("tasks", "", "prêmios pegos")
	# Mochila: só presente sem lugar. Item novo, mesmo com o depósito cheio, não acende.
	var depot := str(state.call("storage_of", "carrot"))
	state.get("inventory").add("carrot", int(state.call("storage_capacity", depot)))
	await _changed()
	await _expect("bag", "", "item novo e depósito cheio")
	state.call("_grant_automatic", "selo:3", {"items": {"carrot": 2}})
	await _changed()
	check(not (state.get("economy").pending as Dictionary).is_empty(), "o presente ficou esperando lugar")
	await _expect("bag", "•", "presente para guardar")
	state.get("inventory").from_dict({})
	state.call("claim_pending_rewards")
	await _changed()
	await _expect("bag", "", "presente guardado")
	# Tiro: ele quer algo lá.
	state.get("inventory").from_dict({})
	state.get("inventory").add("chew_ring", 1)
	await _changed()
	check(not (state.call("deliverable_gifts") as Array).is_empty(), "o mordedor é para o Tiro")
	await _expect("pet", "•", "presente na mão")
	state.get("inventory").from_dict({})
	await _changed()
	await _expect("pet", "", "presente dado")


## Pronto para crescer também é um pedido dele, mesmo de barriga cheia; e nenhuma lição fala de dentro da Mochila.
func _lessons() -> void:
	await _show(&"bag")
	state.call("dev_complete_growth_reqs")
	await _changed()
	if state.call("grow_error") == "":
		check(_marks().pet == "•", "pronto para crescer acende a aba Tiro")
	else:
		check(false, "o Tiro devia estar pronto para crescer: " + str(state.call("grow_error")))
	var inside := ["BagScreen", "BagFilters", "BagGrid", "BagRecipeBook", "ExpandStorage", "PendingGifts", "StoreGifts", "NotebookTab_fridge",
		"NotebookTab_silo", "NotebookTab_warehouse", "NotebookTab_chest", "NotebookTab_special"]
	for lesson: Dictionary in db.week_tutorials:
		var targets: Array[String] = [str(lesson.get("anchor", ""))]
		for step: Dictionary in lesson.get("steps", []):
			targets.append(str(step.get("target", "")))
			check(str(step.get("screen", "")) != "bag", "%s: passo dentro da Mochila" % lesson.id)
		check(str(lesson.get("resume", {}).get("screen", "")) != "bag", "%s: lição que mora na Mochila" % lesson.id)
		for target: String in targets:
			check(target not in inside and not target.begins_with("Item_") and not target.begins_with("BagGrid"), "%s: aponta para dentro da Mochila (%s)" % [lesson.id, target])
