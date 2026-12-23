class_name GestureRules
extends RefCounted
## Reconhecedor generoso dos sete gestos dos truques. Só consulta pura (sem autoload): recebe os pontos do traço em px
## (y para baixo) e devolve o gesto. Quem desenha o cartão e o traço é o `GestureTrack`.
##   up = deslizar para cima · down = para baixo · hook = para baixo e depois de lado (gancho)
##   cw / ccw = círculo no sentido horário / anti-horário · zigzag = vai e volta (Z, W, M) · double_up = dois traços curtos para cima

const GESTURES: Array[String] = ["up", "down", "hook", "cw", "ccw", "double_up", "zigzag"]
## Nome curto de cada gesto (dica embaixo do cartão).
const NAMES := {
	"up": "Para cima", "down": "Para baixo", "hook": "Gancho", "cw": "Roda", "ccw": "Roda ao contrário",
	"double_up": "Duas vezes para cima", "zigzag": "Zigue-zague",
}
## Traço menor que isto é só um toque: nem conta como tentativa.
const TAP_LENGTH := 24.0
## Comprimento mínimo de um deslize reto, e de cada deslize do "duas vezes".
const MIN_LENGTH := 46.0
const SHORT_LENGTH := 30.0
## Tempo máximo entre o fim do 1º e o começo do 2º deslize do "duas vezes".
const DOUBLE_GAP := 0.6
const STEP := 14.0
## Giro total mínimo (rad) para ser um círculo (o dedo desenha ~265 graus: aceita círculo bem aberto) e tamanho mínimo da caixa.
const CIRCLE_TURN := 3.6
const CIRCLE_SIZE := 40.0
const ZIGZAG_AMPLITUDE := 22.0


static func path_length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


## Pontos igualmente espaçados e levemente suavizados (tira o tremido do dedo).
static func resample(points: PackedVector2Array, step: float = STEP) -> PackedVector2Array:
	var out := PackedVector2Array()
	if points.is_empty():
		return out
	out.append(points[0])
	var last := points[0]
	for i in range(1, points.size()):
		var target := points[i]
		while last.distance_to(target) >= step:
			last += (target - last).normalized() * step
			out.append(last)
	if out[out.size() - 1].distance_to(points[points.size() - 1]) >= step * 0.5:
		out.append(points[points.size() - 1])
	if out.size() < 4:
		return out
	var smooth := PackedVector2Array()
	smooth.append(out[0])
	for i in range(1, out.size() - 1):
		smooth.append((out[i - 1] + out[i] + out[i + 1]) / 3.0)
	smooth.append(out[out.size() - 1])
	return smooth


## Giro total (rad, positivo = horário na tela) e soma dos giros em módulo.
static func turning(rs: PackedVector2Array) -> Vector2:
	var signed := 0.0
	var total := 0.0
	for i in range(1, rs.size() - 1):
		var a := rs[i] - rs[i - 1]
		var b := rs[i + 1] - rs[i]
		if a.length() < 0.001 or b.length() < 0.001:
			continue
		var angle := a.angle_to(b)
		signed += angle
		total += absf(angle)
	return Vector2(signed, total)


static func reversals(values: PackedFloat32Array, amplitude: float = ZIGZAG_AMPLITUDE) -> int:
	if values.is_empty():
		return 0
	var count := 0
	var dir := 0
	var anchor := values[0]
	for v in values:
		if dir == 0:
			if v - anchor >= amplitude:
				dir = 1
				anchor = v
			elif anchor - v >= amplitude:
				dir = -1
				anchor = v
		elif dir == 1:
			if v > anchor:
				anchor = v
			elif anchor - v >= amplitude:
				count += 1
				dir = -1
				anchor = v
		else:
			if v < anchor:
				anchor = v
			elif v - anchor >= amplitude:
				count += 1
				dir = 1
				anchor = v
	return count


## Deslize reto e vertical (para cima ou para baixo): "up", "down" ou "".
static func _vertical(points: PackedVector2Array, minimum: float) -> String:
	if points.size() < 2:
		return ""
	var net := points[points.size() - 1] - points[0]
	var length := path_length(points)
	if absf(net.y) < minimum or absf(net.y) < 1.2 * absf(net.x) or length > 1.8 * net.length() + 20.0:
		return ""
	return "up" if net.y < 0.0 else "down"


## Um traço só. Devolve "up", "down", "hook", "cw", "ccw", "zigzag" ou "" (não reconheceu / foi só um toque).
static func classify(points: PackedVector2Array) -> String:
	if points.size() < 2 or path_length(points) < TAP_LENGTH:
		return ""
	var rs := resample(points)
	if rs.size() < 3:
		return _vertical(points, MIN_LENGTH)
	var turn := turning(rs)
	var box := Rect2(rs[0], Vector2.ZERO)
	for p in rs:
		box = box.expand(p)
	if absf(turn.x) >= CIRCLE_TURN and minf(box.size.x, box.size.y) >= CIRCLE_SIZE:
		return "cw" if turn.x > 0.0 else "ccw"
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	for p in rs:
		xs.append(p.x)
		ys.append(p.y)
	if (reversals(xs) >= 2 or reversals(ys) >= 2) and absf(turn.x) < CIRCLE_TURN * 0.8 and turn.y - absf(turn.x) >= 1.2:
		return "zigzag"
	if _is_hook(rs):
		return "hook"
	return _vertical(points, MIN_LENGTH)


## Gancho generoso: começa descendo e termina de lado (L, J ou curvinha), com uma virada de pelo menos ~35 graus.
## Aceita o fim ainda descendo um pouco ou subindo um pouco; reta diagonal não vale (não vira).
static func _is_hook(rs: PackedVector2Array) -> bool:
	var n := rs.size()
	if n < 4:
		return false
	var net := rs[n - 1] - rs[0]
	if net.y < 18.0 or absf(net.x) < 26.0:
		return false
	var third := maxi(n / 3, 1)
	var head := rs[third] - rs[0]
	var tail := rs[n - 1] - rs[n - 1 - third]
	if head.length() < 6.0 or tail.length() < 12.0:
		return false
	if head.y <= 0.0 or head.y < 0.6 * absf(head.x):
		return false
	if absf(tail.x) < 0.55 * absf(tail.y):
		return false
	return absf(head.angle_to(tail)) >= 0.6


static func is_short_up(points: PackedVector2Array) -> bool:
	return points.size() >= 2 and path_length(points) >= TAP_LENGTH and _vertical(points, SHORT_LENGTH) == "up"


## `strokes`: lista de {points: PackedVector2Array, t0: float, t1: float} em ordem de chegada (só os mais recentes importam).
static func matches(gesture: String, strokes: Array) -> bool:
	if strokes.is_empty():
		return false
	var last: Dictionary = strokes[strokes.size() - 1]
	if gesture == "double_up":
		if strokes.size() < 2:
			return false
		var before: Dictionary = strokes[strokes.size() - 2]
		return is_short_up(before.points) and is_short_up(last.points) and float(last.t0) - float(before.t1) <= DOUBLE_GAP
	return classify(last.points) == gesture


## Quão parecido o traço é com o molde, na MESMA ordem do dedo (0 = idêntico; usado pelo `TrickPlay`).
## Posição e tamanho são livres; o giro é corrigido só até `max_turn` radianos. INF = não dá para comparar.
static func shape_score(points: PackedVector2Array, template: PackedVector2Array, max_turn: float = 0.44) -> float:
	const COUNT := 32
	var a := _by_count(points, COUNT)
	var b := _by_count(template, COUNT)
	if a.is_empty() or b.is_empty():
		return INF
	var ca := Vector2.ZERO
	var cb := Vector2.ZERO
	for i in COUNT:
		ca += a[i]
		cb += b[i]
	ca /= COUNT
	cb /= COUNT
	var dots := 0.0
	var crosses := 0.0
	var norm := 0.0
	var mine := 0.0
	for i in COUNT:
		var p := a[i] - ca
		var t := b[i] - cb
		dots += t.dot(p)
		crosses += t.cross(p)
		norm += t.length_squared()
		mine += p.length_squared()
	if norm < 0.001 or mine < 0.001:
		return INF
	var angle := clampf(atan2(crosses, dots), -max_turn, max_turn)
	var along := cos(angle) * dots + sin(angle) * crosses
	if along <= 0.0:
		return INF
	var scale := along / norm
	var residual := maxf(0.0, mine - 2.0 * scale * along + scale * scale * norm)
	return sqrt(residual / (scale * scale * norm))


## `count` pontos igualmente espaçados pelo comprimento do traço; vazio se o traço não tem comprimento.
static func _by_count(points: PackedVector2Array, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var total := path_length(points)
	if points.size() < 2 or total < 0.001:
		return out
	var gap := total / float(count - 1)
	out.append(points[0])
	var walked := 0.0
	var next := gap
	for i in range(1, points.size()):
		var length := points[i - 1].distance_to(points[i])
		while out.size() < count - 1 and walked + length >= next and length > 0.0:
			out.append(points[i - 1].lerp(points[i], (next - walked) / length))
			next += gap
		walked += length
	while out.size() < count:
		out.append(points[points.size() - 1])
	return out
