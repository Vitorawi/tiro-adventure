extends SceneTree
## Capturas do jogo de truques "Passe o dedo e ele faz" (NÃO é teste). Sem --headless, com --resolution 360x780:
## `-s res://tests/trick_game_shots.gd -- [--out=truques_v3] [--only=aula,show,refeicao] [--gif] [--gif-level=5]`
## Saída: build/screenshots/<out>/<largura>x<altura>/*.png (e `gif/` com quadros a 20 por segundo do show jogado pelo robô).

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var state: Node
var main: Node
var lesson_api: GDScript
var out := ""
var only: PackedStringArray
var costs: Array[float] = []


func _initialize() -> void:
	create_timer(240).timeout.connect(func() -> void:
		push_error("SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func frames(count: int = 2) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var name_out := "truques_v3"
	var gif := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			name_out = arg.substr(6)
		if arg.begins_with("--only="):
			only = arg.substr(7).split(",")
		if arg == "--gif":
			gif = true
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	seed(5)
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = (OS.get_environment("SHOT_PHASE") if OS.has_environment("SHOT_PHASE") else "puppy")
	state.call("dev_content_day", 15)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	lesson_api = load("res://scripts/ui/trick_lesson.gd")
	await frames(2)
	out = ProjectSettings.globalize_path("res://").path_join("../build/screenshots/%s/%dx%d" % [name_out, root.size.x, root.size.y])
	DirAccess.make_dir_recursive_absolute(out)
	if only.has("perf"):
		await _perf()
		quit(0)
		return
	if _want("aula"):
		await _lesson_shots()
	if _want("show"):
		await _show_shots()
	if _want("refeicao"):
		await _meal_shots()
	if only.has("variedade"):
		await _variety_shots()
	if only.has("filme"):
		await _film()
	if only.has("filme_show"):
		await _film(true)
	if gif:
		await _gif()
	if not costs.is_empty():
		costs.sort()
		print("custo por passo (ms): mediana %.2f  p95 %.2f  max %.2f" % [costs[costs.size() / 2], costs[int(costs.size() * 0.95)], costs[-1]])
	print("SHOTS: ", out)
	quit(0)


func _want(key: String) -> bool:
	return only.is_empty() or only.has(key)


func _game() -> Control:
	return lesson_api.call("current") as Control


func shot(name: String) -> void:
	await frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func _manual(game: Control) -> void:
	game.set("manual", true)
	game.call("finish_load")


func adv(seconds: float) -> void:
	var game := _game()
	for i in roundi(seconds / STEP):
		var from := Time.get_ticks_usec()
		game.call("advance", STEP)
		costs.append((Time.get_ticks_usec() - from) / 1000.0)


func _run_of() -> Object:
	return _game().get("run")


func _u(at: Vector2) -> Vector2:
	return at


func _first_disc() -> Dictionary:
	for disc: Dictionary in _run_of().get("discs"):
		if str(disc.state) in ["in", "live"]:
			return disc
	return {}


func wait_disc() -> Dictionary:
	for i in 300:
		var disc := _first_disc()
		if not disc.is_empty() and str(disc.state) == "live":
			return disc
		adv(STEP)
	return _first_disc()


## Passa o dedo do motor pela trilha do disco até a fração `to` (sem soltar).
func draw(disc: Dictionary, to: float, speed_points: int = 3) -> void:
	var run := _run_of()
	var trail: PackedVector2Array = disc.path
	var center := Vector2(disc.x, disc.y)
	var size := float(disc.size)
	run.call("finger_down", center + trail[0] * size)
	adv(STEP)
	var last := int(to * (trail.size() - 1))
	var i := 0
	while i < last and str(disc.state) in ["in", "live"]:
		i = mini(i + speed_points, last)
		run.call("finger_move", center + trail[i] * size)
		adv(STEP)


func lift() -> void:
	var run := _run_of()
	run.call("finger_up", Vector2.ZERO)
	adv(STEP)


## Refaz o disco atual como se quer (só para as fotos).
func force(specs: Array) -> Array:
	var run := _run_of()
	var stage: Node = _game().get("_stage")
	var discs: Array = run.get("discs")
	discs.clear()
	run.set("wish", {})
	for id: int in (stage.get("views") as Dictionary).keys():
		(stage.get("views")[id] as Node).queue_free()
	(stage.get("views") as Dictionary).clear()
	var motor: GDScript = load("res://scripts/state/trick_play.gd")
	var made: Array = []
	for spec: Array in specs:
		var disc: Dictionary = run.call("_make", spec[0], spec[1], spec[2], spec[3])
		disc.duration = 30.0
		if str(spec[0]) == "double":
			var joined: Dictionary = motor.call("compose", str(disc.gesture), str(motor.call("trick_def", spec[4]).gesture))
			disc.tricks = [spec[1], spec[4]]
			disc.path = joined.path
			disc.mid = joined.mid
			disc.size = motor.call("fit_size", float(disc.r) * float(motor.call("data").disc.draw_double), joined.path)
		if str(spec[0]) == "gold":
			disc.gold = true
		discs.append(disc)
		made.append(disc)
		stage.call("on_event", {"type": "spawn", "disc": disc.id, "kind": str(disc.get("kind", "trick"))})
	return made


func _close() -> void:
	var game := _game()
	if game != null:
		game.call("_close")
	await frames(3)


func _open_lesson(id: String) -> void:
	state.call("dev_lesson_ready", id)
	lesson_api.call("open", main, id)
	await frames(2)
	_manual(_game())


func _lesson_plan(id: String, extra: Dictionary) -> void:
	var motor: GDScript = load("res://scripts/state/trick_play.gd")
	var game := _game()
	game.set("_plan", motor.call("plan", "lesson", 1, 11, {"trick": id}.merged(extra)))
	game.call("_start_run")


func _lesson_shots() -> void:
	await _open_lesson("paw")
	_lesson_plan("paw", {"fresh": true, "first_ever": true})
	adv(0.9)
	await shot("a01_primeiro_mao")
	adv(0.5)
	await shot("a02_mao_andando")
	var disc := wait_disc()
	draw(disc, 0.55)
	await shot("a03_pintando")
	draw(disc, 1.0)
	adv(0.3)
	await shot("a04_desajeitado")
	lift()
	adv(1.3)
	# Um acerto de cada truque: no meio e no fim da animação.
	var n := 0
	for trick: String in ["sit", "lie_down", "paw", "roll", "spin", "talk", "jump"]:
		n += 1
		_lesson_plan(trick, {"tricks": ["sit", "paw", "lie_down"]})
		disc = wait_disc()
		draw(disc, 1.0, 6)
		lift()
		adv(0.12 if trick != "sit" else 0.22)
		await shot("t%d_%s_a_estouro" % [n, trick])
		adv(0.22)
		await shot("t%d_%s_b_meio" % [n, trick])
		adv(0.45)
		await shot("t%d_%s_c_fim" % [n, trick])
	# O treino inteiro, jogado pelo robô, do primeiro ao último desenho.
	_lesson_plan("sit", {"fresh": true, "first_ever": true})
	_bot("medio")
	for i in 14:
		adv(2.6)
		await shot("b%02d" % i)
	await _close()
	# Um treino de verdade inteiro, jogado pelo robô, até o cartão.
	await _open_lesson("sit")
	_bot("bom")
	for i in 120:
		adv(0.5)
		if str(_game().get("state")) == "done":
			break
	await frames(30)
	await shot("c_cartao")
	await _close()


func _open_show(level: int) -> void:
	state.call("dev_show_ready", level)
	state.get("week").play["show_hat"] = "tophat" if level < 10 else "crown"
	state.get("week").play["show_level"] = level
	state.call("dev_show_all_hats")
	state.get("week").play["show_level"] = level
	state.get("week").play["show_hat"] = "tophat"
	lesson_api.call("open_show", main, 0)
	await frames(2)
	_manual(_game())


func _show_shots() -> void:
	await _open_show(1)
	adv(0.5)
	await shot("s01_nivel1_faixa")
	adv(1.2)
	var disc := wait_disc()
	await shot("s02_nivel1")
	draw(disc, 1.0, 6)
	lift()
	adv(0.3)
	await shot("s03_nivel1_acerto")
	await _close()
	await _open_show(5)
	adv(1.6)
	wait_disc()
	var made := force([["trick", "lie_down", -86.0, 84.0], ["trick", "roll", 86.0, 84.0]])
	made[0].requested = true
	_run_of().set("wish", {"who": "bloblo", "trick": "lie_down", "disc": made[0].id})
	_run_of().set("score", 1150)
	_run_of().set("chain", 4)
	for i in 3:
		(_game().get("_stage") as Node).call("on_event", {"type": "crowd", "n": i + 1})
	adv(0.8)
	await shot("s04_dois_discos_pedido")
	draw(made[0], 0.5)
	await shot("s05_dois_pintando")
	draw(made[0], 1.0)
	lift()
	adv(0.25)
	await shot("s06_pedido_feito")
	adv(1.4)
	made = force([["stay", "sit", 0.0, 112.0]])
	_run_of().set("discs", _run_of().get("discs"))
	adv(0.3)
	await shot("s07_fica")
	_run_of().call("finger_down", Vector2(0, 600))
	adv(0.65)
	await shot("s08_fica_segurando")
	adv(0.55)
	await shot("s09_fica_pegou")
	lift()
	adv(1.4)
	made = force([["double", "paw", 0.0, 112.0, "spin"]])
	adv(0.5)
	await shot("s10_dobradinha")
	draw(made[0], 0.7)
	await shot("s11_dobradinha_meio")
	lift()
	adv(1.2)
	made = force([["trick", "talk", 0.0, 112.0]])
	made[0].memory = true
	adv(0.5)
	await shot("s12_memoria_mostra")
	adv(0.8)
	await shot("s13_memoria_sumiu")
	made = force([["trick", "jump", 0.0, 112.0]])
	var typed: Array[Dictionary] = []
	typed.assign(made)
	_run_of().call("_invade", typed)
	var hen_news: Array[Dictionary] = [{"type": "teach", "kind": "hen"}]
	_game().call("_handle", hen_news)
	adv(1.1)
	await shot("s14_galinha")
	_run_of().call("finger_down", Vector2(float(_run_of().get("hen").x), float(_run_of().get("hen").y)))
	_run_of().call("finger_up", Vector2.ZERO)
	adv(0.2)
	await shot("s15_galinha_espantada")
	made = force([["trick", "spin", 0.0, 112.0]])
	_run_of().set("chain", 9)
	adv(0.2)
	draw(made[0], 1.0, 6)
	lift()
	adv(0.9)
	await shot("s16_empolgacao")
	await _close()
	# Luzes apagadas e grande final, jogando com o robô.
	await _open_show(9)
	_bot("bom")
	adv(1.4 + 7.0)
	wait_disc()
	adv(0.2)
	await shot("s17_luzes_apagadas")
	adv(29.5)
	await shot("s18_grande_final")
	adv(10.0)
	await shot("s19_fim_reverencia")
	adv(1.4)
	await frames(12)
	await shot("s20_cartao_fim")
	await _close()


func _bot(profile: String) -> void:
	var brain: RefCounted = (load("res://tests/helpers/trick_play_bot.gd").get("Brain") as GDScript).new(profile, 3)
	_game().set("robot", func(run: Object) -> void: brain.call("act", run))


## Uma jogada de toque no lugar do disco atual.
func force_touch(kind: String, cross: bool = false) -> Dictionary:
	force([])
	var run := _run_of()
	var disc: Dictionary = run.call("_make_touch", kind)
	disc.duration = 30.0
	if kind == "cat":
		run.call("_setup_cat", disc, 2, cross)
	else:
		run.call("_setup_touch", disc, false)
	(run.get("discs") as Array).append(disc)
	(_game().get("_stage") as Node).call("on_event", {"type": "spawn", "disc": disc.id, "kind": kind})
	return disc


func tap(at: Vector2) -> void:
	var run := _run_of()
	run.call("finger_down", at)
	run.call("finger_up", at)
	adv(STEP)


## Tap, gatinho (canto, pego, correndo), escova, bolhas e cada desenho novo (`--only=variedade`).
func _variety_shots() -> void:
	state.call("dev_show_ready", 8)
	state.get("week").play["show_hat"] = "bandana"
	lesson_api.call("open_show", main, 0)
	await frames(2)
	_manual(_game())
	adv(1.6)
	wait_disc()
	var disc := force_touch("tap")
	adv(0.5)
	await shot("v01_tap")
	tap(Vector2(disc.x, disc.y))
	adv(0.06)
	await shot("v02_tap_patada")
	disc = force_touch("cat")
	adv(0.5)
	await shot("v03_gato_canto")
	tap(Vector2(disc.x, disc.y))
	adv(0.1)
	await shot("v04_gato_pulou")
	adv(0.5)
	tap(Vector2(disc.x, disc.y))
	adv(0.4)
	tap(Vector2(disc.x, disc.y))
	adv(0.14)
	await shot("v05_gato_pego_osso_voando")
	adv(0.36)
	await shot("v06_gato_fugindo")
	adv(1.4)
	disc = force_touch("cat", true)
	for i in 200:
		if absf(float(disc.x)) < 80.0:
			break
		adv(STEP * 2)
	await shot("v07_gato_atravessando")
	disc = force_touch("rub")
	adv(0.5)
	await shot("v08_escova")
	var run := _run_of()
	var center := Vector2(disc.x, disc.y)
	run.call("finger_down", center)
	adv(STEP)
	for i in 5:
		run.call("finger_move", center + Vector2(60 if i % 2 == 0 else -60, 0))
		adv(0.08)
	await shot("v09_escovando")
	run.call("finger_move", center + Vector2(-100, 60))
	adv(0.1)
	await shot("v09b_escova_na_borda")
	lift()
	adv(1.2)
	disc = force_touch("pops")
	adv(0.6)
	await shot("v10_bolhas")
	tap(Vector2(disc.targets[2].x, disc.targets[2].y))
	adv(0.08)
	await shot("v11_bolha_estourada")
	adv(1.0)
	for row: Array in [["sit", "up_slant"], ["sit", "up_arc"], ["lie_down", "down_slant"], ["lie_down", "down_arc"],
			["paw", "hook_left"], ["paw", "smile"], ["roll", "cw_spiral"], ["spin", "ccw_spiral"], ["talk", "wave"],
			["talk", "zigzag_down"], ["jump", "hop"]]:
		force([])
		var made: Dictionary = _run_of().call("_make", "trick", row[0], 0.0, 112.0, row[1])
		made.duration = 30.0
		(_run_of().get("discs") as Array).append(made)
		(_game().get("_stage") as Node).call("on_event", {"type": "spawn", "disc": made.id, "kind": "trick"})
		adv(0.45)
		await shot("g_%s" % row[1])
		draw(made, 0.62, 4)
		await shot("g_%s_pintando" % row[1])
		lift()
		adv(0.3)
	await _close()


func _meal_shots() -> void:
	state.call("dev_lesson_ready", "sit")
	var item := "apple_biscuit"
	for offer: Dictionary in [{"id": "paw", "item": item, "period": "sun", "day": 1}, {"id": "spin", "item": item, "period": "sun", "day": 1, "order": "x", "tip": 5}]:
		lesson_api.call("offer_meal", main, offer, func(_given: Dictionary) -> void: pass)
		await frames(2)
		_manual(_game())
		adv(0.6)
		var prefix := "r_gorjeta" if offer.has("order") else "r_refeicao"
		await shot(prefix + "_1")
		if not offer.has("order"):
			adv(4.0)
			await shot(prefix + "_2_mao")
			var disc := wait_disc()
			draw(disc, 1.0, 5)
			lift()
			adv(0.5)
			await shot(prefix + "_3_acerto")
		await _close()


## Com `--gif-level=N` grava só o show daquele nível, de bandana, por 16 s.
func _gif() -> void:
	var folder := out.path_join("gif")
	DirAccess.make_dir_recursive_absolute(folder)
	var level := 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--gif-level="):
			level = int(arg.trim_prefix("--gif-level="))
	for kind: String in (["show", "aula"] if level == 0 else ["show"]):
		if kind == "show":
			await _open_show(5 if level == 0 else level)
			if level > 0:
				_game().get("_stage").get("tiro").call("set_hat", "bandana")
			_bot("bom")
			adv(4.0 if level == 0 else 1.5)
		else:
			await _open_lesson("paw")
			_lesson_plan("paw", {"tricks": ["sit", "paw", "lie_down"]})
			_bot("bom")
			adv(0.6)
		for i in (120 if level == 0 else 320):
			adv(0.05)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("%s_%03d.png" % [kind, i]))
		await _close()


## `--only=filme`: o primeiro treino de todos inteiro, 30 quadros por segundo, com o dedo desenhado.
## O treino inteiro, ou os primeiros 10 s do show de nível 2 (`filme_show`).
func _film(show: bool = false) -> void:
	var folder := out.path_join("filme")
	DirAccess.make_dir_recursive_absolute(folder)
	if show:
		await _open_show(2)
	else:
		await _open_lesson("sit")
		_lesson_plan("sit", {"fresh": true, "first_ever": true})
	_bot("medio")
	var n := 0
	var tail := 0
	while n < (300 if show else 1600) and tail < 75:
		adv(1.0 / 30.0)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder.path_join("%04d.jpg" % n), 0.92)
		n += 1
		if _game() == null or bool(_run_of().get("done")):
			tail += 1
	await _close()


## Tempo real (sem `manual`): o robô joga o show de nível 10 por 20 s e mede quadros, trabalho por quadro e desenhos.
func _perf() -> void:
	state.call("dev_show_ready", 10)
	var from := Time.get_ticks_usec()
	lesson_api.call("open_show", main, 0)
	var opened := (Time.get_ticks_usec() - from) / 1000.0
	var game := _game()
	var loading := 0
	var worst_load := 0.0
	while str(game.get("state")) == "loading":
		var at := Time.get_ticks_usec()
		await process_frame
		worst_load = maxf(worst_load, (Time.get_ticks_usec() - at) / 1000.0)
		loading += 1
	_bot("bom")
	var deltas: Array[float] = []
	var draws := 0.0
	var last := Time.get_ticks_usec()
	var start := last
	while Time.get_ticks_usec() - start < 20000000:
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append((now - last) / 1000.0)
		last = now
		draws = maxf(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	deltas.sort()
	print("abrir %.0f ms; carga %d quadros (pior %.0f ms)" % [opened, loading, worst_load])
	print("quadro: mediana %.1f ms p95 %.1f p99 %.1f max %.1f; acima de 25 ms: %d de %d" % [deltas[deltas.size() / 2], deltas[int(deltas.size() * 0.95)],
			deltas[int(deltas.size() * 0.99)], deltas[-1], deltas.filter(func(v: float) -> bool: return v > 25.0).size(), deltas.size()])
	print("draw calls max %d" % int(draws))
	await _close()
