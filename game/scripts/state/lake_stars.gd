class_name LakeStars
extends RefCounted
## As estrelas da pesca: três desafios por peixe, os cantos que elas abrem e o peixe raro (`data/lake_stars.json`).
## Só regras puras; quem guarda e paga é o GameState. Plano: docs/plans/pesca_estrelas/README.md.

const PATH := "res://data/lake_stars.json"
const PER_FISH := 3

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


## O mapa das estrelas está valendo? Desligado: as estrelas são anotadas, mas nenhum peixe fica trancado e nenhum raro passa.
static func active() -> bool:
	return bool(data().get("active", false))


static func goals(fish_id: String) -> Array:
	return data().fish.get(fish_id, [])


static func goal_text(goal: Array) -> String:
	return str(data().goal_kinds[str(goal[0])]).replace("{n}", str(int(goal[1])) if goal.size() > 1 else "")


static func places() -> Array:
	return data().places


static func place(id: String) -> Dictionary:
	for one: Dictionary in places():
		if str(one.id) == id:
			return one
	return {}


## As três águas, de cima para baixo: {id da vara, band, deep, from, to} (`from`/`to` = até onde a linha dela vai no mapa).
static func rods() -> Array:
	return data().rods


static func rod_of(band: String) -> Dictionary:
	for one: Dictionary in rods():
		if str(one.band) == band:
			return one
	return rods()[0]


static func place_of(fish_id: String) -> Dictionary:
	for one: Dictionary in places():
		if fish_id in one.fish:
			return one
	return {}


## `catch_result`: {cm, quick, knots_lost, calm, bubbles, night} de um peixe que foi pego.
static func meets(goal: Array, catch_result: Dictionary) -> bool:
	match str(goal[0]):
		"catch":
			return true
		"cm":
			return float(catch_result.get("cm", 0.0)) >= float(goal[1])
		"quick":
			return bool(catch_result.get("quick", false))
		"knots":
			return int(catch_result.get("knots_lost", 99)) == 0
		"calm":
			return bool(catch_result.get("calm", false))
		"bubbles":
			return int(catch_result.get("bubbles", 0)) >= int(goal[1])
		"night":
			return bool(catch_result.get("night", false))
		"ace":
			return bool(catch_result.get("quick", false)) and int(catch_result.get("knots_lost", 99)) == 0
	return false


## Quais das três estrelas esta pescaria acende: [bool, bool, bool]. Um peixe bom pode acender as três de uma vez.
static func earned(fish_id: String, catch_result: Dictionary) -> Array[bool]:
	var out: Array[bool] = []
	for goal: Array in goals(fish_id):
		out.append(meets(goal, catch_result))
	return out


static func problems(catalog: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var cfg := data()
	var fish: Dictionary = catalog.get("fish", {})
	var placed: Array[String] = []
	var sum := 0
	for one: Dictionary in places():
		var band := str(one.band)
		if one.has("rod") and not catalog.get("rods", {}).has(str(one.rod)):
			out.append("lake_stars: vara desconhecida em %s" % one.id)
		if int(one.need) > sum:
			out.append("lake_stars: %s pede mais estrelas do que dá para juntar antes" % one.id)
		for id: String in one.fish:
			placed.append(id)
			if str(fish.get(id, {}).get("zone", "")) != band:
				out.append("lake_stars: %s fora do fundo dele" % id)
		sum += PER_FISH * (one.fish as Array).size()
	for id: String in fish:
		if bool(fish[id].get("secret", false)):
			continue
		if placed.count(id) != 1:
			out.append("lake_stars: %s precisa de um canto" % id)
		var list := goals(id)
		if list.size() != PER_FISH or str(list[0][0]) != "catch":
			out.append("lake_stars: %s precisa de três desafios, começando por pegar" % id)
			continue
		for goal: Array in list:
			if not cfg.goal_kinds.has(str(goal[0])):
				out.append("lake_stars: desafio desconhecido em " + id)
			elif goal_text(goal).length() > 26:
				out.append("lake_stars: texto longo em " + id)
			elif str(goal[0]) == "cm" and (float(goal[1]) <= float(fish[id].cm[0]) or float(goal[1]) >= float(fish[id].cm[1])):
				out.append("lake_stars: tamanho impossível em " + id)
	return out
