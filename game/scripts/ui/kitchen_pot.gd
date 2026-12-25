class_name KitchenPot
extends Control
## A panela grande da cozinha: o caldo muda de cor com o que está dentro e os ingredientes boiam. O que falta aparece como
## sombra com "?"; no Inventar os lugares vazios são contornos tracejados. Um único desenho por quadro, sem nós por ingrediente.
## O tamanho do nó é o da panela; os pontos (`spot_point`, `bite_at`, `soup_point`) são no espaço dele.

const POT := "res://assets/sprites/ui/cook_together/v3/pot.png"
const SOUP := "res://assets/sprites/ui/kitchen/soup.png"
const LID := "res://assets/sprites/ui/kitchen/lid_r.png"
const RATIO := 637.0 / 760.0
const MID := Vector2(0.504, 0.44)  # meio do caldo, em partes da panela
const SPOTS := [[], [Vector2(0, 0)], [Vector2(-0.155, -0.03), Vector2(0.155, 0.04)], [Vector2(-0.17, -0.06), Vector2(0.17, -0.03), Vector2(0, 0.115)]]
const CALM := Color8(255, 224, 150)
const PLOP := 0.32
const LEAVE := 0.13


class Bite:
	var id := ""          # ingrediente ("cenoura") ou item da receita
	var image: Texture2D
	var missing := false
	var hidden := false   # ainda voando
	var index := 0
	var total := 1
	var age := 9.0
	var leaving := -1.0
	var phase := randf() * TAU


var bites: Array[Bite] = []
var holes := 0
var lid_drop := -1.0  # 0..1 caindo; 1 = tampada; -1 = sem tampa
var glow := false     # um ingrediente está sendo puxado para cá

var _gone: Array[Bite] = []
var _soup := CALM
var _goal := CALM
var _t := 0.0
var _squash_t := 1.0
var _squash := 0.0
var _shake_t := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


# --- Conteúdo ----------------------------------------------------------------------------

func total() -> int:
	return maxi(holes, bites.size())


func add(id: String, image: Texture2D, missing: bool = false, hidden: bool = false) -> Bite:
	var bite := Bite.new()
	bite.id = id
	bite.image = image
	bite.missing = missing
	bite.hidden = hidden
	bite.age = 0.0 if missing else 9.0
	bites.append(bite)
	_seat()
	return bite


func take(bite: Bite) -> void:
	bites.erase(bite)
	_seat()
	_tint()


## Tudo afunda e some.
func empty() -> void:
	for bite: Bite in bites:
		if not bite.hidden:
			bite.leaving = 0.0
			_gone.append(bite)
	bites.clear()
	_tint()


## O ingrediente chegou: "plop".
func land(bite: Bite) -> void:
	bite.hidden = false
	bite.age = 0.0
	squash(0.8)
	_tint()


func set_holes(count: int) -> void:
	holes = count
	_seat()


func _seat() -> void:
	for i in bites.size():
		bites[i].index = i
		bites[i].total = clampi(total(), 1, 3)


func _tint() -> void:
	var inside: Array = []
	for bite: Bite in bites:
		if not bite.missing and not bite.hidden:
			inside.append(bite.id)
	_goal = broth(inside)


## Caldo com cara de gostoso: a mesma cor do prato, mais viva e mais clara.
static func broth(ingredients: Array) -> Color:
	var known := ingredients.filter(func(id: String) -> bool: return Database.dish_art.get("ingredients", {}).has(id))
	if known.is_empty():
		return CALM
	var color := DishArt.mix_color("sopinha", known)
	var high := maxf(color.r, maxf(color.g, color.b))
	var low := minf(color.r, minf(color.g, color.b))
	var lift := func(value: float) -> float:
		return clampf(lerpf((value - low) / maxf(0.004, high - low) * (1.0 - low * 0.62) + low * 0.62, 1.0, 0.1), 0.0, 1.0)
	return Color(lift.call(color.r), lift.call(color.g), lift.call(color.b))


func color() -> Color:
	return _goal


# --- Pontos ------------------------------------------------------------------------------

func soup_point() -> Vector2:
	return size * MID


func _spot(index: int, count: int) -> Vector2:
	var list: Array = SPOTS[clampi(count, 1, 3)]
	var at: Vector2 = list[mini(index, list.size() - 1)]
	return Vector2(size.x * (MID.x + at.x), size.y * (MID.y + at.y * 1.2))


func bite_point(bite: Bite) -> Vector2:
	return _spot(bite.index, bite.total) - Vector2(0, 6)


func bite_px(count: int) -> float:
	return size.x * (0.27 if count > 2 else (0.31 if count > 1 else 0.35))


func bite_at(point: Vector2) -> Bite:
	var found: Bite = null
	var best := 46.0
	for bite: Bite in bites:
		var far := bite_point(bite).distance_to(point)
		if not bite.hidden and far < best:
			best = far
			found = bite
	return found


# --- Movimento ---------------------------------------------------------------------------

func squash(strength: float = 1.0) -> void:
	_squash = strength
	_squash_t = 0.0


func shake() -> void:
	_shake_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	_squash_t = minf(1.0, _squash_t + delta / 0.26)
	_shake_t = minf(1.0, _shake_t + delta / 0.62)
	_soup = _soup.lerp(_goal, 1.0 - exp(-delta * 10.0))
	for bite: Bite in bites:
		bite.age += delta
	for i in range(_gone.size() - 1, -1, -1):
		_gone[i].leaving += delta / LEAVE
		if _gone[i].leaving >= 1.0:
			_gone.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var stretch := Vector2.ONE
	var turn := 0.0
	var side := 0.0
	if not Motion.reduced:
		if _squash_t < 1.0:
			var wave := sin(_squash_t * PI * 1.6) * (1.0 - _squash_t * 0.6) * _squash
			stretch = Vector2(1.0 + 0.055 * wave, 1.0 - 0.065 * wave)
		if _shake_t < 1.0:
			var wave := sin(_shake_t * PI * 9.0) * (0.4 + _shake_t)
			side = wave * 5.0
			turn = deg_to_rad(wave * 1.7)
			stretch *= 1.0 + 0.05 * _shake_t
	# A sombra fica na mesa; o resto estica a partir da base.
	draw_texture_rect(CookArt.radial(Color(0.24, 0.09, 0.01, 0.55), Color(0.24, 0.09, 0.01, 0.3), Color(0.24, 0.09, 0.01, 0.0)),
		Rect2(size.x * 0.04, size.y * 0.84, size.x * 0.92, size.y * 0.24), false)
	var foot := Vector2(size.x / 2.0, size.y * 0.97)
	var base := Transform2D(turn, stretch, 0.0, foot + Vector2(side, 0)) * Transform2D(0.0, -foot)
	draw_set_transform_matrix(base)
	var whole := Rect2(Vector2.ZERO, size)
	if glow:
		draw_texture_rect(CookArt.radial(Color(1.0, 0.89, 0.48, 0.8), Color(1.0, 0.85, 0.35, 0.45), Color(1.0, 0.85, 0.35, 0.0)), whole.grow(size.x * 0.12), false)
	draw_texture_rect(KitchenFx.art(POT), whole, false)
	draw_texture_rect(KitchenFx.art(SOUP), whole, false, _soup)
	for i in range(bites.size(), holes):
		_hole(_spot(i, clampi(total(), 1, 3)), clampi(total(), 1, 3), i)
	for bite: Bite in _gone:
		_bite(base, bite)
	for bite: Bite in bites:
		if not bite.hidden:
			_bite(base, bite)
	draw_set_transform_matrix(base)
	if lid_drop >= 0.0:
		var lid: Texture2D = KitchenFx.art(LID)
		var wide := size.x * 0.86
		var tall := wide * lid.get_height() / lid.get_width()
		var up := (1.0 - lid_drop) * 78.0
		draw_texture_rect(lid, Rect2((size.x - wide) / 2.0, -size.x * 0.13 - up, wide, tall), false, Color(1, 1, 1, clampf(lid_drop * 4.0, 0.0, 1.0)))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _hole(at: Vector2, count: int, index: int) -> void:
	var wide := size.x * (0.25 if count > 2 else 0.29) / 2.0
	var breath := 1.0 if Motion.reduced else 0.995 + 0.055 * sin(_t * 3.5 - index)
	var radius := Vector2(wide, wide * 0.72) * breath
	var points := PackedVector2Array()
	for i in 32:
		points.append(at + Vector2(cos(i * TAU / 32.0), sin(i * TAU / 32.0)) * radius)
	draw_colored_polygon(points, Color(1.0, 0.98, 0.94, 0.28))
	for i in range(0, 32, 2):
		draw_line(points[i], points[(i + 1) % 32], Color(0.48, 0.25, 0.11, 0.62), 2.2, true)


func _bite(base: Transform2D, bite: Bite) -> void:
	var count := bite.total
	var px := bite_px(count)
	var at := _spot(bite.index, count)
	var zoom := Vector2.ONE
	var alpha := 1.0
	if bite.leaving >= 0.0:
		alpha = 1.0 - bite.leaving
		at.y += 9.0 * bite.leaving
		zoom *= 1.0 - 0.4 * bite.leaving
	elif bite.age < PLOP and not Motion.reduced:
		var p := bite.age / PLOP
		if bite.missing:
			alpha = p
			zoom *= 0.6 + 0.4 * p
		else:
			at.y += float(HomeAnim.keys([0.0, 0.45, 1.0], [8.0, -9.0, 0.0], p, HomeAnim.EASE_OUT))
			zoom = Vector2(HomeAnim.keys([0.0, 0.45, 1.0], [0.5, 1.1, 1.0], p, HomeAnim.EASE_OUT), HomeAnim.keys([0.0, 0.45, 1.0], [0.3, 1.16, 1.0], p, HomeAnim.EASE_OUT))
	var bob := 0.0 if Motion.reduced else sin(_t * 2.86 + bite.phase)
	var center := Vector2(0, px * 0.19)
	var ring := Vector2(px * 0.51, px * 0.25)
	draw_set_transform_matrix(base * Transform2D(0.0, zoom, 0.0, at))
	_oval(center, ring, 0.0, TAU, Color(0.47, 0.24, 0.04, 0.14 * alpha), true)
	_oval(center, ring, PI, TAU, Color(1, 1, 1, 0.55 * alpha))
	draw_set_transform_matrix(base * Transform2D(deg_to_rad(bob * 3.5), zoom, 0.0, at + Vector2(0, bob * 2.0 - 1.0)))
	if bite.image != null:
		# A parte de baixo está dentro do caldo: a figura termina na linha da água.
		var full := bite.image.get_size()
		var box := full * (px / maxf(full.x, full.y))
		var top := Vector2(-box.x / 2.0, -px * 0.62 + (px - box.y) / 2.0)
		var shown := clampf((px * 0.17 - top.y) / box.y, 0.5, 1.0)
		draw_texture_rect_region(bite.image, Rect2(top, Vector2(box.x, box.y * shown)), Rect2(0, 0, full.x, full.y * shown),
			Color(0, 0, 0, 0.36 * alpha) if bite.missing else Color(1, 1, 1, alpha))
	draw_set_transform_matrix(base * Transform2D(0.0, zoom, 0.0, at))
	_oval(center, ring, 0.0, PI, Color(0.35, 0.17, 0.07, 0.7 * alpha) if bite.missing else Color(1, 1, 1, 0.72 * alpha))
	if bite.missing:
		var badge := Vector2(px * 0.36, -px * 0.52)
		draw_circle(badge, 13.0, Color(1, 1, 1, alpha), true, -1.0, true)
		draw_circle(badge, 11.0, Color(0.9, 0.28, 0.18, alpha), true, -1.0, true)
		draw_string(HomeText.font(), badge + Vector2(-13, 6), "?", HORIZONTAL_ALIGNMENT_CENTER, 26, 17, Color(1, 1, 1, alpha))


func _oval(center: Vector2, radius: Vector2, from: float, to: float, tint: Color, filled: bool = false) -> void:
	var points := PackedVector2Array()
	for i in 21:
		var angle := lerpf(from, to, i / 20.0)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	if filled:
		points.resize(20)
		draw_colored_polygon(points, tint)
	else:
		draw_polyline(points, tint, 2.0, true)
