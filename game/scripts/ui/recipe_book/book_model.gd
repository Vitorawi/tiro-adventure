class_name BookModel
extends RefCounted
## O que o Livro de receitas mostra de cada tipo de prato. Só consulta: as regras são do `GameState` e de `RecipeTitles`.
##
## Prato: {id ("papinha:cenoura+batata"), type, items (sem repetir), key, recipe ("" = invenção), known (já fez), name, stars, made,
## order, open (a receita é conhecida, falta fazer), secret, clue (id da receita secreta com pista), shown (ingredientes à vista)}

const ORDER: Array[String] = ["papinha", "petisco", "sopinha", "biscoito", "mingau"]
const FULL := 10  # com tantos pratos de um ingrediente, o desenho dele na caixa fica todo pintado

static var _cache: Dictionary = {}
static var _cache_key := 0
static var _cache_frame := -1
static var _possible: Dictionary = {}  # capítulo -> {tipo: {"cenoura+batata": {items, key, name, named, secret}}}


static func types() -> Array[String]:
	var result: Array[String] = []
	for id: String in ORDER + DishRules.types():
		if id not in result and id in DishRules.types() and GameState.dish_type_open(id):
			result.append(id)
	return result


## Tudo de um tipo: {made: [feitos, o mais novo antes], ideas: [os que faltam], secrets: quantas receitas secretas ainda não vieram}.
static func shelf(type_id: String) -> Dictionary:
	if _cache_frame != Engine.get_process_frames():  # a conferência custa alguns milésimos: uma por quadro
		_cache_frame = Engine.get_process_frames()
		var key := hash([GameState.week.dishes, GameState.week.recipe_book, GameState.content_day(), GameState.chef_skill("sniff")])
		if key != _cache_key:
			_cache.clear()
			_cache_key = key
	if not _cache.has(type_id):
		_cache[type_id] = _read(type_id)
	return _cache[type_id]


static func count(type_id: String) -> int:
	return (shelf(type_id).made as Array).size()


## Quantas vezes já fez pratos desse tipo.
static func total(type_id: String) -> int:
	var sum := 0
	for dish: Dictionary in shelf(type_id).made:
		sum += int(dish.made)
	return sum


static func best(type_id: String, amount: int = 5) -> Array:
	var list: Array = (shelf(type_id).made as Array).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.stars) != int(b.stars): return int(a.stars) > int(b.stars)
		if int(a.made) != int(b.made): return int(a.made) > int(b.made)
		return int(a.order) > int(b.order))
	return list.slice(0, amount)


static func favorite(type_id: String) -> Dictionary:
	var top := {}
	for dish: Dictionary in shelf(type_id).made:
		if top.is_empty() or int(dish.made) > int(top.made):
			top = dish
	return top


## Os pratos que levam todos estes ingredientes. O que falta só entra pelo que está à vista nele ou pelo que foi pedido.
static func with(list: Array, items: Array) -> Array:
	return list.filter(func(dish: Dictionary) -> bool: return items.all(func(id: String) -> bool: return id in dish.items))


static func find(id: String) -> Dictionary:
	var data := shelf(id.get_slice(":", 0))
	for dish: Dictionary in (data.made as Array) + (data.ideas as Array):
		if str(dish.id) == id:
			return dish
	return {}


## Ingredientes que o tipo aceita, na ordem do jogo.
static func pantry(type_id: String) -> Array[String]:
	var used := {}
	var data := shelf(type_id)
	for dish: Dictionary in (data.made as Array) + (data.ideas as Array):
		for id: String in dish.items:
			used[id] = true
	var result: Array[String] = []
	for id: String in DishRules.order():
		if used.has(id):
			result.append(id)
	return result


## Quanto o ingrediente já foi usado nesse tipo, de 0 (a lápis) a 1 (colorido).
static func painted(type_id: String, ingredient: String) -> float:
	var data := shelf(type_id)
	var made := with(data.made, [ingredient]).size()
	return minf(1.0, made / float(maxi(1, mini(FULL, made + with(data.ideas, [ingredient]).size()))))


## A receita secreta com pista mais adiantada (o aviso "Receita completa" e a missão abrem nela).
static func secret_now() -> String:
	var result := ""
	var most := -1
	for id: String in Database.recipe_book.secrets:
		var secret := GameState.recipe_secret(id)
		var pieces: int = (secret.pieces as Array).size() + int(secret.hinted)
		var parsed := DishRules.parse_key(str(secret.key).trim_prefix("dish:"))
		if int(GameState.dish_record(str(secret.key)).get("made", 0)) == 0 and pieces > maxi(0, most):
			most = pieces
			result = "%s:%s" % [parsed.type, "+".join(PackedStringArray(DishRules.distinct(parsed.ingredients)))]
	return result


# --- Leitura --------------------------------------------------------------------------------------

static func _combos(type_id: String) -> Dictionary:
	var day := mini(GameState.DAY_LIMIT_BOOK, GameState.content_day())
	if not _possible.has(day):
		_possible.clear()
		var names := {}
		for named: Dictionary in Database.dishes.named:
			names[GameState.dish_key(str(named.type), named.ingredients)] = named
		var all := {}
		for combo: Dictionary in GameState._recipe_combinations():
			var type := str(combo.type)
			var single: Array[String] = []
			for id: String in combo.ingredients:
				if id not in single:
					single.append(id)
			var of_type: Dictionary = all.get_or_add(type, {})
			var id := "+".join(PackedStringArray(single))
			var key := "dish:%s:%s" % [type, "+".join(PackedStringArray(combo.ingredients))]  # as combinações já vêm na ordem do jogo
			var named: Dictionary = names.get(key, {})
			# De "cenoura" e "cenoura, cenoura", fica a que tem nome; sem nome, a mais simples.
			if not of_type.has(id) or (not bool(of_type[id].named) and not named.is_empty()):
				of_type[id] = {"items": single, "key": key, "name": DishRules.name_of(type, combo.ingredients), "named": not named.is_empty(), "secret": bool(named.get("secret", false))}
		_possible[day] = all
	return _possible[day].get(type_id, {})


static func _read(type_id: String) -> Dictionary:
	var made: Array[Dictionary] = []
	var ideas: Array[Dictionary] = []
	var hidden := 0
	var done := GameState.recipe_made(type_id)
	for id: String in done:
		var record: Dictionary = done[id]
		var recipe := str(record.recipe)
		var parsed := DishRules.parse_key(str(record.key).trim_prefix("dish:"))
		made.append({"id": type_id + ":" + id, "type": type_id, "items": record.ingredients, "key": str(record.key), "recipe": recipe, "known": true,
			"name": Database.item_name(Database.recipe_output(Database.recipes[recipe])) if recipe != "" else DishRules.name_of(type_id, parsed.ingredients),
			"stars": int(record.stars), "made": int(record.made), "order": int(record.order), "open": true, "secret": false, "clue": "", "shown": record.ingredients})
	made.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.order) > int(b.order))
	var ready := _ready_recipes(type_id)
	var clues := {}
	for secret_id: String in Database.recipe_book.secrets:
		var secret := GameState.recipe_secret(secret_id)
		if str(secret.state) == "pista":
			clues[str(secret.key)] = {"id": secret_id, "shown": secret.revealed}
	var sniff := GameState.chef_skill("sniff")
	var combos := _combos(type_id)
	for id: String in combos:
		if done.has(id):
			continue
		var combo: Dictionary = combos[id]
		var key := str(combo.key)
		var recipe := str(ready.get(id, ""))
		var open := recipe != "" or GameState.week.dishes.has(key)
		var clue: Dictionary = clues.get(key, {})
		if bool(combo.secret) and not open and clue.is_empty():
			hidden += 1
			continue
		var items: Array = combo.items
		var shown: Array = items if open else clue.get("shown", [items[0]] if sniff else [])
		ideas.append({"id": type_id + ":" + id, "type": type_id, "items": items, "key": "recipe:" + recipe if recipe != "" else key, "recipe": recipe, "known": false,
			"name": Database.item_name(Database.recipe_output(Database.recipes[recipe])) if recipe != "" else str(combo.name), "stars": 0, "made": 0, "order": -1,
			"open": open, "secret": bool(combo.secret), "clue": str(clue.get("id", "")), "shown": shown,
			"rank": (0 if open else 1 if not clue.is_empty() else 2 if bool(combo.named) else 3) * 10 + items.size(), "mix": hash(id) % 1009})
	ideas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.mix) < int(b.mix) if int(a.rank) == int(b.rank) else int(a.rank) < int(b.rank))
	return {"made": made, "ideas": ideas, "secrets": hidden}


## Receitas do fogão já liberadas e ainda não feitas: {"cenoura+batata": receita}.
static func _ready_recipes(type_id: String) -> Dictionary:
	var result := {}
	for recipe_id: String in Database.recipes_for("stove"):
		var recipe: Dictionary = Database.recipes[recipe_id]
		if str(recipe.get("dish_type", "")) != type_id or GameState.content_error("recipe", recipe_id, recipe) != "":
			continue
		var dish := GameState.dish_of_item(Database.recipe_output(recipe))
		if not dish.is_empty() and not (dish.ingredients as Array).is_empty():
			result["+".join(PackedStringArray(DishRules.distinct(dish.ingredients)))] = recipe_id
	return result


# --- Frases ---------------------------------------------------------------------------------------

static func amount(type_id: String, number: int) -> String:
	return "%d %s" % [number, (str(DishRules.type_def(type_id).name) if number == 1 else str(RecipeTitles.of(type_id).name)).to_lower()]


static func recipes_word(number: int) -> String:
	return "1 receita" if number == 1 else "%d receitas" % number


static func missing_word(number: int) -> String:
	return "Falta só 1!" if number == 1 else "Faltam %d" % number


static func feminine(type_id: String) -> bool:
	return str(RecipeTitles.of(type_id).get("made", "feitas")).ends_with("as")


static func made_word(dish: Dictionary) -> String:
	return ("Feita" if feminine(str(dish.type)) else "Feito") + (" 1 vez" if int(dish.made) == 1 else " %d vezes" % int(dish.made))


## O que o Tiro achou: [rostinho, frase].
static func taste(dish: Dictionary) -> Array:
	var key := str(dish.key)
	var recipe := str(dish.recipe)
	var output := Database.recipe_output(Database.recipes[recipe]) if recipe != "" else ""
	if output == "":
		var parsed := DishRules.parse_key(key.trim_prefix("dish:"))
		output = DishRules.make_id(str(parsed.type), parsed.ingredients, 1)
	return taste_words(GameState.dish_taste(output))


## Rostinho e frase de cada reação, iguais na cozinha e no livro.
static func taste_words(reaction: String) -> Array:
	match reaction:
		"loved": return ["favorite", "Comeu e ama!"]
		"liked": return ["liked", "Comeu e gostou"]
		"odd": return ["odd", "Comeu: mais ou menos"]
		"grimace": return ["grimace", "Comeu e não gostou"]
	return ["", "Ainda não comeu"]


## O que gasta e o que falta: {inputs, missing: [itens]}.
static func needs(dish: Dictionary) -> Dictionary:
	var inputs: Dictionary = GameState.recipe_inputs(str(dish.recipe)) if str(dish.recipe) != "" \
			else GameState.dish_inputs(DishRules.parse_key(str(dish.key).trim_prefix("dish:")).get("ingredients", []))
	var missing: Array[String] = []
	for item: String in inputs:
		if GameState.inventory.count(item) < int(inputs[item]):
			missing.append(item)
	return {"inputs": inputs, "missing": missing}
