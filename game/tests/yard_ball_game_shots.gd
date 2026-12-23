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
	create_timer(540).timeout.connect(func() -> void:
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
	state.get("growth").phase = "puppy"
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
	_press("YardBall")
	var yard: GDScript = load("res://scripts/ui/yard_play.gd")
	var game := yard.get("current") as Control
	game.set("manual", true)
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
