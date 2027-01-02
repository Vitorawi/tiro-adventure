class_name CookChef
extends Node2D
## O Tiro chef atrás da bancada: os 16 desenhos da cena `chef` (data/dog_scenes.json), trocados a seco.
## O `foot` de cada pose é o ponto dela que fica no eixo, em cima da linha da bancada.
## A base NUNCA sai da mesa: pulinho, respiração e inclinação esticam o corpo a partir das patas (malha em `_draw`), em vez
## de levantar o desenho; na entrada ele sobe por trás da beirada, cortado na linha dela.
## Respira com as patas presas na bancada, pisca, inclina a cabeça, acompanha o dedo e reage aos acertos.
## Posição do nó = eixo do desenho em cima da linha da bancada. A tela chama `advance(dt)`.

const FRAME := 460.0  ## a cena mede em partes de 460: `size` na tela = 460 na cena
## Do alto do chapéu até a linha da mesa, em partes do tamanho.
const TALL := 0.935
const ROWS := 20
## reação: [duração, altura do pulinho]
const REACTIONS := {"happy": [0.6, 6.0], "laugh": [0.75, 12.0], "party": [0.9, 9.0], "oops": [0.5, 0.0], "shy": [0.8, 0.0],
	"point": [1.2, 0.0], "wave": [1.2, 0.0], "lick": [0.9, 0.0], "cheer": [1.6, 12.0]}

static var _dog := DogPoses.new("chef")

var size := 200.0
var pose := "idle"
var reaction := ""
var sniffing := false
## Para onde o dedo está (coordenadas do mundo); `INF` = ninguém tocando.
var watch := Vector2.INF
var rng := RandomNumberGenerator.new()

var _t := 0.0
var _reaction_t := 0.0
var _blink_t := -1.0
var _blink_in := 2.6
var _blink_twice := false
var _tilt_in := 7.0
var _tilt_t := 0.0
var _squash := 0.0
var _hop_t := 0.0
var _hop := 0.0
var _lean := 0.0
var _lean_v := 0.0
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
	_squash = 1.0
	var hop: float = REACTIONS[kind][1]
	if hop > 0.0 and not Motion.reduced:
		_hop = hop
		_hop_t = 0.0001


func advance(dt: float) -> void:
	_t += dt
	_squash = maxf(0.0, _squash - dt / 0.22)
	if _hop_t > 0.0:
		_hop_t += dt / 0.34
		if _hop_t >= 1.0:
			_hop_t = 0.0
			_squash = maxf(_squash, 0.7)
	if reaction != "":
		_reaction_t += dt
		if _reaction_t >= float(REACTIONS[reaction][0]):
			reaction = ""
			_squash = maxf(_squash, 0.6)
	elif not sniffing:
		_idle_step(dt)
	_lick_in -= dt
	# Molas: o corpo acompanha o dedo (até 5 u) e sobe na entrada.
	var want := 0.0
	if watch != Vector2.INF and not Motion.reduced:
		want = clampf((watch.x - position.x) / 160.0, -1.0, 1.0) * 5.0
	_lean_v += ((want - _lean) * 90.0 - _lean_v * 14.0) * dt
	_lean += _lean_v * dt
	if absf(_rise) > 0.01 or absf(_rise_v) > 0.01:
		_rise_v += (-_rise * 120.0 - _rise_v * 13.0) * dt
		_rise += _rise_v * dt
		if not _planted and _rise <= 0.5:
			_planted = true  # as patas batem na mesa
			_squash = 1.0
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
		if _tilt_t <= 0.0:
			_squash = maxf(_squash, 0.5)
	else:
		_tilt_in -= dt
		if _tilt_in <= 0.0:
			_tilt_in = rng.randf_range(6.0, 10.0)
			_tilt_t = 1.0
			_squash = maxf(_squash, 0.6)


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
	var k := size / FRAME
	var widen := 0.0
	var lift := maxf(0.0, -_rise) * 0.5  # a mola que passa do ponto estica o corpo, não o tira da mesa
	if not Motion.reduced:
		lift += (0.5 - 0.5 * cos(_t * TAU / 2.6)) * size * 0.014
		if _squash > 0.0:
			widen = sin(_squash * PI) * 0.05
			lift -= sin(_squash * PI) * size * 0.05
		if _hop_t > 0.0:
			lift += sin(_hop_t * PI) * _hop
			widen -= sin(_hop_t * PI) * 0.03
	var sunk := maxf(0.0, _rise)
	# Sombra de contato na madeira, embaixo das patas.
	var shade := clampf(1.0 - sunk / (size * 0.5), 0.0, 1.0)
	draw_texture_rect(_contact(), Rect2(-size * 0.31, -size * 0.022, size * 0.62, size * 0.085), false, Color(1, 1, 1, shade))
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var last_y := -INF
	var last_v := 0.0
	for i in ROWS + 1:
		var v := i / float(ROWS)
		var row := box.position.y + v * box.size.y  # 0 = linha da bancada
		var free := smoothstep(0.0, 1.0, clampf((-15.0 * k - row) / (190.0 * k), 0.0, 1.0))  # 0 nas patas, 1 na cabeça
		var y := row - lift * free + sunk
		var done := false
		if not _planted and y > 0.0:  # ainda atrás da beirada: corta na linha da mesa
			if last_y >= 0.0 or i == 0:
				break
			v = lerpf(last_v, v, -last_y / (y - last_y))
			y = 0.0
			done = true
		var wide := 1.0 + widen * free
		var shift := _lean * free
		points.append(Vector2(shift + box.position.x * wide, y))
		points.append(Vector2(shift + box.end.x * wide, y))
		uvs.append(Vector2(0, v))
		uvs.append(Vector2(1, v))
		var n := points.size()
		if n >= 4:
			indices.append_array([n - 4, n - 3, n - 1, n - 4, n - 1, n - 2])
		last_y = y
		last_v = v
		if done:
			break
	if indices.is_empty():
		return
	var colors := PackedColorArray([Color.WHITE])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), _dog.texture(pose).get_rid())


static func _contact() -> Texture2D:
	return CookArt.radial(Color(0.24, 0.09, 0.01, 0.62), Color(0.24, 0.09, 0.01, 0.34), Color(0.24, 0.09, 0.01, 0.0))
