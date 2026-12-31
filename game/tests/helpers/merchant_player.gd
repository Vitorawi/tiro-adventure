extends RefCounted
## Quem joga com o Feirante nos testes e nos robôs: escolhe um prato possível para o pedido e entrega pronto.
## `preload("res://tests/helpers/merchant_player.gd")` e chame as funções estáticas.

## O que cada ingrediente demora para chegar (o robô escolhe o prato mais fácil).
const EFFORT := {"carrot": 1.0, "potato": 1.0, "oat": 1.0, "pumpkin": 1.5, "corn": 1.5, "banana": 3.0, "apple": 3.0, "egg": 5.0, "fish_tilapia": 5.0}


## O que ele espera agora: os ingredientes da encomenda fechada (`closed`) ou um dos pedidos simples.
static func wants(state: Node, plan: Dictionary, closed: bool, ask: int = -1) -> bool:
	var rules: GDScript = load("res://scripts/state/dish_rules.gd")
	if closed:
		var secret: Array = state.week.merchant.get("closed", {}).get("items", [])
		if secret.is_empty():
			secret = state.call("_merchant_filled").get("closed", {}).get("items", [])
		for key: Variant in secret:
			if not plan.ingredients.any(func(id: String) -> bool: return rules.call("matches_key", id, str(key))):
				return false
		return not secret.is_empty()
	var asks: Array = state.merchant_asks()
	for index in asks.size():
		if (ask < 0 or ask == index) and load("res://scripts/state/merchant_rules.gd").call("fits", asks[index], str(plan.type), plan.ingredients):
			return true
	return false


## Pratos que atendem, do mais fácil ao mais demorado: {type, ingredients, recipe?, needs: {item: n}, effort}.
static func plans(state: Node, closed: bool, ask: int = -1) -> Array[Dictionary]:
	var rules: GDScript = load("res://scripts/state/dish_rules.gd")
	var db: Node = state.get_tree().root.get_node("Database")
	var result: Array[Dictionary] = []
	for id: String in db.recipes:
		var recipe: Dictionary = db.recipes[id]
		if str(recipe.get("dish_type", "")) == "" or recipe.get("hidden", false) or state.requirement_error(recipe.get("requirements", {})) != "":
			continue
		var dish: Dictionary = state.dish_of_item(db.recipe_output(recipe))
		if not dish.is_empty():
			result.append({"type": str(dish.type), "ingredients": dish.ingredients, "recipe": id, "needs": recipe.inputs})
	if state.invent_open():
		for combo: Dictionary in rules.call("combinations", state.content_day()):
			if not state.dish_type_open(str(combo.type)):
				continue
			var needs := {}
			for id: String in combo.ingredients:
				var item: String = rules.call("main_item", id)
				needs[item] = int(needs.get(item, 0)) + 1
			result.append({"type": str(combo.type), "ingredients": combo.ingredients, "needs": needs})
	result = result.filter(func(plan: Dictionary) -> bool: return wants(state, plan, closed, ask))
	for plan in result:
		var effort := 0.0 if plan.has("recipe") else 0.5
		for item: String in plan.needs:
			effort += float(EFFORT.get(item, 90.0)) * int(plan.needs[item])
		plan.effort = effort
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.effort < b.effort)
	return result


## O prato pronto que atende (posto direto na geladeira), com as estrelas pedidas; "" se não há nenhum.
static func serve(state: Node, closed: bool, stars: int = 1, ask: int = -1) -> String:
	var options := plans(state, closed, ask)
	if options.is_empty():
		return ""
	var item: String = load("res://scripts/state/dish_rules.gd").call("make_id", options[0].type, options[0].ingredients, stars)
	state.inventory.add(item, 1)
	return item


## Atende um pedido simples; devolve o erro da entrega.
static func meet(state: Node, stars: int = 1, ask: int = -1) -> String:
	var item := serve(state, false, stars, ask)
	return "sem prato para o pedido" if item == "" else str(state.give_dish(item))


## Acerta a encomenda fechada de primeira; devolve o erro da entrega.
static func solve(state: Node, stars: int = 1) -> String:
	var item := serve(state, true, stars)
	return "sem prato para a encomenda" if item == "" else str(state.give_dish(item))
