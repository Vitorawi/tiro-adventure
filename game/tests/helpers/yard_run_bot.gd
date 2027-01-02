extends RefCounted
## Robô da Corrida do quintal: lê as linhas do trecho que já estão à vista, escolhe a pista e faz os gestos.
## "perfect" nunca erra (prova que todo caminho dá para passar); os outros erram a hora e às vezes não veem a linha.

const SKILLS := {
	"perfect": {"noise": 0.0, "lapse": 0.0, "greed": 1.0, "late": 0.0},
	"good": {"noise": 0.035, "lapse": 0.035, "greed": 1.0, "late": 0.03},
	"medium": {"noise": 0.06, "lapse": 0.1, "greed": 0.75, "late": 0.09},
	"careful": {"noise": 0.085, "lapse": 0.18, "greed": 0.45, "late": 0.16},
}
const AHEAD := 4


class Brain extends RefCounted:
	var run: Object
	var cfg: Dictionary
	var rng := RandomNumberGenerator.new()
	var _table: Array = []      # por linha: [{need, worth, bale, ramp} x3]
	var _row := 0               # próxima linha
	var _want := 0              # pista para a próxima linha
	var _act := ""
	var _act_at := 0.0
	var _move_at := 0.0
	var _ready := false
	var _up := false

	func _init(match_run: Object, skill: String, seed: int) -> void:
		run = match_run
		cfg = SKILLS[skill]
		rng.seed = seed * 7919 + 5
		for i in run.rows.size():
			var at: float = run.rows[i]
			var cells: Array = []
			for side in [-1, 0, 1]:
				cells.append({"need": "", "worth": 0.0, "bale": false, "ramp": false})
			_table.append(cells)
			for thing: Dictionary in run.things:
				if absf(float(thing.d) - at) < 1.0:
					var need := "stop"
					if thing.kind in ["log", "fence", "puddle", "hen"]:
						need = "jump"
					elif thing.kind in ["gate", "line", "bird"]:
						need = "duck"
					cells[int(thing.lane) + 1].need = need
			for bale: Dictionary in run.bales:
				if at >= float(bale.from) - 1.0 and at < float(bale.to) - 1.0:
					cells[int(bale.lane) + 1].bale = true
					cells[int(bale.lane) + 1].ramp = bale.ramp and absf(float(bale.from) - at) < 1.0
			for good: Dictionary in run.goods:
				if absf(float(good.d) - at) < 130.0:
					var side := clampi(roundi(float(good.x) / 105.0), -1, 1)
					var bones: bool = str(good.kind) == "bone"
					cells[side + 1].worth += {"treat": 1.0, "bone": 5.0, "letter": 5.0, "magnet": 5.0, "fly": 9.0,
							"bubble": 5.0, "double": 6.0, "spring": 9.0, "turbo": 9.0}.get(str(good.kind), 0.0)
					var want := str((run.cfg.get("goal", {}) as Dictionary).get("kind", ""))
					if bones and want == "bones" or good.kind == "letter" and want == "letters" or good.kind == "turbo" and want == "smash":
						cells[side + 1].worth += 6.0

	func _cell(row: int, side: int) -> Dictionary:
		return _table[row][side + 1] if row < _table.size() else {"need": "", "worth": 0.0, "bale": false, "ramp": false}

	## Melhor valor de estar na linha `row` pela pista `side`; -1000 = não passa.
	func _best(row: int, side: int, from: int, up: bool, depth: int) -> float:
		var cell := _cell(row, side)
		var lifted := false
		# O fardo ocupa o intervalo entre a linha anterior e esta.
		if row > 0:
			for lane in range(mini(from, side), maxi(from, side) + 1):
				if lane != from and _cell(row - 1, lane).bale and not up:
					return -1000.0
			lifted = up and bool(_cell(row - 1, side).bale)
		if cell.need == "stop":
			return -1000.0
		if cell.bale and not cell.ramp and not lifted:
			return -1000.0
		var value := float(cell.worth) * float(cfg.greed) - absf(side - from) * 0.4 - (0.6 if cell.need != "" else 0.0)
		if depth <= 1 or row + 1 >= _table.size():
			return value
		var best := -1000.0
		for next in [-1, 0, 1]:
			best = maxf(best, _best(row + 1, next, side, bool(cell.bale), depth - 1))
		return value + best * 0.9

	func acts() -> Array:
		if run.phase != "run":
			return []
		while _row < _table.size() and run.dist > float(run.rows[_row]) + 26.0:
			_up = _cell(_row, run.lane).bale and run.y > 30.0
			_row += 1
			_ready = false
		if _row >= _table.size():
			return []
		var pace: float = run.speed()
		if not _ready:
			_ready = true
			if run.turbo - 0.25 > (float(run.rows[_row]) - run.dist) / pace:      # no turbo ele mira no que dá para derrubar
				_act = ""
				_want = run.lane
				if _cell(_row, run.lane).need == "" and rng.randf() > float(cfg.lapse) * 2.0:
					for side: int in [0, -1, 1]:
						if _cell(_row, side).need != "" and absi(side - int(run.lane)) < 2:
							_want = side
							break
				_move_at = run.dist
				return []
			var best := -99999.0
			_want = run.lane
			for side in [-1, 0, 1]:
				var value := _best(_row, side, run.lane, _up, AHEAD)
				if value > best:
					best = value
					_want = side
			_act = str(_cell(_row, _want).need)
			var blind := rng.randf() < float(cfg.lapse)
			if blind:
				_act = ""
				if rng.randf() < 0.5:
					_want = run.lane
			_act_at = float(run.rows[_row]) - pace * (0.32 + rng.randfn(0.0, float(cfg.noise)))
			_move_at = run.dist + pace * rng.randf() * float(cfg.late)
		if _want != run.lane and run.dist >= _move_at and run._slide >= 0.85:
			return ["left" if _want < run.lane else "right"]
		if _act in ["jump", "duck"] and run.dist >= _act_at and _want == run.lane:
			var act := _act
			_act = ""
			return [act]
		return []


static func run_match(match_plan: Dictionary, skill: String, seed: int) -> Object:
	var run: Object = (load("res://scripts/state/yard_run.gd") as GDScript).call("new_run", match_plan)
	var brain := Brain.new(run, skill, seed)
	while not run.done:
		run.call("step", brain.acts())
		run.call("take_events")
	return run


## Uma partida inteira pelas regras do jogo: começa a fase aberta, o robô corre e o `GameState` refaz e paga.
static func play(state: Node, skill: String = "good", level: int = 0) -> Dictionary:
	var round: Dictionary = state.call("start_yard_round", "run", level)
	if round.has("error"):
		return round
	return state.call("yard_run_finish", int(round.id), run_match(round.plan, skill, 1).call("report"))
