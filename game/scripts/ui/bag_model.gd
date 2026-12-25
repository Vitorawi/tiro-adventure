class_name BagModel
extends RefCounted
## O que a Mochila mostra, só em consulta: os lugares (geladeira, silo, armazém, baú e "Especiais"), o que mora em cada um,
## quem pediu o quê e o que dá para fazer com cada coisa. Nenhuma regra mora aqui: tudo vem do `GameState` e do `Database`.

const SPECIAL := "special"  # o que não ocupa lugar: a mochila de couro
const ORDER: Array[String] = ["fridge", "silo", "warehouse", "chest"]
const PER_PAGE := 9
const DIR := "res://assets/sprites/ui/bag/"
const PLAIN := Color("c9a06a")
const USED_IN := {"stove": "Vira prato no fogão", "blender": "Vai no liquidificador", "workbench": "Usa na bancada",
	"mill": "Usa no moinho", "dairy": "Usa na queijaria", "sewing": "Usa na costura", "atelier": "Usa no ateliê",
	"chicken_coop": "Ração das galinhas", "cow_barn": "Ração das vacas"}
const MAX_SOURCES := 2
# Coisa quase branca pareceria barra vazia: o ovo fica da cor da gema e o leite, azulado.
const PALE := {"egg": "#ffc95c", "milk": "#b9dcf0"}
const SOLD_AT := {"farm_stall": "Compra na banca", "week_cart": "Compra na carroça", "market": "Compra no Feirante", "petshop": "Compra no pet shop"}
const MADE_IN := {"stove": "Faz no fogão", "blender": "Faz no liquidificador", "workbench": "Faz na bancada", "mill": "Faz no moinho",
	"dairy": "Faz na queijaria", "sewing": "Faz na costura", "atelier": "Faz no ateliê", "chicken_coop": "Vem das galinhas",
	"cow_barn": "Vem das vacas"}
## Cada lugar: água do cartão (alto e baixo), fundo do desenho na faixa e a prateleira (altura, onde a coisa pisa, faixa do
## nome e as cores dele).
const SKIN := {
	"fridge": {"high": Color("a9dcfb"), "low": Color("5fb2e6"), "tint": Color("c4e4f7"),
		"h": 49.0, "foot": 9.0, "name_y": 20.0, "name_h": 26.0, "ink": Color("5a2c12"), "edge": Color(0, 0, 0, 0)},
	"silo": {"high": Color("ffd873"), "low": Color("f2a62c"), "tint": Color("fae0a0"),
		"h": 55.0, "foot": 17.0, "name_y": 20.0, "name_h": 32.0, "ink": Color("fff6de"), "edge": Color("7a3f0a")},
	"warehouse": {"high": Color("c0dd8f"), "low": Color("79a94a"), "tint": Color("d3e4ae"),
		"h": 51.0, "foot": 8.0, "name_y": 14.0, "name_h": 34.0, "ink": Color("fff3dc"), "edge": Color("54200c")},
	"chest": {"high": Color("e0bdf6"), "low": Color("a26fd2"), "tint": Color("e0c4f2"),
		"h": 49.0, "foot": 6.0, "name_y": 13.0, "name_h": 33.0, "ink": Color("fff3dc"), "edge": Color("2f1240")},
	"special": {"high": Color("f3dcae"), "low": Color("dbb273"), "tint": Color("f5e0b8"),
		"h": 50.0, "foot": 6.0, "name_y": 12.0, "name_h": 34.0, "ink": Color("fff3dc"), "edge": Color("5a270a")},
}

static var _art: Dictionary = {}
static var _trimmed: Dictionary = {}
static var _icons: Dictionary = {}


static func art() -> Dictionary:
	if _art.is_empty():
		_art = JSON.parse_string(FileAccess.get_file_as_string("res://data/bag_art.json"))
	return _art


static func skin(depot: String) -> Dictionary:
	return SKIN.get(depot, SKIN[SPECIAL])


# --- Lugares -------------------------------------------------------------------------------------------------

static func depot_of(id: String) -> String:
	var depot := GameState.storage_of(id)
	return depot if depot != "" else SPECIAL


## Os lugares à vista: ligados e já construídos (ou com algo guardado); "Especiais" só com alguma coisa dentro.
static func depots() -> Array[String]:
	var result: Array[String] = []
	var order: Array[String] = ORDER.duplicate()
	for id: String in Database.progression.storage:
		if id not in order:
			order.append(id)
	for id: String in order:
		if not Database.progression.storage.has(id) or not GameState.storage_active(id):
			continue
		if GameState.has_upgrade(str(Database.progression.storage[id].building)) or GameState.storage_used(id) > 0:
			result.append(id)
	if result.is_empty() or not items(SPECIAL).is_empty():
		result.append(SPECIAL)
	return result


static func depot_name(id: String) -> String:
	return "Especiais" if id == SPECIAL else GameState.storage_name(id)


## Nome curto para o cartão de baixo ("Cesto da horta" vira "Cesto").
static func short_name(id: String) -> String:
	return depot_name(id).get_slice(" ", 0)


static func limited(id: String) -> bool:
	return id != SPECIAL and GameState.storage_active(id)


## O que mora num lugar, na ordem do items.json (pratos inventados no fim).
static func items(depot: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) > 0 and depot_of(id) == depot:
			result.append(id)
	var rank := _ranks()
	result.sort_custom(func(a: String, b: String) -> bool:
		var first := int(rank.get(a, 9999))
		var second := int(rank.get(b, 9999))
		return first < second if first != second else a < b)
	return result


static var _rank: Dictionary = {}
static var _rank_size := -1


static func _ranks() -> Dictionary:
	if _rank_size != Database.items.size():
		_rank_size = Database.items.size()
		_rank = {}
		var at := 0
		for id: String in Database.items:
			var category := str(Database.items[id].get("category", "product"))
			# Na geladeira o que se come vem antes dos ingredientes; nos especiais, o que é do Tiro antes dos achados.
			var group := 3 if id.begins_with(DishRules.PREFIX) else int({"food": 0, "keepsake": 0, "care": 1, "find": 2}.get(category, 1))
			_rank[id] = group * 1000 + at
			at += 1
	return _rank


## A compra que abre mais lugar: a próxima ampliação, ou o próprio depósito enquanto ele é só um cesto. "" = nada a comprar.
static func bigger(depot: String) -> String:
	if not limited(depot):
		return ""
	var building := str(Database.progression.storage[depot].building)
	if not GameState.has_upgrade(building):
		var data: Dictionary = Database.progression.upgrades.get(building, {})
		var closed := data.is_empty() or data.has("auto_grant") or data.has("kit") or GameState.requirement_error(data.get("requirements", {})) != ""
		return "" if closed else building
	return GameState.storage_next_upgrade(depot)


# --- Desenhos ------------------------------------------------------------------------------------------------

static func depot_icon(depot: String) -> Texture2D:
	return load(DIR + "icon_%s.png" % (depot if SKIN.has(depot) else SPECIAL)) as Texture2D


## O desenho grande da coisa: o da prateleira; prato montado por peças; ou o ícone do jogo.
static func picture(id: String) -> Texture2D:
	var path := DIR + "item_%s.png" % ("map_piece" if id.begins_with("map_piece") else id)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var food := StationWood.food_texture(id)
	var texture := food if food != null else Database.item_icon(id)
	var trim: Array = art().items.get(id, {}).get("trim", [])
	if texture == null or trim.is_empty() or DishArt.texture(id) != null:
		return texture
	# O desenho do jogo tem folga em volta: recortado, ele pisa na prateleira como os outros.
	if not _trimmed.has(id):
		var cut := AtlasTexture.new()
		cut.atlas = texture
		cut.region = Rect2(trim[0], trim[1], trim[2], trim[3])
		cut.filter_clip = true
		_trimmed[id] = cut
	return _trimmed[id]


static func picture_path(id: String) -> String:
	var path := DIR + "item_%s.png" % ("map_piece" if id.begins_with("map_piece") else id)
	return path if ResourceLoader.exists(path) else ""


## A cor da coisa na barra do espaço.
static func color(id: String) -> Color:
	var data: Dictionary = art().items.get("map_piece" if id.begins_with("map_piece") else id, {})
	if data.has("color"):
		return Color(str(PALE.get(id, data.color)))
	# Prato inventado: um tom de comida sempre igual para a mesma receita.
	return Color.from_hsv(fmod(0.02 + absf(float(id.hash() % 97)) / 97.0 * 0.14, 1.0), 0.55, 0.9) if id.begins_with(DishRules.PREFIX) else PLAIN


static func face(npc: String) -> Texture2D:
	return HomeUi.head_texture() if npc == "tiro" else QuestArt.face(npc)


## O desenho novo de um ícone pequeno do jogo (o fogão, a banca, a lagoa...), quando existe.
static func drawn(small: Texture2D) -> Texture2D:
	return QuestArt._swap(small, QuestArt._file(small))


## Tamanho que cabe em `box` sem deformar; pixel só em escala inteira.
static func fit(texture: Texture2D, box: Vector2) -> Vector2:
	if texture == null:
		return Vector2.ZERO
	var native := texture.get_size()
	var times := minf(box.x / native.x, box.y / native.y)
	return native * (maxf(1.0, floorf(times)) if UiKit.is_pixel(texture) else times)


# --- Quem pediu ----------------------------------------------------------------------------------------------

## {item: {npc, kind: "growth" | "wish" | "quest", have, need, ready, entry}} do que alguém espera receber.
static func asks() -> Dictionary:
	var result := {}
	for entry: Dictionary in QuestBoard.requests():
		if not entry.has("quest"):
			continue
		for step: Dictionary in entry.steps:
			var goal: Dictionary = step.goal
			var id := str(goal.get("key", ""))
			if str(goal.get("type", "")) != "deliver" or result.has(id) or GameState.inventory.count(id) <= 0:
				continue
			var need := int(goal.get("target", 1))
			result[id] = {"npc": str(entry.npc), "kind": "quest", "need": need, "have": mini(need, GameState.inventory.count(id)),
				"ready": bool(entry.give), "entry": entry}
	for id: String in GameState.deliverable_gifts():
		result[id] = {"npc": "tiro", "kind": "growth", "need": 1, "have": 1, "ready": true}
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) > 0 and not result.has(id) and Database.items.get(id, {}).has("feed") and GameState.wish_wants_item(id):
			result[id] = {"npc": "tiro", "kind": "wish", "need": 1, "have": 1, "ready": true}
	return result


static func who(npc: String) -> String:
	return {"tiro": "O Tiro", "lais": "A Laís", "bloblo": "A vovó", "nina": "A Nina", "guide": "O Guia", "merchant": "O Feirante",
		"artisan": "A Artesã"}.get(npc, "")


# --- O que dá para fazer -------------------------------------------------------------------------------------

## As bolinhas do balão, sempre nesta ordem (pedido do Vitor): onde consegue, vender, dar e, por último, onde se usa, uma
## bolinha por lugar (fogão, bancada, moinho...), nunca uma por receita.
## Cada uma: {node, kind, icon, face, text, btn, green, pill, run}. `run` leva ao lugar; `kind` "feed", "growth", "toy" e
## "quest" são feitos aqui mesmo pela tela.
static func acts(id: String, ask: Dictionary) -> Array[Dictionary]:
	var item: Dictionary = Database.items.get(id, {})
	var amount := GameState.inventory.count(id)
	var result: Array[Dictionary] = []
	_find(id, result)
	var price := int(item.get("sell_price", 0))
	if price > 0 and amount > 0 and GameState.ato2_done():  # sem moeda nem banca antes do capítulo 2
		var place := Database.place_with_panel("sell")
		if place[0] != "" and Places.world_error(place[0]) == "":
			var sell := _act("SellItem", "go", _icon("coin"), "Vender na banca", "Vender",
				Places.go.bind({"world": place[0], "place": "market:sell", "item": id}))
			sell["pill"] = str(price)
			result.append(sell)
	if amount > 0:
		_give(id, item, ask, result)
	_make(id, result)
	if amount > 0 and Database.fishing.get("baits", {}).has(id) and Places.world_error("farm") == "" and not GameState.fishing.rods.is_empty():
		result.append(_act("Fish", "go", _icon("pond"), "Pescar na lagoa", "Ir", Places.go.bind({"world": "farm", "place": "fishing"})))
	return result


## A bolinha que já vem escolhida: a de quem pediu (dá para entregar agora); senão a primeira.
static func start(list: Array[Dictionary], ask: Dictionary) -> int:
	if bool(ask.get("ready", false)):
		for i in list.size():
			if str(list[i].kind) in ["quest", "growth", "feed"]:
				return i
	return 0


static func _act(node: String, kind: String, icon: Texture2D, text: String, btn: String, run := Callable()) -> Dictionary:
	return {"node": node, "kind": kind, "icon": icon, "text": text, "btn": btn, "green": kind != "go", "pill": "", "face": false, "run": run}


## Dar: para quem pediu, para o Tiro crescer, para ele comer ou para o cesto de brinquedos.
static func _give(id: String, item: Dictionary, ask: Dictionary, result: Array[Dictionary]) -> void:
	var kind := str(ask.get("kind", ""))
	var before := result.size()
	if kind == "quest":
		var npc := str(ask.npc)
		var act := _act("GiveQuest_" + id, "quest", face(npc), who(npc) + " pediu", "Dar")
		act["face"] = true
		if not bool(ask.ready):
			act["text"] = "%s quer %d" % [who(npc), int(ask.need)]
			act["pill"] = "%d/%d" % [int(ask.have), int(ask.need)]
			act["kind"] = "go"
			act["green"] = false
			act["btn"] = "Ver"
			act["run"] = func() -> void:
				Events.screen_requested.emit(&"tasks")
				var tasks := (Engine.get_main_loop() as SceneTree).root.find_child("TasksScreen", true, false)
				if tasks != null:
					tasks.call("show_request", str(ask.entry.key))
		result.append(act)
	if kind == "growth":
		result.append(_act("GiveGrowth_" + id, "growth", face("tiro"), "É para o Tiro!", "Dar"))
	elif item.has("feed"):
		result.append(_act("GiveFood_" + id, "feed", face("tiro"), "O Tiro quer!" if kind == "wish" else "Dar ao Tiro", "Dar"))
	if bool(item.get("toy", false)):
		if GameState.give_toy_error(id) == "":
			result.append(_act("GiveToy_" + id, "toy", face("tiro"), "Um brinquedo para ele!", "Dar"))
		elif not GameState.house_has("toy_basket"):
			result.append(_act("ToyLater", "note", face("tiro"), "Espera o cesto de brinquedos", ""))
	if str(item.get("category", "")) == "keepsake" and result.size() == before:
		result.append(_act("KeepsakeGo", "go", face("tiro"), "Ajuda o Tiro a crescer", "Ver", GrowthUi.open))


## Onde se usa: uma bolinha por estação aberta que faz algo com ela (abre lá, já numa receita que dá para fazer) e a obra que
## está pedindo.
static func _make(id: String, result: Array[Dictionary]) -> void:
	var best := {}  # estação -> receita que ela abre
	for recipe_id: String in Database.recipes:
		var recipe: Dictionary = Database.recipes[recipe_id]
		var station := str(recipe.station)
		if not recipe.get("inputs", {}).has(id) or bool(recipe.get("hidden", false)) or not GameState.has_upgrade(Database.station_upgrade(station)) \
				or GameState.content_error("recipe", recipe_id, recipe) != "":
			continue
		if not best.has(station) or (not GameState.inventory.has_all(GameState.recipe_inputs(best[station])) \
				and GameState.inventory.has_all(GameState.recipe_inputs(recipe_id))):
			best[station] = recipe_id
	for station: String in best:
		var place := Database.place_with_panel("station:" + station)
		if place[0] == "" or Places.world_error(place[0]) != "":
			continue
		# No fogão o desenho é o prato: o fogão já é o de "Faz no fogão".
		var icon: Texture2D = _icon("plate") if station == "stove" else station_icon(station)
		result.append(_act("Use_" + station, "go", icon, str(USED_IN.get(station, "Serve em outro lugar")),
			"Cozinhar" if station in ["stove", "blender"] else "Ir",
			Places.go.bind({"world": place[0], "place": "recipe:" + str(best[station]), "spot": place[1]})))
	for upgrade_id: String in Database.progression.upgrades:
		var upgrade: Dictionary = Database.progression.upgrades[upgrade_id]
		if not upgrade.get("materials", {}).has(id) or GameState.has_upgrade(upgrade_id) or upgrade.has("kit") \
				or GameState.requirement_error(upgrade.get("requirements", {})) != "":
			continue
		var target := Places.goal_target({"type": "owned", "key": upgrade_id})
		if target.is_empty():
			continue
		var icon := _small(str(upgrade.get("icon", "")))
		for depot: String in Database.progression.storage:
			if upgrade_id in Database.progression.storage[depot].get("levels", []) or upgrade_id == str(Database.progression.storage[depot].building):
				icon = depot_icon(depot)
		result.append(_act("Use_" + upgrade_id, "go", icon, "Para %s" % _lower(str(upgrade.name)), "Ver", Places.go.bind(target)))
		break


## Onde conseguir: os primeiros lugares abertos, com o verbo de cada um ("Colhe nos canteiros").
static func _find(id: String, result: Array[Dictionary]) -> void:
	var said: Array[String] = []
	for source: Dictionary in Database.item_sources(id):
		var kind := str(source.key).get_slice(":", 0)
		var name := str(source.key).get_slice(":", 1)
		var target := Places.goal_target(source)
		if target.is_empty() or kind == "feed" or (target.has("world") and Places.world_error(str(target.world)) != ""):
			continue
		var icon: Texture2D = null
		var text := ""
		match kind:
			"harvest":
				text = "Colhe na horta"
				icon = _icon("sprout")
			"orchard":
				text = "Colhe no pomar"
				icon = picture(id)
			"shop":
				text = str(SOLD_AT.get(str(Database.progression.shop_items.get(name, {}).get("shop", "")), "Compra na banca"))
				icon = _icon("stall")
			"fish":
				text = "Pesca na lagoa"
				icon = _icon("pond")
			"activity":
				text = _site_of(id, name)
				icon = _small(str(Database.progression.activities.get(name, {}).get("icon", "")))
			"walk":
				text = "Acha passeando"
				icon = _icon("leash")
			"find":
				text = "O Tiro cava e acha"
				icon = _icon("mound")
			"produce":
				var station := _made_at(id)
				text = str(MADE_IN.get(station, ""))
				icon = station_icon(station)
		if text == "" or text in said:
			continue
		said.append(text)
		var act := _act("Source_%d" % (said.size() - 1), "go", icon, text, "Ir", Places.go.bind(target))
		act["pill"] = "+"
		result.append(act)
		if said.size() >= MAX_SOURCES:
			return
	if said.is_empty():
		for reward: Dictionary in Database.week_reward_sources(id):
			var act := _act("Source_0", "go", _icon("gift"), "Vem de prêmio", "Ver", Places.go.bind(reward.target))
			act["pill"] = "+"
			result.append(act)
			return


## Em que lugar da Natureza se busca (ou o pomar).
static func _site_of(id: String, route: String) -> String:
	if route == "orchard_harvest":
		return "Colhe no pomar"
	for site: String in Database.progression.nature_sites:
		if id in (Database.progression.nature_sites[site].resources as Array):
			return str({"trees": "Busca no Bosque", "rocks": "Busca na Caverna", "fibers": "Busca no Prado"}.get(site, "Busca na Natureza"))
	return "Busca na Natureza"


## Onde a coisa é feita (a estação da receita dela).
static func _made_at(id: String) -> String:
	for recipe_id: String in Database.recipes:
		if Database.recipe_output(Database.recipes[recipe_id]) == id:
			return str(Database.recipes[recipe_id].station)
	return ""


static func station_icon(station: String) -> Texture2D:
	return _small(str(Database.progression.upgrades.get(Database.station_upgrade(station), {}).get("icon", "station_" + station)))


static func _small(icon_name: String) -> Texture2D:
	var key := "small:" + icon_name
	if not _icons.has(key):
		_icons[key] = drawn(UiKit.ui_icon(icon_name))
	return _icons[key]


## Desenho pequeno das bolinhas. Fica guardado: ler do pacote a cada toque custava mais que montar o balão.
static func _icon(name: String) -> Texture2D:
	if not _icons.has(name):
		_icons[name] = load("res://assets/sprites/ui/missions/%s.png" % name)
	return _icons[name]


## Traz uma bolinha que ainda falta. Falso = estão todas.
static func warm() -> bool:
	for name: String in ["sprout", "coin", "plate", "stall", "pond", "leash", "mound", "gift"]:
		if not _icons.has(name):
			_icon(name)
			return true
	for station: String in USED_IN:
		if GameState.has_upgrade(Database.station_upgrade(station)):
			var before := _icons.size()
			station_icon(station)
			if _icons.size() > before:
				return true
	return false


## Só a primeira letra vira minúscula ("Papinha de abóbora" no meio da frase; nomes próprios seguem como estão).
static func _lower(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


## A frase de quem não tem nada para fazer agora: o que a coisa é.
static func note(id: String) -> String:
	var text := str(Database.items.get(id, {}).get("note", ""))
	return text.trim_suffix(".") if text != "" else ("Guardado com carinho" if GameState.inventory.count(id) > 0 else "Você ainda não tem")


## Os cuidados que a comida dá, para o pensamento do Tiro: [[ícone, "+40"]].
static func effects(id: String) -> Array[Array]:
	var result: Array[Array] = []
	var feed: Dictionary = Database.items.get(id, {}).get("feed", {})
	for need: String in feed:
		if int(feed[need]) > 0 and result.size() < 2:
			result.append([Database.need_icon(need), "+%d" % int(feed[need])])
	return result


# --- Coisas esperando lugar -----------------------------------------------------------------------------------

## Presentes e achados que ainda não entraram: {items: {id: n}, total, fits, blocked: lugar lotado ("" se tudo cabe)}.
static func waiting() -> Dictionary:
	var things := {}
	for receipt: String in GameState.economy.pending:
		var given: Dictionary = GameState.economy.pending[receipt].items
		for id: String in given:
			things[id] = int(things.get(id, 0)) + int(given[id])
	if GameState.walk_ready():
		var left: Dictionary = GameState.walk_state.baggage_left()
		for id: String in left:
			things[id] = int(things.get(id, 0)) + int(left[id])
	var total := 0
	for id: String in things:
		total += int(things[id])
	var plan := GameState.fitting_items(things)
	return {"items": things, "total": total, "fits": not (plan.moved as Dictionary).is_empty(), "blocked": str(plan.blocked)}


## Guarda tudo o que cabe (o resto continua esperando, sem perder nada). Devolve {item: quantidade} que entrou.
static func store_waiting() -> Dictionary:
	var stored := {}
	for part: Dictionary in [GameState.claim_walk_baggage() if GameState.walk_ready() else {}, GameState.claim_pending_rewards()]:
		for id: String in part:
			stored[id] = int(stored.get(id, 0)) + int(part[id])
	return stored
