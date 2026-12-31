extends SceneTree
## Filme do mapa das estrelas da pesca, jogado pelo robô (não é teste). Um quadro por passo:
## xvfb-run -a godot --path game --resolution 540x1170 --fixed-fps 30 -s res://tests/lake_map_film.gd -- /tmp/quadros
const LakeBot := preload("res://tests/helpers/lake_bot.gd")
var state: Node
var game: Control
var map: Control
var out := ""
var n := 0
var thaw: Object


class Touch:
	extends LakeBot.Finger
	var film: Object

	func touch(kind: String) -> void:
		film.call("finger", kind, at)


func _initialize() -> void:
	_run.call_deferred()


func _grab() -> void:
	if game == null or not is_instance_valid(game) or map == null:
		return
	root.get_texture().get_image().save_jpg(out.path_join("%05d.jpg" % n), 0.93)
	n += 1


func _wait(seconds: float) -> void:
	for i in maxi(1, roundi(seconds * 30.0)):
		await process_frame


func finger(kind: String, at_u: Vector2) -> void:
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
	for i in 300:
		if not bool(map.call("busy")) and (map.get("spots") as Dictionary).has(target):
			break
		await process_frame
	var at := ((map.get("spots") as Dictionary)[target] as Rect2).get_center()
	finger("down", at)
	await _wait(0.12)
	finger("up", at)


## Arrasta a lagoa `by` u em `seconds`.
func _drag(by: float, seconds: float) -> void:
	var at := Vector2(180.0, 470.0 if by < 0.0 else 300.0)
	finger("down", at)
	var steps := roundi(seconds * 30.0)
	for i in steps:
		finger("move", at + Vector2(0.0, by * smoothstep(0.0, 1.0, float(i + 1) / steps)))
		await process_frame
	finger("up", at + Vector2(0.0, by))


func _click(node_name: String) -> void:
	var button := game.find_child(node_name, true, false) as Button
	if button != null:
		button.pressed.emit()


func _until(phase: String, seconds: float) -> void:
	for i in int(seconds * 30.0):
		if str(game.get("phase")) == phase:
			return
		await process_frame
		if thaw != null:
			thaw.thaw(game.get("scene"))


func _settle_now(id: String) -> void:
	var run: Object = game.get("run")
	var target := -1
	for i: int in run.plan.front.raso + run.plan.front.meio + run.plan.front.fundo:
		if str(run.plan.fish[i].id) == id and (target < 0 or bool(run.plan.fish[i].get("shiny", false))):
			target = i
	run.plan.fish[target].cm = LakeStars.goals(id)[2][1] + 1.5
	state.call("lake_hook", target)
	run.perfect_hook = true
	run.settle(target, true, 0)
	game.get("scene").mode = "lake"
	game.set("phase", "over")
	game.set("outcome", state.call("lake_finish", run.report(), run))
	game.call("fight_over")


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	process_frame.connect(_grab)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	var main: Control = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(0.2)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	state.call("reset")
	state.get("growth").set("taste_seed", 11)
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	state.call("finish_fishing_tutorial")
	state.call("dev_week_goto", 3)
	state.call("dev_week_hour", 14)
	state.call("dev_content_day", 6)
	state.call("dev_give_rod", "bamboo_rod")
	state.get("inventory").call("from_dict", {"bait_worm": 40})
	var maker: GDScript = load("res://scripts/ui/lake_game.gd")
	maker.call("open", main)
	await _wait(1.6)
	game = maker.get("current")
	map = game.get("map")
	await _wait(1.6)
	# 1. A vara trancada diz quantas estrelas faltam; a linha desce com o dedo e quem está perto acende.
	await _tap("rod:reel_rod")
	await _wait(2.2)
	await _tap("rod:bamboo_rod")
	await _wait(1.3)
	await _drag(-130.0, 1.2)
	await _wait(0.8)
	await _drag(150.0, 1.0)
	await _wait(0.7)
	# 2. Pescar ali, de verdade, com o robô.
	await _tap("cast")
	await _wait(0.4)
	var hand := Touch.new()
	hand.scene = game.get("scene")
	hand.film = self
	var player: Object = LakeBot.new("bom")
	player.hand = hand
	game.set("robot", func(run: Object) -> void:
		player.think(run))
	thaw = player
	await _until("card", 70.0)
	game.set("robot", Callable())
	await _wait(3.4)
	_click("ResultMap")
	thaw = null
	await _wait(4.0)
	# 3. Com 12 estrelas vem a vara de molinete: a linha chega ao Meio.
	state.get("fishing").places.assign(["juncos", "toca"])
	for id: String in ["fish_lambari", "fish_barrigudinho", "fish_tilapia"]:
		state.get("fishing").stars[id] = [1, 1, 1]
	state.get("fishing").stars["fish_cara"] = [0, 1, 1]
	map.call("enter", {})
	await _wait(0.2)
	await _tap("fish:fish_cara")
	await _wait(1.7)
	await _tap("go")
	await _wait(0.6)
	_settle_now("fish_cara")
	await _wait(3.4)
	_click("ResultMap")
	await _wait(9.5)
	await _drag(-110.0, 1.0)
	await _wait(0.6)
	await _tap("cast")
	await _wait(2.4)
	_settle_now(str(game.get("target")))
	await _wait(3.6)
	_click("ResultMap")
	await _wait(3.4)
	# 4. Trocar de vara é trocar de água.
	await _tap("rod:bamboo_rod")
	await _wait(1.8)
	await _tap("rod:reel_rod")
	await _wait(2.4)
	quit()
