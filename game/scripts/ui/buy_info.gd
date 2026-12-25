class_name BuyInfo
extends RefCounted
## O que o balão de compra (`BuyBalloon`) mostra de cada construção ou ampliação: nome, frase curta, o que se ganha, o
## que custa, o que falta e para onde o "Ir" leva. Só consulta: quem cobra é o `GameState`.
## Frases em `data/buy.json`; preço, material e requisito continuam em `progression.json`.

const MAX_GAINS := 3


## {id, name, say, state: "ready" | "missing" | "locked" | "owned", reason, verb, cost, needs, gains}.
## `needs`: [{kind: "coins" | "item", id, icon, have, need, done}], moeda primeiro; `gains`: no formato da plaquinha do balão.
static func of(id: String) -> Dictionary:
	if id.contains(":"):
		return _goods(id)
	var data: Dictionary = Database.progression.upgrades.get(id, {})
	var cost := int(data.get("cost", 0))
	var needs: Array[Dictionary] = []
	if cost > 0:
		needs.append(_need("coins", "", QuestArt.icon("coin"), GameState.coins, cost))
	for item: String in data.get("materials", {}):
		needs.append(_need("item", item, QuestArt.item(item), GameState.inventory.count(item), int(data.materials[item])))
	var state := "ready"
	var reason := GameState.requirement_error(data.get("requirements", {}))
	if GameState.has_upgrade(id):
		state = "owned"
	elif reason != "":
		state = "locked"
	elif needs.any(func(need: Dictionary) -> bool: return not need.done):
		state = "missing"
	else:
		reason = GameState.upgrade_error(id)
		if reason != "":
			state = "locked"
	return {"id": id, "name": str(data.get("name", "")), "say": say(id), "state": state, "reason": reason,
		"verb": str(data.get("verb", "Construir" if data.has("materials") else "Comprar")), "cost": cost, "needs": needs, "gains": gains(id)}


## Uma roupa ("wear:<id>") ou um pacote ("pack:<id>") de loja.
static func _goods(offer: String) -> Dictionary:
	var kind := offer.get_slice(":", 0)
	var id := offer.get_slice(":", 1)
	var words: Dictionary = Database.buy.get(kind, {}).get(id, {})
	var data: Dictionary = Database.collections[id] if kind == "wear" else GameState.shop_pack(id)
	var cost := int(data.get("price", 0))
	var result := {"id": offer, "name": str(data.name), "say": str(words.get("say", "")), "state": "ready", "reason": "",
		"verb": "Comprar", "cost": cost, "needs": [_need("coins", "", QuestArt.icon("coin"), GameState.coins, cost)], "gains": []}
	if kind == "wear":
		if GameState.progress.collection.has(id):
			var on: bool = GameState.progress.equipped.get(str(data.slot), "") == id
			result.merge({"state": "owned", "use": {"text": "Ficou lindo nele!" if on else "É do Tiro!", "btn": "give", "btn_text": "Tirar" if on else "Vestir"}}, true)
			return result
	else:
		for item: String in data.get("items", {}):
			result.gains.append({"kind": "gain", "icon": QuestArt.item(item), "amount": int(data.items[item]), "name": Database.item_name(item), "label": "×%d" % int(data.items[item])})
	if GameState.coins < cost:
		result.state = "missing"
		return result
	result.reason = GameState.buy_cosmetic_error(id) if kind == "wear" else GameState.buy_shop_item_error(id)
	if result.reason != "":
		result.state = "locked"
	return result


## Paga e entrega. "" ou o motivo.
static func buy(offer: String) -> String:
	var id := offer.get_slice(":", 1)
	match offer.get_slice(":", 0) if offer.contains(":") else "":
		"wear":
			return GameState.buy_cosmetic(id)
		"pack":
			return GameState.buy_shop_item(id)
	return GameState.buy_upgrade(offer)


## Tudo o que uma loja vende, na ordem das setas: roupas, pacotes e as ampliações do lugar.
static func shop_offers(shop_id: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in Database.collections:
		if str(Database.collections[id].get("shop", "")) == shop_id:
			result.append("wear:" + id)
	for id: String in GameState.shop_items(shop_id):
		result.append("pack:" + id)
	var shop: Dictionary = Database.shop(shop_id)
	result.append_array(Database.worlds.get(str(shop.get("world", "")), {}).get("places", {}).get(str(shop.get("place", "")), {}).get("upgrades", []))
	return result


static func _need(kind: String, id: String, icon: Texture2D, have: int, need: int) -> Dictionary:
	return {"kind": kind, "id": id, "icon": icon, "have": mini(have, need), "need": need, "done": have >= need}


## Frase curta; construção sem frase própria usa a descrição.
static func say(id: String) -> String:
	var own := str(Database.buy.get("upgrades", {}).get(id, {}).get("say", ""))
	return own if own != "" else str(Database.progression.upgrades.get(id, {}).get("description", ""))


## O que falta, em uma frase: "Faltam 34 moedas", "Falta 1 tábua".
static func missing_text(need: Dictionary) -> String:
	var left := int(need.need) - int(need.have)
	if need.kind == "coins":
		return "Falta 1 moeda" if left == 1 else "Faltam %d moedas" % left
	return ("Falta %s" if left == 1 else "Faltam %s") % QuestArt.counted(left, Database.item_name(str(need.id)))


## Para onde o "Ir" leva: a origem do que falta ou, trancado, o primeiro passo que abre.
static func way(id: String, need: Dictionary) -> Dictionary:
	var help := TaskHelp.describe("upgrade", id)
	if need.get("kind", "") == "coins":
		help = TaskHelp.describe("coins", "", int(need.need))
	elif need.get("kind", "") == "item":
		help = TaskHelp.describe("item", str(need.id), int(need.need))
	var target: Dictionary = help.get("next_target", help.get("target", {}))
	return target if not target.is_empty() and str(target.get("place", "")) != "buy:" + id else {"screen": "tasks"}


## A construção à vista no mapa a que uma ampliação pertence (a própria, se não for ampliação).
static func base_of(id: String) -> String:
	for depot: String in Database.progression.storage:
		var data: Dictionary = Database.progression.storage[depot]
		if id in data.get("levels", []):
			return str(data.building)
	for station: String in Database.stations:
		var data: Dictionary = Database.stations[station]
		if data.get("slot_upgrades", {}).has(id) or data.get("capacity_upgrades", {}).has(id):
			return str(data.get("upgrade", station))
	return "stall" if id in ["stall_2", "stall_3"] else id


## O desenho da construção no mapa; sem ele, o ícone.
static func picture(id: String) -> Texture2D:
	var data: Dictionary = Database.progression.upgrades[id]
	var base := base_of(id)
	var room_id := str(Database.worlds.get(str(data.get("world", "")), {}).get("room", ""))
	if room_id != "":
		for object: Dictionary in Database.room(room_id).get("objects", []):
			if str(object.get("upgrade", "")) == base and not object.has("animal_station"):
				return load(str(object.sprite)) as Texture2D
	return QuestArt.icon(str(data.get("icon", "")))


## A construção em miniatura, para a plaquinha; desenho em pixel não encolhe bem, então vale o ícone.
static func _small(id: String) -> Texture2D:
	var art := picture(id)
	return QuestArt.icon(str(Database.progression.upgrades[id].get("icon", ""))) if UiKit.is_pixel(art) else art


## A plaquinha dourada: quanto espaço passa a caber, o que passa a sair dali ou o bônus.
static func gains(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var own: Dictionary = Database.buy.get("upgrades", {}).get(id, {}).get("gain", {})
	for item: String in own.get("items", []):
		result.append(_gain(QuestArt.item(item), "", Database.item_name(item)))
	if own.has("icon"):
		result.append(_gain(QuestArt.icon(str(own.icon)), str(own.get("text", "")), ""))
	if not result.is_empty():
		return result
	var space := GameState.storage_upgrade_preview(id)
	if not space.is_empty():
		return [_gain(_small(id), "%d → %d" % [int(space.from), int(space.to)], "")]
	for station: String in Database.stations:
		var data: Dictionary = Database.stations[station]
		if data.get("slot_upgrades", {}).has(id):
			var slots := GameState.station_slots(station)
			return [_gain(_small(id), "%d → %d" % [slots, slots + int(data.slot_upgrades[id])], "")]
		if data.get("capacity_upgrades", {}).has(id):
			var room := GameState.animal_capacity(station)
			return [_gain(_small(id), "%d → %d" % [room, room + int(data.capacity_upgrades[id])], "")]
		if id == station or str(data.get("upgrade", "")) == id:
			return _made_at(station)
	return result


## Os primeiros produtos diferentes de uma estação.
static func _made_at(station: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Array[String] = []
	for recipe: String in Database.recipes:
		var data: Dictionary = Database.recipes[recipe]
		var output := Database.recipe_output(data)
		if str(data.get("station", "")) != station or data.get("hidden", false) or output in seen or output == "":
			continue
		seen.append(output)
		result.append(_gain(QuestArt.item(output), "", Database.item_name(output)))
		if result.size() == MAX_GAINS:
			break
	return result


static func _gain(icon: Texture2D, label: String, name: String) -> Dictionary:
	return {"kind": "gain", "icon": icon, "amount": 1, "name": name, "label": label}
