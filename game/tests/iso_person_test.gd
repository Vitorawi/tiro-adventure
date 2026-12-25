extends SceneTree
## Laís desenhada quadro a quadro (docs/plans/isometrico/04_LAIS.md §5): dados completos, pé pregado no chão, corpo liso,
## vistas sem piscar, parada de pés juntos, giro, gestos e custo por quadro.
## Rodar: powershell -ExecutionPolicy Bypass -File tools\run_godot_test.ps1 iso_person_test

const SQUASH := 0.58
const SPEED := 70.0
const STEP := 1.0 / 60.0
const STANCE_FROM := 0.06
const STANCE_TO := 0.54

var failures := 0
var person_script: GDScript
var travelled := 0.0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(60, true, false, true).timeout.connect(func() -> void:
		push_error("Pessoa: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 40:
			push_error("Pessoa: " + message)


func _run() -> void:
	Motion.reduced = false
	person_script = load("res://scripts/world/iso_person.gd")
	check(person_script.call("has_body", "lais"), "sem dados da Laís")
	check(not person_script.call("has_body", "puppy"), "cachorro não é pessoa")
	var info: Dictionary = person_script.call("data").bodies.lais
	_check_data(info)
	_check_feet(info)
	_check_views()
	_check_curve()
	_check_stop()
	_check_turn()
	_check_gestures(info)
	_check_cost()
	print("ISO PERSON TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _make() -> Node2D:
	var person: Node2D = person_script.new()
	person.set("auto_advance", false)
	root.add_child(person)
	person.call("setup", "lais", 7)
	return person


static func _way(degrees: float) -> Vector2:
	return Vector2(sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees)))


func _walk(person: Node2D, way: Vector2, distance: float) -> void:
	travelled += distance
	person.call("walk", &"se", way, travelled, 1.0)
	person.call("advance", STEP)


func _wait(person: Node2D, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		person.call("advance", STEP)


## Pé dela (0 = direito) como foi desenhado: o do quadro mais o quanto a borda de baixo da malha saiu do lugar.
func _drawn_foot(person: Node2D, index: int) -> Vector2:
	var layer: Object = person.get("_now")
	var frame: Object = person.get("_views")[layer.view].frames[layer.frame]
	var is_left: bool = (index == 1) != layer.mirror
	var side := -1.0 if layer.mirror else 1.0
	var point: Vector2 = frame.left if is_left else frame.right
	var rows: int = layer.weights.size()
	var first: int = rows * 4 - 4 + (0 if is_left == layer.left_first else 3)
	return Vector2(point.x * side, point.y) * person.get("_scale") + layer.points[first] - layer.rest[first]


## Topo do desenho (a linha de cima da malha), que é o alto do cabelo.
func _drawn_top(person: Node2D) -> float:
	return (person.get("_now").points as PackedVector2Array)[0].y


# 1) dados ----------------------------------------------------------------------

func _check_data(info: Dictionary) -> void:
	var texture: Texture2D = load(info.atlas)
	check(texture != null, "atlas não carrega")
	var sheet := Rect2(Vector2.ZERO, texture.get_size())
	check(texture.get_image().has_mipmaps(), "atlas sem mipmaps (serrilha de longe)")
	check(info.views.size() == 5, "faltam vistas")
	var items: Array = []
	for id: String in info.views:
		var frames: Array = info.views[id].frames
		check(frames.size() == 28, "%s: %d quadros" % [id, frames.size()])
		for k in frames.size():
			var off := absf(wrapf(float(frames[k].phase) - k / 28.0, -0.5, 0.5))
			check(off < 0.02, "%s/%d: fase fora do lugar (%.3f)" % [id, k, off])
		items.append_array(frames)
	check(info.turn.size() == 13, "giro com %d poses" % info.turn.size())
	for i in info.turn.size():
		check(int(info.turn[i].yaw) == i * 15, "giro fora de ordem em %d" % i)
	check(info.blink.size() == 3 and info.poses.size() == 3, "faltam piscadas ou gestos")
	for pose_name: String in ["wave", "crouch", "sit"]:
		check(info.poses.has(pose_name), "sem o gesto " + pose_name)
	items.append_array(info.turn)
	items.append_array(info.blink.values())
	items.append_array(info.poses.values())
	for item: Dictionary in items:
		var r: Array = item.rect
		check(r[2] > 1 and r[3] > 1 and sheet.encloses(Rect2(r[0], r[1], r[2], r[3])), "recorte fora do atlas %s" % str(r))
	# Todo desenho do giro fica com a cabeça em cima do corpo (sem pular de lado no meio da virada).
	var person := _make()
	for drawing: Object in person.get("_turns"):
		check(absf(drawing.head.x) < 10.0 and drawing.at.x < 0.0 and drawing.at.x + drawing.rect.size.x > 0.0,
			"pose do giro fora do eixo (%.0f)" % drawing.head.x)
	person.free()


# 2 e 3) pé pregado e corpo liso ---------------------------------------------------

func _check_feet(info: Dictionary) -> void:
	var reach: float = float(info.reach) * 122.0
	for k in 16:
		var degrees := -180.0 + 22.5 * k
		var way := _way(degrees)
		var person := _make()
		person.call("stand_heading", way)
		_wait(person, 1.0)
		var body := Vector2.ZERO
		var low := [Vector2.ZERO, Vector2.ZERO]
		var high := [Vector2.ZERO, Vector2.ZERO]
		var live := [false, false]
		var slip := Vector2.ZERO
		var worst_fix := 0.0
		var worst_jump := 0.0
		var top := INF
		for i in 60 * 6:
			_walk(person, way, SPEED * STEP)
			body += Vector2(way.x, way.y * SQUASH) * SPEED * STEP
			if i < 12:
				continue  # a troca de quem estava parada
			for index in 2:
				worst_fix = maxf(worst_fix, (person.get("_feet")[index].fix as Vector2).length())
				var cycle: float = person.call("foot_cycle", index)
				if cycle < STANCE_FROM or cycle > STANCE_TO:
					live[index] = false
					continue
				var foot := body + _drawn_foot(person, index)
				if not live[index]:
					live[index] = true
					low[index] = foot
					high[index] = foot
				low[index] = (low[index] as Vector2).min(foot)
				high[index] = (high[index] as Vector2).max(foot)
				slip = slip.max((high[index] as Vector2) - (low[index] as Vector2))
			var now := _drawn_top(person)
			if top != INF:
				worst_jump = maxf(worst_jump, absf(now - top))
			top = now
		var ground := Vector2(slip.x, slip.y / SQUASH).length()
		print("PESSOA %6.1f°: pé anda %.2f × %.2f na tela (%.2f no chão), correção até %.2f, cabeça pula %.2f" % [
			degrees, slip.x, slip.y, ground, worst_fix, worst_jump])
		check(worst_fix <= reach + 0.01, "%.0f°: correção %.2f passa de %.2f" % [degrees, worst_fix, reach])
		var allowed := 2.0 if k % 2 == 0 else 7.0
		if absf(degrees) > 150.0 and k % 2 == 1:
			allowed = 8.5  # quase de costas a calça abriria demais: o pé que sai ou chega cede um pouco
		check(ground <= allowed, "%.0f°: o pé anda %.2f no chão (até %.1f)" % [degrees, ground, allowed])
		check(worst_jump <= 1.2, "%.0f°: a cabeça pula %.2f" % [degrees, worst_jump])
		person.free()


# 4) vistas -----------------------------------------------------------------------

func _check_views() -> void:
	var person := _make()
	var changes: Array[float] = []
	var view := 99
	var phase := -1.0
	var worst := 0.0
	for turn in [1.0, -1.0]:
		for i in 60 * 12 + 1:
			var degrees: float = i * 0.5 if turn > 0.0 else 360.0 - i * 0.5
			_walk(person, _way(degrees), SPEED * STEP)
			var now: int = person.get("_view") * (-1 if person.get("_mirror") else 1)
			if view != 99 and now != view:
				changes.append(degrees)
			view = now
			var at: float = person.get("_phase")
			if phase >= 0.0:
				worst = maxf(worst, fposmod(at - phase, 1.0))
			phase = at
	print("PESSOA vistas: trocas em %s; maior passo da fase %.4f" % [str(changes), worst])
	check(changes.size() == 16, "girando devagar: %d trocas de vista (esperado 16)" % changes.size())
	check(worst < 0.03, "a fase pula na troca de vista (%.3f)" % worst)
	for limit: float in [26.0, 66.0, 112.0, 156.0, -26.0, -66.0, -112.0, -156.0]:
		for i in 60:
			_walk(person, _way(limit), SPEED * STEP)
		view = person.get("_view")
		for i in 240:
			_walk(person, _way(limit + 4.0 * sin(i * 0.4)), SPEED * STEP)
			if person.get("_view") != view:
				check(false, "tremendo em %.0f° a vista pisca" % limit)
				view = person.get("_view")
	person.free()


## Numa curva (90° por segundo) o pé que carrega o peso sozinho não dá solavanco, nem na troca de vista; no fim do
## apoio, quando o outro já pousou, ele pode se ajeitar.
func _check_curve() -> void:
	var person := _make()
	var body := Vector2.ZERO
	var degrees := 0.0
	var last := [Vector2.INF, Vector2.INF]
	var worst := 0.0
	var leaving := 0.0
	for i in 60 * 10:
		degrees += 90.0 * STEP
		var way := _way(degrees)
		_walk(person, way, SPEED * STEP)
		body += Vector2(way.x, way.y * SQUASH) * SPEED * STEP
		for index in 2:
			var cycle: float = person.call("foot_cycle", index)
			var foot: Vector2 = body + (person.get("_feet")[index].place as Vector2)
			if cycle > STANCE_FROM and cycle < STANCE_TO and last[index] != Vector2.INF:
				var moved := foot.distance_to(last[index])
				if cycle > 0.1 and cycle < 0.5:
					worst = maxf(worst, moved)
				else:
					leaving = maxf(leaving, moved)
			last[index] = foot if cycle > STANCE_FROM and cycle < STANCE_TO else Vector2.INF
	print("PESSOA curva: o pé de apoio anda no máximo %.2f num quadro (%.2f com os dois no chão)" % [worst, leaving])
	check(worst < 2.0, "na curva o pé de apoio escorrega %.2f num quadro" % worst)
	check(leaving < 4.0, "na curva o pé que vai sair pula %.2f num quadro" % leaving)
	person.free()


# 5) parada -----------------------------------------------------------------------

func _check_stop() -> void:
	var worst := 0.0
	for degrees: float in [0.0, 45.0, 90.0, 135.0, 180.0, -45.0, -100.0]:
		for length in range(90, 401, 10):
			var person := _make()
			var mover := WalkMover.new()
			var way := _way(degrees)
			var to := Vector2(way.x, way.y * SQUASH) * length
			mover.start(PackedVector2Array([Vector2.ZERO, to]), SPEED, SQUASH)
			check(absf(mover.remaining() - length) < 0.01, "remaining no começo: %.1f de %d" % [mover.remaining(), length])
			while mover.active():
				mover.advance(STEP)
				person.call("set_remaining", mover.remaining())
				person.call("walk", mover.facing, mover.heading, mover.travelled, mover.ratio)
				person.call("advance", STEP)
			check(mover.remaining() == 0.0, "remaining no fim")
			var off := absf(wrapf(float(person.get("_phase")) - 0.3, -0.25, 0.25))
			worst = maxf(worst, off)
			check(off < 0.06, "%.0f° por %d: para na fase %.2f" % [degrees, length, person.get("_phase")])
			person.free()
	print("PESSOA parada: fase a no máximo %.3f dos pés juntos" % worst)


# 6) giro -------------------------------------------------------------------------

func _pose_index(person: Node2D) -> int:
	return person.get("_now").frame


func _check_turn() -> void:
	var person := _make()
	person.call("stand_heading", _way(0.0))
	_wait(person, 1.0)
	check(_pose_index(person) == 0, "de frente")
	check(absf(float(person.call("turn_time", _way(180.0))) - 180.0 / 420.0) < 0.001, "turn_time de meia volta")
	check(float(person.call("turn_time", _way(20.0))) == 0.0, "turn_time perto é zero")
	person.call("stand_heading", _way(180.0))
	var seen: Array[int] = [0]
	var time := 0.0
	while _pose_index(person) != 12 and time < 1.0:
		person.call("advance", STEP)
		time += STEP
		if seen[seen.size() - 1] != _pose_index(person):
			seen.append(_pose_index(person))
	check(time <= 0.5, "meia volta em %.2f s" % time)
	check(seen == ([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12] as Array[int]), "poses do giro: %s" % str(seen))
	# Pelo lado mais curto: da direita de costas para a esquerda de costas passando por 180.
	person.call("stand_heading", _way(135.0))
	_wait(person, 1.0)
	person.call("stand_heading", _way(-135.0))
	var expected := 90.0 / 420.0
	check(absf(float(person.call("turn_time", _way(-135.0))) - expected) < 0.001, "turn_time pelas costas")
	var back := false
	time = 0.0
	while absf(float(person.get("_yaw")) + 135.0) > 0.01 and time < 1.0:
		person.call("advance", STEP)
		time += STEP
		check(absf(person.get("_yaw")) > 130.0, "deu a volta pela frente")
		back = back or _pose_index(person) == 12
	check(back and absf(time - expected) < 0.04, "por 180 em %.2f s" % time)
	# Andando a 170°, quem vira para −170° já está de costas.
	_walk(person, _way(170.0), 1.0)
	check(float(person.call("turn_time", _way(-170.0))) == 0.0, "de 170 a −170 não precisa virar")
	# Nunca fica de costas nem de lado.
	for degrees: float in [180.0, 135.0, 90.0, -90.0, -135.0, 170.0, -170.0, 45.0, 0.0, -30.0]:
		for i in 30:
			_walk(person, _way(degrees), 1.0)
		person.call("stand_heading", _way(degrees), true)
		_wait(person, 0.3)
		var straight: float = person.get("_yaw")
		_wait(person, 1.0)
		var end: float = person.get("_yaw")
		check(absf(end) <= 45.0, "%.0f°: parou virada para %.0f" % [degrees, end])
		check(degrees == 180.0 or end * degrees >= 0.0, "%.0f°: virou para o outro lado (%.0f)" % [degrees, end])
		if absf(degrees) > 80.0:
			check(absf(straight) > 80.0, "%.0f°: virou de frente antes da hora" % degrees)
		# A sala repete o pedido de tempos em tempos: ela não volta a dar as costas.
		person.call("stand_heading", _way(degrees), true)
		_wait(person, 0.5)
		check(person.get("_yaw") == end, "%.0f°: girou de novo sem motivo" % degrees)
	person.free()


# 7) gestos -----------------------------------------------------------------------

func _check_gestures(info: Dictionary) -> void:
	var person := _make()
	var tall: float = person.call("height")
	check(is_equal_approx(tall, 122.0), "altura")
	person.call("stand", &"se")
	_wait(person, 0.5)
	var standing: Vector2 = person.call("head_top")
	check(absf(standing.y + tall) < 2.5 and absf(standing.x) < 4.0, "cabeça em pé %s" % str(standing))
	for entry: Array in [["wave", "wave"], ["crouch", "crouch"], ["sit", "sit"], ["belly", "sit"]]:
		var tops: Array[Vector2] = []
		for facing: StringName in [&"se", &"sw"]:
			person.call("stand", &"ne")
			_wait(person, 1.0)
			person.call("pose", entry[0], facing)
			check(person.call("current_pose") == entry[1], "gesto %s vira %s" % [entry[0], person.call("current_pose")])
			_wait(person, 1.0)
			check(person.get("_now").kind == 2 and person.get("_now").pose == entry[1], "desenho do gesto " + str(entry[0]))
			tops.append(person.call("head_top"))
			var top: float = -float(info.poses[entry[1]].head[1]) * tall / float(info.height_px)
			check(absf(-tops.back().y - top) < 1.5, "%s: cabeça a %.0f" % [entry[0], -tops.back().y])
		check(absf(tops[0].x + tops[1].x) < 0.5, "%s: espelho %.1f %.1f" % [entry[0], tops[0].x, tops[1].x])
		person.call("stand", &"sw")
		check(person.call("current_pose") == "", "gesto terminou")
		_wait(person, 0.5)
		check(person.get("_now").kind == 1 and person.get("_yaw") == -45.0, "volta a ficar em pé")
	# As trocas nunca deixam a Laís transparente.
	person.call("pose", "wave", &"sw")
	for i in 30:
		person.call("advance", STEP)
		if person.get("_fade") >= 0.0:
			check(maxf(person.get("_now").alpha, person.get("_before").alpha) >= 0.999, "transparente no meio da troca")
	# Pulinho e corpo levantado.
	person.call("stand", &"se")
	_wait(person, 1.0)
	var before: Vector2 = person.call("head_top")
	person.call("set_lift", 10.0)
	person.call("advance", 0.0)
	check(absf(before.y - person.call("head_top").y - 10.0) < 0.1, "set_lift")
	person.call("set_lift", 0.0)
	person.call("react", "hop")
	_wait(person, 0.225)
	check(before.y - person.call("head_top").y > tall * 0.12, "pulinho")
	_wait(person, 0.5)
	check(absf(before.y - person.call("head_top").y) < 2.0, "volta do pulinho")
	# Andando: a cabeça mostrada acompanha a do desenho.
	for degrees: float in [0.0, 60.0, 90.0, 140.0, 180.0, -90.0]:
		for i in 90:
			_walk(person, _way(degrees), SPEED * STEP)
			if i > 20:
				check(absf(person.call("head_top").y - _drawn_top(person)) < 2.5, "%.0f°: head_top longe do cabelo" % degrees)
	# Menos animação: troca seca, sem respirar.
	Motion.reduced = true
	person.call("stand_heading", _way(0.0))
	_wait(person, 1.0)
	before = person.call("head_top")
	_wait(person, 0.7)
	check(person.call("head_top") == before, "respira com menos animação")
	person.call("pose", "sit", &"se")
	_wait(person, 0.3)
	check(person.get("_fade") < 0.0 and person.get("_now").pose == "sit", "troca seca")
	_walk(person, _way(90.0), 1.0)
	check(person.get("_fade") < 0.0 and person.get("_now").kind == 0, "sai andando sem troca suave")
	Motion.reduced = false
	person.free()


# 8) custo -------------------------------------------------------------------------

func _check_cost() -> void:
	var person := _make()
	var best := INF
	for batch in 30:  # o menor lote curto: o PC divide a máquina com outros processos
		var start := Time.get_ticks_usec()
		for i in 60:
			_walk(person, _way(100.0 + i), SPEED * STEP)
		best = minf(best, (Time.get_ticks_usec() - start) / 60000.0)
	print("PESSOA custo: %.3f ms por quadro" % best)
	check(best < 0.25, "custo %.3f ms" % best)
	person.free()
