extends SceneTree
## Entrega única e voo, pela faixa, pelo "Como fazer" e pelo motor; nenhum passo, capítulo ou depósito cheio abre folha.
var failures := 0
var state: Node
var main: Control
var events: Node
var ui: Script
var gains: Array[Dictionary] = []
var destinations: Array[String] = []

func _initialize() -> void: _run.call_deferred()
func frames() -> void:
	for i in 6: await process_frame
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("QUEST REWARD: " + message)
func clear_modals() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]: main.get(member).hide()
func flush() -> void:
	await frames()
	main.call("_flush_modals")
	await frames()
func has_text(node: Node, value: String) -> bool:
	for label: Label in node.find_children("*", "Label", true, false):
		if label.text == value: return true
	return false

func _run() -> void:
	for key: String in ["auto_claim", "claim_sheet"]:
		root.get_node("Database").quests.welcome.erase(key)  # aqui se mede o "Pegar" do welcome; no jogo ele se entrega sozinho
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	ui = load("res://scripts/ui/progression_ui.gd")
	Motion.reduced = true
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	events.items_gained.connect(func(items: Dictionary, coins: int, origin: Vector2) -> void: gains.append({"items": items.duplicate(), "coins": coins, "origin": origin}))
	events.world_requested.connect(func(world: String, spot: String) -> void: destinations.append(world + ":" + spot))
	await _welcome()
	await _chapter()
	await _other_claim_paths()
	await _full_storage()
	main.queue_free()
	await frames()
	Motion.reduced = false
	print("QUEST REWARD TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)

## Passo recém-terminado no começo do jogo, com o prêmio esperando.
func _welcome_done() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	main.call("show_screen", &"pet")
	await frames()
	clear_modals()
	main.find_child("NextStep", true, false).set("_tapped_at", -10000)

func _welcome() -> void:
	await _welcome_done()
	await create_timer(0.5).timeout
	var pill: Control = main.find_child("NextStep", true, false)
	var coins: int = state.get("coins")
	var mash: int = state.get("inventory").count("puppy_mash")
	var button: Button = pill.find_child("StepClaim", true, false)
	check(button != null and button.is_visible_in_tree(), "a faixa tem Pegar")
	var taken: Array[Dictionary] = []
	var listen := func(result: Dictionary) -> void: taken.append(result)
	events.prizes_taken.connect(listen)
	if button: button.pressed.emit()
	await flush()
	events.prizes_taken.disconnect(listen)
	check(not main.get("_celebration").visible, "sem folha nem cartão")
	check(state.get("coins") == coins and state.get("inventory").count("puppy_mash") == mash + 1, "ganhos exatos uma vez")
	# Quem voa agora é a dança da faixa (medida quadro a quadro no mission_motion_test); o voo antigo não sai junto.
	check(taken.size() == 1 and int(taken[0].coins) == 0 and int(taken[0].items.get("puppy_mash", 0)) == 1 and gains.is_empty(), "um prêmio pego, um voo só (%s)" % str(taken))
	check(main.get("_current_screen") == &"pet" and destinations.is_empty(), "continua nos cuidados do Tiro")

## Fim de capítulo não abre cartão: a caixinha espera na faixa (o toque dela está no strip_prize_test).
func _chapter() -> void:
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_week_hour", 19)
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_jump_to_chapter", 2)
	state.call("take_prizes")
	state.call("_changed")
	await frames()
	clear_modals()
	var chapter: int = state.get("progress").chapter_index()
	for id: String in state.get("progress").main_quests(chapter):
		state.call("_finish_quest", id)
	state.call("_changed")
	await flush()
	check(state.get("progress").chapter_index() == chapter + 1, "o capítulo fechou (%d)" % state.get("progress").chapter_index())
	check(state.call("prize_waiting", "chapter:%d" % chapter), "a caixinha do capítulo fica esperando")
	check(not main.get("_celebration").visible, "nenhum cartão de fim de capítulo abre sozinho")
	clear_modals()


## A mesma entrega pelo "Como fazer" e por quem chama o motor direto: uma vez, com voo, sem folha.
func _other_claim_paths() -> void:
	for path: String in ["help", "motor"]:
		await _welcome_done()
		var before := gains.size()
		if path == "help": load("res://scripts/ui/task_help.gd").call("_go", {"claim": "welcome"})
		else: check(ui.call("claim_quest_fx", "welcome", Vector2(100, 200)) == "", "entrega pelo motor")
		await flush()
		check(gains.size() == before + 1 and not main.get("_celebration").visible and not state.call("prize_waiting", "quest:welcome"), path + " entrega com um voo, sem folha")
		check(ui.call("claim_quest_fx", "welcome", Vector2.ZERO) != "" and gains.size() == before + 1, path + ": não entrega de novo")
		clear_modals()

## Depósito cheio: o prêmio é pego e o que não coube espera em "Presentes para guardar".
func _full_storage() -> void:
	state.call("reset")
	var db := root.get_node("Database")
	# Fixture só em memória: mantém o objetivo real e força um prêmio de depósito finito.
	var rewards: Dictionary = db.get("quests").welcome.rewards.duplicate(true)
	db.get("quests").welcome.rewards = {"coins": 5, "items": {"egg": 1}}
	var room := int(state.call("storage_capacity", "fridge"))
	state.get("inventory").add("egg", room)
	state.get("progress").seen["intro"] = true
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	await frames()
	var coins: int = state.get("coins")
	check(ui.call("claim_quest_fx", "welcome", Vector2.ZERO) == "", "pega o prêmio mesmo sem espaço")
	await flush()
	check(state.get("coins") == coins + 5 and state.get("inventory").count("egg") == room and int(state.call("pending_reward_total")) == 1, "moedas entram, o ovo espera para guardar")
	check(not main.get("_celebration").visible, "sem folha")
	db.get("quests").welcome.rewards = rewards
