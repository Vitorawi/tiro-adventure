class_name DishArt
extends RefCounted
## Desenho dos pratos montado por peças (docs/plans/cozinha/PRATOS_PECAS.md): recipiente do tipo, cor da mistura e
## ingredientes por cima. Peças e `data/dish_art.json` saem de `tools/pratos_pecas_art.py --instalar`.
##
## Só operações C++ de `Image` (nada de laço por pixel: travaria o iPhone). As peças são importadas como `Image`
## (sem ler textura da GPU) e cada uma carrega uma vez; o prato pronto fica em cache por tipo + ingredientes (as
## estrelas não mudam o desenho). A textura já sai recortada na caixa opaca (meta `tight`).

const DIR := HomeUi.DIR + "dish/"
const CACHE_LIMIT := 120
const GOROROBA := "gororoba"
const PAGE := Vector2i(208, 176)  # moldura dos pratos do Livro

static var _cache: Dictionary = {}  # "tipo:ing+ing" -> ImageTexture, na ordem de uso (o primeiro é o mais antigo)
static var _images: Dictionary = {}  # nome da peça -> Image RGBA8
static var _specs: Dictionary = {}  # item -> {type, ingredients} ou {} (não é prato montado)
static var _specs_source: Dictionary = {}  # `Database.recipes` que alimentou `_specs`


static func data() -> Dictionary:
	return Database.dish_art


## Desenho do item, ou null se ele não é um prato montado por peças.
static func texture(item_id: String) -> Texture2D:
	var info := spec(item_id)
	return compose(str(info.type), info.ingredients) if not info.is_empty() else null


## {type, ingredients (sem repetir, na ordem canônica)} do item: prato dinâmico `dish_*`, Gororoba, ou a receita fixa
## com `dish_type` que não tem `food_<item>.png` próprio (ou está em `override_art`). {} nos outros itens.
static func spec(item_id: String) -> Dictionary:
	if not is_same(_specs_source, Database.recipes):
		_specs_source = Database.recipes
		_specs.clear()
	if _specs.has(item_id):
		return _specs[item_id]
	var result := {}
	if item_id != "" and item_id == str(Database.dishes.get("gororoba", {}).get("item", "")):
		result = {"type": GOROROBA, "ingredients": []}
	elif item_id.begins_with(DishRules.PREFIX):
		var info := DishRules.parse(item_id)
		if not info.is_empty():
			result = {"type": str(info.type), "ingredients": unique(info.ingredients)}
	elif item_id != "" and (item_id in data().get("override_art", []) or not ResourceLoader.exists(HomeUi.DIR + "food_%s.png" % item_id)):
		result = _recipe_spec(item_id)
	_specs[item_id] = result
	return result


static func _recipe_spec(item_id: String) -> Dictionary:
	for recipe_id: String in Database.recipes:
		var recipe: Dictionary = Database.recipes[recipe_id]
		if str(recipe.get("dish_type", "")) == "" or Database.recipe_output(recipe) != item_id:
			continue
		var ingredients: Array[String] = []
		for input: Variant in recipe.get("inputs", {}):
			var ingredient := DishRules.ingredient_of_item(str(input))
			if ingredient != "":  # farinha e afins não aparecem no prato
				ingredients.append(ingredient)
		if not ingredients.is_empty():
			return {"type": str(recipe.dish_type), "ingredients": unique(ingredients)}
	return {}


static func unique(ingredients: Array) -> Array[String]:
	return DishRules.distinct(ingredients)


static func cache_key(type: String, ingredients: Array) -> String:
	return "%s:%s" % [type, "+".join(PackedStringArray(unique(ingredients)))]


## Cor da comida do recipiente: média das cores com peso; assados puxam para o dourado.
static func mix_color(type: String, ingredients: Array) -> Color:
	var colors: Dictionary = data().get("ingredients", {})
	if type == GOROROBA:
		return _rgb(data().get("gororoba", {}).get("color", []))
	var sum := Vector3.ZERO
	var total := 0.0
	for ingredient: String in unique(ingredients):
		var def: Dictionary = colors.get(ingredient, {})
		var weight := float(def.get("weight", 0.0))
		var rgb: Array = def.get("color", [0, 0, 0])
		sum += Vector3(float(rgb[0]), float(rgb[1]), float(rgb[2])) * weight
		total += weight
	var baked: Dictionary = data().get("baked", {})
	var gold: Array = baked.get("color", [0, 0, 0])
	var golden := Vector3(float(gold[0]), float(gold[1]), float(gold[2]))
	var mixed := sum / total if total > 0.0 else golden
	if type in baked.get("types", []):
		mixed = mixed.lerp(golden, float(baked.get("mix", 0.0)))
	return Color(mixed.x / 255.0, mixed.y / 255.0, mixed.z / 255.0)


static func _rgb(value: Array) -> Color:
	if value.size() < 3:
		return Color.BLACK
	return Color(float(value[0]) / 255.0, float(value[1]) / 255.0, float(value[2]) / 255.0)


## Lugares das peças: [[x, y da base, largura]] em fração da área da comida, de trás para a frente.
static func spots(type: String, count: int) -> Array:
	var wet: Dictionary = data().get("spots", {}).get("wet", {})
	var table: Dictionary = wet if type in data().get("wet_types", []) else data().get("spots", {}).get("dry", {})
	if count <= 0:
		return []
	return table.get(str(count), wet.get(str(mini(count, wet.size())), []))


static func piece(name: String) -> Image:
	if _images.has(name):
		return _images[name]
	var path := DIR + name + ".png"
	var source := load(path) as Image if ResourceLoader.exists(path) else null
	var image: Image = null
	if source != null:
		image = source.duplicate() as Image
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		if name.begins_with("ing_"):
			image.fix_alpha_edges()  # sem franja escura ao reduzir
	_images[name] = image
	return image


## Monta o prato do tipo com os ingredientes (repetido conta uma vez). null se faltar peça ou o tipo não existir.
static func compose(type: String, ingredients: Array) -> Texture2D:
	var list := unique(ingredients)
	var key := cache_key(type, list)
	if _cache.has(key):
		var cached: ImageTexture = _cache[key]
		_cache.erase(key)
		_cache[key] = cached
		return cached
	var image := compose_image(type, list)
	if image == null:
		return null
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	result.set_meta("tight", true)
	result.set_meta("dish", key)
	_cache[key] = result
	while _cache.size() > CACHE_LIMIT:
		_cache.erase(_cache.keys()[0])
	return result


## O prato na moldura do Livro de receitas (`frame`): o recipiente sempre do mesmo tamanho e na mesma linha.
static func compose_page(type: String, ingredients: Array) -> Texture2D:
	return _page_texture(_draw_dish(type, ingredients, null, []))


## Onde estão os ingredientes `shown` nesse prato, na mesma moldura (branco = pintar): o resto fica a lápis.
static func compose_marks(type: String, ingredients: Array, shown: Array) -> Texture2D:
	var base := piece("base_" + type)
	if base == null:
		return null
	var marks := Image.create_empty(base.get_width(), base.get_height() + int(base.get_height() * float(data().get("pad", 0.0))), false, Image.FORMAT_RGBA8)
	marks.fill(Color.BLACK)
	return _page_texture(marks if _draw_dish(type, ingredients, marks, shown) != null else null)


static func _page_texture(whole: Image) -> Texture2D:
	if whole == null:
		return null
	var image := whole.get_region(Rect2i(0, whole.get_height() - PAGE.y, PAGE.x, PAGE.y))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A montagem em si (recortada na caixa opaca, sem mipmaps).
static func compose_image(type: String, ingredients: Array) -> Image:
	var canvas := _draw_dish(type, ingredients, null, [])
	return canvas.get_region(canvas.get_used_rect()) if canvas != null else null


## O prato inteiro, sem recorte. `marks` recebe a sombra branca dos ingredientes `shown` (os da frente cobrem os de trás).
static func _draw_dish(type: String, ingredients: Array, marks: Image, shown: Array) -> Image:
	var base := piece("base_" + type)
	var mask := piece("mask_" + type)
	var rect: Array = data().get("food_rects", {}).get(type, [])
	if base == null or mask == null or rect.size() < 4:
		return null
	var wet: bool = type in data().get("wet_types", [])
	var size := base.get_size()
	var pad := int(size.y * float(data().get("pad", 0.0)))
	var whole := Rect2i(Vector2i.ZERO, size)
	var canvas := Image.create_empty(size.x, size.y + pad, false, Image.FORMAT_RGBA8)
	var fill := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	fill.fill(mix_color(type, ingredients))
	canvas.blend_rect_mask(fill, mask, whole, Vector2i(0, pad))
	canvas.blend_rect(base, whole, Vector2i(0, pad))

	var list := unique(ingredients)
	var places := spots(type, list.size())
	var shade := piece("shadow")
	var food_pos := Vector2(float(rect[0]), float(rect[1]) + pad)
	var food_size := Vector2(float(rect[2]) - float(rect[0]), float(rect[3]) - float(rect[1]))
	var tall := float(data().get("tall", 1.0))
	var box: Array = data().get("shadow", {}).get("box", [0, 0, 1, 0.3])
	var grow: Array = data().get("shadow", {}).get("grow", [1, 1])
	for index in mini(list.size(), places.size()):
		var source := piece("ing_%s_%s" % [list[index], "wet" if wet else "dry"])
		if source == null:
			return null
		var spot: Array = places[index]
		var scale := float(spot[2]) * float(data().get("bigger", {}).get(list[index], 1.0)) * food_size.x \
				/ maxf(source.get_width(), source.get_height() * tall)
		var part := source.duplicate() as Image
		part.resize(maxi(1, roundi(source.get_width() * scale)), maxi(1, roundi(source.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
		var part_size := Vector2(part.get_size())
		var at := Vector2(food_pos.x + float(spot[0]) * food_size.x - part_size.x / 2.0, food_pos.y + float(spot[1]) * food_size.y - part_size.y)
		# Sombra na comida (ou no pratinho): recortada para não sobrar fora do recipiente.
		if shade != null:
			var inner := Vector2(part_size.x * float(box[2]), part_size.y * float(box[3]))
			var outer := inner * Vector2(float(grow[0]), float(grow[1]))
			var shadow_at := Vector2i((at + part_size * Vector2(float(box[0]), float(box[1])) - (outer - inner) / 2.0).round())
			var shadow := shade.duplicate() as Image
			shadow.resize(maxi(1, roundi(outer.x)), maxi(1, roundi(outer.y)), Image.INTERPOLATE_BILINEAR)
			var area := Rect2i(shadow_at, shadow.get_size())
			var clip := mask.get_region(Rect2i(area.position - Vector2i(0, pad), area.size)) if wet else canvas.get_region(area)
			canvas.blend_rect_mask(shadow, clip, Rect2i(Vector2i.ZERO, shadow.get_size()), shadow_at)
		if wet:
			at.y += roundf(part_size.y * float(data().get("sink", 0.0)))
		canvas.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(at.round()))
		if marks != null:
			var ink := Image.create_empty(part.get_width(), part.get_height(), false, Image.FORMAT_RGBA8)
			ink.fill(Color.WHITE if list[index] in shown else Color.BLACK)
			marks.blend_rect_mask(ink, part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(at.round()))
	return canvas


## Esvazia os caches (teste).
static func clear_cache() -> void:
	_cache.clear()
	_images.clear()
	_specs.clear()


static func cache_size() -> int:
	return _cache.size()
