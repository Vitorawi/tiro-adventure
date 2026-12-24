extends RefCounted
## Robô do Cozinhar junto (porte do BOT/botTick da prévia): só usa o que a tela mostra (`CookPlay.Run`).
## 0 = lento, 1 = médio, 2 = perfeito. Cada passo decide o que o dedo faz e chama `press/move/release`.

const SKILLS := [
	{"ring": [1.5, 0.3], "x_err": 17.0, "speed": [0.85, 0.5], "pour": 0.10, "drop": 25.0, "stroke": 0.16, "rest": 0.5, "pipe": 100.0, "wob": [7.0, 24.0]},
	{"ring": [0.80, 0.15], "x_err": 10.0, "speed": [1.0, 0.33], "pour": 0.055, "drop": 13.0, "stroke": 0.10, "rest": 0.22, "pipe": 140.0, "wob": [4.0, 16.0]},
	{"ring": [0.84, 0.0], "x_err": 0.0, "speed": [1.0, 0.0], "pour": 0.0, "drop": 0.0, "stroke": 0.07, "rest": 0.06, "pipe": 170.0, "wob": [0.0, 0.0]},
]


class Brain extends RefCounted:
	var q := 2
	var p: Dictionary
	var rng := RandomNumberGenerator.new()
	var key := ""
	var plan: Dictionary = {}
	var act: Dictionary = {}
	var cool := 0.0
	var ang := 0.0
	var speed := 6.0
	var speed_t := 0.0
	var way := 0
	var late := 0.0
	var pipe: Dictionary = {}

	func _init(quality: int, seed_value: int) -> void:
		q = quality
		p = SKILLS[quality]
		rng.seed = seed_value

	func _gauss() -> float:
		return (rng.randf() + rng.randf() + rng.randf() - 1.5) * 1.15

	func _gesture(run: CookPlay.Run, points: Array, seconds: float) -> void:
		act = {"pts": points, "dur": seconds, "t": 0.0}
		run.press(points[0])

	## Quem recebe `press/move/release`: a própria partida, ou a "mão" do teste que empurra toques reais na tela.
	var hand: Object

	func tick(run: CookPlay.Run, dt: float) -> void:
		if hand == null:
			hand = run
		if run.done:
			return
		if run.trans > 0.0:
			act = {}
			return
		if not act.is_empty():
			act.t = float(act.t) + dt
			var pts: Array = act.pts
			var k := clampf(float(act.t) / float(act.dur), 0.0, 1.0)
			var n := pts.size() - 1
			var i := mini(n - 1, floori(k * n))
			var f := k * n - i
			if n > 0:
				hand.move((pts[i] as Vector2).lerp(pts[i + 1], f))
			if k >= 1.0:
				hand.release()
				act = {}
				cool = float(p.rest) * rng.randf_range(0.6, 1.4)
			return
		cool -= dt
		match run.stage:
			0: _chop(run)
			1: _stir(run, dt)
			2: _plate(run, dt)

	func _chop(run: CookPlay.Run) -> void:
		if run.inn > 0.0 or run.out > 0.0 or cool > 0.0:
			return
		var ing := run.ing()
		var g := str(ing.gesture)
		var cy := run.chop_y()
		var now := "%d:%d:%s" % [run.at, run.hit, ing.item]
		if now != key:
			key = now
			var total := CookPlay.by_level(run.d.chop.ring, run.level)
			plan = {"at": maxf(0.05, float(p.ring[0]) * total + _gauss() * float(p.ring[1])), "x": _gauss() * float(p.x_err),
				"pour": float(run.d.hold.target) + _gauss() * float(p.pour)}
		if g == "hold":
			if not run.down:
				hand.press(Vector2(300, cy + 100))
			elif run.fill >= float(plan.pour):
				hand.release()
				cool = 0.4
				plan.pour = float(run.d.hold.target)
			return
		var lead := 0.0 if g == "corn" else float(p.stroke) * 0.5
		if not run.frozen() and run.ring_t < float(plan.at) - lead:
			return
		var x := float(plan.x)
		var stroke := float(p.stroke)
		match g:
			"slice":
				var lx := run.line_x(run.hit) + x
				_gesture(run, [Vector2(lx, cy - 58), Vector2(lx, cy + 58)], stroke)
			"egg":
				if run.hit < 2:
					_gesture(run, [Vector2(180, cy), Vector2(181, cy)], 0.05)
				else:
					_gesture(run, [Vector2(180, cy), Vector2(262, cy)], stroke * 1.5)
			"pumpkin":
				if run.hit == 0:
					_gesture(run, [Vector2(180 + x, cy - 75), Vector2(180 + x, cy + 75)], stroke * 1.4)
				else:
					var sx := 259.0 if run.cleared[0] else 100.0
					_gesture(run, [Vector2(sx, cy + 8), Vector2(sx + 2, cy + 8)], 0.05)
			_:
				_gesture(run, [Vector2(90, cy), Vector2(270, cy)], stroke * 1.8 + float(p.rest) * 0.4)

	func _stir(run: CookPlay.Run, dt: float) -> void:
		if run.stir_ended or run.end_t < 0.0:
			return
		var pot := run.pot()
		var g := run.green()
		speed_t -= dt
		if speed_t <= 0.0:
			speed_t = rng.randf_range(0.5, 1.2)
			speed = maxf(0.5, (g.x + g.y) * 0.5 * (float(p.speed[0]) + _gauss() * float(p.speed[1])))
		var want := run.dir if run.dir != 0 else 1
		if way != want:
			late += dt
			if way == 0 or late > 0.2 + float(p.rest) * 1.8:
				way = want
				late = 0.0
		ang += way * speed * dt
		var at := Vector2(float(pot.cx) + cos(ang) * float(pot.rx), float(pot.cy) + sin(ang) * float(pot.ry))
		if not run.down:
			hand.press(at)
		else:
			hand.move(at)

	func _plate(run: CookPlay.Run, dt: float) -> void:
		var cfg: Dictionary = run.d.plate
		if run.pstep == "pour":
			if key != "pour":
				key = "pour"
				plan = {"pour": float(cfg.pour_target) + _gauss() * float(p.pour)}
			if not run.down:
				hand.press(Vector2(300, float(run.bowl().y) + 100))
			elif run.level_fill >= float(plan.pour):
				hand.release()
				plan.pour = float(cfg.pour_target)
			return
		if run.pstep == "cream":
			_cream(run, dt)
			return
		if run.down:
			hand.release()
			return
		if not run.ready_to_drop():
			return
		var now := "d%d" % run.piece
		var k := float(run.bowl().k)
		if now != key:
			key = now
			plan = {"err": _gauss() * float(p.drop) * k, "wait": 0.12 + (2 - q) * 0.14}
		plan.wait = float(plan.wait) - dt
		if float(plan.wait) > 0.0:
			return
		var amp := float(cfg.swing_amp)
		var aim := clampf(run.target().x + float(plan.err), 180.0 - amp + 2.0, 180.0 + amp - 2.0)
		var diff := run.pinch_x() - aim
		var crossed: bool = plan.has("prev") and signf(diff) != signf(float(plan.prev))
		# Primeira vez a pinça espera: toca direto.
		if absf(diff) < 0.8 or crossed or not run.seen.has("drop"):
			hand.press(Vector2(280, run.h - 40))
			hand.release()
		else:
			plan["prev"] = diff

	func _cream(run: CookPlay.Run, dt: float) -> void:
		var cfg: Dictionary = run.d.plate.cream
		var bowl := run.bowl()
		var path := run.path
		var n := path.size()
		var home := Vector2(180.0, minf(run.h - 34.0, float(bowl.tray_bottom) + 24.0))
		if pipe.is_empty():
			pipe = {"s": float(run.path_at), "ph": rng.randf_range(0.0, TAU),
				"amp": [rng.randf_range(float(p.wob[0]), float(p.wob[1])), rng.randf_range(float(p.wob[0]), float(p.wob[1]))]}
		var f := run.finger
		if run.down and (f.x < 12.0 or f.x > 348.0 or f.y < run.counter() + 10.0 or f.y > run.h - 6.0):
			hand.release()
			cool = 0.15
			return
		if not run.down:
			if cool > 0.0:
				return
			hand.press(home)
			return
		pipe.s = minf(minf(float(n - 1), float(pipe.s) + float(p.pipe) * dt / 2.0), float(run.path_at + 7))
		var i := floori(float(pipe.s))
		var a := path[maxi(0, i - 1)]
		var b := path[mini(n - 1, i + 1)]
		var tangent := (b - a).normalized() if a != b else Vector2.RIGHT
		var off: float = float(pipe.amp[0 if i < n / 2 else 1]) * sin(i * 0.11 + float(pipe.ph)) * maxf(0.0, 1.0 - run.cream_idle * 1.5)
		var aim := path[i] + Vector2(-tangent.y, tangent.x) * off
		hand.move(run.finger + (aim - run.nozzle) * float(bowl.k) / float(cfg.gain))


static func brain(quality: int, seed_value: int = 1) -> Brain:
	return Brain.new(quality, seed_value)


## Partida inteira sem tela. `seen` = todos os gestos já ensinados (sem demonstração).
static func play(items: Array, level: int, quality: int, seed_value: int, options: Dictionary = {}) -> Dictionary:
	var opts := options.duplicate()
	if not opts.has("seen"):
		var seen := {}
		for key: String in CookPlay.data().gestures:
			seen[key] = true
		opts["seen"] = seen
	opts["seed"] = seed_value
	var run := CookPlay.new_run(items, level, opts)
	var bot := brain(quality, seed_value * 7919 + quality)
	var steps := 0
	var marks := [0.0, 0.0, 0.0]
	while not run.done and steps < 120 * 200:
		var stage := run.stage
		bot.tick(run, CookPlay.STEP)
		run.step(CookPlay.STEP)
		run.take_events()
		marks[stage] += CookPlay.STEP
		steps += 1
	return {"done": run.done, "time": run.time, "stages": marks, "fraction": run.fraction(), "stars": run.stars(),
		"counts": run.counts.duplicate(), "parts": [run.part(0), run.part(1), run.part(2)], "cream": run.dev_avg, "run": run}
