extends SceneTree
## Capturas da tela da lagoa (pesca v2). Não é teste. Sem gravar o save.
## godot --path game --resolution 360x780 -s res://tests/lake_game_shots.gd -- [--only=a,b] [--gif]
## Saída: build/screenshots/pesca_v2/jogo/<LxA>/ (e quadros em .../gif/ com --gif).

const GAME := "res://scripts/ui/lake_game.gd"
const BOT := "res://tests/helpers/lake_bot.gd"

var state: Node
var main: Control
var game: Control
var brain: RefCounted
var bot: GDScript
var out := ""
var only: PackedStringArray = []
var only_dicas := false


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _want(name_text: String) -> bool:
	if only.is_empty():
		return true
	for part: String in only:
		if name_text.begins_with(part):
			return true
	return false


func _shot(file: String) -> void:
	if not _want(file):
		return
	game.call("advance", 1.0 / 60.0)
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("shot ", file)


func _close() -> void:
	if is_instance_valid(game):
		game.call("leave")
	await _frames(3)


## Abre a lagoa num nível/vara/isca, com o robô (ou parado).
func _open(level: int, rod: String, bait: String, skill: String = "medium", piece: String = "", legend: String = "") -> void:
	await _close()
	state.call("cancel_lake")
	state.get("fishing").set("streak", 0)
	state.call("dev_lake_ready", level, rod, bait, piece, legend)
	game = (load(GAME) as GDScript).call("open", main, {"manual": true})
	await _frames(2)
	_brain(skill)


func _brain(skill: String) -> void:
	if skill == "":
		brain = null
		game.set("robot", Callable())
		return
	brain = bot.get("Brain").new(skill, bot.get("SKILLS"), 7)
	game.set("robot", func(run: Object) -> void: brain.call("think", run))


func _run_of() -> RefCounted:
	return game.get("run")


## Avança até a condição (ou estourar o tempo / a rodada acabar).
func _until(cond: Callable, seconds: float = 60.0) -> bool:
	for i in int(seconds * 60.0):
		if not is_instance_valid(game):
			return false
		var run := _run_of()
		if cond.call(run):
			return true
		if str(game.get("phase")) in ["card", "box", "closing"]:
			return false
		game.call("advance", 1.0 / 60.0)
		if i % 6 == 0:
			_finger(run)
		if i % 90 == 0:
			await process_frame
	return false


func _finger(run: RefCounted) -> void:
	var hud: Control = game.get("hud")
	var h := float(hud.size.y)
	var lean := 0.0
	var at := Vector2(180.0, h - 150.0)
	if str(run.get("state")) == "fight":
		lean = float(run.get("fight").get("lean"))
		at.x += lean * 80.0
	else:
		at = (game.get("stage") as Node).call("to_view", run.get("lure")) + Vector2(6.0, 96.0)
	hud.call("finger", at, bool(run.get("holding")))


## Tenta várias pescarias até aparecer o momento pedido; depois anda `after` segundos e fotografa.
func _moment(file: String, level: int, rod: String, bait: String, cond: Callable, after: float = 0.2, skill: String = "good", tries: int = 14) -> void:
	if not _want(file):
		return
	for attempt in tries:
		await _open(level, rod, bait, skill)
		if await _until(cond, 70.0):
			for i in int(after * 60.0):
				game.call("advance", 1.0 / 60.0)
				_finger(_run_of())
			await _shot(file)
			return
	print("FALTOU ", file)


func _state_is(value: String) -> Callable:
	return func(run: RefCounted) -> bool: return str(run.get("state")) == value


func _fight_mood(value: String) -> Callable:
	return func(run: RefCounted) -> bool:
		if str(run.get("state")) != "fight":
			return false
		var fight: RefCounted = run.get("fight")
		return str(fight.get("mood")) == value and float(fight.get("warn_left")) <= 0.0


func _warn(kind: String) -> Callable:
	return func(run: RefCounted) -> bool:
		if str(run.get("state")) != "fight":
			return false
		var fight: RefCounted = run.get("fight")
		return float(fight.get("warn_left")) > 0.0 and str(fight.get("warn_kind")) == kind


func _run() -> void:
	var gif := false
	var perf := false
	var setas := false
	var gif_control := false
	var aula := false
	var aula_fotos := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg == "--gif":
			gif = true
		elif arg == "--aula-fotos":
			aula_fotos = true
		elif arg == "--aula":
			aula = true
		elif arg == "--dicas":
			only_dicas = true
		elif arg == "--gif-controle":
			gif_control = true
		elif arg == "--setas":
			setas = true
		elif arg == "--perf":
			perf = true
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
	var size := Vector2(DisplayServer.window_get_size())
	out = ProjectSettings.globalize_path("res://").path_join("../build/screenshots/pesca_v2/jogo/%dx%d" % [int(size.x), int(size.y)]).simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	if perf:
		await _perf()
	elif only_dicas:
		await _dica_shots()
	elif aula_fotos:
		await _lesson(false)
	elif aula:
		await _lesson(true)
	elif gif_control:
		await _gif_control()
	elif setas:
		await _setas()
	elif gif:
		await _gif()
	else:
		await _stills()
	await _close()
	quit(0)


func _stills() -> void:
	# Mirar, isca caindo, atrair no raso.
	await _open(10, "bamboo_rod", "bait_worm")
	_brain("")
	game.call("advance", 1.0)
	_run_of().call("press", 20.0)
	_run_of().call("drag", 30.0)
	game.call("advance", 0.5)
	await _shot("a1_mirar")
	_run_of().call("release")
	game.call("advance", 0.45)
	await _shot("a2_isca_caindo")
	_brain("medium")
	await _until(_state_is("lure"))
	game.call("advance", 2.0)
	await _shot("b1_atrair_raso")
	var interest := func(run: RefCounted) -> bool:
		var i := int(run.get("suitor"))
		return i >= 0 and str(run.get("state")) == "lure" and float((run.get("fish") as Array)[i].get("interest")) > 0.62
	await _moment("b4_interesse", 6, "bamboo_rod", "bait_worm", interest, 0.0)
	await _moment("b5_mordida", 6, "bamboo_rod", "bait_worm", _state_is("bite"), 0.22)
	await _moment("c1_fisgada", 6, "bamboo_rod", "bait_worm", func(run: RefCounted) -> bool: return str(run.get("state")) == "fight", 0.1)
	var meio := func(run: RefCounted) -> bool: return str(run.get("state")) == "lure" and float(run.get("lure").y) > 520.0
	await _moment("b2_atrair_meio", 10, "reel_rod", "bait_dough", meio, 0.3, "medium")
	var fundo := func(run: RefCounted) -> bool: return str(run.get("state")) == "lure" and float(run.get("lure").y) > 850.0
	await _moment("b3_atrair_fundo", 10, "angler_rod", "bait_lure", fundo, 0.3, "medium")
	var calm := func(run: RefCounted) -> bool:
		return str(run.get("state")) == "fight" and str(run.get("fight").get("mood")) == "calm" and float(run.get("fight").get("time")) > 2.0 and bool(run.get("holding"))
	await _moment("d1_briga_calma", 10, "reel_rod", "bait_dough", calm, 0.1)
	await _moment("d2_corrida_avisada", 10, "reel_rod", "bait_dough", _warn("run"), 0.15)
	await _moment("d3_corrida", 10, "reel_rod", "bait_dough", _fight_mood("run"), 0.6)
	var hot := func(run: RefCounted) -> bool:
		return str(run.get("state")) == "fight" and int(run.get("line").get("knots")) < int(run.get("line").get("knots_max")) and float(run.get("line").get("heat")) > 0.55
	await _moment("d4_linha_vermelha", 8, "reel_rod", "bait_dough", func(run: RefCounted) -> bool:
		return str(run.get("state")) == "fight" and float(run.get("line").get("heat")) > 0.86, 0.02, "holder")
	await _moment("d5_no_solta", 8, "reel_rod", "bait_dough", hot, 0.12, "holder")
	await _moment("d6_salto", 10, "reel_rod", "bait_dough", _fight_mood("jump"), 0.35)
	await _moment("d7_lodo", 10, "reel_rod", "bait_dough", _fight_mood("dive"), 0.5)
	await _moment("d8_preso", 8, "bamboo_rod", "bait_worm", _fight_mood("stuck"), 0.5, "good", 40)
	await _moment("d9_cansado", 8, "bamboo_rod", "bait_worm", _fight_mood("tired"), 0.5)
	if _want("e0_choque") or _want("n1_noite"):
		state.call("dev_week_hour", 21)
		await _moment("e0_choque", 10, "angler_rod", "bait_lure", _fight_mood("shock"), 0.3, "good", 24)
		await _moment("n1_noite", 10, "angler_rod", "bait_lure", func(run: RefCounted) -> bool:
			return str(run.get("state")) == "lure" and float(run.get("lure").y) > 260.0, 0.6, "medium")
		await _open(8, "bamboo_rod", "bait_worm")
		await _until(_state_is("lure"))
		game.call("advance", 1.5)
		await _shot("n2_noite_raso")
		state.call("dev_week_hour", 14)
	await _moment("e1_rede", 8, "bamboo_rod", "bait_worm", _state_is("net"), 0.5)
	await _moment("e2_na_rede", 8, "bamboo_rod", "bait_worm", _state_is("caught"), 0.3)
	await _card("f1_cartao_novo", true, "")
	await _card("f2_cartao_comum", false, "")
	await _card("f3_cartao_gigante", false, "giant")
	await _card("f4_geladeira_cheia", false, "full")
	await _card("f5_cartao_premios", false, "prizes")
	await _card("f6_cartao_lenda", false, "legend")
	await _moment("g1_escapou", 6, "bamboo_rod", "bait_worm", _state_is("escaped"), 0.8, "holder", 30)
	await _bench_shots()
	if _want("t"):
		await _lesson(false)
	if _want("w"):
		await _hint_shots()
	if _want("u") or _want("v"):
		await _meet_shots()
	if _want("i1"):
		await _open(10, "angler_rod", "bait_lure", "medium", "", "legend_relampago")
		await _until(_state_is("lure"))
		game.call("advance", 0.9)
		await _shot("i1_lendario")
	if _want("j"):
		# Menos animação, e o Almanaque aberto de dentro da lagoa.
		var still := Motion.reduced
		Motion.reduced = true
		await _open(6, "reel_rod", "bait_dough", "")
		game.call("advance", 1.2)
		await _shot("j1_menos_animacao")
		game.call("open_almanac")
		await _frames(30)
		await _shot("j2_almanaque")
		(load("res://scripts/ui/fish_almanac.gd") as GDScript).call("close")
		await _frames(4)
		await _shot("j3_de_volta")
		await _moment("j4_briga_menos_animacao", 8, "angler_rod", "bait_lure", _state_is("fight"), 2.0)
		Motion.reduced = still
	if _want("k"):
		# Setas dos dois lados com o dedo em cima: certo, errado e o dedo tapando a seta.
		for side: int in [1, -1]:
			var tag := "dir" if side > 0 else "esq"
			for attempt in 20:
				await _open(8, "reel_rod", "bait_dough", "good")
				if not await _until(func(run: RefCounted) -> bool:
						return str(run.get("state")) == "fight" and str(run.get("fight").get("mood")) == "run" \
								and int(run.get("fight").get("run_dir")) == -side and float(run.get("fight").get("warn_left")) <= 0.0 and float(run.get("fight").get("mood_left")) > 1.3, 70.0):
					continue
				_brain("")
				var finger: Control = game.get("hud")
				var tall := float(finger.size.y)
				_run_of().call("press", 0.0)
				game.call("advance", 0.02)
				finger.call("finger", Vector2(180.0, tall - 90.0), true)
				game.call("advance", 0.35)
				finger.call("finger", Vector2(180.0, tall - 90.0), true)
				await _shot("k1_seta_%s_espera" % tag)
				_run_of().call("drag", -side * 90.0)
				game.call("advance", 0.02)
				await _shot("k2_seta_%s_errado" % tag)
				_run_of().call("drag", side * 200.0)
				game.call("advance", 0.25)
				finger.call("finger", Vector2(180.0 + side * 90.0, tall - 90.0), true)
				await _shot("k3_seta_%s_certo" % tag)
				finger.call("finger", Vector2(180.0 + side * 140.0, tall - 140.0), true)
				game.call("advance", 0.02)
				await _shot("k4_seta_%s_dedo_em_cima" % tag)
				break


## Cartão do peixe: pesca de verdade e, para Gigante/geladeira, ajusta o resultado mostrado.
func _card(file: String, fresh: bool, kind: String) -> void:
	if not _want(file):
		return
	var fishing: RefCounted = state.get("fishing")
	if fresh:
		(fishing.get("records") as Dictionary).clear()
		(fishing.get("known") as Dictionary).clear()
	for attempt in 14:
		await _open(8, "bamboo_rod", "bait_worm", "good")
		if await _until(func(_r: RefCounted) -> bool: return str(game.get("phase")) == "card", 90.0):
			break
	if str(game.get("phase")) != "card":
		print("FALTOU ", file)
		return
	if kind != "":
		var data: Dictionary = (game.get("outcome") as Dictionary).duplicate(true)
		if kind == "giant":
			data.merge({"class": "giant", "class_index": 2, "record": true, "first": false, "previous_cm": float(data.cm) * 0.8, "paws": 3, "perfect": true, "qty": 2}, true)
		elif kind == "prizes":
			# Almanaque de um fundo completo e desafio do dia na mesma pescaria.
			data.merge({"almanac": ["raso"], "coins": 70, "xp": 10, "qty": 1, "first": true,
					"challenge": {"have": 3, "need": 3, "done_now": true}}, true)
		elif kind == "legend":
			data.merge({"legend": true, "fish": "legend_vovo", "cm": 98.0, "previous_cm": 0.0, "first": true, "record": true,
					"paws": 3, "perfect": true, "qty": 1, "xp": 80, "coins": 150, "class": "giant"}, true)
		else:
			data.merge({"full": "Geladeira cheia", "first": false}, true)
		game.set("outcome", data)
		game.call("_show_card")
	game.call("advance", 1.9)
	await _shot(file)


func _gif() -> void:
	var dir := out.path_join("../gif").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for attempt in 30:
		await _open(9, "angler_rod", "bait_lure", "good")
		var frames: Array[Image] = []
		var depth := 0.0
		var tail := 0
		var fought := 0
		while frames.size() < 400:
			var run := _run_of()
			for i in 6:
				game.call("advance", 1.0 / 60.0)
			_finger(run)
			await _frames(1)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.resize(300, int(300.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
			frames.append(image)
			var now := str(run.get("state"))
			if now == "fight":
				if fought == 0:
					var fish: Array = run.get("fish")
					depth = float((fish[int(run.get("hooked"))] as RefCounted).get("pos").y)
				fought += 1
			elif fought == 0:
				if frames.size() > 35:
					frames.pop_front()
			if str(game.get("phase")) == "card":
				tail += 1
				if tail > 14:
					break
			elif str(game.get("phase")) != "play" and str(game.get("phase")) != "landed":
				break
		print("tentativa %d: fundo %.0f, %d quadros" % [attempt, depth, frames.size()])
		if str(game.get("phase")) == "card" and depth > 800.0 and frames.size() > 140:
			var keep: Array[Image] = []
			keep.append_array(frames.slice(0, 110))
			keep.append_array(frames.slice(frames.size() - 30))
			for k in keep.size():
				keep[k].save_png(dir.path_join("f%04d.png" % k))
			print("gif frames ", keep.size(), " de ", frames.size())
			return
	print("FALTOU gif")


# --- Dica do peixe (ajustes 2): cartãozinho, medalhões e X ----------------------------------------------------------

## Grava o quadro sem avançar o motor (que refaria os estados forçados).
func _still(file: String) -> void:
	if game.get("phase") == "play" and _run_of().get("state") != "bite":
		game.call("_watch", 0.05)
	(game.get("stage") as Node).get("fx").call("tick", 0.6)  # respingos passageiros não ficam congelados na foto
	var stage: Node = game.get("stage")
	stage.call("render", 1.0, 0.0)
	stage.get("fx").call("queue_redraw")
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("shot ", file)


## Um peixe da água interessado na isca (o `_dica_peixe`), parado a meia distância dela.
func _interested(likes: String, hates: String, matching: bool, hating: bool) -> RefCounted:
	var run := _run_of()
	var fish: Array = run.get("fish")
	var chosen: RefCounted = null
	for one: RefCounted in fish:
		if one.get("present") and one.get("ok") and chosen == null:
			chosen = one
		else:
			one.set("interest", 0.0)
			one.set("hating", false)
			one.set("wrong_time", 0.0)
			one.set("state", "swim")
	var i := int(chosen.get("i"))
	run.set("suitor", i)
	var at := Vector2(float(run.get("lure").x) + 74.0, float(run.get("lure").y) + 26.0)
	chosen.set("pos", at)
	chosen.set("prev", at)
	chosen.set("dir", -1)
	chosen.set("state", "look")
	chosen.set("interest", 0.62)
	chosen.set("want", likes)
	chosen.set("hates", hates)
	chosen.set("matching", matching)
	chosen.set("hating", hating)
	return chosen


func _dica_shots() -> void:
	await _close()
	var fishing: RefCounted = state.get("fishing")
	(fishing.get("known") as Dictionary).clear()
	(fishing.get("records") as Dictionary).clear()
	(fishing.get("met") as Dictionary).clear()
	await _open(6, "bamboo_rod", "bait_worm", "good")
	await _until(func(run: RefCounted) -> bool: return str(run.get("state")) == "lure" and float(run.get("lure").y) > 60.0, 20.0)
	brain = null
	game.set("robot", Callable())
	_interested("hops", "still", false, false)
	await _still("a1_querendo")
	_interested("hops", "still", true, false)
	await _still("a2_certo")
	_interested("hops", "still", false, true)
	await _still("a3_detesta")
	# Os onze jeitos numa prancha, recortados em volta do cartão.
	var tiles: Array[Image] = []
	for likes: String in ["hops", "near_top", "slow_rise", "still_bottom", "drag_bottom", "still_plants", "still_rock",
			"still_wood", "fast_side", "flee", "still_then_pull"]:
		_interested(likes, "fast", false, false)
		var stage: Node = game.get("stage")
		stage.call("render", 1.0, 0.0)
		stage.get("fx").call("queue_redraw")
		await _frames(2)
		await RenderingServer.frame_post_draw
		var zone: Rect2 = stage.get("fx").get("_want_zone")
		var k := float(game.get("_k")) * root.get_texture().get_size().x / game.get_viewport_rect().size.x
		var box := Rect2i(Vector2i((zone.get_center() - Vector2(66, 48)) * k), Vector2i(Vector2(132, 96) * k))
		tiles.append(root.get_texture().get_image().get_region(box))
	var cell := tiles[0].get_size()
	var board := Image.create_empty(cell.x * 3, cell.y * 4, false, tiles[0].get_format())
	for i in tiles.size():
		board.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, cell), Vector2i((i % 3) * cell.x, (i / 3) * cell.y))
	board.save_png(out.path_join("a4_onze_gestos.png"))
	print("shot a4_onze_gestos")
	# Isca errada e vara errada.
	var run := _run_of()
	run.set("suitor", -1)
	var other: RefCounted = null
	for one: RefCounted in run.get("fish"):
		one.set("interest", 0.0)
		one.set("hating", false)
		one.set("state", "swim")
		if str(one.get("wrong")) != "" and (other == null or one.get("present")):
			other = one
	other.set("present", true)
	var at := Vector2(float(run.get("lure").x) - 80.0, float(run.get("lure").y) + 20.0)
	other.set("pos", at)
	other.set("prev", at)
	other.set("dir", 1)
	other.set("wrong", "bait")
	other.set("right_bait", "bait_dough")
	other.set("wrong_time", 1.0)
	await _still("a5_isca_errada")
	other.set("wrong", "rod")
	other.set("right_bait", "bait_lure")
	other.set("right_rod", "angler_rod")
	await _still("a6_vara_errada")
	# Na mira: X pequeno em quem não quer a isca; tocar abre a página dele no almanaque.
	await _open(6, "bamboo_rod", "bait_worm", "")
	for i in 90:
		game.call("advance", 1.0 / 60.0)
	var stage: Node = game.get("stage")
	var wrong: RefCounted = null
	for one: RefCounted in _run_of().get("fish"):
		var view: Node2D = stage.call("fish_view", int(one.get("i")))
		if view.visible and (root.get_node("Database").get("fishing")).fish.has(one.get("id")) and view.position.x > 40.0 and view.position.x < 320.0 \
				and (wrong == null or str(one.get("wrong")) != ""):
			wrong = one
	if wrong.get("wrong") == "":
		wrong.set("wrong", "bait")
		wrong.set("id", "fish_carp")
		wrong.set("right_bait", "bait_dough")
		(stage.call("fish_view", int(wrong.get("i"))) as Node).queue_redraw()
	await _still("a7_mira_x")
	(fishing.get("met") as Dictionary)[str(wrong.get("id"))] = {"seen": true, "tried": 1, "lost": 0, "why": ""}
	game.call("_open_fish_page", int(wrong.get("i")))
	await _frames(30)
	await _still("a8_pagina_do_peixe")
	(load("res://scripts/ui/fish_almanac.gd") as GDScript).call("close")
	await _frames(4)
	# Lugar marcado, beliscada ("Espere...") e mordida ("Puxe!").
	await _open(6, "bamboo_rod", "bait_worm", "good")
	await _until(func(run: RefCounted) -> bool: return str(run.get("state")) == "lure", 20.0)
	brain = null
	game.set("robot", Callable())
	var chosen := _interested("still_plants", "fast", false, false)
	chosen.set("likes", "still_plants")
	chosen.set("home", Vector2(-60.0, 180.0))
	_run_of().set("target_zone", _run_of().call("zone_of", chosen))
	chosen.set("zone", _run_of().get("target_zone"))
	_run_of().set("target_zone", _run_of().call("zone_of", chosen))
	await _still("a9_lugar_marcado")
	_run_of().set("target_zone", Rect2())
	chosen = _interested("hops", "still", true, false)
	chosen.set("sure", true)
	chosen.set("state", "nibble")
	_run_of().set("state", "nibble")
	await _still("b1_espere")
	chosen.set("state", "bite")
	_run_of().set("state", "bite")
	_run_of().set("bite_time", 0.9)
	(game.get("stage") as Node).get("fx").call("bite_on")
	(game.get("stage") as Node).get("fx").call("tick", 0.5)
	await _still("b2_puxe")
	# Raro e muito raro chegando pela borda.
	for tier: int in [2, 3]:
		await _open(6, "bamboo_rod", "bait_worm", "")
		for i in 40:
			game.call("advance", 1.0 / 60.0)
		var lagoon := _run_of()
		var fresh: RefCounted = null
		for one: RefCounted in lagoon.get("fish"):
			if not one.get("present") and fresh == null:
				fresh = one
		if fresh == null:
			fresh = (lagoon.get("fish") as Array)[0]
		fresh.set("rarity", tier)
		lagoon.call("_enter", fresh)
		for i in 100:
			game.call("advance", 1.0 / 60.0)
			if (game.get("_announced") as Dictionary).has(int(fresh.get("i"))):
				break
		print("anunciado ", (game.get("_announced") as Dictionary).has(int(fresh.get("i"))), " ", fresh.get("pos"), " ", fresh.get("present"), " ", fresh.get("state"))
		for i in 30:
			game.call("advance", 1.0 / 60.0)
		await _still("b%d_chegou_%s" % [tier + 1, "raro" if tier == 2 else "muito_raro"])
	# Selos: caixa da isca, almanaque (nunca visto e visto) e cartão.
	await _open(6, "bamboo_rod", "bait_worm", "")
	game.call("open_box", "bait")
	await _frames(30)
	await _still("b5_quem_pode_aparecer")
	game.call("close_box", false)
	var almanac := load("res://scripts/ui/fish_almanac.gd") as GDScript
	(fishing.get("met") as Dictionary).clear()
	game.call("open_almanac", "fish_piau")
	await _frames(30)
	await _still("b6_almanaque_nunca_visto")
	almanac.call("close")
	await _frames(4)
	(fishing.get("met") as Dictionary)["fish_mandi"] = {"seen": true, "tried": 1, "lost": 0, "why": ""}
	game.call("open_almanac", "fish_mandi")
	await _frames(30)
	await _still("b7_almanaque_visto")
	almanac.call("close")
	await _frames(4)
	await _card("b8_cartao", false, "")
	await _card("c1_cartao_grande", false, "giant")
	await _card("c2_cartao_cheio", false, "full")
	await _open(6, "bamboo_rod", "bait_worm", "")
	for kind: String in ["rod", "piece"]:
		game.call("open_box", kind)
		await _frames(30)
		await _still("c3_caixa_%s" % kind)
		game.call("close_box", false)
		await _frames(4)
	game.call("_show_confirm")
	await _frames(20)
	await _still("c4_confirma")
	game.call("keep_fishing")
	# Quem já fez a aula: o controle mudou.
	await _close()
	(state.get("progress").seen as Dictionary).erase("ui:lake_control_2")
	await _open(6, "bamboo_rod", "bait_worm", "")
	for i in 50:
		game.call("advance", 1.0 / 60.0)
	await _still("b9_mudou")
	await _close()


## Uma pescaria inteira: mirar, arrastar, pulinhos, beliscada, puxar, briga, rede e cartão.
func _gif_control() -> void:
	var dir := out.path_join("../gif_controle").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	var fishing: RefCounted = state.get("fishing")
	(fishing.get("records") as Dictionary).clear()
	(fishing.get("known") as Dictionary).clear()
	(state.get("progress").seen as Dictionary)["ui:lake_control_2"] = true  # sem a folha "Mudou!" no começo
	var fish: RefCounted = null
	for attempt in 30:
		await _open(2, "bamboo_rod", "bait_worm", "")
		fish = null
		for one: RefCounted in _run_of().get("fish"):
			if one.get("present") and one.get("ok") and str(one.get("likes")) == "hops":
				fish = one
		if fish != null:
			break
	if fish == null:
		print("FALTOU lambari")
		return
	var run := _run_of()
	var n := 0
	run.call("press", 0.0)
	run.call("move", (float(fish.get("pos").x) - 80.0 - float(run.get("aim_x"))) / 1.5, 0.0)
	n = await _clip(dir, n, 8, func(_i: int) -> void: pass)
	run.call("release")
	n = await _clip(dir, n, 18, func(_i: int) -> void: pass)
	run.call("press", 0.0)
	# Arrastar a isca até perto dele.
	n = await _clip(dir, n, 20, func(_i: int) -> void:
		var goal: Vector2 = fish.get("pos") + Vector2(-34.0, 0.0)
		var step := (goal - (run.get("lure") as Vector2)).limit_length(12.0) / 1.5
		run.call("move", step.x, step.y))
	# Pulinhos até fisgar; a beliscada aparece no caminho.
	var bitten := 0
	for k in 110:
		var now := str(run.get("state"))
		if now == "nibble" and bitten == 0:
			run.set("nibbles_left", 3)
			bitten = 1
		if now == "bite" or now == "fight":
			break
		n = await _clip(dir, n, 1, func(_i: int) -> void:
			if str(run.get("state")) == "lure":
				for j in 6:
					run.call("move", 0.0, -2.2 * cos(TAU * (k + j / 6.0) / 7.5))
					game.call("advance", 1.0 / 60.0), 0)
	n = await _clip(dir, n, 8, func(_i: int) -> void: pass)
	n = await _clip(dir, n, 4, func(_i: int) -> void: run.call("move", 0.0, -8.0))
	brain = bot.get("Brain").new("good", bot.get("SKILLS"), 3)
	game.set("robot", func(now_run: Object) -> void: brain.call("think", now_run))
	# A briga inteira, a rede e o cartão.
	var tail := 0
	while n < 600 and tail < 18:
		n = await _clip(dir, n, 1, func(_i: int) -> void: pass)
		if str(game.get("phase")) == "card":
			tail += 1
	print("gif frames ", n)


## `count` quadros de 0,1 s (se `steps` = 0 quem chama já andou o motor).
func _clip(dir: String, n: int, count: int, act: Callable, steps: int = 6) -> int:
	for i in count:
		act.call(i)
		for j in steps:
			game.call("advance", 1.0 / 60.0)
		_finger(_run_of())
		await _frames(1)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.resize(270, int(270.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
		image.save_png(dir.path_join("f%04d.png" % n))
		n += 1
	return n


# --- Aula da vovó, apresentação do peixe e dicas ---------------------------------------------------------------

var _down := false
var _at := Vector2(180, 620)


func _touch(at: Vector2, down: bool) -> void:
	_down = down
	_at = at
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = down
	event.position = at
	root.push_input(event, true)


func _hold(at := Vector2(180, 620)) -> void:
	if not _down:
		_touch(at, true)


func _lift() -> void:
	if _down:
		_touch(_at, false)


func _tap(at: Vector2) -> void:
	_lift()
	_touch(at, true)
	_touch(at, false)


func _drag(dx: float, dy: float = 0.0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	_at += Vector2(dx, dy)
	event.position = _at
	event.relative = Vector2(dx, dy)
	root.push_input(event, true)


## Joga a aula pelo toque, fotografando cada passo (`gif` = grava em velocidade real, em vez das fotos).
func _lesson(gif: bool) -> void:
	await _close()
	var fishing: RefCounted = state.get("fishing")
	(state.get("progress").seen as Dictionary).erase("lake_tip:personality")
	(fishing.get("known") as Dictionary).clear()
	(fishing.get("records") as Dictionary).clear()
	state.call("dev_lake_ready", 1, "bamboo_rod", "bait_worm", "", "")
	fishing.set("tutorial", {"step": 0, "done": false})
	(fishing.get("pieces") as Array).clear()
	state.call("give_piece", "tiny_hook")
	game = (load(GAME) as GDScript).call("open", main, {"manual": true})
	await _frames(2)
	var guide: Node = game.get("guide")
	var dir := out.path_join("../gif_tutorial").simplify_path()
	if gif:
		DirAccess.make_dir_recursive_absolute(dir)
		for file: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file))
	var last := ""
	var age := 0
	var count := 0
	var number := 0
	var beat := 0
	for i in 60 * 110:
		if not bool(guide.get("active")):
			break
		var step := str(guide.get("phase"))
		var run := _run_of()
		var now := str(run.get("state"))
		if step != last:
			last = step
			age = 0
		age += 1
		beat += 1
		if not gif and step != "" and age == 45:
			number += 1
			await _frames(2)
			await _shot("t%02d_%s" % [number, step])
		if bool(guide.call("_tap_step")):
			_lift()
			if age > 110:
				_tap(Vector2(14, 420))
		elif age < 50 and step != "" and step not in ["pull", "net"]:
			pass  # tempo de ler o balão
		else:
			match step:
				"aim":
					if age == 50:
						_touch(Vector2(180, 560), true)
					elif age < 90:
						_drag(1.0)
					else:
						_lift()
				"drag", "hops":
					_hold()
					var up := -1.0 if (age / 20) % 2 == 0 else 1.0
					_drag((3.0 if (age / 60) % 2 == 0 else -3.0) if step == "drag" else 0.0, up * 1.6)
				"haul", "reel":
					_hold()
				"release", "heat":
					_lift()
				"bite":
					_tap(Vector2(180, 620))
				"pull":
					if age > 60:
						_hold()
						var side := int(guide.call("_side", run))
						if side != 0 and float((run.get("fight") as RefCounted).get("lean")) * side > -0.9:
							_drag(-side * 6.0)
				"net":
					if bool(run.call("in_net")):
						_tap(Vector2(180, 620))
				_:
					if now == "fight":
						var fight: RefCounted = run.get("fight")
						if str(fight.get("mood")) in ["dive", "jump", "shock"] or float((run.get("line") as RefCounted).get("heat")) > 0.8:
							_lift()
						else:
							_hold()
					else:
						_lift()
		game.call("advance", 1.0 / 60.0)
		if i % 6 == 0:
			await _frames(1)
			if gif:
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				image.resize(240, int(240.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
				image.save_png(dir.path_join("f%04d.png" % count))
				count += 1
	print("aula: fim, ativo=", guide.get("active"), " quadros=", count)


## As dicas antes de pegar: etiqueta do avistamento, gesto ao lado do "?", motivo da fuga e a página.
func _hint_shots() -> void:
	await _close()
	var fishing: RefCounted = state.get("fishing")
	var known: Dictionary = (fishing.get("known") as Dictionary).duplicate()
	var records: Dictionary = (fishing.get("records") as Dictionary).duplicate()
	(fishing.get("known") as Dictionary).clear()
	(fishing.get("records") as Dictionary).clear()
	(fishing.get("met") as Dictionary).clear()
	await _open(6, "bamboo_rod", "bait_worm", "")
	for i in 72:
		game.call("advance", 1.0 / 60.0)
	await _shot("w1_avistou")
	for i in 120:
		game.call("advance", 1.0 / 60.0)
	# Gesto cinza, verde e vermelho ao lado do "?".
	var want := {"w3_gesto_cinza": [false, false], "w4_gesto_verde": [true, false], "w5_gesto_vermelho": [false, true]}
	for file: String in want:
		await _open(6, "bamboo_rod", "bait_worm", "good")
		if await _until(func(run: RefCounted) -> bool:
				var i := int(run.get("suitor"))
				return str(run.get("state")) == "lure" and i >= 0 and float((run.get("fish") as Array)[i].get("interest")) > 0.45, 40.0):
			var one: RefCounted = (_run_of().get("fish") as Array)[int(_run_of().get("suitor"))]
			one.set("matching", want[file][0])
			one.set("hating", want[file][1])
			one.set("curious", not want[file][0])
			(game.get("stage") as Node).call("render", 1.0, 0.0)
			(game.get("stage") as Node).get("fx").call("queue_redraw")
			if _want(file):  # sem avançar o motor, que refaria os estados
				await _frames(2)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join(file + ".png"))
				print("shot ", file)
	# Escapou: o motivo e o "Ver dica".
	(game.get("hud") as Node).call("say_dog", "Ele correu e você foi junto: puxe para o lado contrário", "fish_lambari")
	await _open(6, "bamboo_rod", "bait_worm", "")
	(game.get("hud") as Node).call("say_dog", "Ele correu e você foi junto: puxe para o lado contrário", "fish_lambari")
	game.call("advance", 0.5)
	await _shot("w6_escapou_dica")
	# Faixa com a linha reforçada.
	await _close()
	(state.get("progress").seen as Dictionary).erase("lake_tip:reinforce")
	(fishing.get("met") as Dictionary)["fish_lambari"] = {"seen": true, "tried": 2, "lost": 2, "why": "side"}
	await _open(6, "bamboo_rod", "bait_worm", "medium")
	var guide: Node = game.get("guide")
	guide.call("hooked", "fish_lambari", 1, false, 2)
	game.call("advance", 0.4)
	await _shot("w7_linha_reforcada")
	# A página: nunca visto, visto, tentado e escapou.
	await _close()
	(fishing.get("met") as Dictionary).clear()
	await _open(6, "bamboo_rod", "bait_worm", "")
	var almanac := load("res://scripts/ui/fish_almanac.gd") as GDScript
	var pages := {"w8_pagina_nunca": {}, "w9_pagina_visto": {"seen": true, "tried": 0, "lost": 0, "why": ""},
			"wa_pagina_tentado": {"seen": true, "tried": 1, "lost": 0, "why": ""},
			"wb_pagina_escapou": {"seen": true, "tried": 2, "lost": 2, "why": "side"}}
	for file: String in pages:
		(fishing.get("met") as Dictionary).clear()
		if not (pages[file] as Dictionary).is_empty():
			(fishing.get("met") as Dictionary)["fish_cara"] = pages[file]
		game.call("open_almanac", "fish_cara")
		await _frames(30)
		await _shot(file)
		almanac.call("close")
		await _frames(4)
	await _close()
	(fishing.get("met") as Dictionary).clear()
	fishing.set("known", known)
	fishing.set("records", records)


## Primeiro encontro (faixa), peixe já conhecido (nome pequeno) e cada dica de golpe.
func _meet_shots() -> void:
	await _close()
	(state.get("fishing").get("known") as Dictionary).clear()
	(state.get("fishing").get("records") as Dictionary).clear()
	await _open(8, "reel_rod", "bait_dough", "medium")
	if await _until(_state_is("fight")):
		await _frames(2)
		for i in 30:
			game.call("advance", 1.0 / 60.0)
		await _shot("u1_primeiro_encontro")
	var guide: Node = game.get("guide")
	guide.set("_banner", {})
	guide.set("_small", "Carpa, a mandona")
	guide.set("_small_left", 1.0)
	game.call("advance", 0.05)
	await _shot("u2_ja_conhece")
	guide.set("_small_left", 0.0)
	_brain("")
	var keys: Array = (guide.get_script() as GDScript).get_script_constant_map().TIPS.keys()
	for key: String in keys:
		guide.set("tip", key)
		guide.set("_since", 0.4)
		(guide as Node).call("tick", 0.0)
		await _shot("v_dica_" + key)
	guide.set("tip", "")


## Bancadinha com e sem isca, as três folhas (em uso, trancados, sugestão) e "Quem pode aparecer" mudando.
func _bench_shots() -> void:
	if not _want("h"):
		return
	var lake := load(GAME) as GDScript
	var fishing: RefCounted = state.get("fishing")
	var inventory: RefCounted = state.get("inventory")
	# Começo: só o bambu, nada de ajuda.
	await _fresh(["bamboo_rod"], "bamboo_rod", "bait_worm", [], "")
	await _shot("h0_bancada")
	for kind: String in ["rod", "bait", "piece"]:
		game.call("open_box", kind)
		await _shot("h1_folha_%s_trancada" % kind)
		game.call("close_box", false)
	# Tudo aberto, com sugestão para o Mandi.
	await _fresh(["bamboo_rod", "reel_rod", "angler_rod"], "angler_rod", "bait_lure", ["sinker", "glow", "float"], "")
	lake.set("interest", "fish_mandi")
	game.call("advance", 0.1)
	await _shot("h2_bancada_sugestao")
	for kind: String in ["rod", "bait", "piece"]:
		game.call("open_box", kind)
		await _shot("h3_folha_%s_sugestao" % kind)
		game.call("close_box", false)
	# Quem pode aparecer: antes e no meio da troca (a folha leva meio segundo para fechar).
	game.call("open_box", "bait")
	await _shot("h4_quem_antes")
	game.set("manual", false)
	(game.find_child("Bait_bait_worm", true, false) as BaseButton).pressed.emit()
	await create_timer(0.22).timeout
	await _shot("h5_quem_mudando")
	await create_timer(0.6).timeout
	game.set("manual", true)
	# O "Usar" da página do almanaque.
	await _fresh(["bamboo_rod", "reel_rod", "angler_rod"], "angler_rod", "bait_lure", ["sinker"], "")
	game.call("open_almanac", "fish_mandi")
	await _frames(30)
	await _shot("h8_almanaque_usar")
	var book: Node = (load("res://scripts/ui/fish_almanac.gd") as GDScript).call("current")
	book.call("use_kit", "fish_mandi", Vector2(59, 270))
	await _frames(8)
	await _shot("h9_almanaque_pronto")
	(load("res://scripts/ui/fish_almanac.gd") as GDScript).call("close")
	lake.set("interest", "")
	# Sem isca.
	await _fresh(["bamboo_rod"], "bamboo_rod", "bait_worm", [], "bait_worm")
	await _shot("h6_sem_isca_folha")
	game.call("close_box", false)
	game.call("advance", 0.4)
	await _shot("h7_sem_isca_bancada")
	await _close()
	fishing.set("piece", "")
	inventory.call("add", "bait_worm", 20)


func _fresh(rods: Array, rod: String, bait: String, pieces: Array, empty: String) -> void:
	await _close()
	var fishing: RefCounted = state.get("fishing")
	var inventory: RefCounted = state.get("inventory")
	(fishing.get("rods") as Array).clear()
	(fishing.get("pieces") as Array).clear()
	for id: String in rods:
		state.call("give_rod", id)
	for id: String in pieces:
		state.call("give_piece", id)
	state.call("dev_lake_ready", 6, rod, bait, "", "")
	for id: String in ["bait_worm", "bait_dough", "bait_lure"]:
		if id != bait:
			inventory.call("add", id, maxi(0, 3 - int(inventory.call("count", id))))
	if empty != "":
		inventory.call("remove", empty, inventory.call("count", empty))
	game = (load(GAME) as GDScript).call("open", main, {"manual": true})
	await _frames(2)
	game.call("advance", 1.0)


## 8 s das setas em velocidade real: a briga a partir da primeira corrida.
func _setas() -> void:
	var dir := out.path_join("../gif_setas").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for attempt in 20:
		await _open(8, "reel_rod", "bait_dough", "medium")
		if not await _until(func(run: RefCounted) -> bool:
				return str(run.get("state")) == "fight" and str(run.get("fight").get("warn_kind")) == "run" \
						and float(run.get("fight").get("warn_left")) > 0.0, 70.0):
			continue
		var count := 0
		while count < 80 and str(_run_of().get("state")) == "fight":
			for i in 6:
				game.call("advance", 1.0 / 60.0)
			_finger(_run_of())
			await _frames(1)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.resize(300, int(300.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
			image.save_png(dir.path_join("f%04d.png" % count))
			count += 1
		if count >= 70:
			print("setas frames ", count)
			return
	print("FALTOU setas")


## Tempo de cada quadro (ms), sem vsync, com o jogo correndo sozinho e o robô jogando.
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var times := {"atrair": [] as Array[float], "briga": [] as Array[float]}
	for round_index in 6:
		await _close()
		state.call("cancel_lake")
		state.call("dev_lake_ready", 8, "reel_rod", "bait_dough", "", "")
		game = (load(GAME) as GDScript).call("open", main, {})
		await create_timer(0.8).timeout
		_brain("good")
		var last := Time.get_ticks_usec()
		var guard := 0
		while guard < 20000 and str(game.get("phase")) == "play":
			await process_frame
			guard += 1
			var now := Time.get_ticks_usec()
			var kind := str(_run_of().get("state"))
			if kind == "lure" or kind == "nibble":
				(times.atrair as Array).append((now - last) / 1000.0)
			elif kind == "fight":
				(times.briga as Array).append((now - last) / 1000.0)
			last = now
		if (times.briga as Array).size() > 3000:
			break
	for key: String in times:
		var list: Array = times[key]
		if list.is_empty():
			continue
		list.sort()
		var total := 0.0
		for value: float in list:
			total += value
		print("PERF %s: %d quadros, media %.2f ms, p95 %.2f ms, max %.2f ms" % [key, list.size(), total / list.size(),
				list[int(list.size() * 0.95)], list[list.size() - 1]])
