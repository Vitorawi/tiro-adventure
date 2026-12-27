class_name ParkWarm
extends Node2D
## Prepara a Praça enquanto a pessoa ainda está em outro mundo, um pedacinho por vez, para a chegada não parar a tela:
## carrega os desenhos pesados e desenha uma vez, do tamanho de um ponto, cada desenho e cada efeito. É no primeiro uso
## que o navegador monta um efeito e guarda um desenho na placa de vídeo, e tudo isso junto levava mais de um segundo.
## Fica atrás da sala, então ninguém vê. Os efeitos quase não ocupam memória: são montados uma vez, com calma, ainda na
## tela do Tiro (`step_effects`), e ficam. Os desenhos pesados só chegam na aba Mapa e saem com `cool`.

enum { PICTURE, MESH, CROWD }

## Cada efeito é montado do jeito em que vai ser usado: num desenho comum, numa malha ou num desenho repetido.
const EFFECTS := {"park_valley": MESH, "park_shade": PICTURE, "park_plant": PICTURE, "park_fountain": PICTURE, "park_glow": PICTURE,
	"park_tree": MESH, "park_string": MESH, "park_tuft": MESH, "park_ray": MESH,
	"park_puff": CROWD, "park_flock": CROWD, "park_petal": CROWD}
const DOT := Rect2(2, 2, 1, 1)

## Os desenhos já preparados, à espera de a pessoa entrar na praça.
static var _kept: Dictionary = {}
## Os efeitos já montados.
static var _paints: Dictionary = {}

var _dot: Texture2D


## Prepara o próximo que falta; falso quando já está tudo pronto.
func step(data: Dictionary) -> bool:
	var perf := PerfRecorder.begin()
	var more := _next_picture(data) or _next_effect()
	PerfRecorder.end("park.warm", perf)
	return more


## Só os efeitos; falso quando já estão todos montados.
func step_effects() -> bool:
	return _next_effect()


static func effects_ready() -> bool:
	return _paints.size() == EFFECTS.size()


func _next_picture(data: Dictionary) -> bool:
	for file: String in _pictures(data):
		if not _kept.has(file):
			_kept[file] = load(file)
			_show(_kept[file], null, PICTURE)
			return true
	return false


func _next_effect() -> bool:
	for effect: String in EFFECTS:
		if not _paints.has(effect):
			var paint := ShaderMaterial.new()
			paint.shader = load("res://assets/shaders/%s.gdshader" % effect)
			_paints[effect] = paint
			_show(_dot_texture(), paint, EFFECTS[effect])
			return true
	return false


## A sala já segura o que é dela (ou a pessoa foi embora sem entrar).
static func cool() -> void:
	_kept.clear()


static func _pictures(data: Dictionary) -> Array[String]:
	# A folha maior vem primeiro: a placa de vídeo leva um tempo para recebê-la, e a sala não pode esperar por isso.
	var files: Array[String] = [ParkLife.ART + "vivo.png", ParkLife.ART + "ipe.png", ParkLife.ART + "fonte.png", ParkLife.MASKS + "fonte_mascara.png",
		ParkLife.MASKS + "vale_mapa.png", ParkLife.MASKS + "ceu.png", ParkLife.MASKS + "sombra_copa.png"]
	for back: Array in data.backs:
		files.append(ParkLife.ART + "fundo_%s.webp" % back[0])
	files.append(ParkLife.ART + "nuvens.webp")
	return files


func _show(texture: Texture2D, paint: ShaderMaterial, way: int) -> void:
	var node: Node2D
	if way == PICTURE:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.scale = DOT.size / texture.get_size()
		node = sprite
	elif way == MESH:
		var mesh := MeshInstance2D.new()
		mesh.mesh = ParkLife.unit_quad()
		mesh.texture = texture
		node = mesh
	else:
		var crowd := MultiMesh.new()
		crowd.mesh = ParkLife.unit_quad()
		crowd.use_colors = true
		crowd.use_custom_data = true
		crowd.instance_count = 1
		crowd.set_instance_transform_2d(0, Transform2D.IDENTITY)
		var many := MultiMeshInstance2D.new()
		many.multimesh = crowd
		many.texture = texture
		node = many
	node.position = DOT.position
	node.material = paint
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(node)


func _dot_texture() -> Texture2D:
	if _dot == null:
		_dot = ImageTexture.create_from_image(Image.create_empty(4, 4, true, Image.FORMAT_RGBA8))
	return _dot
