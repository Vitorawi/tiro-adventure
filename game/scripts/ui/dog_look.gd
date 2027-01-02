class_name DogLook
extends RefCounted
## Aparência do Tiro nas telas: material da pelagem, retratos e figura de cada fase. Os caminhos vêm do `DogArt`.

static func pose_texture(body: String) -> Texture2D:
	return DogArt.still(body)

static func is_illustrated(texture: Texture2D) -> bool:
	if texture is AtlasTexture: return is_illustrated(texture.atlas)
	return texture != null and DogArt.is_illustrated(texture.resource_path)
## Corpo ilustrado das salas e altura do Tiro (unidades de sala) em cada fase: os bonecos e a régua usam o mesmo.
const FIGURES := {"newborn": ["puppy", 58.0], "puppy": ["puppy", 64.0], "teething": ["young", 70.0],
	"explorer": ["young", 75.0], "young": ["mocinho", 80.0], "adult": ["adult", 84.0]}


static func figure(phase: String = "") -> Dictionary:
	var entry: Array = FIGURES.get(phase if phase != "" else GameState.growth.phase, FIGURES.adult)
	return {"body": entry[0], "height": entry[1]}


## Liga imagens estáticas ao mesmo estado visual que os animadores, sem material compartilhado.

static func material() -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load("res://assets/shaders/tiro_coat.gdshader")
	result.set_shader_parameter("darks", load("res://assets/shaders/tiro_coat_darks.png"))
	_apply(result)
	return result


static func tint(item: CanvasItem) -> void:
	var texture: Texture2D
	if item is TextureRect: texture = item.texture
	elif item is Button: texture = item.icon
	elif item is AnimatedSprite2D and item.sprite_frames != null and item.sprite_frames.has_animation(item.animation) and item.sprite_frames.get_frame_count(item.animation) > 0:
		texture = item.sprite_frames.get_frame_texture(item.animation, item.frame)
	if is_illustrated(texture):
		item.material = null
		item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		return
	if not item.material is ShaderMaterial:
		item.material = material()
	_apply(item.material as ShaderMaterial)


static func _apply(target: ShaderMaterial) -> void:
	var look := GameState.dog_look()
	target.set_shader_parameter("coat", look.coat)
	target.set_shader_parameter("sheen", look.sheen)
	target.set_shader_parameter("reduced", Motion.reduced)


static func bind(item: CanvasItem, key: String, property: String = "texture") -> void:
	refresh(item, key, property)
	# Método do próprio nó como receptor: a conexão desaparece quando a imagem é liberada.
	if not item.has_meta("dog_look_binding"):
		var binding := DogLookImage.new()
		binding.item = item
		binding.key = key
		binding.property = property
		item.add_child(binding)
		item.set_meta("dog_look_binding", true)


static func refresh(item: CanvasItem, key: String, property: String) -> void:
	item.set(property, load(str(GameState.dog_look()[key])))
	tint(item)


class DogLookImage extends Node:
	var item: CanvasItem
	var key: String
	var property: String
	func _ready() -> void:
		Events.state_changed.connect(_refresh)
	func _refresh() -> void:
		DogLook.refresh(item, key, property)
