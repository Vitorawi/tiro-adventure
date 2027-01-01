class_name LakeFishing
extends RefCounted
## Pesca na lagoa viva (docs/plans/pesca_v2/10_LAGOA_VIVA_NO_JOGO.md): catálogo, plano por semente e a pescaria inteira
## (`Run`): a lagoa (`LakeCall`) e depois a briga (`LakeDuel`), em passo fixo. Sem estado global e sem tela: a tela, o robô
## e o `replay` usam a MESMA `Run`, e toda entrada é gravada no passo em que acontece.
## Catálogo em `data/fishing.json`, números em `data/lake_fishing.json`.

const STEP := 1.0 / 60.0
const CONFIG := "res://data/lake_fishing.json"
const CATALOG := "res://data/fishing.json"
const MAX_STEPS := 36000
const BANDS := ["raso", "meio", "fundo"]
const GOLDEN := "fish_golden"
const GOLDEN_BAIT := "golden_worm"

static var _data: Dictionary = {}
static var _catalog: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if parsed is Dictionary:
			_catalog = parsed
	return _catalog


static func level_cfg(level: int) -> Dictionary:
	var table: Array = data().levels
	return table[clampi(level, 1, table.size()) - 1]


static func feature(name: String, level: int) -> bool:
	return level >= int(data().features.get(name, 1))


static func class_index(f: float) -> int:
	var classes: Array = catalog().classes
	var index := 0
	for i in classes.size():
		if f >= float(classes[i].min):
			index = i
	return index


## Ficha do catálogo (peixe ou lenda) com o que o motor precisa.
static func species_def(id: String) -> Dictionary:
	var fish: Dictionary = catalog().fish
	if fish.has(id):
		return fish[id]
	var legend: Dictionary = catalog().get("legends", {}).get(id, {})
	if legend.is_empty():
		return {}
	var base: Dictionary = (fish[str(legend.species)] as Dictionary).duplicate()
	base.merge(legend, true)
	return base


static func is_legend(id: String) -> bool:
	return catalog().get("legends", {}).has(id)


## Isca que chama os peixes de um fundo.
static func bait_of(band: String) -> String:
	for id: String in data().bait_band:
		if str(data().bait_band[id]) == band and id != GOLDEN_BAIT:
			return id
	return "bait_worm"


## Ajuda (entre as `owned`, menos a que está em uso) que resolve um erro: "off", "edge", "idle", "red", "free" (briga),
## "far", "spit", "scare" (lagoa). "" = nenhuma.
static func help_for_fail(why: String, owned: Array, using: String) -> String:
	var helps: Dictionary = data().helps
	for id: String in helps:
		if id != using and id in owned and why in helps[id].fixes:
			return id
	return ""


# --- Plano ----------------------------------------------------------------------------------------

## `opts`: {level, seed, rod, bait, piece, hour ("morning"/"afternoon"/"night"), streak, wanted: [ids],
## want_large, pity, well: [ids que já podem vir gigantes], tutorial, legend ("" = nenhuma), chest_ok, help, rare_wait}. Mesma entrada = mesmo plano.
## A lagoa tem peixe nos três fundos: trocar a isca só muda quem vem para a frente. `fish` traz TODOS os peixes da
## pescaria (índices fixos); `front` = quem já está na água em cada fundo; `queue` = quem entra depois pela borda.
static func plan(opts: Dictionary) -> Dictionary:
	var cfg := data()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("lake:%d" % int(opts.get("seed", 0)))
	var level := clampi(int(opts.get("level", 1)), 1, (cfg.levels as Array).size())
	var bait := str(opts.get("bait", "bait_worm"))
	var piece := str(opts.get("piece", ""))
	var hour := str(opts.get("hour", "afternoon"))
	var streak := clampi(int(opts.get("streak", 0)), 0, int(cfg.plan.streak_max))
	var tutorial := bool(opts.get("tutorial", false))
	var legend := str(opts.get("legend", ""))
	var help: Dictionary = opts.get("help", {})  ## {id: {knots, warn}}: ajuda pela tentativa
	var golden := bait == GOLDEN_BAIT
	var target := str(cfg.bait_band.get(bait, "raso"))
	var wait := int(opts.get("rare_wait", 0))
	var bonus := float(cfg.plan.streak_size) * streak + float(level_cfg(level).size)
	var fish: Array = []
	var front := {}
	var queue := {}
	var rare := false
	for band: String in BANDS:
		var picks: Array[Dictionary] = []  ## quem é garantido vem primeiro
		var limit := int(cfg.plan.fish)
		if tutorial and band == "raso":
			picks.assign([{"id": "fish_lambari", "keep": true}, {"id": "fish_lambari", "keep": true}])
			limit = picks.size()
		elif golden and band == "raso":
			picks.append({"id": GOLDEN, "keep": true})
			limit = 1
		elif not tutorial:
			if legend != "" and str(species_def(legend).get("zone", "")) == band:
				picks.append({"id": legend, "keep": true})
			for id: String in opts.get("wanted", []):
				if str(catalog().fish.get(id, {}).get("zone", "")) == band and id != GOLDEN:
					picks.append({"id": id, "keep": true})
		var late: Array[Dictionary] = []
		while picks.size() > limit:
			late.push_front(picks.pop_back())
		var pool := _pool(band, hour, piece, opts.get("closed", []))
		var luck := wait if band == target else 0
		var taken: Array[String] = []
		for row: Dictionary in picks:
			taken.append(str(row.id))
		while picks.size() < limit:
			var force := luck >= int(cfg.rarity.limit) - 1 and picks.all(func(row: Dictionary) -> bool: return _rarity(str(row.id)) < 2)
			var id := _draw(pool, taken, rng, luck, force)
			taken.append(id)
			picks.append({"id": id, "keep": false})
		if limit == int(cfg.plan.fish):
			while late.size() < int(cfg.plan.queue):
				var id := _draw(pool, taken.slice(-3), rng, luck)
				taken.append(id)
				late.append({"id": id, "keep": false})
		# O garantido não fica sempre no mesmo lugar.
		var order := range(picks.size())
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var held: int = order[i]
			order[i] = order[j]
			order[j] = held
		var big := (bool(opts.get("want_large", false)) and band != "raso") or (band == target and (bool(opts.get("pity", false)) or bool(opts.get("want_large", false))))
		var rows: Array[int] = []
		for row: Dictionary in picks:
			rows.append(_add_fish(fish, row, band, rng, bonus, big and rows.is_empty(), tutorial, help, level))
			rare = rare or (band == target and _rarity(str(row.id)) >= 2)
		front[band] = order.map(func(i: int) -> int: return rows[i])
		var line: Array[int] = []
		for row: Dictionary in late:
			line.append(_add_fish(fish, row, band, rng, bonus, false, tutorial, help, level))
		queue[band] = line
	for row: Dictionary in fish:
		row["well"] = str(row.id) in opts.get("well", [])  # já pescou bem este: pode vir gigante
	var result := {
		"seed": int(opts.get("seed", 0)), "level": level, "rod": str(opts.get("rod", "bamboo_rod")), "bait": bait, "piece": piece,
		"hour": hour, "streak": streak, "tutorial": tutorial, "legend": legend, "diff": 0.0 if tutorial else float(level_cfg(level).diff),
		"fish": fish, "front": front, "queue": queue, "rare": rare, "bubbles": [], "chest": false,
	}
	if tutorial or golden:
		return result
	if feature("bubbles", level):
		var count := rng.randi_range(int(cfg.bubbles.count[0]), int(cfg.bubbles.count[1]))
		var right := rng.randf() < 0.5
		var deep := float(cfg.call.base.bands[target][1])
		for i in count:
			var prize := _bubble_prize(rng)
			var spot := Vector2(rng.randf_range(236.0, 312.0) if (i % 2 == 0) == right else rng.randf_range(48.0, 124.0),
					100.0 + (i + rng.randf_range(0.15, 0.85)) * (deep - 100.0) / count)
			prize.merge({"id": i, "x": snappedf(spot.x, 1.0), "y": snappedf(spot.y, 1.0), "chest": false})
			result.bubbles.append(prize)
	if bool(opts.get("chest_ok", false)) and rng.randf() < float(cfg.plan.chest_chance):
		result.chest = true
		result.bubbles.append({"id": result.bubbles.size(), "x": snappedf(rng.randf_range(90.0, 270.0), 1.0),
				"y": snappedf(float(cfg.call.base.bands[target][1]) - 26.0, 1.0), "coins": 0, "items": {}, "chest": true})
	return result


static func _add_fish(fish: Array, row: Dictionary, band: String, rng: RandomNumberGenerator, bonus: float, big: bool,
		tutorial: bool, help: Dictionary, level: int) -> int:
	var id := str(row.id)
	var def := species_def(id)
	var f := clampf(pow(rng.randf(), float(data().plan.size_curve)) + bonus, 0.0, 1.0)
	if big:
		f = maxf(f, rng.randf_range(0.72, 0.86))
	if tutorial:
		f = 0.3
	var cm := snappedf(lerpf(float(def.cm[0]), float(def.cm[1]), f), 0.5)
	if is_legend(id):
		cm = float(def.cm[1])
		f = 1.0
	var weight := float(data().plan.size_diff) * (f - 0.4) if not is_legend(id) else 0.0  # peixe grande briga mais
	fish.append({"i": fish.size(), "id": id, "legend": is_legend(id), "band": band, "size_class": str(catalog().classes[class_index(f)].id),
			"class_index": class_index(f), "f": f, "cm": cm, "rarity": _rarity(id), "keep": bool(row.keep),
			"diff": 0.0 if tutorial else clampf(float(level_cfg(level).diff) + weight, 0.0, 2.0),
			"extra_knots": int(help.get(id, {}).get("knots", 0)), "warn_scale": float(help.get(id, {}).get("warn", 1.0))})
	return fish.size() - 1


static func _bubble_prize(rng: RandomNumberGenerator) -> Dictionary:
	var table: Array = data().bubbles.prizes
	var total := 0
	for entry: Dictionary in table:
		total += int(entry.weight)
	var roll := rng.randi_range(0, total - 1)
	for entry: Dictionary in table:
		roll -= int(entry.weight)
		if roll < 0:
			if entry.has("coins"):
				return {"coins": rng.randi_range(int(entry.coins[0]), int(entry.coins[1])), "items": {}}
			var items := {}
			for id: String in entry.items:
				items[id] = int(entry.items[id])
			return {"coins": 0, "items": items}
	return {"coins": 3, "items": {}}


## Peixes de um fundo que aparecem nesta hora (o vaga-lume traz os da noite a qualquer hora).
## `closed`: peixes de um canto que as estrelas ainda não abriram.
static func _pool(band: String, hour: String, piece: String, closed: Array = []) -> Array:
	var list: Array = []
	for id: String in catalog().fish:
		var def: Dictionary = catalog().fish[id]
		if str(def.get("zone", "")) != band or bool(def.get("secret", false)) or id in closed:
			continue
		var when := str(def.get("hour", "any"))
		var fits := not ((when == "night" and hour != "night" and piece != "glow") or (when == "morning" and hour != "morning"))
		# A hora é preferência para os raros (fora dela vêm menos); os outros só na hora.
		if not fits and _rarity(id) < 2:
			continue
		var share := 1.0 if fits else float(data().rarity.off_hour)
		var helped := piece != "" and str(def.get("piece", "")) == piece
		list.append({"id": id, "rarity": _rarity(id), "weight": (2.0 if helped else 1.0) * share, "share": share})
	return list


static func _rarity(id: String) -> int:
	if catalog().get("legends", {}).has(id):
		return 3
	return int(catalog().fish.get(id, {}).get("rarity", 0))


## Pesos das quatro raridades, já com a sorte acumulada; a que não tem peixe na hora desce um degrau.
static func _tiers(pool: Array, wait: int) -> Array[float]:
	var cfg: Dictionary = data().rarity
	var weights: Array[float] = []
	for value: Variant in cfg.weights:
		weights.append(float(value))
	# Sem raro nesta hora a sorte não muda nada (senão os comuns sumiriam); nunca passa do garantido.
	var steps_up := mini(wait, int(cfg.limit) - 1) if pool.any(func(entry: Dictionary) -> bool: return int(entry.rarity) >= 2) else 0
	var rare := float(cfg.rare_step) * steps_up
	var very := float(cfg.very_step) * steps_up
	weights[2] += rare
	weights[3] += very
	weights[0] = maxf(0.0, weights[0] - rare - very)
	for tier in [2, 3]:
		var share := 0.0
		for entry: Dictionary in pool:
			if int(entry.rarity) == tier:
				share = maxf(share, float(entry.share))
		if share > 0.0 and share < 1.0:
			weights[0] += weights[tier] * (1.0 - share)
			weights[tier] *= share
	for tier in [3, 2, 1, 0]:
		if weights[tier] > 0.0 and not pool.any(func(entry: Dictionary) -> bool: return int(entry.rarity) == tier):
			weights[1 if tier == 0 else tier - 1] += weights[tier]
			weights[tier] = 0.0
	return weights


## Sorteia a raridade e depois a espécie dentro dela; `force` = sorte cheia (Raro ou melhor, se houver na hora).
static func _draw(pool: Array, taken: Array, rng: RandomNumberGenerator, wait: int = 0, force: bool = false) -> String:
	var weights := _tiers(pool, wait)
	if force and weights[2] + weights[3] > 0.0:
		weights[0] = 0.0
		weights[1] = 0.0
	var roll := rng.randf() * (weights[0] + weights[1] + weights[2] + weights[3])
	var tier := 0
	for i in 4:
		if weights[i] <= 0.0:
			continue
		tier = i
		roll -= weights[i]
		if roll <= 0.0:
			break
	var list := pool.filter(func(entry: Dictionary) -> bool: return int(entry.rarity) == tier)
	if list.is_empty():
		list = pool
	var total := 0.0
	for entry: Dictionary in list:
		total += float(entry.weight) * pow(0.3, taken.count(str(entry.id)))
	roll = rng.randf() * total
	for entry: Dictionary in list:
		roll -= float(entry.weight) * pow(0.3, taken.count(str(entry.id)))
		if roll <= 0.0:
			return str(entry.id)
	return str(list.back().id)


## "Quem pode aparecer" com esta isca, nesta hora, com esta ajuda: [{id, rarity, chance 0..1}], do comum ao raro.
static func rarity_chances(bait: String, hour: String, piece: String = "") -> Array:
	if bait == GOLDEN_BAIT:
		var golden := GOLDEN
		return [{"id": golden, "rarity": _rarity(golden), "chance": 1.0}]
	var pool := _pool(str(data().bait_band.get(bait, "raso")), hour, piece)
	var weights := _tiers(pool, 0)
	var sum := weights[0] + weights[1] + weights[2] + weights[3]
	var list: Array = []
	for tier in 4:
		var same := pool.filter(func(entry: Dictionary) -> bool: return int(entry.rarity) == tier)
		var total := 0.0
		for entry: Dictionary in same:
			total += float(entry.weight)
		for entry: Dictionary in same:
			list.append({"id": str(entry.id), "rarity": tier, "chance": weights[tier] / sum * float(entry.weight) / total})
	return list


## Plano de teste (DEV): só o peixe pedido na lagoa, dois dele, na dificuldade `diff` (0 calmo, 1 normal, 2 bravo). Mesmo
## formato de `plan`, sem bolhas nem fila.
static func trial_plan(id: String, seed_value: int, diff: float, piece := "", rod := "angler_rod") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("trial:%d" % seed_value)
	var band := str(species_def(id).zone)
	var fish: Array = []
	var front := {"raso": [], "meio": [], "fundo": []}
	for i in 1 if id == "fish_cascudo" or is_legend(id) else 2:
		front[band].append(_add_fish(fish, {"id": id, "keep": true}, band, rng, 0.0, false, false, {}, 1))
		fish[-1].diff = diff
		fish[-1]["well"] = true
	return {"seed": seed_value, "level": 1, "rod": rod, "bait": GOLDEN_BAIT if id == GOLDEN else bait_of(band), "piece": piece, "hour": "afternoon",
			"streak": 0, "tutorial": false, "legend": id if is_legend(id) else "", "diff": diff, "fish": fish, "front": front,
			"queue": {"raso": [], "meio": [], "fundo": []}, "rare": false, "bubbles": [], "chest": false}


static func new_run(p_plan: Dictionary) -> Run:
	return Run.new(p_plan)


## Refaz a pescaria pelos toques gravados. Entrada inválida é ignorada; nunca passa de `MAX_STEPS`.
static func replay(p_plan: Dictionary, report: Dictionary) -> Run:
	var run := Run.new(p_plan)
	var inputs: Array = report.get("inputs", [])
	var steps := clampi(int(report.get("steps", 0)), 0, MAX_STEPS)
	var at := 0
	while true:
		while at < inputs.size() and int(inputs[at][0]) <= run.steps:
			var entry: Array = inputs[at]
			at += 1
			match str(entry[1]):
				"p": run.press()
				"s": run.stick(float(entry[2]), float(entry[3]))
				"m": run.move(float(entry[2]), float(entry[3]))
				"r": run.release()
				"t": run.tap()
				"g": run.tap_dog()
				"k": run.poke(float(entry[2]), float(entry[3]))
				"b": run.set_bait(str(entry[2]))
				"h": run.set_help(str(entry[2]))
				"l": run.reel()
				"o": run.drop()
		if run.steps >= steps or run.finished():
			break
		run.step()
	return run


# --- A pescaria -----------------------------------------------------------------------------------------------------

## Uma pescaria: a lagoa até a mordida e a briga até o fim. A tela lê `lake` e `duel` (e os `events` de cada um).
class Run:
	extends RefCounted
	var plan: Dictionary
	var level := 1
	var state := "lake"  ## lake | fight | caught | escaped
	var piece := ""  ## ajuda da vez (dá para trocar até ele morder)
	var lake: LakeCall
	var duel: LakeDuel  ## null até fisgar
	var growth: LakeGrowth  ## o tamanho que ele vai ganhando na briga
	var steps := 0
	var inputs: Array = []
	var bubbles: Array = []  ## as do plano, com `taken`
	var hooked := -1  ## linha do plano de quem mordeu
	var perfect_hook := false
	var clean := false  ## dança limpa: a patinha do Tiro já começa pela metade

	func _init(p_plan: Dictionary) -> void:
		plan = p_plan
		level = int(plan.level)
		piece = str(plan.piece)
		for bubble: Dictionary in plan.bubbles:
			var copy := bubble.duplicate(true)
			copy["taken"] = false
			bubbles.append(copy)
		var stock := {"fish": {}, "queue": {}, "prizes": plan.bubbles}
		for band: String in LakeFishing.BANDS:
			stock.fish[band] = (plan.front[band] as Array).map(_pick)
			stock.queue[band] = (plan.queue[band] as Array).map(_pick)
		lake = LakeCall.new({"seed": int(plan.seed), "bait": str(plan.bait), "diff": float(plan.diff), "help": str(plan.piece), "stock": stock})

	func _pick(i: int) -> Dictionary:
		return {"id": str(plan.fish[i].id), "plan": i, "keep": bool(plan.fish[i].keep)}

	func finished() -> bool:
		return state == "caught" or state == "escaped"

	func seconds() -> float:
		return lake.time + (duel.time if duel != null else 0.0)

	func _note(entry: Array) -> void:
		entry.push_front(steps)
		inputs.append(entry)

	# --- Entradas (as da lagoa e as da briga) ---

	## Encostou o dedo. Verdadeiro quando foi um toque no azul (fisgou ou puxou).
	func press() -> bool:
		_note(["p"])
		if state == "lake":
			var bit := lake.press()
			if bit:
				_begin_fight()
			return bit
		return duel.press() if state == "fight" else false

	## Joystick da lagoa.
	func stick(x: float, y: float) -> void:
		if state == "lake":
			_note(["s", x, y])
			lake.stick(x, y)

	## Dedo na briga (u de argola).
	func move(dx: float, dy: float) -> bool:
		if state != "fight":
			return false
		_note(["m", dx, dy])
		return duel.move(dx, dy)

	func release() -> void:
		_note(["r"])
		if state == "lake":
			lake.release()
		elif state == "fight":
			duel.release()

	## Segundo dedo no azul.
	func tap() -> bool:
		_note(["t"])
		if state == "lake" and lake.tap():
			_begin_fight()
			return true
		return duel.tap() if state == "fight" else false

	func tap_dog() -> bool:
		_note(["g"])
		return duel.tap_dog() if state == "fight" else false

	## Tocar num peixe da lagoa: ele vira e encara.
	func poke(x: float, y: float) -> bool:
		_note(["k", x, y])
		return lake.poke(x, y) if state == "lake" else false

	func set_bait(id: String) -> void:
		if state == "lake":
			_note(["b", id])
			lake.set_bait(id)

	## Trocou a ajuda ("" = nenhuma).
	func set_help(id: String) -> void:
		if state == "lake" and id != piece:
			_note(["h", id])
			piece = id
			lake.set_help(id)

	func reel() -> void:
		if state == "lake":
			_note(["l"])
			lake.reel()

	func drop() -> void:
		if state == "lake":
			_note(["o"])
			lake.drop()

	# --- Passo ---

	func step() -> void:
		if finished():
			return
		steps += 1
		if state == "lake":
			lake.step()
			for i in bubbles.size():
				bubbles[i].taken = lake.prizes[i].got
		else:
			duel.step()
			growth.look(duel)
			if duel.finished():
				state = "caught" if duel.state == "won" else "escaped"

	func _begin_fight() -> void:
		perfect_hook = lake.perfect_hook
		clean = lake.clean
		start_fight(lake.fish[lake.hooked].plan)

	## A briga com o peixe `i` do plano (a versão de teste entra direto por aqui).
	func start_fight(i: int) -> void:
		hooked = i
		state = "fight"
		var row: Dictionary = plan.fish[i]
		duel = LakeDuel.new(str(row.id), {"seed": (int(plan.seed) + 101 * (i + 1)) & 0xFFFFFFFF, "diff": float(row.diff), "help": piece,
				"knots": int(row.extra_knots), "warn": float(row.warn_scale), "power": 0.5 if clean else 0.0, "safe": bool(plan.tutorial)})
		growth = LakeGrowth.new(duel, perfect_hook)

	## Fecha a briga na hora com o fim pedido (testes e ferramentas de teste).
	func settle(i: int, caught: bool, knots_lost: int = 0, quality: float = 0.7) -> void:
		start_fight(i)
		growth.q = quality
		duel.knots = maxi(1 if caught else 0, duel.knots_max - knots_lost)
		duel.state = "won" if caught else "lost"
		duel.reason = "" if caught else "line"
		duel.last_fail = "off"
		state = "caught" if caught else "escaped"

	# --- Resultado ---

	## Tamanho agora, de 0 a 1 (as lendas são sempre do tamanho máximo).
	func size() -> float:
		if growth == null or bool(plan.fish[hooked].legend):
			return 1.0 if hooked >= 0 else 0.0
		return LakeGrowth.size_of(growth.q, bool(plan.fish[hooked].get("well", false)))

	func report() -> Dictionary:
		return {"seed": int(plan.seed), "steps": steps, "inputs": inputs}

	## O que a pescaria deu: tamanho, quantidade, patinhas (3 = nenhum nó perdido) e bolhas.
	func result() -> Dictionary:
		var caught := state == "caught"
		var taken: Array = []
		var chest := false
		for bubble: Dictionary in bubbles:
			if bubble.taken and bubble.chest:
				chest = true
			elif bubble.taken:
				taken.append({"coins": int(bubble.coins), "items": bubble.items})
		if duel != null:
			for i in duel.prizes:  # as bolhas da briga: uma moeda cada
				taken.append({"coins": 1, "items": {}})
		var out := {"caught": caught, "done": finished(), "i": hooked, "id": "", "legend": false, "cm": 0.0, "class": "", "class_index": 0,
				"qty": 0, "perfect_hook": perfect_hook, "knots_lost": 0, "q": 0.0, "size": 0.0, "weak": "", "paws": 0, "perfect": false, "bubbles": taken, "chest": chest,
				"reason": "", "why": "", "seconds": seconds()}
		if hooked < 0:
			return out
		var row: Dictionary = plan.fish[hooked]
		var qty := 0
		var f := size()
		var index := LakeFishing.class_index(f)
		var cls: Dictionary = LakeFishing.catalog().classes[index]
		if caught and not bool(row.legend):
			qty = int(LakeFishing.species_def(str(row.id)).get("qty", cls.get("qty", 1)))
			if str(row.id) == str(LakeFishing.data().plan.school) and not bool(plan.tutorial):
				# O cardume vem atrás: fisgada no ponto e linha inteira trazem 2 ou 3.
				qty = maxi(qty, 1 + int(duel.knots >= duel.knots_max) + int(perfect_hook))
		out.merge({"id": str(row.id), "legend": bool(row.legend), "cm": float(row.cm) if bool(row.legend) else LakeGrowth.cm_of(str(row.id), f),
				"class": str(cls.id), "class_index": index, "q": growth.q, "size": f, "weak": growth.weak(), "qty": qty, "knots_lost": duel.knots_max - duel.knots, "paws": duel.stars(), "perfect": duel.stars() == 3,
				"reason": duel.reason, "why": "" if caught else duel.last_fail}, true)
		return out
