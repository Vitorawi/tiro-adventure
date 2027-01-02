extends SceneTree
## Capturas da Bolinha "Vai buscar!" (tela `YardBallGame`), jogada pelo robô do motor. Não é teste.
## Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/yard_ball_game_shots.gd -- --mode=quick
## Modos: `quick` (fotos + GIF do nível 5 em <out>/gif_l5/), `moments` (um momento por foto), `sheets` (quadros das
## partidas 1, 5 e 10 e 24 seguidos de um quique), `gif1` (GIF do nível 1), `perf` (partida em tempo real, sem gravar).

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var state: Node
var main: Node
var folder := ""
var mode := "quick"
var bot: GDScript
var motor: GDScript
var profile: Dictionary
var rng := RandomNumberGenerator.new()
var wait := 0.6
var pending := {}
var release := 0.0
var seen := 0.0
var bot_us := 0


func _initialize() -> void:
	var out := "bolinha_v3/jogo"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--mode="):
			mode = arg.trim_prefix("--mode=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(900).timeout.connect(func() -> void:
		push_error("BOLINHA SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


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
	bot = load("res://tests/helpers/yard_ball_bot.gd")
	motor = load("res://scripts/state/yard_ball.gd")
	profile = bot.get("PROFILES").good
	rng.seed = 11
	_fresh(1, true)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	_clear_modals()
	match mode:
		"corpos":
			await _body_shots()
		"v9":
			await _gif_v9()
		"v8":
			await _gif_v8()
		"quadros":
			await _hit_frames()
		"dourado":
			await _gold_shots()
		"pedido":
			await _wish_shots()
		"v7":
			await _gif_v7()
		"adiantada":
			var game := await _open(2, "")
			var unit := float(game.get("_unit"))
			for i in 30:
				game.call("advance", STEP)
			for drag: Vector2 in [Vector2(0, 90), Vector2(25, 80)]:
				game.call("_touch_down", _origin(game))
				game.set("_finger", _origin(game) + drag * unit)
				for i in 4:
					game.call("advance", STEP)
				if (game.get("run") as RefCounted).call("can_throw"):
					game.call("_touch_up", _origin(game) + drag * unit)
					for i in 40:
						game.call("advance", STEP)
			await save("d_mira_adiantada")
		"frio":
			await _cold_probe()
		"ajuste":
			await _ajuste_shots()
		"v5":
			await _gif_v5()
		"mira":
			await _aim_shots()
		"bolinhas":
			await _gif_skins()
		"telas":
			await _screens()
		"quick":
			await _quick()
		"gif4":
			await _gif_v4()
		"gif3":
			await _gif_story()
		"gif2":
			await _gif_bounce()
		"gif1":
			await _record(await _open(1, ""), "gif_l1", 15.0)
		"tut":
			await _tutorial()
		"menu":
			await _menu()
		"moments":
			await _moments()
		"all":
			await _tutorial()
			await _menu()
			await _moments()
		"sheets":
			await _sheets()
		"perf":
			await _perf()
	quit(0)


func _clear_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _fresh(level: int, seen_tutorial: bool) -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = (OS.get_environment("SHOT_PHASE") if OS.has_environment("SHOT_PHASE") else "puppy")
	state.call("dev_content_day", 15)
	state.get("week").play["ball_level"] = level
	if seen_tutorial:
		state.call("see_yard_ball_tutorial")


## O começo do capítulo 13, com a Pipoca na Praça (como em `praca_friends_test`).
func _duo_setup() -> void:
	var progress: RefCounted = state.get("progress")
	for chapter in range(1, 13):
		for id: String in progress.call("main_quests", chapter):
			progress.claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "park_leash", "park_first_walk", "park_goal"]:
		progress.claimed_quests[id] = true
	state.get("growth").phase = "teething"
	progress.stats["leash_walk:park_loop"] = 2
	progress.stats["courage"] = 6
	progress.stats["courage_level:1"] = 1
	progress.stats["week_farewell"] = 1
	progress.stats["friend_met:pipoca"] = 1
	state.call("dev_content_day", 13)
	state.get("dog").updated_at = T0


func _open(level: int, friend: String, seen_tutorial: bool = true) -> Control:
	var yard: GDScript = load("res://scripts/ui/yard_play.gd")
	var old: Variant = yard.get("current")
	if is_instance_valid(old):
		(old as Node).call("cancel")
		await process_frame
	_fresh(level, seen_tutorial)
	if friend != "":
		_duo_setup()
	_clear_modals()
	yard.call("start", "ball", friend)
	var game := yard.get("current") as Control
	if game == null:
		push_error("BOLINHA SHOTS: a partida não abriu")
		quit(1)
		return null
	game.set("manual", true)
	game.call("skip_start")
	game.set_process(false)
	wait = 0.6
	pending = {}
	await process_frame
	await process_frame
	return game


## Um passo de 1/60: o robô decide como no motor, com o dedo aparecendo na tela antes de soltar.
func _step(game: Control, extra_hold: float = 0.35) -> void:
	var run: RefCounted = game.get("run")
	if str(game.get("state")) in ["banner", "ending", "done"]:
		game.call("advance", STEP)
		return
	var cat: Dictionary = run.call("_one", "cat")
	var target := {}
	if str(run.dog.distract) != "":
		target = run.dog
	elif not cat.is_empty() and str(cat.state) in ["warn", "run", "carry"]:
		target = cat
	if target.is_empty():
		seen = 0.0
	else:
		seen += STEP
		if seen >= float(profile.react) + 0.6:
			var point: Vector2 = motor.call("project", float(target.x), float(target.z), 20.0)
			run.call("tap", point.x, point.y + float(run.view_extra))
			seen = 0.0
	var flying: bool = run.phase != "festa" and run.balls.any(func(b: Dictionary) -> bool: return b.state == "fly")
	if not flying:
		wait -= STEP
	if not pending.is_empty():
		release -= STEP
		var unit := root.size.x / 360.0
		var size: Vector2 = game.size
		var start := Vector2(size.x * 0.5, size.y * 0.8)
		var f := clampf(1.0 - (release - 0.08) / extra_hold, 0.0, 1.0)
		game.set("_dragging", true)
		game.set("_start", start)
		game.set("_finger", start + (pending.drag as Vector2) * unit * f)
		if release <= 0.0:
			game.set("_dragging", false)
			(game.get("_world") as Node).call("aim", {}, Vector2.ZERO)
			run.call("throw", pending.drag)
			pending = {}
			wait = float(profile.think) * rng.randf_range(0.35, 0.8)
	elif wait <= 0.0 and run.call("can_throw"):
		var before := Time.get_ticks_usec()
		var choice: Dictionary = bot.call("choose", run, profile, rng)
		bot_us += Time.get_ticks_usec() - before
		if choice.is_empty():
			wait = 0.25
		else:
			pending = choice
			release = extra_hold + 0.08
	game.call("advance", STEP)


func _play(game: Control, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		_step(game)
		if i % 3 == 0:
			await process_frame


## Quadros do GIF: 20 por segundo de jogo.
func _record(game: Control, sub: String, seconds: float, skip: float = 0.6) -> void:
	await _play(game, skip)
	for n in roundi(seconds * 20.0):
		for i in 3:
			_step(game)
		await save("f_%04d" % n, sub)


## Nível 5, 12 quadros por segundo, começando no puxão de um acerto com quique.
func _gif_bounce() -> void:
	var game := await _open(5, "")
	var run: RefCounted = game.get("run")
	var guard := 0
	await _play(game, 2.5)
	while guard < 3000:
		guard += 1
		_step(game)
		if not pending.is_empty():
			var path: Dictionary = run.call("aim", pending.drag)
			if int(path.get("bounces", 0)) >= 1 and int(path.get("target", -1)) >= 0 and release > 0.3:
				break
		if guard % 4 == 0:
			await process_frame
	print("gif começa em t=", run.time)
	for n in 168:
		for i in 5:
			_step(game)
		await save("f_%04d" % n, "gif_v2")


## Uma mira (arraste) do tipo pedido: {drag} com perigo (`cloth`/`hen`) no caminho; vazio se não há.
func _find_danger(run: RefCounted) -> Vector2:
	for length: float in [72.0, 60.0, 86.0, 44.0, 100.0, 120.0]:
		for i in 17:
			var angle := deg_to_rad((i + 1) / 2 * 4.0 * (1 if i % 2 == 0 else -1))
			var drag := Vector2(sin(angle), cos(angle)) * length
			var path: Dictionary = run.call("aim", drag)
			if bool(path.get("ok", false)) and not (path.get("danger", {}) as Dictionary).is_empty():
				return drag
	return Vector2.ZERO


func _cue(run: RefCounted, game: Control) -> Dictionary:
	var hen: Dictionary = run.call("_one", "hen")
	return {"hen": "" if hen.is_empty() else str(hen.state), "cloth": not (run.call("_one", "cloth") as Dictionary).is_empty()}


## Nível 5 a 12 quadros por segundo: mira no varal (vermelha com X), trem atravessando, quique no fundo e a galinha
## subindo no trampolim e sendo espantada com um toque.
func _gif_story() -> void:
	var game := await _open(5, "")
	var run: RefCounted = game.get("run")
	await _play(game, 2.0)
	var aimed := false
	var tapped := false
	var sit := 0.0
	for n in 204:
		if not aimed and n >= 6 and run.call("can_throw") and pending.is_empty():
			var drag := _find_danger(run)
			if drag != Vector2.ZERO:
				aimed = true
				for f in 16:
					var path: Dictionary = run.call("aim", drag)
					var k := smoothstep(0.0, 1.0, f / 7.0)
					game.set("_dragging", false)
					(game.get("_world") as Node).call("aim", run.call("aim", drag * maxf(0.3, k)), drag * k)
					game.call("advance", STEP)
					await save("f_%04d" % (1000 + n * 20 + f), "gif_v3")
				(game.get("_world") as Node).call("aim", {}, Vector2.ZERO)
		for i in 5:
			var hen: Dictionary = run.call("_one", "hen")
			if not hen.is_empty() and str(hen.state) == "sit":
				sit += STEP
				if sit > 1.3 and not tapped:
					tapped = true
					var point: Vector2 = motor.call("project", float(hen.x), 1.0, 20.0)
					run.call("tap", point.x, point.y + float(run.view_extra))
					game.call("_handle", run.call("take_events"))
			_step(game)
		await save("f_%04d" % (1000 + n * 20 + 19), "gif_v3")
	print("mira ", aimed, ", galinha tocada ", tapped, ", t=", run.time)


## Nível 5 com o robô bom, 15 quadros por segundo; a galinha é espantada um pouco depois de sentar.
func _gif_v4() -> void:
	var game := await _open(5, "")
	var run: RefCounted = game.get("run")
	for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
		state.get("progress").seen["yard_ball_hint:" + kind_id] = true
	await _play(game, 2.0)
	var sit := 0.0
	var scared := 0
	for n in 216:
		for i in 4:
			var hen: Dictionary = run.call("_one", "hen")
			if not hen.is_empty() and str(hen.state) == "sit":
				sit += STEP
				if sit > 1.0:
					sit = 0.0
					var point: Vector2 = motor.call("project", float(hen.x), 1.0, 20.0)
					run.call("tap", point.x, point.y + float(run.view_extra))
					game.call("_handle", run.call("take_events"))
					scared += 1
			_step(game)
		await save("f_%04d" % n, "gif_v4")
	print("galinha espantada ", scared, ", pontos ", run.score, ", t=", run.time)


var _frame := 0


func _film(seconds: float, sub: String) -> void:
	var left := roundi(seconds * 15.0)
	for i in left:
		var until := Time.get_ticks_msec() + 66
		while Time.get_ticks_msec() < until:
			await process_frame
		await save("f_%04d" % _frame, sub)
		_frame += 1


func _open_menu() -> void:
	(load("res://scripts/ui/places.gd") as GDScript).call("open", "farm", "week_yard")
	for i in 6:
		await process_frame


func _press(node_name: String) -> void:
	var button := main.find_child(node_name, true, false) as BaseButton
	if button == null:
		push_error("BOLINHA SHOTS: sem " + node_name)
		return
	button.pressed.emit()


## Joga pelo robô e filma (quinze quadros por segundo de partida).
func _film_match(game: Control, seconds: float, sub: String) -> void:
	for n in roundi(seconds * 15.0):
		for i in 4:
			_step(game)
		await save("f_%04d" % _frame, sub)
		_frame += 1


func _from_menu(skin: String, level: int, warm: float) -> Control:
	load("res://scripts/ui/play_box.gd").call("current").call("play_stage", 0)   # a Bolinha é a primeira fase do caminho
	var yard: GDScript = load("res://scripts/ui/yard_play.gd")
	var game := yard.get("current") as Control
	game.set("manual", true)
	game.call("skip_start")
	game.set_process(false)
	wait = 0.4
	pending = {}
	for i in 3:
		await process_frame
	for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
		state.get("progress").seen["yard_ball_hint:" + kind_id] = true
	await _play(game, warm)
	print("bolinha ", skin, " nível ", level)
	return game


## Trocar a bolinha na coleção e jogar com ela (galáxia); depois uma partida curta com a de tênis.
func _gif_skins() -> void:
	_fresh(5, true)
	state.call("dev_ball_all_skins")
	state.call("see_ball_skins")
	_clear_modals()
	await _open_menu()
	await create_timer(0.6).timeout
	await _film(0.8, "gif_skins")
	_press("BallSkins")
	await create_timer(0.4).timeout
	await _film(0.8, "gif_skins")
	_press("Skin_tennis")
	await _film(0.7, "gif_skins")
	_press("Skin_galaxy")
	await _film(0.9, "gif_skins")
	_press("BallSkinsBack")
	await create_timer(0.5).timeout
	await _film(0.3, "gif_skins")
	var game := await _from_menu("galaxy", 5, 2.2)
	await _film_match(game, 6.0, "gif_skins")
	game.call("cancel")
	await process_frame
	state.call("use_ball_skin", "tennis")
	await _open_menu()
	await create_timer(0.6).timeout
	game = await _from_menu("tennis", 5, 2.6)
	await _film_match(game, 3.6, "gif_skins")


func _menu_shot(name: String) -> void:
	await _open_menu()
	await create_timer(0.7).timeout
	await save(name)


func _close_cards() -> void:
	(load("res://scripts/ui/purchase_card.gd") as GDScript).call("close_current", true)
	await process_frame


## Termina a partida aberta com o robô e fotografa o cartão do fim. `stop` faz o robô parar de jogar quando
## a nota chega lá (a nota vem do `replay`, não dá para forçar): é assim que saem as fotos de 1 e 2 patinhas.
func _finish(game: Control, name: String, stop: int = -1) -> void:
	var run: RefCounted = game.get("run")
	var guard := 0
	while str(game.get("state")) != "done" and guard < 60000:
		guard += 1
		if stop >= 0 and int(run.score) >= stop and pending.is_empty():
			wait = 99.0
		_step(game)
	for i in 8:
		await process_frame
	await create_timer(0.6).timeout
	await save(name)


## Telas novas: menu, coleção (começo, meio, completa), fim com 1/2/3 patinhas, subiu, desafio, bolinha nova.
func _screens() -> void:
	_fresh(1, true)
	_clear_modals()
	await _menu_shot("t_menu_comeco")
	_press("BallSkins")
	await create_timer(0.6).timeout
	await save("t_colecao_comeco")
	await _close_cards()
	_fresh(5, true)
	state.get("week").play["ball_seals"] = 3
	state.get("week").play["ball_xp"] = 45
	_clear_modals()
	await _menu_shot("t_menu_meio")
	_press("BallSkins")
	await create_timer(0.6).timeout
	await save("t_colecao_meio")
	await _close_cards()
	state.call("dev_ball_all_skins")
	_clear_modals()
	await _open_menu()
	await create_timer(0.3).timeout
	_press("BallSkins")
	await create_timer(0.6).timeout
	await save("t_colecao_completa")
	await _close_cards()
	# Fim: a nota é forçada no motor só para a foto ter 1, 2 ou 3 patinhas.
	var levels: Array = (motor.call("data") as Dictionary).levels
	var paws: Array = levels[1].paws
	for case: Array in [["t_fim_1_patinha", int(paws[0]) - 250, 30], ["t_fim_2_patinhas", int(paws[1]) - 100, 20], ["t_fim_3_patinhas_subiu", -1, 40]]:
		var game := await _open(2, "")
		state.get("week").play["ball_xp"] = int(case[2])
		state.get("week").play["ball_seen"] = ["red"]
		await _finish(game, str(case[0]), int(case[1]))
		var later := game.find_child("NewBallLater", true, false) as BaseButton
		if later != null:
			await save(str(case[0]) + "_bolinha_nova")
			later.pressed.emit()
			await create_timer(0.3).timeout
			await save(str(case[0]))
		game.call("cancel")
	# Desafio cumprido + bolinha nova + subir de nível juntos.
	var both := await _open(2, "")
	state.get("week").play["ball_xp"] = 60
	state.get("week").play["ball_seals"] = 2
	var challenge: Dictionary = state.call("ball_challenge")
	(state.get("week").play["ball_challenge"] as Dictionary)["have"] = int(challenge.need) - 1
	await _finish(both, "t_dois_eventos_nova")
	var guard := 0
	while both.find_child("NewBallLater", true, false) != null and guard < 4:
		guard += 1
		(both.find_child("NewBallLater", true, false) as BaseButton).pressed.emit()
		await create_timer(0.3).timeout
	await save("t_dois_eventos_fim")
	both.call("cancel")


## Três forças na mesma direção, segurando o dedo, e a plaquinha do pedido sendo cumprida.
func _aim_shots() -> void:
	var game := await _open(5, "")
	for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
		state.get("progress").seen["yard_ball_hint:" + kind_id] = true
	await _play(game, 2.0)
	var run: RefCounted = game.get("run")
	var guard := 0
	while not run.can_throw() and guard < 600:
		guard += 1
		game.call("advance", STEP)
	var unit := root.size.x / 360.0
	var size: Vector2 = game.size
	for power: float in [25.0, 70.0, 128.0]:
		var start := Vector2(size.x * 0.5, size.y * 0.79)
		game.set("_dragging", true)
		game.set("_start", start)
		game.set("_finger", start + Vector2(0, power) * unit)
		game.call("advance", STEP)
		await save("m_forca_%03d" % int(power))
	game.set("_dragging", false)
	(game.get("_world") as Node).call("aim", {}, Vector2.ZERO)
	var wish: Dictionary = run.get("wish")
	if not wish.is_empty():
		wish.have = int(wish.need) - 1
		game.call("advance", STEP)
		await save("m_pedido_quase")
		wish.have = int(wish.need)
		wish.done = true
		game.call("advance", STEP)
		await save("m_pedido_cheio")


var _held := Vector2.ZERO    # puxada atual, em u
var _images: Array[Image] = []


func _origin(game: Control) -> Vector2:
	return Vector2(game.size.x * 0.5, game.size.y * 0.78)


func _frames(game: Control, count: int, per_image: int = 4) -> void:
	var run: RefCounted = game.get("run")
	for n in count:
		for i in per_image:
			if str(run.dog.distract) != "":
				seen += STEP
				if seen > 0.6:
					var point: Vector2 = motor.call("project", float(run.dog.x), float(run.dog.z), 20.0)
					run.call("tap", point.x, point.y + float(run.view_extra))
					seen = 0.0
			game.call("advance", STEP)
		# Guarda na memória: só grava a tentativa que der certo (gravar PNG é o que demora).
		await RenderingServer.frame_post_draw
		_images.append(root.get_texture().get_image())
		_frame += 1


## Leva o dedo da puxada atual até `drag` em `count` quadros.
func _aim_to(game: Control, drag: Vector2, count: int) -> void:
	var unit := float(game.get("_unit"))
	if not bool(game.get("_dragging")):
		_held = Vector2.ZERO
		game.call("_touch_down", _origin(game))
	var from := _held
	for n in count:
		_held = from.lerp(drag, smoothstep(0.0, 1.0, float(n + 1) / count))
		game.set("_finger", _origin(game) + _held * unit)
		await _frames(game, 1)


func _let_go(game: Control) -> void:
	game.call("_touch_up", _origin(game) + _held * float(game.get("_unit")))


## Espera (filmando, ao dobro da velocidade) a bolinha voltar para a boia.
func _wait_ball(game: Control, most: int = 60) -> void:
	var run: RefCounted = game.get("run")
	var n := 0
	while n < most and not run.can_throw():
		await _frames(game, 1, 8)
		n += 1


## A puxada que acerta o que se quer: `kind` do alvo ("" = qualquer) ou o bônus do trampolim.
func _find_drag(game: Control, kind: String, bonus: bool) -> Vector2:
	var run: RefCounted = game.get("run")
	var found: Array[Vector2] = []
	for length_i in 30:
		for angle_i in 45:
			var angle := deg_to_rad(-55.0 + 2.5 * angle_i)
			var drag := Vector2(sin(angle), cos(angle)) * (16.0 + 3.9 * length_i)
			var path: Dictionary = run.call("aim", drag)
			if not bool(path.ok) or int(path.target) < 0 or bool(path.bonus) != bonus or not (path.danger as Dictionary).is_empty():
				continue
			for o: Dictionary in run.objects:
				if int(o.id) == int(path.target) and (kind == "" or str(o.kind) == kind):
					found.append(drag)
	# O do meio dos que servem: o menos apertado.
	return Vector2.ZERO if found.is_empty() else found[found.size() / 2]


## Medida (processo novo, com --disable-vsync): o quadro mais lento de cada coisa que aparece pela primeira vez.
func _cold_probe() -> void:
	var t0 := Time.get_ticks_usec()
	var game := await _open(3, "")
	print("FRIO abrir %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var run: RefCounted = game.get("run")
	for wave: Dictionary in (run.plan.waves as Array):
		wave["tramp_on"] = true
	var all: Array[float] = []
	var unit := float(game.get("_unit"))
	var recorder := root.get_node("PerfRecorder")
	recorder.call("start_recording")
	node_added.connect(func(node: Node) -> void:
		var parent := node.get_parent()
		_added.append("%s:%s<%s>" % [node.get_class(), node.name, parent.name if parent != null else ""]))
	_scan("res://assets")
	await _probe(game, "parado", 90, all)
	for n in 8:
		var drag := _find_drag(game, "", n == 4)
		if drag == Vector2.ZERO:
			drag = Vector2(-30 + 10 * n, 60 + 6 * n)
		game.call("_touch_down", _origin(game))
		for i in 12:
			game.set("_finger", _origin(game) + drag * unit * (float(i + 1) / 12.0))
			await _probe(game, "mira %d" % n, 1, all)
		game.call("_touch_up", _origin(game) + drag * unit)
		await _probe(game, "voo %d" % n, 100, all)
	var stage := game.find_child("BallStage", true, false) as Node2D
	stage.call("popup", Vector2(180, 300), "Trampolim! ×2", 26, Color.WHITE)
	stage.call("popup", Vector2(180, 300), "+104", 38, Color.WHITE)
	stage.call("combo_badge", Vector2(180, 300), "×2.5")
	await _probe(game, "textos", 20, all)
	var wish: Dictionary = run.wish
	wish["kind"] = "blocks"
	game.set("_wish_enter", 0.7)
	game.set("_hud_wish", "-")
	await _probe(game, "pedido", 50, all)
	print("FRIO GRAVOU ", recorder.call("stop_recording", "frio"))
	all.sort()
	print("FRIO mediana %.1f p95 %.1f max %.1f ms" % [all[all.size() / 2], all[int(all.size() * 0.95)], all[-1]])


var _last_state := ""
var _last_tex := 0.0
var _uncached: Array[String] = []


func _scan(dir: String) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + sub)
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".import") and not file.trim_suffix(".import").ends_with(".ttf"):
			var path := dir + "/" + file.trim_suffix(".import")
			if not ResourceLoader.has_cached(path):
				_uncached.append(path)
var _added: Array[String] = []


func _probe(game: Control, what: String, count: int, all: Array[float]) -> void:
	for i in count:
		_added.clear()
		var t0 := Time.get_ticks_usec()
		game.call("advance", STEP)
		var cpu := (Time.get_ticks_usec() - t0) / 1000.0
		await RenderingServer.frame_pre_draw
		var pre := (Time.get_ticks_usec() - t0) / 1000.0
		var objects := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		await RenderingServer.frame_post_draw
		var total := (Time.get_ticks_usec() - t0) / 1000.0
		if total > 25.0:
			print("FRIO    nodes added ", _added.slice(0, 30), " total ", _added.size())
			print("FRIO    pre %.0f draw %.0f calls %d mem %.0f tex %.0f nodes %d" % [pre, total - pre, int(objects), Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		var mem := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6
		if absf(mem - _last_tex) > 0.05:
			print("FRIO   tex %.1f -> %.1f no %s q%d (%.0f ms) wall %.2f hits %d t %.1f" % [_last_tex, mem, what, i, total, Time.get_ticks_msec() / 1000.0, int((game.get("run") as RefCounted).get("hits")), float((game.get("run") as RefCounted).get("time"))])
			_last_tex = mem
			for n: Node in root.find_children("*", "Node", true, false):
				var sc: Script = n.get_script()
				if sc != null and sc.resource_path.ends_with("pet_animator.gd"):
					var up := n
					while up != null and not up is CanvasItem:
						up = up.get_parent()
					print("FRIO     animador ", n.get_path(), " clipe ", n.get("_clip"), " visivel ", (up as CanvasItem).is_visible_in_tree() if up != null else false)
			for path: String in _uncached.duplicate():
				if ResourceLoader.has_cached(path):
					print("FRIO     carregou ", path)
					_uncached.erase(path)
		all.append(total)
		var stage := game.find_child("BallStage", true, false)
		var run: RefCounted = game.get("run")
		var state := "hits %d bonus %d wish %s/%s t %.0f" % [run.hits, run.bonus_hits, str((run.wish as Dictionary).get("kind", "")), str((run.wish as Dictionary).get("have", "")), run.time]
		for entry: Dictionary in (stage.get("_popups") as Array):
			if float(entry.life) > 0.0:
				state += " [%s]" % (entry.node as Label).text
		if (stage.get("_combo") as Control).visible:
			state += " combo " + (stage.get("_combo_label") as Label).text
		if state.split(" t ")[0] != _last_state.split(" t ")[0]:
			print("FRIO   . %s q%d %s (%.0f ms)" % [what, i, state, total])
			_last_state = state
		if total > 25.0:
			print("FRIO  %s q%d: %.0f ms (cpu %.0f)" % [what, i, total, cpu])


## Ajustes da v5: trampolim, acerto na borda (textos empilhados) e o pedido novo entrando.
func _ajuste_shots() -> void:
	var game := await _open(3, "")
	var run: RefCounted = game.get("run")
	for wave: Dictionary in (run.plan.waves as Array):
		wave["tramp_on"] = true
		wave["tramp"] = 0.0
	if (run.call("trampolines") as Array).is_empty():
		run.call("_add", "trampoline", 2, 0.0, 0.0, float(run.call("tramp_width", 2)), 46.0)
	for i in 40:
		game.call("advance", STEP)
	await save("a_trampolim")
	var stage := game.find_child("BallStage", true, false) as Node2D
	var at: Vector2 = stage.call("project", 150.0, 3.0, 40.0)
	stage.call("popup", at + Vector2(0, -20), "+104", 31, Color("ffd84a"))
	stage.call("popup", at + Vector2(0, -50), "Trampolim! ×2", 26, Color("ffd84a"))
	stage.call("popup", at + Vector2(0, -50), "+60", 34, Color("ffd84a"), Vector2(250, 40))
	stage.call("combo_badge", at, "×2")
	for i in 14:
		game.call("advance", STEP)
	await save("b_acerto_borda")
	for i in 120:
		game.call("advance", STEP)
	var wish: Dictionary = run.wish
	wish["kind"] = "blocks"
	game.set("_wish_enter", 0.7)
	game.set("_hud_wish", "-")
	for i in 22:
		game.call("advance", STEP)
	await save("c_pedido_novo")


## Depuração (17.1): os corpos da conta de colisão por cima dos desenhos, e a diferença em u por tipo.
func _body_shots() -> void:
	var seen_kinds := {}
	var worst := {}
	for level: int in [6, 10]:
		var game := await _open(level, "")
		var run: RefCounted = game.get("run")
		var stage := game.find_child("BallStage", true, false) as Node2D
		for wave: Dictionary in (run.plan.waves as Array):
			wave["tramp_on"] = true
		var overlay := Node2D.new()
		overlay.z_index = 3000
		stage.add_child(overlay)
		overlay.draw.connect(func() -> void:
			var shapes := _bodies(run)
			for shape: Array in shapes:
				var z := float(shape[1])
				var a: Vector2 = stage.call("project", float(shape[2]) - float(shape[3]), z, float(shape[5]))
				var b: Vector2 = stage.call("project", float(shape[2]) + float(shape[3]), z, float(shape[4]))
				overlay.draw_rect(Rect2(a, b - a), Color(1, 0, 0.6), false, 2.0))
		var shot := 0
		for n in 2400:
			game.call("advance", STEP)
			if str(game.get("state")) != "play":
				continue
			var fresh := false
			for shape: Array in _bodies(run):
				var kind := str(shape[0])
				var entry: Dictionary = (stage.get("_objects") as Dictionary).get(int(shape[6]), {})
				if entry.is_empty() or str(shape[7]) != "idle" or float(entry.get("sink", 0.0)) > 0.02:
					continue
				var drawn := _drawn(stage, entry, float(shape[1]))
				if drawn.size == Vector2.ZERO:
					continue
				var s: float = motor.call("scale_at", float(shape[1]))
				var base: Vector2 = stage.call("project", float(shape[2]), float(shape[1]), 0.0)
				var half := drawn.size.x * 0.5 / s
				var shift := (drawn.get_center().x - base.x) / s
				var lo := (base.y - drawn.end.y) / s
				var hi := (base.y - drawn.position.y) / s
				var diff := [half - float(shape[3]), lo - float(shape[4]), hi - float(shape[5]), shift]
				if (kind == "cloth" or kind == "wind") and not worst.has(kind):
					print("DBG ", kind, " x da conta ", shape[2], " x do objeto ", (entry.o as Dictionary).x, " no ", (entry.node as Node2D).position, " t ", run.time)
				if not worst.has(kind):
					worst[kind] = [diff, [snappedf(half, 1), snappedf(lo, 1), snappedf(hi, 1)], [shape[3], shape[4], shape[5]]]
				if not seen_kinds.has(kind) and absf(float(shape[2])) < 130.0:
					seen_kinds[kind] = true
					fresh = true
			if fresh or n % 800 == 400:
				overlay.queue_redraw()
				stage.queue_redraw()
				game.call("advance", STEP)
				overlay.queue_redraw()
				await save("corpos_%02d_%d" % [level, shot], "corpos")
				shot += 1
	for kind: String in worst:
		var d: Array = worst[kind][0]
		print("CORPO %s desenho %s conta %s dif meia %.0f baixo %.0f alto %.0f desvio %.0f" % [kind, str(worst[kind][1]), str(worst[kind][2]), d[0], d[1], d[2], d[3]])


## [tipo, z, x, meia, baixo, alto, id, estado] de cada corpo em campo, pela mesma conta do motor.
func _bodies(run: RefCounted) -> Array:
	var all: Array = []
	var bodies: Dictionary = (run.d as Dictionary).bodies
	for o: Dictionary in run.objects:
		var kind := str(o.kind)
		if kind in ["trampoline", "cat"] or str(o.state) in ["hit", "leave", "off", "fallen", "hide"]:
			continue
		if kind == "cloth":
			var c: Array = bodies.cloth
			var rules: Dictionary = (run.d as Dictionary).obstacles.cloth
			var at := float(run.call("cloth_x", run.time)) + (int(o.index) - (int(rules.count) - 1) * 0.5) * float(rules.gap)
			all.append([kind, 2.0, at, c[0], c[1], c[2], o.id, "idle"])
		elif kind in ["hen", "wind"]:
			var b: Array = bodies[kind]
			var z := float(o.z)
			all.append([kind, z, float(o.x), b[0], b[1], b[2], o.id, "idle" if str(o.state) != "sit" else "sit"])
		else:
			var shape: Dictionary = run.call("body", o, run.time)
			var name := kind if kind != "train" else ("train_blue" if int(o.id) % 2 == 0 else "train_pink")
			if kind == "blocks":
				name = "blocks_hp%d" % int(o.hp)
			all.append([name, float(o.lane), shape.x, shape.half, shape.lo, shape.hi, o.id, str(o.state)])
	return all


## O retângulo do que está desenhado do objeto, nas coordenadas do palco.
func _drawn(stage: Node2D, entry: Dictionary, _z: float) -> Rect2:
	var sprites: Array = (entry.parts as Array).duplicate()
	sprites.append_array(entry.get("wheels", []))
	if entry.has("rider"):
		sprites.append(entry.rider)
	var box := Rect2()
	var inverse := stage.get_global_transform().affine_inverse()
	for sprite: Sprite2D in sprites:
		if not sprite.visible or sprite.texture == null or sprite.texture == stage.call("tex", "glow"):
			continue
		var rect := (inverse * sprite.get_global_transform()) * sprite.get_rect()
		box = rect if box.size == Vector2.ZERO else box.merge(rect)
	return box


## Nível 10 em velocidade real: o pedido anda, um acerto no dourado e um perigo batendo.
func _gif_v9() -> void:
	var done := false
	var attempt := 0
	var deadline := Time.get_ticks_msec() + 420000
	while not done and attempt < 16 and Time.get_ticks_msec() < deadline:
		done = await _take_v9(attempt)
		attempt += 1
	if not done:
		print("nenhuma tentativa completa; ficou a última")
	var dir := folder.path_join("gif_v9")
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for i in _images.size():
		_images[i].save_png(dir.path_join("f_%04d.png" % i))


## Uma puxada para o v9: o dourado, um alvo do pedido ou um perigo.
func _v9_drag(game: Control, what: String) -> Vector2:
	var run: RefCounted = game.get("run")
	if what == "gold":
		return _find_gold(run)
	if what == "danger":
		return _v8_drag(game, "danger", [])
	var kind := str((run.wish as Dictionary).get("kind", ""))
	for name: String in [kind, "balloon", "ducks", "blocks", "bear", "train"]:
		var drag := _find_contact(run, name)
		if drag != Vector2.ZERO:
			return drag
	return Vector2.ZERO


func _v9_throw(game: Control, what: String, patience: int) -> bool:
	var run: RefCounted = game.get("run")
	var drag := _v9_drag(game, what)
	var guard := 0
	while drag == Vector2.ZERO and guard < patience:
		guard += 1
		await _frames(game, 1)
		drag = _v9_drag(game, what)
	if drag == Vector2.ZERO:
		return false
	await _aim_to(game, drag, 8)
	guard = 0
	while not run.can_throw() and guard < 60:
		guard += 1
		await _frames(game, 1)
	await _frames(game, 2)
	var again := _v9_drag(game, what)
	if again == Vector2.ZERO:
		return false
	await _aim_to(game, again, 2)
	_let_go(game)
	await _frames(game, 6)
	return true


func _take_v9(attempt: int) -> bool:
	var game := await _open_quiet(10)
	var run: RefCounted = game.get("run")
	for node: Node in game.find_child("BallStage", true, false).get_children():
		if node is Sprite2D and (node as Sprite2D).material is ShaderMaterial:
			(node as Sprite2D).material = null
	pending = {}
	await _play(game, 5.0 + attempt * 2.7)
	var guard := 0
	while not run.can_throw() and guard < 900:
		guard += 1
		game.call("advance", STEP)
	pending = {}
	guard = 0
	while guard < 60 and (_v9_drag(game, "gold") == Vector2.ZERO or _v9_drag(game, "danger") == Vector2.ZERO):
		guard += 1
		for i in 20:
			game.call("advance", STEP)
	if str(game.get("state")) != "play" or _v9_drag(game, "gold") == Vector2.ZERO or _v9_drag(game, "danger") == Vector2.ZERO:
		print("tentativa ", attempt, ": sem dourado ou perigo")
		return false
	_images.clear()
	_frame = 0
	var score := int(run.score)
	var wish: Dictionary = run.wish
	var had := int(wish.get("have", 0))
	var done_before := int(run.wishes_done)
	await _frames(game, 12)
	if not await _v9_throw(game, "gold", 30):
		print("tentativa ", attempt, ": dourado fugiu")
		return false
	await _frames(game, 12)
	var gold_ok := int(run.score) > score
	var wished := await _v9_throw(game, "wish", 30)
	await _frames(game, 6)
	var bad := await _v9_throw(game, "danger", 45)
	var tail := clampi(210 - _frame, 18, 80)
	await _frames(game, tail)
	var progressed := int(run.wishes_done) > done_before or int((run.wish as Dictionary).get("have", 0)) > had
	print("tentativa ", attempt, ": dourado ", gold_ok, " pedido ", progressed, " perigo ", bad, " quadros ", _frame, " (", snappedf(_frame / 15.0, 0.1), " s)")
	return gold_ok and progressed and bad and _frame <= 240


## Puxada que encosta em `kind` (alvo ou perigo) se soltar agora; a do meio das que servem.
func _find_contact(run: RefCounted, kind: String, air: bool = false) -> Vector2:
	var found: Array[Vector2] = []
	for length_i in 34:
		for angle_i in 45:
			var angle := deg_to_rad(-55.0 + 2.5 * angle_i)
			var drag := Vector2(sin(angle), cos(angle)) * (14.0 + 3.6 * length_i)
			var path: Dictionary = run.call("aim", drag)
			if not bool(path.ok) or bool(path.bonus) or int(path.contact_lane) == 0 or (air and float(path.end_h) < 30.0):
				continue
			var danger := str((path.danger as Dictionary).get("kind", ""))
			if kind in ["cloth", "hen"]:
				if danger == kind:
					found.append(drag)
				continue
			if danger != "":
				continue
			for o: Dictionary in run.objects:
				if int(o.id) == int(path.target) and (kind == "" or str(o.kind) == kind):
					found.append(drag)
	return Vector2.ZERO if found.is_empty() else found[found.size() / 2]


## Quadro a quadro (a cada 2 passos) do instante do contato, um tipo por tira: conferir que a bolinha para no corpo.
func _hit_frames() -> void:
	for kind: String in ["balloon", "blocks", "bear", "ducks", "train", "loco", "cloth", "hen"]:
		var drag := Vector2.ZERO
		var game: Control
		for level: int in [5, 10, 3, 8]:
			game = await _open(level, "")
			var run_try: RefCounted = game.get("run")
			for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
				state.get("progress").seen["yard_ball_hint:" + kind_id] = true
			for n in 260:
				for i in 12:
					game.call("advance", STEP)
				if str(game.get("state")) == "play" and bool(run_try.call("can_throw")):
					drag = _find_contact(run_try, kind)
					if drag != Vector2.ZERO:
						break
			if drag != Vector2.ZERO:
				break
		if drag == Vector2.ZERO:
			print("QUADROS sem chance para ", kind)
			continue
		var run: RefCounted = game.get("run")
		var path: Dictionary = run.call("aim", drag)
		var stage := game.find_child("BallStage", true, false) as Node2D
		var unit := float(game.get("_unit"))
		var spot: Vector2 = game.call("_on_screen", stage.call("project", float(path.end_x), float(path.end_z), float(path.end_h) + 20.0))
		game.call("_touch_down", _origin(game))
		game.set("_finger", _origin(game) + drag * unit)
		game.call("advance", STEP)
		game.call("_touch_up", _origin(game) + drag * unit)
		var hit_in := int(round((float(path.hit_at) - float(run.time)) / STEP))
		for i in maxi(0, hit_in - 7):
			game.call("advance", STEP)
		var strip: Image = null
		for n in 10:
			game.call("advance", STEP)
			if n % 2 == 1:
				game.call("advance", STEP)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if strip == null:
				strip = Image.create(5 * 200, 2 * 220, false, image.get_format())
			var from := Vector2i(clampi(int(spot.x) - 100, 0, image.get_width() - 200), clampi(int(spot.y) - 110, 0, image.get_height() - 220))
			strip.blit_rect(image, Rect2i(from, Vector2i(200, 220)), Vector2i((n % 5) * 200, (n / 5) * 220))
		strip.save_png(folder.path_join("quadros_%s.png" % kind))
		print("QUADROS ", kind, " contato em ", snappedf(float(path.end_h), 1), " u, fileira ", path.contact_lane)


## Dourado (18), o que o motor doura: sozinho, também pedido, o acerto e na frente do varal, nos níveis 6 e 10.
func _gold_shots() -> void:
	for level: int in [6, 10]:
		var game := await _open_quiet(level)
		var run: RefCounted = game.get("run")
		run.wish = {"kind": "bear", "need": 3, "have": 0, "done": false, "points": 60}
		for i in 200:
			game.call("advance", STEP)
		var chosen := _wait_gold(game, false)
		if chosen.is_empty():
			print("DOURADO sem alvo no nível ", level)
			continue
		var tag := "g_l%d_" % level
		await save(tag + "a_sozinho")
		run.wish = {"kind": str(chosen.kind), "need": 3, "have": 0, "done": false, "points": 60}
		for i in 110:
			game.call("advance", STEP)
		_wait_gold(game, false)
		await save(tag + "b_pedido")
		var drag := Vector2.ZERO
		for n in 300:
			chosen = _wait_gold(game, false)
			drag = _find_gold(run)
			if drag != Vector2.ZERO and bool(run.call("can_throw")):
				break
			for i in 8:
				game.call("advance", STEP)
		if drag == Vector2.ZERO:
			print("DOURADO sem puxada no nível ", level)
			continue
		var unit := float(game.get("_unit"))
		game.call("_touch_down", _origin(game))
		game.set("_finger", _origin(game) + drag * unit)
		game.call("advance", STEP)
		game.call("_touch_up", _origin(game) + drag * unit)
		var score := int(run.score)
		for i in 120:
			game.call("advance", STEP)
			if int(run.score) != score:
				break
		for i in 8:
			game.call("advance", STEP)
		await save(tag + "c_acerto")
		game = await _open_quiet(level)
		run = game.get("run")
		for i in 200:
			game.call("advance", STEP)
		if _wait_gold(game, true).is_empty():
			print("DOURADO sem varal no nível ", level)
			continue
		await save(tag + "d_varal")


func _open_quiet(level: int) -> Control:
	var game := await _open(level, "")
	for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat", "gold"]:
		state.get("progress").seen["yard_ball_hint:" + kind_id] = true
	return game


## Anda até haver um dourado parado à vista no campo (e, se pedido, o varal em pé).
func _wait_gold(game: Control, cloth: bool) -> Dictionary:
	var run: RefCounted = game.get("run")
	for n in 3000:
		if str(game.get("state")) == "play" and (not cloth or (run.plan.waves[run.wave] as Dictionary).has("cloth")):
			for o: Dictionary in run.objects:
				if bool(o.get("gold", false)) and str(o.state) == "idle" and absf(float(o.x)) < 120.0:
					return o
		game.call("advance", STEP)
	return {}


## Puxada que acerta o dourado se soltar agora.
func _find_gold(run: RefCounted) -> Vector2:
	var found: Array[Vector2] = []
	for length_i in 34:
		for angle_i in 45:
			var angle := deg_to_rad(-55.0 + 2.5 * angle_i)
			var drag := Vector2(sin(angle), cos(angle)) * (14.0 + 3.6 * length_i)
			var path: Dictionary = run.call("aim", drag)
			if not bool(path.ok) or bool(path.bonus) or not (path.danger as Dictionary).is_empty():
				continue
			for o: Dictionary in run.objects:
				if int(o.id) == int(path.target) and bool(o.get("gold", false)):
					found.append(drag)
	return Vector2.ZERO if found.is_empty() else found[found.size() / 2]


## Pedido (17.2): entrada grande, 0/3 e 2/3 de cada tipo, e a dois.
func _wish_shots() -> void:
	var fills := {"balloon": ["balloon_blue", "balloon_yellow"], "blocks": ["block_roof", "block_star"],
			"bear": ["bear", "bear"], "ducks": ["duck", "duck"]}
	for duo: String in ["", "pipoca"]:
		var game := await _open(5, duo)
		var run: RefCounted = game.get("run")
		for i in 60:
			game.call("advance", STEP)
		for kind: String in (fills if duo == "" else {"balloon": fills.balloon}):
			var tag := kind + ("_duo" if duo != "" else "")
			run.wish = {"kind": kind, "need": 3, "have": 0, "done": false, "points": 60}
			for i in 24:
				game.call("advance", STEP)
			await save("p_" + tag + "_a_entrada")
			for i in 70:
				game.call("advance", STEP)
			await save("p_" + tag + "_b_0de3")
			run.wish.have = 2
			game.set("_wish_fill", Array(fills[kind], TYPE_STRING, &"", null))
			game.set("_hud_wish", "-")
			for i in 40:
				game.call("advance", STEP)
			await save("p_" + tag + "_c_2de3")
		game.call("cancel")
		await process_frame


## A puxada para o roteiro do v8: um balão de cor ainda não usada (o mais alto no ar), uma torre ou um perigo.
func _v8_drag(game: Control, what: String, used: Array) -> Vector2:
	var run: RefCounted = game.get("run")
	var stage := game.find_child("BallStage", true, false) as Node2D
	var found: Array = []
	for length_i in 34:
		for angle_i in 45:
			var angle := deg_to_rad(-55.0 + 2.5 * angle_i)
			var drag := Vector2(sin(angle), cos(angle)) * (14.0 + 3.6 * length_i)
			var path: Dictionary = run.call("aim", drag)
			if not bool(path.ok) or bool(path.bonus) or int(path.contact_lane) == 0:
				continue
			var danger := str((path.danger as Dictionary).get("kind", ""))
			if what == "danger":
				if danger in ["cloth", "hen"]:
					found.append([float(path.end_h) + (100.0 if danger == "cloth" else 0.0), drag])
				continue
			if danger != "":
				continue
			for o: Dictionary in run.objects:
				if int(o.id) != int(path.target) or str(o.kind) != what:
					continue
				if what == "balloon" and str(stage.call("hit_art", int(o.id), "balloon")) in used:
					continue
				found.append([float(path.end_h), drag])
	if found.is_empty():
		return Vector2.ZERO
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	# Entre os mais altos, o do meio (o menos apertado).
	return found[found.size() / 6][1]


## Espera a puxada existir (filmando), mira, ajusta e solta. Devolve a altura do contato (-1 = não deu).
func _v8_throw(game: Control, what: String, used: Array, patience: int) -> float:
	var run: RefCounted = game.get("run")
	var guard := 0
	var drag := _v8_drag(game, what, used)
	while drag == Vector2.ZERO and guard < patience:
		guard += 1
		await _frames(game, 1)
		drag = _v8_drag(game, what, used)
	if drag == Vector2.ZERO:
		return -1.0
	await _aim_to(game, drag, 8)
	guard = 0
	while not run.can_throw() and guard < 60:
		guard += 1
		await _frames(game, 1)
	await _frames(game, 2)
	var again := _v8_drag(game, what, used)
	if again == Vector2.ZERO:
		return -1.0
	await _aim_to(game, again, 2)
	var path: Dictionary = run.call("aim", again)
	if what == "balloon":
		used.append(str((game.find_child("BallStage", true, false) as Node2D).call("hit_art", int(path.target), "balloon")))
	_let_go(game)
	await _frames(game, 6)
	return float(path.end_h)


func _gif_v8() -> void:
	var done := false
	var attempt := 0
	var deadline := Time.get_ticks_msec() + 420000
	while not done and attempt < 16 and Time.get_ticks_msec() < deadline:
		done = await _take_v8(attempt)
		attempt += 1
	if not done:
		print("nenhuma tentativa completa; ficou a última")
	var dir := folder.path_join("gif_v8")
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for i in _images.size():
		_images[i].save_png(dir.path_join("f_%04d.png" % i))


func _take_v8(attempt: int) -> bool:
	var game := await _open([5, 8, 5, 10][attempt % 4], "")
	var run: RefCounted = game.get("run")
	for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
		state.get("progress").seen["yard_ball_hint:" + kind_id] = true
	for node: Node in game.find_child("BallStage", true, false).get_children():
		if node is Sprite2D and (node as Sprite2D).material is ShaderMaterial:
			(node as Sprite2D).material = null
	pending = {}
	await _play(game, 6.0 + attempt * 2.9)
	var guard := 0
	while not run.can_throw() and guard < 900:
		guard += 1
		game.call("advance", STEP)
	pending = {}
	# Só tenta quando as três coisas estão ao alcance.
	guard = 0
	while guard < 60 and (_v8_drag(game, "balloon", []) == Vector2.ZERO or _v8_drag(game, "blocks", []) == Vector2.ZERO
			or _v8_drag(game, "danger", []) == Vector2.ZERO):
		guard += 1
		for i in 20:
			game.call("advance", STEP)
		if str(game.get("state")) != "play" or not run.can_throw():
			guard += 1
	if str(game.get("state")) != "play" or _v8_drag(game, "danger", []) == Vector2.ZERO:
		print("tentativa ", attempt, ": sem perigo ao alcance")
		return false
	_images.clear()
	_frame = 0
	run.wish = {"kind": "balloon", "need": 3, "have": 1, "done": false, "points": 60}
	game.call("_sync_wish")
	game.set("_wish_fill", Array(["balloon_pink"], TYPE_STRING, &"", null))
	var before := int(run.wishes_done)
	var used: Array = ["balloon_pink"]
	await _frames(game, 18)
	var heights: Array = []
	for n in 2:
		var h: float = await _v8_throw(game, "balloon", used, 30)
		if h < 0.0:
			print("tentativa ", attempt, ": sem balão ", n)
			return false
		heights.append(snappedf(h, 1.0))
	var tower: float = await _v8_throw(game, "blocks", [], 30)
	var bad: float = await _v8_throw(game, "danger", [], 30)
	var fill_now: Array = (game.get("_wish_fill") as Array).duplicate()
	await _frames(game, 18)
	var wished := int(run.wishes_done) > before
	print("tentativa ", attempt, ": balões ", heights, " torre ", tower, " perigo ", bad, " pedido ", wished, " miradas ", used, " na placa ", fill_now, " quadros ", _frame, " (", snappedf(_frame / 15.0, 0.1), " s)")
	return wished and used.size() >= 3 and used[1] != used[2] and tower >= 0.0 and bad >= 0.0 and heights.max() >= 25.0 and _frame <= 260


## Velocidade real (um quadro a cada 4 passos = 15 por segundo, nada acelerado): acerto no fundo, mira adiantada,
## trampolim e o pedido do Tiro se completando.
func _gif_v7() -> void:
	var done := false
	var attempt := 7
	var deadline := Time.get_ticks_msec() + 380000
	while not done and attempt < 14 and Time.get_ticks_msec() < deadline:
		done = await _take_v7(attempt)
		attempt += 1
	if not done:
		print("nenhuma tentativa completa; ficou a última")
	var dir := folder.path_join("gif_v7")
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for i in _images.size():
		_images[i].save_png(dir.path_join("f_%04d.png" % i))


func _take_v7(attempt: int) -> bool:
	var game := await _open(5, "")
	var run: RefCounted = game.get("run")
	for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
		state.get("progress").seen["yard_ball_hint:" + kind_id] = true
	# Sem o vento na grama: o GIF só tem paleta e o gramado parado cabe em poucos MB.
	for node: Node in game.find_child("BallStage", true, false).get_children():
		if node is Sprite2D and (node as Sprite2D).material is ShaderMaterial:
			(node as Sprite2D).material = null
	# Até a onda do trampolim (a do meio), jogando com o robô sem gravar.
	await _play(game, 23.0 + attempt * 1.3)
	var guard := 0
	while not run.can_throw() and guard < 900:
		guard += 1
		game.call("advance", STEP)
	pending = {}
	var wish: Dictionary = run.wish
	if not wish.is_empty():
		wish["have"] = int(wish.need) - 1
	_images.clear()
	_frame = 0
	await _frames(game, 12)
	# 1: no fundo.
	var far := _find_lane(game, 3, "")
	if far == Vector2.ZERO:
		far = Vector2(-18, 112)
	await _aim_to(game, far, 10)
	await _frames(game, 4)
	var again := _find_lane(game, 3, "")
	if again != Vector2.ZERO:
		await _aim_to(game, again, 2)
	_let_go(game)
	# 2: mira adiantada enquanto ele traz a bolinha.
	await _frames(game, 16)
	var kind := str((run.wish as Dictionary).get("kind", ""))
	var drag := _find_drag(game, kind, false)
	if drag == Vector2.ZERO:
		drag = Vector2(20, 80)
	await _aim_to(game, drag, 10)
	guard = 0
	while not run.can_throw() and guard < 90:
		guard += 1
		await _frames(game, 1)
	await _frames(game, 5)
	var before := int(run.wishes_done)
	again = _find_drag(game, str((run.wish as Dictionary).get("kind", "")), false)
	if again != Vector2.ZERO:
		await _aim_to(game, again, 3)
	_let_go(game)
	await _frames(game, 6)
	# 3: trampolim.
	guard = 0
	while not run.can_throw() and guard < 75:
		guard += 1
		await _frames(game, 1)
	var jump := _find_drag(game, "", true)
	guard = 0
	while jump == Vector2.ZERO and guard < 12:
		guard += 1
		await _frames(game, 1)
		jump = _find_drag(game, "", true)
	if jump != Vector2.ZERO:
		await _aim_to(game, jump, 8)
		await _frames(game, 2)
		again = _find_drag(game, "", true)
		if again != Vector2.ZERO:
			await _aim_to(game, again, 2)
		_let_go(game)
	var tail := clampi(240 - _frame, 24, 60)
	await _frames(game, tail)
	var wished := int(run.wishes_done) > before
	print("tentativa ", attempt, ": bônus ", run.bonus_hits, ", pedido ", wished, ", fundo ", run.row_hits, ", quadros ", _frame, " (", snappedf(_frame / 15.0, 0.1), " s)")
	return int(run.bonus_hits) > 0 and wished and _frame <= 270


func _find_lane(game: Control, lane: int, kind: String) -> Vector2:
	var run: RefCounted = game.get("run")
	var found: Array[Vector2] = []
	for length_i in 30:
		for angle_i in 45:
			var angle := deg_to_rad(-55.0 + 2.5 * angle_i)
			var drag := Vector2(sin(angle), cos(angle)) * (16.0 + 3.9 * length_i)
			var path: Dictionary = run.call("aim", drag)
			if not bool(path.ok) or int(path.target) < 0 or bool(path.bonus) or not (path.danger as Dictionary).is_empty():
				continue
			for o: Dictionary in run.objects:
				if int(o.id) == int(path.target) and int(o.lane) == lane and (kind == "" or str(o.kind) == kind):
					found.append(drag)
	return Vector2.ZERO if found.is_empty() else found[found.size() / 2]


## Mesma direção com três forças, um trampolim bônus e um pedido cumprido inteiro. Os alvos andam, então tenta
## outras partidas até a sequência toda dar certo num GIF curto.
func _gif_v5() -> void:
	var done := false
	var deadline := Time.get_ticks_msec() + 420000
	var attempt := 0
	while not done and attempt < 12 and Time.get_ticks_msec() < deadline:
		done = await _take_v5(attempt)
		attempt += 1
	if not done:
		print("nenhuma tentativa completa; ficou a última")
	var dir := folder.path_join("gif_v5")
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for i in _images.size():
		_images[i].save_png(dir.path_join("f_%04d.png" % i))


func _take_v5(attempt: int) -> bool:
	var game: Control
	var run: RefCounted
	for open_try in 30:
		game = await _open(5, "")
		run = game.get("run")
		for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
			state.get("progress").seen["yard_ball_hint:" + kind_id] = true
		await _play(game, 2.2)
		var has_tramp: bool = run.objects.any(func(o: Dictionary) -> bool: return str(o.kind) == "trampoline")
		if has_tramp and not (run.wish as Dictionary).is_empty():
			break
	var guard := 0
	while not run.can_throw() and guard < 600:
		guard += 1
		game.call("advance", STEP)
	_images.clear()
	_frame = 0
	# Três forças na mesma direção (um pouco de lado, para não cair no trampolim).
	var dir := Vector2(sin(deg_to_rad(-22.0)), cos(deg_to_rad(-22.0)))
	await _aim_to(game, dir * 30.0, 8)
	await _frames(game, 4)
	await _aim_to(game, dir * 75.0, 9)
	await _frames(game, 4)
	await _aim_to(game, dir * 128.0, 9)
	await _frames(game, 5)
	_let_go(game)
	await _wait_ball(game)
	# Trampolim bônus.
	var jump := _find_drag(game, "", true)
	var waited := 0
	while jump == Vector2.ZERO and waited < 10 and not run.done:
		waited += 1
		await _frames(game, 1)
		jump = _find_drag(game, "", true)
	if jump == Vector2.ZERO:
		print("tentativa ", attempt, ": sem trampolim alcançável")
		return false
	await _aim_to(game, jump, 7)
	await _frames(game, 2)
	var again := _find_drag(game, "", true)
	if again != Vector2.ZERO:
		await _aim_to(game, again, 1)
	var thrown := int(run.throws)
	_let_go(game)
	await _frames(game, 28)
	var bonus := int(run.bonus_hits)
	print("salto jogado ", int(run.throws) > thrown)
	# O pedido do Tiro, inteiro.
	var before := int(run.wishes_done)
	var tries := 0
	while int(run.wishes_done) == before and tries < 5 and not run.done:
		tries += 1
		await _wait_ball(game)
		var kind := str((run.wish as Dictionary).get("kind", ""))
		var drag := _find_drag(game, kind, false)
		if drag == Vector2.ZERO:
			drag = _find_drag(game, "", false)
		if drag == Vector2.ZERO:
			drag = dir * 60.0
		await _aim_to(game, drag, 6)
		# O alvo anda enquanto o dedo vai: refaz a puxada na hora de soltar.
		again = _find_drag(game, kind, false)
		if again != Vector2.ZERO:
			await _aim_to(game, again, 1)
		_let_go(game)
		await _frames(game, 6)
	await _frames(game, 18)
	print("tentativa ", attempt, ": bônus ", bonus, ", pedidos ", run.wishes_done, ", quadros ", _frame, ", pontos ", run.score)
	return bonus > 0 and int(run.wishes_done) > before and _frame <= 260


func _quick() -> void:
	var game := await _open(5, "")
	await _play(game, 0.5)
	await save("q_banner")
	await _play(game, 3.0)
	await save("q_jogo")
	game = await _open(5, "")
	await _record(game, "gif_l5", 16.0, 1.2)
	await _play(game, 40.0)
	await save("q_fim")
	var run: RefCounted = game.get("run")
	print("fim: ", run.score, " pontos, ", run.hits, " acertos, estado ", game.get("state"))


## Um puxão que quica no trampolim e acerta, se houver, para mostrar a mira.
func _aim(game: Control, bounced: bool) -> Vector2:
	return game.call("_demo_drag", bounced)


func _hold(game: Control, drag: Vector2) -> void:
	var unit := root.size.x / 360.0
	var size: Vector2 = game.size
	game.set("_dragging", true)
	game.set("_start", Vector2(size.x * 0.5, size.y * 0.8))
	game.set("_finger", Vector2(size.x * 0.5, size.y * 0.8) + drag * unit)


func _wait_frames(game: Control, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		game.call("advance", STEP)
		if i % 4 == 0:
			await process_frame


func _tutorial() -> void:
	var game := await _open(1, "", false)
	await _wait_frames(game, 1.0)
	await save("t1_puxe")
	var run: RefCounted = game.get("run")
	var taken := {}
	var guard := 0
	while guard < 60 and str(game.get("state")) == "tutorial":
		guard += 1
		var step := int(run.tutorial_step)
		var flying: bool = run.balls.any(func(b: Dictionary) -> bool: return b.state == "fly")
		if step in [0, 2] and not flying and run.call("can_throw"):
			await _wait_frames(game, 0.6)
			var drag := _aim(game, step == 2)
			_hold(game, drag)
			await _wait_frames(game, 0.2)
			await save("t%d_mira" % (step + 1))
			game.set("_dragging", false)
			(game.get("_world") as Node).call("aim", {}, Vector2.ZERO)
			run.call("throw", drag)
			await _wait_frames(game, 0.45)
			await save("t%d_voo" % (step + 1))
		else:
			await _wait_frames(game, 0.4)
			if step == 1 and not taken.has(1):
				taken[1] = true
				await save("t2_busca")
			if run.done and not taken.has(3):
				taken[3] = true
				await save("t4_agora")
		run = game.get("run")
	await _wait_frames(game, 2.5)
	await save("t5_nivel1")
	print("aula: estado ", game.get("state"), ", passos ", taken.keys())


func _menu() -> void:
	_fresh(3, true)
	var places: GDScript = load("res://scripts/ui/places.gd")
	places.call("open", "farm", "week_yard")
	for i in 40:
		await process_frame
	await create_timer(0.8).timeout
	await save("menu_quintal")
	var game := await _open(8, "")
	await _wait_frames(game, 3.0)
	var drag := _aim(game, true)
	_hold(game, drag)
	await _wait_frames(game, 0.3)
	await save("mira_trampolim")
	_hold(game, _aim(game, false))
	await _wait_frames(game, 0.1)
	await save("mira_reta")
	game.call("_ask_exit")
	await _wait_frames(game, 0.3)
	await save("sair")
	game = await _open(2, "pipoca")
	await _wait_frames(game, 1.0)
	await _play(game, 14.0)
	await save("a_dois")
	await _play(game, 50.0)
	await save("a_dois_fim")


## Cada momento vira uma foto na primeira vez que acontece, jogando níveis diferentes com o robô.
func _moments() -> void:
	var got := {}
	for level: int in [3, 5, 7, 8, 10, 9, 6]:
		var game := await _open(level, "")
		var run: RefCounted = game.get("run")
		var due := {}
		var guard := 0
		while str(game.get("state")) != "done" and guard < 4200:
			guard += 1
			_step(game)
			for name: String in _seen_now(game, run):
				if not got.has(name) and not due.has(name):
					due[name] = guard + int(DELAY.get(name, 10))
			var shot := false
			for name: String in due.keys():
				if guard >= int(due[name]) and not got.has(name):
					got[name] = level
					await save(name)
					shot = true
			if not shot and guard % 4 == 0:
				await process_frame
			if guard % 30 == 0:
				await _danger_aims(game, run, got)
		if not got.has("fim"):
			await _wait_frames(game, 2.5)
			got["fim"] = level
			await save("fim")
			if bool((game.get("result") as Dictionary).get("level_up", false)):
				got["subida"] = level
				await save("subida_de_nivel")
	print("momentos: ", got.keys())


const DELAY := {"blocos": 14, "patos": 10, "trem": 10, "tiro_no_ar": 6, "quique_no_alto": 1, "dois_quiques": 1, "pedido": 8, "bolona": 20,
		"festa": 90, "galinha_leva": 40, "gato_leva": 30, "combo_quebra": 8, "varal_caiu": 8}


func _seen_now(game: Control, run: RefCounted) -> Array:
	var names: Array = []
	for o: Dictionary in run.objects:
		var kind := str(o.kind)
		var state_o := str(o.state)
		if state_o == "hit" and kind in ["blocks", "ducks", "train"]:
			names.append({"blocks": "blocos", "ducks": "patos", "train": "trem"}[kind])
		if kind == "hen":
			if state_o == "sit":
				names.append("galinha_no_trampolim")
			elif state_o == "carry":
				names.append("galinha_leva")
			elif state_o == "walk":
				names.append("galinha_chega")
		if kind == "cat":
			names.append("gato_leva" if state_o == "carry" else "gato")
		if kind == "cloth":
			names.append("varal_caiu" if state_o == "fallen" else "varal")
		if kind == "wind" and state_o == "idle":
			names.append("cata_vento")
	for ball: Dictionary in run.balls:
		if ball.state == "fly" and int((ball.path as Dictionary).get("bounces", 0)) >= 1 and float(ball.h) > 60.0:
			names.append("dois_quiques" if int(ball.path.bounces) >= 2 else "quique_no_alto")
	if str(run.dog.pose) == "jump" and float(run.dog.jump) > 0.0 and float(run.dog.z) > 0.6:
		names.append("tiro_no_ar")
	if str(run.dog.distract) != "":
		names.append("distracao")
	if not run.wish.is_empty() and bool(run.wish.done):
		names.append("pedido")
	if run.giant_ready:
		names.append("bolona")
	if run.phase == "festa":
		names.append("festa")
	return names


## Mira em cima de um perigo (varal, galinha, gato) e desviada pelo cata-vento.
func _danger_aims(game: Control, run: RefCounted, got: Dictionary) -> void:
	if not run.call("can_throw") or str(game.get("state")) != "play" or not pending.is_empty():
		return
	for length: float in [40.0, 60.0, 72.0, 86.0, 110.0]:
		for i in 17:
			var angle := deg_to_rad(-40.0 + 5.0 * i)
			var drag := Vector2(sin(angle), cos(angle)) * length
			var path: Dictionary = run.call("aim", drag)
			if not bool(path.get("ok", false)):
				continue
			var name := ""
			var danger: Dictionary = path.get("danger", {})
			if not (path.get("deflect", {}) as Dictionary).is_empty():
				name = "mira_cata_vento"
			elif not danger.is_empty():
				name = "mira_perigo_" + str(danger.kind)
			if name == "" or got.has(name):
				continue
			got[name] = run.level
			(game.get("_world") as Node).call("aim", path, drag)
			await process_frame
			await process_frame
			await save(name)
			(game.get("_world") as Node).call("aim", {}, Vector2.ZERO)
			return


## Prancha de 24 quadros seguidos de um quique e a partida inteira (um quadro a cada 2 s) dos níveis 1, 5 e 10.
func _sheets() -> void:
	var game := await _open(5, "")
	var run: RefCounted = game.get("run")
	# Sem a parada das frases de primeira vez: a prancha é do movimento.
	for kind_id: String in ["tramp", "hen", "cloth", "wind", "cat"]:
		state.get("progress").seen["yard_ball_hint:" + kind_id] = true
	await _play(game, 3.0)
	var guard := 0
	while guard < 3000:
		guard += 1
		_step(game)
		var flying: Array = run.balls.filter(func(b: Dictionary) -> bool: return b.state == "fly")
		if not flying.is_empty() and int((flying[0].path as Dictionary).get("bounces", 0)) >= 1:
			break
		if guard % 4 == 0:
			await process_frame
	for n in 24:
		await save("s_%02d" % n, "strip_%d" % root.size.x)
		for i in 3:
			_step(game)
	for level: int in [1, 5, 10]:
		game = await _open(level, "")
		var n := 0
		guard = 0
		while str(game.get("state")) != "done" and guard < 4200:
			guard += 1
			_step(game)
			if guard % 150 == 0:
				await save("m_%02d" % n, "match%d_%d" % [level, root.size.x])
				n += 1
			elif guard % 4 == 0:
				await process_frame
		await _wait_frames(game, 1.0)
		await save("m_%02d" % n, "match%d_%d" % [level, root.size.x])


## Um quadro por passo de jogo, sem limite de fps: tempo total de cada quadro (lógica + desenho) no PC.
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for level: int in [5, 1, 10, 1]:
		var game := await _open(level, "")
		var times: Array[float] = []
		var last := Time.get_ticks_usec()
		var run: RefCounted = game.get("run")
		var guard := 0
		while not run.done and guard < 4000:
			guard += 1
			_step(game)
			await process_frame
			var now := Time.get_ticks_usec()
			# O custo do robô que joga não é do jogo.
			times.append(float(now - last - bot_us) / 1000.0)
			bot_us = 0
			last = now
		times = times.slice(20)
		times.sort()
		print("perf nivel %d: %d quadros, mediana %.2f ms, p99 %.2f ms, pior %.2f ms" % [level, times.size(),
				times[times.size() / 2], times[times.size() * 99 / 100], times[-1]])
