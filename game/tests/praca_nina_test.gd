extends SceneTree
## Capítulo 12 de ponta a ponta com as ações e a UI reais: coleira -> cartão trancado da Praça começa a caminhada (o
## treino é a ida) -> "Chegamos na Praça!" / "Entrar na Praça" -> Nina (3 falas, a 2ª com dois cartões) -> "Vamos!" abre
## o passeio DIRETO (sem treino) -> fim do capítulo 12 -> Pipoca. Só um `leash_walk` entre a Nina e a Pipoca.
## Também: apresentação fechada no meio e saves antigos carregados por `to_dict`/`from_dict` de verdade.
##   godot --headless --path game -s res://tests/praca_nina_test.gd

const T0 := 1791957600.0
const DT := 1.0 / 30.0

var failures := 0
var state: Node
var db: Node
var main: Control
var leash: GDScript
var places: GDScript
var rules: GDScript
var chapters: Array[int] = []
var finished: Array[Dictionary] = []


## O "Entendi": o da faixa do topo, ou o do balãozinho.
func _guide_button(guide: Node) -> Button:
	var voice := main.find_child("VoiceNext", true, false) as Button
	return voice if voice != null and voice.is_visible_in_tree() else guide.find_child("TutorialAccept", true, false) as Button


func _initialize() -> void:
	_run.call_deferred()
	create_timer(280.0).timeout.connect(func() -> void:
		push_error("PRACA NINA: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("PRACA NINA: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _progress() -> RefCounted:
	return state.get("progress")


func _main() -> String:
	return str(_progress().call("current_main_quest"))


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func game() -> Control:
	return leash.call("running") as Control


func step(walk: Control, seconds: float = DT) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["hunger"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	leash = load("res://scripts/ui/leash_walk.gd")
	places = load("res://scripts/ui/places.gd")
	rules = load("res://scripts/state/leash_rules.gd")
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	var events := root.get_node("Events")
	events.connect("chapter_completed", func(index: int) -> void: chapters.append(index))
	events.connect("leash_walk_finished", func(result: Dictionary) -> void: finished.append(result))
	await frames(2)
	state.call("dev_start_teething")
	check(state.call("grow") == "", "cresce para Dentinhos")
	check(state.call("claim_quest", "growth_3_teething") == "", "prêmio do crescimento")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	await _chapter_twelve()
	await _closed_midway()
	await _repeat_training()
	_old_saves()
	print("PRACA NINA TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Joga o treino como um bom jogador (robô do Passear junto), parando no cartão final.
func _autoplay_training(walk: Control) -> void:
	var bot: GDScript = load("res://tests/helpers/leash_bot.gd")
	var done := {}
	var guard := 0
	while is_instance_valid(walk) and guard < 12000 and str(walk.get("state")) != "training_done":
		guard += 1
		var wait := str(walk.get("_tut_wait"))
		if str(walk.get("state")) == "tutorial":
			if wait == "duck":
				walk.call("duck_press")
			else:
				walk.call("jump_press")
		elif str(walk.get("state")) == "walk":
			bot.call("apply_due", walk, float(walk.get("_clock")), done, [])
		step(walk)


## Joga o passeio inteiro com o robô, como a tela mandaria.
func _autoplay_walk(walk: Control) -> void:
	var bot: GDScript = load("res://tests/helpers/leash_bot.gd")
	var done := {}
	var guard := 0
	while is_instance_valid(walk) and not bool(walk.get("finished")) and guard < 9000:
		guard += 1
		if str(walk.get("state")) == "walk":
			bot.call("apply_due", walk, float(walk.get("_clock")), done, [])
		step(walk)
	check(guard < 9000, "o passeio termina")


## Coleira pela tela do item: "Dar" fecha a folha (nada de "Você não tem") e abre o convite, cujo "Ir" começa a ida.
func _give_leash() -> void:
	main.call("show_screen", &"bag")
	root.get_node("Events").sheet_requested.emit("Coleira", load("res://scripts/ui/sheet_builder.gd").call("item_detail", "first_leash"))
	await frames(6)
	var give := main.find_child("GiveGrowth_first_leash", true, false) as Button
	check(give != null and give.is_visible_in_tree(), "a tela da coleira tem o Dar")
	if give == null:
		return
	give.pressed.emit()
	check(int(state.get("inventory").call("count", "first_leash")) == 0, "a coleira foi para o Tiro")
	var celebration := main.get("_celebration") as CanvasLayer
	var waited := 0
	while not celebration.visible and waited < 40:
		waited += 1
		await create_timer(0.1).timeout
	check(not bool(main.get_node("Sheet").call("is_open")), "a tela da coleira fechou")
	check(celebration.visible and waited < 20, "o convite abre logo (%d)" % waited)
	var title := celebration.find_child("RibbonTitle", true, false) as Label
	check(title != null and title.text == "Coleira no Tiro!", "título do convite")
	var go := celebration.find_child("Primary", true, false) as Button
	check(go != null and go.text in ["Ir até a Praça", "Ir"], "botão do convite")
	_rest()
	if go == null:
		return
	go.pressed.emit()
	await frames(8)
	var walk := game()
	check(walk != null and bool(walk.get("_training")) and bool(walk.get("_arrival")), "o convite começa a ida direto, sem tela no meio")
	if walk != null:
		walk.call("cancel")
	await frames(8)
	_quiet()


func _chapter_twelve() -> void:
	# 1. Coleira: Dar no Tiro (ação real). NÃO abre a Praça: o passo seguinte é a ida a pé.
	check(_main() == "park_leash", "capítulo 12 começa pela coleira: " + _main())
	await _give_leash()
	check(_main() == "park_training", "coleira entregue; próximo: Até a Praça: " + _main())
	check(str(places.call("world_error", "park")) != "", "a coleira não abre a Praça")
	check(str(places.call("world_error", "park")) == "Passeie com a Laís até a Praça", "motivo legível: " + str(places.call("world_error", "park")))
	check(str(places.call("world_leash_route", "park")) == "training", "o único que falta é a caminhada de treino")
	var target: Dictionary = places.call("quest_target", "park_training")
	check(str(target.get("leash", "")) == "training", "o Ir leva à caminhada: " + str(target))
	check(str(load("res://scripts/ui/progression_ui.gd").call("quest_place_name", target)) == "Praça", "o destino se chama Praça")
	check(str(load("res://scripts/ui/progression_ui.gd").call("quest_go_text", target)) == "Ir até a Praça", "botão: Ir até a Praça")
	check(not bool(_progress().call("npc_visible", "dog_pipoca")), "a Pipoca ainda não está na Praça")
	check(str(state.call("leash_walk_error", "park_loop")) != "", "o passeio da Nina ainda não abre")
	# 2. O cartão trancado da Praça, no seletor do Mapa, começa a caminhada.
	_rest()
	var worlds := main.find_child("WorldsScreen", true, false)
	worlds.call("show_map")
	await frames(6)
	var card := main.find_child("WorldCard_park", true, false) as Button
	check(card != null and card.disabled, "cartão da Praça trancado")
	card.emit_signal("locked_pressed", "park")
	await frames(8)
	var walk := game()
	check(walk != null and bool(walk.get("_training")) and bool(walk.get("_arrival")), "tocar no cartão trancado começa a ida até a Praça (treino)")
	if walk == null:
		return
	walk.set("manual", true)
	walk.set_process(false)
	_autoplay_training(walk)
	check(str(walk.get("state")) == "training_done", "caminhada completa")
	var button := walk.get("_tut_button") as Button
	check(button != null and button.visible and button.text == "Entrar na Praça", "cartão final: Entrar na Praça")
	var label := walk.get("_tut_label") as Label
	check(label != null and label.text.begins_with("Chegamos na Praça!"), "texto: Chegamos na Praça!")
	check(int(_progress().call("stat", "leash_walk")) == 0 and int(_progress().call("stat", "leash_training")) == 0, "nada conta antes do botão")
	button.pressed.emit()
	await frames(30)
	_quiet()
	check(int(_progress().call("stat", "leash_training")) == 1 and int(_progress().call("stat", "leash_walk")) == 0, "a ida conta como treino, não como passeio")
	check(str(places.call("world_error", "park")) == "", "a Praça abriu")
	check(worlds.get("current_world") == "park", "o botão viajou para a Praça")
	check(_main() == "park_tour", "próximo passo: conhecer a Praça (o guia faz o passeio): " + _main())
	check(bool(_progress().claimed_quests.has("park_training")), "o passo Até a Praça foi entregue")
	state.call("finish_park_tour")  # o guia da Praça tem teste próprio (praca_ch12_test)
	await frames(2)
	check(_main() == "park_meet_nina", "depois do passeio pela Praça: falar com a Nina: " + _main())
	# 3. A Nina: 2 falas, sem botões de escolha na conversa; "Vamos!" abre o painel de passeios, onde o guia ensina.
	places.call("open_npc", "nina")
	await frames(4)
	check((main.get_node("Sheet") as Control).call("is_open"), "a conversa com a Nina abriu")
	check(_main() == "park_first_walk", "falar com a Nina entrega o passo e abre o primeiro passeio: " + _main())
	var lines: Array = db.get("npcs").nina.introduction
	check(lines.size() == 2 and "Pipoca" not in " ".join(lines), "2 falas, sem a Pipoca")
	check(not db.get("npcs").nina.has("introduction_choices") and not db.get("npcs").nina.has("introduction_cards"), "a conversa não ensina os botões: quem ensina é o painel")
	for index in 2:
		var found := false
		for node: Node in main.find_children("*", "Label", true, false):
			if (node as Label).is_visible_in_tree() and (node as Label).text == str(lines[index]):
				found = true
		check(found, "fala %d na tela: %s" % [index + 1, lines[index]])
		check(main.find_child("IntroductionLeave", true, false) == null, "sem botão Deixar na conversa (fala %d)" % [index + 1])
		if index < 1:
			var next := main.find_child("IntroductionNext", true, false) as Button
			check(next != null, "botão Continuar na fala %d" % [index + 1])
			if next == null:
				return
			next.pressed.emit()
			await frames(3)
	check(int(_progress().call("stat", "leash_walk")) == 0, "ainda nenhum passeio na conversa")
	var go := main.find_child("IntroductionGo", true, false) as Button
	check(go != null and go.text == "Vamos!", "última fala: Vamos!")
	if go == null:
		return
	_rest()
	go.pressed.emit()
	for wait in 240:  # a seta antes do menu leva um tempo de verdade
		await frames(1)
		if main.find_child("LeashGo_park_loop", true, false) != null:
			break
	check(game() == null, "Vamos! não começa o joguinho: abre o painel")
	var junto_button := main.find_child("LeashGo_park_loop", true, false) as Control
	check(junto_button != null and main.find_child("StartWalk_park_loop", true, false) != null, "o painel de passeios abriu com Passear junto e Deixar")
	# O guia da Nina ensina os dois botões no próprio painel, um de cada vez, e depois pede para escolher.
	var guide := main.find_child("WeekTutorial", true, false)
	var seen_steps: Array = []
	for round in 3:
		for wait in 40:  # o guia escolhe a lição a cada 0,08 s de relógio de verdade
			await create_timer(0.05).timeout
			if guide != null and guide.visible and str(guide.get("active")) == "walk_choice" and not seen_steps.has(int(guide.get("step"))):
				break
		if guide == null or str(guide.get("active")) != "walk_choice":
			break
		seen_steps.append(int(guide.get("step")))
		var accept := _guide_button(guide)
		if round < 2 and accept != null and accept.is_visible_in_tree():
			accept.pressed.emit()
	check(seen_steps == [0, 1, 2], "o guia aponta Passear junto, depois Deixar, depois os dois: %s" % [seen_steps])
	if junto_button == null:
		return
	(junto_button as Button).pressed.emit()
	await frames(6)
	# 4. O primeiro passeio: direto, sem treino, calmo e com os três obstáculos.
	var first := game()
	check(first != null and not bool(first.get("_training")) and str(first.get("route")) == "park_loop", "Passear junto abre a Volta na praça direto (sem treino)")
	if first == null:
		return
	first.set("manual", true)
	first.set_process(false)
	var plan: Dictionary = first.get("plan")
	check(int(plan.duration) <= 30, "primeiro passeio curto (%d s)" % int(plan.duration))
	var needs: Array[String] = []
	for event: Dictionary in plan.events:
		check(str(event.kind) in ["obstacle", "treat"], "primeiro passeio só com obstáculos e petiscos (%s)" % str(event.kind))
		if str(event.kind) == "obstacle" and str(event.need) not in needs:
			needs.append(str(event.need))
	check("jump" in needs and "duck" in needs and "double" in needs, "tem obstáculo de pular, agachar e pulo duplo: %s" % [needs])
	_autoplay_walk(first)
	await frames(4)
	check(finished.size() == 1, "um relatório de passeio")
	check(int(_progress().call("stat", "leash_walk")) == 1 and int(_progress().call("stat", "leash_walk:park_loop")) == 1, "entre a Nina e a Pipoca houve UM passeio junto")
	check(int(_progress().call("stat", "leash_training")) == 1, "e nenhum treino extra")
	check(_progress().claimed_quests.has("nina_walk") and _progress().claimed_quests.has("park_first_walk"), "o passeio entregou o passo da Nina e o da história")
	_finish_chapter_twelve()
	check(12 in chapters, "o capítulo 12 completou")
	# 5. Fim do capítulo: a história aponta para a Pipoca na Praça.
	check(_main() == "park_goal", "capítulo 13 começa pelo Para crescer: " + _main())
	state.call("finish_growth_tour")  # a lição do Para crescer tem teste próprio (praca_ch13_test)
	check(_main() == "park_pipoca", "depois do Para crescer: a Pipoca: " + _main())
	var next_target: Dictionary = places.call("quest_target", "park_pipoca")
	check(str(next_target.get("world", "")) == "park" and str(next_target.get("place", "")) == "friend:pipoca", "o Ir do fim do capítulo leva à Pipoca na Praça: " + str(next_target))
	check(bool(_progress().call("npc_visible", "dog_pipoca")), "a Pipoca aparece na Praça depois do passeio")
	check(int(_progress().call("stat", "leash_walk")) == 1, "ainda um só passeio")


## A pessoa fecha a apresentação no meio: a pílula e a conversa continuam oferecendo o mesmo passeio, direto.
func _closed_midway() -> void:
	state.call("reset")
	state.set("test_time", T0 + 86400.0)
	state.call("dev_start_praca")
	state.call("deliver_growth", "first_leash")
	state.call("finish_leash_training")
	state.call("finish_park_tour")
	main.queue_free()
	await frames(2)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	check(_main() == "park_meet_nina", "recomeça na Nina: " + _main())
	places.call("open_npc", "nina")
	await frames(4)
	check(_main() == "park_first_walk", "a conversa já entregou o passo")
	main.find_child("IntroductionNext", true, false).emit_signal("pressed")
	await frames(3)
	root.get_node("Events").sheet_close_requested.emit()
	await frames(8)
	check(game() == null, "fechar no meio não começa o passeio sozinho")
	var step_target: Dictionary = places.call("quest_target", "park_first_walk")
	check(str(step_target.get("leash", "")) == "park_loop", "a pílula oferece o mesmo passeio: " + str(step_target))
	_rest()
	places.call("go", step_target)
	for wait in 240:  # a viagem até a Praça e a seta antes do menu levam um tempo de verdade
		await frames(1)
		if main.find_child("LeashGo_park_loop", true, false) != null:
			break
	check(game() == null, "o Ir da pílula não começa sozinho: o passo aceita os dois jeitos")
	check(main.find_child("LeashGo_park_loop", true, false) != null and main.find_child("StartWalk_park_loop", true, false) != null,
		"o Ir da pílula abre o menu de passeios com Passear junto e Deixar")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(4)
	# No painel, escolhe Deixar: o Tiro sai sozinho e, na volta, o passo da história está feito.
	places.call("go", step_target)
	for wait in 240:
		await frames(1)
		if main.find_child("StartWalk_park_loop", true, false) != null:
			break
	_rest()
	var leave := main.find_child("StartWalk_park_loop", true, false) as Button
	check(leave != null, "Deixar no painel de passeios")
	if leave != null:
		leave.pressed.emit()
		await frames(6)
		check(game() == null and bool(state.call("walking")), "Deixar: sem joguinho, o Tiro sai passeando sozinho")
		state.set("test_time", float(state.get("test_time")) + 3600.0)
		state.call("return_due_walk")
		await frames(4)
		check(int(_progress().call("stat", "walk:park_loop")) == 1 and int(_progress().call("stat", "leash_walk")) == 0, "contou um passeio sozinho, nenhum junto")
		check(_progress().claimed_quests.has("nina_walk") and _progress().claimed_quests.has("park_first_walk"), "deixar ir também entrega o passo da Nina e o da história")
		_finish_chapter_twelve()
		check(_main() == "park_goal", "a história segue para o Para crescer: " + _main())
		state.call("finish_growth_tour")
		check(_main() == "park_pipoca", "e depois para a Pipoca: " + _main())
	await frames(30)
	_quiet()
	places.call("open_npc", "nina")
	await frames(4)
	var skip := main.find_child("IntroductionNext", true, false) as Button
	if skip != null:
		skip.pressed.emit()
		await frames(3)
	var vamos := main.find_child("IntroductionGo", true, false) as Button
	if vamos != null:
		vamos.pressed.emit()
		await frames(6)
	check(bool(_progress().seen.get("npc_intro:nina", false)), "apresentação concluída")



## Os dois passos novos do fim do capítulo (têm teste próprio): a carta da foto do passeio.
func _finish_chapter_twelve() -> void:
	check(_main() == "park_chest" and str(state.call("buy_upgrade", "chest")) == "", "o baú vem depois do passeio, com os gravetos do prêmio (%s)" % _main())
	check(_main() == "park_photo", "depois do passeio: a foto do passeio (%s)" % _main())
	check(state.call("open_photo_card", "h_first_walk") == "", "a carta do passeio abre")


## Uma rodada de treino repetida (já treinou) termina em "Pronto!" e só fecha (não viaja, não conta passeio).
func _repeat_training() -> void:
	_rest()
	var walk: Control = leash.call("start_training")
	if walk == null:
		check(false, "o treino repetido abre")
		return
	await frames(3)
	walk.set("manual", true)
	walk.set_process(false)
	check(not bool(walk.get("_arrival")), "repetir não é a chegada")
	_autoplay_training(walk)
	var button := walk.get("_tut_button") as Button
	check(button != null and button.text == "Voltar", "treino repetido termina simples")
	walk.call("cancel")
	await frames(3)


## Saves antigos carregados de verdade (`to_dict` -> `from_dict`): ninguém que já entrou na Praça fica trancado fora nem vê
## o capítulo 12 reaparecer. Cada caso é um save parado num passo das versões anteriores.
func _old_saves() -> void:
	var cases := {
		"a_to_park_feito": {"stats": {"leash_walk:to_park": 1}, "claimed": ["park_leash", "park_first_walk"]},
		"b_so_to_park_contado": {"stats": {"leash_walk:to_park": 1}, "claimed": ["park_leash"]},
		"c_nina_conhecida": {"stats": {"leash_walk:to_park": 1, "talk:nina": 1}, "claimed": ["park_leash", "park_first_walk", "park_meet_nina", "nina_meet"]},
		"d_volta_na_praca": {"stats": {"leash_walk:to_park": 1, "talk:nina": 1, "leash_training": 1}, "claimed": ["park_leash", "park_training", "park_first_walk", "park_meet_nina", "nina_meet", "park_loop_walk"]},
		"e_primeiro_passeio_recebido": {"stats": {"leash_walk:to_park": 1}, "claimed": ["park_leash", "park_first_walk"]},
	}
	for key: String in cases:
		state.call("reset")
		state.set("test_time", T0 + 3.0 * 86400.0)
		var p: RefCounted = _progress()
		for chapter in range(1, 12):
			for id: String in p.main_quests(chapter):
				p.claimed_quests[id] = true
		for stat: String in cases[key].stats:
			p.stats[stat] = int(cases[key].stats[stat])
		for id: String in cases[key].claimed:
			p.claimed_quests[id] = true
		if key.begins_with("e_"):
			state.get("park").leash_open = {"id": "to_park_1", "route": "to_park", "seed": 5, "started_at": float(state.get("test_time")), "plan": {"events": []}, "energy": 8.0, "story": {}}
			state.get("dog").needs["energy"] = 50.0
			state.get("dog").updated_at = float(state.get("test_time"))
		var dumped: Dictionary = state.call("to_dict")
		state.call("reset")
		state.call("from_dict", dumped)
		p = _progress()
		check(int(p.call("stat", "leash_training")) >= 1, "%s: a ida conta como feita" % key)
		check(p.claimed_quests.has("park_training"), "%s: passo Até a Praça recebido" % key)
		check(str(places.call("world_error", "park")) == "", "%s: a Praça segue aberta" % key)
		var current := str(p.call("current_main_quest"))
		check(current not in ["park_leash", "park_training"] and db.get("quests").has(current), "%s: o capítulo 12 não reaparece (%s)" % [key, current])
		check(not state.get("park").leash_open.has("route") or db.get("walks").walks.has(str(state.get("park").leash_open.route)), "%s: nenhuma rodada de caminho que não existe mais" % key)
		if key.begins_with("e_"):
			check(state.get("park").leash_open.is_empty(), "e: a rodada aberta da rota antiga foi desfeita")
			check(float(state.get("dog").call("get_need", "energy", state.call("now"))) > 55.0, "e: a energia da rodada voltou")
		var target: Dictionary = places.call("quest_target", current)
		check(not target.is_empty(), "%s: o passo ativo tem destino (%s)" % [key, current])
		# Idempotente: carregar de novo dá o mesmo.
		var again: Dictionary = state.call("to_dict")
		state.call("reset")
		state.call("from_dict", again)
		check(str(_progress().call("current_main_quest")) == current and int(_progress().call("stat", "leash_training")) == 1, "%s: carregar de novo não muda" % key)
	# Um save só com a coleira NÃO ganha a ida de graça.
	state.call("reset")
	_progress().claimed_quests["park_leash"] = true
	var plain: Dictionary = state.call("to_dict")
	state.call("reset")
	state.call("from_dict", plain)
	check(int(_progress().call("stat", "leash_training")) == 0 and not _progress().claimed_quests.has("park_training"), "só com a coleira: a ida ainda falta")
	check(str(places.call("world_error", "park")) != "", "só com a coleira: Praça fechada")
