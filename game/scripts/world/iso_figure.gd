class_name IsoFigure
extends Node2D
## Boneco ilustrado das salas: peças rígidas (corpo, cabeça, orelhas, rabo, braços) e tiras que dobram (pernas),
## numa única malha desenhada de um atlas. Origem nos pés. Parado é o desenho original; o movimento sai de conta.
## Arte e dados gerados por tools/iso_figuras_art.py; ver docs/plans/isometrico/02_BONECOS.md.

const DATA_PATH := "res://data/iso_figures.json"
const STANCE_RATIO := 0.58
const DEFAULT_SQUASH := 0.58
const FLIP_SECONDS := 0.14
const POSE_SECONDS := 0.18
const BLINK_SECONDS := 0.12
const ROWS := 6
## Pose que o corpo não tem -> a mais parecida que ele tem.
const FALLBACKS := {"sit_back": "sit", "belly": "lie", "lie": "sit", "sleep": "lie", "sniff": "crouch",
	"crouch": "sniff", "wave": "sit"}

enum Kind { BODY, HEAD, EAR, TAIL, LEG, ARM, BLINK, PART }

static var _data: Dictionary = {}

## Fração da vertical que o chão achata na tela.
var floor_squash := DEFAULT_SQUASH
## Se o boneco avança sozinho no `_process` (os testes e as capturas com `delta` fixo desligam).
var auto_advance := true

var body_name := ""
var _info: Dictionary = {}
var _texture: Texture2D
var _meshes: Dictionary = {}  # "walk:se" / "pose:sit" -> malha
var _units := 64.0
var _scale := 0.25  # unidades de sala por pixel do atlas
# Medidas da altura atual (calculadas uma vez, usadas a cada quadro).
var _stride := 30.0
var _lift_len := 4.0
var _bob_len := 1.5

var _rng := RandomNumberGenerator.new()
var _time := 0.0
# Pedido (o que o dono quer) e exibido (depois do aperto da troca).
var _want_pose := ""
var _want_view := "se"
var _want_sign := 1.0
var _pose := ""
var _view := "se"
var _sign := 1.0
var _swap_time := -1.0
var _swap_length := FLIP_SECONDS
var _swap_done := true
var _swap_is_pose := false

var _heading := Vector2(0.0, 1.0)
var _travelled := 0.0
var _ratio := 0.0

var _blink_in := 3.0
var _blink_left := 0.0
var _tilt_in := 8.0
var _tilt_time := 0.0
var _tilt_side := 1.0
var _burst_in := 4.0
var _burst_left := 0.0
var _reaction := ""
var _reaction_time := 0.0

var _mesh: FigureMesh
var _shadow_size := Vector2(48, 14)
var _lift_now := 0.0
var _raised := 0.0  # `set_lift`: corpo no ar, sombra no chão
var _skull_now := Vector2.ZERO
## Medidas da cabeça por corpo e estado (lidas do atlas uma vez).
static var _heads: Dictionary = {}
var _top_now := Vector2.ZERO

static var _shadow: Texture2D


## Uma peça já preparada para a conta de cada quadro.
class Piece:
	var kind := Kind.PART
	var name := ""
	var first := 0
	var at := Vector2.ZERO
	var size := Vector2.ZERO
	var pivot := Vector2.ZERO
	var phase := 0.0
	var under := false
	var floppy := false
	var left := false
	var rows := PackedFloat32Array()
	var weights := PackedFloat32Array()


## Malha de um estado (vista em pé ou pose): vetores reaproveitados a cada quadro.
class FigureMesh:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var parts: Array[Piece] = []
	var head_index := -1
	## Centro da cabeça (x), topo das orelhas e topo do crânio entre elas, em pixels do desenho.
	var head_x := 0.0
	var head_y := 0.0
	var skull_y := 0.0
	var height_top := 0.0
	var mirrored := false


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func has_body(body: String) -> bool:
	return data().get("bodies", {}).has(body)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	if auto_advance and is_visible_in_tree():
		advance(delta)


## Carrega o atlas do corpo (só o em uso) e prepara as malhas.
func setup(body: String, seed_value: int = 0) -> void:
	if not has_body(body):
		push_error("IsoFigure: corpo sem dados: " + body)
		return
	body_name = body
	_info = data().bodies[body]
	_texture = load(_info.atlas)
	_meshes.clear()
	_rng.seed = seed_value if seed_value != 0 else hash(body) + get_instance_id()
	_blink_in = _rng.randf_range(2.2, 5.5)
	_tilt_in = _rng.randf_range(6.0, 12.0)
	_burst_in = _rng.randf_range(3.0, 7.0)
	set_height(float(_info.height))
	_want_pose = ""
	_pose = ""
	_swap_time = -1.0
	_rebuild()


## Altura do desenho parado em unidades de sala (passada e subida do pé acompanham).
func set_height(units: float) -> void:
	_units = units
	_scale = units / float(_info.get("height_px", 240))
	var grow := units / float(_info.height)
	_stride = float(_info.stride) * grow
	_lift_len = float(_info.lift) * grow
	_bob_len = float(_info.bob) * grow
	var wide := 0.36 if body_name == "lais" else 0.66
	_shadow_size = Vector2(units * wide, units * wide * 0.30)


func height() -> float:
	return _units


## Passada (no chão) na altura atual.
func stride() -> float:
	return _stride


func walk(facing: StringName, heading: Vector2, travelled: float, ratio: float) -> void:
	_heading = heading.normalized() if heading.length() > 0.001 else _heading
	_travelled = travelled
	_ratio = ratio
	_request("", facing)


func stand(facing: StringName) -> void:
	_ratio = 0.0
	_request("", facing)


func pose(pose_name: String, facing: StringName) -> void:
	_ratio = 0.0
	_request(resolve_pose(pose_name), facing)


## Nome da pose que este corpo realmente usa (com as trocas de `FALLBACKS`).
func resolve_pose(pose_name: String) -> String:
	var poses: Dictionary = _info.get("poses", {})
	var current := pose_name
	for i in 4:
		if poses.has(current):
			return current
		current = FALLBACKS.get(current, "sit")
	return "" if not poses.has("sit") else "sit"


func current_pose() -> String:
	return _want_pose


func react(kind: String) -> void:
	_reaction = kind
	_reaction_time = 0.0


## Levanta o corpo (pulinho, tropeço): a sombra fica no chão.
func set_lift(units: float) -> void:
	_raised = units


## Ponto acima da cabeça (centro dela, topo das orelhas; coordenadas locais), para balões e selos.
func head_top() -> Vector2:
	return _top_now


## Topo do crânio entre as orelhas, onde o chapéu encaixa.
func head_skull() -> Vector2:
	return _skull_now


func walk_factor() -> float:
	return smoothstep(0.0, 0.35, _ratio) if _want_pose == "" else 0.0


func _request(pose_name: String, facing: StringName) -> void:
	var text := String(facing)
	if text.length() != 2:
		text = "se"
	var view := "se" if text[0] == "s" else "ne"
	var side := 1.0 if text[1] == "e" else -1.0
	if pose_name != "":
		var item: Dictionary = _info.poses[pose_name]
		view = "se"
		if bool(item.get("mirror", false)):
			side = -side
	var changed_pose := pose_name != _want_pose
	if not changed_pose and view == _want_view and side == _want_sign:
		return
	_want_pose = pose_name
	_want_view = view
	_want_sign = side
	if Motion.reduced or _mesh == null:
		_apply_swap()
		_swap_time = -1.0
		return
	_swap_is_pose = changed_pose
	_swap_length = POSE_SECONDS if changed_pose else FLIP_SECONDS
	_swap_time = 0.0
	_swap_done = false


func _apply_swap() -> void:
	_pose = _want_pose
	_view = _want_view
	_sign = _want_sign
	_swap_done = true
	_mesh = _mesh_for(_pose, _view)


func _rebuild() -> void:
	_apply_swap()
	_build()
	queue_redraw()


func advance(delta: float) -> void:
	if _info.is_empty():
		return
	_time += delta
	_tick_idle(delta)
	if _reaction != "":
		_reaction_time += delta
		if _reaction_time > _reaction_length(_reaction):
			_reaction = ""
	if _swap_time >= 0.0:
		_swap_time += delta
		if not _swap_done and _swap_time >= _swap_length * 0.5:
			_apply_swap()
		if _swap_time >= _swap_length:
			_swap_time = -1.0
	_build()
	queue_redraw()


func _reaction_length(kind: String) -> float:
	match kind:
		"hop":
			return 0.45
		"shake":
			return 0.55
		"tilt":
			return 1.1
		"bark":
			return 0.7
		"dig":
			return 0.8
		_:
			return 1.3


func _tick_idle(delta: float) -> void:
	_blink_left = maxf(0.0, _blink_left - delta)
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_left = BLINK_SECONDS
		_blink_in = _rng.randf_range(2.2, 5.5)
	if Motion.reduced:
		return
	_tilt_time = maxf(0.0, _tilt_time - delta)
	_tilt_in -= delta
	if _tilt_in <= 0.0:
		_tilt_time = 1.4
		_tilt_side = 1.0 if _rng.randf() < 0.5 else -1.0
		_tilt_in = _rng.randf_range(7.0, 14.0)
	_burst_left = maxf(0.0, _burst_left - delta)
	_burst_in -= delta
	if _burst_in <= 0.0:
		_burst_left = 1.1
		_burst_in = _rng.randf_range(4.0, 9.0)


# --- Malha -------------------------------------------------------------------

func _mesh_for(pose_name: String, view: String) -> FigureMesh:
	var key := pose_name if pose_name != "" else "walk:" + view
	if _meshes.has(key):
		return _meshes[key]
	var item: Dictionary = _info.poses[pose_name] if pose_name != "" else _info.views[view]
	var mesh := FigureMesh.new()
	var size := _texture.get_size()
	var top := 0.0
	var vertex := 0
	for part: Dictionary in item.parts:
		var rect: Array = part.rect
		var at := Vector2(part.at[0], part.at[1])
		var box := Vector2(rect[2], rect[3])
		var kind := _kind_of(part.name)
		var entry := Piece.new()
		entry.kind = kind
		entry.name = part.name
		entry.first = vertex
		entry.at = at
		entry.size = box
		entry.phase = float(part.get("phase", 0.0))
		entry.under = bool(part.get("under", false))
		entry.floppy = bool(part.get("floppy", false))
		entry.left = String(part.name).ends_with("_l")
		if part.has("pivot"):
			entry.pivot = Vector2(part.pivot[0], part.pivot[1])
		var rows := PackedFloat32Array([at.y, at.y + box.y])
		if kind == Kind.LEG and part.has("top"):
			var high := clampf(float(part.top), at.y, at.y + box.y)
			var low := clampf(float(part.paw), high, at.y + box.y)
			rows = PackedFloat32Array([at.y, high, lerpf(high, low, 1.0 / 3.0), lerpf(high, low, 2.0 / 3.0), low,
				at.y + box.y])
			var weights := PackedFloat32Array()
			for y in rows:
				weights.append(smoothstep(0.0, 1.0, clampf((y - float(part.top)) / maxf(1.0,
					float(part.paw) - float(part.top)), 0.0, 1.0)))
			entry.weights = weights
		elif kind == Kind.LEG:
			entry.weights = PackedFloat32Array([0.0, 1.0])
		entry.rows = rows
		var u0 := float(rect[0]) / size.x
		var u1 := float(rect[0] + rect[2]) / size.x
		for i in rows.size():
			var v := (float(rect[1]) + rows[i] - at.y) / size.y
			mesh.uvs.append(Vector2(u0, v))
			mesh.uvs.append(Vector2(u1, v))
			mesh.points.append(Vector2.ZERO)
			mesh.points.append(Vector2.ZERO)
			mesh.colors.append(Color.WHITE)
			mesh.colors.append(Color.WHITE)
			if i > 0:
				var n := vertex + i * 2
				mesh.indices.append_array([n - 2, n - 1, n + 1, n - 2, n + 1, n])
		vertex += rows.size() * 2
		mesh.parts.append(entry)
		if kind == Kind.HEAD:
			mesh.head_index = mesh.parts.size() - 1
		if kind != Kind.BLINK:
			top = minf(top, at.y)
	mesh.height_top = top
	_measure_head(mesh, item, body_name + ":" + key)
	_meshes[key] = mesh
	return mesh


## Onde está a cabeça neste desenho. Com peça própria: entre os eixos das orelhas. Sem (poses inteiras): o meio do
## que está mais alto no corpo (as orelhas); o rabo é outra peça e nunca conta.
func _measure_head(mesh: FigureMesh, item: Dictionary, key: String) -> void:
	if not _heads.has(key):
		var parts := {}
		for part: Dictionary in item.parts:
			parts[str(part.name)] = part
		var main: Dictionary = parts.get("head", parts.get("body", item.parts[0]))
		var image := _texture.get_image()
		if image.is_compressed():
			image.decompress()
		var rect := Rect2i(int(main.rect[0]), int(main.rect[1]), int(main.rect[2]), int(main.rect[3]))
		var at := Vector2(main.at[0], main.at[1])
		var top := at.y
		var x := 0.0
		if parts.has("head"):
			x = at.x + rect.size.x / 2.0
			var ears: Array[float] = []
			for name: String in parts:
				if name.begins_with("ear"):
					top = minf(top, float(parts[name].at[1]))
					ears.append(float(parts[name].pivot[0]))
			if ears.size() == 2:
				x = (ears[0] + ears[1]) / 2.0
		else:
			var first := -1
			var sum := 0.0
			var count := 0
			for y in rect.size.y:
				if first >= 0 and y > first + rect.size.y / 5:
					break
				for i in range(0, rect.size.x, 2):
					if image.get_pixel(rect.position.x + i, rect.position.y + y).a > 0.5:
						if first < 0:
							first = y
						sum += i
						count += 1
			top = at.y + maxi(first, 0)
			x = at.x + (sum / count if count > 0 else rect.size.x / 2.0)
		# O meio do que aparece primeiro em cada coluna perto do centro (ponta de orelha não puxa a conta).
		var tops: Array[int] = []
		var column := int(x - at.x)
		for i in range(maxi(column - 14, 0), mini(column + 15, rect.size.x), 2):
			for y in rect.size.y:
				if image.get_pixel(rect.position.x + i, rect.position.y + y).a > 0.5:
					tops.append(y)
					break
		tops.sort()
		var skull: int = tops[tops.size() / 2] if not tops.is_empty() else rect.size.y
		_heads[key] = Vector3(x, top, at.y + skull if skull < rect.size.y else top)
	var found: Vector3 = _heads[key]
	mesh.head_x = found.x
	mesh.head_y = found.y
	mesh.skull_y = found.z


static func _kind_of(part_name: String) -> Kind:
	if part_name.begins_with("leg"):
		return Kind.LEG
	if part_name.begins_with("arm"):
		return Kind.ARM
	if part_name.begins_with("ear"):
		return Kind.EAR
	match part_name:
		"head":
			return Kind.HEAD
		"tail":
			return Kind.TAIL
		"blink":
			return Kind.BLINK
		"body":
			return Kind.BODY
	return Kind.PART


## Deslocamento do pé no chão da tela (unidades), `s` no ciclo; devolve (x, y, altura no ar 0..1).
func _foot(phase: float) -> Vector3:
	var s := fposmod(_travelled / _stride + phase, 1.0)
	var u := 0.0
	var air := 0.0
	if s < STANCE_RATIO:
		u = 0.5 - s / STANCE_RATIO
	else:
		var t := (s - STANCE_RATIO) / (1.0 - STANCE_RATIO)
		u = -0.5 + t * t * (3.0 - 2.0 * t)
		air = sin(PI * t)
	var length := _stride * STANCE_RATIO * u
	return Vector3(_heading.x * length, _heading.y * floor_squash * length, air)


## Quanto a pata está fora do lugar parado (unidades, coordenadas locais), já com a saída e a parada.
func foot_offset(leg: String) -> Vector2:
	var k := walk_factor()
	for entry: Piece in _mesh.parts:
		if entry.name == leg:
			var foot := _foot(entry.phase)
			return Vector2(foot.x, foot.y - foot.z * _lift_len) * k
	return Vector2.ZERO


## Fase do passo (0..1) da pata.
func leg_cycle(leg: String) -> float:
	for entry: Piece in _mesh.parts:
		if entry.name == leg:
			return fposmod(_travelled / stride() + entry.phase, 1.0)
	return 0.0


func leg_names() -> PackedStringArray:
	var names := PackedStringArray()
	for entry: Piece in _mesh.parts:
		if entry.kind == Kind.LEG and not entry.under:
			names.append(entry.name)
	return names


## Vértices da tira de uma perna (6 linhas x 2), para o teste.
func part_points(part_name: String) -> PackedVector2Array:
	var result := PackedVector2Array()
	for entry: Piece in _mesh.parts:
		if entry.name == part_name:
			for i in (entry.rows as PackedFloat32Array).size() * 2:
				result.append(_mesh.points[entry.first + i])
	return result


func _build() -> void:
	var mesh := _mesh
	var k := walk_factor()
	var lift_h := _lift_len
	var bob_h := _bob_len
	var phi := _travelled / _stride
	var forward := Vector2(_heading.x, _heading.y * floor_squash).normalized()
	var quiet := 0.0 if Motion.reduced else 1.0
	var idle := 1.0 - k
	var lais := body_name == "lais"
	var walking := _pose == ""

	# Respiração (corpo estica um tiquinho a partir dos pés).
	var period := 3.4 if _pose == "sleep" else 2.6
	var breath := 1.0 + (0.013 if _pose == "sleep" else 0.010) * sin(TAU * _time / period) * idle * quiet

	# Troca de lado (largura) ou de pose (altura).
	var width := 1.0
	var tall := 1.0
	if _swap_time >= 0.0:
		var half := _swap_length * 0.5
		if _swap_is_pose:
			if _swap_time < half:
				tall = lerpf(1.0, 0.88, _swap_time / half)
			else:
				var t := (_swap_time - half) / half
				tall = lerpf(0.88, 1.04, t * 2.0) if t < 0.5 else lerpf(1.04, 1.0, t * 2.0 - 1.0)
		else:
			width = lerpf(1.0, 0.25, _swap_time / half) if _swap_time < half \
				else lerpf(0.25, 1.0, (_swap_time - half) / half)

	# Reações.
	var hop := 0.0
	var shake_x := 0.0
	var wag_boost := 0.0
	var react_tilt := 0.0
	var pull := Vector2.ZERO  # cabeça (latido)
	var jolt := Vector2.ZERO  # tronco (latido e cavada)
	var bark := 0.0
	var dig := Vector2.ZERO
	if _reaction != "":
		var t := _reaction_time / _reaction_length(_reaction)
		match _reaction:
			"hop":
				hop = sin(PI * t) * _units * 0.18 * quiet
				tall *= 1.0 + 0.05 * sin(TAU * t) * quiet
			"shake":
				shake_x = sin(t * TAU * 4.0) * _units * 0.025 * (1.0 - t) * quiet
			"wag":
				wag_boost = sin(PI * t)
			"tilt":
				react_tilt = sin(PI * t) * deg_to_rad(9.0) * quiet
			"bark":
				# duas puxadinhas da cabeça para cima e para a frente, com um tranquinho no corpo
				bark = pow(sin(PI * fposmod(t * 2.0, 1.0)), 2.0) * quiet
				# curtas: a cabeça é uma peça recortada e não pode descolar do peito
				pull = Vector2(_sign * 0.016, -0.014) * _units * bark
				jolt = Vector2(_sign * 0.004, -0.012) * _units * bark
				react_tilt = -_sign * deg_to_rad(4.5) * bark
			"dig":
				# inclinado na frente, tremendo no ritmo de patinhas rápidas
				var ease := sin(PI * t)
				ease = minf(1.0, ease * 2.0) * quiet
				var beat := sin(_reaction_time * TAU * 9.0)
				dig = (Vector2(_sign * 0.035, 0.014) + Vector2(_sign * beat * 0.012, absf(beat) * 0.01)) * _units * ease
				jolt = dig
				pull = dig * 0.5

	var sx := _sign * width * _scale
	var sy := tall * _scale
	var move := Vector2(shake_x, -hop - _raised)

	# Corpo sobe duas vezes por ciclo; a cabeça segue com atraso.
	var bob := -bob_h * (0.5 - 0.5 * cos(2.0 * TAU * phi)) * k
	var head_bob := -bob_h * (0.5 - 0.5 * cos(2.0 * TAU * (phi - 0.1))) * k
	var trunk := Vector2(0.0, bob) + jolt
	var body_angle := 0.0
	if _pose == "belly":
		body_angle = sin(TAU * _time / 1.8) * deg_to_rad(2.5) * quiet
	elif lais and walking:
		body_angle = clampf(_heading.x * 2.0, -1.0, 1.0) * deg_to_rad(1.0) * k

	# Cabeça: inclina no passo, parado de vez em quando, ou farejando.
	var head_angle := sin(2.0 * TAU * (phi - 0.1)) * deg_to_rad(1.6) * k * _sign
	if _tilt_time > 0.0 and k < 0.2 and walking:
		head_angle += sin(PI * (1.4 - _tilt_time) / 1.4) * deg_to_rad(6.0) * _tilt_side * idle
	head_angle += react_tilt
	var head_move := Vector2(0.0, head_bob) + jolt + pull
	if _pose == "sniff":
		head_move.y += sin(TAU * _time * 1.5) * 2.0 * (_units / float(_info.height)) * quiet

	# Rabo.
	var tail_angle := sin(TAU * _time * 2.2) * deg_to_rad(9.0) * k
	var rest_wag := sin(TAU * _time * 0.8) * deg_to_rad(4.0)
	if _burst_left > 0.0:
		rest_wag = sin(TAU * _time * 3.2) * deg_to_rad(9.0) * sin(PI * _burst_left / 1.1)
	if _pose == "sleep":
		rest_wag = 0.0
	tail_angle += rest_wag * idle * quiet + sin(TAU * _time * 4.0) * deg_to_rad(12.0) * wag_boost * quiet

	var blinking := _blink_left > 0.0 and _pose == ""
	var head_pivot := Vector2.ZERO
	if mesh.head_index >= 0:
		var head: Piece = mesh.parts[mesh.head_index]
		head_pivot = head.pivot
	var head_shift := head_move + Vector2(0.0, head_pivot.y * sy * (breath - 1.0))

	for entry: Piece in mesh.parts:
		var first: int = entry.first
		var at: Vector2 = entry.at
		var box: Vector2 = entry.size
		match entry.kind:
			Kind.LEG:
				_leg(mesh, entry, sx, sy, move + Vector2(0.0, bob + jolt.y), bob + jolt.y, lift_h, forward, k)  # o alto da perna segue o tranco
			Kind.HEAD:
				_quad(mesh, first, at, box, sx, sy, entry.pivot, head_angle, move + head_shift)
			Kind.BLINK:
				if blinking and mesh.head_index >= 0:
					_quad(mesh, first, at, box, sx, sy, head_pivot, head_angle, move + head_shift)
				else:
					_collapse(mesh, first)
			Kind.EAR:
				var amount := deg_to_rad(7.0 if entry.floppy else 2.5)
				var swing := sin(2.0 * TAU * (phi - 0.25)) * amount * k
				swing += sin(TAU * _time / 3.1) * amount * 0.15 * idle * quiet
				swing += bark * deg_to_rad(10.0)
				_quad_child(mesh, first, at, box, sx, sy, entry.pivot, swing * (1.0 if entry.left else -1.0) * _sign,
					head_pivot, head_angle, move + head_shift)
			Kind.TAIL:
				_quad(mesh, first, at, box, sx, sy * breath, entry.pivot, tail_angle * _sign, move + trunk)
			Kind.ARM:
				# braço ao contrário das pernas
				var foot := _foot(entry.phase)  # a fase do braço já é a oposta à da perna do mesmo lado
				var reach := _stride * STANCE_RATIO
				var forward_amount := 0.0
				if reach > 0.001:
					forward_amount = (foot.x * _heading.x + foot.y / floor_squash * _heading.y) / (reach * 0.5)
				var dir_x := _heading.x if absf(_heading.x) > 0.35 else (0.35 if _heading.x >= 0.0 else -0.35)
				var arm := forward_amount * deg_to_rad(16.0) * clampf(-dir_x * 1.6, -1.0, 1.0) * k
				arm += sin(TAU * _time / period) * deg_to_rad(0.8) * idle * quiet * _sign
				var shoulder: Vector2 = entry.pivot
				_quad(mesh, first, at, box, sx, sy, shoulder, arm,
					move + trunk + Vector2(0.0, shoulder.y * sy * (breath - 1.0)))
			_:
				_quad(mesh, first, at, box, sx, sy * breath, Vector2.ZERO, body_angle, move + trunk)

	_lift_now = hop
	if mesh.head_index >= 0:
		var angle := Transform2D(head_angle, Vector2.ZERO)
		var base := Vector2(head_pivot.x * sx, head_pivot.y * sy)
		_top_now = angle * (Vector2(mesh.head_x * sx, mesh.head_y * sy) - base) + base + move + head_shift
		_skull_now = angle * (Vector2(mesh.head_x * sx, mesh.skull_y * sy) - base) + base + move + head_shift
	else:
		_top_now = Vector2(mesh.head_x * sx, mesh.head_y * sy * breath) + move + trunk
		_skull_now = Vector2(mesh.head_x * sx, mesh.skull_y * sy * breath) + move + trunk


## Perna: a linha de cima fica presa ao corpo, do pé para baixo vai inteira, no meio dobra.
func _leg(mesh: FigureMesh, entry: Piece, sx: float, sy: float, move: Vector2, bob: float, lift_h: float,
		forward: Vector2, k: float) -> void:
	var rows: PackedFloat32Array = entry.rows
	var weights: PackedFloat32Array = entry.weights
	var at: Vector2 = entry.at
	var box: Vector2 = entry.size
	var foot := _foot(entry.phase)
	var offset := Vector2(foot.x, foot.y - foot.z * lift_h) * k
	var knee := forward.x * foot.z * lift_h * (0.45 if body_name == "lais" else 0.3) * k
	var first: int = entry.first
	var x0 := at.x * sx
	var x1 := (at.x + box.x) * sx
	if entry.under:
		var alpha := k
		if absf(mesh.colors[first].a - alpha) > 0.002:
			for i in rows.size() * 2:
				mesh.colors[first + i] = Color(1.0, 1.0, 1.0, alpha)
	for i in rows.size():
		var w := weights[i]
		var y := rows[i] * sy
		var shift := Vector2(move.x, move.y - bob) + Vector2(0.0, bob * (1.0 - w)) + offset * w
		shift.x += knee * 4.0 * w * (1.0 - w)
		mesh.points[first + i * 2] = Vector2(x0, y) + shift
		mesh.points[first + i * 2 + 1] = Vector2(x1, y) + shift


static func _quad(mesh: FigureMesh, first: int, at: Vector2, box: Vector2, sx: float, sy: float, pivot: Vector2,
		angle: float, move: Vector2) -> void:
	var p := Vector2(pivot.x * sx, pivot.y * sy)
	var c := cos(angle)
	var s := sin(angle)
	for i in 4:
		var x := (at.x + (box.x if i % 2 == 1 else 0.0)) * sx - p.x
		var y := (at.y + (box.y if i > 1 else 0.0)) * sy - p.y
		mesh.points[first + i] = Vector2(x * c - y * s, x * s + y * c) + p + move


## Orelha: gira no próprio eixo e depois acompanha a cabeça.
static func _quad_child(mesh: FigureMesh, first: int, at: Vector2, box: Vector2, sx: float, sy: float, pivot: Vector2,
		angle: float, parent_pivot: Vector2, parent_angle: float, move: Vector2) -> void:
	var own := Vector2(pivot.x * sx, pivot.y * sy)
	var base := Vector2(parent_pivot.x * sx, parent_pivot.y * sy)
	var c := cos(angle)
	var s := sin(angle)
	var pc := cos(parent_angle)
	var ps := sin(parent_angle)
	for i in 4:
		var x := (at.x + (box.x if i % 2 == 1 else 0.0)) * sx - own.x
		var y := (at.y + (box.y if i > 1 else 0.0)) * sy - own.y
		var v := Vector2(x * c - y * s, x * s + y * c) + own - base
		mesh.points[first + i] = Vector2(v.x * pc - v.y * ps, v.x * ps + v.y * pc) + base + move


static func _collapse(mesh: FigureMesh, first: int) -> void:
	for i in 4:
		mesh.points[first + i] = Vector2.ZERO


# --- Desenho -----------------------------------------------------------------

## Sombra no chão: encolhe no pulo; levantado por `set_lift`, encolhe até 15% e clareia um pouco.
static func draw_shadow(item: CanvasItem, size: Vector2, units: float, hop: float, raised: float) -> void:
	var high := clampf(raised / maxf(units * 0.2, 1.0), 0.0, 1.0)
	var shrink := (1.0 - clampf(hop / maxf(units, 1.0), 0.0, 0.5)) * (1.0 - 0.15 * high)
	var scaled := size * shrink
	item.draw_texture_rect(_shadow_texture(), Rect2(-scaled * 0.5 + Vector2(0.0, -scaled.y * 0.1), scaled), false,
		Color(1.0, 1.0, 1.0, 1.0 - 0.3 * high))


static func _shadow_texture() -> Texture2D:
	if _shadow == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color(0.2, 0.1, 0.02, 0.42), Color(0.2, 0.1, 0.02, 0.24),
			Color(0.2, 0.1, 0.02, 0.0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 64
		texture.height = 64
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_shadow = texture
	return _shadow


func _draw() -> void:
	if _mesh == null:
		return
	draw_shadow(self, _shadow_size, _units, _lift_now, _raised)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _mesh.indices, _mesh.points, _mesh.colors,
		_mesh.uvs, PackedInt32Array(), PackedFloat32Array(), _texture.get_rid())
