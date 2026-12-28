extends SceneTree
## Andar liso (docs/plans/isometrico/01_ANDAR.md): caminho arredondado dentro do chão, movimento com aceleração e freio,
## lado sem piscar, ninguém parado na frente de móvel de uso e toque no móvel com personagem passando.
## Rodar: powershell -ExecutionPolicy Bypass -File tools\run_godot_test.ps1 walk_engine_test

const SQUASH := 0.58

var failures := 0
var state: Node
var events: Node
var main: Node
var room: Control
var _screen_requests: Array[StringName] = []
var _sheet_requests := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150, true, false, true).timeout.connect(func() -> void:
		push_error("Andar: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 40:
			push_error("Andar: " + message)


func _run() -> void:
	seed(20261224)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_unlock_everything")
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	_quiet()

	var farm := await _enter("farm")
	_check_paths(farm, 120, "Sítio", 0.08)
	_check_cost(farm)
	var house := await _enter("house")
	room = house
	_check_paths(house, 200, "Casa")
	_check_mover(house)
	_check_facing(house)
	_check_rest(house)
	await _check_taps(house)
	await _check_stove(house)

	print("WALK ENGINE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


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


func _random_point(view: Control) -> Vector2:
	var walkable: Array = view.get("_walkable")
	var nav: AStarGrid2D = view.get("_nav")
	return nav.get_point_position(walkable.pick_random())


func _free(view: Control, point: Vector2) -> bool:
	var nav: AStarGrid2D = view.get("_nav")
	var cell := Vector2i((point / 8.0).floor())
	return nav.is_in_boundsv(cell) and not nav.is_point_solid(cell)


# 1) caminhos ----------------------------------------------------------------

## `limit`: parte dos caminhos que pode ter uma virada mais fechada. No Sítio é maior: o chão tem passagens estreitas
## entre as peças (quintal, silo, frente da casa) e a curva ali cabe em poucos passos.
func _check_paths(view: Control, pairs: int, tag: String, limit: float = 0.05) -> void:
	var sharp := 0
	var total := 0
	var longer := 0
	var worst_turn := 0.0
	for i in pairs:
		var from := _random_point(view)
		var to := _random_point(view)
		var raw: PackedVector2Array = view.call("find_path", from, to)
		var path: PackedVector2Array = view.call("walk_path", from, to)
		if raw.size() < 2 or from.distance_to(to) < 4.0:
			continue
		total += 1
		check(path.size() >= 2, tag + ": sem caminho liso")
		if path.size() < 2:
			continue
		check(path[0].distance_to(from) <= 1.0, tag + ": começa longe do ponto de partida")
		check(path[path.size() - 1].distance_to(raw[raw.size() - 1]) <= 0.01, tag + ": destino diferente de find_path")
		var ratio := WalkPath.length(path) / maxf(WalkPath.length(raw), 1.0)
		if ratio > 1.02:
			longer += 1
		var has_sharp := false
		var previous := Vector2.ZERO
		for k in path.size():
			check(_free(view, path[k]), "%s: amostra em célula bloqueada %s" % [tag, str(path[k])])
			if k == 0:
				continue
			var step := path[k] - path[k - 1]
			check(step.length() <= 3.5, "%s: amostras distantes (%.2f)" % [tag, step.length()])
			if step.length() < 1.0:
				continue
			if previous != Vector2.ZERO:
				var turn := rad_to_deg(absf(previous.angle_to(step)))
				worst_turn = maxf(worst_turn, turn)
				if turn > 14.0:
					has_sharp = true
			previous = step
		if has_sharp:
			sharp += 1
	print("ANDAR %s: %d caminhos, %d com quina viva (%.1f%%), %d mais longos que 1,02×, maior virada %.0f°" % [tag, total, sharp, 100.0 * sharp / maxi(total, 1), longer, worst_turn])
	check(longer == 0, "%s: %d caminhos mais longos que find_path × 1,02" % [tag, longer])
	check(sharp <= total * limit, "%s: %d de %d caminhos com quina viva" % [tag, sharp, total])


func _check_cost(view: Control) -> void:
	var longest := 0.0
	var pair: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	for i in 200:
		var from := _random_point(view)
		var to := _random_point(view)
		var length := WalkPath.length(view.call("find_path", from, to))
		if length > longest:
			longest = length
			pair = [from, to]
	var best := INF
	for i in 5:
		var t0 := Time.get_ticks_usec()
		view.call("walk_path", pair[0], pair[1])
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
	print("ANDAR Sítio: maior caminho %.0f px, walk_path %.2f ms" % [longest, best])
	check(best <= 4.0, "walk_path no maior caminho do Sítio: %.2f ms" % best)
	var dog: Node = view.get("_dog")
	var mover: WalkMover = dog.get("mover")
	mover.halt()
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		dog.call("_process", 0.016)
	var idle := (Time.get_ticks_usec() - t0) / 1000.0 / 1000.0
	print("ANDAR: _process parado %.4f ms" % idle)
	check(idle <= 0.03, "_process parado caro: %.4f ms" % idle)


# 2) movimento ---------------------------------------------------------------

func _check_mover(view: Control) -> void:
	for dt: float in [1.0 / 60.0, 1.0 / 30.0]:
		var worst := 0.0
		for i in 40:
			var path: PackedVector2Array = view.call("walk_path", _random_point(view), _random_point(view))
			if path.size() < 2:
				continue
			var mover := WalkMover.new()
			mover.start(path, 60.0, SQUASH)
			var last := 0.0
			var frames := 0
			while mover.active() and frames < 4000:
				var before := mover.travelled
				mover.advance(dt)
				frames += 1
				worst = maxf(worst, absf(mover.speed() - last) / 60.0)
				last = mover.speed()
				check(mover.travelled >= before and mover.travelled <= mover.path_length() + 0.01, "passou do ponto")
			check(not mover.active() and mover.position.distance_to(path[path.size() - 1]) <= 1.0, "não chegou ao fim (dt %.3f)" % dt)
			check(mover.speed() == 0.0, "chegou sem parar")
		print("ANDAR movimento dt 1/%d: maior degrau %.1f%% do cruzeiro por quadro" % [roundi(1.0 / dt), worst * 100.0])
		if dt < 0.02:
			check(worst <= 0.12, "velocidade com degrau de %.1f%%" % (worst * 100.0))
	var speeds: Array[float] = []
	for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var line := PackedVector2Array([Vector2.ZERO])
		for k in range(1, 121):
			line.append(direction * 3.0 * k)
		var mover := WalkMover.new()
		mover.start(line, 60.0, SQUASH)
		for i in 90:
			mover.advance(1.0 / 60.0)
		speeds.append(mover.velocity.length())
	check(absf(speeds[1] / speeds[0] - SQUASH) < 0.02, "vertical ÷ horizontal = %.3f (esperado %.2f)" % [speeds[1] / speeds[0], SQUASH])


# 3) lado --------------------------------------------------------------------

func _check_facing(view: Control) -> void:
	var frames := 0
	var wrong := 0
	var bounced := 0
	for i in 100:
		var path: PackedVector2Array = view.call("walk_path", _random_point(view), _random_point(view))
		if path.size() < 2:
			continue
		var mover := WalkMover.new()
		mover.start(path, 60.0, SQUASH)
		var time := 0.0
		var changes: Array = [[0.0, mover.facing]]
		while mover.active() and time < 60.0:
			var before := mover.position
			mover.advance(1.0 / 60.0)
			time += 1.0 / 60.0
			if mover.facing != changes[-1][1]:
				if changes.size() > 1 and mover.facing == changes[-2][1] and time - float(changes[-1][0]) < 0.149:
					bounced += 1
				changes.append([time, mover.facing])
			var delta := mover.position - before
			if delta.length() < 0.05:
				continue
			var direction := Vector2(delta.x, delta.y / SQUASH).normalized()
			var text := String(mover.facing)
			frames += 1
			if (absf(direction.x) > 0.18 and (direction.x > 0.0) != (text[1] == "e")) or (absf(direction.y) > 0.14 and (direction.y > 0.0) != (text[0] == "s")):
				wrong += 1
	print("ANDAR lado: %d quadros, %.1f%% virado errado, %d piscadas" % [frames, 100.0 * wrong / maxi(frames, 1), bounced])
	check(bounced == 0, "%d trocas de lado que voltaram em menos de 0,15 s" % bounced)
	check(wrong < frames * 0.05, "%.1f%% dos quadros virado errado" % (100.0 * wrong / maxi(frames, 1)))


# 4) descanso ----------------------------------------------------------------

## Conta própria (não usa a do motor): fração do desenho do móvel coberta pelo corpo do Tiro parado na frente.
func _cover(view: Control, sprite: Sprite2D, point: Vector2) -> float:
	var body := Rect2(point.x - 23.0, point.y - 62.0, 46.0, 62.0)
	var drawing := Rect2(sprite.position + sprite.offset * sprite.scale, sprite.texture.get_size() * sprite.scale)
	var area := Rect2(drawing.position + drawing.size * 0.1, drawing.size * 0.8)
	var front := drawing.end.y
	for data: Dictionary in view.get("_room").objects:
		if str(data.id) == str(sprite.name) and data.has("footprint"):
			var poly := PackedVector2Array()
			for p: Array in data.footprint:
				poly.append(Vector2(p[0], p[1]))
			front = view.call("_front_y", poly, point.x)
	if point.y <= front or not body.intersects(area):
		return 0.0
	return body.intersection(area).get_area() / area.get_area()


func _check_rest(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	var lais: Node2D = view.call("npc_node", "lais")
	check(dog != null and lais != null, "Casa sem Tiro ou Laís")
	var covered := 0
	var on_lais := 0
	for i in 300:
		var point: Vector2 = view.call("rest_point", dog)
		check(_free(view, point), "rest_point em célula bloqueada")
		for id: String in ["stove", "fridge", "blender", "chest"]:
			var sprite := view.find_child(id, true, false) as Sprite2D
			if _cover(view, sprite, point) > 0.12:
				covered += 1
		var mover: WalkMover = lais.get("mover")
		var spot := mover.goal if mover.active() else lais.position
		if absf(spot.x - point.x) < 52.0 and absf(spot.y - point.y) / SQUASH < 40.0:
			on_lais += 1
	print("ANDAR descanso: 300 sorteios, %d cobrindo móvel, %d em cima da Laís" % [covered, on_lais])
	check(covered == 0, "%d descansos na frente de móvel de uso" % covered)
	check(on_lais == 0, "%d descansos em cima da Laís" % on_lais)


# 5) fogão -------------------------------------------------------------------

func _check_stove(view: Control) -> void:
	var dog: Node2D = view.get("_dog")
	var lais: Node2D = view.call("npc_node", "lais")
	lais.set_process(true)
	dog.set_process(true)
	state.get("dog").sleeping = false
	var stove := view.find_child("stove", true, false) as Sprite2D
	var mover: WalkMover = dog.get("mover")
	Engine.time_scale = 6.0
	var doing := func() -> String: return str(dog.get("_action"))
	(dog.get("mover") as WalkMover).halt()
	dog.position = view.call("nearest_floor_point", Vector2(300, 560))
	var approach: Vector2 = view.call("nearest_floor_point", stove.get_meta("approach"))
	view.call("_on_world_activity", &"collect", "stove", -1)
	# Chega ao ponto do fogão e late: a reação é essa.
	var waited := 0.0
	while (mover.active() or dog.position.distance_to(approach) > 12.0) and waited < 30.0:
		await process_frame
		waited += get_root().get_process_delta_time()
	while doing.call() != "bark" and waited < 30.0:
		await process_frame
		waited += get_root().get_process_delta_time()
	check(waited < 30.0, "o Tiro não reagiu à coleta")
	# Acabou de reagir: sai dali em até 1,2 s (não fica cochilando onde pegou a comida).
	var reacting := 0.0
	while doing.call() == "bark" and reacting < 6.0:
		await process_frame
		reacting += get_root().get_process_delta_time()
	var leaving := 0.0
	while not mover.active() and leaving < 8.0:
		await process_frame
		leaving += get_root().get_process_delta_time()
	print("ANDAR fogão: começou a sair %.1f s de jogo depois da reação" % leaving)
	check(leaving <= 1.2, "ficou %.1f s na frente do fogão depois de reagir" % leaving)
	var after := 0.0
	while _cover(view, stove, dog.position) > 0.12 and after < 8.0:
		await process_frame
		after += get_root().get_process_delta_time()
	print("ANDAR fogão: saiu da frente %.1f s de jogo depois de começar a reação" % after)
	check(after <= 6.0, "continuou na frente do fogão %.1f s depois da reação" % after)
	var life := 0.0
	var parked := 0.0
	while life < 60.0:
		await process_frame
		var delta := get_root().get_process_delta_time()
		life += delta
		if not mover.active() and _cover(view, stove, dog.position) > 0.12:
			parked += delta
	Engine.time_scale = 1.0
	print("ANDAR fogão: %.1f s de vida, %.2f s parado na frente" % [life, parked])
	check(parked == 0.0, "parado na frente do fogão por %.2f s" % parked)


# 6) toque -------------------------------------------------------------------

## Primeiro ponto do desenho opaco de `sprite` (e, com `actor`, também dentro do toque dele).
func _on_sprite(sprite: Sprite2D, actor: Node2D = null) -> Vector2:
	var rect := Rect2(sprite.position + sprite.offset * sprite.scale, sprite.texture.get_size() * sprite.scale)
	for y in range(int(rect.end.y), int(rect.position.y), -3):
		for x in range(int(rect.position.x), int(rect.end.x), 3):
			var point := Vector2(x, y)
			if _opaque(sprite, point) and (actor == null or (actor.call("hit_test", point) and not (actor.has_method("balloon_hit") and actor.call("balloon_hit", point)))):
				return point
	return Vector2.INF


func _opaque(sprite: Sprite2D, point: Vector2) -> bool:
	var local := (point - sprite.position) / sprite.scale
	return sprite.get_rect().has_point(local) and sprite.is_pixel_opaque(local)


func _tap(view: Control, point: Vector2, prepare := Callable()) -> String:
	_screen_requests.clear()
	_sheet_requests = 0
	main.call("show_screen", &"map")  # um toque anterior pode ter ido para a tela do Tiro
	events.sheet_close_requested.emit()
	view.call("close_tray")
	await create_timer(0.35).timeout
	if prepare.is_valid():
		prepare.call()  # selo: a troca de tela refaz o selo de verdade, então vale na hora do toque
	view.call("_handle_tap", point)
	await process_frame
	if not _screen_requests.is_empty():
		return "tiro"
	if main.find_child("CookPanel", true, false) != null:
		return "fogao"
	var talk := main.find_child("MissionTalk", true, false)  # a conversa nova não é mais uma folha (missões novas)
	if talk != null:
		talk.queue_free()
		return "conversa"
	return "painel" if _sheet_requests > 0 else "nada"


func _check_taps(view: Control) -> void:
	events.screen_requested.connect(func(screen: StringName) -> void: _screen_requests.append(screen))
	events.sheet_requested.connect(func(_title: String, _content: Control) -> void: _sheet_requests += 1)
	var dog: Node2D = view.get("_dog")
	var lais: Node2D = view.call("npc_node", "lais")
	var stove := view.find_child("stove", true, false) as Sprite2D
	dog.set_process(false)
	lais.set_process(false)
	(dog.get("mover") as WalkMover).halt()
	lais.position = Vector2(420, 470)
	# O fogão é onde a sala o puser: tudo relativo ao desenho dele.
	var front := stove.position + Vector2(0.0, 6.0)
	dog.position = front
	var on_stove := _on_sprite(stove, dog)
	check(on_stove != Vector2.INF, "sem ponto do fogão sob o Tiro")
	var got := await _tap(view, on_stove)
	check(got == "fogao", "toque no fogão com o Tiro na frente abriu '%s'" % got)
	var balloon: Node2D = dog.get("_balloon")
	balloon.visible = true
	var lift: Vector2 = ((balloon.get_parent() as Node2D).position + balloon.position) * dog.scale
	var over := _on_sprite(stove)
	dog.position = over - lift
	var bubble := dog.position + lift
	got = await _tap(view, bubble)
	check(got == "tiro", "toque no balão sobre o fogão abriu '%s'" % got)
	balloon.visible = false
	dog.position = Vector2(300, 640)
	lais.position = front
	var at := _on_sprite(stove, lais)
	check(at != Vector2.INF, "Laís deveria cobrir o fogão")
	got = await _tap(view, at, lais.call.bind("_set_badge", "new"))
	check(got != "fogao" and got != "tiro" and got != "nada", "toque na Laís com selo abriu '%s'" % got)
	got = await _tap(view, at, lais.call.bind("_set_badge", ""))
	check(got == "fogao", "Laís sem selo na frente do fogão: abriu '%s'" % got)
	events.sheet_close_requested.emit()
	view.call("close_tray")
	main.call("show_screen", &"map")
	lais.position = Vector2(420, 470)
	await create_timer(0.4).timeout
