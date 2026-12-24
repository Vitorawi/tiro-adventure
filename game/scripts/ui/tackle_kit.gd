class_name TackleKit
extends RefCounted
## O que vai na linha (vara, isca, ajuda): nomes curtos, uma frase do que cada um faz, onde conseguir, quem pode
## aparecer e a sugestão para o peixe que a pessoa procura. Só consultas e a ida até a loja; nenhuma regra nova.

const ROD_NAME := {"bamboo_rod": "Bambu", "reel_rod": "Molinete", "angler_rod": "Pescador"}
const ROD_TEXT := {"bamboo_rod": "Vai até o Raso", "reel_rod": "Chega ao Meio", "angler_rod": "Chega ao Fundo"}
const ROD_NEEDS := {"reel_rod": "Precisa do molinete", "angler_rod": "Precisa da vara do pescador"}
const BAIT_NAME := {"bait_worm": "Minhoca", "bait_dough": "Massa", "bait_lure": "Isca artificial", "golden_worm": "Minhoca gorda"}
const BAIT_TEXT := {"bait_worm": "Peixes do Raso", "bait_dough": "Peixes do Meio", "bait_lure": "Peixes do Fundo",
		"golden_worm": "Só o peixe dourado"}
const PIECE_NAME := {"tiny_hook": "Anzol", "float": "Boinha", "sinker": "Chumbada", "swivel": "Girador",
		"steel_line": "Linha de aço", "glow": "Vaga-lume"}
const PIECE_TEXT := {"tiny_hook": "Mais tempo para tocar", "float": "A isca fica em cima", "sinker": "A isca desce rápido",
		"swivel": "A linha esquenta menos", "steel_line": "Ninguém rói a linha", "glow": "Peixes da noite a qualquer hora"}


static func name_of(kind: String, id: String) -> String:
	match kind:
		"rod":
			return str(ROD_NAME.get(id, "Vara"))
		"bait":
			return str(BAIT_NAME.get(id, "Isca"))
	return "Nenhuma" if id == "" else str(PIECE_NAME.get(id, "Ajuda"))


static func text_of(kind: String, id: String) -> String:
	match kind:
		"rod":
			return str(ROD_TEXT.get(id, ""))
		"bait":
			return str(BAIT_TEXT.get(id, ""))
	return "Sem truque a mais" if id == "" else str(PIECE_TEXT.get(id, ""))


static func icon_of(kind: String, id: String) -> Texture2D:
	match kind:
		"rod":
			return load(str(Database.fishing.rods[id].icon)) as Texture2D
		"bait":
			return LakeArt.tex(id) if LakeArt.has(id) else load(str(Database.items[id].icon)) as Texture2D
	return LakeArt.tex("piece_" + id) if id != "" and LakeArt.has("piece_" + id) else LakeArt.tex("hook")


## A vara mais simples que aceita a isca ("" = nenhuma).
static func rod_for(bait: String) -> String:
	for rod: String in Database.fishing.rods:
		if GameState.bait_allowed(rod, bait):
			return rod
	return ""


## Onde conseguir o que ainda falta: {text, open: "shop"|"recipe"|"item"|"", id}.
static func where(kind: String, id: String) -> Dictionary:
	var recipe := ""
	for recipe_id: String in Database.recipes:
		var data: Dictionary = Database.recipes[recipe_id]
		var output := str(data.get("output_rod", "")) if kind == "rod" else (str(data.get("output_piece", "")) if kind == "piece" else str(data.get("output", "")))
		if output == id:
			recipe = recipe_id
			break
	var pack := ""
	for pack_id: String in Database.progression.shop_items:
		var item: Dictionary = Database.progression.shop_items[pack_id]
		var sold: bool = item.get("items", {}).has(id) if kind == "bait" else id in item.get(kind + "s", [])
		if sold and str(item.shop) != "week_cart":
			pack = pack_id
			break
	var open_shop := pack != "" and GameState.shop_error(str(Database.progression.shop_items[pack].shop)) == "" \
			and GameState.shop_item_locked(pack) == ""
	if pack != "" and (open_shop or recipe == ""):
		var item: Dictionary = Database.progression.shop_items[pack]
		var text := str(Database.progression.shops[str(item.shop)].name)
		if kind != "bait":
			text += " · %d" % int(item.price)
		return {"text": text, "open": "shop", "id": pack}
	if recipe != "":
		return {"text": "Faça: " + str(Database.stations[str(Database.recipes[recipe].station)].name), "open": "recipe", "id": recipe}
	if kind == "rod":
		return {"text": "Presente da vovó", "open": "", "id": ""}
	if id == "golden_worm":
		return {"text": "Missão secreta", "open": "", "id": ""}
	return {"text": "Colhendo no Sítio", "open": "item", "id": id}


## "Ir": leva à loja ou abre o "Como fazer" (chamar depois de sair da lagoa).
static func go(place: Dictionary) -> void:
	match str(place.open):
		"shop":
			var shop: Dictionary = Database.shop(str(Database.progression.shop_items[place.id].shop))
			if GameState.shop_error(str(Database.progression.shop_items[place.id].shop)) == "":
				Places.run(str(shop.get("world", "farm")), "shop:" + str(place.id))
			else:
				TaskHelp.open("shop", str(place.id))
		"recipe":
			TaskHelp.open("recipe", str(place.id))
		"item":
			TaskHelp.open("item", str(place.id))


## Quem pode aparecer com essa combinação, agora.
static func who(bait: String, piece: String) -> Array[String]:
	var ids: Array[String] = []
	if bait == "golden_worm":
		ids.append("fish_golden")
		return ids
	var band := str(LakeFishing.data().bait_band.get(bait, "raso"))
	var hour := GameState.lake_hour()
	for id: String in Database.fishing.fish:
		var def: Dictionary = Database.fishing.fish[id]
		if str(def.get("zone", "")) != band or bool(def.get("secret", false)):
			continue
		var when := str(def.get("hour", "any"))
		if (when == "night" and hour != "night" and piece != "glow") or (when == "morning" and hour != "morning"):
			continue
		ids.append(id)
	return ids


## O peixe que a pessoa procura (página aberta no almanaque, depois missão) pede outra coisa? {} = nada a sugerir.
## {fish, label, rod?, bait?, piece?}: só o que ela já tem e está diferente.
static func suggestion(interest: String = "") -> Dictionary:
	var targets: Array[String] = []
	if Database.fishing.fish.has(interest):
		targets.append(interest)
	targets.append_array(GameState._lake_wants().ids)
	for id: String in targets:
		var def: Dictionary = Database.fishing.fish.get(id, {})
		if def.is_empty() or (id != interest and GameState.fish_known(id) >= 3):
			continue
		var out := {}
		var bait := str(def.bait)
		var rod := GameState.current_rod()
		if not GameState.bait_allowed(rod, bait):
			for other: String in Database.fishing.rods:
				if GameState.fishing.has_rod(other) and GameState.bait_allowed(other, bait):
					out["rod"] = other
					break
			if not out.has("rod"):
				continue
		if GameState.fishing.bait != bait and GameState.inventory.count(bait) > 0 and not GameState.bait_resting(bait):
			out["bait"] = bait
		var piece := str(def.get("piece", ""))
		if piece != "" and GameState.has_piece(piece) and GameState.fishing.piece != piece:
			out["piece"] = piece
		if not out.is_empty():
			return _named(out, id)
	# A vovó pediu um peixe grande: massa no molinete.
	if "farm_big_fish" in GameState.progress.active_steps().values() and GameState.fishing.has_rod("reel_rod") \
			and GameState.fishing.bait not in ["bait_dough", "bait_lure"]:
		var out := {"fish": "", "label": "Boa para peixe grande"}
		if not GameState.bait_allowed(GameState.current_rod(), "bait_dough"):
			out["rod"] = "reel_rod"
		if GameState.inventory.count("bait_dough") > 0:
			out["bait"] = "bait_dough"
		return out
	return {}


static func _named(out: Dictionary, id: String) -> Dictionary:
	var article := str(Database.fishing.fish[id].get("nick", "o")).get_slice(" ", 0)
	var fish_name := Database.item_name(id) if LakeGame.seen(id) else "esse peixe"
	out["fish"] = id
	out["label"] = "Boa para %s %s" % [article if article in ["o", "a"] and fish_name != "esse peixe" else "", fish_name]
	out["label"] = str(out.label).replace("  ", " ")
	return out
