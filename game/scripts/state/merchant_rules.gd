class_name MerchantRules
extends RefCounted
## A banca do Feirante: as contas, sem estado e sem tela. Números em `data/merchant.json`.
## Ele pede coisas simples, guarda uma encomenda fechada e prova qualquer prato. Tudo vira corações, e corações são o
## nível da pessoa. Os pratos são feitos só na cozinha. Quem guarda e paga é o `GameState` (`merchant_*`).


static func data() -> Dictionary:
	return Database.merchant


## Nível (0 a 4) com esses corações.
static func level_of(hearts: int) -> int:
	var level := 0
	var levels: Array = data().levels
	for index in levels.size():
		if hearts >= int(levels[index].at):
			level = index
	return level


## O quanto ele gosta de um ingrediente: 0, 1 ou 3.
static func love(ingredient_id: String) -> int:
	var def: Dictionary = data().love
	if ingredient_id in def.loves:
		return int(def.loved)
	return int(def.plain) if ingredient_id in def.plains else int(def.default)


## A nota de um prato: gosto de cada ingrediente, dupla que combina, novidade e capricho (estrelas). Repetido vale metade.
static func rate(ingredients: Array, stars: int, repeated: bool) -> Dictionary:
	var total := 0
	var parts: Array[Dictionary] = []
	for id: String in DishRules.distinct(ingredients):
		parts.append({"id": id, "love": love(id)})
		total += love(id)
	var duo := DishRules.duples_of(ingredients)
	if not duo.is_empty():
		total += int(data().duo)
	if not repeated:
		total += int(data()["new"])
	total += int(data().stars[clampi(stars, 1, 3)])
	if repeated:
		total = total / 2
	return {"parts": parts, "duo": str(duo[0].name) if not duo.is_empty() else "", "new": not repeated, "hearts": maxi(1, total)}


## O prato atende este pedido simples? `ask` = {kind: "ing"|"type"|"group", key}.
static func fits(ask: Dictionary, type_id: String, ingredients: Array) -> bool:
	var key := str(ask.get("key", ""))
	match str(ask.get("kind", "")):
		"type":
			return type_id == key
		"ing":
			for id: Variant in ingredients:
				if DishRules.matches_key(str(id), key):
					return true
		"group":
			var tastes: Array = data().groups.get(key, {}).get("tastes", [])
			for id: Variant in ingredients:
				if str(DishRules.ingredient(str(id)).get("taste", "")) in tastes:
					return true
	return false


static func ask_text(ask: Dictionary) -> String:
	var key := str(ask.get("key", ""))
	match str(ask.get("kind", "")):
		"type":
			return "um %s" % str(DishRules.type_def(key).name).to_lower() if key in ["mingau", "petisco", "biscoito"] else "uma %s" % str(DishRules.type_def(key).name).to_lower()
		"group":
			return str(data().groups.get(key, {}).get("name", ""))
	return "algo com %s" % str(DishRules.ingredient(key).get("name", key)).to_lower()


## Estrelas da encomenda fechada: descobrir em poucos pratos vale mais.
static func closed_stars(tries: int, size: int) -> int:
	var extra := tries - size
	var spare: Array = data().closed.spare
	return 3 if extra <= int(spare[0]) else (2 if extra <= int(spare[1]) else 1)


## O prêmio da encomenda com essas estrelas. As do começo (só receitas prontas, `easy`) são fáceis e valem metade.
static func closed_prize(stars: int, easy: bool) -> Dictionary:
	var rules: Dictionary = data().closed
	var factor := float(rules.easy) if easy else 1.0
	return {"hearts": roundi(float(rules.hearts[stars]) * factor), "coins": roundi(float(rules.coins[stars]) * factor)}


static func line_for(hearts: int, repeated: bool) -> String:
	var lines: Dictionary = data().lines
	if repeated:
		return str(lines.again)
	return str(lines.wow if hearts >= 11 else (lines.great if hearts >= 8 else (lines.good if hearts >= 5 else lines.meh)))


## O conteúdo está certo? "" ou o que falta (chamado no `content_test`).
static func problem() -> String:
	var def := data()
	for entry: Array in def.closed.list:
		for id: Variant in entry[1]:
			if DishRules.ingredient(str(id)).is_empty():
				return "merchant.json: ingrediente desconhecido " + str(id)
	for id: String in DishRules.data().ingredients:
		if not def.hints.has(id):
			return "merchant.json: falta a dica de " + id
	var last := -1
	for level: Dictionary in def.levels:
		if int(level.at) <= last:
			return "merchant.json: níveis fora de ordem"
		last = int(level.at)
		for item: String in level.get("rewards", {}).get("items", {}):
			if not Database.items.has(item):
				return "merchant.json: prêmio desconhecido " + item
	return ""
