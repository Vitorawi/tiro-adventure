class_name PlayActs
extends RefCounted
## As ceninhas dos cartões do menu rápido: o Tiro joga cada brincadeira (ou faz cada truque) em laço. Só desenho; o
## tempo entra pronto. Truque = o gesto se desenha no disco e ele faz. O Tiro é o mesmo dos joguinhos (cena "play" de
## `data/dog_scenes.json`). O quadro tem 160 x 124 pontos e o pé dele fica em `G`. As outras peças são de
## `tools/menu_brincar_art.py` (`ui/play/`), menos a bolinha e o cestinho (os escolhidos) e os petiscos.

const DIR := "res://assets/sprites/ui/play/"
const G := 108.0
const PX := 3.0               # pixels por ponto das peças de `hurdle` e `disk`
const RUN := ["run_0", "run_1", "run_2", "run_3", "run_4", "run_5", "run_6", "run_7"]
const POSES := {"ball": ["bow", "jump_3", "joy"], "catch": ["open", "jump_2", "joy"], "run": RUN, "air": ["bow", "run_0", "joy"]}
const PIECES := {"ball": ["spark"], "catch": ["spark"], "run": ["hurdle_back", "hurdle_front", "dust"], "air": ["disk", "spark"]}
const TRICKS := ["sit", "paw", "lie_down", "talk", "roll", "jump", "spin"]
const AGAIN := ["talk", "roll", "jump", "spin"]   # repetem o movimento; os outros seguram a pose
const BASKET := 0.3           # pontos por pixel do cestinho
const CYCLE := 3.7            # um gesto e um truque
const DISC := Vector2(29.0, 29.0)
const HAND := "res://assets/sprites/ui/cook_together/hand.png"
const TREATS := ["bone", "apple", "strawberry", "cheese", "gold"]

static var _art: Dictionary = {}   # caminho -> Texture2D, só enquanto o menu está aberto

static var _dog := DogPoses.new("play")

var _c: CanvasItem
var _base := Transform2D.IDENTITY
## De onde as faíscas do gesto saem, em pontos da cena (`INF` = não saem): o adesivo do cartão fica fora da foto.
var sparks_from := Vector2.INF


## Desenhos da cena, do mais ao menos necessário: o menu carrega um por quadro, sem engasgar.
static func paths(id: String) -> PackedStringArray:
	var result: PackedStringArray = []
	if id in TRICKS or id == "show":
		for trick: String in ([id] if id != "show" else TRICKS.slice(0, 3)):
			for i in 8:
				result.append(_dog.file(DogPoses.trick(trick, i)))
		result.append_array([DIR + "spark.png", DIR + "shadow.png", HAND])
		return result
	for pose: String in POSES.get(id, []):
		result.append(_dog.file(pose))
	for file: String in PIECES.get(id, []) + ["shadow"]:
		result.append(DIR + file + ".png")
	if id == "ball":
		result.append(_ball())
	elif id == "catch":
		result.append_array([_basket(), _basket("_front")])
		for kind: String in TREATS:
			result.append(_treat(kind))
	if id != "run":
		result.append(_heart())
	return result


static func _ball() -> String:
	return YardBallUi.DIR + "ball_%s.png" % GameState.ball_skin()


static func _basket(part: String = "") -> String:
	return "res://assets/sprites/ui/yard/rain/basket_%s%s.png" % [GameState.rain_skin(), part]


static func _treat(kind: String) -> String:
	return "res://assets/sprites/ui/yard/rain/treat_%s.png" % kind


static func _heart() -> String:
	return "res://assets/sprites/ui/missions/heart.png"


static func loaded(path: String) -> bool:
	return path == "" or _art.has(path)


static func fetch(path: String) -> Texture2D:
	if path == "":
		return null
	if not _art.has(path):
		_art[path] = load(path) as Texture2D
	return _art[path]


static func release() -> void:
	_art.clear()


## `disc` = mostra o disco do gesto (o cartão que cresce fica sem ele).
func draw(canvas: CanvasItem, id: String, t: float, base: Transform2D, disc: bool = true) -> void:
	_c = canvas
	_base = base
	match id:
		"ball": _ball_act(fposmod(t, 3.6))
		"catch": _rain_act(t)
		"run": _run_act(t)
		"air": _air_act(t)
		"show": _trick_act(TRICKS[int(t / CYCLE) % 3], t, 80.0, G - 8.0, false)
		_: _trick_act(id, t, 102.0, G, disc)
	_c.draw_set_transform_matrix(Transform2D.IDENTITY)


# --- Ajudantes ----------------------------------------------------------------------

static func _span(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


static func _out(p: float) -> float:
	return 1.0 - pow(1.0 - p, 3.0)


## Um arco de 0 a 1 e de volta a 0 entre `a` e `b`: altura do pulo.
static func _hop(t: float, a: float, b: float) -> float:
	return sin(_span(t, a, b) * PI)


## Achatadinho do pouso: x cresce, y encolhe.
static func _squash(t: float, at: float, seconds: float = 0.22, amount: float = 0.16) -> Vector2:
	var p := sin(_span(t, at, at + seconds) * PI) * amount
	return Vector2(1.0 + p, 1.0 - p)


func _put(texture: Texture2D, at: Vector2, area: Vector2, pivot: Vector2, turn: float = 0.0, stretch: Vector2 = Vector2.ONE, alpha: float = 1.0) -> void:
	if texture == null:
		return
	_c.draw_set_transform_matrix(_base * Transform2D(turn, stretch, 0.0, at))
	_c.draw_texture_rect(texture, Rect2(-area * pivot, area), false, Color(1, 1, 1, alpha))


## O Tiro com o pé em (x, y). Devolve onde fica a boca dele.
func _pose(pose: String, x: float, y: float, stretch: Vector2 = Vector2.ONE, turn: float = 0.0, big: float = 1.0) -> Vector2:
	var xf := Transform2D(turn, stretch, 0.0, Vector2(x, y))
	_c.draw_set_transform_matrix(_base * xf)
	_c.draw_texture_rect(fetch(_dog.file(pose)), _dog.box(pose, big), false)
	return xf * _dog.point(pose, "mouth", big)


func _mid(path: String, x: float, y: float, high: float, turn: float = 0.0, alpha: float = 1.0) -> void:
	var texture := fetch(path)
	if texture != null:
		_put(texture, Vector2(x, y), Vector2(high * texture.get_width() / texture.get_height(), high), Vector2(0.5, 0.5), turn, Vector2.ONE, alpha)


func _shadow(x: float, half: float, alpha: float = 0.24) -> void:
	_put(fetch(DIR + "shadow.png"), Vector2(x, G + 1.0), Vector2(half * 2.0, half * 0.5), Vector2(0.5, 0.5), 0.0, Vector2.ONE, alpha)


func _hearts(t: float, x: float, y: float) -> void:
	for i in 3:
		var p := _span(t, i * 0.18, i * 0.18 + 1.0)
		if p > 0.0 and p < 1.0:
			_mid(_heart(), x + (i - 1) * 26.0 + sin(p * 7.0 + i) * 5.0, y - p * 52.0, 17.0 * minf(1.0, p * 5.0), 0.0, 1.0 - _span(p, 0.7, 1.0))


func _burst(t: float, x: float, y: float, reach: float, count: int) -> void:
	var p := t / 0.65
	if p <= 0.0 or p >= 1.0:
		return
	for i in count:
		var a := float(i) / count * TAU + 0.3
		_mid(DIR + "spark.png", x + cos(a) * _out(p) * reach, y + sin(a) * _out(p) * reach, 20.0 * (1.0 - p), p * 3.0)


# --- As quatro brincadeiras ---------------------------------------------------------

## Chama a bolinha, pula, agarra e faz festa.
func _ball_act(u: float) -> void:
	if u < 1.25:
		var q := u / 1.25
		var x := lerpf(176.0, 118.0, q)
		_shadow(x, 11.0)
		_mid(_ball(), x, G - 10.0 - absf(sin(q * PI * 2.5)) * lerpf(78.0, 46.0, q), 31.0, -u * 8.0)
		_shadow(62.0, 40.0)
		_pose("bow", 62.0, G + 2.0, Vector2(1.0, 1.0 + sin(u * 16.0) * 0.02), sin(u * 16.0) * 0.02)
	elif u < 2.15:
		var jump := _hop(u, 1.3, 2.15)
		var x := lerpf(66.0, 84.0, _span(u, 1.3, 1.8))
		_shadow(x, 36.0 - jump * 12.0, 0.2)
		_pose("jump_3", x, G + 4.0 - jump * 14.0, _squash(u, 1.25, 0.16, 0.2))
		var q := _span(u, 1.25, 1.72)
		if u < 1.72:
			_mid(_ball(), lerpf(118.0, 127.0, q), lerpf(G - 50.0, 20.0, _out(q)), 31.0, -u * 8.0)
		else:
			_mid(_ball(), 127.0, 20.0 + (u - 1.72) * 26.0, 31.0)
		_burst(u - 1.72, 127.0, 20.0, 38.0, 8)
	else:
		_shadow(80.0, 40.0)
		_pose("joy", 80.0, G + 2.0 - absf(sin(_span(u, 2.3, 3.2) * TAU)) * 9.0, _squash(u, 2.13))
		var roll := _span(u, 2.15, 2.6)
		_mid(_ball(), lerpf(127.0, 140.0, _out(roll)), lerpf(30.0, G - 14.0, pow(minf(1.0, roll * 1.6), 2.0)), 31.0, roll * 5.0)
		_hearts(u - 2.35, 78.0, 40.0)


func _fall(u: float, kind: int, x: float, from: float, to: float) -> void:
	var p := (u - from) / (to - from)
	if p > 0.0 and p < 1.0:
		_mid(_treat(TREATS[kind]), x, lerpf(-16.0, 76.0, p * (0.6 + 0.4 * p)), 25.0, p * 5.0 + kind)


## O cestinho no chão, na frente dele; `full` petiscos já lá dentro.
func _put_basket(x: float, full: int, bump: float = 0.0) -> void:
	var back := fetch(_basket())
	var area := back.get_size() * BASKET
	var at := Vector2(x, G + 7.0)
	var soft := Vector2(1.0 + bump * 0.1, 1.0 - bump * 0.1)
	_put(back, at, area, Vector2(0.5, 1.0), 0.0, soft)
	for i in full:
		_mid(_treat(TREATS[i % TREATS.size()]), x + [-9.0, 9.0, 0.0, -14.0, 14.0][i % 5], at.y - area.y * 0.86 - [0.0, 1.0, 7.0, 3.0, 3.0][i % 5], 21.0, i * 1.3)
	_put(fetch(_basket("_front")), at, area, Vector2(0.5, 1.0), 0.0, soft)


## Petiscos caem e ele corre de um lado para o outro com o cestinho.
func _rain_act(t: float) -> void:
	var u := fposmod(t, 3.8)
	var lanes := [16.0, 146.0, 34.0, 128.0, 8.0, 152.0]
	for i in 6:
		_mid(_treat(TREATS[i % 5]), lanes[i], lerpf(-14.0, 128.0, fposmod(t * 0.42 + i * 0.37, 1.0)), 17.0, t * 2.0 + i, 0.9)
	if u < 2.35:
		var x := 80.0
		if u > 0.9:
			x = lerpf(80.0, 48.0, _out(_span(u, 0.9, 1.2))) if u < 1.62 else lerpf(48.0, 112.0, _out(_span(u, 1.62, 1.95)))
		var hop := _hop(u, 0.9, 1.2) + _hop(u, 1.62, 1.95)
		var full := int(u > 0.78) + int(u > 1.36) + int(u > 2.08)
		var bump := sin(_span(u, 0.78, 0.98) * PI) + sin(_span(u, 1.36, 1.56) * PI) + sin(_span(u, 2.08, 2.28) * PI)
		_shadow(x, 32.0)
		_pose("jump_2" if hop > 0.0 else "open", x, G + 1.0 - hop * 8.0, Vector2(1.0, 1.0 + sin(u * 9.0) * 0.02 - bump * 0.04))
		_fall(u, 0, 80.0, 0.1, 0.8)
		_fall(u, 1, 48.0, 0.8, 1.38)
		_fall(u, 2, 112.0, 1.5, 2.1)
		_put_basket(x, full, bump)
		_burst(u - 0.78, 80.0, 74.0, 26.0, 5)
		_burst(u - 1.36, 48.0, 74.0, 26.0, 5)
		_burst(u - 2.08, 112.0, 74.0, 26.0, 5)
	else:
		_shadow(80.0, 36.0)
		_pose("joy", 80.0, G + 1.0 - absf(sin(_span(u, 2.5, 3.4) * TAU)) * 8.0, _squash(u, 2.35))
		_put_basket(80.0, 5)
		_burst(u - 2.42, 80.0, 44.0, 66.0, 11)
		_hearts(u - 2.6, 80.0, 36.0)


func _hurdle(x: float, half: String) -> void:
	var texture := fetch(DIR + half + ".png")
	_put(texture, Vector2(x, G + 5.0), texture.get_size() / PX, Vector2(0.5, 44.0 / 48.0))


## Galope com a pista correndo e a barreira: ele passa no meio dela.
func _run_act(t: float) -> void:
	var u := fposmod(t, 2.9)
	var heights := [22.0, 40.0, 58.0, 74.0, 30.0]
	_c.draw_set_transform_matrix(_base)
	for i in 5:
		var p := fposmod(t * 2.1 + i * 0.2, 1.0)
		_c.draw_line(Vector2(170.0 - p * 230.0, heights[i]), Vector2(204.0 - p * 230.0, heights[i]), Color(1, 1, 1, 0.6 * sin(p * PI)), 3.0)
	var hurdle := lerpf(330.0, -110.0, _span(u, 0.5, 2.05))
	var jump := _hop(u, 0.95, 1.62)
	var flying := u > 0.95 and u < 1.62
	_shadow(80.0, 44.0 - jump * 16.0)
	if not flying:
		for i in 3:
			var p := fposmod(t * 3.0 + i / 3.0, 1.0)
			_mid(DIR + "dust.png", 40.0 - p * 34.0, G - 2.0 - p * 10.0, 8.0 + p * 14.0, 0.0, 0.75 * (1.0 - p))
	_hurdle(hurdle, "hurdle_back")
	if flying:
		_pose("run_0", 84.0, G - 2.0 - jump * 30.0, Vector2.ONE, lerpf(-0.12, 0.14, _span(u, 0.95, 1.62)))
	else:
		_pose(RUN[int(t * 15.0) % RUN.size()], 82.0, G + 2.0, _squash(u, 1.6, 0.18, 0.12))
	_hurdle(hurdle, "hurdle_front")


func _disk(x: float, y: float, t: float) -> void:
	var texture := fetch(DIR + "disk.png")
	_put(texture, Vector2(x, y), texture.get_size() / PX, Vector2(0.5, 0.5), -0.2 + sin(t * 22.0) * 0.1)


## Agacha, voa devagar e morde o disco.
func _air_act(t: float) -> void:
	var u := fposmod(t, 3.5)
	if u < 1.05:
		var q := u / 1.05
		var crouch := _span(u, 0.85, 1.05)
		_shadow(66.0, 40.0)
		_pose("bow", 66.0, G + 2.0, Vector2(1.0 + crouch * 0.07, 1.0 - sin(u * 15.0) * 0.025 - crouch * 0.1))
		if q > 0.25:
			var near := _span(q, 0.25, 1.0)
			_disk(lerpf(196.0, 128.0, near), lerpf(66.0, 24.0, near), t)
	elif u < 2.5:
		var p := _span(u, 1.05, 2.5)
		var slow := 0.5 * (1.0 - pow(1.0 - 2.0 * p, 2.0)) if p < 0.5 else 0.5 + 0.5 * pow(2.0 * p - 1.0, 2.0)
		var up := sin(slow * PI)
		var x := lerpf(62.0, 96.0, slow)
		var got := u > 1.62
		_shadow(x, 42.0 - up * 16.0, 0.18)
		if not got:
			var near := _span(u, 1.05, 1.62)
			_disk(lerpf(128.0, 122.0, near), lerpf(24.0, 26.0, near), t)
		var mouth := _pose("run_0", x, G + 2.0 - up * 46.0, Vector2.ONE, lerpf(-0.3, 0.14, slow))
		if got:
			_disk(mouth.x, mouth.y, 0.0)
		_burst(u - 1.62, 126.0, 30.0, 46.0, 9)
	else:
		_shadow(84.0, 40.0)
		var mouth := _pose("joy", 84.0, G + 2.0 - absf(sin(_span(u, 2.62, 3.4) * TAU)) * 8.0, _squash(u, 2.48))
		_disk(mouth.x, mouth.y + 2.0, 0.0)
		_hearts(u - 2.55, 86.0, 36.0)


# --- Os truques ---------------------------------------------------------------------

## O gesto se desenha, as faíscas voam do disco para o Tiro e ele faz o truque.
func _trick_act(trick: String, t: float, x: float, floor_y: float, disc: bool) -> void:
	var u := fposmod(t, CYCLE)
	var again := trick in AGAIN
	var at := (u - 1.25) * 13.0
	var i := 0
	if at > 0.0:
		if again:
			i = int(at) % 8 if at < 16.0 else 0
		else:
			var last := float(DogPoses.trick_last(trick))
			i = int(minf(at, last)) if u < 2.9 else int(maxf(0.0, last - (u - 2.9) * 14.0))
	_shadow(x, 36.0)
	_pose(DogPoses.trick(trick, i), x, floor_y + 2.0 - (_hop(u, 2.75, 3.15) * 9.0 if again else 0.0), Vector2(1.0, 1.0 + sin(t * 3.0) * 0.012))
	var fly := _span(u, 1.05, 1.3)
	var from := DISC if disc else sparks_from
	if from.is_finite() and fly > 0.0 and fly < 1.0:
		for n in 4:
			var q := clampf(fly - n * 0.08, 0.0, 1.0)
			_mid(DIR + "spark.png", lerpf(from.x, x, q), lerpf(from.y, floor_y - 49.0, _out(q)) - sin(q * 3.0) * 8.0, 17.0 - n * 2.0, q * 5.0)
	_burst(u - 1.95, x, floor_y - 68.0, 60.0, 8)
	if disc:
		_gesture(trick, u)


## Só o disco do gesto, com o meio em `at` e este raio, no mesmo tempo da cena.
func gesture(canvas: CanvasItem, id: String, t: float, at: Vector2, radius: float) -> void:
	_c = canvas
	var fit := radius / 20.5
	_base = Transform2D(0.0, Vector2(fit, fit), 0.0, at - DISC * fit)
	_gesture(id, fposmod(t, CYCLE))
	_c.draw_set_transform_matrix(Transform2D.IDENTITY)


## O disco creme com a trilha do gesto (a mesma do jogo) e a mãozinha que a percorre.
func _gesture(trick: String, u: float) -> void:
	var def := TrickPlay.trick_def(trick)
	var color := Color(str(def.color))
	_c.draw_set_transform_matrix(_base)
	_c.draw_circle(DISC, 20.5, color, true, -1.0, true)
	_c.draw_circle(DISC, 17.5, Color("fff9ea"), true, -1.0, true)
	var trail := PackedVector2Array()
	var length := 0.0
	for p: Vector2 in TrickPlay.path(str(def.gesture)):
		trail.append(DISC + p * 11.0)
		if trail.size() > 1:
			length += trail[-1].distance_to(trail[-2])
	_line(trail, Color("ead9b4"))
	var p := smoothstep(0.0, 1.0, _span(u, 0.35, 1.05)) if u < 3.3 else 1.0
	var left := length * p
	var done := PackedVector2Array([trail[0]])
	for n in range(1, trail.size()):
		var step := trail[n - 1].distance_to(trail[n])
		if left <= 0.0:
			break
		done.append(trail[n - 1].lerp(trail[n], minf(1.0, left / maxf(step, 0.001))))
		left -= step
	_line(done, color)
	if p >= 1.0:
		var tip := trail[-1]
		var along := (tip - trail[-4 if trail.size() > 4 else 0]).normalized()
		var side := along.orthogonal()
		_c.draw_colored_polygon(PackedVector2Array([tip + along * 6.0, tip - along * 2.5 + side * 5.0, tip - along * 2.5 - side * 5.0]), color)
	if u > 0.1 and u < 1.2:
		_mid(HAND, done[-1].x + 7.0, done[-1].y + 11.0, 25.0)


func _line(points: PackedVector2Array, color: Color) -> void:
	_c.draw_circle(points[0], 1.9, color, true, -1.0, true)
	_c.draw_circle(points[-1], 1.9, color, true, -1.0, true)
	if points.size() > 1:
		_c.draw_polyline(points, color, 3.8, true)
