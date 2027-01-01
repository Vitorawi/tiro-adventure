extends SceneTree
## A volta do passeio pelo balão (home nova, E4): ele volta sozinho e nada para o jogo (aviso, pontinho e "Ver"); Passear junto
## mostra o cartão na hora; o postal abre os Passeios; o Dar da faixa põe a coleira de qualquer aba; amigo em visita no balão.
##   --headless --path game -s res://tests/home_walk_return_test.gd

const MAX_SAY := 44

var failures := 0
var state: Node
var db: Node
var events: Node
var main: Control
var pet: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("HOME VOLTA: tempo esgotado")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME VOLTA: " + message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame


func until(done: Callable, limit: float = 5.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


func bubble(node_name: String) -> Button:
	return pet.find_child(node_name, true, false) as Button


func card() -> CanvasLayer:
	return main.get("_walk_result") as CanvasLayer


## Bem cuidado, acordado e sem nada para pegar: só sobra o que o teste quer ver no balão.
func calm() -> void:
	load("res://tests/helpers/strip_player.gd").calma(state)
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	events.sheet_close_requested.emit()
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	state.dog.sleeping = false
	for need: String in ["hunger", "happiness", "hygiene", "energy"]:
		state.dev_set_need(need, 100.0)
	state.wishes.current = {}
	state._changed()
	(pet.find_child("MoodBubble", true, false) as Control).hide()
	await wait(0.3)


## Sai e volta sozinho (o relógio do passeio vence na hora).
func trip() -> void:
	check(state.start_walk("park_loop") == "", "ele sai para passear: %s" % state.walk_error("park_loop"))
	state.walk_state.current.ready_at = state.now() - 1.0
	check(state.return_due_walk(), "e volta")


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	events = root.get_node("Events")
	Motion.reduced = true
	await _leash_from_map()
	await _open_game()
	_texts()
	await _alone()
	await _saved()
	await _rare()
	await _together()
	await _postcard()
	await _guest()
	print("HOME WALK RETURN TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _start_main() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
	for lesson: Dictionary in db.week_tutorials:  # as lições têm teste próprio
		state.week.tutorial[str(lesson.id)] = {"done": true}
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	pet = main.find_child("PetScreen", true, false)
	await wait(0.4)


func _open_game() -> void:
	state.reset()
	state.dev_start_praca()
	state.dev_unlock_everything()
	state._mark_all_seen()
	await _start_main()


func _texts() -> void:
	var ids: Array[String] = []
	for lesson: Dictionary in db.week_tutorials:
		ids.append(str(lesson.id))
		if int(lesson.get("day", 0)) < 12:
			continue
		for row: Dictionary in lesson.get("steps", []):
			check(str(row.get("say", "")).length() <= MAX_SAY, "%s: fala com %d letras (%s)" % [lesson.id, str(row.say).length(), row.say])
	check("leash_on" not in ids and "stick_give" not in ids, "coleira e graveto não têm lição: a faixa já traz o Dar")


## A faixa, no Mapa, com a coleira por dar: Dar leva ao Tiro, põe nele e já traz o próximo pedido.
func _leash_from_map() -> void:
	state.reset()
	state.dev_start_praca()
	await _start_main()
	check(int(state.goal_value({"type": "week_delivered", "key": "first_leash"})) == 0 and state.deliverable_gifts().has("first_leash"), "a coleira está na mão")
	main.call("show_screen", &"map")
	var player: Object = load("res://tests/helpers/strip_player.gd")
	var give: Array = [null]
	check(await until(func() -> bool:
		player.calma(state)
		(main.get("_modal_queue") as Array).clear()
		for member: String in ["_celebration", "_welcome"]:
			(main.get(member) as CanvasLayer).hide()
		give[0] = player.botao(main, "StepGive")
		return give[0] != null, 12.0), "a faixa traz o Dar no Mapa: %s" % (main.get("_hud").next_step.call("state")))
	if give[0] == null:
		return
	(give[0] as Button).pressed.emit()
	check(await until(func() -> bool: return not state.deliverable_gifts().has("first_leash")), "a coleira foi para ele")
	check(main.get("_current_screen") == &"pet", "e a tela é a dele")
	var next: Array = [null]
	check(await until(func() -> bool:
		player.calma(state)
		next[0] = player.botao(main, "StepGo")
		return next[0] != null, 15.0), "a faixa já traz o próximo Ir")
	check(state.progress.claimed_quests.has("park_leash"), "o passo da coleira fechou")


func _alone() -> void:
	await calm()
	main.call("show_screen", &"map")
	await wait(0.3)
	trip()
	await wait(1.2)
	check(not card().visible and (main.get("_modal_queue") as Array).is_empty(), "nenhum cartão no meio do que ela faz")
	check(str((main.get("_notice").get("_current") as Dictionary).get("text", "")) == "O Tiro voltou do passeio!", "um aviso dourado conta que ele voltou")
	check((main.get("_pet_dot") as Control).visible, "a aba Tiro ganha o pontinho")
	main.call("show_screen", &"pet")
	await calm()
	check(await until(func() -> bool: return bubble("CollectWalk").is_visible_in_tree()), "o balão dele mostra o passeio: %s" % [pet.call("_wanted")])
	check(str(pet.call("_wanted").pill) == "Ver", "com Ver")
	state.dev_set_need("hygiene", 10.0)
	check(str(pet.call("_wanted").kind) == "walk", "o Ver vem antes do banho")
	state.dev_set_need("hygiene", 100.0)
	var coins: int = state.coins
	var bag: Dictionary = state.inventory.counts.duplicate()
	bubble("CollectWalk").pressed.emit()
	check(await until(func() -> bool: return card().visible), "Ver abre o cartão da volta")
	check(state.coins == coins and state.inventory.counts == bag, "o prêmio já tinha entrado: ver não paga de novo")
	(card().find_child("CloseResult", true, false) as Button).pressed.emit()
	await calm()
	check(not state.walk_result_unseen() and str(pet.call("_wanted").kind) != "walk", "visto uma vez, o balão não volta")


func _saved() -> void:
	trip()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	state.from_dict(saved)
	await _start_main()
	await calm()
	check(state.walk_result_unseen() and str(pet.call("_wanted").pill) == "Ver", "fechou antes de ver: o balão continua")
	check(not card().visible, "e nenhum cartão abre sozinho ao entrar")
	state.mark_walk_result_shown()


func _rare() -> void:
	await calm()
	trip()
	state.walk_state.pending_return.result["rare"] = "plaid_bow"
	state._changed()
	events.walk_result_requested.emit()
	check(await until(func() -> bool: return card().visible), "raro: Ver abre o cartão")
	check(card().find_child("RareStar", true, false) != null, "em festa, com a estrela")
	card().hide()
	check(not state.walk_result_unseen(), "e fica visto")


func _together() -> void:
	await calm()
	main.call("show_screen", &"map")
	state.dev_leash_ready("park_loop")
	var result: Dictionary = state.dev_leash_walk("park_loop", false)
	check(not result.has("error"), "passeou junto: %s" % result.get("error", ""))
	check(await until(func() -> bool: return card().visible), "Passear junto mostra o cartão na hora")
	card().hide()


func _postcard() -> void:
	await calm()
	main.call("show_screen", &"pet")
	check(state.start_walk("park_loop") == "", "sai de novo: %s" % state.walk_error("park_loop"))
	await wait(0.4)
	var open := bubble("AwayOpen")
	check(open.is_visible_in_tree() and open.size.x >= 200.0 and open.size.y >= 120.0, "o postal inteiro é o botão")
	for id: String in ["ManualButton", "AlbumButton"]:
		var side := pet.find_child(id, true, false) as Control
		if side != null and side.is_visible_in_tree():
			check(not side.get_global_rect().intersects(open.get_global_rect()), "%s não encosta no postal" % id)
	open.pressed.emit()
	check(await until(func() -> bool: return main.find_child("CancelWalk", true, false) != null), "o toque abre os Passeios, com o Chamar de volta")
	check(main.get("_current_screen") == &"pet", "sem sair da tela dele")
	state.cancel_walk()


func _guest() -> void:
	state.wishes.done_count = 1  # sem nenhum atendido, o primeiro (carinho) volta sempre
	state.wishes.current = {}
	await calm()
	var entry: Dictionary = state.friend_state.entry("pipoca").duplicate(true)
	entry.visit_pending = true
	entry.visit_gift = {"coins": 5, "items": {}}
	state.friend_state.friends["pipoca"] = entry
	state._changed()
	await calm()
	check(await until(func() -> bool: return bubble("VisitBubble").is_visible_in_tree()), "a Pipoca aparece no balão: %s" % [pet.call("_wanted")])
	check(str(pet.call("_wanted").pill) == "Oi!", "com Oi!")
	var coins: int = state.coins
	bubble("VisitBubble").pressed.emit()
	check(state.coins == coins + 5 and not bool(state.friend_state.entry("pipoca").visit_pending), "recebe o presente e a visita acaba (na Casa também)")
	check((pet.find_child("MoodLabel", true, false) as Label).text == "A Pipoca veio brincar!", "ele conta quem veio")
	pet.call("_greet_guest")
	check(state.coins == coins + 5, "paga uma vez só")
