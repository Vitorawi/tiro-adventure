class_name FishAlmanacTrick
extends Control
## Os quadrinhos animados do almanaque: "Para chamar" (`call`, o caminho que o peixe dança de verdade) e "Para vencer"
## (`fight`, a briga de verdade em miniatura, com um jogador-fantasma). Quem manda é quem usa: `tick(delta)` só na
## página à vista. Com Menos animação fica num quadro que ainda se entende.

const FRAME := Vector2(160, 76)
const CORNER := 9.0
const STEP := LakeDuel.STEP
const MAX_STEPS := 4            ## passos da briga por quadro

# Para chamar
const ZONE := Rect2(58, 14, 88, 48)  ## onde o caminho (e a isca atrás dele) cabe: 14 u de folga das bordas
const FISH_X := 24.0
const FISH_WIDE := 40.0
const PAW_WIDE := 21.0
const BAIT_TALL := 21.0
const BAIT_LAG := 13.0
const DOT_STEP := 9.0
const LANE_HALF := 6.0
const PAUSE := 0.8

# Para vencer (medidas do laboratório, em u da briga)
const SIZES := {"tug": [76.0, 102.0], "orbit": [66.0, 97.0]}  ## [patinha, argola]; os outros: 80 e 118
const VIEW_TALL := 180.0         ## o que se vê na vertical, no mínimo; o quadro acompanha a patinha quando ela sai dele
const ABOVE := 70.0              ## o que a argola e o anel azul ocupam acima e abaixo do centro
const BELOW := 72.0

const VEIL := Color8(11, 44, 87, 72)
const DARK := Color8(2, 6, 18, 180)
const LANE := Color8(255, 222, 100, 96)
const DOT := Color8(255, 214, 64)
const DOT_SHINE := Color8(255, 248, 207)
const ORBIT_TRACK := Color8(8, 36, 63, 120)
const ORBIT_DOT := Color8(255, 242, 209)
const ARC_DOT := Color8(74, 36, 8, 150)
const TIRE_BACK := Color8(5, 28, 55, 108)
const TIRE := Color8(92, 205, 255)
const RING_OK := Color8(166, 255, 102, 92)
const RING_GOLD := Color8(255, 225, 90, 72)
const ROPE := [Color8(217, 167, 96), Color8(255, 154, 46), Color8(255, 74, 54)]
const BRAID := Color8(255, 233, 184)
const RED_EDGE := Color8(255, 59, 46)
const RED_WASH := Color8(237, 41, 31, 70)

var fish_id := ""
var kind := "call"
var still := false
var dim := false                 ## lenda que ainda não apareceu: só o vulto

var _pen := LakePen.new()
var _fx: LakeFx
var _band := "raso"
var _clock := 0.0

# Para chamar
var _points := PackedVector2Array()
var _lens := PackedFloat32Array()
var _stops: Array = []           ## [[onde no caminho, segundos no laço, segundos no motor]]
var _speed := 100.0              ## u do quadro por segundo
var _move := 1.0                 ## segundos andando (com as paradas)
var _loop := 4.0
var _rock := Rect2()
var _lane := PackedVector2Array()  ## a faixa em triângulos, montada uma vez
var _lane_tris := PackedInt32Array()
var _fish_y := 38.0

# Para vencer
var _duel: LakeDuel
var _bits: Array = []            ## faíscas: [posição, idade, largura]
var _owed := 0.0
var _middle := 4.0               ## altura da briga no meio do quadro
var _tall := VIEW_TALL
var _react := 0.0
var _wait := 0.0
var _tapped := 9.0
var _over := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true


## `id` = peixe ou lenda; `what` = "call" ou "fight"; `frozen` = Menos animação.
func setup(id: String, what: String, frozen: bool) -> void:
	fish_id = id
	kind = what
	still = frozen
	_fx = LakeFx.new()
	_band = str(LakeFishing.species_def(id).zone)
	_clock = 0.0
	if kind == "call":
		_plan_path()
		if still:
			_clock = _move * 0.6
	else:
		_restart()
		if still:
			_run_to_picture()
		else:
			for i in 8:
				_play()
	queue_redraw()


func tick(delta: float) -> void:
	if still:
		return
	if kind == "call":
		_clock = fmod(_clock + delta, _loop)
	else:
		_clock += delta
		_fx.clock = _clock
		_owed = minf(_owed + delta, STEP * MAX_STEPS)
		while _owed >= STEP:
			_owed -= STEP
			_play()
	queue_redraw()


func _draw() -> void:
	if size.x <= 1.0 or fish_id == "":
		return
	_pen.begin(self)
	var k := minf(size.x / FRAME.x, size.y / FRAME.y)
	_pen.grow(k, k)
	_pen.window("window_" + _band, 0, 0, FRAME.x, FRAME.y, CORNER, FRAME.x + 14.0)
	_pen.box(0, 0, FRAME.x, FRAME.y, CORNER, VEIL)
	if kind == "call":
		_draw_call()
	else:
		_draw_fight()


# --- Para chamar ----------------------------------------------------------------------------------------------------

## O desenho da dança em u da lagoa: {points, stops: [[índice, segundos]], loop: pedra no meio}.
func _dance_shape() -> Dictionary:
	var points := PackedVector2Array()
	var stops: Array = []
	# Voltas fechadas (cascudo, pintado, Vovô): o motor as monta em volta de um ponto, não vêm no `dance_shape`.
	if fish_id in ["fish_cascudo", "fish_pintado", "legend_vovo"]:
		var eight := fish_id != "fish_cascudo"
		var rx := 96.0 if eight else 84.0
		var ry := 44.0 if eight else 64.0
		var from := 0.0 if eight else PI
		for i in 111:
			var a := from + i / 110.0 * TAU
			points.append(Vector2(LakeCall.loop_x(eight, 0.0, rx, a), LakeCall.loop_y(eight, 0.0, ry, a)))
		if fish_id == "legend_vovo":
			stops = [[36, 0.9], [78, 0.9]]
		return {"points": points, "stops": stops, "rock": not eight}
	var shape := LakeCall.dance_shape(fish_id, 1.0, 1.0)
	for i in shape.xs.size():
		points.append(Vector2(shape.xs[i], shape.ys[i]))
	return {"points": points, "stops": shape.stops, "rock": false}


func _plan_path() -> void:
	var shape := _dance_shape()
	var raw: PackedVector2Array = shape.points
	var back := Vector2.RIGHT
	for p in raw:
		if p.distance_to(raw[0]) > 4.0:
			back = (p - raw[0]).normalized()
			break
	# A isca começa um pouco atrás do começo: esse ponto também tem de caber.
	var box := Rect2(raw[0], Vector2.ZERO)
	for p in raw:
		box = box.expand(p)
	var k := 1.0
	for round_index in 3:
		var with_bait := box.expand(raw[0] - back * BAIT_LAG / k)
		k = minf(0.85, minf(ZONE.size.x / maxf(1.0, with_bait.size.x), ZONE.size.y / maxf(1.0, with_bait.size.y)))
	var whole := box.expand(raw[0] - back * BAIT_LAG / k)
	var shift := ZONE.get_center() - whole.get_center() * k
	_points = PackedVector2Array()
	for p in raw:
		_points.append(p * k + shift)
	_lens = PackedFloat32Array([0.0])
	for i in range(1, _points.size()):
		_lens.append(_lens[i - 1] + _points[i - 1].distance_to(_points[i]))
	_rock = Rect2(shift, Vector2(110.0, 64.0) * k) if bool(shape.rock) else Rect2()
	# O ritmo é o do motor, acelerado o bastante para o laço caber em poucos segundos.
	var pace := float(LakeFishing.data().call.fish[fish_id].pace) * k
	var total := _lens[_lens.size() - 1]
	var waits := 0.0
	for stop: Array in shape.stops:
		waits += float(stop[1])
	var faster := maxf(1.0, (total / pace + waits) / 3.8)
	_speed = pace * faster
	_stops = []
	for stop: Array in shape.stops:
		_stops.append([_lens[int(stop[0])], float(stop[1]) / faster, float(stop[1])])
	_move = total / _speed + waits / faster
	_loop = maxf(3.0, _move + PAUSE)
	_fish_y = clampf(_points[0].y, 20.0, 56.0)
	_build_lane()


## A faixa clara por baixo do caminho: cantos amaciados e sem as pontas compridas de uma linha grossa.
func _build_lane() -> void:
	var total := _lens[_lens.size() - 1]
	var many := maxi(2, ceili(total / 3.0))
	var fine := PackedVector2Array()
	for i in many + 1:
		fine.append(_along(total * i / many))
	for pass_index in 3:
		var soft := fine.duplicate()
		for i in range(1, many):
			soft[i] = fine[i - 1] * 0.25 + fine[i] * 0.5 + fine[i + 1] * 0.25
		fine = soft
	_lane = PackedVector2Array()
	_lane_tris = PackedInt32Array()
	for i in many + 1:
		var way := fine[mini(i + 1, many)] - fine[maxi(i - 1, 0)]
		if way.length() < 0.5:
			way = fine[mini(i + 1, many)] - fine[i]
		var side := way.normalized().orthogonal() * LANE_HALF
		_lane.append(fine[i] + side)
		_lane.append(fine[i] - side)
		if i < many:
			var a := i * 2
			_lane_tris.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])


## Onde a patinha está aos `time` segundos (u do caminho) e quanto falta da parada (0 = andando).
func _paw_at(time: float) -> Vector2:
	var at := 0.0
	var left := time
	for stop: Array in _stops:
		var walk := (float(stop[0]) - at) / _speed
		if left < walk:
			return Vector2(at + left * _speed, 0.0)
		left -= walk
		at = float(stop[0])
		if left < float(stop[1]):
			return Vector2(at, 1.0 - left / float(stop[1]))
		left -= float(stop[1])
	return Vector2(minf(_lens[_lens.size() - 1], at + left * _speed), 0.0)


## Ponto do caminho a `s` u do começo; antes do começo, segue a reta da saída.
func _along(s: float) -> Vector2:
	if s <= 0.0:
		var next := _points[0]
		for p in _points:
			next = p
			if p.distance_to(_points[0]) > 3.0:
				break
		return _points[0] + (next - _points[0]).normalized() * s
	var i := 1
	while i < _lens.size() - 1 and _lens[i] < s:
		i += 1
	var a := _lens[i - 1]
	var b := _lens[i]
	return _points[i - 1].lerp(_points[i], clampf((s - a) / (b - a), 0.0, 1.0) if b > a else 0.0)


func _draw_call() -> void:
	var total := _lens[_lens.size() - 1]
	var state := _paw_at(minf(_clock, _move))
	var after := clampf((_clock - _move) / (PAUSE * 0.6), 0.0, 1.0)  # no fim a isca alcança o lugar
	var bait_s := lerpf(state.x - BAIT_LAG, total, after)
	if _rock.size.x > 0.0:
		var rock := LakeArt.size("boulder")
		_pen.piece("boulder", _rock.position.x, _rock.position.y + 4.0, _rock.size.x * 0.75, 1.0)
		_rock.size.y = _rock.size.x * rock.y / rock.x
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _lane_tris, _lane, PackedColorArray([LANE]))
	for end: Vector2 in [_lane[0].lerp(_lane[1], 0.5), _lane[_lane.size() - 2].lerp(_lane[_lane.size() - 1], 0.5)]:
		_pen.disc(end.x, end.y, LANE_HALF, Color(LANE, LANE.a * 0.7))
	var count := maxi(2, floori(total / DOT_STEP))
	for i in range(1, count + 1):
		var s := total * i / count
		var at := _along(s)
		var passed := s <= bait_s + 1.0
		var r := (3.4 if i == count else 2.2) * (0.55 if passed else 1.0)
		_pen.disc(at.x, at.y, r + 0.9, LakePen.INK)
		_pen.disc(at.x, at.y, r, DOT)
		_pen.disc(at.x - r * 0.3, at.y - r * 0.35, r * 0.3, DOT_SHINE)
	for stop: Array in _stops:
		if float(stop[2]) < 0.3:  # as paradinhas do poraquê não aparecem
			continue
		var at := _along(float(stop[0]))
		_pen.ring(at.x, at.y, 7.0, 3.6, LakePen.INK)
		_pen.ring(at.x, at.y, 7.0, 1.8, LakePen.SUN)
	var paw := _along(state.x)
	var gone := after >= 1.0
	if not gone:
		_pen.glow("gold", paw.x, paw.y, PAW_WIDE * 0.95, 0.85)
		if state.y > 0.0:  # o anel enche até a hora de andar
			_pen.ring(paw.x, paw.y, PAW_WIDE * 0.66, 4.2, LakePen.INK, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - state.y))
			_pen.ring(paw.x, paw.y, PAW_WIDE * 0.66, 2.2, LakePen.SUN, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - state.y))
		_pen.piece("hold", paw.x, paw.y, PAW_WIDE * (1.0 + 0.25 * after), 1.0 - after)
	var bait := _along(bait_s)
	var bait_id := str(LakeFishing.species_def(fish_id).bait)
	var art := LakeArt.size(bait_id)
	_pen.piece(bait_id, bait.x, bait.y, BAIT_TALL * art.x / art.y)
	if gone:
		var age := (_clock - _move - PAUSE * 0.6) / (_loop - _move - PAUSE * 0.6)
		_pen.ring(bait.x, bait.y, 8.0 + 5.0 * age, 2.0, Color(LakePen.SUN, 1.0 - age))
	_fish_y = lerpf(_fish_y, clampf(bait.y, 20.0, 56.0), 1.0 if still else 0.08)
	var wag := 0.0 if still else sin(_clock * 6.0) * 0.04
	_pen.piece(LakeArt.fish_piece(fish_id), FISH_X, _fish_y, FISH_WIDE, 1.0, 1.0, 1.0, wag,
			Color(0.05, 0.16, 0.32) if dim else Color.WHITE)


# --- Para vencer: o jogador-fantasma --------------------------------------------------------------------------------

## O quadro volta devagar ao meio e acompanha a patinha e a argola para nada ficar cortado.
func _follow() -> void:
	var d := _duel
	var low := d.paw_y
	var high := d.paw_y
	if d.phase == "pull" or d.phase == "cheer":
		low = 0.0
		high = 0.0
	elif d.holding and not d.attached:
		low = minf(low, d.ring_y)
		high = maxf(high, d.ring_y)
	# A sombra da próxima parada também aparece inteira.
	for ghost: Dictionary in d.ghosts:
		low = minf(low, float(ghost.y) + 20.0)
		high = maxf(high, float(ghost.y) - 20.0)
	var top := low - (ABOVE + 14.0 if not d.charge.is_empty() else ABOVE)
	var bottom := high + (BELOW + 12.0 if d.stuck else BELOW)
	# Se as duas não cabem, o quadro se afasta.
	_tall = lerpf(_tall, maxf(VIEW_TALL, bottom - top), 0.12)
	_middle = clampf(lerpf(_middle, 4.0, 0.05), bottom - _tall * 0.5, top + _tall * 0.5)


func _restart() -> void:
	_duel = LakeDuel.new(fish_id, {"seed": 7, "diff": 0.0})
	_bits.clear()
	_react = 0.0
	_wait = 1.0
	_over = 0.0
	_tapped = 9.0
	_middle = 4.0
	_tall = VIEW_TALL


## Menos animação: anda a briga até um quadro que conta o jeito e para ali.
func _run_to_picture() -> void:
	for i in 900:
		_play()
		var d := _duel
		if d.time < 1.2 or d.phase != "play" or (d.danger() > 0 and d.holding):
			continue
		if not d.ghosts.is_empty() or d.stuck or d.hidden or not d.charge.is_empty() or (d.goal_on and d.good) \
				or (d.holding and d.tire > 0.2 and Vector2(d.paw_x, d.paw_y).length() > 40.0):
			break
	_bits.clear()


## Um passo: o fantasma encosta, leva a argola até a patinha com um atraso pequeno, solta no vermelho e bate no azul.
func _play() -> void:
	var d := _duel
	_tapped += STEP
	for bit: Array in _bits:
		bit[1] += STEP
	while not _bits.is_empty() and float(_bits[0][1]) > 0.4:
		_bits.remove_at(0)
	if d.finished():
		_over += STEP
		if _over > 1.4:
			_restart()
		return
	_touch(d)
	d.step()
	_follow()
	for event: Dictionary in d.events:
		match str(event.type):
			"pump":
				_tapped = 0.0
				_burst(Vector2(d.paw_x + (34.0 if int(event.n) % 2 else -34.0), d.paw_y - 30.0), 34.0)
			"goal", "letgo", "on", "land", "unstuck":
				_burst(Vector2(d.paw_x, d.paw_y - 40.0), 40.0)
			"won":
				for i in 5:
					_burst(Vector2.from_angle(TAU * i / 5.0) * 58.0, 46.0)
			"splash", "leap":
				_bits.append([Vector2(d.paw_x, 40.0), 0.0, -90.0])
	d.events.clear()


func _burst(at: Vector2, wide: float) -> void:
	if not still and _bits.size() < 10:
		_bits.append([at, 0.0, wide])


func _touch(d: LakeDuel) -> void:
	if d.phase == "pull":
		_wait += STEP
		if _wait >= 0.16:
			_wait = 0.0
			d.tap()
		return
	if d.danger() > 0:
		_react += STEP
		if _react > 0.14 and d.holding:
			d.release()
		return
	_react = 0.0
	if not d.holding:
		_wait += STEP
		if _wait > 0.16 and d.phase != "cheer":
			d.press()
			_wait = 0.0
		return
	_wait = 0.0
	var target := Vector2(d.paw_x, d.paw_y)
	var follow := 0.16
	if d.style == "tug" and d.goal_on:
		var reach := float(d.t.reach)
		target.x = d.paw_x + clampf((d.goal_x - d.paw_x) * 2.4, -reach, reach)
	elif d.stuck:
		target.x = float(d.rock[0]) + (44.0 if fmod(d.time, 0.3) < 0.15 else -44.0)
		follow = 0.35
	d.move((target.x - d.ring_x) * follow, (target.y - d.ring_y) * follow)


# --- Para vencer: o desenho -----------------------------------------------------------------------------------------

func _draw_fight() -> void:
	var d := _duel
	var red := d.danger() == 2
	var blue := d.phase == "pull" or d.phase == "cheer"
	if d.dark:
		_pen.box(0, 0, FRAME.x, FRAME.y, CORNER, DARK)
	if red:
		_pen.box(0, 0, FRAME.x, FRAME.y, CORNER, RED_WASH)
	_pen.save()
	_pen.move(FRAME.x * 0.5, FRAME.y * 0.5)
	var k := FRAME.y / _tall
	_pen.grow(k, k)
	_pen.move(0.0, -_middle)
	var paw := Vector2.ZERO if blue else Vector2(d.paw_x, d.paw_y)
	if red and not still:
		paw.x += sin(_clock * 55.0) * 2.0
	if not blue:
		_draw_track(d)
		_draw_goal(d)
		_draw_ghosts(d)
	_draw_paw(d, paw, blue)
	for i in d.clouds.size():
		var cloud: Dictionary = d.clouds[i]
		_pen.piece("mud", float(cloud.x), float(cloud.y), float(cloud.r) * 2.3, 1.0, -1.0 if i % 2 else 1.0)
	if d.hidden and not blue:  # só as bolhas contam onde ele está
		for i in 3:
			var up := fmod(d.time * 1.4 + i / 3.0, 1.0)
			_pen.piece("bubble", paw.x + (i - 1) * 16.0, paw.y + 16.0 - up * 46.0, 14.0 + i * 3.0, 1.0 - up * 0.5)
	_draw_tire(d, paw, blue)
	if not d.charge.is_empty():
		var many := int(d.charge.n)
		for i in many:
			var x := paw.x + (i - (many - 1) * 0.5) * 34.0
			var lit := i < int(d.charge.lit)
			if lit:
				_pen.glow("gold", x, paw.y - 68.0, 26.0, 0.8)
			_pen.piece("orb_on" if lit else "orb_off", x, paw.y - 68.0, 30.0)
	_draw_ring(d, paw, blue)
	if d.danger() == 2:
		var side := 1.0 if paw.x < 40.0 else -1.0
		_pen.piece("mark_x", paw.x + side * 76.0, paw.y, 48.0)
	for bit: Array in _bits:
		var at: Vector2 = bit[0]
		var age := float(bit[1]) / 0.4
		var wide := float(bit[2])
		if wide < 0.0:
			_pen.piece("splash", at.x, at.y, -wide * (0.7 + 0.4 * age), 1.0 - age)
		else:
			_pen.piece("spark", at.x, at.y - 14.0 * age, wide * (0.6 + 0.5 * age), 1.0 - age)
	_pen.restore()
	if red:
		_pen.box(2, 2, FRAME.x - 4, FRAME.y - 4, CORNER - 2, Color.TRANSPARENT, 3.0, RED_EDGE)


func _draw_track(d: LakeDuel) -> void:
	for place: Dictionary in d.places:
		if d.style == "stuck":
			_pen.piece("boulder", float(place.x), float(place.y) + 42.0, 110.0, 0.4)
		else:
			_pen.disc(float(place.x), float(place.y), 27.0, Color(1, 1, 1, 0.2))
	if d.style == "tug":
		_draw_rail(4.0, 300.0)
	if d.style != "orbit":
		return
	var rx := d.rx if d.rx > 8.0 else float(d.t.rx)
	var ry := d.ry if d.ry > 8.0 else float(d.t.ry)
	_pen.oval(0, 0, rx, ry, 13.0, ORBIT_TRACK)
	for i in 24:
		var angle := TAU * i / 24.0 + _clock * 1.1 * d.spin
		_pen.disc(cos(angle) * rx, sin(angle) * ry, 3.6, ORBIT_DOT)
	_pen.piece("duel_stump", 0, 0, 40.0)
	var base := atan2(d.paw_y / ry, d.paw_x / rx)
	var turn := 1.0 if d.spin >= 0 else -1.0
	for offset: float in [1.15, PI + 0.6]:
		var t := base + turn * offset
		_fx.chevron(_pen, cos(t) * rx, sin(t) * ry, atan2(ry * cos(t) * turn, -rx * sin(t) * turn), 12.0)


## Trilho do cabo de guerra: as pontas com a corda ficam no tamanho natural, só o meio estica.
func _draw_rail(y: float, width: float) -> void:
	var tex := LakeArt.tex("duel_rail")
	var natural := LakeArt.size("duel_rail")
	var px := tex.get_width() / natural.x
	var end := 62.0
	var x := -width * 0.5
	for part: Array in [[0.0, end, x, end], [end, natural.x - end * 2.0, x + end - 0.3, width - end * 2.0 + 0.6],
			[natural.x - end, end, x + width - end, end]]:
		_pen.picture("duel_rail", Rect2(float(part[0]) * px, 0.0, float(part[1]) * px, tex.get_height()),
				Rect2(float(part[2]), y - natural.y * 0.5, float(part[3]), natural.y))


func _draw_goal(d: LakeDuel) -> void:
	if not d.goal_on:
		return
	var beat := 0.0 if still else sin(_clock * 5.0)
	var fade := 0.3 if d.phase == "warn" or d.phase == "red" else 1.0
	var fill := d.goal_fill()
	_pen.glow("green", d.goal_x, 0.0, 96.0 + beat * 3.0, (0.45 + 0.45 * fill) * fade)
	_pen.piece("duel_goal", d.goal_x, 0.0, 128.0 * float(d.d.reach) * (1.0 + 0.04 * beat + 0.08 * fill), fade)


func _draw_ghosts(d: LakeDuel) -> void:
	var wide: float = (SIZES.get(d.style, [80.0, 118.0]) as Array)[0]
	var from := Vector2(d.paw_x, d.paw_y)
	for i in d.ghosts.size():
		var ghost: Dictionary = d.ghosts[i]
		var at := Vector2(float(ghost.x), float(ghost.y))
		if absf(at.x - from.x) > 30.0:
			for j in range(1, 9):
				var k := j / 9.0
				var dot := from.lerp(at, k) - Vector2(0.0, sin(PI * k) * 58.0)
				_pen.disc(dot.x, dot.y, 4.6, ARC_DOT)
				_pen.disc(dot.x, dot.y, 2.8, Color.WHITE)
		if bool(ghost.fake):
			_pen.piece("fake", at.x, at.y, wide * 1.04, 0.9)
		else:
			_pen.piece("hold", at.x, at.y, wide, maxf(0.25, 0.5 - 0.14 * i))
			_pen.ring(at.x, at.y, wide * 0.52, 3.0, Color(1, 1, 1, maxf(0.4, 0.85 - 0.25 * i)))
		from = at


func _draw_paw(d: LakeDuel, paw: Vector2, blue: bool) -> void:
	var wide: float = (SIZES.get(d.style, [80.0, 118.0]) as Array)[0]
	if d.stuck:
		_pen.piece("boulder", float(d.rock[0]), float(d.rock[1]) + 42.0, 136.0)
	var id := "hold"
	var danger := d.danger()
	if blue:
		id = "duel_paw_tired"
	elif danger == 2 or (danger == 1 and (still or int(_clock * 16.0) % 2 == 0)):
		id = "duel_paw_red"
	if d.airborne:
		var high := clampf(-d.paw_y / 112.0, 0.0, 1.0)
		_pen.glow("shade", paw.x, 8.0, 44.0 - 12.0 * high, 0.85 - 0.25 * high)
		wide *= 1.0 + 0.12 * high
	if blue:
		_pen.glow("blue", 0.0, 6.0, 118.0, 0.7)
		_fx.button_base(_pen, 0.0, 6.0, 0.78)
	elif danger == 2:
		_pen.glow("red", paw.x, paw.y, wide * 1.15, 0.9)
	elif d.gold:
		_pen.glow("gold", paw.x, paw.y, wide * 0.95, 0.75)
	else:
		_pen.glow("white", paw.x, paw.y, wide * 0.8, 0.3)
	if d.hidden and not blue:
		return
	var y := paw.y
	var sx := 1.0
	var sy := 1.0
	if blue:
		var press := clampf(1.0 - _tapped / 0.12, 0.0, 1.0)
		y += -8.0 + 11.0 * press
		sy = 1.0 - 0.06 * press
		wide = 84.0
	else:
		sx = 1.0 + 0.17 * d.crouch
		sy = 1.0 - 0.19 * d.crouch
		y += wide * 0.09 * d.crouch
	_pen.piece(id, paw.x, y, wide, 1.0, sx, sy, d.lean * 0.28)


## Anel azul em volta da patinha: quanto falta para puxar (no azul, o tempo que resta).
func _draw_tire(d: LakeDuel, paw: Vector2, blue: bool) -> void:
	if d.danger() == 2 or d.hidden or d.phase == "cheer":
		return
	var r: float = 66.0 if blue else (SIZES.get(d.style, [80.0, 118.0]) as Array)[1] * float(d.d.reach) / 2.0 + 9.0
	var y := paw.y + (6.0 if blue else 0.0)
	_pen.ring(paw.x, y, r, 9.0, TIRE_BACK)
	var k := clampf(d.tire, 0.0, 1.0)
	if k <= 0.004:
		return
	var to := -PI / 2.0 + TAU * k
	_pen.ring(paw.x, y, r, 12.0, LakePen.INK, -PI / 2.0, to)
	_pen.ring(paw.x, y, r, 7.5, TIRE, -PI / 2.0, to)


## A argola do dedo, com a cordinha que desce até ele (fora do quadro).
func _draw_ring(d: LakeDuel, paw: Vector2, blue: bool) -> void:
	if not d.holding or blue or d.fury:
		return
	var at := paw if d.attached else Vector2(d.ring_x, d.ring_y)
	var across: float = (SIZES.get(d.style, [80.0, 118.0]) as Array)[1] * float(d.d.reach)
	var unit := across / LakeArt.size("duel_ring").x
	var loop := at + (LakeArt.anchor("duel_ring", "loop") - LakeArt.anchor("duel_ring", "center")) * unit
	_draw_rope(d, loop, Vector2(at.x * 0.7, _middle + _tall * 0.5 + 14.0))
	if d.gold:
		_pen.ring(at.x, at.y, across * 0.47, 13.0, RING_GOLD)
	elif d.good:
		_pen.ring(at.x, at.y, across * 0.47, 15.0, RING_OK)
	var id := "duel_ring_gold" if d.gold else ("duel_ring_ok" if d.good else "duel_ring")
	var art := LakeArt.size(id) * unit
	var centre := LakeArt.anchor(id, "center") * unit
	_pen.image(id, at.x - centre.x, at.y - centre.y, art.x, art.y)


func _draw_rope(d: LakeDuel, from: Vector2, to: Vector2) -> void:
	var span := to - from
	var normal := span.orthogonal().normalized()
	var taut := d.phase == "play" and (d.style == "tug" or d.stuck)
	var points := PackedVector2Array()
	for i in 15:
		var k := i / 14.0
		var sag := sin(PI * k)
		var p := from.lerp(to, k)
		if taut:
			if not still:
				p += normal * sin(_clock * 55.0 + k * 9.0) * 2.4 * maxf(0.3, d.pull) * sag
		else:
			p += Vector2(clampf(-span.x * 0.16, -16.0, 16.0) * sag, 9.0 * sag)
		points.append(p)
	var color: Color = (ROPE[1] as Color).lerp(ROPE[2], clampf((d.heat - 0.62) / 0.24, 0.0, 1.0)) if d.heat > 0.62 \
			else (ROPE[0] as Color).lerp(ROPE[1], clampf(d.heat / 0.62, 0.0, 1.0))
	_pen.line(points, 9.5, LakePen.INK)
	_pen.line(points, 5.8, color)
	for i in range(1, points.size() - 1, 2):
		var along := (points[i + 1] - points[i - 1]).normalized()
		var tick_side := (along.orthogonal() + along * 0.8).normalized() * 2.9
		_pen.segment(points[i].x - tick_side.x, points[i].y - tick_side.y, points[i].x + tick_side.x, points[i].y + tick_side.y, 1.8, BRAID, false)
