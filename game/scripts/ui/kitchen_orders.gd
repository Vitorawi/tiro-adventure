class_name KitchenOrders
extends RefCounted
## Quem está pedindo comida agora, numa lista só (o varal da cozinha): história e personagens, desejo e crescimento do Tiro,
## carroça do Feirante, amigos da Praça e encomendas da Vila. Consulta pura: não altera nada.
##
## Pedido: {id, who (npc, "tiro" ou "friend:<id>"), text, need, have, stars (mínimo), food, picture, focus (receita ou prato
## certo, como o `CookPanel.open` entende), type, ingredient, novel (inventar um prato), done ("give" = dar ao Tiro,
## "take" = levar para alguém, "" = cozinhar já basta), go (destino do botão do bilhete pronto)}.
## `food` diz que comida serve: {items} · {dish: chave} · {type, with} · {group} (prato-chave) · {fresh, pool} (ainda não
## comido na fase) · {ask} (pedido do Feirante) · {closed, open, misses, size} (encomenda fechada: pode ser este) · {taste} · {novel} (só inventando) · {} (qualquer prato).

const GIVE := {"feed": true, "screen": "pet"}
## Quantos bilhetes de cada fonte cabem no varal sem virar bagunça.
const MAX_GROWTH := 2
const MAX_FRIENDS := 2
const MAX_VILLAGE := 2

static var _dishes: Dictionary = {}  # item -> GameState.dish_of_item (só depende das receitas)
static var _source: Dictionary = {}


## Todos os pedidos, os da história primeiro. O mesmo pedido de duas fontes aparece uma vez.
static func list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for batch: Array[Dictionary] in [_quests(), _wish(), _cart(), _growth(), _friends(), _village()]:
		for order: Dictionary in batch:
			var key := "%s|%s|%d" % [_who_eats(order), var_to_str(order.food), int(order.stars)]
			if seen.has(key):
				continue
			seen[key] = true
			result.append(order)
	return result


## Duas pessoas podem pedir a mesma comida para o Tiro; levar para o Feirante e para a Nina são pedidos diferentes.
static func _who_eats(order: Dictionary) -> String:
	return str(order.id) if str(order.done) == "take" else "tiro"


static func _order(id: String, who: String, text: String, need: int, have: int, food: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var result := {"id": id, "who": who, "text": text, "need": maxi(1, need), "have": clampi(have, 0, maxi(1, need)), "stars": 1, "food": food,
		"focus": "", "type": "", "ingredient": "", "novel": false, "done": "", "go": {}}
	result.merge(extra, true)
	if not result.has("picture"):
		result["picture"] = _picture(result)
	return result


# --- Que comida serve --------------------------------------------------------------------

## O mesmo de `GameState.dish_of_item`, guardado (a tela pergunta isso muitas vezes).
static func dish_of(item: String) -> Dictionary:
	if not is_same(_source, Database.recipes):
		_source = Database.recipes
		_dishes.clear()
	if not _dishes.has(item):
		_dishes[item] = GameState.dish_of_item(item)
	return _dishes[item]


static func stars_of(item: String) -> int:
	return int(DishRules.parse(item).get("stars", 1)) if DishRules.is_dish_id(item) else 1


## A comida serve ao pedido? `with_stars` também cobra as estrelas pedidas (falso = "este prato, se for bem feito, serve").
static func serves(order: Dictionary, item: String, with_stars: bool = false) -> bool:
	if with_stars and stars_of(item) < int(order.stars):
		return false
	var food: Dictionary = order.food
	if food.has("items"):
		return item in (food.items as Array)
	if food.has("novel"):
		return false  # só vale inventar um agora
	var dish := dish_of(item)
	if dish.is_empty():
		return false
	if food.has("dish"):
		return str(dish.key) == str(food.dish)
	if food.has("group"):
		var groups: Array[Dictionary] = [Database.growth.get("key_groups", {}).get(str(food.group), {})]
		return GameState.dish_serves_groups(str(dish.type), dish.ingredients, groups)
	if food.has("fresh"):
		var pool: Array = food.get("pool", [])
		return DishRules.is_meal(str(dish.type)) and not GameState.growth.phase_dishes.has(str(dish.key)) and (pool.is_empty() or str(dish.type) in pool)
	if food.has("taste"):
		return GameState._novel_food_matches(item, str(food.taste))
	if food.has("ask"):
		return MerchantRules.fits(food.ask, str(dish.type), dish.ingredients)
	if food.has("closed"):
		return _may_solve(food, dish.ingredients)
	if food.has("type") or food.has("with"):
		return GameState.cart_line_stars({"type": food.get("type", ""), "with": food.get("with", "")}, item) > 0
	return true


## Quantos da mochila servem (com as estrelas pedidas).
static func owned(order: Dictionary) -> int:
	var total := 0
	for item: String in GameState.inventory.counts:
		if GameState.inventory.count(item) > 0 and serves(order, item, true):
			total += GameState.inventory.count(item)
	return total


## Quantos lotes no fogão (cozinhando ou prontos) servem.
static func cooking(order: Dictionary) -> int:
	var total := 0
	for entry: Dictionary in GameState.station("stove").queue:
		if serves(order, Database.entry_output(entry), true):
			total += maxi(1, int(entry.get("job", {}).get("qty", 1)))
	return total


static func ready(order: Dictionary) -> bool:
	return str(order.done) != "" and int(order.have) >= int(order.need)


# --- Fontes ------------------------------------------------------------------------------

static func _quests() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for quest_id: String in GameState.progress.active_steps().values():
		var quest: Dictionary = Database.quests[quest_id]
		for i in (quest.goals as Array).size():
			var goal: Dictionary = quest.goals[i]
			if GameState.goal_value(goal) >= int(goal.get("target", 1)):
				continue
			var order := _goal(quest_id, str(quest.get("npc", "lais")), goal, i)
			if not order.is_empty():
				result.append(order)
				break  # um passo por vez: "cozinhe" antes de "dê ao Tiro"
	return result


static func _goal(quest_id: String, who: String, goal: Dictionary, index: int) -> Dictionary:
	var id := "quest:%s:%d" % [quest_id, index]
	var key := str(goal.get("key", ""))
	var need := int(goal.get("target", 1))
	var value := GameState.goal_value(goal)
	var tail := key.get_slice(":", 1)
	match str(goal.type):
		"week_dish":
			return _group_order(id, who, key)
		"deliver":
			if stove_recipe(key) != "":
				return _order(id, who, Database.item_name(key), need, value, {"items": [key]}, {"focus": "recipe:" + stove_recipe(key), "done": "take",
					"go": {"world": Database.npc_world(who), "place": "npc:" + who}})
		"stat":
			match key.get_slice(":", 0):
				"together":
					var output := Database.recipe_output(Database.recipes.get(tail, {}))
					return _order(id, who, Database.item_name(output), need, value, {"items": [output]}, {"focus": "recipe:" + tail})
				"produce":
					if stove_recipe(tail) != "":
						return _order(id, who, Database.item_name(tail), need, value, {"items": [tail]}, {"focus": "recipe:" + stove_recipe(tail)})
				"feed":
					if tail != "" and stove_recipe(tail) != "":
						return _give(id, who, Database.item_name(tail), need - value, {"items": [tail]}, {"focus": "recipe:" + stove_recipe(tail)})
				"cook_named", "feed_named":
					var named := _named(tail)
					if not named.is_empty():
						var ingredients: Array = named.ingredients
						var extra := {"focus": "invent:%s:%s" % [named.type, "+".join(PackedStringArray(ingredients))], "type": str(named.type)}
						var food := {"dish": DishRules.key_of(str(named.type), ingredients)}
						if GameState.dish_known(str(named.type), ingredients):
							extra.focus = str(extra.focus).replace("invent:", "dish:")
						return _order(id, who, str(named.name), need, value, food, extra) if key.begins_with("cook_named") else _give(id, who, str(named.name), need - value, food, extra)
				"dish_stars":
					return _order(id, who, "Prato de %s estrelas" % tail, need, value, {}, {"stars": int(tail), "picture": load(CookPanel.DIR + "ck_stars_%s.png" % tail)})
				"week_invention":
					return _novel(id, who, need, value)
				"week_soup":
					return _order(id, who, "Sopinha", need, value, {"type": "sopinha"}, {"type": "sopinha"})
				"week_oat_biscuit":
					return _order(id, who, "Biscoito de aveia", need, value, {"type": "biscoito", "with": "aveia"}, {"type": "biscoito", "ingredient": "aveia", "focus": "recipe:week_oat_biscuit"})
				"friend_gift":
					return _friend(tail, id)
	return {}


## Um prato novo, inventado agora.
static func _novel(id: String, who: String, need: int, have: int) -> Dictionary:
	return _order(id, who, "Invente um prato", need, have, {"novel": true}, {"novel": true, "picture": CookV2.tex("mystery_bowl")})


## "Prato com ovo": o desenho é uma papinha com o ingrediente (fruta não vai em papinha: mingau).
static func _group_order(id: String, who: String, group_id: String) -> Dictionary:
	var group: Dictionary = Database.growth.get("key_groups", {}).get(group_id, {})
	var ingredient := str(group.get("ingredient", ""))
	var type := "mingau" if group.has("category") else ""
	return _give(id, who, "Prato com " + str(group.get("name", "")), 1, {"group": group_id},
		{"type": type, "ingredient": ingredient if ingredient != "" else str(group.get("category", ""))})


## Pedido que termina na boca do Tiro: pronto quando a comida já está na mochila.
static func _give(id: String, who: String, text: String, need: int, food: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var order := _order(id, who, text, need, 0, food, extra.merged({"done": "give", "go": GIVE}))
	order.have = mini(int(order.need), owned(order))
	return order


static func _wish() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var wish := GameState.wish_now()
	if str(wish.get("type", "")) != "feed":
		return result
	if wish.has("taste"):
		var taste := str(Database.dishes.tastes.get(str(wish.taste), "novo")).to_lower()
		result.append(_give("wish", "tiro", "Algo novo, %s" % taste, 1, {"taste": str(wish.taste)}, {"novel": true, "picture": CookV2.tex("mystery_bowl")}))
		return result
	var item := str(wish.get("item", ""))
	if item != "" and (stove_recipe(item) != "" or DishRules.is_dish_id(item)):
		result.append(_give("wish", "tiro", Database.item_name(item), 1, {"items": [item]}, {"focus": focus_of(item)}))
	return result


## O Feirante no varal: os dois pedidos simples e a encomenda fechada. Nela o bilhete mostra só o que já se descobriu, e um
## prato "serve" quando ainda pode ser o certo: tem tudo o que já abriu e nada do que o cliente não quer.
static func _cart() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if GameState.shop_error("week_cart") != "" or GameState.merchant_intro_due():
		return result
	var go := {"world": "farm", "place": "week_cart"}
	var first := GameState.progress.stat("cart_delivery") <= 0
	var asks: Array = GameState.merchant_asks()
	for i in asks.size():
		var ask: Dictionary = asks[i]
		var text := MerchantRules.ask_text(ask)
		var type := str(ask.key) if str(ask.kind) == "type" else ""
		var order := _order("cart:%d" % i, "merchant", text.left(1).to_upper() + text.substr(1), 1, 0, {"ask": ask},
			{"type": type, "ingredient": str(ask.key) if str(ask.kind) == "ing" else "", "done": "take", "go": go})
		order.have = mini(1, owned(order))
		if first and i == 0 and int(order.have) < 1:
			continue  # o passo da história já pede este mesmo prato
		result.append(order)
	var closed := GameState.merchant_closed()
	if not closed.is_empty():
		var open: Array[String] = []
		var words := PackedStringArray()
		for lid: Dictionary in closed.lids:
			if bool(lid.open):
				open.append(str(lid.id))
				words.append(str(DishRules.ingredient(str(lid.id)).get("name", lid.id)))
		var who := str(closed.client)
		var text := "Surpresa " + ("da vovó" if who == "bloblo" else "da " + str(Database.npcs[who].name))
		if not words.is_empty():
			text = " + ".join(words) + (" + ?" if words.size() < int(closed.size) else "")
		var order := _order("cart:closed", who, text, 1, 0, {"closed": true, "open": open, "misses": closed.misses, "size": int(closed.size)},
			{"ingredient": open[0] if not open.is_empty() else "", "done": "take", "go": go, "picture": MarketStall.art("lid.png")})
		order.have = mini(1, owned(order))
		result.append(order)
	return result


static func _may_solve(food: Dictionary, ingredients: Array) -> bool:
	var used := DishRules.distinct(ingredients)
	if used.size() < int(food.size):
		return false
	for id: String in food.open:
		if not used.any(func(mine: String) -> bool: return DishRules.matches_key(mine, id)):
			return false
	# Sobrar um ingrediente recusado não estraga (o cliente só precisa achar o que quer), mas os que faltam têm de ser novos.
	return used.filter(func(mine: String) -> bool: return mine not in (food.misses as Array)).size() >= int(food.size)


## O que falta para o Tiro crescer e passa pelo fogão: comidas pelo nome e pratos-chave antes de "8 pratos diferentes".
static func _growth() -> Array[Dictionary]:
	var first: Array[Dictionary] = []
	var later: Array[Dictionary] = []
	for row: Dictionary in GameState.growth_info().requirements:
		if bool(row.done):
			continue
		var id := "growth:" + str(row.id)
		var left := int(row.need) - int(row.have)
		match str(row.type):
			"feed":
				var item := GameState.favorite_food() if str(row.item) == "favorite" and GameState.favorite_found() else str(row.item)
				if focus_of(item) != "":
					first.append(_give(id, "tiro", Database.item_name(item), left, {"items": [item]}, {"focus": focus_of(item)}))
			"dish_key":
				if _group_open(str(row.group)):
					first.append(_group_order(id, "tiro", str(row.group)))
			"dish_stars":
				later.append(_order(id, "tiro", "Prato de %d estrelas" % int(row.stars), int(row.need), int(row.have), {}, {"stars": int(row.stars),
					"picture": load(CookPanel.DIR + "ck_stars_%d.png" % int(row.stars))}))
			"invented_dish":
				if GameState.invent_open():
					later.append(_novel(id, "tiro", int(row.need), int(row.have)))
			"dishes":
				var order := _order(id, "tiro", "Pratos diferentes", int(row.need), int(row.have), {"fresh": true, "pool": row.get("type_pool", [])}, {"picture": dish_icon("sopinha", ["cenoura", "abobora"])})
				later.append(order)
	first.append_array(later)
	return first.slice(0, MAX_GROWTH)


## O ingrediente do prato-chave já existe para o jogador (o ovo só depois do galinheiro...).
static func _group_open(group_id: String) -> bool:
	var group: Dictionary = Database.growth.get("key_groups", {}).get(group_id, {})
	for id: String in DishRules.available(GameState.content_day()):
		if id == str(group.get("ingredient", "")) or str(DishRules.ingredient(id).get("category", "")) == str(group.get("category", "-")):
			return true
	return false


static func _friends() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in GameState.friends_present():
		if result.size() >= MAX_FRIENDS:
			break
		if GameState.friend_met(id) and str(GameState.friend_state.entry(id).last_window) != GameState.friend_window():
			var order := _friend(id, "friend:" + id)
			if not order.is_empty():
				result.append(order)
	return result


static func _friend(id: String, order_id: String) -> Dictionary:
	var focus := GameState.friend_cook_focus(id)
	if focus == "":
		return {}
	var key := GameState.friend_like_key(id)
	var food := {"dish": key} if key != "" else {"items": [str(GameState.friend_wish(id).likes)]}
	var item := GameState.friend_like_item(id)
	return _order("gift:" + order_id, "friend:" + id, GameState.friend_like_name(id), 1, GameState.friend_like_count(id), food, {"focus": focus,
		"stars": GameState.friend_wish_stars(id), "type": str(DishRules.parse_key(key).get("type", "")), "done": "take",
		"go": {"world": "park", "place": "friend:" + id}, "picture": item_icon(item)})


## Encomendas da Vila que levam comida do fogão: a primeira que falta (ou a encomenda inteira, já na mão).
static func _village() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not GameState.progress.claimed_quests.has("lais_first_crops") or Places.world_error("village") != "":
		return result
	for id: String in Database.progression.get("orders", {}):
		var order: Dictionary = Database.progression.orders[id]
		if result.size() >= MAX_VILLAGE:
			break
		if str(order.get("channel", "")) == "contracts" or GameState.requirement_error(order.get("requirements", {})) != "" or GameState.progress.cooldown_left("order:" + id, GameState.now()) > 0:
			continue
		var inputs: Dictionary = order.get("inputs", {})
		var foods: Array = inputs.keys().filter(func(item: String) -> bool: return stove_recipe(item) != "")
		if foods.is_empty():
			continue
		var item: String = foods[0]
		for each: String in foods:
			if GameState.inventory.count(each) < int(inputs[each]):
				item = each
				break
		if GameState.inventory.count(item) >= int(inputs[item]) and not GameState.inventory.has_all(inputs):
			continue  # a comida está pronta; o que falta não é do fogão
		result.append(_order("order:" + id, str(order.get("customer", "bloblo")), Database.item_name(item), int(inputs[item]), GameState.inventory.count(item),
			{"items": [item]}, {"focus": "recipe:" + stove_recipe(item), "done": "take", "go": {"world": "village", "place": "orders"}}))
	return result


# --- Ajudas ------------------------------------------------------------------------------

## Receita do fogão que dá o item: a que já dá para fazer, senão a primeira liberada, senão a primeira ("" = não é do fogão).
static func stove_recipe(item: String) -> String:
	var found := ""
	var open := ""
	for id: String in Database.recipes_for("stove"):
		if Database.recipe_output(Database.recipes[id]) != item:
			continue
		if GameState.content_error("recipe", id, Database.recipes[id]) == "":
			if GameState.inventory.has_all(GameState.recipe_inputs(id)):
				return id
			if open == "": open = id
		if found == "": found = id
	return open if open != "" else found


## Onde a cozinha abre para fazer o item: "recipe:<id>", "dish:<tipo>:<ingredientes>" (já conhecido), "invent:..." ou "".
static func focus_of(item: String) -> String:
	if stove_recipe(item) != "":
		return "recipe:" + stove_recipe(item)
	var info := DishRules.parse(item)
	if info.is_empty():
		return ""
	return "%s:%s:%s" % ["dish" if GameState.dish_known(str(info.type), info.ingredients) else "invent", info.type, "+".join(PackedStringArray(info.ingredients))]


static func _named(id: String) -> Dictionary:
	for named: Dictionary in Database.dishes.get("named", []):
		if str(named.get("id", "")) == id:
			return named
	return {}


static func item_icon(item: String) -> Texture2D:
	if item == "":
		return null
	Database.ensure_dish(item)
	var food := StationWood.food_texture(item)
	return food if food != null else QuestArt.item(item)


## Desenho de um prato pelo tipo e ingredientes, mesmo que a combinação não exista de verdade.
static func dish_icon(type: String, ingredients: Array) -> Texture2D:
	return DishArt.compose(type, ingredients)


static func _picture(order: Dictionary) -> Texture2D:
	var food: Dictionary = order.food
	if food.has("items"):
		return item_icon(str(food.items[0]))
	if food.has("dish"):
		var info := DishRules.parse_key(str(food.dish))
		return dish_icon(str(info.type), info.ingredients)
	var type := str(order.type) if str(order.type) != "" else "papinha"
	var ingredient := str(order.ingredient)
	if ingredient == "":
		return CookV2.bowl_texture(type)
	return dish_icon(type, [ingredient if not DishRules.ingredient(ingredient).is_empty() else "maca"])


## Rosto de quem pede.
static func face(who: String) -> Texture2D:
	return FriendsUi.face(who.trim_prefix("friend:")) if who.begins_with("friend:") else QuestArt.face(who)


static func who_name(who: String) -> String:
	if who == "tiro":
		return "Tiro"
	if who.begins_with("friend:"):
		return str(GameState.friend_def(who.trim_prefix("friend:")).get("name", ""))
	return str(Database.npcs.get(who, {}).get("name", who))
