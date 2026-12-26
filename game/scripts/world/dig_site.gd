class_name DigSite
extends Node2D
## O montinho do faro: terra fofa e baixinha, com a patinha do Tiro, que respira enquanto o cheiro sobe em fitas.
## Fica um pouco maior que o Tiro e nada nele acende por dentro: grande e com luz, parecia um vulcão (Vitor, 26/12/2026).
## No toque, o Tiro corre até ele e cava: a terra voa, o buraco abre e o achado sai lá de dentro.
## Só mostra: quem dá o achado é o `GameState.dig`, ANTES da dança. `done` avisa a hora de ele voar para a Mochila.
## Medidas em pixels de tela no enquadramento inicial da sala (a sala põe a escala do nó); a origem é o chão.

signal done(at: Vector2)  # ponto da sala onde o achado está quando a dança acaba

enum Step { WAIT, CALLED, DIGGING, SHOWING, CLOSING }

const WIDTH := 62.0
const ART := {"mound": Vector2(206, 100), "mound_half": Vector2(206, 104), "hole": Vector2(206, 102)}
const FOOT := {"mound": 84.0, "mound_half": 86.0, "hole": 78.0}  # a linha do chão em cada desenho
const MIDDLE := {"mound": 100.0, "mound_half": 105.0, "hole": 122.0}  # o meio da terra (no buraco, o meio dele)
const TOP := Vector2(0.0, -20.0)  # de onde saem o cheiro e a terra
const SIDE := 38.0  # onde o Tiro para, ao lado da terra
const REACH := 38.0  # raio do toque
const CALL_LIMIT := 3.4  # se ele não chegar, a terra se abre assim mesmo
const CLOD_TINT := Color(1.4, 1.35, 1.3)  # os torrões na cor clara da terra nova
const HALF_AT := 0.55
const HOLE_AT := 1.2
const SHOW := 1.05
const CLOSE := 2.6
const RISE := 66.0
const ITEM := 54.0

var step := Step.WAIT
var facing := 1.0  # lado em que o Tiro está (a fita do cheiro se enrola para lá)
var _time := 0.0
var _at := 0.0
var _piece := "mound"
var _pop := 1.0
var _icons: Array[Texture2D] = []
var _clods: Array[Dictionary] = []
var _next_clod := 0.0
var _ground := Node2D.new()
var _mound := Sprite2D.new()
var _front := Node2D.new()
var _rays: Texture2D


func _ready() -> void:
	_rays = load("res://assets/sprites/ui/fx/rays.png")
	add_child(_ground)
	_ground.draw.connect(_draw_ground)
	_mound.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mound.centered = false
	add_child(_mound)
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_front.z_as_relative = false
	_front.z_index = 3  # o cheiro e a terra que voa passam na frente de quem está perto; abaixo do alfinete (4)
	add_child(_front)
	_front.draw.connect(_draw_front)
	_set_piece("mound")
	set_process(not Motion.reduced)


## A sala se desfez no meio da dança (trocou de save): o achado já é da pessoa, só não há mais o que mostrar.
func _exit_tree() -> void:
	if step in [Step.CALLED, Step.DIGGING, Step.SHOWING]:
		GameState.find_waiting = false


## Ponto (da sala) onde o Tiro para para cavar, à esquerda (-1) ou à direita (1).
func side_point(side: float) -> Vector2:
	return position + Vector2(SIDE * side, 5.0) * scale


func touched(point: Vector2, zoom: float) -> bool:
	var middle := position + Vector2(0.0, -14.0) * scale
	return point.distance_to(middle) <= maxf(REACH * scale.x, 40.0 / maxf(zoom, 0.01))


func near(point: Vector2) -> bool:
	return point.distance_to(position) <= (SIDE + 18.0) * scale.x


func busy() -> bool:
	return step != Step.WAIT


## Tocaram: a terra se agita esperando o Tiro. `icons` é o que vai sair (o achado já é da pessoa).
func call_dog(icons: Array[Texture2D]) -> void:
	_icons = icons
	step = Step.CALLED
	_at = 0.0
	_pop = 0.0
	if Motion.reduced:
		_set_piece("hole")
		_finish.call_deferred()


## O Tiro chegou: começa a cavar. `from` = -1 ou 1, o lado em que ele está.
func dig(from: float) -> void:
	if step != Step.CALLED or Motion.reduced:
		return
	facing = from
	step = Step.DIGGING
	_at = 0.0
	_next_clod = 0.0


func _set_piece(piece: String) -> void:
	_piece = piece
	_pop = 0.0 if piece != "mound" else 1.0
	_mound.texture = Marks.art(piece)
	_mound.offset = Vector2(-MIDDLE[piece], -FOOT[piece])
	_mound.scale = Vector2.ONE * WIDTH / ART[piece].x


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		# Saiu da sala no meio: nada se perde (já foi dado), só termina quieto.
		if step in [Step.CALLED, Step.DIGGING, Step.SHOWING]:
			_finish()
		return
	_time += delta
	_at += delta
	_pop = minf(_pop + delta / 0.3, 1.0)
	match step:
		Step.CALLED:
			if _at > CALL_LIMIT:
				dig(facing)
		Step.DIGGING:
			_next_clod -= delta
			if _next_clod <= 0.0 and _at < HOLE_AT:
				_next_clod = 0.075
				_throw(1)
			if _at >= HALF_AT and _piece == "mound":
				_set_piece("mound_half")
				_throw(4)
				Haptics.tap()
			if _at >= HOLE_AT:
				_set_piece("hole")
				_throw(9)
				Haptics.success()
				step = Step.SHOWING
				_at = 0.0
		Step.SHOWING:
			if _at >= SHOW:
				_finish()
		Step.CLOSING:
			if _at >= CLOSE:
				queue_free()
				return
	for i in range(_clods.size() - 1, -1, -1):
		var clod := _clods[i]
		clod.age += delta
		clod.speed.y += 520.0 * delta
		clod.at += clod.speed * delta
		clod.turn += clod.spin * delta
		if clod.at.y > clod.floor and clod.speed.y > 0.0:
			clod.at.y = clod.floor
			clod.speed = Vector2(clod.speed.x * 0.3, -clod.speed.y * 0.22 if clod.speed.y > 90.0 else 0.0)
			clod.spin *= 0.3
		if clod.age > clod.life:
			_clods.remove_at(i)
	_pose()
	_ground.queue_redraw()
	_front.queue_redraw()


## A terra respira; quando o Tiro cava ela treme, e cada desenho novo estala no lugar.
func _pose() -> void:
	var squash := 0.022 * sin(_time * 2.4)
	var lean := 0.0
	if step == Step.WAIT:
		var beat := fmod(_time, 2.6)
		if beat < 0.5:
			lean = sin(beat / 0.5 * TAU * 2.0) * 0.045 * (1.0 - beat / 0.5)
			squash -= 0.05 * sin(beat / 0.5 * PI)
	elif step == Step.CALLED:
		lean = sin(_time * 26.0) * 0.022
		squash = 0.05 * sin(_time * 13.0)
	elif step == Step.DIGGING:
		lean = sin(_time * 38.0) * 0.03
		squash = 0.05 * sin(_time * 24.0)
	if _pop < 1.0:
		squash += 0.2 * sin(_pop * PI) * (1.0 - _pop)
	var size_now := 1.0
	if step == Step.CLOSING:
		var u := clampf((_at - CLOSE + 0.45) / 0.45, 0.0, 1.0)
		size_now = 1.0 - 0.35 * u
		modulate.a = 1.0 - u
	var base: float = WIDTH / ART[_piece].x * size_now
	_mound.scale = Vector2(base * (1.0 + squash), base * (1.0 - squash))
	_mound.rotation = lean


func _throw(count: int) -> void:
	for i in count:
		if _clods.size() > 34:
			return
		# A terra sai para o lado de fora do Tiro, em leque; um pouco cai em volta.
		var away := -facing if randf() < 0.72 else facing
		_clods.append({
			"at": TOP + Vector2(randf_range(-11, 11), randf_range(4, 11)),
			"speed": Vector2(away * randf_range(20, 95), -randf_range(105, 225)),
			"floor": randf_range(-3.0, 11.0), "turn": randf() * TAU, "spin": randf_range(-9, 9),
			"px": randf_range(5, 11), "age": 0.0, "life": randf_range(0.8, 1.25), "big": randf() < 0.3})


func _finish() -> void:
	if step == Step.CLOSING:
		return
	step = Step.CLOSING
	_at = 0.0
	done.emit(position + _item_at(1.0) * scale)
	if Motion.reduced:
		get_tree().create_timer(1.2).timeout.connect(queue_free)
	_front.queue_redraw()


func _item_at(u: float) -> Vector2:
	var up := 1.0 - pow(1.0 - u, 3.0)
	return Vector2(0.0, -10.0 - RISE * up)


func _draw_ground() -> void:
	_ground.draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.34))
	_ground.draw_circle(Vector2.ZERO, WIDTH * 0.5, Color(0.12, 0.09, 0.03, 0.22))
	_ground.draw_set_transform(Vector2.ZERO)
	if step != Step.WAIT:
		return
	# Chama de longe: uma argola clara sai do montinho de tempos em tempos.
	Marks.glow(_ground, Vector2(0, -6), Vector2(WIDTH * 0.72, WIDTH * 0.4), Color(Marks.LIGHT, 0.2 + 0.1 * sin(_time * 2.4)))
	var u := fmod(_time, 2.6) / 1.3
	if u < 1.0:
		Marks.ripple(_ground, Vector2(0, 0), lerpf(WIDTH * 0.45, WIDTH * 0.95, 1.0 - pow(1.0 - u, 2.0)), Color(1.0, 0.97, 0.82, 0.85 * (1.0 - u)), lerpf(5.0, 1.5, u))


func _draw_front() -> void:
	if step == Step.WAIT:
		for i in 3:
			var age := fmod(_time / 3.3 + i / 3.0, 1.0)
			Marks.scent(_front, TOP + Vector2((i - 1) * 11.0, 2.0), 52.0 + 8.0 * (i % 2), 7.0, age, _time + i * 2.1, facing if i != 1 else -facing)
		for i in 3:
			var turn := fmod(_time * 0.5 + i * 0.34, 1.0)
			var shine := sin(clampf(turn * 2.0, 0.0, 1.0) * PI)
			Marks.glint(_front, TOP + Vector2([-18.0, 17.0, 1.0][i], [8.0, 5.0, -6.0][i]), 6.0 * shine, Color(1, 1, 1, shine))
	if step == Step.SHOWING:
		_draw_find()
	for clod: Dictionary in _clods:
		var fade := 1.0 - smoothstep(clod.life - 0.3, clod.life, clod.age)
		_front.draw_set_transform(clod.at, clod.turn, Vector2.ONE)
		var px: float = clod.px
		_front.draw_texture_rect(Marks.art("clod" if clod.big else "clod_small"), Rect2(-px / 2.0, -px / 2.0, px, px * 0.88), false, Color(CLOD_TINT, fade))
	_front.draw_set_transform(Vector2.ZERO)


## O achado sobe do buraco, cresce e fica um instante no alto, com os raios girando atrás.
func _draw_find() -> void:
	var u := clampf(_at / 0.42, 0.0, 1.0)
	var at := _item_at(u) + Vector2(0.0, sin(_time * 4.0) * 1.5)
	var grow := 0.35 + 0.65 * u + 0.22 * sin(u * PI)
	var side := 128.0 * grow
	Marks.glow(_front, at, Vector2.ONE * 52.0 * grow, Color(Marks.LIGHT, 0.5 * u))
	_front.draw_set_transform(at, _time * 0.9, Vector2.ONE)
	_front.draw_texture_rect(_rays, Rect2(-side / 2.0, -side / 2.0, side, side), false, Color(1.0, 0.95, 0.7, 0.9 * u))
	var shown := mini(_icons.size(), 3)
	for i in range(shown - 1, -1, -1):
		# O principal no meio; os outros aparecem menores, um de cada lado.
		var aside := Vector2.ZERO if i == 0 else Vector2(34.0 if i == 1 else -34.0, 12.0) * u
		var px := ITEM * grow * (1.0 if i == 0 else 0.62)
		var icon := _icons[i]
		_front.texture_filter = UiKit.filter_for(icon) if i == 0 else _front.texture_filter
		_front.draw_set_transform(at + aside, 0.12 * sin(_time * 5.0 + i), Vector2.ONE)
		_front.draw_texture_rect(icon, UiKit.fit_rect(icon, Vector2.ZERO, px), false)
	_front.draw_set_transform(Vector2.ZERO)
	for i in 5:
		var turn := fmod(_time * 1.1 + i * 0.21, 1.0)
		Marks.glint(_front, at + Vector2.from_angle(TAU * i / 5.0 + 0.3) * 44.0, 9.0 * sin(turn * PI), Color(1, 1, 1, sin(turn * PI)))
