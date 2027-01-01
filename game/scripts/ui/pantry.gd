class_name Pantry
extends RefCounted
## O que aparece na roda de comidas: o estoque de comida juntado por PRATO. Consulta pura, não altera nada.
## Entrada: {key, item (o que será usado), items, count, type, name, icon, mark ("fav"|"new"|"meal"|"")}.

const TYPES: Array[String] = ["papinha", "sopinha", "mingau", "petisco", "biscoito", "outros"]
const TYPE_NAMES := {"papinha": "Papinha", "sopinha": "Sopinha", "mingau": "Mingau", "petisco": "Petisco", "biscoito": "Biscoito", "outros": "Outros"}
## Comidas prontas sem `dish_type` na receita, mas com o tipo no próprio nome.
const TYPE_BY_ITEM := {"cheese_bites": "petisco", "blueberry_treat": "petisco", "golden_stew": "sopinha"}


## Comidas que ele tem agora (itens, sem juntar). Serve para preparar os desenhos aos poucos antes de abrir a roda.
static func owned() -> Array[String]:
	var result: Array[String] = []
	for id: String in Database.items:
		if Database.items[id].has("feed") and GameState.inventory.count(id) > 0:
			result.append(id)
	return result


static func entries() -> Array[Dictionary]:
	var groups: Dictionary = {}  # chave do prato -> {type, items, order}
	var index := 0
	for id: String in Database.items:
		index += 1
		if not Database.items[id].has("feed") or GameState.inventory.count(id) <= 0:
			continue
		var dish := GameState.dish_of_item(id)
		var key := str(dish.get("key", id))
		var dynamic := id.begins_with(DishRules.PREFIX)
		if not groups.has(key):
			var type := str(dish.get("type", TYPE_BY_ITEM.get(id, "outros")))
			groups[key] = {"type": type if type in TYPES else "outros", "items": [], "order": 100000}
		(groups[key].items as Array).append(id)
		# Receita fixa guarda o lugar do catálogo; prato só inventado vai depois, em ordem estável (pela chave).
		if not dynamic:
			groups[key].order = mini(int(groups[key].order), index)

	var needs := _needs()
	var result: Array[Dictionary] = []
	for key: String in groups:
		var group: Dictionary = groups[key]
		var items: Array[String] = []
		items.assign(group.items)
		var count := 0
		for id: String in items:
			count += GameState.inventory.count(id)
		var item := _pick_item(items, needs)
		var icon: Texture2D = StationWood.food_texture(item)
		result.append({"key": key, "item": item, "items": items, "count": count, "type": group.type,
			"name": Database.item_name(item), "icon": icon if icon != null else Database.item_icon(item),
			"mark": _mark(item, items), "order": group.order})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := TYPES.find(str(a.type))
		var tb := TYPES.find(str(b.type))
		if ta != tb: return ta < tb
		if int(a.order) != int(b.order): return int(a.order) < int(b.order)
		return str(a.key) < str(b.key))
	return result


## Qual prato fica na frente ao abrir: o que o crescimento pede, senão a favorita, senão refeição que conta, senão o 1º.
static func best(list: Array[Dictionary]) -> int:
	# Aula da comida por fazer: a roda já abre no prato que a aula pede para arrastar.
	if not GameState.food_lesson_done():
		var lesson := GameState.food_lesson_item()
		for i in list.size():
			if lesson != "" and lesson in (list[i].items as Array):
				return i
	var rows := _needs()
	# 1) Um item pedido pelo nome.
	for row: Dictionary in rows:
		if str(row.type) == "feed" and str(row.get("item", "")) not in ["any", "favorite", ""]:
			for i in list.size():
				if str(row.item) in (list[i].items as Array):
					return i
	# 2) Prato-chave (ovo, fruta, peixe) e 3) prato ainda não comido na fase: de preferência uma refeição que conta agora.
	for wanted: String in ["dish_key", "dish_types", "dishes"]:
		for row: Dictionary in rows:
			if str(row.type) != wanted: continue
			var found := -1
			for i in list.size():
				var dish := GameState.dish_of_item(str(list[i].item))
				if dish.is_empty() or not _serves(row, dish): continue
				if _counts(str(list[i].item)): return i
				if found < 0: found = i
			if found >= 0: return found
	for row: Dictionary in rows:
		if str(row.type) == "feed" and str(row.get("item", "")) == "favorite":
			for i in list.size():
				if _is_favorite(str(list[i].item)): return i
	for i in list.size():
		if _is_favorite(str(list[i].item)): return i
	for i in list.size():
		if _counts(str(list[i].item)): return i
	return 0


## Linhas do crescimento ainda por cumprir.
static func _needs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in GameState.growth_info().requirements:
		if not bool(row.done):
			result.append(row)
	return result


static func _serves(row: Dictionary, dish: Dictionary) -> bool:
	if str(row.type) == "dish_key":
		var group: Array[Dictionary] = [Database.growth.get("key_groups", {}).get(str(row.group), {})]
		return GameState.dish_serves_groups(str(dish.type), dish.ingredients, group)
	if not DishRules.is_meal(str(dish.type)) or GameState.growth.phase_dishes.has(str(dish.key)):
		return false
	var pool: Array = row.get("missing", [])
	return pool.is_empty() or str(dish.type) in pool


## O item usado do grupo: o pedido pelo crescimento; senão o de menos estrelas (receita fixa vale 1).
static func _pick_item(items: Array[String], needs: Array[Dictionary]) -> String:
	for row: Dictionary in needs:
		if str(row.type) == "feed" and str(row.get("item", "")) in items:
			return str(row.item)
	var least := 0  # prato pedido com N estrelas (hoje nenhum requisito de comer pede)
	for row: Dictionary in needs:
		if str(row.type) in ["feed", "dishes", "dish_types", "dish_key"]:
			least = maxi(least, int(row.get("stars", 0)))
	var result := items[0]
	var low := 99
	for id: String in items:
		var stars := int(DishRules.parse(id).get("stars", 1))
		if least > 0 and stars < least:
			stars += 10
		if stars < low:
			low = stars
			result = id
	return result


static func _mark(item: String, items: Array[String]) -> String:
	for id: String in items:
		if _is_favorite(id):
			return "fav"
	var tried := false
	for id: String in items:
		tried = tried or GameState.growth.tastes.has(id)
	if not tried:
		return "new"
	return "meal" if _counts(item) else ""


static func _is_favorite(item: String) -> bool:
	return str(GameState.growth.tastes.get(item, "")) == "loved" or (GameState.favorite_found() and item == GameState.favorite_food())


## A mesma conta de `FoodPicker._counts`: a refeição vale para a metade do dia agora.
static func _counts(item: String) -> bool:
	return GameState.food_clock_on() and GameState.is_meal_item(item) and GameState.meal_error(item) == "" and not GameState.meal_current_done()
