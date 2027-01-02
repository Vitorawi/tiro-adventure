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
	load("res://scripts/ui/home_pace.gd").set("enabled", false)  # aqui a história anda sem esperar o Tiro (o compasso tem o home_pace_test)
	state.reset()
	route = load("res://tests/helpers/week_story_route.gd").new(state, db, check)
	route.at(1, 9)
	load("res://scripts/ui/motion.gd").reduced = true
	if "--screenshots" in OS.get_cmdline_user_args() or "--e15-shots" in OS.get_cmdline_user_args():
		var folder := "e15_tutoriais" if "--e15-shots" in OS.get_cmdline_user_args() else "e14_tutoriais"
		output = ProjectSettings.globalize_path("res://../build/screenshots/%s/%dx%d" % [folder, root.size.x, root.size.y])
		DirAccess.make_dir_recursive_absolute(output)
	check(db.week_tutorials.size() == 72, "72 lições: as 36 da primeira semana + 9 da caixa do Feirante + 27 da Praça e mata")
	for gone: String in ["arrival", "home_tour", "home_claim"]:
		check(not db.week_tutorials.any(func(row: Dictionary) -> bool: return row.id == gone), "a lição %s saiu" % gone)
	# A chegada tem teste próprio (arrival_test): aqui ela já aconteceu.
	state.finish_week_arrival()
	state.finish_home_tour()
	state.week.tutorial["arrival"] = {"done": true}
	await open_main()
	await wait_ui(0.6)
	await settle_cards()
	main.call("show_screen", &"pet")
	await wait_ui(1.2)
	check(state.progress.claimed_quests.has("welcome"), "Conhecer a casa nova se entrega sozinho")
	check(shown("home_feed"), "a primeira lição é a comida (%s)" % guide.get("active"))
	await clean_guide("home_feed")
	check(voice() == "Ele está com fome! Dê a papinha.", "a frase está na faixa: " + voice())
	check(not hint().visible, "e não no balãozinho")
	check(hand().visible and str(hand().get("kind")) == "tap", "a mãozinha toca na Comida")
	check(not guide.get("_highlight").visible and bool(find("FoodButton").get("hot")), "na fileira quem chama é o botão pulsando, sem contorno")
	await snap("01_comida")
	# Folha aberta: a faixa recolhe e a mesma frase vai para o balãozinho; fechada, volta.
	load("res://scripts/ui/meal_ui.gd").call("open_today")
	await wait_ui(0.8)
	check(not (guide.visible and hint().visible and voice() != ""), "nunca a faixa e o balãozinho juntos")
	root.get_node("Events").sheet_close_requested.emit()
	await wait_ui(0.8)
	check(voice() == "Ele está com fome! Dê a papinha." and not hint().visible, "fechou a folha: a frase volta para a faixa (%s)" % voice())
	# Lição que some leva a fala junto (no primeiro dia não há outra aba: aqui uma é aberta à força).
	(main.get("_tabs")[&"tasks"] as Control).visible = true
	main.call("show_screen", &"tasks")
	await wait_ui(0.6)
	check(not guide.visible and voice() == "", "fora da aba a lição some e a fala não fica presa (%s)" % voice())
	main.call("show_screen", &"pet")
	await wait_ui(0.6)
	await tap(find("FoodButton"))
	await wait_ui(1.0)
	check(shown("home_feed") and guide.get("step") == 1 and voice() == "Leve a papinha até a boquinha dele.", "com a roda aberta a frase continua na faixa: " + voice())
	check(str(hand().get("kind")) == "drag", "a mãozinha leva o prato à boca")
	await snap("02_roda")
	main.find_child("PetScreen", true, false).get("_care").call("close_food_menu")
	await wait_ui(0.5)
	route.ato_one()  # Ato 1 em casa: comida, banho, brincar, caminha, crescimento, Filhotinho e a carta (as mãos `home_*` vêm do jogo)
	await wait_ui(0.6)
	await dismiss()
	check(voice() == "" or guide.visible, "nada de fala presa depois do Ato 1")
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
		await wait_ui(0.6)
		await snap("02b_caixa")
		check(not hint().visible and voice() == "" and box_title() == "Toque na cenoura.", "na caixa de sementes quem fala é o título dela (%s)" % box_title())
		await wait_ui(2.6)  # ela se recolhe no toque e volta 2,4 s depois de soltar
		check(hand().visible, "a mãozinha mostra a cenoura")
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
			check(shown("garden") and guide.get("step") == 2, "Com a cenoura na terra, a guia já aponta a batata (%s)" % guide.get("step"))
			await tap(find("CloseBox"))
			await wait_ui(1.0)
			center = farm.call("world_to_screen", farm.call("plot_center", plot))  # a câmera pode ter andado
			await tap_at(center)
			check(state.progress.stat("harvest:carrot") == 1, "Colher pelo guia, sem véu no caminho")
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
	main.call("show_screen", &"pet")
	await dismiss()
	# Depois da festa a tela de crescimento volta sozinha com o próximo Tiro e a lista nova, antes do presente do capítulo.
	for i in 20:
		if find("GrowthPanel") != null: break
		await wait_ui(0.2)
	check(find("GrowthPanel") != null and str(find("GrowthPanel").get("lesson")) == "list", "depois da festa, a lista nova do Filhotinho")
	if find("GrowthPanel") != null:
		await hear(find("GrowthPanel"))
	check(state.progress.seen.has("ui:growth_list"), "a lista nova é apresentada uma vez")
	await wait_ui(0.4)
	check(find("GrowthPanel") == null, "a conversa acabou: volta sozinha para o Tiro")
	await settle_cards()
	# Com prêmio ou novidade na faixa a lição espera a pessoa pegar (M1b); aqui já pegou tudo.
	state.take_prizes()
	if not state.chapter_box().is_empty():
		state.open_chapter_box()
	state.news.clear()
	state._changed()
	await wait_ui(0.8)
	check(shown("missions") and voice() == "Suas missões ficam aqui!", "o balão das Missões vem depois do Filhotinho, na faixa (%s / %s)" % [guide.get("active"), voice()])
	check(not hint().visible, "sem balãozinho junto")
	await wait_ui(3.2)
	check(state.week.tutorial.get("missions", {}).get("done", false) and voice() == "", "a fala de leitura some sozinha e fica guardada")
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
	state.update_finds()
	route.ok("" if not state.dig("farm").is_empty() else state.dig_error("farm"), "Cavar onde o Tiro farejou")
	route.claim("bloblo_dig")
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
	route.first_cart()
	await open_main()
	await wait_ui(0.6)
	check(state.economy.granted.has("week_morning:2") and state.coins >= coins + 30, "O Bom dia do dia 2 concede 30 moedas")
	check(state.week_card_candidates().is_empty() and not main.get("_celebration").visible, "e fica registrado sem cartão")
	check(state.week.tutorial.get("morning", {}).get("done", false), "a lição do Bom dia está dada")
	await snap("04_bom_dia")
	check(find("WeekTutorialNew") == null, "O kit não abre cartão Novo!")
	route.funds(60)
	places.go(places.quest_target("week_coop"))
	await until_visible("BuyItem")
	if true:
		check(shown("coop"), "Ir abre a banca com o foco no kit (%s)" % guide.get("active"))
		await clean_guide("coop")
		await tap(find("BuyItem"))
		check(state.has_upgrade("chicken_coop"), "Comprar monta o galinheiro pelo fluxo normal")
		if not state.has_upgrade("chicken_coop"):
			await snap("compra_interrompida")
			quit(1)
			return
		var assembly := find("KitAssemblyGo")
		if assembly:
			await tap(assembly)
	route.claim("week_coop")
	route.hen()
	route.eggs(2)
	route.claim("week_eggs")
	route.serve(route.recipe("egg_mash"))
	route.claim("week_egg_dish")
	route.path(3)
	route.claim("week_fetch")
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
	check(state.week_daily_rows().size() == 3 and state.week_daily_rows().all(func(row: Dictionary) -> bool: return bool(row.done)), "As três atividades do dia concluídas")
	await snap("07_lista_do_dia")
	await dismiss()
	# As lições agora abrem pelo capítulo: encerra as que apareceram junto, para não cobrirem a revisão.
	for lesson: Dictionary in db.week_tutorials:
		if not state.week.tutorial.has(str(lesson.id)):
			state.week.tutorial[str(lesson.id)] = {"done": true}
	await dismiss()
	check(voice() == "" and main.find_children("Veil_*", "ColorRect", true, false).is_empty(), "sem lição não sobra fala na faixa, e nenhuma põe véu")
	var manual := load("res://scripts/ui/game_manual.gd")
	manual.open("tutorials")
	await wait_ui()
	check(find("NotebookScreen") != null, "A Ajuda do Caderninho abre")
	await snap("08_ajuda")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	state.from_dict(snapshot)
	check(state.week.tutorial.get("missions", {}).get("done", false), "O save conserva as lições vistas")
	print("WEEK TUTORIAL TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(int(failures != 0))


func strip() -> Control:
	return main.get("_hud").next_step


## A frase que a lição pôs na faixa ("" = nenhuma).
func voice() -> String:
	return str(strip().get("_voice").get("text", ""))


func box_title() -> String:
	var title := root.find_child("BoxTitle", true, false)
	return str((title as Label).text) if title != null else ""


func hint() -> Control:
	return guide.get("_hint")


func hand() -> Control:
	return guide.get("_hand")


## Lição na tela: nada escurece, a frase está na faixa OU no balãozinho, e não existe "Pular" nem "Entendi".
func clean_guide(id: String) -> void:
	await wait_ui(0.8)
	check(main.find_children("Veil_*", "ColorRect", true, false).is_empty(), id + ": sem véu")
	var shown_step: Dictionary = guide.get("_shown").get("steps", [{}])[maxi(0, int(guide.get("step")))]
	check(bool(shown_step.get("mute", false)) or (voice() != "") != hint().visible, id + ": a frase na faixa ou no balãozinho (%s / %s)" % [voice(), hint().visible])
	check(["TutorialSkip", "TutorialAccept"].all(func(name: String) -> bool: return main.find_child(name, true, false) == null), id + ": sem Pular nem Entendi")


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
	for id: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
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


## Ouve a conversa de uma página (crescimento, dia e noite) até o fim.
func hear(page: Control) -> void:
	for i in 12:
		if not is_instance_valid(page) or not bool(page.get("talk").call("running")): return
		page.get("talk").call("advance")
		await wait_ui(0.1)


func settle_cards() -> void:
	for i in 7:
		if not main.call("notice_blocked"):
			return
		await dismiss()


## Espera o próximo toque da aula, que segue sozinha; 0 = a aula terminou.
func lesson_next(guide_node: Node, expected: int) -> void:
	await wait_ui(0.6)
	for i in 30:  # a fala da patinha segue sozinha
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
	await until_visible("Care_puppy_mash")
	for i in 20:  # a janela de comida termina de abrir (a aula a reabre sozinha se algo a fechar)
		var open_plate := find("Care_puppy_mash")
		if open_plate != null and open_plate.is_visible_in_tree():
			break
		await wait_ui(0.3)
	var lesson_guide := main.find_child("LessonGuide", true, false)
	check(lesson_guide != null and lesson_guide.get("kind") == "food" and lesson_guide.get("beat") == 1, "O prato pronto leva à aula da comida (F02B), que assume o gesto da tigela (kind=%s, startable=%s, quest=%s, sheet=%s, cook=%s, notice=%s)" % [str(lesson_guide.get("kind")) if lesson_guide else "-", state.food_lesson_startable(), state.progress.current_main_quest(), main.get_node("Sheet").call("is_open"), load("res://scripts/ui/cook_panel.gd").call("current") != null, main.call("notice_blocked")])
	check(lesson_guide.get("beat") == 1, "A aula começa no toque de arrastar a papinha (toque %s, tipo %s, fala %s)" % [lesson_guide.get("beat"), lesson_guide.get("kind"), lesson_guide.get("_text")])
	var plate := find("Care_puppy_mash")
	var bowl_target: Rect2 = find("PetScreen").call("head_rect")
	if plate:
		var lift: float = load("res://scripts/ui/drag_ghost.gd").LIFT
		drag_food(plate.get_global_rect().get_center(), bowl_target.get_center() + Vector2(0, lift))
		await wait_ui()
	check(state.progress.stat("feed:puppy_mash") == 2, "Dar ao Tiro serve a papinha cozida (a da caixinha foi a primeira) plate=%s bowl=%s pet=%s menu=%s beat=%s root=%s enr=%s run=%s feed=%s meals=%s menuvis=%s" % [str(plate.get_global_rect()) if plate else "-", str(bowl_target), str(find("PetScreen").get_global_rect()) if find("PetScreen") else "-", str(find("FoodMenu").get_global_rect()) if find("FoodMenu") else "-", str(lesson_guide.get("beat")), str(root.size), str(load("res://scripts/ui/week_tutorial.gd").call("enrolled")), str(state.food_lesson_running()), str(state.progress.stat("feed")), str(state.meal_items_owned()), str(find("FoodMenu").visible) if find("FoodMenu") else "-"])
	await wait_ui(0.5)
	await lesson_next(lesson_guide, 2)  # quando ele termina de comer
	var bowls := find("MealDay")
	await tap(bowls)
	await wait_ui(0.5)
	var day_page := find("TodayPanel")
	check(day_page != null and str(day_page.get("lesson")) == "first", "As tigelas abrem a tela Dia e noite explicando")
	if day_page != null:
		await hear(day_page)
	await lesson_next(lesson_guide, 0)
	check(bool(state.meal_info().paw), "A aula dá a primeira patinha")
	check(state.food_lesson_done() and shown("clock") == false, "A aula termina e entrega o relógio (a lição antiga do relógio não repete)")


## Arrasto da comida: sobe primeiro (arrasto vertical = comida; horizontal sobre o cartão rola o carrossel) e depois vai ao alvo.
func drag_food(from: Vector2, to: Vector2) -> void:
	var up := from + Vector2(0, -50)
	pointer(from, true)
	move_pointer(from, up)
	move_pointer(up, to)
	pointer(to, false)
