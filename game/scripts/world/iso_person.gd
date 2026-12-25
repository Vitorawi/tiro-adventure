class_name IsoPerson
extends Node2D
## Gente ilustrada das salas, desenhada quadro a quadro: andar em cinco vistas (28 desenhos por ciclo de dois passos),
## giro no lugar, parada e gestos. O desenho nunca é torcido: só as pernas são puxadas alguns pixels para o pé ficar
## pregado no chão, e o corpo desliza entre dois desenhos. Origem nos pés; mesma API que a sala usa na `IsoFigure`.
## Arte e dados gerados por tools/iso_pessoa_art.py; regras em docs/plans/isometrico/04_LAIS.md.

const DATA_PATH := "res://data/iso_person.json"
## Onde uma perna se separa da outra em cada quadro (mesma ferramenta).
const LEGS_PATH := "res://data/iso_person_legs.json"
const VIEWS: Array[String] = ["s", "se", "e", "ne", "n"]
const VIEW_YAW: Array[float] = [0.0, 45.0, 90.0, 135.0, 180.0]
## Giro (graus) que separa uma vista da seguinte, folga para trocar e tempo mínimo em cada uma.
const VIEW_LIMITS: Array[float] = [26.0, 66.0, 112.0, 156.0]
const VIEW_SLACK := 5.0
const VIEW_SECONDS := 0.12
const FADE_SECONDS := 0.10
const POSE_SECONDS := 0.14
const TURN_SPEED := 420.0
## Diferença de giro que não pede para virar antes de sair andando.
const TURN_FREE := 30.0
const LOOK_SECONDS := 0.35
const LOOK_YAW := 50.0
const BLINK_SECONDS := 0.12
const BREATH := 0.008
const BREATH_SECONDS := 2.8
const HOP_SECONDS := 0.45
const SHADOW_WIDE := 0.36
## Fases de pés juntos: onde ela sai andando e onde chega.
const REST_PHASE := 0.30
const SETTLE_CYCLES := 1.2
const ADJUST_MIN := 0.75
const ADJUST_MAX := 1.3
## A diferença de lugar do pé numa troca de vista some, começando e acabando devagar, neste tempo.
const SLIP_SECONDS := 0.2
## O pé apoiado segue o chão por inteiro também na vertical (o `grip` y dos dados, 0,7, deixava o pé patinar 4 a 6
## unidades de frente e de costas). Quem limita o puxão é o `reach`.
const GRIP_FULL := 1.0
## Quanto do balanço que sobra no desenho (o topo da cabeça fora da curva do `bob`) é tirado do corpo.
const HEAD_CALM := 0.5
## O puxão desenhado passa um pouco da maior correção por causa do meio quadro entre um desenho e outro.
const PULL_LIMIT := 1.4
## Pernas que se encostam no desenho só abrem isto (em H), mais uma parte do que os pés já estão separados.
const OPEN_MAX := 0.035
const OPEN_FREE := 0.17
const OPEN_SHARE := 0.3
## De lado, diferença de altura (em H) que o pé no ar pode ter do apoiado, e parte do ciclo em que o limite entra.
const LEVEL_MAX := 0.012
const LEVEL_CYCLE := 0.09
## De lado, o tênis no ar passa atrás (ou na frente) da outra perna: com os pés a menos disto (em H) os dois vão juntos.
const PASS_NEAR := 0.15
const PASS_FAR := 0.26
## Altura do tênis (em H): dali para baixo, pernas que se separam deixam ver o chão entre elas.
const SHOE := 0.105
const FEET := 2  # 0 = pé direito DELA, 1 = esquerdo
## Malha do quadro: o topo do desenho e as linhas das pernas (nas alturas dos dados); em cada linha, borda, fim da perna
## da esquerda, começo da perna da direita, borda. Depois delas, quatro vértices por faixa: o meio entre as pernas.
const LEG_ROWS := 18
const ROWS := LEG_ROWS + 1
const COLUMNS := 4
const MIDDLE := ROWS * COLUMNS

enum Mode { STAND, WALK, POSE }
enum Kind { VIEW, TURN, POSE }

static var _data: Dictionary = {}
static var _legs: Dictionary = {}

## Fração da vertical que o chão achata na tela.
var floor_squash := IsoFigure.DEFAULT_SQUASH
## Se avança sozinha no `_process` (os testes e as capturas com `delta` fixo desligam).
var auto_advance := true
var body_name := ""

# Desenhos e números do corpo (px do atlas).
var _info: Dictionary = {}
var _texture: Texture2D
var _views: Array[View] = []
var _turns: Array[Drawing] = []
var _blinks: Dictionary = {}  # índice do giro -> Drawing
var _poses: Dictionary = {}  # nome -> Drawing
var _tall := 288.0
var _stance := 0.6
var _mid := 0.3
var _strides := PackedVector2Array()  # (giro, passada em H)
var _bend := Vector2(-0.42, -0.075)
var _grip := Vector2.ONE
var _reach := 0.075
var _bob := Vector2.ZERO  # (amplitude em H, fase do ponto mais alto)

var _units := 122.0
var _scale := 0.42  # unidades de sala por pixel do atlas
var _shadow_size := Vector2(44, 13)

var _mode := Mode.STAND
var _yaw := 45.0  # para onde está virada (graus): 0 de frente, 90 para a direita da tela, 180 de costas
var _target_yaw := 45.0
var _stand_way := Vector2.ZERO
var _look := false
var _look_left := 0.0
var _want_pose := ""

# Andar.
var _heading := Vector2(0.0, 1.0)
var _travelled := 0.0
var _remaining := INF
var _adjust := 1.0
var _phase := 0.0
var _ground := Vector2.ZERO
var _view := 1
var _mirror := false
var _view_time := 0.0
var _next_start := REST_PHASE
var _feet: Array[Foot] = [Foot.new(), Foot.new()]

# Desenho atual e o que está sumindo por baixo dele.
var _now := Layer.new()
var _before := Layer.new()
var _fade := -1.0
var _fade_seconds := FADE_SECONDS

var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _blink_in := 3.0
var _blink_left := 0.0
var _hop_time := -1.0
var _hop := 0.0
var _raised := 0.0
var _head := Vector2.ZERO

static var _quads := PackedInt32Array([0, 1, 3, 0, 3, 2, 4, 5, 7, 4, 7, 6])


## Um recorte do atlas, contado a partir do chão embaixo do corpo.
class Drawing:
	var rect := Rect2()
	var at := Vector2.ZERO
	var flip := false
	var head := Vector2.ZERO
	var phase := 0.0
	var left := Vector2.ZERO  # pé esquerdo e direito DELA neste desenho
	var right := Vector2.ZERO
	var cuts := PackedFloat32Array()  # por linha das pernas: altura, fim da perna da esquerda, começo da outra


class View:
	var head := Vector2.ZERO
	var left := Vector2.ZERO
	var right := Vector2.ZERO
	var frames: Array[Drawing] = []


## Um pé no chão: `anchor` é o ponto do chão onde ele pousou.
class Foot:
	var planted := false
	var anchor := Vector2.ZERO
	var fix := Vector2.ZERO  # correção sobre o desenho
	var last_fix := Vector2.ZERO  # a do fim do último apoio
	var slip := Vector2.ZERO  # diferença na última troca de vista, sumindo
	var slip_time := 0.0
	var place := Vector2.ZERO  # onde o pé é desenhado


## Um desenho vivo na tela, com os vetores reaproveitados.
class Layer:
	var kind := Kind.TURN
	var view := 1
	var mirror := false
	var pose := ""
	var turned := 0.0  # giro mostrado (só o desenho atual acompanha a virada)
	var frame := -1
	var points := PackedVector2Array()
	var rest := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var middle := PackedInt32Array()  # faixas que têm meio
	var right_over := false  # a perna da direita do desenho passa na frente da outra?
	var left_first := false  # o pé mais à esquerda no desenho é o esquerdo dela?
	var gap := 0.0
	var alpha := -1.0
	var head := Vector2.ZERO


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		var legs: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEGS_PATH))
		if parsed is Dictionary and legs is Dictionary:
			_data = parsed
			_legs = legs
	return _data


static func has_body(body: String) -> bool:
	return data().get("bodies", {}).has(body)


## Giro (graus) de uma direção no chão.
static func yaw_of(way: Vector2) -> float:
	return rad_to_deg(atan2(way.x, way.y))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	if auto_advance and is_visible_in_tree():
		advance(delta)


func setup(body: String, seed_value: int = 0) -> void:
	if not has_body(body):
		push_error("IsoPerson: corpo sem dados: " + body)
		return
	body_name = body
	_info = data().bodies[body]
	_texture = load(_info.atlas)
	_read_info()
	_rng.seed = seed_value if seed_value != 0 else hash(body) + get_instance_id()
	_blink_in = _rng.randf_range(2.2, 5.5)
	_mode = Mode.STAND
	_yaw = 45.0
	_target_yaw = 45.0
	_want_pose = ""
	_fade = -1.0
	_show(_now, Kind.TURN)
	set_height(float(_info.height))
	advance(0.0)


func _read_info() -> void:
	_tall = float(_info.height_px)
	_stance = float(_info.stance)
	_mid = float(_info.mid)
	_bend = _vector(_info.bend)
	_grip = Vector2(float(_info.grip[0]), GRIP_FULL)
	_reach = float(_info.reach)
	_bob = _vector(_info.bob)
	_strides.clear()
	for pair: Array in _info.stride:
		_strides.append(_vector(pair))
	_views.clear()
	for id: String in VIEWS:
		var source: Dictionary = _info.views[id]
		var view := View.new()
		view.head = _vector(source.head)
		view.left = _vector(source.l)
		view.right = _vector(source.r)
		var cuts: Array = _legs.bodies[body_name][id]
		for item: Dictionary in source.frames:
			var drawing := _drawing(item)
			drawing.cuts = PackedFloat32Array(cuts[view.frames.size()])
			view.frames.append(drawing)
		_views.append(view)
		_center_feet(view, VIEW_YAW[_views.size() - 1])
	_turns.clear()
	for item: Dictionary in _info.turn:
		_turns.append(_drawing(item))
	_center_turns()
	_blinks.clear()
	for id: String in _info.blink:
		_blinks[roundi(float(id) / 15.0)] = _drawing(_info.blink[id])
	_poses.clear()
	for id: String in _info.poses:
		_poses[id] = _drawing(_info.poses[id])


static func _vector(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


static func _drawing(item: Dictionary) -> Drawing:
	var drawing := Drawing.new()
	var r: Array = item.rect
	drawing.rect = Rect2(r[0], r[1], r[2], r[3])
	drawing.at = _vector(item.at)
	drawing.flip = bool(item.get("flip", false))
	drawing.head = _vector(item.get("head", [0.0, 0.0]))
	drawing.phase = float(item.get("phase", 0.0))
	if item.has("l"):
		drawing.left = _vector(item.l)
		drawing.right = _vector(item.r)
	return drawing


## O meio do apoio de cada pé anda para cima ou para baixo só o que falta para o puxão caber no `reach` do começo ao fim
## do apoio (de costas, o pé pousa bem mais longe no desenho do que na conta).
func _center_feet(view: View, turned: float) -> void:
	var pace := _stride_at(turned) / _units * _tall
	var forward := cos(deg_to_rad(turned)) * floor_squash
	var reach := _reach * _tall
	for index in FEET:
		var middle := view.left if index == 1 else view.right
		var low := INF
		var high := -INF
		for frame in view.frames:
			var cycle := fposmod(frame.phase - 0.5 * index, 1.0)
			if cycle >= _stance:
				continue
			var error := middle.y + forward * (_mid - cycle) * pace - (frame.left if index == 1 else frame.right).y
			low = minf(low, error)
			high = maxf(high, error)
		var shift := maxf(0.0, -reach - low) - maxf(0.0, high - reach)
		if index == 1:
			view.left.y += shift
		else:
			view.right.y += shift


## Os passinhos do giro vieram do recorte com a origem ao lado do corpo. A cabeça é o eixo do giro: cada um entra com
## ela na linha entre as duas poses paradas vizinhas (que estão no lugar certo).
func _center_turns() -> void:
	for i in _turns.size():
		if i % 3 == 0:
			continue
		var from := _turns[i - i % 3].head.x
		var to := _turns[i - i % 3 + 3].head.x
		var shift := lerpf(from, to, float(i % 3) / 3.0) - _turns[i].head.x
		_turns[i].at.x += shift
		_turns[i].head.x += shift


## Altura em pé, em unidades de sala.
func set_height(units: float) -> void:
	_units = units
	_scale = units / _tall
	_shadow_size = Vector2(units * SHADOW_WIDE, units * SHADOW_WIDE * 0.30)
	_now.frame = -1
	_before.frame = -1


func height() -> float:
	return _units


## Passada (um ciclo, no chão) para onde ela está virada.
func stride() -> float:
	return _stride_at(absf(_yaw))


func _stride_at(turned: float) -> float:
	var last := _strides[0]
	for pair in _strides:
		if turned <= pair.x:
			return lerpf(last.y, pair.y, inverse_lerp(last.x, pair.x, turned) if pair.x > last.x else 0.0) * _units
		last = pair
	return last.y * _units


# --- Pedidos da sala -----------------------------------------------------------

## Andando. `heading` = direção no chão; `travelled` = distância no chão desde sempre.
func walk(_facing: StringName, heading: Vector2, travelled: float, _ratio: float) -> void:
	if heading.length() > 0.001:
		_heading = heading.normalized()
	_yaw = yaw_of(_heading)
	if _mode != Mode.WALK:
		_begin_walk()
		_travelled = travelled
	var pace := stride()
	var step := clampf(travelled - _travelled, 0.0, pace * 0.25)
	_travelled = travelled
	_adjust = _settle(pace, _remaining + step)
	_remaining = INF
	_phase = fposmod(_phase + step / (pace * _adjust), 1.0)
	_ground += _heading * step


## Quanto chão falta no caminho: no fim o passo se ajusta para ela chegar de pés juntos.
func set_remaining(distance: float) -> void:
	_remaining = distance


func stand(facing: StringName) -> void:
	var text := String(facing)
	if text.length() != 2:
		text = "se"
	stand_heading(Vector2(1.0 if text[1] == "e" else -1.0, 1.0 if text[0] == "s" else -1.0))


## Parada, virada para `heading` (a mais perto das oito direções desenhadas). `look_front`: depois de um instante,
## nunca fica de lado nem de costas.
func stand_heading(heading: Vector2, look_front: bool = false) -> void:
	var from_walk := _mode == Mode.WALK
	var from_pose := _mode == Mode.POSE
	if from_walk:
		_end_walk()
	_mode = Mode.STAND
	_want_pose = ""
	var same := not from_walk and heading.is_equal_approx(_stand_way)
	_stand_way = heading
	if look_front and same and _look:
		if from_pose:
			_target_yaw = _yaw
		return  # já parou virada para lá
	_target_yaw = _snap(yaw_of(heading))
	_look = look_front
	_look_left = LOOK_SECONDS


## Tempo que falta para ela virar para `heading` (0 se já está quase lá).
func turn_time(heading: Vector2) -> float:
	var goal := yaw_of(heading)
	if absf(_between(_yaw, goal)) < TURN_FREE:
		return 0.0
	var wait := 0.0
	if _mode == Mode.POSE and _now.kind == Kind.POSE:
		wait = POSE_SECONDS
	elif _leaving_pose():
		wait = _fade_seconds - _fade
	return wait + absf(_between(_yaw, _snap(goal))) / TURN_SPEED


func pose(pose_name: String, facing: StringName) -> void:
	if _mode == Mode.WALK:
		_end_walk()
	_mode = Mode.POSE
	_want_pose = pose_name if _poses.has(pose_name) else "sit"
	_target_yaw = -45.0 if String(facing).ends_with("w") else 45.0


func current_pose() -> String:
	return _want_pose


func react(kind: String) -> void:
	if kind == "hop":
		_hop_time = 0.0


## Levanta o corpo: a sombra fica no chão.
func set_lift(units: float) -> void:
	_raised = units


## Ponto acima da cabeça (coordenadas locais), para balões e selos.
func head_top() -> Vector2:
	return _head - Vector2(0.0, _raised + _hop)


func head_skull() -> Vector2:
	return head_top()


# --- Passo a passo ---------------------------------------------------------------

func advance(delta: float) -> void:
	if _info.is_empty():
		return
	_time += delta
	_blink_left = maxf(0.0, _blink_left - delta)
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_left = BLINK_SECONDS
		_blink_in = _rng.randf_range(2.2, 5.5)
	_hop = 0.0
	if _hop_time >= 0.0:
		_hop_time += delta
		if _hop_time >= HOP_SECONDS:
			_hop_time = -1.0
		elif not Motion.reduced:
			_hop = sin(PI * _hop_time / HOP_SECONDS) * _units * 0.18
	if _fade >= 0.0:
		_fade += delta
		if _fade >= _fade_seconds:
			_fade = -1.0
	match _mode:
		Mode.WALK:
			_walk_step(delta)
		Mode.STAND:
			_stand_step(delta)
		_:
			_pose_step(delta)
	_build()
	queue_redraw()


func _stand_step(delta: float) -> void:
	if _now.kind != Kind.TURN:
		var seconds := POSE_SECONDS if _now.kind == Kind.POSE else FADE_SECONDS
		if _now.kind == Kind.VIEW:
			_time = 0.0  # a respiração começa do zero: sem degrau na troca
		_swap(Kind.TURN, seconds)
	if _leaving_pose():
		return
	_turn_step(delta)
	if _yaw == _target_yaw and _look and absf(_yaw) > LOOK_YAW:
		_look_left -= delta
		if _look_left <= 0.0:
			var side := _stand_way.x if absf(_yaw) > 179.0 else _yaw
			_target_yaw = -45.0 if side < 0.0 else 45.0


func _pose_step(delta: float) -> void:
	if _now.kind == Kind.POSE and _now.pose == _want_pose and _now.mirror == (_target_yaw < 0.0):
		return
	if _yaw != _target_yaw:
		if _now.kind != Kind.TURN:
			_swap(Kind.TURN, FADE_SECONDS)
		_turn_step(delta)
	if _yaw == _target_yaw:
		_swap(Kind.POSE, POSE_SECONDS)


func _turn_step(delta: float) -> void:
	var left := _between(_yaw, _target_yaw)
	var step := TURN_SPEED * delta
	if absf(left) <= step:
		_yaw = _target_yaw
	else:
		_yaw = wrapf(_yaw + signf(left) * step, -180.0, 180.0)


func _leaving_pose() -> bool:
	return _fade >= 0.0 and _before.kind == Kind.POSE and _now.kind == Kind.TURN


## Quanto falta girar, pelo lado mais curto.
static func _between(from: float, to: float) -> float:
	return wrapf(to - from, -180.0, 180.0)


## A direção desenhada mais perto (mesmos limites das vistas).
func _snap(turned: float) -> float:
	var index := _view_for(absf(turned), -1)
	return VIEW_YAW[index] * (-1.0 if turned < 0.0 and index < 4 else 1.0)


## Vista para um giro; com `current`, só muda passando a folga do limite.
static func _view_for(turned: float, current: int) -> int:
	var index := maxi(current, 0)
	var slack := VIEW_SLACK if current >= 0 else 0.0
	while index < 4 and turned > VIEW_LIMITS[index] + slack:
		index += 1
	while index > 0 and turned < VIEW_LIMITS[index - 1] - slack:
		index -= 1
	return index


# --- Andar ------------------------------------------------------------------------

func _begin_walk() -> void:
	_mode = Mode.WALK
	_want_pose = ""
	_look = false
	_stand_way = Vector2.ZERO
	_phase = _next_start
	_next_start = fposmod(_next_start + 0.5, 1.0)  # alterna o pé que sai primeiro
	_ground = Vector2.ZERO
	_view = _view_for(absf(_yaw), -1)
	_mirror = _mirrored(_view, _yaw)
	_view_time = 0.0
	for foot in _feet:
		foot.planted = false
		foot.fix = Vector2.ZERO
		foot.last_fix = Vector2.ZERO
		foot.slip = Vector2.ZERO
	_swap(Kind.VIEW, FADE_SECONDS)


## Para na direção em que estava desenhada (o giro continua dali).
func _end_walk() -> void:
	_yaw = VIEW_YAW[_view] * (-1.0 if _mirror else 1.0)


static func _mirrored(view: int, turned: float) -> bool:
	return turned < 0.0 and view > 0 and view < 4


## Ajuste da passada (1 = normal) para a fase chegar de pés juntos com o fim do caminho.
func _settle(pace: float, distance: float) -> float:
	var cycles := distance / pace
	if cycles >= SETTLE_CYCLES or cycles < 0.02:
		return 1.0
	var best := 1.0
	var cost := INF
	var to_rest := fposmod(REST_PHASE - _phase, 0.5)
	for i in 4:
		var turns := to_rest + 0.5 * i
		if turns < 0.02:
			continue
		var amount := cycles / turns
		if absf(log(amount)) < cost:
			cost = absf(log(amount))
			best = amount
	return clampf(best, ADJUST_MIN, ADJUST_MAX)


func _walk_step(delta: float) -> void:
	_view_time += delta
	for i in FEET:
		_plant(i)
	var view := _view_for(absf(_yaw), _view)
	var mirror := _mirrored(view, _yaw)
	if (view != _view or mirror != _mirror) and _view_time >= VIEW_SECONDS:
		# O pé continua onde estava; a diferença entre as duas vistas some logo depois.
		var before := [_foot_place(0) + _slip(0), _foot_place(1) + _slip(1)]
		_view = view
		_mirror = mirror
		_view_time = 0.0
		for i in FEET:
			_feet[i].slip = (before[i] as Vector2) - _foot_place(i)
			_feet[i].slip_time = 0.0
		if _feet[0].planted != _feet[1].planted:
			# Só o pé no chão precisa ficar onde estava; o do ar acompanha, senão as pernas se afastam rasgando a calça.
			var air := 0 if _feet[1].planted else 1
			_feet[air].slip = _feet[1 - air].slip
		_swap(Kind.VIEW, FADE_SECONDS)
	for i in FEET:
		_feet[i].slip_time += delta
		_feet[i].place = _foot_place(i) + _slip(i)
	_close_legs()
	_level_legs()


## O que ainda sobra da diferença de lugar do pé na última troca de vista.
func _slip(index: int) -> Vector2:
	var foot := _feet[index]
	return foot.slip * (1.0 - smoothstep(0.0, SLIP_SECONDS, foot.slip_time))


## Andando torto em relação ao desenho, os dois pés puxam as pernas para lados opostos. Cruzar fica bem (uma passa na
## frente da outra); abrir demais rasgaria a calça: o que sobra vai para o pé que está sem peso.
func _close_legs() -> void:
	var drawn: Array[Vector2] = [_foot_drawn(0, _phase), _foot_drawn(1, _phase)]
	var left := 0 if drawn[0].x < drawn[1].x else 1
	var apart := absf(drawn[0].x - drawn[1].x)
	var allowed := OPEN_MAX * _units + maxf(0.0, apart - OPEN_FREE * _units) * OPEN_SHARE
	var open := (_feet[1 - left].place.x - drawn[1 - left].x) - (_feet[left].place.x - drawn[left].x)
	if open <= allowed:
		return
	var loose := 1.0 - _foot_weight(left)
	var share := loose / maxf(loose + 1.0 - _foot_weight(1 - left), 0.001)
	_feet[left].place.x += (open - allowed) * share
	_feet[1 - left].place.x -= (open - allowed) * (1.0 - share)


## De lado, uma perna cobre a outra: o puxão do pé no ar só pode ficar um pouco acima ou abaixo do puxão do pé apoiado,
## senão aparece um rasgo atrás do joelho. O limite entra e sai aos poucos, ao tirar o pé do chão e ao pousar.
func _level_legs() -> void:
	if _view == 0 or _view == 4 or _feet[0].planted == _feet[1].planted:
		return
	var air := 0 if _feet[1].planted else 1
	var cycle := foot_cycle(air)
	var free := 1.0 - smoothstep(0.0, LEVEL_CYCLE, minf(cycle - _stance, 1.0 - cycle))
	var allowed := lerpf(LEVEL_MAX, _reach * 2.0, free) * _units
	var down := (_feet[air].place.y - _foot_drawn(air, _phase).y) - (_feet[1 - air].place.y - _foot_drawn(1 - air, _phase).y)
	_feet[air].place.y -= down - clampf(down, -allowed, allowed)


## Quanto do peso está neste pé (0 no ar, 1 sozinho no chão; troca enquanto os dois estão no chão).
func _foot_weight(index: int) -> float:
	var cycle := foot_cycle(index)
	var both := maxf(_stance - 0.5, 0.01)
	return clampf(minf(cycle / both, (_stance - cycle) / both), 0.0, 1.0)


## Momento do pé no próprio ciclo (0 = pousa; até `stance` está no chão).
func foot_cycle(index: int) -> float:
	return fposmod(_phase - 0.5 * index, 1.0)


func _screen(ground: Vector2) -> Vector2:
	return Vector2(ground.x, ground.y * floor_squash)


## Pé que acabou de pousar guarda o ponto do chão; pé que saiu guarda a última correção.
func _plant(index: int) -> void:
	var foot := _feet[index]
	var cycle := foot_cycle(index)
	if cycle >= _stance:
		if foot.planted:
			foot.planted = false
			foot.last_fix = foot.fix
		return
	if foot.planted:
		return
	foot.planted = true
	var middle := _foot_middle(index)
	foot.anchor = _ground + Vector2(middle.x, middle.y / floor_squash) \
		+ _heading * (_mid - cycle) * stride() * _adjust


## Onde o pé fica na tela agora: o do desenho (entre os dois quadros vizinhos) mais a correção.
func _foot_place(index: int) -> Vector2:
	var foot := _feet[index]
	var cycle := foot_cycle(index)
	var drawn := _foot_drawn(index, _phase)
	if foot.planted:
		foot.fix = _fix(_screen(foot.anchor - _ground) - drawn)
	else:
		var landing := _foot_middle(index) + _screen(_heading * _mid * stride() * _adjust)
		var next := _fix(landing - _foot_drawn(index, 0.5 * index))
		foot.fix = foot.last_fix.lerp(next, smoothstep(0.0, 1.0, (cycle - _stance) / (1.0 - _stance)))
	return drawn + foot.fix


func _fix(error: Vector2) -> Vector2:
	return (error * _grip).limit_length(_reach * _units)


## O desenho espelhado troca os pés: o direito dela é o esquerdo de quem foi desenhado.
func _foot_middle(index: int) -> Vector2:
	var view := _views[_view]
	var point := view.left if (index == 1) != _mirror else view.right
	return Vector2(-point.x if _mirror else point.x, point.y) * _scale


func _foot_drawn(index: int, phase: float) -> Vector2:
	var frames := _views[_view].frames
	var count := frames.size()
	var at := fposmod(phase + (0.5 if _mirror else 0.0), 1.0)
	var k := floori(at * count)
	# As fases dos quadros andam até 0,01 em volta de k/28.
	var from := _frame_phase(frames, k)
	if at < from:
		k -= 1
		from = _frame_phase(frames, k)
	var to := _frame_phase(frames, k + 1)
	if at >= to:
		k += 1
		from = to
		to = _frame_phase(frames, k + 1)
	var a := frames[posmod(k, count)]
	var b := frames[posmod(k + 1, count)]
	var left_drawn := (index == 1) != _mirror
	var point := (a.left if left_drawn else a.right).lerp(b.left if left_drawn else b.right,
		clampf((at - from) / maxf(to - from, 0.001), 0.0, 1.0))
	return Vector2(-point.x if _mirror else point.x, point.y) * _scale


## Fase do quadro `k` sem dar a volta (−1 = o último do ciclo anterior).
static func _frame_phase(frames: Array[Drawing], k: int) -> float:
	var count := frames.size()
	var even := float(k) / count
	return even + wrapf(frames[posmod(k, count)].phase - even, -0.5, 0.5)


## Sobe e desce da cabeça (unidades; negativo = mais alta).
func _bob_at(phase: float) -> float:
	return -_bob.x * 0.5 * cos(2.0 * TAU * (phase - _bob.y)) * _units


# --- Camadas -----------------------------------------------------------------------

func _show(layer: Layer, kind: Kind) -> void:
	layer.kind = kind
	layer.view = _view
	layer.mirror = _mirror if kind == Kind.VIEW else _target_yaw < 0.0
	layer.pose = _want_pose
	layer.frame = -1
	layer.alpha = -1.0
	var count := MIDDLE + LEG_ROWS * 4 if kind == Kind.VIEW else 8
	layer.points.resize(count)
	layer.rest.resize(count)
	layer.uvs.resize(count)
	layer.colors.resize(count)


## Troca suave: na primeira metade o antigo continua inteiro e o novo aparece por cima; na segunda o novo já está
## inteiro e o antigo some por baixo. Nunca os dois transparentes.
func _swap(kind: Kind, seconds: float) -> void:
	var new_is_solid := _fade < 0.0 or _fade >= _fade_seconds * 0.5
	if new_is_solid:
		var old := _before
		_before = _now
		_now = old
	_show(_now, kind)
	_fade_seconds = seconds
	_fade = -1.0 if Motion.reduced else 0.0


func _build() -> void:
	var share := 1.0
	if _now.kind == Kind.TURN:
		_now.turned = _yaw
	if _fade >= 0.0:
		var t := _fade / _fade_seconds
		share = t
		_build_layer(_before, clampf(2.0 - 2.0 * t, 0.0, 1.0))
		_build_layer(_now, clampf(2.0 * t, 0.0, 1.0))
	else:
		_build_layer(_now, 1.0)
	_head = _now.head if share >= 1.0 else _before.head.lerp(_now.head, share)


func _build_layer(layer: Layer, alpha: float) -> void:
	if layer.alpha != alpha:
		layer.alpha = alpha
		layer.colors.fill(Color(1.0, 1.0, 1.0, alpha))
	if layer.kind == Kind.VIEW:
		_build_view(layer)
	else:
		_build_still(layer)


## Poses paradas, do giro e gestos: o desenho inteiro, respirando; nas de frente e de lado, os olhos piscam.
func _build_still(layer: Layer) -> void:
	var drawing: Drawing
	var eyes: Drawing = null
	var side := -1.0 if layer.mirror else 1.0
	if layer.kind == Kind.POSE:
		drawing = _poses[layer.pose]
		if layer.frame != 0:
			layer.frame = 0
			_quad_uvs(layer, 0, drawing)
	else:
		var index := clampi(roundi(absf(layer.turned) / 15.0), 0, _turns.size() - 1)
		drawing = _turns[index]
		side = -1.0 if layer.turned < 0.0 and index > 0 and index < _turns.size() - 1 else 1.0
		if _blink_left > 0.0 and layer.turned == _target_yaw:
			eyes = _blinks.get(index)
		if layer.frame != index:
			layer.frame = index
			_quad_uvs(layer, 0, drawing)
			if _blinks.has(index):
				_quad_uvs(layer, 4, _blinks[index])
	var breath := 1.0 if Motion.reduced else 1.0 + BREATH * sin(TAU * _time / BREATH_SECONDS)
	var size := Vector2(side, breath) * _scale
	_quad(layer, 0, drawing, size)
	_quad(layer, 4, eyes, size)
	layer.head = drawing.head * size


func _quad(layer: Layer, first: int, drawing: Drawing, size: Vector2) -> void:
	for i in 4:
		var corner := Vector2.ZERO
		if drawing != null:
			corner = drawing.at + drawing.rect.size * Vector2(i % 2, i / 2)
		layer.points[first + i] = corner * size - Vector2(0.0, _raised + _hop)


func _quad_uvs(layer: Layer, first: int, drawing: Drawing) -> void:
	var sheet := _texture.get_size()
	for i in 4:
		layer.uvs[first + i] = (drawing.rect.position + drawing.rect.size * Vector2(i % 2, i / 2)) / sheet


## Quadro do andar: o corpo é rígido e desliza com o sobe e desce; da coxa ao tornozelo cada perna segue o seu pé.
func _build_view(layer: Layer) -> void:
	var view := _views[layer.view]
	var at := fposmod(_phase + (0.5 if layer.mirror else 0.0), 1.0)
	var index := roundi(at * view.frames.size()) % view.frames.size()
	var drawing := view.frames[index]
	if layer.frame != index:
		layer.frame = index
		_cut_frame(layer, drawing)
	var side := -1.0 if layer.mirror else 1.0
	var slide := _bob_at(at) - _bob_at(drawing.phase)
	slide += ((view.head.y - drawing.at.y) * _scale + _bob_at(drawing.phase)) * HEAD_CALM
	# Puxão de cada pé dela (0 = direito).
	var pulls: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	for i in FEET:
		var point := drawing.left if (i == 1) != layer.mirror else drawing.right
		pulls[i] = (_feet[i].place - Vector2(point.x * side, point.y) * _scale - Vector2(0.0, slide)) \
			.limit_length(_reach * _units * PULL_LIMIT)
	var first := 1 if layer.left_first != layer.mirror else 0
	var right_over := _foot_depth(1 - first) > _foot_depth(first)
	if right_over != layer.right_over or layer.indices.is_empty():
		layer.right_over = right_over
		_order_legs(layer)
	if layer.view > 0 and layer.view < 4 and _feet[0].planted != _feet[1].planted:
		# Um tênis na frente do outro: os dois vão juntos, senão o desenho rasga entre eles.
		var air := 0 if _feet[1].planted else 1
		pulls[air] = pulls[1 - air].lerp(pulls[air], smoothstep(PASS_NEAR, PASS_FAR, layer.gap / _tall))
	var one := pulls[first]
	var two := pulls[1 - first]
	var move := Vector2(0.0, slide - _raised - _hop)
	var i := 0
	for row in ROWS:
		var weight := layer.weights[row]
		var pull_one := move + one * weight
		var pull_two := move + two * weight
		layer.points[i] = layer.rest[i] + pull_one
		layer.points[i + 1] = layer.rest[i + 1] + pull_one
		layer.points[i + 2] = layer.rest[i + 2] + pull_two
		layer.points[i + 3] = layer.rest[i + 3] + pull_two
		i += COLUMNS
	for row in layer.middle:
		var n := MIDDLE + row * 4
		i = row * COLUMNS + 1
		layer.points[n] = layer.points[i]
		layer.points[n + 1] = layer.points[i + 1]
		layer.points[n + 2] = layer.points[i + COLUMNS]
		layer.points[n + 3] = layer.points[i + COLUMNS + 1]
	layer.head = Vector2(view.head.x * side * _scale, view.head.y * _scale + _bob_at(at))


## Quão perto de quem olha está o pé (a perna de quem está mais perto passa na frente). No ar, ele vai de trás para a
## frente em linha reta: levantar o pé não muda a ordem.
func _foot_depth(index: int) -> float:
	var cycle := foot_cycle(index)
	if cycle >= _stance:
		cycle = _stance * (1.0 - cycle) / (1.0 - _stance)
	return _foot_middle(index).y + _screen(_heading * (_mid - cycle) * stride()).y


## Malha do quadro: em cima um pedaço rígido, a perna que dobra da coxa ao tornozelo e o tênis inteiro. Cada perna é um
## pedaço, cortado no vão ou no contorno entre as duas: elas se afastam e se cruzam sem esticar o desenho.
func _cut_frame(layer: Layer, drawing: Drawing) -> void:
	var sheet := _texture.get_size()
	var box := Rect2(drawing.at, drawing.rect.size)
	var side := -1.0 if layer.mirror else 1.0
	var high := _bend.x * _tall
	var low := _bend.y * _tall
	layer.gap = absf(drawing.left.x - drawing.right.x)
	layer.left_first = drawing.left.x < drawing.right.x
	layer.weights.resize(ROWS)
	layer.indices.clear()
	var corner := drawing.rect.position - box.position
	var i := 0
	for row in ROWS:
		var cut := maxi(row - 1, 0) * 3
		var y := drawing.cuts[cut] if row > 0 else box.position.y
		layer.weights[row] = smoothstep(high, low, y)
		for column in COLUMNS:
			var x := box.position.x
			match column:
				1: x = drawing.cuts[cut + 1]
				2: x = drawing.cuts[cut + 2]
				3: x = box.end.x
			layer.rest[i] = Vector2(x * side, y) * _scale
			layer.uvs[i] = (Vector2(box.position.x + box.end.x - x if drawing.flip else x, y) + corner) / sheet
			i += 1
	layer.middle.clear()
	var shoes := minf(low, minf(drawing.left.y, drawing.right.y) - SHOE * _tall)
	for row in LEG_ROWS:
		var cut := maxi(row - 1, 0) * 3
		var up := drawing.cuts[cut + 2] - drawing.cuts[cut + 1]
		var down := drawing.cuts[row * 3 + 2] - drawing.cuts[row * 3 + 1]
		if maxf(up, down) < 1.0 and (drawing.cuts[row * 3] > shoes or up == 0.0 or down == 0.0):
			continue
		layer.middle.append(row)
		_middle_uvs(layer, MIDDLE + row * 4, row * COLUMNS + 1, up)
		_middle_uvs(layer, MIDDLE + row * 4 + 2, (row + 1) * COLUMNS + 1, down)


## Desenho do meio numa linha. Onde as pernas se encostam (`wide` < 1), a frestinha que abre entre elas repete um ponto
## só, o do contorno.
func _middle_uvs(layer: Layer, to: int, from: int, wide: float) -> void:
	var one := layer.uvs[from]
	var two := layer.uvs[from + 1]
	layer.uvs[to] = one if wide >= 1.0 else (one + two) * 0.5
	layer.uvs[to + 1] = two if wide >= 1.0 else (one + two) * 0.5


## Ordem do desenho: o meio (a calça inteira e, até o tornozelo, a frestinha entre as pernas), a perna de trás e a da
## frente. Não há meio entre os dois tênis (viraria um borrão) nem no vão (largura zero nos dados).
func _order_legs(layer: Layer) -> void:
	layer.indices.clear()
	for row in layer.middle:
		_add_quad(layer.indices, MIDDLE + row * 4, 2)
	for column: int in ([0, 2] if layer.right_over else [2, 0]):
		for row in ROWS - 1:
			_add_quad(layer.indices, row * COLUMNS + column, COLUMNS)


## Dois triângulos entre os vértices `n`, `n + 1` e os da linha de baixo.
static func _add_quad(indices: PackedInt32Array, n: int, columns: int) -> void:
	indices.append_array([n, n + 1, n + columns + 1, n, n + columns + 1, n + columns])


func _draw() -> void:
	if _texture == null:
		return
	IsoFigure.draw_shadow(self, _shadow_size, _units, _hop, _raised)
	if _fade >= 0.0:
		_draw_layer(_before)
	_draw_layer(_now)


func _draw_layer(layer: Layer) -> void:
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),
		layer.indices if layer.kind == Kind.VIEW else _quads,
		layer.points, layer.colors, layer.uvs, PackedInt32Array(), PackedFloat32Array(), _texture.get_rid())
