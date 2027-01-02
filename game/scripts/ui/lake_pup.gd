class_name LakePup
extends RefCounted
## O Tiro no deque e a vara dele: um boneco só para a lagoa e para a briga, então a passagem de uma para a outra é contínua.
## Dois jeitos: "holder" (a vara descansa na forquilha, atrás e acima dele) e "mouth" (ele morde o cabo e ela sai para a frente).
## Nada aqui decide regra: quem chama diz a pose, a carga da vara e dá os empurrões (`kick`, `hop`).
## O desenho dele nunca é esticado, torcido nem girado: a pose troca inteira, o rabo são oito desenhos e os olhos fecham
## com um desenho próprio. Porte de `tools/lab_briga/tiro.js`. Medidas em u; y para baixo.

## `lip` de cada pose = borda de cima dos dentes: dali para cima o focinho é desenhado por cima da vara, então ela fica
## dentro da boca. Ele e os outros pontos (foot, mouth, tail) vêm da ficha do cachorro (`data/dog_tiro_*.json`).
const SIT_X := 88.0  ## onde ele senta
const PULL_X := 74.0  ## onde ele briga
const DECK := -60.0  ## altura do deque, sobre a água
const POST_X := 27.0
const POST_K := 0.62
const NOTCH := Vector2(15.3, 17.3)  ## onde a vara encosta na forquilha
const HOLD := {"back": 21.0, "a": -56.0, "p": 1.05}
const BITE := {"back": 13.0, "len": 118.0, "p": 1.5}
const STEPS := 26
const HOP := 0.3
const BLINK := 0.12  ## quanto os olhos ficam fechados
## Parado ele não congela: olha para nós, olha a água, olha para cima, cada hora uma coisa.
const IDLE := [{"pose": "wag", "tail": [10.0, 11.0, 2.0], "time": 3.0}, {"pose": "watch", "tail": [3.4, 6.0, 0.0], "time": 2.6},
		{"pose": "curious", "tail": [5.0, 7.0, 0.0], "time": 2.0}]

var surface := 258.0  ## linha d'água na tela
var safe_top := 0.0
var reduced := false

var tip := Vector2(170, 0)  ## ponta da vara: a linha nasce aqui
var x := SIT_X
var pose := "watch"
var hold := "holder"
var rod := "bamboo_rod"
var hop_t := 9.0

var _xv := 0.0
var _hop_h := 10.0
var _tail := 0.0
var _tail_a := 6.0
var _tail_up := 0.0
var _grab := 0.0  ## 0 = na forquilha, 1 = na boca
var _load := 0.0
var _load_v := 0.0
var _clock := 0.0
var _blink := 2.0  ## quanto falta para piscar; abaixo de zero, está de olho fechado
var _shake := 0.0
var _idle_at := 0
var _idle_left := 2.0
var _rest_s := -1.0
var _rest_len := 170.0
var _rest_bend := 50.0
var _pts := PackedVector2Array()
var _back := 21.0
var _len := 170.0
var _thick := 0.5
var _thin := 0.66


func reset(p_hold := "holder", p_pose := "watch") -> void:
	pose = p_pose
	hold = p_hold
	x = PULL_X if hold == "mouth" else SIT_X
	_xv = 0.0
	hop_t = 9.0
	_hop_h = 10.0
	_tail = 0.0
	_tail_a = 6.0
	_tail_up = 0.0
	_grab = 1.0 if hold == "mouth" else 0.0
	_load = 0.0
	_load_v = 0.0
	_blink = 2.0
	_shake = 0.0
	_curve()


## Mudou o tamanho da tela.
func place(p_surface: float, p_safe_top: float) -> void:
	surface = p_surface
	safe_top = p_safe_top
	_rest_s = -1.0
	_curve()


static func _feet(id: String) -> Vector2:
	return LakeArt.anchor("pup_" + id, "foot")


static func _lip(id: String) -> Array:
	return LakeArt.meta("pup_" + id).get("lip", [])


## A boca de cada pose, a partir dos pés.
static func _natural(id: String) -> Vector2:
	return LakeArt.anchor("pup_" + id, "mouth") - _feet(id)


## Mola em passos curtos: anda igual a 60 ou a 30 quadros por segundo.
static func spring(value: float, speed: float, goal: float, stiff: float, damp: float, delta: float) -> Vector2:
	var left := minf(delta, 0.1)
	while left > 1e-6:
		var h := minf(left, 1.0 / 60.0)
		speed += (goal - value) * stiff * h
		speed *= exp(-damp * h)
		value += speed * h
		left -= 1.0 / 60.0
	return Vector2(value, speed)


# --- Movimento ------------------------------------------------------------------------------------------------------

## Um quadro. `w`: {pose, hold, rod, load, x, tail: [ritmo, abano, erguido], shake}.
func update(delta: float, w: Dictionary) -> void:
	var to_pose := str(w.pose)
	var to_hold := str(w.hold)
	rod = str(w.get("rod", rod))
	if reduced:
		hold = to_hold
		pose = to_pose
		x = float(w.get("x", PULL_X if hold == "mouth" else SIT_X))
		_grab = 1.0 if hold == "mouth" else 0.0
		_load = float(w.get("load", 0.0))
		hop_t = 9.0
		_tail = 0.0
		_shake = 0.0
		_blink = 2.0
		_curve()
		return
	pose = to_pose
	if to_hold != hold:
		hold = to_hold
		hop(13.0 if hold == "mouth" else 9.0)
	_grab = move_toward(_grab, 1.0 if hold == "mouth" else 0.0, delta / 0.24)
	var s := spring(x, _xv, float(w.get("x", PULL_X if hold == "mouth" else SIT_X)), 190.0, 22.0, delta)
	x = s.x
	_xv = s.y
	s = spring(_load, _load_v, float(w.get("load", 0.0)), 260.0, 12.0, delta)
	_load = clampf(s.x, -0.35, 1.5)
	_load_v = s.y
	hop_t += delta
	_clock += delta
	_blink -= delta
	if _blink < -BLINK:
		_blink = randf_range(1.8, 4.2)
	_shake = float(w.get("shake", 0.0))
	var tail: Array = w.get("tail", [4.0, 6.0, 0.0])
	_tail += delta * float(tail[0])
	_tail_a += (float(tail[1]) - _tail_a) * minf(1.0, delta * 7.0)
	_tail_up += (float(tail[2]) - _tail_up) * minf(1.0, delta * 9.0)
	_curve()


## O que fazer quando não há nada para fazer. `only` escolhe uma das três poses.
func idle(delta: float, only := -1) -> Dictionary:
	_idle_left -= delta
	if _idle_left <= 0.0:
		_idle_at = (_idle_at + 1 + randi() % 2) % IDLE.size()
		_idle_left = float(IDLE[_idle_at].time) * randf_range(0.75, 1.35)
	var i := _idle_at if only < 0 else only
	return {"hold": "holder", "pose": IDLE[i].pose, "tail": IDLE[i].tail}


## O puxão dele: a vara chicoteia.
func kick(load := 5.0) -> void:
	_load_v += load


func hop(height := 10.0) -> void:
	if hop_t > 0.2:
		hop_t = 0.0
		_hop_h = height


func _hop_y() -> float:
	return -sin(PI * hop_t / HOP) * _hop_h if hop_t < HOP else 0.0


## Onde ficam os pés dele agora.
func _feet_at() -> Vector2:
	return Vector2(x + sin(_clock * 58.0) * _shake, surface + DECK + _hop_y())


# --- A vara ---------------------------------------------------------------------------------------------------------

## Soma os pedacinhos da curva: ângulo de saída `a`, abertura `b` (graus) e comprimento `len`.
static func _tip_from(a: float, b: float, length: float, p: float) -> Vector2:
	var at := Vector2.ZERO
	for i in STEPS:
		at += Vector2.from_angle(deg_to_rad(a + b * pow((i + 0.5) / STEPS, p))) * length / STEPS
	return at


func _rest_tip() -> Vector2:
	return Vector2(170.0, maxf(surface - 172.0, safe_top + 14.0))


func _fork() -> Vector2:
	return Vector2(POST_X, surface + DECK - (LakeArt.size("rod_holder").y - NOTCH.y) * POST_K + 1.0)


## A curva de descanso que sai da forquilha e termina em cima da isca.
func _solve_rest() -> void:
	_rest_s = surface
	var reach := _rest_tip() - _fork()
	var want := rad_to_deg(reach.angle())
	var lo := 0.0
	var hi := 160.0
	for i in 24:
		var b := (lo + hi) * 0.5
		if rad_to_deg(_tip_from(float(HOLD.a), b, 1.0, float(HOLD.p)).angle()) < want:
			lo = b
		else:
			hi = b
	_rest_bend = lo
	_rest_len = reach.length() / _tip_from(float(HOLD.a), lo, 1.0, float(HOLD.p)).length()


## Onde a vara está agora: pontos do cabo à ponta. Entre a forquilha e a boca ela voa num arco curto.
func _curve() -> void:
	if _rest_s != surface:
		_solve_rest()
	var e := _grab * _grab * (3.0 - 2.0 * _grab)
	var at := _fork().lerp(_feet_at() + _natural(pose), e)
	var a := lerpf(float(HOLD.a) + maxf(0.0, _load) * 4.0, -19.0 - 13.0 * clampf(_load, 0.0, 1.1), e)
	var b := lerpf(_rest_bend + _load * 27.0, 10.0 + 66.0 * maxf(0.0, _load) - 30.0 * maxf(0.0, -_load), e)
	var p := lerpf(float(HOLD.p), float(BITE.p), e)
	_back = lerpf(float(HOLD.back), float(BITE.back), e)
	_len = lerpf(_rest_len, float(BITE.len), e)
	at.y -= sin(PI * e) * 26.0
	_pts.clear()
	var first := Vector2.from_angle(deg_to_rad(a))
	for i in 5:
		_pts.append(at - first * _back * (1.0 - i / 5.0))
	_pts.append(at)
	for i in STEPS:
		at += Vector2.from_angle(deg_to_rad(a + b * pow((i + 0.5) / STEPS, p))) * _len / STEPS
		_pts.append(at)
	tip = at
	_thick = lerpf(0.5, 0.42, e)
	_thin = lerpf(0.66, 0.72, e)


func _draw_rod(pen: LakePen) -> void:
	var id := "rod_flat_" + rod
	var s := LakeArt.size(id)
	if s.x <= 0.0:
		return
	var axis := LakeArt.anchor(id, "tip")
	var whole := _back + _len
	var n := _pts.size()
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var us := PackedFloat32Array()
	var done := 0.0
	for i in n:
		if i > 0:
			done += _pts[i].distance_to(_pts[i - 1])
		var side := (_pts[mini(i + 1, n - 1)] - _pts[maxi(i - 1, 0)]).normalized().orthogonal()  # para cima da vara
		var thick := lerpf(_thick, _thin, done / whole) * 368.0 / s.x
		top.append(_pts[i] + side * axis.y * thick)
		bottom.append(_pts[i] - side * (s.y - axis.y) * thick)
		us.append(minf(done / whole * axis.x / s.x, 1.0))
	pen.ribbon(id, top, bottom, us)


# --- O Tiro ---------------------------------------------------------------------------------------------------------

func _draw_pose(pen: LakePen) -> void:
	var body := "pup_" + pose
	var feet := _feet_at()
	var root := LakeArt.anchor(body, "tail") - _feet(pose)
	pen.save()
	pen.move(feet.x, feet.y)
	pen.move(root.x, root.y)
	pen.stamp("pup_tail_%d" % tail_frame(sin(_tail) * _tail_a, _tail_up), LakeArt.anchor("pup_tail_0", "foot"))
	pen.move(-root.x, -root.y)
	pen.stamp(body + "_blink" if _blink < 0.0 and LakeArt.has(body + "_blink") else body, _feet(pose))
	pen.restore()


## Qual dos oito desenhos do rabo (0 = embaixo, 7 = no alto): `wag` é onde o abano está e `up`, o quanto ele está erguido.
static func tail_frame(wag: float, up: float) -> int:
	return clampi(roundi(3.2 + wag * 0.24 + up * 0.15), 0, 7)


## O focinho de novo, por cima da vara.
func _draw_lip(pen: LakePen) -> void:
	var lip := _lip(pose)
	if lip.is_empty():
		return
	var at := _feet_at()
	var shape := PackedVector2Array()
	for p: Array in lip:
		shape.append(Vector2(float(p[0]), float(p[1])) * LakeArt.grain("pup_" + pose))
	var first := shape[0]
	var last := shape[-1]
	shape.append(last + Vector2(12, 0))
	shape.append(last + Vector2(12, -16))
	shape.append(Vector2(first.x, last.y - 16.0))
	pen.save()
	pen.move(at.x, at.y)
	pen.cut_out("pup_" + pose, shape, _feet(pose))
	pen.restore()


func draw(pen: LakePen) -> void:
	var front := _grab > 0.8
	var up := -_hop_y()
	pen.alpha = 0.24 * (1.0 - up / 60.0)
	pen.oval_fill(x + 2.0, surface + DECK, 36.0 - up * 0.5, 4.6 - up * 0.08, Color("2b1405"))
	pen.alpha = 1.0
	var post := LakeArt.size("rod_holder") * POST_K
	pen.image("rod_holder", POST_X - NOTCH.x * POST_K, surface + DECK + 1.0 - post.y, post.x, post.y)
	if not front:
		_draw_rod(pen)
	_draw_pose(pen)
	if front:
		_draw_rod(pen)
		_draw_lip(pen)


## A argolinha da ponta, por cima da linha. `dy` = quanto a câmera desceu.
func draw_tip(pen: LakePen, dy := 0.0) -> void:
	pen.disc(tip.x, tip.y - dy, 3.2, LakePen.INK)
	pen.disc(tip.x, tip.y - dy, 1.7, LakePen.SUN)
