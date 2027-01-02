extends SceneTree
## O mapa das estrelas da pesca na tela, com toque de verdade: abre no lugar da lagoa, rola, mostra os desafios, pesca o
## peixe tocado, conta as estrelas, abre o canto com o baú, traz o raro e sai limpo.
## Fotos: xvfb-run godot --path game --resolution 360x780 -s res://tests/lake_map_test.gd -- --shots=/tmp/mapa

const LakePlay := preload("res://tests/helpers/lake_play.gd")
const STEP := 1.0 / 60.0

var failures := 0
var state: Node
var main: Control
var farm: Control
var game: Control
var map: Control
var stars: GDScript
var shots := ""


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Mapa da pesca: " + message)


func _frames(count: int = 2) -> void:
	for i in count:
		await process_frame


func _advance(seconds: float = STEP) -> void:
	game.call("advance", seconds)


func _shot(name: String) -> void:
	if shots == "":
		return
	await _frames(3)
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func _touch(kind: String, at_u: Vector2) -> void:
	var point: Vector2 = game.call("to_screen", at_u)
	if kind == "move":
		var drag := InputEventScreenDrag.new()
		drag.position = point
		root.push_input(drag, true)
		return
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = kind == "down"
	root.push_input(touch, true)


func _tap(target: String) -> void:
	await _frames(3)
	map.queue_redraw()
	await _frames(2)
	var spots: Dictionary = map.get("spots")
	check(spots.has(target), "não há onde tocar em " + target)
	if not spots.has(target):
		return
	var at := (spots[target] as Rect2).get_center()
	_touch("down", at)
	_touch("up", at)


func _phase() -> String:
	return str(game.get("phase"))


func _click(node_name: String) -> void:
	var button := game.find_child(node_name, true, false) as Button
	check(button != null, "sem o botão " + node_name)
	if button != null:
		button.pressed.emit()


## Termina a pescaria da vez: pega o peixe `id` do plano.
func _finish(id: String, perfect: bool, caught: bool = true, class_id: String = "") -> void:
	var run: Object = game.get("run")
	var plan: Dictionary = run.get("plan")
	var target := -1
	for i: int in plan.front.raso + plan.front.meio + plan.front.fundo:
		if str(plan.fish[i].id) == id and (target < 0 or bool(plan.fish[i].get("shiny", false))):
			target = i
	check(target >= 0, "o peixe tocado está na água: " + id)
	if class_id == "large":
		plan.fish[target].cm = 999.0
	check(state.call("lake_hook", target) == "", "fisgou")
	run.set("perfect_hook", perfect)
	run.call("settle", target, caught, 0 if perfect else 1)
	game.set("phase", "over")
	game.set("outcome", state.call("lake_finish", run.call("report"), run))
	game.call("fight_over")
	for other: String in LakeFishing.catalog().fish:
		state.get("inventory").call("remove", other, state.get("inventory").call("count", other))


func _settle(seconds: float = 8.0) -> void:
	for i in int(seconds / STEP):
		_advance()
		if not bool(map.call("busy")) and (map.get("_glide") as Dictionary).is_empty():
			return


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	if shots == "":
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	stars = load("res://scripts/state/lake_stars.gd")
	stars.call("data")["active"] = true
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await _frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	farm = main.find_child("World_farm", true, false)
	state.call("reset")
	state.get("growth").set("taste_seed", 11)
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	state.call("finish_fishing_tutorial")
	for one: String in ["bar", "stars", "map", "grow", "fish", "rare", "rod"]:  # as aulas são do lake_lessons_test
		state.call("learn_lake", "t_" + one)
	state.call("dev_week_goto", 3)
	state.call("dev_week_hour", 14)
	state.call("dev_content_day", 6)
	state.call("dev_give_rod", "bamboo_rod")
	state.get("inventory").call("from_dict", {"bait_worm": 40})
	farm.call("open_fishing")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", true)
	await create_timer(1.2).timeout
	game = (load("res://scripts/ui/lake_game.gd") as GDScript).get("current")
	check(game != null, "a lagoa abriu")
	if game == null:
		quit(1)
		return
	game.set("manual", true)
	game.set_process(false)
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", false)
	map = game.get("map")
	await _frames()

	# 1. Abre no mapa; canto fechado explica; rolar não toca em nada.
	check(_phase() == "map" and map.visible and not (game.get("scene") as Control).visible, "1: abre no mapa")
	_advance(0.5)
	await _shot("1_mapa")
	map.set("scroll", 160.0)
	_advance(0.1)
	await _tap("gate:juncos")
	_advance(0.8)
	check(str(map.get("_hint")) == "Faltam 4 estrelas", "1: o canto diz o que falta")
	await _shot("2_porta")
	var before := float(map.get("scroll"))
	_touch("down", Vector2(180, 380))
	for i in 12:
		_touch("move", Vector2(180, 380 + i * 14.0))
		_advance()
	_touch("up", Vector2(180, 534))
	check(float(map.get("scroll")) < before - 60.0 and str(map.get("card")) == "", "1: rola com o dedo")
	map.set("scroll", 0.0)
	map.set("_vel", 0.0)
	_advance(0.1)

	# 2. Cartão, Pescar e as estrelas de volta ao mapa.
	await _tap("fish:fish_lambari")
	_advance(0.6)
	check(str(map.get("card")) == "fish_lambari", "2: abre o cartão")
	await _shot("3_cartao")
	await _tap("go")
	_advance(0.1)
	check(_phase() == "play" and str(game.get("target")) == "fish_lambari" and not map.visible, "2: Pescar começa a pescaria")
	_click("LakeExit")
	check(_phase() == "map", "2: o X da lagoa volta ao mapa")
	_settle()
	await _tap("fish:fish_lambari")
	_advance(0.6)
	await _tap("go")
	_finish("fish_lambari", true)
	check(_phase() == "card" and game.find_child("ResultGoals", true, false) != null, "2: cartão com os desafios")
	_advance(1.45)
	await _shot("4_pegou")
	_advance(1.5)
	await _shot("5_pegou_fim")
	_click("ResultMap")
	_advance(0.9)
	await _shot("6_conta")
	_settle()
	check(_phase() == "map" and int(map.get("_total")) == int(state.call("lake_star_total")), "2: a conta bate")

	# 3. Quatro estrelas: o baú abre sozinho e os Juncos aparecem.
	await _tap("fish:fish_tilapia")
	_advance(0.5)
	await _tap("go")
	_finish("fish_tilapia", true, true, "large")
	_advance(4.0)
	_click("ResultMap")
	_advance(4.3)
	await _shot("7_bau")
	_settle(12.0)
	check(state.call("lake_place_open", "juncos") and (map.get("_gates") as Array).size() == 5, "3: Juncos abertos")
	await _shot("8_juncos")

	# 4. Escapou: volta sem mudar nada; o raro aparece e só dá uma chance.
	var total := int(map.get("_total"))
	await _tap("fish:fish_mandi")
	_advance(0.5)
	await _tap("go")
	_finish("fish_mandi", false, false)
	_advance(1.0)
	await _shot("9_escapou")
	_click("LakeExit")
	_settle()
	check(_phase() == "map" and int(map.get("_total")) == total, "4: escapar não tira estrela")
	state.get("fishing").shiny = {"visit": "", "luck": 5, "caught": {}}
	map.set("scroll", 0.0)
	map.set("_vel", 0.0)
	_advance(0.1)
	await _tap("fish:fish_lambari")
	_advance(0.5)
	await _tap("go")
	_finish("fish_lambari", false)
	_advance(3.0)
	_click("ResultMap")
	_settle()
	_advance(0.6)
	var visit := str(state.call("lake_visit"))
	check(visit != "", "4: o raro apareceu")
	await _shot("10_raro")
	await _tap("visit")
	_advance(0.6)
	await _shot("11_raro_cartao")
	await _tap("go")
	_advance(0.6)
	await _shot("12_raro_na_agua")
	_finish(visit, true)
	_advance(3.0)
	await _shot("13_raro_pego")
	_click("ResultMap")
	_settle()
	check(state.call("lake_visit") == "" and int(state.get("fishing").shiny.caught.get(visit, 0)) == 1, "4: raro pego uma vez")
	await _shot("14_perola")

	# 5. As varas: a trancada diz quantas estrelas; 12 estrelas trazem o molinete, a linha desce mais, e o Pescar traz quem
	# está perto da isca, com a vara e a isca daquela água.
	await _tap("rod:reel_rod")
	_advance(0.9)
	check(str(map.get("_hint")).begins_with("Falta") and int(map.get("rod")) == 0, "5: vara trancada explica")
	await _shot("15_vara_trancada")
	for id: String in ["fish_lambari", "fish_barrigudinho", "fish_tilapia"]:
		state.get("fishing").stars[id] = [1, 1, 1]
	state.get("fishing").stars["fish_cara"] = [1, 1, 1]
	map.call("enter", {})
	_advance(4.1)
	_settle(14.0)
	check(state.call("has_rod", "reel_rod") and int(state.get("inventory").call("count", "bait_dough")) == 5, "5: o baú deu a vara e as massas")
	check(state.call("lake_place_open", "meio") and not state.call("lake_place_open", "pedras"), "5: só a primeira parte do Meio")
	_advance(1.0)
	check(int(map.get("rod")) == 1 and float(map.get("hook")) > 1250.0 and float(map.get("hook")) < 1560.0, "5: a linha chega ao Meio " + str(map.get("hook")))
	await _shot("16_meio")
	await _tap("rod:bamboo_rod")
	_advance(1.6)
	check(int(map.get("rod")) == 0 and float(map.get("hook")) < 1160.0, "5: volta para o Raso")
	await _shot("17_raso")
	await _tap("rod:reel_rod")
	_advance(1.6)
	var names: Array = (map.get("near") as Array).map(func(one: Dictionary) -> String: return str(one.id))
	check(not names.is_empty() and names.all(func(id: String) -> bool: return id in ["fish_carp", "fish_pacu", "fish_curimbata"]), "5: perto da isca " + str(names))
	await _tap("cast")
	check(_phase() == "play" and str(game.get("target")) in names, "5: vem quem estava perto")
	var plan: Dictionary = game.get("run").get("plan")
	check(str(plan.rod) == "reel_rod" and str(plan.bait) == "bait_dough", "5: vara e isca do Meio")
	_advance(0.6)
	await _shot("18_meio_na_agua")
	_finish(str(game.get("target")), true)
	_advance(3.0)
	_click("ResultMap")
	_settle(14.0)
	_advance(0.5)
	check(int(map.get("rod")) == 1, "5: volta com a mesma vara")
	await _shot("19_meio_volta")
	state.get("inventory").call("remove", "bait_dough", state.get("inventory").call("count", "bait_dough"))
	await _tap("cast")
	check(str(map.get("_hint")) != "" and _phase() == "map", "5: sem isca explica")
	state.call("dev_give_rod", "angler_rod")
	state.get("fishing").places.assign(["juncos", "toca", "meio", "pedras", "fundo", "abismo"])
	map.call("enter", {})
	_settle()
	await _tap("rod:angler_rod")
	_advance(1.6)
	check(int(map.get("rod")) == 2 and float(map.get("hook")) > 2040.0, "5: a do pescador chega ao Fundo")
	await _shot("20_fundo")
	(map.find_child("LakeExit", true, false) as Button).pressed.emit()
	await create_timer(0.5).timeout
	check((load("res://scripts/ui/lake_game.gd") as GDScript).get("current") == null and (main.get("_hud") as Control).visible, "5: saiu limpo")

	print("LAKE MAP TEST %s (%d falhas)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)
