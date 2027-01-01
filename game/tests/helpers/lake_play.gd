extends RefCounted
## Uma pescaria de verdade para testes e robôs: `start_lake_cast` → `lake_hook` → `lake_finish`.
## Sem `force`, o `LakeBot` joga a `LakeFishing.Run` pelas entradas da tela; com `force` ({caught, perfect, class, quality}) o fim é
## montado na própria `Run` (`settle`), para testar as regras de entrega sem depender da sorte do robô.

const MOTOR := "res://scripts/state/lake_fishing.gd"
const BOT := "res://tests/helpers/lake_bot.gd"
const SKILLS := {"beginner": "iniciante", "medium": "medio", "good": "bom", "holder": "medio"}


## Perfil do robô pela habilidade (0..1) dos perfis do simulador.
static func profile(skill: float) -> String:
	return "good" if skill >= 0.7 else "medium"


## Robô de um perfil; "holder" chama como o médio e na briga só segura (perde quase sempre).
static func bot(skill: String) -> Object:
	var one: Object = (load(BOT) as GDScript).new(str(SKILLS.get(skill, "bom")))
	if skill == "holder":
		one.fight = "so_segura"
	return one


## As fichas de quem já está na água no fundo da isca escolhida.
static func near(state: Node, plan: Dictionary) -> Array:
	if plan.is_empty():
		return []
	var band := str((load(MOTOR) as GDScript).call("data").bait_band[str(state.fishing.bait)])
	return (plan.front[band] as Array).map(func(i: int) -> Dictionary: return plan.fish[i])


## `opts`: bait (padrão: a escolhida, senão minhoca), species ("" = qualquer), piece, skill ("beginner"/"medium"/"good"/"holder"), force,
## chest (com `force`: o baú da pescaria é pego), legend (true = a lenda, quando ela ronda). Devolve o resultado do `lake_finish`
## mais {error, seconds}; `error` != "" = não houve pescaria. Com o robô, a espécie pedida é só uma preferência: outro peixe
## pode chegar antes.
static func fish(state: Node, opts: Dictionary = {}) -> Dictionary:
	var bait := str(opts.get("bait", ""))
	if bait == "":
		bait = str(state.fishing.bait)
		if bait == "" or bool(state.bait_resting(bait)):
			bait = "bait_worm"
	var piece := str(opts.get("piece", ""))
	var species := str(opts.get("species", ""))
	if str(state.fishing.bait) != bait:
		var chosen: String = state.choose_bait(bait)
		if chosen != "":
			return {"error": chosen, "seconds": 0.0}
	var error: String = state.lake_cast_error(piece)
	if error != "":
		return {"error": error, "seconds": 0.0}
	var motor: GDScript = load(MOTOR)
	var band := str(motor.call("data").bait_band[bait])
	var plan := {}
	var target := -1
	# Espécie pedida que não apareceu nesta pescaria: recolhe e começa outra (não gasta isca).
	for attempt in 40:
		plan = state.start_lake_cast(piece)
		target = -1
		for i: int in plan.get("front", {}).get(band, []):
			var row: Dictionary = plan.fish[i]
			if bool(row.legend) == bool(opts.get("legend", false)) and (species == "" or str(row.id) == species):
				target = i
				break
		if target >= 0:
			break
		state.cancel_lake()
	if target < 0:
		return {"error": "A espécie não apareceu", "seconds": 0.0}
	var force: Dictionary = opts.get("force", {})
	if force.has("class"):
		var classes: Array = motor.call("catalog").classes
		for i in classes.size():
			if str(classes[i].id) == str(force["class"]):
				plan.fish[target].class_index = i
				plan.fish[target].size_class = str(classes[i].id)
	var run: Object = motor.call("new_run", plan)
	if force.is_empty():
		var player := bot(str(opts.get("skill", "good")))
		while run.state == "lake" and run.seconds() < 90.0:
			player.think(run)
			run.step()
			run.lake.events.clear()
		if run.state == "lake":
			state.cancel_lake()
			return {"error": "Nada mordeu", "seconds": run.seconds()}
		error = state.lake_hook(run.hooked)
		if error != "":
			state.cancel_lake()
			return {"error": error, "seconds": run.seconds()}
		while not run.finished():
			player.think(run)
			run.step()
			run.duel.events.clear()
	else:
		error = state.lake_hook(target)
		if error != "":
			state.cancel_lake()
			return {"error": error, "seconds": 0.0}
		var perfect := bool(force.get("perfect", false))
		run.perfect_hook = perfect
		if bool(opts.get("chest", false)):
			for bubble: Dictionary in run.bubbles:
				if bool(bubble.chest):
					bubble.taken = true
		run.settle(target, bool(force.get("caught", true)), 0 if perfect else 1, float(force.get("quality", 0.7)))
	var out: Dictionary = state.lake_finish(run.report(), run)
	out["error"] = "" if not out.is_empty() else "A pescaria não fechou"
	out["seconds"] = maxf(float(run.seconds()), 20.0)
	return out
