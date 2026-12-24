extends Node2D
## Convite da lagoa no mapa do Sítio: de vez em quando um peixinho pula e a água faz ondinhas.
## Só desenha enquanto pula; com "Menos animação" fica uma ondinha parada. Não recebe toque (a zona é da sala).

const JUMP := 0.9
const PAUSE := Vector2(2.5, 5.0)
const HEIGHT := 46.0
const OPEN_WATER := Vector2(80, 8)  ## da etiqueta da lagoa até a água aberta, ao lado do píer
const RIPPLE := Color(1, 1, 1, 0.75)
const BODY := Color(0.93, 0.55, 0.22)
const BELLY := Color(1.0, 0.82, 0.52)

var water := PackedVector2Array()  ## polígono onde o peixe pode pular
var center := Vector2.ZERO
var _t := -1.0
var _wait := 1.2
var _still := false
var _at := Vector2.ZERO
var _side := 1.0
var _rng := RandomNumberGenerator.new()


func setup(at: Vector2, polygon: PackedVector2Array) -> void:
	center = at + OPEN_WATER
	water = polygon
	_at = center
	_rng.randomize()
	queue_redraw()


func _process(delta: float) -> void:
	if Motion.reduced != _still:
		_still = Motion.reduced
		_t = -1.0
		queue_redraw()
	var open := GameState.farm_lake_open() and GameState.current_rod() != "" and not Motion.reduced
	if not open or not is_visible_in_tree():
		if _t >= 0.0:
			_t = -1.0
			queue_redraw()
		return
	if _t < 0.0:
		_wait -= delta
		if _wait > 0.0:
			return
		_t = 0.0
		_side = 1.0 if _rng.randf() < 0.5 else -1.0
		_at = _pick()
	_t += delta / JUMP
	if _t >= 1.4:
		_t = -1.0
		_wait = _rng.randf_range(PAUSE.x, PAUSE.y)
	queue_redraw()


## Um ponto de água perto do meio (tenta algumas vezes; senão o próprio meio).
func _pick() -> Vector2:
	for i in 8:
		var at := center + Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-20.0, 24.0))
		if water.is_empty() or Geometry2D.is_point_in_polygon(at, water):
			return at
	return center


func _draw() -> void:
	if Motion.reduced:
		if GameState.farm_lake_open() and GameState.current_rod() != "":
			_ring(center, 16.0, 0.5)
		return
	if _t < 0.0:
		return
	var from := _at - Vector2(26.0 * _side, 0.0)
	var to := _at + Vector2(26.0 * _side, 0.0)
	_ring(from, 6.0 + 22.0 * _t, 1.0 - _t / 0.8)
	if _t > 0.8:
		_ring(to, 6.0 + 22.0 * (_t - 0.8), 1.0 - (_t - 0.8) / 0.6)
	if _t > 1.0:
		return
	var at := from.lerp(to, _t) - Vector2(0.0, HEIGHT * 4.0 * _t * (1.0 - _t))
	var angle := Vector2(52.0 * _side, -HEIGHT * 4.0 * (1.0 - 2.0 * _t)).angle()
	draw_set_transform(at, angle, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(-19, -7), Vector2(-19, 7)]), BODY)
	draw_colored_polygon(_oval(Vector2.ZERO, 13.0, 7.0), BODY)
	draw_colored_polygon(_oval(Vector2(1.0, 2.0), 9.0, 3.5), BELLY)
	draw_circle(Vector2(7.0, -2.0), 1.8, Palette.INK)
	draw_set_transform(Vector2.ZERO)


func _ring(at: Vector2, radius: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var points := _oval(at, radius, radius * 0.45)
	points.append(points[0])
	draw_polyline(points, Color(RIPPLE, RIPPLE.a * minf(1.0, alpha)), 2.5, true)


func _oval(at: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		points.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	return points
