class_name LakeCall
extends RefCounted
## Motor puro da LAGOA VIVA (docs/plans/pesca_v2/10_LAGOA_VIVA_NO_JOGO.md): a parte de antes da briga. Passo fixo de
## 1/60 s e sorteio com semente. A isca é da pessoa o tempo todo: empurrou o joystick, ela anda; soltou, ela para macia.
## Os peixes nadam soltos e reagem. Perto de um que gosta da isca aparece a dança dele: um caminho na água com a patinha
## dourada. Levou a isca até o fim, ele morde (azul: toque). No meio ele pode encarar (vermelho: solte).
## Mundo em u: x de 0 a 360, y para baixo com 0 na superfície. A tela só lê o estado, chama press/stick/release/tap e
## consome `events`. Cópia fiel de `tools/lab_briga/lago.js` (o teste `lake_port_test` compara os dois); números em
## `data/lake_fishing.json`, seção `call`.

const STEP := 1.0 / 60.0
const BANDS := ["raso", "meio", "fundo"]


## Um peixe na água. `front` = gosta da isca que está na linha (os outros são vultos).
class Fish:
	extends RefCounted
	var id := ""
	var band := "raso"
	var front := false
	var plan := -1  ## linha dele no plano da pescaria
	var keep := false  ## garantido: não vai embora
	var x := 0.0
	var y := 0.0
	var px := 0.0
	var py := 0.0
	var vx := 0.0
	var vy := 0.0
	var hx := 0.0  ## casa
	var hy := 0.0
	var tx := 0.0  ## para onde passeia
	var ty := 0.0
	var next := 0.0
	var face := 1
	var turn := 0.0
	var mood := "swim"  ## swim | look | dance | dodge | stare | scared | leave | exit | enter
	var mood_left := 0.0
	var rest := 0.0
	var dodge_rest := 0.0
	var sway := 0.0  ## cada um nada no seu ritmo
	var stay := 0.0
	var away := 0.0  ## lado (leave, exit) ou ângulo (dodge)
	var rock := false
	var rock_x := 0.0
	var rock_y := 0.0


## Uma dança em andamento: o caminho e a patinha que anda nele.
class Dance:
	extends RefCounted
	var i := 0
	var id := ""
	var xs := PackedFloat64Array()
	var ys := PackedFloat64Array()
	var lens := PackedFloat64Array()
	var total := 0.0
	var stops: Array = []  ## [[onde no caminho, segundos]]
	var stare: Array = []  ## onde ele encara
	var s := 0.0  ## quanto a patinha já andou
	var paw_x := 0.0
	var paw_y := 0.0
	var paw_px := 0.0
	var paw_py := 0.0
	var wait := 0.0
	var wait_dur := 0.0
	var lead := 0.0
	var danger := 0  ## 0 nada, 1 aviso, 2 encarando (solte)
	var phase_left := 0.0
	var phase_dur := 0.0
	var age := 0.0
	var warn_at := -9.0
	var armed := false
	var red_hold := 0.0
	var on_now := false
	var near_now := false
	var on := 0.0
	var moving := 0.0
	var far := 0.0
	var idle := 0.0
	var scares := 0
	var tail := -88.0
	var back_x := 0.0
	var back_y := 0.0


var base: Dictionary
var defs: Dictionary  ## fichas dos peixes (`dance.fish`)
var d: Dictionary  ## dificuldade já com a ajuda da vez
var diff := 1.0
var help := ""
var bait_id := "bait_worm"
var state := "lake"  ## lake | hooked
var phase := "air"  ## air (fora da água) | water (passeando) | call (dançando) | bite (azul: toque)
var phase_left := 0.0
var phase_dur := 0.0
var time := 0.0
var events: Array = []
var holding := false
var reeling := false
var arrived := false

var bait_x := 0.0
var bait_y := 0.0
var bait_px := 0.0
var bait_py := 0.0
var vel_x := 0.0
var vel_y := 0.0
var target_x := 0.0
var target_y := 0.0

var fish: Array[Fish] = []
var rocks: Array[Vector2] = []
var prizes: Array = []  ## {x, y, got}
var dance: Dance  ## null = ninguém dançando
var hooked := -1  ## quem mordeu (índice em `fish`)
var clean := false  ## dança limpa: a briga começa com meia patinha do Tiro
var perfect_hook := false

var calls := 0
var lost := 0
var scares := 0
var red_ok := 0
var spat := 0
var on_time := 0.0
var dance_time := 0.0

var _rng: LakeRng
var _bait_band: Dictionary
var _queues := {}
var _push_x := 0.0
var _push_y := 0.0
var _push_m := 0.0
var _stick_x := 0.0
var _stick_y := 0.0
var _glide_y := 0.0
var _dip := false
var _tapped := false
var _travel := 0.0
var _sink := 0.0
var _reel_v := 0.0
var _near_for := 0.0
var _near_id := -1
var _rest_call := 0.0
var _bite_at := -9.0


## `opts`: {seed, bait, diff (0 a 2), help, stock: {fish: {faixa: [{id, plan, keep}]}, queue: {faixa: [...]}, prizes: [{x, y}]}}.
func _init(opts: Dictionary) -> void:
	var data := LakeFishing.data()
	base = data.call.base
	defs = data.call.fish
	_bait_band = data.bait_band
	diff = float(opts.get("diff", 1.0))
	set_help(str(opts.get("help", "")))
	_rng = LakeRng.new(int(opts.get("seed", 1)) * 3571 + 17)
	bait_id = str(opts.get("bait", "bait_worm"))
	bait_x = float(base.rest.x)
	bait_y = float(base.rest.y)
	bait_px = bait_x
	bait_py = bait_y
	target_x = bait_x
	target_y = bait_y
	var stock: Dictionary = opts.get("stock", {})
	for name: String in BANDS:
		_queues[name] = (stock.get("queue", {}).get(name, []) as Array).duplicate()
	for name: String in BANDS:
		_place(name, stock.get("fish", {}).get(name, []), name == band())
	for prize: Dictionary in stock.get("prizes", []):
		prizes.append({"x": float(prize.x), "y": float(prize.y), "got": false})


## A ajuda da vez mexe só nos números dela.
func set_help(id: String) -> void:
	var h := LakeRng.help_for(id, "lake")
	help = id
	d = LakeRng.mix(LakeFishing.data().call.diff, diff)
	d.pace *= float(h.get("pace", 1.0))
	d.tolerance *= float(h.get("tolerance", 1.0))
	d.warn *= float(h.get("warn", 1.0))
	d.bite *= float(h.get("bite", 1.0))
	d.assist += float(h.get("assist", 0.0))
	d["lost"] = float(h.get("lost", 1.0))
	d["perfect"] = float(base.perfect) * float(h.get("perfect", 1.0))


func band() -> String:
	return str(_bait_band.get(bait_id, "raso"))


func top() -> float:
	return float(base.bands[band()][0])


func bottom() -> float:
	return float(base.bands[band()][1])


func danger() -> int:
	return dance.danger if dance != null else 0


func emit(type: String, extra: Dictionary = {}) -> void:
	var event := {"type": type}
	event.merge(extra)
	events.append(event)


# --- Peixes na água ------------------------------------------------------------------------------------------------

func _add(id: String, name: String, x: float, y: float, front: bool) -> Fish:
	var one := Fish.new()
	one.id = id
	one.band = name
	one.front = front
	one.x = x
	one.y = y
	one.px = x
	one.py = y
	one.hx = x
	one.hy = y
	one.tx = x
	one.ty = y
	one.next = _rng.between(0.5, 3.0)
	one.face = 1 if _rng.next() < 0.5 else -1
	one.sway = _rng.next() * 6.0
	return one


## Põe os peixes de uma faixa, um de cada lado e bem separados.
func _place(name: String, picks: Array, front: bool) -> void:
	var low := float(base.bands[name][0])
	var high := float(base.bands[name][1])
	var rows: Array = [0.45] if picks.size() == 1 else ([0.3, 0.76] if picks.size() == 2 else [0.2, 0.52, 0.84])
	var flip := _rng.next() < 0.5
	for i in picks.size():
		var who: Dictionary = picks[i]
		var id := str(who.id)
		var side := 1.0 if (i % 2 == 0) != flip else -1.0
		var one := _add(id, name, side * _rng.between(52.0, 92.0) + 180.0, low + (high - low) * float(rows[i]), front)
		fish.append(one)
		one.plan = int(who.get("plan", -1))
		one.keep = bool(who.get("keep", false))
		one.stay = _rng.between(14.0, 24.0) if not (_queues[name] as Array).is_empty() else 0.0
		if id == "fish_cascudo":
			one.rock = true
			one.rock_x = clampf(one.x, 130.0, 230.0)
			one.rock_y = clampf(one.y + 34.0, low + 74.0, high - 72.0)
			one.hx = one.rock_x
			one.y = one.rock_y - 34.0
			one.hy = one.y
			one.py = one.y
			rocks.append(Vector2(one.rock_x, one.rock_y))


## Troca a isca: a linha sobe se estiver na água e quem gosta da nova vem para a frente.
func set_bait(id: String) -> void:
	holding = false
	if not _bait_band.has(id) or id == bait_id:
		return
	bait_id = id
	for one in fish:
		one.front = one.band == band()
		one.mood = "swim"
	if phase != "air":
		reel()
	emit("bait", {"id": id})


## Recolhe a linha, rápido e macio. Encostar o dedo no meio pega a isca de volta.
func reel() -> void:
	_drop_call()
	if phase != "air":
		phase = "water"
	reeling = true
	_reel_v = 0.0
	arrived = false
	_sink = 0.0
	_glide_y = 0.0
	holding = false
	emit("reel")


## Solta o dedo sem nenhum efeito (o toque era de outra coisa).
func drop() -> void:
	_push_x = 0.0
	_push_y = 0.0
	_push_m = 0.0
	holding = false
	_glide_y = 0.0


# --- Entradas ------------------------------------------------------------------------------------------------------

## Encostou o dedo. No azul é o toque que fisga (devolve verdadeiro).
func press() -> bool:
	if state != "lake":
		return false
	if phase == "bite":
		holding = true
		return tap()
	if holding:
		return false
	holding = true
	reeling = false
	_glide_y = 0.0
	_travel = 0.0
	_sink = 0.0
	target_x = bait_x
	target_y = bait_y
	_push_x = 0.0
	_push_y = 0.0
	_push_m = 0.0
	return false


## Joystick: para onde e quanto (-1 a 1 em cada eixo; no máximo 1 de comprimento).
func stick(x: float, y: float) -> void:
	if not holding or phase == "bite":
		return
	var m := _hypot(x, y)
	var k := 1.0 / m if m > 1.0 else 1.0
	_push_x = x * k
	_push_y = y * k
	_push_m = minf(1.0, m)
	_travel = maxf(_travel, _push_m * 40.0)


func release() -> void:
	if not holding:
		return
	holding = false
	_push_x = 0.0
	_push_y = 0.0
	_push_m = 0.0
	if dance != null and dance.danger > 0:
		if dance.armed:
			dance.armed = false
			red_ok += 1
			emit("letgo")
		_glide_y = 0.0
		return
	_tapped = _travel < 10.0
	if phase == "air" and _tapped:  # só encostou: a isca desce sozinha
		_glide_y = float(base.tap_dip)
		_dip = true


func tap() -> bool:
	if state != "lake" or phase != "bite":
		return false
	state = "hooked"
	hooked = dance.i
	var on := dance.on / maxf(0.1, dance.moving) if dance_time > 0.0 else 0.0
	clean = dance.scares == 0 and on >= float(base.good)
	perfect_hook = time - _bite_at <= float(d.perfect)
	emit("hooked", {"i": hooked, "id": fish[hooked].id, "perfect": perfect_hook, "clean": clean})
	return true


## Tocar num peixe: ele vira e encara.
func poke(x: float, y: float) -> bool:
	var best := -1
	var near := 52.0
	for i in fish.size():
		var gap := _hypot(fish[i].x - x, fish[i].y - y)
		if fish[i].front and gap < near:
			near = gap
			best = i
	if best < 0 or (dance != null and dance.i == best):
		return false
	fish[best].mood = "stare"
	fish[best].mood_left = 1.0
	emit("stare", {"i": best})
	return true


## A linha tem fim: perto dele a isca vai ficando pesada.
func _bound() -> void:
	var margin := float(base.margin)
	target_x = clampf(target_x, margin, 360.0 - margin)
	target_y = clampf(target_y, -110.0, float(base.line[band()]) + 14.0)


# --- Um passo ------------------------------------------------------------------------------------------------------

func step() -> void:
	if state != "lake":
		return
	time += STEP
	_steer()
	_move_bait()
	_swim_all()
	if phase == "call":
		_step_dance()
	elif phase == "bite":
		phase_left -= STEP
		if phase_left <= 0.0:
			_spit()
	elif phase == "water":
		_notice()
	for prize: Dictionary in prizes:
		if not prize.got and _hypot(prize.x - bait_x, prize.y - bait_y - 18.0) < float(base.prize_reach):
			prize.got = true
			emit("prize", {"x": prize.x, "y": prize.y, "n": prizes.find(prize)})


## O empurrão do joystick vira velocidade da isca. Na dança, quem empurra mais ou menos para a patinha é ajudado a
## ficar no caminho.
func _steer() -> void:
	var cfg: Dictionary = base.stick
	var dead := float(cfg.dead)
	var on := holding and _push_m > dead and phase != "bite" and not (dance != null and dance.danger == 2)
	var wx := 0.0
	var wy := 0.0
	if on:
		var k := pow((_push_m - dead) / (1.0 - dead), float(cfg.curve))
		var fast := float(cfg.free)
		var brake := 1.0
		if dance != null:
			fast = clampf(float(defs[dance.id].pace) * float(d.pace) * float(cfg.call), float(cfg.call_min), float(cfg.call_max))
			brake = float(cfg.warned) if dance.danger == 1 else (float(cfg.waiting) if dance.wait > 0.0 else 1.0)
		var speed := fast * k * brake
		wx = _push_x / _push_m * speed
		wy = _push_y / _push_m * speed
		if dance != null and dance.lead <= 0.0:
			var q := _point(minf(dance.total, dance.s + 14.0))
			var ex := q[0] - target_x
			var ey := q[1] - float(base.hang) - target_y
			var gap := _hypot(ex, ey)
			if gap > 1.0:
				var reach := speed * gap
				var cosine := (wx * ex + wy * ey) / (reach if reach != 0.0 else 1.0)
				var aid := float(d.assist) * clampf((cosine - 0.1) / 0.5, 0.0, 1.0)
				var go := minf(speed, gap * 7.0)
				wx = _lerp(wx, ex / gap * go, aid)
				wy = _lerp(wy, ey / gap * go, aid)
	var ease := 1.0 - exp(-STEP / (float(cfg.ease) if on else float(cfg.stop)))
	_stick_x += (wx - _stick_x) * ease
	_stick_y += (wy - _stick_y) * ease
	if absf(_stick_x) + absf(_stick_y) > 0.5 and not (dance != null and dance.danger == 2):
		target_x += _stick_x * STEP
		target_y += _stick_y * STEP
		_bound()
	elif not on:
		_stick_x = 0.0
		_stick_y = 0.0


func _move_bait() -> void:
	var frozen := danger() == 2 or phase == "bite"
	var rest_x := float(base.rest.x)
	var rest_y := float(base.rest.y)
	if reeling:
		var left := target_y - rest_y
		_reel_v = minf(float(base.reel), _reel_v + 5200.0 * STEP)
		target_y -= minf(left, _clamp(left * 8.0, 40.0, _reel_v) * STEP)
		target_x = _lerp(target_x, rest_x, 0.07)
		if left < 1.0:
			reeling = false
			target_x = rest_x
			target_y = rest_y
	elif not holding and not frozen:
		target_y += _glide_y * STEP
		_glide_y *= exp(-STEP / (0.6 if _dip else float(base.glide)))
		if phase == "air" and target_y < -4.0 and absf(_glide_y) < 40.0:
			target_x = _lerp(target_x, rest_x, 0.1)
			target_y = _lerp(target_y, rest_y, 0.1)
		# Na água, antes de chegar na faixa, a isca desce pelo próprio peso.
		var goal := (top() + bottom()) / 2.0 - 30.0 if _tapped else top() + 70.0
		var fall := float(base.sink[band()])
		if phase == "water" and not arrived and target_y < goal and _glide_y < fall:
			_sink = minf(fall, maxf(_sink, _glide_y) + float(base.sink_up) * STEP)
			target_y += (_sink * clampf((goal - target_y) / (fall * 0.42), 0.1, 1.0) - maxf(0.0, _glide_y)) * STEP
		if phase == "water" and not arrived and goal - target_y < 6.0 and absf(_glide_y) < 60.0:
			arrived = true
	else:
		_dip = false
	if target_y >= top() + 8.0 and holding:
		arrived = true
	if phase == "water" and arrived and target_y < top() - 90.0:
		arrived = false
	_bound()
	bait_px = bait_x
	bait_py = bait_y
	var w := float(base.spring)
	var damp := float(base.damp)
	var ax := w * w * (target_x - bait_x) - 2.0 * damp * w * vel_x
	var ay := w * w * (target_y - bait_y) - 2.0 * damp * w * vel_y
	vel_x += ax * STEP
	vel_y += ay * STEP
	bait_x += vel_x * STEP
	bait_y += vel_y * STEP
	if bait_py < 0.0 and bait_y >= 0.0:
		if phase == "air":
			phase = "water"
		_dip = false
		if _glide_y > 160.0:
			_glide_y = minf(_glide_y, 520.0)
		emit("plop", {"x": bait_x, "v": vel_y})
	elif bait_py >= 0.0 and bait_y < 0.0:
		if phase == "water":
			phase = "air"
		arrived = false
		emit("out", {"x": bait_x})


# --- Peixes nadando e reagindo -------------------------------------------------------------------------------------

## Quem está longe da isca há um tempo vai embora pela borda e o próximo da fila entra pelo outro lado.
func _turnover(one: Fish, i: int, gap: float) -> void:
	if one.mood == "exit":
		if one.x > -76.0 and one.x < 436.0:
			return
		var next: Dictionary = (_queues[band()] as Array).pop_front()
		var side := one.away
		var fresh := _add(str(next.id), one.band, 430.0 if side < 0.0 else -70.0, one.hy, true)
		fresh.hx = one.hx
		fresh.plan = int(next.get("plan", -1))
		fresh.keep = bool(next.get("keep", false))
		fresh.stay = _rng.between(14.0, 24.0)
		fresh.mood = "enter"
		fresh.face = -1 if side < 0.0 else 1
		fish[i] = fresh
		emit("enter", {"i": i, "id": fresh.id})
		return
	if one.keep or one.rock or (_queues[band()] as Array).is_empty() or dance != null or one.mood != "swim" or gap < 200.0:
		return
	one.stay -= STEP
	if one.stay <= 0.0 and not fish.any(func(other: Fish) -> bool: return other.mood == "exit" or other.mood == "enter"):
		one.mood = "exit"
		one.away = -1.0 if one.x < 180.0 else 1.0


func _swim_all() -> void:
	var fast := _hypot(vel_x, vel_y)
	var wet := bait_y > 0.0
	var see := float(base.see)
	var apart := float(base.apart)
	for i in fish.size():
		var one := fish[i]
		var def: Dictionary = defs[one.id]
		var cruise := float(def.cruise)
		one.px = one.x
		one.py = one.y
		one.mood_left = maxf(0.0, one.mood_left - STEP)
		one.rest = maxf(0.0, one.rest - STEP)
		one.dodge_rest = maxf(0.0, one.dodge_rest - STEP)
		var gx := 0.0
		var gy := 0.0
		var speed := cruise * (1.0 if one.front else 0.7)
		var pull := 2.4
		var face_to := 0
		var dx := bait_x - one.x
		var dy := bait_y + 14.0 - one.y
		var gap := _hypot(dx, dy)
		if dance != null and dance.i == i:
			# O que está dançando vem atrás da isca, cada vez mais perto.
			var s := _side(one.x - bait_x)
			var behind := _lerp(88.0, 66.0, dance.s / dance.total)
			if gap >= 46.0:
				dance.tail = minf(dance.s - behind, dance.tail + 420.0 * STEP)
			if dance.tail < dance.s - behind - 60.0:
				dance.tail = dance.s - behind - 60.0
			# Arco percorrido por ele: faz a mesma dança, um pouco atrás.
			var ahead := minf(0.0, dance.tail)
			var p := _point(dance.tail) if dance.tail > 0.0 else PackedFloat64Array([dance.xs[0] - dance.back_x * ahead, dance.ys[0] - dance.back_y * ahead])
			if one.mood == "scared":
				gx = s * 320.0
				gy = 30.0
				speed = 320.0
				pull = 9.0
				if one.mood_left <= 0.0:
					one.mood = "dance"
			elif phase == "bite":
				gx = (bait_x + s * 6.0 - one.x) * 9.0
				gy = (bait_y + 14.0 - one.y) * 9.0
				speed = 420.0
				pull = 14.0
				face_to = int(-s)
			else:
				gx = (p[0] - one.x) * 6.0
				gy = (p[1] - one.y) * 6.0
				speed = 380.0
				pull = 9.0
				face_to = int(signf(bait_x - one.x)) if absf(bait_x - one.x) > 10.0 else 0
				if dance.danger == 2:
					gx = 0.0
					gy = 0.0
					pull = 12.0
		elif one.mood == "exit":
			gx = one.away * 150.0
			speed = 150.0
			pull = 4.0
		elif one.mood == "enter":
			gx = (one.hx - one.x) * 3.0
			gy = (one.hy - one.y) * 2.0
			speed = 130.0
			pull = 5.0
			if absf(one.hx - one.x) < 24.0:
				one.mood = "swim"
		elif one.front and wet and one.mood != "dodge" and fast > float(base.dodge_speed) and gap < float(base.dodge) and one.dodge_rest <= 0.0:
			one.mood = "dodge"
			one.mood_left = 0.36
			one.dodge_rest = 1.4
			one.away = atan2(-dy, -dx)
			emit("dodge", {"i": i})
		elif one.mood == "dodge":
			gx = cos(one.away) * 250.0
			gy = sin(one.away) * 150.0
			speed = 250.0
			pull = 10.0
			if one.mood_left <= 0.0:
				if _rng.next() < 0.4:
					one.mood = "stare"
					one.mood_left = 0.8
					emit("stare", {"i": i})
				else:
					one.mood = "swim"
		elif one.mood == "stare":
			pull = 8.0
			if one.mood_left <= 0.0:
				one.mood = "swim"
		elif one.mood == "leave":
			gx = one.away * 210.0
			gy = -20.0
			speed = 210.0
			pull = 4.0
			if one.mood_left <= 0.0:
				one.mood = "swim"
		elif one.front and wet and gap < see and dance == null and one.rest <= 0.0:
			# Curioso: vira para a isca e chega mais perto, com respeito.
			if one.mood != "look":
				one.mood = "look"
				emit("look", {"i": i})
			var s := _side(one.x - bait_x)
			gx = (bait_x + s * 82.0 - one.x) * 0.9
			gy = (bait_y + 14.0 - one.y) * 0.9
			speed = cruise * 1.5
			face_to = int(signf(dx))
		else:
			if one.mood == "look":
				one.mood = "swim"
			one.next -= STEP
			if one.next <= 0.0 or _hypot(one.tx - one.x, one.ty - one.y) < 14.0:
				one.next = _rng.between(3.0, 6.5)
				var near := 46.0 if one.rock else 130.0
				one.tx = clampf(one.hx + _rng.between(-near, near) * (1.0 if one.front else 1.2), 46.0, 314.0)
				one.ty = one.hy + _rng.between(-26.0, 26.0)
				if not one.rock and absf(one.tx - one.x) < 60.0:
					one.tx = clampf(one.x + (120.0 if one.x < 180.0 else -120.0), 46.0, 314.0)
			var tx := one.tx - one.x
			var ty := one.ty - one.y
			var l := maxf(1.0, _hypot(tx, ty))
			var w := time + one.sway
			var swim := str(def.swim)
			if swim == "dart":  # arranca e desliza
				var burst := maxf(0.0, sin(w * 2.6))
				speed *= 0.45 + 1.7 * burst * burst * burst
				pull = 5.0
			elif swim == "lurk":  # fica de tocaia e dispara
				speed *= 0.14 if one.next > 2.4 else 2.2
				pull = 2.0 if one.next > 2.4 else 6.0
			gx = tx / l * speed
			gy = ty / l * speed * 0.7
			if swim == "snake":
				gy += cos(w * 2.1) * 26.0
			elif swim == "weave":
				gy += cos(w * 1.1) * 10.0
			if one.front and dance != null:  # abre espaço: ninguém fica em cima do caminho
				var near := 1e9
				var bx := 0.0
				var by := 0.0
				for k in range(0, dance.xs.size(), 6):
					var q := _hypot(dance.xs[k] - one.x, (dance.ys[k] - one.y) * 1.3)
					if q < near:
						near = q
						bx = dance.xs[k]
						by = dance.ys[k]
				if near < 92.0:
					var l2 := maxf(12.0, _hypot(one.x - bx, one.y - by))
					var out := -1.0 if one.y < (top() + bottom()) / 2.0 else 1.0
					gx += (one.x - bx) / l2 * 80.0
					gy += (one.y - by) / l2 * 70.0 + out * 40.0
					speed = 120.0
					pull = 4.0
		if one.front and not (dance != null and dance.i == i):
			for other in fish:
				if other != one and other.front:
					var ox := one.x - other.x
					var oy := one.y - other.y
					var close := _hypot(ox, oy)
					if close < apart and close > 0.01:
						gx += ox / close * (apart - close) * 1.4
						gy += oy / close * (apart - close) * 1.4
		var length := _hypot(gx, gy)
		var cut := speed / length if length > speed else 1.0
		var ease := 1.0 - exp(-pull * STEP)
		one.vx += (gx * cut - one.vx) * ease
		one.vy += (gy * cut - one.vy) * ease
		one.x += one.vx * STEP
		one.y += one.vy * STEP
		if one.mood != "leave" and one.mood != "exit" and one.mood != "enter":
			one.x = clampf(one.x, 30.0, 330.0)
		one.y = clampf(one.y, float(base.bands[one.band][0]) - 10.0, float(base.bands[one.band][1]) + 14.0)
		var want := face_to
		if want == 0 and absf(one.vx) > 7.0:
			want = int(signf(one.vx))
		if want != 0 and want != one.face:
			one.turn += STEP
			if one.turn > 0.09:
				one.face = want
				one.turn = 0.0
		else:
			one.turn = 0.0
		if one.front and (not (_queues[band()] as Array).is_empty() or one.mood == "exit"):
			_turnover(one, i, gap)


## Quem está perto da isca com calma começa a dançar.
func _notice() -> void:
	_rest_call = maxf(0.0, _rest_call - STEP)
	if _rest_call > 0.0 or reeling or bait_y < top() - 40.0 or _hypot(vel_x, vel_y) > float(base.near_speed):
		_near_for = 0.0
		return
	var best := -1
	var near := float(base.near)
	for i in fish.size():
		var one := fish[i]
		if not one.front or one.rest > 0.0 or one.mood in ["dodge", "leave", "exit", "enter"]:
			continue
		var gap := _hypot(one.x - bait_x, one.y - bait_y - 14.0)
		if gap < near:
			near = gap
			best = i
	if best < 0:
		_near_for = 0.0
		return
	if best != _near_id:
		_near_id = best
		_near_for = 0.0
	_near_for += STEP
	if _near_for >= float(base.near_time):
		_begin(best)


# --- A dança -------------------------------------------------------------------------------------------------------

func _begin(i: int) -> void:
	var one := fish[i]
	var def: Dictionary = defs[one.id]
	dance = _dance_path(one.id, clampf(bait_x, 30.0, 330.0), bait_y + float(base.hang), one)
	dance.i = i
	dance.id = one.id
	var stare: Array = (def.stare as Array).duplicate()
	if float(d.stares) >= 0.5:
		stare.append(0.25 if not stare.is_empty() else 0.5)
	stare.sort()
	for k: float in stare:
		dance.stare.append(k * dance.total)
	dance.lead = float(base.lead)
	dance.paw_x = dance.xs[0]
	dance.paw_y = dance.ys[0]
	dance.paw_px = dance.paw_x
	dance.paw_py = dance.paw_y
	var a := _point(0.0)
	var b := _point(minf(36.0, dance.total))
	var l := maxf(1.0, _hypot(b[0] - a[0], b[1] - a[1]))
	dance.back_x = (a[0] - b[0]) / l
	dance.back_y = (a[1] - b[1]) / l * 0.6
	one.mood = "dance"
	one.mood_left = 0.0
	phase = "call"
	_near_for = 0.0
	calls += 1
	emit("call", {"i": i, "id": one.id})


## Ponto do caminho a `s` u do começo: [x, y].
func _point(s: float) -> PackedFloat64Array:
	var last := dance.lens.size() - 1
	var i := clampi(dance.lens.bsearch(s), 1, last)
	var a := dance.lens[i - 1]
	var b := dance.lens[i]
	var k := clampf((s - a) / (b - a), 0.0, 1.0) if b > a else 0.0
	return PackedFloat64Array([_lerp(dance.xs[i - 1], dance.xs[i], k), _lerp(dance.ys[i - 1], dance.ys[i], k)])


func _step_dance() -> void:
	var c := dance
	var one := fish[c.i]
	var reach := float(base.tolerance) * float(d.tolerance)
	var gap := _hypot(bait_x - c.paw_x, bait_y + float(base.hang) - c.paw_y)
	c.age += STEP
	c.paw_px = c.paw_x
	c.paw_py = c.paw_y
	if c.danger > 0:
		c.phase_left -= STEP
		if c.danger == 2 and holding:
			c.red_hold += STEP
			if c.red_hold > float(base.red_tolerance):
				_scare()
				return
		if c.phase_left <= 0.0:
			if c.danger == 1:
				c.danger = 2
				c.age = 0.0
				c.red_hold = 0.0
				c.phase_left = _rng.span(base.look)
				c.phase_dur = c.phase_left
				emit("red")
			else:
				c.danger = 0
				c.armed = false
				emit("safe")
		return
	if one.mood == "scared":
		return
	c.on_now = gap < reach
	c.near_now = gap < reach * float(base.slow_at)
	if c.lead > 0.0:  # o caminho aparece antes de a patinha andar
		c.lead -= STEP
		return
	dance_time += STEP
	if c.near_now:
		on_time += STEP
	if c.wait > 0.0:
		if c.on_now:
			c.wait -= STEP
		if c.wait <= 0.0:
			emit("go")
	else:
		c.moving += STEP
		if c.near_now:
			c.on += STEP
		var pace := float(defs[c.id].pace) * float(d.pace) * (1.0 if c.on_now else (0.4 if c.near_now else 0.0))
		var before := c.s
		c.s = minf(c.total, c.s + pace * STEP)
		if not c.stops.is_empty() and c.s >= float(c.stops[0][0]):
			var stop: Array = c.stops.pop_front()
			c.s = maxf(before, float(stop[0]))
			c.wait = float(stop[1])
			c.wait_dur = c.wait
			emit("wait")
		if not c.stare.is_empty() and c.s >= float(c.stare[0]):
			c.stare.pop_front()
			c.danger = 1
			c.warn_at = time
			c.armed = holding
			c.phase_left = float(base.warn) * float(d.warn)
			c.phase_dur = c.phase_left
			emit("warn")
		var p := _point(c.s)
		c.paw_x = p[0]
		c.paw_y = p[1]
		if c.s >= c.total:
			phase = "bite"
			_bite_at = time
			phase_left = float(base.bite) * float(d.bite)
			phase_dur = phase_left
			holding = false
			_glide_y = 0.0
			emit("bite", {"i": c.i, "id": c.id})
			return
	# Foi embora ou esqueceu dele.
	var loose := float(d.lost)
	c.far = c.far + STEP if gap > float(base.lost_at) * loose else 0.0
	c.idle = 0.0 if holding else c.idle + STEP
	if c.far > float(base.lost_time) * loose or c.idle > float(base.idle_time):
		_lose("far")


func _scare() -> void:
	var c := dance
	c.scares += 1
	scares += 1
	c.armed = false
	c.danger = 0
	holding = false
	target_x = bait_x
	target_y = bait_y
	if c.scares >= int(base.patience):
		emit("scare", {"i": c.i, "gone": true})
		_lose("scare")
		return
	fish[c.i].mood = "scared"
	fish[c.i].mood_left = 0.5
	c.s = maxf(0.0, c.s - c.total * float(base.back))
	var p := _point(c.s)
	c.paw_x = p[0]
	c.paw_y = p[1]
	emit("scare", {"i": c.i, "gone": false})


func _spit() -> void:
	spat += 1
	emit("spit", {"i": dance.i})
	_lose("spit")


func _drop_call() -> void:
	if dance != null and fish[dance.i].mood == "dance":
		fish[dance.i].mood = "swim"
	dance = null


func _lose(why: String) -> void:
	var i := dance.i
	var one := fish[i]
	lost += 1
	if why == "scare":
		one.mood = "leave"
		one.away = -1.0 if one.x < 180.0 else 1.0
		one.mood_left = 0.9
		one.rest = 5.0
	else:
		one.mood = "swim"
		one.rest = 1.6 if why == "spit" else 1.2
	dance = null
	phase = "water"
	_rest_call = float(base.again)
	emit("lost", {"why": why, "i": i})


# --- Desenho das danças --------------------------------------------------------------------------------------------

## Caneta do desenho: pontos a partir de (0, 0) e paradas [índice do ponto, segundos].
class Shape:
	extends RefCounted
	var xs := PackedFloat64Array([0.0])
	var ys := PackedFloat64Array([0.0])
	var stops: Array = []
	var side := 1.0

	func stop(wait: float) -> void:
		stops.append([xs.size() - 1, wait])

	func add(x: float, y: float) -> void:
		xs.append(x)
		ys.append(y)

	func line(x: float, y: float) -> void:
		var ax := xs[xs.size() - 1]
		var ay := ys[ys.size() - 1]
		var n := maxi(2, floori(sqrt(x * x + y * y) / 5.0 + 0.5))
		for i in range(1, n + 1):
			add(ax + x * (float(i) / n), ay + y * (float(i) / n))

	func hop(wide: float, high: float) -> void:
		var ax := xs[xs.size() - 1]
		var ay := ys[ys.size() - 1]
		var n := floori((wide + 2.0 * high) / 6.0 + 0.5)
		for i in range(1, n + 1):
			var k := float(i) / n
			add(ax + side * wide * k, ay - high * sin(PI * k))


## Desenho da dança de uma espécie, para o lado `side` e para cima (-1) ou para baixo (1).
static func dance_shape(id: String, side: float, up: float) -> Shape:
	var pen := Shape.new()
	pen.side = side
	match id:
		"fish_lambari":  # pulinhos
			for h in 3:
				pen.hop(56.0, 46.0)
		"fish_tilapia":  # um S, devagar
			for i in range(1, 41):
				var k := i / 40.0
				pen.add(side * 30.0 * sin(k * PI * 2.0), up * 156.0 * k)
		"fish_carp":  # anda e para
			for h in 3:
				var ax := pen.xs[pen.xs.size() - 1]
				var ay := pen.ys[pen.ys.size() - 1]
				for i in range(1, 19):
					var k := i / 18.0
					pen.add(ax + side * 72.0 * k, ay + (-1.0 if h % 2 else 1.0) * 22.0 * sin(PI * k))
				if h < 2:
					pen.stop(0.7)
		"fish_pacu":  # pulos altos
			pen.hop(84.0, 108.0)
			pen.stop(0.3)
			pen.hop(84.0, 108.0)
		"fish_tambaqui":  # para e puxa
			pen.stop(0.6)
			pen.line(side * 96.0, up * 40.0)
			pen.stop(0.6)
			pen.line(side * -30.0, up * 86.0)
			pen.stop(0.6)
			pen.line(side * 96.0, up * 40.0)
		"fish_traira":  # curvas largas, fugindo
			for i in range(1, 111):
				var k := i / 110.0
				pen.add(side * 62.0 * (1.0 - cos(k * PI * 4.0)), up * 176.0 * k)
		"fish_poraque":  # raio
			for h in 5:
				pen.line(side * (-50.0 if h % 2 else 88.0), up * 40.0)
				if h < 4:
					pen.stop(0.16)
		"fish_barrigudinho":  # ondinhas
			for i in range(1, 57):
				var k := i / 56.0
				pen.add(side * 168.0 * k, 15.0 * sin(k * PI * 6.0))
		"fish_cara":  # sai, volta para a planta, sai
			pen.line(side * 78.0, up * 16.0)
			pen.stop(0.5)
			pen.line(side * -56.0, up * 34.0)
			pen.stop(0.5)
			pen.line(side * 96.0, up * 22.0)
		"fish_piau":  # beliscadas
			for h in 5:
				var ax := pen.xs[pen.xs.size() - 1]
				var ay := pen.ys[pen.ys.size() - 1]
				var slope := 8.0 if h % 2 else -8.0
				for i in range(1, 10):
					var k := i / 9.0
					pen.add(ax + side * 40.0 * k, ay + slope - 14.0 * sin(PI * k) - slope * (1.0 - k))
				if h < 4:
					pen.stop(0.3)
		"fish_mandi":  # lágrima: desce, dá a volta e sobe
			for i in range(1, 77):
				var a := i / 76.0 * PI * 2.0
				pen.add(side * 82.0 * sin(a) * sin(a / 2.0), 66.0 * (1.0 - cos(a)))
		"fish_golden":  # estrela
			for i in range(1, 6):
				var a := (i - 1) * PI * 0.8
				var b := i * PI * 0.8
				pen.line(side * 58.0 * sin(b) - side * 58.0 * sin(a), (58.0 - 58.0 * cos(b)) - (58.0 - 58.0 * cos(a)))
		"fish_curimbata":  # varre o chão
			pen.line(side * 128.0, 5.0)
			pen.line(side * -88.0, 7.0)
			pen.line(side * 118.0, 5.0)
		"fish_matrinxa":  # corrida com um laço no meio
			pen.line(side * 92.0, 0.0)
			var ax := pen.xs[pen.xs.size() - 1]
			var ay := pen.ys[pen.ys.size() - 1]
			for i in range(1, 41):
				var a := i / 40.0 * PI * 2.0
				pen.add(ax + side * 40.0 * sin(a), ay - 40.0 * (1.0 - cos(a)))
			pen.line(side * 100.0, 0.0)
		"fish_tucunare":  # drible
			for leg: Array in [[70.0, 26.0], [-44.0, 30.0], [104.0, 26.0], [-58.0, 34.0], [84.0, 30.0]]:
				pen.line(side * float(leg[0]), up * float(leg[1]))
		"fish_aruana":  # caracol
			for i in range(1, 121):
				var k := i / 120.0
				var a := k * PI * 4.4
				var r := 6.0 + 66.0 * k
				pen.add(side * r * sin(a), 6.0 - r * cos(a))
		"fish_pirarara":  # cochila e dispara
			pen.stop(0.9)
			pen.line(side * 116.0, up * 34.0)
			pen.stop(0.9)
			pen.line(side * -84.0, up * 70.0)
			pen.stop(0.9)
			pen.line(side * 92.0, up * 34.0)
		"legend_barriguda":  # ondas lentas
			for i in range(1, 47):
				var k := i / 46.0
				pen.add(side * 132.0 * k, 26.0 * sin(k * PI * 2.0))
			pen.stop(0.6)
			pen.line(side * -96.0, up * 62.0)
			pen.stop(0.6)
			pen.line(side * 118.0, up * 24.0)
		"legend_relampago":  # raio comprido
			for h in 7:
				pen.line(side * (-62.0 if h % 2 else 88.0), up * 28.0)
				if h < 6:
					pen.stop(0.14)
	return pen


## Caminho da dança a partir da isca. Cabe inteiro na faixa e vai para longe do peixe, que assim vem atrás; se faltar
## água, chega um pouco para lá antes.
func _dance_path(id: String, ox: float, oy: float, one: Fish) -> Dance:
	var x0 := 46.0
	var x1 := 314.0
	var y0 := top() + 8.0
	var y1 := bottom() - 6.0
	var side0 := 1.0 if ox < 180.0 else -1.0
	var xs: PackedFloat64Array
	var ys: PackedFloat64Array
	var stops: Array = []
	var dx := 0.0
	var dy := 0.0
	if id in ["fish_cascudo", "fish_pintado", "legend_vovo"]:  # voltas fechadas: entram pelo ponto mais perto
		var eight := id != "fish_cascudo"
		var rx := 96.0 if eight else 84.0
		var ry := 44.0 if eight else 64.0
		var cx := one.rock_x if one.rock else clampf(ox if eight else ox + side0 * 70.0, x0 + rx, x1 - rx)
		var cy := one.rock_y if one.rock else clampf(oy, y0 + ry, y1 - ry)
		var from := 0.0
		var near := 1e9
		for i in 90:
			var a := i / 90.0 * PI * 2.0
			var gap := _hypot(_loop_x(eight, cx, rx, a) - ox, _loop_y(eight, cy, ry, a) - oy)
			if gap < near:
				near = gap
				from = a
		var px := _loop_x(eight, cx, rx, from)
		var py := _loop_y(eight, cy, ry, from)
		var qx := _loop_x(eight, cx, rx, from + 0.05)
		var qy := _loop_y(eight, cy, ry, from + 0.05)
		var dir := 1.0 if (qx - px) * (ox - one.x) + (qy - py) * (oy - one.y) >= 0.0 else -1.0
		for i in 111:
			var a := from + dir * i / 110.0 * PI * 2.0
			xs.append(_loop_x(eight, cx, rx, a) - ox)
			ys.append(_loop_y(eight, cy, ry, a) - oy)
		if id == "legend_vovo":
			stops = [[36, 0.9], [78, 0.9]]
	else:
		var away := signf(ox - one.x) if absf(ox - one.x) > 14.0 else side0
		var best := INF
		for side: float in [side0, -side0]:
			for up: float in ([-1.0] if id in LakeFishing.data().call.flat else [-1.0, 1.0]):
				var shape := dance_shape(id, side, up)
				var a := 0.0
				var b := 0.0
				var c := 0.0
				var e := 0.0
				for i in shape.xs.size():
					a = minf(a, shape.xs[i])
					b = maxf(b, shape.xs[i])
					c = minf(c, shape.ys[i])
					e = maxf(e, shape.ys[i])
				var mx := _clamp(ox, x0 - a, x1 - b) - ox
				var my := _clamp(oy, y0 - c, y1 - e) - oy
				var cost := _hypot(mx, my) + (0.0 if side == away else 44.0) + (0.0 if side == side0 else 8.0) + (0.0 if up < 0.0 else 6.0)
				if cost < best:
					best = cost
					xs = shape.xs
					ys = shape.ys
					stops = shape.stops
					dx = mx
					dy = my
	var out := Dance.new()
	var first_x := ox + dx + xs[0]
	var first_y := oy + dy + ys[0]
	var far := _hypot(first_x - ox, first_y - oy)
	var n := floori(far / 5.0 + 0.5) if far > 6.0 else 0
	for i in n:
		out.xs.append(_lerp(ox, first_x, float(i) / n))
		out.ys.append(_lerp(oy, first_y, float(i) / n))
	for i in xs.size():
		out.xs.append(ox + dx + xs[i])
		out.ys.append(oy + dy + ys[i])
	out.lens.append(0.0)
	for i in range(1, out.xs.size()):
		out.lens.append(out.lens[i - 1] + _hypot(out.xs[i] - out.xs[i - 1], out.ys[i] - out.ys[i - 1]))
	out.total = out.lens[out.lens.size() - 1]
	for stop: Array in stops:
		out.stops.append([maxf(0.5, out.lens[int(stop[0]) + n]), float(stop[1])])
	return out


## Volta fechada: círculo em torno da pedra (cascudo) ou um 8 deitado (pintado e Vovô).
static func _loop_x(eight: bool, cx: float, rx: float, a: float) -> float:
	return cx + rx * (sin(a) if eight else cos(a))


static func _loop_y(eight: bool, cy: float, ry: float, a: float) -> float:
	return cy + ry * (sin(2.0 * a) if eight else sin(a))


static func _hypot(x: float, y: float) -> float:
	return sqrt(x * x + y * y)


static func _lerp(a: float, b: float, k: float) -> float:
	return a + (b - a) * k


## Como no laboratório: se os limites se cruzam, vale o de baixo.
static func _clamp(v: float, low: float, high: float) -> float:
	return minf(high, maxf(low, v))


static func _side(v: float) -> float:
	return 1.0 if v == 0.0 else signf(v)
