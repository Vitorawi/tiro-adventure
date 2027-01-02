class_name CookChef
extends Node2D
## O Tiro chef atrás da bancada: os 16 desenhos da cena `chef` (data/dog_scenes.json), trocados a seco.
## O `foot` de cada pose é o ponto dela que fica no eixo, em cima da linha da bancada.
## A base NUNCA sai da mesa e o desenho nunca é esticado nem torcido: ele pisca, inclina a cabeça e reage trocando de
## desenho; na entrada sobe inteiro por trás da beirada, cortado na linha dela.
## Posição do nó = eixo do desenho em cima da linha da bancada. A tela chama `advance(dt)`.

const FRAME := 460.0  ## a cena mede em partes de 460: `size` na tela = 460 na cena
## Do alto do chapéu até a linha da mesa, em partes do tamanho.
const TALL := 0.935
## reação: duração em segundos
const REACTIONS := {"happy": 0.6, "laugh": 0.75, "party": 0.9, "oops": 0.5, "shy": 0.8,
	"point": 1.2, "wave": 1.2, "lick": 0.9, "cheer": 1.6}

static var _dog := DogPoses.new("chef")

var size := 200.0
var pose := "idle"
var reaction := ""
var sniffing := false
var rng := RandomNumberGenerator.new()

var _t := 0.0
var _reaction_t := 0.0
var _blink_t := -1.0
var _blink_in := 2.6
var _blink_twice := false
var _tilt_in := 7.0
var _tilt_t := 0.0
var _rise := 0.0
var _rise_v := 0.0
var _planted := true
var _weak_row := 0
var _lick_in := 6.0


## Solta os quadros do Tiro cozinheiro ao fechar o minigame.
static func release() -> void:
	_dog.release()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rng.randomize()
	while _dog.warm():
		pass


## Sobe de trás da bancada com um pulinho de mola e acena.
func enter() -> void:
	if Motion.reduced:
		react("wave")
		return
	_rise = size * 0.95
	_planted = false
	_rise_v = 0.0
	react("wave")


func react(kind: String) -> void:
	if not REACTIONS.has(kind):
		return
	if kind == "oops":
		_weak_row += 1
		if _weak_row >= 2:
			kind = "shy"
	elif kind in ["happy", "laugh", "party", "cheer"]:
		_weak_row = 0
	# A comemoração da estrela não é cortada por um acerto comum.
	if reaction == "party" and kind in ["happy", "laugh"]:
		return
	reaction = kind
	_reaction_t = 0.0
	_tilt_t = 0.0
	_blink_t = -1.0


func advance(dt: float) -> void:
	_t += dt
	if reaction != "":
		_reaction_t += dt
		if _reaction_t >= float(REACTIONS[reaction]):
			reaction = ""
	elif not sniffing:
		_idle_step(dt)
	_lick_in -= dt
	# Mola da entrada.
	if absf(_rise) > 0.01 or absf(_rise_v) > 0.01:
		_rise_v += (-_rise * 120.0 - _rise_v * 13.0) * dt
		_rise += _rise_v * dt
		if not _planted and _rise <= 0.5:
			_planted = true  # as patas batem na mesa
	var next := _pose_now()
	if next != pose:
		pose = next
	queue_redraw()


func _idle_step(dt: float) -> void:
	if _blink_t >= 0.0:
		_blink_t += dt
		if _blink_t >= 0.19:
			_blink_t = -1.0
			if _blink_twice:
				_blink_twice = false
				_blink_in = 0.16
			else:
				_blink_in = rng.randf_range(2.5, 5.0)
	else:
		_blink_in -= dt
		if _blink_in <= 0.0:
			_blink_t = 0.0
			_blink_twice = _blink_twice or rng.randf() < 0.22
	if _tilt_t > 0.0:
		_tilt_t -= dt
	else:
		_tilt_in -= dt
		if _tilt_in <= 0.0:
			_tilt_in = rng.randf_range(6.0, 10.0)
			_tilt_t = 1.0


func _pose_now() -> String:
	match reaction:
		"party", "cheer":
			return "party_1" if int(_reaction_t / 0.14) % 2 == 0 else "party_2"
		"lick":
			return "lick_1" if int(_reaction_t / 0.22) % 2 == 0 else "lick_2"
		"":
			pass
		_:
			return reaction
	if sniffing:
		return "sniff_1" if int(_t / 0.55) % 2 == 0 else "sniff_2"
	if _blink_t >= 0.0:
		return "blink_1" if _blink_t < 0.05 or _blink_t >= 0.14 else "blink_2"
	if _tilt_t > 0.0:
		return "tilt"
	return "idle"


## Lambidinha de vez em quando (etapa do prato).
func maybe_lick() -> void:
	if _lick_in <= 0.0 and reaction == "":
		_lick_in = rng.randf_range(5.0, 8.0)
		react("lick")


func _draw() -> void:
	var box := _dog.box(pose, size / FRAME)
	var sunk := maxf(0.0, _rise)
	# Sombra de contato na madeira, embaixo das patas.
	var shade := clampf(1.0 - sunk / (size * 0.5), 0.0, 1.0)
	draw_texture_rect(_contact(), Rect2(-size * 0.31, -size * 0.022, size * 0.62, size * 0.085), false, Color(1, 1, 1, shade))
	var seen := 1.0
	if not _planted:  # ainda atrás da beirada: corta na linha da mesa
		seen = clampf((-box.position.y - sunk) / box.size.y, 0.0, 1.0)
	if seen <= 0.0:
		return
	var texture := _dog.texture(pose)
	var area := texture.get_size()
	draw_texture_rect_region(texture, Rect2(box.position + Vector2(0, sunk), Vector2(box.size.x, box.size.y * seen)),
			Rect2(Vector2.ZERO, Vector2(area.x, area.y * seen)))


static func _contact() -> Texture2D:
	return CookArt.radial(Color(0.24, 0.09, 0.01, 0.62), Color(0.24, 0.09, 0.01, 0.34), Color(0.24, 0.09, 0.01, 0.0))
