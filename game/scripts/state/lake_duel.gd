class_name LakeDuel
extends RefCounted
## Motor puro da BRIGA da pesca (docs/plans/pesca_v2/10_LAGOA_VIVA_NO_JOGO.md). Passo fixo de 1/60 s e sorteio com semente.
## Regra única: dourada = siga a patinha (enche o anel azul) · azul = toque rápido (cada toque puxa a linha) ·
## vermelha = tire o dedo. Cada peixe tem um jeito (`TRICKS`), e alguns mudam de jeito a cada rodada.
## Coordenadas em u (360 = largura da tela), origem no centro do quadro da patinha, y para baixo. A tela só lê o estado,
## chama press/move/release/tap/tap_dog e consome `events`. Cópia fiel de `tools/lab_briga/motor.js` (o teste
## `lake_port_test` compara os dois); números em `data/lake_fishing.json`, seção `duel`.

const STEP := 1.0 / 60.0

var id := ""
var fish: Dictionary  ## ficha da briga: trick, pumps, heat, rounds
var base: Dictionary
var tricks: Dictionary
var d: Dictionary  ## dificuldade já com a ajuda da vez
var diff := 1.0
var help := ""
var safe := false  ## a aula: a linha não arrebenta e o peixe não foge

var state := "fight"  ## fight | won | lost
var reason := ""  ## line | far | time
var last_fail := ""  ## off | free | edge | idle | red
var phase := "wait"  ## wait | play | pull (azul) | cheer (respiro) | warn | red | rest
var phase_left := 0.0
var phase_dur := 0.0
var stage := 0  ## rodada (0, 1, 2)
var fury := false
var style := ""  ## jeito da rodada
var t: Dictionary  ## números da rodada

var paw_x := 0.0
var paw_y := 0.0
var paw_px := 0.0
var paw_py := 0.0
var ring_x := 0.0
var ring_y := 0.0
var ring_px := 0.0
var ring_py := 0.0
var holding := false
var on := false
var good := false
var gold := false

var tire := 0.0  ## anel azul 0..1
var heat := 0.0
var grace := 0.0
var power := 0.0  ## patinha do Tiro 0..1
var power_left := 0.0
var length := 0.0  ## quanto falta puxar
var total := 1.0
var knots := 3
var knots_max := 3
var pumps := 5
var rounds := 1
var pump_count := 0
var last_taps := 0
var pump_age := 9.0
var pulling := false
var chunk := 0.0
var prize: Dictionary = {}  ## bolha: {x, y, base, t, px, py}; {} = nenhuma
var prizes := 0
var time := 0.0
var events: Array = []
var emitted := 0  ## quantos já saíram: quem só olha a briga não depende de a tela esvaziar `events`
var fleeing := false

# O que o jeito mostra na tela.
var mode := ""
var clock := 0.0
var ghosts: Array = []  ## [{x, y, fake}]: para onde ele vai
var goal_on := false
var goal_x := 0.0
var goal_r := 0.0
var center := false  ## roda
var rx := 0.0
var ry := 0.0
var places: Array = []  ## [{x, y}]
var spin := 0
var crouch := 0.0
var lean := 0.0
var pull := 0.0
var attached := false
var stuck := false
var rock: Array = []  ## [x, y] da pedra em que grudou
var clouds: Array = []  ## [{x, y, r}]
var hidden := false
var charge: Dictionary = {}  ## faíscas: {n, lit, k}
var airborne := false
var trick_danger := 0
var edge := false
var idle := false
var cry := false
var asleep := false
var dark := false
var shakes := 0  ## sacudidas da vez (gruda)

# Contas da partida.
var red_ok := 0
var red_late := 0
var perfect_jumps := 0
var snaps: Array = []
var windows: Array = []
var play_time := 0.0
var on_time := 0.0
var gold_time := 0.0

var _rng: LakeRng
var _off_time := 0.0
var _free_time := 0.0
var _red_hold := 0.0
var _far := 0.0
var _chunk_rate := 0.0
var _swing := 0.0
var _pull_clock := 0.0
var _touch_at := -9.0
var _red_since := -9.0
var _burnt := false
var _danger_at := -9.0
var _safe_at := -9.0
var _armed := false
var _was_gold := false
var _bonus := false
var _reds_left := 0
var _red_at := 0.0
var _prize_wait := 0.0
var _prize_on := false
# Estado do jeito da vez.
var _dur := 0.0
var _spot := 0
var _next: Array = []
var _first := true
var _x0 := 0.0
var _y0 := 0.0
var _x1 := 0.0
var _y1 := 0.0
var _len := 1.0
var _v := 0.0
var _dir := 1.0
var _pause := 0.0
var _flip_at := NAN
var _stop_at := NAN
var _halt := false
var _again := false
var _pulse := 0.0
var _strong := true
var _force := 0.0
var _ready := false  ## a patinha já saiu do verde desde a última vez
var _inside := 0.0
var _edge_time := 0.0
var _goal := 0.0
var _since := 0.0
var _left := 0
var _low := 0.0
var _high := 0.0
var _way := 0
var _idle_time := 0.0
var _last := 9.0
var _jig := 0.0
var _lie := false
var _show := 1
var _run := 0
var _from := 1
var _to := 1
var _angle := 0.0
var _size := 0.0
var _turned := 0.0
var _turn_next := 0.0
var _base_x := 0.0
var _sway := 0.0


## `opts`: {seed, diff (0 a 2), help, knots (nós a mais), warn (aviso × isto), power (0..1), safe}.
func _init(fish_id: String, opts: Dictionary = {}) -> void:
	var data := LakeFishing.data()
	base = data.duel.base
	tricks = data.duel.tricks
	id = fish_id
	fish = data.duel.fish[fish_id]
	diff = float(opts.get("diff", 1.0))
	help = str(opts.get("help", ""))
	safe = bool(opts.get("safe", false))
	# A ajuda da vez: argola maior, aviso mais longo, mais tempo no azul ou um nó a mais.
	var h := LakeRng.help_for(help, "duel")
	d = LakeRng.mix(data.duel.diff, diff)
	d.radius *= float(h.get("radius", 1.0))
	d.warn *= float(h.get("warn", 1.0)) * float(opts.get("warn", 1.0))
	d.heat *= float(h.get("heat", 1.0))
	d["blue"] = float(h.get("blue", 0.0))
	d["reach"] = float(h.get("radius", 1.0))
	_rng = LakeRng.new(int(opts.get("seed", 1)) * 7919 + 13)
	rounds = (fish.rounds as Array).size()
	pumps = int(fish.pumps)
	total = float(pumps * rounds)
	length = total
	knots_max = int(fish.get("knots", base.knots)) + int(h.get("knots", 0)) + int(opts.get("knots", 0))
	knots = knots_max
	power = float(opts.get("power", 0.0))
	_clear()
	t = _merged(0)


# --- Pequenas ajudas -----------------------------------------------------------------------------------------------

func emit(type: String, extra: Dictionary = {}) -> void:
	var event := {"type": type}
	event.merge(extra)
	events.append(event)
	emitted += 1


## Números da rodada `i`, com o jeito dela por baixo.
func _merged(i: int) -> Dictionary:
	var row: Dictionary = fish.rounds[mini(i, rounds - 1)]
	style = str(row.get("trick", fish.trick))
	var out: Dictionary = (tricks[style] as Dictionary).duplicate()
	out.merge(row, true)
	return out


func _clear() -> void:
	mode = ""
	clock = 0.0
	ghosts = []
	goal_on = false
	goal_r = 0.0
	center = false
	rx = 0.0
	ry = 0.0
	places = []
	spin = 0
	crouch = 0.0
	lean = 0.0
	pull = 0.0
	attached = false
	stuck = false
	rock = []
	clouds = []
	hidden = false
	charge = {}
	airborne = false
	trick_danger = 0
	edge = false
	idle = false
	cry = false
	asleep = false
	dark = false
	good = false
	gold = false


## 0 nada, 1 aviso (pisca), 2 vermelho.
func danger() -> int:
	match phase:
		"warn":
			return 1
		"red":
			return 2
		"play":
			return trick_danger
	return 0


## Onde a argola aparece: presa na patinha ou onde o dedo a leva.
func grip_x() -> float:
	return paw_x if attached or phase == "pull" else ring_x


func grip_y() -> float:
	return paw_y if attached or phase == "pull" else ring_y


func finished() -> bool:
	return state != "fight"


## Patinhas do resultado: 3 = nenhum nó perdido.
func stars() -> int:
	if state != "won":
		return 0
	return 3 if knots >= knots_max else (2 if knots >= knots_max - 1 else 1)


# Só para a tela desenhar.

## Quanto da paradinha no verde já foi (0 a 1), no cabo de guerra.
func goal_fill() -> float:
	return clampf(_inside / float(t.flip), 0.0, 1.0) if t.has("flip") else 0.0


## Segundos desde que o azul começou.
func pull_clock() -> float:
	return _pull_clock


## Segundos com o dedo no vermelho.
func red_hold() -> float:
	return _red_hold


## Segundos sem sacudir (gruda).
func still_for() -> float:
	return _idle_time


func _add_tire(v: float) -> void:
	tire = clampf(tire + v, 0.0, 1.0)


func _set_phase(name: String, seconds: float) -> void:
	phase = name
	phase_dur = seconds
	phase_left = seconds


func _set_danger(v: int) -> void:
	if v > 0 and trick_danger == 0:
		_mark_danger()
	if v == 0 and trick_danger > 0:
		_mark_safe()
	trick_danger = v
	if v == 2:
		_mark_red()


func _mark_danger() -> void:
	_danger_at = time
	_armed = holding
	_red_hold = 0.0
	_burnt = false


func _mark_red() -> void:
	_red_since = time
	_red_hold = 0.0


func _mark_safe() -> void:
	_safe_at = time
	_free_time = 0.0
	_off_time = 0.0


## Soltou na hora: força para o Tiro e um pedaço do anel de presente.
func _let_go() -> void:
	red_ok += 1
	power = minf(1.0, power + float(base.let_go_power))
	_bonus = true
	_armed = false
	emit("letgo")


## Mexeu no vermelho: conta uma vez por vermelho.
func _burn() -> void:
	last_fail = "red"
	if not _burnt:
		_burnt = true
		red_late += 1


func _heat_scale() -> float:
	return float(d.heat) * float(fish.heat) * float(base.stage_heat[mini(stage, 2)])


func _tolerance() -> float:
	return float(t.get("tolerance", base.red_tolerance)) if phase == "play" else float(base.red_tolerance)


# --- Entradas ------------------------------------------------------------------------------------------------------

## Encostou o dedo. No azul é um toque (devolve verdadeiro se contou).
func press() -> bool:
	if state != "fight":
		return false
	_touch_at = time
	if phase == "pull":
		holding = true
		return tap()
	if holding:
		return false
	holding = true
	_off_time = 0.0
	_free_time = 0.0
	_swing = 0.0
	ring_x = paw_x
	ring_y = paw_y
	ring_px = ring_x
	ring_py = ring_y
	if phase == "wait":
		_begin_round()
		_set_phase("play", 0.0)
		return false
	if danger() == 2 and time - _red_since > _tolerance():
		_burn()
		emit("touch")
		if grace <= 0.0 and power_left <= 0.0:
			heat += float(base.red_touch) * _heat_scale()
	elif danger() == 0 and _safe_at >= 0.0 and phase == "play":
		var late := time - _safe_at
		if float(t.get("bonus", 0.0)) > 0.0 and late <= 0.35:
			_add_tire(float(t.bonus))
			power = minf(1.0, power + 0.1)
			perfect_jumps += 1
			emit("perfect")
		_safe_at = -9.0
	return false


## Um toque no azul (o segundo dedo também chama aqui).
func tap() -> bool:
	if state != "fight" or phase != "pull":
		return false
	_touch_at = time
	pulling = true
	pump_count += 1
	pump_age = 0.0
	var cfg: Dictionary = base.taps
	chunk += float(cfg.pull) if pump_count <= int(cfg.many) else float(cfg.less)
	_chunk_rate = chunk / float(cfg.bite)
	emit("pump", {"n": pump_count})
	return true


## O dedo andou (u de argola). No azul, riscar também vale: devolve verdadeiro quando contou um toque.
func move(dx: float, dy: float) -> bool:
	if state != "fight" or not holding:
		return false
	_touch_at = time
	if phase == "pull":
		_swing += _hypot(dx, dy)
		if _swing < float(base.taps.stroke):
			return false
		_swing = 0.0
		return tap()
	ring_x = clampf(ring_x + dx, -float(base.ring_x), float(base.ring_x))
	ring_y = clampf(ring_y + dy, -float(base.ring_y), float(base.ring_y))
	return false


func release() -> void:
	if state != "fight" or not holding:
		return
	holding = false
	_off_time = 0.0
	on = false
	gold = false
	_touch_at = time
	# Depois do azul o dedo está batendo: ali só vale chegar ao fim do vermelho sem mexer (`_end_red`).
	if _armed and danger() > 0 and not fury:
		if not _burnt:
			_let_go()
		_armed = false


## Patinha do Tiro cheia: puxa dois pedaços e deixa o peixe lento por um tempo.
func tap_dog() -> bool:
	if state != "fight" or power < 1.0 or phase == "wait":
		return false
	power = 0.0
	power_left = float(base.power.seconds)
	chunk += minf(float(base.power.pumps), maxf(0.0, length - chunk))
	_chunk_rate = chunk / 0.5
	emit("power")
	return true


# --- Rodadas -------------------------------------------------------------------------------------------------------

func _begin_round() -> void:
	_clear()
	t = _merged(stage)
	tire = float(base.let_go_tire) if _bonus and stage + windows.size() > 0 else 0.0
	_bonus = false
	_reds_left = int(t.get("reds", 0))
	_red_at = _rng.span(base.red_span)
	_prize_wait = _rng.span(base.prize.wait)
	_prize_on = _rng.next() < float(base.prize.chance)
	_begin_trick()
	emit("round", {"stage": stage})


func _begin_pull() -> void:
	_clear()
	_set_phase("pull", float(base.taps.seconds) * float(d.pull) + float(d.blue))
	tire = 1.0
	prize = {}
	pump_count = 0
	pulling = false
	_pull_clock = 0.0
	_swing = 0.0
	emit("pull")


## O tempo do azul acabou: um respiro em que tocar não faz nada, e só depois ele fica bravo.
func _end_pull() -> void:
	last_taps = pump_count
	windows.append(pump_count)
	if pump_count >= int(base.taps.good):
		power = minf(1.0, power + float(base.full_power))
	stage = maxi(stage, clampi(floori((total - length) / pumps + float(base.stage_round)), 0, rounds - 1))
	tire = 0.0
	ring_x = paw_x
	ring_y = paw_y
	ring_px = paw_x
	ring_py = paw_y
	_set_phase("cheer", float(base.taps.cheer))
	emit("stop", {"n": pump_count})


func _begin_fury() -> void:
	fury = true
	_warn(float(base.fury_warn))
	emit("fury", {"stage": stage})


## O aviso é menor no Bravo e nas últimas rodadas.
func _warn(seconds: float) -> void:
	_set_phase("warn", seconds * float(d.warn) * float(base.stage_warn[mini(stage, 2)]))
	_mark_danger()
	emit("warn")


func _end_red() -> void:
	var was := fury
	fury = false
	if was and not _burnt:
		_let_go()
	_mark_safe()
	_set_phase("rest", float(base.rest))
	emit("safe")
	if was:
		_begin_round()
	elif _bonus:
		_add_tire(float(base.let_go_tire))
		_bonus = false


# --- Um passo ------------------------------------------------------------------------------------------------------

func step() -> void:
	if state != "fight":
		return
	time += STEP
	pump_age += STEP
	grace = maxf(0.0, grace - STEP)
	paw_px = paw_x
	paw_py = paw_y
	ring_px = ring_x
	ring_py = ring_y
	var powered := power_left > 0.0
	power_left = maxf(0.0, power_left - STEP)
	if phase != "pull" or pulling or _pull_clock > float(base.taps.wait):
		phase_left = maxf(0.0, phase_left - STEP)
	if phase_left <= 0.0:
		match phase:
			"warn":
				_set_phase("red", _rng.span(base.red))
				_mark_red()
				emit("red")
			"red":
				_end_red()
			"cheer":
				_begin_fury()
			"rest":
				_set_phase("play", 0.0)
	if phase == "play":
		good = false
		if not attached:
			gold = false
		_step_trick(float(d.speed) * (float(base.power.slow) if powered else 1.0))
		_contact()
		_step_prize()
	elif phase == "pull":
		_paw_toward(0.0, 0.0, 420.0 * STEP)
		_pull_clock += STEP
		tire = phase_left / phase_dur
		pull = 0.0
		on = holding
	elif phase != "wait":
		if fury:
			_paw_toward(0.0, 0.0, 260.0 * STEP)
		pull = 1.0 if phase == "red" else 0.4
		good = false
		on = false
		gold = false
		if not prize.is_empty():
			_step_prize()
	_accounts(powered)


func _contact() -> void:
	if not holding:
		on = false
		gold = false
		return
	if attached:
		on = true
		return
	var away := _hypot(paw_x - ring_x, paw_y - ring_y)
	var was := on
	on = away <= (float(base.radius_out) if was else float(base.radius)) * float(d.radius)
	good = on and danger() < 2
	gold = good and away <= (float(base.gold_out) if _was_gold else float(base.gold))
	if on != was:
		emit("on" if on else "off")


func _accounts(powered: bool) -> void:
	var hot := danger()
	var breath := float(t.get("breath", 5.0)) * float(d.breath)
	var flee := 0.0
	var heating := 0.0
	var cooling := 0.0
	if gold and not _was_gold:
		emit("gold")
	_was_gold = gold
	if phase == "play" and hot < 2:
		play_time += STEP
		if not holding:
			cooling = float(base.cool_free)
			_free_time = 0.0 if hot > 0 else _free_time + STEP
			if _free_time > float(base.free_grace):
				flee = float(base.free_flee)
				_add_tire(-float(base.free_drain) / breath * STEP)
				last_fail = "free"
		elif good:
			on_time += STEP
			if gold:
				gold_time += STEP
			if style != "stuck":
				_add_tire(STEP / breath * (float(base.gold_mult) if gold else 1.0) * (float(t.cry) if cry else 1.0))
			cooling = float(base.cool_gold) if gold else float(base.cool_on)
			_off_time = 0.0
			if gold:
				power = minf(1.0, power + float(base.gold_power) * STEP)
		elif style == "tug":
			if edge:
				heating = float(t.edge_heat)
				flee = float(base.off_flee)
				last_fail = "edge"
			else:
				cooling = float(base.cool_on)
		elif style == "stuck":
			if idle:
				heating = float(t.idle_heat)
				flee = float(base.off_flee)
				last_fail = "idle"
		elif hot == 0:
			_off_time += STEP
			if _off_time > float(base.off_grace):
				flee = float(base.off_flee)
				heating = float(base.off_heat) * (float(t.get("hidden_heat", 1.0)) if hidden else 1.0)
				_add_tire(-float(base.off_drain) / breath * STEP)
				last_fail = "off"
	elif hot == 2:
		if holding:
			_red_hold += STEP
			if _red_hold > _tolerance():
				heating = float(base.red_heat) if phase == "red" else float(t.heat)
				_burn()
		else:
			cooling = float(base.cool_free)
	elif not holding:
		cooling = float(base.cool_free)

	if powered:
		flee = 0.0
		heating = 0.0
	if chunk > 0.0:
		var bite := minf(chunk, _chunk_rate * STEP)
		chunk -= bite
		length -= bite
		if chunk < 1e-6:
			chunk = 0.0
	var longest := total * float(base.line_max)
	length = minf(length + flee * STEP, longest)
	if heating > 0.0:
		if grace <= 0.0:
			heat += heating * _heat_scale() * STEP
	else:
		heat = maxf(0.0, heat - cooling * STEP)
	fleeing = flee > 0.0

	if length <= 0.02:
		if phase == "pull":
			last_taps = pump_count
			windows.append(pump_count)
		length = 0.0
		state = "won"
		emit("won")
		return
	if heat >= 1.0:
		_snap()
		if state != "fight":
			return
	_far = _far + STEP if length >= longest - 0.05 and not safe else 0.0
	if _far >= float(base.far_seconds):
		_lose("far")
		return
	if time >= float(base.max_seconds) and not safe:
		_lose("time")
		return
	if phase == "pull":
		if phase_left <= 0.0:
			_end_pull()
	elif phase == "play":
		if tire >= 1.0 and trick_danger == 0:
			_begin_pull()
		elif _reds_left > 0 and tire >= _red_at and _calm():
			_reds_left -= 1
			_warn(float(base.warn))


func _snap() -> void:
	if safe:
		heat = 0.5
		grace = float(base.snap_grace)
		return
	knots -= 1
	snaps.append(last_fail)
	heat = float(base.snap_heat)
	grace = float(base.snap_grace)
	length = minf(total * float(base.line_max), length + 1.0)
	emit("snap", {"knots": knots, "why": last_fail})
	if knots <= 0:
		_lose("line")


func _lose(why: String) -> void:
	state = "lost"
	reason = why
	emit("lost", {"why": why, "fail": last_fail})


## Bolha de prêmio: uma por rodada, sobe do outro lado.
func _step_prize() -> void:
	var cfg: Dictionary = base.prize
	if prize.is_empty():
		if not _prize_on or phase != "play" or trick_danger > 0:
			return
		_prize_wait -= STEP
		if _prize_wait > 0.0 or tire > 0.75:
			return
		var x := (-1.0 if paw_x > 0.0 else 1.0) * _rng.span([50, 84] if attached else [64, 110])
		prize = {"x": x, "y": float(cfg.from), "base": x, "t": 0.0, "px": x, "py": float(cfg.from)}
		_prize_on = false
		emit("prize")
		return
	prize.px = prize.x
	prize.py = prize.y
	prize.t += STEP
	prize.y -= float(cfg.speed) * STEP
	prize.x = prize.base + 6.0 * sin(prize.t * 3.0)
	if holding and _hypot(prize.x - grip_x(), prize.y - grip_y()) <= float(cfg.reach):
		prizes += 1
		emit("prize_got", {"x": prize.x, "y": prize.y})
		prize = {}
	elif prize.y < float(cfg.to):
		emit("prize_gone", {"x": prize.x, "y": prize.y})
		prize = {}


# --- Os jeitos -----------------------------------------------------------------------------------------------------
# Cada jeito tem um começo, um passo (`s` = velocidade) e um momento calmo (bom para o vermelho do meio). Ele move a
# patinha e pode ligar: `attached` (a argola vai presa nela), `good/gold` próprios, `trick_danger`, `ghosts`, `clouds`...

func _begin_trick() -> void:
	match style:
		"hops":
			_begin_hops()
		"sweep":
			_begin_sweep()
		"mud":
			_begin_sweep()
			clock = 0.0
			_place_clouds()
		"leap":
			mode = "swim"
			clock = 0.0
			_dur = _rng.span(t.calm)
			_base_x = 0.0
			_sway = 0.0
			_again = false
		"tug":
			_begin_tug()
		"stuck":
			_begin_stuck()
		"fake":
			mode = "stay"
			clock = 0.0
			_spot = 1
			_from = 1
			_to = 1
			_dur = _rng.span(t.stay)
			_lie = false
			_show = 1
			_run = 0
			places = []
			for i in (t.spots as Array).size():
				places.append({"x": float(t.spots[i]), "y": float(t.low[i])})
		"orbit":
			clock = 0.0
			_angle = -PI / 2.0
			_size = 0.0
			_dir = 1.0 if _rng.next() < 0.5 else -1.0
			_v = 0.0
			_turned = 0.0
			_turn_next = _rng.span(t.turns)
			center = true
		"shock":
			_begin_sweep()
			mode = "calm"
			clock = 0.0
			_dur = _rng.span(t.calm)
			_again = false


func _step_trick(s: float) -> void:
	match style:
		"hops":
			_step_hops(s)
		"sweep":
			_step_sweep(s)
		"mud":
			clock += STEP * s
			_step_sweep(s)
			_place_clouds()
		"leap":
			_step_leap(s)
		"tug":
			_step_tug(s)
		"stuck":
			_step_stuck(s)
		"fake":
			_step_fake(s)
		"orbit":
			_step_orbit(s)
		"shock":
			_step_shock(s)


func _calm() -> bool:
	match style:
		"hops", "fake":
			return mode == "stay" and clock > 0.15
		"sweep":
			return absf(paw_x) < 96.0
		"mud":
			return not hidden
		"tug":
			return not good and _since > 0.3 and absf(paw_x) < 100.0
		"stuck":
			return mode == "stuck" and shakes >= 2
		"orbit":
			return clock > 0.6
	return false


## Pulinhos: pula entre lugares marcados e mostra para onde vai; depois, de 2 ou 3 seguidos.
func _begin_hops() -> void:
	mode = "stay"
	_spot = 2
	clock = 0.0
	_dur = _rng.span(t.stay)
	_next = []
	_first = true
	_x0 = float(t.spots[2][0])
	_y0 = float(t.spots[2][1])
	_x1 = _x0
	_y1 = _y0
	_len = 1.0
	places = []
	for i: float in t.use:
		places.append({"x": float(t.spots[int(i)][0]), "y": float(t.spots[int(i)][1])})


func _pick_hop(at: int) -> int:
	var near: Array[int] = []
	for i: float in t.use:
		if int(i) != at and absf(float(t.spots[int(i)][0]) - float(t.spots[at][0])) <= float(t.reach):
			near.append(int(i))
	return near[_rng.index(near.size())]


func _step_hops(s: float) -> void:
	clock += STEP * s
	if mode == "stay":
		pull = 0.3
		crouch = 0.0
		_paw_toward(float(t.spots[_spot][0]), float(t.spots[_spot][1]), 260.0 * STEP)
		if clock >= _dur:
			_next = []
			ghosts = []
			var at := _spot
			for i in _rng.whole(t.chain):
				at = _pick_hop(at)
				_next.append(at)
				ghosts.append({"x": float(t.spots[at][0]), "y": float(t.spots[at][1]), "fake": false})
			mode = "crouch"
			clock = 0.0
			_first = true
	elif mode == "crouch":
		var need := float(t.crouch) if _first else float(t.chain_stay)
		crouch = clampf(clock / need, 0.0, 1.0)
		pull = 0.6
		if clock >= need:
			_x0 = paw_x
			_y0 = paw_y
			_spot = _next.pop_front()
			_x1 = float(t.spots[_spot][0])
			_y1 = float(t.spots[_spot][1])
			_len = float(t.hop) * clampf(_hypot(_x1 - _x0, _y1 - _y0) / 92.0, 0.8, 1.35)
			mode = "hop"
			clock = 0.0
			crouch = 0.0
			emit("hop", {"to": _x1})
	else:
		var k := clampf(clock / _len, 0.0, 1.0)
		paw_x = _lerp(_x0, _x1, _smooth(k))
		paw_y = _lerp(_y0, _y1, _smooth(k)) - float(t.height) * sin(PI * k)
		pull = 1.0
		if k >= 1.0:
			ghosts.pop_front()
			clock = 0.0
			emit("land")
			if not _next.is_empty():
				mode = "crouch"
				_first = false
			else:
				mode = "stay"
				_dur = _rng.span(t.stay)


## Vai e vem: desliza de um lado ao outro; depois vira no meio do caminho ou para de repente (e às vezes chora).
func _begin_sweep() -> void:
	_v = 0.0
	_dir = 1.0 if _rng.next() < 0.5 else -1.0
	_pause = 0.0
	_halt = false
	_plan_sweep()


func _plan_sweep() -> void:
	var roll := _rng.next()
	_flip_at = _rng.span([-46, 46]) if roll < float(t.flip) else NAN
	_stop_at = NAN
	if is_nan(_flip_at) and roll < float(t.flip) + float(t.stop):
		var side: Variant = t.get("stop_at")
		_stop_at = _dir * _rng.span(side) if side is Array else _rng.span([-54, 54])


func _step_sweep(s: float) -> void:
	_pause -= STEP * s
	if _pause <= 0.0:
		_halt = false
	cry = float(t.cry) > 0.0 and _halt
	_v = move_toward(_v, 0.0 if _pause > 0.0 else _dir * float(t.speed) * s, float(t.accel) * STEP)
	paw_x += _v * STEP
	paw_y = move_toward(paw_y, float(t.wave) * sin(paw_x / 36.0), 260.0 * STEP)
	pull = 0.55
	spin = int(signf(_v))
	var ahead := _dir * (_flip_at - paw_x)
	crouch = move_toward(crouch, 1.0 if ahead < 24.0 and ahead > 0.0 else 0.0, STEP / 0.12)
	if _dir * paw_x >= float(t.ends):
		paw_x = _dir * float(t.ends)
		_v = 0.0
		_dir = -_dir
		_pause = _rng.span(t.rest)
		_plan_sweep()
	elif not is_nan(_flip_at) and _dir * (paw_x - _flip_at) >= 0.0:
		_dir = -_dir
		_flip_at = NAN
		emit("turn", {"spin": int(_dir)})
	elif not is_nan(_stop_at) and _dir * (paw_x - _stop_at) >= 0.0:
		_pause = _rng.span(t.stop_rest)
		_stop_at = NAN
		_halt = true
		emit("halt")


## Lodo (ou plantas): some dentro da nuvem; só as bolhas contam onde ele está.
func _place_clouds() -> void:
	var sway := float(t.clouddrift) * sin(clock * 1.1)
	clouds = []
	hidden = false
	for i in (t.clouds as Array).size():
		var x := float(t.clouds[i][0]) + (-sway if i % 2 else sway)
		var r := float(t.clouds[i][1])
		clouds.append({"x": x, "y": 0.0, "r": r})
		hidden = hidden or absf(paw_x - x) < r - 12.0


## Salto: agacha, salta (solte!) e cai no lugar marcado (encoste na hora = bônus).
func _step_leap(s: float) -> void:
	clock += STEP * (minf(s, 1.0) if mode == "crouch" else s)  # o aviso dura o mesmo em qualquer velocidade
	if mode == "swim":
		_sway += STEP * s
		pull = 0.4
		crouch = 0.0
		var turn := _sway * float(t.sway_speed)
		_paw_toward(clampf(_base_x + float(t.sway) * sin(turn * PI * 2.0), -114.0, 114.0), float(t.wave) * sin(turn * PI * 3.1), 240.0 * STEP)
		if clock >= _dur:
			var far: Array[float] = []
			for x: float in t.land:
				if absf(x - paw_x) >= 74.0:
					far.append(x)
			_x1 = far[_rng.index(far.size())]
			mode = "crouch"
			clock = 0.0
			ghosts = [{"x": _x1, "y": 0.0, "fake": false}]
			_set_danger(1)
	elif mode == "crouch":
		var need := float(t.crouch) * float(d.warn)
		crouch = clampf(clock / need, 0.0, 1.0)
		pull = 0.8
		if clock >= need:
			mode = "fly"
			clock = 0.0
			_x0 = paw_x
			_y0 = paw_y
			crouch = 0.0
			_set_danger(2)
			emit("leap")
	else:
		var k := clampf(clock / float(t.fly), 0.0, 1.0)
		paw_x = _lerp(_x0, _x1, k)
		paw_y = _y0 * (1.0 - k) - float(t.height) * sin(PI * k)
		pull = 1.0
		airborne = true
		if k >= 1.0:
			airborne = false
			ghosts = []
			_set_danger(0)
			emit("splash")
			_base_x = _x1
			_sway = 0.0
			clock = 0.0
			mode = "swim"
			_again = not _again and _rng.next() < float(t.twice)
			_dur = 0.55 if _again else _rng.span(t.calm)


## Cabo de guerra: a argola vai presa; o dedo puxa contra o peixe para a patinha ficar no verde.
func _begin_tug() -> void:
	_goal = float(t.goals[_rng.index((t.goals as Array).size())])
	_dir = 1.0 if _rng.next() < 0.5 else -1.0
	_v = 0.0
	_force = 0.0
	_pulse = 0.0
	_strong = true
	_inside = 0.0
	_edge_time = 0.0
	clock = 0.0
	goal_on = true
	goal_x = _goal
	goal_r = float(t.goal_radius) * float(d.radius)
	attached = true
	_kick()


func _kick() -> void:
	_v = _dir * float(t.kick)
	_ready = false
	_since = 0.0


func _step_tug(s: float) -> void:
	_since += STEP
	clock += STEP
	_pulse += STEP * s
	if _pulse >= (float(t.strong) if _strong else float(t.weak)):
		_pulse = 0.0
		_strong = not _strong
		if bool(t.nap) and _strong:
			_v = _dir * float(t.kick) * 0.85
			_since = 0.0
			emit("wake")
	asleep = bool(t.nap) and not _strong
	crouch = clampf((_pulse - float(t.weak) + 0.3) / 0.3, 0.0, 1.0) if asleep else 0.0
	var ease := s if s < 0.6 else 1.0 + (s - 1.0) * 0.5  # com a "Força!" ele fica fraco de verdade
	var weak := float(t.force[0])
	var strong := float(t.force[1])
	var speed := float(t.pull_speed)
	_force = move_toward(_force, minf((strong if _strong else weak) * ease, speed * 0.9), float(t.force_accel) * STEP)
	pull = clampf((_force - weak * 0.5) / (strong - weak * 0.5), 0.0, 1.0)
	var finger := clampf((ring_x - paw_x) / float(t.reach), -1.0, 1.0) * speed if holding else 0.0
	_v = move_toward(_v, finger + _dir * _force, float(t.accel) * STEP)
	paw_x += _v * STEP
	paw_y = move_toward(paw_y, 0.0, 120.0 * STEP)
	var limit := float(base.paw_x)
	if absf(paw_x) >= limit:
		paw_x = clampf(paw_x, -limit, limit)
		_v = 0.0
	goal_x = move_toward(goal_x, _goal + float(t.drift) * sin(clock * 2.4), 320.0 * STEP)
	var away := absf(paw_x - goal_x)
	var inside := holding and away <= goal_r
	if not inside:
		_ready = true
	good = inside and _ready
	gold = good and away <= float(t.goal_gold)
	if good:
		_inside += STEP
		if _inside >= float(t.flip):
			_inside = 0.0
			_dir = -_dir
			var other: Array[float] = []
			for x: float in t.goals:
				if x != _goal:
					other.append(x)
			if not other.is_empty():
				_goal = other[_rng.index(other.size())]
			emit("goal")
			if asleep:
				_since = 0.0
			else:
				_kick()
	_edge_time = _edge_time + STEP if absf(paw_x) >= float(t.edge) else 0.0
	edge = _edge_time >= float(t.edge_seconds)


## Gruda na pedra: só solta sacudindo a argola de um lado para o outro.
func _begin_stuck() -> void:
	attached = true
	places = []
	for spot: Array in t.spots:
		places.append({"x": float(spot[0]), "y": float(spot[1])})
	_spot = -1
	shakes = 0
	_left = int(t.sticks)
	_way = 0
	_idle_time = 0.0
	_last = 9.0
	_jig = 0.0
	_go_stuck()


func _go_stuck() -> void:
	var other: Array[int] = []
	for i in (t.spots as Array).size():
		if i != _spot:
			other.append(i)
	_spot = other[_rng.index(other.size())]
	_x0 = paw_x
	_y0 = paw_y
	mode = "slide"
	clock = 0.0
	rock = []


func _step_stuck(s: float) -> void:
	var sx := float(t.spots[_spot][0])
	var sy := float(t.spots[_spot][1])
	clock += STEP
	_last += STEP
	if mode == "slide":
		var k := clampf(clock * s / float(t.slide), 0.0, 1.0)
		paw_x = _lerp(_x0, sx, _smooth(k))
		paw_y = _lerp(_y0, sy, _smooth(k))
		pull = 0.5
		good = false
		gold = false
		stuck = false
		if k >= 1.0:
			mode = "stuck"
			clock = 0.0
			shakes = 0
			_idle_time = 0.0
			_way = 0
			_low = ring_x
			_high = ring_x
			stuck = true
			rock = [sx, sy]
			emit("stuck")
		return
	pull = 0.9
	_idle_time += STEP
	var swing := 0
	if holding:
		_low = minf(_low, ring_x)
		_high = maxf(_high, ring_x)
		var amp := float(t.amp) / float(d.reach)  # argola maior: sacudida mais curta já vale
		if _way != 1 and ring_x - _low >= amp:
			swing = 1
		elif _way != -1 and _high - ring_x >= amp:
			swing = -1
		if swing != 0:
			_low = ring_x
			_high = ring_x
	else:
		_low = ring_x
		_high = ring_x
		_way = 0
	if swing != 0:
		_way = swing
		shakes += 1
		_idle_time = 0.0
		gold = _last <= float(t.fast)
		_last = 0.0
		_jig = swing * 13.0
		_add_tire(1.0 / (float(t.shakes) * float(t.sticks)) * (1.15 if gold else 1.0))
		emit("shake", {"n": shakes, "of": int(t.shakes)})
	_jig = move_toward(_jig, 0.0, 90.0 * STEP)
	paw_x = sx + _jig
	paw_y = sy
	good = _idle_time < 0.3
	idle = _idle_time > float(t.idle)
	if shakes >= int(t.shakes):
		emit("unstuck")
		_left -= 1
		stuck = false
		_go_stuck()
	elif clock > float(t.limit):
		clock = 0.0
		shakes = maxi(0, shakes - 3)
		_add_tire(-float(t.dig))
		emit("dig")


## Mentira: mostra para onde vai pular; com "?" ele está mentindo (vai para o outro lado, ou nem vai).
func _step_fake(s: float) -> void:
	clock += STEP * s
	dark = bool(t.get("dark", false))
	if mode == "stay":
		pull = 0.3
		crouch = 0.0
		lean = 0.0
		_paw_toward(float(t.spots[_spot]), float(t.low[_spot]), 260.0 * STEP)
		if clock >= _dur:
			_lie = false if _run >= 2 else (true if _run <= -2 else _rng.next() < float(t.fake))
			_run = maxi(1, _run + 1) if _lie else mini(-1, _run - 1)
			if _spot == 1:
				_show = 0 if _rng.next() < 0.5 else 2
				_to = 2 - _show if _lie else _show
			else:
				_show = 1
				_to = _spot if _lie else 1
			ghosts = [{"x": float(t.spots[_show]), "y": float(t.low[_show]), "fake": _lie}]
			mode = "crouch"
			clock = 0.0
	elif mode == "crouch":
		var need := float(t.crouch) * float(d.warn)
		crouch = clampf(clock / need, 0.0, 1.0)
		pull = 0.6
		lean = signf(float(t.spots[_show]) - float(t.spots[_spot])) * crouch
		if clock >= need:
			_from = _spot
			clock = 0.0
			crouch = 0.0
			lean = 0.0
			ghosts = []
			if _to == _spot:
				mode = "stay"
				_dur = _rng.span(t.stay) * 0.6
				emit("hehe")
			else:
				mode = "hop"
				emit("hop", {"to": float(t.spots[_to]), "lie": _lie})
	else:
		var k := clampf(clock / float(t.hop), 0.0, 1.0)
		paw_x = _lerp(float(t.spots[_from]), float(t.spots[_to]), _smooth(k))
		paw_y = _lerp(float(t.low[_from]), float(t.low[_to]), _smooth(k)) - float(t.height) * sin(PI * k)
		pull = 1.0
		if k >= 1.0:
			_spot = _to
			clock = 0.0
			mode = "stay"
			_dur = _rng.span(t.stay)
			emit("land")


## Roda: nada em círculo, freia e inverte; no fim a roda respira (redemoinho).
func _step_orbit(s: float) -> void:
	var omega := float(t.tps) * PI * 2.0 * s
	clock += STEP * s
	_v = move_toward(_v, _dir, 2.0 * STEP / float(t.brake))
	_angle += omega * _v * STEP
	var want := 1.0
	var wobble: Variant = t.get("wobble")
	if wobble is Array:
		want = _lerp(float(wobble[1]), float(wobble[0]), 0.5 - 0.5 * cos(clock * PI * 2.0 / float(wobble[2])))
	_size = move_toward(_size, want, STEP / float(t.grow))
	_paw_toward(cos(_angle) * float(t.rx) * _size, sin(_angle) * float(t.ry) * _size, 520.0 * STEP)
	rx = float(t.rx) * _size
	ry = float(t.ry) * _size
	spin = int(_dir)
	pull = 0.6
	_turned += absf(omega * _v * STEP) / (PI * 2.0)
	if _turned >= _turn_next:
		_turned = 0.0
		_turn_next = _rng.span(t.turns)
		_dir = -_dir
		emit("turn", {"spin": int(_dir)})


## Choque: anda devagar, acende as faíscas no ritmo e dá o choque (solte na hora).
func _step_shock(s: float) -> void:
	clock += STEP * (minf(s, 1.0) if mode == "charge" else s)  # as faíscas contam no mesmo ritmo em qualquer velocidade
	if mode != "shock":
		_step_sweep(s)
	var beat := float(t.beat) * float(d.warn)
	if mode == "calm":
		if clock >= _dur:
			mode = "charge"
			clock = 0.0
			charge = {"n": 2 if _again else _rng.whole(t.beats), "lit": 1, "k": 0.0}
			emit("spark", {"n": 1})
			if int(charge.n) == 1:
				_set_danger(1)
	elif mode == "charge":
		charge.k = clampf(clock / beat, 0.0, 1.0)
		pull = 0.8
		if clock >= beat:
			clock = 0.0
			if int(charge.lit) < int(charge.n):
				charge.lit += 1
				emit("spark", {"n": int(charge.lit)})
				if int(charge.lit) == int(charge.n):
					_set_danger(1)
			else:
				mode = "shock"
				_set_danger(2)
				emit("shock")
	else:
		pull = 1.0
		if clock >= float(t.shock):
			_set_danger(0)
			charge = {}
			mode = "calm"
			clock = 0.0
			_again = not _again and _rng.next() < float(t.twice)
			_dur = float(t.gap) if _again else _rng.span(t.calm)


# --- Contas --------------------------------------------------------------------------------------------------------

func _paw_toward(x: float, y: float, step_by: float) -> void:
	var dx := x - paw_x
	var dy := y - paw_y
	var gap := _hypot(dx, dy)
	if gap <= step_by or gap == 0.0:
		paw_x = x
		paw_y = y
	else:
		paw_x += dx / gap * step_by
		paw_y += dy / gap * step_by


static func _hypot(x: float, y: float) -> float:
	return sqrt(x * x + y * y)


static func _lerp(a: float, b: float, k: float) -> float:
	return a + (b - a) * k


static func _smooth(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)
