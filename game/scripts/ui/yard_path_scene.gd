class_name YardPathScene
extends Control
## Um trecho pintado do Caminho do quintal e o que vive nele. `YardPath` cria três camadas:
##   "land"  a pintura com vento (`path_scene.gdshader`);
##   "low"   bichos no chão, atrás das fases (coelho, sapo, patinho);
##   "air"   o que passa na frente (borboletas e abelhas).
## Quem mora em cada trecho vem de `YardPath.PARTS`.

const DIR := "res://assets/sprites/ui/path/"
const CELL := 96.0
const RABBIT_WAIT := 3.8

var part := "land"
var k := 0.5                     # pontos da tela por medida da pintura
var home := {}                   # o trecho (`YardPath.PARTS`)
var clock := 0.0
var _art: Texture2D
var _picture: TextureRect


## `last`: o trecho de cima, que não se desmancha por cima de ninguém. `join` = quanto do alto some.
func setup(kind: String, scale_by: float, piece: Dictionary, last: bool, join: float) -> void:
	part = kind
	k = scale_by
	home = piece
	clock = float(piece.sway.size()) * 3.1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if part != "land":
		_art = load(DIR + "bichos.png")
		return
	_picture = SeedBox.pic(self, load(DIR + str(piece.picture)), Rect2(size.x / 2.0 - 350.0 * k, 0, 700.0 * k, 1400.0 * k), "Painting")
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	var paint := ShaderMaterial.new()
	paint.shader = load("res://assets/shaders/path_scene.gdshader")
	paint.set_shader_parameter("spots", piece.sway)
	paint.set_shader_parameter("pond", piece.pond)
	paint.set_shader_parameter("fade", 0.0 if last else join)
	_picture.material = paint


func spot(at: Vector2) -> Vector2:
	return Vector2(size.x / 2.0 + (at.x - 350.0) * k, at.y * k)


func tick(delta: float) -> void:
	clock += delta
	if part == "land":
		(_picture.material as ShaderMaterial).set_shader_parameter("clock", clock)
	else:
		queue_redraw()


func _sprite(cell: int, feet: Vector2, side: float, flip: bool = false, turn: float = 0.0, tint: Color = Color.WHITE) -> void:
	draw_set_transform(feet, turn, Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture_rect_region(_art, Rect2(-side / 2.0, -side, side, side), Rect2(cell % 6 * CELL, cell / 6 * CELL, CELL, CELL), tint)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	match part:
		"low": _draw_low()
		"air": _draw_air()


func _draw_low() -> void:
	var one := 104.0 * k
	for i in home.rabbits.size():
		var rabbit: Array = home.rabbits[i]
		# Fica, olha, dá três pulinhos até o outro canto e espera de novo.
		var half := RABBIT_WAIT + 1.5
		var time := fposmod(clock + i * 2.7, half * 2.0)
		var back := time > half
		var t := time - half if back else time
		var from := spot(rabbit[1] if back else rabbit[0])
		var to := spot(rabbit[0] if back else rabbit[1])
		if t < RABBIT_WAIT:
			var pose := 7 if t > 1.2 and t < 2.0 else (8 if t > RABBIT_WAIT - 0.3 else (10 if i == 1 and t > 2.0 else 6))
			_sprite(pose, from, one, to.x < from.x)
		else:
			var p := (t - RABBIT_WAIT) / 1.5
			var hop := fposmod(p * 3.0, 1.0)
			_sprite(9 if hop > 0.12 and hop < 0.88 else 8, from.lerp(to, (floorf(p * 3.0) + smoothstep(0.1, 0.9, hop)) / 3.0) - Vector2(0, sin(hop * PI) * 9.0), one, to.x < from.x)
	for feet: Vector2 in home.frogs:
		var croak := fposmod(clock, 5.0)
		var jump := clampf((croak - 4.3) / 0.6, 0.0, 1.0)
		_sprite(14 if jump > 0.05 and jump < 0.95 else (13 if fposmod(croak, 1.2) > 0.75 else 12), spot(feet) - Vector2(0, sin(jump * PI) * 16.0), 74.0 * k)
	for i in home.ducks.size():
		_draw_duck(home.ducks[i][0], float(home.ducks[i][1]), clock + i * 7.0)


func _draw_duck(at: Vector2, span: float, t: float) -> void:
	var duck := spot(at + Vector2(sin(t * 0.32) * span, sin(t * 0.5) * 6.0))
	for ring in 2:
		var p := fposmod(t * 0.45 + ring * 0.5, 1.0)
		draw_set_transform(duck + Vector2(0, -2), 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, 6.0 + p * 13.0, 0.0, TAU, 24, Color(1, 1, 1, 0.5 * (1.0 - p)), 1.6, true)
		draw_set_transform(Vector2.ZERO)
	_sprite(11, duck + Vector2(0, sin(t * 2.1)), 82.0 * k, cos(t * 0.32) < 0.0, sin(t * 2.1) * 0.05)


func _draw_air() -> void:
	for i in home.flies.size():
		var cell := int(home.flies[i][1])
		var bee := cell == 4
		var t: float = clock * (0.62 if bee else 0.46) + i * 1.9
		var at := spot((home.flies[i][0] as Vector2) + Vector2(sin(t) + 0.35 * sin(t * 2.7), sin(t * 1.6) + 0.3 * cos(t * 3.1)) * Vector2(66, 42))
		var wing := int(clock * (16.0 if bee else 7.0)) % 2
		_sprite(cell + wing, at + Vector2(0, 0.0 if bee else wing * -2.0), (84.0 if bee else 96.0) * k, cos(t) < 0.0, sin(t * 1.3) * 0.2)


## A névoa dourada onde o caminho ainda não foi feito.
class Haze extends Control:
	const TOP := Color("f7efc4")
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
	const POST := 0.0            # quanto do desenho é o mourão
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
