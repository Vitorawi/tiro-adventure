class_name FishAlmanacTrick
extends Control
## Desenho animado (laço de 2 s) de um truque do almanaque: "Para chamar" (`call`, chave = `likes` do peixe) e
## "Para vencer" (`fight`, chave = `move` do golpe). Um desenhista só, parametrizado; nada é recriado por quadro.
## Quem manda é quem usa: `tick(delta)` só na página à vista. Com Menos animação fica num quadro que ainda se entende
## (`still_at`). A mãozinha mostra o que o DEDO faz: encostado (anel) = puxa/recolhe; levantado = solta.

const LOOP := 2.0
const BIG := 1.3          ## tamanho dos peixes no desenho
const INK := Color("5b3417")
const PULL := Color("d8432f")     ## seta do jogador
const WHITE := Color(1, 1, 1, 0.95)
const SAND := Color("e0b86e")
const BASE := Vector2(148, 68)    ## o desenho é feito neste quadro e escalado para o tamanho do nó
const CALLS := ["hops", "near_top", "still_plants", "slow_rise", "nibble_wait", "still_bottom", "drag_bottom", "fast_side",
		"still_then_pull", "still_rock", "still_wood", "flee", "fast_flee", "legend"]
const FIGHTS := ["zigzag", "wiggle", "weeds", "runs", "nibbles", "cries", "mud", "jumps", "tug", "dive", "jump_runs", "stuck",
		"feint_gnaw", "runs_jumps", "wrap", "high_jumps", "sleepy_burst", "shock", "golden", "tug_current", "three_jumps",
		"double_feint", "dark"]

var kind := "call"
var key := "hops"
var keys: Array = []      ## vários golpes (lendas): um por volta
var fish: Texture2D
var bait: Texture2D
var clock := 0.0
var still := false
var _font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	_font = load(HomeUi.FONT) as Font


func setup(what: String, value: String, fish_tex: Texture2D, bait_tex: Texture2D, frozen: bool, list: Array = []) -> void:
	kind = what
	key = value
	keys = list
	fish = fish_tex
	bait = bait_tex
	still = frozen
	clock = still_at() * LOOP if frozen else 0.0
	queue_redraw()


## Quadro parado que ainda conta o truque.
func still_at() -> float:
	if kind == "call":
		return 0.8 if key == "nibble_wait" or key == "still_then_pull" else 0.4
	return 0.7 if key in ["jumps", "high_jumps", "three_jumps", "feint_gnaw", "double_feint"] else 0.35


func tick(delta: float) -> void:
	if still:
		return
	clock = fmod(clock + delta, LOOP * maxf(1.0, float(keys.size())))
	queue_redraw()


func _draw() -> void:
	if size.x <= 1.0:
		return
	var k := minf(size.x / BASE.x, size.y / BASE.y)
	draw_set_transform((size - BASE * k) / 2.0, 0.0, Vector2(k, k))
	_base = Transform2D(0.0, Vector2(k, k), 0.0, (size - BASE * k) / 2.0)
	var move := key
	if not keys.is_empty():
		move = str(keys[int(clock / LOOP) % keys.size()])
	var t := fmod(clock, LOOP) / LOOP
	if kind == "call":
		_call(move, t)
	else:
		_fight(move, t)


var _base := Transform2D.IDENTITY


# --- Peças ----------------------------------------------------------------------------------------------------

func _piece(tex: Texture2D, center: Vector2, width: float, flip := false, rot := 0.0, tint := Color.WHITE) -> void:
	if tex == null:
		return
	var s := Vector2(width, width * tex.get_height() / float(tex.get_width()))
	draw_set_transform_matrix(_base * Transform2D(rot, Vector2(-1.0 if flip else 1.0, 1.0), 0.0, center))
	draw_texture_rect(tex, Rect2(-s / 2.0, s), false, tint)
	draw_set_transform_matrix(_base)


## Peixe: a arte olha para a direita.
func _swim(center: Vector2, left := false, width := 46.0, rot := 0.0, tint := Color.WHITE) -> void:
	_piece(fish, center, width * BIG, left, -rot if left else rot, tint)


func _bait(at: Vector2, height := 29.0) -> void:
	if bait != null:
		_piece(bait, at, height * bait.get_width() / float(bait.get_height()))


func _line(from: Vector2, to: Vector2, color := WHITE, sag := 0.0) -> void:
	var points := PackedVector2Array()
	for i in 9:
		var p := from.lerp(to, i / 8.0)
		p.y += sin(i / 8.0 * PI) * sag
		points.append(p)
	draw_polyline(points, Color(INK, 0.55), 2.4, true)
	draw_polyline(points, color, 1.2, true)


func _arrow(from: Vector2, to: Vector2, color := PULL, width := 3.5) -> void:
	var dir := (to - from).normalized()
	var side := dir.orthogonal()
	var neck := to - dir * 7.0
	var head := PackedVector2Array([to + dir * 1.5, neck + side * 6.0, neck - side * 6.0])
	var edge := PackedVector2Array([to + dir * 4.0, neck + side * 8.0 - dir, neck - side * 8.0 - dir])
	draw_line(from, neck, Color(INK, 0.75), width + 2.2, true)
	draw_colored_polygon(edge, Color(INK, 0.75))
	draw_line(from, neck + dir, color, width, true)
	draw_colored_polygon(head, color)


## Mãozinha com o dedo em `tip`. `down` = encostado na tela (anel).
func _hand(tip: Vector2, down: bool) -> void:
	var tex := LakeArt.tex("hand")
	if tex == null:
		return
	var h := 40.0
	var w := h * tex.get_width() / float(tex.get_height())
	var finger := Vector2(72.0 / 114.0 * w, 6.0 / 187.0 * h)
	tip.y = minf(tip.y, 33.0)
	var lift := 0.0 if down else 6.0
	if down:
		draw_circle(tip, 8.0, Color(1, 1, 1, 0.35), true, -1.0, true)
		draw_arc(tip, 8.0, 0.0, TAU, 24, WHITE, 1.8, true)
	draw_texture_rect(tex, Rect2(tip - finger + Vector2(-lift * 0.4, -lift if kind == "fight" else 0.0), Vector2(w, h)), false)
	if not down and kind == "fight":
		_arrow(Vector2(tip.x + 24, tip.y + 24), Vector2(tip.x + 24, tip.y + 2), WHITE, 2.6)


func _text(value: String, at: Vector2, px: int, color := INK) -> void:
	draw_string_outline(_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, WHITE)
	draw_string(_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _floor(y := 62.0) -> void:
	var points := PackedVector2Array([Vector2(0, BASE.y)])
	for i in 9:
		points.append(Vector2(BASE.x * i / 8.0, y + sin(i * 1.9) * 1.8))
	points.append(BASE)
	draw_colored_polygon(points, Color(SAND, 0.85))


func _surface(y := 12.0, t := 0.0) -> void:
	var points := PackedVector2Array()
	for i in 25:
		points.append(Vector2(BASE.x * i / 24.0, y + sin(i * 0.9 + t * TAU) * 1.4))
	draw_polyline(points, Color(0.15, 0.55, 0.8, 0.8), 3.6, true)
	draw_polyline(points, WHITE, 1.6, true)


func _pause_mark(at: Vector2) -> void:
	for dx: float in [-3.5, 3.5]:
		draw_rect(Rect2(at.x + dx - 2.0, at.y - 6.0, 4.0, 12.0), Color(INK, 0.85))


func _speed(at: Vector2, left := false) -> void:
	var s := 1.0 if left else -1.0
	for i in 3:
		var y := at.y - 7.0 + i * 7.0
		draw_line(Vector2(at.x + s * (4 + i % 2 * 4), y), Vector2(at.x + s * (18 + i % 2 * 4), y), WHITE, 1.8, true)


static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


# --- Para chamar ----------------------------------------------------------------------------------------------

func _call(move: String, t: float) -> void:
	var tip := Vector2(14, -6)
	var lure := Vector2(70, 32)
	var fish_at := Vector2(118, 36)
	var left := true
	var press := false
	var hand := Vector2(20, 38)
	match move:
		"hops":
			var hop := absf(sin(t * PI * 3.0))
			lure = Vector2(52 + t * 24, 46 - hop * 20)
			press = fmod(t * 3.0, 1.0) < 0.5
			fish_at = Vector2(122 - t * 12, 42 - hop * 6)
			draw_arc(Vector2(64, 46), 12, PI, TAU, 10, Color(1, 1, 1, 0.6), 1.4, true)
			draw_arc(Vector2(89, 46), 11, PI, TAU, 10, Color(1, 1, 1, 0.6), 1.4, true)
		"near_top":
			_surface(13, t)
			lure = Vector2(66 + sin(t * TAU) * 8, 23 + sin(t * TAU * 2.0) * 2)
			fish_at = Vector2(112 - _ease(t * 1.4) * 18, 56 - _ease(t * 1.4) * 26)
			press = fmod(t * 4.0, 1.0) < 0.4
			_arrow(Vector2(42, 54), Vector2(42, 26), WHITE, 2.6)
			hand = Vector2(18, 38)
		"still_plants":
			_floor()
			_piece(LakeArt.tex("plant_2"), Vector2(104, 34), 34)
			lure = Vector2(70, 42 + sin(t * TAU) * 0.8)
			fish_at = Vector2(126 - _ease(t * 1.3 - 0.2) * 24, 44)
			_pause_mark(Vector2(48, 40))
		"slow_rise":
			lure = Vector2(70, 56 - _ease(t) * 36)
			fish_at = Vector2(114 - _ease(t) * 16, 62 - _ease(t * 0.9) * 30)
			press = true
			for i in 4:
				draw_circle(Vector2(50, 54 - i * 9), 1.6, WHITE)
			_arrow(Vector2(50, 24), Vector2(50, 8), WHITE, 2.4)
			hand = Vector2(22, 40 - _ease(t) * 16)
		"nibble_wait":
			var bite := t > 0.68
			var peck := 0.0 if bite else maxf(0.0, sin(t * PI * 6.0)) * 7.0
			lure = Vector2(70, 34 + (4.0 if bite else 0.0))
			fish_at = Vector2(102 - peck - (14.0 if bite else 0.0), 38)
			press = bite
			hand = Vector2(22, 38)
			_text("!" if bite else "?", Vector2(88, 24), 22 if bite else 16, PULL if bite else INK)
		"still_bottom":
			_floor(56)
			lure = Vector2(68, 24 + _ease(t * 2.2) * 26)
			fish_at = Vector2(128 - _ease(t * 1.4 - 0.35) * 30, 46)
			if t > 0.45:
				_pause_mark(Vector2(46, 44))
		"drag_bottom":
			_floor(56)
			var x := 62.0 - cos(t * TAU) * 28.0  # vai e volta
			lure = Vector2(x, 49)
			fish_at = Vector2(x + 40, 44)
			press = true
			for i in 3:
				draw_circle(Vector2(x - 10 - i * 8, 56 - i), 3.2 - i * 0.7, Color(0.75, 0.55, 0.3, 0.8))
			_arrow(Vector2(72, 63), Vector2(36, 63), WHITE, 2.4)
			_arrow(Vector2(72, 63), Vector2(108, 63), WHITE, 2.4)
			hand = Vector2(x - 24, 30)
		"fast_side":
			var x := 69.0 - cos(t * TAU) * 38.0  # vai e volta depressa
			var going := t < 0.5
			lure = Vector2(x, 32)
			fish_at = Vector2(x + (-34.0 if going else 34.0), 46)
			left = not going
			press = true
			_speed(Vector2(x + (-4.0 if going else 14.0), 26))
			_arrow(Vector2(68, 64), Vector2(32, 64), WHITE, 2.4)
			_arrow(Vector2(68, 64), Vector2(104, 64), WHITE, 2.4)
			hand = Vector2(x + 6, 40)
		"still_then_pull":
			_floor(60)
			var yank := _ease((t - 0.62) * 6.0)
			lure = Vector2(68 - yank * 6, 46 - yank * 20)
			fish_at = Vector2(122 - _ease((t - 0.7) * 4.0) * 34, 46 - _ease((t - 0.7) * 4.0) * 14)
			press = t > 0.62
			hand = Vector2(22, 40 - yank * 18)
			if t < 0.62:
				_pause_mark(Vector2(46, 42))
			else:
				_arrow(Vector2(48, 46), Vector2(48, 18), PULL)
		"still_wood":
			_floor(60)
			_piece(LakeArt.tex("log_small"), Vector2(58, 42), 46)
			lure = Vector2(82, 44)
			fish_at = Vector2(132 - _ease(t * 1.3 - 0.2) * 22, 44)
			_pause_mark(Vector2(32, 44))
		"still_rock":
			_floor(60)
			_piece(LakeArt.tex("rock_cave"), Vector2(58, 42), 40)
			lure = Vector2(80, 46)
			fish_at = Vector2(130 - _ease(t * 1.3 - 0.2) * 22, 46)
			_pause_mark(Vector2(32, 44))
		"flee", "fast_flee":
			var quick := move == "fast_flee"
			var x := 92.0 - _ease(t * (1.3 if quick else 1.0)) * 46
			lure = Vector2(x, 36 - (0.0 if quick else _ease(t) * 14))
			fish_at = Vector2(x + 44, 40 - (0.0 if quick else _ease(t) * 8))
			press = true
			if quick:
				_speed(Vector2(x + 4, 30), true)
				_arrow(Vector2(96, 14), Vector2(50, 14), WHITE, 2.6)
			else:
				_arrow(Vector2(102, 20), Vector2(62, 8), WHITE, 2.6)
			hand = Vector2(x - 26, 38)
			tip = Vector2(x - 40, -6)
		"legend":
			var x := -30.0 + t * 210.0
			_swim(Vector2(x, 38), false, 76, 0.0, Color(0.04, 0.13, 0.27, 0.75))
			lure = Vector2(74, 30 + sin(t * TAU) * 3)
			_text("?" if t < 0.5 else "!", Vector2(92, 22), 20, PULL)
			fish_at = Vector2(-200, 0)
	_line(tip, lure + Vector2(2, -8))
	_bait(lure)
	if fish_at.x > -100:
		fish_at = Vector2(clampf(fish_at.x, 31.0, 117.0), minf(fish_at.y, 50.0))
		_swim(fish_at, left)
	_hand(hand, press)


# --- Para vencer ----------------------------------------------------------------------------------------------

func _fight(move: String, t: float) -> void:
	var at := Vector2(106, 36)
	var left := false        # o peixe olha para a direita quando corre para longe
	var rot := 0.0
	var width := 50.0
	var hand := Vector2(28, 38)
	var press := true
	var sag := 0.0
	var tint := Color.WHITE
	var after: Callable
	match move:
		"runs", "zigzag", "tug", "tug_current":
			# Peixe para um lado, dedo para o outro (e o peixe troca).
			var turns := 2.0 if move == "zigzag" else 1.0
			var away := fmod(t * turns, 1.0) < 0.5
			var run := _ease(fmod(t * turns * 2.0, 1.0))
			at = Vector2(100 + (run * 16 if away else -run * 16 + 14), 36 + (sin(t * TAU * 3.0) * 7 if move == "zigzag" else 0.0))
			left = not away
			if away:
				_arrow(Vector2(58, 13), Vector2(14, 13))
				hand = Vector2(42 - run * 16, 36)
			else:
				_arrow(Vector2(14, 13), Vector2(58, 13))
				hand = Vector2(24 + run * 16, 36)
			if move == "tug":
				if fmod(t, 0.5) > 0.36:
					_text("...", Vector2(64, 14), 16)
			if move == "tug_current":
				for i in 3:
					var x := fmod(t * 120.0 + i * 50.0, 150.0)
					draw_arc(Vector2(x, 12 + i * 3), 7, 0.2, PI - 0.2, 8, WHITE, 1.6, true)
		"wiggle":
			at = Vector2(104 + sin(t * TAU * 2.0) * 5, 36 + sin(t * TAU * 4.0) * 3)
			width = 40
			press = fmod(t * 2.0, 1.0) < 0.6
			_arrow(Vector2(46, 14), Vector2(18, 14), PULL, 2.8)
		"weeds":
			var side := sin(t * TAU * 1.5)
			at = Vector2(108 + side * 4, 36)
			hand = Vector2(34 + side * 16, 36)
			after = func() -> void:
				_piece(LakeArt.tex("plant_2"), Vector2(98, 46), 30)
				_piece(LakeArt.tex("plant_2"), Vector2(126, 50), 24, true)
			_arrow(Vector2(36, 13), Vector2(10, 13))
			_arrow(Vector2(36, 13), Vector2(62, 13))
		"stuck":
			_piece(LakeArt.tex("rocks"), Vector2(110, 56), 64)
			var side := sin(t * TAU * 2.0)
			at = Vector2(108 + side * 3, 34)
			rot = side * 0.12
			hand = Vector2(34 + side * 16, 36)
			_arrow(Vector2(36, 13), Vector2(10, 13))
			_arrow(Vector2(36, 13), Vector2(62, 13))
		"cries":
			at = Vector2(110 - _ease(t) * 14, 38)
			left = false
			hand = Vector2(30 - _ease(t) * 14, 40)
			after = func() -> void:
				for i in 3:
					var p := fmod(t * 2.0 + i * 0.33, 1.0)
					var drop := Vector2(at.x + 12 + i * 5, at.y - 6 + p * 26)
					draw_circle(drop, 2.4, Color(0.35, 0.72, 1.0, 1.0 - p * 0.6))
					draw_arc(drop, 2.4, 0, TAU, 10, INK, 0.8, true)
				_text("Puxe!", Vector2(14, 17), 15, PULL)
		"mud":
			at = Vector2(108 + sin(t * TAU) * 14, 42)
			left = cos(t * TAU) < 0.0
			_floor()
			tint = Color(1, 1, 1, 0.45 if t < 0.5 else 1.0)
			hand = Vector2(32 + sin(t * TAU) * 12, 34)
			after = func() -> void:
				if t < 0.6:
					_piece(LakeArt.tex("mud"), Vector2(at.x - 8, at.y + 4), 40 + t * 20, false, 0.0, Color(1, 1, 1, 0.9 - t))
					_piece(LakeArt.tex("mud"), Vector2(at.x + 16, at.y + 8), 26, true, 0.0, Color(1, 1, 1, 0.8 - t))
				_arrow(Vector2(16, 13), Vector2(56, 13))
		"jumps", "high_jumps", "three_jumps":
			var count := 3.0 if move == "three_jumps" else 1.0
			var p := fmod(t * count, 1.0)
			var air := sin(clampf((p - 0.12) / 0.76, 0.0, 1.0) * PI)
			var rise := 36.0 if move == "high_jumps" else 28.0
			_surface(46, t)
			at = Vector2(96 + p * 22, 58 - air * rise)
			rot = lerpf(-0.6, 0.6, p)
			width = 42 if move != "jumps" else 48
			press = air < 0.08
			sag = 6.0 if not press else 0.0
			if move == "high_jumps" and p > 0.42 and p < 0.62:
				press = true
				hand = Vector2(at.x + 4, at.y + 8)
			after = func() -> void:
				if p < 0.3:
					_piece(LakeArt.tex("splash"), Vector2(98, 44), 26 + p * 20)
				if count > 1.0:
					_text("%d" % (int(t * count) + 1), Vector2(132, 24), 18)
		"dive":
			var down := _ease(t * 1.3)
			at = Vector2(104 + down * 10, 22 + down * 30)
			rot = 0.5
			press = false
			sag = 8.0
			_floor()
			after = func() -> void: _arrow(Vector2(136, 12), Vector2(136, 48), WHITE, 3.0)
		"jump_runs", "runs_jumps":
			if t < 0.5:
				var run := _ease(t * 2.0)
				_surface(14, t)
				at = Vector2(90 + run * 26, 42)
				_arrow(Vector2(58, 27), Vector2(14, 27))
				hand = Vector2(42 - run * 16, 42)
				after = func() -> void: _speed(Vector2(at.x - 22, at.y))
			else:
				var p := (t - 0.5) * 2.0
				var air := sin(clampf(p, 0.0, 1.0) * PI)
				_surface(44, t)
				at = Vector2(96 + p * 22, 56 - air * 30)
				rot = lerpf(-0.6, 0.6, p)
				press = false
				sag = 6.0
				after = func() -> void:
					if p < 0.3:
						_piece(LakeArt.tex("splash"), Vector2(98, 42), 24)
		"nibbles":
			var jerk := fmod(t * 3.0, 1.0)
			at = Vector2(100 + (8.0 if jerk < 0.35 else 0.0), 36 + (3.0 if jerk < 0.35 else 0.0))
			press = jerk >= 0.35
			sag = 0.0 if press else 6.0
			after = func() -> void:
				if jerk < 0.35:
					for i in 3:
						draw_line(Vector2(70 + i * 6, 20 - i % 2 * 3), Vector2(66 + i * 6, 10 - i % 2 * 3), PULL, 2.2, true)
		"feint_gnaw", "double_feint":
			var flips := 2.0 if move == "double_feint" else 1.0
			var p := fmod(t * flips, 1.0)
			var real := p > 0.45
			left = not real
			at = Vector2(100 + (_ease((p - 0.45) * 3.0) * 18 if real else -_ease(p * 3.0) * 16), 36)
			if real:
				_arrow(Vector2(58, 13), Vector2(14, 13))
				hand = Vector2(28, 36)
				after = func() -> void: _text("!", Vector2(at.x - 3, 16), 22, PULL)
			else:
				press = false
				after = func() -> void:
					_text("?", Vector2(at.x - 4, 16), 20)
					draw_line(Vector2(16, 13), Vector2(54, 13), Color(INK, 0.35), 3.0)
		"wrap":
			var a := t * TAU
			at = Vector2(104 + cos(a) * 26, 36 + sin(a) * 14)
			left = sin(a) > 0.0
			width = 42
			hand = Vector2(30 - _ease(absf(sin(a))) * 12, 40)
			if sin(a) < 0.0:
				after = func() -> void:
					_piece(LakeArt.tex("log_small"), Vector2(104, 38), 48)
					_arrow(Vector2(56, 13), Vector2(14, 13))
			else:
				_piece(LakeArt.tex("log_small"), Vector2(104, 38), 48)
				_arrow(Vector2(56, 13), Vector2(14, 13))
		"sleepy_burst":
			if t < 0.55:
				at = Vector2(96, 40 + sin(t * TAU) * 2)
				press = true
				after = func() -> void:
					_text("z", Vector2(112, 26 - fmod(t, 0.25) * 16), 13)
					_text("Z", Vector2(122, 18 - fmod(t, 0.25) * 16), 17)
				_arrow(Vector2(16, 13), Vector2(58, 13))
			else:
				at = Vector2(96 + _ease((t - 0.55) * 2.4) * 28, 36)
				press = false
				sag = 7.0
				after = func() -> void: _speed(Vector2(at.x - 24, at.y))
		"shock":
			var zap := t > 0.45
			at = Vector2(106, 36 + (randf_range(-1.5, 1.5) if zap and not still else 0.0))
			press = not zap
			sag = 7.0 if zap else 0.0
			tint = Color(1.5, 1.4, 0.7) if zap else Color.WHITE
			after = func() -> void:
				if zap:
					_piece(LakeArt.tex("spark"), Vector2(92, 22), 24, false, t * 2.0)
					_piece(LakeArt.tex("spark"), Vector2(126, 48), 18, true)
					_text("Solte!", Vector2(14, 17), 15, PULL)
		"golden":
			var p := t * 2.0
			var away := fmod(p, 1.0) < 0.5
			at = Vector2(104 + (12.0 if away else -8.0), 34 + sin(t * TAU) * 8)
			left = not away
			hand = Vector2(24 if away else 40, 36)
			_arrow(Vector2(56, 13) if away else Vector2(18, 13), Vector2(18, 13) if away else Vector2(56, 13))
			after = func() -> void:
				_piece(LakeArt.tex("knots"), Vector2(128, 58), 34)
		"dark":
			draw_rect(Rect2(Vector2.ZERO, BASE), Color(0.02, 0.05, 0.14, 0.72))
			at = Vector2(104 + sin(t * TAU) * 18, 38)
			left = cos(t * TAU) < 0.0
			tint = Color(0.12, 0.2, 0.38, 0.95)
			hand = Vector2(30 - sin(t * TAU) * 14, 40)
			after = func() -> void:
				draw_circle(at + Vector2(-13 if left else 13, -3), 2.4, Color(1.0, 0.9, 0.4))
	at = Vector2(minf(at.x - 4.0, BASE.x - width * BIG * 0.5 - 1.0), at.y)
	var mouth := at + Vector2(-width * BIG * 0.44 if left else width * BIG * 0.44, 2)
	_line(Vector2(hand.x + 6, hand.y - 4), mouth, Color(1.0, 0.86, 0.5) if press else WHITE, sag)
	_swim(at, left, width, rot, tint)
	if after.is_valid():
		after.call()
	_hand(hand, press)
