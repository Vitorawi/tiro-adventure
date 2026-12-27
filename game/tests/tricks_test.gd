extends SceneTree
## Validação transacional, persistência e interação real do treino da Etapa 10.
var state: Node
var db: Node
var failures: int = 0
var announcements: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Truques: " + message)

## Leva o cartão atual até o anel e desenha o gesto dele (certo) ou um gesto errado.
func _card(track: Node, right: bool) -> void:
	var index: int = track.call("current_index")
	var card: Dictionary = track.call("cards")[index]
	var guard := 0
	while float(card.arrive) - float(track.get("time")) > 0.1 and guard < 400:
		track.call("tick", 0.05)
		guard += 1
	var kind := str(card.gesture)
	if not right:
		kind = "up" if kind != "up" else "down"
	var now := float(track.get("time"))
	for points: PackedVector2Array in load("res://tests/helpers/gesture_samples.gd").call("strokes", kind):
		track.call("draw_stroke", points, now - 0.3, now - 0.05)
	await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", 1791936000.0)
	state.call("reset")
	var p: RefCounted = state.get("progress")
	check(state.call("learn_trick", "talk") != "" and p.tricks.is_empty(), "história bloqueia treino")
	check(state.call("learn_trick", "invalid") != "" and state.call("perform_trick", "invalid") != "", "ids inválidos")
	p.claimed_quests.nina_pipoca = true
	p.claimed_quests.main_2_order = true
	p.claimed_quests["park_leash"] = true
	p.claimed_quests["park_first_walk"] = true
	check(state.call("learn_trick_error", "talk") == "Quando ele for Dentinhos", "Fala espera os Dentinhos")
	state.get("growth").phase = "young"
	check(state.call("learn_trick_error", "talk") == "", "Fala abre após Pipoca")
	check(state.call("learn_trick", "roll") != "", "a sequência da Nina começa com Fala")
	root.get_node("Events").connect("trick_learned", func(_id: String) -> void: announcements += 1)
	root.get_node("Events").connect("sheet_requested", func(_title: String, content: Control) -> void:
		content.free())
	var cards: Array = load("res://scripts/ui/play_box.gd").call("items", "nina")
	check(cards.size() == 4 and str(cards[0].reason) == "" and str(cards[0].note) == "Novo!" and str(cards[1].reason) == "Primeiro o Fala",
			"a caixa da Nina: o Fala aberto e o Rola à espera dele: " + str(cards))
	var started := Time.get_ticks_msec()
	var training: Control = load("res://scenes/ui/trick_training/trick_training.tscn").instantiate()
	training.set("trick_id", "talk")
	root.add_child(training)
	await process_frame
	var track: Node = training.find_child("TrickTrack", true, false)
	check(track != null, "o treino tem o trilho de cartões")
	# Primeira vez: o 1º cartão para no anel e a mãozinha mostra o gesto; o trilho só volta a correr ao acertar.
	for i in 400:
		track.call("tick", 0.05)
		if track.get("held"):
			break
	check(track.get("held") == true and track.call("current_index") == 0, "o 1º cartão para no anel esperando o gesto")
	check((training.get("_hint") as Label).text.begins_with("Desenhe assim"), "a fala explica o gesto")
	var frozen := float(track.get("time"))
	for i in 60:
		track.call("tick", 0.1)
	check(is_equal_approx(float(track.get("time")), frozen), "o trilho fica parado com a mãozinha")
	await _card(track, false)
	check(track.get("held") == true and track.call("current_index") == 0 and training.get("hits") == 0, "gesto errado não passa o cartão guiado")
	check((training.get("_feedback") as Label).text.contains("mãozinha"), "erro pede para seguir a mãozinha")
	await _card(track, true)
	check(track.get("held") == false and training.get("hits") == 1, "acertou: a mão some e o trilho volta a correr")
	for i in 2:
		await _card(track, false)
	check(training.get("hits") == 1 and p.tricks.is_empty(), "gesto errado: sem custo/progresso")
	for i in 40:
		track.call("tick", 0.1)
	check((training.get("_button") as Button).visible, "rodada errada oferece tentar de novo")
	training.call("attempt")
	for i in 3:
		await process_frame
	for i in 40:
		track.call("tick", 0.1)
		check(track.get("held") == false, "na segunda rodada não há mais mãozinha")
	for i in 3:
		await _card(track, true)
		check(training.get("hits") == i + 1, "cada cartão certo conta um acerto")
		if i < 2:
			check(p.tricks.is_empty(), "um/dois acertos não aprendem")
	for i in 40:
		track.call("tick", 0.1)
	check(p.tricks.get("talk", false) and p.stat("trick_learned") == 1 and announcements == 1, "3 acertos aprendem/anunciam uma vez")
	check(Time.get_ticks_msec() - started < 30000, "primeiro aprendizado em menos de 30 s")
	check(state.call("learn_trick", "talk") != "" and announcements == 1, "aprender repetido sem prêmio/contador")
	training.queue_free()
	await process_frame
	state.get("dog").needs.happiness = 40.0
	state.get("dog").updated_at = state.call("now")
	check(state.call("perform_trick", "talk") == "", "executa aprendido")
	check(is_equal_approx(state.get("dog").get_need("happiness", state.call("now")), 43.0), "+3 felicidade")
	check(p.stat("trick") == 1 and p.stat("trick:talk") == 1, "contadores total e específico")
	check(state.call("perform_trick", "talk") != "" and p.stat("trick") == 1, "recarga evita repetição")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	p = state.get("progress")
	check(p.tricks.talk and state.call("perform_trick_error", "talk") != "", "save preserva aprendizado e timestamp")
	state.set("test_time", state.get("test_time") + 119)
	check(state.call("perform_trick_error", "talk") != "", "119 s ainda bloqueado")
	state.set("test_time", state.get("test_time") + 1)
	check(state.call("perform_trick_error", "talk") == "", "120 s libera")
	var phase_of := {"talk": "teething", "roll": "explorer", "jump": "explorer", "spin": "young"}
	for id: String in ["roll", "jump", "spin"]:
		var def: Dictionary = db.get("progression").tricks[id]
		if id == "roll":  # Praça e mata: Rola, Tiro! abre pela coragem (degrau 4), não pela fase
			check(not def.requirements.has("bond") and int(def.requirements.courage_level) == 4, "truque roll abre pelo degrau 4 de coragem")
			state.call("dev_add_courage", 100)
		else:
			check(not def.requirements.has("bond") and str(def.requirements.growth) == phase_of[id], "truque %s abre pela fase" % id)
		state.get("growth").phase = "newborn"
		check(state.call("learn_trick_error", id) != "" or id == "roll", "fase abaixo " + id)
		state.get("growth").phase = "adult"
		check(state.call("learn_trick", id) == "", "aprende na fase " + id)
		check(state.call("perform_trick", id) == "", "recargas independentes " + id)
	check(p.stat("trick_learned") == 4, "quatro truques da Nina")
	state.call("set_sleeping", true)
	check(state.call("perform_trick", "talk") != "", "sono bloqueia executar")
	p.tricks.erase("spin")
	check(state.call("learn_trick", "spin") != "", "sono bloqueia aprender")
	state.call("set_sleeping", false)
	state.get("walk_state").current = {"id": "park_loop", "ready_at": state.call("now") + 600.0}
	check(state.call("perform_trick", "talk") == state.call("away_text") and state.call("learn_trick", "spin") == state.call("away_text"), "passeio em andamento bloqueia ambos")
	state.get("walk_state").current = {}
	state.get("walk_state").current = {}
	await _clothes()
	var places: Script = load("res://scripts/ui/places.gd")
	check(places.call("goal_target", {"type":"stat","key":"trick_learned"}).get("place") == "training", "Ir aprender aponta Treino")
	check(places.call("goal_target", {"type":"stat","key":"trick"}).get("screen") == "pet", "Ir executar aponta Tiro")
	check(db.get("quests").nina_trick.order == 40 and db.get("quests").nina_friends.order == 70 and db.get("quests").nina_roll.order == 80, "linha Nina preserva amigos")
	# Receber missão duas vezes ou reabrir o save não repete as recompensas.
	for id: String in db.get("quests"):
		if id.begins_with("nina_") and int(db.get("quests")[id].order) < 40:
			p.claimed_quests[id] = true
	p.claimed_quests["park_duo"] = true
	p.claimed_quests["park_treat"] = true
	p.claimed_quests["bloblo_chest"] = true  # passo da linha da Nina desde a etapa 08
	var coins: int = state.get("coins")
	state.call("_changed")  # completa sozinha; o prêmio espera o toque
	check(p.claimed_quests.has("nina_trick") and state.get("coins") == coins, "missão do truque completa e guarda o prêmio")
	check(state.call("claim_quest", "nina_trick") == "", "pegar o prêmio do truque")
	check(p.claimed_quests.has("nina_trick") and state.get("coins") == coins + 15, "missão do truque paga uma vez")
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	p = state.get("progress")
	check(state.call("claim_quest", "nina_trick") != "" and state.get("coins") == coins + 15, "recompensa única persistida")
	check(p.feature_unlocked("tricks"), "feature abre ao receber missão")
	var wish: Dictionary = db.get("wishes").wishes.trick
	check(wish.goal.key == "trick" and state.call("requirement_error", wish.requirements) == "", "desejo usa contador e história reais")
	check(not db.get("routines").daily.has("legacy") and not db.get("routines").daily.missions.has("trick"), "truques ficam nos desejos; rotinas só da fazenda")
	var room: Control = load("res://scenes/levels/room/room.tscn").instantiate()
	room.set("room_id", "park")
	room.set("world_id", "park")
	root.add_child(room)
	await process_frame
	var target: Vector2 = room.call("nearest_floor_point", Vector2(634, 1638))
	var start: Vector2 = room.call("nearest_floor_point", Vector2(519, 1657))
	check(target.distance_to(Vector2(634, 1638)) < 16 and not room.call("find_path", start, target).is_empty(), "lugar do treino alcançável sem mudar obstáculos")
	room.queue_free()
	await process_frame
	print("TRICKS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)

func _clothes() -> void:
	# Roupa é visível nos corpos jovem/adulto; o filhote já a oculta desde a etapa 05.
	state.call("dev_set_phase", "adult")
	var p: RefCounted = state.get("progress")
	for id: String in ["yellow_bow", "red_scarf", "rain_coat"]:
		p.collection[id] = true
		state.call("equip", id)
	var target := TextureRect.new()
	root.add_child(target)
	var animator: Node = load("res://scripts/ui/pet_animator.gd").new()
	root.add_child(animator)
	animator.call("setup", target)
	for clip: String in ["give_paw", "bark", "roll_over", "happy_jump", "chase_tail"]:
		animator.call("react", StringName(clip))
		check(str(animator.get("_clip")) == clip, "animação existente " + clip)
		for slot: String in ["head", "neck", "body"]:
			check(animator.get("_clothes")[slot].visible == (clip in ["give_paw", "bark"]), "camada " + slot + " " + clip)
		animator.call("_finish_clip")
		check(animator.get("_clothes").head.visible, "roupas voltam após " + clip)
	check(p.equipped == {"head":"yellow_bow","neck":"red_scarf","body":"rain_coat"}, "três slots preservados")
	animator.queue_free()
	target.queue_free()
	await process_frame
