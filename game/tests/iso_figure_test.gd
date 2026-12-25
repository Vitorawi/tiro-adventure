extends SceneTree
## Bonecos ilustrados (docs/plans/isometrico/02_BONECOS.md): dados e atlas completos, parado = desenho (medido pela
## ferramenta), pé plantado em 16 direções, tiras sem virar do avesso, ratio 0 = parado e custo por quadro.
## Rodar: powershell -ExecutionPolicy Bypass -File tools\run_godot_test.ps1 iso_figure_test

const SQUASH := 0.58
const STANCE := 0.58
const BODIES := ["puppy", "young", "mocinho", "adult"]
const POSES := ["sit", "lie", "sleep", "sniff", "sit_back", "belly", "wave", "crouch"]

var failures := 0
var figure_script: GDScript


func _initialize() -> void:
	_run.call_deferred()
	create_timer(40, true, false, true).timeout.connect(func() -> void:
		push_error("Boneco: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 30:
			push_error("Boneco: " + message)


func _make(body: String) -> Node2D:
	var figure: Node2D = figure_script.new()
	figure.set("auto_advance", false)
	root.add_child(figure)
	figure.call("setup", body, 7)
	return figure


func _run() -> void:
	figure_script = load("res://scripts/world/iso_figure.gd")
	var data: Dictionary = figure_script.call("data")
	for body: String in BODIES:
		check(data.bodies.has(body), "sem dados para " + body)
		if not data.bodies.has(body):
			continue
		_check_data(body, data.bodies[body])
		var figure := _make(body)
		_check_rest(body, figure)
		_check_planted(body, figure)
		_check_strips(body, figure)
		_check_poses(body, figure)
		_check_cost(body, figure)
		figure.free()
	print("ISO FIGURE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _check_data(body: String, info: Dictionary) -> void:
	var texture: Texture2D = load(info.atlas)
	check(texture != null, "%s: atlas não carrega" % body)
	if texture == null:
		return
	var size := texture.get_size()
	check(size.x <= 1024 and size.y <= 1024, "%s: atlas grande demais %s" % [body, size])
	var groups: Array = [info.views, info.poses]
	check(info.views.has("se") and info.views.has("ne"), "%s: faltam vistas" % body)
	for group: Dictionary in groups:
		for view_name: String in group:
			var names := {}
			for part: Dictionary in group[view_name].parts:
				names[part.name] = true
				var r: Array = part.rect
				var where := "%s/%s/%s" % [body, view_name, part.name]
				check(r[2] > 1 and r[3] > 1, where + ": peça vazia")
				check(r[0] >= 0 and r[1] >= 0 and r[0] + r[2] <= size.x and r[1] + r[3] <= size.y, where + ": fora do atlas")
				if part.has("pivot"):
					var box := Rect2(part.at[0], part.at[1], r[2], r[3]).grow(45.0)
					check(box.has_point(Vector2(part.pivot[0], part.pivot[1])), where + ": eixo longe da peça")
				if part.kind == "leg" and part.has("top"):
					check(part.top < part.paw, where + ": topo abaixo da pata")
			check(names.has("body"), "%s/%s sem corpo" % [body, view_name])
	for view_name: String in info.identity:
		var value: float = info.identity[view_name].off_seams
		check(value < 2.0, "%s/%s: parado difere do desenho (%f)" % [body, view_name, value])


## ratio 0 (e parado) = cada vértice no lugar do desenho.
func _check_rest(body: String, figure: Node2D) -> void:
	for facing: StringName in [&"se", &"sw", &"ne", &"nw"]:
		figure.set("_time", 0.0)
		figure.call("walk", facing, Vector2(1, 1).normalized(), 123.4, 0.0)
		figure.call("advance", 1.0)
		figure.set("_time", 0.0)
		figure.set("_blink_left", 0.0)
		figure.set("_tilt_time", 0.0)
		figure.set("_burst_left", 0.0)
		figure.set("_reaction", "")
		figure.call("advance", 0.0)
		var mesh: Object = figure.get("_mesh")
		var points: PackedVector2Array = mesh.get("points")
		var scale: float = figure.get("_scale")
		var sign_x := 1.0 if String(facing).ends_with("e") else -1.0
		var worst := 0.0
		for entry: Object in mesh.get("parts"):
			if entry.kind == figure_script.get_script_constant_map().Kind.BLINK:  # pálpebra: só existe piscando
				continue
			var rows: PackedFloat32Array = entry.rows
			for i in rows.size() * 2:
				var right := i % 2 == 1
				var at: Vector2 = entry.at
				var box: Vector2 = entry.size
				var expect := Vector2((at.x + (box.x if right else 0.0)) * sign_x * scale, rows[i / 2] * scale)
				worst = maxf(worst, expect.distance_to(points[entry.first + i]))
		check(worst < 0.05, "%s %s: parado fora do lugar %f" % [body, facing, worst])


func _walk_to(figure: Node2D, heading: Vector2, travelled: float) -> void:
	var facing := StringName(("s" if heading.y >= 0.0 else "n") + ("e" if heading.x >= 0.0 else "w"))
	figure.call("walk", facing, heading, travelled, 1.0)
	figure.call("advance", 0.0)


## O pé de apoio não anda no mundo: posição do boneco + pé, ao longo de cada apoio.
func _check_planted(body: String, figure: Node2D) -> void:
	var stride: float = figure.call("stride")
	var worst := 0.0
	for k in 16:
		var heading := Vector2.from_angle(TAU * k / 16.0)
		figure.call("walk", &"se", heading, 0.0, 1.0)
		for i in 6:
			_walk_to(figure, heading, 0.0)
			figure.call("advance", 0.3)
		var legs: PackedStringArray = figure.call("leg_names")
		check(legs.size() >= 2, body + ": sem pernas")
		var anchor := {}
		var previous := {}
		for step in 120:
			var travelled := stride * 2.0 * step / 120.0
			_walk_to(figure, heading, travelled)
			var position := Vector2(heading.x, heading.y * SQUASH) * travelled
			for leg: String in legs:
				var cycle: float = figure.call("leg_cycle", leg)
				var points: PackedVector2Array = figure.call("part_points", leg)
				var foot := position + points[points.size() - 2]
				if cycle < STANCE and previous.get(leg, 1.0) < cycle and anchor.has(leg):
					worst = maxf(worst, foot.distance_to(anchor[leg]))
				elif cycle < STANCE:
					anchor[leg] = foot
				else:
					anchor.erase(leg)
				previous[leg] = cycle
	print("%s: escorregão do pé %.4f un." % [body, worst])
	check(worst < 0.6, "%s: o pé escorrega %f" % [body, worst])


## Nenhum triângulo das tiras muda de sinal num ciclo.
func _check_strips(body: String, figure: Node2D) -> void:
	var stride: float = figure.call("stride")
	var bad := 0
	for k in 16:
		var heading := Vector2.from_angle(TAU * k / 16.0)
		for i in 6:
			_walk_to(figure, heading, 0.0)
			figure.call("advance", 0.3)
		var legs: PackedStringArray = figure.call("leg_names")
		var facing_sign := 1.0 if heading.x >= 0.0 else -1.0
		for step in 60:
			_walk_to(figure, heading, stride * step / 60.0)
			for leg: String in legs:
				var points: PackedVector2Array = figure.call("part_points", leg)
				for row in points.size() / 2 - 1:
					var a := points[row * 2]
					var b := points[row * 2 + 1]
					var c := points[row * 2 + 2]
					var d := points[row * 2 + 3]
					# linha de cima não pode passar da de baixo (área dos dois triângulos com o sinal do espelho)
					var first := (b - a).cross(d - a) * facing_sign
					var second := (d - a).cross(c - a) * facing_sign
					if first < -0.05 or second < -0.05:
						bad += 1
	check(bad == 0, "%s: %d triângulos virados" % [body, bad])


func _check_poses(body: String, figure: Node2D) -> void:
	for pose_name: String in POSES:
		figure.call("pose", pose_name, &"sw")
		figure.call("advance", 1.0)
		check(String(figure.call("current_pose")) != "", "%s: pose %s sem troca" % [body, pose_name])
		var top: Vector2 = figure.call("head_top")
		check(top.y < -10.0, "%s/%s: head_top %s" % [body, pose_name, top])
	for reaction: String in ["hop", "wag", "shake", "tilt"]:
		figure.call("react", reaction)
		figure.call("advance", 0.1)
	figure.call("stand", &"se")
	figure.call("advance", 2.0)


func _check_cost(body: String, figure: Node2D) -> void:
	var heading := Vector2(0.8, 0.6).normalized()
	figure.call("walk", &"se", heading, 0.0, 1.0)
	figure.call("advance", 1.0)
	var times := 100
	var ms := INF
	for batch in 40:  # o menor lote curto: o PC divide a máquina com outros processos
		var start := Time.get_ticks_usec()
		for i in times:
			figure.call("walk", &"se", heading, i * 0.9, 1.0)
			figure.call("advance", 1.0 / 60.0)
		ms = minf(ms, (Time.get_ticks_usec() - start) / 1000.0 / times)
	print("%s: custo %.4f ms por quadro" % [body, ms])
	check(ms <= 0.12, "%s: custo %f ms" % [body, ms])
