extends SceneTree
## Etapa 08 do plano "Praça e mata": o capítulo 17 (bicicleta, Rola, Mirante), o passeio em dupla, o Para crescer do
## Aventureiro com o grupo Passeios e o que vem depois (Prado, lanterna e Caverna, Vila no capítulo 18).
## --headless --path game -s res://tests/praca_explorer_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var db: Node
var places: GDScript
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Praça e mata (E08): " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _inv() -> RefCounted:
	return state.get("inventory")


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _hungry() -> void:
	state.get("dog").needs["hunger"] = 10.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _world_error(world: String) -> String:
	return str(places.call("world_error", world))


## Começo do capítulo 17: tudo até o 16 recebido, Praça e Natureza abertas, coragem Destemido (48).
func _chapter_seventeen() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", true)
	state.call("reset")
	state.set("test_time", T0)
	for chapter in range(1, 17):
		for id: String in _progress().main_quests(chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes"]:
		_progress().claimed_quests[id] = true
	state.get("growth").phase = "teething"
	state.call("dev_add_coins", 5000)
	for upgrade in ["stove", "chicken_coop", "cow_barn", "farm", "workbench", "warehouse", "forest_open"]:
		_progress().owned[upgrade] = true
	state.call("dev_add_courage", 48)
	state.call("dev_content_day", 17)
	_rest()
	state.call("_changed")


func _report(plan: Dictionary, elapsed: float) -> Dictionary:
	return (load("res://scripts/state/leash_rules.gd") as GDScript).call("report_for", plan, root.get_node("Database").get("leash"), "perfect", elapsed)


func _round(route: String, buddy: String = "") -> Dictionary:
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route, buddy)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return plan
	_advance(55.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), _report(plan, 55.0))
	check(not result.has("error"), "termina " + route + ": " + str(result.get("error", "")))
	return result


func _hearts(id: String, gifts: int) -> void:
	var friend_state: RefCounted = state.get("friend_state")
	var entry: Dictionary = friend_state.call("entry", id).duplicate(true)
	entry["gifts"] = gifts
	friend_state.get("friends")[id] = entry


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	places = load("res://scripts/ui/places.gd")
	state.set_script(load("res://tests/friend_clock.gd"))
	_chapter_seventeen()
	_data()
	_bike()
	_lookout_and_lantern()
	_buddy()
	_growth()
	_after()
	_story()
	print("PRACA EXPLORER TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _data() -> void:
	check((db.call("growth_problems") as Array).is_empty(), "growth.json coerente: %s" % [db.call("growth_problems")])
	check((db.call("leash_problems") as Array).is_empty(), "leash.json coerente: %s" % [db.call("leash_problems")])
	var ids: Array[String] = []
	for req: Dictionary in db.get("growth").phases[3].requirements:
		ids.append(str(req.id))
	check(str(db.get("growth").phases[3].id) == "explorer", "a fase 3 é o Aventureiro")
	check(ids == ["leash", "courage", "walks", "routes", "friends", "tricks", "run", "care_smart", "meals", "milk_meal", "fish_meal", "days", "key"], "requisitos do Aventureiro: %s" % str(ids))
	check(db.get("walks").walks.creek_walk.name == "Caminho do Prado", "creek_walk virou o Caminho do Prado")
	check(db.get("items").has("lantern") and FileAccess.file_exists("res://assets/sprites/ui/icons/item_lantern.png"), "lanterna existe com ícone")
	var lantern: Dictionary = db.get("recipes").lantern
	check(int(lantern.inputs.plank) == 1 and int(lantern.inputs.brick) == 2 and int(lantern.inputs.shiny_pebble) == 1 and lantern.inputs.size() == 3, "receita da lanterna")


## 1. Bicicleta: o susto da história vem DENTRO do passeio do Mirante (3º e último junto): sempre faz o Tiro fugir; acalmar vale os 2 pontos, uma vez.
func _bike() -> void:
	check(_progress().call("current_main_quest") == "lookout_roll", "capítulo 17 começa pelo Rola: " + str(_progress().call("current_main_quest")))
	check(not db.get("quests").has("lookout_scare"), "o passo do susto saiu: a bicicleta mora no Mirante")
	check(state.call("learn_trick", "talk") == "", "ensina o Fala")
	check(str(state.call("learn_trick_error", "roll")) == "", "Rola abre pela coragem: " + str(state.call("learn_trick_error", "roll")))
	check(state.call("learn_trick", "roll") == "", "ensina o Rola")
	check(_progress().call("current_main_quest") == "lookout_walk", "o Rola se entregou sozinho: passo do Mirante")
	check(bool(state.call("leash_required", "park_lookout")) and not bool(state.call("leash_required", "sunset_walk")), "só o Mirante é pedido junto")
	check(state.call("leash_walk_error", "park_lookout") == "", "mirante liberado: " + str(state.call("leash_walk_error", "park_lookout")))
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", "park_lookout")
	check(not plan.has("error"), "começa o Mirante: " + str(plan.get("error", "")))
	var story := {}
	for event: Dictionary in plan.events:
		if str(event.kind) == "story":
			story = event
	check(str(story.get("id", "")) == "bike" and str(story.get("scare", "")) == "bike" and bool(story.get("forced_calm", false)), "o plano traz a bicicleta: " + str(story))
	state.call("cancel_leash_walk", str(plan.id))
	var no_story: Dictionary = state.call("start_leash_walk", "sunset_walk")
	var in_sunset := false
	for event: Dictionary in no_story.get("events", []):
		in_sunset = in_sunset or str(event.kind) == "story"
	check(not in_sunset, "o Pôr do sol não leva a bicicleta")
	state.call("cancel_leash_walk", str(no_story.id))
	check(_inv().call("count", "shiny_pebble") == 0, "ainda sem pedrinha brilhante")
	var calm_before := _stat("calm")
	var courage_before: int = int(state.call("courage"))
	_advance(8.0 * 3600.0)
	var result := _round("park_lookout")
	check(_stat("calm") > calm_before, "acalmar conta calm")
	check(str(result.get("story", "")) == "bike", "o resultado marca o susto da história")
	check(bool(state.get("park").calm_story.get("bike", false)), "a bicicleta fica registrada")
	check(int(state.call("courage")) - courage_before >= 2 + 14, "os 2 da bicicleta e os 14 de chegar lá em cima entram: %d" % (int(state.call("courage")) - courage_before))
	check(int(state.call("courage")) >= 70 and _progress().call("current_main_quest") == "park_check", "o Mirante fecha o Aventureiro (70) e se entrega sozinho; próximo: Tudo pronto?: %d" % int(state.call("courage")))
	check(int((result.get("items", {}) as Dictionary).get("shiny_pebble", 0)) >= 1 and _inv().call("count", "shiny_pebble") >= 1, "1ª vez no mirante dá a pedrinha brilhante: " + str(result.get("items")))


## 2. Mirante e lanterna.
func _lookout_and_lantern() -> void:
	check(state.call("leash_walk_error", "park_lookout") == "", "mirante liberado: " + str(state.call("leash_walk_error", "park_lookout")))
	# Lanterna: só depois do Aventureiro.
	_inv().call("add", "plank", 2)
	_inv().call("add", "brick", 4)
	check(str(state.call("cook_many_error", "lantern", 1)) != "", "lanterna ainda trancada antes do Aventureiro")
	state.get("growth").phase = "explorer"
	check(str(state.call("cook_many_error", "lantern", 1)) == "", "lanterna na bancada: " + str(state.call("cook_many_error", "lantern", 1)))
	check(str(state.call("cook_many", "lantern", 1)) == "", "faz a lanterna")
	state.call("dev_finish_timers")
	state.call("collect", "workbench")
	check(_inv().call("count", "lantern") == 1, "lanterna na mochila")
	state.get("growth").phase = "teething"
	# A garantia, a bicicleta e o cume pagam só na 1ª vez.
	var pebbles: int = _inv().call("count", "shiny_pebble")
	var courage_before: int = int(state.call("courage"))
	_advance(8.0 * 3600.0)
	var second := _round("park_lookout")
	check(_stat("leash_walk:park_lookout") == 2, "mirante contado")
	check(int(state.call("courage")) - courage_before <= 7, "a bicicleta e o cume não pagam de novo: %d" % (int(state.call("courage")) - courage_before))
	var extra: int = int((second.get("items", {}) as Dictionary).get("shiny_pebble", 0))
	check(_inv().call("count", "shiny_pebble") == pebbles + extra, "a garantia é só da 1ª vez")


## 3. Passeio em dupla.
func _buddy() -> void:
	check((state.call("leash_buddies") as Array).is_empty(), "sem corações, ninguém vai junto")
	check(str(state.call("leash_buddy_error", "mel")) != "", "Mel sem coração recusa: " + str(state.call("leash_buddy_error", "mel")))
	check(str(state.call("leash_buddy_error", "pipoca")) != "", "Pipoca sem coração recusa")
	_rest()
	var refused: Dictionary = state.call("start_leash_walk", "park_lookout", "mel")
	check(refused.has("error"), "start_leash_walk recusa parceiro sem coração")
	check(not (state.get("park").leash_open as Dictionary).has("id"), "a rodada recusada não abre nada")
	_hearts("mel", 1)
	_hearts("pipoca", 1)
	_hearts("fred", 1)
	_hearts("bolota", 1)
	check("mel" in state.call("leash_buddies"), "Mel com coração vai junto")
	check(state.call("leash_buddy_text", "mel") == "Mel: achados em dobro", "texto do efeito: " + str(state.call("leash_buddy_text", "mel")))
	# Mel: cada achado do cheiro em dobro.
	_rest()
	_advance(8.0 * 3600.0)
	var plan: Dictionary = state.call("start_leash_walk", "park_lookout", "mel")
	check(not plan.has("error") and str(plan.buddy.id) == "mel" and str(plan.buddy.effect) == "double_scent_finds", "plano com a Mel: " + str(plan.get("buddy", plan)))
	var scents := 0
	for event: Dictionary in plan.events:
		scents += 1 if str(event.kind) == "scent" else 0
	_advance(55.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), _report(plan, 55.0))
	var total := 0
	for item: String in result.items:
		total += int(result.items[item])
	check(str(result.get("buddy", "")) == "mel" and total == scents * 2, "achados em dobro: %d achados em %d cheiros" % [total, scents])
	# Pipoca: um cheiro a mais.
	state.get("progress").stats["leash_walk:park_loop"] = maxi(1, int(state.get("progress").call("stat", "leash_walk:park_loop")))  # a 1ª vez é calma
	_rest()
	var plain_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	var plain_scents := 0
	for event: Dictionary in plain_plan.events:
		plain_scents += 1 if str(event.kind) == "scent" else 0
	state.call("cancel_leash_walk", str(plain_plan.id))
	_rest()
	var pipoca_plan: Dictionary = state.call("start_leash_walk", "park_loop", "pipoca")
	var pipoca_scents := 0
	var friend_events := 0
	for event: Dictionary in pipoca_plan.events:
		pipoca_scents += 1 if str(event.kind) == "scent" else 0
		friend_events += 1 if str(event.kind) == "friend" else 0
	check(pipoca_scents > 0 and pipoca_scents <= plain_scents + 1, "Pipoca soma até um cheiro: %d → %d" % [plain_scents, pipoca_scents])
	check(friend_events == 0, "a Pipoca que já vai junto não aparece de novo no caminho")
	state.call("cancel_leash_walk", str(pipoca_plan.id))
	# Fred: cheiros logo no começo. Bolota: aviso maior.
	_rest()
	var fred_plan: Dictionary = state.call("start_leash_walk", "forest_trail", "fred")
	var latest := 0.0
	for event: Dictionary in fred_plan.events:
		if str(event.kind) == "scent":
			latest = maxf(latest, float(event.t))
	check(latest <= 0.9 - 0.15 + 0.001, "Fred: cheiros até %.2f" % latest)
	state.call("cancel_leash_walk", str(fred_plan.id))
	_rest()
	var bolota_plan: Dictionary = state.call("start_leash_walk", "sunset_walk", "bolota")
	check(absf(float(bolota_plan.get("warn_seconds", 0.0)) - (float(db.get("leash").warn_seconds) + 0.6)) < 0.001, "Bolota: aviso maior")
	state.call("cancel_leash_walk", str(bolota_plan.id))
	# Antes do degrau 4 ninguém vai junto.
	var saved := _stat("courage")
	_progress().stats["courage"] = 30
	check((state.call("leash_buddies") as Array).is_empty() and str(state.call("leash_buddy_error", "mel")) != "", "antes do degrau 4 não há dupla")
	_progress().stats["courage"] = saved
	for id in ["mel", "pipoca", "fred", "bolota"]:
		_hearts(id, 0)


func _row(id: String) -> Dictionary:
	for row: Dictionary in state.call("growth_info").requirements:
		if str(row.id) == id:
			return row
	return {}


## 4. Para crescer do Aventureiro: cada requisito novo sobe com a ação real.
func _growth() -> void:
	_chapter_seventeen()
	var info: Dictionary = state.call("growth_info")
	check(str(info.next.id) == "explorer", "próxima fase: Aventureiro")
	check(int(_row("courage").need) == 70 and int(_row("walks").need) == 5 and int(_row("routes").need) == 4 and int(_row("friends").need) == 3, "números: coragem 70, 5 passeios, 4 caminhos, 3 amigos")
	check(int(_row("days").need) == 5 and int(_row("milk_meal").need) == 1 and int(_row("fish_meal").need) == 1 and int(_row("tricks").need) == 5, "números: 5 patinhas, leite 1, ensopado 1, 5 truques")
	check(not bool(_row("courage").done) and int(_row("courage").have) == 48, "coragem 48 de 70")
	var grouper: GDScript = load("res://scripts/ui/growth_ui.gd")
	for id in ["courage", "walks", "routes", "friends"]:
		check(str(grouper.call("group_of", _row(id))) == "walks", "grupo Passeios: " + id)
	check(not bool(state.call("growth_info").ready), "ainda não está pronto")
	state.call("dev_add_courage", 22)
	check(_row("courage").done, "coragem 70 cumpre")
	for route in ["park_loop", "flower_street", "forest_trail", "sunset_walk"]:
		_advance(8.0 * 3600.0)
		_round(route)
	check(int(_row("routes").have) == 4 and _row("routes").done, "4 caminhos diferentes: %d" % int(_row("routes").have))
	check(not _row("walks").done, "4 passeios ainda não bastam")
	_advance(8.0 * 3600.0)
	state.call("start_walk", "park_loop")  # "Deixar passear" vale igual ao junto
	_advance(float(db.get("walks").walks.park_loop.seconds) + 1.0)
	check(bool(state.call("return_due_walk", false)), "o Tiro volta")
	check(int(_row("walks").have) == 5 and _row("walks").done, "5 passeios, junto ou deixando: %d" % int(_row("walks").have))
	_hearts("pipoca", 1)
	_hearts("fred", 3)
	check(int(_row("friends").have) == 2 and not _row("friends").done, "2 amigos")
	_hearts("mel", 1)
	check(_row("friends").done, "3 amigos com coração")
	_progress().stats["trick_learned"] = 5
	check(_row("tricks").done, "5 truques")
	check(not _row("run").done, "a Corrida é do Aventureiro e ainda falta")
	_progress().stats["play_run"] = 1  # a partida real é coberta em play_week_test
	check(_row("run").done, "Corrida no quintal")
	for i in 3:
		state.call("_gain_moment", "smart", "test", false)
	check(_row("care_smart").done, "3 momentos de Esperteza")
	_inv().call("add", "oat", 2)
	_inv().call("add", "banana", 2)
	_inv().call("add", "milk", 2)
	check(str(state.call("cook_dish", "mingau", ["oat", "banana", "milk"])) == "", "cozinha o mingau com leite")
	state.call("dev_finish_timers")
	state.call("collect", "stove")
	var dish := ""
	for item_id: String in _inv().get("counts"):
		if item_id.begins_with("dish_mingau") and int(_inv().call("count", item_id)) > 0:
			dish = item_id
	_hungry()
	check(dish != "" and state.call("feed", dish), "o Tiro come o mingau")
	check(_row("milk_meal").done, "prato com leite")
	_inv().call("add", "fish_stew", 1)
	_advance(7200.0)
	_hungry()
	check(state.call("feed", "fish_stew") and _row("fish_meal").done, "ensopado de peixe")
	_progress().stats["well_fed_day"] = _stat("well_fed_day") + 5
	check(_row("days").done, "5 patinhas na fase")
	_inv().call("add", "growth_kibble", 3)
	for i in 3:
		_advance(7200.0)
		_hungry()
		state.call("feed", "growth_kibble")
	check(_row("meals").done, "ração de crescimento")
	_inv().call("add", "stick_chew", 1)
	_inv().call("add", "first_leash", 1)
	check(state.call("deliver_growth", "first_leash") == "" and state.call("deliver_growth", "stick_chew") == "", "entrega a coleira e o graveto")
	check(bool(state.call("growth_info").ready), "tudo feito: pronto para crescer: " + str(state.call("grow_error")))
	check(state.call("grow") == "" and state.get("growth").phase == "explorer", "grow → Aventureiro")


## 5. Depois do Aventureiro: Prado e Caverna sozinhos.
func _after() -> void:
	check(not bool(state.call("has_upgrade", "cave_open")), "Caverna fechada sem coragem 110 e lanterna")
	var points: int = int(state.call("courage"))
	state.call("dev_add_courage", maxi(0, 90 - points))
	state.call("_sync_auto_grants")
	check(bool(state.call("has_upgrade", "meadow_open")), "coragem 90 abre o Prado sozinho")
	state.call("dev_add_courage", maxi(0, 115 - int(state.call("courage"))))
	state.call("_sync_auto_grants")
	check(not bool(state.call("has_upgrade", "cave_open")), "sem lanterna a Caverna segue fechada: " + str(state.call("upgrade_error", "cave_open")))
	_inv().call("add", "lantern", 1)
	state.call("_sync_auto_grants")
	check(bool(state.call("has_upgrade", "cave_open")), "lanterna + coragem 110 abrem a Caverna")
	check(_inv().call("count", "lantern") == 1, "a lanterna não é consumida")
	check(str(state.call("walk_lock_error", "creek_walk")) == "", "o Caminho do Prado abre: " + str(state.call("walk_lock_error", "creek_walk")))


## 6. A história depois do capítulo 17 anda até o 21 sem passo impossível.
func _story() -> void:
	_chapter_seventeen()
	_progress().stats["courage"] = 70
	for id in ["lookout_roll", "lookout_walk"]:
		_progress().claimed_quests[id] = true
	check(_progress().call("current_main_quest") == "park_check", "o 17 pede conferir o Para crescer: " + str(_progress().call("current_main_quest")))
	state.call("finish_growth_check")
	check(_progress().call("current_main_quest") == "growth_6_explorer", "último passo do 17: " + str(_progress().call("current_main_quest")))
	state.get("growth").phase = "explorer"
	check(state.call("claim_quest", "growth_6_explorer") == "", "recebe o Aventureiro: " + str(state.call("quest_error", "growth_6_explorer")))
	check(int(_progress().call("chapter_index")) == 18, "capítulo 18 ativo (A Vila): " + str(_progress().call("chapter_index")))
	check(_world_error("village") == "", "a Vila abre no capítulo 18: " + _world_error("village"))
	var quests: Dictionary = db.get("quests")
	var guard := 0
	while int(_progress().call("chapter_index")) < 21 and guard < 80:
		guard += 1
		var id := str(_progress().call("current_main_quest"))
		check(id != "", "há passo no capítulo %d" % int(_progress().call("chapter_index")))
		if id == "":
			break
		_satisfy(id, quests)
		if quests[id].has("shared_with"):
			check(_progress().call("current_main_quest") != id, "o passo %s andou pela linha" % id)
			if _progress().call("current_main_quest") == id:
				break
			continue
		var reason := str(state.call("quest_error", id))
		check(reason == "", "o passo %s é possível: %s" % [id, reason])
		if reason != "":
			break
		state.call("claim_quest", id)
	check(int(_progress().call("chapter_index")) >= 21, "andou até o capítulo 21 (chegou ao %d)" % int(_progress().call("chapter_index")))


func _satisfy(id: String, quests: Dictionary) -> void:
	var quest: Dictionary = quests[id]
	if quest.has("shared_with"):
		var target := str(quest.shared_with)
		var line := str(_progress().call("quest_line", target))
		var guard := 0
		while str(state.call("quest_error", target)) != "" and guard < 20:
			guard += 1
			var step := str(_progress().call("current_line_quest", line))
			if step == "" or step == target:
				break
			_satisfy(step, quests)
			state.call("claim_quest", step)
		_satisfy(target, quests)
		state.call("claim_quest", target)
		return
	for goal: Dictionary in quest.goals:
		match str(goal.type):
			"stat":
				if bool(goal.get("fresh", false)):
					_progress().stats[str(goal.key)] = _stat(str(goal.key)) + int(goal.get("target", 1))
				else:
					_progress().stats[str(goal.key)] = maxi(_stat(str(goal.key)), int(goal.get("target", 1)))
			"deliver", "have":
				_inv().call("add", str(goal.key), int(goal.get("target", 1)))
			"owned":
				_progress().owned[str(goal.key)] = true
			"courage":
				var missing := int(goal.get("target", 0)) - int(state.call("courage"))
				if missing > 0:
					state.call("dev_add_courage", missing)
			"quest":
				_progress().claimed_quests[str(goal.key)] = true
			"growth":
				state.get("growth").phase = str(goal.key)
	state.call("_changed")
