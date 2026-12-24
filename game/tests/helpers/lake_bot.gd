extends RefCounted
## Robô pescador da lagoa viva: joga a `LakeFishing.Run` só pelas entradas da tela (press/drag/release/toques) e só
## sabe o que a tela mostra, com atraso de reação e erro de gente. Perfis: "holder" (atrai como o médio, mas na briga
## só segura), "medium" e "good".

const SKILLS := {
	"holder": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 9.0, "heat_go": 9.0, "net_error": 0.14, "jump_tap": 0.0},
	"medium": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 0.9, "heat_go": 0.55, "net_error": 0.12, "jump_tap": 0.3},
	"good": {"react": 0.2, "jitter": 0.2, "wrong": 0.05, "heat_stop": 0.72, "heat_go": 0.4, "net_error": 0.05, "jump_tap": 0.8},
}


class Brain extends RefCounted:
	var cfg: Dictionary
	var name := ""
	var rng := RandomNumberGenerator.new()
	var target := -1
	var _queue: Array = []  # [hora, hold (bool), lean, tipo]
	var _hold := false
	var _lean := 0.0
	var _seen := ""  # último estado observado
	var _clock := 0.0  # relógio dos toques de atração
	var _bite_at := -1.0
	var _net_at := -1.0
	var _jump_at := -1.0
	var _jump_on := -1.0
	var _critter_at := -1.0
	var _dog_at := -1.0
	var _wrong_until := -1.0
	var _resting := false
	var _lapse_until := -1.0
	var _sweep := 1.0

	func _init(skill: String, skills: Dictionary, seed: int) -> void:
		name = skill
		cfg = skills[skill]
		rng.seed = seed * 7919 + 17

	func _react() -> float:
		return float(cfg.react) * rng.randf_range(1.0 - float(cfg.jitter), 1.0 + float(cfg.jitter) * 1.6)

	func _press(run: Object) -> void:
		if not run.holding:
			run.press(0.0)

	func _release(run: Object) -> void:
		if run.holding:
			run.release()

	func _pick_target(run: Object) -> void:
		if target >= 0:
			return
		for one: Object in run.fish:
			if one.ok:
				target = one.i
				return

	## Decide as entradas deste passo.
	func think(run: Object) -> void:
		_pick_target(run)
		match str(run.state):
			"aim":
				_aim(run)
			"lure":
				_bite_at = -1.0
				_attract(run)
			"nibble":
				pass  # espera: tocar agora espanta
			"bite":
				if _bite_at < 0.0:
					_release(run)
					_bite_at = run.time + _react() + rng.randf_range(0.0, 0.08)
				elif run.time >= _bite_at:
					_press(run)
			"fight":
				_fight(run)
			"net":
				_net(run)

	func _aim(run: Object) -> void:
		if not run.holding:
			if run.state_time < 0.3:
				return
			run.press(0.0)
			var one: Object = run.fish[maxi(0, target)]
			run.drag((float(one.pos.x) + rng.randf_range(-20.0, 20.0) - run.aim_x) / float(run.d.control.gain))
		else:
			run.release()

	func _steer(run: Object, x: float) -> void:
		var move := clampf(x - run.lure_target_x, -5.0, 5.0)
		if absf(move) >= 0.5:
			run.drag(move / float(run.d.control.gain))

	## Liga e desliga o dedo num ritmo.
	func _taps(run: Object, on: float, off: float) -> void:
		var t := fposmod(run.time - _clock, on + off)
		if t < on:
			_press(run)
		else:
			_release(run)

	## Mantém a isca numa altura com toques curtos.
	func _hover(run: Object, y: float) -> void:
		if run.lure.y > y + 7.0:
			_press(run)
		elif run.lure.y < y - 3.0:
			_release(run)
		else:
			_taps(run, 0.08, 0.13)

	func _attract(run: Object) -> void:
		var one: Object = run.fish[maxi(0, target)]
		var likes := str(one.likes)
		var depth := float(run.plan.depth)
		if str(run.plan.piece) == "float":
			depth = minf(depth, 120.0)
		var want_y := clampf(lerpf(one.pos.y, one.home.y, 0.7), 20.0, depth - 2.0)
		var want_x: float = one.pos.x
		var side := 1.0 if run.lure.x >= one.pos.x else -1.0
		var close: bool = run.lure.distance_to(one.pos) < 105.0 or (one.surface and absf(run.lure.x - one.pos.x) < 100.0 and run.lure.y < 125.0)
		var band: Dictionary = run.d.bands[one.band]
		# Ferramentas de mouse: a mão (dedo) só arrasta quando está encostada.
		if not close and not (likes in ["near_top"] and run.lure.y < 90.0):
			if likes == "near_top":
				want_y = 45.0
			if run.lure.y > want_y + 10.0:
				_press(run)
			elif run.lure.y < want_y - 20.0:
				_release(run)
			else:
				_taps(run, 0.1, 0.15)
			if run.holding:
				_steer(run, want_x)
			return
		match likes:
			"hops":
				if run.lure.y > want_y + 25.0:
					_press(run)
				else:
					_taps(run, 0.2, 0.38)
			"near_top":
				_hover(run, 40.0)
			"still_plants":
				var best: Array = run.plan.plants[0]
				for plant: Array in run.plan.plants:
					if absf(float(plant[0]) - one.pos.x) < absf(float(best[0]) - one.pos.x):
						best = plant
				want_x = float(best[0])
				_hover(run, clampf(float(best[1]) - 45.0, 20.0, depth - 2.0))
			"still_rock":
				var rock: Array = run.plan.rocks[0]
				for item: Array in run.plan.rocks:
					if absf(float(item[0]) - one.pos.x) < absf(float(rock[0]) - one.pos.x):
						rock = item
				want_x = float(rock[0])
				_hover(run, minf(float(rock[1]) - 15.0, depth - 2.0))
			"slow_rise":
				if run.time - _clock > 3.2:
					_clock = run.time
				# Desce um pouco e sobe de toquinho.
				if run.time - _clock < 0.8 and run.lure.y < want_y + 40.0:
					_release(run)
				else:
					_taps(run, 0.22, 0.2)
			"still_bottom":
				_hover(run, minf(float(band.bottom) - 60.0, depth))
			"drag_bottom":
				if absf(run.lure_target_x - (one.pos.x + 45.0 * _sweep)) < 8.0:
					_sweep = -_sweep
				_drag_at(run, one.pos.x + 45.0 * _sweep, minf(float(band.bottom) - 50.0, depth))
				return
			"fast_side":
				if absf(run.lure.x - (one.pos.x + 55.0 * _sweep)) < 14.0:
					_sweep = -_sweep
				_drag_at(run, one.pos.x + 55.0 * _sweep, want_y)
				return
			"flee", "fast_flee":
				if absf(run.lure.x - one.pos.x) < 30.0:
					_sweep = 1.0 if run.lure.x >= one.pos.x else -1.0
				want_x = one.pos.x + 105.0 * _sweep
				if absf(run.lure.x - want_x) < 12.0 or absf(run.lure.x) > 135.0:
					_sweep = -_sweep
				if absf(run.lure.x - one.pos.x) < 45.0 and signf(want_x - run.lure.x) != signf(run.lure.x - one.pos.x):
					want_x = one.pos.x + 105.0 * side
				_drag_at(run, want_x, want_y)
				return
			"still_then_pull":
				var t := fposmod(run.time - _clock, 2.2)
				if t < 1.4:
					_hover(run, want_y)
				elif t < 1.65:
					_press(run)
				else:
					_release(run)
			_:
				_hover(run, want_y)
		if run.holding:
			_steer(run, want_x)

	## Leva a isca de lado na altura `y`: sobe segurando parado, desce soltando, anda arrastando.
	func _drag_at(run: Object, x: float, y: float) -> void:
		if run.lure.y < y - 30.0:
			_release(run)
			return
		_press(run)
		if run.lure.y <= y + 30.0:
			_steer(run, x)

	## O que a tela mostra agora -> o que fazer (entra em vigor depois do tempo de reação).
	func _plan_fight(run: Object) -> void:
		var f: Object = run.fight
		var mood := str(f.mood)
		var key := "%s:%d:%s:%d:%d" % [mood, f.run_dir, str(f.warn_left > 0.0), f.warn_dir, int(f.snagged)]
		if key == _seen:
			return
		_seen = key
		var hold := true
		var lean := 0.0
		var dir := 0
		var kind := mood
		if f.warn_left > 0.0:
			kind = str(f.warn_kind)
			dir = f.warn_dir
		elif mood in ["run", "jerk", "wrap"]:
			dir = f.run_dir
		match kind:
			"run", "jerk", "wrap", "feint":
				lean = -float(dir)
			"dive", "jump", "shock", "sleep":
				hold = false
		if f.snagged:
			lean = -float(f.snag_side)
			hold = true
		var at: float = run.time + _react()
		if f.warn_left > 0.0 and rng.randf() < float(cfg.wrong):
			# Erro de gente: vai para o lado errado (ou não solta) e corrige quando a linha muda de cor.
			var fix := at + rng.randf_range(0.6, 1.3)
			_queue.append([at, true, -lean if lean != 0.0 else 0.0])
			_queue.append([fix, hold, lean])
		else:
			_queue.append([at, hold, lean])

	func _fight(run: Object) -> void:
		var f: Object = run.fight
		if name == "holder":
			_press(run)
			return
		_plan_fight(run)
		while not _queue.is_empty() and run.time >= float(_queue[0][0]):
			var order: Array = _queue.pop_front()
			_hold = bool(order[1])
			_lean = float(order[2])
		# Linha quente: alivia.
		if run.line.heat >= float(cfg.heat_stop) and not _resting and _lapse_until < 0.0:
			_resting = true
			_lapse_until = run.time + _react()
		if _resting and run.line.heat <= float(cfg.heat_go):
			_resting = false
			_lapse_until = -1.0
		var hold := _hold
		if _resting and run.time >= _lapse_until:
			hold = false
		if f.mood == "tired" and f.warn_left <= 0.0 and run.line.heat < 0.95:
			hold = true
		var lean := _lean
		if f.mood == "stuck" and f.warn_left <= 0.0:
			hold = run.line.heat < float(cfg.heat_stop)
			lean = 1.0 if fposmod(run.time, 0.6) < 0.3 else -1.0
		if f.mood == "jump" and f.warn_left <= 0.0:
			if _jump_on < 0.0:
				_jump_on = run.time
				_jump_at = run.time + f.mood_dur * 0.5 + rng.randfn(0.0, 0.08) if rng.randf() < float(cfg.jump_tap) else 1.0e9
			if run.time >= _jump_at:
				_release(run)
				_press(run)
				_release(run)
				_jump_at = 1.0e9
				return
		else:
			_jump_on = -1.0
		if hold:
			_press(run)
			if absf(lean - f.lean) > 0.05:
				run.drag((lean - f.lean) * float(run.d.control.lean_u))
		else:
			_release(run)
		if f.power >= 1.0:
			if _dog_at < 0.0:
				_dog_at = run.time + _react()
			elif run.time >= _dog_at and f.mood in ["run", "calm"]:
				run.tap_dog()
				_dog_at = -1.0
		for critter: Object in run.critters:
			if critter.active and not critter.leaving:
				if _critter_at < 0.0:
					_critter_at = run.time + _react() + 0.3
				elif run.time >= _critter_at:
					run.tap_at(critter.pos)
					_critter_at = -1.0

	func _net(run: Object) -> void:
		var one: Object = run.fish[run.hooked]
		if run.holding:
			run.release()
			return
		if run.state_time < 0.5:
			return
		# Mira o toque: prevê onde o peixe estará, com erro de tempo.
		if _net_at < 0.0:
			var x: float = one.pos.x - run.net.center
			var soon: float = x + one.vel.x * 0.12
			if absf(soon) < 14.0 and absf(soon) < absf(x) + 0.1:
				_net_at = run.time + absf(rng.randfn(0.12, float(cfg.net_error)))
		elif run.time >= _net_at:
			run.press(0.0)
			_net_at = -1.0


## Joga uma linha inteira até pegar, escapar ou passar do tempo. Devolve {run, bite_at (s até a mordida; -1 = nunca)}.
static func play(plan: Dictionary, skill: String, seed: int, target: int = -1, max_seconds: float = 240.0) -> Dictionary:
	var motor: GDScript = load("res://scripts/state/lake_fishing.gd")
	var run: Object = motor.call("new_run", plan)
	var brain := Brain.new(skill, SKILLS, seed)
	brain.target = target
	var bite_at := -1.0
	var fight_from := -1.0
	while not run.finished() and run.time < max_seconds:
		brain.think(run)
		run.step()
		if bite_at < 0.0 and run.state == "bite":
			bite_at = run.time
		if fight_from < 0.0 and run.state == "fight":
			fight_from = run.time
		run.events.clear()
	return {"run": run, "bite_at": bite_at, "fight": run.fight.time if fight_from >= 0.0 else -1.0}
