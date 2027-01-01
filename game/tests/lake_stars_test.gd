extends SceneTree
## Estrelas da pesca no `GameState`: pegou, pescou bem e gigante, cantos que abrem, baú uma vez, peixe raro, saves antigos e
## chave desligada. Relógio injetado e sem SaveManager.

const LakePlay := preload("res://tests/helpers/lake_play.gd")
const MORNING := 1791979200.0

var state: Node
var rules: GDScript
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Estrelas da pesca: " + message)


func _on(value: bool) -> void:
	rules.call("data")["active"] = value


func _fresh() -> void:
	state.call("reset")
	state.get("growth").set("taste_seed", 7)
	state.call("dev_lake_ready", 2)
	state.get("inventory").call("add", "bait_worm", 200)


## Uma pescaria com fim montado: {caught, perfect, class}.
func _fish(id: String, force: Dictionary) -> Dictionary:
	for other: String in LakeFishing.catalog().fish:
		state.get("inventory").call("remove", other, state.get("inventory").call("count", other))
	return LakePlay.fish(state, {"bait": "bait_worm", "species": id, "force": force})


func _stars(id: String) -> int:
	var sum := 0
	for one: int in state.call("lake_fish_stars", id):
		sum += one
	return sum


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", MORNING)
	rules = load("res://scripts/state/lake_stars.gd")

	# 1. Dados e desafios.
	var problems: Array = root.get_node("Database").call("fishing_problems")
	check(problems.is_empty(), "1: dados " + str(problems))
	_on(false)
	for id: String in LakeFishing.catalog().fish:
		if (rules.call("goals", id) as Array).is_empty():
			continue
		check(rules.call("earned", id, {"q": 0.9, "size": 1.0}) == [true, true, true], "1: dá para acender as três em " + id)
		check(rules.call("earned", id, {"q": 0.2, "size": 0.3}) == [true, false, false], "1: pescaria simples é uma estrela em " + id)

	# 2. Desligado: anota as estrelas, sem trancar peixe nem trazer raro.
	_fresh()
	var out := _fish("fish_lambari", {"caught": true, "perfect": false, "quality": 0.3})
	check(out.error == "" and out.new_stars.has(0) and _stars("fish_lambari") == 1, "2: primeira estrela " + str(out))
	check(out.visit == "" and state.call("lake_fish_open", "fish_piau"), "2: nada trancado")

	# 3. Ligado: só a Beirinha tem peixe; estrela repetida não conta de novo; perder não apaga.
	_on(true)
	_fresh()
	var closed := ["fish_cara", "fish_mandi", "fish_piau"]
	for n in 25:
		var plan: Dictionary = state.call("start_lake_cast", "")
		for row: Dictionary in plan.fish:
			check(str(row.id) not in closed, "3: peixe trancado apareceu " + str(row.id))
		state.call("cancel_lake")
	check(state.call("open_lake_place", "juncos").is_empty() and state.call("lake_place_error", "juncos") == "Faltam 4 estrelas", "3: canto fechado")
	out = _fish("fish_lambari", {"caught": true, "perfect": true})
	check(out.new_stars.has(0) and out.new_stars.has(1), "3: pegar e pescar bem " + str(out.new_stars))
	var had := _stars("fish_lambari")
	out = _fish("fish_lambari", {"caught": true, "perfect": true})
	check(not out.new_stars.has(0) and not out.new_stars.has(1), "3: estrela não repete")
	out = _fish("fish_lambari", {"caught": false})
	check(_stars("fish_lambari") >= had and (out.new_stars as Array).is_empty(), "3: escapar não tira estrela")

	# 4. Peixe tocado no mapa vem com certeza; quatro estrelas abrem os Juncos, com o baú pago uma vez.
	for n in 10:
		var plan: Dictionary = state.call("start_lake_cast", "", "fish_tilapia")
		var near: Array = LakePlay.near(state, plan).map(func(row: Dictionary) -> String: return str(row.id))
		check("fish_tilapia" in near, "4: o peixe pedido veio")
		state.call("cancel_lake")
	_fish("fish_tilapia", {"caught": true, "perfect": true})
	_fish("fish_barrigudinho", {"caught": true, "perfect": true})
	check(int(state.call("lake_star_total")) >= 4 and state.call("lake_place_ready") == "juncos", "4: baú pronto")
	check(not state.call("lake_fish_open", "fish_cara"), "4: só abre no toque")
	var coins: int = state.get("coins")
	var gift: Dictionary = state.call("open_lake_place", "juncos")
	check(int(gift.coins) == 20 and int(state.get("coins")) == coins + 20 and gift.fish == ["fish_cara", "fish_mandi"], "4: baú " + str(gift))
	check(state.call("open_lake_place", "juncos").is_empty() and state.call("lake_fish_open", "fish_mandi"), "4: uma vez só")
	var map: Dictionary = state.call("lake_star_map")
	check(map.places.size() == 7 and int(map.need) == 8 and int(map.total) == 90 and map.places[1].open and not map.places[2].open, "4: mapa")

	# 5. O raro vem na terceira pescaria depois dos Juncos, é de um peixe conhecido e dá uma chance.
	var visit := ""
	for n in 3:
		visit = str(_fish("fish_lambari", {"caught": true, "perfect": false}).visit)
		check((visit != "") == (n == 2), "5: hora do raro %d %s" % [n, visit])
	check(int(state.call("fish_known", visit)) >= 2 and state.call("lake_visit") == visit, "5: raro conhecido")
	var plan: Dictionary = state.call("start_lake_cast", "", visit)
	var row: Dictionary = plan.fish.filter(func(one: Dictionary) -> bool: return bool(one.get("shiny", false)))[0]
	check(str(row.id) == visit, "5: o raro está na água")
	check(state.call("lake_hook", int(row.i)) == "" and state.call("lake_visit") == "", "5: fisgou, saiu do mapa")
	state.call("cancel_lake")
	check(state.call("lake_visit") == visit, "5: sair no meio não perde o raro")
	plan = state.call("start_lake_cast", "", visit)
	row = plan.fish.filter(func(one: Dictionary) -> bool: return bool(one.get("shiny", false)))[0]
	state.call("lake_hook", int(row.i))
	state.get("inventory").call("remove", visit, 99)
	coins = state.get("coins")
	var run: Object = LakeFishing.new_run(plan)
	run.settle(int(row.i), true, 0)
	out = state.call("lake_finish", run.report(), run)
	check(bool(out.shiny) and int(out.get("rare_stars", 0)) == 2, "5: pegou o raro " + str(out))
	check(int(state.call("lake_star_map").places[0].fish.map(func(f: Dictionary) -> int: return int(bool(f.rare))).max()) == 1 or visit in closed, "5: fica no mapa")

	# 6. Salvar e abrir; e um save antigo, só com recordes, já chega com as estrelas que provou.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	var total: int = state.call("lake_star_total")
	state.call("from_dict", saved)
	check(int(state.call("lake_star_total")) == total and state.call("lake_place_open", "juncos"), "6: volta igual")
	for key: String in ["stars", "places", "shiny"]:
		(saved.fishing as Dictionary).erase(key)
	saved.fishing.records = {"fish_piau": {"best_cm": LakeGrowth.giant_cm("fish_piau") + 1.0, "best_class": "large", "count": 2, "gigantes": 0, "perfects": 0, "first_at": 1.0}}
	state.call("from_dict", saved)
	check(state.call("lake_fish_stars", "fish_piau") == [1, 0, 1] and state.call("lake_fish_open", "fish_piau"), "6: save antigo")

	# 7. Coroa do Raso: 18 estrelas e os seis raros pagam uma vez.
	_fresh()
	state.get("fishing").places.assign(["juncos", "toca"])
	for id: String in ["fish_lambari", "fish_barrigudinho", "fish_tilapia", "fish_cara", "fish_mandi", "fish_piau"]:
		state.get("fishing").stars[id] = [1, 1, 1]
		state.get("fishing").shiny.get_or_add("caught", {})[id] = 1
	state.get("fishing").stars["fish_lambari"] = [0, 1, 1]
	out = _fish("fish_lambari", {"caught": true, "perfect": false, "class": "small"})
	check(str(out.get("crown", "")) == "raso" and state.get("economy").granted.has("lake_crown:raso"), "7: mestre do Raso " + str(out))
	check(state.get("progress").call("stat", "lake_stars") == 30, "7: contador das missões")

	# 8. As varas vêm das estrelas: 12 dão o molinete e as massas, uma vez; só a primeira parte do Meio abre.
	state.get("fishing").shiny["caught"] = {}
	check(state.call("lake_place_ready") == "meio" and not state.call("has_rod", "reel_rod"), "8: vara pronta")
	gift = state.call("open_lake_place", "meio")
	check(str(gift.rod) == "reel_rod" and state.call("has_rod", "reel_rod") and int(state.get("inventory").call("count", "bait_dough")) == 5, "8: molinete " + str(gift))
	check(state.call("open_lake_place", "meio").is_empty() and state.call("lake_place_error", "pedras") == "Faltam 2 estrelas", "8: próxima água")
	state.call("choose_bait", "bait_dough")
	for n in 25:
		plan = state.call("start_lake_cast", "", "fish_pacu")
		check(str(plan.rod) == "reel_rod" and plan.fish.all(func(one: Dictionary) -> bool: return str(one.id) not in ["fish_tambaqui", "fish_matrinxa", "fish_cascudo"]), "8: pedras fechadas")
		state.call("cancel_lake")
	state.call("choose_bait", "bait_worm")
	check(str(state.call("start_lake_cast", "").rod) == "bamboo_rod", "8: no Raso a vara é a de bambu")
	state.call("cancel_lake")
	# Quem fez a vara na bancada entra na água dela sem estrelas, e as partes de baixo continuam por estrelas.
	_fresh()
	state.call("give_rod", "reel_rod")
	check(state.call("lake_place_open", "meio") and not state.call("lake_place_open", "pedras") and not state.call("lake_place_open", "juncos"), "8: vara da bancada")
	plan = state.call("start_lake_cast", "")
	check(not plan.is_empty(), "8: pesca normal")
	state.call("cancel_lake")
	_on(false)

	print("LAKE STARS TEST %s (%d falhas)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)
