extends Node2D
## Mundo da corrida do quintal: só desenha a `YardRun.Run`, com interpolação entre os passos de 1/60.
## O nó fica em escala `largura/360`; aqui dentro tudo é em px de uma tela de 360. O motor fala em `u`, e 1 u = 1 px na
## distância do Tiro. Câmera baixa atrás dele: um ponto a `z` da câmera aparece com escala `Z0 / z`. O chão é um desenho só,
## visto de cima e deitado por shader (mesma conta); o resto são figuras em pé, desenhadas de trás para a frente.
## O Tiro só muda de desenho; nunca é esticado, achatado nem inclinado.

const DIR := "res://assets/sprites/ui/yard/run/"
const ART := "res://data/yard_run_art.json"
const YARD := "res://assets/sprites/ui/yard/"
const COURSE := "res://assets/sprites/ui/leash/course/"
const GROUND_SHADER := "res://assets/shaders/yard_run_ground.gdshader"

const Z0 := 520.0          ## distância da câmera ao Tiro
const FAR := 3900.0        ## até onde se vê as coisas (da câmera)
const FADE := 900.0        ## entram sumidas ao longe
const CAM := 0.55          ## quanto a câmera acompanha o Tiro de lado
const STRIDE := 250.0      ## distância de um ciclo de galope
const STRIP := 95.0        ## comprimento de um fardo
const SEE := 0.34          ## altura do horizonte na tela
const GOOD_PX := 46.0

## Peças que não moram na pasta da corrida: arquivo e tamanho (u).
const EXTRA := {
	"carrot": [YARD + "treat_carrot.png", 44.0], "biscuit": [YARD + "treat_bone.png", 48.0], "bone": [COURSE + "bone.png", 58.0],
	"magnet": [YARD + "rain/magnet.png", 56.0], "balloons": [COURSE + "balloons.png", 96.0],
	"letter_0": [YARD + "letter_t.png", 54.0], "letter_1": [YARD + "letter_i.png", 54.0],
	"letter_2": [YARD + "letter_r.png", 54.0], "letter_3": [YARD + "letter_o.png", 54.0],
	"arch": [YARD + "arch.png", 690.0], "bunting": [COURSE + "bunting.png", 190.0],
	"spark": [YARD + "rain/spark.png", 30.0], "dust": [YARD + "dust.png", 34.0], "star": [YARD + "star.png", 30.0],
	"bubble": [DIR + "bubble.png", 64.0], "turbo": [DIR + "turbo.png", 60.0], "double": [DIR + "double.png", 60.0],
	"tramp": [YARD + "ball/tramp.png", 104.0], "tramp_down": [YARD + "ball/tramp_down.png", 104.0], "tramp_up": [YARD + "ball/tramp_up.png", 104.0],
	"fall_0": [DIR + "fall_0.png", 20.0], "fall_1": [DIR + "fall_1.png", 20.0],
	"heart": [YARD + "heart.png", 30.0], "feathers": [YARD + "ball/feathers.png", 60.0],
	"leaf_0": [YARD + "rain/leaf_0.png", 18.0], "leaf_1": [YARD + "rain/leaf_1.png", 18.0], "leaf_2": [YARD + "rain/leaf_2.png", 18.0],
	"crumb": [YARD + "rain/crumb.png", 12.0], "splash": [COURSE + "splash.png", 90.0],
	"hen_0": [YARD + "ball/hen_walk_0.png", 74.0], "hen_1": [YARD + "ball/hen_walk_1.png", 74.0],
	"hen_2": [YARD + "ball/hen_walk_2.png", 74.0], "hen_3": [YARD + "ball/hen_walk_3.png", 74.0],
	"hen_4": [YARD + "ball/hen_walk_4.png", 74.0], "hen_5": [YARD + "ball/hen_walk_5.png", 74.0]}
const BIRD_UP := 48.0      ## a gralha voa na altura da cabeça dele
const EDGE := 174.0        ## onde corre a cerca, dos dois lados da estrada
const EDGE_STEP := 80.0
const ROW_STEP := 74.0     ## distância entre duas fileiras da plantação
const ROW_FROM := 184.0    ## a plantação começa aqui, da cerca para fora
const ROW_SEE := 2300.0
## Cada canto do caminho tem a sua corrida. `back` = o fundo; `grass` (alfa = quanto muda) e `road` = a cor do chão;
## `haze` = a cor em que o campo se junta ao fundo; `sky`, `land` e `prop` = o tom do céu, da beira e dos obstáculos
## (o Tiro e os petiscos ficam sempre claros); `glow` = o que acende; `air` = o que anda no ar.
## `places` muda ao longo da partida: `edge` = a cerca corrida; `rows` = o que está plantado à esquerda e à direita ("" = pasto);
## `near` = rente à cerca; `deep` = logo atrás; `far` = o fundo.
const THEMES := {
	"garden": {"back": "back", "grass": Color(0, 0, 0, 0), "road": Color.WHITE, "haze": Color(0.60, 0.64, 0.30),
		"sky": Color.WHITE, "land": Color.WHITE, "prop": Color.WHITE, "places": [
		{"until": 0.40, "edge": "picket", "rows": ["", "tulip"], "near": ["bush", "hive", "sign", "bush"], "deep": ["apple", "poplar", "oak"],
			"far": ["house", "oak", "sheep", "poplar"]},
		{"until": 0.75, "edge": "picket", "rows": ["cabbage", "tulip"], "near": ["sunflower", "bush", "hive"], "deep": ["scare", "apple", "glass"],
			"far": ["house", "poplar", "oak"]},
		{"until": 9.0, "edge": "picket", "rows": ["tulip", ""], "near": ["sunflower", "bush"], "deep": ["poplar", "orange", "sheep"],
			"far": ["silo", "house", "oak", "mill"]}]},
	"river": {"back": "back_rio", "grass": Color(0.40, 0.58, 0.22, 0.55), "road": Color(1.0, 0.99, 0.94), "haze": Color(0.50, 0.57, 0.24),
		"sky": Color.WHITE, "land": Color(0.97, 1.0, 0.98), "prop": Color.WHITE, "places": [
		{"until": 0.45, "edge": "rail", "rows": ["", ""], "near": ["reeds", "rocks", "reeds", "bush"], "deep": ["willow", "boat", "willow"],
			"far": ["willow", "oak", "mill", "poplar"]},
		{"until": 9.0, "edge": "rail", "rows": ["", "tulip"], "near": ["rocks", "reeds", "reeds"], "deep": ["boat", "willow", "cow"],
			"far": ["mill", "willow", "house", "oak"]}]},
	"orchard": {"back": "back", "grass": Color(0.62, 0.56, 0.17, 0.5), "road": Color(1.0, 0.95, 0.86), "haze": Color(0.63, 0.60, 0.27),
		"sky": Color(1.0, 0.91, 0.78), "land": Color(1.0, 0.95, 0.86), "prop": Color(1.0, 0.97, 0.92), "places": [
		{"until": 0.45, "edge": "rail", "rows": ["wheat", "cabbage"], "near": ["pumpkins", "sunflower", "hive"], "deep": ["orange", "scare", "apple"],
			"far": ["tractor", "orange", "apple", "silo"]},
		{"until": 9.0, "edge": "rail", "rows": ["", "wheat"], "near": ["hive", "pumpkins", "bush"], "deep": ["apple", "orange", "tractor", "hay"],
			"far": ["silo", "apple", "mill", "orange", "hay"]}]},
	"autumn": {"back": "back_outono", "grass": Color(0.76, 0.58, 0.17, 0.85), "road": Color(1.0, 0.92, 0.80), "haze": Color(0.68, 0.48, 0.14),
		"sky": Color.WHITE, "land": Color(1.0, 0.95, 0.86), "prop": Color(1.0, 0.97, 0.92), "air": "leaves", "places": [
		{"until": 0.50, "edge": "rail", "rows": ["", ""], "near": ["leaves", "mushrooms", "pumpkins"], "deep": ["maple", "maple_red", "stump"],
			"far": ["maple_red", "pine", "maple", "house"]},
		{"until": 9.0, "edge": "rail", "rows": ["wheat", ""], "near": ["mushrooms", "stump", "leaves", "pumpkins"], "deep": ["maple_red", "hay", "maple"],
			"far": ["pine", "maple", "mill", "maple_red"]}]},
	"night": {"back": "back_noite", "grass": Color(0.09, 0.30, 0.27, 0.92), "road": Color(0.62, 0.65, 0.84), "haze": Color(0.07, 0.25, 0.31),
		"sky": Color.WHITE, "land": Color(0.52, 0.60, 0.82), "prop": Color(0.80, 0.82, 0.96), "air": "fireflies",
		"glow": {"lantern": [Vector2(0.24, 0.55), 190.0], "stall": [Vector2(0.0, 0.34), 260.0]}, "places": [
		{"until": 0.50, "edge": "picket", "rows": ["", ""], "near": ["lantern", "stump", "lantern", "mushrooms"], "deep": ["stall", "pine", "oak"],
			"far": ["pine", "oak", "stall", "pine"]},
		{"until": 9.0, "edge": "picket", "rows": ["", "tulip"], "near": ["lantern", "bush", "lantern", "rocks"], "deep": ["pine", "stall", "willow"],
			"far": ["pine", "house", "pine", "stall"]}]}}

## O canto desta partida (chave de THEMES). Diga antes de `warm_steps`: só os desenhos dele são carregados.
var place := "garden"
var _look: Dictionary = THEMES.garden
var run: YardRun.Run
var extra := 0.0
var reduced := false
var time := 0.0
var finished := false
## Para onde voam os petiscos pegos (px de uma tela de 360).
var score_point := Vector2(300, 70)
## Camada onde a tela põe as frases.
var signs: Control

var _dog := DogPoses.new("run")
var _art: Dictionary = {}
var _tex: Dictionary = {}
var _dims: Dictionary = {}
var _soft: Texture2D
var _font: Font = load("res://assets/fonts/font_wood.tres")
var _sky: Sprite2D
var _ground: ColorRect
var _ground_mat: ShaderMaterial
var _back: Node2D          ## coisas atrás e na frente do Tiro, num desenho só
var _fx: Node2D
var _sides: Array[Dictionary] = []
var _side_at := 0
var _bale_at := 0
var _arch_d := 0.0
var _hy := 265.0
var _py := 577.0
var _prev := {"dist": 0.0, "x": 0.0, "y": 0.0}
var _dist := 0.0
var _x := 0.0
var _y := 0.0
var _cam := 0.0
var _curve := 0.0
var _phase := 0.0
var _turn := 0.0
var _turn_side := 1
var _trip := 0.0
var _end_time := 0.0
var _shake := 0.0
var _nudge := 0.0
var _land := 0.0
var _dust_wait := 0.0
var _wide: Dictionary = {}       ## id -> desenho de ponta a ponta ("" = já está dentro dele)
var _knocks: Dictionary = {}     ## id -> {t, side}
var _bits: Array[Dictionary] = []
var _flights: Array[Dictionary] = []
var _pops: Array[Dictionary] = []
var _order := PackedInt64Array()
var _list: Array[Array] = []


func setup(match_run: YardRun.Run, more: float) -> void:
	run = match_run
	dress(str(run.cfg.get("theme", "garden")))
	set_extra(more)
	_place_sides()
	_join_things()
	var v := float(run._base) * (1.0 + float(run.d.match.ramp))
	_arch_d = run.total + v * 1.02
	_prev = {"dist": run.dist, "x": run.x, "y": run.y}
	_apply_look()


## A mesma coisa nas três pistas vira uma peça só, da largura da estrada.
func _join_things() -> void:
	_wide.clear()
	var rows: Dictionary = {}
	for thing: Dictionary in run.things:
		var key := "%s:%d" % [thing.kind, int(float(thing.d))]
		rows[key] = rows.get(key, []) + [thing]
	for key: String in rows:
		var row: Array = rows[key]
		var id := str(row[0].kind) + "_wide"
		if row.size() == 3 and _art.has(id):
			for thing: Dictionary in row:
				_wide[int(thing.id)] = id if int(thing.lane) == 0 else ""


func set_extra(more: float) -> void:
	extra = more
	_hy = (780.0 + extra) * SEE
	_py = 577.0 + extra * 0.86
	if _ground != null:
		_lay_ground()


func dress(theme: String) -> void:
	place = theme if THEMES.has(theme) else "garden"
	_look = THEMES[place]


## Peças da beira que só outros cantos usam.
func _away() -> Dictionary:
	var out: Dictionary = {}
	for other: String in THEMES:
		for spot_list: Dictionary in THEMES[other].places:
			for id: String in spot_list.near + spot_list.deep + spot_list.far + spot_list.rows + [spot_list.edge]:
				out[id] = true
	for here: Dictionary in _look.places:
		for id: String in here.near + here.deep + here.far + here.rows + [here.edge]:
			out.erase(id)
	out.erase("scare")   # também é obstáculo
	return out


## Desenhos que entram pela capa, um por vez.
func warm_steps() -> Array[Callable]:
	var out: Array[Callable] = []
	_art = JSON.parse_string(FileAccess.get_file_as_string(ART)).images
	var away := _away()
	for id: String in _art:
		if not away.has(id):
			out.append(_bring.bind(id))
	out.append(_bring.bind(str(_look.back)))
	for id: String in EXTRA:
		out.append(_bring.bind(id))
	for i in _dog.names().size():
		out.append(func() -> void: _dog.warm())
	out.append(build)
	return out


func _bring(id: String) -> void:
	tex(id)


func tex(id: String) -> Texture2D:
	if not _tex.has(id):
		_tex[id] = load(str(EXTRA[id][0]) if EXTRA.has(id) else DIR + id + ".png")
	return _tex[id]


## Tamanho de uma peça em u.
func dims(id: String) -> Vector2:
	if _dims.has(id):
		return _dims[id]
	var out := Vector2(100, 100)
	if EXTRA.has(id):
		var own := tex(id).get_size()
		out = Vector2(own.x, own.y) * (float(EXTRA[id][1]) / maxf(own.x, own.y))
	elif _art.has(id):
		out = Vector2(float(_art[id].w), float(_art[id].h))
	_dims[id] = out
	return out


## Monta os nós (uma vez; as partidas seguintes só trocam a `run`).
func build() -> void:
	if _ground != null:
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_soft = _make_soft()
	_sky = Sprite2D.new()
	_sky.texture = tex(str(_look.back))
	_sky.centered = false
	add_child(_sky)
	_ground = ColorRect.new()
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load(GROUND_SHADER)
	_ground_mat.set_shader_parameter("ground", tex("ground"))
	_ground_mat.set_shader_parameter("z0", Z0)
	_ground.material = _ground_mat
	add_child(_ground)
	_back = Node2D.new()
	_back.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_back.draw.connect(_draw_world)
	add_child(_back)
	_fx = Node2D.new()
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	signs = Control.new()
	signs.name = "Signs"
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(signs)
	_lay_ground()


func _lay_ground() -> void:
	var tall := 780.0 + extra
	_ground.position = Vector2(-20, _hy)
	_ground.size = Vector2(400, tall - _hy + 24.0)
	_ground_mat.set_shader_parameter("area", _ground.size)
	_ground_mat.set_shader_parameter("depth", _py - _hy)
	var k := (_hy + 10.0) / (0.80 * 630.0)
	_sky.scale = Vector2(k, k)


func _make_soft() -> Texture2D:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.20, 0.13, 0.05, 1.0))
	ramp.set_color(1, Color(0.20, 0.13, 0.05, 0.0))
	ramp.add_point(0.55, Color(0.20, 0.13, 0.05, 0.75))
	var out := GradientTexture2D.new()
	out.gradient = ramp
	out.fill = GradientTexture2D.FILL_RADIAL
	out.fill_from = Vector2(0.5, 0.5)
	out.fill_to = Vector2(1.0, 0.5)
	out.width = 96
	out.height = 96
	return out


func _apply_look() -> void:
	_sky.texture = tex(str(_look.back))
	_sky.modulate = _look.sky
	for key: String in ["grass", "road", "haze"]:
		_ground_mat.set_shader_parameter(key, _look[key])


## A fazenda na beira da estrada: quintal, horta, pomar e a chegada.
func _place_sides() -> void:
	_sides.clear()
	_side_at = 0
	_bale_at = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("beira:%d" % int(run.plan.get("seed", 0)))
	var last := run.total + FAR
	for side: int in [-1, 1]:
		_scatter("near", side, 120.0 if side < 0 else 260.0, last, [430.0, 700.0], [16.0, 34.0], rng)
		_scatter("deep", side, 420.0 if side > 0 else 130.0, last, [460.0, 640.0], [150.0, 260.0], rng)
		_scatter("far", side, 300.0 if side > 0 else 700.0, last, [520.0, 760.0], [520.0, 1000.0], rng)
	_sides.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)


## Espalha uma lista da beira: `step` = distância entre duas coisas, `gap` = quanto fora da cerca.
func _scatter(list: String, side: int, d: float, last: float, step: Array, gap: Array, rng: RandomNumberGenerator) -> void:
	var i := rng.randi() % 3
	while d < last:
		var ids: Array = _place(d)[list]
		_side(str(ids[i % ids.size()]), side, EDGE + rng.randf_range(gap[0], gap[1]), d)
		i += 1
		d += rng.randf_range(step[0], step[1])


func _place(d: float) -> Dictionary:
	for here: Dictionary in _look.places:
		if d / run.total < float(here.until):
			return here
	return _look.places[-1]


func _side(id: String, side: int, gap: float, d: float, k: float = 1.0) -> void:
	_sides.append({"id": id, "x": side * (gap + dims(id).x * 0.5 * k), "d": d, "k": k, "flip": side < 0 and id not in ["sign"]})


# --- Movimento ---------------------------------------------------------------

## Guarda o passo antes do próximo, para o desenho correr liso entre os dois.
func snapshot() -> void:
	_prev.dist = run.dist
	_prev.x = run.x
	_prev.y = run.y


func render(alpha: float, delta: float) -> void:
	time += delta
	_dist = lerpf(float(_prev.dist), run.dist, alpha)
	_x = lerpf(float(_prev.x), run.x, alpha)
	_y = lerpf(float(_prev.y), run.y, alpha)
	_cam = _x * CAM
	_curve = 0.0 if reduced else 62.0 * sin(_dist / 2900.0) * clampf(_dist / 900.0, 0.0, 1.0)
	_turn = maxf(0.0, _turn - delta)
	_trip = maxf(0.0, _trip - delta)
	_land = maxf(0.0, _land - delta)
	_nudge = move_toward(_nudge, 0.0, delta * 60.0)
	_shake = maxf(0.0, _shake - delta)
	if run.phase != "run":
		_end_time += delta
	_phase = fposmod(_phase + run.speed() * delta / STRIDE * 8.5, 17.0) if delta > 0.0 and not run.done else _phase
	for id: int in _knocks.keys():
		_knocks[id].t += delta
	_ground_mat.set_shader_parameter("travel", fposmod(_dist - Z0, 611.0))
	_ground_mat.set_shader_parameter("cam", _cam)
	_ground_mat.set_shader_parameter("curve", _curve)
	var k := _sky.scale.x
	_sky.position = Vector2(180.0 - 720.0 * k - _cam * 0.10 + _curve * 0.75, _hy - 0.80 * 630.0 * k)
	_step_dust(delta)
	_step_bits(delta)
	_back.position = Vector2(sin(time * 70.0) * 5.0 * _shake * 3.0, 0) if _shake > 0.0 and not reduced else Vector2.ZERO
	_back.queue_redraw()
	_fx.queue_redraw()


## Onde um ponto aparece: (x, y do chão, escala). `ahead` = distância à frente do Tiro.
func spot(x: float, ahead: float, high: float = 0.0) -> Vector3:
	var s := Z0 / maxf(70.0, Z0 + ahead)
	var back := 1.0 - minf(s, 1.0)
	return Vector3(180.0 + (x - _cam) * s + _curve * back * back, _hy + (_py - _hy - high) * s, s)


func dog_spot() -> Vector2:
	var at := spot(_x + _nudge, 0.0, _y)
	return Vector2(at.x, at.y)


func _step_dust(delta: float) -> void:
	_dust_wait -= delta
	if reduced or _dust_wait > 0.0 or delta <= 0.0 or not run.grounded or run.phase != "run" or run.done:
		return
	_dust_wait = 0.05 if run.duck > 0.0 else 0.13
	var at := dog_spot()
	_bit("dust", at + Vector2(randf_range(-16, 16), randf_range(-2, 4)), Vector2(randf_range(-22, 22), randf_range(20, 60)),
			randf_range(0.28, 0.42), randf_range(0.45, 0.75), 0.55)


# --- Mundo -------------------------------------------------------------------

func _put(z: float, entry: Array) -> void:
	_order.append(int(clampf(z + 600.0, 0.0, 60000.0) * 8.0) * 4096 + _list.size())
	_list.append(entry)


func _draw_world() -> void:
	if run == null:
		return
	_order.clear()
	_list.clear()
	var near := -Z0 + 130.0
	_list_land(near)
	while _side_at < _sides.size() and float(_sides[_side_at].d) - _dist < near:
		_side_at += 1
	for i in range(_side_at, _sides.size()):
		var gap := float(_sides[i].d) - _dist
		if gap > FAR:
			break
		_put(gap + 90.0, ["side", _sides[i]])   # fica atrás da cerca e dos fardos do lado dela
	while _bale_at < run.bales.size() and float(run.bales[_bale_at].to) - _dist < near - 200.0:
		_bale_at += 1
	for i in range(_bale_at, run.bales.size()):
		if float(run.bales[i].from) - _dist > FAR:
			break
		_list_bale(run.bales[i], -Z0 + 45.0)   # o fardo vai até a beirada de baixo da tela
	for thing: Dictionary in run.things:
		var gap := run.thing_d(thing) - _dist
		if gap < near:
			continue
		if float(thing.d) - _dist > FAR:
			break
		if gap <= FAR:
			_put(gap - (4.0 if gap > 0.0 else 0.0), ["thing", thing, gap])
	for good: Dictionary in run.goods:
		var gap := float(good.d) - _dist
		if gap < near:
			continue
		if gap > FAR:
			break
		if not good.got or good.kind == "spring":
			_put(gap, ["good", good, gap])
	var arch := _arch_d - _dist
	if arch < FAR and arch > near:
		_put(arch, ["arch", arch])
	_put(0.0, ["dog"])
	_order.sort()
	for n in range(_order.size() - 1, -1, -1):
		var entry: Array = _list[_order[n] & 4095]
		match str(entry[0]):
			"side": _draw_side(entry[1])
			"edge": _draw_edge(entry[1], entry[2], entry[3])
			"row": _draw_row(entry[1], entry[2], entry[3])
			"strip": _draw_strip(entry[1], entry[2], entry[3])
			"face": _draw_face(entry[1])
			"ramp": _draw_ramp(entry[1])
			"thing": _draw_thing(entry[1], entry[2])
			"good": _draw_good(entry[1], entry[2])
			"arch": _figure("arch", 0.0, entry[1])
			"dog": _draw_dog()


func _fade(gap: float) -> float:
	# o que já passou por ele na estrada some logo, para não tampar a tela
	return _far(gap) if gap > -20.0 else clampf((gap + 75.0) / 55.0, 0.0, 1.0)


func _far(gap: float) -> float:
	return clampf((FAR - gap) / FADE, 0.0, 1.0)


## Uma figura em pé no chão (ou a `high` do chão), com a sombra.
func _figure(id: String, x: float, gap: float, high: float = 0.0, k: float = 1.0, flip: bool = false, shade: float = 0.0, side: bool = false) -> void:
	var tone: Color = _look.land if side else _look.prop
	var at := spot(x, gap, high)
	var size := dims(id) * at.z * k
	if at.x + size.x * 0.5 < -20.0 or at.x - size.x * 0.5 > 380.0:
		return
	var alpha := _far(gap) if side else _fade(gap)   # a beira sai pelos lados da tela, sem sumir
	if shade > 0.0:
		_shadow(x, gap, dims(id).x * k * shade, 0.34 * alpha)
	_back.draw_texture_rect(tex(id), Rect2(at.x - size.x * 0.5, at.y - size.y, -size.x if flip else size.x, size.y),
			false, Color(tone, alpha))


func _shadow(x: float, gap: float, wide: float, alpha: float, floor_y: float = 0.0) -> void:
	var at := spot(x, gap, floor_y)
	var size := Vector2(wide * 1.25, wide * 0.30) * at.z
	_back.draw_texture_rect(_soft, Rect2(Vector2(at.x, at.y) - size * 0.5, size), false, Color(1, 1, 1, alpha))


## A cerca corrida e as fileiras da plantação, presas ao chão da fazenda.
func _list_land(near: float) -> void:
	var at := floorf((_dist + near) / EDGE_STEP) * EDGE_STEP
	while at - _dist < FAR:
		var gap := at - _dist
		for side: int in [-1, 1]:
			_put(gap + EDGE_STEP, ["edge", side, maxf(gap, near), gap + EDGE_STEP])
		at += EDGE_STEP
	at = ceilf((_dist + near) / ROW_STEP) * ROW_STEP
	while at - _dist < ROW_SEE:
		var rows: Array = _place(at).rows
		for i in 2:
			if rows[i] != "":
				_put(at - _dist, ["row", str(rows[i]), i * 2 - 1, at])
		at += ROW_STEP


func _draw_edge(side: int, near: float, far: float) -> void:
	var id := str(_place(near + _dist).edge)
	var wide := dims(id).x
	var x := side * EDGE
	var a := spot(x, near)
	var b := spot(x, far)
	if (a.x < -20.0 and b.x < -20.0) or (a.x > 380.0 and b.x > 380.0):
		return
	var u0 := (near + _dist) / wide
	var u1 := (far + _dist) / wide
	var shift := floorf(u0)
	u0 -= shift
	u1 -= shift
	var tone := (_look.land as Color) * (0.90 if side < 0 else 0.98)
	_quad(x, x, near, far, 0.0, dims(id).y, [Vector2(u0, 0.01), Vector2(u1, 0.01), Vector2(u1, 0.99), Vector2(u0, 0.99)], Color(tone, _far(far)), true, id)


func _draw_row(id: String, side: int, d: float) -> void:
	var gap := d - _dist
	var tone: Color = _look.land
	var at := spot(side * ROW_FROM, gap)
	var size := dims(id)
	var tall := size.y * at.z
	if (at.x < -4.0 if side < 0 else at.x > 364.0):
		return
	# só o pedaço que cabe na tela; cada fileira começa noutro ponto do desenho
	var wide := minf(560.0, (at.x + 4.0 if side < 0 else 364.0 - at.x) / at.z)
	var px := tex(id).get_size() / size
	var from := fposmod(d * 2.37, size.x)
	var far := clampf((ROW_SEE - gap) / 700.0, 0.0, 1.0)
	# a ponta junto da cerca nasce macia, sem corte reto
	var soft := minf(26.0, wide)
	var at_u := func(u: float) -> float: return (from + (560.0 - u if side < 0 else u)) * px.x
	var tip := PackedVector2Array([Vector2(at.x, at.y - tall), Vector2(at.x + side * soft * at.z, at.y - tall), Vector2(at.x + side * soft * at.z, at.y), Vector2(at.x, at.y)])
	var full := tex(id).get_size()
	var uvs := PackedVector2Array([Vector2(at_u.call(0.0) / full.x, 0), Vector2(at_u.call(soft) / full.x, 0), Vector2(at_u.call(soft) / full.x, 1), Vector2(at_u.call(0.0) / full.x, 1)])
	_back.draw_primitive(tip, PackedColorArray([Color(tone, 0), Color(tone, far), Color(tone, far), Color(tone, 0)]), uvs, tex(id))
	var rest := wide - soft
	if rest <= 0.0:
		return
	var left := at.x + (-wide * at.z if side < 0 else soft * at.z)
	_back.draw_texture_rect_region(tex(id), Rect2(left, at.y - tall, rest * at.z, tall),
			Rect2(at_u.call(wide) if side < 0 else at_u.call(soft), 0, rest * px.x, size.y * px.y), Color(tone, far))


func _draw_side(side: Dictionary) -> void:
	var id := str(side.id)
	var gap := float(side.d) - _dist
	_figure(id, float(side.x), gap, 0.0, float(side.k), bool(side.flip), 0.8, true)
	var lamps: Dictionary = _look.get("glow", {})
	if lamps.has(id):   # a luz quente do lampião e da barraca
		var at := spot(float(side.x), gap)
		var size := dims(id) * at.z
		var wide := float(lamps[id][1]) * at.z * (1.0 if reduced else 1.0 + 0.05 * sin(time * 5.0 + float(side.d)))
		var mid := Vector2(at.x + lamps[id][0].x * size.x * (-1.0 if side.flip else 1.0), at.y - lamps[id][0].y * size.y)
		_back.draw_texture_rect(_glow_tex(), Rect2(mid - Vector2(wide, wide) * 0.5, Vector2(wide, wide)), false, Color(1, 0.9, 0.7, 0.62 * _far(gap)))


func _draw_thing(thing: Dictionary, gap: float) -> void:
	var x := run.thing_x(thing)
	var kind := str(thing.kind)
	if _knocks.has(int(thing.id)) and (not _wide.has(int(thing.id)) or _knocks[int(thing.id)].get("all", false)):
		_draw_knocked(thing, gap, x)
		return
	match kind:
		"hen":
			var step := int(time * 11.0 + int(thing.id)) % 6
			_figure("hen_%d" % step, x, gap, 0.0, 1.0, float(thing.side) < 0.0, 0.6)
		"roller":
			_figure("roll", x, gap, absf(sin(time * 13.0)) * 5.0, 1.0, false, 0.9)
		"bird":
			_figure("bird_%d" % (int(time * 11.0 + int(thing.id)) % 4), x, gap, BIRD_UP, 1.0, false, 0.45)
			_draw_arrow("bird", x, gap)
		"puddle":
			var id := str(_wide.get(int(thing.id), kind))
			if id == "":
				return
			var at := spot(x, gap)
			var size := dims(id) * at.z
			_back.draw_texture_rect(tex(id), Rect2(at.x - size.x * 0.5, at.y - size.y * 0.6, size.x, size.y), false, Color(1, 1, 1, _fade(gap)))
		_:
			var id := str(_wide.get(int(thing.id), kind))
			if id != "":
				_figure(id, x, gap, 0.0, 1.0, false, 0.9)
			if kind in YardRun.DUCKS:
				if id == kind:
					_draw_arrow(kind, x, gap)
				elif id != "":
					for lane in [-1, 0, 1]:
						_draw_arrow(id, run.lane_x(lane), gap)


## Passe por baixo: a seta amarela no pano, que de longe não fica pequena demais para se ver.
func _draw_arrow(id: String, x: float, gap: float) -> void:
	if gap < 0.0 or gap > 2400.0:
		return
	var bob := 0.0 if reduced else 6.0 * sin(time * 8.0)
	var high := 190.0 if id == "bird" else dims(id).y * (0.66 if id in YardRun.DUCKS else 0.60)   # por cima da gralha; no pano, nele
	var at := spot(x, gap, high + bob)
	var size := dims("arrow") * maxf(at.z, 0.36)
	_back.draw_texture_rect(tex("arrow"), Rect2(Vector2(at.x, at.y) - size * 0.5, size), false, Color(1, 1, 1, clampf((2400.0 - gap) / 400.0, 0.0, 1.0)))


## Bateu: a coisa pula de lado, gira e some. O Tiro não muda de forma.
func _draw_knocked(thing: Dictionary, gap: float, x: float) -> void:
	var knock: Dictionary = _knocks[int(thing.id)]
	var t := float(knock.t)
	var kind := str(thing.kind)
	if t > 0.75 or kind == "puddle":
		return
	if kind == "roller":
		kind = "roll"
	elif kind == "hen":
		kind = "hen_2"
	elif kind == "bird":
		kind = "bird_1"
	kind = str(_wide.get(int(thing.id), kind))
	if kind == "":
		return
	var at := spot(x + float(knock.side) * t * 420.0, maxf(0.0, gap) + 6.0, 260.0 * t - 480.0 * t * t)
	var size := dims(kind) * at.z
	_back.draw_set_transform(Vector2(at.x, at.y - size.y * 0.5), float(knock.side) * t * 5.0)
	_back.draw_texture_rect(tex(kind), Rect2(-size * 0.5, size), false, Color(1, 1, 1, clampf((0.75 - t) * 4.0, 0.0, 1.0)))
	_back.draw_set_transform(Vector2.ZERO)


func _draw_good(good: Dictionary, gap: float) -> void:
	var id := "carrot"
	if good.kind == "spring":
		_draw_tramp(good, gap)
		return
	match str(good.kind):
		"bubble", "double", "turbo": id = str(good.kind)
		"bone": id = "bone"
		"magnet": id = "magnet"
		"fly": id = "balloons"
		"letter": id = "letter_%d" % int(good.letter)
	var x := float(good.x)
	var high := float(good.y)
	var bob := 0.0 if reduced else sin(time * 5.0 + float(good.d) * 0.012) * 3.0
	var at := spot(x, gap, high + 26.0 + bob)
	var size := dims(id) * at.z
	if at.x + size.x < -10.0 or at.x - size.x > 370.0:
		return
	var alpha := _fade(gap)
	if gap < 1500.0:
		_shadow(x, gap, 34.0, 0.26 * alpha, run.floor_at(x, float(good.d)))
	if id != "carrot":
		var glow := size * (1.9 + 0.12 * sin(time * 6.0))
		_back.draw_texture_rect(_glow_tex(), Rect2(Vector2(at.x, at.y) - glow * 0.5, glow), false, Color(1, 1, 1, 0.55 * alpha))
	_back.draw_texture_rect(tex(id), Rect2(Vector2(at.x, at.y) - size * 0.5, size), false, Color(1, 1, 1, alpha))


## O trampolim mora no chão, com três setinhas de luz subindo; afunda quando ele pisa.
func _draw_tramp(good: Dictionary, gap: float) -> void:
	var id := "tramp"
	if good.got:
		id = "tramp_down" if run.y < 46.0 else "tramp_up"
	var at := spot(float(good.x), gap)
	var size := dims(id) * at.z
	var alpha := _fade(gap)
	_shadow(float(good.x), gap, 96.0, 0.3 * alpha)
	_back.draw_texture_rect(tex(id), Rect2(at.x - size.x * 0.5, at.y - size.y * 0.72, size.x, size.y), false, Color(1, 1, 1, alpha))
	if good.got or gap < 0.0:
		return
	for i in 3:
		var t := fposmod(time * 1.3 + i / 3.0, 1.0) if not reduced else (i + 0.5) / 3.0
		var tip := spot(float(good.x), gap, 48.0 + 74.0 * t)
		var k := tip.z
		_back.draw_polyline(PackedVector2Array([Vector2(tip.x - 17 * k, tip.y + 11 * k), Vector2(tip.x, tip.y - 3 * k), Vector2(tip.x + 17 * k, tip.y + 11 * k)]),
				Color(1.0, 0.86, 0.28, alpha * sin(t * PI)), maxf(1.5, 7.0 * k))


var _glow_cache: Texture2D
func _glow_tex() -> Texture2D:
	if _glow_cache == null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.95, 0.62, 1.0))
		ramp.set_color(1, Color(1.0, 0.88, 0.40, 0.0))
		var out := GradientTexture2D.new()
		out.gradient = ramp
		out.fill = GradientTexture2D.FILL_RADIAL
		out.fill_from = Vector2(0.5, 0.5)
		out.fill_to = Vector2(1.0, 0.5)
		out.width = 64
		out.height = 64
		_glow_cache = out
	return _glow_cache


# --- Fardos ------------------------------------------------------------------

func _list_bale(bale: Dictionary, near: float) -> void:
	var from := float(bale.from) - _dist
	var to := float(bale.to) - _dist
	var at := to
	while at > from and at > near:
		var start := maxf(from, at - STRIP)
		if at < FAR:
			_put(at, ["strip", bale, maxf(start, near), at])
		at = start
	if from > near:
		_put(from + 1.0, ["face", bale])
	if bale.ramp and from - float(run.d.bale.ramp) > near:
		_put(from + 0.5, ["ramp", bale])


func _draw_strip(bale: Dictionary, near: float, far: float) -> void:
	var mid := run.lane_x(int(bale.lane))
	var high := float(run.d.bale.height)
	var half := float(run.d.lane.width) * 0.5
	var alpha := clampf((FAR - far) / FADE, 0.0, 1.0)
	var v0 := (near + _dist) / 130.0
	var v1 := (far + _dist) / 130.0
	# o lado que se vê
	var inner := mid - half if mid - half > _cam else (mid + half if mid + half < _cam else INF)
	if inner != INF:
		_quad(inner, inner, near, far, 0.0, high, [Vector2(0, v0), Vector2(0, v1), Vector2(0.5, v1), Vector2(0.5, v0)], Color(Color(0.74, 0.66, 0.58) * (_look.prop as Color), alpha), true)
	_quad(mid - half, mid + half, near, far, high, high, [Vector2(0, v0), Vector2(0, v1), Vector2(1, v1), Vector2(1, v0)], Color(Color(1.06, 1.04, 0.98) * (_look.prop as Color), alpha), false)


## Um pedaço deitado (`wall` falso: de `x0` a `x1`) ou em pé (`wall`: do chão ao alto, em `x0`).
func _quad(x0: float, x1: float, near: float, far: float, low: float, high: float, uv: Array, tone: Color, wall: bool, id: String = "straw") -> void:
	var p: Array[Vector3] = [spot(x0, near, high), spot(x0, far, high), spot(x1, far, low if wall else high), spot(x1, near, low if wall else high)]
	var points := PackedVector2Array()
	for at: Vector3 in p:
		points.append(Vector2(at.x, at.y))
	_back.draw_primitive(points, PackedColorArray([tone, tone, tone, tone]), PackedVector2Array(uv), tex(id))


func _draw_face(bale: Dictionary) -> void:
	var at := spot(run.lane_x(int(bale.lane)), float(bale.from) - _dist)
	var size := Vector2(float(run.d.lane.width) + 2.0, float(run.d.bale.height) + 3.0) * at.z
	_back.draw_texture_rect(tex("bale"), Rect2(at.x - size.x * 0.5, at.y - size.y, size.x, size.y), false, Color(_look.prop, _far(float(bale.from) - _dist)))


func _draw_ramp(bale: Dictionary) -> void:
	var gap := float(bale.from) - _dist - float(run.d.bale.ramp)
	var at := spot(run.lane_x(int(bale.lane)), gap)
	var top := spot(run.lane_x(int(bale.lane)), float(bale.from) - _dist, float(run.d.bale.height))
	var size := Vector2(dims("ramp").x * at.z, at.y - top.y + 4.0 * at.z)
	_back.draw_texture_rect(tex("ramp"), Rect2(at.x - size.x * 0.5, at.y - size.y, size.x, size.y), false, Color(_look.prop, _far(gap)))


# --- O Tiro ------------------------------------------------------------------

func pose() -> String:
	if run.phase == "out" and _end_time > 0.25:
		return "dizzy"
	if finished or run.phase == "home" and _end_time > 1.25:
		return "hop_%d" % (int(maxf(0.0, _end_time - 1.25) * 15.0) % 15)
	if run.phase == "home" and _end_time > 1.05:
		return "stand"
	if run.fly > 0.0:
		return "air"
	if _trip > 0.0:
		return "trip"
	if run.duck > 0.0:
		return "duck_%d" % (int(time * 12.0) % 2)
	if not run.grounded:
		return "up" if run.vy > 230.0 else ("air" if run.vy > -210.0 else "fall")
	if _turn > 0.0:
		return "turn"
	return "back_%d" % (int(_phase) % 17)   # duas passadas de galope em 17 desenhos


func _draw_dog() -> void:
	var at := spot(_x + _nudge, 0.0, _y)
	var foot := Vector2(at.x, at.y)
	var high := maxf(0.0, _y - run.floor_y)
	_shadow(_x + _nudge, 0.0, 78.0 * clampf(1.0 - high / 420.0, 0.4, 1.0), 0.50 * clampf(1.0 - high / 300.0, 0.3, 1.0), run.floor_y if _y >= run.floor_y - 2.0 else _y)
	if run.fly > 0.0 and run.spring <= 0.0:
		var size := dims("balloons") * 1.25
		var sway := sin(time * 3.0) * 4.0
		_back.draw_texture_rect(tex("balloons"), Rect2(foot.x - size.x * 0.5 + sway, foot.y - 100.0 - size.y, size.x, size.y), false)
	if run.magnet > 0.0:
		var ring := 150.0 + 10.0 * sin(time * 9.0)
		_back.draw_texture_rect(_glow_tex(), Rect2(foot + Vector2(-ring * 0.5, -58.0 - ring * 0.5), Vector2(ring, ring)), false, Color(1, 1, 1, 0.55 if run.magnet > 1.0 else 0.25 + 0.3 * absf(sin(time * 10.0))))
	if run.turbo > 0.0:
		var flare := 178.0 + 14.0 * sin(time * 16.0)
		_back.draw_texture_rect(_glow_tex(), Rect2(foot + Vector2(-flare * 0.5, -60.0 - flare * 0.5), Vector2(flare, flare)), false, Color(1, 0.8, 0.4, _ending(run.turbo)))
	var alpha := 1.0
	if run.safe > 0.0 and run.hits > 0 and run.fly <= 0.0 and run.phase == "run" and _trip <= 0.0:
		alpha = 0.45 if fmod(time * 9.0, 1.0) < 0.45 else 1.0
	var now := pose()
	_dog.draw(_back, now, foot, 1.0, now == "turn" and _turn_side > 0, 0.0, alpha)
	if run.magnet > 0.0:
		_back.draw_texture_rect(tex("magnet"), Rect2(foot + Vector2(34, -112 + sin(time * 6.0) * 3.0), Vector2(30, 30)), false)
	if run.bubble:
		var wide := 142.0 * (1.0 if reduced else 1.0 + 0.02 * sin(time * 4.0))
		_back.draw_texture_rect(tex("bubble"), Rect2(foot + Vector2(-wide * 0.5, -56.0 - wide * 0.5), Vector2(wide, wide)), false, Color(1, 1, 1, 0.92))


## No fim de um poder a luz pisca.
func _ending(left: float) -> float:
	return 0.75 if left > 1.2 else 0.25 + 0.5 * absf(sin(time * 11.0))


# --- Acontecimentos ----------------------------------------------------------

func on_event(event: Dictionary) -> void:
	match str(event.type):
		"lane":
			_turn = 0.13
			_turn_side = int(event.side)
		"edge":
			_nudge = float(event.side) * 9.0
		"jump":
			_puff(5)
		"land":
			_puff(6)
		"duck":
			_puff(4)
		"hit":
			_on_hit(event)
		"take":
			_on_take(event)
		"smash":
			_knock(event.thing, true)
			_shake = 0.0 if reduced else 0.10
			_pop("+%d" % int(event.gain), dog_spot() + Vector2(randf_range(-30, 30), -130), Color("ffd23e"), 20)
			_sparkle(dog_spot() + Vector2(0, -50), 5)
		"pop":
			_knock(event.get("thing", {}), false)
			_pop("Ufa!", dog_spot() + Vector2(0, -130), Color("bfe9ff"), 26)
			_sparkle(dog_spot() + Vector2(0, -56), 12)
		"word":
			confetti(26)
			_pop("TIRO!", dog_spot() + Vector2(0, -160), Color("ffd23e"), 30)
		"home":
			confetti(40)
		"out":
			_end_time = 0.0


## A coisa voa para o lado. `all`: a de ponta a ponta da estrada também.
func _knock(thing: Dictionary, all: bool) -> void:
	if thing.is_empty():
		return
	for other: Dictionary in run.things if _wide.has(int(thing.id)) else [thing]:
		if other.kind == thing.kind and int(float(other.d)) == int(float(thing.d)):
			_knocks[int(other.id)] = {"t": 0.0, "side": -1.0 if randf() < 0.5 else 1.0, "all": all}


func _on_hit(event: Dictionary) -> void:
	_trip = 0.34
	_shake = 0.0 if reduced else 0.22
	var thing: Dictionary = event.get("thing", {})
	var at := dog_spot()
	if not thing.is_empty():
		_knocks[int(thing.id)] = {"t": 0.0, "side": -1.0 if randf() < 0.5 else 1.0}
		match str(thing.kind):
			"puddle": _bit("splash", at + Vector2(0, -12), Vector2(0, -20), 0.35, 1.0, 1.0)
			"hen": _bit("feathers", at + Vector2(0, -60), Vector2(0, -40), 0.6, 1.0, 1.0)
	for i in mini(8, int(event.get("lost", 0))):
		_bits.append({"id": "carrot", "at": at + Vector2(0, -60), "vel": Vector2(randf_range(-190, 190), randf_range(-330, -160)),
				"fall": 760.0, "age": 0.0, "life": 0.75, "k": 0.6, "alpha": 1.0, "spin": randf_range(-8, 8), "angle": 0.0})
	for i in 5:
		_bit("star", at + Vector2(randf_range(-30, 30), -90), Vector2(randf_range(-90, 90), randf_range(-150, -60)), 0.5, 0.7, 1.0)


func _on_take(event: Dictionary) -> void:
	var good: Dictionary = event.good
	var at := spot(float(good.x), maxf(-60.0, float(good.d) - _dist), float(good.y) + 26.0)
	var from := Vector2(at.x, at.y)
	if run.tutorial:  # na aula não há placar para onde voar
		_sparkle(from, 3)
		return
	match str(good.kind):
		"treat":
			_flights.append({"id": "carrot", "from": from, "t": 0.0, "k": at.z})
		"bone":
			_flights.append({"id": "bone", "from": from, "t": 0.0, "k": at.z})
			_pop("+%d" % int(event.gain), from + Vector2(0, -34), Color("ffe08a"), 22)
			_sparkle(from, 6)
		"letter":
			_flights.append({"id": "letter_%d" % int(good.letter), "from": from, "t": 0.0, "k": at.z})
			_sparkle(from, 8)
		"spring":
			_puff(8)
		_:
			_sparkle(from, 10)


func _sparkle(at: Vector2, count: int) -> void:
	for i in count:
		_bit("spark", at, Vector2.from_angle(TAU * i / count + randf()) * randf_range(70, 150), 0.42, randf_range(0.5, 0.9), 1.0)


func _puff(count: int) -> void:
	if reduced:
		return
	var at := dog_spot()
	for i in count:
		_bit("dust", at + Vector2(randf_range(-22, 22), 0), Vector2(randf_range(-80, 80), randf_range(-14, 30)), randf_range(0.3, 0.45), randf_range(0.5, 0.9), 0.6)


func confetti(count: int) -> void:
	if reduced:
		return
	for i in count:
		_bits.append({"id": "", "tone": Color.from_hsv(randf(), 0.62, 1.0), "at": Vector2(randf_range(20, 340), randf_range(-60, 60)),
				"vel": Vector2(randf_range(-40, 40), randf_range(120, 260)), "fall": 60.0, "age": 0.0, "life": randf_range(1.5, 2.4), "k": 1.0,
				"alpha": 1.0, "spin": randf_range(-7, 7), "angle": randf() * TAU})


func _bit(id: String, at: Vector2, vel: Vector2, life: float, k: float, alpha: float) -> void:
	_bits.append({"id": id, "at": at, "vel": vel, "fall": 0.0, "age": 0.0, "life": life, "k": k, "alpha": alpha, "spin": 0.0, "angle": randf() * TAU if id == "dust" else 0.0})


func _pop(text: String, at: Vector2, tone: Color, px: int) -> void:
	_pops.append({"text": text, "at": at.clamp(Vector2(50, 150), Vector2(310, 700)), "tone": tone, "px": px, "age": 0.0})


func _step_bits(delta: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var bit := _bits[i]
		bit.age += delta
		if bit.age >= bit.life:
			_bits.remove_at(i)
			continue
		bit.vel.y += float(bit.fall) * delta
		bit.at += bit.vel * delta
		bit.angle += float(bit.spin) * delta
	for i in range(_flights.size() - 1, -1, -1):
		_flights[i].t += delta / 0.38
		if _flights[i].t >= 1.0:
			_flights.remove_at(i)
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i].age += delta
		if _pops[i].age > 0.9:
			_pops.remove_at(i)


## O que anda no ar: folhas do outono, vaga-lumes da noite e o vento do turbo.
func _draw_air() -> void:
	match str(_look.get("air", "")):
		"leaves":
			for i in 9:
				var t := fposmod(time * (0.10 + 0.012 * i) + i * 0.37, 1.0)
				var at := Vector2(fposmod(i * 83.0 + 46.0 * sin(time * 0.9 + i) + 120.0 * t, 400.0) - 20.0, -20.0 + 600.0 * t)
				var size := dims("fall_0") * (0.6 + 0.08 * i)
				_fx.draw_set_transform(at, time * (0.8 if i % 2 else -0.7) + i)
				_fx.draw_texture_rect(tex("fall_%d" % (i % 2)), Rect2(-size * 0.5, size), false, Color(1, 1, 1, 0.9 * sin(t * PI)))
			_fx.draw_set_transform(Vector2.ZERO)
		"fireflies":
			for i in 14:
				var at := Vector2(fposmod(i * 61.0 + 26.0 * sin(time * 0.5 + i * 1.7), 380.0) - 10.0, _hy + 20.0 + fposmod(i * 47.0, 250.0) + 14.0 * sin(time * 0.8 + i))
				var wide := 15.0 + (i % 3) * 5.0
				_fx.draw_texture_rect(_glow_tex(), Rect2(at - Vector2(wide, wide) * 0.5, Vector2(wide, wide)), false, Color(1, 1, 0.75, 0.25 + 0.65 * absf(sin(time * 1.4 + i * 2.1))))
	if run.turbo > 0.0 and not reduced:
		var mid := Vector2(180.0 + _curve, _hy + 30.0)
		for i in 16:
			var t := fposmod(time * 2.6 + i * 0.381, 1.0)
			var way := Vector2.from_angle(TAU * i / 16.0 + 0.2)
			var from := 130.0 + 330.0 * t
			_fx.draw_line(mid + way * from, mid + way * (from + 26.0 + 70.0 * t), Color(1, 1, 1, 0.55 * sin(t * PI) * minf(1.0, run.turbo * 2.0)), 2.0 + 2.0 * t, true)


func _draw_fx() -> void:
	if run != null:
		_draw_air()
	for bit: Dictionary in _bits:
		var left := 1.0 - float(bit.age) / float(bit.life)
		var alpha := float(bit.alpha) * clampf(left * 2.2, 0.0, 1.0)
		if bit.id == "":
			_fx.draw_set_transform(bit.at, bit.angle)
			_fx.draw_rect(Rect2(-4, -2.5, 8, 5), Color(bit.tone, alpha))
			continue
		var size := dims(str(bit.id)) * float(bit.k) * (1.0 if bit.id != "dust" else 1.5 - left * 0.7)
		_fx.draw_set_transform(bit.at, bit.angle)
		_fx.draw_texture_rect(tex(str(bit.id)), Rect2(-size * 0.5, size), false, Color(1, 1, 1, alpha))
	_fx.draw_set_transform(Vector2.ZERO)
	for flight: Dictionary in _flights:
		var t := float(flight.t)
		var ease_t := t * t * (3.0 - 2.0 * t)
		var at: Vector2 = (flight.from as Vector2).lerp(score_point, ease_t) + Vector2(0, -50.0 * sin(t * PI))
		var size := dims(str(flight.id)) * lerpf(float(flight.k), 0.5, t)
		_fx.draw_texture_rect(tex(str(flight.id)), Rect2(at - size * 0.5, size), false, Color(1, 1, 1, clampf((1.0 - t) * 5.0, 0.0, 1.0)))
	for pop: Dictionary in _pops:
		var t := float(pop.age) / 0.9
		var px := int(pop.px)
		var wide := _font.get_string_size(str(pop.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at: Vector2 = pop.at + Vector2(-wide * 0.5, -34.0 * sqrt(t))
		var alpha := clampf((1.0 - t) * 3.0, 0.0, 1.0)
		_fx.draw_string_outline(_font, at, str(pop.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0.34, 0.18, 0.05, alpha))
		_fx.draw_string(_font, at, str(pop.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(pop.tone, alpha))


func release() -> void:
	_dog.release()
	_tex.clear()
