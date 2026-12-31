class_name YardPathScene
extends Control
## Um trecho pintado do Caminho do quintal e o que vive nele. `YardPath` cria três camadas:
##   "land"  a pintura com vento (`path_scene.gdshader`) e a névoa do alto;
##   "low"   bichos no chão, atrás das fases (coelho, sapo, patinho);
##   "air"   o que passa na frente (borboletas, abelha, folhas, luz dos lampiões).

const DIR := "res://assets/sprites/ui/path/"
const CELL := 96.0
const GOLD := Color("ffd873")
const RABBITS: Array[Dictionary] = [{"a": Vector2(140, 705), "b": Vector2(235, 668), "wait": 3.4}, {"a": Vector2(455, 950), "b": Vector2(585, 962), "wait": 4.6}]
const FLIES: Array[Dictionary] = [
	{"at": Vector2(250, 990), "span": Vector2(70, 40), "cell": 0, "pace": 0.50}, {"at": Vector2(470, 770), "span": Vector2(60, 46), "cell": 2, "pace": 0.42},
	{"at": Vector2(230, 280), "span": Vector2(60, 34), "cell": 0, "pace": 0.46}, {"at": Vector2(560, 560), "span": Vector2(52, 60), "cell": 4, "pace": 0.70},
	{"at": Vector2(150, 1240), "span": Vector2(80, 50), "cell": 4, "pace": 0.62}, {"at": Vector2(100, 640), "span": Vector2(56, 40), "cell": 2, "pace": 0.38}]
const LAMPS: Array[Vector2] = [Vector2(305, 64), Vector2(439, 64)]

var part := "land"
var k := 0.5                     # pontos da tela por medida da pintura
var mist := 0.0                  # névoa por cima da pintura
var clock := 0.0
var _art: Texture2D
var _glow: Texture2D
var _picture: TextureRect
var _haze: Haze


func setup(kind: String, scale_by: float, mist_high: float, picture: String, sway: Array) -> void:
	part = kind
	k = scale_by
	mist = mist_high
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow = load("res://assets/sprites/ui/map/luz.png")
	if part != "land":
		_art = load(DIR + "bichos.png")
		return
	_picture = SeedBox.pic(self, load(DIR + picture), Rect2(size.x / 2.0 - 350.0 * k, mist, 700.0 * k, 1400.0 * k), "Painting")
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	var paint := ShaderMaterial.new()
	paint.shader = load("res://assets/shaders/path_scene.gdshader")
	paint.set_shader_parameter("spots", sway)
	_picture.material = paint
	_haze = Haze.new()
	var haze := _haze
	haze.name = "Haze"
	haze.size = Vector2(size.x, mist + 96.0 * k)
	haze.solid = mist / haze.size.y
	haze.puff = _glow
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(haze)


func spot(at: Vector2) -> Vector2:
	return Vector2(size.x / 2.0 + (at.x - 350.0) * k, mist + at.y * k)


func tick(delta: float) -> void:
	clock += delta
	if part == "land":
		(_picture.material as ShaderMaterial).set_shader_parameter("clock", clock)
		_haze.clock = clock
		_haze.queue_redraw()
	else:
		queue_redraw()


func _sprite(cell: int, feet: Vector2, side: float, flip: bool = false, turn: float = 0.0, tint: Color = Color.WHITE) -> void:
	draw_set_transform(feet, turn, Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture_rect_region(_art, Rect2(-side / 2.0, -side, side, side), Rect2(cell % 6 * CELL, cell / 6 * CELL, CELL, CELL), tint)
	draw_set_transform(Vector2.ZERO)


func _light(at: Vector2, side: float, tint: Color) -> void:
	draw_texture_rect(_glow, Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), false, tint)


func _draw() -> void:
	match part:
		"low": _draw_low()
		"air": _draw_air()


func _draw_low() -> void:
	var one := 92.0 * k
	for i in RABBITS.size():
		var rabbit: Dictionary = RABBITS[i]
		# Fica, olha, dá três pulinhos até o outro canto e espera de novo.
		var half := float(rabbit.wait) + 1.5
		var time := fposmod(clock + i * 2.7, half * 2.0)
		var back := time > half
		var t := time - half if back else time
		var from := spot(rabbit.b if back else rabbit.a)
		var to := spot(rabbit.a if back else rabbit.b)
		if t < float(rabbit.wait):
			var pose := 7 if t > 1.2 and t < 2.0 else (8 if t > float(rabbit.wait) - 0.3 else (10 if i == 1 and t > 2.0 else 6))
			_sprite(pose, from, one, to.x < from.x)
		else:
			var p := (t - float(rabbit.wait)) / 1.5
			var hop := fposmod(p * 3.0, 1.0)
			_sprite(9 if hop > 0.12 and hop < 0.88 else 8, from.lerp(to, (floorf(p * 3.0) + smoothstep(0.1, 0.9, hop)) / 3.0) - Vector2(0, sin(hop * PI) * 9.0), one, to.x < from.x)
	var croak := fposmod(clock, 5.0)
	var jump := clampf((croak - 4.3) / 0.6, 0.0, 1.0)
	_sprite(14 if jump > 0.05 and jump < 0.95 else (13 if fposmod(croak, 1.2) > 0.75 else 12), spot(Vector2(545, 1142)) - Vector2(0, sin(jump * PI) * 16.0), 74.0 * k)
	var swim := sin(clock * 0.32)
	var duck := spot(Vector2(622 + swim * 26.0, 1096 + sin(clock * 0.5) * 6.0))
	for ring in 2:
		var p := fposmod(clock * 0.45 + ring * 0.5, 1.0)
		draw_set_transform(duck + Vector2(0, -2), 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, 6.0 + p * 13.0, 0.0, TAU, 24, Color(1, 1, 1, 0.5 * (1.0 - p)), 1.6, true)
		draw_set_transform(Vector2.ZERO)
	_sprite(11, duck + Vector2(0, sin(clock * 2.1)), 82.0 * k, cos(clock * 0.32) < 0.0, sin(clock * 2.1) * 0.05)


func _draw_air() -> void:
	for i in LAMPS.size():
		var beat := 0.85 + 0.1 * sin(clock * 5.3 + i * 2.0) + 0.05 * sin(clock * 13.0 + i)
		_light(spot(LAMPS[i]), 150.0 * k * beat, Color(1.0, 0.82, 0.4, 0.75 * beat))
	for i in FLIES.size():
		var fly: Dictionary = FLIES[i]
		var t := clock * float(fly.pace) + i * 1.9
		var at := spot((fly.at as Vector2) + Vector2(sin(t) + 0.35 * sin(t * 2.7), sin(t * 1.6) + 0.3 * cos(t * 3.1)) * (fly.span as Vector2))
		var bee := int(fly.cell) == 4
		var wing := int(clock * (16.0 if bee else 7.0)) % 2
		_sprite(int(fly.cell) + wing, at + Vector2(0, 0.0 if bee else wing * -2.0), (84.0 if bee else 96.0) * k, cos(t) < 0.0, sin(t * 1.3) * 0.2)
	for i in 9:
		# Folhas que atravessam a vista, cada uma no seu passo.
		var speed := 15.0 + i % 4 * 4.0
		var high := size.y + 60.0
		var y := fposmod(clock * speed + i * 137.0, high) - 30.0
		var x := fposmod(i * 71.0 + clock * 6.0, size.x) + sin(clock * 0.9 + i) * 16.0
		_sprite(15 + i % 3, Vector2(x, y), 88.0 * k, false, sin(clock * 1.4 + i * 1.3) * 0.7, Color(1, 1, 1, 0.9))
	for i in 12:
		# Pontinhos de sol que sobem e apagam.
		var p := fposmod(clock * 0.13 + i * 0.083, 1.0)
		_light(Vector2(fposmod(i * 97.0, size.x) + sin(clock * 0.7 + i) * 12.0, fposmod(i * 211.0, size.y) - p * 60.0), 9.0, Color(1.0, 0.95, 0.7, 0.9 * sin(p * PI)))


## A névoa dourada onde o caminho ainda não foi feito.
class Haze extends Control:
	const TOP := Color("ffdf85")
	var solid := 0.5
	var clock := 0.0
	var puff: Texture2D

	func _draw() -> void:
		var line := size.y * solid + 3.0
		draw_rect(Rect2(0, 0, size.x, line), TOP)
		# Some em três degraus, para não aparecer a beirada da pintura.
		var last := line
		var alpha := 1.0
		for step: Vector2 in [Vector2(0.3, 0.72), Vector2(0.62, 0.3), Vector2(1.0, 0.0)]:
			var next := lerpf(line, size.y, step.x)
			draw_polygon(PackedVector2Array([Vector2(0, last), Vector2(size.x, last), Vector2(size.x, next), Vector2(0, next)]),
					PackedColorArray([Color(TOP, alpha), Color(TOP, alpha), Color(TOP, step.y), Color(TOP, step.y)]))
			last = next
			alpha = step.y
		for i in 7:
			var wide := 130.0 + 34.0 * float(i % 3)
			var x := fposmod(float(i) * 71.0 + clock * (3.0 + float(i % 2) * 2.0), size.x + wide) - wide / 2.0
			var y := line - 20.0 + 11.0 * float(i % 3) + 3.0 * sin(clock * 0.6 + i)
			draw_texture_rect(puff, Rect2(x - wide / 2.0, y - wide * 0.22, wide, wide * 0.44), false, Color(1.0, 0.96, 0.8, 0.75))


## A porteira de duas folhas: `open` 0 fechada, 1 aberta. `hinge` são os dois mourões, na medida do nó.
class Doors extends Control:
	const POST := 0.20           # quanto do desenho é o mourão
	var art: Texture2D
	var wide := 40.0
	var open := 0.0:
		set(value):
			open = value
			queue_redraw()
	var shake := 0.0:
		set(value):
			shake = value
			queue_redraw()

	func _draw() -> void:
		var sheet := art.get_size()
		var high := wide * sheet.y / sheet.x
		for side: float in [1.0, -1.0]:
			var base := Vector2(size.x / 2.0 - side * wide, size.y - high)
			var post := wide * POST
			# A folha encurta e desce um pouco para a frente enquanto gira.
			var turn := clampf(open, 0.0, 1.15) * 1.25 + shake * 0.12
			draw_set_transform_matrix(Transform2D(Vector2(side * cos(turn), sin(turn) * 0.34), Vector2(0, 1), base + Vector2(side * post, 0)))
			draw_texture_rect_region(art, Rect2(0, 0, wide - post, high), Rect2(sheet.x * POST, 0, sheet.x * (1.0 - POST), sheet.y), Color.WHITE.lerp(Color(0.86, 0.8, 0.74), open))
			draw_set_transform(base, 0.0, Vector2(side, 1.0))
			draw_texture_rect_region(art, Rect2(0, 0, post, high), Rect2(0, 0, sheet.x * POST, sheet.y))
		draw_set_transform(Vector2.ZERO)
