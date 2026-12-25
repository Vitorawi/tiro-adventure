extends SceneTree
## Entrega única, voo, aviso "Passo concluído ✓" (sem folha), novidades numa folha só, capítulo e falha por depósito cheio.
## A classe `QuestReward` segue existindo e é testada abrindo-a direto; o fluxo da casca não a abre mais.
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
	main.set("_quest_rewards", [] as Array[Dictionary])
	for member: String in ["_celebration", "_quest_reward", "_growth_ceremony", "_welcome", "_walk_result"]: main.get(member).hide()
func flush() -> void:
	await frames()
	main.call("_flush_modals")
	await frames()
## O aviso (na tela ou na fila da central) com esse texto.
func has_notice(text: String) -> bool:
	var notice: Object = main.get("_notice")
	var current: Dictionary = notice.get("_current")
	if str(current.get("text", "")) == text: return true
	for waiting: Dictionary in notice.get("_queue"):
		if str(waiting.get("text", "")) == text: return true
	return false
func clear_notices() -> void:
	var notice: Object = main.get("_notice")
	notice.call("finish_current")
	while int(notice.call("queued")) > 0: notice.call("finish_current")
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
	await _early_unlocks()
	if "--early-shot" in OS.get_cmdline_user_args():
		main.queue_free()
		await frames()
		quit(1 if failures else 0)
		return
	await _chapter()
	await _character()
	await _gift()
	await _other_claim_paths()
	await _full_storage()
	main.queue_free()
	await frames()
	Motion.reduced = false
	print("QUEST REWARD TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)

func _welcome() -> void:
	main.call("show_screen", &"pet")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	await frames()
	var pill: Control = main.find_child("NextStep", true, false)
	var rect := pill.get_global_rect()
	var coins: int = state.get("coins")
	var mash: int = state.get("inventory").count("puppy_mash")
	var button: Button = pill.find_child("StepClaim", true, false)
	check(button != null and button.is_visible_in_tree(), "pílula pronta tem Pegar")
	clear_notices()
	if button: button.pressed.emit()
	await flush()
	var reward: CanvasLayer = main.get("_quest_reward")
	check(not reward.visible and not main.get("_celebration").visible, "sem folha: o passo concluído vira só aviso")
	check(main.find_child("DoneMark", true, false) != null and not has_notice("Passo concluído ✓"), "✓ verde na pílula do passo, sem aviso de texto")
	check(state.get("coins") == coins and state.get("inventory").count("puppy_mash") == mash + 1, "ganhos exatos uma vez")
	check(gains.size() == 1 and gains[0].coins == 0 and gains[0].items.get("puppy_mash", 0) == 1 and rect.has_point(gains[0].origin), "um voo com prêmios e origem na pílula")
	check(main.get("_current_screen") == &"pet" and destinations.is_empty(), "continua nos cuidados do Tiro")
	# A classe da folha continua utilizável (aberta direto): chips, próximo passo, Ir e Depois.
	reward.call("open", "welcome")
	check(reward.visible and has_text(reward.find_child("RewardChip_puppy_mash", true, false), "+1"), "folha aberta direto mostra o chip +1")
	check(reward.find_child("NextStepCard", true, false).get_meta("quest") == "lais_feed", "open(id) resolve o próximo passo atual")
	var screens: Array[StringName] = []
	events.screen_requested.connect(func(screen: StringName) -> void: screens.append(screen))
	reward.find_child("RewardGo", true, false).pressed.emit()
	await frames()
	check(&"pet" in screens and destinations.is_empty(), "Ir leva aos cuidados do Tiro, sem sair de casa")
	check(not reward.visible, "Ir fecha a folha")
	reward.call("open", "welcome")
	reward.find_child("RewardLater", true, false).pressed.emit()
	check(not reward.visible and state.get("coins") == coins and state.get("progress").current_main_quest() == "lais_feed", "Depois mantém o prêmio e o próximo passo")
	check(ui.call("claim_quest_fx", "welcome", Vector2.ZERO) != "", "segunda entrega recusada")
	await flush()
	check(not reward.visible and gains.size() == 1 and state.get("coins") == coins, "sem duplicar voo, folha ou moedas")
	events.sheet_close_requested.emit()
	clear_modals()

## O Sítio abre no fim do Ato 1 (passo 8): prêmio e novidade devem oferecer um único destino.
func _early_unlocks() -> void:
	root.get_node("Database").quests.lais_bed.erase("auto_claim")  # mede a folha da entrega pelo cartão
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_complete_quest", "lais_play")  # a caminha é o último passo em casa: ela abre o Sítio
	state.get("progress").owned["dog_bed"] = true
	await frames()
	clear_modals()
	main.call("show_screen", &"pet")
	var popover := load("res://scripts/ui/popover.gd")
	popover.call("open", main, main.find_child("NextStep", true, false), load("res://scripts/ui/next_step.gd").call("card", "lais_bed"), 0.0)
	events.sheet_requested.emit("Laís", VBoxContainer.new())
	await frames()
	Motion.reduced = false
	check(ui.call("claim_quest_fx", "lais_bed", Vector2.ZERO) == "", "entrega a caminha no começo real")
	await frames()
	main.call("_flush_modals")
	check(main.find_child("PopoverCatcher", true, false) == null, "cartão de origem é removido")
	await create_timer(0.8).timeout
	await flush()
	var reward: CanvasLayer = main.get("_quest_reward")
	var celebration: CanvasLayer = main.get("_celebration")
	check(not reward.visible, "o passo da caminha não abre a folha de prêmio")
	check(celebration.visible and celebration.find_child("UnlockGo", true, false) != null, "o Sítio novo sai numa folha Novo! com o botão de ir")
	check(not (main.get_node("Sheet") as Control).visible, "folha de origem terminou de sair")
	check(main.get("_modal_queue").is_empty(), "nenhum outro Novo! ficou esperando")
	if "--early-shot" in OS.get_cmdline_user_args():
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		var folder := ProjectSettings.globalize_path("res://../build/screenshots/quest_flow/")
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png(folder + "reward_%d.png" % int(root.size.x))
	celebration.find_child("UnlockGo", true, false).pressed.emit()
	await create_timer(0.3).timeout
	await flush()
	check(not celebration.visible and not reward.visible, "Ir não dispara segunda janela")
	check(main.get("_current_screen") == &"map", "Ir chega ao mapa do Sítio")
	Motion.reduced = true
	clear_modals()


func _chapter() -> void:
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_week_hour", 19)
	state.call("dev_complete_quest", "first_kitchen")
	state.call("_changed")
	await frames()
	state.call("_count", "feed:puppy_mash")  # o objetivo do passo 14 conta só o que acontece depois que ele abre
	state.call("_changed")
	await frames()
	clear_modals()
	check(state.get("progress").current_main_quest() == "first_meal", "a papinha caseira vem antes do crescimento")
	check(ui.call("claim_quest_fx", "first_meal", Vector2(100, 200)) == "", "entrega a papinha caseira")
	await flush()
	clear_modals()
	# O Filhotinho fecha o capítulo 1 (aqui pelo cartão, sem a entrega automática).
	root.get_node("Database").quests.growth_1_puppy.erase("auto_claim")
	state.call("dev_complete_quest", "lais_growth")
	state.get("growth").phase = "puppy"
	state.call("_changed")
	await frames()
	clear_modals()
	check(state.get("progress").current_main_quest() == "growth_1_puppy", "o Filhotinho encerra o primeiro capítulo")
	check(ui.call("claim_quest_fx", "growth_1_puppy", Vector2(100, 200)) == "", "entrega último passo")
	await flush()
	# O último passo do capítulo 1 é crescer: sem cerimônia pendente aqui, o cartão de capítulo também não abre
	# (o fim do capítulo junto do crescer fica só com a cerimônia) e a folha de prêmio nunca abre.
	check(not main.get("_quest_reward").visible and not has_text(main.get("_celebration"), "Fim do capítulo!"), "capítulo que termina em crescer não abre cartão")
	clear_modals()
	# Capítulo comum (sem passo de crescer): o cartão de fim de capítulo abre sozinho, sem folha de passo.
	main.call("_on_chapter_completed", 2)
	await flush()
	check(main.get("_celebration").visible and not main.get("_quest_reward").visible, "só festa de capítulo")
	check(not has_text(main.get("_celebration"), "A vovó volta"), "a festa não manda esperar o próximo dia")
	clear_modals()


func _character() -> void:
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("progress").claimed_quests.erase("main_9_coop")
	state.call("_changed")
	await frames()
	clear_modals()
	main.call("show_screen", &"tasks")
	var tasks := main.find_child("TasksScreen", true, false)
	tasks.call("choose_group", "characters")
	await frames()
	var count := gains.size()
	var button := tasks.find_child("ClaimQuest_main_9_coop", true, false) as Button
	check(button != null, "Pessoas tem Pegar na linha pronta")
	if button: button.pressed.emit()
	await flush()
	check(not main.get("_quest_reward").visible and gains.size() == count + 1, "personagem tem voo sem folha")
	check(tasks.find_child("LineCard_bloblo", true, false) == null, "linha recebida some")
	clear_modals()

## Item principal entregue por um personagem: mini janela com o ícone, não mais um aviso.
func _gift() -> void:
	clear_modals()
	await frames()
	events.quest_completed.emit("bloblo_chew_ring")
	for i in 3: await flush()
	var celebration: CanvasLayer = main.get("_celebration")
	var db := root.get_node("Database")
	var icon := celebration.find_child("BigIcon", true, false) as TextureRect
	check(celebration.visible and icon != null and icon.texture == db.call("item_icon", "chew_ring"), "janela abre com o ícone do item")
	check(has_text(celebration, "Argolinha de morder") and has_text(celebration, "Vovó Bloblo te deu"), "janela diz o item e quem deu")
	var toast := main.find_child("ToastText", true, false) as Label
	check(toast == null or not "te deu" in toast.text, "sem aviso de texto junto")
	clear_modals()
	await frames()


func _other_claim_paths() -> void:
	# A mesma entrega, agora pela pílula e pelo cartão usado nas conversas.
	for path: String in ["pill", "conversation", "help"]:
		state.call("reset")
		state.call("finish_week_arrival")
		state.call("finish_home_tour")
		main.call("show_screen", &"pet")
		await frames()
		clear_modals()
		var before := gains.size()
		if path == "pill": main.find_child("NextStep", true, false).pressed.emit()
		elif path == "help": load("res://scripts/ui/task_help.gd").call("_go", {"claim": "welcome"})
		else:
			var card := VBoxContainer.new()
			main.add_child(card)
			ui.call("quest_card", card, "welcome")
			card.find_child("ClaimQuest_welcome", true, false).pressed.emit()
			card.queue_free()
		await flush()
		check(gains.size() == before + 1 and not main.get("_quest_reward").visible and main.find_child("DoneMark", true, false) != null, path + " entrega com voo e ✓ na pílula, sem folha")
		clear_modals()
	# Pegar tudo de Pessoas não mistura missões ou diárias e sai do HUD ao trocar de tela.
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	for id: String in ["main_9_coop", "merchant_meet"]: state.get("progress").claimed_quests.erase(id)
	state.get("progress").stats["talk:merchant"] = 1
	state.call("_changed")
	await frames()
	clear_modals()
	main.call("show_screen", &"tasks")
	main.find_child("TasksScreen", true, false).call("choose_group", "characters")
	await frames()
	var all := main.find_child("ClaimAllCharacters", true, false) as Button
	check(all != null and main.find_child("TasksScreen", true, false).is_ancestor_of(all), "Pegar tudo de Pessoas fica no topo da lista (fora do HUD)")
	var before := gains.size()
	if all: all.pressed.emit()
	await flush()
	check(gains.size() == before + 2 and state.get("progress").claimed_quests.has("main_9_coop") and state.get("progress").claimed_quests.has("merchant_meet"), "Pegar tudo recebe as duas linhas uma vez")
	check(not main.get("_quest_reward").visible, "Pegar tudo de Pessoas não abre folha")
	main.call("show_screen", &"pet")
	await frames()
	var leftover := main.find_child("ClaimAllCharacters", true, false) as Control
	check(leftover == null or not leftover.is_visible_in_tree(), "atalho de Pessoas some fora da aba Missões")
	clear_modals()

func _full_storage() -> void:
	state.call("reset")
	var db := root.get_node("Database")
	# Fixture só em memória: mantém objetivo real e força prêmio de depósito finito.
	var rewards: Dictionary = db.get("quests").welcome.rewards.duplicate(true)
	db.get("quests").welcome.rewards = {"coins": 5, "items": {"egg": 1}}
	state.get("inventory").add("egg", int(state.call("storage_capacity", "fridge")))
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	main.call("show_screen", &"pet")
	(main.find_child("TasksTab", true, false) as Control).visible = true  # a aba só aparece no fim do Ato 1; aqui o cartão é o alvo
	main.call("show_screen", &"tasks")
	main.find_child("TasksScreen", true, false).call("choose_group", "story")
	await frames()
	check(not (state.call("quest_reward_shortage", "welcome") as Dictionary).is_empty(), "motor informa depósito cheio")
	var button := main.find_child("QuestSpace_welcome", true, false) as Button
	check(button != null and button.text == "Liberar espaço", "cartão oferece liberar espaço")
	var coins: int = state.get("coins")
	var count := gains.size()
	check(ui.call("claim_quest_fx", "welcome", Vector2.ZERO) != "", "falha não entrega")
	await flush()
	check(state.get("coins") == coins and gains.size() == count and not main.get("_quest_reward").visible, "sem pagamento, voo ou folha no erro")
	db.get("quests").welcome.rewards = rewards
