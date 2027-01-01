extends SceneTree
## O peixe cresce na briga (docs/plans/pesca_estrelas): demorar não paga, pescar bem dá a 2ª estrela e só ela traz o
## gigante; missões da lagoa e troca de estrelas por patinha.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Peixe que cresce: " + message)


## Ficar segurando sem avançar não paga: passada a paciência o peixe encolhe até zerar.
func _stall() -> void:
	var duel := LakeDuel.new("fish_lambari")
	duel.phase = "play"
	duel.holding = true
	duel.good = true
	var growth := LakeGrowth.new(duel, true)
	growth.q = 0.9
	for i in 180:
		growth.look(duel)
	check(growth.q == 0.9 and not growth.late, "três segundos não tiram nada")
	for i in 60 * 40:
		growth.look(duel)
	check(growth.late and growth.q < 0.05, "parado por muito tempo ele encolhe: %.2f" % growth.q)


func _run() -> void:
	var giant := float(LakeGrowth.cfg().giant)
	check(LakeGrowth.size_of(1.0, false) < giant, "sem pescar bem antes, nunca vem o gigante")
	check(LakeGrowth.size_of(1.0, true) >= giant, "pescando bem, o gigante vem")
	check(LakeGrowth.size_of(0.1, true) < giant, "pescando mal, não")
	_stall()
	_stars()
	_trade()
	print("LAKE_GROWTH " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


func _stars() -> void:
	var state: Node = root.get_node("GameState")
	state.call("reset")
	state.call("_dev_lake", "lake_well", 1)
	state.call("_sync_path_stats")
	check(int(state.progress.stat("lake_well")) == 1 and int(state.progress.stat("lake_stars")) == 2, "pescou bem = 2 estrelas")
	state.call("_dev_lake", "lake_rare", 1)
	state.call("_sync_path_stats")
	check(int(state.progress.stat("lake_rare")) == 1 and int(state.progress.stat("lake_stars")) == 4, "o raro vale mais 2")
	state.call("_dev_lake", "lake_place:toca", 1)
	check(state.call("lake_place_open", "toca") and int(state.progress.stat("lake_stars")) >= 8, "8 estrelas abrem a Toca")


## Trocar estrelas por patinha: pode mais de uma no mesmo dia, só se falta, e o total das estrelas não desce.
func _trade() -> void:
	var state: Node = root.get_node("GameState")
	state.call("reset")
	state.call("dev_set_phase", "puppy")
	state.call("finish_food_lesson")
	check(str(state.call("star_paw_error")).begins_with("Faltam"), "sem estrelas não troca: " + str(state.call("star_paw_error")))
	state.call("_dev_path", "path_stars", 32)
	state.call("_sync_path_stats")
	var total := int(state.progress.stat("play_stars"))
	var paws := int(state.progress.stat("well_fed_day"))
	check(str(state.call("buy_star_paw")) == "", "troca")
	state.call("_sync_path_stats")
	check(int(state.progress.stat("well_fed_day")) == paws + 1 and int(state.progress.stat("play_stars")) == total, "ganha a patinha e o total fica")
	check(int(state.call("stars_to_trade")) == total - 15, "gastou 15")
	check(str(state.call("buy_star_paw")) == "" and int(state.call("stars_to_trade")) == total - 30, "pula outro dia no mesmo dia: " + str(state.call("star_paw_error")))
	check(int(state.progress.stat("well_fed_day")) == paws + 2, "duas patinhas")
	check((state.call("paw_stamps") as Array).filter(func(one: Dictionary) -> bool: return one.kind == "star").size() == 2, "dois carimbos de estrela")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	check(int(state.call("stars_to_trade")) == total - 30, "o gasto fica no save")
