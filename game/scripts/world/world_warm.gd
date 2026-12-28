class_name WorldWarm
extends Node2D
## Prepara um mundo cheio (o Sítio, a Praça) enquanto a pessoa ainda está em outro lugar, um pedacinho por vez, para a
## chegada não parar a tela: carrega os desenhos pesados e desenha uma vez, do tamanho de um ponto, cada desenho e cada
## efeito. É no primeiro uso que o navegador monta um efeito e guarda um desenho na placa de vídeo, e tudo isso junto
## levava mais de um segundo. Fica atrás da sala, então ninguém vê. Os efeitos quase não ocupam memória: são montados uma
## vez, com calma, ainda na tela do Tiro (`step_effects`), e ficam. Os desenhos saem com `cool`.

enum { PICTURE, MESH, CROWD }

## Efeitos de cada mundo, montados do jeito em que vão ser usados: num desenho comum, numa malha ou num desenho repetido.
const EFFECTS := {
	"farm": {"farm_grass": MESH, "farm_ground": MESH, "farm_river": MESH, "farm_bank": MESH, "farm_tuft": CROWD, "farm_valley": MESH, "farm_field": MESH,
		"farm_front": PICTURE, "park_plant": PICTURE, "park_glow": PICTURE, "plot_wet": PICTURE},
	"park": {"park_valley": MESH, "park_shade": PICTURE, "park_plant": PICTURE, "park_fountain": PICTURE, "park_glow": PICTURE,
		"park_tree": MESH, "park_string": MESH, "park_tuft": MESH, "park_ray": MESH,
		"park_puff": CROWD, "park_flock": CROWD, "park_petal": CROWD},
}
const DOT := Rect2(2, 2, 1, 1)

## Mundo -> desenhos já preparados, à espera de a pessoa entrar nele.
static var _kept: Dictionary = {}
## Os efeitos já montados.
static var _paints: Dictionary = {}
## Mundo -> os arquivos que ele usa, lidos dos dados uma vez só.
static var _files: Dictionary = {}

var _dot: Texture2D


## Prepara o próximo que falta do mundo; falso quando já está tudo pronto.
func step(world: String) -> bool:
	var perf := PerfRecorder.begin()
	var more := _next_picture(world) or step_effects(world)
	PerfRecorder.end("world.warm", perf)
	return more


## Só os efeitos; falso quando já estão todos montados.
func step_effects(world: String) -> bool:
	for effect: String in EFFECTS[world]:
		if not _paints.has(effect):
			var paint := ShaderMaterial.new()
			paint.shader = load("res://assets/shaders/%s.gdshader" % effect)
			_paints[effect] = paint
			_show(_dot_texture(), paint, EFFECTS[world][effect])
			return true
	return false


## A sala já segura o que é dela (ou a pessoa foi embora sem entrar).
static func cool(world: String) -> void:
	_kept.erase(world)


func _next_picture(world: String) -> bool:
	var kept: Dictionary = _kept.get_or_add(world, {})
	if not _files.has(world):
		_files[world] = _pictures(world)
	for file: String in _files[world]:
		if not kept.has(file):
			kept[file] = load(file)
			_show(kept[file], null, PICTURE)
			return true
	return false


## A folha maior vem primeiro: a placa de vídeo leva um tempo para recebê-la, e a sala não pode esperar por isso.
static func _pictures(world: String) -> Array[String]:
	if world == "farm":
		var found: Array[String] = []
		for id: String in ["vivo.webp", "vale_0.webp", "vale_1.webp", "vale_2.webp", "campo_0.webp", "campo_1.webp", "campo_2.webp", "campo_mapa.png", "frente.webp", "chao.webp", "grama.webp", "terra.webp", "vale_nuvens.webp", "vale_ceu.png", "vale_mapa.png", "agua_malha.png"]:
			found.append(FarmLife.ART + id)
		for object: Dictionary in Database.room("farm").objects:
			if object.sprite.begins_with(FarmLife.ART) and object.sprite not in found:
				found.append(object.sprite)
		return found
	var files: Array[String] = [ParkLife.ART + "vivo.png", ParkLife.ART + "ipe.png", ParkLife.ART + "fonte.png", ParkLife.MASKS + "fonte_mascara.png",
		ParkLife.MASKS + "vale_mapa.png", ParkLife.MASKS + "ceu.png", ParkLife.MASKS + "sombra_copa.png"]
	for back: Array in Database.room_life("park_life").backs:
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
		mesh.mesh = RoomLife.unit_quad()
		mesh.texture = texture
		node = mesh
	else:
		var crowd := MultiMesh.new()
		crowd.mesh = RoomLife.unit_quad()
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
