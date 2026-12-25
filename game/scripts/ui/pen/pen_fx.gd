class_name PenFx
extends FarmFx
## O que voa no galinheiro: os ovos até o cesto (o mesmo cesto da horta), milho, penas, palha, corações, moedas e as falinhas
## "Có có!". O motor é o `FarmFx`; aqui entram só os desenhos do galinheiro.

const PEN := "res://assets/sprites/ui/pen/"
const EXTRA := {
	"feather": PEN + "feather.png", "grain": PEN + "grain.png",
	"heart": "res://assets/sprites/ui/missions/heart.png", "coin": "res://assets/sprites/ui/missions/coin.png",
}

var _quiet_until := 0


func _init() -> void:
	super()
	for id: String in EXTRA:
		if not FarmFx._cache.has(id):
			FarmFx._cache[id] = load(str(EXTRA[id]))


## `n` ovos saltam do ninho e caem no cesto.
func eggs(texture: Texture2D, n: int, at: Vector2) -> void:
	if n <= 0:
		return
	if Motion.reduced or not _room_visible():
		basket_done.emit()
		return
	burst({"egg": n}, at)
	for v: Dictionary in _veg:
		if str(v.id) == "egg" and float(v.t) < 0.0 and not v.has("own"):
			v.own = true
			v.tex = texture
			v.size = 31.0
			v.up = randf_range(58, 74)


func feathers(at: Vector2, n: int) -> void:
	for i in n:
		_add({"tex": "feather", "p": at + Vector2(randf_range(-16, 16), randf_range(-14, 10)), "v": Vector2(randf_range(-90, 90), randf_range(-170, -70)),
			"g": 190.0, "r": randf() * 6.0, "vr": randf_range(-5, 5), "s": randf_range(13, 20), "t": 0.0, "T": randf_range(0.8, 1.25)})


func hearts(at: Vector2, n: int) -> void:
	for i in n:
		_add({"tex": "heart", "p": at + Vector2(randf_range(-14, 14), 0), "v": Vector2(randf_range(-26, 26), randf_range(-88, -58)),
			"g": -6.0, "r": randf_range(-0.2, 0.2), "vr": randf_range(-0.6, 0.6), "s": randf_range(15, 21), "t": -i * 0.09, "T": randf_range(0.8, 1.05)})


func crumbs(at: Vector2, n: int) -> void:
	clods(at, n, 0.5)


## Falinha que sobe da cabeça dela. Uma de cada vez: duas juntas viram borrão.
func say(text: String, at: Vector2) -> void:
	if Motion.reduced or Time.get_ticks_msec() < _quiet_until:
		return
	_quiet_until = Time.get_ticks_msec() + 420
	at.x = clampf(at.x, 40.0, maxf(41.0, get_viewport_rect().size.x - 40.0))
	_flies.append({"p": at, "text": text, "t": 0.0})
	set_process(true)


## Moedas que saem do contador e caem na plaquinha.
func pay(from: Vector2, to: Vector2, n: int) -> void:
	for i in n:
		_add({"tex": "coin", "p": from + Vector2(randf_range(-8, 8), randf_range(-5, 5)), "to": to + Vector2(randf_range(-9, 9), randf_range(-6, 6)),
			"s": 19.0, "t": -i * 0.055, "T": 0.42, "r": 0.0, "v": Vector2.ZERO, "g": 0.0, "vr": 0.0})
