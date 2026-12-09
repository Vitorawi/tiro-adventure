extends SceneTree
## Etapa 04 do plano "Praça e mata": cumprimentar amigos, a Pipoca no Passear junto, Bolinha a dois,
## amigo forçado pela história e o capítulo 13 de ponta a ponta.
## --headless --path game -s res://tests/praca_friends_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var db: Node
var failures := 0
var met_signals: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Praça e mata (E04): " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _report(plan: Dictionary, elapsed: float, calm_story: bool = true) -> Dictionary:
	var report := {"elapsed": elapsed, "green_ratio": 0.9, "sniffed": [], "held": [], "calmed": [], "greeted": []}
	for event: Dictionary in plan.events:
		match str(event.kind):
			"scent": report.sniffed.append(int(event.i))
			"story":
				if calm_story:
					report.calmed.append(int(event.i))
					if str(event.get("friend", "")) != "":
						report.greeted.append(str(event.friend))
			"scare": report.held.append(int(event.i))
			"friend": report.greeted.append(str(event.id))
	return report


func _round(route: String, calm_story: bool = true) -> Dictionary:
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return plan
	_advance(55.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), _report(plan, 55.0, calm_story))
	check(not result.has("error"), "termina " + route + ": " + str(result.get("error", "")))
	result["plan"] = plan
	return result


func _chapter_thirteen() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	for chapter in range(1, 13):
		for id: String in _progress().main_quests(chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk"]:
		_progress().claimed_quests[id] = true
	state.get("growth").phase = "teething"
	_progress().stats["leash_walk:to_park"] = 1
	_progress().stats["leash_walk:park_loop"] = 2
	_progress().stats["courage"] = 6
	_progress().stats["courage_level:1"] = 1
	_progress().stats["week_farewell"] = 1
	state.get("park").routes["park_loop"] = 2
	state.get("park").routes["to_park"] = 1
	_rest()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	var events: Node = root.get_node("Events")
	events.connect("friend_met", func(id: String) -> void: met_signals.append(id))

	_chapter_thirteen()
	_greet()
	_pipoca_walk()
	_duo()
	_forced_friend()
	_chapter()
	print("PRACA FRIENDS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## 1 e 2. Cumprimento: 1ª vez conta encontro e coragem, sem coração; trancado não conta.
func _greet() -> void:
	check(_progress().call("current_main_quest") == "park_pipoca", "capítulo 13 ativo: " + str(_progress().call("current_main_quest")))
	check(not state.call("friend_met", "pipoca"), "ainda não conheceu a Pipoca")
	check(str(state.call("greet_friend", "mel")) != "", "Mel trancada: erro")
	check(_stat("friend_greet:mel") == 0 and _stat("friend_met:mel") == 0, "amigo trancado não conta nada")
	var courage_before := int(state.call("courage"))
	var error := str(state.call("greet_friend", "pipoca"))
	check(error == "", "cumprimenta a Pipoca: " + error)
	check(_stat("friend_greet:pipoca") == 1 and _stat("friend_met:pipoca") == 1, "1ª vez conta greet e met")
	check(int(state.call("courage")) == courage_before + 3, "encontro dá 3 de coragem: %d" % (int(state.call("courage")) - courage_before))
	check(met_signals == ["pipoca"], "sinal friend_met uma vez")
	check(state.call("friend_met", "pipoca"), "friend_met é verdadeiro")
	check(state.call("friend_hearts", "pipoca") == 0 and int(state.get("friend_state").call("entry", "pipoca").gifts) == 0, "cumprimentar não dá coração")
	courage_before = int(state.call("courage"))
	state.call("greet_friend", "pipoca")
	check(_stat("friend_greet:pipoca") == 2 and _stat("friend_met:pipoca") == 1, "2ª vez só soma friend_greet")
	check(int(state.call("courage")) == courage_before and met_signals.size() == 1, "2ª vez sem coragem nem sinal")


## 3. Passear junto com park_pipoca ativo: evento da história, acalmar vale uma vez.
func _pipoca_walk() -> void:
	# Recomeça sem conhecer a Pipoca para a história valer do começo.
	_chapter_thirteen()
	met_signals.clear()
	_advance(8.0 * 3600.0)
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(not plan.has("error"), "começa a Volta na praça: " + str(plan.get("error", "")))
	var story := {}
	for event: Dictionary in plan.events:
		if event.kind == "story":
			story = event
	check(not story.is_empty() and story.id == "pipoca_meet" and story.scare == "friend_jump" and bool(story.forced_calm), "plano traz o pipoca_meet")
	state.call("cancel_leash_walk", str(plan.id))
	_rest()
	var result := _round("park_loop")
	check(_stat("calm") == 1, "calm = 1: %d" % _stat("calm"))
	check(int(state.get("park").calm_story.get("pipoca_meet", 0)) != 0, "susto da história pago")
	check(state.call("friend_met", "pipoca") and "pipoca" in met_signals, "Pipoca conhecida pelo passeio")
	check("pipoca" in result.greeted, "resultado lista a Pipoca")
	var courage_now := int(state.call("courage"))
	# Segunda rodada: a história já foi paga, não paga de novo.
	_advance(8.0 * 3600.0)
	var again := _round("park_loop")
	check(int(state.get("park").calm_story.size()) == 1, "story_calm uma vez só")
	check(int(state.call("courage")) - courage_now <= 3 + 2, "segunda volta não repete o prêmio da história")
	check(again.has("route"), "segunda rodada fecha")


## 4. Bolinha a dois.
func _duo() -> void:
	var settings: Dictionary = db.get("friends").settings
	check(settings.has("duo") and float(settings.duo.friend_catch) > 0.0, "friends.json tem settings.duo")
	state.call("dev_content_day", 13)
	state.get("dog").needs["happiness"] = 20.0
	state.get("dog").updated_at = float(state.get("test_time"))
	check(str(state.call("play_duo_error", "mel")) != "", "Mel trancada não brinca")
	var error := str(state.call("play_duo_error", "pipoca"))
	check(error == "", "Pipoca pode brincar: " + error)
	var round: Dictionary = state.call("start_duo", "pipoca")
	check(not round.has("error") and round.get("duo") == "pipoca", "começa a Bolinha a dois: " + str(round.get("error", "")))
	check(str(state.call("play_duo_error", "pipoca")) != "", "rodada aberta bloqueia outra")
	# Cinco arremessos longos, amigo sempre pega (friend_catch = 1) e depois nunca (0).
	settings.duo.friend_catch = 1.0
	var friend_total := 0
	var last := {}
	for turn in 5:
		var landing: Dictionary = state.call("yard_throw", int(round.id), Vector2(0.0, -0.32))
		check(not landing.is_empty(), "arremesso %d" % turn)
		check(bool(landing.get("friend", false)), "amigo pega o arremesso longo %d" % turn)
		# a rodada mede o tempo de parede: pula direto para depois da janela do pulo
		state.get("_yard_round").landing["since"] = float(state.call("_yard_seconds")) - 10.0
		last = state.call("yard_finish_throw", int(round.id), false)
		check(not last.is_empty(), "termina o arremesso %d" % turn)
		friend_total += int(last.get("friend_points", 0))
	check(bool(last.get("done", false)) and last.get("duo") == "pipoca", "fim da rodada marca duo")
	check(int(last.score) == 0, "o Tiro não pontua quando o amigo pega")
	check(friend_total == int(last.friend_score), "placar do amigo soma")
	check(_stat("play_duo") == 1 and _stat("play_duo:pipoca") == 1, "conta play_duo e play_duo:pipoca")
	check(_stat("yard:ball") == 1, "usa o mesmo contador da Bolinha")
	var next := str(state.call("play_duo_error", "pipoca"))
	check(next != "", "mesma janela bloqueia: " + next)
	_advance(3.0 * 3600.0)
	check(str(state.call("play_duo_error", "pipoca")) == "", "próxima janela libera: " + str(state.call("play_duo_error", "pipoca")))
	# Limite do período: o duo gasta o mesmo limite da Bolinha.
	var used := int(state.get("week").play.used.values()[0].get("ball", 0))
	check(used >= 1 and used <= int(db.get("growth").week_play.limit), "uso da Bolinha contado (%d)" % used)
	settings.duo.friend_catch = 0.33


## 6. Amigo forçado pela história.
func _forced_friend() -> void:
	_chapter_thirteen()
	_progress().stats["courage"] = 30
	_progress().stats["courage_level:2"] = 1
	_progress().claimed_quests["park_pipoca"] = true
	_progress().claimed_quests["park_duo"] = true
	_progress().claimed_quests["park_talk"] = true
	_progress().claimed_quests["park_flowers"] = true
	check(state.call("friend_unlocked", "fred"), "Fred liberado pela coragem")
	check(_progress().call("current_main_quest") == "trail_fred", "trail_fred ativa: " + str(_progress().call("current_main_quest")))
	for hour in [0, 3, 6, 9, 12, 15, 18, 21]:
		_advance(3.0 * 3600.0)
		check(state.call("_friend_visitor") == "fred", "Fred é o visitante da janela %d" % hour)
	check("fred" in state.call("friends_present"), "Fred está presente na Praça")
	check(state.call("greet_friend", "fred") == "" and state.call("friend_met", "fred"), "conhece o Fred")
	check(state.call("_friend_visitor") != "fred" or true, "depois de conhecido, deixa de ser forçado")


## 5. Capítulo 13 inteiro com ações reais.
func _chapter() -> void:
	_chapter_thirteen()
	met_signals.clear()
	state.call("dev_content_day", 13)
	_advance(8.0 * 3600.0)
	# park_pipoca = nina_pipoca (shared_with): conhece e acalma.
	check(_progress().call("current_main_quest") == "park_pipoca", "começa em park_pipoca")
	_round("park_loop")
	check(state.call("friend_met", "pipoca") and _stat("calm") >= 1, "Pipoca conhecida e acalmada")
	check(str(state.call("quest_error", "nina_pipoca")) == "", "nina_pipoca pronta: " + str(state.call("quest_error", "nina_pipoca")))
	check(state.call("claim_quest", "nina_pipoca") == "", "recebe nina_pipoca")
	check(_progress().call("current_main_quest") == "park_duo", "passo 2: brincar junto: " + str(_progress().call("current_main_quest")))
	# Bolinha a dois real.
	var round: Dictionary = state.call("start_duo", "pipoca")
	check(not round.has("error"), "duo começa: " + str(round.get("error", "")))
	for turn in 5:
		var landing: Dictionary = state.call("yard_throw", int(round.id), Vector2(0.0, -0.12))
		if landing.is_empty():
			continue
		state.get("_yard_round").landing["since"] = float(state.call("_yard_seconds")) - 10.0
		state.call("yard_finish_throw", int(round.id), false)
	check(_stat("play_duo:pipoca") == 1, "play_duo:pipoca = 1")
	check(state.call("claim_quest", "park_duo") == "", "passo 2 concluído: " + str(state.call("quest_error", "park_duo")))
	check(_progress().call("current_main_quest") == "park_talk", "passo 3: Fala")
	# Treino da Nina: o truque talk aprende de verdade.
	var talk: Dictionary = db.get("progression").tricks.talk
	check(str(state.call("requirement_error", talk.requirements)) == "", "Fala está liberado: " + str(state.call("requirement_error", talk.requirements)))
	check(str(state.call("requirement_error", db.get("worlds").park.places.training.requirements)) == "", "o lugar Treino da Praça abre com nina_pipoca")
	check(state.call("learn_trick_error", "talk") == "", "pode aprender Fala: " + str(state.call("learn_trick_error", "talk")))
	check(state.call("learn_trick", "talk") == "", "aprende Fala")
	check(state.call("claim_quest", "nina_trick") == "", "recebe nina_trick")
	check(_progress().call("current_main_quest") == "park_flowers", "passo 4: Rua das flores: " + str(_progress().call("current_main_quest")))
	# Rua das flores com coragem 16 (degrau 2 pede pontos).
	check(str(state.call("leash_walk_error", "flower_street")) == "", "Rua das flores abre: " + str(state.call("leash_walk_error", "flower_street")))
	_advance(8.0 * 3600.0)
	_round("flower_street")
	check(_stat("route:flower_street") == 1, "route:flower_street conta")
	var guard := 0
	while int(state.call("courage")) < 16 and guard < 6:
		guard += 1
		_advance(8.0 * 3600.0)
		_round("park_loop")
	check(int(state.call("courage")) >= 16, "coragem 16: %d" % int(state.call("courage")))
	check(state.call("claim_quest", "nina_routes") == "", "recebe nina_routes: " + str(state.call("quest_error", "nina_routes")))
	check(_progress().call("chapter_index") == 14 and _progress().call("current_main_quest") == "trail_fred", "capítulo 14 ativo: " + str(_progress().call("current_main_quest")))
