extends SceneTree
## Capturas da tela do passeio de plataforma (`LeashRun`), jogada pelo robô do percurso. Não é teste de regra.
## Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/leash_run_shots.gd -- --out=leash_run [--gif] [--strip] [--only=moments]
## Fotos `<largura>x<altura>_<nome>.png`; `--gif` grava quadros em <out>/gif_<largura>/ (20 quadros por segundo de jogo,
## junte com tools/leash_gif.py); `--strip` grava 24 quadros seguidos em <out>/strip_<largura>/.

const T0 := 1791936000.0
const STEP := 1.0 / 60.0
const IDS := ["aquecimento", "banco", "lago", "toldo", "dois_andares", "pula_desliza", "cheiro_banco", "pombos", "gangorra", "balsa", "copas", "ourico", "cheiro_lago", "tabuas", "osso_duplo", "osso_andares", "osso_tunel", "arrancada"]
const GIF_IDS := ["aquecimento", "banco", "lago", "toldo", "deslize", "cheiro_banco", "degrau", "arrancada"]

var state: Node
var main: Node
var folder := ""
var course: GDScript
var bot: GDScript
var gif := false
var strip := false
var walk_mode := false
var times := PackedFloat32Array()
var render_times := PackedFloat32Array()


func _initialize() -> void:
	Engine.max_fps = 0
	var out := "leash_run"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--gif":
			gif = true
		elif arg == "--strip":
			strip = true
		elif arg == "--walk":
			walk_mode = true
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(420).timeout.connect(func() -> void:
		push_error("LEASH RUN SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func frame() -> void:
	await RenderingServer.frame_post_draw


func save(name: String, sub: String = "") -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var dir := folder
	if sub != "":
		dir = folder.path_join(sub)
		DirAccess.make_dir_recursive_absolute(dir)
		image.save_png(dir.path_join(name + ".png"))
	else:
		image.save_png(dir.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	course = load("res://scripts/state/leash_course.gd")
	bot = load("res://tests/helpers/course_bot.gd")
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["leash_walk:park_loop"] = 3
	state.get("progress").stats["leash_training"] = 1
	for id: String in ["hold", "awning", "scent", "scare", "seesaw", "bone"]:
		if id not in ["scent"]:
			state.get("progress").seen["leash_hint:course_" + id] = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	if walk_mode:
		for pair: Array in [["park_loop", 1], ["park_loop", 10], ["flower_street", 1], ["flower_street", 5], ["flower_street", 10]]:
			await _real_walk(int(pair[1]), str(pair[0]))
	elif gif:
		await _gif()
	elif strip:
		await _strip()
	else:
		await _moments()
		await _rescue()
	_report()
	quit(0)


func _open(ids: Array, friend: String = "pipoca") -> Control:
	var plan: Dictionary = course.call("plan_from_ids", "park_loop", ids, 1, {"seed": 7, "friend": friend,
			"powers": [{"id": "magnet", "chunk": 4, "col": 3}] if ids.size() > 6 else []})
	plan["id"] = "shots"
	plan["route"] = "park_loop"
	var walk: Control = (load("res://scripts/ui/leash_run.gd") as GDScript).new()
	walk.set("route", "park_loop")
	walk.set("plan", plan)
	walk.set("manual", true)
	walk.name = "LeashWalk"
	main.add_child(walk)
	for i in 3:
		await process_frame
	return walk


func _close(walk: Control) -> void:
	walk.set("finished", true)
	walk.call("_release_host")
	walk.queue_free()
	for i in 3:
		await process_frame


func _solve(walk: Control) -> Array:
	var solved: Dictionary = bot.call("solve", walk.get("plan"), walk.call("world_data"), 14)
	print("robô: ", solved.run.score, " pontos, ", solved.run.hurts, " tropeços, ", solved.run.splashes, " quedas, ", solved.run.trails, " trilhas, ", solved.run.bones, " ossos")
	return solved.inputs


func _apply(walk: Control, inputs: Array, cursor: Array) -> void:
	var step := roundi(float(walk.get("run").t) * 60.0)
	while cursor[0] < inputs.size() and int(inputs[cursor[0]].s) <= step:
		match str(inputs[cursor[0]].a):
			"pj": walk.call("jump_press")
			"rj": walk.call("jump_release")
			"pd": walk.call("duck_press")
			"rd": walk.call("duck_release")
		cursor[0] += 1


func _tick(walk: Control) -> void:
	var before := Time.get_ticks_usec()
	walk.call("tick", STEP)
	times.append(float(Time.get_ticks_usec() - before) / 1000.0)


func _chunk_id(walk: Control) -> Array:
	var run: RefCounted = walk.get("run")
	for chunk: Dictionary in (walk.call("world_data") as Dictionary).chunks:
		if run.t < float(chunk.t1):
			return [str(chunk.id), (run.t - float(chunk.t0)) / maxf(0.01, float(chunk.t1) - float(chunk.t0))]
	return ["", 1.0]


func _moments() -> void:
	var walk := await _open(IDS)
	var inputs := _solve(walk)
	var cursor := [0]
	var taken: Dictionary = {}
	var run: RefCounted = walk.get("run")
	# nome -> condição (trecho, fração, teste extra)
	var guard := 0
	while guard < 6000 and str(walk.get("state")) != "ending":
		guard += 1
		_apply(walk, inputs, cursor)
		_tick(walk)
		var here := _chunk_id(walk)
		var id: String = here[0]
		var f: float = here[1]
		var want := ""
		if run.trails > 0 and not taken.has("08_montinho"):
			want = "08_montinho"
			for i in 6:
				_tick(walk)
				await process_frame
		elif f < 0.45 and id == "aquecimento" and run.t > 0.9: want = "01_abertura"
		elif id == "banco" and f > 0.45: want = "02_banco"
		elif id == "lago" and not run.grounded and f > 0.45: want = "03_lago"
		elif id == "toldo" and run.y > 90.0: want = "04_toldo"
		elif id == "dois_andares" and f > 0.55: want = "05_dois_andares"
		elif id == "pula_desliza" and run.ducking: want = "06_agachado"
		elif id == "cheiro_banco" and f > 0.4: want = "07_trilha"
		elif id == "pombos" and f > 0.55: want = "09_pombos"
		elif id == "gangorra" and run.vy > 100.0 and run.y > 90.0: want = "10_gangorra"
		elif id == "balsa" and f > 0.5: want = "11_balsa"
		elif id == "copas" and run.y > 130.0: want = "12_copas"
		elif id == "tabuas" and f > 0.45: want = "13_tabuas"
		elif id == "cheiro_lago" and f > 0.4: want = "14_cheiro_lago"
		elif id == "arrancada" and f > 0.55: want = "15_reta_final"
		elif id == "osso_duplo" and f > 0.4: want = "18_osso_duplo"
		elif id == "osso_andares" and f > 0.45: want = "19_osso_andares"
		elif id == "osso_tunel" and f > 0.22: want = "20_tunel_a"
		if id == "osso_tunel" and f > 0.55 and not taken.has("21_tunel_b"): want = "21_tunel_b"
		if want != "" and not taken.has(want):
			taken[want] = true
			await save(want)
			render_times.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
		if want == "" and guard % 8 == 0:
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
			await process_frame
	for i in 48:
		_tick(walk)
		if i % 4 == 0:
			await process_frame
	await save("16_chegada")
	print("fim: ", run.score, " pontos, ", run.hurts, " tropeços, patinhas ", walk.call("lit_paws"))
	await _close(walk)


func _rescue() -> void:
	var walk := await _open(["aquecimento", "lago_grande", "respiro", "arrancada"], "")
	var run: RefCounted = walk.get("run")
	var guard := 0
	while guard < 900 and run.state != "rescue":
		guard += 1
		_tick(walk)
	for i in 22:
		_tick(walk)
		if i % 4 == 0:
			await process_frame
	await save("17_resgate")
	await _close(walk)


func _gif() -> void:
	var walk := await _open(GIF_IDS)
	var inputs := _solve(walk)
	var cursor := [0]
	var width := root.size.x
	var guard := 0
	var n := 0
	while guard < 800 and n < 250 and str(walk.get("state")) != "ending":
		guard += 1
		for i in 3:
			_apply(walk, inputs, cursor)
			_tick(walk)
		if float(walk.get("run").t) >= 2.0:
			await save("f_%03d" % n, "gif_%d" % width)
			n += 1
	await _close(walk)


func _strip() -> void:
	var walk := await _open(IDS)
	var inputs := _solve(walk)
	var cursor := [0]
	var run: RefCounted = walk.get("run")
	var guard := 0
	while guard < 3000 and _chunk_id(walk)[0] != "lago":
		guard += 1
		_apply(walk, inputs, cursor)
		_tick(walk)
	var width := root.size.x
	for n in 24:
		for i in 3:
			_apply(walk, inputs, cursor)
			_tick(walk)
		await save("s_%02d" % n, "strip_%d" % width)
	print("strip até x=", run.x)
	await _close(walk)


func _report() -> void:
	if times.is_empty():
		return
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	for value in sorted:
		total += value
	print("tick (ms): média %.3f, p95 %.3f, máx %.3f, %d amostras" % [total / sorted.size(), sorted[int(sorted.size() * 0.95)], sorted[-1], sorted.size()])
	if not render_times.is_empty():
		var sum := 0.0
		for value in render_times:
			sum += value
		print("desenho na CPU (ms) nas fotos: média %.3f" % (sum / render_times.size()))


## Passeio REAL (o plano do `GameState`, semente pelo relógio do teste), jogado pelo robô do começo ao fim:
## mede cada quadro (parede, sem vsync: jogo + desenho), grava 24 quadros espaçados e, no nível 1, os quadros do GIF.
func _real_walk(level: int, route: String = "park_loop") -> void:
	var short := "praca" if route == "park_loop" else "rua"
	var film := (route == "park_loop" and level == 10) or (route == "flower_street" and level == 5)
	((root.get_node("Database").get("walks") as Dictionary).walks[route] as Dictionary).erase("requirements")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	state.set("test_time", T0 + 600.0 * level)
	state.get("progress").stats["leash_walk:" + route + ""] = 3
	(state.get("park") as RefCounted).get("leash_level")[route] = level
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))
	var leash: GDScript = load("res://scripts/ui/leash_walk.gd")
	var walk: Control = leash.call("open", main, route, {"manual": true})
	for i in 40:
		await process_frame
	if "--notimers" in OS.get_cmdline_user_args():
		for timer: Node in root.find_children("*", "Timer", true, false):
			(timer as Timer).paused = true
	var inputs := _solve(walk)
	var cursor := [0]
	var run: RefCounted = walk.get("run")
	var total := roundi(float((walk.call("world_data") as Dictionary).seconds) * 60.0)
	var ids: Array = []
	for chunk: Dictionary in (walk.call("world_data") as Dictionary).chunks:
		ids.append(str(chunk.id))
	print(short, " nível ", level, " (", total / 60.0, " s): ", ids)
	# 1ª passada: só medir (sem fotos, que custam dezenas de ms).
	var worst := 0.0
	var worst_what := ""
	var frame_times := PackedFloat32Array()
	var n := 0
	while str(walk.get("state")) == "walk" and n < 6000:
		n += 1
		await process_frame
		_apply(walk, inputs, cursor)
		var world_node: Node = walk.get("_world")
		var from_item := int(world_node.get("_next"))
		var before := Time.get_ticks_usec()
		walk.call("tick", STEP)
		var tick_ms := float(Time.get_ticks_usec() - before) / 1000.0
		await frame()
		var ms := float(Time.get_ticks_usec() - before) / 1000.0
		frame_times.append(ms)
		if ms > 6.0:
			var born: Array = []
			var queue: Array = world_node.get("_queue")
			for q in range(from_item, int(world_node.get("_next"))):
				born.append(str(queue[q].kind))
			print("  lento: %.2f ms (tick %.2f) quadro %d t=%.2f nasceu %s acontec. %s" % [ms, tick_ms, n, run.t, born, run.out.map(func(e: Dictionary) -> String: return str(e.kind))])
		if ms > worst:
			worst = ms
			var here := _chunk_id(walk)
			var kinds: Array = []
			for ev: Dictionary in run.out:
				kinds.append(str(ev.kind))
			worst_what = "quadro %d (t=%.2f s, %s), tick %.2f ms, acontecimentos %s" % [n, run.t, here[0], tick_ms, kinds]
	var sorted := frame_times.duplicate()
	sorted.sort()
	var over := 0
	for value in sorted:
		if value > 6.0:
			over += 1
	print(short, " "); print("nível %d quadro inteiro (ms): mediana %.2f, p99 %.2f, pior %.2f, acima de 6 ms: %d de %d" % [level, sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.99)], worst, over, sorted.size()])
	print("pior: ", worst_what)
	walk.call("cancel")
	await process_frame
	# 2ª passada: passeio real com fotos. O GameState sorteia outro percurso a cada abertura: o robô resolve o que abriu.
	# Para o GIF (nível 5), abre até vir um percurso com jangada de balões e toldo.
	walk = null
	for attempt in 40:
		state.get("dog").needs["energy"] = 100.0
		state.get("dog").updated_at = float(state.get("test_time"))
		walk = leash.call("open", main, route, {"manual": true})
		var found: Array = []
		for chunk: Dictionary in (walk.call("world_data") as Dictionary).chunks:
			found.append(str(chunk.id))
		if not film or route != "park_loop" or ("balsa" in found and ("toldo" in found or "cheiro_alto" in found)) or attempt == 39:
			ids = found
			break
		walk.call("cancel")
		await process_frame
		state.set("test_time", float(state.get("test_time")) + 3600.0)
	for i in 40:
		await process_frame
	inputs = _solve(walk)
	run = walk.get("run")
	total = roundi(float((walk.call("world_data") as Dictionary).seconds) * 60.0)
	print("fotos nível ", level, ": ", ids)
	# Janela de ~14 s do GIF: a que junta mais partes boas.
	var good := {"balsa": 5.0, "toldo": 3.0, "cheiro_alto": 3.0, "cheiro_copas": 2.5, "cheiro_banco": 2.0, "cheiro_lago": 2.0, "copas": 2.0, "gangorra": 3.0, "dois_andares": 2.0, "osso_andares": 1.5}
	var chunks: Array = (walk.call("world_data") as Dictionary).chunks
	var window := 0.0
	var best := -1.0
	for start_chunk: Dictionary in chunks:
		var from := minf(float(start_chunk.t0), float((walk.call("world_data") as Dictionary).seconds) - 14.0)
		var seen := {}
		var value := 0.0
		for chunk: Dictionary in chunks:
			var overlap := minf(float(chunk.t1), from + 14.0) - maxf(float(chunk.t0), from)
			if overlap > 1.0 and not seen.has(str(chunk.id)):
				seen[str(chunk.id)] = true
				value += float(good.get(str(chunk.id), 0.3))
		if value > best:
			best = value
			window = from
	cursor = [0]
	var steps := 0
	var shot := 0
	var movie := 0
	var sheet_name := "quadros_%s_n%d" % [short, level]
	while str(walk.get("state")) == "walk" and steps < 6000:
		_apply(walk, inputs, cursor)
		walk.call("tick", STEP)
		steps += 1
		if steps >= int((shot + 0.5) * total / 24.0) and shot < 24:
			await save("q_%02d" % shot, sheet_name)
			shot += 1
		if film and steps % 3 == 0 and movie < 280 and float(run.t) >= window:
			await save("f_%04d" % movie, "gif_%s" % short)
			movie += 1
	print("fim nível %d: %d pontos, %d tropeços, %d quedas, %d ossos" % [level, run.score, run.hurts, run.splashes, run.bones])
	walk.call("cancel")
	await process_frame
