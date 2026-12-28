class_name FarmActor
extends Node2D
## Um bicho (ou o Feirante) do Sítio: vive na planta (`spot`: x para a direita e para baixo, y é o z), tem um desenho por
## vez e a sombrinha embaixo. A origem é o pé, então ele entra na ordem de quem está na frente.

const TURN := 9.0  # voltas de lado por segundo: ele vira como uma folha de papel

var spot := Vector2.ZERO
var goal := Vector2.ZERO
var speed := 0.0
var walked := 0.0
var doing := ""
var since := -9.0  # quando começou o que está fazendo
var until := 0.0
var glad := -9.0  # quando fizeram carinho nele
var phase := 0.0
var side := 1.0
var wanted_side := 1.0
var tall := 24.0  # altura do corpo na sala, para o dedo e para o coraçãozinho
var reach := 15.0

var art := ""
var high := 0.0
var stretch := Vector2.ONE
var lean := 0.0
var tail := 0.0
var shade := 0.0
var tint := Color.WHITE

var _life: FarmLife


func setup(life: FarmLife, at: Vector2, looks: String, shadow: float) -> void:
	_life = life
	spot = at
	goal = at
	art = looks
	shade = shadow
	phase = randf() * 9.0
	settle()


func settle() -> void:
	position = FarmLife.to_room(Vector3(spot.x, 0, spot.y))


## Mostra um desenho neste quadro. `lift` e as medidas de altura estão em unidades da sala.
func pose(looks: String, lift := 0.0, size := Vector2.ONE, turn := 0.0, wag := 0.0) -> void:
	art = looks
	high = lift
	stretch = size
	lean = turn
	tail = wag
	settle()
	queue_redraw()


func start(what: String, now: float, seconds: float) -> void:
	doing = what
	since = now
	until = now + seconds


## Anda até o destino, freando no fim; verdadeiro quando chegou.
func walk(delta: float, fast: float) -> bool:
	var away := goal - spot
	var left := away.length()
	speed += (minf(fast, left * 3.0 + 6.0) - speed) * (1.0 - exp(-delta * 6.0))
	if left < 3.0:
		return true
	var step := minf(left, speed * delta)
	spot += away / left * step
	walked += step
	look_at_spot(goal)
	return false


## Os desenhos olham para a esquerda.
func look_at_spot(point: Vector2) -> void:
	var across := point.x - spot.x - point.y + spot.y
	if absf(across) > 12.0:
		wanted_side = -1.0 if across > 0.0 else 1.0


func turn_side(delta: float) -> float:
	side = move_toward(side, wanted_side, delta * TURN)
	return side if absf(side) >= 0.18 else 0.18 * wanted_side


func touched(point: Vector2) -> bool:
	return is_visible_in_tree() and Rect2(-reach, -tall - high - 4.0, reach * 2.0, tall + 10.0).has_point(point - position)


func _draw() -> void:
	draw_shade()
	_life.draw_pose(self, art, Vector2(0, -high), side, stretch, lean, tint)
	if _life.tails.has(art):
		var pin: Array = _life.tails[art]
		_life.draw_pose(self, art + "_solto", Vector2(float(pin[0]) * side, float(pin[1]) * stretch.y - high), side, Vector2.ONE, tail * signf(side), tint)
	draw_set_transform(Vector2.ZERO)


func draw_shade() -> void:
	if shade > 0.0:
		var wide := shade * maxf(0.55, 1.0 - high * 0.02)
		draw_texture_rect(_life.dot, Rect2(-wide + 2.0, -wide * 0.46, wide * 2.0, wide * 0.92), false, Color(0.29, 0.15, 0.13, 0.36))
