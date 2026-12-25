extends SceneTree
## O motor do jogo (`LakeCall`, `LakeDuel`) refaz, passo a passo, as partidas gravadas no laboratório da pesca
## (`tools/lab_briga/exportar.js --tracos`). Se um dos dois mudar sem o outro, aqui aparece.

const TRACES := "res://tests/data/lake_traces.json"
const CALL := "res://scripts/state/lake_call.gd"
const DUEL := "res://scripts/state/lake_duel.gd"
const BAITS := {"worm": "bait_worm", "dough": "bait_dough", "lure": "bait_lure"}
const SLACK := 0.02

var _fails := 0


func _init() -> void:
	var traces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRACES))
	for path: String in [CALL, DUEL]:
		_check((load(path) as GDScript).can_instantiate(), "não carregou " + path)
	if _fails > 0:
		quit(1)
		return
	for trace: Dictionary in traces.lake:
		_lake(trace)
	for trace: Dictionary in traces.duel:
		_duel(trace)
	print("LAKE_PORT: PASS" if _fails == 0 else "LAKE_PORT: FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
		if _fails < 30:
			print("FAIL ", text)


## Compara a foto do estado com a gravada; devolve falso no primeiro passo diferente.
func _same(name: String, step: int, mine: Array, theirs: Array) -> bool:
	for i in mine.size():
		if absf(float(mine[i]) - float(theirs[i])) > SLACK:
			_check(false, "%s: passo %d, valor %d: %s x %s" % [name, step, i, mine[i], theirs[i]])
			return false
	return true


func _lake(trace: Dictionary) -> void:
	var lake: Object = load(CALL).new({"seed": int(trace.seed), "bait": BAITS[str(trace.bait)], "diff": float(trace.diff), "help": str(trace.help), "stock": trace.stock})
	var at := 0
	var log: Array = trace.log
	var phases := {"air": 3, "water": 5, "call": 4, "bite": 4}
	var shot := func() -> Array:
		var sum := 0.0
		for one: Object in lake.fish:
			sum += one.x * 1.7 + one.y
		return [lake.bait_x, lake.bait_y, sum, lake.dance.s if lake.dance != null else -1.0, phases[lake.phase], lake.calls]
	var shots := 0
	for n in int(trace.steps):
		while at < log.size() and int(log[at][0]) == n:
			var entry: Array = log[at]
			at += 1
			match str(entry[1]):
				"press": lake.press()
				"stick": lake.stick(float(entry[2]), float(entry[3]))
				"release": lake.release()
		lake.step()
		lake.events.clear()
		if (n + 1) % 60 == 0:
			if not _same("lagoa " + str(trace.fish), n + 1, shot.call(), trace.shots[shots]):
				return
			shots += 1
	_check(lake.state == str(trace.state), "lagoa %s: terminou %s" % [trace.fish, lake.state])
	_check((lake.fish[lake.hooked].id if lake.hooked >= 0 else "") == str(trace.hooked), "lagoa %s: quem mordeu" % trace.fish)
	_check(lake.clean == bool(trace.clean), "lagoa %s: dança limpa" % trace.fish)


func _duel(trace: Dictionary) -> void:
	var duel: Object = load(DUEL).new(str(trace.fish), {"seed": int(trace.seed), "diff": float(trace.diff), "help": str(trace.help),
			"power": float(trace.power), "knots": int(trace.knots), "warn": float(trace.warn)})
	var at := 0
	var log: Array = trace.log
	var shots := 0
	for n in int(trace.steps):
		while at < log.size() and int(log[at][0]) == n:
			var entry: Array = log[at]
			at += 1
			match str(entry[1]):
				"press": duel.press()
				"move": duel.move(float(entry[2]), float(entry[3]))
				"release": duel.release()
				"tapDog": duel.tap_dog()
		duel.step()
		duel.events.clear()
		if (n + 1) % 60 == 0:
			var mine := [duel.paw_x, duel.paw_y, duel.ring_x, duel.ring_y, duel.tire, duel.heat, duel.length, duel.power, duel.stage, duel.knots]
			if not _same("briga " + str(trace.fish), n + 1, mine, trace.shots[shots]):
				return
			shots += 1
	_check(duel.state == str(trace.state) and duel.reason == str(trace.reason), "briga %s: %s %s x %s %s" % [trace.fish, duel.state, duel.reason, trace.state, trace.reason])
	_check(duel.stars() == int(trace.stars) and duel.prizes == int(trace.prizes), "briga %s: patinhas %d x %d, bolhas %d x %d" % [trace.fish, duel.stars(), int(trace.stars), duel.prizes, int(trace.prizes)])
