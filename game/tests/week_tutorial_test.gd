extends SceneTree
## Exercita o roteiro de jogador novo. O relógio é acelerado para dispensar as esperas reais.

var failures := 0
var state: Node
var db: Node
var main: Node
var guide: Control
var route: RefCounted
var output := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("E14 · " + message)


func run() -> void:
	root.get_node("SaveManager").free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/helpers/week_story_clock.gd"))
	state.set_clock(1792411200.0)
	state.reset()
	route = load("res://tests/helpers/week_story_route.gd").new(state, db, check)
	route.at(1, 9)
	load("res://scripts/ui/motion.gd").reduced = true
	if "--screenshots" in OS.get_cmdline_user_args() or "--e15-shots" in OS.get_cmdline_user_args():
		var folder := "e15_tutoriais" if "--e15-shots" in OS.get_cmdline_user_args() else "e14_tutoriais"
		output = ProjectSettings.globalize_path("res://../build/screenshots/%s/%dx%d" % [folder, root.size.x, root.size.y])
		DirAccess.make_dir_recursive_absolute(output)
	check(db.week_tutorials.size() == 68, "68 lições: as 39 da primeira semana + 29 da Praça e mata")
	check(db.week_tutorials.map(func(row: Dictionary) -> String: return row.id).count("arrival") == 1, "Abertura única")
	await open_main()
	check(shown("arrival") and not guide.get("_skip").visible, "A caixa tem guia obrigatório")
	await snap("01_caixa")
	check(find("ArrivalBox") != null and not_any_button(find("IntroCard")), "A abertura não tem nenhum botão")
	await tap(find("ArrivalBox"))
	await wait_ui(0.8)  # a caixinha balança e abre antes de pedir o carinho
	check(main.get("_intro").get("_index") == 1, "O toque na caixinha abre")
	await reopen()
	check(shown("arrival") and guide.get("step") == 1, "A reabertura retoma no carinho")
	var head := find("ArrivalHead")
	check(head != null and head.size.x >= 88.0 and guide.get("_hand").visible, "A cabeça é o alvo do gesto, com a mão")
	# Só toque parado não conta; passar o dedo na cabeça faz o Tiro sair.
	await tap(head, 0.2)
	check(main.get("_intro").get("_index") == 1 and int(main.get("_intro").get("_frame")) == 2, "Toque parado não revela o Tiro")
	var at := head.get_global_rect().get_center()
	pointer(at, true)
	var x_sign := 1.0
	for i in 20:
		var head_now := find("ArrivalHead")
		if head_now == null:
			break  # ele já saiu
		var next := Vector2(at.x + 60.0 * x_sign, head_now.get_global_rect().get_center().y)  # o dedo acompanha a cabeça que sobe
		move_pointer(at, next)
		at = next
		x_sign = -x_sign
		await process_frame
		if i == 8:
			check(int(main.get("_intro").get("_frame")) == 3, "Esfregar revela mais do Tiro")
	pointer(at, false)
	await wait_ui(0.8)  # pula para fora e senta ao lado da caixa
	check(main.get("_intro").get("_index") == 2, "O carinho na cabeça faz o Tiro sair")
	check(shown("arrival") and guide.get("step") == 2 and find("ArrivalTiro") != null, "A mão volta para tocar no Tiro")
	await tap(find("ArrivalTiro"))
	await wait_ui(0.8)
	check(state.progress.stat("arrival_box") == 1, "O tutorial de chegada termina uma vez")
	# Passeio pela casa nova (primeira missão): Tiro/carinho, botão Cuidar, anéis das necessidades; só depois o Pegar.
	await wait_ui(0.6)
	await dismiss()
	await wait_ui(0.4)
	check(shown("home_tour") and guide.get("step") == 0, "O tour da casa começa no Cuidar, sem repetir o carinho da abertura (%s / %s)" % [guide.get("active"), str(guide.get("step"))])
	check(not shown("home_claim") and state.quest_error("welcome") != "", "O Pegar só vale depois do tour")
	check(find("CareButton") != null, "O Cuidar aparece durante o tour")
	check((guide.get("_rects")[0] as ColorRect).color.a > 0.0, "Passo informativo com destaque")
	await snap("01c_tour_cuidar")
	await tap(find("TutorialAccept", guide))
	await wait_ui(0.5)
	check(shown("home_tour") and guide.get("step") == 1, "Entendi leva aos anéis das necessidades (%s / %s)" % [guide.get("active"), str(guide.get("step"))])
	await snap("01d_tour_aneis")
	check(state.progress.stat("home_tour") == 0 and state.quest_error("welcome") != "", "Ainda sem Pegar no último passo")
	await tap(find("TutorialAccept", guide))
	await wait_ui(0.5)
	check(state.progress.stat("home_tour") == 1 and state.quest_error("welcome") == "", "Fim do tour libera o Pegar")
	check(shown("home_claim"), "Só então vem a mão do Pegar (%s)" % guide.get("active"))
	await snap("01e_pegar")
	route.claim("welcome")
	await wait_ui()
	await dismiss()
	main.call("show_screen", &"pet")
	await settle_cards()
	check(shown("missions"), "Logo depois do Pegar do welcome o balão aponta a aba Missões")
	var missions_ok := find("TutorialAccept", guide)
	if missions_ok:
		await tap(missions_ok)
	await wait_ui(0.3)
	route.ato_one()  # Ato 1 em casa: comida, banho, brincar, caminha, crescimento, Filhotinho e a carta (as mãos `home_*` vêm do jogo)
	await wait_ui(0.6)
	await dismiss()
	check(state.growth.phase == "newborn" and state.well_fed_days() == 0, "O Ato 1 termina sem patinha: antes da aula da comida a papinha não registra ✓ (o Filhotinho é o fecho do capítulo)")
	var places := load("res://scripts/ui/places.gd")
	state.note_screen_opened("farm")  # Ato 2: o Sítio e a vovó (as mãos `go_farm`/`meet_bloblo` são do ato2_test)
	route.claim("lais_farm")
	state.talk_to("bloblo")
	state.mark_seen(["npc_intro:bloblo"] as Array[String])  # a apresentação automática já passou
	check(state.progress.claimed_quests.has("bloblo_meet"), "Conhecer a vovó se entrega sozinho na conversa")
	await wait_ui(0.5)
	await dismiss()
	var destination: Dictionary = places.quest_target("lais_first_crops")
	places.go(destination)
	await wait_ui(1.0)
	await dismiss()
	check(shown("garden"), "O Ir da História encontra o guia da horta")
	if shown("garden"):
		await snap("02_horta")
		var rect: Rect2 = guide.call("_target", "@plot")
		if guide.get("step") == 0:
			await tap_at(rect.get_center())
			await wait_ui(0.85)
		check(shown("garden") and guide.get("step") == 1, "Tocar na terra leva ao passo da semente (%s / %d, %s)" % [guide.get("active"), guide.get("step"), str(rect)])
		check(guide.get("_skip").visible, "Pular disponível a partir da horta")
		await wait_ui(0.6)
		await snap("02b_caixa")
		guide.set_process(false)
		var gesture_at := Vector2(4, 200)
		pointer(gesture_at, true)
		pointer(gesture_at, false)
		var rect_seed: Rect2 = guide.call("_target", "Tile_carrot")
		guide.call("_layout_week", rect_seed, 19.99)
		check(not guide.get("_hand").visible, "Mão espera os 20 s")
		guide.call("_layout_week", rect_seed, 0.01)
		check(guide.get("_hand").visible, "Mão voltou após 20 s")
		guide.set_process(true)
		await reopen()
		await wait_ui(1.0)
		check(shown("garden") and guide.get("step") == 1, "Reabrir restaura a caixa de sementes")
		var seed := find("Tile_carrot")
		if seed:
			var box := find("SeedBox")
			var farm := find("World_farm")
			var plot := maxi(0, int(box.get("aim")))
			var center: Vector2 = farm.call("world_to_screen", farm.call("plot_center", plot))
			await tap_at(seed.get_global_rect().get_center())
			await wait_ui()
			check(state.progress.stat("plant:carrot") > 0, "Tocar no cartão planta de verdade")
			state.advance_clock(float(state.crop_seconds(plot, "carrot")) + 1.0)
			await wait_ui()
			check(shown("garden") and guide.get("step") == 2, "A guia espera a colheita")
			await tap(find("TutorialSkip", guide))
			await tap(find("CloseBox"))
			check(state.week.tutorial.get("garden", {}).get("skipped", false), "Pular grava apenas o tutorial")
			await tap_at(center)
			check(state.progress.stat("harvest:carrot") == 1, "Colher continua disponível depois de Pular")
	route.crop("carrot", 2)
	route.crop("potato", 3)
	route.claim("lais_first_crops")
	await settle_cards()
	route.ok(state.buy_upgrade("stove"), "Colocar o fogão da vovó")
	route.claim("place_stove")
	await settle_cards()
	places.go(places.quest_target("first_kitchen"))
	await until_visible("TogetherButton")
	var action := find("TogetherButton")
	if action:
		await tap(action)
	var kitchen := find("CookTogether")
	check(is_instance_valid(kitchen), "A História leva à primeira papinha no minigame")
	if kitchen:
		await cook_first_meal(kitchen)
	else:
		route.recipe("puppy_mash", 3, true)
	check(state.well_fed_days() == 1, "A primeira papinha vale a patinha da chegada")
	if state.progress.current_main_quest() == "first_kitchen":  # sem o minigame na tela: pega o passo 13 aqui
		route.claim("first_kitchen")
	if not state.food_lesson_done():
		route.serve("puppy_mash")
		state.finish_food_lesson()
	route.claim("first_meal")
	await dismiss()
	state.note_screen_opened("growth")
	state.note_growth_lesson()
	route.ok(state.grow(), "Virar Filhotinho no fim do capítulo 1")
	await wait_ui(0.6)
	state.acknowledge_growth("puppy")  # a cerimônia do Filhotinho já foi vista (senão os cartões do dia esperam)
	await dismiss()
	main.call("show_screen", &"pet")
	await settle_cards()
	check(not shown("missions"), "O balão das Missões não volta no fim do capítulo 1")
	check(state.week.tutorial.get("missions", {}).get("done", false), "Entendi guardou o balão das Missões")
	check(state.food_lesson_done() and not shown("clock"), "A aula da comida (F02B) explicou o relogio: a licao antiga nao repete")
	route.crop("carrot", 4)
	route.ok(state.sell("carrot", 4, "farm"), "Vender cenouras")
	route.buy("week_pumpkin_seed")
	route.buy("week_oat")
	route.claim("week_market")
	route.funds(60)
	route.ok(state.buy_plot(2), "Terceiro canteiro")
	route.buy("week_plot")
	route.ok(state.plant(0, "pumpkin"), "Plantar abóbora")
	state.advance_clock(float(state.crop_seconds(0, "pumpkin")) + 1.0)
	state.harvest(0)
	route.claim("week_plots")
	route.funds(30)
	route.ok(state.buy_upgrade("silo"), "Montar o silo")
	route.claim("week_silo")
	state.finish_album_tutorial()
	route.claim("lais_photo")
	route.funds(40)
	route.ok(state.buy_upgrade("fridge"), "Comprar a geladeira")
	route.claim("week_fridge")
	route.at(1, 19)
	var soup: String = route.recipe("vegetable_soup")
	route.claim("week_soup")
	route.serve(soup)
	check(state.progress.current_main_quest() == "lais_first_wish", "Capítulo 2 foi concluído")
	await dismiss()
	var coins: int = state.coins
	await wait_ui(0.7)
	await close_main()
	route.at(2, 11)
	route.first_wish()
	await open_main()
	await until_visible("WeekMorning")
	check(state.coins == coins + 30, "O Bom dia do dia 2 concede 30 moedas")
	var morning := find("WeekMorning")
	check(is_instance_valid(morning), "O cartão Bom dia aparece antes do Novo! do galinheiro")
	if morning:
		await snap("04_bom_dia")
	if morning:
		await tap(first_button(morning))
	await until_visible("WeekTutorialNew")
	check(is_instance_valid(find("WeekTutorialNew")), "O cartão Novo! apresenta o kit")
	if is_instance_valid(find("WeekTutorialNew")):
		await snap("05_novo")
		route.funds(60)
		await tap(find("Primary", find("WeekTutorialNew")))
		await until_visible("BuyItem")
		check(shown("coop"), "Ir abre a banca com o foco no kit (%s)" % guide.get("active"))
		await tap(find("BuyItem"))
		check(state.has_upgrade("chicken_coop"), "Comprar monta o galinheiro pelo fluxo normal")
		if not state.has_upgrade("chicken_coop"):
			await snap("compra_interrompida")
			quit(1)
			return
		var assembly := find("KitAssemblyGo")
		if assembly:
			await tap(assembly)
	else:
		route.funds(60)
		route.buy("week_coop")
	route.claim("week_coop")
	route.hen()
	route.eggs(2)
	route.claim("week_eggs")
	route.serve(route.recipe("egg_mash"))
	route.claim("week_egg_dish")
	route.cart(false)
	route.claim("week_cart_order")
	route.recipe("week_oat_biscuit")
	route.claim("week_biscuits")
	await dismiss()
	main.call("show_screen", &"pet")
	var pet := main.find_child("PetScreen", true, false)
	pet.get("_care").call("open_food_menu")
	await wait_ui()
	check(not shown("snack"), "O lanche não tem mais dica fixa: é um balão na primeira vez que ele ganha um petisco (F02B)")
	route.lesson("sit")
	route.claim("week_sit")
	route.serve("oat_biscuit")
	route.at(2, 19)
	route.meal(2, 19)
	check(state.growth.phase == "puppy" and state.well_fed_days() == 2, "Dia 2 termina em Filhotinho com duas patinhas")
	await dismiss()
	main.call("show_screen", &"tasks")
	await wait_ui()
	main.find_child("TasksScreen", true, false).call("choose_group", "timed")
	await wait_ui()
	var today := find("WeekToday")
	check(today != null and today.find_child("WeekDailySeal", true, false) != null and today.find_children("WeekDaily_*", "", true, false).is_empty(), "Hoje recolhe as três atividades concluídas ao selo")
	await snap("07_lista_do_dia")
	await dismiss()
	# As lições agora abrem pelo capítulo: encerra as que apareceram junto, para não cobrirem a revisão.
	for lesson: Dictionary in db.week_tutorials:
		if not state.week.tutorial.has(str(lesson.id)):
			state.week.tutorial[str(lesson.id)] = {"done": true}
	await dismiss()
	check(guide.call("_veil_free", {"target": "Care_sponge", "gesture": "scrub"}) and guide.call("_veil_free", {"target": "Care_ball", "gesture": "up"}) and not guide.call("_veil_free", {"target": "CareButton"}), "Passos com gesto sobre o Tiro ficam sem véu; os de toque mantêm")
	var manual := load("res://scripts/ui/game_manual.gd")
	manual.open("tutorials")
	await wait_ui()
	var notebook := find("WeekTutorialManual")
	check(notebook != null and notebook.find_children("TutorialReview_*", "", true, false).size() == 68, "Manual reúne todas as lições, inclusive puladas (68: 39 da semana + 29 da Praça e mata)")
	var review := find("TutorialReview_garden")
	if review:
		await tap(review)
		check(find("TutorialReview_garden") != null and find("TutorialReview_arrival") == null, "A revisão abre a lição no Manual")
		await snap("08_manual")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	state.from_dict(snapshot)
	check(state.week.tutorial.get("garden", {}).get("skipped", false), "O save conserva lições puladas")
	print("WEEK TUTORIAL TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(int(failures != 0))


func not_any_button(scope: Node) -> bool:
	for control: Control in scope.find_children("*", "Button", true, false):
		if control.is_visible_in_tree():
			return false
	return true


func open_main() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	guide = main.find_child("WeekTutorial", true, false)
	await wait_ui()


func reopen() -> void:
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	await wait_ui(0.65)
	await close_main()
	state.from_dict(snapshot)
	await open_main()


func close_main() -> void:
	# Deixa os sinais e as animações pendentes da tela saírem junto da cena.
	main.queue_free()
	await process_frame
	await process_frame


func shown(id: String) -> bool:
	return guide.visible and guide.get("active") == id


func find(id: String, scope: Node = null) -> Control:
	if scope == null:
		scope = main
	for node: Control in scope.find_children(id, "Control", true, false):
		if node.is_visible_in_tree() and not node.is_queued_for_deletion():
			return node
	return null


func tap(node: Control, seconds: float = 0.0) -> void:
	if node == null:
		check(false, "Controle esperado visível para toque")
		return
	var ancestor := node.get_parent()
	while ancestor is Control:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(node)
		ancestor = ancestor.get_parent()
	await process_frame
	if is_instance_valid(node):
		await tap_at((node.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, node.size)).get_center(), seconds)


func tap_at(at: Vector2, seconds: float = 0.0) -> void:
	pointer(at, true)
	if seconds > 0.0:
		await create_timer(seconds).timeout
	pointer(at, false)
	await wait_ui()


func pointer(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func wait_ui(seconds: float = 0.30) -> void:
	await create_timer(seconds).timeout
	await process_frame


func dismiss() -> void:
	# Fecha os cartões já apresentados para focalizar o ponto em revisão.
	await process_frame
	main.get("_modal_queue").clear()
	main.get("_week_cards_queued").clear()
	main.get("_quest_rewards").clear()
	for id: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		main.get(id).hide()
	root.get_node("Events").sheet_close_requested.emit()
	await wait_ui(0.36)


func snap(id: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(id + ".png")) == OK, "Captura " + id)


func until_visible(id: String) -> void:
	for i in 10:
		if is_instance_valid(find(id)):
			return
		var card := find("ModalCard")
		if card and not card.name == id:
			var next := find("Ghost", card)
			if next == null:
				next = find("Primary", card)
			if next:
				await tap(next)
		await wait_ui()


func first_button(scope: Node) -> Control:
	for control: Control in scope.find_children("*", "Button", true, false):
		if control.is_visible_in_tree() and not (control as Button).disabled:
			return control
	return null


func settle_cards() -> void:
	for i in 7:
		if not main.call("notice_blocked"):
			return
		await dismiss()


## Toca em Entendi da aula e espera o proximo toque (eat); 0 = a aula terminou.
func lesson_next(guide_node: Node, expected: int) -> void:
	await wait_ui(0.6)
	if expected in [2, 3]:
		check(find("LessonNext") != null, "Entendi da aula visivel")
	guide_node.call("_on_next")  # o mesmo que tocar em Entendi (o toque de verdade ja e coberto pelo food_lesson_test)
	for i in 15:
		if int(guide_node.get("beat")) == expected:
			return
		await wait_ui(0.2)


func drag(from: Vector2, to: Vector2) -> void:
	pointer(from, true)
	move_pointer(from, from.lerp(to, 0.5))
	move_pointer(from.lerp(to, 0.5), to)
	pointer(to, false)


func move_pointer(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - from
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func kitchen_at(kitchen: Control, point: Vector2) -> Vector2:
	return kitchen.global_position + (kitchen.call("to_screen", point) as Vector2)


## A "mão" do robô: os toques vão pela viewport, como o dedo da pessoa.
class CookHand extends RefCounted:
	var test: SceneTree
	var kitchen: Control
	var last := Vector2.ZERO
	func press(point: Vector2) -> void:
		last = test.call("kitchen_at", kitchen, point)
		test.call("pointer", last, true)
	func move(point: Vector2) -> void:
		var next: Vector2 = test.call("kitchen_at", kitchen, point)
		test.call("move_pointer", last, next)
		last = next
	func release(_point: Vector2 = Vector2.INF) -> void:
		test.call("pointer", last, false)


## Joga por toque até `until` ("mexer" ou "done").
func cook_until(kitchen: Control, until: String) -> void:
	kitchen.set("manual", true)
	var brain: RefCounted = load("res://tests/helpers/cook_play_bot.gd").brain(2, 11)
	var hand := CookHand.new()
	hand.test = self
	hand.kitchen = kitchen
	brain.set("hand", hand)
	for i in 60 * 120:
		if str(kitchen.get("phase")) == until:
			break
		brain.call("tick", kitchen.get("run"), 1.0 / 60.0)
		kitchen.call("advance", 1.0 / 60.0)
	if kitchen.get("run").get("down"):
		hand.release()


func cook_first_meal(kitchen: Control) -> void:
	await wait_ui()
	check(str(kitchen.get("phase")) == "picar", "Na aula guiada o minigame começa direto no Picar (%s)" % kitchen.get("phase"))
	check(not shown("cook"), "A fala da lição não aparece por cima do minigame")
	cook_until(kitchen, "mexer")
	await wait_ui()
	check(str(kitchen.get("phase")) == "mexer", "Picar leva a Mexer")
	await snap("09_mexer")
	await reopen()
	await until_visible("CookTogether")
	kitchen = find("CookTogether")
	check(kitchen != null and kitchen.get("phase") == "mexer", "Reabrir volta ao começo da etapa salva")
	if not kitchen:
		route.serve(route.recipe("puppy_mash", 3, true))
		return
	cook_until(kitchen, "done")
	await wait_ui(0.8)
	check(str(kitchen.get("phase")) == "done" and state.week.tutorial.has("cooking"), "Cartão do prato pronto, ainda sem registrar")
	await tap(find("GiveToTiro"))
	await wait_ui(0.8)
	check(state.progress.claimed_quests.has("first_kitchen") and not state.week.tutorial.has("cooking"), "Dar ao Tiro pega o passo 13 sozinho, para o 14 abrir a aula")
	await dismiss()
	await until_visible("TutorialMealBowl")
	for i in 20:  # a janela de comida termina de abrir (a aula a reabre sozinha se algo a fechar)
		var open_plate := find("Care_puppy_mash")
		if open_plate != null and find("TutorialMealBowl") != null and open_plate.is_visible_in_tree():
			break
		await wait_ui(0.3)
	var lesson_guide := main.find_child("LessonGuide", true, false)
	check(lesson_guide != null and lesson_guide.get("kind") == "food" and lesson_guide.get("beat") == 1, "O prato pronto leva à aula da comida (F02B), que assume o gesto da tigela (kind=%s, startable=%s, quest=%s, sheet=%s, cook=%s, notice=%s)" % [str(lesson_guide.get("kind")) if lesson_guide else "-", state.food_lesson_startable(), state.progress.current_main_quest(), main.get_node("Sheet").call("is_open"), load("res://scripts/ui/cook_panel.gd").call("current") != null, main.call("notice_blocked")])
	check(lesson_guide.get("beat") == 1, "A aula começa no toque de arrastar a papinha (toque %s, tipo %s, fala %s)" % [lesson_guide.get("beat"), lesson_guide.get("kind"), lesson_guide.get("_text")])
	var plate := find("Care_puppy_mash")
	var bowl_target := find("TutorialMealBowl")
	if plate and bowl_target:
		var lift: float = load("res://scripts/ui/drag_ghost.gd").LIFT
		drag_food(plate.get_global_rect().get_center(), bowl_target.get_global_rect().get_center() + Vector2(0, lift))
		await wait_ui()
	check(state.progress.stat("feed:puppy_mash") == 2, "Dar ao Tiro serve a papinha cozida (a da caixinha foi a primeira) plate=%s bowl=%s pet=%s menu=%s beat=%s root=%s enr=%s run=%s feed=%s meals=%s menuvis=%s" % [str(plate.get_global_rect()) if plate else "-", str(bowl_target.get_global_rect()) if bowl_target else "-", str(find("PetScreen").get_global_rect()) if find("PetScreen") else "-", str(find("FoodMenu").get_global_rect()) if find("FoodMenu") else "-", str(lesson_guide.get("beat")), str(root.size), str(load("res://scripts/ui/week_tutorial.gd").call("enrolled")), str(state.food_lesson_running()), str(state.progress.stat("feed")), str(state.meal_items_owned()), str(find("FoodMenu").visible) if find("FoodMenu") else "-"])
	await wait_ui(0.5)
	check(lesson_guide.get("beat") == 2 and bool(state.meal_info().paw), "Comer na aula dá a patinha garantida")
	await lesson_next(lesson_guide, 3)
	await lesson_next(lesson_guide, 0)
	check(state.food_lesson_done() and shown("clock") == false, "A aula termina e entrega o relógio (a lição antiga do relógio não repete)")


## Arrasto da comida: sobe primeiro (arrasto vertical = comida; horizontal sobre o cartão rola o carrossel) e depois vai ao alvo.
func drag_food(from: Vector2, to: Vector2) -> void:
	var up := from + Vector2(0, -50)
	pointer(from, true)
	move_pointer(from, up)
	move_pointer(up, to)
	pointer(to, false)
