class_name LakeDuelView
extends Control
## A tela da briga nova (docs/plans/pesca_v2/08_BRIGA_NOVA.md): o trilho (ou a roda), a patinha, a argola que o dedo
## leva pela cordinha, o banho vermelho e UMA palavra por vez. Só desenha o `LakeDuel` e traduz o arrasto do dedo em
## u de argola; a regra é toda do motor. Em u (360 de largura), por cima do palco e por baixo do placar.

const FONT := "res://assets/fonts/font_wood.tres"
const INK := Color("4a2408")
const CREAM := Color("fff3d6")
const GOOD := Color("9dff86")
const BAD := Color("ffc2b4")
const SUN := Color("ffd93b")
const ROPE := Color("d9a760")
const ROPE_LIGHT := Color("f6d9a0")

const FRAME_UP := 215.0      ## centro do quadro: altura - isto
const PAW_W := 80.0          ## a sombra do próximo pulo
## Na roda e no cabo de guerra a argola e a patinha são um pouco menores: o toco e o círculo verde aparecem.
const SIZES := {"hops": Vector2(80.0, 118.0), "tug": Vector2(76.0, 102.0), "orbit": Vector2(66.0, 97.0)}
const GOAL_D := 128.0
const STUMP_D := 36.0
const RED_TOP := 170.0       ## o banho vermelho vai até altura - isto
const BASE_GAIN := 1.2
const MAX_GAIN := 10.0
const REACH := Vector2(100.0, 50.0)  ## o quanto cada lado do dedo garante alcançar
const EDGE := 24.0
const BOTTOM := 45.0         ## o dedo nunca precisa descer mais que isto (barra do iPhone)

var game: LakeGame
var _height := 780.0
var _font: Font
var _alpha := 1.0            ## interpolação entre passos
var _time := 0.0
var _delta := 0.0
var _show := 0.0             ## o quadro entra macio
var _ring_show := 0.0
var _ring_pop := 0.0
var _ok := 0.0               ## argola verde (0..1)
var _squash := 0.0           ## > 0 achata, < 0 estica
var _squash_vel := 0.0
var _red := 0.0              ## altura do banho (0..1)
var _red_a := 0.0
var _flow := 0.0             ## pontinhos da roda andando
var _spin_shown := 1
var _good_for := 0.0
var _right_for := 0.0        ## há quanto tempo está certo no vermelho (dedo fora)
var _word := ""
var _word_color := CREAM
var _word_age := 0.0
var _flash_word := ""        ## palavra curta que passa na frente (nó perdido)
var _flash_left := 0.0
var _off_for := 0.0
var _turned := 0.0           ## quanto a roda já andou (para "Gire junto!")
var _last_paw := Vector2.ZERO
var _bits: Array[Dictionary] = []
var _bubble_left := 0.0

# Dedo: onde encostou, onde está e o ganho de cada lado.
var finger := Vector2.ZERO
var _finger_on := false
var _anchor := Vector2.ZERO
var _anchor_ring := Vector2.ZERO
var _gain_left := BASE_GAIN
var _gain_right := BASE_GAIN
var _gain_down := BASE_GAIN
var _gain_up := BASE_GAIN


func setup(p_game: LakeGame, k: float, height_u: float) -> void:
	game = p_game
	_height = height_u
	scale = Vector2.ONE * k
	size = Vector2(360.0, height_u)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_font = load(FONT) as Font


## Ha uma briga nova na tela?
static func duel_of(run: LakeFishing.Run) -> LakeDuel:
	return run.duel if run != null and run.state == "fight" else null


func center() -> Vector2:
	return Vector2(180.0, _height - FRAME_UP)


## A palavra que está na tela ("" = nenhuma).
func word() -> String:
	return _word


# --- Dedo ---------------------------------------------------------------------------------------------------------

## O dedo encostou em `at` (u de tela); a argola nasceu na patinha. Aqui se mede quanto cabe até cada borda.
func press_at(at: Vector2) -> void:
	var duel := duel_of(game.run)
	finger = at
	_finger_on = true
	if duel == null:
		return
	_anchor = at
	_anchor_ring = duel.ring
	_gain_right = _gain(REACH.x - duel.ring.x, 360.0 - EDGE - at.x, 360.0 - at.x)
	_gain_left = _gain(REACH.x + duel.ring.x, at.x - EDGE, at.x)
	# Para baixo há menos tela: o ganho pode subir mais, para descer a argola sem chegar na barra do iPhone.
	# Na roda a patinha desce e sobe: o curso vertical cresce junto com o raio.
	var deep := maxf(REACH.y, float(duel.t.get("radius", 0.0)) + 14.0)
	_gain_down = _gain(deep - duel.ring.y, _height - BOTTOM - at.y, 0.0)
	_gain_up = _gain(deep + duel.ring.y, at.y - 80.0, at.y)
	_ring_pop = 1.0


## 1:1 vezes 1,2; se não couber até a borda, sobe o necessário.
func _gain(need: float, room: float, hard: float) -> float:
	var space := maxf(room, maxf(hard * 0.6, 10.0))
	return clampf(need / space, BASE_GAIN, MAX_GAIN)


## O dedo andou: onde a argola deveria estar, em u de argola, e o quanto pedir ao motor.
func drag_to(at: Vector2) -> void:
	finger = at
	var duel := duel_of(game.run)
	if duel == null or not duel.holding:
		return
	var off := at - _anchor
	var gx := _gain_right if off.x >= 0.0 else _gain_left
	var gy := _gain_down if off.y >= 0.0 else _gain_up
	var want := _anchor_ring + Vector2(off.x * gx, off.y * gy)
	var limit: Array = duel.cfg.ring_limit
	var held := Vector2(clampf(want.x, -float(limit[0]), float(limit[0])), clampf(want.y, -float(limit[1]), float(limit[1])))
	# Passou do fim do curso: o dedo "arrasta" o ponto de partida, e voltar responde na hora.
	if held.x != want.x:
		_anchor.x = at.x - (held.x - _anchor_ring.x) / gx
	if held.y != want.y:
		_anchor.y = at.y - (held.y - _anchor_ring.y) / gy
	game.run.move(held.x - duel.ring.x, held.y - duel.ring.y)


func lift() -> void:
	_finger_on = false


# --- Eventos ------------------------------------------------------------------------------------------------------

func event(data: Dictionary) -> void:
	var duel: LakeDuel = game.run.duel if game.run != null else null
	if duel == null:
		return
	var at := center() + duel.paw
	match str(data.type):
		"duel_on":
			if duel.trick != "tug":
				_sparks(at, GOOD, 10)
				_ring_pop = 1.0
				Haptics.tap()
		"duel_hop":
			Haptics.tap()
		"duel_warn":
			Haptics.tap()
		"duel_red":
			_squash_vel += 5.0
			Haptics.big()
		"duel_let_go":
			_sparks(at, SUN, 16)
		"duel_goal":
			_sparks(center() + duel.goal, GOOD, 22)
			_squash_vel -= 4.0
			Haptics.success()
		"duel_turn":
			Haptics.tap()
		"tired":
			_sparks(at, Color("aee6ff"), 18)
		"snap":
			_flash_word = "Um nó!"
			_flash_left = 1.0


func _sparks(at: Vector2, color: Color, count: int) -> void:
	if Motion.reduced:
		return
	for i in count:
		var dir := Vector2.from_angle(TAU * i / count + randf() * 0.4)
		_bits.append({"at": at + dir * 40.0, "vel": dir * randf_range(60.0, 150.0), "t": 0.0, "color": color, "r": randf_range(2.5, 5.0)})


# --- Quadro -------------------------------------------------------------------------------------------------------

func tick(delta: float, alpha: float) -> void:
	var duel := duel_of(game.run)
	_alpha = alpha
	_delta = delta
	_time += delta
	_show = move_toward(_show, 1.0 if duel != null else 0.0, delta / 0.18)
	visible = _show > 0.0
	for i in range(_bits.size() - 1, -1, -1):
		var bit := _bits[i]
		bit.t += delta
		if bit.t > 0.5:
			_bits.remove_at(i)
			continue
		bit.at += (bit.vel as Vector2) * delta
		bit.vel = (bit.vel as Vector2) * (1.0 - delta * 3.0)
	_flash_left = maxf(0.0, _flash_left - delta)
	var red := duel != null and duel.phase == "red"
	_red = move_toward(_red, 1.0, delta / 0.16) if red else _red
	_red_a = move_toward(_red_a, 1.0 if red else 0.0, delta / (0.08 if red else 0.2))
	if _red_a <= 0.0:
		_red = 0.0
	if duel != null:
		_step_duel(duel, delta)
	queue_redraw()


func _step_duel(duel: LakeDuel, delta: float) -> void:
	_ring_show = move_toward(_ring_show, 1.0 if duel.holding else 0.0, delta / 0.1)
	var good := duel.reeling and duel.phase not in ["warn", "red"]
	if duel.trick == "tug":
		# No cabo de guerra o verde é o lugar: dentro do círculo a argola fica verde, fora fica creme.
		good = duel.holding and duel.phase == "play" and duel.goal != Vector2.INF and duel.paw.distance_to(duel.goal) <= float(duel.t.goal_radius)
	_ok = move_toward(_ok, 1.0 if good else 0.0, delta / 0.1)
	_ring_pop = move_toward(_ring_pop, 0.0, delta / 0.2)
	# Mola do achatado: agacha antes do pulo, estica no ar, volta balançando.
	var speed := (duel.paw - _last_paw).length() / maxf(delta, 0.001) if delta > 0.0 else 0.0
	_last_paw = duel.paw
	var target := duel.crouch
	if duel.trick == "hops" and speed > 60.0:
		target = -0.6
	_squash_vel += (target - _squash) * 260.0 * delta
	_squash_vel *= exp(-18.0 * delta)
	_squash = clampf(_squash + _squash_vel * delta, -1.0, 1.2) if not Motion.reduced else 0.0
	if duel.spin != 0:
		_spin_shown = duel.spin
		_flow += duel.spin * delta * 0.7
		if duel.holding and duel.on:
			_turned += delta
	_good_for = _good_for + delta if good else 0.0
	_off_for = _off_for + delta if duel.holding and not duel.on else 0.0
	if duel.phase == "red":
		_bubble_left -= delta
		if _bubble_left <= 0.0 and game.stage != null and game.run.hooked >= 0:
			_bubble_left = 0.18
			game.stage.fx.call("bubbles", game.run.fish[game.run.hooked].pos, 3)
	_choose_word(duel, delta)


func _choose_word(duel: LakeDuel, delta: float) -> void:
	var next := ""
	var color := CREAM
	if duel.phase in ["warn", "red"]:
		_right_for = 0.0 if duel.holding else _right_for + delta
		if _right_for < 0.7:
			next = "Solte!"
			color = BAD
	elif _flash_left > 0.0:
		next = _flash_word
		color = BAD
	elif duel.phase == "wait":
		# O dedo que fisgou ainda está na tela: ele não conta.
		next = "Solte e segure!" if game.run.holding and not duel.holding else "Segure!"
	elif duel.phase == "tired":
		next = "Recolha!"
		color = GOOD
	elif not duel.holding:
		next = "Agora!"
		color = GOOD
	elif duel.trick == "tug":
		if duel.goal_fill <= 0.0 and _good_for < 1.0:
			next = "Puxe para o verde!"
	elif duel.trick == "orbit" and _turned < 0.5 / float(duel.t.turns_per_second[0]):
		next = "Gire junto!"
	elif _off_for > 0.5:
		next = "Vá junto!"
	if next != _word:
		_word = next
		_word_color = color
		_word_age = 0.0
	_word_age += delta


# --- Desenho ------------------------------------------------------------------------------------------------------

func _draw() -> void:
	if game == null or game.run == null or _show <= 0.0:
		return
	var duel: LakeDuel = game.run.duel
	if duel == null:
		return
	var mid := center()
	var a := _show
	_draw_red()
	var paw := duel.paw_prev.lerp(duel.paw, _alpha)
	var ring := duel.ring_prev.lerp(duel.ring, _alpha)
	_draw_track(duel, mid, a)
	if duel.ghost != Vector2.INF:
		_piece("hold", mid + duel.ghost, PAW_W, Vector2.ONE, Color(1, 1, 1, 0.38 * a))
		draw_arc(mid + duel.ghost, PAW_W * 0.52, 0.0, TAU, 40, Color(1, 1, 1, 0.6 * a), 2.0, true)
	if duel.goal != Vector2.INF and duel.phase != "tired":
		# No vermelho o verde apaga: a única ordem é tirar o dedo.
		_draw_goal(duel, mid, a * (0.3 if duel.phase in ["warn", "red"] else 1.0))

	# Patinha.
	var id := "hold"
	if duel.phase == "red":
		id = "duel_paw_red"
	elif duel.phase == "warn" and (Motion.reduced or int((duel.phase_dur - duel.phase_left) * 12.0) % 2 == 0):
		id = "duel_paw_red"
	elif duel.phase == "tired":
		id = "duel_paw_tired"
	var at := mid + paw
	if duel.phase == "red" and not Motion.reduced and duel.phase_dur - duel.phase_left < 0.18:
		at.x += sin(_time * 90.0) * 5.0  # o tranco
	var wide: float = (SIZES[duel.trick] as Vector2).x
	var squash := Vector2(1.0 + 0.16 * _squash, 1.0 - 0.18 * _squash)
	if duel.phase == "tired" and not Motion.reduced:
		squash *= 1.0 + 0.05 * sin(_time * 8.0)
		draw_circle(at, wide * 0.66 + 3.0 * sin(_time * 8.0), Color(0.62, 0.88, 1.0, 0.28 * a), true, -1.0, true)
	draw_circle(at + Vector2(0, 7), wide * 0.47, Color(0.0, 0.05, 0.14, 0.28 * a), true, -1.0, true)
	_piece(id, at + Vector2(0.0, wide * 0.09 * _squash), wide, squash, Color(1, 1, 1, a))

	_draw_ring(duel, mid, paw if duel.trick == "tug" else ring, a)
	_draw_bits()
	_draw_hand(duel, mid, a)
	_draw_word(duel, mid, a)


func _draw_red() -> void:
	if _red_a <= 0.0:
		return
	var top := _height - RED_TOP * (_red if not Motion.reduced else 1.0)
	var soft := Color(0.93, 0.16, 0.12, 0.0)
	var mid := Color(0.93, 0.16, 0.12, 0.48 * _red_a)
	var low := Color(0.80, 0.08, 0.08, 0.72 * _red_a)
	var turn := minf(_height, top + 62.0)
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(360, top), Vector2(360, turn), Vector2(0, turn)]),
			PackedColorArray([soft, soft, mid, mid]))
	draw_polygon(PackedVector2Array([Vector2(0, turn), Vector2(360, turn), Vector2(360, _height), Vector2(0, _height)]),
			PackedColorArray([mid, mid, low, low]))


func _draw_track(duel: LakeDuel, mid: Vector2, a: float) -> void:
	if duel.trick == "orbit":
		var radius := float(duel.t.radius)
		draw_arc(mid, radius, 0.0, TAU, 64, Color(0.03, 0.14, 0.26, 0.45 * a), 13.0, true)
		for i in 26:
			var ang := TAU * i / 26.0 + _flow * 1.6
			draw_circle(mid + Vector2.from_angle(ang) * radius, 3.2, Color(1.0, 0.95, 0.82, 0.9 * a), true, -1.0, true)
		_piece("duel_stump", mid, STUMP_D, Vector2.ONE, Color(1, 1, 1, a))
		if duel.phase in ["play", "wait"]:
			# Setinhas do sentido, na frente e atrás da patinha.
			var base := duel.paw.angle() if duel.paw.length() > 8.0 else -PI * 0.5
			for side: float in [1.15, PI + 0.6]:
				var ang := base + _spin_shown * side
				var spot := mid + Vector2.from_angle(ang) * radius
				var dir := Vector2.from_angle(ang + _spin_shown * PI * 0.5)
				_chevron(spot, dir, 13.0, a)
		return
	var wide := 270.0 if duel.trick == "tug" else 252.0
	_piece("duel_rail", mid + Vector2(0, 4), wide, Vector2(1.0, 0.82), Color(1, 1, 1, a))


func _chevron(at: Vector2, dir: Vector2, size_u: float, a: float) -> void:
	var side := dir.orthogonal()
	var points := PackedVector2Array([at - dir * size_u * 0.6 + side * size_u * 0.8, at + dir * size_u * 0.6, at - dir * size_u * 0.6 - side * size_u * 0.8])
	draw_polyline(points, Color(INK, a), 9.0, true)
	draw_polyline(points, Color(CREAM, a), 4.6, true)


func _draw_goal(duel: LakeDuel, mid: Vector2, a: float) -> void:
	var spot := mid + duel.goal
	var beat := 0.0 if Motion.reduced else sin(_time * 5.0)
	draw_circle(spot, GOAL_D * 0.60 + beat * 2.0, Color(0.62, 1.0, 0.45, (0.18 + 0.22 * duel.goal_fill) * a * a), true, -1.0, true)
	_piece("duel_goal", spot, GOAL_D * (1.0 + 0.04 * beat + 0.08 * duel.goal_fill), Vector2.ONE, Color(1, 1, 1, a))
	if duel.goal_fill > 0.0:
		# Anel que fecha: quanto falta para puxar o pedaço grande.
		var r := GOAL_D * 0.5 + 16.0
		draw_arc(spot, r, -PI * 0.5, -PI * 0.5 + TAU * duel.goal_fill, 48, Color(INK, a), 11.0, true)
		draw_arc(spot, r, -PI * 0.5, -PI * 0.5 + TAU * duel.goal_fill, 48, Color(0.75, 1.0, 0.55, a), 6.0, true)


func _draw_ring(duel: LakeDuel, mid: Vector2, ring: Vector2, a: float) -> void:
	if _ring_show <= 0.0:
		return
	var alpha := a * _ring_show
	var at := mid + ring
	var scale_now := 1.0 + 0.14 * _ring_pop * _ring_pop + (1.0 - _ring_show) * 0.25
	var id := "duel_ring_ok" if _ok > 0.5 else "duel_ring"
	var across: float = (SIZES[duel.trick] as Vector2).y
	var unit := across / LakeArt.size(id).x * scale_now
	var loop := at + (LakeArt.anchor(id, "loop") - LakeArt.anchor(id, "center")) * unit
	var hand := finger if _finger_on else at + Vector2(0.0, 112.0)
	_draw_rope(duel, loop, hand, alpha)
	if _ok > 0.0:
		draw_arc(at, across * 0.47 * scale_now, 0.0, TAU, 56, Color(0.65, 1.0, 0.4, 0.34 * _ok * alpha), 15.0, true)
	var box := LakeArt.size(id) * unit
	draw_texture_rect(LakeArt.tex(id), Rect2(at - LakeArt.anchor(id, "center") * unit, box), false, Color(1, 1, 1, alpha))
	# Brilho no dedo e o pegador da corda.
	draw_circle(hand, 34.0, Color(1.0, 0.97, 0.80, 0.16 * alpha), true, -1.0, true)
	draw_circle(hand, 24.0, Color(1.0, 0.97, 0.80, 0.22 * alpha), true, -1.0, true)
	_piece("duel_knob", hand, 36.0, Vector2.ONE, Color(1, 1, 1, alpha))


## Cordinha da argola ao dedo: solta e curva; no cabo de guerra, esticada e tremendo.
func _draw_rope(duel: LakeDuel, from: Vector2, to: Vector2, a: float) -> void:
	var points := PackedVector2Array()
	var taut := duel.trick == "tug" and duel.phase == "play"
	var span := to - from
	var side := span.orthogonal().normalized() if span.length() > 1.0 else Vector2.RIGHT
	for i in 15:
		var k := i / 14.0
		var at := from.lerp(to, k)
		if taut:
			if not Motion.reduced:
				at += side * sin(_time * 55.0 + k * 9.0) * 2.4 * duel.pull * sin(PI * k)
		else:
			at += Vector2(clampf(-span.x * 0.16, -16.0, 16.0), 9.0) * sin(PI * k)
		points.append(at)
	draw_polyline(points, Color(INK, a), 9.5, true)
	draw_polyline(points, Color(ROPE, a), 5.8, true)
	for i in range(1, points.size() - 1, 2):
		var dir := (points[i + 1] - points[i - 1]).normalized()
		var across := (dir.orthogonal() + dir * 0.8).normalized() * 2.9
		draw_line(points[i] - across, points[i] + across, Color(ROPE_LIGHT, a), 1.8, true)


## Antes do primeiro toque: a mão encosta em laço embaixo da patinha.
func _draw_hand(duel: LakeDuel, mid: Vector2, a: float) -> void:
	if duel.phase != "wait" or game.run.holding or _quiet():
		return
	var k := 0.45 if Motion.reduced else fposmod(_time / 1.3, 1.0)
	var down := smoothstep(0.0, 0.35, k) - smoothstep(0.7, 1.0, k)
	var tip := mid + Vector2(6.0, 66.0) + Vector2(14.0, 30.0) * (1.0 - down)
	if down > 0.9:
		var ripple := clampf((k - 0.35) / 0.35, 0.0, 1.0)
		draw_arc(tip, 12.0 + ripple * 26.0, 0.0, TAU, 36, Color(1, 1, 1, (1.0 - ripple) * a), 3.0, true)
	var grow := 1.35
	var box := LakeArt.size("hand") * grow
	draw_texture_rect(LakeArt.tex("hand"), Rect2(tip - LakeArt.anchor("hand", "finger") * grow, box), false, Color(1, 1, 1, a))


## A vovó está falando (ou a pergunta de sair): sem palavra nem mão por baixo.
func _quiet() -> bool:
	return game.confirming or (game.guide != null and bool(game.guide.call("frozen", game.run)))


func _draw_word(duel: LakeDuel, mid: Vector2, a: float) -> void:
	if _word == "" or _quiet():
		return
	var px := 40 if _word.length() < 12 else 31
	var up := 140.0 if duel.trick == "orbit" else 108.0
	var pop := 1.0 if Motion.reduced else 1.0 + 0.28 * maxf(0.0, 1.0 - _word_age / 0.14)
	var width := _font.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_set_transform(mid + Vector2(0.0, -up), 0.0, Vector2.ONE * pop)
	var pos := Vector2(-width * 0.5, px * 0.35)
	draw_string_outline(_font, pos, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 12, Color(INK, a))
	draw_string(_font, pos, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(_word_color, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bits() -> void:
	for bit in _bits:
		var k: float = bit.t / 0.5
		draw_circle(bit.at, float(bit.r) * (1.0 - k * 0.6), Color(bit.color, 1.0 - k * k), true, -1.0, true)


## Peça centrada com a largura pedida (u).
func _piece(id: String, at: Vector2, wide: float, squash := Vector2.ONE, tint := Color.WHITE) -> void:
	var texture := LakeArt.tex(id)
	var box := Vector2(wide, wide * texture.get_height() / float(texture.get_width())) * squash
	draw_texture_rect(texture, Rect2(at - box * 0.5, box), false, tint)
