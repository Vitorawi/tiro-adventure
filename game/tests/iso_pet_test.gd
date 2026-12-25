extends SceneTree
## Tiro bebê desenhado quadro a quadro (docs/plans/isometrico/05_TIRO_BEBE.md): dados completos, passo que acompanha o
## chão, oito direções com espelho, troca de vista sem piscar, parada, giro, vida parado, gestos e o `DogWorld` usando
## o boneco na Casa e no Sítio.
## Rodar: powershell -ExecutionPolicy Bypass -File tools\run_godot_test.ps1 iso_pet_test

const STEP := 1.0 / 60.0

var failures := 0
var pet_script: GDScript
var travelled := 0.0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(170, true, false, true).timeout.connect(func() -> void:
		push_error("Tiro bebê: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 40:
			push_error("Tiro bebê: " + message)


func _run() -> void:
	Motion.reduced = false
	pet_script = load("res://scripts/world/iso_pet.gd")
	check(pet_script.call("has_pet", "puppy"), "sem dados do bebê")
	check(not pet_script.call("has_pet", "adult"), "adulto ainda não tem quadros")
	var info: Dictionary = pet_script.call("pet_data").bodies.puppy
	_check_data(info)
	_check_walk(info)
	_check_views()
	_check_stop_and_turn()
	_check_corners()
	_check_idle()
	_check_poses(info)
	_check_reduced()
	_check_head()
	await _check_rooms()
	print("ISO PET TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _make() -> Node2D:
	var pet: Node2D = pet_script.new()
	pet.set("auto_advance", false)
	root.add_child(pet)
	pet.call("setup", "puppy", 7)
	return pet


static func _way(degrees: float) -> Vector2:
	return Vector2(sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees)))


func _walk(pet: Node2D, way: Vector2, distance: float) -> void:
	travelled += distance
	pet.call("walk", &"se", way, travelled, 1.0)
	pet.call("advance", STEP)


func _wait(pet: Node2D, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		pet.call("advance", STEP)


func _state(pet: Node2D) -> Dictionary:
	return pet.call("pet_state")


func _frame_ok(item: Dictionary, size: Vector2, tall: float, label: String) -> void:
	var r: Array = item.rect
	check(r[0] >= 0 and r[1] >= 0 and r[0] + r[2] <= size.x and r[1] + r[3] <= size.y, label + ": recorte fora do atlas")
	check(r[2] > tall * 0.4 and r[3] > tall * 0.3, label + ": recorte pequeno demais")
	# O chão fica dentro do desenho (com folga para as patas da frente) e a cabeça acima dele.
	check(float(item.at[1]) < 0.0 and float(item.at[1]) + float(r[3]) > -tall * 0.02, label + ": desenho longe do chão")
	check(float(item.at[0]) < 0.0 and float(item.at[0]) + float(r[2]) > 0.0, label + ": origem fora do desenho")
	check(float(item.head[1]) < -tall * 0.25 and float(item.head[1]) > -tall * 1.2, label + ": ponto da cabeça fora do corpo")


func _check_data(info: Dictionary) -> void:
	var texture: Texture2D = load(str(info.atlas))
	check(texture != null, "atlas não carrega")
	if texture == null:
		return
	var size := Vector2(texture.get_size())
	var tall := float(info.height_px)
	check(size.x <= 2048 and size.y <= 4096, "atlas grande demais: %s" % size)
	check(float(info.stride) > 0.3 and float(info.stride) < 0.8, "passada estranha")
	for view: String in ["s", "se", "e", "ne", "n"]:
		check(info.views.has(view), "falta a vista " + view)
		if not info.views.has(view):
			continue
		var item: Dictionary = info.views[view]
		check((item.walk as Array).size() >= 12, "%s: andar com poucos quadros" % view)
		check(float(item.offset) >= 0.0 and float(item.offset) < 1.0 / (item.walk as Array).size() + 0.001, view + ": fase do primeiro quadro")
		_frame_ok(item.stand, size, tall, view + " parado")
		check(absf(float(item.stand.at[1]) + tall) < tall * 0.12, "%s: parado com altura diferente da de pé" % view)
		for index in (item.walk as Array).size():
			_frame_ok(item.walk[index], size, tall, "%s andar %d" % [view, index])
	var seen := {}
	for item: Dictionary in info.turn:
		seen[int(item.yaw)] = true
		_frame_ok(item, size, tall, "giro %d" % int(item.yaw))
	for yaw: int in [15, 30, 60, 75, 105, 120, 150, 165]:
		check(seen.has(yaw), "falta o giro de %d graus" % yaw)
	for clip: String in ["wag", "blink", "bark", "sit", "lie", "sleep", "sniff", "dig"]:
		check(info.clips.has(clip), "falta o gesto " + clip)
		if not info.clips.has(clip):
			continue
		var source: Dictionary = info.clips[clip]
		check(not (source.frames as Array).is_empty(), clip + ": sem quadros")
		for index in (source.frames as Array).size():
			_frame_ok(source.frames[index], size, tall, "%s %d" % [clip, index])
		for index in (source.get("enter", []) as Array).size():
			_frame_ok(source.enter[index], size, tall, "%s entrada %d" % [clip, index])
	for clip: String in ["sit", "lie", "sleep", "sniff", "dig"]:
		if info.clips.has(clip):
			check(not (info.clips[clip].get("enter", []) as Array).is_empty(), clip + ": sem entrada")


## O passo acompanha o chão: um ciclo inteiro a cada passada, todos os quadros na ordem, sem pular nem voltar.
func _check_walk(info: Dictionary) -> void:
	for degrees: float in [0.0, 45.0, 90.0, 135.0, 180.0, -45.0, -90.0, -135.0]:
		var pet := _make()
		pet.call("set_height", 64.0)
		var pace: float = pet.call("stride")
		check(absf(pace - 64.0 * float(info.stride)) < 0.01, "passada não segue a altura")
		var seen := {}
		var order: Array[Rect2] = []
		var way := _way(degrees)
		for i in 60:
			_walk(pet, way, 0.0)  # gira até o rumo antes de contar os quadros
		for i in 400:
			_walk(pet, way, pace / 200.0)
			var rect: Rect2 = _state(pet).rect
			if order.is_empty() or order[order.size() - 1] != rect:
				order.append(rect)
			seen[rect] = true
		var view := ["s", "se", "e", "ne", "n"][roundi(absf(degrees) / 45.0)] as String
		var count := (info.views[view].walk as Array).size()
		check(seen.size() == count, "%d graus: mostrou %d de %d quadros" % [int(degrees), seen.size(), count])
		check(order.size() >= count * 2 - 1 and order.size() <= count * 2 + 2, "%d graus: %d trocas em dois ciclos (esperava %d)" % [int(degrees), order.size(), count * 2])
		check(bool(_state(pet).mirror) == (degrees < 0.0), "%d graus: espelho errado" % int(degrees))
		check(int(_state(pet).act) == 1, "%d graus: não está andando" % int(degrees))
		# O passo segue a distância: um décimo da passada, um décimo do ciclo.
		var before: float = _state(pet).cycle
		for i in 20:
			_walk(pet, way, pace * 0.005)
		check(absf(fposmod(float(_state(pet).cycle) - before, 1.0) - 0.1) < 0.001, "%d graus: fase não segue a distância" % int(degrees))
		pet.free()
	# Correndo, o passo não dispara: no máximo 2,2 ciclos por segundo (a passada estica).
	var runner := _make()
	runner.call("set_height", 40.0)
	var turns := 0.0
	_walk(runner, _way(90.0), 0.0)  # sai andando (a fase começa no quadro de descanso)
	var last: float = _state(runner).cycle
	for i in 120:
		_walk(runner, _way(90.0), 110.0 * STEP)
		var now: float = _state(runner).cycle
		turns += fposmod(now - last, 1.0)
		last = now
	check(turns > 4.0 and turns < 4.5, "correndo: %.2f ciclos em 2 s (esperava 4,4)" % turns)
	runner.free()


## Virando aos poucos, a vista troca na ordem, com folga (não fica piscando no limite) e sempre com passagem.
func _check_views() -> void:
	var pet := _make()
	var lanes: Array[int] = []
	var fades := 0
	for i in 60:
		_walk(pet, _way(0.0), 0.0)  # começa de frente
	for i in 720:
		var degrees := lerpf(0.0, 180.0, i / 719.0)
		_walk(pet, _way(degrees), 0.6)
		var state := _state(pet)
		if lanes.is_empty() or lanes[lanes.size() - 1] != int(state.lane):
			lanes.append(int(state.lane))
			if lanes.size() > 1:
				fades += 1 if bool(state.fading) else 0
	check(lanes == [0, 1, 2, 3, 4], "vistas fora de ordem girando de frente para trás: %s" % [lanes])
	check(fades == 4, "troca de vista sem passagem (%d de 4)" % fades)
	# No limite entre duas vistas, com o rumo tremendo, não troca a toda hora.
	var changes := 0
	var last := -1
	for i in 60:
		_walk(pet, _way(64.0), 0.6)  # chega ao limite antes de contar
	for i in 240:
		_walk(pet, _way(66.0 + (2.0 if i % 2 == 0 else -2.0)), 0.6)
		var lane := int(_state(pet).lane)
		if last != -1 and lane != last:
			changes += 1
		last = lane
	check(changes <= 1, "vista piscando no limite (%d trocas)" % changes)
	# Para o outro lado, espelha (menos de frente e de costas).
	for degrees: float in [-20.0, -60.0, -100.0, -140.0, -170.0]:
		for i in 60:
			_walk(pet, _way(degrees), 0.6)
		var state := _state(pet)
		check(bool(state.flip) == (int(state.lane) > 0 and int(state.lane) < 4), "%d graus: espelho" % int(degrees))
	pet.free()


func _check_stop_and_turn() -> void:
	var pet := _make()
	# Andando de lado e parando com pedido de frente: espera um instante e vira para a diagonal da frente.
	for i in 60:
		_walk(pet, _way(90.0), 0.8)
	pet.call("stand", &"se")
	pet.call("advance", STEP)
	check(is_equal_approx(float(_state(pet).turned), 90.0), "parou e já virou")
	check(bool(_state(pet).fading), "parar sem passagem")
	var rects := {}
	for i in 90:
		pet.call("advance", STEP)
		rects[_state(pet).rect] = true
	check(is_equal_approx(float(_state(pet).turned), 45.0), "não virou para a frente depois de parar (%.0f)" % float(_state(pet).turned))
	check(rects.size() >= 4, "giro sem desenhos intermediários (%d)" % rects.size())
	# Pedido novo com ele parado: vira na hora, pelo lado mais curto, passando pela frente.
	pet.call("stand", &"sw")
	var crossed := false
	for i in 40:
		pet.call("advance", STEP)
		crossed = crossed or absf(float(_state(pet).turned)) < 8.0
	check(is_equal_approx(float(_state(pet).turned), -45.0) and crossed, "não virou de se para sw pela frente")
	check(bool(_state(pet).mirror), "sw sem espelho")
	# De costas, parado: fica como parou até a sala pedir a frente.
	for i in 60:
		_walk(pet, _way(180.0), 0.8)
	pet.call("stand", &"ne")
	_wait(pet, 1.0)
	check(is_equal_approx(float(_state(pet).turned), 180.0), "de costas virou sozinho")
	pet.call("stand", &"se")
	_wait(pet, 1.0)
	check(is_equal_approx(float(_state(pet).turned), 45.0), "a sala pediu a frente e ele não virou")
	# Sai andando de um quadro de descanso e alterna a pata que sai primeiro.
	var first: Array[float] = []
	for round in 2:
		_walk(pet, _way(45.0), 0.0)
		first.append(float(_state(pet).cycle))
		for i in 30:
			_walk(pet, _way(45.0), 0.8)
		pet.call("stand", &"se")
		_wait(pet, 0.2)
	check(absf(fposmod(first[1] - first[0], 1.0) - 0.5) < 0.001, "não alterna a pata que sai primeiro")
	pet.free()


## Quina do caminho: o corpo gira até o rumo novo passando pela vista do meio; a meia-volta passa por todas.
func _check_corners() -> void:
	var pet := _make()
	for i in 60:
		_walk(pet, _way(90.0), 0.8)
	var lanes: Array[int] = [int(_state(pet).lane)]
	var seconds := 0.0
	for i in 60:
		_walk(pet, _way(0.0), 0.8)
		var lane := int(_state(pet).lane)
		if lane != lanes[lanes.size() - 1]:
			lanes.append(lane)
			seconds = (i + 1) * STEP
	check(lanes == [2, 1, 0], "quina de 90 graus: vistas %s" % [lanes])
	check(seconds > 0.12 and seconds < 0.35, "quina de 90 graus levou %.2f s" % seconds)
	lanes = [int(_state(pet).lane)]
	for i in 90:
		_walk(pet, _way(180.0), 0.8)
		var lane := int(_state(pet).lane)
		if lane != lanes[lanes.size() - 1]:
			lanes.append(lane)
	check(lanes == [0, 1, 2, 3, 4], "meia-volta: vistas %s" % [lanes])
	pet.free()
	# Saindo parado de frente-lado para trás: começa na vista em que estava e gira andando.
	var front := _make()
	_walk(front, _way(-135.0), 0.2)
	check(int(_state(front).lane) == 1 and not bool(_state(front).flip), "saiu andando sem partir do lado em que estava (vista %d)" % int(_state(front).lane))
	for i in 60:
		_walk(front, _way(-135.0), 0.8)
	check(int(_state(front).lane) == 3 and bool(_state(front).flip), "não chegou ao rumo (vista %d)" % int(_state(front).lane))
	front.free()


## Parado de frente-lado: abana o rabo e pisca de vez em quando; late quando pedem e volta ao parado.
func _check_idle() -> void:
	var pet := _make()
	var reels := {}
	for i in 60 * 30:
		pet.call("advance", STEP)
		var reel := str(_state(pet).reel)
		if reel != "":
			reels[reel] = true
	check(reels.has("wag"), "30 s parado sem abanar o rabo")
	check(reels.has("blink"), "30 s parado sem piscar")
	check(not reels.has("bark"), "latiu sem pedirem")
	pet.call("react", "bark")
	var barked := false
	for i in 120:
		pet.call("advance", STEP)
		barked = barked or str(_state(pet).reel) == "bark"
	check(barked, "pediram o latido e não latiu")
	_wait(pet, 0.3)
	check(str(_state(pet).reel) != "bark", "latido não acabou")
	# Pulinho: o ponto da cabeça sobe e volta.
	var rest: Vector2 = pet.call("head_top")
	pet.call("react", "hop")
	var peak := 0.0
	for i in 40:
		pet.call("advance", STEP)
		peak = maxf(peak, rest.y - (pet.call("head_top") as Vector2).y)
	check(peak > 4.0, "pulinho sem altura (%.1f)" % peak)
	pet.free()


func _check_poses(info: Dictionary) -> void:
	var pet := _make()
	for pose: String in ["sit", "lie", "sleep", "sniff"]:
		pet.call("pose", pose, &"sw")
		check(str(pet.call("current_pose")) == pose, "gesto pedido errado: " + pose)
		var entered := {}
		for i in 240:
			pet.call("advance", STEP)
			if int(_state(pet).part) == 1:
				entered[_state(pet).rect] = true
		var state := _state(pet)
		check(int(state.part) == 2 and str(state.reel) == pose, "%s: não chegou ao laço" % pose)
		check(bool(state.mirror), "%s: lado errado" % pose)
		var own := (info.clips[pose].enter as Array).size()
		check(entered.size() >= own - 1, "%s: entrada pulou quadros (%d de %d)" % [pose, entered.size(), own])
		# Levanta: toca a entrada de trás para a frente e volta ao parado do mesmo lado.
		pet.call("stand", &"sw")
		pet.call("advance", STEP)
		check(int(_state(pet).part) == 3, "%s: saiu sem levantar" % pose)
		_wait(pet, 2.5)
		check(int(_state(pet).part) == 0 and is_equal_approx(float(_state(pet).turned), -45.0), "%s: não voltou ao parado" % pose)
	# Deitado -> dormindo continua de onde está (não levanta para deitar de novo).
	pet.call("pose", "lie", &"se")
	_wait(pet, 3.0)
	pet.call("pose", "sleep", &"se")
	pet.call("advance", STEP)
	var lie_in := (info.clips.lie.enter as Array).size()
	var first: Rect2 = _state(pet).rect
	var rect: Array = info.clips.sleep.enter[0].rect
	check(int(_state(pet).part) == 1 and first == Rect2(rect[0], rect[1], rect[2], rect[3]), "dormir depois de deitado recomeçou do parado (entrada do deitar tem %d)" % lie_in)
	_wait(pet, 2.0)
	check(str(_state(pet).reel) == "sleep" and int(_state(pet).part) == 2, "não dormiu")
	# Farejar e cavar: o pedido de cavar troca o laço e continua valendo com a sala repetindo "sniff".
	pet.call("pose", "sniff", &"se")
	_wait(pet, 1.5)
	pet.call("react", "dig")
	pet.call("pose", "sniff", &"se")
	_wait(pet, 0.5)
	check(str(_state(pet).reel) == "dig" and str(pet.call("current_pose")) == "sniff", "cavar não trocou o laço")
	var digs := {}
	for i in 60:
		pet.call("advance", STEP)
		digs[_state(pet).rect] = true
	check(digs.size() >= 10, "cavar com poucos quadros (%d)" % digs.size())
	# Gestos que o bebê não tem caem nos parecidos; sair andando de um gesto não espera levantar.
	check(str(pet.call("resolve_pose", "sit_back")) == "sit" and str(pet.call("resolve_pose", "belly")) == "lie", "trocas de gesto")
	_walk(pet, _way(90.0), 1.0)
	check(int(_state(pet).act) == 1 and int(_state(pet).part) == 0, "não saiu andando do gesto")
	# O ponto da cabeça acompanha o gesto (deitado fica mais baixo que em pé).
	pet.call("stand", &"se")
	_wait(pet, 1.5)
	var standing: Vector2 = pet.call("head_top")
	pet.call("pose", "sleep", &"se")
	_wait(pet, 4.0)
	var lying: Vector2 = pet.call("head_top")
	check(lying.y > standing.y + 10.0, "cabeça dormindo não desceu (%.1f -> %.1f)" % [standing.y, lying.y])
	pet.free()


## Menos animação: troca na hora, sem passagem, sem entrada e sem vida parado.
func _check_reduced() -> void:
	Motion.reduced = true
	var pet := _make()
	for i in 10:
		_walk(pet, _way(90.0), 0.8)
	check(not bool(_state(pet).fading), "menos animação com passagem")
	pet.call("pose", "sit", &"se")
	_wait(pet, 0.1)
	check(int(_state(pet).part) == 2, "menos animação tocou a entrada")
	pet.call("stand", &"se")
	var reels := 0
	for i in 600:
		pet.call("advance", STEP)
		reels += 1 if str(_state(pet).reel) != "" else 0
	check(reels == 0, "menos animação abanou o rabo")
	pet.free()
	Motion.reduced = false


## Cabeça (onde o balão e o chapéu se prendem): espelha de um lado para o outro e sobe junto com o corpo.
func _check_head() -> void:
	Motion.reduced = true  # sem vida parado no meio da medida
	var pet := _make()
	var tall: float = pet.call("height")
	for action: String in ["stand", "lie", "sleep"]:
		var tops: Array[Vector2] = []
		for facing: StringName in [&"se", &"sw"]:
			if action == "stand":
				pet.call("stand", facing)
			else:
				pet.call("pose", action, facing)
			_wait(pet, 1.0)
			check(bool(_state(pet).mirror) == (facing == &"sw"), "%s: lado %s errado" % [action, facing])
			tops.append(pet.call("head_top"))
		check(absf(tops[0].x + tops[1].x) < 0.5 and absf(tops[0].y - tops[1].y) < 0.5, "%s: cabeça não espelha (%s %s)" % [action, tops[0], tops[1]])
		check(tops[0].y < 0.0 and tops[0].y > -tall * 1.15 and absf(tops[0].x) < tall * 0.7, "%s: cabeça fora do corpo %s" % [action, tops[0]])
	pet.call("stand", &"se")
	_wait(pet, 1.0)
	var before: float = (pet.call("head_top") as Vector2).y
	pet.call("set_lift", 10.0)
	pet.call("advance", 0.0)
	check(absf(before - (pet.call("head_top") as Vector2).y - 10.0) < 0.5, "set_lift não sobe a cabeça")
	check(pet.position == Vector2.ZERO, "o nó (e a sombra) saiu do chão")
	check((pet.call("leg_names") as PackedStringArray).is_empty(), "o desenho quadro a quadro não tem pernas em peças")
	pet.call("set_lift", 0.0)
	pet.free()
	Motion.reduced = false


## O jogo de verdade: na Casa e no Sítio o bebê usa o boneco quadro a quadro; crescendo, volta ao desenho da fase.
func _check_rooms() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	var state := root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	state.growth.phase = "puppy"
	var room_scene: PackedScene = load("res://scenes/levels/room/room.tscn")
	for id: String in ["house", "farm"]:
		var view: Control = room_scene.instantiate()
		view.set("room_id", id)
		view.set("world_id", id)
		view.size = Vector2(360, 640)
		root.add_child(view)
		await process_frame
		await process_frame
		var dog: Node2D = view.get("_dog")
		check(dog != null, id + ": sem o Tiro")
		if dog == null:
			view.queue_free()
			continue
		var figure: Node2D = dog.get("_figure")
		check(figure != null and figure.get_script() == pet_script, id + ": bebê sem o boneco quadro a quadro")
		check(dog.get("_sprite") == null, id + ": sprite sobrando")
		var body: Vector2 = dog.call("body_size")
		if id == "house":
			check(is_equal_approx(body.y, 64.0), "Casa: altura %.1f" % body.y)
		else:
			var scale := float(view.get("_room").get("dog_scale", 1.0))
			check(is_equal_approx(body.y, 64.0 * 1.0 * scale), "Sítio: altura %.1f" % body.y)
			check(body.y > 30.0 and body.y < 50.0, "Sítio: tamanho fora do do sprite (%.1f)" % body.y)
		var head: Vector2 = dog.call("head_point")
		check(head.y < dog.position.y - body.y * 0.6, id + ": ponto da cabeça baixo")
		# Cresceu: troca para o desenho da fase (boneco de peças na Casa, sprite no Sítio) sem sair do lugar.
		var place := dog.position
		state.growth.phase = "teething"
		state.call("_changed")
		await process_frame
		figure = dog.get("_figure")
		if id == "house":
			check(figure != null and figure.get_script() != pet_script, "Casa: Dentinhos ainda com os quadros do bebê")
		else:
			check(figure == null and dog.get("_sprite") != null, "Sítio: Dentinhos sem o sprite")
		check(dog.position.distance_to(place) < 8.0, id + ": mudou de lugar ao crescer")
		state.growth.phase = "puppy"
		state.call("_changed")
		await process_frame
		check((dog.get("_figure") as Node2D).get_script() == pet_script, id + ": voltou a bebê sem os quadros")
		view.queue_free()
		await process_frame
