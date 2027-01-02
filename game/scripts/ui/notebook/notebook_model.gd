class_name NotebookModel
extends RefCounted
## O que o Caderno do Tiro mostra, lido do jogo de verdade (só consulta; nada aqui muda o estado).
## Cada coisa tem um id: item puro ("carrot"), roupa "#topknot_bow", animal "&chicken_white", cachorro amigo "!pipoca" ou
## pessoa "@lais". Os lugares, os grupos, quem dá o quê e as falas vêm de `data/codex.json`; de onde a coisa sai, do que ela
## precisa e para que serve saem das tabelas do jogo. Prato de cozinha não entra: mora no Livro de receitas.

const DIR := "res://assets/sprites/ui/notebook/"
const MISSIONS := "res://assets/sprites/ui/missions/"
const KITCHEN: Array[String] = ["stove", "blender"]
const MAX_ORIGINS := 4

static var _places: Array[Dictionary] = []
static var _place_of: Dictionary = {}
static var _made_by: Dictionary = {}
static var _hidden: Array = []  # coisas do pedido dourado, enquanto ele está desligado
static var _source: Variant = null  # o `Database.codex` de quando as listas foram montadas


# --- Lugares ---------------------------------------------------------------------------------

## [{id, name, icon, go, groups: [{name, items}], items}], com os peixes nas três faixas da lagoa e o que ainda não foi
## arrumado à mão (item novo do jogo) já no lugar de onde ele sai.
static func places() -> Array[Dictionary]:
	var secret := GameState.secret_config()
	var hidden := [secret.get("bait", ""), secret.get("fish", ""), secret.get("stew", "")].filter(func(id: String) -> bool: return GameState.secret_hidden(id))
	if not _places.is_empty() and is_same(_source, Database.codex) and _hidden == hidden:
		return _places
	_source = Database.codex
	_hidden = hidden
	_places = []
	_place_of.clear()
	_made_by.clear()
	for data: Dictionary in Database.codex.places:
		var place := data.duplicate(true)
		for group: Dictionary in place.groups:
			if group.has("fish"):
				var ids: Array = Database.fishing.fish.keys().filter(func(id: String) -> bool:
					return str(Database.fishing.fish[id].get("zone", "")) == str(group.fish) and Database.items.has(id))
				group.items = ids
			group.items = (group.items as Array).filter(func(id: String) -> bool: return id not in hidden)
			for id: String in group.items:
				_place_of[id] = place.id
		_places.append(place)
	for id: String in Database.items:
		if not _place_of.has(id) and not is_dish(id) and id not in hidden and id not in Database.codex.leave_out:
			var target := _natural_place(id)
			_place_of[id] = target.id
			(target.groups[-1].items as Array).append(id)
	for place: Dictionary in _places:
		var every: Array[String] = []
		for group: Dictionary in place.groups:
			for id: String in group.items:
				every.append(id)
		place["items"] = every
	return _places


## Coisa nova no jogo que ninguém arrumou no `codex.json`: entra no lugar de onde sai.
static func _natural_place(id: String) -> Dictionary:
	var want := "presentes"
	for origin: Dictionary in origins(id):
		var home := str(Database.codex.origins.get(origin.kind, {}).get("place", ""))
		if home != "":
			want = home
			break
	for place: Dictionary in _places:
		if place.id == want:
			return place
	return _places[-1]


static func place(id: String) -> Dictionary:
	for data: Dictionary in places():
		if data.id == id:
			return data
	return {}


static func place_of(id: String) -> String:
	places()
	return str(_place_of.get(id, ""))


## Todos os ids do caderno, na ordem das folhas.
static func all() -> Array[String]:
	var result: Array[String] = []
	for data: Dictionary in places():
		result.append_array(data.items)
	return result


## Prato de cozinha: comida que sai do fogão ou do liquidificador (inclui os inventados).
static func is_dish(id: String) -> bool:
	if id.begins_with(DishRules.PREFIX):
		return true
	if id in Database.codex.not_dishes or not Database.items.has(id):
		return false
	return _recipes_of(id).any(func(recipe_id: String) -> bool: return str(Database.recipes[recipe_id].station) in KITCHEN)


static func _recipes_of(id: String) -> Array:
	if _made_by.is_empty():
		for recipe_id: String in Database.recipes:
			var output := Database.recipe_output(Database.recipes[recipe_id])
			if not bool(Database.recipes[recipe_id].get("hidden", false)):
				_made_by[output] = (_made_by.get(output, []) as Array) + [recipe_id]
	return _made_by.get(id, [])


# --- O que já conhece ------------------------------------------------------------------------

static func bare(id: String) -> String:
	return id.substr(1) if id[0] in ["#", "&", "!", "@"] else id


static func known(id: String) -> bool:
	var plain := bare(id)
	match id[0]:
		"#": return GameState.progress.collection.has(plain)
		"&": return int(GameState.animals.get(plain, 0)) > 0
		"!": return FriendsUi.known(plain)
		"@": return plain == "lais" or GameState.progress.seen.has("npc_intro:" + plain) or GameState.progress.stat("talk:" + plain) > 0
	return GameState.notebook.met.has(plain) or GameState.progress.stat("fish:" + plain) > 0


## Conhece, mas o caderno ainda não mostrou.
static func is_new(id: String) -> bool:
	return known(id) and not GameState.notebook.shown.has(id)


static func fresh() -> Array[String]:
	return all().filter(is_new)


static func has_fresh() -> bool:
	return all().any(is_new)


static func place_fresh(place_id: String) -> bool:
	return (place(place_id).get("items", []) as Array).any(is_new)


## Quantas coisas do lugar já têm cor, e quantas existem. As novas só contam depois de pintadas.
static func count(place_id: String) -> Vector2i:
	var items: Array = place(place_id).get("items", [])
	return Vector2i(items.filter(func(id: String) -> bool: return known(id) and not is_new(id)).size(), items.size())


static func mark_shown(ids: Array) -> void:
	GameState.see_in_notebook(ids)


## O caderno abriu. Primeira vez num save de antes dele: tudo o que já conhecia entra colorido, sem festa.
static func note_opened() -> void:
	GameState.see_in_notebook(fresh() if GameState.notebook.quiet else [], true)
	PetNotebook.confirm_unlocks()


# --- Nome e desenho --------------------------------------------------------------------------

static func title(id: String) -> String:
	var plain := bare(id)
	if Database.codex.names.has(id):
		return str(Database.codex.names[id])
	match id[0]:
		"&": return str(Database.animals[plain].name)
		"!": return str(Database.friends.friends[plain].name)
		"@": return str(Database.npcs.get(plain, {}).get("name", plain))
	return Database.item_name(plain)


static func picture(id: String) -> Texture2D:
	var plain := bare(id)
	match id[0]:
		"#":
			var worn := DIR + "wear_%s.png" % plain
			return load(worn) as Texture2D if ResourceLoader.exists(worn) else Database.item_icon(plain)
		# desenhos próprios da folha: os do mapa e do passeio são miúdos e ficavam serrilhados neste tamanho
		"&": return _own("animal_" + plain, func() -> Texture2D: return load(str(Database.animals[plain].sprite)))
		"!": return _own("friend_" + plain, func() -> Texture2D: return icon("friend:" + plain))
		"@": return face(plain)
	return BagModel.picture(id)  # o mesmo desenho da Mochila, que é grande e aparece igual nas duas telas


static func _own(file: String, other: Callable) -> Texture2D:
	var path := DIR + file + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else other.call()


static func face(npc: String) -> Texture2D:
	if npc == "tiro":
		return load(DogArt.picture("face"))
	return _own("face_" + npc, func() -> Texture2D: return BagModel.face(npc))


## "mission:sprout", "book:greenhouse", "item:wood", "friend:pipoca", "station:atelier" ou "market:...".
static func icon(code: String) -> Texture2D:
	var name := code.get_slice(":", 1)
	var path := ""
	match code.get_slice(":", 0):
		"mission": path = MISSIONS + name + ".png"
		"book": path = DIR + "item_%s.png" % name
		"market": path = "res://assets/sprites/ui/market/%s.png" % name
		"friend": path = "res://assets/sprites/ui/leash/friend_%s_sit.png" % name
		"ui": path = "res://assets/sprites/ui/%s.png" % name
		"trick": return DogArt.trick_icon(name)
		"station": return BagModel.station_icon(name)
		"item": return picture(name)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func scene(place_id: String) -> Texture2D:
	return load(DIR + "scene_%s.webp" % place_id) as Texture2D


static func line(key: String) -> String:
	return str(Database.codex.say.get(key, ""))


# --- Medalhas ----------------------------------------------------------------------------------

## As conquistas da primeira semana (as três linhas de `week_routine.json`): a lápis até o prêmio sair.
static func medals() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for line_id: String in Database.week_routine.lines:
		list.append_array(GameState.week_line_rows(line_id))
	return list


static func medal(id: String) -> Dictionary:
	for row: Dictionary in medals():
		if str(row.id) == id:
			return row
	return {}


# --- De onde vem -----------------------------------------------------------------------------

## [{kind, name, icon, note, say, target, closed, needs: [{id, name, texture, have, need, coins}]}], os lugares abertos primeiro.
## `closed` = "" quando dá para ir; senão a frase curta de quando abre.
static func origins(id: String) -> Array[Dictionary]:
	var plain := bare(id)
	var found: Array[Dictionary] = []
	match id[0]:
		"&":
			var kind := str(Database.animals[plain].station)
			found.append(_origin(kind, {"world": "farm", "place": kind}, "", [_coins(GameState.animal_price(plain))]))
			return found
		"!":
			found.append(_origin("praca", {"world": "park", "place": "friend:" + plain}))
			return found
		"@":
			var who: Dictionary = Database.codex.people.get(plain, {})
			var home: Dictionary = who.get("to", {"world": Database.npc_world(plain), "place": "npc:" + plain})
			found.append(_origin("person", home, str(who.get("does", "")), [], str(who.get("where", "")), face(plain)))
			return found
		"#": return _clothes_origins(plain)
	if Database.codex.digs.has(plain):
		var spot := str(Database.codex.digs[plain])
		found.append(_origin("mound", {"world": spot}, _in(spot)))
	for source: Dictionary in Database.item_sources(plain):
		var kind := str(source.key).get_slice(":", 0)
		var name := str(source.key).get_slice(":", 1)
		var target := Places.goal_target(source)
		match kind:
			"harvest":
				var crop: Dictionary = Database.crops[name]
				var where := "greenhouse" if str(crop.get("greenhouse", "")) == "only" else "garden"
				var cost: Array = [_coins(int(crop.coins))] if int(crop.get("coins", 0)) > 0 else []
				var origin := _origin(where, target, _note(int(crop.seconds), int(crop["yield"][plain])), cost)
				_locked_crop(origin, name, crop)
				found.append(origin)
			"orchard": found.append(_origin("orchard", target))
			"shop":
				var pack: Dictionary = Database.progression.shop_items[name]
				var where := str({"week_cart": "cart", "petshop": "petshop"}.get(str(pack.shop), "stall"))
				var amount := int(pack.get("items", {}).get(plain, 1))
				found.append(_origin(where, target, "Vem %d" % amount if amount > 1 else "", [_coins(int(pack.get("price", 0)))]))
			"fish":
				var fish: Dictionary = Database.fishing.fish[plain]
				var bait := str(fish.get("bait", Database.codex.bait_zone.get(str(fish.zone), "bait_worm")))
				found.append(_origin("pond", target, str({"day": "Só de manhã", "morning": "Só de manhã", "dawn": "Só de manhã", "night": "Só de noite"}.get(
					str(fish.get("hour", "any")), "")), [_need(bait, 1)]))
			"activity":
				if name != "orchard_harvest":
					_merge_site(found, plain, name, target)
			"walk": found.append(_origin("leash", target, str(Database.walks.walks[name].name)))
			"find": found.append(_origin("mound", target, _in(name)))
	for recipe_id: String in _recipes_of(plain):
		found.append(_recipe_origin(recipe_id, plain))
	if found.is_empty():
		var giver := str(Database.codex.givers.get(plain, "lais"))
		var home: Dictionary = {"screen": "pet"} if giver == "lais" else {"world": Database.npc_world(giver), "place": "npc:" + giver}
		found.append(_origin("gift", Database.codex.people[giver].get("to", home), "", [], BagModel.who(giver), face(giver)))
	return _open_first(found)


## Planta que ainda não dá para plantar: ou falta só comprar a semente (o Ir leva à banca), ou ela abre mais tarde.
static func _locked_crop(origin: Dictionary, id: String, crop: Dictionary) -> void:
	if origin.closed != "" or GameState.content_error("crop", id, crop) == "":
		return
	for key: String in crop.get("requirements", {}).get("stats", {}):
		var pack := key.trim_prefix("buy:")
		if key.begins_with("buy:") and Database.progression.shop_items.has(pack):
			origin.target = Places.goal_target({"type": "stat", "key": "shop:" + pack})
			origin.needs = [_coins(int(Database.progression.shop_items[pack].price))]
			origin.closed = closed(origin.target)
			origin.go = "Comprar a semente"
			origin.say = "Falta só a semente!"
			return
	origin.closed = line("closed_seed")


static func _clothes_origins(plain: String) -> Array[Dictionary]:
	var data: Dictionary = Database.collections[plain]
	var found: Array[Dictionary] = []
	for recipe_id: String in _recipes_of(plain):
		found.append(_recipe_origin(recipe_id, plain))
	for pack: Dictionary in Database.progression.shop_items.values():
		if str(pack.get("collection", "")) == plain:
			found.append(_origin("cart", {"world": "farm", "place": "week_cart"}, "", [_coins(int(pack.price))]))
	if str(data.get("shop", "")) == "petshop":
		found.append(_origin("petshop", {"world": "park", "place": "petshop"}, "", [_coins(int(data.get("price", 0)))]))
	var source := str(data.get("source", ""))
	if source.begins_with("walk:"):
		found.append(_origin("leash", {"world": "park", "place": "walk"}, str(Database.walks.walks[source.get_slice(":", 1)].name)))
	elif source.begins_with("legendary:"):
		found.append(_origin("leash", {"world": "park", "place": "walk"}, "Bem raro"))
	elif source.begins_with("friend:"):
		var friend := source.get_slice(":", 1)
		found.append(_origin("praca", {"world": "park", "place": "friend:" + friend}, "", [], str(Database.friends.friends[friend].name), icon("friend:" + friend)))
	elif source == "friends":
		found.append(_origin("praca", {"world": "park", "place": "friends"}, "Os seis amigos"))
	elif source.begins_with("project:"):
		found.append(_origin("praca", Places.goal_target({"type": "project", "key": source.get_slice(":", 1)}), str(Database.project(source.get_slice(":", 1)).name)))
	if found.is_empty():
		for quest_id: String in Database.quests:
			var quest: Dictionary = Database.quests[quest_id]
			if plain in quest.get("rewards", {}).get("collections", []):
				var giver := str(quest.get("npc", "lais"))
				found.append(_origin("gift", {"screen": "tasks"}, "", [], BagModel.who(giver), face(giver)))
				break
	if found.is_empty():
		for key: String in Database.finds.sets:
			if plain in Database.finds.sets[key].get("rewards", {}).get("collections", []):
				found.append(_origin("mound", Places.goal_target({"type": "stat", "key": "find:" + str(Database.finds.sets[key].world)}), str(Database.finds.sets[key].name)))
				break
	if plain == "week_chef_hat":  # a nona habilidade de cozinheiro
		found.append(_origin("stove", {"world": "house", "place": "stove"}, "Nível máximo", [], "Cozinheiro"))
	if found.is_empty():
		for quest_id: String in Database.routines.weekly.missions:
			var week: Dictionary = Database.routines.weekly.missions[quest_id]
			if plain in week.get("rewards", {}).get("collections", []):
				var asker := str(week.get("npc", "bloblo"))
				found.append(_origin("gift", {"screen": "tasks"}, "Pedido da semana", [], BagModel.who(asker), face(asker)))
				break
	if found.is_empty():  # lembrança de uma missão que não existe mais: só quem ganhou naquela época a vê
		found.append(_origin("gift", {"screen": "pet"}, "", [], BagModel.who("lais"), face("lais")))
	return _open_first(found)


## Coleção de tesouros completa com o prêmio esperando; "" quando não há.
static func prize(place_id: String = "tesouros") -> String:
	if place_id == "tesouros":
		for id: String in Database.finds.sets:
			if id not in GameState.finds.claimed_sets and GameState.find_set_progress(id) >= Database.finds.sets[id].items.size():
				return id
	return ""


## "O Feirante" vira "do Feirante"; "A vovó", "da vovó".
static func of(who: String) -> String:
	if who.begins_with("O "): return "do " + who.substr(2)
	return "da " + who.substr(2) if who.begins_with("A ") else ("de " + who if who != "" else "")


static func _open_first(list: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for closed: bool in [false, true]:
		for origin: Dictionary in list:
			if (origin.closed != "") == closed:
				result.append(origin)
	return result.slice(0, MAX_ORIGINS)


static func _origin(kind: String, target: Dictionary, note: String = "", needs: Array = [], name: String = "", texture: Texture2D = null) -> Dictionary:
	var data: Dictionary = Database.codex.origins.get(kind, {})
	return {"kind": kind, "name": name if name != "" else str(data.get("name", "")), "icon": texture if texture != null else icon(str(data.get("icon", ""))),
		"note": note, "say": str(data.get("say", "")), "go": "", "target": target, "closed": closed(target), "needs": needs.filter(func(need: Dictionary) -> bool: return int(need.need) > 0)}


static func _recipe_origin(recipe_id: String, output: String) -> Dictionary:
	var recipe: Dictionary = Database.recipes[recipe_id]
	var station := str(recipe.station)
	var needs: Array = []
	for id: String in recipe.get("inputs", {}):
		needs.append(_need(id, int(recipe.inputs[id])))
	var home := Database.place_with_panel("station:" + station)
	var target := {}
	if home[0] != "":
		target = {"world": home[0], "place": "recipe:" + recipe_id, "spot": home[1]}
		var building := Database.station_upgrade(station)
		if not GameState.has_upgrade(building) and Database.progression.upgrades.has(building):
			target = Places.goal_target({"type": "owned", "key": building})
	return _origin(station, target, _note(int(GameState.recipe_seconds(recipe_id)), int(recipe.get("qty", 1))), needs)


## Coisa da Natureza: um lugar só, mesmo com várias buscas (vale a que já abriu; senão a mais curta).
static func _merge_site(found: Array[Dictionary], id: String, route: String, target: Dictionary) -> void:
	var activity: Dictionary = Database.progression.activities[route]
	var site := ""
	for key: String in Database.progression.nature_sites:
		if id in Database.progression.nature_sites[key].resources and str(activity.get("place", "")) in _groups_of(key):
			site = str({"trees": "bosque", "rocks": "caverna", "fibers": "prado"}.get(key, ""))
	if site == "" or found.any(func(origin: Dictionary) -> bool: return origin.kind == site):
		return
	found.append(_origin(site, target, _note(int(activity.seconds), int(activity.rewards.items[id]))))


static func _groups_of(site: String) -> PackedStringArray:
	return str(Database.worlds.nature.places[site].panel).trim_prefix("nature:").split("+")


static func _need(id: String, amount: int) -> Dictionary:
	return {"id": id, "name": Database.item_name(id), "texture": picture(id), "have": GameState.inventory.count(id), "need": amount, "coins": false}


static func _coins(price: int) -> Dictionary:
	return {"id": "", "name": "moedas", "texture": coin(), "have": GameState.coins, "need": price, "coins": true}


static func coin() -> Texture2D:
	return icon("mission:coin")


static func _note(seconds: int, amount: int) -> String:
	var time := TimeText.short(seconds) if seconds > 0 else ""
	if amount <= 1:
		return time
	return ("%s · dá %d" % [time, amount]) if time != "" else "Dá %d" % amount


static func _in(world: String) -> String:
	return "%s%s" % [str(Database.worlds[world].get("in_name", world)).left(1).to_upper(), str(Database.worlds[world].get("in_name", world)).substr(1)]


## "" = dá para ir agora. Senão, a frase curta (mundo fechado ou lugar que ainda não abriu).
static func closed(target: Dictionary) -> String:
	if target.is_empty():
		return line("closed")
	if target.has("tricks"):
		return ""
	if not target.has("world"):
		return ""
	var world := str(target.world)
	if Places.world_error(world) != "":
		return "%s abre mais tarde!" % _in_article(world)
	var key := str(target.get("spot", target.get("place", ""))).get_slice(":", 0)
	var spots: Dictionary = Database.worlds[world].places
	if key == "buy":
		var building: Dictionary = Database.progression.upgrades.get(str(target.place).get_slice(":", 1), {})
		return line("closed") if GameState.requirement_error(building.get("requirements", {})) != "" else ""
	if key in ["crop", "recipe"]:
		return ""
	if key == "friend":
		return "" if GameState.friend_unlocked(str(target.place).get_slice(":", 1)) else line("closed")
	if key == "npc":
		return "" if GameState.progress.npc_visible(str(target.place).get_slice(":", 1)) else line("closed")
	if spots.has(key) and Places.place_error(spots[key]) != "":
		return line("closed")
	return ""


static func _in_article(world: String) -> String:
	return str({"farm": "O Sítio", "park": "A Praça", "village": "A Vila", "nature": "A Natureza"}.get(world, "Esse lugar"))


# --- Para que serve --------------------------------------------------------------------------

## [{id, name, texture}]: o que se faz com isto. "*tiro" = ele come; "*cozinhar" = vira prato (abre o Livro de receitas).
static func uses(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if id[0] in ["#", "&", "!", "@"]:
		if id[0] == "&":
			var product := "egg" if str(Database.animals[bare(id)].station) == "chicken_coop" else "milk"
			result.append(_use(product))
		return result
	var item: Dictionary = Database.items.get(id, {})
	var cooks := false
	var seen: Dictionary = {}
	for recipe_id: String in Database.recipes:
		var recipe: Dictionary = Database.recipes[recipe_id]
		if not recipe.get("inputs", {}).has(id) or bool(recipe.get("hidden", false)):
			continue
		var output := Database.recipe_output(recipe)
		if is_dish(output):
			cooks = true
		elif not seen.has(output):
			seen[output] = true
			result.append(_use("#" + output if Database.collections.has(output) else output))
	if not cooks:
		for ingredient: Dictionary in Database.dishes.ingredients.values():
			cooks = cooks or id in ingredient.get("items", [])
	if item.has("feed") or id == "dog_food":
		result.push_front({"id": "*tiro", "name": "O Tiro come", "texture": face("tiro")})
	if cooks:
		result.push_front({"id": "*cozinhar", "name": "Cozinhar", "texture": icon("mission:stove")})
	return result


static func _use(id: String) -> Dictionary:
	return {"id": id, "name": title(id), "texture": picture(id)}


# --- Quem está pedindo -----------------------------------------------------------------------

## {item: {npc, have, need}} do que alguém pede e tem folha no caderno (os bilhetinhos da parede e o rosto no cartão).
static func wanted() -> Dictionary:
	var result := {}
	var asks := BagModel.asks()
	for id: String in asks:
		if place_of(id) != "":
			result[id] = {"npc": str(asks[id].npc), "have": int(asks[id].have), "need": int(asks[id].need)}
	for entry: Dictionary in QuestBoard.requests():
		if not entry.has("quest"):
			continue
		for step: Dictionary in entry.steps:
			var goal: Dictionary = step.goal
			var id := str(goal.get("key", ""))
			if str(goal.get("type", "")) in ["deliver", "have"] and place_of(id) != "" and not result.has(id):
				result[id] = {"npc": str(entry.get("npc", "lais")), "have": GameState.inventory.count(id), "need": int(goal.get("target", 1))}
	return result
