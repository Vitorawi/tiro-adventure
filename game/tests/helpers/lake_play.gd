extends RefCounted
## Uma pescaria de verdade para testes e robôs: `start_lake_cast` → `lake_hook` → `lake_finish`.
## Sem `force`, o `LakeBot` joga a `LakeFishing.Run` pelas entradas da tela; com `force` ({caught, perfect, class})
## o fim é montado na própria `Run`, para testar as regras de entrega sem depender da sorte do robô.

const MOTOR := "res://scripts/state/lake_fishing.gd"
const BOT := "res://tests/helpers/lake_bot.gd"


## Perfil do robô pela habilidade (0..1) dos perfis do simulador.
static func profile(skill: float) -> String:
	return "good" if skill >= 0.7 else "medium"


## `opts`: bait (padrão: a escolhida, senão minhoca), species ("" = qualquer), piece, skill ("medium"/"good"),
## seed, force, chest (com `force`: o baú da linha é pego), legend (true = vai na lenda quando ela ronda). Devolve o resultado do `lake_finish` mais {error, seconds}; `error` != "" = não houve pescaria.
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
	var plan := {}
	var target := -1
	# Espécie pedida que não apareceu nesta linha: recolhe e lança de novo (não gasta isca).
	for attempt in 40:
		plan = state.start_lake_cast(piece)
		target = -1
		if bool(opts.get("legend", false)):
			for row: Dictionary in plan.get("fish", []):
				if bool(row.legend) and bool(row.ok):
					target = int(row.i)
		for row: Dictionary in plan.get("fish", []):
			if target < 0 and bool(row.ok) and bool(row.present) and not bool(row.legend) and (species == "" or str(row.id) == species):
				target = int(row.i)
				break
		if target >= 0:
			break
		state.cancel_lake()
	if target < 0:
		return {"error": "A espécie não apareceu", "seconds": 0.0}
	var run: Object = load(MOTOR).call("new_run", plan)
	var force: Dictionary = opts.get("force", {})
	if force.is_empty():
		var bot: GDScript = load(BOT)
		var brain: Object = bot.Brain.new(str(opts.get("skill", "good")), bot.SKILLS, int(opts.get("seed", int(plan.n) + 1)))
		brain.target = target
		var hooked := false
		while not run.finished() and run.time < 240.0:
			brain.think(run)
			run.step()
			run.events.clear()
			if not hooked and run.hooked >= 0:
				hooked = true
				error = state.lake_hook(run.hooked)
				if error != "":
					state.cancel_lake()
					return {"error": error, "seconds": run.time}
		if not hooked or not run.finished():
			state.cancel_lake()
			return {"error": "Nada mordeu", "seconds": run.time}
	else:
		error = state.lake_hook(target)
		if error != "":
			state.cancel_lake()
			return {"error": error, "seconds": 0.0}
		var perfect := bool(force.get("perfect", false))
		run.hooked = target
		run.perfect_hook = perfect
		run.net_first = perfect
		run.lost_knots = 0 if perfect else 1
		run.state = "caught" if bool(force.get("caught", true)) else "escaped"
		if force.has("class"):
			var classes: Array = load(MOTOR).call("catalog").classes
			for i in classes.size():
				if str(classes[i].id) == str(force["class"]):
					run.fish[target].class_index = i
					run.fish[target].size_class = str(classes[i].id)
		if bool(opts.get("chest", false)):
			for bubble: Dictionary in run.bubbles:
				if bool(bubble.chest):
					bubble.taken = true
	var out: Dictionary = state.lake_finish(run.report(), run)
	out["error"] = "" if not out.is_empty() else "A pescaria não fechou"
	out["seconds"] = maxf(float(run.time), 20.0)
	return out
