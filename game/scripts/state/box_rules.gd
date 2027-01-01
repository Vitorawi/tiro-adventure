class_name BoxRules
extends RefCounted
## Regras da caixa de encomenda do Feirante (data/merchant_box.json). Só contas puras: quem guarda é o `WeekState.box`.
## A caixa pede três tipos de prato e diz quais ingredientes dá para usar, e quantos. Cada caixa nasce de três pratos
## que a pessoa ainda não mandou e consegue fazer: valer 6 é sempre possível. `ways` = de quantos jeitos dá para fechar
## valendo tudo; é esse número que cai a cada nível.
##
## Um prato aqui é `{"t": tipo, "it": [ingredientes em ordem]}`. Contas de estoque usam um inteiro com 3 bits por
## ingrediente (até 3 de cada), para contar milhares de trios sem travar a tela.

const BITS := 3
## Depois disso fica a melhor caixa encontrada: no celular ninguém espera por uma conta. Os testes dão mais tempo,
## para o resultado não depender de a máquina estar ocupada.
static var search_msec := 220


static func data() -> Dictionary:
	return Database.merchant_box


static func level_def(level: int) -> Dictionary:
	var list: Array = data().levels
	return list[clampi(level, 1, list.size()) - 1]


static func max_level() -> int:
	return (data().levels as Array).size()


## {level, have, need}: nível da caixa e quantas estrelas já juntou para o próximo (need 0 = nível máximo).
static func progress(total: int) -> Dictionary:
	var left := total
	var level := 1
	while level < max_level() and left >= int(level_def(level).up):
		left -= int(level_def(level).up)
		level += 1
	return {"level": level, "have": left, "need": int(level_def(level).up) if level < max_level() else 0}


## Estrelas somadas ao chegar num nível.
static func stars_at(level: int) -> int:
	var total := 0
	for step in range(1, clampi(level, 1, max_level())):
		total += int(level_def(step).up)
	return total


## Desenho da caixa (0 a 3) no nível.
static func tier(level: int) -> int:
	var steps: Array = data().art
	var result := 0
	for index in steps.size():
		if level >= int(steps[index]):
			result = index
	return result


## O que faz um prato ser "outro" para ele: o tipo e os ingredientes, sem contar repetidos.
static func key(type: String, ingredients: Array) -> String:
	return DishRules.key_of(type, DishRules.distinct(ingredients))


static func counts(ingredients: Array) -> Dictionary:
	var result := {}
	for id: Variant in ingredients:
		result[str(id)] = int(result.get(str(id), 0)) + 1
	return result


## O que sobra de um limite depois de usar os ingredientes (pode ficar negativo).
static func minus(limits: Dictionary, ingredients: Array) -> Dictionary:
	var result := limits.duplicate()
	for id: Variant in ingredients:
		result[str(id)] = int(result.get(str(id), 0)) - 1
	return result


## Os ingredientes sempre na mesma ordem na caixa (o save guarda em ordem alfabética).
static func arranged(limits: Dictionary) -> Dictionary:
	var result := {}
	for id: String in DishRules.order():
		if int(limits.get(id, 0)) > 0:
			result[id] = int(limits[id])
	return result


static func covers(limits: Dictionary, ingredients: Array) -> bool:
	var need := counts(ingredients)
	for id: String in need:
		if int(limits.get(id, 0)) < int(need[id]):
			return false
	return true


## Todos os pratos de um tipo, com qualquer ingrediente. Conferir milhares de combinações a cada toque pesaria: fica guardado.
static var _every := {}


static func every(type: String, size_max: int) -> Array:
	var id := "%s:%d" % [type, size_max]
	if not _every.has(id):
		var list: Array = []
		for size in range(1, size_max + 1):
			for it: Array in DishRules._multisets(DishRules.order(), size):
				if DishRules.evaluate(type, it).state == "dish":
					list.append({"t": type, "it": it, "need": counts(it)})
		_every[id] = list
	return _every[id]


## Pratos de um tipo que dá para fazer com o que ainda há.
static func possible(type: String, limits: Dictionary, day: int) -> Array:
	return every(type, DishRules.max_count(type, day)).filter(func(dish: Dictionary) -> bool:
		for id: String in dish.need:
			if int(limits.get(id, 0)) < int(dish.need[id]):
				return false
		return true)


## O valor da caixa agora. `short` = pratos que vão faltar.
static func worth(paid_tips: int, old_dishes: int, short: int = 0) -> int:
	return maxi(1, int(data().value) - paid_tips * int(data().tip_cost) - (old_dishes + short) * int(data().old_cost))


static func coins(sell_total: int, stars: int) -> int:
	return roundi(float(sell_total) * (float(data().pay.base) + float(data().pay.star) * float(stars)))


# --- Contas rápidas -----------------------------------------------------------------------

static func _code(ingredients: Array, slot: Dictionary) -> int:
	var code := 0
	for id: Variant in ingredients:
		code += 1 << (int(slot[str(id)]) * BITS)
	return code


## De quantos jeitos três pratos novos cabem juntos no limite (para de contar ao passar de `cap`).
static func ways(types: Array, limits: Dictionary, pool: Dictionary, cap: int = 1 << 30) -> int:
	var slot := {}
	for id: String in limits:
		if int(limits[id]) > 0:
			slot[id] = slot.size()
	var guard := 0
	var bag := 0
	for id: String in slot:
		guard |= 1 << (int(slot[id]) * BITS + BITS - 1)
		bag += mini(3, int(limits[id])) << (int(slot[id]) * BITS)
	bag |= guard
	var lists: Array = []
	for type: String in types:
		var codes := PackedInt64Array()
		for dish: Dictionary in pool[type]:
			if covers(limits, dish.it):
				codes.append(_code(dish.it, slot))
		if codes.is_empty():
			return 0
		lists.append(codes)
	lists.sort_custom(func(a: PackedInt64Array, b: PackedInt64Array) -> bool: return a.size() < b.size())
	var total := 0
	var memo := {}
	for first: int in lists[0]:
		var left: int = bag - first
		for second: int in lists[1]:
			var rest: int = left - second
			if rest & guard != guard:
				continue
			if not memo.has(rest):
				var fits := 0
				for third: int in lists[2]:
					if (rest - third) & guard == guard:
						fits += 1
				memo[rest] = fits
			total += int(memo[rest])
			if total > cap:
				return total
	return total


# --- A caixa nova -------------------------------------------------------------------------

## Monta uma caixa. `pantry` = {"have": ingredientes que a pessoa consegue, "types": tipos abertos, "day": capítulo};
## `seen` = {chave: nº da caixa em que foi}; `mine` = pratos prontos que é bom deixar caber (o primeiro cabe sempre);
## `fresh` = {"have", "types"} que acabaram de abrir. {} se ainda não dá para pedir três tipos.
## Devolve {types, limits, one, ways, forgot: [chaves que ele esqueceu]}.
static func order(level: int, pantry: Dictionary, seen: Dictionary, rng: RandomNumberGenerator, mine: Array = [], fresh: Dictionary = {}) -> Dictionary:
	var made := _order(level, pantry, seen, rng, mine, fresh)
	# Com poucos ingredientes abertos os pratos novos podem não caber juntos: ele esquece a metade mais antiga, e de novo.
	var gone: Array[String] = []
	var memory := seen.duplicate()
	while made.is_empty() and not memory.is_empty():
		var keys := memory.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return int(memory[a]) < int(memory[b]))
		for key_id: String in keys.slice(0, ceili(keys.size() * 0.5)):
			memory.erase(key_id)
			gone.append(key_id)
		made = _order(level, pantry, memory, rng, mine, fresh)
	if not made.is_empty():
		made.forgot.append_array(gone)
	return made


static func _order(level: int, pantry: Dictionary, seen: Dictionary, rng: RandomNumberGenerator, mine: Array, fresh: Dictionary) -> Dictionary:
	var rule := level_def(level)
	var limit := int(rule.max)
	var low := int(rule.ways[0])
	var high := int(rule.ways[1])
	var day := int(pantry.day)
	var all := {}
	for id: String in pantry.have:
		all[id] = limit
	var pool := {}
	var every := {}
	var types: Array[String] = []
	var forgot: Array[String] = []
	for type: String in pantry.types:
		var list := possible(type, all, day)
		if list.is_empty():
			continue
		var unseen := list.filter(func(dish: Dictionary) -> bool: return not seen.has(key(type, dish.it)))
		# Quase tudo deste tipo já foi: ele esquece a metade mais antiga, e ela volta a valer como nova.
		if unseen.size() < 4:
			var sent: Array[String] = []
			for dish: Dictionary in list:
				var dish_key := key(type, dish.it)
				if seen.has(dish_key) and dish_key not in sent:
					sent.append(dish_key)
			sent.sort_custom(func(a: String, b: String) -> bool: return int(seen[a]) < int(seen[b]))
			var gone := sent.slice(0, mini(ceili(sent.size() * 0.6), sent.size() - 1))  # nunca o último que chegou
			forgot.append_array(gone)
			unseen = list.filter(func(dish: Dictionary) -> bool: return not seen.has(key(type, dish.it)) or key(type, dish.it) in gone)
		if unseen.is_empty():
			unseen = list
			forgot.append_array(seen.keys().filter(func(id: String) -> bool: return id.begins_with(type + ":")))
		types.append(type)
		pool[type] = unseen
		every[type] = list
	if types.size() < 3:
		return {}
	var best := {}
	var gap := 1 << 20
	var started := Time.get_ticks_msec()
	for attempt in 500:
		if not best.is_empty() and (Time.get_ticks_msec() - started > search_msec or (attempt == 300 and not mine.is_empty())):
			break
		var easy := attempt > 220
		var wanted := _shuffled(types, rng).slice(0, 3)
		var sure: Dictionary = {}
		if not mine.is_empty() and attempt < 400:
			sure = mine[0] if attempt < 300 else mine[rng.randi_range(0, mine.size() - 1)]
			if str(sure.t) not in types or not covers(all, sure.it):
				sure = {}
			elif str(sure.t) not in wanted:
				wanted[0] = str(sure.t)
		if not easy and _misses(fresh.get("types", []), wanted, types):
			continue
		var used: Array = []
		for type: String in wanted:
			var options: Array = pool[type]
			used.append_array((sure if str(sure.get("t", "")) == type else options[rng.randi_range(0, options.size() - 1)]).it)
		var limits := counts(used)
		if limits.values().max() > limit or used.size() < (5 if easy else 6):
			continue
		if level < 5 or rng.randf() < 0.3:  # uma folga: nem tudo o que está na bandeja precisa ser usado
			var extra := str(pantry.have[rng.randi_range(0, pantry.have.size() - 1)])
			if int(limits.get(extra, 0)) < limit:
				limits[extra] = int(limits.get(extra, 0)) + 1
		if not easy and _few(fresh.get("have", []), limits):
			continue
		var found := ways(wanted, limits, pool, high + mini(gap, 1 << 16))
		var off := maxi(maxi(low - found, found - high), 0)
		if found < 1 or off >= gap:
			continue
		gap = off
		var sorted := arranged(limits)
		best = {"types": wanted, "limits": sorted, "one": sorted.values().max() == 1}
		if off == 0:
			break
	if best.is_empty():
		return {}
	best["ways"] = ways(best.types, best.limits, pool)
	best["forgot"] = forgot
	return best


static func _misses(news: Array, wanted: Array, types: Array) -> bool:
	for type: Variant in news:
		if str(type) in types and str(type) not in wanted:
			return true
	return false


static func _few(news: Array, limits: Dictionary) -> bool:
	var found := 0
	for id: Variant in news:
		if limits.has(str(id)):
			found += 1
	return found < mini(2, news.size())


static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var result := list.duplicate()
	for index in range(result.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var swap: Variant = result[index]
		result[index] = result[other]
		result[other] = swap
	return result


# --- Durante a caixa ----------------------------------------------------------------------

## Pratos novos que fecham a caixa com o que já está dentro e com as dicas dadas ([] quando já está cheia, null = não fecha).
## `box` = {types, limits}; `inside` = {tipo: ingredientes}; `tips` = {tipo: [ingredientes ditos]}.
static func plan(box: Dictionary, inside: Dictionary, tips: Dictionary, seen: Dictionary, day: int) -> Variant:
	var left: Dictionary = box.limits
	var missing: Array = []
	for type: String in box.types:
		if inside.has(type):
			left = minus(left, inside[type])
		else:
			missing.append(type)
	return _plan(missing, left, tips, seen, day)


static func _plan(missing: Array, left: Dictionary, tips: Dictionary, seen: Dictionary, day: int) -> Variant:
	if missing.is_empty():
		return []
	var type: String = missing[0]
	for dish: Dictionary in possible(type, left, day):
		if seen.has(key(type, dish.it)):
			continue
		var has_tips := true
		for id: Variant in tips.get(type, []):
			if str(id) not in dish.it:
				has_tips = false
				break
		if not has_tips:
			continue
		var rest: Variant = _plan(missing.slice(1), minus(left, dish.it), tips, seen, day)
		if rest != null:
			return [dish] + rest
	return null


## A próxima dica: {"t", "i"} = um ingrediente do prato que falta; {"redo": tipo} = com esse prato a caixa não fecha mais
## valendo tudo (essa é de graça); {} = já contou tudo.
static func next_tip(box: Dictionary, inside: Dictionary, tips: Dictionary, seen: Dictionary, day: int, looking: String = "") -> Dictionary:
	var found: Variant = plan(box, inside, tips, seen, day)
	if found == null:
		var order_in := inside.keys()
		order_in.reverse()
		for type: String in order_in:
			var without := inside.duplicate()
			without.erase(type)
			if plan(box, without, tips, seen, day) != null:
				return {"redo": type}
		return {"redo": str(order_in[0])} if not order_in.is_empty() else {}
	var pick := {}
	for dish: Dictionary in found:
		var rest: Array = (dish.it as Array).filter(func(id: Variant) -> bool: return str(id) not in tips.get(dish.t, []))
		if rest.is_empty():
			continue
		if pick.is_empty() or str(dish.t) == looking:
			pick = {"t": dish.t, "rest": rest}
	if pick.is_empty():
		return {}
	var left: Dictionary = box.limits
	for type: String in inside:
		left = minus(left, inside[type])
	var options := possible(str(pick.t), left, day)
	var rarest := ""
	var fewest := 1 << 20
	for id: String in pick.rest:
		var uses := options.filter(func(dish: Dictionary) -> bool: return id in dish.it).size()
		if uses < fewest:
			fewest = uses
			rarest = id
	return {"t": pick.t, "i": rarest}


## Tipo que falta e não tem mais nenhum prato possível ("" = ainda dá).
static func stuck(box: Dictionary, inside: Dictionary, day: int) -> String:
	var left: Dictionary = box.limits
	for type: String in inside:
		left = minus(left, inside[type])
	for type: String in box.types:
		if not inside.has(type) and possible(type, left, day).is_empty():
			return type
	return ""


## Por que um prato não entra: {} = entra; {"type": true} = ele não pediu o tipo; {"i", "out"} = ingrediente que acabou
## (out = a caixa nem deixa usar). O prato do mesmo tipo que já está dentro sai quando este entra, então não conta.
static func barred(box: Dictionary, inside: Dictionary, type: String, ingredients: Array) -> Dictionary:
	if type not in box.types:
		return {"type": true}
	var left: Dictionary = box.limits
	for other: String in inside:
		if other != type:
			left = minus(left, inside[other])
	var need := counts(ingredients)
	for id: String in need:
		if int(left.get(id, 0)) < int(need[id]):
			return {"i": id, "out": not box.limits.has(id)}
	return {}


## Ainda dá para virar um prato que cabe? Usado pela cozinha, a cada ingrediente na panela.
static func can_finish(type: String, chosen: Array, limits: Dictionary, day: int) -> bool:
	if not covers(limits, chosen):
		return false
	var need := counts(chosen)
	for dish: Dictionary in possible(type, limits, day):
		var have := counts(dish.it)
		var fits := true
		for id: String in need:
			if int(have.get(id, 0)) < int(need[id]):
				fits = false
				break
		if fits:
			return true
	return false
