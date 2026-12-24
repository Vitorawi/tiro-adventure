extends SceneTree
## Recompensa das lendas da lagoa: pegar uma lenda pelo caminho real (robô + `lake_finish`) rende a foto fechada uma vez,
## o troféu aparece na sala da Casa, o toque abre a página dela no almanaque e tudo sobrevive ao save.
## Relógio injetado e sem SaveManager: nada toca o disco.

const LEGENDS: Array[String] = ["legend_barriguda", "legend_relampago", "legend_vovo"]

var state: Node
var db: Node
var motor: GDScript
var bot: GDScript
var card: GDScript
var failures := 0
var t := 1791979200.0
var arrivals: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(170).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Lendas: " + message)


func _photo(legend: String) -> String:
	return "a_" + legend


func _sealed(legend: String) -> int:
	return int(state.call("photo_info", _photo(legend)).get("sealed", 0))


## Uma briga inteira com o robô "bom", fechada como a tela fecha.
func _catch(seed_value: int) -> Dictionary:
	var plan: Dictionary = state.call("start_lake_cast", "")
	if plan.is_empty():
		return {}
	var run: Object = motor.call("new_run", plan)
	var brain: Object = bot.Brain.new("good", bot.SKILLS, seed_value)
	var hooked := false
	while not run.finished() and run.time < 200.0:
		brain.think(run)
		run.step()
		run.events.clear()
		if not hooked and run.hooked >= 0:
			hooked = true
			state.call("lake_hook", run.hooked)
	if not hooked or not run.finished():
		state.call("cancel_lake")
		return {}
	return state.call("lake_finish", run.report(), run)


## Pesca até pegar a lenda (avançando um dia a cada tentativa: é uma por dia).
func _land(legend: String) -> bool:
	for n in 40:
		t += 86400.0
		state.set("test_time", t)
		state.call("dev_lake_ready", 5, "reel_rod" if legend == "legend_barriguda" else "angler_rod", "bait_dough" if legend == "legend_barriguda" else "bait_lure", "", legend)
		var out := _catch(100 + n)
		for id: String in db.get("fishing").fish:
			state.get("inventory").call("remove", id, state.get("inventory").call("count", id))
		if not out.is_empty() and bool(out.legend) and bool(out.caught) and str(out.fish) == legend:
			return true
	return false


func _trophy(room: Node, legend: String) -> Sprite2D:
	return room.find_child("trophy_" + legend, true, false) as Sprite2D


func _tap(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	motor = load("res://scripts/state/lake_fishing.gd")
	bot = load("res://tests/helpers/lake_bot.gd")
	card = load("res://scripts/ui/photo_card.gd")
	root.get_node("Events").house_item_arrived.connect(func(id: String) -> void: arrivals.append(id))
	state.set("test_time", t)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_week_goto", 3)

	check(db.call("album_problems").is_empty() and db.call("house_problems").is_empty(), "catálogos válidos " + str(db.call("album_problems")))
	for legend: String in LEGENDS:
		check(not db.call("photo", _photo(legend)).is_empty(), "foto no catálogo: " + legend)
		for level in [1, 2, 3, 4]:
			check(str(card.call("art_resource_path", _photo(legend), level)) == "res://assets/sprites/ui/album/illustrated/%s.png" % _photo(legend),
					"sem arte por raridade cai na ilustração base: %s %d" % [legend, level])
		check(not state.call("house_has", "trophy_" + legend), "sem troféu antes de pegar: " + legend)
		check(not state.get("album").call("has_photo", _photo(legend)), "sem foto antes de pegar: " + legend)

	var room: Control = load("res://scenes/levels/room/room.tscn").instantiate()
	root.add_child(room)
	await create_timer(0.3).timeout
	for legend: String in LEGENDS:
		check(_trophy(room, legend) != null and not _trophy(room, legend).visible, "lugar vazio escondido: " + legend)

	check(_land("legend_barriguda"), "pegou a Dona Barriguda pelo caminho real")
	await create_timer(0.3).timeout
	check(state.get("album").call("has_photo", _photo("legend_barriguda")) and _sealed("legend_barriguda") == 1, "foto chega fechada")
	check(state.call("house_has", "trophy_legend_barriguda") and _trophy(room, "legend_barriguda").visible, "troféu na sala")
	for other: String in ["legend_relampago", "legend_vovo"]:
		check(not _trophy(room, other).visible and not state.get("album").call("has_photo", _photo(other)), "só o que foi pego: " + other)
	check(_land("legend_barriguda"), "pegou de novo")
	check(_sealed("legend_barriguda") == 1, "a foto vem uma vez só")
	check(arrivals.count("trophy_legend_barriguda") <= 1, "troféu chega uma vez")

	# Toque no troféu: página da lenda no almanaque.
	var sprite := _trophy(room, "legend_barriguda")
	var middle: Vector2 = sprite.position + sprite.get_rect().get_center() * sprite.scale
	await _tap(room.get_global_rect().position + (room.call("world_to_screen", middle) as Vector2))
	await create_timer(0.5).timeout
	var almanac_script: GDScript = load("res://scripts/ui/fish_almanac.gd")
	var almanac: Node = almanac_script.call("current")
	check(almanac != null, "tocar no troféu abre o almanaque")
	if almanac != null:
		check(almanac.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return "Dona Barriguda" in (l as Label).text),
				"na página da Dona Barriguda")
		almanac_script.call("close")

	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	await create_timer(0.3).timeout
	check(state.call("house_has", "trophy_legend_barriguda") and _sealed("legend_barriguda") == 1, "sobrevive ao save")
	check(_trophy(room, "legend_barriguda").visible and not _trophy(room, "legend_vovo").visible, "sala depois de carregar")
	# Outra lenda: só o troféu da última fica na sala.
	check(_land("legend_vovo"), "pegou o Vovô")
	await create_timer(0.3).timeout
	check(_trophy(room, "legend_vovo").visible and not _trophy(room, "legend_barriguda").visible, "um troféu só, o da última lenda")
	# O Tiro contorna o troféu que está na sala.
	for n in 30:
		var from: Vector2 = room.call("random_floor_point", Vector2(300, 420))
		for point: Vector2 in room.call("find_path", from, room.call("random_floor_point", from)):
			check(point.distance_to(Vector2(392, 424)) > 6.0, "caminho não passa por dentro do troféu")
	room.queue_free()
	await process_frame
	print("LEGEND REWARDS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
