class_name IsoPet
extends IsoFigure
## Tiro desenhado quadro a quadro (hoje só o bebê): andar em cinco vistas com espelho, giro no lugar, parado com vida
## (abana o rabo, pisca, late) e gestos com entrada e laço (sentar, deitar, dormir, farejar, cavar). O desenho nunca é
## torcido: só troca de quadro, com uma passagem curta entre vistas. Mesma API que o `DogWorld` usa na `IsoFigure`.
## Arte e dados gerados por tools/iso_pet_art.py; regras em docs/plans/isometrico/05_TIRO_BEBE.md.

const PET_PATH := "res://data/iso_pet.json"
const PET_VIEWS: Array[String] = ["s", "se", "e", "ne", "n"]
const PET_YAW: Array[float] = [0.0, 45.0, 90.0, 135.0, 180.0]
## Giro (graus) que separa uma vista da seguinte, folga para trocar e tempo mínimo em cada uma.
const PET_LIMITS: Array[float] = [26.0, 66.0, 112.0, 156.0]
const PET_SLACK := 5.0
const PET_VIEW_SECONDS := 0.10
## Passagem de um desenho para outro (vista nova, parar, entrar num gesto).
const PET_FADE := 0.10
const PET_POSE_FADE := 0.14
const PET_TURN_SPEED := 480.0
const PET_TURN_STEP := 15.0
## Parou de lado ou de frente: depois deste tempo vira para o lado pedido.
const PET_LOOK_SECONDS := 0.45
## Respiração (parte da altura) parado e dormindo.
const PET_BREATH := 0.010
const PET_BREATH_SECONDS := 2.4
const PET_SLEEP_BREATH := 0.022
const PET_SLEEP_SECONDS := 3.6
const PET_HOP_SECONDS := 0.45
const PET_HOP_HIGH := 0.16
const PET_SHADOW_WIDE := 0.62
## Sai de um gesto tocando a entrada de trás para a frente, mais depressa.
const PET_EXIT_SPEED := 1.7
## Vida parado: de quanto em quanto tempo abana o rabo e pisca, e por quanto tempo abana.
const PET_WAG_EVERY := Vector2(2.2, 6.0)
const PET_WAG_SECONDS := Vector2(1.1, 2.3)
const PET_BLINK_EVERY := Vector2(3.5, 8.0)
## Latido pedido sem estar de frente espera isto antes de desistir.
const PET_BARK_WAIT := 1.0
## Andando, o corpo gira até o rumo nesta velocidade (graus por segundo): numa quina do caminho ele passa pela vista
## do meio em vez de trocar de lado de uma vez.
const PET_WALK_TURN := 450.0
## Ciclos do andar por segundo, no máximo: correndo (ou pequeno, no Sítio) a passada estica em vez de o passo disparar.
const PET_CADENCE := 2.2
const PET_FALLBACKS := {"sit_back": "sit", "belly": "lie", "crouch": "sniff", "wave": "sit", "eat": "sniff"}

enum Act { STAND, WALK, POSE }
enum Part { NONE, ENTER, LOOP, EXIT }

static var _pets: Dictionary = {}

var _cels: Array[Array] = []  # por vista: quadros do andar
var _rests: Array[Cel] = []  # por vista: parado
var _offsets := PackedFloat32Array()  # por vista: fase do primeiro quadro do andar
var _turns: Array[Cel] = []  # a cada 15 graus, de frente (0) até de costas (180)
var _reels: Dictionary = {}  # nome -> Reel
var _tall := 168.0
var _pace := 0.5
var _rest_phase := 0.35

var _act := Act.STAND
var _turned := 45.0  # para onde está virado (graus): 0 de frente, 90 para a direita da tela, 180 de costas
var _goal := 45.0
var _aim := 45.0  # andando: o rumo do caminho (o corpo gira até ele)
var _look_left := 0.0
var _asked: StringName = &"se"  # último lado pedido parado
var _cycle := 0.0
var _next_cycle := 0.35
var _lane := 1
var _flip := false
var _lane_time := 0.0
var _stepped := 0.0  # chão andado desde o último `advance`
var _fresh := 0.0  # > 0: o próximo desenho entra com passagem deste tempo

var _reel: Reel
var _part := Part.NONE
var _reel_time := 0.0
var _enter_time := 0.0
var _side := 1.0
var _wag_left := 0.0
var _wag_in := 3.0
var _wink_in := 5.0
var _bark_left := 0.0

var _now := Shown.new()
var _before := Shown.new()
var _fade := -1.0
var _fade_seconds := PET_FADE
var _hop_time := -1.0
var _hop := 0.0
var _breath := 0.0


## Um recorte do atlas, contado a partir do chão embaixo do corpo.
class Cel:
	var rect := Rect2()
	var at := Vector2.ZERO
	var head := Vector2.ZERO


## Um gesto: entrada (tocada uma vez) e laço.
class Reel:
	var name := ""
	var frames: Array[Cel] = []
	var fps := 12.0
	var loop := "loop"
	var enter: Array[Cel] = []
	var enter_ends := PackedFloat32Array()  # instante em que cada quadro da entrada acaba
	var own := 0  # onde começa, em `enter`, a entrada só deste gesto (antes vem a do gesto de que ele continua)
	var after := ""


class Shown:
	var cel: Cel
	var mirror := false


static func pet_data() -> Dictionary:
	if _pets.is_empty():
		_pets = {"bodies": {}}
		if FileAccess.file_exists(PET_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PET_PATH))
			if parsed is Dictionary and parsed.has("bodies"):
				_pets = parsed
	return _pets


## Este corpo tem desenhos quadro a quadro?
static func has_pet(body: String) -> bool:
	return pet_data().get("bodies", {}).has(body)


## Giro (graus) de uma direção no chão.
static func yaw_of(way: Vector2) -> float:
	return rad_to_deg(atan2(way.x, way.y))


func setup(body: String, seed_value: int = 0) -> void:
	if not has_pet(body):
		push_error("IsoPet: corpo sem dados: " + body)
		return
	body_name = body
	_info = pet_data().bodies[body]
	_texture = load(_info.atlas)
	_read_pet()
	_rng.seed = seed_value if seed_value != 0 else hash(body) + get_instance_id()
	_wag_in = _rng.randf_range(1.0, PET_WAG_EVERY.y)
	_wink_in = _rng.randf_range(2.0, PET_BLINK_EVERY.y)
	_act = Act.STAND
	_turned = 45.0
	_goal = 45.0
	_want_pose = ""
	_reel = null
	_part = Part.NONE
	_fade = -1.0
	_next_cycle = _rest_phase
	_now.cel = _rests[1]
	_now.mirror = false
	set_height(float(_info.height))
	advance(0.0)


func _read_pet() -> void:
	_tall = float(_info.height_px)
	_pace = float(_info.stride)
	_rest_phase = float(_info.rest)
	_cels.clear()
	_rests.clear()
	_offsets.clear()
	for id: String in PET_VIEWS:
		var source: Dictionary = _info.views[id]
		var frames: Array[Cel] = []
		for item: Dictionary in source.walk:
			frames.append(_cel(item))
		_cels.append(frames)
		_rests.append(_cel(source.stand))
		_offsets.append(float(source.offset))
	_turns.clear()
	_turns.resize(13)
	for index in PET_YAW.size():
		_turns[roundi(PET_YAW[index] / PET_TURN_STEP)] = _rests[index]
	for item: Dictionary in _info.turn:
		_turns[roundi(float(item.yaw) / PET_TURN_STEP)] = _cel(item)
	for index in _turns.size():
		if _turns[index] == null:
			_turns[index] = _rests[clampi(roundi(index * PET_TURN_STEP / 45.0), 0, 4)]
	_reels.clear()
	for id: String in _info.clips:
		var source: Dictionary = _info.clips[id]
		var reel := Reel.new()
		reel.name = id
		reel.fps = float(source.fps)
		reel.loop = str(source.loop)
		reel.after = str(source.get("after", ""))
		for item: Dictionary in source.frames:
			reel.frames.append(_cel(item))
		_reels[id] = reel
	# Entradas: a do gesto de que ele continua (deitar antes de dormir) vem primeiro.
	for id: String in _info.clips:
		var reel: Reel = _reels[id]
		var at := 0.0
		for part: String in ([reel.after, id] if reel.after != "" else [id]):
			var source: Dictionary = _info.clips[part]
			if part == id:
				reel.own = reel.enter.size()
			var step := 1.0 / float(source.get("enter_fps", source.fps))
			for item: Dictionary in source.get("enter", []):
				at += step
				reel.enter.append(_cel(item))
				reel.enter_ends.append(at)


static func _cel(item: Dictionary) -> Cel:
	var cel := Cel.new()
	var r: Array = item.rect
	cel.rect = Rect2(r[0], r[1], r[2], r[3])
	cel.at = Vector2(item.at[0], item.at[1])
	cel.head = Vector2(item.head[0], item.head[1])
	return cel


## Altura em pé, em unidades de sala.
func set_height(units: float) -> void:
	_units = units
	_scale = units / _tall
	_shadow_size = Vector2(units * PET_SHADOW_WIDE, units * PET_SHADOW_WIDE * 0.30)


## Passada (um ciclo das quatro patas, no chão).
func stride() -> float:
	return _pace * _units


# --- Pedidos da sala -----------------------------------------------------------

## Andando. `heading` = direção no chão; `travelled` = distância no chão desde sempre.
func walk(_facing: StringName, heading: Vector2, travelled: float, ratio: float) -> void:
	if heading.length() > 0.001:
		_heading = heading.normalized()
	_ratio = ratio
	_aim = yaw_of(_heading)
	if _act != Act.WALK:
		_begin_walk()
		_travelled = travelled
	_stepped += clampf(travelled - _travelled, 0.0, stride() * 0.25)
	_travelled = travelled


func stand(facing: StringName) -> void:
	_ratio = 0.0
	var goal := _facing_yaw(facing)
	match _act:
		Act.WALK:
			_turned = PET_YAW[_lane] * (-1.0 if _flip else 1.0)
			if _lane == 0 or _lane == 4:
				_turned = absf(_turned)
			# De costas ou de lado com pedido de costas: fica como parou (a sala vira de frente depois).
			_goal = goal if absf(goal) < 90.0 else _turned
			_look_left = PET_LOOK_SECONDS
			_fresh = PET_FADE
		Act.POSE:
			_goal = goal
			_leave_pose()
		_:
			if facing != _asked:
				_goal = goal  # pedido novo com ele já parado: vira para lá
	_asked = facing
	_act = Act.STAND
	_want_pose = ""


func pose(pose_name: String, facing: StringName) -> void:
	_ratio = 0.0
	var wanted := resolve_pose(pose_name)
	var side := -1.0 if String(facing).ends_with("w") else 1.0
	if _act == Act.POSE and side == _side and (wanted == _want_pose or (wanted == "sniff" and _want_pose == "dig")):
		return
	var was := _want_pose if _act == Act.POSE and side == _side and _part in [Part.ENTER, Part.LOOP] else ""
	if _act == Act.WALK:
		_turned = PET_YAW[_lane] * (-1.0 if _flip else 1.0)
		_fresh = PET_FADE
	_act = Act.POSE
	_want_pose = wanted
	_side = side
	_goal = 45.0 * side
	_wag_left = 0.0
	var reel: Reel = _reels[wanted]
	if was == "":
		_reel = null
		_part = Part.NONE
	elif reel.after == was:
		# Continua o gesto (deitado -> dormindo): só a entrada dele.
		_reel = reel
		_part = Part.ENTER
		_enter_time = reel.enter_ends[reel.own - 1] if reel.own > 0 else 0.0
	else:
		_reel = reel
		_part = Part.LOOP
		_reel_time = 0.0
		_fresh = PET_POSE_FADE


## Nome do gesto que este corpo realmente usa.
func resolve_pose(pose_name: String) -> String:
	var current := pose_name
	for i in 4:
		if _reels.has(current) and current not in ["wag", "blink", "bark"]:
			return current
		current = str(PET_FALLBACKS.get(current, "sit"))
	return "sit"


func current_pose() -> String:
	return "sniff" if _want_pose == "dig" else _want_pose


func react(kind: String) -> void:
	match kind:
		"hop":
			_hop_time = 0.0
		"bark":
			_bark_left = PET_BARK_WAIT
			if _act == Act.STAND and absf(_goal) > 90.0:
				_goal = -45.0 if _turned < 0.0 else 45.0  # de costas não dá para ver o latido: vira de frente
		"dig":
			if _act == Act.POSE and _want_pose == "sniff":
				_want_pose = "dig"
				if _part == Part.LOOP:
					_reel = _reels["dig"]
					_reel_time = 0.0
					_fresh = PET_POSE_FADE
				elif _reel != null:
					_reel = _reels["dig"]


## Ponto acima da cabeça (coordenadas locais), para balões e selos.
func head_top() -> Vector2:
	if _now.cel == null:
		return Vector2(0.0, -_units)
	var head := _now.cel.head * _scale
	return Vector2(-head.x if _now.mirror else head.x, head.y - _raised - _hop)


func head_skull() -> Vector2:
	return head_top()


func walk_factor() -> float:
	return 1.0 if _act == Act.WALK else 0.0


# O desenho quadro a quadro não tem pernas em peças: as consultas do boneco respondem vazio.
func foot_offset(_leg: String) -> Vector2:
	return Vector2.ZERO


func leg_cycle(_leg: String) -> float:
	return 0.0


func leg_names() -> PackedStringArray:
	return PackedStringArray()


func part_points(_part_name: String) -> PackedVector2Array:
	return PackedVector2Array()


## Para os testes: o que está sendo desenhado.
func pet_state() -> Dictionary:
	return {"act": _act, "part": _part, "lane": _lane, "flip": _flip, "turned": _turned, "goal": _goal,
		"reel": _reel.name if _reel != null else "", "rect": _now.cel.rect if _now.cel != null else Rect2(),
		"mirror": _now.mirror, "fading": _fade >= 0.0, "cycle": _cycle}


# --- Passo a passo ---------------------------------------------------------------

func advance(delta: float) -> void:
	if _info.is_empty():
		return
	_time += delta
	_hop = 0.0
	if _hop_time >= 0.0:
		_hop_time += delta
		if _hop_time >= PET_HOP_SECONDS:
			_hop_time = -1.0
		elif not Motion.reduced:
			_hop = sin(PI * _hop_time / PET_HOP_SECONDS) * _units * PET_HOP_HIGH
	if _fade >= 0.0:
		_fade += delta
		if _fade >= _fade_seconds:
			_fade = -1.0
	_bark_left = maxf(0.0, _bark_left - delta)
	var calm := false
	match _act:
		Act.WALK:
			_walk_step(delta)
		Act.STAND:
			calm = _stand_step(delta)
		_:
			calm = _pose_step(delta)
	_breath = move_toward(_breath, 1.0 if calm and not Motion.reduced else 0.0, delta * 3.0)
	queue_redraw()


func _begin_walk() -> void:
	_fresh = PET_POSE_FADE if _act == Act.POSE else PET_FADE
	_act = Act.WALK
	_want_pose = ""
	_reel = null
	_part = Part.NONE
	_wag_left = 0.0
	_look_left = 0.0
	_cycle = _next_cycle
	_next_cycle = fposmod(_next_cycle + 0.5, 1.0)  # alterna a pata que sai primeiro
	# Sai do lado para onde estava virado e gira até o rumo andando (com menos animação, já sai virado).
	if Motion.reduced:
		_turned = _aim
	_lane = _lane_for(absf(_turned), -1)
	_flip = _mirrored(_lane, _turned)
	_lane_time = PET_VIEW_SECONDS
	_stepped = 0.0


func _walk_step(delta: float) -> void:
	if _stepped > 0.0:
		var pace := stride()
		if delta > 0.0:
			pace = maxf(pace, _stepped / delta / PET_CADENCE)
		_cycle = fposmod(_cycle + _stepped / pace, 1.0)
		_stepped = 0.0
	_lane_time += delta
	var gap := wrapf(_aim - _turned, -180.0, 180.0)
	if Motion.reduced:
		_turned = _aim
	elif gap != 0.0:
		var most := PET_WALK_TURN * delta
		_turned = wrapf(_turned + clampf(gap, -most, most), -180.0, 180.0)
	var wanted := _lane_for(absf(_turned), _lane)
	var flip := _mirrored(wanted, _turned)
	if (wanted != _lane or flip != _flip) and _lane_time >= PET_VIEW_SECONDS:
		_lane = wanted
		_flip = flip
		_lane_time = 0.0
		_fresh = maxf(_fresh, PET_FADE)
	_put(_walk_cel(), _flip)


func _walk_cel() -> Cel:
	var frames: Array = _cels[_lane]
	# No espelho a pata direita vira a esquerda: meia volta do ciclo mantém o passo igual ao das outras vistas.
	var phase := fposmod(_cycle - _offsets[_lane] + (0.5 if _flip else 0.0), 1.0)
	return frames[int(floor(phase * frames.size() + 0.5)) % frames.size()] as Cel


## Parado: devolve se está quieto (respira).
func _stand_step(delta: float) -> bool:
	if _part == Part.EXIT:
		_exit_step(delta)
		return false
	if _look_left > 0.0:
		_look_left -= delta
		_put(_turn_cel(_turned), _turn_mirror(_turned))
		return true
	if _turned != _goal:
		_stop_idle()
		_turn_step(delta)
		_put(_turn_cel(_turned), _turn_mirror(_turned))
		return false
	if is_equal_approx(absf(_turned), 45.0):
		return _idle_step(delta)
	_put(_turn_cel(_turned), _turn_mirror(_turned))
	return true


## De frente-lado, parado: abana o rabo, pisca e late quando pedem.
func _idle_step(delta: float) -> bool:
	var mirror := _turned < 0.0
	if _reel != null:
		_reel_time += delta
		var index := int(_reel_time * _reel.fps)
		var over := index >= _reel.frames.size() if _reel.loop == "once" else _wag_left <= 0.0
		if _reel.loop != "once":
			_wag_left -= delta
		if over or (_bark_left > 0.0 and _reel.name != "bark"):
			_stop_idle()
		else:
			_put(_reel.frames[index % _reel.frames.size()], mirror)
			return false
	if _bark_left > 0.0:
		_bark_left = 0.0
		_start_idle("bark")
		return false
	_put(_rests[1], mirror)
	if Motion.reduced:
		return true
	_wag_in -= delta
	_wink_in -= delta
	if _wag_in <= 0.0:
		_wag_in = _rng.randf_range(PET_WAG_EVERY.x, PET_WAG_EVERY.y)
		_wag_left = _rng.randf_range(PET_WAG_SECONDS.x, PET_WAG_SECONDS.y)
		_start_idle("wag")
	elif _wink_in <= 0.0:
		_wink_in = _rng.randf_range(PET_BLINK_EVERY.x, PET_BLINK_EVERY.y)
		_start_idle("blink")
	return true


func _start_idle(reel_name: String) -> void:
	_reel = _reels[reel_name]
	_reel_time = 0.0
	_fresh = PET_FADE
	_put(_reel.frames[0], _turned < 0.0)


func _stop_idle() -> void:
	if _reel == null or _act != Act.STAND:
		return
	_reel = null
	_wag_left = 0.0
	_fresh = PET_FADE


func _turn_step(delta: float) -> void:
	var left := wrapf(_goal - _turned, -180.0, 180.0)
	var step := PET_TURN_SPEED * delta
	if Motion.reduced or absf(left) <= step:
		_turned = _goal
	else:
		_turned = wrapf(_turned + signf(left) * step, -180.0, 180.0)


func _turn_cel(turned: float) -> Cel:
	return _turns[clampi(roundi(absf(turned) / PET_TURN_STEP), 0, 12)]


func _turn_mirror(turned: float) -> bool:
	var index := clampi(roundi(absf(turned) / PET_TURN_STEP), 0, 12)
	return turned < 0.0 and index > 0 and index < 12


## Gesto: vira para o lado dele, toca a entrada e fica no laço. Devolve se está quieto (respira).
func _pose_step(delta: float) -> bool:
	var mirror := _side < 0.0
	if _part == Part.NONE:
		if _turned != _goal:
			_turn_step(delta)
			_put(_turn_cel(_turned), _turn_mirror(_turned))
			if _turned != _goal:
				return false
		_reel = _reels[_want_pose]
		_enter_time = 0.0
		_reel_time = 0.0
		_part = Part.ENTER if not _reel.enter.is_empty() and not Motion.reduced else Part.LOOP
		_fresh = maxf(_fresh, PET_FADE)
	if _part == Part.ENTER:
		_enter_time += delta
		var index := _enter_index(_enter_time)
		if index >= _reel.enter.size():
			_part = Part.LOOP
			_reel_time = 0.0
		else:
			_put(_reel.enter[index], mirror)
			return false
	_reel_time += delta
	_put(_loop_cel(_reel, _reel_time), mirror)
	return _reel.loop == "hold" or _reel.name == "sit"


func _enter_index(at: float) -> int:
	var index := 0
	while index < _reel.enter_ends.size() and _reel.enter_ends[index] <= at:
		index += 1
	return index


static func _loop_cel(reel: Reel, at: float) -> Cel:
	var count := reel.frames.size()
	var index := int(at * reel.fps)
	match reel.loop:
		"pingpong":
			var period := maxi(1, count * 2 - 2)
			index %= period
			if index >= count:
				index = period - index
		"hold", "once":
			index = mini(index, count - 1)
		_:
			index %= count
	return reel.frames[index]


## Sai do gesto: a entrada de trás para a frente (sem entrada, só a passagem).
func _leave_pose() -> void:
	if _reel == null or _reel.enter.is_empty() or _part == Part.NONE or Motion.reduced:
		_reel = null
		_part = Part.NONE
		_fresh = PET_POSE_FADE
		return
	if _part == Part.LOOP:
		_enter_time = _reel.enter_ends[_reel.enter_ends.size() - 1]
	_part = Part.EXIT
	_turned = 45.0 * _side
	_fresh = maxf(_fresh, PET_FADE) if _reel.loop != "hold" else _fresh


func _exit_step(delta: float) -> void:
	_enter_time -= delta * PET_EXIT_SPEED
	if _enter_time <= 0.0:
		_reel = null
		_part = Part.NONE
		_fresh = PET_FADE
		_put(_rests[1], _side < 0.0)
		return
	_put(_reel.enter[mini(_enter_index(_enter_time), _reel.enter.size() - 1)], _side < 0.0)


static func _facing_yaw(facing: StringName) -> float:
	var text := String(facing)
	if text.length() != 2:
		text = "se"
	return (45.0 if text[0] == "s" else 135.0) * (1.0 if text[1] == "e" else -1.0)


## Vista para um giro; com `current`, só muda passando a folga do limite.
static func _lane_for(turned: float, current: int) -> int:
	var index := maxi(current, 0)
	var slack := PET_SLACK if current >= 0 else 0.0
	while index < 4 and turned > PET_LIMITS[index] + slack:
		index += 1
	while index > 0 and turned < PET_LIMITS[index - 1] - slack:
		index -= 1
	return index


static func _mirrored(lane: int, turned: float) -> bool:
	return turned < 0.0 and lane > 0 and lane < 4


## Põe um desenho; com `_fresh`, o anterior some por baixo dele.
func _put(cel: Cel, mirror: bool) -> void:
	if cel == _now.cel and mirror == _now.mirror:
		return
	if _fresh > 0.0 and not Motion.reduced and _now.cel != null:
		_before.cel = _now.cel
		_before.mirror = _now.mirror
		_fade = 0.0
		_fade_seconds = _fresh
	_fresh = 0.0
	_now.cel = cel
	_now.mirror = mirror


# --- Desenho -----------------------------------------------------------------------

func _draw() -> void:
	if _texture == null or _now.cel == null:
		return
	draw_shadow(self, _shadow_size, _units, _hop, _raised)
	var asleep := _act == Act.POSE and _want_pose == "sleep"
	var seconds := PET_SLEEP_SECONDS if asleep else PET_BREATH_SECONDS
	var breath := 1.0 + (PET_SLEEP_BREATH if asleep else PET_BREATH) * _breath * sin(TAU * _time / seconds)
	var rise := Vector2(0.0, -(_raised + _hop))
	if _fade >= 0.0 and _before.cel != null:
		# O novo aparece por cima primeiro; só então o antigo some (o corpo nunca fica transparente no meio).
		var t := _fade / _fade_seconds
		_draw_cel(_before, 1.0 - smoothstep(0.5, 1.0, t), rise, breath)
		_draw_cel(_now, smoothstep(0.0, 0.5, t), rise, breath)
	else:
		_draw_cel(_now, 1.0, rise, breath)
	draw_set_transform(Vector2.ZERO)


func _draw_cel(shown: Shown, alpha: float, rise: Vector2, breath: float) -> void:
	draw_set_transform(rise, 0.0, Vector2(-_scale if shown.mirror else _scale, _scale * breath))
	draw_texture_rect_region(_texture, Rect2(shown.cel.at, shown.cel.rect.size), shown.cel.rect, Color(1.0, 1.0, 1.0, alpha))
