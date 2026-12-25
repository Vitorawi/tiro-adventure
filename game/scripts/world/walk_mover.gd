class_name WalkMover
extends RefCounted
## Movimento de quem anda pelas salas (puro, sem cena): segue as amostras do WalkPath com velocidade medida NO CHÃO
## (a tela achata a vertical em `squash`), acelera, freia para chegar parado, reduz nas curvas e escolhe o lado para
## onde olha sem piscar. Ver docs/plans/isometrico/01_ANDAR.md.

const ACCEL_SECONDS := 0.28
## A chegada freia um pouco mais devagar que a saída (sem degrau no último quadro).
const ARRIVE_EASE := 0.75
const BRAKE_SECONDS := 0.15
## Nas curvas a velocidade cai até esta fração (olhando LOOK_AHEAD px à frente).
const CURVE_FACTOR := 0.72
const LOOK_AHEAD := 24.0
## Trocar de lado só depois de durar este tempo ou esta distância; voltar atrás espera um pouco mais.
const TURN_SECONDS := 0.10
const TURN_PIXELS := 8.0
const TURN_BACK_SECONDS := 0.15
## Começo de caminho com direção parecida (graus) mantém a velocidade.
const KEEP_SPEED_DEGREES := 100.0
const MAX_STEP := 1.0 / 60.0
const DEFAULT_SQUASH := 0.58

var position := Vector2.ZERO
## Velocidade na tela (px/s).
var velocity := Vector2.ZERO
## Direção no chão (unitária).
var heading := Vector2(0.0, 1.0)
## Distância percorrida no chão desde sempre (move as patas).
var travelled := 0.0
## Velocidade atual ÷ velocidade de cruzeiro.
var ratio := 0.0
var facing: StringName = &"se"
var cardinal_facing := "south"
## Destino reservado do caminho atual.
var goal := Vector2.ZERO
var cruise := 40.0

var _points := PackedVector2Array()
var _at := PackedFloat32Array()  # distância no chão acumulada até cada amostra
var _squash := DEFAULT_SQUASH
var _distance := 0.0
var _index := 1
var _speed := 0.0
var _active := false
var _braking := false
var _brake_rate := 0.0
var _hold := 0.0
var _turns := {
	"facing": {"pending": "", "time": 0.0, "length": 0.0, "previous": "", "since": 1.0},
	"cardinal": {"pending": "", "time": 0.0, "length": 0.0, "previous": "", "since": 1.0},
}


func active() -> bool:
	return _active


func speed() -> float:
	return _speed


## Comprimento (no chão) do caminho atual.
func path_length() -> float:
	return _at[_at.size() - 1] if not _at.is_empty() else 0.0


## Quanto chão ainda falta andar (freando, só o que ela desliza até parar).
func remaining() -> float:
	if not _active:
		return 0.0
	var left := path_length() - _distance
	if _braking or _hold > 0.0:
		var rate := _brake_rate if _braking else cruise / BRAKE_SECONDS
		left = minf(left, _speed * _speed / (2.0 * maxf(rate, 0.001)))
	return left


func start(points: PackedVector2Array, cruise_speed: float, squash: float = DEFAULT_SQUASH) -> void:
	if points.size() < 2:
		halt()
		return
	var was_active := _active
	var previous := heading
	_points = points
	_squash = maxf(squash, 0.05)
	cruise = maxf(cruise_speed, 1.0)
	_at = PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		_at.append(_at[i - 1] + _ground(points[i] - points[i - 1]).length())
	_distance = 0.0
	_index = 1
	_braking = false
	_hold = 0.0
	_active = path_length() > 0.001
	position = points[0]
	goal = points[points.size() - 1]
	var ahead := _direction_at(0.0, 9.0)
	var keep := was_active and absf(previous.angle_to(ahead)) < deg_to_rad(KEEP_SPEED_DEGREES)
	if not keep:
		_speed = 0.0
		ratio = 0.0
		velocity = Vector2.ZERO
		_face_now(ahead)
	heading = ahead


func advance(delta: float) -> void:
	var left := delta
	while left > 0.0 and _active:
		var step := minf(left, MAX_STEP)
		left -= step
		_step(step)


## Para suave em BRAKE_SECONDS sem sair do caminho.
func brake() -> void:
	if not _active:
		return
	_braking = true
	_brake_rate = maxf(_speed, cruise * 0.2) / BRAKE_SECONDS


## Para na hora.
func halt() -> void:
	_active = false
	_braking = false
	_hold = 0.0
	_speed = 0.0
	ratio = 0.0
	velocity = Vector2.ZERO
	goal = position


## Segura por um instante sem largar o caminho (tropeço).
func hold(seconds: float) -> void:
	_hold = seconds


## Parado: vira para um ponto da sala.
func face_towards(from: Vector2, target: Vector2) -> void:
	var direction := _ground(target - from)
	if direction.length() < 0.01:
		return
	heading = direction.normalized()
	_face_now(heading)


## Parado: vira para uma diagonal ("se", "sw", "ne", "nw").
func face(diagonal_name: String) -> void:
	if diagonal_name.length() != 2:
		return
	var x := 1.0 if diagonal_name[1] == "e" else -1.0
	var y := 1.0 if diagonal_name[0] == "s" else -1.0
	heading = Vector2(x, y).normalized()
	_face_now(heading)


## Diagonal para onde olha, com memória: só troca de lado fora da zona morta.
static func diagonal(prev: StringName, direction: Vector2) -> StringName:
	var text := String(prev)
	if text.length() != 2:
		text = "se"
	var vertical := text[0]
	var horizontal := text[1]
	if absf(direction.x) > 0.18:
		horizontal = "e" if direction.x > 0.0 else "w"
	if absf(direction.y) > 0.14:
		vertical = "s" if direction.y > 0.0 else "n"
	return StringName(vertical + horizontal)


## Quatro lados (sprites em pixel): fica no eixo atual até o outro ser 1,35× maior.
static func cardinal(prev: String, direction: Vector2) -> String:
	var ax := absf(direction.x)
	var ay := absf(direction.y)
	var horizontal := prev == "east" or prev == "west"
	if horizontal and ay > ax * 1.35:
		horizontal = false
	elif not horizontal and ax > ay * 1.35:
		horizontal = true
	if horizontal:
		if ax < 0.001:
			return prev
		return "east" if direction.x > 0.0 else "west"
	if ay < 0.001:
		return prev
	return "south" if direction.y > 0.0 else "north"


# --- Interno -----------------------------------------------------------------

func _ground(screen: Vector2) -> Vector2:
	return Vector2(screen.x, screen.y / _squash)


func _face_now(direction: Vector2) -> void:
	var new_facing := diagonal(facing, direction)
	var new_cardinal := cardinal(cardinal_facing, direction)
	for key: String in _turns:
		var turn: Dictionary = _turns[key]
		turn.pending = ""
		if (key == "facing" and new_facing != facing) or (key == "cardinal" and new_cardinal != cardinal_facing):
			turn.previous = String(facing) if key == "facing" else cardinal_facing
			turn.since = 0.0
	facing = new_facing
	cardinal_facing = new_cardinal


## A troca pedida já durou o bastante? (atualiza a memória do lado `key`)
func _turn(key: String, current: String, candidate: String, delta: float, moved: float) -> bool:
	var turn: Dictionary = _turns[key]
	turn.since += delta
	if candidate == current:
		turn.pending = ""
		return false
	if turn.pending != candidate:
		turn.pending = candidate
		turn.time = 0.0
		turn.length = 0.0
	turn.time += delta
	turn.length += moved
	if turn.time < TURN_SECONDS - 0.0001 and turn.length < TURN_PIXELS:
		return false
	if candidate == turn.previous and turn.since < TURN_BACK_SECONDS:
		return false
	turn.previous = current
	turn.since = 0.0
	turn.pending = ""
	return true


## Amostra do caminho (índice do fim do trecho) na distância `at`, a partir do trecho atual.
func _segment_at(at: float) -> int:
	var i := _index
	while i < _points.size() - 1 and _at[i] <= at:
		i += 1
	return i


func _point_at(at: float) -> Vector2:
	var i := _segment_at(at)
	var length := _at[i] - _at[i - 1]
	if length <= 0.0:
		return _points[i]
	return _points[i - 1].lerp(_points[i], clampf((at - _at[i - 1]) / length, 0.0, 1.0))


## Direção no chão entre `at` e `at + reach`.
func _direction_at(at: float, reach: float) -> Vector2:
	var end := minf(at + reach, path_length())
	var from := maxf(0.0, minf(at, end - 1.0))
	var direction := _ground(_point_at(end) - _point_at(from))
	return direction.normalized() if direction.length() > 0.001 else heading


func _step(delta: float) -> void:
	var total := path_length()
	var remaining := total - _distance
	var accel := cruise / ACCEL_SECONDS
	var target := cruise
	var rate := accel
	if _braking:
		target = 0.0
		rate = _brake_rate
	elif _hold > 0.0:
		_hold -= delta
		target = 0.0
		rate = cruise / BRAKE_SECONDS
	else:
		var turn := absf(_direction_at(_distance, 4.0).angle_to(_direction_at(_distance + LOOK_AHEAD, 4.0)))
		target = cruise * lerpf(1.0, CURVE_FACTOR, clampf(turn / (PI / 2.0), 0.0, 1.0))
	_speed = move_toward(_speed, target, (accel if target > _speed else rate) * delta)
	# Freia para chegar parado no fim (perfil v² = 2·a·falta, já contando o quadro discreto).
	var decel := accel * ARRIVE_EASE
	var half := decel * delta * 0.5
	_speed = minf(_speed, sqrt(2.0 * decel * maxf(remaining, 0.0) + half * half) - half)
	if _braking and _speed <= 0.001:
		halt()
		return
	var moved := minf(_speed * delta, remaining)
	var before := position
	_distance += moved
	travelled += moved
	while _index < _points.size() - 1 and _at[_index] <= _distance:
		_index += 1
	position = _point_at(_distance)
	velocity = (position - before) / delta
	ratio = _speed / cruise
	if moved > 0.001:
		var direction := _ground(position - before)
		if direction.length() > 0.0001:
			heading = direction.normalized()
		var new_facing := diagonal(facing, heading)
		if _turn("facing", String(facing), String(new_facing), delta, moved):
			facing = new_facing
		var new_cardinal := cardinal(cardinal_facing, heading)
		if _turn("cardinal", cardinal_facing, new_cardinal, delta, moved):
			cardinal_facing = new_cardinal
	if total - _distance <= 0.001:
		position = goal
		_active = false
		_braking = false
		_speed = 0.0
		ratio = 0.0
		velocity = Vector2.ZERO
