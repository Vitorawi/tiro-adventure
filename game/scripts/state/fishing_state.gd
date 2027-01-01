class_name FishingState
extends RefCounted
## Pesca persistente: varas, isca escolhida, XP, recordes por espécie e a partida em andamento.
## Só dados e consultas puras; as regras (lake_hook/lake_finish) ficam no GameState.

var rods: Array[String] = []  ## varas possuídas, em ordem de chegada
var bait: String = ""  ## última isca escolhida
var xp: int = 0
## fish_id -> {best_cm, best_class, count, gigantes, perfects, first_at}
var records: Dictionary = {}
## Briga em andamento ({} = nenhuma): seed, bait, rod, fish, i, at, state, spent, pending_result.
var cast: Dictionary = {}
var since_large: int = 0  ## capturas seguidas sem Grande+ (garantia)
var bait_casts: Dictionary = {}  ## isca -> pescas com ela (garantia da história)
var tutorial: Dictionary = {"step": 0, "done": false}
var seq: int = 0  ## contador de partidas (entra na semente)
# Lagoa viva (pesca v2): opcionais no save.
var pieces: Array[String] = []  ## ajudas que a pessoa tem
var piece: String = ""  ## ajuda em uso ("" = nenhuma)
var known: Dictionary = {}  ## fish_id -> 1 fisgou, 2 pegou, 3 pegou com três patinhas
var streak: int = 0  ## peixes seguidos sem escapar (sair da lagoa zera)
var legends: Dictionary = {}  ## legend_id -> {count, best_at, day}
var floats: Array = []  ## boias já vistas
var float_id: String = ""
var challenge: Dictionary = {}  ## {day, kind, have, done, seals, species}
var met: Dictionary = {}  ## fish_id -> {seen, tried, lost, why}: o que já se viu e tentou
var rare_wait: int = 0  ## lançamentos seguidos sem aparecer um raro (sorte que acumula)
var lessons: Dictionary = {}  ## o que a tela já ensinou (chaves da `LakeLagoon` e da `LakeFight`)

var stars: Dictionary = {}  ## fish_id -> [0|1, 0|1, 0|1]: os três desafios (`LakeStars`)
var places: Array[String] = []  ## cantos abertos com estrelas (baú já pego)
var shiny: Dictionary = {}  ## {visit: peixe raro passando agora, luck: pescarias sem raro, caught: {fish_id: vezes}}


func reset() -> void:
	rods.clear()
	bait = ""
	xp = 0
	records = {}
	cast = {}
	since_large = 0
	bait_casts = {}
	tutorial = {"step": 0, "done": false}
	seq = 0
	pieces.clear()
	piece = ""
	known = {}
	streak = 0
	legends = {}
	floats = []
	float_id = ""
	challenge = {}
	met = {}
	rare_wait = 0
	lessons = {}
	stars = {}
	places.clear()
	shiny = {}


func has_rod(id: String) -> bool:
	return id in rods


## Nível pela tabela de XP (`levels` = XP mínimo de cada nível, em ordem crescente).
func level(levels: Array) -> int:
	var result := 1
	for i in levels.size():
		if xp >= int(levels[i]):
			result = i + 1
	return result


func record(id: String) -> Dictionary:
	return records.get(id, {})


## Desloca os timestamps (ferramenta de dev "avançar tempo").
func shift_time(seconds: float) -> void:
	if not cast.is_empty():
		cast["at"] = float(cast.get("at", 0.0)) - seconds


func to_dict() -> Dictionary:
	return {
		"rods": rods.duplicate(), "bait": bait, "xp": xp,
		"records": records.duplicate(true), "cast": cast.duplicate(true),
		"since_large": since_large, "bait_casts": bait_casts.duplicate(),
		"tutorial": tutorial.duplicate(), "seq": seq,
		"pieces": pieces.duplicate(), "piece": piece, "known": known.duplicate(), "streak": streak,
		"legends": legends.duplicate(true), "floats": floats.duplicate(), "float_id": float_id, "challenge": challenge.duplicate(true),
		"met": met.duplicate(true), "rare_wait": rare_wait, "lessons": lessons.duplicate(),
		"stars": stars.duplicate(true), "places": places.duplicate(), "shiny": shiny.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	reset()
	for id: Variant in data.get("rods", []):
		if str(id) not in rods:
			rods.append(str(id))
	bait = str(data.get("bait", ""))
	xp = maxi(0, int(data.get("xp", 0)))
	var loaded: Dictionary = data.get("records", {})
	for id: String in loaded:
		var entry: Dictionary = loaded[id]
		records[id] = {
			"best_cm": float(entry.get("best_cm", 0.0)), "best_q": float(entry.get("best_q", 0.0)), "best_class": str(entry.get("best_class", "")),
			"count": maxi(0, int(entry.get("count", 0))), "gigantes": maxi(0, int(entry.get("gigantes", 0))),
			"perfects": maxi(0, int(entry.get("perfects", 0))), "first_at": float(entry.get("first_at", 0.0)),
		}
	var saved_cast: Variant = data.get("cast", {})
	if saved_cast is Dictionary:
		cast = (saved_cast as Dictionary).duplicate(true)
	since_large = maxi(0, int(data.get("since_large", 0)))
	var casts: Dictionary = data.get("bait_casts", {})
	for id: String in casts:
		bait_casts[id] = maxi(0, int(casts[id]))
	var saved_tutorial: Dictionary = data.get("tutorial", {})
	tutorial = {"step": maxi(0, int(saved_tutorial.get("step", 0))), "done": bool(saved_tutorial.get("done", false))}
	seq = maxi(0, int(data.get("seq", 0)))
	for id: Variant in data.get("pieces", []):
		if str(id) not in pieces:
			pieces.append(str(id))
	piece = str(data.get("piece", ""))
	var saved_known: Dictionary = data.get("known", {})
	for id: String in saved_known:
		known[id] = clampi(int(saved_known[id]), 0, 3)
	streak = maxi(0, int(data.get("streak", 0)))
	var saved_legends: Dictionary = data.get("legends", {})
	for id: String in saved_legends:
		var one: Dictionary = saved_legends[id]
		legends[id] = {"count": maxi(0, int(one.get("count", 0))), "best_at": float(one.get("best_at", 0.0)), "day": int(one.get("day", 0))}
	for id: Variant in data.get("floats", []):
		floats.append(str(id))
	float_id = str(data.get("float_id", ""))
	var saved_met: Dictionary = data.get("met", {})
	for id: String in saved_met:
		var seen: Dictionary = saved_met[id]
		met[id] = {"seen": bool(seen.get("seen", false)), "tried": maxi(0, int(seen.get("tried", 0))),
				"lost": maxi(0, int(seen.get("lost", 0))), "why": str(seen.get("why", ""))}
	rare_wait = maxi(0, int(data.get("rare_wait", 0)))
	lessons = (data.get("lessons", {}) as Dictionary).duplicate()
	var saved_stars: Dictionary = data.get("stars", {})
	for id: String in saved_stars:
		var row: Array = saved_stars[id]
		stars[id] = [0, 1, 2].map(func(i: int) -> int: return clampi(int(row[i]), 0, 1) if i < row.size() else 0)
	for id: Variant in data.get("places", []):
		if str(id) not in places:
			places.append(str(id))
	var saved_shiny: Dictionary = data.get("shiny", {})
	if not saved_shiny.is_empty():
		var caught := {}
		for id: String in saved_shiny.get("caught", {}):
			caught[id] = maxi(0, int(saved_shiny.caught[id]))
		shiny = {"visit": str(saved_shiny.get("visit", "")), "luck": maxi(0, int(saved_shiny.get("luck", 0))), "caught": caught}
	var saved_challenge: Dictionary = data.get("challenge", {})
	if not saved_challenge.is_empty():
		challenge = {"day": int(saved_challenge.get("day", 0)), "kind": str(saved_challenge.get("kind", "")),
				"have": maxi(0, int(saved_challenge.get("have", 0))), "done": bool(saved_challenge.get("done", false)),
				"seals": maxi(0, int(saved_challenge.get("seals", 0))), "species": (saved_challenge.get("species", []) as Array).duplicate()}
