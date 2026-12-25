class_name PenHen
extends Node2D
## A galinha do galinheiro novo, em PEÇAS (corpo, cabeça, asas e pernas): anda, cisca, come, pula no ninho, choca, avisa que
## botou e faz festa. Só anima: quem decide o que ela faz é o `PenYard`, por uma lista de passos (`then`). A posição do nó é o
## ponto do chão; `lift` é a altura do pulo. Tudo anda em `advance(delta)` (o `_process` só chama), então o teste pode acelerar.
## Arte: `tools/galinheiro_art.py`; uma unidade = 3 px do arquivo.

signal pecked  ## o bico bateu no chão (come um grão)
signal landed  ## pousou de um pulo
signal scratched  ## ciscou: a terra espirra para trás

const DIR := "res://assets/sprites/ui/pen/"
const ART := 1.0 / 3.0
## Peças: canto de cima à esquerda com o pé em (0, 0) e o ponto em que cada uma gira.
const BODY_AT := Vector2(-43.2, -91.0)
const HEAD_AT := Vector2(-51.5, -110.9)
const WING_AT := Vector2(-14.4, -60.0)
const LEG_BACK_AT := Vector2(-29.0, -33.5)
const LEG_FRONT_AT := Vector2(-8.0, -33.0)
const HIP := Vector2(-2.0, -30.0)
const NECK := Vector2(-26.0, -60.0)
const SHOULDER := Vector2(-9.0, -49.0)
const WING_UP_PIVOT := Vector2(2.0, 36.0)
const WALK := 74.0  ## unidades por segundo
const RUN := 150.0
const STEP := 15.0  ## um passo
const PECK := 0.36
const CALLS: Array[String] = ["Có!", "Có có!", "Cocó!"]

var breed := ""
var plan: Array[Dictionary] = []
var act: Dictionary = {}
var lift := 0.0
var size_now := 1.0
## 0 = de pé, 1 = deitada no ninho.
var low := 0.0
var low_goal := 0.0
var facing := -1.0  ## -1 olha para a esquerda (como a arte), 1 para a direita
var sleepy := false  ## chocando: olho fechado quase o tempo todo
var curious := true  ## parada, às vezes bica o chão e olha em volta
## Silhueta de quem ainda não chegou à venda.
var shade := false:
	set(value):
		shade = value
		_rig.modulate = Color(0.25, 0.16, 0.12) if value else Color.WHITE

var _rig := Node2D.new()
var _trunk := Node2D.new()
var _head := Node2D.new()
var _wing := Node2D.new()
var _shadow := Sprite2D.new()
var _parts: Dictionary = {}
var _art: Dictionary = {}
var _clock := 0.0
var _stretch := 0.0  # mola de esticar e achatar
var _stretch_v := 0.0
var _turn := 1.0
var _tilt := 0.0
var _head_a := 0.0
var _head_off := Vector2.ZERO
var _look := 0.0
var _look_in := 0.6
var _phase := 0.0
var _moving := 0.0
var _flap := 0.0
var _flap_goal := 0.0
var _peck := -1.0
var _peck_hit := false
var _blink_in := 2.0
var _blink := 0.0
var _happy := 0.0
var _call := 0.0
var _idle_in := 2.5
var _open_eyes := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rng.randomize()
	_clock = _rng.randf() * 5.0
	_shadow.name = "Shadow"
	_shadow.texture = load(DIR + "shadow.png")
	_shadow.modulate.a = 0.34
	add_child(_shadow)
	_rig.name = "Rig"
	add_child(_rig)
	_part("leg_back", _rig, LEG_BACK_AT - Vector2.ZERO)
	_part("wing_far", _rig, Vector2.ZERO)
	_part("leg_front", _rig, LEG_FRONT_AT)
	_trunk.position = HIP
	_rig.add_child(_trunk)
	_part("body", _trunk, BODY_AT - HIP)
	_wing.position = SHOULDER - HIP
	_trunk.add_child(_wing)
	_part("wing", _wing, WING_AT - SHOULDER)
	_part("wing_up", _wing, -WING_UP_PIVOT)
	_head.position = NECK - HIP
	_trunk.add_child(_head)
	_part("head", _head, HEAD_AT - NECK)


func _part(id: String, host: Node2D, at: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.name = id
	sprite.centered = false
	sprite.scale = Vector2.ONE * ART
	sprite.position = at
	host.add_child(sprite)
	_parts[id] = sprite


## `id` = variedade do `config.json` (chicken_white...). As texturas entram todas de uma vez.
func dress(id: String) -> PenHen:
	breed = id
	var color := id.trim_prefix("chicken_")
	for file: String in ["body", "head", "head_happy", "head_open", "wing", "wing_up", "leg"]:
		_art[file] = load("%shen_%s_%s.png" % [DIR, color, file])
	(_parts.body as Sprite2D).texture = _art.body
	(_parts.head as Sprite2D).texture = _art.head
	(_parts.wing as Sprite2D).texture = _art.wing
	(_parts.wing_up as Sprite2D).texture = _art.wing_up
	(_parts.wing_far as Sprite2D).texture = _art.wing_up
	(_parts.wing_far as Sprite2D).self_modulate = Color(0.82, 0.78, 0.76)
	(_parts.leg_back as Sprite2D).texture = _art.leg
	(_parts.leg_back as Sprite2D).self_modulate = Color(0.86, 0.82, 0.8)
	(_parts.leg_front as Sprite2D).texture = _art.leg
	advance(0.0)
	return self


static func art_paths(id: String) -> Array[String]:
	var result: Array[String] = []
	for file: String in ["body", "head", "head_happy", "head_open", "wing", "wing_up", "leg"]:
		result.append("%shen_%s_%s.png" % [DIR, id.trim_prefix("chicken_"), file])
	return result


# --- O que ela faz -----------------------------------------------------------------------------

## Passos: {"do": "walk", "to", "run"?} · {"do": "eat", "n"} · {"do": "hop", "to", "high"?, "time"?, "low"?} · {"do": "wait", "time"} ·
## {"do": "scratch"} · {"do": "face", "to"} · {"do": "joy"} · {"do": "call"} · {"do": "run", "call": Callable}. Todos aceitam "done": Callable.
func then(step: Dictionary) -> PenHen:
	plan.append(step)
	return self


func halt() -> void:
	plan.clear()
	act = {}
	_peck = -1.0
	_moving = 0.0
	_flap_goal = 0.0
	lift = 0.0


func busy() -> bool:
	return not act.is_empty() or not plan.is_empty()


## Onde ela vai parar quando acabar o que está fazendo.
func bound_for() -> Vector2:
	for k in range(plan.size() - 1, -1, -1):
		if plan[k].get("to") is Vector2:
			return plan[k].to
	return act.to if act.get("to") is Vector2 else position


## Vai direto ao fim da lista (Menos animação, tela que fecha).
func skip() -> void:
	var guard := 0
	while busy() and guard < 60:
		guard += 1
		if act.is_empty():
			act = plan.pop_front()
		match str(act["do"]):
			"walk", "hop":
				position = act.to
				if act.has("low"):
					low_goal = float(act.low)
					low = low_goal
			"face":
				facing = signf(float(act.to))
			"run":
				(act["call"] as Callable).call()
		var done: Callable = act.get("done", Callable())
		act = {}
		if done.is_valid():
			done.call()
	halt()


func kick(speed: float) -> void:
	_stretch_v += speed


## Fala curtinha: bico aberto por um instante.
func cluck(seconds: float = 0.42) -> void:
	_call = seconds


func smile(seconds: float = 0.9) -> void:
	_happy = seconds


func peek(seconds: float = 1.4) -> void:
	_open_eyes = seconds


## Topo da cabeça (para o balãozinho e os corações), no espaço do pai.
func crown() -> Vector2:
	return position + Vector2(facing * 26.0 * size_now, (-108.0 + low * 20.0) * size_now - lift)


func middle() -> Vector2:
	return position + Vector2(0, -46.0 * size_now - lift)


## O dedo pegou nela?
func hit(point: Vector2) -> bool:
	return Rect2(position + Vector2(-50, -112 + low * 16.0) * size_now - Vector2(0, lift), Vector2(100, 116 - low * 16.0) * size_now).has_point(point)


# --- Um quadro ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


func advance(dt: float) -> void:
	_clock += dt
	if act.is_empty() and not plan.is_empty():
		act = plan.pop_front()
		act["t"] = 0.0
		_begin()
	if not act.is_empty() and _step(dt):
		var done: Callable = act.get("done", Callable())
		act = {}
		if done.is_valid():
			done.call()
	_mood(dt)
	_pose(dt)


func _begin() -> void:
	match str(act["do"]):
		"walk":
			act["from"] = position
			_face_to(act.to)
		"hop":
			act["from"] = position
			_face_to(act.to)
			_stretch_v += 5.0
			_flap_goal = 1.0
			if low > 0.5:
				low_goal = 0.0
				low = 0.3
		"face":
			facing = signf(float(act.to))
		"joy":
			_flap_goal = 1.0
			_happy = 1.0
			_stretch_v += 6.0
		"call":
			_call = 0.5
			_flap_goal = 0.6
		"eat":
			_peck = 0.0
			_peck_hit = false
		"run":
			(act["call"] as Callable).call()


func _face_to(target: Vector2) -> void:
	if absf(target.x - position.x) > 3.0:
		facing = signf(target.x - position.x)


## Devolve true quando o passo da vez acabou.
func _step(dt: float) -> bool:
	act.t = float(act.t) + dt
	var t := float(act.t)
	match str(act["do"]):
		"walk":
			var to: Vector2 = act.to
			var left := position.distance_to(to)
			var speed := RUN if bool(act.get("run", false)) else WALK
			# arranca e freia em poucos passos
			var pace := speed * clampf(0.35 + t * 5.0, 0.0, 1.0) * clampf(0.4 + left / 22.0, 0.0, 1.0)
			var move := minf(left, pace * dt)
			position = position.move_toward(to, move)
			_phase += move / STEP * PI
			_moving = 1.0
			low_goal = 0.0
			if left - move <= 0.4:
				position = to
				_moving = 0.0
				return true
			return false
		"hop":
			var time := float(act.get("time", 0.42))
			var u := minf(1.0, t / time)
			position = (act.from as Vector2).lerp(act.to, u * u * (3.0 - 2.0 * u))
			lift = 4.0 * float(act.get("high", 34.0)) * u * (1.0 - u)
			if u < 1.0:
				return false
			lift = 0.0
			_flap_goal = 0.0
			_stretch_v -= 7.5
			low_goal = float(act.get("low", 0.0))
			if low_goal > 0.0:
				low = minf(0.45, low_goal)
			landed.emit()
			return true
		"joy":
			var n := int(act.get("n", 2))
			var u := t / 0.34
			if u >= n:
				lift = 0.0
				_flap_goal = 0.0
				return true
			var before := int((t - dt) / 0.34)
			if int(u) != before and t > dt:
				_stretch_v -= 5.0
			var k := fmod(u, 1.0)
			lift = 4.0 * (24.0 - int(u) * 7.0) * k * (1.0 - k)
			return false
		"call":
			if t < 0.46:
				return false
			_flap_goal = 0.0
			return true
		"eat":
			_peck += dt / PECK
			if _peck >= 0.44 and not _peck_hit:
				_peck_hit = true
				pecked.emit()
			if _peck >= 1.0:
				act["n"] = int(act.n) - 1
				_peck = 0.0
				_peck_hit = false
				if int(act.n) <= 0:
					_peck = -1.0
					return true
			return false
		"scratch":
			_phase += dt * 21.0
			_moving = 0.85
			if int(t / 0.22) != int((t - dt) / 0.22):
				scratched.emit()
			if t < 0.66:
				return false
			_moving = 0.0
			return true
		"wait":
			return t >= float(act.time)
	return true


## Parada: olha em volta aos trancos, pisca, às vezes bica o chão.
func _mood(dt: float) -> void:
	_look_in -= dt
	if _look_in <= 0.0:
		_look_in = _rng.randf_range(0.5, 1.9)
		_look = _rng.randf_range(-0.16, 0.14)
	_blink_in -= dt
	if _blink_in <= 0.0:
		_blink_in = _rng.randf_range(1.6, 4.2)
		_blink = 0.11
	_blink = maxf(0.0, _blink - dt)
	_happy = maxf(0.0, _happy - dt)
	_call = maxf(0.0, _call - dt)
	_open_eyes = maxf(0.0, _open_eyes - dt)
	if busy() or low > 0.5:
		if sleepy and low > 0.5:
			_idle_in -= dt
			if _idle_in <= 0.0:
				_idle_in = _rng.randf_range(4.0, 8.0)
				_open_eyes = 1.3
				_stretch_v += 2.2
		return
	if _peck >= 0.0:
		_peck += dt / PECK
		if _peck >= 0.44 and not _peck_hit:
			_peck_hit = true
		if _peck >= 1.0:
			_peck = -1.0
		return
	if not curious:
		return
	_idle_in -= dt
	if _idle_in <= 0.0:
		_idle_in = _rng.randf_range(1.8, 4.4)
		match _rng.randi_range(0, 4):
			0:
				facing = -facing
			1:
				_stretch_v += 3.4
				_flap = 0.7
			_:
				_peck = 0.0
				_peck_hit = false


func _pose(dt: float) -> void:
	# molas e aproximações
	_stretch_v += (-_stretch * 430.0 - _stretch_v * 15.0) * dt
	_stretch = clampf(_stretch + _stretch_v * dt, -0.24, 0.26)
	low = move_toward(low, low_goal, dt * 4.2)
	_flap = move_toward(_flap, _flap_goal, dt * (9.0 if _flap_goal > _flap else 3.2))
	_turn = move_toward(_turn, -facing, dt * 17.0)
	var pecking := 0.0
	if _peck >= 0.0:
		# desce rápido, bate, sobe
		pecking = smoothstep(0.0, 0.42, _peck) if _peck < 0.46 else 1.0 - smoothstep(0.52, 1.0, _peck)
	var breath := sin(_clock * (2.1 if low < 0.5 else 1.5))
	var gait := sin(_phase) * _moving
	var bounce := absf(sin(_phase)) * 2.6 * _moving
	var tilt := -0.36 * pecking + (-0.05 + 0.035 * gait) * _moving - 0.10 * _flap
	_tilt = lerpf(_tilt, tilt, 1.0 - exp(-dt * 30.0)) if dt > 0.0 else tilt
	var head_goal := -1.05 * pecking + (_look if pecking < 0.05 and _moving < 0.5 else 0.0) * (1.0 - low * 0.5) + 0.16 * low - 0.12 * minf(1.0, _call * 4.0)
	_head_a = lerpf(_head_a, head_goal, 1.0 - exp(-dt * 24.0)) if dt > 0.0 else head_goal
	var thrust := -3.4 * maxf(0.0, sin(_phase * 2.0)) * _moving
	var head_off := Vector2(-3.0, 15.0) * pecking + Vector2(thrust, breath * 0.7) + Vector2(2.0, 7.0) * low
	_head_off = _head_off.lerp(head_off, 1.0 - exp(-dt * 34.0)) if dt > 0.0 else head_off

	var flat := Vector2(1.0 - _stretch * 0.62 + breath * 0.006 + low * 0.05, 1.0 + _stretch + breath * 0.011 - low * 0.03)
	_rig.scale = Vector2(_turn if absf(_turn) > 0.12 else 0.12 * (1.0 if _turn >= 0.0 else -1.0), 1.0) * size_now
	_rig.position = Vector2(0, -lift)
	_trunk.position = HIP + Vector2(0, low * 19.0 - bounce + pecking * 4.0 - _stretch * 10.0)
	_trunk.rotation = _tilt
	_trunk.scale = flat
	_head.position = NECK - HIP + _head_off
	_head.rotation = _head_a

	# pernas
	var legs := 1.0 - smoothstep(0.25, 0.7, low)
	_leg("leg_back", LEG_BACK_AT, -gait, legs)
	_leg("leg_front", LEG_FRONT_AT, gait, legs)

	# asas: dobrada parada, aberta batendo
	var open := _flap > 0.08
	(_parts.wing as Sprite2D).visible = not open
	(_parts.wing_up as Sprite2D).visible = open
	(_parts.wing_far as Sprite2D).visible = open
	if open:
		var beat := sin(_clock * 30.0)
		_wing.rotation = lerpf(1.15, 0.28 + beat * 0.62, _flap)
		_wing.scale = Vector2.ONE * lerpf(0.72, 0.94, _flap)
		var far := _parts.wing_far as Sprite2D
		far.position = SHOULDER + Vector2(4, -4) + _trunk.position - HIP
		far.offset = -WING_UP_PIVOT / ART
		far.rotation = _wing.rotation - 0.22
		far.scale = Vector2.ONE * ART * 0.86 * _wing.scale.x
	else:
		_wing.rotation = -0.05 * breath - 0.10 * _moving * absf(gait)
		_wing.scale = Vector2.ONE

	# rosto
	var face: String = "head"
	if _call > 0.0 and fmod(_call, 0.22) > 0.07:
		face = "head_open"
	elif _happy > 0.0 or _blink > 0.0 or (sleepy and low > 0.5 and _open_eyes <= 0.0):
		face = "head_happy"
	(_parts.head as Sprite2D).texture = _art.get(face)

	var grounded := 1.0 - clampf(lift / 90.0, 0.0, 0.55)
	_shadow.scale = Vector2(0.62, 0.42) * size_now * grounded * (1.0 + low * 0.1)
	_shadow.modulate.a = 0.34 * grounded * (1.0 - low)


func _leg(id: String, at: Vector2, swing: float, shown: float) -> void:
	var sprite := _parts[id] as Sprite2D
	sprite.visible = shown > 0.02
	if not sprite.visible:
		return
	# gira pela coxa
	var pivot := Vector2(17.0, 6.0)
	var angle := swing * 0.55 - lift * 0.006
	sprite.position = at + pivot + Vector2(0, -maxf(0.0, swing) * 2.0) - pivot.rotated(angle)
	sprite.rotation = angle
	sprite.scale = Vector2(1.0, lerpf(0.4, 1.0, shown)) * ART
	sprite.modulate.a = shown
