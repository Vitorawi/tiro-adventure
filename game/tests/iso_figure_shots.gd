extends SceneTree
## Capturas dos bonecos ilustrados (NÃO é teste). Rodar sem --headless:
##   godot --path game --resolution 360x780 -s res://tests/iso_figure_shots.gd -- --out=iso_figure [--only=puppy,lais]
##   [--sets=game,close,idle,poses,phases]
## Saída em build/screenshots/<out>/: quadros por corpo (walk, close, idle) a 30 por segundo com delta fixo, poses.png
## e fases.png. Os GIFs saem de tools/iso_figure_gif.py.

const ZOOM := 0.62
const SQUASH := 0.58
const STEP := 1.0 / 30.0
const BODIES := ["puppy", "young", "mocinho", "adult", "lais"]
const HEIGHTS := {"puppy": 64.0, "young": 75.0, "mocinho": 80.0, "adult": 84.0, "lais": 122.0}

var out := "iso_figure"
var only: PackedStringArray = []
var sets := PackedStringArray(["game", "close", "idle", "poses", "phases"])
var figure_script: GDScript
var mover_script: GDScript


class Floor extends Node2D:
	var size := Vector2(360, 360)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#d9b07a"))
		var plank := 34.0
		var row := 0
		var y := 0.0
		while y < size.y:
			var tone := Color("#dcb582") if row % 2 == 0 else Color("#d3a86f")
			draw_rect(Rect2(0, y, size.x, plank - 1.5), tone)
			var x := -float(row % 3) * 80.0
			while x < size.x:
				draw_line(Vector2(x, y), Vector2(x, y + plank), Color(0.45, 0.28, 0.12, 0.35), 1.5)
				x += 190.0
			draw_line(Vector2(0, y + plank - 0.75), Vector2(size.x, y + plank - 0.75), Color(0.45, 0.28, 0.12, 0.45), 1.5)
			y += plank
			row += 1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg.begins_with("--sets="):
			sets = arg.trim_prefix("--sets=").split(",")
	_run.call_deferred()
	create_timer(200, true, false, true).timeout.connect(func() -> void: quit(1))


func _folder(sub: String = "") -> String:
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/%s" % [out, sub])
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


func _stage(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var floor_node := Floor.new()
	floor_node.size = size
	view.add_child(floor_node)
	root.add_child(view)
	return view


func _figure(parent: Node, body: String, position: Vector2) -> Node2D:
	var figure: Node2D = figure_script.new()
	figure.set("auto_advance", false)
	parent.add_child(figure)
	figure.call("setup", body, 7)
	figure.call("set_height", HEIGHTS[body])
	figure.position = position
	return figure


func _grab(view: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func _cruise(body: String) -> float:
	return 40.0 if body == "lais" else 54.0


func _path_circle(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 73:
		var a := TAU * i / 72.0 - PI / 2.0
		points.append(center + Vector2(cos(a), sin(a) * SQUASH) * radius)
	return points


func _path_diagonals(center: Vector2, side: float) -> PackedVector2Array:
	var se := Vector2(0.7071, 0.7071 * SQUASH) * side
	var sw := Vector2(-0.7071, 0.7071 * SQUASH) * side
	var start := center + Vector2(0.0, -side * 0.7071 * SQUASH)
	return PackedVector2Array([start, start + se, start + se + sw, start + sw, start])


func _walk_clip(body: String, sub: String, size: Vector2i, zoom: float, path: PackedVector2Array,
		seconds: float, start_frame: int) -> int:
	var view := _stage(size)
	var world := Node2D.new()
	world.scale = Vector2(zoom, zoom)
	view.add_child(world)
	var mover: RefCounted = mover_script.new()
	var figure := _figure(world, body, path[0])
	mover.call("start", path, _cruise(body), SQUASH)
	var frame := start_frame
	for i in int(seconds / STEP):
		mover.call("advance", STEP)
		figure.position = mover.get("position")
		if bool(mover.call("active")):
			figure.call("walk", mover.get("facing"), mover.get("heading"), mover.get("travelled"), mover.get("ratio"))
		else:
			figure.call("stand", mover.get("facing"))
		figure.call("advance", STEP)
		var image := await _grab(view)
		image.save_png(_folder(sub) + "%04d.png" % frame)
		frame += 1
	view.queue_free()
	return frame


func _idle_clip(body: String) -> void:
	var view := _stage(Vector2i(360, 360))
	var world := Node2D.new()
	world.scale = Vector2.ONE * (1.9 if body != "lais" else 1.3)
	view.add_child(world)
	var figure := _figure(world, body, Vector2(95, 165) if body != "lais" else Vector2(138, 245))
	figure.call("stand", &"se")
	figure.set("_blink_in", 1.0)
	figure.set("_burst_in", 1.8)
	figure.set("_tilt_in", 2.6)
	for i in int(4.0 / STEP):
		figure.call("advance", STEP)
		var image := await _grab(view)
		image.save_png(_folder(body + "/idle/") + "%04d.png" % i)
	view.queue_free()


func _poses(body: String) -> void:
	var names := ["", "sit", "lie", "sleep", "sniff", "sit_back", "belly", "wave", "crouch"]
	var cell := Vector2i(300, 330)
	var view := _stage(Vector2i(cell.x * 5, cell.y * 2))
	var zoom := 3.0 if body != "lais" else 2.0
	var index := 0
	for name: String in names:
		var holder := Node2D.new()
		holder.scale = Vector2.ONE * zoom
		view.add_child(holder)
		var at := Vector2((index % 5) * cell.x + cell.x * 0.5, (index / 5) * cell.y + cell.y - 40)
		var figure := _figure(holder, body, at / zoom)
		if name != "":
			figure.call("pose", name, &"se")
		figure.call("advance", 0.3)
		figure.call("advance", 0.3)
		var label := Label.new()
		label.text = name if name != "" else "parado"
		label.position = Vector2((index % 5) * cell.x + 8, (index / 5) * cell.y + 6)
		label.add_theme_color_override("font_color", Color("#3a2410"))
		view.add_child(label)
		index += 1
	(await _grab(view)).save_png(_folder(body) + "/poses.png")
	view.queue_free()


func _phases(body: String) -> void:
	var zoom := 3.0 if body != "lais" else 2.0
	var cell := Vector2i(260, 300) if body != "lais" else Vector2i(230, 300)
	var view := _stage(Vector2i(cell.x * 8, cell.y * 4))
	var headings := {"se": Vector2(1, 1), "sw": Vector2(-1, 1), "ne": Vector2(1, -1), "nw": Vector2(-1, -1)}
	var row := 0
	for facing: String in headings:
		for i in 8:
			var holder := Node2D.new()
			holder.scale = Vector2.ONE * zoom
			view.add_child(holder)
			var at := Vector2(i * cell.x + cell.x * 0.5, row * cell.y + cell.y - 45)
			var figure := _figure(holder, body, at / zoom)
			var travelled: float = figure.call("stride") * i / 8.0
			figure.call("walk", StringName(facing), (headings[facing] as Vector2).normalized(), travelled, 1.0)
			figure.call("advance", 0.2)
			figure.call("advance", 0.2)
			figure.call("walk", StringName(facing), (headings[facing] as Vector2).normalized(), travelled, 1.0)
			figure.call("advance", 0.0)
		var label := Label.new()
		label.text = facing
		label.position = Vector2(8, row * cell.y + 6)
		label.add_theme_color_override("font_color", Color("#3a2410"))
		view.add_child(label)
		row += 1
	(await _grab(view)).save_png(_folder(body) + "/fases.png")
	view.queue_free()


func _run() -> void:
	await process_frame
	figure_script = load("res://scripts/world/iso_figure.gd")
	mover_script = load("res://scripts/world/walk_mover.gd")
	for body: String in BODIES:
		if not only.is_empty() and not only.has(body):
			continue
		if sets.has("phases"):
			await _phases(body)
		if sets.has("poses"):
			await _poses(body)
		if sets.has("game"):
			# Círculo grande e depois as quatro diagonais, na escala do jogo.
			var big := body == "lais"
			var size := Vector2i(280, 230) if not big else Vector2i(280, 270)
			var center := Vector2(140, 135 if not big else 170) / ZOOM
			var frame := await _walk_clip(body, body + "/walk/", size, ZOOM, _path_circle(center, 150.0), 7.0, 0)
			await _walk_clip(body, body + "/walk/", size, ZOOM, _path_diagonals(center, 130.0), 9.0 if big else 7.0, frame)
		if sets.has("close"):
			var zoom := 3.0 * ZOOM
			var size := Vector2i(360, 320)
			var center := Vector2(180, 190 if body != "lais" else 250) / zoom
			await _walk_clip(body, body + "/close/", size, zoom, _path_diagonals(center, 62.0), 6.0, 0)
		if sets.has("idle"):
			await _idle_clip(body)
		print(body, " ok")
	quit(0)
