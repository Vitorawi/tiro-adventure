class_name LakePup
extends RefCounted
## O Tiro no deque e a vara dele: um boneco só para a lagoa e para a briga, então a passagem de uma para a outra é contínua.
## Dois jeitos: "holder" (a vara descansa na forquilha, atrás e acima dele) e "mouth" (ele morde o cabo e ela sai para a frente).
## Nada aqui decide regra: quem chama diz a pose, a carga da vara e dá os empurrões (`kick`, `hop`).
## Porte de `tools/lab_briga/tiro.js`. Medidas em u; y para baixo.

## Borda de cima dos dentes (px da arte): dali para cima o focinho é desenhado por cima da vara, então ela fica dentro da boca.
const LIPS := {
	"pull_0": [[295, 173], [300, 168], [310, 167], [320, 164], [330, 158.5], [337, 153], [342, 159]],
	"pull_1": [[287, 176], [291, 172], [300, 169.5], [310, 166.5], [320, 162], [329, 157.5], [333, 162]],
	"pull_2": [[292, 207], [300, 200.5], [310, 202], [320, 202.5], [330, 201], [338, 198], [342, 203]],
	"pull_3": [[295, 168], [300, 163], [310, 161], [320, 157.5], [330, 153], [337, 151], [341, 157]],
	"super": [[304, 221], [312, 213], [322, 215], [333, 215], [343, 214], [350, 212], [355, 216]],
	"drag": [[209, 208], [215, 199], [225, 198], [235, 198.5], [245, 195], [250, 194], [255, 197]],
}
const FEET_X := {"drag": 47.0}  ## o desenho dele arrastado está mais para a esquerda na folha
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

var _prev := ""
var _mix := 1.0
var _swap := 0.09
var _ax := 0.0  ## a boca, a partir dos pés
var _ay := 0.0
var _avx := 0.0
var _avy := 0.0
var _xv := 0.0
var _hop_h := 10.0
var _sq := 0.0
var _sq_v := 0.0
var _lean := 0.0
var _lean_v := 0.0
var _tail := 0.0
var _tail_a := 6.0
var _tail_up := 0.0
var _grab := 0.0  ## 0 = na forquilha, 1 = na boca
var _load := 0.0
var _load_v := 0.0
var _breath := 0.0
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
	var n := _natural(p_pose)
	pose = p_pose
	hold = p_hold
	_prev = ""
	_mix = 1.0
	_swap = 0.09
	_ax = n.x
	_ay = n.y
	_avx = 0.0
	_avy = 0.0
	x = PULL_X if hold == "mouth" else SIT_X
	_xv = 0.0
	hop_t = 9.0
	_hop_h = 10.0
	_sq = 0.0
	_sq_v = 0.0
	_lean = 0.0
	_lean_v = 0.0
	_tail = 0.0
	_tail_a = 6.0
	_tail_up = 0.0
	_grab = 1.0 if hold == "mouth" else 0.0
	_load = 0.0
	_load_v = 0.0
	_breath = 0.0
	_shake = 0.0
	_curve()


## Mudou o tamanho da tela.
func place(p_surface: float, p_safe_top: float) -> void:
	surface = p_surface
	safe_top = p_safe_top
	_rest_s = -1.0
	_curve()


static func _feet(id: String) -> Vector2:
	var feet := LakeArt.anchor("pup_" + id, "feet")
	return Vector2(float(FEET_X.get(id, feet.x)), feet.y)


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

## Um quadro. `w`: {pose, hold, rod, load, lean, x, dx, dy, tail: [ritmo, graus, erguido], shake, swap, soft}.
func update(delta: float, w: Dictionary) -> void:
	var to_pose := str(w.pose)
	var to_hold := str(w.hold)
	rod = str(w.get("rod", rod))
	if reduced:
		var still := _natural(to_pose)
		hold = to_hold
		pose = to_pose
		_prev = ""
		_mix = 1.0
		_ax = still.x
		_ay = still.y
		x = float(w.get("x", PULL_X if hold == "mouth" else SIT_X))
		_grab = 1.0 if hold == "mouth" else 0.0
		_load = float(w.get("load", 0.0))
		_sq = 0.0
		_lean = 0.0
		hop_t = 9.0
		_tail = 0.0
		_shake = 0.0
		_breath = 0.0
		_curve()
		return
	if to_pose != pose:  # troca de pose: some por baixo da nova, com um aperto de mola
		_prev = pose
		pose = to_pose
		_mix = 0.0
		_swap = float(w.get("swap", 0.05))
		_sq_v -= 0.5 if bool(w.get("soft", false)) else 1.7
	_mix = minf(1.0, _mix + delta / _swap)
	if _mix >= 1.0:
		_prev = ""
	if to_hold != hold:
		hold = to_hold
		hop(13.0 if hold == "mouth" else 9.0)
	_grab = move_toward(_grab, 1.0 if hold == "mouth" else 0.0, delta / 0.24)
	var n := _natural(pose)
	var s := spring(_ax, _avx, n.x + float(w.get("dx", 0.0)), 430.0, 26.0, delta)
	_ax = s.x
	_avx = s.y
	s = spring(_ay, _avy, n.y + float(w.get("dy", 0.0)), 430.0, 26.0, delta)
	_ay = s.x
	_avy = s.y
	s = spring(x, _xv, float(w.get("x", PULL_X if hold == "mouth" else SIT_X)), 190.0, 22.0, delta)
	x = s.x
	_xv = s.y
	s = spring(_sq, _sq_v, 0.0, 330.0, 17.0, delta)
	_sq = clampf(s.x, -0.2, 0.2)
	_sq_v = s.y
	s = spring(_lean, _lean_v, float(w.get("lean", 0.0)), 150.0, 17.0, delta)
	_lean = s.x
	_lean_v = s.y
	s = spring(_load, _load_v, float(w.get("load", 0.0)), 260.0, 12.0, delta)
	_load = clampf(s.x, -0.35, 1.5)
	_load_v = s.y
	hop_t += delta
	_breath += delta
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
	return {"hold": "holder", "pose": IDLE[i].pose, "tail": IDLE[i].tail, "soft": true, "swap": 0.13}


## Empurrões: o puxão dele (a vara chicoteia) e o aperto do corpo.
func kick(load := 5.0, squash := -1.6) -> void:
	_load_v += load
	_sq_v += squash


func hop(height := 10.0) -> void:
	if hop_t > 0.2:
		hop_t = 0.0
		_hop_h = height
		_sq_v += 1.2


func _hop_y() -> float:
	return -sin(PI * hop_t / HOP) * _hop_h if hop_t < HOP else 0.0


## O desenho da pose, torto o bastante para a boca cair onde a mola está. Preso nos pés: [sx, sy, k, x, y, boca].
func _warp(id: String) -> Array:
	var n := _natural(id)
	var breath := 0.0 if reduced else sin(_breath * 2.7) * 0.011
	var sy := clampf(_ay / n.y, 0.87, 1.15) * (1.0 + _sq + breath)
	var sx := 1.0 + (1.0 - sy) * 0.55
	var k := clampf((_ax - sx * n.x) / n.y, -0.3, 0.3) - _lean
	var at := Vector2(x + (sin(_breath * 58.0) * _shake if _shake > 0.0 else 0.0), surface + DECK + _hop_y())
	return [sx, sy, k, at.x, at.y, Vector2(at.x + sx * n.x + k * n.y, at.y + sy * n.y)]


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
	var at := _fork().lerp(_warp(pose)[5], e)
	var a := lerpf(float(HOLD.a) + maxf(0.0, _load) * 4.0, -19.0 - 13.0 * clampf(_load, 0.0, 1.1) + _avy * 0.05, e)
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

func _draw_pose(pen: LakePen, id: String, a: float) -> void:
	var w := _warp(id)
	var feet := _feet(id)
	var body := "pup_" + id
	pen.save()
	pen.alpha = a
	pen.warp(w[0], 0.0, w[2], w[1], w[3], w[4])
	pen.move(-feet.x, -feet.y)
	var root := LakeArt.anchor(body, "pivot")
	pen.save()
	pen.move(root.x, root.y)
	pen.turn(deg_to_rad(sin(_tail) * _tail_a - _tail_up))
	pen.stamp(body + "_tail", LakeArt.anchor(body + "_tail", "pivot"))
	pen.restore()
	pen.stamp(body, Vector2.ZERO)
	pen.restore()


## O focinho de novo, por cima da vara.
func _draw_lip(pen: LakePen) -> void:
	var id := _prev if _mix < 0.5 and LIPS.has(_prev) else pose
	if not LIPS.has(id):
		return
	var w := _warp(id)
	var feet := _feet(id)
	var shape := PackedVector2Array()
	for p: Array in LIPS[id]:
		shape.append(Vector2(p[0], p[1]))
	var first := shape[0]
	var last := shape[-1]
	shape.append(last + Vector2(36, 0))
	shape.append(last + Vector2(36, -48))
	shape.append(Vector2(first.x, last.y - 48.0))
	pen.save()
	pen.warp(w[0], 0.0, w[2], w[1], w[3], w[4])
	pen.cut_out("pup_" + id, shape, feet)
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
	if _prev != "" and _mix < 1.0:
		_draw_pose(pen, _prev, 1.0)
	_draw_pose(pen, pose, _mix if _prev != "" else 1.0)
	if front:
		_draw_rod(pen)
		_draw_lip(pen)


## A argolinha da ponta, por cima da linha. `dy` = quanto a câmera desceu.
func draw_tip(pen: LakePen, dy := 0.0) -> void:
	pen.disc(tip.x, tip.y - dy, 3.2, LakePen.INK)
	pen.disc(tip.x, tip.y - dy, 1.7, LakePen.SUN)
