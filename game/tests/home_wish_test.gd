extends SceneTree
## O desejo sem cartão (home nova, E3): cada um dos treze desejos responde ao toque no balão; o que ele queria conta sozinho,
## uma vez, quando ele termina de curtir (e, feito fora da aba, ao voltar); dormindo não conta. E o Brincar: o Quintal na
## semana do filhote e na janelinha de Dentinhos em diante; arrastar a bolinha é sempre a bolinha simples.
##   --headless --path game -s res://tests/home_wish_test.gd

const MAX_SAY := 44

var failures := 0
var state: Node
var db: Node
var events: Node
var main: Control
var pet: Control
var tray: Control
var worlds: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("HOME DESEJO: tempo esgotado")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME DESEJO: " + message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame


func until(done: Callable, limit: float = 4.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


func seen(node_name: String) -> Control:
	for found: Node in main.find_children(node_name, "Control", true, false):
		if (found as Control).is_visible_in_tree() and not found.is_queued_for_deletion():
			return found as Control
	return null


func stat(id: String) -> int:
	return state.progress.stat(id)


## Fecha tudo, volta à aba do Tiro e o deixa satisfeito e acordado.
func calm() -> void:
	load("res://tests/helpers/strip_player.gd").calma(state)
	for item: String in state.deliverable_gifts():
		state.deliver_growth(item)
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	events.sheet_close_requested.emit()
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	load("res://scripts/ui/notebook/notebook_screen.gd").call("close_current", true)
	var buy: Object = load("res://scripts/ui/purchase_card.gd").call("current")
	if buy != null:
		buy.call("close")
	tray.call("cancel")
	state.dog.sleeping = false
	for need: String in ["hunger", "happiness", "hygiene", "energy"]:
		state.dev_set_need(need, 100.0)
	main.call("show_screen", &"pet")
	(pet.find_child("MoodBubble", true, false) as Control).hide()
	await wait(0.3)


func give_wish(id: String, item: String = "") -> void:
	state.wishes.done_count = maxi(1, int(state.wishes.done_count))  # o primeiro é sempre o carinho
	var def: Dictionary = state.wish_def(id)
	var key := str(def.get("goal", {}).get("key", "feed"))
	state.wishes.current = {"id": id, "item": item, "period": state.moment_period(), "progress": stat(key), "since": state.now()}
	state._changed()
	await process_frame


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	events = root.get_node("Events")
	state.reset()
	state.dev_start_praca()
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	pet = main.find_child("PetScreen", true, false)
	tray = main.find_child("CareTray", true, false)
	events.world_requested.connect(func(world: String, place: String) -> void: worlds.append(world + "/" + place))
	for lesson: Dictionary in db.week_tutorials:  # aqui só o desejo; as lições têm teste próprio
		state.week.tutorial[str(lesson.id)] = {"done": true}
	await wait(0.4)
	_texts()
	await _every_wish()
	await _counts_alone()
	await _play()
	print("HOME WISH TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _texts() -> void:
	for lesson: Dictionary in db.week_tutorials:
		if int(lesson.get("day", 0)) < 2 or int(lesson.day) > 11 or bool(lesson.get("native", false)):
			continue
		for row: Dictionary in lesson.get("steps", []):
			check(str(row.get("say", "")).length() <= MAX_SAY, "%s: fala com %d letras (%s)" % [lesson.id, str(row.say).length(), row.say])
	for text: String in (load("res://scripts/ui/album_book.gd").get("SAY") as Dictionary).values():
		check(text.length() <= MAX_SAY, "Álbum: fala com %d letras (%s)" % [text.length(), text])


## Nenhum desejo fica sem saída: o toque resolve ali ou leva ao lugar.
func _every_wish() -> void:
	var ids: Array = db.wishes.wishes.keys()
	check(ids.size() == 13, "treze desejos (%d)" % ids.size())
	state.inventory.add("herb_shampoo", 1)
	state.inventory.add("basic_brush", 1)
	for id: String in ids:
		await calm()
		var item := ""
		if id == "recipe_novelty":
			item = str(db.dishes.tastes.keys()[0])
		await give_wish(id, item)
		worlds.clear()
		var before := {"play": stat("play"), "bathe": stat("bathe"), "brush": stat("brush")}
		pet.call("_answer_wish")
		await process_frame
		var mood := pet.find_child("MoodBubble", true, false) as Control
		var here: bool = (mood.visible and id == "pet") or bool(tray.call("wheel_open")) or (tray.get("_choice") as Control).visible \
			or load("res://scripts/ui/notebook/notebook_screen.gd").call("current") != null or before.keys().any(func(key: String) -> bool: return stat(key) > int(before[key]))
		check(here or not worlds.is_empty(), "%s: o toque resolve ou leva (%s)" % [id, worlds])
		check(main.find_child("WishCard", true, false) == null, "%s: sem cartão" % id)
		if id in ["meet", "walk", "walk_long", "train", "dig"]:
			check(worlds.size() == 1, "%s leva a um lugar só: %s" % [id, worlds])
	# Cavar vai ao mundo que tem um montinho esperando.
	await calm()
	for world: String in state.finds.worlds:
		state.finds.worlds[world].pending = 0
	var target: Dictionary = load("res://scripts/ui/wish_ui.gd").call("go_target", state.wish_def("dig"))
	check(str(target.world) == "farm" and not target.has("place"), "sem montinho nenhum, o Sítio: %s" % target)
	if state.finds.worlds.has("park"):
		state.finds.worlds.park.pending = 1
		target = load("res://scripts/ui/wish_ui.gd").call("go_target", state.wish_def("dig"))
		check(str(target.get("place", "")) == "find" and state.dig_error(str(target.world)) == "", "com montinho, o mundo dele: %s" % target)


func _counts_alone() -> void:
	# Aqui: fez o carinho, conta uma vez, sem mais nenhum toque.
	await calm()
	await give_wish("pet")
	var done := stat("wish")
	state.pet("head")
	check(await until(func() -> bool: return stat("wish") == done + 1, 20.0), "o carinho feito conta sozinho")
	check(state.wish_id() == "", "o desejo sai do balão")
	await wait(1.2)
	check(stat("wish") == done + 1, "uma vez só")
	# Dormindo não conta; acordou, conta.
	await calm()
	await give_wish("pet")
	state.pet("head")
	state.set_sleeping(true)
	await wait(2.0)
	check(stat("wish") == done + 1, "dormindo não conta")
	state.set_sleeping(false)
	check(await until(func() -> bool: return stat("wish") == done + 2, 20.0), "ao acordar, conta")
	# Feito fora daqui (vovó, passeio, aula): conta ao voltar para a aba.
	await calm()
	await give_wish("meet")
	main.call("show_screen", &"map")
	await wait(0.3)
	state.talk_to("bloblo")
	events.sheet_close_requested.emit()
	await wait(1.2)
	check(stat("wish") == done + 2, "fora da aba do Tiro ainda não conta")
	main.call("show_screen", &"pet")
	await wait(0.2)
	events.sheet_close_requested.emit()
	check(await until(func() -> bool: return stat("wish") == done + 3, 20.0), "ao voltar, conta (%s)" % state.wish_error())


func _play() -> void:
	# De Dentinhos em diante: a janelinha com o Quintal e a Bola.
	await calm()
	state.wishes.current = {}
	check(not state.farm_week_active() and state.yard_open("ball"), "Dentinhos com o Quintal aberto")
	tray.call("choose_care", "ball")
	await wait(0.2)
	check(seen("PlayChoice") != null and seen("PlayYard") != null and seen("PlayBall") != null, "Brincar abre a janelinha com Quintal e Bola")
	var played := stat("play")
	await wait(0.2)
	(seen("PlayYard") as Button).pressed.emit()
	check(await until(func() -> bool: return seen("YardMenu") != null), "Quintal abre o menu das brincadeiras")
	check(main.get("_current_screen") == &"pet", "sem sair da aba do Tiro")
	await calm()
	_throw()
	await wait(0.3)
	check(stat("play") == played + 1 and seen("YardMenu") == null and seen("PlayChoice") == null, "arrastar a bolinha é a bolinha simples")
	# Na semana do filhote o Quintal abre direto.
	state.dev_start_teething()
	state._changed()
	await calm()
	check(state.farm_week_active() and state.yard_open("ball"), "semana do filhote com o Quintal aberto")
	tray.call("choose_care", "ball")
	check(await until(func() -> bool: return seen("YardMenu") != null), "Brincar abre o Quintal direto")
	await calm()
	played = stat("play")
	_throw()
	await wait(0.3)
	check(stat("play") == played + 1 and seen("YardMenu") == null, "e arrastar continua sendo a bolinha simples")


## Pega a bolinha da fileira e joga para o alto.
func _throw() -> void:
	var from: Vector2 = tray.call("item_center", "ball")
	tray.call("press_item", "ball", from)
	for i in 6:
		tray.call("move_item", from + Vector2(0, -30.0 * (i + 1)))
		OS.delay_msec(12)
	tray.call("release_item", from + Vector2(0, -190.0))
