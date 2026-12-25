class_name KitchenFx
extends Control
## Tudo o que voa na cozinha, numa camada só: respingos do caldo, brilhos, fumacinha, anéis na água, chuva de corações e a
## comida jogada em arco. Um único desenho; parado quando não há nada no ar. "Menos animação": só a comida anda (reta e curta).

const DROP := preload("res://assets/sprites/ui/horta/spark.webp")

static var _art: Dictionary = {}

var _bits: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _flights: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)


## Desenho usado dentro de um `_draw`: fica guardado, senão a textura é solta antes de aparecer na tela.
static func art(path: String) -> Texture2D:
	if not _art.has(path):
		_art[path] = load(path) as Texture2D
	return _art[path]


static func release() -> void:
	_art.clear()


func clear() -> void:
	_bits.clear()
	_rings.clear()
	_flights.clear()
	queue_redraw()


func busy() -> bool:
	return not _flights.is_empty()


static func _soft() -> Texture2D:
	return CookArt.radial(Color(1.0, 0.985, 0.94, 0.62), Color(1.0, 0.98, 0.93, 0.24), Color(1.0, 0.98, 0.93, 0.0))


func splash(at: Vector2, color: Color, amount: int = 9) -> void:
	if Motion.reduced: return
	for i in amount:
		_bits.append({"color": color, "at": at + Vector2(randf_range(-14, 14), 0), "speed": Vector2(randf_range(-95, 95), randf_range(-210, -110)),
			"pull": 620.0, "px": randf_range(2.6, 5.0), "life": randf_range(0.38, 0.6), "t": 0.0})
	set_process(true)


func sparks(at: Vector2, amount: int = 8, radius: float = 46.0) -> void:
	if Motion.reduced: return
	for i in amount:
		var angle := i / float(amount) * TAU + randf_range(-0.2, 0.2)
		_bits.append({"image": DROP, "at": at, "speed": Vector2(cos(angle) * 2.4, sin(angle) * 2.1) * radius, "pull": 60.0, "px": randf_range(11, 20),
			"life": randf_range(0.45, 0.75), "t": -i * 0.012, "turn": randf_range(0, 3), "fade": true})
	set_process(true)


func puff(at: Vector2, px: float = 26.0, rise: float = -26.0) -> void:
	if Motion.reduced: return
	_bits.append({"image": _soft(), "at": at, "speed": Vector2(randf_range(-8, 8), rise), "pull": 0.0, "px": px * 1.25, "life": randf_range(1.0, 1.6), "t": 0.0,
		"grow": true, "fade": true})
	set_process(true)


func ring(at: Vector2, wide: float = 26.0) -> void:
	if Motion.reduced: return
	_rings.append({"at": at, "wide": wide, "t": 0.0})
	set_process(true)


## Vários desenhos iguais indo de um ponto a outro (corações do Tiro).
func shower(image: Texture2D, amount: int, from: Vector2, to: Vector2, px: float) -> void:
	if Motion.reduced: return
	for i in amount:
		_bits.append({"image": image, "at": from + Vector2(randf_range(-16, 16), randf_range(-12, 12)), "to": to + Vector2(randf_range(-5, 5), randf_range(-5, 5)),
			"px": px, "life": randf_range(0.5, 0.66), "t": -i * 0.055, "turn": randf_range(-0.5, 0.5)})
	set_process(true)


## Joga um desenho num arco: `opts` = {px, end (escala final), up (altura do arco), turn (graus), ms, delay (s)}. `done` ao chegar.
func toss(image: Texture2D, from: Vector2, to: Vector2, opts: Dictionary = {}, done: Callable = Callable()) -> void:
	var up := float(opts.get("up", clampf(70.0 + (from.y - to.y) * 0.12, 60.0, 120.0)))
	var turn := float(opts.get("turn", randf_range(200.0, 380.0)))
	var seconds := float(opts.get("ms", 380.0)) / 1000.0
	if Motion.reduced:
		up = 0.0
		turn = 0.0
		seconds = 0.12
	_flights.append({"image": image, "from": from, "to": to, "px": float(opts.get("px", 46.0)), "start": float(opts.get("start", 1.0)), "end": float(opts.get("end", 0.82)),
		"up": up, "turn": deg_to_rad(turn) * (-1.0 if to.x < from.x else 1.0), "life": seconds, "t": -float(opts.get("delay", 0.0)), "done": done})
	set_process(true)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var landed: Array[Callable] = []
	for list: Array[Dictionary] in [_bits, _flights]:
		for i in range(list.size() - 1, -1, -1):
			list[i].t += dt
			if list[i].t >= float(list[i].life):
				var done: Callable = list[i].get("done", Callable())
				if done.is_valid(): landed.push_front(done)
				list.remove_at(i)
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].t += dt
		if _rings[i].t >= 0.55:
			_rings.remove_at(i)
	queue_redraw()
	if _bits.is_empty() and _rings.is_empty() and _flights.is_empty():
		set_process(false)
	for done: Callable in landed:  # por último: quem chega pode jogar outra coisa
		done.call()


func _draw() -> void:
	for circle: Dictionary in _rings:
		var u: float = circle.t / 0.55
		var wide: float = 10.0 + u * float(circle.wide)
		draw_set_transform(circle.at, 0.0, Vector2(1.0, 0.66))
		draw_arc(Vector2.ZERO, wide, 0.0, TAU, 28, Color(1.0, 0.98, 0.94, (1.0 - u) * 0.8), 2.6, true)
	for bit: Dictionary in _bits:
		if bit.t < 0.0: continue
		var u: float = bit.t / float(bit.life)
		var at: Vector2 = bit.at
		if bit.has("to"):
			at = at.lerp(bit.to, smoothstep(0.0, 1.0, u)) - Vector2(0, sin(u * PI) * 46.0)
		else:
			at += (bit.speed as Vector2) * float(bit.t) + Vector2(0, float(bit.pull) * bit.t * bit.t / 2.0)
		var px: float = float(bit.px) * (0.7 + u * 1.2 if bit.has("grow") else (1.0 - u * 0.5 if bit.has("fade") else 1.0))
		var alpha := 1.0 - u * u if bit.has("fade") else ((1.0 - u) * 5.0 if u > 0.8 else 1.0)
		if bit.has("image"):
			draw_set_transform(at, float(bit.get("turn", 0.0)) * (1.0 + u))
			_stamp(bit.image, px, alpha)
		else:
			draw_set_transform(at)
			draw_circle(Vector2.ZERO, px / 2.0, Color(bit.color as Color, alpha), true, -1.0, true)
	for flight: Dictionary in _flights:
		if flight.t < 0.0: continue
		var u := HomeAnim.bezier([0.35, 0.1, 0.6, 1.0], clampf(flight.t / float(flight.life), 0.0, 1.0))
		var at := (flight.from as Vector2).lerp(flight.to, u) - Vector2(0, sin(u * PI) * float(flight.up))
		draw_set_transform(at, float(flight.turn) * u, Vector2.ONE * lerpf(flight.start, flight.end, u))
		_stamp(flight.image, float(flight.px), 1.0)
	draw_set_transform(Vector2.ZERO)


func _stamp(image: Texture2D, px: float, alpha: float) -> void:
	if image == null: return
	var full := image.get_size()
	var box := full * (px / maxf(full.x, full.y))
	draw_texture_rect(image, Rect2(-box / 2.0, box), false, Color(1, 1, 1, alpha))
