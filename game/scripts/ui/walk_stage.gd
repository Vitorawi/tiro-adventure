class_name WalkStage
extends Control
## Palco do menu de passeios: o lugar escolhido passa devagar enquanto a Laís e o Tiro andam na coleira (com o amigo da
## dupla). Caminho só do Tiro: ele vai na frente, sozinho. Caminho fechado: a cena fica a lápis e o Tiro espera sentado.

const DIR := "res://assets/sprites/ui/walks/"
const LEASH := "res://assets/sprites/ui/leash/"
const SCENE := Vector2(1200, 440)
const SPEED := 34.0              # px por segundo que a cena passa
const STEP := 0.115              # tempo de cada desenho do passo
const FEET := 11.0               # do pé da cena até as patas
const LEASH_COLOR := Color("d9382f")

static var _shader: Shader
static var _art := {}

var route := ""
var moving := true
var lais := true
var buddy := ""
var _paint: ShaderMaterial
var _fresh: Tween
var _roll := 0.0
var _clock := 0.0
var _actors: Control
var _pace := 1.0
var _hop := 0.0


static func material_for(area: Vector2, corner: float) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://assets/shaders/walk_scene.gdshader") as Shader
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	paint.set_shader_parameter("box", area)
	paint.set_shader_parameter("radius", corner)
	return paint


static func scene(id: String, piece: String = "scene") -> Texture2D:
	var path := DIR + "%s_%s.webp" % [piece, id]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func art(file: String) -> Texture2D:
	if not _art.has(file):
		var path := LEASH + file + ".png"
		_art[file] = load(path) if ResourceLoader.exists(path) else null
	return _art[file]


static func release() -> void:
	_art.clear()


func _init() -> void:
	name = "WalkStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(area: Rect2) -> void:
	position = area.position
	size = area.size
	var back := ColorRect.new()
	back.name = "Scene"
	back.size = size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint = material_for(size, 15.0)
	_paint.set_shader_parameter("span", size.x / (SCENE.x * size.y / SCENE.y))
	back.material = _paint
	add_child(back)
	_actors = Control.new()
	_actors.name = "Walkers"
	_actors.size = size
	_actors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actors.draw.connect(_draw_actors)
	add_child(_actors)


## Troca o lugar (com uma passagem macia) e quem aparece andando.
func show_route(id: String, open: bool, with_lais: bool, friend: String) -> void:
	moving = open
	lais = with_lais
	if friend != buddy:
		buddy = friend
		_hop = 1.0
	var pencil := 0.0 if open else 1.0
	if id != route:
		var first := route == ""
		_paint.set_shader_parameter("before", _paint.get_shader_parameter("scene"))
		_paint.set_shader_parameter("pencil_before", _paint.get_shader_parameter("pencil"))
		_paint.set_shader_parameter("scene", scene(id))
		route = id
		if is_instance_valid(_fresh):
			_fresh.kill()
		if first or Motion.reduced or not is_inside_tree():
			_paint.set_shader_parameter("fresh", 1.0)
		else:
			_hop = 1.0
			_paint.set_shader_parameter("fresh", 0.0)
			_fresh = create_tween()
			_fresh.tween_method(func(value: float) -> void: _paint.set_shader_parameter("fresh", value), 0.0, 1.0, 0.32)
	_paint.set_shader_parameter("pencil", pencil)
	_actors.queue_redraw()


func _process(delta: float) -> void:
	if Motion.reduced:
		return
	var step := minf(delta, 0.05)
	_pace = move_toward(_pace, 1.0 if moving else 0.0, step * 4.0)
	_clock += step * maxf(_pace, 0.25)
	_hop = maxf(0.0, _hop - step * 2.6)
	_roll = fposmod(_roll + step * SPEED * _pace / (SCENE.x * size.y / SCENE.y), 1.0)
	_paint.set_shader_parameter("roll", _roll)
	_actors.queue_redraw()


func _figure(texture: Texture2D, foot: Vector2, tall: float) -> Rect2:
	if texture == null:
		return Rect2(foot, Vector2.ZERO)
	var drawn := Vector2(tall * texture.get_width() / texture.get_height(), tall)
	var rect := Rect2(foot - Vector2(drawn.x * 0.5, drawn.y), drawn)
	_shadow(foot, drawn.x * 0.34)
	_actors.draw_texture_rect(texture, rect, false)
	return rect


func _shadow(at: Vector2, wide: float) -> void:
	_actors.draw_set_transform(at - Vector2(0, 1), 0.0, Vector2(1.0, 0.26))
	_actors.draw_circle(Vector2.ZERO, wide, Color(0.2, 0.1, 0.05, 0.26))
	_actors.draw_set_transform(Vector2.ZERO)


func _draw_actors() -> void:
	var floor_y := size.y - FEET
	var frame := int(_clock / STEP) % 6
	var middle := size.x * 0.5 + (28.0 if lais and moving else 0.0)  # a Laís não passa por trás dos selos
	var up := sin(_hop * PI) * 13.0
	if not moving:
		_figure(art("tiro_sniff_%d" % (int(_clock / 0.12) % 2)), Vector2(middle, floor_y), 50.0)
		return
	var bob := absf(sin(_clock / STEP * PI / 3.0)) * 1.4
	if not lais:
		_figure(art("tiro_walk_%d" % frame), Vector2(middle, floor_y - bob - up), 56.0)
		return
	if buddy != "":
		_figure(art("friend_%s_walk_%d" % [buddy, frame / 2 % 2]), Vector2(middle - 94.0, floor_y - bob * 0.7 - up), 47.0)
	var girl := _figure(art("lais_walk_%d" % frame), Vector2(middle - 44.0, floor_y), 98.0)
	var dog := _figure(art("tiro_walk_%d" % frame), Vector2(middle + 40.0, floor_y - bob - up), 52.0)
	# Da mão da Laís à coleira do Tiro (medidas nos desenhos).
	var hand := girl.position + girl.size * Vector2(0.735, 0.665)
	var collar := dog.position + dog.size * Vector2(0.63, 0.53)
	var line := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		line.append(hand.lerp(collar, t) + Vector2(0, sin(t * PI) * (6.0 + bob)))
	_actors.draw_polyline(line, Color("7c1d18"), 3.4, true)
	_actors.draw_polyline(line, LEASH_COLOR, 2.0, true)
