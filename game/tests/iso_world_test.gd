extends SceneTree
## Bonecos ilustrados na Casa (docs/plans/isometrico/03_CASA.md §3): quem desenha, corpo por fase, pata plantada,
## balão e toque, fogão livre, gestos da Laís, visita e custo.
## Rodar: powershell -ExecutionPolicy Bypass -File tools\run_godot_test.ps1 iso_world_test

const STEP := 1.0 / 60.0
const PHASES := {"newborn": ["puppy", 58.0], "puppy": ["puppy", 64.0], "teething": ["puppy", 70.0],
	"explorer": ["young", 75.0], "young": ["mocinho", 80.0], "adult": ["adult", 84.0]}
const STANCE := 0.58

var failures := 0
var state: Node
var events: Node
var main: Node
var _sheets := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150, true, false, true).timeout.connect(func() -> void:
		push_error("Bonecos: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 40:
			push_error("Bonecos: " + message)


var _from := 0


func _run() -> void:
	_from = Time.get_ticks_msec()
	seed(20261224)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_unlock_everything")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	_quiet()

	_mark("abrir o jogo")
	var village := await _enter("village")
	_check_sprites(village)
	_mark("Vila")
	var house := await _enter("house")
	_mark("Casa")
	_check_figures(house)
	await _check_phases(house)
	_check_feet(house)
	_check_crown(house)
	_check_cost(house)
	_mark("medidas")
	await _check_stove(house)
	_mark("fogão")
	await _check_gestures(house)
	await _check_turning(house)
	_mark("gestos")
	_check_head(house)
	await _check_visit(house)

	print("BONECOS duração: %.0f s depois de abrir o jogo" % ((Time.get_ticks_msec() - _from) / 1000.0))
	print("ISO WORLD TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _mark(what: String) -> void:
	print("BONECOS tempo %s: %.1f s" % [what, (Time.get_ticks_msec() - _from) / 1000.0])


func _quiet() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	main.set("_photo_queue", [] as Array[String])
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	state.call("_mark_all_seen")
	events.sheet_close_requested.emit()


func _enter(world: String) -> Control:
	main.call("_on_world_requested", world, "")
	main.call("show_screen", &"map")
	await create_timer(0.6).timeout
	_quiet()
	await create_timer(0.2).timeout
	return main.find_child("World_" + world, true, false) as Control


func _has_sprite(actor: Node) -> bool:
	return actor.get_children().any(func(child: Node) -> bool: return child is AnimatedSprite2D)


func _script_name(figure: Object) -> String:
	return "" if figure == null else str((figure.get_script() as Script).resource_path.get_file())


# 1) quem desenha -------------------------------------------------------------

func _check_sprites(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	check(dog.get("_figure") == null and _has_sprite(dog), "Vila: o Tiro segue em sprite")
	for npc: Node2D in view.get("_npcs"):
		check(npc.get("_figure") == null and _has_sprite(npc), "Vila: personagem segue em sprite")
	check(dog.call("body_size").is_equal_approx(Vector2(46, 62) * dog.scale.x / 1.35), "Vila: body_size do sprite")


func _check_figures(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	var lais: Node2D = view.call("npc_node", "lais")
	check(_script_name(dog.get("_figure")) == "iso_figure.gd" and not _has_sprite(dog), "Casa: o Tiro é boneco")
	check(_script_name(lais.get("_figure")) == "iso_person.gd" and not _has_sprite(lais), "Casa: a Laís é desenhada quadro a quadro")
	check(lais.get("_figure").get("body_name") == "lais", "corpo da Laís")
	check(is_equal_approx(lais.call("body_size").y, 122.0), "altura da Laís %s" % str(lais.call("body_size")))


# 2) fases --------------------------------------------------------------------

func _check_phases(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	for phase: String in PHASES:
		state.call("dev_set_phase", phase)
		await process_frame
		var figure: Node2D = dog.get("_figure")
		var expected: Array = PHASES[phase]
		var tall: float = figure.call("height") * dog.scale.y
		check(figure.get("body_name") == expected[0], "%s: corpo %s" % [phase, figure.get("body_name")])
		# O filhote é desenhado quadro a quadro (iso_pet_test cuida dele); as outras fases seguem em peças.
		var drawer := "iso_pet.gd" if expected[0] == "puppy" else "iso_figure.gd"
		check(_script_name(figure) == drawer, "%s: desenhado por %s" % [phase, _script_name(figure)])
		check(absf(tall - expected[1]) < 0.01 and absf(dog.call("body_size").y - expected[1]) < 0.01, "%s: altura %.1f" % [phase, tall])
	_quiet()


# 3) pata plantada -------------------------------------------------------------

## Maior escorregão (unidades de sala) de uma pata em apoio, andando em linha na direção dada, em cruzeiro.
## `raw` = passa a distância sem dividir pela escala (o erro que o teste precisa pegar).
func _slip(view: Control, dog: Node2D, way: Vector2, raw: bool) -> float:
	var mover: WalkMover = dog.get("mover")
	var figure: Node2D = dog.get("_figure")
	var from := Vector2(500, 560)
	mover.halt()
	dog.position = from
	mover.position = from
	var step := Vector2(way.x, way.y * view.call("floor_squash")).normalized()
	var path := PackedVector2Array()
	for i in 201:
		path.append(from + step * 3.0 * i)
	mover.start(path, 55.0, view.call("floor_squash"))
	var worst := 0.0
	var planted := {}
	for i in 420:
		dog.call("_process", STEP)
		if raw:
			figure.call("walk", mover.facing, mover.heading, mover.travelled, mover.ratio)
		figure.call("advance", STEP)
		if i < 90 or mover.ratio < 0.99:
			planted.clear()
			continue
		for leg: String in figure.call("leg_names"):
			var cycle: float = figure.call("leg_cycle", leg)
			if cycle >= STANCE - 0.02 or cycle < 0.02:
				planted.erase(leg)
				continue
			var foot: Vector2 = dog.position + (figure.position + (figure.call("foot_offset", leg) as Vector2)) * dog.scale
			if raw:
				foot = dog.position + (figure.position + (figure.call("foot_offset", leg) as Vector2)) * dog.scale
			if not planted.has(leg):
				planted[leg] = foot
			worst = maxf(worst, foot.distance_to(planted[leg]))
	mover.halt()
	return worst


func _check_feet(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	# Só os corpos feitos de peças têm pata para conferir; o filhote quadro a quadro fica no iso_pet_test.
	for phase: String in ["explorer", "adult"]:
		state.call("dev_set_phase", phase)
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var slip := _slip(view, dog, way, false)
			var wrong := _slip(view, dog, way, true)
			print("BONECOS pata %s %s: escorrega %.3f (sem dividir pela escala %.2f)" % [phase, str(way), slip, wrong])
			check(slip < 1.0, "%s: pata escorrega %.2f em %s" % [phase, slip, str(way)])
			check(wrong > 1.0, "%s: o teste não pega o erro de escala (%.2f)" % [phase, wrong])
	_quiet()


# 4) balão, toque e medidas ----------------------------------------------------

func _settle_pose(dog: Node2D, action: String) -> void:
	dog.call("_play", action, "south")
	var figure: Node2D = dog.get("_figure")
	for i in 90:
		figure.call("advance", STEP)
		dog.call("_follow_crown", STEP)


func _check_crown(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	var figure: Node2D = dog.get("_figure")
	var balloon: Node2D = dog.get("_balloon")
	var crown: Node2D = balloon.get_parent()
	check(crown.name == "Crown", "o balão fica preso à cabeça")
	(dog.get("mover") as WalkMover).halt()
	dog.position = Vector2(500, 600)
	var tops := {}
	for action: String in ["idle", "sit", "lie", "sleep"]:
		_settle_pose(dog, action)
		var top: float = figure.call("head_top").y
		tops[action] = top
		check(crown.position.distance_to(figure.position + figure.call("head_top")) < 1.0, action + ": balão segue a cabeça")
		check(crown.position.y + balloon.position.y < top, action + ": balão acima da cabeça")
		var tall: float = dog.position.y - dog.call("head_point").y
		check(tall > 15.0 and tall < dog.call("body_size").y * 1.45, "%s: head_point a %.0f" % [action, tall])
		balloon.visible = true
		check(dog.call("balloon_hit", dog.position + (crown.position + balloon.position) * dog.scale), action + ": toque no balão")
		balloon.visible = false
		var body: Vector2 = dog.call("body_size")
		check(dog.call("hit_test", dog.position + Vector2(0, -body.y * 0.4)), action + ": toque no corpo")
		check(not dog.call("hit_test", dog.position + Vector2(body.x / 2.0 + 14.0, -body.y * 0.4)), action + ": toque ao lado")
	print("BONECOS cabeça: em pé %.1f, sentado %.1f, deitado %.1f, dormindo %.1f" % [tops.idle, tops.sit, tops.lie, tops.sleep])
	check(tops.lie > tops.idle + 4.0, "deitado o balão desce")
	_settle_pose(dog, "idle")


# 8) custo ---------------------------------------------------------------------

func _check_cost(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	var lais: Node2D = view.call("npc_node", "lais")
	var walkers: Array[Node2D] = [dog, lais]
	for i in 2:
		var mover: WalkMover = walkers[i].get("mover")
		var from := Vector2(200, 560 + 60 * i)
		walkers[i].position = from
		mover.halt()
		mover.position = from
		mover.start(PackedVector2Array([from, from + Vector2(3000, 0)]), 55.0, view.call("floor_squash"))
	# Menor lote curto (como no iso_figure_test): o PC divide o processador com outras coisas.
	var each := INF
	for batch in 30:
		var start := Time.get_ticks_usec()
		for frame in 30:
			for actor in walkers:
				actor.call("_process", STEP)
				actor.get("_figure").call("advance", STEP)
		each = minf(each, (Time.get_ticks_usec() - start) / 30000.0)
	print("BONECOS custo: Tiro + Laís andando %.3f ms por quadro" % each)
	check(each <= 0.35, "custo por quadro %.3f ms" % each)
	for actor in walkers:
		(actor.get("mover") as WalkMover).halt()


# 5) fogão ---------------------------------------------------------------------

func _covered(view: Control, sprite: Sprite2D, dog: Node2D) -> float:
	var size: Vector2 = dog.call("body_size")
	var body := Rect2(dog.position.x - size.x / 2.0, dog.position.y - size.y, size.x, size.y)
	var drawing := Rect2(sprite.position + sprite.offset * sprite.scale, sprite.texture.get_size() * sprite.scale)
	var area := drawing.grow_individual(-drawing.size.x * 0.1, -drawing.size.y * 0.1, -drawing.size.x * 0.1, -drawing.size.y * 0.1)
	if not body.intersects(area) or dog.position.y <= view.call("_front_y", sprite.get_meta("footprint"), dog.position.x):
		return 0.0
	return body.intersection(area).get_area() / area.get_area()


func _check_stove(view: Control) -> void:
	state.call("dev_set_phase", "adult")
	_quiet()
	var dog: Node2D = view.get("_dog")
	var lais: Node2D = view.call("npc_node", "lais")
	var stove := view.find_child("stove", true, false) as Sprite2D
	var mover: WalkMover = dog.get("mover")
	state.get("dog").sleeping = false
	mover.halt()
	dog.position = view.call("nearest_floor_point", Vector2(300, 560))
	Engine.time_scale = 6.0
	var approach: Vector2 = view.call("nearest_floor_point", stove.get_meta("approach"))
	view.call("_on_world_activity", &"collect", "stove", -1)
	var waited := 0.0
	while dog.get("_action") != "bark" and waited < 30.0:
		await process_frame
		waited += root.get_process_delta_time()
	check(waited < 30.0 and dog.position.distance_to(approach) <= 14.0, "o Tiro não reagiu no fogão")
	while (dog.get("_action") == "bark" or mover.active() or _covered(view, stove, dog) > 0.12) and waited < 45.0:
		await process_frame
		waited += root.get_process_delta_time()
	Engine.time_scale = 1.0
	print("BONECOS fogão: cobre %.0f%% depois de cozinhar" % (100.0 * _covered(view, stove, dog)))
	check(_covered(view, stove, dog) <= 0.12, "parado, o Tiro tapa o fogão")

	dog.set_process(false)
	lais.set_process(false)
	mover.halt()
	lais.position = Vector2(560, 640)
	dog.position = stove.position + Vector2(0.0, 6.0)
	var on_stove := Vector2.INF
	var drawing := Rect2(stove.position + stove.offset * stove.scale, stove.texture.get_size() * stove.scale)
	for y in range(int(drawing.end.y), int(drawing.position.y), -3):
		for x in range(int(drawing.position.x), int(drawing.end.x), 3):
			var point := Vector2(x, y)
			var local := (point - stove.position) / stove.scale
			if on_stove == Vector2.INF and dog.call("hit_test", point) and not dog.call("balloon_hit", point) \
					and stove.get_rect().has_point(local) and stove.is_pixel_opaque(local):
				on_stove = point
	check(on_stove != Vector2.INF, "sem ponto de toque sobre o fogão")
	main.call("show_screen", &"map")
	await create_timer(0.3).timeout
	view.call("_handle_tap", on_stove)
	await process_frame
	check(main.find_child("CookPanel", true, false) != null, "toque no fogão com o Tiro na frente abre a Cozinha")
	_quiet()
	var panel := main.find_child("CookPanel", true, false)
	if panel != null:
		panel.call("close")
	await create_timer(0.4).timeout
	main.call("show_screen", &"map")
	dog.set_process(true)
	lais.set_process(true)


# 6) gestos da Laís ------------------------------------------------------------

## Avança os dois com passo fixo (sem esperar tempo real) até `done` ou `limit` segundos de jogo.
func _drive(actors: Array, limit: float, done: Callable) -> bool:
	var time := 0.0
	var real := Time.get_ticks_msec() + int(limit * 1000.0)  # o "cérebro" conta o tempo real
	while time < limit or Time.get_ticks_msec() < real:
		if done.call():
			return true
		await process_frame
		for actor: Node2D in actors:
			for i in 6:
				actor.call("_process", STEP)
				actor.get("_figure").call("advance", STEP)
		time += 6 * STEP
	return done.call()


func _check_gestures(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	var lais: Node2D = view.call("npc_node", "lais")
	Motion.reduced = false
	state.get("dog").sleeping = false
	var actors := [dog, lais]
	for actor: Node2D in actors:
		actor.set_process(false)
		actor.get("_figure").set("auto_advance", false)
		(actor.get("mover") as WalkMover).halt()
	lais.set("_gesture", "")
	lais.set("_caressing", false)
	lais.set("_caress_rest", 0.0)
	await _drive(actors, 2.0, func() -> bool: return not dog.get("_reacting"))
	dog.set("_reaction", {})
	dog.position = view.call("nearest_floor_point", Vector2(520, 640))
	lais.position = view.call("nearest_floor_point", dog.position + Vector2(-190, -20))
	var stats: Dictionary = state.get("progress").stats.duplicate(true)
	var coins: int = state.get("coins")
	check(lais.call("go_caress"), "a Laís chama o Tiro")
	check(dog.call("is_waiting_caress"), "o Tiro espera")
	check(not lais.call("go_caress"), "um carinho por vez")
	check(await _drive(actors, 8.0, func() -> bool: return lais.get("_gesture") == "crouch"), "a Laís chega e agacha")
	var gap := lais.position.distance_to(dog.position)
	print("BONECOS carinho: agacha a %.0f un." % gap)
	check(gap <= 60.0 and absf(lais.position.x - dog.position.x) > 25.0, "ao lado dele (%.0f)" % gap)
	check(str(dog.get("_action")) == "sit" and dog.find_child("Heart", true, false) != null, "ele senta e solta o coração")
	await create_timer(0.35).timeout
	check((dog.get("_balloon") as Node2D).modulate.a < 0.05, "o balão do pedido some no carinho")
	check(await _drive(actors, 6.0, func() -> bool: return not lais.get("_caressing")), "o carinho termina")
	await _drive(actors, 3.0, func() -> bool: return not dog.get("_reacting"))
	await create_timer(0.35).timeout
	check((dog.get("_balloon") as Node2D).modulate.a > 0.95, "e volta depois")
	check(lais.get("_gesture") == "" and lais.get("_figure").call("current_pose") == "", "a Laís levanta")
	check(state.get("progress").stats == stats and state.get("coins") == coins, "o carinho não conta nada")
	check(not lais.call("go_caress"), "não repete antes de 40 s")

	# Uma reação no meio cancela: ela desiste sem travar.
	Engine.time_scale = 4.0
	await _drive(actors, 8.0, func() -> bool: return not dog.get("_reacting"))
	Engine.time_scale = 1.0
	lais.set("_caress_rest", 0.0)
	(dog.get("mover") as WalkMover).halt()
	dog.position = view.call("nearest_floor_point", Vector2(520, 640))
	lais.position = view.call("nearest_floor_point", dog.position + Vector2(-190, -20))
	check(lais.call("go_caress"), "chama de novo")
	await _drive(actors, 0.5, func() -> bool: return false)
	dog.call("react_at", &"happy", dog.position)
	check(await _drive(actors, 6.0, func() -> bool: return not lais.get("_caressing")) and lais.get("_gesture") != "crouch", "a reação cancela o carinho")

	(lais.get("mover") as WalkMover).halt()
	lais.set("_gesture", "")
	state.call("talk_to", "lais")
	check(lais.get("_figure").call("current_pose") == "wave", "tocada, a Laís acena (%s)" % lais.get("_gesture"))
	stats = state.get("progress").stats.duplicate(true)
	coins = state.get("coins")
	check(await _drive(actors, 3.0, func() -> bool: return lais.get("_gesture") == ""), "o aceno termina")
	check(lais.get("_figure").call("current_pose") != "wave", "volta a ficar em pé")
	check(state.get("progress").stats == stats and state.get("coins") == coins, "o aceno não conta nada")
	for actor: Node2D in actors:
		actor.set_process(true)
		actor.get("_figure").set("auto_advance", true)
	_quiet()


## Ela vira no lugar antes de sair andando, chega andando para onde está virada e, parada, nunca fica de costas.
func _check_turning(view: Control) -> void:
	var lais: Node2D = view.call("npc_node", "lais")
	var figure: Node2D = lais.get("_figure")
	var mover: WalkMover = lais.get("mover")
	lais.set_process(false)
	figure.set("auto_advance", false)
	mover.halt()
	lais.set("_gesture", "")
	lais.set("_caress_rest", 1000.0)  # sem carinho no meio
	var from: Vector2 = view.call("nearest_floor_point", Vector2(430, 680))
	for way: Vector2 in [Vector2(-0.4, -1.0), Vector2(1.0, -0.2), Vector2(0.2, 1.0), Vector2(-1.0, 0.1)]:
		lais.position = from
		var to: Vector2 = view.call("nearest_floor_point", from + way.normalized() * 110.0)
		# De costas para onde vai.
		mover.call("face_towards", to, from)
		lais.call("_play", "idle", "south")
		for i in 90:
			figure.call("advance", STEP)
		lais.call("_go_to", to)
		check(mover.active(), "sem caminho até %s" % str(to))
		var turning := 0
		var worst := 0.0
		var time := 0.0
		while mover.active() and time < 12.0:
			lais.call("_process", STEP)
			figure.call("advance", STEP)
			time += STEP
			var off := absf(wrapf(float(figure.get("_yaw")) - rad_to_deg(atan2(mover.heading.x, mover.heading.y)), -180.0, 180.0))
			if lais.position.distance_to(from) < 0.01:
				turning += 1
			elif mover.active():
				worst = maxf(worst, off)
		print("BONECOS virada: %.2f s parada antes de sair, andou %.0f° torta" % [turning * STEP, worst])
		check(turning > 6 and turning * STEP < 0.7, "virou em %.2f s antes de sair" % (turning * STEP))
		check(worst < 30.0, "saiu andando %.0f° torta" % worst)
		check(lais.position.distance_to(to) < 1.0, "não chegou")
		await process_frame  # o _go_to termina
		lais.call("_process", STEP)
		for i in 70:
			figure.call("advance", STEP)
		check(absf(figure.get("_yaw")) <= 45.0, "parou de costas ou de lado (%.0f°)" % figure.get("_yaw"))
	lais.set("_caress_rest", 0.0)
	lais.set_process(true)
	figure.set("auto_advance", true)


# 9) pulinho, latido, cavada, cabeça e chapéu -----------------------------------

func _pose(figure: Node2D, action: String, facing: StringName) -> void:
	if action == "stand":
		figure.call("stand", facing)
	else:
		figure.call("pose", action, facing)
	for i in 40:
		figure.call("advance", STEP)


func _check_head(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	var figure: Node2D = dog.get("_figure")
	figure.set("auto_advance", false)
	dog.set_process(false)
	# Os corpos feitos de peças (o filhote quadro a quadro tem a conferência da cabeça no iso_pet_test).
	for phase: String in ["explorer", "adult"]:
		state.call("dev_set_phase", phase)
		figure = dog.get("_figure")
		figure.set("auto_advance", false)
		var tall: float = figure.call("height")
		figure.set("_tilt_in", 1000.0)  # sem a inclinação sorteada da cabeça no meio da medida
		figure.set("_tilt_time", 0.0)
		for action: String in ["stand", "sit", "lie"]:
			_pose(figure, action, &"se")
			var right: Vector2 = figure.call("head_top")
			var skull: Vector2 = figure.call("head_skull")
			_pose(figure, action, &"sw")
			var left: Vector2 = figure.call("head_top")
			check(absf(right.x + left.x) < 2.0, "%s %s: cabeça não espelha (%.1f %.1f)" % [phase, action, right.x, left.x])
			check(skull.y >= right.y - 1.0 and skull.y - right.y < tall * 0.45 and absf(right.x) < tall * 0.5, "%s %s: cabeça %s %s" % [phase, action, right, skull])
		_pose(figure, "stand", &"se")
		var before: float = figure.call("head_top").y
		figure.call("set_lift", 10.0)
		figure.call("advance", 0.0)
		check(absf(before - figure.call("head_top").y - 10.0) < 0.5, phase + ": set_lift sobe o corpo")
		check(figure.position == Vector2.ZERO, "o nó (e a sombra) não sai do chão")
		figure.call("set_lift", 0.0)
		for entry: Array in [["bark", "stand"], ["dig", "sniff"]]:
			for reduced: bool in [false, true]:
				Motion.reduced = reduced
				_pose(figure, entry[1], &"se")
				var rest: Vector2 = figure.call("head_top")
				figure.call("react", entry[0])
				var moved := 0.0
				for i in 45:
					figure.call("advance", STEP)
					moved = maxf(moved, rest.distance_to(figure.call("head_top")))
				if reduced:
					check(moved < 1.5, "%s %s: com menos animação não mexe (%.1f)" % [phase, entry[0], moved])
				else:
					check(moved > 1.5, "%s %s não se vê (%.1f)" % [phase, entry[0], moved])
				for i in 60:
					figure.call("advance", STEP)
		Motion.reduced = false
	var friend: Node2D = load("res://scripts/world/iso_friend.gd").new()
	view.add_child(friend)
	friend.call("setup", "pipoca", 1)
	var low: float = friend.call("head_top").y
	friend.call("set_lift", 8.0)
	check(absf(low - friend.call("head_top").y - 8.0) < 0.5, "IsoFriend: set_lift")
	friend.free()
	var hat: Sprite2D = dog.get("_party_hat")
	check(hat.texture.resource_path.ends_with("hat_party.png"), "chapéu ilustrado no boneco")
	figure.set("auto_advance", true)
	dog.set_process(true)
	_quiet()


# 7) visita --------------------------------------------------------------------

func _check_visit(view: Control) -> void:
	var entry: Dictionary = state.get("friend_state").call("entry", "pipoca")
	state.get("friend_state").get("friends")["pipoca"] = entry
	entry.visit_pending = true
	entry.visit_gift = {"coins": 9, "items": {}}
	state.call("_changed")
	await create_timer(0.4).timeout
	_quiet()
	var friend: Node2D = null
	for npc: Node2D in view.get("_npcs"):
		if npc.get("friend_id") == "pipoca":
			friend = npc
	check(friend != null and _script_name(friend.get("_figure")) == "iso_friend.gd" and not _has_sprite(friend), "visita usa IsoFriend")
	if friend == null:
		return
	check(is_equal_approx(friend.call("body_size").y, 68.0), "altura da Pipoca %s" % str(friend.call("body_size")))
	(view.get("_dog") as Node2D).set_process(false)
	(view.get("_dog") as Node2D).position = Vector2(800, 600)
	(view.call("npc_node", "lais") as Node2D).position = Vector2(200, 640)
	friend.set_process(false)
	(friend.get("mover") as WalkMover).halt()
	friend.position = Vector2(500, 660)
	var coins: int = state.get("coins")
	view.call("_handle_tap", friend.position + Vector2(0, -30))
	await process_frame
	check(state.get("coins") == coins + 9 and not state.get("friend_state").call("entry", "pipoca").visit_pending, "o toque recebe o presente")
