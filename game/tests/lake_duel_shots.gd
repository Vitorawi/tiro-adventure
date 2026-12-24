extends SceneTree
## Capturas da briga nova (argola na patinha). Não é teste e não grava o save. O robô joga por TOQUES de verdade
## (`push_input`), e um dedo translúcido é desenhado por cima, só aqui, onde o toque está.
## godot --path game --resolution 390x844 -s res://tests/lake_duel_shots.gd -- [--gif] [--fish=fish_pintado]
## Saída: build/screenshots/pesca_v2/duel/<LxA>/*.png; com --gif, quadros em .../duel/gif/<peixe>/ (15 por segundo) e log.txt.

const GAME := "res://scripts/ui/lake_game.gd"
const BOT := "res://tests/helpers/lake_bot.gd"
const FISH := {"fish_lambari": [2, "bamboo_rod", "bait_worm"], "fish_tambaqui": [4, "reel_rod", "bait_dough"],
		"fish_pintado": [6, "angler_rod", "bait_lure"]}
const BELOW := 96.0  ## o dedo encosta este tanto abaixo da patinha (u)

var state: Node
var main: Control
var game: Control
var bot: GDScript
var brain: RefCounted
var pad: Proxy
var thumb: Thumb
var out := ""
var _only := ""
var _net_wait := 0
var mode := "play"  ## play | hold (não solta nem mexe) | still (não mexe) | off


## O que o robô enxerga como "corrida": as entradas dele viram toques na tela.
class Proxy extends RefCounted:
	var tree: SceneTree
	var game: Control
	var run: RefCounted
	var duel: RefCounted
	var holding := false
	var time := 0.0
	var at := Vector2.ZERO  ## dedo, em u

	func sync() -> void:
		run = game.get("run")
		duel = run.get("duel")
		holding = bool(run.get("holding"))
		time = float(run.get("time"))

	func _k() -> float:
		return float(tree.root.get_visible_rect().size.x) / 360.0

	func press(_x: float = 0.0) -> void:
		var view: Object = game.get("duel_view")
		var mid: Vector2 = view.call("center")
		at = mid + (duel.get("paw") as Vector2) + Vector2(14.0, BELOW)
		_touch(true)

	func release() -> void:
		_touch(false)

	func move(dx: float, dy: float) -> void:
		var step := Vector2(dx, dy) / 1.2
		at += step
		var event := InputEventScreenDrag.new()
		event.index = 0
		event.position = at * _k()
		event.relative = step * _k()
		tree.root.push_input(event, true)
		sync()

	func _touch(down: bool) -> void:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.pressed = down
		event.position = at * _k()
		tree.root.push_input(event, true)
		sync()


## O dedão: translúcido, ~66 u de largura, entrando por baixo; some quando solta.
class Thumb extends Node2D:
	var pad: Proxy
	var alpha := 0.0
	var lift := 0.0

	func _draw() -> void:
		if pad == null or pad.game == null or not is_instance_valid(pad.game) or alpha <= 0.01:
			return
		var k := float(pad.tree.root.get_visible_rect().size.x) / 360.0
		var tip := pad.at + Vector2(0.0, lift)
		var dir := Vector2(0.34, 1.0).normalized()
		var start := tip + dir * 10.0
		var end := tip + dir * 420.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
		_capsule(start, end, 36.0, Color(0.29, 0.14, 0.07, 0.62 * alpha))
		_capsule(start, end, 33.0, Color(0.93, 0.72, 0.58, 0.70 * alpha))
		draw_set_transform(tip * k, dir.angle() - PI * 0.5, Vector2(k, k))
		draw_circle(Vector2(0, 6), 18.0, Color(0.98, 0.86, 0.78, 0.75 * alpha), true, -1.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _capsule(from: Vector2, to: Vector2, radius: float, color: Color) -> void:
		var points := PackedVector2Array()
		var angle := (to - from).angle()
		for i in 13:
			points.append(from + Vector2.from_angle(angle + PI * 0.5 + PI * i / 12.0) * radius)
		for i in 13:
			points.append(to + Vector2.from_angle(angle - PI * 0.5 + PI * i / 12.0) * radius)
		draw_colored_polygon(points, color)


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _close() -> void:
	if is_instance_valid(game):
		game.call("leave")
	await _frames(3)


func _run_of() -> RefCounted:
	return game.get("run")


func _duel() -> RefCounted:
	return _run_of().get("duel")


## Abre a lagoa e pesca até fisgar `id`. O dedo que fisgou continua fora (como na tela).
func _hook(id: String) -> bool:
	var cfg: Array = FISH[id]
	for attempt in 60:
		await _close()
		state.call("cancel_lake")
		state.get("fishing").set("streak", 0)
		state.call("dev_lake_ready", int(cfg[0]), str(cfg[1]), str(cfg[2]), "", "")
		game = (load(GAME) as GDScript).call("open", main, {"manual": true})
		await _frames(2)
		var target := -1
		for row: Dictionary in _run_of().get("plan").fish:
			if str(row.id) == id:
				target = int(row.i)
		if target < 0:
			continue
		brain = bot.get("Brain").new("medium", bot.get("SKILLS"), attempt + 3)
		brain.set("target", target)
		brain.set("duel_skill", "medium")
		game.set("robot", func(run: Object) -> void: brain.call("think", run))
		for i in 60 * 60:
			if _duel() != null or str(game.get("phase")) != "play":
				break
			game.call("advance", 1.0 / 60.0)
			if i % 120 == 0:
				await process_frame
		if _duel() == null or str(_run_of().get("fish")[int(_run_of().get("hooked"))].get("id")) != id:
			continue
		if bool(_run_of().get("holding")):
			_run_of().call("release")
		pad = Proxy.new()
		pad.tree = self
		pad.game = game
		pad.sync()
		_net_wait = 0
		thumb.pad = pad
		thumb.alpha = 0.0
		mode = "off"
		brain.set("_memory", [])
		game.set("robot", _drive)
		return true
	print("FALTOU fisgar ", id)
	return false


## Na rede: um instante para ver e o toque quando o peixe passa por ela.
func _tap_net() -> void:
	_net_wait += 1
	if _net_wait < 36 or not bool(_run_of().call("in_net")):
		return
	pad.at = Vector2(190.0, 690.0)
	pad._touch(true)
	pad._touch(false)


func _drive(_run_now: Object) -> void:
	if mode != "off" and str(_run_of().get("state")) == "net":
		_tap_net()
		return
	if mode == "off" or _duel() == null or str(_run_of().get("state")) != "fight":
		return
	pad.sync()
	if mode == "still" or (mode == "hold" and pad.duel.get("holding")):
		return
	brain.call("_duel", pad)


## Anda um passo de 1/60 com o dedo desenhado.
func _step(count: int = 1) -> void:
	for i in count:
		game.call("advance", 1.0 / 60.0)
		var down := pad != null and is_instance_valid(game) and str(game.get("phase")) == "play" and bool(_run_of().get("holding"))
		thumb.alpha = move_toward(thumb.alpha, 1.0 if down else 0.0, 1.0 / 60.0 / 0.16)
		thumb.lift = 0.0 if down else move_toward(thumb.lift, 34.0, 3.0)
	thumb.queue_redraw()


func _until(cond: Callable, seconds: float = 60.0) -> bool:
	for i in int(seconds * 60.0):
		if _duel() == null or str(_run_of().get("state")) != "fight":
			return false
		if cond.call(_duel()):
			return true
		_step()
		if i % 60 == 0:
			await process_frame
	return false


func _image() -> Image:
	thumb.queue_redraw()
	await _frames(1)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _shot(file: String) -> void:
	(await _image()).save_png(out.path_join(file + ".png"))
	print("shot ", file)


func _still(file: String, cond: Callable, after: int = 0, seconds: float = 60.0) -> void:
	if not await _until(cond, seconds):
		print("FALTOU ", file)
		return
	_step(after)
	await _shot(file)


func _stills() -> void:
	# Lambari: espera, argola verde, fora, aviso, vermelho, soltou, cansado.
	if _only in ["", "fish_lambari"] and await _hook("fish_lambari"):
		_step(50)
		await _shot("lambari_1_espera")
		mode = "play"
		await _still("lambari_2_verde", func(d: Object) -> bool: return d.get("on") and d.get("phase") == "play", 40)
		await _still("lambari_3_agacha", func(d: Object) -> bool: return float(d.get("crouch")) > 0.75)
		await _still("lambari_3b_pulo", func(d: Object) -> bool: return (d.get("paw") as Vector2).y < -28.0)
		mode = "still"
		await _still("lambari_4_fora", func(d: Object) -> bool: return float(d.get("off_time")) > 0.75 and d.get("phase") == "play")
		mode = "play"
		await _until(func(d: Object) -> bool: return d.get("phase") == "warn")
		mode = "still"
		await _still("lambari_5_aviso", func(d: Object) -> bool: return d.get("phase") == "warn", 3)
		await _still("lambari_6_vermelho", func(d: Object) -> bool: return d.get("phase") == "red", 14)
		pad.release()
		await _still("lambari_7_soltou", func(d: Object) -> bool: return d.get("phase") == "red", 14)
		mode = "play"
		await _still("lambari_8_agora", func(d: Object) -> bool: return d.get("phase") == "rest" and not d.get("holding"), 2)
	if _only in ["", "fish_tambaqui"] and await _hook("fish_tambaqui"):
		mode = "play"
		await _still("tambaqui_1_puxando", func(d: Object) -> bool:
				return d.get("holding") and absf((d.get("paw") as Vector2).x) > 34.0 and d.get("phase") == "play")
		await _still("tambaqui_2_enchendo", func(d: Object) -> bool: return float(d.get("goal_fill")) > 0.72)
		await _still("tambaqui_3_gol", func(d: Object) -> bool: return int(d.get("_goals")) >= 1 and float(d.get("goal_fill")) == 0.0, 5)
		await _still("tambaqui_4_vermelho", func(d: Object) -> bool: return d.get("phase") == "red", 12)
	if _only in ["", "fish_pintado"] and await _hook("fish_pintado"):
		mode = "play"
		await _still("pintado_1_roda", func(d: Object) -> bool: return float(d.get("_radius")) > 45.0, 30)
		await _still("pintado_2_topo", func(d: Object) -> bool: return (d.get("paw") as Vector2).y < -43.0)
		await _still("pintado_3_baixo", func(d: Object) -> bool: return (d.get("paw") as Vector2).y > 43.0)
		await _still("pintado_4_cansado", func(d: Object) -> bool: return d.get("phase") == "tired", 40)


## A briga inteira: um pouco da espera, o robô médio até a rede, e o final.
func _gif(id: String) -> void:
	var dir := out.path_join("../gif/" + id.trim_prefix("fish_")).simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	if not await _hook(id):
		return
	var n := 0
	var tail := 0
	var log := PackedStringArray()
	while n < 900 and str(game.get("phase")) in ["play", "landed", "card"]:
		if n == 19:
			mode = "play"
		_step(4)
		(await _image()).save_png(dir.path_join("f%04d.png" % n))
		var fight_on := str(_run_of().get("state")) == "fight" and _duel() != null
		log.append(str(_duel().get("phase")) if fight_on else str(_run_of().get("state")))
		n += 1
		if str(game.get("phase")) == "card":
			tail += 1
			if tail > 18:
				break
	FileAccess.open(dir.path_join("log.txt"), FileAccess.WRITE).store_string("\n".join(log))
	print("gif ", id, " quadros ", n, " estado ", _run_of().get("state"))


func _run() -> void:
	var gif := false
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--gif":
			gif = true
		elif arg.begins_with("--fish="):
			only = arg.substr(7)
			_only = only
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	bot = load(BOT)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 14)
	state.call("dev_know_all_fish")
	var tips: Array[String] = ["lake_tip:personality"]
	for key: String in (load("res://scripts/ui/lake_tutorial.gd") as GDScript).get_script_constant_map().TIPS:
		tips.append("lake_tip:" + key)
	state.call("mark_seen", tips)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await _frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	await create_timer(0.6).timeout
	var layer := CanvasLayer.new()
	layer.layer = 90
	root.add_child(layer)
	thumb = Thumb.new()
	layer.add_child(thumb)
	var size := Vector2(DisplayServer.window_get_size())
	out = ProjectSettings.globalize_path("res://").path_join("../build/screenshots/pesca_v2/duel/%dx%d" % [int(size.x), int(size.y)]).simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	if gif:
		for id: String in FISH:
			if only == "" or only == id:
				await _gif(id)
	else:
		await _stills()
	await _close()
	quit(0)
