class_name MerchantRules
extends RefCounted
## A banca do Feirante: as contas, sem estado e sem tela. Números em `data/merchant.json`.
## Ele pede coisas simples, guarda uma encomenda fechada e prova qualquer prato. Tudo vira estrela, e as estrelas são o
## nível da pessoa. Os pratos são feitos só na cozinha. Quem guarda e paga é o `GameState` (`merchant_*`).


static func data() -> Dictionary:
	return Database.merchant


## Nível (0 a 9) com essas estrelas.
static func level_of(stars: int) -> int:
	var level := 0
	var levels: Array = data().levels
	for index in levels.size():
		if stars >= int(levels[index].at):
			level = index
	return level


## Onde a pessoa está com essas estrelas: `have` de `need` para o próximo nível é o que a faixa da banca desenha.
static func progress(stars: int) -> Dictionary:
	var levels: Array = data().levels
	var level := level_of(stars)
	var last := level >= levels.size() - 1
	var from := int(levels[level].at)
	var need := 0 if last else int(levels[level + 1].at) - from
	var have := 0 if last else stars - from
	return {"level": level, "stars": stars, "last": last, "need": need, "have": have, "left": need - have,
		"next": {} if last else levels[level + 1].get("rewards", {})}


static func loves(ingredient_id: String) -> bool:
	return ingredient_id in data().loves


## Por que um prato ganhou estrelas, na ordem em que a tela conta: [{id, text, stars, icon}]. `icon` = ingrediente que ele adora.
## Prato que ele já provou vale só a primeira (e uma linha de zero diz por quê).
static func rate(ingredients: Array, quality: int, repeated: bool) -> Array[Dictionary]:
	var worth: Dictionary = data().stars
	var list: Array[Dictionary] = [{"id": "taste", "text": "Provou", "stars": int(worth.taste)}]
	if repeated:
		list.append({"id": "again", "text": "Repetido", "stars": 0})
		return list
	list.append({"id": "new", "text": "Prato novo", "stars": int(worth["new"])})
	for id: String in DishRules.distinct(ingredients):
		if loves(id):
			list.append({"id": "loved", "text": "Ele adora", "stars": int(worth.loved), "icon": id})
			break
	if not DishRules.duples_of(ingredients).is_empty():
		list.append({"id": "duo", "text": "Combinou", "stars": int(worth.duo)})
	if quality >= 3:
		list.append({"id": "together", "text": "Feito junto", "stars": int(worth.together)})
	return list


static func total(reasons: Array) -> int:
	return reasons.reduce(func(sum: int, reason: Dictionary) -> int: return sum + int(reason.stars), 0)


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
	return {"stars": roundi(float(rules.stars[stars]) * factor), "coins": roundi(float(rules.coins[stars]) * factor)}


static func line_for(stars: int, repeated: bool) -> String:
	var lines: Dictionary = data().lines
	if repeated:
		return str(lines.again)
	return str(lines.wow if stars >= 4 else (lines.great if stars >= 3 else lines.good))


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
	for id: Variant in def.loves:
		if DishRules.ingredient(str(id)).is_empty():
			return "merchant.json: ingrediente desconhecido " + str(id)
	var last := -1
	for level: Dictionary in def.levels:
		if int(level.at) <= last:
			return "merchant.json: níveis fora de ordem"
		last = int(level.at)
		for item: String in level.get("rewards", {}).get("items", {}):
			if not Database.items.has(item):
				return "merchant.json: prêmio desconhecido " + item
	return ""
