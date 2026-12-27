extends SceneTree
## A conversa no mapa (M5): a mesma cena da tela de Missões, só com os assuntos de uma pessoa. Toque de verdade.
## Com `--shots[=pasta]` (sem --headless) grava os estados em build/screenshots/<pasta>.

const Talk := preload("res://tests/helpers/talk.gd")

var failures := 0
var state: Node
var db: Node
var main: Control
var board: GDScript
var shots := ""


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("CONVERSA: " + message)


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots"):
			shots = argument.get_slice("=", 1) if "=" in argument else "conversa"
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	if shots == "":
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	db = root.get_node("Database")
	board = load("res://scripts/ui/quest_board.gd")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", shots == "")
	for case: Callable in [_first_talk, _requests, _prize, _give, _service, _outside, _tab, _greeting, _nina, _guide]:
		await _fresh()
		await case.call()
		print("mission_talk_test: ", case.get_method(), " ok" if failures == 0 else " (falhas até aqui: %d)" % failures)
	if main != null:
		main.queue_free()
	await wait(0.1)
	print("mission_talk_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


# --- ajudas ----------------------------------------------------------------------------

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func frames(count: int = 4) -> void:
	for i in count:
		await process_frame


## Um save novo, sem lições nem cartões, com a casca montada.
func _fresh() -> void:
	if main != null:
		root.remove_child(main)
		main.queue_free()
		await frames(3)
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	await _build()


func _build() -> void:
	for lesson: Dictionary in db.week_tutorials:
		state.week.tutorial[lesson.id] = {"done": true}
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await wait(0.4)
	_shell()


func _shell() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		main.get(member).hide()


func _chapter(number: int) -> void:
	state.dev_jump_to_chapter(number)
	state.dev_set_phase("puppy" if number < 12 else "teething")
	state.finish_food_lesson()
	for phase: String in state.growth.ceremonies:
		state.growth.ceremonies[phase].seen = true
	_quiet()


func _quiet() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()
	state._changed()


func _go(world: String) -> void:
	_shell()
	main.call("_on_world_requested", world, "")
	await wait(1.6)
	_shell()


func tap(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await frames(3)


func part(node_name: String) -> Control:
	var talk: Control = Talk.current()
	return null if talk == null else talk.find_child(node_name, true, false) as Control


func press(node_name: String) -> void:
	await wait(0.4)  # a trava do toque duplo
	var node := part(node_name)
	check(node != null and node.is_visible_in_tree(), "falta " + node_name)
	if node != null and node.is_visible_in_tree():
		await tap(node.get_global_rect().get_center())


func snap(label: String) -> void:
	if shots == "":
		return
	await wait(0.9)
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/%d" % [shots, root.size.x])
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


## A cena está certa: ninguém em cima de ninguém, dentro da tela, com a faixa e a pílula recolhidas.
func _scene(context: String) -> void:
	if shots != "":
		await wait(0.9)  # quem falava na faixa ainda vem voando
	var talk: Control = Talk.current()
	check(talk != null and talk.is_visible_in_tree(), context + ": a conversa está à vista")
	if talk == null:
		return
	check(not bool(main.get_node("Sheet").call("is_open")), context + ": nenhuma folha antiga")
	var strip := main.find_child("NextStep", true, false) as Control
	check(not strip.is_visible_in_tree() or bool(strip.call("has_notice")), context + ": a faixa se recolheu (só um aviso passa nela)")
	check(not (main.find_child("WorldBar", true, false) as Control).visible, context + ": a pílula do mundo também")
	var person := part("Person")
	check(person.visible and person.texture != null, context + ": a pessoa no meio")
	var balloon := part("MissionBalloon").get_global_rect()
	check(balloon.position.x >= 0.0 and balloon.end.x <= root.size.x + 0.5, context + ": balão na tela")
	for tile: Node in talk.find_children("Service_*", "Button", true, false):
		var rect := (tile as Control).get_global_rect()
		check(rect.position.y >= balloon.end.y - 1.0, "%s: %s embaixo do balão" % [context, tile.name])
		check(rect.position.x >= 0.0 and rect.end.x <= root.size.x and rect.size.x >= 44.0, "%s: %s na tela" % [context, tile.name])
	for label: Node in talk.find_children("ServiceName_*", "Label", true, false):
		var text := label as Label
		var width := text.get_theme_font("font").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.get_theme_font_size("font_size")).x
		check(width <= text.size.x + 1.0, "%s: nome cortado: %s" % [context, text.text])
		for tab: Control in (main.get("_tabs") as Dictionary).values():
			var cushion := tab.find_child("Cushion", true, false) as Control
			if tab.is_visible_in_tree() and cushion != null:
				check(text.get_global_rect().get_center().y + 8.0 <= cushion.get_global_rect().position.y, "%s: %s em cima da aba" % [context, text.text])


func _gone(context: String) -> void:
	await wait(0.4)
	check(Talk.current() == null and main.find_child("MissionTalk", true, false) == null, context + ": a conversa fechou")
	check((main.find_child("WorldBar", true, false) as Control).visible, context + ": a pílula do mundo voltou")
	check(not (main.get("_row2_blockers") as Dictionary).has("mission_talk"), context + ": a faixa voltou")


# --- casos -----------------------------------------------------------------------------

## A vovó, da primeira vez: fala por fala com a seta, o prêmio de ter conversado e o pedido dela.
func _first_talk() -> void:
	state.dev_complete_quest("lais_photo")
	_quiet()
	await _go("farm")
	Talk.open("bloblo")
	await frames(4)
	await _scene("primeira conversa")
	await snap("1_apresentacao")
	check(str(Talk.content().key) == "intro" and part("BalloonMore").visible, "ela se apresenta, com a seta")
	check(not part("BalloonGo").visible, "sem botão na apresentação")
	Talk.close()
	await _gone("fechada no meio")
	check(not state.progress.seen.has("npc_intro:bloblo"), "fechar no meio não perde a apresentação")
	Talk.open("bloblo")
	await frames(4)
	# Tocar fora, na apresentação, só passa para a próxima.
	var first := str(Talk.content().text)
	await tap(Vector2(20.0, 300.0))
	check(Talk.current() != null and str(Talk.content().text) != first, "tocar fora na apresentação passa para a próxima fala")
	for i in 8:
		if str(Talk.content().get("key", "")) != "intro":
			break
		await tap(part("BalloonMore").get_global_rect().get_center())
	check(state.progress.seen.has("npc_intro:bloblo"), "fim da apresentação fica salvo")
	check(Talk.current() != null and str(Talk.content().key) != "intro", "e a conversa continua: %s" % str(Talk.content().get("key", "")))
	await snap("2_depois_da_apresentacao")
	Talk.close()
	await _gone("fim")
	Talk.open("bloblo")
	await frames(3)
	check(str(Talk.content().key) != "intro", "não se apresenta de novo")


## Vários pedidos da mesma pessoa, com setas; o Ir fecha e leva.
func _requests() -> void:
	_chapter(5)
	await _go("farm")
	state.progress.seen["npc_intro:bloblo"] = true
	var mine: Array = board.call("of", "bloblo")
	check(mine.size() >= 2, "a vovó tem %d pedidos" % mine.size())
	Talk.open("bloblo")
	await frames(3)
	var said: Array = Talk.through()
	print("  falas: ", said)
	await frames(3)
	await _scene("pedidos")
	await snap("3_pedidos")
	check(str(Talk.content().btn) in ["go", "give"] and part("BalloonGo").is_visible_in_tree(), "o pedido tem botão")
	check(part("MissionShelf").visible and part("Cards").get_child_count() == mine.size(), "prateleira com %d pedidos" % mine.size())
	var before := str(Talk.content().key)
	var other := str(mine[1].key if mine[0].key == before else mine[0].key)
	await press("Request_" + other.replace(":", "_"))
	check(str(Talk.content().key) == other, "tocar no cartão mostra aquele pedido dela")
	Talk.through()
	await frames(2)
	await snap("3b_outro_pedido")
	if str(Talk.content().btn) == "go":
		var key := str(Talk.content().key)
		await press("BalloonGo")
		await _gone("Ir")
		check(str(board.call("following")) == key, "e a faixa segue o pedido escolhido")


## O prêmio que ela tem para entregar, pego ali mesmo.
func _prize() -> void:
	_chapter(5)
	await _go("farm")
	state.progress.seen["npc_intro:bloblo"] = true
	state._queue_prize({"id": "t:1", "npc": "bloblo", "rewards": {"coins": 12, "items": {"egg": 1}}})
	state._queue_prize({"id": "t:2", "npc": "lais", "rewards": {"coins": 30}})
	state._changed()
	await frames(3)
	check(str((load("res://scripts/ui/places.gd") as GDScript).call("npc_badge", "bloblo")) == "ready", "o rosto dela no mapa tem o check")
	Talk.open("bloblo")
	await frames(3)
	await _scene("prêmio")
	await snap("4_premio")
	check(bool(Talk.content().gold) and str(Talk.content().btn_text) == "Pegar", "balão dourado, só o dela (%s)" % str(Talk.content().get("btn_text", "")))
	var coins: int = state.coins
	await press("BalloonGo")
	check(state.coins == coins + 12, "paga uma vez (%d)" % (state.coins - coins))
	check((state.prizes_waiting() as Array).size() == 1, "o prêmio da Laís continua esperando na faixa")
	await wait(0.2 if shots == "" else 4.0)
	check(Talk.current() != null and not bool(Talk.content().gold), "e a conversa segue com o pedido")


## Entregar ali o que ela pediu.
func _give() -> void:
	_chapter(5)
	for i in 12:
		var active := str(state.progress.current_line_quest("bloblo"))
		if active in ["bloblo_stew", ""]:
			break
		state.dev_complete_quest(active)
	_quiet()
	await _go("farm")
	state.progress.seen["npc_intro:bloblo"] = true
	state.inventory.add("vegetable_soup", 1)
	board.call("follow", "quest:bloblo_stew")
	state._changed()
	await frames(3)
	Talk.open("bloblo")
	await frames(3)
	Talk.through()
	await frames(3)
	await _scene("entrega")
	await snap("5_dar")
	check(str(Talk.content().btn) == "give", "com tudo na mão é Dar (%s)" % str(Talk.content()))
	var coins: int = state.coins
	await press("BalloonGo")
	check(state.progress.claimed_quests.has("bloblo_stew") and state.coins == coins + 15, "entregou e pagou na hora")
	board.call("follow", "")


## Os lugares que ela cuida, embaixo: tocar fecha e abre.
func _service() -> void:
	_chapter(5)
	await _go("farm")
	state.progress.seen["npc_intro:bloblo"] = true
	Talk.open("bloblo")
	await frames(3)
	Talk.through()
	var list: Array = (load("res://scripts/ui/mission_talk.gd") as GDScript).call("services_of", "bloblo")
	var tiles := (Talk.current() as Control).find_children("Service_*", "Button", true, false)
	check(tiles.size() == mini(4, list.size()) and not tiles.is_empty(), "um cartão por lugar aberto (%d de %d)" % [tiles.size(), list.size()])
	await press("Service_early_market")
	await _gone_talk("lugar")
	await wait(0.5)
	check((load("res://scripts/ui/market_stall.gd") as GDScript).call("current") != null, "a banca abriu")
	await snap("6_banca")
	(load("res://scripts/ui/market_stall.gd") as GDScript).call("close_current", true)
	root.get_node("Events").sheet_close_requested.emit()


func _gone_talk(context: String) -> void:
	await wait(0.4)
	check(Talk.current() == null, context + ": a conversa fechou")


func _outside() -> void:
	_chapter(5)
	await _go("farm")
	state.progress.seen["npc_intro:bloblo"] = true
	Talk.open("bloblo")
	await frames(3)
	Talk.through()
	await frames(2)
	var person := part("Person").get_global_rect()
	await tap(person.get_center())
	check(Talk.current() != null, "tocar na pessoa não fecha")
	Talk.through()
	await tap(Vector2(12.0, 200.0))
	await _gone("tocar fora")
	# O mapa não recebe o toque por baixo do véu.
	Talk.open("bloblo")
	await frames(3)
	check((Talk.current() as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "o véu segura o toque")
	Talk.close()
	await _gone("de novo")


func _tab() -> void:
	_chapter(5)
	await _go("farm")
	state.progress.seen["npc_intro:bloblo"] = true
	for id: String in ["PetTab", "MapTab"]:
		await _go("farm")
		Talk.open("bloblo")
		await frames(3)
		var button := main.find_child(id, true, false) as Button
		await tap(button.get_global_rect().get_center())
		await wait(0.4)
		check(Talk.current() == null, "tocar na aba %s fecha" % id)
		var selector := main.find_child("MapView", true, false) as Control
		check(id == "PetTab" or selector == null or not selector.is_visible_in_tree(), "a aba do lugar só fecha a conversa")
	check(main.get("_current_screen") == &"map", "e continua no mapa")


## Sem pedido nem prêmio: a saudação, sem botão.
func _greeting() -> void:
	_chapter(5)
	await _go("house")
	for id: String in db.quests:
		if str(db.quests[id].get("npc", "")) == "lais" or str(db.quests[id].get("kind", "")) == "main":
			state.progress.claimed_quests[id] = true
	_quiet()
	Talk.open("lais")
	await frames(3)
	await _scene("saudação")
	await snap("7_saudacao")
	check(str(Talk.content().key) == "greet" and str(Talk.content().text) == str(db.npcs.lais.greeting), "a saudação (%s)" % str(Talk.content().get("key", "")))
	check(not part("BalloonGo").visible and not part("BalloonMore").visible, "sem botão nem seta")
	Talk.close()
	await _gone("saudação")


## A Nina termina a apresentação no painel de passeios.
func _nina() -> void:
	_chapter(12)
	for id: String in ["park_leash", "park_training", "park_tour"]:
		state.dev_complete_quest(id)
	state.inventory.add("first_leash", 1)
	state.deliver_growth("first_leash")
	state.finish_leash_training()
	_quiet()
	await _go("park")
	Talk.open("nina")
	await frames(3)
	await _scene("Nina")
	await snap("8_nina")
	check(str(Talk.content().get("key", "")) == "intro", "a Nina se apresenta (%s)" % str(Talk.content().get("key", "")))
	Talk.through()
	var opened := false
	for i in 80:
		await wait(0.05)
		opened = main.find_child("LeashGo_park_loop", true, false) != null
		if opened:
			break
	check(Talk.current() == null and opened, "no fim, o painel de passeios")
	check(state.progress.seen.has("npc_intro:nina"), "apresentação da Nina salva")


## O Guia fecha a conversa no fim da apresentação.
func _guide() -> void:
	_chapter(14)
	for id: String in ["trail_fred", "trail_fred_treat", "trail_walk"]:
		state.dev_complete_quest(id)
	state._count("leash_walk:forest_trail")
	_quiet()
	await _go("nature")
	Talk.open("guide")
	await frames(3)
	check(Talk.current() != null, "o Guia está no Bosque")
	if Talk.current() == null:
		return
	await _scene("Guia")
	await snap("9_guia")
	Talk.through()
	await _gone("Guia")
	check(state.progress.seen.has("npc_intro:guide"), "apresentação do Guia salva")
