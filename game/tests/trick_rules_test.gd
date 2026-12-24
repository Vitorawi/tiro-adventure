extends SceneTree
## Regras dos truques v3 no `GameState` (docs/plans/truques/01_JOGO.md): aula inteira e relatório conferido, show pago
## uma vez por dia, barra e nível, desafio do dia, fantasias, truques da Nina no show e save antigo. Sem tela.

const T0 := 1791936000.0

var state: Node
var round_bot: GDScript
var motor: GDScript
var failures := 0
var checks := 0
var learned_events := 0


func _initialize() -> void:
	create_timer(200).timeout.connect(func() -> void:
		print("TRICK RULES: TEMPO ESGOTADO")
		quit(1))
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHOU: ", what)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	round_bot = load("res://tests/helpers/trick_round.gd")
	motor = load("res://scripts/state/trick_play.gd")
	root.get_node("Events").trick_learned.connect(func(_id: String) -> void: learned_events += 1)
	_fresh()
	_lesson()
	_show_gates()
	_show_pay()
	_challenge_and_hats()
	_save()
	_dev()
	_links()
	print("TRICK RULES: %d verificações, %s" % [checks, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	quit(0 if failures == 0 else 1)


func _fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("dev_content_day", 10)


func _stat(key: String) -> int:
	return state.get("progress").stat(key)


func _cookies() -> int:
	return state.get("inventory").count("apple_biscuit")


func _next_day() -> void:
	state.set("test_time", float(state.get("test_time")) + 86400.0)
	state.call("update_week")
	state.get("dog").sleeping = false


func _lesson() -> void:
	check(state.call("start_trick_lesson", "sit") == "Falta Biscoito ×1", "sem biscoito não abre")
	state.get("inventory").add("apple_biscuit", 20)
	check(state.call("start_trick_lesson", "sit") == "", "abre a aula")
	var plan: Dictionary = state.call("trick_lesson_plan")
	check(plan.mode == "lesson" and plan.trick == "sit" and (plan.sequence as Array).size() == 10, "plano da aula")
	check(bool(plan.first_ever) and bool(plan.fresh) and not bool(plan.veteran), "primeira aula de todas")
	check(state.call("start_trick_lesson", "sit") != "", "uma de cada vez")
	state.call("cancel_trick_lesson", "sit")
	check(_cookies() == 20 and _stat("trick_lesson") == 0 and (state.call("trick_lesson_plan") as Dictionary).is_empty(), "sair não gasta")

	check(state.call("start_trick_lesson", "sit") == "", "recomeça")
	plan = state.call("trick_lesson_plan")
	var game: Object = round_bot.call("run", plan)
	var report: Dictionary = game.call("report")
	var faked: Dictionary = report.duplicate(true)
	faked.score = int(faked.score) + 50
	faked.results[0] = 0
	check(state.call("trick_lesson_finish", "sit", faked).has("error"), "relatório adulterado recusado")
	var half: Dictionary = report.duplicate(true)
	half.steps = int(half.steps) / 2
	half.done = false
	half.inputs = []
	check(state.call("trick_lesson_finish", "sit", half).has("error"), "aula incompleta recusada")
	check(state.call("trick_lesson_finish", "paw", report).has("error"), "outro truque recusado")
	check(_cookies() == 20 and _stat("trick_lesson") == 0, "recusa não gasta biscoito")
	# `live` de outra semente: vale o relatório refeito, não a partida passada.
	var other: Object = round_bot.call("run", motor.call("plan", "lesson", 1, 999, {"trick": "sit"}), false)
	var result: Dictionary = state.call("trick_lesson_finish", "sit", report, other)
	check(result.get("stars") == 3 and result.get("level") == 1 and result.get("level_up") and result.get("learned"), "3 estrelas e aprendeu: " + str(result))
	check(result.get("have") == 3 and result.get("need") == 8, "progresso do truque %s/%s" % [result.get("have"), result.get("need")])
	check(_cookies() == 19 and _stat("trick:sit") == 3 and _stat("trick_lesson") == 1 and _stat("trick_learned:sit") == 1, "contadores e 1 biscoito")
	check(learned_events == 1 and bool(state.get("progress").tricks.get("sit", false)), "aviso de truque novo")
	check(state.call("trick_lesson_finish", "sit", report).has("error") and _cookies() == 19, "fim repetido não cobra")

	var missed: Dictionary = round_bot.call("lesson", state, "sit", false)
	check(missed.get("stars") == 1 and missed.get("points") == 0 and not missed.get("level_up"), "sem encostar: 1 estrela: " + str(missed))
	round_bot.call("lesson", state, "sit")
	round_bot.call("lesson", state, "sit")
	state.call("start_trick_lesson", "sit")
	check(bool(state.call("trick_lesson_plan").veteran), "nível 2+ começa com anel")
	state.call("cancel_trick_lesson", "sit")


func _show_gates() -> void:
	check(state.call("start_trick_show").get("error", "") == "Aprenda Senta, Dá a pata e Deita", "faltam truques")
	round_bot.call("lesson", state, "paw")
	round_bot.call("lesson", state, "lie_down")
	check(state.call("trick_show_error") == "", "show liberado: " + str(state.call("trick_show_error")))
	state.call("dev_content_day", 5)
	check(state.call("trick_show_error") == "Continue a História", "fechado antes do capítulo 10")
	state.call("dev_content_day", 10)
	state.get("dog").sleeping = true
	check(state.call("trick_show_error") != "", "dormindo não")
	state.get("dog").sleeping = false


func _show_pay() -> void:
	state.get("progress").tricks["talk"] = true  # truque da Nina
	var coins: int = state.get("coins")
	var offer: Dictionary = state.call("start_trick_show")
	check(offer.get("level") == 1 and offer.get("first_today") and offer.plan.mode == "show", "oferta do show: " + str(offer.get("level")))
	check((offer.plan.tricks as Array).has("talk") and (offer.plan.tricks as Array).size() == 4, "inclui os da Nina: " + str(offer.plan.tricks))
	check((offer.plan.teach as Array).has("butterfly") and (offer.plan.teach as Array).has("memory"), "novidades por ver")
	for kind: String in ["tap", "cat", "rub", "pops"]:
		check((offer.plan.teach as Array).has(kind), "ensina " + kind)
	check(state.call("start_trick_show").has("error") and state.call("start_trick_lesson", "sit") != "", "uma partida de cada vez")
	state.call("cancel_trick_show")
	check(state.call("trick_show_finish", {}).has("error"), "show cancelado não paga")
	offer = state.call("start_trick_show")
	var bad: Dictionary = round_bot.call("run", offer.plan).call("report")
	bad.score = int(bad.score) * 3
	check(state.call("trick_show_finish", bad).has("error") and state.get("coins") == coins and _stat("trick_show") == 0, "inválido recusado")
	state.call("cancel_trick_show")
	var result: Dictionary = round_bot.call("show", state)
	check(result.get("paws") == 3, "dedo perfeito: 3 patinhas (%s pontos)" % result.get("score"))
	check(result.get("first_today") and result.get("show_coins") == 10, "primeiro do dia paga 10")
	check(result.get("level_up") and result.get("level") == 2 and result.get("level_coins") == 6 and result.get("xp_after") == 0, "3 patinhas sobem: " + str(result))
	check(int(state.get("coins")) == coins + int(result.coins), "moedas somam (%s)" % result.coins)
	check(result.get("new_record") and result.get("best") == result.get("score") and result.get("missing") == 0, "recorde")
	check(_stat("trick_show") == 1 and _stat("trick_show_perfect") == 1 and _stat("trick_show_use:talk") == 1, "contadores do show")
	check(result.get("biscuits") == 3, "prêmio único de 3 biscoitos")
	check(int(state.get("week").last_trick_show_day) == int(state.call("week_day")), "dia marcado")

	coins = state.get("coins")
	check(not state.call("start_trick_show").has("error"), "repetir é livre")
	state.call("cancel_trick_show")
	var again: Dictionary = round_bot.call("show", state)
	check(not again.get("first_today") and again.get("show_coins") == 0 and not again.get("photo"), "segundo sem moedas de show")
	check(again.get("biscuits") == 0 and _stat("trick_show") == 2 and _stat("trick_show_perfect") == 2, "conta, mas não repaga o prêmio único")
	check(int(state.get("coins")) == coins + int(again.coins) and int(again.coins) == int(again.level_coins) + int(again.challenge_coins), "só nível e desafio")
	var zero: Dictionary = round_bot.call("show", state, false)
	check(zero.get("paws") == 0 and zero.get("xp_gain") == 0 and zero.get("level") == again.get("level") and not zero.get("level_up"), "sem acertos não desce")
	check(int(zero.missing) > 0, "diz quanto faltou")
	_next_day()
	var tomorrow: Dictionary = round_bot.call("show", state)
	check(tomorrow.get("first_today") and tomorrow.get("show_coins") == 10, "dia seguinte paga de novo")


func _challenge_and_hats() -> void:
	var week: Object = state.get("week")
	week.play["show_challenge"] = {"day": int(state.call("week_day_number")), "kind": "perfect", "have": 0, "done": false}
	var before: Dictionary = state.call("show_challenge")
	check(before.text == "12 Perfeitos" and before.have == 0, "texto do desafio: " + str(before.text))
	var seals := int(before.seals)
	var result: Dictionary = round_bot.call("show", state)
	check(result.challenge.done_now and result.challenge_coins == 10 and int(state.call("show_challenge").seals) == seals + 1, "desafio paga e dá selo: " + str(result.challenge))
	var repeat: Dictionary = round_bot.call("show", state)
	check(repeat.challenge_coins == 0 and not repeat.challenge.done_now, "desafio só uma vez")
	_next_day()
	var fresh: Dictionary = state.call("show_challenge")
	check(not fresh.done and fresh.have == 0, "outro dia, outro desafio")

	week.play["show_level"] = 1
	week.play["show_seals"] = 0
	week.play["show_xp"] = 0
	week.play.erase("show_seen")
	week.play.erase("show_hat")
	var owned := func() -> Array:
		return (state.call("show_hats") as Array).filter(func(h: Dictionary) -> bool: return h.owned).map(func(h: Dictionary) -> String: return h.id)
	check(owned.call() == ["bandana"] and state.call("show_hat") == "bandana", "só a bandana no começo")
	week.play["show_hat"] = "bow"
	check(state.call("show_hat") == "bandana", "o antigo lacinho cai na bandana")
	week.play.erase("show_hat")
	check(state.call("use_show_hat", "crown") == "Nível 10" and state.call("show_hat") == "bandana", "trancada explica")
	check(state.call("use_show_hat", "none") == "" and state.call("show_hat") == "none", "sem fantasia")
	week.play["show_level"] = 9
	week.play["show_xp"] = 0
	var up: Dictionary = round_bot.call("show", state)
	check(up.level == 10 and (up.new_hats as Array).has("crown"), "subir ao 10 dá a coroa: %s %s" % [up.level, up.new_hats])
	check((state.call("show_hats") as Array).any(func(h: Dictionary) -> bool: return h["new"]), "selo de novidade")
	state.call("see_show_hats")
	check(not (state.call("show_hats") as Array).any(func(h: Dictionary) -> bool: return h["new"]), "vistas")
	var master: Dictionary = round_bot.call("show", state)
	check(master.master_now and (master.new_hats as Array).has("wizard") and state.call("show_progress").master, "mestre no 10: %s" % master.score)
	week.play["show_seals"] = 8
	check((owned.call() as Array).has("sailor") and (owned.call() as Array).has("jester"), "fantasias por selos")


func _save() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	var level := int(state.call("trick_show_level"))
	state.call("from_dict", saved)
	check(int(state.call("trick_show_level")) == level and state.call("show_progress").master, "o save guarda o show")
	for key: String in (saved.week.play as Dictionary).keys():
		if key.begins_with("show_"):
			saved.week.play.erase(key)
	saved.week.tutorial["lesson"] = {"id": "sit", "step": 4, "points": 8, "period": 3}
	state.call("from_dict", saved)
	check(state.call("trick_show_level") == 1 and state.call("show_hat") == "bandana" and state.call("show_progress").xp == 0, "save antigo carrega")
	state.get("inventory").add("apple_biscuit", 1)
	check(state.call("start_trick_lesson", "sit") == "", "aula abre no save antigo")
	state.call("cancel_trick_lesson", "sit")


func _dev() -> void:
	_fresh()
	state.call("dev_content_day", 1)
	state.call("dev_show_ready", 7)
	var offer: Dictionary = state.call("start_trick_show")
	check(offer.get("level") == 7 and (offer.plan.tricks as Array).size() >= 3, "DEV abre o show no nível 7")
	state.call("cancel_trick_show")
	state.call("dev_lesson_ready", "lie_down")
	check(state.call("start_trick_lesson", "lie_down") == "", "DEV abre qualquer aula")
	state.call("cancel_trick_lesson", "lie_down")
	state.call("dev_show_all_hats")
	check((state.call("show_hats") as Array).all(func(h: Dictionary) -> bool: return h.owned), "DEV dá as fantasias")
	var kind := str(state.call("show_challenge").kind)
	state.call("dev_show_new_challenge")
	check(state.call("show_challenge").kind != kind, "DEV troca o desafio")


## O truque aprendido continua ligado ao resto do jogo: Para crescer, história, Álbum, refeição e truques da Nina.
func _links() -> void:
	_fresh()
	state.call("dev_set_phase", "puppy")
	state.call("dev_content_day", 15)
	state.get("inventory").add("apple_biscuit", 20)
	var database: Node = root.get_node("Database")
	(database.get("album").photos as Array).append({"id": "h_trick_show", "section": "story", "title": "Show", "on": "trick_show"})
	var row := func(hook: String) -> Dictionary:
		for entry: Dictionary in state.call("growth_info").requirements:
			if str(entry.get("hook", "")) == hook:
				return entry
		return {}
	var goal := func(quest: String) -> int: return int(state.call("goal_value", database.get("quests")[quest].goals[0]))
	check(row.call("trick_sit").get("have") == 0 and row.call("tricks_three").get("have") == 0, "Para crescer começa zerado")
	for id: String in ["sit", "sit", "sit", "paw", "lie_down"]:
		round_bot.call("lesson", state, id)
	check(row.call("trick_sit").get("done") and row.call("tricks_three").get("done"), "Para crescer: Senta sabe bem e três truques")
	check(goal.call("week_sit") >= 3, "história: missão de aprender o Senta")
	state.call("_finish_quest", "week_sit")
	check(state.get("album").has_photo("h_first_trick"), "foto do primeiro truque (ao receber a missão do Senta)")
	state.call("dev_set_phase", "teething")
	state.get("progress").claimed_quests["nina_pipoca"] = true
	state.call("dev_add_courage", 80)
	for id: String in ["talk", "roll"]:
		var error: String = state.call("learn_trick", id)
		check(error == "", "aprende %s com a Nina: %s" % [id, error])
	var offer: Dictionary = state.call("start_trick_show")
	check(offer.has("plan") and (offer.plan.tricks as Array).has("talk") and (offer.plan.tricks as Array).has("roll"), "truques da Nina entram no show depois de aprendidos")
	state.call("cancel_trick_show")
	var result: Dictionary = round_bot.call("show", state)
	check(goal.call("week_show") >= 1, "história: missão do show")
	check(state.get("album").has_photo("h_trick_show") and result.get("photo"), "o show avisa o Álbum (h_trick_show de fixture)")
	check(_stat("trick_show_perfect") == 1, "contagem de show de 3 patinhas")
	state.call("dev_week_hour", 12)
	state.call("update_week")
	state.get("inventory").add("puppy_mash", 1)
	var meal: Dictionary = state.call("meal_trick_offer", "puppy_mash")
	check(not meal.is_empty(), "a tigela pede um truque")
	if meal.is_empty():
		return
	meal["quality"] = "perfect"
	check(state.call("feed", "puppy_mash", meal) and _stat("trick_meal") == 1 and _stat("trick_meal:" + str(meal.id)) == 1, "bônus do truque na refeição")
