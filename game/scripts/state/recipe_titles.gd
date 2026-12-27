class_name RecipeTitles
extends RefCounted
## Os cinco títulos de cada tipo de prato no Livro de receitas (`recipe_book.json → titles`): Aprendiz, Ajudante, Cozinheiro,
## Chef e Mestre. Contam os pratos DIFERENTES já feitos daquele tipo, com receita ou inventados. Funções puras.

static func data() -> Dictionary:
	return Database.recipe_book.get("titles", {})


static func names() -> Array:
	return data().get("names", [])


static func of(type_id: String) -> Dictionary:
	return data().get("types", {}).get(type_id, {})


static func goals(type_id: String) -> Array:
	return of(type_id).get("goals", [])


## Quantos títulos `count` pratos já dão (0 a 5).
static func level(type_id: String, count: int) -> int:
	var result := 0
	for goal: Variant in goals(type_id):
		result += int(count >= int(goal))
	return result


## Quantos pratos faltam para o próximo título (0 = já é mestre).
static func left(type_id: String, count: int) -> int:
	var list := goals(type_id)
	var now := level(type_id, count)
	return int(list[now]) - count if now < list.size() else 0


## O caminho até o próximo título, de 0 a 1.
static func to_next(type_id: String, count: int) -> float:
	var list := goals(type_id)
	var now := level(type_id, count)
	if now >= list.size():
		return 1.0
	var from := int(list[now - 1]) if now > 0 else 0
	return float(count - from) / maxf(1.0, int(list[now]) - from)


## Id da receita secreta que vem com o título (1 a 5), ou "".
static func gift(type_id: String, title: int) -> String:
	return str(of(type_id).get("gifts", {}).get(str(title), ""))


## Problemas do JSON (lista vazia = coerente).
static func problems() -> Array[String]:
	var result: Array[String] = []
	var secrets := {}
	for entry: Dictionary in Database.dishes.get("named", []):
		if bool(entry.get("secret", false)):
			secrets[str(entry.id)] = str(entry.type)
	for type_id: String in DishRules.types():
		var list := goals(type_id)
		if list.size() != names().size():
			result.append("recipe_book: títulos de %s incompletos" % type_id)
		for i in range(1, list.size()):
			if int(list[i]) <= int(list[i - 1]):
				result.append("recipe_book: metas de %s fora de ordem" % type_id)
		for step: String in of(type_id).get("gifts", {}):
			if secrets.get(gift(type_id, int(step)), "") != type_id:
				result.append("recipe_book: receita secreta %s de %s inexistente" % [step, type_id])
	return result
