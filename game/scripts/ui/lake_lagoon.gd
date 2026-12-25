class_name LakeLagoon
extends RefCounted
## A lagoa viva: descer a isca, passear, chamar o peixe seguindo a patinha dourada e tocar no azul. Porte de
## `tools/lab_briga/lagoa.js` e de `Rope`/`Camera` do `lago.js` (desenho em `docs/plans/pesca_v2/09_LAGOA_VIVA.md`).
## A regra mora no `LakeFishing.Run`; aqui o dedo vai até ele e a cena é desenhada. Mundo em u (y = 0 na superfície);
## na tela: surface + y - câmera.

const STEP := 1.0 / 60.0
## joystick: curso do dedo, raio do prato e raio do botão (u)
const JOY_REACH := 40.0
const JOY_BASE := 56.0
const JOY_KNOB := 32.0
const DOT_STEP := 13.0
const SLICES := 10
const FACE := 0.88  ## tamanho da cara quando ele encara de verdade (dança)

const FOAM := Color("eafcff")
const WAVE := Color("f4fdff")
const LINE := Color("fff3d6")
const LINE_HOT := Color("ffd93b")
const DARK := Color8(3, 14, 44)
const VEIL := Color8(4, 26, 64)
const SHADE := Color8(14, 88, 148)  ## o vulto de quem não liga para a isca
const LANE_EDGE := Color(1.0, 0.91, 0.549, 0.16)
const LANE_FILL := Color(1.0, 0.839, 0.251, 0.2)
const DOT_FILL := Color("ffd640")
const DOT_LIGHT := Color("fff8cf")
const STAR := Color("fff2a8")
const FLY_SPARK := Color("ffe680")
const WAIT_TRACK := Color(0.02, 0.11, 0.216, 0.5)
const JOY_FILL := Color("0a2a4c")
const JOY_FILL_BAD := Color("5c120e")
const JOY_WOOD := Color("c98a45")
const JOY_WOOD_BAD := Color("e8553f")
const JOY_RIM := Color("f2c98a")
const JOY_RIM_BAD := Color("ffb3a4")
const KNOB := Color("ffe9bd")
const KNOB_LIVE := Color("ffd95e")
const KNOB_BAD := Color("ff6b52")
const KNOB_SHINE := Color(1, 1, 1, 0.75)


## Linha de pesca: corda de Verlet da ponta da vara até a argola da isca. No ar cai; na água fica leve e atrasa.
class Rope:
	extends RefCounted
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	var oxs := PackedFloat32Array()
	var oys := PackedFloat32Array()

	func _init(n := 18) -> void:
		xs.resize(n)
		ys.resize(n)
		oxs.resize(n)
		oys.resize(n)

	func reset(tip: Vector2, end: Vector2) -> void:
		var n := xs.size() - 1
		for i in n + 1:
			var p := tip.lerp(end, float(i) / n)
			xs[i] = p.x
			ys[i] = p.y
			oxs[i] = p.x
			oys[i] = p.y

	func step(tip: Vector2, end: Vector2, slack := 1.035) -> void:
		var px := xs
		var py := ys
		var n := px.size() - 1
		var seg := tip.distance_to(end) * slack / n + 0.4
		for i in range(1, n):
			var x := px[i]
			var y := py[i]
			var wet := y > 0.0
			var drag := 0.9 if wet else 0.985
			px[i] = x + (x - oxs[i]) * drag
			py[i] = y + (y - oys[i]) * drag + (40.0 if wet else 900.0) * STEP * STEP
			oxs[i] = x
			oys[i] = y
		for k in 14:
			px[0] = tip.x
			py[0] = tip.y
			px[n] = end.x
			py[n] = end.y
			for i in n:
				var dx := px[i + 1] - px[i]
				var dy := py[i + 1] - py[i]
				var d := maxf(0.01, sqrt(dx * dx + dy * dy))
				if d <= seg:
					continue
				var e := (d - seg) / d
				var wa := 0.0 if i == 0 else (1.0 if i + 1 == n else 0.5)
				var wb := 0.0 if i + 1 == n else (1.0 if i == 0 else 0.5)
				px[i] += dx * e * wa
				py[i] += dy * e * wa
				px[i + 1] -= dx * e * wb
				py[i + 1] -= dy * e * wb
		px[0] = tip.x
		py[0] = tip.y
		px[n] = end.x
		py[n] = end.y
		xs = px
		ys = py


## Câmera na altura da isca. `y` = quantos u do mundo já subiram. `at` = altura da isca na tela (0 a 1).
class Camera:
	extends RefCounted
	var y := 0.0
	var py := 0.0
	var v := 0.0
	var draw_y := 0.0  ## entre um passo e outro

	func step(bait_y: float, vel_y: float, height: float, surface: float, floor_y: float, at: float) -> void:
		py = y
		var w := 7.5
		var goal := clampf(bait_y + clampf(vel_y * 0.14, -70.0, 90.0) + surface - height * at, 0.0, maxf(0.0, floor_y - (height - surface)))
		v += (w * w * (goal - y) - 2.0 * w * v) * STEP
		y += v * STEP
		# a isca nunca sai da tela, por mais rápido que vá
		var high := bait_y + surface - (height - 164.0)
		var low := bait_y + surface - 120.0
		if y < high:
			y = high
			v = maxf(v, vel_y)
		if y > low and low > 0.0:
			y = low
			v = minf(v, vel_y)
		y = maxf(0.0, y)


## Enfeite de cada peixe: onda, virada, cara de frente.
class FishView:
	extends RefCounted
	var k := 0.0  ## 0 vulto, 1 na frente
	var face_s := 1.0
	var rot := 0.0
	var phase := 0.0
	var amp := 2.2
	var mood := "swim"
	var age := 9.0
	var front := -1.0  ## há quanto tempo está de frente (-1 = de lado)
	var back := 9.0
	var hop := 9.0
	var ox := 0.0  ## quanto a cara se afastou para abrir lugar
	var oy := 0.0


## Uma bolinha do caminho dourado.
class Dot:
	extends RefCounted
	var s := 0.0
	var x := 0.0
	var y := 0.0
	var pop := false
	var small := 0.0
	var last := false


var scene: LakeScene
var word := ""
var freeze := ""  ## "toque" | "solte": a primeira vez congela
var joy_at := Vector2(180, 0)  ## centro do joystick (u)
var joy_on := false

var _rope := Rope.new()
var _cam := Camera.new()
var _clock := 0.0
var _acc := 0.0
var _alpha := 1.0
var _view := {}  ## LakeCall.Fish -> FishView
var _dots: Array[Dot] = []
var _falling: Array[Dictionary] = []
var _coins: Array[Dictionary] = []
var _opened: Array[Dictionary] = []  ## baús abertos, sumindo
var _lane: Array = []  ## polígonos da faixa do caminho: [borda, miolo]
var _lane_far := 0
var _sighted := {}
var _prize_icons: Array = []  ## ícone por bolha (null = moeda ou baú)
var _float_art := ""

var _color := LakePen.CREAM
var _word_age := 0.0
var _scare_t := 0.0
var _lost_t := 0.0
var _lost_word := ""
var _plop_t := 0.0
var _heave := 0.0
var _bait_rot := 0.0
var _bait_rot_v := 0.0
var _cards_drop := 0.0
var _veil := 0.0
var _red := 0.0
var _idle_air := 0.0
var _idle_water := 0.0
var _far := 0.0
var _wet_for := 0.0
var _call_age := 9.0
var _calls := 0
var _stop_word := false
var _blue_age := -1.0
var _tap_at := -9.0
var _paw_from := Vector2.INF
var _paw_born := 9.0
var _paw_hop := 9.0
var _perfect := false
var _clean := false
var _bait_pop := 9.0

var _pressed_on := ""
var _travel := 0.0
var _finger := Vector2.ZERO
var _holding := false

var _joy_k := Vector2.ZERO
var _joy_press := 0.0
var _joy_a := 0.0
var _joy_aim := 0.0
var _joy_aim_a := 0.0
var _joy_aimed := false
var _joy_placed := false
var _demo := Vector2.ZERO  ## para onde a mãozinha empurra o joystick
var _demo_a := 0.0

# a subida até a briga
var _rise: LakeCall.Fish
var _rise_t := 0.0
var _rise_cam := 0.0
var _rise_from := Vector2.ZERO
var _rise_dur := 0.5
var _gone := false

# a isca (ou ajuda) voando da caixa até a linha
var _fly_kind := ""
var _fly_from := Vector2.ZERO
var _fly_art := ""
var _fly_t := 0.0
var _fly_dur := 0.36


func _init(p_scene: LakeScene) -> void:
	scene = p_scene


func begin() -> void:
	var lake := scene.run.lake
	_rope = Rope.new()
	_cam = Camera.new()
	_view.clear()
	_dots.clear()
	_falling.clear()
	_coins.clear()
	_opened.clear()
	_lane.clear()
	_sighted.clear()
	_acc = 0.0
	_alpha = 1.0
	freeze = ""
	word = ""
	_color = LakePen.CREAM
	_word_age = 0.0
	_scare_t = 0.0
	_lost_t = 0.0
	_plop_t = 0.0
	_heave = 0.0
	_bait_rot = 0.0
	_bait_rot_v = 0.0
	_cards_drop = 0.0
	_veil = 0.0
	_red = 0.0
	_idle_air = 0.0
	_idle_water = 0.0
	_far = 0.0
	_wet_for = 0.0
	_call_age = 9.0
	_blue_age = -1.0
	_tap_at = -9.0
	_paw_from = Vector2.INF
	_paw_born = 9.0
	_paw_hop = 9.0
	_bait_pop = 9.0
	_pressed_on = ""
	_travel = 0.0
	_holding = false
	joy_on = false
	_joy_k = Vector2.ZERO
	_joy_press = 0.0
	_joy_a = 0.0
	_joy_aim_a = 0.0
	_joy_aimed = false
	_joy_placed = false
	_demo_a = 0.0
	_rise = null
	_gone = false
	_fly_kind = ""
	_float_art = LakeArt.float_piece(GameState.lake_float())
	_prize_icons.clear()
	for bubble: Dictionary in scene.run.bubbles:
		var items: Dictionary = bubble.items
		_prize_icons.append(null if items.is_empty() else Database.item_icon(str(items.keys()[0])))
	scene.bench.reset()
	scene.pup.reset("holder", "wag")
	scene.pup.update(0.0, {"hold": "holder", "pose": "wag", "rod": str(scene.run.plan.rod)})
	_rope.reset(_tip_world(), Vector2(lake.bait_x, lake.bait_y))


# --- Lugares na tela ------------------------------------------------------------------------------------------------

func _sy(y: float) -> float:
	return scene.surface + y - _cam.draw_y


func _paw_home() -> Vector2:
	return Vector2(180.0, scene.height - 104.0 - scene.safe_bottom)


## O joystick mora embaixo, onde o polegar alcança; com os cartões na tela, em cima deles.
func _joy_home() -> Vector2:
	var lake := scene.run.lake
	if lake.phase != "air" or lake.reeling:
		return _paw_home()
	# Com a plaquinha da caixa aberta, sobe um pouco para não ficar por baixo dela.
	return Vector2(180.0, scene.bench.top() - 68.0 - (34.0 if scene.bench.telling() else 0.0))


## A ponta da vara no mundo (a corda nasce aqui).
func _tip_world() -> Vector2:
	return Vector2(scene.pup.tip.x, scene.pup.tip.y - scene.surface)


func _sway() -> float:
	if scene.run.lake.phase != "air" or scene.reduced:
		return 0.0
	return sin(_clock * 1.8) * 5.0 * (0.3 if _holding else 1.0)


## A isca entre um passo e outro do motor.
func _bait_now() -> Vector2:
	var lake := scene.run.lake
	return Vector2(lerpf(lake.bait_px, lake.bait_x, _alpha) + _sway(), lerpf(lake.bait_py, lake.bait_y, _alpha))


func _view_of(f: LakeCall.Fish) -> FishView:
	var v: FishView = _view.get(f)
	if v == null:
		v = FishView.new()
		v.k = 1.0 if f.front else 0.0
		v.face_s = f.face
		v.phase = randf() * 7.0
		v.mood = f.mood
		_view[f] = v
	return v


# --- Eventos do motor -----------------------------------------------------------------------------------------------

func _events() -> void:
	var lake := scene.run.lake
	if lake.events.is_empty():
		return
	var list := lake.events.duplicate()
	lake.events.clear()
	var fx := scene.fx
	for e: Dictionary in list:
		var bx := lake.bait_x
		var by := _sy(lake.bait_y)
		match str(e.type):
			"plop":
				var big := lerpf(56.0, 104.0, clampf(absf(e.v) / 900.0, 0.0, 1.0))
				var x := float(e.x)
				var y := _sy(0.0)
				fx.add("splash", x, y, {"r": big, "life": 0.55})
				fx.add("ring", x, y, {"life": 0.45})
				if not scene.reduced:
					for i in 9:
						fx.add("dot", x + (randf() - 0.5) * 30.0, y, {"vx": (randf() - 0.5) * 190.0, "vy": -90.0 - randf() * 130.0, "g": 620.0,
								"color": FOAM, "r": 2.4 + randf() * 2.6, "life": 0.5})
				fx.drops(x, y + 34.0, 8, 36.0)
				_plop_t = 0.7
				scene.pup.hop(12.0)
				scene.pup.kick(-6.0)
				scene.learn("dropped")
			"out":
				var x := float(e.x)
				fx.drops(x, _sy(0.0) + 8.0, 6, 30.0)
				if not scene.reduced:
					for i in 5:
						fx.add("dot", x + (randf() - 0.5) * 20.0, _sy(0.0) - 4.0, {"vx": (randf() - 0.5) * 60.0, "vy": -40.0 - randf() * 80.0,
								"g": 700.0, "color": FOAM, "r": 2.4, "life": 0.45})
			"prize":
				_burst_prize(int(e.n), float(e.x), _sy(e.y))
			"call":
				_start_path()
			"wait":
				if lake.dance != null and lake.dance.wait_dur >= 0.3:
					var stops := scene.count("stops")
					_stop_word = stops < 3
					scene.learn("stops", stops + 1)
			"go":
				_paw_hop = 0.0
				_stop_word = false
			"red":
				scene.shake = maxf(scene.shake, 0.12)
			"letgo":
				if lake.dance != null:
					fx.sparks(lake.dance.paw_x, _sy(lake.dance.paw_y), LakePen.SUN, 9, 34.0, 90.0)
			"scare":
				_scare_t = 0.9
				scene.pup.hop(9.0)
				scene.shake = maxf(scene.shake, 0.28)
				fx.drops(bx, by, 12, 90.0)
			"lost":
				if str(e.why) != "scare":
					_lost_t = 1.4
					_lost_word = "Demorou!" if str(e.why) == "spit" else "Foi embora!"
				_drop_path()
			"bite":
				_blue_age = 0.0
				_tap_at = -9.0
				_paw_from = Vector2(lake.dance.paw_x, _sy(lake.dance.paw_y)) if lake.dance != null else Vector2(bx, by)
				fx.add("splash", bx, by + 8.0, {"r": 58.0, "life": 0.35})
				fx.drops(bx, by, 8, 60.0)
				scene.shake = maxf(scene.shake, 0.18)
				_drop_path()
			"hooked":
				_hooked(e)


func _burst_prize(n: int, x: float, y: float) -> void:
	var fx := scene.fx
	fx.add("ring", x, y, {"life": 0.3})
	fx.drops(x, y, 7, 30.0)
	fx.sparks(x, y, LakePen.SUN, 6, 14.0, 90.0)
	var bubble: Dictionary = scene.run.bubbles[n]
	if bool(bubble.chest):
		_opened.append({"x": x, "y": y, "t": 0.0})
		fx.sparks(x, y, FLY_SPARK, 12, 24.0, 130.0)
		return
	var icon: Texture2D = _prize_icons[n]
	var amount := int(bubble.coins)
	if icon != null:
		amount = int((bubble.items as Dictionary).values()[0])
	_coins.append({"x": x, "y": y, "t": 0.0, "text": "+%d" % amount, "icon": icon})


# --- O caminho dourado ----------------------------------------------------------------------------------------------

func _start_path() -> void:
	var c := scene.run.lake.dance
	_call_age = 0.0
	_far = 0.0
	_paw_born = 0.0
	_stop_word = false
	_calls = scene.count("calls")
	scene.learn("calls", _calls + 1)
	scene.learn("called")
	_dots.clear()
	_lane.clear()
	_lane_far = 0
	var n := maxi(2, floori(c.total / DOT_STEP))
	for i in range(1, n + 1):
		var d := Dot.new()
		d.s = c.total if i == n else i * c.total / n
		var p := _point_at(c, d.s)
		d.x = p.x
		d.y = p.y
		d.last = i == n
		_dots.append(d)


## Ponto do caminho a `s` u do começo (só leitura, sem mexer no motor).
func _point_at(c: LakeCall.Dance, s: float) -> Vector2:
	var i := clampi(c.lens.bsearch(s), 1, c.lens.size() - 1)
	var a := c.lens[i - 1]
	var b := c.lens[i]
	var k := clampf((s - a) / (b - a), 0.0, 1.0) if b > a else 0.0
	return Vector2(lerpf(c.xs[i - 1], c.xs[i], k), lerpf(c.ys[i - 1], c.ys[i], k))


func _drop_path() -> void:
	for d in _dots:
		if not d.pop:
			_falling.append({"x": d.x, "y": d.y, "t": 0.0, "v": 20.0 + randf() * 30.0, "r": 8.0 if d.last else 4.6})
	_dots.clear()


## A faixa por onde a isca passa, como um traço só (sem somar a transparência nas curvas); ela cresce nos primeiros 0,4 s.
func _build_lane() -> void:
	var c := scene.run.lake.dance
	var far := mini(c.xs.size(), maxi(2, floori(c.xs.size() * clampf(_call_age / 0.4, 0.0, 1.0))))
	if far == _lane_far:
		return
	_lane_far = far
	var points := PackedVector2Array()
	for i in far:
		var p := Vector2(c.xs[i], c.ys[i])
		if points.is_empty() or p.distance_squared_to(points[-1]) > 4.0 or i == far - 1:
			points.append(p)
	var wide := 58.0 if scene.run.lake.help == "float" else 30.0  # com a Boinha, bem mais larga
	_lane = [_stroke_shape(points, wide + 5.0), _stroke_shape(points, wide)]


static func _stroke_shape(points: PackedVector2Array, width: float) -> Array[PackedVector2Array]:
	var parts: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []
	for shape in Geometry2D.offset_polyline(points, width * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
		if Geometry2D.is_polygon_clockwise(shape):
			holes.append(shape)
		else:
			parts.append(shape)
	# Volta fechada deixa um buraco: corta a forma ao meio dele, e nenhum pedaço fica com buraco.
	for hole in holes:
		var cx := 0.0
		for p in hole:
			cx += p.x
		cx /= hole.size()
		var next: Array[PackedVector2Array] = []
		for part in parts:
			for side: Vector2 in [Vector2(-1000.0, cx), Vector2(cx, 1500.0)]:
				var half := PackedVector2Array([Vector2(side.x, -1000), Vector2(side.y, -1000), Vector2(side.y, 2000), Vector2(side.x, 2000)])
				for piece in Geometry2D.intersect_polygons(part, half):
					for rest in Geometry2D.clip_polygons(piece, hole):
						if not Geometry2D.is_polygon_clockwise(rest):
							next.append(rest)
		parts = next
	return parts.filter(func(part: PackedVector2Array) -> bool: return not Geometry2D.triangulate_polygon(part).is_empty())


func _draw_dot(pen: LakePen, x: float, y: float, r: float, a := 1.0) -> void:
	pen.alpha = a
	pen.disc(x, y, r * 28.0 / 24.0, LakePen.INK)
	pen.disc(x, y, r * 20.0 / 24.0, DOT_FILL)
	pen.disc(x - r * 7.0 / 24.0, y - r * 8.0 / 24.0, r * 7.0 / 24.0, DOT_LIGHT)
	pen.alpha = 1.0


## Bolinhas caindo e estourando (parte que anda).
func _update_path(delta: float, slow: float) -> void:
	for i in range(_falling.size() - 1, -1, -1):
		var f := _falling[i]
		f.t += delta
		f.y += f.v * delta
		if f.t >= 0.3:
			_falling.remove_at(i)
	var lake := scene.run.lake
	var c := lake.dance
	if c == null or lake.phase != "call":
		return
	_build_lane()
	var n := _dots.size()
	for i in n:
		var d := _dots[i]
		if d.pop or _call_age - 0.4 * i / n <= 0.0:
			continue
		var passed := d.s <= c.s + 0.5
		if passed and Vector2(lake.bait_x - d.x, lake.bait_y + float(lake.base.hang) - d.y).length() < 34.0:
			d.pop = true
			scene.fx.add("gold", d.x, _sy(d.y), {"life": 0.25})
			scene.fx.sparks(d.x, _sy(d.y), LakePen.SUN, 2, 5.0, 80.0)
			continue
		d.small = move_toward(d.small, 1.0 if passed else 0.0, slow * 6.0)


func _draw_path(pen: LakePen) -> void:
	for f in _falling:
		_draw_dot(pen, f.x, _sy(f.y), f.r, 1.0 - float(f.t) / 0.3)
	var lake := scene.run.lake
	var c := lake.dance
	if c == null or lake.phase != "call":
		return
	if _lane.size() == 2:
		pen.save()
		pen.move(0.0, _sy(0.0))
		for part: PackedVector2Array in _lane[0]:
			pen.poly(part, LANE_EDGE)
		for part: PackedVector2Array in _lane[1]:
			pen.poly(part, LANE_FILL)
		pen.restore()
	var n := _dots.size()
	var wave := fmod(_clock, 0.9) * 180.0
	for i in n:
		var d := _dots[i]
		var born := clampf((_call_age - 0.4 * i / n) / 0.16, 0.0, 1.0)
		if d.pop or born <= 0.0:
			continue
		var passed := d.s <= c.s + 0.5
		var grow := 1.0
		if not scene.reduced and not passed:
			var gap := fposmod(d.s - wave, 162.0)
			grow = 1.0 + 0.35 * clampf(1.0 - minf(gap, 162.0 - gap) / 22.0, 0.0, 1.0)
		var r := (8.0 if d.last else 4.6) * (LakeFx.back_out(born) if born < 1.0 and not scene.reduced else born) * grow * (1.0 - 0.45 * d.small)
		if grow > 1.12:
			pen.glow("gold", d.x, _sy(d.y), r * 3.0, 0.5)
		_draw_dot(pen, d.x, _sy(d.y), maxf(0.1, r), 1.0 - 0.6 * d.small)
	# onde ele vai parar
	for stop: Array in c.stops:
		if float(stop[1]) < 0.3:
			continue  # as paradinhas do poraquê não aparecem
		var p := _point_at(c, stop[0])
		pen.alpha = clampf(_call_age / 0.4, 0.0, 1.0)
		pen.ring(p.x, _sy(p.y), 11.0, 6.0, LakePen.INK)
		pen.ring(p.x, _sy(p.y), 11.0, 3.0, LakePen.SUN)
		pen.alpha = 1.0


## `under`: só o brilho, desenhado antes do peixe para não lavar a cor dele.
func _draw_paw(pen: LakePen, under: bool) -> void:
	var lake := scene.run.lake
	var c := lake.dance
	if c == null or lake.phase != "call":
		return
	var x := lerpf(c.paw_px, c.paw_x, _alpha)
	var y := _sy(lerpf(c.paw_py, c.paw_y, _alpha))
	var born := clampf(_paw_born / 0.22, 0.0, 1.0)
	var away := not c.on_now and c.lead <= 0.0
	var wide := 56.0 * (1.0 if scene.reduced else LakeFx.back_out(born))
	var id := "hold"
	var danger := c.danger
	var stopped := c.wait > 0.0 and c.wait_dur >= 0.3
	if danger > 0:
		if danger == 2 or freeze == "solte" or scene.reduced or floori(_clock * 16.0) % 2 == 0:
			id = "duel_paw_red"
		if under:
			pen.glow("red", x, y, 66.0, 0.9 if danger == 2 else 0.6)
		if danger == 2 and not scene.reduced:
			x += sin(_clock * 55.0) * 1.6
	else:
		if away:
			wide = 56.0 + 10.0 * clampf(_far / 0.4, 0.0, 1.0) + (0.0 if scene.reduced else sin(_clock * 9.0) * 3.0)
		if stopped and not scene.reduced:
			wide *= 1.0 + 0.07 * sin(_clock * 10.0)
		if _paw_hop < 0.25 and not scene.reduced:
			y -= sin(PI * _paw_hop / 0.25) * 12.0
		if under:
			pen.glow("gold", x, y, wide * (1.05 if c.on_now else 0.82), 0.95 if c.on_now else 0.6)
	if under:
		return
	pen.piece(id, x, y, maxf(1.0, wide))
	if stopped and danger == 0:  # o anel enche até a hora de andar
		var k := clampf(1.0 - c.wait / c.wait_dur, 0.0, 1.0)
		pen.ring(x, y, 39.0, 9.0, WAIT_TRACK)
		if k > 0.01:
			pen.ring(x, y, 39.0, 8.0, LakePen.INK, -PI * 0.5, -PI * 0.5 + TAU * k)
			pen.ring(x, y, 39.0, 4.6, LakePen.SUN, -PI * 0.5, -PI * 0.5 + TAU * k)


# --- Peixes ---------------------------------------------------------------------------------------------------------

## Corpo em fatias emendadas: a cauda ondula e a cabeça fica firme. (0, 0) do que está valendo = o centro do peixe.
func _swim(pen: LakePen, id: String, size: float, phase: float, amp: float, tint := Color.WHITE) -> void:
	var s := LakeArt.size(id)
	var center := LakeArt.anchor(id, "center")
	if scene.reduced or amp <= 0.0:
		pen.stamp(id, center, tint)
		return
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var us := PackedFloat32Array()
	for i in SLICES + 1:
		var u := 1.0 - float(i) / SLICES
		var dy := amp / size * pow(u, 1.7) * sin(phase - 3.2 * u)
		var x := s.x * i / SLICES - center.x
		top.append(Vector2(x, dy - center.y))
		bottom.append(Vector2(x, s.y - center.y + dy))
		us.append(float(i) / SLICES)
	pen.ribbon(id, top, bottom, us, tint)


## Onde o peixe está agora, na tela (`at`), e a boca dele (`mouth`).
func _fish_at(f: LakeCall.Fish) -> Dictionary:
	var v := _view_of(f)
	var art := LakeArt.fish_piece(f.id)
	var size := LakeArt.swim_scale(f.id)
	var half := LakeArt.size(art).x * size * 0.5
	var at := Vector2(clampf(lerpf(f.px, f.x, _alpha), half + 2.0, 358.0 - half), _sy(lerpf(f.py, f.y, _alpha)))
	var from_center := LakeArt.anchor(art, "mouth") - LakeArt.anchor(art, "center")
	var dir := 1.0 if v.face_s >= 0.0 else -1.0
	return {"at": at, "size": size, "mouth": at + Vector2(from_center.x * size * dir, from_center.y * size + sin(v.rot) * from_center.x * size)}


func _is_front(f: LakeCall.Fish, i: int) -> bool:
	var c := scene.run.lake.dance
	return f.mood == "stare" or (c != null and c.i == i and c.danger == 2)


func _update_fish(delta: float) -> void:
	var lake := scene.run.lake
	var fx := scene.fx
	for i in lake.fish.size():
		var f := lake.fish[i]
		var v := _view_of(f)
		var speed := Vector2(f.vx, f.vy).length()
		var dancing := lake.dance != null and lake.dance.i == i
		v.k = move_toward(v.k, 1.0 if f.front else 0.0, delta / 0.35)
		v.phase += delta * (3.0 + speed * 0.075)
		v.amp = 2.2 + minf(5.0, speed * 0.03)
		v.face_s = float(f.face) if scene.reduced else move_toward(v.face_s, f.face, delta * 12.5)
		v.age += delta
		v.back += delta
		v.hop += delta
		var want := clampf(f.vy / (absf(f.vx) + 60.0), -0.45, 0.45)
		if (f.mood == "look" or dancing) and lake.phase != "air":
			want = clampf(atan2(lake.bait_y + 14.0 - f.y, absf(lake.bait_x - f.x) + 30.0), -0.45, 0.45)
		v.rot += (want - v.rot) * minf(1.0, delta * 8.0)
		var mood := f.mood
		if mood != v.mood:
			var y := _sy(f.y)
			if mood == "look" and f.front:
				v.hop = 0.0
				fx.drops(f.x + f.face * 36.0, y - 14.0, 2, 12.0)
			if mood == "dodge":
				fx.drops(f.x, y, 6, 50.0)
			v.mood = mood
			v.age = 0.0
		if mood == "leave" and randf() < delta * 24.0:
			fx.drops(f.x - f.face * 40.0, _sy(f.y), 1, 16.0)
		if _is_front(f, i):
			v.front = 0.0 if v.front < 0.0 else v.front + delta
		elif v.front >= 0.0:
			v.front = -1.0
			v.back = 0.0
		# Primeira vez que um peixe da frente aparece: entra no almanaque.
		if f.front and scene.game.trial == "" and not _sighted.has(f.id) and f.x > 0.0 and f.x < 360.0 and _sy(f.y) > 0.0 and _sy(f.y) < scene.height:
			_sighted[f.id] = true
			GameState.note_fish_sighted(f.id)


func _draw_front(pen: LakePen, f: LakeCall.Fish, x: float, y: float, age: float, size: float, a: float) -> void:
	var id := LakeArt.face_piece(f.id)
	if not pen.ready(id):
		return
	var pop := 1.0
	var wx := 1.0
	var wy := 1.0
	var tilt := 0.0
	if not scene.reduced:
		if age >= 0.09 and age < 0.19:
			pop = lerpf(0.5, 1.14, (age - 0.09) / 0.1)
		elif age >= 0.19 and age < 0.27:
			pop = lerpf(1.14, 1.0, (age - 0.19) / 0.08)
		var jelly := sin(age * 34.0) * exp(-age * 9.0) * 0.16  # gelatina depois do estouro
		wx = 1.0 + jelly
		wy = 1.0 - jelly
		tilt = sin(age * 3.2) * 0.12 * smoothstep(0.25, 0.5, age)
	var s := LakeArt.size(id)
	var scale := size * pop
	var fx := clampf(x, s.x * scale / 2.0 + 4.0, 356.0 - s.x * scale / 2.0)
	pen.save()
	pen.alpha = a
	pen.move(fx, y)
	pen.turn(tilt)
	pen.grow(scale * wx, scale * wy)
	pen.stamp(id, LakeArt.anchor(id, "center"))
	pen.restore()
	if f.id == "fish_pintado":  # no fundo os olhos brilham
		var ey := y - s.y * scale * 0.08
		pen.glow("gold", fx, ey, 46.0 * pop, 0.4)
		pen.piece("eyes_dark", fx, ey, 66.0 * pop, 0.9, wx, wy, tilt)


func _draw_fish(pen: LakePen, f: LakeCall.Fish, i: int, a: float) -> void:
	var lake := scene.run.lake
	var v := _view_of(f)
	var where := _fish_at(f)
	var at: Vector2 = where.at
	var x := at.x
	var y := at.y
	if y < -90.0 or y > scene.height + 90.0:
		return
	var size: float = where.size
	var dancing := lake.dance != null and lake.dance.i == i
	var art := LakeArt.fish_piece(f.id)
	if v.k < 1.0:  # vulto: não liga para esta isca
		var s := size * 0.9 * (1.0 + 0.1 * v.k)
		var side := maxf(0.12, v.face_s) if v.face_s >= 0.0 else minf(-0.12, v.face_s)
		pen.save()
		pen.alpha = 0.34 * (1.0 - v.k)
		pen.move(x, y)
		pen.turn(v.rot * (1.0 if side > 0.0 else -1.0))
		pen.grow(side * s, s)
		pen.stamp(art, LakeArt.anchor(art, "center"), SHADE)
		pen.restore()
		pen.alpha = 1.0
		if v.k <= 0.0:
			return
	var front := v.front >= 0.0
	if front and (v.front >= 0.09 or scene.reduced):
		var c := lake.dance if dancing else null
		v.ox = 0.0
		v.oy = 0.0
		if c != null:  # a cara cresce e abre lugar: nunca atrás da patinha nem da isca
			var px := c.paw_x
			var py := _sy(c.paw_y)
			var half := LakeArt.size(LakeArt.face_piece(f.id)).x * FACE / 2.0
			var room := half + 34.0
			var side := 1.0 if x >= px else -1.0
			var fits := func(q: float) -> bool: return px + q * (room + half) <= 356.0 and px + q * (room + half) >= 4.0
			if not fits.call(side) and fits.call(-side):
				side = -side
			var tx := clampf(px + side * room, half + 4.0, 356.0 - half)
			var gap := absf(tx - px)
			var ty := py + (1.0 if y > py else -1.0) * sqrt(room * room - gap * gap) * 0.8 if gap < room else lerpf(y, py, 0.5)
			var k := smoothstep(0.06, 0.2, v.front)
			v.ox = (tx - x) * k
			v.oy = (ty - y) * k
			x += v.ox
			y += v.oy
		_draw_front(pen, f, x, y, v.front, FACE if c != null else size * 1.15, a * v.k)
		pen.alpha = 1.0
		return
	if not front and v.back < 0.3 and v.ox != 0.0:  # volta macio para o lugar dele
		var k := 1.0 - smoothstep(0.0, 0.3, v.back)
		x += v.ox * k
		y += v.oy * k
	var sx := 1.0
	var sy := 1.0
	var shake := 0.0
	if f.mood == "look" and f.front:
		sx = 1.04
		sy = 1.04
		if v.hop < 0.25 and not scene.reduced:
			y -= sin(PI * v.hop / 0.25) * 5.0
	if f.mood == "dodge":
		sx = 1.12
		sy = 0.9
	if front:
		sx = lerpf(1.0, 0.15, clampf(v.front / 0.09, 0.0, 1.0))
	elif dancing and lake.dance.danger == 1:  # freia e vai girando
		sx = lerpf(0.2, 1.0, clampf(lake.dance.phase_left / lake.dance.phase_dur, 0.0, 1.0))
	elif v.back < 0.16 and not scene.reduced:
		sx = lerpf(0.15, 1.0, LakeFx.back_out(v.back / 0.16))
	if f.mood == "scared" and not scene.reduced:
		shake = sin(_clock * 70.0) * 3.0
	if lake.state == "hooked" and f == _rise:
		art = LakeArt.fish_piece(f.id, true)
	var dir := maxf(0.12, v.face_s) if v.face_s >= 0.0 else minf(-0.12, v.face_s)
	pen.save()
	pen.alpha = a * v.k
	pen.move(x + shake, y)
	pen.turn(v.rot * (1.0 if dir > 0.0 else -1.0))
	pen.grow(dir * size * sx, size * sy)
	_swim(pen, art, size, v.phase, v.amp)
	pen.restore()
	pen.alpha = 1.0
	var tall := LakeArt.size(art).y * size
	if f.mood == "scared":
		pen.piece("anger", x + 20.0 * dir, y - tall * 0.45 - 8.0, 26.0 * (1.0 if scene.reduced else 1.0 + 0.1 * sin(_clock * 12.0)))
	elif f.front and not dancing and not front and f.plan >= 0:
		var rarity := int(scene.run.plan.fish[f.plan].rarity)
		if rarity >= 2:  # raro: a conchinha boia em cima do dorso
			var bob := 0.0 if scene.reduced else sin(_clock * 2.4 + v.phase * 0.2) * 2.0
			pen.piece("rare_%d" % mini(rarity, 3), x, y - tall * 0.42 - 9.0 + bob, 17.0, a * v.k)


# --- Água, margem, Tiro, vara, linha e isca -------------------------------------------------------------------------

func _draw_water(pen: LakePen) -> void:
	var top := _sy(0.0)
	pen.water(top, scene.height)
	var deep := (_cam.draw_y + scene.height / 2.0 - scene.surface) / 1000.0
	var dark := clampf((deep - 0.5) * 0.6, 0.0, 0.42)
	if dark > 0.005:
		pen.rect(0.0, maxf(0.0, top), 360.0, scene.height, Color(DARK, dark))
		if dark > 0.05:
			var b := _bait_now()
			pen.glow("gold", b.x, _sy(b.y) + 14.0, 130.0, dark * 0.7)


func _wave(x: float, speed: float) -> float:
	if scene.reduced:
		return scene.surface
	return scene.surface + sin(x / 23.0 + _clock * speed) * 1.6 + sin(x / 9.0 - _clock * speed * 1.7) * 1.6 * 0.35


func _draw_shore(pen: LakePen) -> void:
	if _cam.draw_y >= scene.surface + 70.0:
		return
	pen.save()
	pen.move(0.0, -_cam.draw_y)
	pen.shore(scene.surface)
	# linha d'água: [deslocamento, altura, pressa, largura, transparência]
	for row: Array in [[0.0, 0.0, 2.4, 2.2, 0.9], [40.0, 7.0, -1.8, 1.4, 0.4]]:
		var points := PackedVector2Array([Vector2(0.0, _wave(row[0], row[2]) + row[1])])
		for x in range(12, 361, 12):
			points.append(Vector2(x, _wave(x + row[0], row[2]) + row[1]))
		pen.alpha = row[4]
		pen.line(points, row[3], WAVE)
	pen.alpha = 1.0
	pen.jetty(scene.surface)
	scene.pup.draw(pen)
	pen.restore()


## O Tiro acompanha: olha a isca no ar, olha a água quando ela desce, pula no "tchibum" e corre para a vara quando fisga.
func _puppy(delta: float) -> void:
	var lake := scene.run.lake
	var pup := scene.pup
	var air := lake.phase == "air"
	var w := {"hold": "holder", "pose": "watch", "tail": [4.0, 6.0, 0.0], "soft": true}
	if lake.state == "hooked":
		_heave += delta * 9.0
		var p := 0.5 - 0.5 * cos(_heave)
		w = {"hold": "mouth", "pose": "pull_1" if p < 0.4 else "pull_2", "load": 0.6 + 0.4 * p, "dx": -4.0 * p, "tail": [14.0, 8.0, 10.0], "swap": 0.07}
	elif _scare_t > 0.0:
		w = {"hold": "holder", "pose": "alert", "tail": [2.0, 3.0, 10.0]}
	elif lake.phase == "bite":
		w = {"hold": "holder", "pose": "alert", "tail": [18.0, 12.0, 4.0]}
	elif _lost_t > 0.0:
		w = {"hold": "holder", "pose": "sad", "tail": [1.5, 3.0, -8.0]}
	elif _plop_t > 0.0:
		w = {"hold": "holder", "pose": "alert", "tail": [14.0, 11.0, 0.0]}
	elif air:
		w = pup.idle(delta, 2 if _holding or lake.reeling else -1)
	if lake.state != "hooked":
		w["load"] = clampf(lake.vel_y * 0.0013, -0.35, 1.1) + (0.0 if air else 0.05)
	w["rod"] = str(scene.run.plan.rod)
	pup.update(delta, w)


## A linha: uma curva contínua pelos pontos da corda.
func _line_points(end: Vector2) -> PackedVector2Array:
	var n := _rope.xs.size() - 1
	var at := PackedVector2Array()
	at.resize(n + 1)
	at[0] = Vector2(scene.pup.tip.x, scene.pup.tip.y - _cam.draw_y)
	at[n] = end
	for i in range(1, n):
		at[i] = Vector2(lerpf(_rope.oxs[i], _rope.xs[i], _alpha), _sy(lerpf(_rope.oys[i], _rope.ys[i], _alpha)))
	var points := PackedVector2Array([at[0]])
	var prev := at[0]
	for i in range(1, n):
		var mid := (at[i] + at[i + 1]) * 0.5
		for k in [0.25, 0.5, 0.75, 1.0]:
			points.append(prev.lerp(at[i], k).lerp(at[i].lerp(mid, k), k))
		prev = mid
	points.append(at[n])
	return points


func _draw_line(pen: LakePen, points: PackedVector2Array) -> void:
	var lake := scene.run.lake
	pen.alpha = 0.55
	pen.line(points, 3.6, LakePen.INK)
	pen.alpha = 1.0
	pen.line(points, 1.9, LINE_HOT if lake.phase == "bite" or lake.state == "hooked" else LINE)
	if _cam.draw_y < scene.pup.tip.y + 8.0:
		scene.pup.draw_tip(pen, _cam.draw_y)


## A boia escolhida balança onde a linha entra na água.
func _draw_float(pen: LakePen, points: PackedVector2Array) -> void:
	var water := _sy(0.0)
	if scene.run.lake.bait_y <= 6.0:
		return
	for i in range(1, points.size()):
		if points[i].y >= water:
			var a := points[i - 1]
			var b := points[i]
			var x := lerpf(a.x, b.x, clampf((water - a.y) / maxf(0.01, b.y - a.y), 0.0, 1.0))
			var bob := 0.0 if scene.reduced else sin(_clock * 3.0)
			pen.piece(_float_art, x, water + bob * 1.5, 18.0, 1.0, 1.0, 1.0, bob * 0.14)
			return


func _draw_bait(pen: LakePen, x: float, y: float, k := 1.0, a := 1.0) -> void:
	var id := scene.run.lake.bait_id
	if not pen.ready(id):
		return
	pen.save()
	pen.alpha = a
	pen.move(x, y)
	pen.turn(_bait_rot)
	pen.grow(k, k)
	pen.stamp(id, LakeArt.anchor(id, "ring"))
	pen.restore()


## A ajuda da vez vai presa na linha, logo acima da isca.
func _draw_help(pen: LakePen, x: float, y: float) -> void:
	var help := scene.run.lake.help
	if help == "" or not pen.ready("piece_" + help):
		return
	var s := LakeArt.size("piece_" + help)
	var k := 22.0 / maxf(s.x, s.y * 0.8)
	var sway := 0.0 if scene.reduced else sin(_clock * 2.2) * 0.12
	if help == "glow":
		pen.glow("gold", x, y - 24.0, 40.0 + (0.0 if scene.reduced else 5.0 * sin(_clock * 5.0)), 0.7)
	pen.save()
	pen.move(x, y - 24.0)
	pen.turn(sway + _bait_rot * 0.6)
	pen.grow(k, k)
	pen.stamp("piece_" + help, s / 2.0)
	pen.restore()


## Bolhas de prêmio pelo que têm dentro: moeda, item ou o baú no fundo.
func _draw_prizes(pen: LakePen, a: float) -> void:
	var lake := scene.run.lake
	for i in lake.prizes.size():
		var p: Dictionary = lake.prizes[i]
		if p.got:
			continue
		var y := _sy(p.y) + (0.0 if scene.reduced else sin(_clock * 2.0 + i * 1.7) * 4.0)
		if y < -30.0 or y > scene.height + 30.0:
			continue
		pen.glow("gold", p.x, y, 30.0, 0.32 * a)
		if bool(scene.run.bubbles[i].chest):
			pen.piece("chest_closed", p.x, y, 40.0, a)
			continue
		var icon: Texture2D = _prize_icons[i]
		if icon != null:
			pen.texture(icon, p.x, y, 22.0, a)
		else:
			pen.piece("coin", p.x, y, 20.0, a)
		pen.piece("bubble", p.x, y, 40.0, a)


func _update_coins(delta: float) -> void:
	for i in range(_coins.size() - 1, -1, -1):
		_coins[i].t += delta
		if _coins[i].t > 0.75:
			_coins.remove_at(i)
	for i in range(_opened.size() - 1, -1, -1):
		_opened[i].t += delta
		if _opened[i].t > 1.2:
			_opened.remove_at(i)


func _draw_coins(pen: LakePen) -> void:
	for c in _opened:
		pen.piece("chest_open", c.x, c.y - 6.0, 44.0, 1.0 - smoothstep(0.8, 1.2, c.t))
	for c in _coins:
		var k := float(c.t) / 0.75
		var y := float(c.y) - 64.0 * (1.0 - (1.0 - k) * (1.0 - k))
		var a := 1.0 - smoothstep(0.65, 1.0, k)
		var icon: Texture2D = c.icon
		if icon != null:
			pen.texture(icon, c.x, y, 24.0, a)
		else:
			pen.piece("coin", c.x, y, 24.0, a)
		pen.alpha = a
		pen.text(c.text, c.x + 14.0, y, 17.0, LakePen.CREAM, "left", 4.0)
		pen.alpha = 1.0


# --- Embaixo: trocar, patinha azul ----------------------------------------------------------------------------------

func _card_at(at: Vector2) -> String:
	return scene.bench.at(at) if _cards_drop < 40.0 and scene.run.lake.phase == "air" else ""


func _swap_box() -> Rect2:
	return Rect2(8.0, scene.height - scene.safe_bottom - 74.0, 66.0, 66.0)


func _swap_shown() -> bool:
	var lake := scene.run.lake
	return not bool(scene.run.plan.tutorial) and lake.state == "lake" and lake.phase == "water" and lake.dance == null and not lake.reeling and _wet_for > 0.6


func _on_swap(at: Vector2) -> bool:
	var b := _swap_box()
	return _swap_shown() and at.x >= b.position.x - 4.0 and at.x <= b.end.x + 4.0 and at.y >= b.position.y - 6.0 and at.y <= b.end.y + 8.0


## A isca escolhida voa da caixa até o anzol; a ajuda voa até a linha.
func _fly_to(kind: String, from: Vector2, art: String) -> void:
	_fly_kind = kind
	_fly_from = from
	_fly_art = art
	_fly_t = 0.0
	_fly_dur = 0.01 if scene.reduced else 0.36


func _fly_point(end: Vector2) -> Vector2:
	var k := clampf(_fly_t, 0.0, 1.0)
	var to := end + Vector2(0.0, -24.0 if _fly_kind == "help" else 12.0)
	return _fly_from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector2(sin(PI * k) * 34.0, -sin(PI * k) * 40.0)


func _update_fly(delta: float, end: Vector2) -> void:
	if _fly_kind == "":
		return
	_fly_t += delta / _fly_dur
	var p := _fly_point(end)
	if not scene.reduced and _fly_t < 1.0:
		for i in 2:
			scene.fx.add("dot", p.x + (randf() - 0.5) * 14.0, p.y + (randf() - 0.5) * 14.0, {"vy": 20.0, "color": FLY_SPARK, "r": 1.6 + randf() * 1.8, "life": 0.35})
	if _fly_t >= 1.0:
		var to := end + Vector2(0.0, -24.0 if _fly_kind == "help" else 12.0)
		_fly_kind = ""
		_bait_pop = 0.0
		scene.fx.sparks(to.x, to.y, LakePen.SUN, 12, 16.0, 110.0)
		scene.fx.add("ring", to.x, to.y, {"life": 0.3})
		scene.pup.hop(8.0)
		scene.pup.kick(3.0)


func _draw_fly(pen: LakePen, end: Vector2) -> void:
	if _fly_kind == "" or not pen.ready(_fly_art):
		return
	var k := clampf(_fly_t, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var at := _fly_point(end)
	var s := LakeArt.size(_fly_art)
	var scale := (34.0 / maxf(s.x, s.y) if _fly_kind == "help" else 1.0) * (1.0 + 0.35 * sin(PI * k))
	pen.glow("gold", at.x, at.y, 40.0, 0.6)
	pen.save()
	pen.move(at.x, at.y)
	pen.turn((1.0 - e) * -0.7)
	pen.grow(scale, scale)
	pen.stamp(_fly_art, s / 2.0)
	pen.restore()


func _draw_swap(pen: LakePen) -> void:
	if not _swap_shown():
		return
	var b := _swap_box()
	var id := scene.run.lake.bait_id
	var s := LakeArt.size(id)
	var k := 1.0 if scene.reduced else LakeFx.back_out(clampf((_wet_for - 0.6) / 0.22, 0.0, 1.0))
	pen.save()
	pen.move(b.position.x + 33.0, b.position.y + 33.0)
	pen.grow(k, k)
	pen.nine("wood_card", -33.0, -33.0, 66.0, 66.0, 0.8)
	pen.image(id, -s.x * 0.38, -30.0, s.x * 0.76, s.y * 0.76)
	pen.text("Trocar", 0.0, 20.0, 14.0, LakePen.INK)
	pen.restore()


## Mordeu: a patinha voa até embaixo, cresce e vira o botão azul.
func _draw_button(pen: LakePen) -> void:
	if _blue_age < 0.0:
		return
	var lake := scene.run.lake
	var fx := scene.fx
	var home := _paw_home()
	var k := 1.0 if scene.reduced else clampf(_blue_age / 0.18, 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, k)
	var from := home if _paw_from == Vector2.INF else _paw_from
	var x := lerpf(from.x, home.x, e)
	var y := lerpf(from.y, home.y, e) - sin(PI * k) * 24.0
	var hooked := lake.state == "hooked"
	var wide := lerpf(56.0, 124.0, e)
	var age := _clock - _tap_at
	var down := 1.0 if hooked and age < 0.08 else clampf(1.0 - (age - 0.06) / 0.12, 0.0, 1.0)
	var beat := 0.5 if scene.reduced else fmod(_clock, 0.3) / 0.3
	var beating := not hooked and k >= 1.0
	if beating and absf(cos(PI * beat)) < 0.35:
		down = 1.0
	var a := 1.0 - smoothstep(0.12, 0.3, _rise_t) if hooked else 1.0
	if a <= 0.01:
		return
	if k >= 1.0:
		pen.glow("blue", x, y, 116.0 + (0.0 if scene.reduced else 6.0 * sin(_clock * 8.0)), 0.55 * a)
		pen.glow("shade", x, y + 34.0, 92.0, 0.8 * a)
		pen.alpha = a
		if not hooked:
			fx.time_ring(pen, x, y + 4.0, 86.0, clampf(lake.phase_left / lake.phase_dur, 0.0, 1.0), lake.phase_left < 0.6)
		fx.button_base(pen, x, y + 5.0, wide / 132.0)
	else:
		pen.glow("blue", x, y, wide * 0.9, 0.7)
	pen.piece("duel_paw_tired" if k > 0.4 else "hold", x, y - 8.0 * e + 10.0 * down, wide, a, 1.0 + 0.02 * down, 1.0 - 0.06 * down)
	if not beating:
		return
	if freeze == "toque":
		_tap_hand(pen, x + 18.0, y + 8.0, 1.4, 20.0)
		return
	var lift := 0.0 if scene.reduced else absf(cos(PI * beat))
	if beat > 0.5 and not scene.reduced:
		var rip := (beat - 0.5) * 2.0
		pen.alpha = 1.0 - rip
		pen.ring(x + 18.0, y + 8.0, 12.0 + rip * 34.0, 4.0, Color.WHITE)
		pen.alpha = 1.0
	fx.hand(pen, x + 18.0 + lift * 12.0, y + 8.0 + lift * 18.0, 1.0, 1.25)


# --- A mãozinha e a palavra -----------------------------------------------------------------------------------------

func _tap_hand(pen: LakePen, x: float, y: float, k := 1.4, travel := 28.0) -> void:
	var t := 0.45 if scene.reduced else fmod(_clock, 1.0)
	var down := smoothstep(0.0, 0.3, t) - smoothstep(0.6, 0.95, t)
	if down > 0.9:
		var rip := clampf((t - 0.3) / 0.3, 0.0, 1.0)
		pen.alpha = 1.0 - rip
		pen.ring(x, y, 12.0 + rip * 30.0, 4.0, Color.WHITE)
		pen.alpha = 1.0
	scene.fx.hand(pen, x + travel * 0.6 * (1.0 - down), y + travel * (1.0 - down), 1.0, k)


## A isca-fantasma mostra por onde a ISCA vai (`at.call(k)` = ponto da argola na tela); o joystick é empurrado para o
## mesmo lado e a mão fica só nele.
func _ghost(pen: LakePen, at: Callable, seconds := 1.1) -> void:
	var t := 0.6 if scene.reduced else fmod(_clock, seconds + 0.55) / seconds
	var k := smoothstep(0.08, 0.95, t)
	var a := clampf(t / 0.1, 0.0, 1.0) * (1.0 - smoothstep(1.12, 1.4, t))
	for i in range(1, 8):
		var j := k - i * 0.07
		if j <= 0.0:
			continue
		var dot: Vector2 = at.call(j)
		pen.alpha = a * (0.9 - i / 9.0)
		pen.disc(dot.x, dot.y + 14.0, 5.0 - i * 0.4, Color.WHITE)
	pen.alpha = 1.0
	var p: Vector2 = at.call(k)
	var ahead: Vector2 = at.call(minf(1.0, k + 0.05))
	var behind: Vector2 = at.call(maxf(0.0, k - 0.05))
	var push := smoothstep(0.02, 0.2, t) * (1.0 - smoothstep(0.98, 1.15, t))
	pen.glow("white", p.x, p.y + 16.0, 34.0, 0.5 * a)
	_draw_bait(pen, p.x, p.y, 1.06, 0.62 * a)
	_demo = (ahead - behind).normalized() * push
	_demo_a = a


## O joystick: prato de madeira com a isca desenhada no botão. Vermelho e com X quando é para soltar; a luz dourada na
## borda diz para que lado ir.
func _draw_joy(pen: LakePen) -> void:
	var a := _joy_a
	if a <= 0.01:
		return
	var lake := scene.run.lake
	var c := lake.dance if lake.phase == "call" else null
	var danger := c.danger if c != null else 0
	var show := not joy_on and _demo_a > 0.0
	var push := _demo if show else _joy_k
	var j := joy_at
	var knob := j + push * JOY_REACH
	var bad := danger == 2 or freeze == "solte" or (danger == 1 and (scene.reduced or floori(_clock * 16.0) % 2 == 0))
	if danger > 0:
		pen.glow("red", j.x, j.y, 104.0, 0.75 * a)
	else:
		pen.glow("shade", j.x, j.y + 8.0, 82.0, 0.55 * a)
	pen.alpha = 0.58 * a
	pen.disc(j.x, j.y, JOY_BASE, JOY_FILL_BAD if bad else JOY_FILL)
	pen.alpha = a
	pen.ring(j.x, j.y, JOY_BASE, 9.0, LakePen.INK)
	pen.ring(j.x, j.y, JOY_BASE, 5.0, JOY_WOOD_BAD if bad else JOY_WOOD)
	pen.ring(j.x, j.y, JOY_BASE + 1.2, 1.3, JOY_RIM_BAD if bad else JOY_RIM)
	pen.alpha = 0.6 * a
	for i in 4:
		var turn := i * PI / 2.0
		pen.disc(j.x + cos(turn) * 44.0, j.y + sin(turn) * 44.0, 2.6, LINE)
	# para que lado empurrar agora
	if _joy_aimed and _joy_aim_a > 0.0:
		var w := _joy_aim
		pen.glow("gold", j.x + cos(w) * JOY_BASE, j.y + sin(w) * JOY_BASE, 30.0, 0.8 * a * _joy_aim_a)
		pen.alpha = a * _joy_aim_a
		pen.ring(j.x, j.y, JOY_BASE, 10.5, LakePen.INK, w - 0.42, w + 0.42)
		pen.ring(j.x, j.y, JOY_BASE, 6.6, LakePen.SUN, w - 0.42, w + 0.42)
	pen.alpha = a
	var r := JOY_KNOB * (1.0 + 0.05 * _joy_press)
	var live := joy_on or (show and push.length() > 0.2)
	pen.disc(knob.x, knob.y + 4.5, r, LakePen.INK)
	pen.disc(knob.x, knob.y, r, LakePen.INK)
	pen.disc(knob.x, knob.y, r - 3.2, KNOB_BAD if bad else (KNOB_LIVE if live else KNOB))
	pen.ring(knob.x, knob.y, r - 5.6, 1.8, KNOB_SHINE)
	var s := LakeArt.size(lake.bait_id)
	if s.y > 0.0:
		var k := 40.0 / s.y
		pen.alpha = a * (0.35 if bad else 1.0)
		pen.image(lake.bait_id, knob.x - s.x * k / 2.0, knob.y - s.y * k / 2.0, s.x * k, s.y * k)
	pen.alpha = 1.0
	if danger > 0:
		pen.piece("mark_x", knob.x, knob.y, 34.0 * (1.0 if scene.reduced else 1.0 + 0.08 * sin(_clock * 16.0)), a)
	if show and _demo_a > 0.02 and danger == 0:
		scene.fx.hand(pen, knob.x + 12.0, knob.y + 12.0, _demo_a * a, 1.35)


func _update_joy(delta: float) -> void:
	var lake := scene.run.lake
	var k := 1.0 - exp(-delta * 13.0)
	if not _joy_placed:
		joy_at = _joy_home()
		_joy_placed = true
	if not joy_on:
		joy_at += (_joy_home() - joy_at) * k
		_joy_k *= 1.0 - k
	_joy_press = move_toward(_joy_press, 1.0 if joy_on else 0.0, delta / 0.1)
	_joy_a = move_toward(_joy_a, 0.0 if lake.phase == "bite" or lake.state == "hooked" else (0.4 if lake.reeling else 1.0), delta / 0.14)
	var c := lake.dance if lake.phase == "call" else null
	if c != null and c.danger == 0 and c.wait <= 0.0 and lake.state == "lake":
		var q := _point_at(c, minf(c.total, c.s + 26.0))
		var to := Vector2(q.x - lake.bait_x, q.y - lake.bait_y - float(lake.base.hang))
		var far := to.length() > 8.0
		if far:
			_joy_aim = to.angle()
			_joy_aimed = true
		_joy_aim_a = move_toward(_joy_aim_a, 1.0 if far else 0.3, delta * 3.6)
	else:
		_joy_aim_a = 0.0


func _draw_hint(pen: LakePen) -> void:
	_demo_a = 0.0
	var lake := scene.run.lake
	if lake.state != "lake" or freeze != "":
		return
	var b := _bait_now()
	var y := _sy(b.y)
	if lake.phase == "air":
		if not _holding and not lake.reeling and (not scene.knows("dropped") or _idle_air > 2.5):
			_ghost(pen, func(k: float) -> Vector2: return Vector2(b.x, y + 150.0 * k))
	elif lake.phase == "water":
		if lake.reeling or _holding or (scene.knows("called") and _idle_water <= 3.5):
			return
		var best: LakeCall.Fish
		var near := 1e9
		for f in lake.fish:
			if not f.front:
				continue
			var gap := Vector2(f.x - lake.bait_x, f.y - lake.bait_y - 14.0).length()
			if gap < near and _sy(f.y) > 20.0 and _sy(f.y) < scene.height - 40.0:
				near = gap
				best = f
		if best == null:
			return
		var p: Vector2 = _fish_at(best).at
		pen.glow("gold", p.x, p.y, 62.0 + (0.0 if scene.reduced else 6.0 * sin(_clock * 4.0)), 0.4)
		var dx := p.x - b.x
		var dy := p.y - (y + 14.0)
		var d := maxf(1.0, Vector2(dx, dy).length())
		var stop := maxf(0.0, d - 58.0) / d
		_ghost(pen, func(k: float) -> Vector2: return Vector2(b.x + dx * stop * k, y + dy * stop * k))
	elif lake.phase == "call" and lake.dance != null:
		var c := lake.dance
		if c.danger > 0 or c.wait > 0.0 or c.lead > 0.0 or (c.near_now and _holding):
			return
		if scene.knows("followed") and _far < 0.6:
			return
		# da isca até a patinha e dali pelo caminho
		var hang := float(lake.base.hang)
		var gap := Vector2(c.paw_x - b.x, c.paw_y - hang - b.y).length()
		var part := clampf(gap / (gap + 130.0), 0.0, 0.6)
		var path := func(k: float) -> Vector2:
			if k < part:
				var e := k / part
				return Vector2(lerpf(b.x, c.paw_x, e), _sy(lerpf(b.y, c.paw_y - hang, e)))
			var q := _point_at(c, minf(c.total, c.s + 130.0 * (k - part) / (1.0 - part)))
			return Vector2(q.x, _sy(q.y - hang))
		_ghost(pen, path, 1.2)


func _choose_word(delta: float) -> void:
	var lake := scene.run.lake
	var text := ""
	var color := LakePen.CREAM
	var c := lake.dance
	if lake.state == "hooked":
		text = "Perfeito!" if _perfect else "Fisgou!"
		color = LakePen.SUN
	elif c != null and c.danger > 0 and lake.phase == "call":
		text = "Solte!" if _holding else "Não toque!"
		color = LakePen.BAD
	elif _scare_t > 0.0:
		text = "Assustou!"
		color = LakePen.BAD
	elif lake.phase == "bite":
		text = "Toque!"
		color = LakePen.SKY
	elif _lost_t > 0.0:
		text = _lost_word
		color = LakePen.BAD
	elif lake.phase == "call" and c != null:
		if c.wait > 0.0 and _stop_word:
			text = "Espere!"
			color = LakePen.GOOD
		elif (_call_age < 1.6 and _calls < 3) or _far > 0.6:
			text = "Leve a isca!"
			color = LakePen.GOOD
	elif lake.phase == "water":
		if not lake.reeling and lake.arrived and (scene.count("calls") < 2 or _idle_water > 3.5):
			text = "Leve até um peixe!"
			color = LakePen.GOOD
	elif not _holding and not lake.reeling and _lost_t <= 0.0:
		text = "Desça a isca!"
		color = LakePen.GOOD
	if text != word:
		word = text
		_color = color
		_word_age = 0.0
	_word_age += delta


func _word_place() -> float:
	if scene.run.lake.phase == "bite":
		return _paw_home().y - 96.0
	var home := _joy_home().y
	var at := joy_at.y if joy_on else home
	if at > scene.height * 0.55:  # sempre em cima do joystick
		return minf(home, joy_at.y if joy_on else 1e9) - 92.0
	return scene.height - 62.0 - scene.safe_bottom


func _draw_word(pen: LakePen) -> void:
	if word == "" or (word == "Toque!" and _blue_age < 0.18):
		return  # a patinha azul ainda está passando
	var pop := scene.fx.word_pop(_word_age, word == "Solte!" or word == "Não toque!")
	pen.word(word, _color, _word_place(), pop, 340.0)


# --- Fisgou: sobe e vira briga --------------------------------------------------------------------------------------

func _hooked(e: Dictionary) -> void:
	var lake := scene.run.lake
	var f := lake.fish[lake.hooked]
	_perfect = e.perfect
	_clean = e.clean
	_tap_at = _clock
	_rise = f
	_rise_t = 0.0
	_rise_cam = _cam.y
	_rise_from = Vector2(f.x, f.y)
	_rise_dur = 0.5 if _cam.y > 20.0 and not scene.reduced else 0.2
	_gone = false
	if freeze == "toque":
		freeze = ""
		scene.learn("blue_lake")
	scene.learn("followed")
	var home := _paw_home()
	scene.fx.sparks(home.x, home.y, LakePen.SUN, 16, 58.0, 150.0)
	var p: Vector2 = _fish_at(f).at
	scene.fx.sparks(p.x, p.y, Color.WHITE, 8, 30.0, 90.0)
	_holding = false
	scene.game.hooked(scene.run.hooked)


## O motor da briga fica parado enquanto o peixe sobe (ninguém chama `scene.step()`).
func _update_rise(delta: float) -> void:
	_rise_t += delta
	var f := _rise
	var v := _view_of(f)
	var k := clampf((_rise_t - 0.1) / _rise_dur, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var was := _cam.draw_y
	_cam.y = lerpf(_rise_cam, 0.0, e)
	_cam.py = _cam.y
	var tx := 206.0
	var ty := 112.0
	f.x = lerpf(_rise_from.x, tx, e) + (0.0 if scene.reduced or k <= 0.0 else sin(_rise_t * 30.0) * 4.0)
	f.px = f.x
	f.y = lerpf(_rise_from.y, ty, e)
	f.py = f.y
	f.vx = (tx - _rise_from.x) * 2.0
	f.vy = -300.0 * (1.0 - e)
	f.face = -1
	v.face_s = move_toward(v.face_s, -1.0, delta * 12.0)
	v.phase += delta * 26.0
	v.amp = 6.0
	v.front = -1.0
	v.back = 9.0
	v.rot += (0.25 - v.rot) * minf(1.0, delta * 8.0)
	_cam.draw_y = _cam.y
	if was != _cam.draw_y:
		scene.fx.shift(was - _cam.draw_y)
	if k > 0.0 and k < 1.0 and randf() < delta * 40.0:
		scene.fx.drops(f.x + 40.0, _sy(f.y) + 10.0, 1, 24.0)
	var where := _fish_at(f)
	var mouth: Vector2 = where.mouth
	_rope.step(_tip_world(), Vector2(mouth.x, mouth.y - scene.surface + _cam.y), 1.0)
	if k >= 1.0 and not _gone:
		_gone = true  # daqui em diante é a briga
		var at: Vector2 = where.at
		scene.start_fight({"x": at.x, "y": at.y, "size": where.size, "perfect": _perfect, "clean": _clean})


# --- Um quadro ------------------------------------------------------------------------------------------------------

func _step_once() -> void:
	scene.step()
	var lake := scene.run.lake
	if lake.state == "lake":
		var bite := lake.phase == "bite"
		var end := _mouth_world() if bite and lake.dance != null else Vector2(lake.bait_x + _sway(), lake.bait_y)
		_rope.step(_tip_world(), end, 1.0 if bite else 1.035)
		_cam.step(lake.bait_y, lake.vel_y, scene.height, scene.surface, float(lake.base.floor), 0.36 if bite else 0.43)
	_events()


func _mouth_world() -> Vector2:
	var lake := scene.run.lake
	var f := lake.fish[lake.dance.i]
	var art := LakeArt.fish_piece(f.id)
	var off := (LakeArt.anchor(art, "mouth") - LakeArt.anchor(art, "center")) * LakeArt.swim_scale(f.id)
	return Vector2(f.x + off.x * (1.0 if _view_of(f).face_s >= 0.0 else -1.0), f.y + off.y)


## Onde a linha termina na tela: na isca, ou na boca do peixe.
func _line_end() -> Vector2:
	var lake := scene.run.lake
	if lake.phase == "bite" or lake.state == "hooked":
		var f := _rise if lake.state == "hooked" else lake.fish[lake.dance.i]
		return _fish_at(f).mouth
	var b := _bait_now()
	return Vector2(b.x, _sy(b.y))


func update(delta: float) -> void:
	_clock += delta
	var lake := scene.run.lake
	_update_coins(delta)
	_update_path(delta, 0.0 if freeze != "" else delta)
	_update_fly(delta, _line_end())
	if lake.state == "hooked":
		_puppy(delta)
		_update_rise(delta)
		if not _gone:
			_choose_word(delta)
		return
	# vermelho e azul congelam na primeira vez
	if freeze == "":
		_acc += STEP if absf(delta - STEP) < 0.003 else delta  # quadro de 60: um passo certinho, sem tremedeira
		while _acc >= STEP - 1e-6 and lake.state == "lake" and freeze == "":
			_acc -= STEP
			_step_once()
			var k := lake.dance
			if k != null and lake.phase == "call" and k.danger == 1 and _holding and k.phase_left <= 0.1 and not scene.knows("red_lake"):
				freeze = "solte"
			elif lake.phase == "bite" and lake.phase_dur - lake.phase_left >= 0.18 and not scene.knows("blue_lake"):
				freeze = "toque"
		if _acc < 0.0 or freeze != "":
			_acc = 0.0
	else:
		_acc = 0.0
	_alpha = 1.0 if freeze != "" else clampf(_acc / STEP, 0.0, 1.0)
	if lake.state == "hooked":
		return
	var was := _cam.draw_y
	_cam.draw_y = lerpf(_cam.py, _cam.y, _alpha)
	if _cam.draw_y != was:
		scene.fx.shift(was - _cam.draw_y)
	var slow := 0.0 if freeze != "" else delta
	_call_age += slow
	_paw_born += slow
	_paw_hop += slow
	_scare_t = maxf(0.0, _scare_t - slow)
	_lost_t = maxf(0.0, _lost_t - slow)
	_plop_t = maxf(0.0, _plop_t - slow)
	if freeze == "":
		_puppy(delta)
	if _blue_age >= 0.0:
		_blue_age += delta
		if lake.phase != "bite":
			_blue_age = -1.0
	if lake.phase == "bite":
		joy_on = false
	_update_joy(delta)
	_wet_for = _wet_for + slow if lake.phase == "water" and lake.dance == null and not lake.reeling else 0.0
	_idle_air = _idle_air + slow if lake.phase == "air" and not _holding else 0.0
	_idle_water = _idle_water + slow if lake.phase == "water" and lake.dance == null else 0.0
	var c := lake.dance
	_far = _far + slow if lake.phase == "call" and c != null and c.lead <= 0.0 and c.danger == 0 and not c.near_now else 0.0
	# isca e cartões em mola
	var rot_to := 0.0
	if lake.phase != "bite":
		rot_to = clampf(lake.vel_x * 0.0011, -0.6, 0.6) + (0.0 if scene.reduced else sin(_clock * 1.8) * 0.06)
	var h := minf(delta, 0.03)
	_bait_rot_v += (rot_to - _bait_rot) * 130.0 * h
	_bait_rot_v *= exp(-9.0 * delta)
	_bait_rot += _bait_rot_v * h
	var hide := lake.phase != "air" or lake.reeling or (_holding and _travel > 10.0)
	_cards_drop = move_toward(_cards_drop, 170.0 if hide else 0.0, delta * 850.0)
	_bait_pop += delta
	scene.bench.update(delta)
	_veil = move_toward(_veil, 1.0 if lake.phase == "call" else 0.0, delta / 0.25)
	var red := lake.phase == "call" and c != null and c.danger == 2
	_red = move_toward(_red, 1.0 if red else 0.0, delta / (0.14 if red else 0.22))
	_update_fish(slow)
	# bolhas saindo da isca quando ela corre dentro d'água
	var speed := Vector2(lake.vel_x, lake.vel_y).length()
	if lake.bait_y > 10.0 and speed > 160.0 and randf() < delta * minf(26.0, speed * 0.05):
		scene.fx.drops(lake.bait_x, _sy(lake.bait_y) + 6.0, 1, 10.0)
	# estrelinhas em volta da patinha enquanto a isca está nela
	if c != null and lake.phase == "call" and c.danger == 0 and c.on_now and _holding and not scene.reduced and randf() < delta * 18.0:
		var a := randf() * TAU
		scene.fx.add("star", c.paw_x + cos(a) * 30.0, _sy(c.paw_y) + sin(a) * 30.0, {"vx": cos(a) * 30.0, "vy": sin(a) * 30.0, "color": STAR,
				"r": 1.8, "life": 0.35, "spin": 4.0})
	_choose_word(delta)


func draw(pen: LakePen) -> void:
	var lake := scene.run.lake
	_draw_water(pen)
	_draw_shore(pen)
	for i in lake.fish.size():
		if not lake.fish[i].front:
			_draw_fish(pen, lake.fish[i], i, 1.0)
	_draw_prizes(pen, 1.0 - 0.8 * _veil)  # na chamada só o peixe e a isca importam
	for r in lake.rocks:
		var y := _sy(r.y)
		if y > -60.0 and y < scene.height + 60.0:
			pen.piece("boulder", r.x, y, 104.0)
	if _veil > 0.01:
		var top := maxf(0.0, _sy(0.0))
		pen.rect(0.0, top, 360.0, scene.height - top, Color(VEIL, 0.22 * _veil))
	_draw_path(pen)
	var dancer := lake.dance.i if lake.dance != null else -1
	for i in lake.fish.size():
		if lake.fish[i].front and i != dancer:
			_draw_fish(pen, lake.fish[i], i, 1.0 - 0.5 * _veil)
	if lake.phase != "bite":
		_draw_paw(pen, true)
	if dancer >= 0:
		_draw_fish(pen, lake.fish[dancer], dancer, 1.0)
	if lake.phase != "bite":
		_draw_paw(pen, false)
	var bite := lake.phase == "bite" or lake.state == "hooked"
	var end := _line_end()
	var points := _line_points(end)
	_draw_line(pen, points)
	_draw_float(pen, points)
	if not bite:
		if _fly_kind != "help":
			_draw_help(pen, end.x, end.y)
		if _fly_kind != "bait":
			_draw_bait(pen, end.x, end.y, 1.0 + 0.32 * sin(PI * _bait_pop / 0.24) if _bait_pop < 0.24 and not scene.reduced else 1.0)
	_draw_coins(pen)
	if _red > 0.01:
		pen.red_bath(scene.height - (230.0 + scene.safe_bottom) * _red, scene.height, _red)
	if not bool(scene.run.plan.tutorial):  # na primeira pescaria, ali fica o balão da vovó
		scene.bench.draw(pen, _cards_drop, ("help" if _fly_kind == "help" else lake.bait_id) if _fly_kind != "" else "")
	_draw_fly(pen, end)
	_draw_swap(pen)
	_draw_hint(pen)
	_draw_joy(pen)
	_draw_button(pen)
	if freeze == "solte":
		_release_hand(pen)
	scene.fx.draw(pen)
	_draw_word(pen)


## A mãozinha que sai da tela (primeira vez no vermelho).
func _release_hand(pen: LakePen) -> void:
	var t := 0.4 if scene.reduced else fmod(_clock, 0.9) / 0.9
	var rise := smoothstep(0.1, 0.65, t)
	var x := clampf(joy_at.x + 62.0 + rise * 22.0, 46.0, 318.0)
	var y := clampf(joy_at.y + 4.0 - rise * 60.0, 80.0, scene.height - 90.0)
	pen.alpha = 1.0 - smoothstep(0.75, 1.0, t)
	for i in 3:
		pen.ring(x - 14.0, y + 34.0, 16.0 + i * 9.0, 3.4, Color.WHITE, PI * 0.6, PI * 1.15)
	pen.alpha = 1.0
	scene.fx.hand(pen, x, y, 1.0 - smoothstep(0.82, 1.0, t), 1.4)


# --- Dedo -----------------------------------------------------------------------------------------------------------

func down(at: Vector2, first: bool) -> void:
	var run := scene.run
	var lake := run.lake
	if run.state != "lake" or lake.state != "lake":
		return
	if not first:
		if lake.phase == "bite":
			run.tap()
			_events()
		return
	_finger = at
	_travel = 0.0
	if lake.phase == "bite":
		_holding = true
		_tap_at = _clock
		run.press()
		_events()
		return
	if _on_swap(at):
		_pressed_on = "swap"
		_holding = false
		return
	_pressed_on = _card_at(at) if not bool(run.plan.tutorial) else ""
	scene.bench.press(_pressed_on)
	if _pressed_on == "" and not scene.game.can_drop():  # sem isca nenhuma: a caixa diz onde conseguir
		scene.bench.refuse(lake.bait_id)
		_holding = false
		return
	_holding = true
	if _pressed_on == "":
		_grab_joy(at)
	run.press()
	_events()


## O joystick nasce embaixo do dedo, onde quer que ele encoste.
func _grab_joy(at: Vector2) -> void:
	joy_at = at
	_joy_k = Vector2.ZERO
	joy_on = true
	_joy_placed = true


func move(by: Vector2) -> void:
	var run := scene.run
	var lake := run.lake
	if run.state != "lake" or lake.state != "lake":
		return
	_finger += by
	if _pressed_on == "swap":
		return
	_travel += by.length()
	if not joy_on and _holding and _travel > 10.0 and lake.phase != "bite":  # começou num cartão e arrastou
		scene.bench.press("")
		if not scene.game.can_drop():
			_holding = false
			return
		_grab_joy(_finger)
	if not joy_on:
		return
	if not lake.holding and lake.danger() == 0 and _scare_t < 0.4 and lake.phase != "bite":
		run.press()  # assustou e o dedo continuou na tela: volta a mandar
	var v := _finger - joy_at
	var l := v.length()
	if l > JOY_REACH:  # passou do curso: o prato vem junto, e virar responde na hora
		var over := v * ((l - JOY_REACH) / l)
		joy_at += over
		v -= over
	_joy_k = v / JOY_REACH
	run.stick(_joy_k.x, _joy_k.y)


func up() -> void:
	joy_on = false
	var run := scene.run
	var lake := run.lake
	if run.state != "lake" or lake.state != "lake":
		_holding = false
		return
	var on := _pressed_on
	_pressed_on = ""
	_holding = false
	scene.bench.press("")
	if on == "swap":
		if _travel < 10.0:
			run.reel()
			var c := _swap_box().get_center()
			scene.fx.add("ring", c.x, c.y, {"life": 0.3})
		_events()
		return
	if _travel < 10.0 and on == "help":
		run.drop()
		scene.game.open_helps()
	elif _travel < 10.0 and on != "":
		run.drop()
		_tap_card(on)
	elif _travel < 10.0 and lake.phase != "bite" and run.poke(_finger.x, _finger.y - scene.surface + _cam.draw_y):
		run.drop()
	else:
		run.release()
	if freeze == "solte":
		freeze = ""
		scene.learn("red_lake")
	_events()


func _tap_card(on: String) -> void:
	var bait := scene.bench.bait_of(on)
	if bait == scene.run.lake.bait_id and scene.game.can_drop():
		return
	var from := scene.bench.spot(on)
	if scene.game.pick_bait(bait) != "":
		scene.bench.refuse(bait)
		return
	_fly_to("bait", from, bait)


## A isca ou a ajuda mudou: ela voa de `from` (u) até a linha.
func gear_changed(kind: String, from: Vector2) -> void:
	var lake := scene.run.lake
	var id := lake.help if kind == "help" else lake.bait_id
	if id == "" or lake.state != "lake" or lake.phase != "air":
		return
	var start := scene.bench.spot("help" if kind == "help" else id) if from == Vector2.ZERO else from
	_fly_to(kind, start, "piece_" + id if kind == "help" else id)
