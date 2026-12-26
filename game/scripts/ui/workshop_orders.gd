class_name WorkshopOrders
extends RefCounted
## Quem está pedindo algo que se faz numa estação (bancada, ateliê, costura...): o varal da oficina. Consulta pura, no mesmo
## formato do `KitchenOrders` ({id, who, text, need, have, stars, food: {items}, picture, focus, done, go}), que o
## `KitchenRail` já sabe desenhar.


static func list(station: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for order: Dictionary in _quests(station) + _cart(station) + _growth(station) + _village(station):
		var key := "%s|%s" % [order.who, order.food.items[0]]
		if seen.has(key):
			continue
		seen[key] = true
		result.append(order)
	return result


## Receita da estação que dá o item: a primeira liberada, senão a primeira ("" = não se faz aqui).
static func recipe_of(station: String, item: String) -> String:
	var found := ""
	for id: String in Database.recipes_for(station):
		if Database.recipe_output(Database.recipes[id]) != item:
			continue
		if GameState.content_error("recipe", id, Database.recipes[id]) == "":
			return id
		if found == "":
			found = id
	return found


static func _order(station: String, id: String, who: String, item: String, need: int, have: int, extra: Dictionary = {}) -> Dictionary:
	var result := {"id": id, "who": who, "text": Database.item_name(item), "need": maxi(1, need), "have": clampi(have, 0, maxi(1, need)), "stars": 1,
		"food": {"items": [item]}, "focus": "recipe:" + recipe_of(station, item), "type": "", "ingredient": "", "novel": false, "done": "", "go": {},
		"picture": WorkshopPanel.art_of(item)}
	result.merge(extra, true)
	return result


static func _quests(station: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for quest_id: String in GameState.progress.active_steps().values():
		var quest: Dictionary = Database.quests[quest_id]
		var who := str(quest.get("npc", "lais"))
		for i in (quest.goals as Array).size():
			var goal: Dictionary = quest.goals[i]
			var need := int(goal.get("target", 1))
			var value := GameState.goal_value(goal)
			var key := str(goal.get("key", ""))
			if value >= need:
				continue
			var id := "quest:%s:%d" % [quest_id, i]
			match str(goal.type):
				"deliver":
					if recipe_of(station, key) != "":
						result.append(_order(station, id, who, key, need, value, {"done": "take", "go": {"world": Database.npc_world(who), "place": "npc:" + who}}))
				"stat":
					var item := key.get_slice(":", 1)
					if key.begins_with("produce:") and recipe_of(station, item) != "":
						result.append(_order(station, id, who, item, need, value))
				"week_delivered":
					if recipe_of(station, key) != "":
						result.append(_order(station, id, "tiro", key, 1, GameState.inventory.count(key), {"done": "give", "go": {"screen": "pet"}}))
	return result


## Pedido de madeira da carroça: um bilhete por tipo de peça.
static func _cart(station: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in GameState.cart_order_ids():
		if not GameState.cart_is_wood(id) or GameState.cart_order_delivered(id):
			continue
		var lines: Array = GameState.cart_order_view(id).get("lines", [])
		for i in lines.size():
			var item := str(lines[i].get("item", ""))
			if recipe_of(station, item) != "":
				result.append(_order(station, "cart:%s:%d" % [id, i], "merchant", item, int(lines[i].count), int(lines[i].have),
					{"done": "take", "go": {"world": "farm", "place": "week_cart"}}))
	return result


## O que o Tiro ainda precisa ganhar para crescer e sai daqui (mordedor, escova...).
static func _growth(station: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in GameState.growth_info().requirements:
		var item := str(row.get("item", ""))
		if bool(row.done) or str(row.type) != "deliver" or recipe_of(station, item) == "":
			continue
		result.append(_order(station, "growth:" + str(row.id), "tiro", item, 1, GameState.inventory.count(item), {"done": "give", "go": {"screen": "pet"}}))
	return result


static func _village(station: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if Places.world_error("village") != "":
		return result
	for id: String in Database.progression.get("orders", {}):
		var order: Dictionary = Database.progression.orders[id]
		if result.size() >= KitchenOrders.MAX_VILLAGE:
			break
		if str(order.get("channel", "")) == "contracts" or GameState.requirement_error(order.get("requirements", {})) != "" or GameState.progress.cooldown_left("order:" + id, GameState.now()) > 0:
			continue
		for item: String in order.get("inputs", {}):
			var need := int(order.inputs[item])
			if recipe_of(station, item) != "" and GameState.inventory.count(item) < need:
				result.append(_order(station, "order:" + id, str(order.get("customer", "bloblo")), item, need, GameState.inventory.count(item),
					{"go": {"world": "village", "place": "orders"}}))
				break
	return result


static func serves(order: Dictionary, item: String) -> bool:
	return item in (order.food.items as Array)


## Quantos desse pedido já estão na mesa desta estação.
static func making(station: String, order: Dictionary) -> int:
	var total := 0
	for entry: Dictionary in GameState.station(station).queue:
		if serves(order, Database.entry_output(entry)):
			total += maxi(1, int(entry.get("job", {}).get("qty", 1)))
	return total
