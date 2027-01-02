extends SceneTree
## Joga a primeira caixa do Feirante na tela de verdade, só obedecendo ao tutorial (toca e puxa onde ele aponta).
## Falha se o guia ficar mudo sem a caixa fechar. Serve de teste (--headless) e de filme (--write-movie / --fixed-fps).
## godot --path game --resolution 360x780 -s res://tests/box_tutorial_film.gd -- [--out=<pasta>] [--dishes=3] [--film] (filme: com --write-movie, no ritmo de gente e com a bolinha do dedo)

var state: Node
var db: Node
var main: Control
var guide: Node
var out := ""
var dishes := 3
var heard: Array[String] = []
var shots := 0
var film := false
var scene := ""  # só uma lição de depois: stuck, known, one, buy, ring
var dot: Panel


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--dishes="): dishes = int(arg.trim_prefix("--dishes="))
		if arg == "--film": film = true
		if arg.begins_with("--scene="): scene = arg.trim_prefix("--scene=")
	_run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func board() -> Control:
	return main.find_child("BoxBoard", true, false) as Control


func finger(at: Vector2, down: bool) -> void:
	if not film: return
	if dot == null:
		dot = Panel.new()
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color(1, 1, 1, 0.55)
		skin.border_color = Color(0.3, 0.16, 0.05, 0.6)
		skin.set_border_width_all(2)
		skin.set_corner_radius_all(18)
		dot.add_theme_stylebox_override("panel", skin)
		dot.size = Vector2(36, 36)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var layer := CanvasLayer.new()
		layer.layer = 100
		layer.add_child(dot)
		root.add_child(layer)
	dot.position = at - Vector2(18, 18)
	dot.visible = down


func mouse(at: Vector2, pressed: bool) -> void:
	finger(at, pressed)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func tap(at: Vector2) -> void:
	mouse(at, true)
	await wait(0.1 if film else 0.06)  # curto: gravando devagar, 0,38 s de relógio já vira "segurar"
	mouse(at, false)


func drag(from: Vector2, to: Vector2) -> void:
	mouse(from, true)
	for i in 24:
		await process_frame
		var event := InputEventMouseMotion.new()
		event.position = from.lerp(to, smoothstep(0.0, 1.0, (i + 1) / 24.0))
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)
		finger(event.position, true)
	mouse(to, false)


func shot(id: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	shots += 1
	var path := ProjectSettings.globalize_path("res://../build/screenshots/%s/%02d_%s.png" % [out, shots, id])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false


func _claim_before(quest: String) -> void:
	var quests: Dictionary = db.quests
	var aim: Dictionary = quests[quest]
	for id: String in quests:
		if quests[id].get("kind") == "main" and int(quests[id].chapter) * 1000 + int(quests[id].order) < int(aim.chapter) * 1000 + int(aim.order):
			state.progress.claimed_quests[id] = true


## Pratos que fecham a caixa da vez, prontos na geladeira.
func _cook(many: int) -> void:
	var rules: GDScript = load("res://scripts/state/box_rules.gd")
	var order: Dictionary = state.call("_box_order")
	var inside: Dictionary = state.call("box_view").inside
	var made := 0
	for dish: Dictionary in rules.call("plan", order, {}, {}, state.week.box.get("seen", {}), int(state.week.box.order.day)):
		if made >= many: break
		if inside.has(dish.t): continue
		var item: String = load("res://scripts/state/dish_rules.gd").call("make_id", dish.t, dish.it, 1)
		if state.inventory.count(item) > 0: continue
		db.call("ensure_dish", item)
		state.inventory.add(item, 1)
		made += 1
	root.get_node("Events").state_changed.emit()


func _run() -> void:
	state = root.get_node("GameState")
	db = root.get_node("Database")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	load("res://scripts/ui/home_pace.gd").set("enabled", false)
	root.size = Vector2i(540, 1170) if film else Vector2i(360, 780)  # filme nítido: pede override.cfg com a janela de 540x1170
	root.content_scale_size = Vector2i(360, 780)
	state.call("reset")
	state.progress.seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	_claim_before({"": "week_cart_order", "ring": "teeth_3_ring"}.get(scene, "week_bridge"))
	for lesson: Dictionary in db.week_tutorials:
		if not lesson.get("box", false) or scene != "" and lesson.id != {"stuck": "box_tip", "known": "box_known", "one": "box_one", "buy": "box_buy", "more": "box_more", "help": "box_help", "ring": "box_ring"}.get(scene):
			state.week.tutorial[lesson.id] = {"done": true}
	state.week.tutorial["arrival"] = {"done": true}
	state.coins = 60
	for item: String in ["carrot", "potato", "pumpkin"]:
		state.inventory.add(item, 5)
	# A conversa de apresentação é do passo anterior (cart_meet).
	state.progress.stats["talk:merchant"] = 1
	state.progress.seen["npc_intro:merchant"] = true
	state.call("_mark_all_seen")
	state.call("dev_grant_upgrade", "stove")
	for item: String in ["zucchini", "oat", "tomato", "sweet_potato"]:
		if db.items.has(item): state.inventory.add(item, 5)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	if out != "": RenderingServer.render_loop_enabled = false
	await wait(0.6)
	for modal: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(modal) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	guide = main.find_child("WeekTutorial", true, false)
	guide.set("_resume_pending", false)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(1.6)
	if scene != "": _prepare()
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")
	if scene == "": _cook(dishes)
	await wait(0.3)
	if scene == "help":
		await wait(1.5)
		await shot("antes_do_help")
		await tap((board().get("_help") as Control).get_global_rect().get_center())
	if board() == null:
		return _end("a caixa não abriu")
	if scene != "":
		await _late()
		return
	var closed_at := -1.0
	var clock := 0.0
	var quiet := 0.0
	var last := ""
	while clock < (300.0 if dishes < 3 else 220.0):
		await wait(0.2)
		clock += 0.2
		var id := str(guide.get("active")) if guide.visible else ""
		var step := int(guide.get("step"))
		var key := "%s/%d" % [id, step]
		if await _cooking():
			quiet = 0.0
			last = ""
			continue
		if board() == null or not board().is_visible_in_tree():
			quiet += 0.2
			if id != "" and str(guide.get("_anchor_name")) != "":
				quiet = 0.0
				if key != last:
					last = key
					clock += await _kitchen(id, step)
					last = ""
			elif quiet > 2.0 and (state.call("station", "stove").queue as Array).any(func(entry: Dictionary) -> bool: return float(entry.ready_at) > float(state.call("now"))):
				_pass_time()  # já sabe que é esperar: o guia fica quieto
			elif quiet > 12.0:
				return _end("guia mudo na cozinha")
			continue
		var now: Dictionary = board().call("guide_state")
		if int(state.progress.stat("box_closed")) > 0 and closed_at < 0.0:
			closed_at = clock
		if closed_at > 0.0 and str(now.phase) == "fill" and clock - closed_at > 12.0:
			break
		if id == "":
			quiet += 0.2
			if str(now.phase) == "result" and quiet > 1.6:
				await shot("resultado")
				await tap(board().call("tutorial_rect", "@box_next").get_center())
				quiet = 0.0
			elif str(now.phase) == "fill" and closed_at > 0.0 and quiet > 4.0:
				break
			elif quiet > 6.0 and closed_at < 0.0:
				return _end("guia mudo com a caixa em %s" % now)
			continue
		quiet = 0.0
		if key == last:
			continue
		last = key
		var lesson: Dictionary = {}
		for one: Dictionary in db.week_tutorials:
			if one.id == id: lesson = one
		var stage: Dictionary = lesson.steps[step]
		heard.append("%5.1f  %s/%d  %s  %s" % [clock, id, step, stage.target, guide.call("_say")])
		var demo := str(stage.target).begins_with("@box_demo_")
		var read := 5.8 if film and demo else 2.6 if film else 1.1  # no filme a demonstração aparece inteira
		await wait(read)
		clock += read
		var said := str(board().get("_said"))
		if said != str(guide.call("_say")) and key == "%s/%d" % [guide.get("active"), guide.get("step")]:
			heard.append("       !! no balão: " + said)
		await shot("%s_%d" % [id, step])
		if "%s/%d" % [guide.get("active"), guide.get("step")] != key:
			continue
		var spot: Rect2 = board().call("tutorial_rect", str(stage.target))
		if stage.get("advance", "") == "tap":
			await wait(0.3 if film else 0.8)
			await tap(Vector2(180, 120))
		elif stage.get("gesture", "") == "box":
			await drag(spot.get_center(), (board().call("tutorial_rect", "@box_slots") as Rect2).get_center())
			last = ""
		else:
			await tap(spot.get_center())
	_end("" if int(state.progress.stat("box_closed")) > 0 else "a caixa não fechou")


## As lições de depois da primeira caixa: monta a caixa no ponto certo e confere a fala e onde ela aponta.
func _prepare() -> void:
	var rules: GDScript = load("res://scripts/state/box_rules.gd")
	state.progress.stats["box_closed"] = 3
	state.week.box["n"] = 3
	state.week.box["stars"] = int(rules.call("stars_at", 5)) if scene == "one" else 7
	var order: Dictionary = state.call("_box_order")
	if scene == "two":  # dois dentro: o botão de mandar só com eles
		for dish: Dictionary in (rules.call("plan", order, {}, {}, {}, int(order.day)) as Array).slice(0, 2):
			var made: String = load("res://scripts/state/dish_rules.gd").call("make_id", dish.t, dish.it, 1)
			db.call("ensure_dish", made)
			state.inventory.add(made, 1)
			state.week.box.get_or_add("inside", {})[dish.t] = made
	if scene not in ["stuck", "known"]: return
	for type: String in order.types:
		for found: Dictionary in rules.call("possible", type, order.limits, int(order.day)):
			var dish: Array = found.it
			var stuck: bool = str(rules.call("stuck", order, {type: dish}, int(order.day))) != ""
			if stuck != (scene == "stuck"): continue
			var item: String = load("res://scripts/state/dish_rules.gd").call("make_id", type, dish, 1)
			db.call("ensure_dish", item)
			state.inventory.add(item, 1)
			if scene == "known": state.week.box.get_or_add("seen", {})[rules.call("key", type, dish)] = 1
			state.week.box["inside"][type] = item
			return


func _late() -> void:
	var clock := 0.0
	while clock < 24.0 and not guide.visible:
		await wait(0.2)
		clock += 0.2
	await wait(1.2)
	var id := str(guide.get("active"))
	print("%s: %.1f s, %s/%d, balão: %s, caixa %s" % [scene, clock, id, guide.get("step"), board().get("_said"), board().call("guide_state")])
	if scene in ["help", "more"]:  # passa por todas as demonstrações, com fotos no meio de cada uma
		for k in 7 if scene == "help" else 3:
			for part in 6:
				await shot("%s_%s_%d" % [scene, str(guide.get("_anchor_name")).trim_prefix("@box_demo_"), part])
				await wait(0.75)
			await tap(Vector2(180, 250))
			await wait(0.5)
		await wait(1.0)
	await shot(scene)
	quit(0 if id != "" else 1)


## O Cozinhar junto abriu: aqui só interessa a caixa, então o robô usa o Pular dele.
func _cooking() -> bool:
	var game: Control = load("res://scripts/ui/cook_together.gd").call("current")
	if game == null: return false
	await wait(1.4 if film else 0.3)
	game.call("skip")
	await wait(0.4)
	return true


## Na cozinha: toca onde a lição aponta. "Está no fogo" = passa o tempo.
func _kitchen(id: String, step: int) -> float:
	var lesson: Dictionary = db.week_tutorials.filter(func(one: Dictionary) -> bool: return one.id == id)[0]
	var stage: Dictionary = lesson.steps[step]
	heard.append("cozinha %s/%d  %s  %s" % [id, step, stage.target, guide.call("_say")])
	await wait((2.6 if stage.get("advance", "") == "tap" else 1.3) if film else 1.0)
	await shot("cozinha_%d_%s" % [step, str(stage.target).trim_prefix("@")])
	if int(guide.get("step")) != step: return 1.3
	if stage.get("advance", "") == "tap" and stage.target != "@inv_fire":
		await tap(Vector2(180, 560))
		await wait(0.4)
		return 2.0
	if stage.target in ["@inv_order"]:
		return 1.3 + await _read_note()
	await tap((guide.call("_target", str(stage.target)) as Rect2).get_center())
	if stage.target == "@inv_fire":
		await wait(0.8)
		_pass_time()
	await wait(0.5)
	return 2.0


## "As dicas da caixa estão aqui!": lê no bilhete o prato da vez e o que pode usar, e toca nos cartões da caixa de ingredientes.
func _read_note() -> float:
	var panel: Control = load("res://scripts/ui/cook_panel.gd").call("current")
	var rules: GDScript = load("res://scripts/state/box_rules.gd")
	var type := str(panel.get("goal")).trim_prefix("box:")
	var order: Dictionary = state.call("_box_order")
	var inside := {}
	var made: Dictionary = state.call("box_made")
	for one: String in made: inside[one] = made[one].it
	var spent := 0.0
	for dish: Dictionary in rules.call("plan", order, inside, state.week.box.tips, state.week.box.get("seen", {}), int(order.day)):
		if dish.t != type: continue
		var had: Array = (panel.get("picks") as Array).duplicate()
		for ingredient: String in dish.it:
			if ingredient in had:  # a dica já foi para a panela
				had.erase(ingredient)
				continue
			var item := str(load("res://scripts/state/dish_rules.gd").call("main_item", ingredient))
			var pager: Control = panel.get("_pager")
			if int(pager.call("page_of", item)) != int(pager.get("page")):
				pager.call("turn", int(pager.call("page_of", item)))
				await wait(0.7)
			await tap((pager.call("card", item) as Control).get_global_rect().get_center())
			await wait(1.2 if film else 0.8)
			spent += 1.5
		heard.append("          %s: %s, na panela %s" % [type, dish.it, panel.get("picks")])
	await shot("panela_" + type)
	return spent


func _pass_time() -> void:
	for entry: Dictionary in state.call("station", "stove").queue: entry.ready_at = 0.0
	root.get_node("Events").state_changed.emit()


func _end(problem: String) -> void:
	print("\n".join(heard))
	print("FIM: caixas %d, estrelas %s %s" % [int(state.progress.stat("box_closed")), state.call("box_stars"), problem])
	if problem != "": push_error("BOX FILM: " + problem)
	quit(0 if problem == "" else 1)
