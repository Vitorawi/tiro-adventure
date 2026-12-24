class_name RecipeBookUi
extends RefCounted
## Livro de receitas: dados e atalhos (a tela é `RecipeBookPanel`, no padrão da cozinha v2, refeita em 03/12/2026).
## Aqui ficam as consultas puras do livro (pratos conhecidos e por descobrir, progresso por tipo, combinações por inventar), as
## frases de maestria e de sabor e as ações dos botões; `open`/`open_kitchen` abrem o livro e levam ao fogão.

const TYPE_ORDER: Array[String] = ["papinha", "sopinha", "mingau", "petisco", "biscoito"]
const ART_DIR := "res://assets/sprites/ui/recipe_book/rb_"


# --- Dados ---------------------------------------------------------------------------------------

static func _types() -> Array[String]:
	var result: Array[String] = []
	var all: Array = DishRules.types()
	for id: String in TYPE_ORDER:
		if id in all and GameState.dish_type_open(id):
			result.append(id)
	for id: Variant in all:
		if str(id) not in result and str(id) not in TYPE_ORDER and GameState.dish_type_open(str(id)):
			result.append(str(id))
	return result


## Todos os tipos de prato (abertos ou não) na ordem do livro: os que ainda não abriram aparecem apagados com cadeado.
static func all_types() -> Array[String]:
	var result: Array[String] = []
	var all: Array = DishRules.types()
	for id: String in TYPE_ORDER:
		if id in all:
			result.append(id)
	for id: Variant in all:
		if str(id) not in result:
			result.append(str(id))
	return result


## Ingredientes que o jogador já pode ter visto (abertos no capítulo atual).
static func _shown_ingredients() -> Array:
	var open := DishRules.available(mini(GameState.DAY_LIMIT_BOOK, GameState.content_day()))
	var result: Array = []
	for id: String in DishRules.order():
		if id in open:
			result.append(id)
	return result


static func _level(key: String) -> int:
	var name := str(GameState.recipe_mastery(key).get("name", ""))
	var rows: Array = Database.recipe_book.mastery
	for i in rows.size():
		if str(rows[i].name) == name:
			return i
	return 0


static func _missing(inputs: Dictionary) -> int:
	var total := 0
	for item: String in inputs:
		total += maxi(0, int(inputs[item]) - GameState.inventory.count(item))
	return total


## Pratos para mostrar: os conhecidos (receitas e pratos feitos) e os com nome ainda não feitos. Com a Panela
## vazia vale só o tipo da aba; com ingredientes na Panela entram os pratos de todos os tipos que levam todos eles.
static func entries(selected: Array, type_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var known_keys := {}
	for row: Dictionary in GameState.recipe_book_rows([]):
		known_keys[GameState.dish_key(str(row.type), row.ingredients)] = true
		if selected.is_empty() and str(row.type) != type_id:
			continue
		if not selected.all(func(id: String) -> bool: return id in row.ingredients):
			continue
		var entry := row.duplicate()
		entry["known"] = true
		entry["level"] = _level(str(row.key))
		result.append(entry)
	var open := _shown_ingredients()
	for named: Dictionary in Database.dishes.named:
		if bool(named.get("secret", false)):
			continue
		var type := str(named.type)
		var key := GameState.dish_key(type, named.ingredients)
		if known_keys.has(key) or not GameState.dish_type_open(type):
			continue
		if selected.is_empty() and type != type_id:
			continue
		if not selected.all(func(id: String) -> bool: return id in named.ingredients):
			continue
		if not named.ingredients.all(func(id: String) -> bool: return id in open):
			continue
		var ingredients := DishRules.canon(named.ingredients)
		var inputs := GameState.dish_inputs(ingredients)
		result.append({"key": key, "type": type, "ingredients": ingredients, "known": false, "level": -1,
			"name": "?", "item": DishRules.icon_item(type, ingredients), "inputs": inputs, "missing": _missing(inputs), "stars": 0})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var can_a := int(a.missing) == 0
		var can_b := int(b.missing) == 0
		if can_a != can_b:
			return can_a
		if bool(a.known) != bool(b.known):
			return bool(a.known)
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	return result


static func find_entry(key: String) -> Dictionary:
	for type_id: String in _types():
		for entry: Dictionary in entries([], type_id):
			if str(entry.key) == key:
				return entry
	return {}


## Pratos com nome (sem os secretos) de um tipo: [feitos, total].
static func type_progress(type_id: String) -> Vector2i:
	var known := {}
	for row: Dictionary in GameState.recipe_book_rows([]):
		known[GameState.dish_key(str(row.type), row.ingredients)] = true
	var done := 0
	var total := 0
	for named: Dictionary in Database.dishes.named:
		if str(named.type) != type_id or bool(named.get("secret", false)):
			continue
		total += 1
		if known.has(GameState.dish_key(type_id, named.ingredients)):
			done += 1
	return Vector2i(done, total)


## Combinações sem nome ainda por inventar (do tipo, ou de todos com a Panela cheia).
static func invent_count(selected: Array, type_id: String) -> int:
	var known := {}
	for row: Dictionary in GameState.recipe_book_rows([]):
		known[GameState.dish_key(str(row.type), row.ingredients)] = true
	var total := 0
	for entry: Dictionary in GameState._recipe_combinations():
		if selected.is_empty() and str(entry.type) != type_id:
			continue
		if not selected.all(func(id: String) -> bool: return id in entry.ingredients):
			continue
		if known.has(GameState.dish_key(str(entry.type), entry.ingredients)):
			continue
		if not DishRules.named(str(entry.type), entry.ingredients).is_empty():
			continue
		total += 1
	return total


# --- Arte ---

static func art(name: String) -> Texture2D:
	var path := ART_DIR + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Desenho de um prato do Livro: conhecido mostra o prato montado (ou a ilustração própria da receita fixa);
## por descobrir fica com a tigela "?".
static func dish_texture(entry: Dictionary) -> Texture2D:
	if not bool(entry.get("known", true)):
		return bowl_texture(str(entry.type), false)
	var picture: Texture2D = null
	if str(entry.get("recipe", "")) != "":
		picture = StationWood.food_texture(str(entry.item))
	if picture == null:
		picture = DishArt.compose(str(entry.type), entry.ingredients)
	return picture if picture != null else bowl_texture(str(entry.type))


## Tigela ilustrada do tipo (ou a da receita nova); tipo sem arte própria usa o ícone do prato.
static func bowl_texture(type_id: String, known: bool = true) -> Texture2D:
	var texture := art("bowl_" + type_id) if known else art("bowl_new")
	if texture != null:
		return texture
	var item := str(DishRules.type_def(type_id).get("icon_item", ""))
	var food := StationWood.food_texture(item)
	return food if food != null else Database.item_icon(item)


## Quanto o próximo nível de maestria dá a mais (texto curto).
static func level_gain(index: int) -> String:
	var rows: Array = Database.recipe_book.mastery
	var row: Dictionary = rows[index]
	var before: Dictionary = rows[index - 1]
	var parts: Array[String] = []
	if int(row.stars) > int(before.stars):
		parts.append("%d estrelas" % int(row.stars))
	if float(row.time) < float(before.time):
		parts.append("%d%% menos tempo" % roundi((1.0 - float(row.time)) * 100.0))
	if int(row.get("gift_every", 0)) > 0 and int(row.get("gift_every", 0)) != int(before.get("gift_every", 0)):
		parts.append("porção extra a cada %d" % int(row.gift_every))
	if float(row.get("gesture_scale", 1.0)) > float(before.get("gesture_scale", 1.0)):
		parts.append("Cozinhar junto mais fácil")
	return ", ".join(parts)


static func taste_line(entry: Dictionary) -> String:
	var taste := str(Database.dishes.tastes.get(DishRules.taste(entry.ingredients), ""))
	var tasted := str(GameState.week.recipe_book.get("tasted", {}).get(GameState._book_taste_key(str(entry.key)), ""))
	var reaction := GameState.taste_line(tasted) if tasted != "" else ""
	return "%s · %s" % [taste, reaction] if reaction != "" else taste


# --- Ações dos botões ---

static func queue_entry(entry: Dictionary) -> void:
	var recipe := str(entry.get("recipe", ""))
	var error := GameState.cook_known_dish(str(entry.key)) if recipe == "" else GameState.cook(recipe)
	Events.toast_requested.emit("Prato na fila!" if error == "" else error)


## Leva à origem de um ingrediente (ou explica de onde vem).
static func fetch_item(item: String, ingredient: String) -> void:
	var origin: Dictionary = Database.recipe_book.ingredients.get(ingredient, {})
	if not origin.is_empty():
		Places.go(origin.go)
	else:
		TaskHelp.open("item", item)


## Leva à origem do primeiro ingrediente que falta (ou explica de onde vem).
static func fetch_missing(entry: Dictionary) -> void:
	var inputs: Dictionary = entry.inputs
	for item: String in inputs:
		if GameState.inventory.count(item) >= int(inputs[item]):
			continue
		var ingredient := DishRules.ingredient_of_item(item)
		var origin: Dictionary = Database.recipe_book.ingredients.get(ingredient, {})
		if not origin.is_empty():
			Places.go(origin.go)
		else:
			TaskHelp.open("item", item)
		return



## Abre o Livro de receitas (tela própria, no mesmo molde do fogão). `filter` = "secrets" abre direto as receitas secretas.
static func open(filter: String = "") -> RecipeBookPanel:
	PetNotebook.visit("recipes")
	return RecipeBookPanel.open(filter)


static func close_current(immediate: bool = false) -> void:
	RecipeBookPanel.close_current(immediate)


static func open_kitchen(focus: String) -> void:
	RecipeBookPanel.close_current(true)
	Places.go({"world": "house", "place": "cookbook:" + focus})
