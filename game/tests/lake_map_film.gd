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
	for i: int in run.plan.front.raso:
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
	await _wait(2.0)
	await _tap("fish:fish_lambari")
	await _wait(2.2)
	await _tap("go")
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
	await _wait(4.0)
	_click("ResultMap")
	thaw = null
	await _wait(3.6)
	var second := "fish_tilapia" if int(state.call("fish_known", "fish_tilapia")) < 2 else "fish_lambari"
	await _tap("fish:" + second)
	await _wait(1.8)
	await _tap("go")
	await _wait(0.9)
	_settle_now(second)
	await _wait(3.6)
	_click("ResultMap")
	await _wait(11.0)
	state.get("fishing").shiny = {"visit": "", "luck": 5, "caught": {}}
	await _tap("fish:fish_cara")
	await _wait(1.6)
	await _tap("go")
	await _wait(0.6)
	_settle_now("fish_cara")
	await _wait(3.2)
	_click("ResultMap")
	await _wait(6.0)
	await _tap("visit")
	await _wait(3.0)
	quit()
