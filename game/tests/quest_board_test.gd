extends SceneTree
## O quadro de pedidos (`QuestBoard`): quem pede, em que ordem, o passo da vez, o que dá para entregar, prazo, novidade com
## desenho e destino, a coisa da vez (`line`) e a fala partida em pedaços.

const TEXT_MAX := 26  # letras da frase do que fazer na faixa e no balão (capítulos 1 a 17)

var failures := 0
var state: Node
var db: Node
var board: GDScript


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("QUEST BOARD · " + message)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	board = load("res://scripts/ui/quest_board.gd")
	for case: Callable in [_first_day, _many, _give, _follow, _today, _challenge, _paws, _news, _line, _targets, _talk]:
		case.call()
		board.follow("")
	print("QUEST BOARD TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- Ajudas -------------------------------------------------------------------

func fresh() -> void:
	state.reset()
	state._changed()


## Começo do capítulo, com a fase do Tiro que combina com ele e nada esperando.
func at_chapter(chapter: int) -> void:
	fresh()
	state.dev_jump_to_chapter(chapter - 1)
	if chapter >= 12:
		state.dev_set_phase("teething")
	quiet()


func quiet() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()


func keys(list: Array) -> Array:
	return list.map(func(entry: Dictionary) -> String: return str(entry.key))


func shape(entry: Dictionary, where: String) -> void:
	for field: String in ["key", "kind", "npc", "quest", "title", "bone", "steps", "now", "rewards", "talk", "give", "clock"]:
		check(entry.has(field), "%s: %s sem %s" % [where, entry.get("key", "?"), field])
	check(entry.npc != "" and not entry.steps.is_empty(), "%s: %s sem dono ou sem passos" % [where, entry.key])
	var now: int = entry.now
	check(now >= 0 and now < entry.steps.size(), "%s: %s com passo da vez %d" % [where, entry.key, now])
	for i in entry.steps.size():
		var step: Dictionary = entry.steps[i]
		check(int(step.index) == i and str(step.text) != "" and int(step.need) >= 1 and int(step.have) <= int(step.need), "%s: %s passo %d: %s" % [where, entry.key, i, str(step)])
		check(bool(step.done) == (int(step.have) >= int(step.need)), "%s: %s passo %d feito?" % [where, entry.key, i])
		if i < now:
			check(step.done, "%s: %s pulou um passo por fazer" % [where, entry.key])


# --- Casos --------------------------------------------------------------------

func _first_day() -> void:
	fresh()
	var story: Dictionary = board.story()
	check(story.key == "quest:welcome" and story.npc == "lais" and story.kind == "story" and story.bone, "1: o primeiro pedido é da Laís")
	check(board.people() == (["lais"] as Array[String]) and board.requests().size() == 1, "1: só a Laís no começo: %s" % str(keys(board.requests())))
	check(board.current().key == story.key and board.request("quest:welcome").key == story.key and board.request("quest:nada").is_empty(), "1: current e request")
	check(board.of("bloblo").is_empty() and board.following() == "", "1: a vovó ainda não pede nada")
	shape(story, "1")


func _many() -> void:
	at_chapter(16)
	var list: Array = board.requests()
	check(list[0].kind == "story" and list[0].quest == state.progress.displayed_main_quest(), "2: a história vem primeiro")
	for entry: Dictionary in list:
		shape(entry, "2")
	var names := keys(list)
	for key: String in names:
		check(names.count(key) == 1, "2: %s repetido" % key)
	var people: Array = board.people()
	for npc: String in people:
		check(people.count(npc) == 1 and not board.of(npc).is_empty(), "2: %s" % npc)
	var total := 0
	for npc: String in people:
		total += board.of(npc).size()
	check(total == list.size(), "2: todo pedido tem um rosto")
	check(people.back() == "tiro", "2: o Tiro é o último rosto: %s" % str(people))
	var order: Array = board.PEOPLE
	for i in range(1, people.size()):
		check(order.find(people[i - 1]) < order.find(people[i]), "2: ordem dos rostos: %s" % str(people))
	check(board.of("bloblo").size() >= 2, "2: a vovó tem mais de um pedido: %s" % str(keys(board.of("bloblo"))))
	# Passo da história que anda junto com a missão do personagem: um pedido só.
	at_chapter(12)
	for id: String in state.progress.main_quests(12):
		if id == "park_meet_nina":
			break
		state.dev_complete_quest(id)
	quiet()
	var story: Dictionary = board.story()
	check(story.key == "quest:nina_meet" and story.npc == "nina" and story.bone and story.kind == "story", "2: a Nina pede o passo da história: %s" % str(story.get("key")))
	check(not "quest:park_meet_nina" in keys(board.requests()) and keys(board.requests()).count("quest:nina_meet") == 1, "2: sem pedido em dobro")


func _give() -> void:
	at_chapter(3)
	for id: String in state.progress.line_quests("bloblo"):
		if id == "bloblo_stew":
			break
		state.dev_complete_quest(id)
	quiet()
	var before: Dictionary = board.request("quest:bloblo_stew")
	check(not before.is_empty() and before.kind == "extra", "3: o ensopado é um pedido da vovó")
	if before.is_empty():
		return
	var goal: Dictionary = db.quests.bloblo_stew.goals[0]
	state.inventory.add(str(goal.key), int(goal.get("target", 1)) - state.inventory.count(str(goal.key)))
	state._changed()
	var after: Dictionary = board.request("quest:bloblo_stew")
	check(not after.is_empty() and after.give and not before.give, "3: com tudo na mão o botão é Dar")
	check(keys(board.requests()).find("quest:bloblo_stew") == 1, "3: vem logo depois da história: %s" % str(keys(board.requests())))
	# A coleira: o presente do crescimento pedido pelo passo.
	at_chapter(12)
	if state.inventory.count("first_leash") == 0:
		state.inventory.add("first_leash")
	state._changed()
	var leash: Dictionary = board.story()
	check(leash.quest == "park_leash" and leash.give and board.gift() == "", "3: a coleira pedida é Dar, sem outra linha: %s" % str(leash.get("quest")))


func _follow() -> void:
	at_chapter(2)
	var extra := ""
	for entry: Dictionary in board.requests():
		if entry.kind == "extra":
			extra = entry.key
			break
	check(extra != "", "4: há um pedido extra no capítulo 2")
	if extra == "":
		return
	board.follow(extra)
	check(board.current().key == extra and board.following() == extra, "4: seguir um pedido")
	state.dev_complete_quest(extra.trim_prefix("quest:"))
	quiet()
	check(board.current().key == board.story().key and board.following() == "", "4: acabou, volta para a história")
	board.follow("quest:nada")
	check(board.current().key == board.story().key, "4: seguir o que não existe não quebra")


func _today() -> void:
	at_chapter(2)
	state.progress.stats["arrival_box"] = 1
	state.week.food_lesson = true
	state._changed()
	var today: Dictionary = board.request("today")
	check(not today.is_empty() and today.npc == "tiro" and today.kind == "today", "5: Hoje é do Tiro")
	if today.is_empty():
		return
	shape(today, "5")
	check(today.steps.size() == 3 and today.clock > 0 and today.clock <= 86400, "5: três coisas e prazo: %d, %d" % [today.steps.size(), today.clock])
	for i in today.steps.size():
		check(not board.target(today, i).is_empty(), "5: a coisa %d de Hoje tem para onde ir" % i)
	check(board.requests().back().key == "today", "5: Hoje é o último da lista")
	state.week.routine["today"]["paid"] = true
	check(board.request("today").is_empty(), "5: pago some")
	at_chapter(13)
	state.progress.stats["arrival_box"] = 1
	state.week.food_lesson = true
	state._changed()
	today = board.request("today")
	check(not today.is_empty() and not today.steps.is_empty(), "5: Hoje depois da semana do filhote")
	for i in today.get("steps", []).size():
		check(not board.target(today, i).is_empty(), "5: diária %s tem para onde ir" % today.steps[i].text)
	for entry: Dictionary in board.requests():
		if entry.kind == "weekly":
			shape(entry, "5")
			check(entry.clock > 0 and entry.npc != "tiro" and not board.target(entry).is_empty(), "5: semanal com dono, prazo e destino: %s" % str(entry.key))


func _challenge() -> void:
	fresh()
	check(board.request("challenge").is_empty(), "6: sem desafio no primeiro dia")
	at_chapter(9)
	state.progress.stats["arrival_box"] = 1
	state._changed()
	check(state.week_challenge_open(), "6: desafio aberto no capítulo 9")
	var entry: Dictionary = board.request("challenge")
	check(not entry.is_empty() and entry.npc == "bloblo" and entry.clock > 0 and not board.target(entry).is_empty(), "6: o desafio é da vovó, com prazo e destino")
	var challenge: Dictionary = state.week_challenge()
	state.week.story_challenge = {"day": state.week_day(), "count": int(challenge.target)}
	state._changed()
	check(board.request("challenge").is_empty(), "6: feito, sai da lista (o prêmio espera na fila)")
	# Ingrediente do dia: aparece aberto e some depois de feito.
	state.dev_grant_upgrade("stove")
	for day in range(state.week_day(), state.week_day() + 3):
		state.dev_week_goto(day)
		if not state.recipe_ingredient_day().is_empty():
			break
	quiet()
	var daily: Dictionary = state.recipe_ingredient_day()
	check(not daily.is_empty(), "6: há ingrediente do dia")
	if daily.is_empty():
		return
	var recipe: Dictionary = board.request("recipe")
	check(not recipe.is_empty() and recipe.npc == "bloblo" and int(recipe.rewards.coins) == int(daily.coins), "6: ingrediente do dia: %s" % str(recipe))
	state._note_daily_ingredient([daily.id], true)
	state._changed()
	check(board.request("recipe").is_empty(), "6: ingrediente feito some")
	for id: String in db.recipe_book.daily.cycle:
		var text := "Prato novo com %s" % str(load("res://scripts/state/dish_rules.gd").ingredient(id).name).to_lower()
		check(text.length() <= TEXT_MAX, "6: frase comprida: " + text)


## Só faltam as patinhas: a história espera, então a vez é do desafio (ou de Hoje, ou da própria história).
func _paws() -> void:
	at_chapter(11)
	state.dev_set_phase("puppy")
	state.progress.stats["arrival_box"] = 1
	state.week.food_lesson = true
	for id: String in state.progress.main_quests(11):
		if id == "growth_3_teething":
			break
		state.dev_complete_quest(id)
	state.progress.stats["week_farewell"] = 1
	quiet()
	var done := {}
	for row: Dictionary in state.growth_info().requirements:
		if str(row.get("counter", "")) != "well_fed_day":
			done[str(row.id)] = true
	check(board.current().key == "quest:growth_3_teething", "7: com mais coisas por fazer, a vez é da história: %s" % str(board.current().get("key")))
	state.growth.done["teething"] = done
	state._changed()
	check(state.only_paws_left(), "7: só faltam as patinhas")
	var expected := "challenge" if not board.request("challenge").is_empty() else "today"
	check(board.current().key == expected, "7: a vez é de %s: %s" % [expected, str(board.current().get("key"))])
	state.week.story_challenge = {"day": state.week_day(), "count": 99}
	state._changed()
	quiet()
	check(board.request("challenge").is_empty() and board.current().key == "today", "7: sem desafio, Hoje: %s" % str(board.current().get("key")))


func _news() -> void:
	var texts: Dictionary = db.progression.news.text
	at_chapter(18)
	for key: String in texts:
		state.news.assign([key])
		var found: Dictionary = board.news()
		check(found.get("key", "") == key and found.text == texts[key], "8: %s: %s" % [key, str(found)])
		check(found.get("icon") != null, "8: %s sem desenho" % key)
		check(not (found.get("go", {}) as Dictionary).is_empty(), "8: %s sem destino" % key)
		check(str(found.get("text", "")).length() <= TEXT_MAX, "8: %s comprida" % key)
	for chapter in range(1, 18):
		at_chapter(chapter + 1)
		state.news.assign(["chapter:%d" % chapter])
		var found: Dictionary = board.news()
		check(found.get("key", "") == "chapter:%d" % chapter and str(found.get("text", "")) != "", "8: capítulo %d: %s" % [chapter, str(found)])
		check(found.get("icon") != null and not (found.get("go", {}) as Dictionary).is_empty(), "8: capítulo %d sem desenho ou destino: %s" % [chapter, str(found)])
		check(str(found.get("text", "")).length() <= 22, "8: capítulo %d com frase comprida" % chapter)
	state.news.clear()
	check(board.news().is_empty(), "8: sem novidade")


## A coisa da vez: caixinha, prêmio, presente do Tiro, novidade, pedido.
func _line() -> void:
	at_chapter(12)
	var last := str(state.progress.main_quests(12).back())
	for id: String in state.progress.main_quests(12):
		if id != last:
			state.dev_complete_quest(id)
	quiet()
	# O atalho DEV conclui o passo sem dar a coleira: presente na mão que ninguém está pedindo agora.
	check(board.line().state == "gift" and board.line().item == "first_leash" and board.line().npc == "tiro", "9: presente do Tiro: %s" % str(board.line()))
	check(board.line(false).state == "request", "9: a tela de Missões não mostra presente que ninguém pede")
	state.deliver_growth("first_leash")
	quiet()
	check(board.line().state == "request" and board.line().request.key == board.current().key, "9: pedido: %s" % str(board.line().state))
	state.news.assign(["place:park/petshop"])
	check(board.line().state == "news" and board.line().news.key == "place:park/petshop", "9: a novidade passa na frente do pedido")
	state.dev_complete_quest(last)
	state._queue_prize({"id": "test:prize", "npc": "nina", "rewards": {"coins": 5}})
	var line: Dictionary = board.line()
	check(line.state == "prize" and not line.prizes.is_empty() and line.npc != "", "9: o prêmio passa na frente: %s" % str(line.get("state")))
	state.take_prizes()
	if not state.chapter_box().is_empty():
		check(board.line().state == "box" and board.line().npc != "", "9: caixinha depois dos prêmios")
		state.open_chapter_box()
	check(board.line().state == "news", "9: aberta a caixinha, a novidade: %s" % str(board.line().state))
	quiet()
	check(board.line().state in ["request", "gift"], "9: e volta ao pedido")


## Todo passo das missões tem para onde ir (ou a ajuda dele), até o capítulo 17.
func _targets() -> void:
	for chapter in range(1, 18):
		at_chapter(chapter)
		for id: String in state.progress.main_quests(chapter):
			var story: Dictionary = board.story()
			if story.is_empty():
				check(false, "10: capítulo %d sem pedido da história em %s" % [chapter, id])
				break
			shape(story, "10")
			for step: Dictionary in story.steps:
				if not step.done and board.target(story, step.index).is_empty():
					print("  sem destino direto (abre a ajuda): %s · %s" % [story.quest, step.text])
			state.dev_complete_quest(id)
			state.take_prizes()
	# O ponto certo: a receita na bancada; dar comida abre a roda, mas só se ela existir (senão leva a fazer).
	at_chapter(16)
	for row: Array in [["build_planks", 0, "recipe:plank"], ["build_chew", 0, "recipe:stick_chew"], ["merchant_fishing", 0, "recipe:reel_rod"],
			["cart_crate", 1, "week_cart"], ["farm_milk", 1, "cow_barn"], ["lais_fish_stew", 1, "stove"], ["farm_milk_porridge", 1, "stove"]]:
		check(str(_to(row[0], row[1]).get("place", "")) == row[2], "10: %s, passo %d: %s" % [row[0], row[1] + 1, str(_to(row[0], row[1]))])
	state.inventory.add("fish_stew", 1)
	var porridge: String = load("res://scripts/state/dish_rules.gd").call("make_id", "mingau", ["aveia", "leite", "banana"] as Array[String], 1)
	db.ensure_dish(porridge)
	state.inventory.add(porridge, 1)
	for id: String in ["lais_fish_stew", "farm_milk_porridge"]:
		check(str(_to(id, 1).get("care", "")) == "feed", "10: %s com a comida pronta vai ao Tiro: %s" % [id, str(_to(id, 1))])


func _to(id: String, step: int) -> Dictionary:
	return load("res://scripts/ui/places.gd").call("quest_target", id, db.quests[id].goals[step])


func _talk() -> void:
	check(board.talk("") == ([] as Array[String]), "11: fala vazia")
	check(board.talk("Oi!") == (["Oi!"] as Array[String]), "11: fala curta fica inteira")
	for id: String in db.quests:
		var text := " ".join(str(db.quests[id].get("dialogue", "")).split(" ", false))
		var pieces: Array = board.talk(text)
		check(" ".join(pieces) == text, "11: %s perdeu alguma coisa: %s" % [id, str(pieces)])
		for piece: String in pieces:
			check(piece.length() <= board.TALK_MAX and piece != "", "11: %s com pedaço de %d letras" % [id, piece.length()])
