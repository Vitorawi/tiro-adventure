class_name CookArt
extends RefCounted
## Texturas do Cozinhar junto e o que é calculado UMA vez a partir delas (perfil das tiras, silhuetas das peças,
## ícones ampliados sem borrar, degradês). Tudo fica em cache: nada é criado por quadro.

const V3 := "res://assets/sprites/ui/cook_together/v3/%s.png"
const OLD := "res://assets/sprites/ui/cook_together/%s.png"
const OLD_NAMES := ["board", "carrot", "cube_1", "cube_2", "cube_3", "hand", "puree", "slice_1", "slice_2", "slice_3", "sparkle", "steam"]
const SIL_PAD := 14

static var _textures: Dictionary = {}
static var _strips: Dictionary = {}
static var _silhouettes: Dictionary = {}
static var _icons: Dictionary = {}
static var _gradients: Dictionary = {}


## Solta tudo ao fechar o minigame (a memória do celular é pouca; ~60 MB ficavam presos até fechar o jogo).
static func release() -> void:
	_textures.clear()
	_strips.clear()
	_silhouettes.clear()
	_icons.clear()
	_gradients.clear()


static func tex(name: String) -> Texture2D:
	if not _textures.has(name):
		if "/" in name:  # peça de outra tela do jogo, ex.: "leash/hud/track"
			_textures[name] = load("res://assets/sprites/ui/%s.png" % name)
		else:
			_textures[name] = load((OLD if name in OLD_NAMES else V3) % name)
	return _textures[name]


## Pílula em três fatias: as pontas (`cap` pixels da arte) não esticam.
static func pill(on: CanvasItem, name: String, rect: Rect2, cap: float, alpha: float = 1.0) -> void:
	var texture := tex(name)
	var full := texture.get_size()
	var c := minf(cap * rect.size.y / full.y, rect.size.x / 2.0)
	var tint := Color(1, 1, 1, alpha)
	on.draw_texture_rect_region(texture, Rect2(rect.position, Vector2(c, rect.size.y)), Rect2(0, 0, cap, full.y), tint)
	if rect.size.x > c * 2.0:
		on.draw_texture_rect_region(texture, Rect2(rect.position + Vector2(c, 0), Vector2(rect.size.x - c * 2.0, rect.size.y)), Rect2(cap, 0, full.x - cap * 2.0, full.y), tint)
	on.draw_texture_rect_region(texture, Rect2(rect.end.x - c, rect.position.y, c, rect.size.y), Rect2(full.x - cap, 0, cap, full.y), tint)


static func height_for(texture: Texture2D, width: float) -> float:
	return width * texture.get_height() / float(texture.get_width())


static func _image(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Tira de cortar: {tex, prof: [topo, altura] por coluna}. `straighten` endireita a banana coluna a coluna.
static func strip(name: String, straighten: bool) -> Dictionary:
	if _strips.has(name):
		return _strips[name]
	var texture := tex(name)
	var image := _image(texture)
	var w := image.get_width()
	var h := image.get_height()
	var data := image.get_data()
	var profile := PackedVector2Array()
	for x in w:
		var first := -1
		var last := -1
		for y in h:
			if data[(y * w + x) * 4 + 3] > 120:
				if first < 0:
					first = y
				last = y
		profile.append(Vector2(h / 2.0, 0) if first < 0 else Vector2(first, last - first + 1))
	if straighten:
		var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		for x in w:
			var mid := profile[x].x + profile[x].y / 2.0
			if profile[x].y > 0:
				out.blit_rect(image, Rect2i(x, 0, 1, h), Vector2i(x, roundi(h / 2.0 - mid)))
			profile[x] = Vector2(h / 2.0 - profile[x].y / 2.0, profile[x].y)
		out.generate_mipmaps()
		texture = ImageTexture.create_from_image(out)
	_strips[name] = {"tex": texture, "prof": profile}
	return _strips[name]


## Silhuetas de uma peça do desenho: {fill, white, gold}, cada uma com `SIL_PAD` de folga em volta.
static func silhouettes(name: String) -> Dictionary:
	if _silhouettes.has(name):
		return _silhouettes[name]
	var source := _image(tex(name))
	var size := source.get_size()
	var full := Vector2i(size.x + SIL_PAD * 2, size.y + SIL_PAD * 2)
	var rect := Rect2i(Vector2i.ZERO, size)
	var make := func(color: Color, grow: int) -> ImageTexture:
		var out := Image.create_empty(full.x, full.y, false, Image.FORMAT_RGBA8)
		var paint := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		paint.fill(color)
		if grow > 0:
			for i in 16:
				var offset := Vector2.from_angle(i / 16.0 * TAU) * grow
				out.blit_rect_mask(paint, source, rect, Vector2i(SIL_PAD, SIL_PAD) + Vector2i(offset.round()))
			var hole := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
			out.blit_rect_mask(hole, source, rect, Vector2i(SIL_PAD, SIL_PAD))
		else:
			out.blit_rect_mask(paint, source, rect, Vector2i(SIL_PAD, SIL_PAD))
		out.generate_mipmaps()
		return ImageTexture.create_from_image(out)
	_silhouettes[name] = {"fill": make.call(Color("fff6d0"), 0), "white": make.call(Color.WHITE, 9), "gold": make.call(Color("ffe14a"), 12),
		"dark": make.call(Color("5a2604"), 0)}
	return _silhouettes[name]


## Ícone de um item sem arte própria de cozinha: a ilustração da comida, ou o desenho pequeno ampliado em número
## inteiro (vizinho mais próximo, uma vez só), para ficar grande e nítido.
static func item_icon(item: String) -> Texture2D:
	if _icons.has(item):
		return _icons[item]
	var texture: Texture2D = StationWood.food_texture(item)
	if texture == null:
		texture = Database.item_icon(item)
		if texture != null and texture.get_width() < 160:
			var image := _image(texture)
			var factor := ceili(192.0 / maxf(image.get_width(), image.get_height()))
			image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
			image.generate_mipmaps()
			texture = ImageTexture.create_from_image(image)
	_icons[item] = texture
	return texture


## Degradê redondo (centro claro, borda escura) para a sopa e o molho; um por cor.
static func radial(center: Color, middle: Color, edge: Color) -> GradientTexture2D:
	var key := "%s%s%s" % [center.to_html(), middle.to_html(), edge.to_html()]
	if not _gradients.has(key):
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
		gradient.colors = PackedColorArray([center, middle, edge])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.46)
		texture.fill_to = Vector2(1.0, 0.46)
		texture.width = 128
		texture.height = 128
		_gradients[key] = texture
	return _gradients[key]


static func glow() -> GradientTexture2D:
	return radial(Color(1.0, 0.93, 0.47, 0.95), Color(1.0, 0.85, 0.25, 0.45), Color(1.0, 0.78, 0.16, 0.0))
