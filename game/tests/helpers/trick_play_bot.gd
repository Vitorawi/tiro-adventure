extends RefCounted
## Robô dos truques: olha o que a tela mostra (discos, borboleta, galinha) e mexe o dedo como uma pessoa, com atraso,
## tremor, erro de encosto, de tamanho e de inclinação, confusão de forma e esquecimento. Uso: `load(...).call("run", ...)`.

## speed u/s; react s; tremor u; touch = erro do encosto (u); scale/turn = erro do desenho; confuse = desenha outra
## forma; forget = erra a forma escondida; wish = repara no pedido; shoo = espanta a galinha; early = solta o "Fica!" cedo.
const PROFILES := {
	"lento": {"speed": 350.0, "react": 0.55, "tremor": 4.5, "touch": 24.0, "scale": 0.2, "turn": 9.0, "confuse": 0.09,
			"forget": 0.35, "wish": 0.55, "shoo": 0.6, "early": 0.2, "dawdle": 0.14},
	"medio": {"speed": 650.0, "react": 0.38, "tremor": 3.2, "touch": 17.0, "scale": 0.15, "turn": 7.0, "confuse": 0.055,
			"forget": 0.2, "wish": 0.75, "shoo": 0.85, "early": 0.09, "dawdle": 0.07},
	"bom": {"speed": 800.0, "react": 0.33, "tremor": 2.6, "touch": 13.0, "scale": 0.11, "turn": 5.5, "confuse": 0.035,
			"forget": 0.12, "wish": 0.85, "shoo": 0.93, "early": 0.05, "dawdle": 0.04},
}


class Brain extends RefCounted:
	var cfg: Dictionary
	var rng := RandomNumberGenerator.new()
	var motor: GDScript
	var _ready := -1.0
	var _seen := -1
	var _points := PackedVector2Array()
	var _walked := 0.0
	var _down := false
	var _disc := -1
	var _hold_until := -1.0
	var _day := 1.0
	var _dawdle := 0.0

	func _init(profile: String, seed: int) -> void:
		cfg = PROFILES[profile]
		motor = load("res://scripts/state/trick_play.gd")
		rng.seed = seed * 7919 + 31
		# Cada partida é um dia diferente: mais ligado ou mais distraído.
		_day = clampf(rng.randfn(1.0, 0.26), 0.6, 1.7)

	func _react() -> float:
		var wait := float(cfg.react) * _day * rng.randf_range(0.8, 1.25)
		if rng.randf() < float(cfg.dawdle) * _day:
			wait += rng.randf_range(0.5, 1.4)
		return wait

	func act(run: Object) -> void:
		var live: Array = run.discs.filter(func(disc: Dictionary) -> bool: return disc.state == "in" or disc.state == "live")
		if _down:
			_move(run, live)
			return
		if live.is_empty():
			_ready = -1.0
			_seen = -1
			return
		if int(live[0].id) != _seen:
			_seen = int(live[0].id)
			_ready = run.time + _react()
		if run.time < _ready:
			return
		_start(run, live)

	func _noise(amount: float) -> Vector2:
		return Vector2(rng.randfn(0.0, amount), rng.randfn(0.0, amount))

	func _tap(run: Object, pos: Vector2) -> void:
		var at := pos + _noise(float(cfg.touch) * 0.6)
		run.finger_down(at)
		run.finger_up(at)
		_ready = run.time + float(cfg.react) * _day * 0.7

	func _start(run: Object, live: Array) -> void:
		var disc: Dictionary = live[0]
		if live.size() > 1:
			disc = live[rng.randi_range(0, live.size() - 1)]
			if rng.randf() < float(cfg.wish):
				for other: Dictionary in live:
					if other.requested:
						disc = other
		if disc.locked == "butterfly":
			_tap(run, Vector2(run.butterfly.x, run.butterfly.y))
			return
		if disc.locked == "hen" and rng.randf() < float(cfg.shoo):
			_tap(run, Vector2(run.hen.x, run.hen.y))
			return
		_disc = int(disc.id)
		var center := Vector2(disc.x, disc.y)
		if disc.kind == "stay":
			var at := center + _noise(float(cfg.touch))
			run.finger_down(at)
			_down = true
			_points = PackedVector2Array([at])
			var early := rng.randf() < float(cfg.early)
			_hold_until = run.time + (rng.randf_range(0.4, 0.85) if early else rng.randf_range(1.12, 1.35))
			return
		_hold_until = -1.0
		var trail: PackedVector2Array = disc.path
		if disc.half:
			trail = trail.slice(int(disc.mid))
		var forgot: bool = disc.hidden and rng.randf() < float(cfg.forget)
		if forgot or rng.randf() < float(cfg.confuse) * _day:
			var others := ["up", "down", "hook", "cw", "ccw", "zigzag", "double_up"]
			others.erase(str(disc.gesture))
			trail = motor.call("path", others[rng.randi_range(0, others.size() - 1)])
		var sloppy := 1.5 if disc.hidden else 1.0
		var scale := clampf(1.0 + rng.randfn(0.0, float(cfg.scale) * sloppy), 0.6, 1.5) * float(disc.size)
		var turn := deg_to_rad(rng.randfn(0.0, float(cfg.turn) * sloppy))
		var start := center + trail[0] * float(disc.size) + _noise(float(cfg.touch))
		_points = PackedVector2Array()
		for p in trail:
			_points.append(start + ((p - trail[0]) * scale).rotated(turn))
		_walked = 0.0
		run.finger_down(_points[0])
		_down = true

	func _move(run: Object, live: Array) -> void:
		var alive: bool = live.any(func(disc: Dictionary) -> bool: return int(disc.id) == _disc)
		if _hold_until >= 0.0:
			if run.time >= _hold_until or not alive:
				_lift(run, _points[0])
			return
		_walked += float(cfg.speed) / _day * rng.randf_range(0.8, 1.2) / 60.0
		var at := _points[_points.size() - 1]
		var left := _walked
		var ended := true
		for i in range(1, _points.size()):
			var length := _points[i - 1].distance_to(_points[i])
			if left <= length and length > 0.0:
				at = _points[i - 1].lerp(_points[i], left / length)
				ended = false
				break
			left -= length
		at += _noise(float(cfg.tremor))
		run.finger_move(at)
		# O disco estourou debaixo do dedo: a pessoa solta logo em seguida.
		if ended or not alive:
			_lift(run, at)

	func _lift(run: Object, at: Vector2) -> void:
		run.finger_up(at)
		_down = false
		_ready = run.time + _react()


## Joga a partida inteira e devolve a `Run`.
static func run(plan: Dictionary, profile: String, seed: int) -> Object:
	var motor: GDScript = load("res://scripts/state/trick_play.gd")
	var game: Object = motor.call("new_run", plan)
	var brain := Brain.new(profile, seed)
	while not game.done:
		brain.act(game)
		game.step()
		game.events.clear()
	return game
