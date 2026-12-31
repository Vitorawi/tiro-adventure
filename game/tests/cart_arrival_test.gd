extends SceneTree
## Capítulo 3: o desejo, a chegada do Feirante na faixa ("O Feirante chegou!" + Ir), a apresentação dele na carroça e a
## primeira encomenda dizendo o prato (uma sopinha). Toque de verdade. Também os saves de antes da mudança.
## Com `--shots[=pasta]` (sem --headless) grava os estados em build/screenshots/<pasta>.

const Talk := preload("res://tests/helpers/talk.gd")

var failures := 0
var state: Node
var db: Node
var main: Control
var strip: Control
var shots := ""


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FEIRANTE: " + message)


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots"):
			shots = argument.get_slice("=", 1) if "=" in argument else "feirante"
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	if shots == "":
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	db = root.get_node("Database")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", shots == "")
	_old_saves()
	await _arrival()
	print("cart_arrival_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func snap(label: String) -> void:
	if shots == "":
		return
	await wait(1.0)
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/%d" % [shots, root.size.x])
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func quiet() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		main.get(member).hide()


func tap(node: Control, context: String) -> void:
	check(node != null and node.is_visible_in_tree(), "falta à vista: " + context)
	if node == null or not node.is_visible_in_tree():
		return
	var at := node.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await process_frame


func part(node_name: String) -> Control:
	var talk: Control = Talk.current()
	return null if talk == null else talk.find_child(node_name, true, false) as Control


func strip_text() -> String:
	return str((strip.get("_line") as Dictionary).get("state", ""))


## Pega o que a faixa tiver (ossinhos, caixinha), sem as danças.
func take_all() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()


# --- saves de antes: a carroça era o último passo do capítulo 4 ------------------------------------------

func _load(claimed: Array, stats: Dictionary = {}) -> void:
	state.reset()
	state.dev_jump_to_chapter(2)
	state.progress.claimed_quests["lais_first_wish"] = true
	for id: String in ["cart_meet", "week_cart_order"]:
		state.progress.claimed_quests.erase(id)
	for id: String in claimed:
		state.progress.claimed_quests[id] = true
	for key: String in stats:
		state.progress.stats[key] = stats[key]
	state.progress.seen.erase("npc_intro:merchant")
	state.news.clear()
	state.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))


func _old_saves() -> void:
	_load(["week_coop", "week_hen"])
	check(state.progress.current_main_quest() == "week_eggs", "save no meio do capítulo 4 segue de onde estava (%s)" % state.progress.current_main_quest())
	check(state.merchant_intro_due(), "e o Feirante ainda se apresenta na primeira visita")
	_load(["week_coop", "week_hen", "week_eggs", "week_egg_dish"])
	check(state.progress.current_main_quest() == "week_biscuits" and state.news.has("chapter:4"), "save parado na carroça segue para o capítulo 5, com a novidade")
	_load(["week_coop", "week_hen", "week_eggs", "week_egg_dish", "week_cart_order", "week_biscuits"], {"cart_delivery": 2})
	check(state.progress.current_main_quest() == "week_sit" and not state.news.has("chapter:4"), "save adiantado não volta de capítulo")
	check(not state.merchant_intro_due(), "quem já é freguês não ouve a apresentação")
	_load([])
	check(state.progress.current_main_quest() == "cart_meet", "antes do galinheiro, conhece o Feirante")


# --- o caminho novo -------------------------------------------------------------------------------------

func _arrival() -> void:
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_jump_to_chapter(2)
	state.dev_set_phase("puppy")
	state.finish_food_lesson()
	state.finish_album_tutorial()
	for phase: String in state.growth.ceremonies:
		state.growth.ceremonies[phase].seen = true
	for id: String in ["stove", "fridge"]:
		state._grant_upgrade(id)
	for lesson: Dictionary in db.week_tutorials:
		state.week.tutorial[lesson.id] = {"done": true}
	take_all()
	state.news.clear()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await wait(0.6)
	quiet()
	strip = main.get_node("TopBar").get("next_step")
	check(state.progress.current_main_quest() == "lais_first_wish", "o capítulo 3 começa no desejo")
	check(state.shop_error("week_cart") == "" , "a carroça já está lá")

	# O desejo atendido traz a novidade na faixa.
	state._count("wish")
	state._changed()
	take_all()
	await wait(0.5)
	check(state.progress.current_main_quest() == "cart_meet", "depois do desejo, o Feirante")
	check(strip_text() == "news" and str(state.news_now().get("text", "")) == "O Feirante chegou!", "a faixa anuncia: %s" % str(state.news_now()))
	await snap("1_faixa_chegou")
	await tap(strip.find_child("StepGo", true, false), "Ir da novidade")
	await wait(3.2)
	quiet()

	# Ele se apresenta em três falas curtas, por cima da carroça.
	check(Talk.current() != null and str(Talk.content().get("key", "")) == "intro", "o Ir leva à carroça e ele se apresenta (%s)" % str(Talk.content().get("key", "")))
	check(not state.news.has("step:cart_meet"), "a novidade não volta")
	if Talk.current() == null:
		return
	for i in 3:
		check(str(Talk.content().get("key", "")) == "intro", "fala %d da apresentação" % (i + 1))
		check(part("TalkServices") == null or part("TalkServices").get_child_count() == 0, "sem os lugares da Vila, ainda fechada")
		await snap("2_apresentacao_%d" % (i + 1))
		await wait(0.4)
		await tap(part("BalloonMore"), "seta da fala")
		await wait(0.2)
	check(state.progress.seen.has("npc_intro:merchant") and state.progress.stat("talk:merchant") == 1, "a apresentação fica salva")
	check(state.progress.current_main_quest() == "week_cart_order", "e a primeira encomenda já é o passo da vez")
	take_all()
	await wait(0.6)

	# O pedido diz o prato, com o desenho e o prêmio, e o Ir abre a receita certa.
	var board: GDScript = load("res://scripts/ui/quest_board.gd")
	var story: Dictionary = board.call("story")
	check(story.npc == "merchant" and story.steps[0].text == "Fazer uma sopinha" and story.steps[1].text == "Levar ao Feirante", "os dois passos do pedido: %s" % str(story.steps.map(func(row: Dictionary) -> String: return row.text)))
	check(str(board.call("target", story).get("place", "")) == "recipe:vegetable_soup", "o Ir abre a receita da sopinha")
	if Talk.current() != null:
		Talk.through()
		await wait(0.6)
	await snap("3_pedido")
	Talk.close()
	await wait(0.8)
	main.call("_on_world_requested", "farm", "week_cart")
	await wait(1.8)
	check(main.find_child("CartScreen", true, false) != null and Talk.current() == null, "da segunda vez a carroça abre os pedidos")
	check(state.merchant_asks()[0] == {"kind": "type", "key": "sopinha"}, "a sopinha que ele pediu é o primeiro pedido: %s" % str(state.merchant_asks()))
	check(main.find_child("Dish_cook", true, false) != null, "sem prato pronto, o cartão leva à cozinha")
	await snap("4_carroca")
	root.get_node("Events").sheet_close_requested.emit()
	(load("res://scripts/ui/frame_panel.gd") as GDScript).call("close_current")
	await wait(0.6)
	await snap("5_faixa_sopinha")

	# Pronta a sopinha (de qualquer jeito de cozinhar), o passo vira a entrega; comeu, volta a pedir.
	state.inventory.add("vegetable_soup", 1)
	state._changed()
	await wait(0.4)
	story = board.call("story")
	check(story.steps[0].done and story.now == 1 and str(board.call("target", story).get("place", "")) == "week_cart", "com a sopinha na mão, levar ao Feirante")
	await snap("6_faixa_levar")
	state.inventory.remove("vegetable_soup", 1)
	check(not board.call("story").steps[0].done, "sem sopinha, volta a pedir uma")
	state.inventory.add("vegetable_soup", 1)
	state._changed()
	main.call("_on_world_requested", "farm", "week_cart")
	await wait(1.8)
	await snap("7_entregar")
	var card := main.find_child("Dish_vegetable_soup", true, false) as Control
	check(card != null, "a sopinha pronta está no balcão")
	await tap(card, "a sopinha")
	await wait(0.5)
	var coins: int = state.coins
	var button := main.find_child("DeliverOrder", true, false) as Control
	await tap(button, "Entregar")
	await wait(0.4)
	check(state.progress.stat("cart_delivery") >= 1 and state.coins > coins and state.inventory.count("vegetable_soup") == 0, "entregou a sopinha e recebeu (%d)" % (state.coins - coins))
	check(state.progress.claimed_quests.has("week_cart_order") and state.progress.chapter_index() == 4, "o capítulo 3 termina na primeira encomenda")
	(load("res://scripts/ui/frame_panel.gd") as GDScript).call("close_current")
	take_all()
	check(str(state.news_now().get("text", "")) == "O galinheiro abriu!", "e abre o galinheiro: %s" % str(state.news_now()))
	await wait(0.8)
	await snap("8_galinheiro")
