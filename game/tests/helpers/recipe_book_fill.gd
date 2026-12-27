extends RefCounted
## Um Livro de receitas no meio do caminho, para testes, capturas e filmes: `counts` pratos de cada tipo, com estrelas e quantidades.

const MIDDLE := {"papinha": 29, "petisco": 26, "sopinha": 13, "biscoito": 5, "mingau": 2}


## Capítulo 16 (todos os ingredientes), fogão e despensa cheios. `state` = GameState.
static func setup(state: Node, counts: Dictionary = MIDDLE) -> void:
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_jump_to_chapter", 16)
	for id: String in ["stove", "stove_queue", "fridge", "fridge_2", "fridge_3"]:
		state.call("dev_grant_upgrade", id)
	state.get("inventory").call("from_dict", {})
	state.call("dev_give_ingredients", 7)
	state.call("dev_chef_points", 62)
	fill(state, counts)
	state.call("_mark_all_seen")


static func fill(state: Node, counts: Dictionary) -> void:
	var week: Object = state.get("week")
	(week.get("dishes") as Dictionary).clear()
	(week.get("recipe_book") as Dictionary).clear()
	var rules: Script = load("res://scripts/state/dish_rules.gd")
	var done := {}
	var combos: Array = (state.call("_recipe_combinations") as Array).duplicate()
	combos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return hash(str(a)) < hash(str(b)))
	for combo: Dictionary in combos:
		var type := str(combo.type)
		var id := type + ":" + "+".join(PackedStringArray(rules.call("distinct", combo.ingredients)))
		if done.has(id) or int(done.get(type, 0)) >= int(counts.get(type, 0)) or bool(rules.call("named", type, combo.ingredients).get("secret", false)):
			continue
		done[id] = true
		var n := int(done.get(type, 0))
		done[type] = n + 1
		make(state, type, combo.ingredients, 1 + (n * 7 + 2) % 3, 1 + (n * 5) % 13)


static func make(state: Node, type: String, ingredients: Array, stars: int = 1, made: int = 1) -> void:
	var key: String = state.call("dish_key", type, ingredients)
	state.get("week").get("dishes")[key] = {"stars": stars, "made": made, "day": 3, "points": made}
	if made % 4 != 3:
		var item: String = load("res://scripts/state/dish_rules.gd").call("make_id", type, ingredients, 1)
		state.call("_recipe_book_section", "tasted")[key] = item
		state.get("growth").get("tastes")[item] = ["liked", "loved", "odd", "liked"][made % 4]
