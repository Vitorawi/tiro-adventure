class_name MapNews
extends RefCounted
## O que chama em cada lugar do mapa: o que já dá para pegar (com o desenho da coisa) e quem tem missão ou prêmio.

const MOST := 2  # desenhos de coisa pronta num aviso (um de cada tipo sempre cabe)

static var _drawings: Dictionary = {}


## {"ready": {"verb", "items": [{"kind", "art"}]}, "call": {"npc", "art", "text", "kind", "now"}}; a chave some sem nada.
static func of(world_id: String) -> Dictionary:
	var out := {}
	if Places.world_error(world_id) != "":
		return out
	var ready := _ready_items(world_id)
	if not ready.items.is_empty():
		out.ready = ready
	var call := _caller(world_id)
	if not call.is_empty():
		out.call = call
	return out


## Para onde o pedido da vez leva ("" = não é um lugar do mapa).
static func wanted_world() -> String:
	var entry := QuestBoard.current()
	if entry.is_empty():
		return ""
	var target := QuestBoard.target(entry)
	return str(target.get("world", "park" if target.has("leash") else ""))


## O primeiro outro lugar com coisa pronta: o selinho do botão.
static func elsewhere(current: String) -> Texture2D:
	for id: String in MapArt.ids():
		if id != current and Places.world_error(id) == "":
			var ready := _ready_items(id)
			if not ready.items.is_empty():
				return ready.items[0].art
	return null


static func _ready_items(world_id: String) -> Dictionary:
	var summary := Places.world_summary(world_id)
	var picked: Array[Dictionary] = []
	var plants_only := true
	if int(summary.collections) > 0:
		var ids: Array[String] = []
		if world_id == _home_of("farm"):
			for i: int in GameState.usable_plot_indices():
				if GameState.plot_status(i) == "ready":
					_once(ids, str(GameState.plots[i].get("crop", "")))
		var plants := ids.size()
		for station: String in Database.stations:
			if GameState.has_upgrade(station) and world_id == _home_of("station:" + station):
				for entry: Dictionary in GameState.station(station).queue:
					if float(entry.ready_at) <= GameState.now():
						_once(ids, Database.entry_output(entry))
		for site: String in Database.progression.get("nature_sites", {}):
			if world_id == _home_of("routes:" + str(Database.progression.nature_sites[site].groups[0])):
				for entry: Dictionary in GameState.gathering_jobs(site):
					if float(entry.ready_at) <= GameState.now():
						for item: String in entry.get("rewards", {}).get("items", {}):
							_once(ids, item)
		plants_only = ids.size() == plants and plants > 0
		for id: String in ids:
			picked.append({"kind": "collections", "art": QuestArt.item(id)})
		if picked.is_empty():
			picked.append({"kind": "collections", "art": MapArt.tex("coleira") if GameState.walk_ready() and world_id == _home_of("walks") \
					else _drawing("gift")})
			plants_only = false
	var extra: Array[Dictionary] = []
	if int(summary.finds) > 0:
		extra.append({"kind": "finds", "art": _drawing("mound")})
	if int(summary.treasure) > 0:
		extra.append({"kind": "treasure", "art": _drawing("chest")})
	picked = picked.slice(0, maxi(MOST - extra.size(), 1))
	picked.append_array(extra)
	var verb := "Pegar"
	if extra.is_empty() and plants_only:
		verb = "Colher"
	elif picked.size() == 1 and int(summary.finds) > 0:
		verb = "Cavar"
	return {"verb": verb, "items": picked}


static func _drawing(file: String) -> Texture2D:
	if not _drawings.has(file):
		_drawings[file] = load(QuestArt.DIR + "missions/%s.png" % file)
	return _drawings[file]


static func _once(ids: Array[String], id: String) -> void:
	if id != "" and not ids.has(id) and QuestArt.item(id) != null:
		ids.append(id)


static func _home_of(panel: String) -> String:
	return str(Database.place_with_panel(panel)[0])


static func _caller(world_id: String) -> Dictionary:
	var now := wanted_world() == world_id
	var active := Places.active_step_set()
	var best := ""
	for npc: String in Places.visible_npcs(world_id):
		var badge := Places.npc_badge(npc, active)
		if badge == "ready":
			return {"npc": npc, "art": QuestArt.face(npc), "text": "Prêmio", "kind": "rewards", "now": now}
		if badge != "" and best == "":
			best = npc
	if best == "" and now:
		best = str(QuestBoard.current().get("npc", ""))
	if best == "" or best == "tiro":
		return {}
	return {"npc": best, "art": QuestArt.face(best), "text": "Missão", "kind": "missions", "now": now}
