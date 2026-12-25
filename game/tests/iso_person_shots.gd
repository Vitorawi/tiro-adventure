extends SceneTree
## Capturas da Laís desenhada quadro a quadro (NÃO é teste). Rodar sem --headless:
##   godot --path game --resolution 720x780 -s res://tests/iso_person_shots.gd -- [--out=iso_person]
## Saída em build/screenshots/<out>/: direcoes.png (16 direções × 6 fases, com a marca do chão de cada pé), giro.png
## (as 13 poses, dos dois lados) e gestos.png (paradas, piscadas e gestos).
## Filme (um JPG por quadro, 60 por segundo): ... -- --quadros=<pasta> --cena=<reta|curva|giro>

const SQUASH := 0.58
const SPEED := 70.0
const STEP := 1.0 / 60.0
const TILE := 28.0

var out := "iso_person"
var folder := ""
var scene := "reta"
var person_script: GDScript


## Piso claro com losangos de 28 unidades do chão: dá para ver qualquer pé que escorregue.
class Floor extends Node2D:
	var size := Vector2(360, 360)
	var marks: Array[Vector2] = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#dcb582"))
		var step := Vector2(TILE, TILE * SQUASH)
		for row in range(0, ceili(size.y / step.y) + 1):
			for column in range(0, ceili(size.x / step.x) + 1):
				if posmod(row, 2) == 0 or posmod(column, 2) == 0:
					continue
				var c := Vector2(column, row) * step
				draw_colored_polygon(PackedVector2Array([c - Vector2(step.x, 0), c - Vector2(0, step.y),
					c + Vector2(step.x, 0), c + Vector2(0, step.y)]), Color("#cf9f66"))


class Marks extends Node2D:
	var person: Node2D

	func _draw() -> void:
		if person == null:
			return
		for i in 2:
			var foot: Object = person.get("_feet")[i]
			if not foot.planted:
				continue
			var ground: Vector2 = foot.anchor - person.get("_ground")
			var at := person.position + Vector2(ground.x, ground.y * SQUASH) * person.scale
			var color := Color("#1c4fd6") if i == 0 else Color("#d22222")
			draw_line(at - Vector2(7, 0), at + Vector2(7, 0), color, 1.2)
			draw_line(at - Vector2(0, 4), at + Vector2(0, 4), color, 1.2)


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--quadros="):
			folder = arg.trim_prefix("--quadros=")
		elif arg.begins_with("--cena="):
			scene = arg.trim_prefix("--cena=")
	_run.call_deferred()
	create_timer(400, true, false, true).timeout.connect(func() -> void: quit(1))


func _run() -> void:
	await process_frame
	seed(7)
	person_script = load("res://scripts/world/iso_person.gd")
	if folder != "":
		DirAccess.make_dir_recursive_absolute(folder)
		await _film()
	else:
		await _directions()
		await _turns()
		await _gestures()
	quit(0)


func _save(image: Image, name: String) -> void:
	var path := ProjectSettings.globalize_path("res://../build/screenshots/%s/" % out)
	DirAccess.make_dir_recursive_absolute(path)
	image.save_png(path + name)
	print("CAPTURA ", path + name)


func _stage(size: Vector2i, zoom: float) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var ground := Floor.new()
	ground.size = Vector2(size) / zoom
	view.add_child(ground)
	root.add_child(view)
	view.canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, Vector2.ZERO)
	return view


func _grab(view: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func _person(parent: Node, at: Vector2) -> Node2D:
	var person: Node2D = person_script.new()
	person.set("auto_advance", false)
	parent.add_child(person)
	person.call("setup", "lais", 7)
	person.position = at
	return person


func _text(parent: Node, text: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.scale = Vector2.ONE * 0.5
	label.add_theme_color_override("font_color", Color("#3a2410"))
	parent.add_child(label)


static func _way(degrees: float) -> Vector2:
	return Vector2(sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees)))


func _directions() -> void:
	var cell := Vector2(96, 150)
	var view := _stage(Vector2i(cell * Vector2(12, 8) * 2.0), 2.0)
	for k in 16:
		var degrees := -157.5 + 22.5 * k
		for i in 6:
			var at := Vector2((k % 2) * 6 + i, k / 2) * cell + Vector2(cell.x / 2.0, cell.y - 16.0)
			var person := _person(view, at)
			var travelled := 0.0
			# Um ciclo e meio andado de verdade, até a fase pedida.
			person.call("walk", &"se", _way(degrees), 0.0, 1.0)
			person.call("advance", STEP)
			while travelled < 130.0 or absf(wrapf(float(person.get("_phase")) - i / 6.0, -0.5, 0.5)) > 0.01:
				travelled += 0.6
				person.call("walk", &"se", _way(degrees), travelled, 1.0)
				person.call("advance", 0.6 / SPEED)
			var marks := Marks.new()
			marks.person = person
			view.add_child(marks)
		_text(view, "%.1f°" % degrees, Vector2((k % 2) * 6, k / 2) * cell + Vector2(2, 0))
	_save(await _grab(view), "direcoes.png")
	view.queue_free()


func _turns() -> void:
	var cell := Vector2(84, 150)
	var view := _stage(Vector2i(cell * Vector2(13, 2) * 2.0), 2.0)
	for i in 26:
		var degrees := (i % 13) * 15.0 * (1.0 if i < 13 else -1.0)
		var at := Vector2(i % 13, i / 13) * cell + Vector2(cell.x / 2.0, cell.y - 16.0)
		var person := _person(view, at)
		person.set("_yaw", degrees)
		person.set("_target_yaw", degrees)
		person.call("advance", 0.0)
		var line := Line2D.new()  # o eixo: a cabeça e os pés não podem pular de lado
		line.points = PackedVector2Array([at, at + Vector2(0, 14)])
		line.width = 1.0
		line.default_color = Color("#d22222")
		view.add_child(line)
		_text(view, "%.0f°" % degrees, Vector2(i % 13, i / 13) * cell + Vector2(2, 0))
	_save(await _grab(view), "giro.png")
	view.queue_free()


func _gestures() -> void:
	var cell := Vector2(120, 156)
	var view := _stage(Vector2i(cell * Vector2(7, 2) * 2.0), 2.0)
	var names := ["frente", "diagonal", "lado", "piscando", "wave", "crouch", "sit"]
	for i in 14:
		var side := 1.0 if i < 7 else -1.0
		var id: String = names[i % 7]
		var at := Vector2(i % 7, i / 7) * cell + Vector2(cell.x / 2.0, cell.y - 16.0)
		var person := _person(view, at)
		match id:
			"frente":
				person.call("stand_heading", _way(0.0))
			"lado":
				person.call("stand_heading", _way(90.0 * side))
			"diagonal", "piscando":
				person.call("stand_heading", _way(45.0 * side))
			_:
				person.call("pose", id, &"se" if side > 0.0 else &"sw")
		for step in 60:
			person.call("advance", STEP)
		person.set("_blink_in", 9.0)
		person.set("_blink_left", 1.0 if id == "piscando" or (id == "frente" and i > 6) or (id == "lado" and i > 6) else 0.0)
		person.call("advance", 0.001)
		_text(view, id, Vector2(i % 7, i / 7) * cell + Vector2(2, 0))
		var top := Line2D.new()  # onde o selo encosta
		var head: Vector2 = at + person.call("head_top")
		top.points = PackedVector2Array([head - Vector2(5, 0), head + Vector2(5, 0)])
		top.width = 1.0
		top.default_color = Color("#d22222")
		view.add_child(top)
	_save(await _grab(view), "gestos.png")
	view.queue_free()


# --- Filme -------------------------------------------------------------------------

func _film() -> void:
	var view := _stage(Vector2i(720, 780), 2.0 if scene != "reta" else 1.7)
	var size := Vector2(view.size) / view.canvas_transform.get_scale().x
	var middle := Vector2(size.x / 2.0, size.y * 0.62)
	var legs: Array[PackedVector2Array] = []
	match scene:
		"curva":
			var loop := PackedVector2Array()
			for i in 241:
				var a := TAU * i / 240.0
				loop.append(middle + Vector2(sin(a) * 125.0, sin(a) * cos(a) * 190.0 * SQUASH))
			legs = [loop, loop]
		"giro":
			for degrees: float in [180.0, 0.0, 90.0, -90.0, 135.0, -45.0, -135.0, 45.0]:
				var way := _way(degrees) * 70.0
				legs.append(PackedVector2Array([middle, middle + Vector2(way.x, way.y * SQUASH)]))
				legs.append(PackedVector2Array([middle + Vector2(way.x, way.y * SQUASH), middle]))
		_:
			for degrees: float in [0.0, 45.0, 90.0, 135.0, 180.0, -135.0, -90.0, -45.0]:
				var way := _way(degrees) * 105.0
				var half := Vector2(way.x, way.y * SQUASH)
				legs.append(PackedVector2Array([middle - half, middle + half]))
	var person := _person(view, legs[0][0])
	var mover := WalkMover.new()
	var frame := 0
	for path in legs:
		mover.start(path, SPEED, SQUASH)
		if scene == "reta":
			person.set("_mode", 0)
			person.call("stand_heading", mover.heading)
			for i in 60:
				person.call("advance", STEP)
		mover.hold(person.call("turn_time", mover.heading))
		var rest := 0.0
		while rest < (0.35 if scene == "curva" else 0.6):
			mover.advance(STEP)
			person.position = mover.position
			if mover.active() and mover.ratio > 0.02:
				person.call("set_remaining", mover.remaining())
				person.call("walk", mover.facing, mover.heading, mover.travelled, mover.ratio)
			else:
				person.call("stand_heading", mover.heading, not mover.active())
				rest += STEP if not mover.active() else 0.0
			person.call("advance", STEP)
			(await _grab(view)).save_jpg("%s/%05d.jpg" % [folder, frame], 0.9)
			frame += 1
	print("FILME: %d quadros" % frame)
