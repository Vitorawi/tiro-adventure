class_name LakeStars
extends RefCounted
## As estrelas da pesca: pegou, pescou bem e gigante, os cantos que elas abrem e o peixe raro (`data/lake_stars.json`).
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


## As três estrelas de todo peixe: pegou, pescou bem (qualquer tamanho) e gigante. Vazio = peixe fora do mapa.
static func goals(fish_id: String) -> Array:
	return data().goals if not place_of(fish_id).is_empty() else []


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


## Quais das três estrelas esta pescaria acende. `catch_result`: {q, size} de um peixe que foi pego.
static func earned(fish_id: String, catch_result: Dictionary) -> Array[bool]:
	if goals(fish_id).is_empty():
		return []
	var well := float(catch_result.get("q", 0.0)) >= float(data().growth.well)
	return [true, well, float(catch_result.get("size", 0.0)) >= float(data().growth.giant)]


## Quanto vale o peixe raro (a mesma espécie de outra cor), além das três.
static func rare_stars() -> int:
	return int(data().shiny.stars)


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
		if not cfg.growth.even.has(id):
			out.append("lake_stars: %s sem o acerto do crescimento" % id)
	return out
