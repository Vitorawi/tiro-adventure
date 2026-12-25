extends SceneTree
## Home nova, parte 1: a faixa "o jogo fala" (`NextStep` + `SpeakerStrip`), o topo e os avisos na faixa.
## Frases que cabem, Ir/Pegar/Espaço com toque, aviso que vira a faixa e volta, onde o aviso fica fora dela e o retrato.

var failures: int = 0
var state: Node
var db: Node
var main: Control
var notice: Object
var events: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME_STRIP: " + message)


func frames(amount: int = 4) -> void:
	for i in amount:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	events = root.get_node("Events")
	root.size = Vector2i(360, 780)
	Input.emulate_mouse_from_touch = true
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	notice = main.get("_notice")
	_phrases()
	await _go()
	await _claim()
	await _space()
	await _notices()
	await _face()
	Motion.reduced = false
	print("HOME STRIP TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures else 0)


func step() -> Button:
	return main.find_child("NextStep", true, false) as Button


## O que a faixa diz agora, numa linha só.
func said() -> String:
	return (part("StepText") as Label).text.replace("\n", " ")


func part(node_name: String) -> Control:
	return step().find_child(node_name, true, false) as Control


func fresh() -> void:
	# A chegada do jogo novo (aberta junto com a casca) fala na faixa: aqui ela já passou.
	if is_instance_valid(main.get("_intro")):
		(main.get("_intro") as Node).free()
		main.call("set_tabs_hidden", "arrival", false)
	var catcher := main.get_node_or_null("PopoverCatcher")
	if catcher:
		catcher.free()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		(main.get(member) as CanvasLayer).hide()
	(main.get("_modal_queue") as Array).clear()
	(main.get("_quest_rewards") as Array).clear()
	main.set("_chapter_done", 0)
	events.emit_signal("sheet_close_requested")
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	main.call("show_screen", &"pet")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_changed")
	await frames()
	main.call("_check_row2")
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	await frames()


func ready_welcome() -> void:
	db.get("quests").welcome.erase("auto_claim")  # aqui se mede o passo pronto; no jogo ele se entrega sozinho
	state.get("progress").stats["arrival_box"] = 1
	state.get("progress").stats["home_tour"] = 1
	state.call("_changed")
	await frames()


## Toque de verdade no centro do controle.
func tap(control: Control) -> void:
	var point := root.get_final_transform() * control.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)
	await frames()


## Toda missão principal cabe em até 2 linhas e 14 px ou mais, na largura de 360.
func _phrases() -> void:
	var strip: Object = step().get("strip")
	var line := part("StepText") as Label
	var count := 0
	var by_name := 0
	for id: String in db.get("quests"):
		var quest: Dictionary = db.get("quests")[id]
		if quest.get("kind", "") != "main":
			continue
		for goal: Dictionary in quest.goals:
			var target := int(goal.get("target", 1))
			for button: String in ["go", "claim", "space"]:
				var content := {"key": "lais", "text": str(goal.get("label", quest.name)), "fallback": str(quest.name), "have": 0,
					"need": target, "btn": button, "btn_text": {"go": "Ir", "claim": "Pegar", "space": "Espaço"}[button]}
				if target >= 2 and target <= 6:
					content["pips"] = load("res://scripts/ui/progression_ui.gd").call("goal_icon", goal)
				strip.call("_put", content)
				var lines := line.text.split("\n").size()
				var px: int = line.theme.default_font_size
				check(lines <= 2 and px >= 14, "%s: \"%s\" em %d linhas a %d px" % [id, goal.get("label", ""), lines, px])
				check(line.get_minimum_size().x <= line.size.x + 0.5, "%s: frase passa da largura" % id)
				check(is_equal_approx((strip as Control).size.y, 58.0), "%s: a faixa não cresce no passo (%s, %d px, alvo %d, %s, %s)" % [id, line.text.replace("\n", "/"), px, target, str((strip as Control).size), str(line.size)])
			count += 1
			if line.text.replace("\n", " ") == str(quest.name) and str(quest.name) != str(goal.get("label", "")):
				by_name += 1
	print("frases conferidas: ", count, " (", by_name, " usam o nome da missão)")
	strip.call("reset")


func _go() -> void:
	await fresh()
	var heard: Array = []
	var listen := func(world: String, place: String) -> void: heard.append([world, place])
	events.world_requested.connect(listen)
	await ready_welcome()
	# lais_farm: primeiro passo fora de casa; o Ir pede o mundo do destino.
	state.call("dev_complete_quest", "lais_bed")
	state.call("_changed")
	await frames()
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	for member: String in ["_celebration", "_quest_reward"]:
		(main.get(member) as CanvasLayer).hide()
	(main.get("_modal_queue") as Array).clear()
	main.call("show_screen", &"pet")
	await frames(8)
	check(part("StepGo").is_visible_in_tree() and part("StepGo").size.x >= 44.0 and part("StepGo").size.y >= 44.0, "Ir visível com alvo de 44")
	check((part("StepName") as Label).text == "Laís" and part("StepBust").is_visible_in_tree(), "a Laís fala, com busto")
	var target: Dictionary = load("res://scripts/ui/places.gd").call("quest_target", str((load("res://scripts/ui/quest_guide.gd") as GDScript).call("current").id))
	await tap(part("StepGo"))
	if target.has("world"):
		check(not heard.is_empty() and heard[0][0] == target.world, "Ir leva ao destino do passo (%s)" % str(heard))
	events.world_requested.disconnect(listen)
	# Tocar no corpo abre o mini-cartão.
	await fresh()
	step().pressed.emit()
	await frames()
	check(main.find_child("StepCard", true, false) != null, "tocar no resto da faixa abre o mini-cartão")


func _claim() -> void:
	await fresh()
	await ready_welcome()
	check(part("StepClaim").is_visible_in_tree() and not part("StepGo").visible, "pronto mostra só o Pegar")
	var before: int = state.get("inventory").count("puppy_mash")
	await tap(part("StepClaim"))
	check(state.get("progress").claimed_quests.has("welcome") and state.get("inventory").count("puppy_mash") == before + 1, "toque no Pegar entrega o prêmio")


func _space() -> void:
	await fresh()
	state.get("inventory").add("puppy_mash", 90)
	await ready_welcome()
	check(part("StepSpace").is_visible_in_tree() and not part("StepClaim").visible, "depósito cheio mostra Espaço")
	await tap(part("StepSpace"))
	check(bool(main.get_node("Sheet").call("is_open")), "Espaço abre o depósito")
	events.emit_signal("sheet_close_requested")
	await frames()


func _notices() -> void:
	await fresh()
	var text := part("StepText") as Label
	var phrase := text.text
	notice.notify("info", "As cenouras cresceram!", db.call("item_icon", "carrot"))
	await frames()
	check(notice.text_on_screen() == "As cenouras cresceram!" and notice.node_on_screen() == step(), "o aviso sai na faixa")
	check(text.text.replace("\n", " ") == "As cenouras cresceram!" and not part("StripTag").visible and not part("StepGo").visible, "a faixa vira: sem nome nem botão")
	check(not (main.get_node("Toast") as Control).visible, "nada embaixo")
	notice.finish_current()
	await frames()
	check(text.text == phrase and part("StepGo").visible and notice.text_on_screen() == "", "depois volta ao passo")
	# Erro e conquista: balão próprio; texto comprido faz o balão crescer.
	notice.notify("error", "Falta 1 cenoura")
	await frames()
	check((part("StripBalloon") as NinePatchRect).texture.resource_path.ends_with("strip_bad.png"), "erro: balão avermelhado")
	notice.finish_current()
	await frames()
	notice.notify("gold", "Receita completa: Ensopado especial da vovó com tudo que a horta dá e mais um pouco de carinho do Tiro, para os dias de festa")
	await frames()
	check((part("StripBalloon") as NinePatchRect).texture.resource_path.ends_with("strip_gold.png"), "conquista: balão dourado")
	check(step().size.y > 58.0 and text.theme.default_font_size == 13, "texto comprido diminui até 13 e o balão cresce (%s)" % str(step().size))
	notice.finish_current()
	await frames()
	check(is_equal_approx(step().size.y, 58.0), "e volta à altura normal")
	# Toque no aviso faz o que ele fazia.
	var opened: Array = []
	notice.notify("photo", "Nova foto!", null, func() -> void: opened.append(true))
	await frames()
	step().pressed.emit()
	await frames()
	check(opened.size() == 1 and notice.showing() == "", "tocar no aviso chama a ação dele")
	# Outra aba e folha aberta: embaixo, como sempre.
	main.call("show_screen", &"bag")
	await frames()
	notice.notify("info", "Na mochila")
	await frames()
	check(notice.node_on_screen() == main.get_node("Toast"), "em outra aba o aviso fica embaixo")
	notice.finish_current()
	main.call("show_screen", &"pet")
	await frames()
	notice.notify("info", "Antes da folha")
	await frames()
	check(notice.node_on_screen() == step(), "começa na faixa")
	var content := Control.new()
	content.custom_minimum_size.y = 120.0
	events.emit_signal("sheet_requested", "Folha", content)
	await frames(8)
	check(notice.node_on_screen() == main.get_node("Toast") and notice.text_on_screen() == "Antes da folha", "abriu a folha: o aviso desce")
	notice.finish_current()
	events.emit_signal("sheet_close_requested")
	await frames(8)
	# Roda de comidas aberta: a faixa some e só aparece para o aviso.
	main.call("set_row2_blocker", "food_wheel", true)
	await frames()
	check(not step().is_visible_in_tree(), "food_wheel esconde o passo")
	notice.notify("info", "Ele prefere outra coisa")
	await frames()
	check(step().is_visible_in_tree() and notice.node_on_screen() == step(), "mas o aviso aparece na faixa")
	notice.finish_current()
	await frames()
	check(not step().is_visible_in_tree(), "e a faixa some de novo")
	main.call("set_row2_blocker", "food_wheel", false)
	await frames()
	check(step().is_visible_in_tree(), "fechou a roda: o passo volta")
	# A fala de uma lição (`show_voice`): acima do passo, abaixo do aviso, e em qualquer aba.
	var told := said()
	step().call("show_voice", "lais", "Leve a papinha até a boquinha dele.")
	await create_timer(0.5).timeout
	check(said() == "Leve a papinha até a boquinha dele." and not part("StepGo").visible, "a lição fala na faixa, sem botão")
	notice.notify("info", "Aviso no meio da lição")
	await create_timer(0.5).timeout
	check(said() == "Aviso no meio da lição", "o aviso passa na frente da fala")
	notice.finish_current()
	await create_timer(0.5).timeout
	check(said() == "Leve a papinha até a boquinha dele.", "e a fala volta")
	var heard := [0]
	step().connect("voice_next", func() -> void: heard[0] += 1)
	step().call("show_voice", "bloblo", "Guardei a colheita na sua Mochila!", "next")
	await create_timer(0.7).timeout
	check((part("VoiceNext") as Button).visible and ((part("VoiceNext") as Button).get_node("Caption") as Label).text == "Entendi", "a fala pode ter Entendi")
	(part("VoiceNext") as Button).pressed.emit()
	check(heard[0] == 1, "Entendi avisa quem ensina")
	step().call("show_voice", "lais", "Leve a papinha até a boquinha dele.")
	main.call("set_row2_blocker", "food_wheel", true)
	await create_timer(0.5).timeout
	check(step().is_visible_in_tree() and said() == "Leve a papinha até a boquinha dele.", "com a roda aberta a lição continua falando")
	main.call("set_row2_blocker", "food_wheel", false)
	await frames()
	step().call("clear_voice")
	await create_timer(0.7).timeout
	check(said() == told and step().is_visible_in_tree(), "acabou a fala: o passo volta: " + said())
	state.call("mark_seen", ["npc_intro:bloblo"] as Array[String])  # a conversa que abre sozinha recolheria a faixa
	main.call("show_screen", &"map")
	await create_timer(0.4).timeout
	var bar := main.get_node("%WorldsScreen").find_child("WorldBar", true, false) as Control
	check(not step().is_visible_in_tree() and is_zero_approx(bar.offset_top), "no Mapa a faixa não aparece sozinha")
	step().call("show_voice", "lais", "Toque no + da caminha.")
	await create_timer(0.6).timeout
	check(step().is_visible_in_tree() and said() == "Toque no + da caminha.", "mas a lição fala nela")
	check(is_equal_approx(bar.offset_top, 56.0), "e a pílula do mundo desce")
	step().call("clear_voice")
	await create_timer(0.8).timeout
	check(not step().is_visible_in_tree() and is_zero_approx(bar.offset_top), "acabou: a faixa sai e a pílula volta")
	main.call("show_screen", &"pet")
	await frames()
	check(step().is_visible_in_tree() and said() == told, "na aba do Tiro o passo está lá")
	# Sem passo ativo: a faixa entra, mostra e sai.
	for chapter in range(1, db.get("progression").chapters.size() + 1):
		for id: String in state.get("progress").main_quests(chapter):
			state.call("dev_complete_quest", id)
	state.call("_changed")
	await frames()
	for member: String in ["_celebration", "_quest_reward"]:
		(main.get(member) as CanvasLayer).hide()
	(main.get("_modal_queue") as Array).clear()
	main.set("_chapter_done", 0)
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	await frames()
	check(not step().visible, "história concluída: sem faixa")
	notice.notify("info", "Só um aviso")
	await frames()
	check(step().visible and text.text == "Só um aviso", "aviso sem passo: a faixa entra")
	notice.finish_current()
	await frames()
	check(not step().visible, "e sai")


func _face() -> void:
	await fresh()
	state.get("progress").stats["feed"] = 1  # o rostinho só aparece depois da primeira refeição
	state.call("_changed")
	await frames()
	var face := main.find_child("HudAvatar", true, false) as Button
	var info: Dictionary = state.call("growth_info")
	var hud: Object = main.get("_hud")
	check(hud.get("_ring_need") == info.requirements.size(), "um pedaço do anel por passo")
	check((main.find_child("HudCountText", true, false) as Label).text == "%d/%d" % [int(hud.get("_ring_have")), info.requirements.size()], "conta embaixo do retrato")
	await tap(face)
	check(main.find_child("GrowthScreen", true, false) != null, "o retrato abre o Para crescer")
	load("res://scripts/ui/frame_panel.gd").call("close_current", true)
	await frames()
