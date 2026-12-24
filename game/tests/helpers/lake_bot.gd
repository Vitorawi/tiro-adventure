extends RefCounted
## Robô pescador da lagoa viva: joga a `LakeFishing.Run` só pelas entradas da tela (press/drag/release/toques) e só
## sabe o que a tela mostra, com atraso de reação e erro de gente. A mão é de gente: treme, anda a velocidade de dedo,
## faz o gesto torto (±30% de tamanho e ritmo), às vezes solta e volta. Perfis: "beginner", "medium", "good",
## "holder" (atrai como o médio, mas na briga só segura), "idle" (não toca) e "mover" (só arrasta a isca para lá e cá).

const SKILLS := {
	"holder": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 9.0, "heat_go": 9.0, "net_error": 0.14, "jump_tap": 0.0},
	"beginner": {"react": 0.45, "jitter": 0.33, "wrong": 0.15, "heat_stop": 0.92, "heat_go": 0.6, "net_error": 0.16, "jump_tap": 0.2},
	"medium": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 0.9, "heat_go": 0.55, "net_error": 0.12, "jump_tap": 0.3},
	"idle": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 0.9, "heat_go": 0.55, "net_error": 0.12, "jump_tap": 0.3},
	"mover": {"react": 0.28, "jitter": 0.35, "wrong": 0.15, "heat_stop": 0.9, "heat_go": 0.55, "net_error": 0.12, "jump_tap": 0.3},
	"good": {"react": 0.2, "jitter": 0.2, "wrong": 0.05, "heat_stop": 0.72, "heat_go": 0.4, "net_error": 0.05, "jump_tap": 0.8},
}

## Briga nova (argola na patinha): o robô segue a patinha com atraso, tremor e velocidade de dedo de gente, e reage
## ao vermelho com o mesmo atraso. `mode`: "" joga, "hold" só segura parado, "none" nunca encosta.
const DUEL := {
	"beginner": {"delay": 0.32, "tremor": 14.0, "speed": 260.0, "mode": ""},
	"medium": {"delay": 0.22, "tremor": 9.0, "speed": 340.0, "mode": ""},
	"good": {"delay": 0.18, "tremor": 6.0, "speed": 420.0, "mode": ""},
	"holder": {"delay": 0.22, "tremor": 0.0, "speed": 0.0, "mode": "hold"},
	"idle": {"delay": 0.22, "tremor": 0.0, "speed": 0.0, "mode": "none"},
	"untouched": {"delay": 0.22, "tremor": 0.0, "speed": 0.0, "mode": "none"},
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
	var _g_time := 0.0  ## relógio do gesto
	var _g_start := -1.0  ## quando começa (depois de ler a dica)
	var _amp := 1.0
	var _tempo := 1.0
	var _pause_at := 4.0
	var _resume_at := -1.0
	var _tremor := Vector2.ZERO
	var _flee_side := 0.0
	var _swipe_left := 0
	var gesture := ""  ## força o gesto de outro peixe (medida)
	var duel_skill := ""  ## perfil na briga nova ("" = o do próprio robô)
	var _memory: Array = []  # o que a tela mostrava, passo a passo
	var _shake := Vector2.ZERO
	var _shake_goal := Vector2.ZERO
	var _shake_left := 0.0
	var _press_at := -1.0
	var _side_seen := 0.0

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
				_attract(run)  # beliscada é só aviso: continuar mexendo não espanta
			"bite":
				_bite(run)
			"fight":
				_fight(run)
			"net":
				_net(run)

	## Mordeu: depois de reagir, toca ou desliza para cima (o que der).
	func _bite(run: Object) -> void:
		if _bite_at < 0.0:
			_bite_at = run.time + _react()
			_swipe_left = 8 if rng.randf() < 0.5 else 0
		if run.time < _bite_at:
			return
		if run.holding and _swipe_left > 0:
			_swipe_left -= 1
			run.move(rng.randf_range(-0.5, 0.5), -4.0)
		else:
			_release(run)
			_press(run)

	func _aim(run: Object) -> void:
		if not run.holding:
			if run.state_time < 0.3:
				return
			run.press(0.0)
			var one: Object = run.fish[maxi(0, target)]
			run.drag((float(one.pos.x) + rng.randf_range(-20.0, 20.0) - run.aim_x) / float(run.d.control.gain))
		else:
			run.release()


	## Leva a isca na direção de `goal` na velocidade do dedo, tremendo um pouco.
	func _finger(run: Object, goal: Vector2, speed: float = 260.0) -> void:
		_press(run)
		_tremor = (_tremor * 0.9 + Vector2(rng.randfn(0.0, 0.9), rng.randfn(0.0, 0.9))).limit_length(5.0)
		var from := Vector2(run.lure_target_x, run.lure_target_y)
		var step := (goal + _tremor - from).limit_length(speed * (1.0 / 60.0))
		if step.length() >= 0.3:
			var gain := float(run.d.control.gain)
			run.move(step.x / gain, step.y / gain)

	## Ponto de partida do gesto: o lugar marcado, senão perto do peixe.
	func _base(run: Object, one: Object, likes: String) -> Vector2:
		# Gesto forçado (medida): vai para o lugar desse gesto, como faria quem leu a dica errada.
		var real: String = one.likes
		one.likes = likes
		var zone: Rect2 = run.zone_of(one)
		one.likes = real
		var span: Vector2 = run._span()
		var x := clampf(one.home.x, -115.0, 135.0)
		var y := clampf(one.home.y, span.x + 30.0, span.y - 30.0)
		if zone.has_area():
			x = clampf(x, zone.position.x + 40.0, zone.end.x - 40.0)
			y = clampf(zone.get_center().y, span.x, span.y)
			if likes == "still_bottom" or likes == "drag_bottom":
				y = span.x if zone.end.y < span.x else minf(span.y, zone.end.y) - 25.0
		elif likes == "near_top":
			y = span.x + 40.0
		elif likes == "still_bottom" or likes == "drag_bottom":
			y = span.y - 25.0
		if likes == "still_bottom":
			# "No chão" é longe de pedra, planta e tronco.
			var lure_was: Vector2 = run.lure
			for shift: float in [0.0, 20.0, -20.0, 40.0, -40.0, 60.0, -60.0, 80.0, -80.0, 100.0, -100.0, 130.0, -130.0, 160.0, -160.0, 200.0, -200.0, 250.0, -250.0]:
				var at := clampf(x + shift, -135.0, 160.0)
				run.lure = Vector2(at, y)
				var busy: bool = run._by_spot(one.band)
				run.lure = lure_was
				if not busy:
					x = at
					break
		return Vector2(x, y)

	## Cada jeito é um gesto do dedo, feito como gente faz.
	func _attract(run: Object) -> void:
		if name == "idle":
			return
		if name == "mover":
			_reposition(run)
			return
		if _g_start < 0.0 or run.state_time == 0.0:
			_g_start = run.time + rng.randf_range(0.3, 1.2)
			_g_time = 0.0
			_amp = rng.randf_range(0.7, 1.3)
			_tempo = rng.randf_range(0.7, 1.3)
			_pause_at = rng.randf_range(3.5, 7.0)
		if run.time < _g_start:
			return
		if _resume_at >= 0.0:
			if run.time < _resume_at:
				return
			_resume_at = -1.0
		var one: Object = run.fish[maxi(0, target)]
		if not one.present:
			return
		var likes := str(gesture if gesture != "" else one.likes)
		var base := _base(run, one, likes)
		if run.state == "nibble":
			base = run.lure
		# Chega perto (um dedo leva a isca devagar e sem pressa).
		if _g_time == 0.0 and likes not in ["flee", "fast_flee"] and run.lure.distance_to(base) > 26.0:
			_finger(run, base, 150.0)
			return
		_g_time += 1.0 / 60.0
		if _g_time >= _pause_at:
			_pause_at += rng.randf_range(3.5, 7.0)
			_resume_at = run.time + rng.randf_range(0.3, 0.8)
			_amp = rng.randf_range(0.7, 1.3)
			_tempo = rng.randf_range(0.7, 1.3)
			_release(run)
			return
		var t := _g_time
		match likes:
			"hops":
				_finger(run, base + Vector2(0.0, 22.0 * _amp * sin(TAU * t / (0.85 * _tempo))), 230.0)
			"slow_rise":
				var cycle := 1.9 * _tempo
				var k := fposmod(t, cycle) / cycle
				var high := 75.0 * _amp
				var y := base.y + high * 0.5 - high * k / 0.8 if k < 0.8 else base.y - high * 0.5 + high * (k - 0.8) / 0.2
				_finger(run, Vector2(base.x, y), 260.0)
			"drag_bottom":
				_finger(run, base + Vector2(42.0 * _amp * sin(TAU * t / (1.8 * _tempo)), 0.0), 200.0)
			"fast_side":
				_finger(run, base + Vector2(36.0 * _amp * sin(TAU * t / (0.9 * _tempo)), 0.0), 320.0)
			"flee", "fast_flee":
				var fast := likes == "fast_flee"
				if _flee_side == 0.0:
					_flee_side = 1.0 if run.lure.x >= one.pos.x else -1.0
				# Vira na parede ou depois de um trecho comprido.
				if run.lure.x >= 135.0 or (run._leg_x > 135.0 and _flee_side > 0.0):
					_flee_side = -1.0
				elif run.lure.x <= -110.0 or (run._leg_x < -135.0 and _flee_side < 0.0):
					_flee_side = 1.0
				var speed := (110.0 if fast else 55.0) * _tempo
				_finger(run, Vector2(run.lure.x + _flee_side * 20.0, clampf(one.pos.y, run._span().x, run._span().y)), speed)
			"still_then_pull":
				var cycle := 2.1 * _tempo
				var k := fposmod(t, cycle)
				if k < cycle - 0.5:
					_finger(run, base + Vector2(0.0, 25.0), 90.0)
				else:
					_finger(run, base + Vector2(0.0, 25.0 - 70.0 * _amp), 420.0)
			_:
				if run.lure.distance_to(base) > 14.0:
					_finger(run, base, 120.0)
				else:
					_finger(run, run.lure, 40.0)

	## Só reposiciona: arrasta a isca de um lado ao outro, sem parar e sem gesto nenhum.
	func _reposition(run: Object) -> void:
		var span: Vector2 = run._span()
		if absf(run.lure.x - 130.0 * _sweep) < 12.0:
			_sweep = -_sweep
		var y := lerpf(span.x, span.y, 0.5 + 0.12 * sin(run.time * 0.7))
		_finger(run, Vector2(130.0 * _sweep, y), 170.0)

	## Briga nova: segue o que viu há `delay` segundos.
	func _duel(run: Object) -> void:
		var duel: Object = run.duel
		var cfg_duel: Dictionary = DUEL.get(duel_skill if duel_skill != "" else name, DUEL.medium)
		if str(cfg_duel.mode) == "none":
			_release(run)
			return
		if str(cfg_duel.mode) == "hold":
			# Só segura: encosta uma vez e nunca mais mexe nem solta.
			if run.holding and not duel.holding:
				run.release()
			else:
				_press(run)
			return
		var step := 1.0 / 60.0
		_memory.append([duel.paw, str(duel.phase)])
		var late := int(round(float(cfg_duel.delay) / step))
		if _memory.size() > late + 1:
			_memory.pop_front()
		if _memory.size() <= late:
			return
		var paw: Vector2 = _memory[0][0]
		var phase := str(_memory[0][1])
		# Tremor de mão: um desvio que passeia.
		_shake_left -= step
		if _shake_left <= 0.0:
			_shake_left = rng.randf_range(0.12, 0.3)
			_shake_goal = Vector2.from_angle(rng.randf() * TAU) * rng.randf() * float(cfg_duel.tremor)
		_shake = _shake.move_toward(_shake_goal, 90.0 * step)
		if phase in ["warn", "red"]:
			_release(run)
			_press_at = -1.0
			return
		if not duel.holding:
			if run.holding:
				run.release()  # o dedo que fisgou não conta
				return
			if _press_at < 0.0:
				_press_at = run.time + rng.randf_range(0.05, 0.2)
			if run.time >= _press_at:
				run.press(0.0)
				_press_at = -1.0
			return
		var goal: Vector2 = paw
		if duel.trick == "tug" and phase != "tired":
			# Puxa o dedo para além do verde, contra o lado para onde ele leva a patinha.
			if absf(paw.x) > 14.0:
				_side_seen = signf(paw.x)
			goal = Vector2(-_side_seen * 36.0 if _side_seen != 0.0 else 0.0, 0.0)
		var move := (goal + _shake - (duel.ring as Vector2)).limit_length(float(cfg_duel.speed) * step)
		if move.length() >= 0.3:
			run.move(move.x, move.y)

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
		if run.duel != null:
			_duel(run)
			return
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
				run.drag((lean - f.lean) * float(run.d.control.lean_u))  # na briga só o lado conta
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
