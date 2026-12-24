class_name LakeDuel
extends RefCounted
## A briga nova da pesca, "argola na patinha" (docs/plans/pesca_v2/08_BRIGA_NOVA.md). Motor PURO, chamado pelo
## `LakeFishing.Run` em passo fixo: a patinha anda de um jeito por peixe, o dedo leva a argola junto e, quando ela
## fica vermelha, tira-se o dedo. Números em `data/lake_fishing.json → duel`. Sorteios só com o `_rng` da corrida.
##
## Coordenadas em u, com a origem no centro do quadro da patinha: x -95..95, y -50..50.
## Jeitos (`trick`): "hops" (pula entre três lugares), "tug" (cabo de guerra até o círculo verde) e "orbit" (roda).
## Fases (`phase`): wait (parada, esperando o dedo), play, warn, red, rest, tired.

var cfg: Dictionary          ## bloco `duel` do JSON
var me: Dictionary           ## ajustes da espécie
var t: Dictionary            ## ajustes do jeito
var trick := "hops"

var paw := Vector2.ZERO
var paw_prev := Vector2.ZERO
var ring := Vector2.ZERO     ## onde o dedo leva a argola (no cabo de guerra: onde o dedo puxa)
var ring_prev := Vector2.ZERO
var holding := false
var on := false
var phase := "wait"
var phase_left := 0.0
var phase_dur := 0.0
var ghost := Vector2.INF     ## para onde vai pular
var goal := Vector2.INF      ## círculo verde do cabo de guerra
var goal_fill := 0.0
var center := Vector2.INF    ## centro da roda
var spin := 0
var crouch := 0.0
var pull := 0.0              ## força do peixe agora (0..1)
var speed := 1.0             ## o nível do pescador acelera um pouco
var off_time := 0.0          ## segurando fora da argola, seguidos
var reeling := false         ## o peixe está subindo (argola verde)

var _red_hold := 0.0         ## quanto segurou no vermelho
var _armed := false          ## estava segurando quando o aviso veio (soltar a tempo vale)

# Pulinhos
var _spot := 1
var _from := 1
var _to := 1
var _step := "stay"          ## stay | crouch | hop
var _clock := 0.0
var _dur := 1.0
var _hops := 0
var _reds := 0

# Cabo de guerra
var _side := 1
var _vel := 0.0
var _force := 0.0
var _pulse := 0.0
var _strong := true
var _chunk := 0.0
var _chunk_rate := 0.0
var _goals := 0
var _goal_armed := true
var _edge := 0.0
var _dry := 0.0              ## tempo sem encher o verde

# Roda
var _angle := -PI * 0.5
var _radius := 0.0
var _dir := 1
var _turn_vel := 0.0         ## -1..1: nunca muda de repente
var _turned := 0.0
var _next_turn := 1.7
var _events_count := 0


## O peixe tem briga nova?
static func used_for(d: Dictionary, species: String) -> bool:
	return (d.get("duel", {}).get("species", {}) as Dictionary).has(species)


func _init(d: Dictionary, species: String, level: int, level_speed: float) -> void:
	cfg = d.duel
	me = cfg.species[species]
	trick = str(me.trick)
	t = cfg.tricks[trick]
	speed = clampf(level_speed, 1.0, float(cfg.speed_max))
	if level <= 1:
		speed = 1.0
	if trick == "tug":
		goal = Vector2.ZERO
	elif trick == "orbit":
		center = Vector2.ZERO


func begin(rng: RandomNumberGenerator) -> void:
	_side = 1 if rng.randf() < 0.5 else -1
	_dir = 1 if rng.randf() < 0.5 else -1
	if trick == "orbit":
		_next_turn = _range(rng, t.turns)
	elif trick == "hops":
		_dur = _range(rng, t.stay)


func _range(rng: RandomNumberGenerator, span: Array) -> float:
	return rng.randf_range(float(span[0]), float(span[1]))


## Comprimento da linha (segundos de recolhimento calmo).
func line_length() -> float:
	return float(me.line)


# --- Entradas -----------------------------------------------------------------------------------------------------

## O dedo encostou: a argola nasce em cima da patinha.
func press() -> void:
	if holding:
		return
	holding = true
	ring = paw
	ring_prev = paw
	off_time = 0.0
	if phase == "wait":
		_set_phase("play", 0.0)
		if trick == "tug":
			_kick()


## O peixe dá um tranco: a patinha sai do verde para o lado dele, e a pessoa puxa de volta.
func _kick() -> void:
	_vel = float(_side) * float(t.kick)
	_goal_armed = false


## Só soma (u de argola: a tela já aplicou o ganho).
func move(dx: float, dy: float) -> void:
	if not holding:
		return
	var limit: Array = cfg.ring_limit
	ring.x = clampf(ring.x + dx, -float(limit[0]), float(limit[0]))
	ring.y = clampf(ring.y + dy, -float(limit[1]), float(limit[1]))


## Devolve verdadeiro se foi "soltou no vermelho a tempo".
func release() -> bool:
	if not holding:
		return false
	holding = false
	off_time = 0.0
	if _armed and phase in ["warn", "red"] and _red_hold <= float(cfg.red_tolerance):
		_armed = false
		return true
	return false


# --- Passo --------------------------------------------------------------------------------------------------------

func _set_phase(next: String, seconds: float) -> void:
	phase = next
	phase_dur = seconds
	phase_left = seconds


func step(run: LakeFishing.Run) -> void:
	var dt := LakeFishing.STEP
	var fight := run.fight
	var line := run.line
	var rng := run._rng
	paw_prev = paw
	ring_prev = ring
	var powered := fight.power_left > 0.0
	phase_left = maxf(0.0, phase_left - dt)

	# Fases do vermelho e do cansaço.
	match phase:
		"warn":
			if phase_left <= 0.0:
				_set_phase("red", _range(rng, cfg.red))
				run._emit("duel_red")
		"red":
			if phase_left <= 0.0:
				_end_red(run)
		"rest":
			if phase_left <= 0.0:
				_set_phase("play", 0.0)
		"tired":
			if phase_left <= 0.0:
				var refill: Array = run.d.fight.breath_refill
				fight.breath = float(refill[mini(fight.tired_count, refill.size()) - 1])
				_set_phase("play", 0.0)

	# A patinha anda.
	match trick:
		"hops":
			_step_hops(run)
		"tug":
			_step_tug(run)
		"orbit":
			_step_orbit(run)

	_update_on(run)

	# Contas (por segundo).
	var reel := 0.0
	var flee := 0.0
	var heating := 0.0
	var cooling := 0.0
	var working := false  # o peixe está cansando
	if phase == "tired":
		if on:
			reel = float(cfg.tired_reel)
	elif phase == "red":
		if holding:
			_red_hold += dt
			if _red_hold > float(cfg.red_tolerance):
				heating = float(cfg.red_heat)
		else:
			cooling = float(cfg.cool_off)
	elif phase != "wait":
		if not holding:
			# No aviso, tirar o dedo já é o certo: o peixe não leva linha.
			flee = 0.0 if phase == "warn" else float(cfg.flee)
			cooling = float(cfg.cool_off)
		elif trick == "tug":
			# Puxar de verdade é levar o dedo além do verde, contra o peixe.
			if phase == "play" and ring.x * float(_side) <= -float(t.pull_past):
				reel = float(t.slow_reel)
				working = true
			if _edge >= float(t.edge_seconds):
				heating = float(t.edge_heat)
			else:
				cooling = float(cfg.cool_on)
		elif on:
			reel = float(cfg.reel)
			cooling = float(cfg.cool_on)
			working = true
		elif off_time > float(cfg.off_grace):
			heating = float(cfg.off_heat)

	if powered:
		reel = float(run.d.fight.power_reel)
		flee = 0.0
		heating = 0.0
	if working and phase == "play":
		fight.breath -= dt / float(me.breath)
	if _chunk > 0.0:
		var bite := minf(_chunk, _chunk_rate * dt)
		_chunk -= bite
		line.length -= bite

	if heating > 0.0:
		if line.grace <= 0.0:
			line.heat += heating * maxf(float(cfg.heat_floor), run._heat_mult(run.fish[run.hooked])) * float(me.get("heat", 1.0)) * dt
	elif cooling > 0.0:
		line.heat -= cooling * dt
	line.heat = maxf(0.0, line.heat)
	reeling = holding and (reel > 0.0 or (trick == "tug" and goal_fill > 0.0))
	line.length += (flee - reel) * dt
	line.length = minf(line.length, line.total * float(run.d.fight.line_max))

	fight.mood = "tired" if phase == "tired" else "calm"
	fight.lean = clampf(paw.x / float(cfg.paw_limit[0]), -1.0, 1.0)

	if line.heat >= 1.0:
		run._snap("heat")
		if phase in ["warn", "red"]:
			_end_red(run)
		return

	if fight.breath <= 0.0 and phase == "play" and line.length > 0.0:
		fight.breath = 0.0
		fight.tired_count += 1
		_set_phase("tired", float(cfg.tired))
		ghost = Vector2.INF
		crouch = 0.0
		goal_fill = 0.0
		run._emit("tired")


func _end_red(run: LakeFishing.Run) -> void:
	_armed = false
	_red_hold = 0.0
	_set_phase("rest", float(cfg.rest))
	run._emit("duel_gold")


func _update_on(run: LakeFishing.Run) -> void:
	var was := on
	if not holding:
		on = false
	elif trick == "tug":
		on = true  # a argola vai presa na patinha: o dedo puxa
	else:
		on = paw.distance_to(ring) <= float(cfg.radius_out if was else cfg.radius)
	if on or not holding or phase in ["red", "tired", "wait"]:
		off_time = 0.0
	else:
		off_time += LakeFishing.STEP
	if on != was:
		run._emit("duel_on" if on else "duel_off")


func _warn(run: LakeFishing.Run) -> void:
	_set_phase("warn", float(cfg.warn))
	_armed = holding
	_red_hold = 0.0
	ghost = Vector2.INF
	crouch = 0.0
	run._emit("duel_warn")


# --- Pulinhos -----------------------------------------------------------------------------------------------------

func _spot_at(i: int) -> Vector2:
	return Vector2(float(t.spots[i]), 0.0)


func _step_hops(run: LakeFishing.Run) -> void:
	var dt := LakeFishing.STEP
	if phase == "tired":
		paw = paw.move_toward(Vector2.ZERO, 260.0 * dt)
		_spot = 1
		_step = "stay"
		_clock = 0.0
		crouch = 0.0
		pull = 0.0
		return
	if phase == "wait":
		pull = 0.0
		return
	if phase in ["warn", "red", "rest"]:
		pull = 1.0 if phase == "red" else 0.4
		_step = "stay"
		_clock = 0.0
		paw = paw.move_toward(_spot_at(_spot), 260.0 * dt)
		return
	_clock += dt * speed
	match _step:
		"stay":
			pull = 0.3
			paw = paw.move_toward(_spot_at(_spot), 260.0 * dt)
			# O único vermelho da briga: depois do terceiro pulo, parada.
			if _hops >= int(t.red_after) and _reds < int(t.red_times) and _clock >= 0.25:
				_reds += 1
				_clock = 0.0
				_warn(run)
			elif _clock >= _dur and paw.distance_to(_spot_at(_spot)) < 1.0:
				_clock = 0.0
				_step = "crouch"
				_from = _spot
				# Nunca pula dois lugares de uma vez.
				_to = 1 if _spot != 1 else (0 if run._rng.randf() < 0.5 else 2)
				ghost = _spot_at(_to)
		"crouch":
			crouch = clampf(_clock / float(t.crouch), 0.0, 1.0)
			pull = 0.6
			if _clock >= float(t.crouch):
				_clock = 0.0
				_step = "hop"
				crouch = 0.0
				run._emit("duel_hop", {"to": _spot_at(_to).x})
		"hop":
			pull = 1.0
			var k := clampf(_clock / float(t.hop_seconds), 0.0, 1.0)
			var ease_k := k * k * (3.0 - 2.0 * k)
			paw = _spot_at(_from).lerp(_spot_at(_to), ease_k) + Vector2(0.0, -float(t.height) * sin(PI * k))
			if k >= 1.0:
				_spot = _to
				_hops += 1
				_clock = 0.0
				_step = "stay"
				_dur = _range(run._rng, t.stay)
				ghost = Vector2.INF


# --- Cabo de guerra ------------------------------------------------------------------------------------------------

func _step_tug(run: LakeFishing.Run) -> void:
	var dt := LakeFishing.STEP
	var limit := float(cfg.paw_limit[0])
	if phase == "tired":
		_vel = 0.0
		_edge = 0.0
		pull = 0.0
		paw = paw.move_toward(Vector2.ZERO, 260.0 * dt)
		return
	if phase == "wait":
		pull = 0.0
		return
	if phase in ["warn", "red", "rest"]:
		# Para suave; o dedo não move a patinha.
		_vel = move_toward(_vel, 0.0, 900.0 * dt)
		_force = 0.0
		_edge = 0.0
		pull = 1.0 if phase == "red" else 0.3
		paw.x = clampf(paw.x + _vel * dt, -limit, limit)
		goal_fill = move_toward(goal_fill, 0.0, dt / float(t.goal_drain))
		return

	# A força do peixe pulsa: forte, fraca.
	_pulse += dt * speed
	if _pulse >= float(t.strong if _strong else t.weak):
		_pulse = 0.0
		_strong = not _strong
	var span: Array = t.force
	_force = move_toward(_force, float(span[1] if _strong else span[0]) * speed, float(t.force_accel) * dt)
	pull = clampf((_force - float(span[0]) * 0.5) / (float(span[1]) - float(span[0]) * 0.5), 0.0, 1.0)

	var finger := 0.0
	if holding:
		finger = clampf((ring.x - paw.x) / float(t.finger_reach), -1.0, 1.0) * float(t.pull_speed)
	_vel = move_toward(_vel, finger + float(_side) * _force, float(t.accel) * dt)
	paw.x += _vel * dt
	paw.y = move_toward(paw.y, 0.0, 120.0 * dt)
	if absf(paw.x) >= limit:
		paw.x = clampf(paw.x, -limit, limit)
		_vel = 0.0
	_edge = _edge + dt if holding and absf(paw.x) >= float(t.edge) else 0.0

	var inside := holding and absf(paw.x - goal.x) <= float(t.goal_radius)
	if not inside:
		_goal_armed = true
	if inside and _goal_armed:
		goal_fill = minf(1.0, goal_fill + dt / float(t.goal_seconds))
	else:
		goal_fill = move_toward(goal_fill, 0.0, dt / float(t.goal_drain))
	_dry += dt
	if goal_fill >= 1.0:
		goal_fill = 0.0
		_goal_armed = false
		_dry = 0.0
		_goals += 1
		_side = -_side
		_kick()
		_chunk += run.line.total * float(t.chunk)
		_chunk_rate = _chunk / float(t.chunk_seconds)
		run._emit("duel_goal", {"side": _side})
	# Vermelho a cada tantos gols (ou quando a pessoa fica sem fazer nada).
	elif (_goals >= int(t.red_every) and _dry >= float(t.red_delay)) or _dry >= float(t.nag_seconds):
		_goals = 0
		_dry = 0.0
		_warn(run)


# --- Roda ----------------------------------------------------------------------------------------------------------

func _step_orbit(run: LakeFishing.Run) -> void:
	var dt := LakeFishing.STEP
	if phase == "tired":
		spin = 0
		pull = 0.0
		_turn_vel = 0.0
		_radius = move_toward(_radius, 0.0, 110.0 * dt)
		paw = paw.move_toward(Vector2.ZERO, 260.0 * dt)
		return
	if phase == "wait":
		spin = 0
		pull = 0.0
		return
	var stopped := phase in ["warn", "red", "rest"]
	var span: Array = t.turns_per_second
	var omega := lerpf(float(span[0]), float(span[1]), run.fight.progress) * TAU * speed
	_turn_vel = move_toward(_turn_vel, 0.0 if stopped else float(_dir), dt / float(t.stop if stopped else t.brake))
	_angle += omega * _turn_vel * dt
	_radius = move_toward(_radius, float(t.radius), float(t.radius) / float(t.grow) * dt)
	paw = paw.move_toward(center + Vector2.from_angle(_angle) * _radius, 320.0 * dt)
	spin = 0 if stopped else _dir
	pull = 1.0 if phase == "red" else (0.3 if stopped else 0.6)
	if stopped:
		return
	_turned += absf(omega * _turn_vel * dt) / TAU
	if _turned >= _next_turn:
		_turned = 0.0
		_next_turn = _range(run._rng, t.turns)
		# Alterna: ora freia e inverte, ora fica vermelha (o primeiro é sorteado).
		_events_count += 1
		if _events_count == 1 and run._rng.randf() < 0.5:
			_events_count = 2
		if _events_count % 2 == 0:
			_warn(run)
		else:
			_dir = -_dir
			spin = _dir
			run._emit("duel_turn", {"spin": _dir})
