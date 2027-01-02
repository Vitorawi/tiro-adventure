extends SceneTree
## Home nova, E5: a noite e a volta ao jogo. Abrir o jogo mostra direto o quarto: nenhuma janela de boas-vindas, Bom dia
## ou Boa noite. O presente do dia espera na faixa dourada (um por vez, pago uma vez, guardado no save), as 30 moedas do
## dia 2 saem num aviso e quem cresceu dormindo abre a cerimônia ao acordar.
## Fecha e abre de verdade (SaveManager num perfil isolado, casca real); só o relógio é injetado.
##   powershell -File tools/test.ps1 -Level etapa -Exact -Tests home_return_test
const GIFT := "Presente de hoje!"
const DAY := 86400.0

var failures := 0
var state: Node
var saver: Node
var db: Node
var main: Control
var strip: Control
var pet: Control
var notice: Object


func _initialize() -> void:
	_run.call_deferred()
	create_timer(170).timeout.connect(func() -> void:
		push_error("HOME_RETURN: tempo esgotado")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME_RETURN: " + message)


func _wait(frames := 4) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	check(OS.has_environment("TIRO_TEST_TAG"), "perfil isolado (TIRO_TEST_TAG)")
	if failures > 0:
		quit(1)
		return
	root.size = Vector2i(360, 780)
	saver = root.get_node("SaveManager")
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/helpers/week_story_clock.gd"))
	Motion.reduced = true
	for case: Callable in [_rules, _next_day, _behind_story, _full_depot, _day_two, _arrival_night, _grew_asleep, _asleep]:
		await case.call()
		await _close()
	Motion.reduced = false
	print("HOME RETURN TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


# --- preparação ----------------------------------------------------------------------

## Capítulo 5, filhote, 9h da manhã, sem lições, cerimônias nem prêmios na frente.
func _setup() -> void:
	state.set_clock(1792411200.0)
	state.reset()
	for npc: String in db.npcs:
		state.progress.seen["npc_intro:" + npc] = true
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_jump_to_chapter(4)
	state.dev_set_phase("puppy")
	state.finish_food_lesson()
	state.progress.seen["week_morning:2"] = true  # as 30 moedas têm o caso delas
	state.economy.granted["week_morning:2"] = true
	_quiet()


func _quiet() -> void:
	for lesson: Dictionary in db.week_tutorials:
		state.week.tutorial[lesson.id] = {"done": true}
	state.week.tutorial["arrival"] = {"done": true}
	for phase: String in state.growth.ceremonies:
		state.growth.ceremonies[phase].seen = true
	state.prizes.reset()
	state.news.clear()


func _open() -> void:
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	strip = main.find_child("NextStep", true, false)
	pet = main.find_child("PetScreen", true, false)
	notice = main.get("_notice")


func _close() -> void:
	if is_instance_valid(main):
		main.queue_free()
	main = null
	await _wait(2)


## Fecha o jogo, passa o tempo e abre de novo pelo arquivo do save.
func _reopen(seconds: float) -> void:
	var closed: float = state.now()
	state.begin_absence(closed)
	check(saver.save_game(), "grava o save")
	await _close()
	state.advance_clock(seconds)
	saver.load_game()
	saver.last_saved_at = closed  # o arquivo guarda a hora do computador, não a do teste
	_open()


## Nenhum cartão aberto nem na fila, em todos os instantes de `seconds`.
func _no_window(label: String, seconds: float = 0.9) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
			if (main.get(member) as CanvasLayer).visible:
				check(false, "%s: abriu %s" % [label, member])
				return
		if not (main.get("_modal_queue") as Array).is_empty() or main.get_node("Sheet").call("is_open"):
			check(false, label + ": há cartão na fila ou folha aberta")
			return


func _until(ready: Callable, seconds: float = 6.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		if ready.call():
			return true
		await process_frame
	return false


func _text() -> String:
	return str((strip.find_child("StepText", true, false) as Label).text).replace("\n", " ") if strip.is_visible_in_tree() else ""


func _button(node_name: String) -> Button:
	for node: Node in main.find_children(node_name, "Button", true, false):
		if (node as Button).is_visible_in_tree() and not node.is_queued_for_deletion():
			return node as Button
	return null


func _gold() -> bool:
	return _text() == GIFT and _button("StepClaim") != null


func _gifts() -> Array:
	return state.prizes.list.filter(func(entry: Dictionary) -> bool: return entry.kind == "daily")


func _take_gift() -> void:
	state.take_prizes(_gifts().map(func(entry: Dictionary) -> String: return entry.id))


func _count() -> int:
	return int(state.progress.daily_gift.count)


func _press(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await _wait()


# --- 1. A função, sem tela -------------------------------------------------------------

func _rules() -> void:
	state.set_clock(1792411200.0)
	state.reset()
	state.finish_week_arrival()
	state.offer_daily_gift()
	check(_gifts().is_empty() and _count() == 0, "antes da caminha não há presente")
	_setup()
	var coins: int = state.coins
	var first: Dictionary = state.daily_gift_rewards()
	for i in 3:
		state.offer_daily_gift()
	check(_gifts().size() == 1 and _count() == 1, "três ofertas no mesmo dia: um presente")
	check(_gifts()[0].rewards == first and _gifts()[0].npc == "lais" and _gifts()[0].title == GIFT and not _gifts()[0].bone, "o presente do ciclo, dado pela Laís")
	check(state.daily_gift_error() == "Já pegou hoje" and state.claim_daily_gift() != "", "o caminho antigo não paga de novo")
	state.advance_clock(DAY)
	state.offer_daily_gift()
	check(_gifts().size() == 1 and _count() == 1, "dois dias sem pegar: um só esperando, e o ciclo não anda")
	coins = state.coins
	var food: int = state.inventory.count("dog_food")
	_take_gift()
	check(state.inventory.count("dog_food") == food + 3 and state.coins == coins, "pegou o de ontem (%d ração, %d moedas)" % [state.inventory.count("dog_food") - food, state.coins - coins])
	state.offer_daily_gift()
	check(_gifts().size() == 1 and _count() == 2 and _gifts()[0].rewards.get("coins", 0) == 15, "agora vem o de hoje, o segundo do ciclo")
	_take_gift()
	check(state.coins == coins + 15, "15 moedas, uma vez (%d)" % (state.coins - coins))
	state.set_clock(state.now() - DAY)
	state.offer_daily_gift()
	check(_gifts().is_empty() and _count() == 2, "relógio atrasado não repete o presente")


# --- 2. Abrir de novo no dia seguinte ----------------------------------------------------

func _next_day() -> void:
	_setup()
	state.progress.daily_gift = {"period": state.routine_period("daily"), "count": 1}  # o próximo são 15 moedas
	_open()
	await _wait(8)
	check(not _gold(), "sem ausência não há presente")
	await _reopen(DAY)
	await _no_window("dia seguinte")
	check(main.get("_current_screen") == &"pet", "abre no quarto")
	check(await _until(_gold), "a faixa dourada diz '%s' (disse '%s')" % [GIFT, _text()])
	check(state.week_card_candidates().is_empty(), "o Bom dia ficou registrado, sem cartão")
	check(await _until(func() -> bool: return (pet.find_child("MoodBubble", true, false) as Control).is_visible_in_tree() \
		and str((pet.find_child("MoodLabel", true, false) as Label).text) == "Bom dia!", 2.0), "o Tiro dá bom dia no balãozinho")
	# Fechar com ele na fila: continua lá, e não vira dois.
	for i in 3:
		await _reopen(600.0)
		check(_gifts().size() == 1 and _count() == 2, "reabrir %d: um presente só na fila" % (i + 1))
	await _no_window("reabrir com o presente na fila", 0.4)
	check(await _until(_gold), "reabrir: a dourada continua lá")
	var coins: int = state.coins
	var button := _button("StepClaim")
	await _press(button.get_global_rect().get_center())
	check(await _until(func() -> bool: return _gifts().is_empty(), 3.0), "um toque pega")
	check(state.coins == coins + 15, "um Pegar, 15 moedas (%d)" % (state.coins - coins))
	await _reopen(600.0)
	await _no_window("reabrir depois de pegar", 0.5)
	check(_gifts().is_empty() and state.coins == coins + 15, "no mesmo dia não há outro nem paga de novo")
	# Voltar do segundo plano no outro dia: mesma regra, sem reabrir.
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	state.advance_clock(DAY)
	main.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _no_window("volta do segundo plano", 0.5)
	check(_gifts().size() == 1 and _count() == 3, "voltar do segundo plano também traz o presente")


func _behind_story() -> void:
	_setup()
	state._queue_prize({"id": "quest:teste", "npc": "bloblo", "rewards": {"coins": 5}, "bone": true, "chapter": state.progress.chapter_index()})
	await _reopen(DAY)
	var ids: Array = state.prizes.ids()
	check(ids.size() == 2 and ids[0] == "quest:teste", "o prêmio da história fica na frente do presente")


func _full_depot() -> void:
	_setup()
	state.progress.daily_gift = {"period": "", "count": 2}  # 2 petiscos, que moram na geladeira
	var room: int = state.storage_capacity("fridge") - state.storage_used("fridge")
	state.inventory.add("vegetable_soup", room)
	state.offer_daily_gift()
	_take_gift()
	check(_gifts().is_empty() and state.pending_reward_total() == 2, "depósito cheio: os 2 vão para 'Presentes para guardar'")
	check(state.to_dict().economy.pending.size() == 1, "e ficam no save")
	state.inventory.remove("vegetable_soup", 2)
	state._store_waiting_prizes()
	check(state.inventory.count("carrot_snack") == 2 and state.pending_reward_total() == 0, "abriu espaço, entraram uma vez")


# --- 3. Bom dia do dia 2 e a noite da chegada ----------------------------------------------

## Dia da chegada com a comidinha dada e a casa pronta.
func _arrival(hour: int) -> void:
	state.set_clock(1792411200.0)
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	state.week.food_lesson = true
	state.growth.phase = "puppy"
	state.dev_complete_quest("lais_bed")
	state.dev_week_goto(1)
	state.dev_week_hour(hour)
	state.update_week()
	_quiet()


func _day_two() -> void:
	_arrival(18)
	state.grant_lesson_paw("puppy_mash")
	state.week.tutorial.erase("morning")
	_open()
	await _wait(8)
	var coins: int = state.coins
	state.dev_week_goto(2)
	state.dev_week_hour(9)
	await _reopen(3600.0)
	var spoken := "Bom dia! +%d moedas" % int(db.week_story.morning.rewards.coins)
	check(await _until(func() -> bool: return notice.text_on_screen() == spoken, 3.0), "o aviso dourado conta as moedas (%s)" % notice.text_on_screen())
	check(notice.showing() == "gold" and notice.node_on_screen() == strip, "dourado, na faixa")
	check(state.coins == coins + 30, "30 moedas, uma vez (%d)" % (state.coins - coins))
	check(bool(state.week.tutorial.get("morning", {}).get("done", false)), "a lição do Bom dia está dada")
	await _no_window("dia 2", 0.4)
	check(await _until(_gold), "depois do aviso, a faixa mostra o presente de hoje")
	await _reopen(600.0)
	await _no_window("dia 2, de novo", 0.6)
	check(notice.text_on_screen() != spoken and notice.queued() == 0 and state.coins == coins + 30, "não repete o aviso nem as moedas")


func _arrival_night() -> void:
	_arrival(19)
	_open()
	await _wait(8)
	state.grant_lesson_paw("puppy_mash")
	state.dev_week_hour(23)
	state.update_week()
	check(state.week_card_candidates().any(func(card: Dictionary) -> bool: return card.kind == "night"), "a noite da chegada está por registrar")
	await _no_window("noite da chegada", 1.2)
	check(state.week_card_candidates().is_empty(), "registrada em silêncio")
	state.take_prizes()
	check(await _until(func() -> bool: return strip.is_visible_in_tree() and strip.call("state") == "request", 10.0), "a história segue na faixa (%s)" % strip.call("state"))


# --- 4. Dormindo -----------------------------------------------------------------------------

func _wake() -> Button:
	return pet.find_child("WakeButton", true, false) as Button


func _balloons() -> Array:
	return ["MoodBubble", "WishBubble"].filter(func(id: String) -> bool:
		var node := pet.find_child(id, true, false) as Control
		return node != null and node.is_visible_in_tree())


func _grew_asleep() -> void:
	_setup()
	state.dev_set_phase("explorer")
	_quiet()
	state.dev_complete_growth_reqs()
	state.dog.needs["energy"] = 20.0
	state.set_sleeping(true)
	check(state.grow() == "" and state.growth.pending_reveal == "young", "cresceu dormindo")
	Motion.reduced = false
	await _reopen(600.0)
	await _wait(2)
	check(state.dog.sleeping and float(pet.get("night")) > 0.99, "abre já escuro (%.2f)" % float(pet.get("night")))
	check(await _until(func() -> bool: return notice.text_on_screen() == "Ele cresceu dormindo! Acorde o Tiro.", 3.0), "o aviso conta (%s)" % notice.text_on_screen())
	await _no_window("cresceu dormindo", 0.5)
	check(_wake().is_visible_in_tree(), "o Acordar está à vista")
	check(await _until(func() -> bool: return _wake().scale.x > 1.02, 3.0), "e pulsa")
	Motion.reduced = true
	main.call("show_screen", &"bag")
	await _wait(6)
	(notice.get("_current").tap as Callable).call()
	await _wait(6)
	check(main.get("_current_screen") == &"pet", "tocar no aviso leva ao Tiro")
	await _press(_wake().get_global_rect().get_center())
	check(not state.dog.sleeping, "Acordar acorda")
	check(await _until(func() -> bool: return (main.get("_growth_ceremony") as CanvasLayer).visible, 4.0), "acordou: a cerimônia abre")
	main.get("_growth_ceremony").call("_close")
	await _wait(8)
	check(state.growth.pending_reveal == "" and is_equal_approx(_wake().scale.x, 1.0), "revelado, e o botão para de pulsar")
	await _reopen(600.0)
	await _no_window("depois da cerimônia", 0.6)


func _asleep() -> void:
	_setup()
	state.dog.needs["energy"] = 5.0
	state.dog.needs["happiness"] = 10.0
	state.set_sleeping(true)
	Motion.reduced = false
	await _reopen(1200.0)
	var darkest := 1.0
	for i in 12:
		await process_frame
		darkest = minf(darkest, float(pet.get("night")))
	check(state.dog.sleeping and darkest > 0.99, "abre já escuro, sem piscar (%.2f)" % darkest)
	check(_wake().is_visible_in_tree() and root.get_visible_rect().encloses(_wake().get_global_rect()), "com o Acordar já no lugar")
	Motion.reduced = true
	check(_balloons().is_empty(), "dormindo, nenhum balão (%s)" % str(_balloons()))
	state.prizes.reset()
	state._queue_prize({"id": "quest:noite", "npc": "bloblo", "rewards": {"coins": 5}})
	state._changed()
	check(await _until(func() -> bool: return _button("StepClaim") != null, 4.0), "a dourada continua na faixa de noite")
	state.set_sleeping(true)
	await _wait(6)
	var dog := pet.get("_dog_sprite") as Control
	await _press(dog.get_global_rect().get_center())
	check(not state.dog.sleeping, "tocar nele também acorda")
