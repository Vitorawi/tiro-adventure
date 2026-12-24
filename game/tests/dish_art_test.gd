extends SceneTree
## Pratos montados por peças (docs/plans/cozinha/PRATOS_PECAS.md): dados e peças, as 698 combinações do motor, a
## montagem de todos os desenhos diferentes, cache, pratos das receitas fixas, o que não é prato e o tempo por prato.
##   godot --headless --path game -s res://tests/dish_art_test.gd
var _failures: int = 0
var db: Node
var art: Script
var rules: Script
var wood: Script
var kit: Script


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("DISH ART: " + message)


func _run() -> void:
	db = root.get_node("Database")
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	art = load("res://scripts/ui/dish_art.gd")
	rules = load("res://scripts/state/dish_rules.gd")
	wood = load("res://scripts/ui/station_wood.gd")
	kit = load("res://scripts/ui/ui_kit.gd")
	_data()
	_combinations()
	_compose_all()
	_items()
	_map_sizes()
	_cache()
	print("DISH ART TEST: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _data() -> void:
	var problems: Array = db.call("dish_art_problems")
	_check(problems.is_empty(), "dish_art.json e peças coerentes: %s" % [problems])
	for type: String in ["papinha", "sopinha", "mingau", "petisco", "biscoito", "gororoba"]:
		var base: Image = art.call("piece", "base_" + type)
		var mask: Image = art.call("piece", "mask_" + type)
		_check(base != null and mask != null and base.get_size() == mask.get_size() and base.get_width() == 208, "%s: base e máscara de 208 px" % type)
		var rect: Array = db.get("dish_art").food_rects[type]
		var area := Rect2i(int(rect[0]), int(rect[1]), int(rect[2]) - int(rect[0]), int(rect[3]) - int(rect[1]))
		_check(Rect2i(Vector2i.ZERO, base.get_size()).encloses(area) and area.size.x > 100 and area.size.y > 50, "%s: área da comida dentro da base %s" % [type, area])
		_check(mask.get_used_rect().encloses(area), "%s: máscara cobre a área da comida" % type)


func _combinations() -> void:
	var combos: Array = rules.call("combinations", 99)
	_check(combos.size() == 698, "698 combinações (%d)" % combos.size())
	var colors: Dictionary = db.get("dish_art").ingredients
	for entry: Dictionary in combos:
		var id: String = rules.call("make_id", entry.type, entry.ingredients, 2)
		var info: Dictionary = art.call("spec", id)
		var list: Array = info.get("ingredients", [])
		var ok: bool = info.get("type", "") == entry.type and not list.is_empty() and (art.call("spots", entry.type, list.size()) as Array).size() == list.size()
		for ingredient: String in list:
			ok = ok and colors.has(ingredient)
		var color: Color = art.call("mix_color", entry.type, list)
		var key: String = art.call("cache_key", entry.type, entry.ingredients)
		if not (ok and color.v > 0.2 and key == art.call("cache_key", entry.type, list)):
			_check(false, "combinação sem desenho: %s" % id)
			return


func _compose_all() -> void:
	var unique: Dictionary = {}
	for entry: Dictionary in rules.call("combinations", 99):
		unique[art.call("cache_key", entry.type, entry.ingredients)] = entry
	unique["gororoba:"] = {"type": "gororoba", "ingredients": []}
	var used := {}
	var counts := {}
	var smallest := Vector2i(999, 999)
	var largest := Vector2i.ZERO
	var started := Time.get_ticks_usec()
	for entry: Dictionary in unique.values():
		var image: Image = art.call("compose_image", entry.type, entry.ingredients)
		if image == null or image.is_empty():
			_check(false, "não montou %s %s" % [entry.type, entry.ingredients])
			return
		image.generate_mipmaps()
		ImageTexture.create_from_image(image)
		var list: Array = art.call("unique", entry.ingredients)
		for ingredient: String in list:
			used[ingredient] = true
		counts[list.size()] = true
		smallest = smallest.min(image.get_size())
		largest = largest.max(image.get_size())
	var average := (Time.get_ticks_usec() - started) / 1000.0 / unique.size()
	print("DISH ART: %d desenhos, %.2f ms por prato (com mipmaps e textura), de %s a %s" % [unique.size(), average, smallest, largest])
	_check(used.size() == 15, "os 15 ingredientes aparecem (%d)" % used.size())
	_check(counts.has(1) and counts.has(2) and counts.has(3), "pratos de 1, 2 e 3 ingredientes")
	_check(smallest.x >= 180 and largest.x <= 208 and largest.y <= 208, "recorte sem cortar o recipiente (%s a %s)" % [smallest, largest])
	_check(average < 8.0, "menos de 8 ms por prato (%.2f)" % average)


func _items() -> void:
	art.call("clear_cache")
	var started := Time.get_ticks_usec()
	var dish: Texture2D = db.call("item_icon", "dish_papinha_cenoura+ovo_1")
	print("DISH ART: primeiro prato (carregando peças) %.1f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	started = Time.get_ticks_usec()
	db.call("item_icon", "dish_sopinha_cenoura+batata+abobrinha_1")
	print("DISH ART: prato seguinte (peças novas) %.1f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	_check(dish != null and dish.get_width() >= 180 and dish.get_image().has_mipmaps(), "textura do prato com mipmaps")
	_check(not kit.call("is_pixel", dish) and kit.call("filter_for", dish) == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "filtro suave")
	_check(dish == db.call("item_icon", "dish_papinha_cenoura+ovo_3"), "as estrelas não mudam o desenho (cache)")
	_check(dish == wood.call("food_texture", "dish_papinha_cenoura+ovo_1"), "StationWood usa o mesmo desenho")
	# Receitas fixas sem ilustração própria (e as duas tigelas que mudaram) montam o prato.
	for item: String in ["egg_mash", "banana_mash", "fish_mash", "fish_stew", "oat_biscuit", "lambari_crunch", "mashed_potato", "pumpkin_mash", "gororoba"]:
		var picture: Texture2D = wood.call("food_texture", item)
		_check(picture != null and picture.has_meta("dish"), "%s usa as peças" % item)
		_check(picture == db.call("item_icon", item), "%s igual no ícone" % item)
	for item: String in ["puppy_mash", "vegetable_soup", "milk_porridge", "apple_biscuit", "carrot_snack"]:
		var picture: Texture2D = wood.call("food_texture", item)
		_check(picture != null and picture.resource_path.ends_with("food_%s.png" % item), "%s mantém a ilustração própria" % item)
	for item: String in ["carrot", "egg", "wood", "", "nada_disso", "dish_papinha_xyz_1", "dog_food"]:
		_check(art.call("texture", item) == null, "%s não é prato montado" % item)


## No mapa (balão do amigo, estação pronta, desejo) o prato tem o tamanho de um ícone comum e não fica achatado.
func _map_sizes() -> void:
	for item: String in ["dish_sopinha_cenoura+batata+abobrinha_1", "carrot"]:
		var icon: Texture2D = db.call("item_icon", item)
		var sprite := Sprite2D.new()
		kit.call("fit_sprite", sprite, icon, 32.0)
		var shown := icon.get_size() * sprite.scale
		_check(is_equal_approx(maxf(shown.x, shown.y), 32.0), "%s: 32 px no mapa (%s)" % [item, shown])
		_check(sprite.texture_filter == kit.call("filter_for", icon), "%s: filtro certo no mapa" % item)
		var rect: Rect2 = kit.call("fit_rect", icon, Vector2(50, 50), 32.0)
		_check(is_equal_approx(rect.size.aspect(), icon.get_size().aspect()) and rect.get_center().is_equal_approx(Vector2(50, 50)), "%s: balão sem deformar" % item)
		sprite.free()


func _cache() -> void:
	art.call("clear_cache")
	var first: Texture2D = art.call("compose", "papinha", ["ovo", "cenoura"])
	_check(first == art.call("compose", "papinha", ["cenoura", "ovo", "ovo"]), "ordem e repetição não criam outro desenho")
	var limit: int = art.get_script_constant_map()["CACHE_LIMIT"]
	var made := 0
	for entry: Dictionary in rules.call("combinations", 99):
		art.call("compose", entry.type, entry.ingredients)
		made += 1
		if made > limit + 60:
			break
	_check(int(art.call("cache_size")) <= limit, "cache com limite (%d)" % art.call("cache_size"))
