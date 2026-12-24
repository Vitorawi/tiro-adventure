extends RefCounted
## Robô pescador da lagoa viva: joga a `LakeFishing.Run` só pelas entradas da tela (press/drag/release/toques) e só
## sabe o que a tela mostra, com atraso de reação e erro de gente. Perfis: "holder" (atrai como o médio, mas na briga
## só segura), "medium" e "good".

const SKILLS := {
	"holder": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 9.0, "heat_go": 9.0, "net_error": 0.14, "jump_tap": 0.0},
	"medium": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 0.9, "heat_go": 0.55, "net_error": 0.12, "jump_tap": 0.3},
	"idle": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 0.9, "heat_go": 0.55, "net_error": 0.12, "jump_tap": 0.3},
	"mover": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 0.9, "heat_go": 0.55, "net_error": 0.12, "jump_tap": 0.3},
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
	var _there := false
	var _sinking := false
	var _rise_target := 0.0
	var gesture := ""  ## força o gesto de outro peixe (medida)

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
				if _bite_at >= 0.0:
					_there = false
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

	## Onde e como se mexer para agradar o peixe: cada jeito é um gesto do dedo.
	func _attract(run: Object) -> void:
		if name == "idle":
			_release(run)
			return
		if name == "mover":
			_reposition(run)
			return
		var one: Object = run.fish[maxi(0, target)]
		var likes := str(gesture if gesture != "" else one.likes)
		var depth := float(run.plan.depth)
		if str(run.plan.piece) == "float":
			depth = minf(depth, 120.0)
		var band: Dictionary = run.d.bands[one.band]
		var floor_y := minf(float(band.bottom), depth)
		var want_x: float = clampf(one.pos.x, -135.0, 160.0)
		var want_y := clampf(lerpf(one.pos.y, one.home.y, 0.7), 20.0, floor_y - 2.0)
		match likes:
			"near_top":
				want_y = 45.0
			"still_plants":
				var plant := _closest(run.plan.plants, one.home)
				want_x = plant.x
				want_y = minf(plant.y - 45.0, floor_y - 45.0)
			"still_rock":
				var rock := _closest(run.plan.rocks, one.home)
				want_x = rock.x
				want_y = floor_y - 3.0
			"still_wood":
				var woods: Array = run._woods(one.band)
				var wood := _closest(woods, one.home)
				want_x = clampf(wood.x, -135.0, 160.0)
				want_y = wood.y - 10.0
			"still_bottom", "drag_bottom":
				want_y = floor_y - 4.0
				if likes == "still_bottom":
					for spot: Array in run.plan.rocks:
						if absf(float(spot[0]) - one.home.x) < 90.0:
							want_x = clampf(float(spot[0]) + (95.0 if one.home.x >= float(spot[0]) else -95.0), -135.0, 160.0)
			"fast_side":
				want_y = minf(want_y, floor_y - 140.0)
			"still_then_pull":
				want_y = minf(want_y, floor_y - 100.0)
		# Primeiro chega até o lugar (um trecho longo é só viagem).
		if not _there:
			if absf(run.lure.x - want_x) < 30.0 and absf(run.lure.y - want_y) < 35.0:
				_there = true
				_clock = run.time
				_rise_target = run.lure.y
			else:
				_go(run, want_x, want_y)
				return
		if run.lure.distance_to(one.pos) > 130.0 and likes not in ["flee", "fast_flee", "near_top"]:
			_there = false
		match likes:
			"hops":
				# Toquinhos: sobe um pouco, solta, deixa cair, de novo.
				if run.holding and (run.lure.y < want_y - 16.0 or run.time - _clock > 0.45):
					_release(run)
				elif not run.holding and run.lure.y > want_y + 14.0:
					_clock = run.time
					_press(run)
				if run.holding:
					_steer(run, want_x)
			"slow_rise":
				# Toquinhos curtos fazem subir devagar; no alto, deixa descer um pouco e recomeça.
				if run.lure.y < want_y - 70.0 or run.lure.y < 45.0:
					_sinking = true
				elif run.lure.y > want_y + 15.0:
					_sinking = false
				if _sinking:
					_release(run)
				else:
					if run.lure_vel.y > -40.0:
						_press(run)
					else:
						_release(run)
					if run.holding and absf(want_x - run.lure_target_x) > 30.0:
						_steer(run, want_x)
			"drag_bottom", "fast_side":
				var half := 35.0 if likes == "drag_bottom" else 45.0
				if absf(run.lure.x - (want_x + half * _sweep)) < 10.0 or absf(run.lure.x) > 138.0 and signf(run.lure.x) == signf(_sweep):
					_sweep = -_sweep
				_drag_at(run, want_x + half * _sweep, want_y)
			"flee", "fast_flee":
				# Puxa a isca para longe dele, de um lado ao outro.
				if likes == "fast_flee":
					if run._leg_x * _sweep > 110.0 or run.lure.x >= 140.0 and _sweep > 0.0 or run.lure.x <= -115.0 and _sweep < 0.0:
						_sweep = -_sweep
				elif absf(run.lure.x - one.pos.x) > 140.0 or run._leg_x * _sweep > 140.0 or run.lure.x >= 145.0 or run.lure.x <= -120.0:
					_sweep = 1.0 if one.pos.x >= run.lure.x else -1.0
				if likes == "flee" and absf(run.lure.x - one.pos.x) < 8.0:
					_sweep = 1.0 if run.lure.x < 0.0 else -1.0
				_drag_at(run, run.lure.x + _sweep * (60.0 if likes == "fast_flee" else 9.0), want_y)
			"still_then_pull":
				var t := fposmod(run.time - _clock, 2.2)
				if t < 1.4:
					_hover(run, want_y)
				elif t < 1.65:
					_press(run)
				else:
					_release(run)
				if run.holding:
					_steer(run, want_x)
			_:
				_hover(run, want_y)
				if run.holding:
					_steer(run, want_x)

	func _closest(spots: Array, at: Vector2) -> Vector2:
		var best := Vector2(float(spots[0][0]), float(spots[0][1]))
		for spot: Array in spots:
			var point := Vector2(float(spot[0]), float(spot[1]))
			if point.distance_to(at) < best.distance_to(at):
				best = point
		return best

	## Leva a isca até (x, y): sobe segurando, desce soltando, anda arrastando.
	func _go(run: Object, x: float, y: float) -> void:
		if run.lure.y > y + 20.0:
			_press(run)
		elif absf(run.lure.x - x) > 12.0 and run.lure.y > y - 40.0:
			_press(run)
		else:
			_release(run)
		if run.holding:
			_steer(run, x)

	## Só reposiciona: trechos longos de um lado ao outro, subindo e descendo, sem gesto nenhum.
	func _reposition(run: Object) -> void:
		if absf(run.lure.x - 130.0 * _sweep) < 25.0:
			_sweep = -_sweep
		if fposmod(run.time, 4.2) < 3.0:
			_press(run)
			_steer(run, 130.0 * _sweep)
		else:
			_release(run)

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
