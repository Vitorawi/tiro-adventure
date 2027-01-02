extends Node2D
## Mundo desenhado do passeio de plataforma (tela `LeashRun`, plano "passeio_plataforma" etapa B). Tudo aqui é em unidades
## `u` (1 px numa tela de 360 de largura) com o y para BAIXO (= -y do motor); a tela só muda a posição e a escala deste nó.
## Cada peça desenha UMA vez: nasce ~2 telas antes, sai logo depois de ficar para trás; só o que se mexe muda de posição,
## rotação ou textura por quadro. Também move os personagens (Tiro, Laís, amigos, guia) e as partículas.
## Camadas (na ordem): back, water, soil, walls, grass, plats, deco, hazards, items, lais, leash, friends, tiro, fx.

const DIR := "res://assets/sprites/ui/leash/course/"
const RAIN_DROP := Rect2(3.0, 125.0, 19.0, 30.0)  # uma gota dentro de sprinkler_0
const OLD := "res://assets/sprites/ui/leash/"
const ART := "res://data/leash_course_art.json"
const AHEAD := 760.0
const BEHIND := 200.0
const DEPTH := 470.0
const LAIS_BACK := 70.0
const FRIEND_AHEAD := 58.0
const BUDDY_AHEAD := 112.0
const LAYERS := ["back", "water", "soil", "walls", "grass", "plats", "deco", "friends", "hazards", "items", "lais", "leash", "tiro", "fx"]
const ROPE_DARK := Color("4a2410")
const ROPE := Color("b9773a")
const WOOD := Color("8a4f22")
const IRON := Color("3a3e4a")
const IRON_DARK := Color("17161c")
const DEEP := Color("0162c8")
const FLIP := 0.36            # cambalhota do pulo duplo: uma volta contínua de um só desenho enrolado
const FLIP_POSE := "tiro_flip_0"
const STRETCH := 0.14         # esticadinha na saída da volta

var run: LeashCourse.Run
var w: Dictionary
var plan: Dictionary
var reduced := false

var _themed := false           # Rua das Flores e Trilha do Bosque: os desenhos vêm da pasta do tema
var _folder := ""              # `flores/`, `mata/` ou vazio (praça)
var _winds: Array[Node2D] = []
var _art: Dictionary = {}
var _tex: Dictionary = {}
var _layers: Dictionary = {}
var _queue: Array[Dictionary] = []
var _next := 0
var _live: Array[Dictionary] = []
var _blocks: Array = []
var _time := 0.0

var _treats: Dictionary = {}   # índice -> Sprite2D
var _puffs: Dictionary = {}
var _bones: Dictionary = {}
var _powers: Dictionary = {}
var _digs: Dictionary = {}     # trilha -> Sprite2D
var _hazards: Dictionary = {}  # índice -> {node, h, frames?}
var _plats: Dictionary = {}    # índice -> {node, p, sink, press}
var _movers: Dictionary = {}   # índice -> {node, m}
var _friend_spots: Dictionary = {}
var _taken: Dictionary = {}    # "t3", "p1", "b0", "w2": o que já foi pego (não renasce)

var _tiro: Node2D
var _body: Sprite2D
var _shadow: Sprite2D
var _bubble: Sprite2D
var _lais: Node2D
var _lais_body: Sprite2D
var _lais_shadow: Sprite2D
var _line: Line2D
var _line_edge: Line2D
var _points := PackedVector2Array()
var _ways: Array[Dictionary] = []  # onde a Laís pisa: {a, b, y, m?} (chão e plataformas sobre a água), em ordem
var _way_i := 0
var _hops: Array[Vector3] = []      # pulinhos sobre obstáculos de chão: (início, fim, altura)
var _now := 0.0
var _buddy: Sprite2D
var _buddy_id := ""
var _friend: Sprite2D
var _friend_id := ""
var _friend_offset := 0.0
var _friend_gone := false

var _run_names: Array[String] = []
var _lais_names: Array[String] = []
var _friend_names: Dictionary = {}
var _frame := ""
var _flip_t := 9.0
var _ghosts: Array[Sprite2D] = []   # rastro curto da cambalhota
var _spins: Array[Vector3] = []     # posição e ângulo dos últimos quadros (x, y, ângulo)
var _ring: Node2D                   # anel de ar no ponto do toque
var _ring_t := 9.0
var _leaf_color := Color("8ccf35")
var _land_t := 9.0
var _hurt_t := 9.0
var _dig_t := 9.0
var _sniff_t := 9.0
var _duck_t := 0.0
var _jump_t := 9.0
var _cheer := false
var _flying := false
var _dust_clock := 0.0

var _anims: Array[Dictionary] = []
var _pool: Array[Dictionary] = []
var _pool_next := 0
var _soft: Texture2D
var _dot: Texture2D
var _white: Texture2D


func setup(run_ref: LeashCourse.Run, world_dict: Dictionary, plan_dict: Dictionary) -> void:
	run = run_ref
	w = world_dict
	plan = plan_dict
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART))
	_art = (parsed as Dictionary).get("images", {})
	_folder = theme_folder(str(w.get("theme", "")))
	_themed = _folder != ""
	_leaf_color = Color("ff8fbd") if _folder == "flores/" else Color("8ccf35")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for id: String in LAYERS:
		var layer := Node2D.new()
		layer.name = "Layer_" + id
		add_child(layer)
		_layers[id] = layer
	for i in 8:
		_run_names.append("tiro_run_%d" % i)
		_lais_names.append("lais_run_%d" % i)
	_soft = _radial([Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.0)])
	_dot = _radial([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	var image := Image.create(6, 9, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(image)
	_prepare_blocks()
	_prepare_lais_path()
	_build_queue()
	_build_actors()
	_build_pool()
	_build_flip_fx()
	# Carrega já todas as peças: nenhuma leitura de disco no meio da corrida.
	for name: String in _art:
		if name.get_file() not in ["sky", "mid"] and (not name.contains("/") or name.begins_with(_folder) and _themed):
			tex(name)
	var buddies: Array = [str((plan.get("buddy", {}) as Dictionary).get("id", ""))]
	for spot: Dictionary in w.friends:
		buddies.append(str(spot.id))
	for id: String in buddies:
		if id != "":
			for n in 4:
				tex("friend_%s_run_%d" % [id, n])
			tex("friend_%s_sit" % id)


## Pasta dos desenhos de cada tema, dentro de `course/` (a praça mora na raiz).
static func theme_folder(theme: String) -> String:
	return {"flower_street": "flores/", "forest_trail": "mata/"}.get(theme, "")


## Num caminho com tema, o desenho com o mesmo nome na pasta dele vale no lugar do da praça.
func _res(name: String) -> String:
	if _themed and not name.contains("/") and _art.has(_folder + name):
		return _folder + name
	return name


## Peças que só existem nas pastas de tema (flor-mola, vento): fora delas valem as da rua.
func _only(name: String) -> String:
	return (_folder if _themed else "flores/") + name


func tex(name: String) -> Texture2D:
	name = _res(name)
	var found: Variant = _tex.get(name)
	if found == null:
		var path := DIR + name + (".webp" if name.get_file() in ["sky", "mid"] else ".png")
		if name.begins_with("tiro_"):
			path = DogArt.walk_path(name)
		elif not ResourceLoader.exists(path):
			path = OLD + name + ".png"
		found = load(path) as Texture2D
		_tex[name] = found
	return found


func _anchor(name: String, key: String) -> Vector2:
	var entry: Dictionary = _art.get(_res(name), {})
	if entry.has(key):
		var value: Variant = entry[key]
		if value is Array:
			return Vector2(float(value[0]), float(value[1]))
		return Vector2(0.0, float(value))
	var size: Array = entry.get("size", [0, 0])
	return Vector2(float(size[0]) * 0.5, float(size[1]))


func _radial(colors: Array) -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, colors[0])
	gradient.set_color(1, colors[1])
	gradient.add_point(0.55, (colors[0] as Color).lerp(colors[1], 0.3))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _sprite(layer: Node, name: String, at: Vector2, key: String = "foot", scale_by: float = 1.0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex(name)
	sprite.centered = false
	sprite.offset = -_anchor(name, key)
	sprite.scale = Vector2.ONE * (scale_by / 3.0)
	sprite.position = at
	layer.add_child(sprite)
	return sprite


func _painter(layer: String, at: Vector2, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.position = at
	node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	node.draw.connect(painter.bind(node))
	_layers[layer].add_child(node)
	return node


# --- Preparo -------------------------------------------------------------------------------------------------------

## Blocos de chão com sobra antes do começo e depois do fim (a tela nunca mostra a borda do mundo).
func _prepare_blocks() -> void:
	_blocks = (w.blocks as Array).duplicate(true)
	if _blocks.is_empty():
		return
	_blocks[0].x0 = float(_blocks[0].x0) - 520.0
	_blocks[-1].x1 = float(_blocks[-1].x1) + 900.0


## Altura do chão em `x` (-999 = lago).
func ground_at(x: float) -> float:
	for block: Dictionary in _blocks:
		if x >= float(block.x0) and x <= float(block.x1):
			return float(block.top)
	return -999.0


## A superfície (chão ou plataforma) logo abaixo de `y`, para a sombra.
func _surface(x: float, y: float) -> float:
	var best := ground_at(x)
	if best > y + 1.0:
		best = -999.0
	for i: int in _plats:
		var p: Dictionary = _plats[i].p
		if x >= float(p.x0) - 8.0 and x <= float(p.x1) + 8.0 and float(p.top) <= y + 1.0:
			best = maxf(best, float(p.top))
	return best


## Onde a Laís (e os cachorros da turma) podem pisar: o chão e, sobre a água, as jangadas, tábuas e vitórias-régias.
## Entre um apoio e outro ela SALTA num arco (quadros de pulo); nunca corre no ar.
func _prepare_lais_path() -> void:
	var raw: Array[Dictionary] = []
	for i in _blocks.size():
		var block: Dictionary = _blocks[i]
		var a := float(block.x0)
		var b := float(block.x1)
		var top := float(block.top)
		if i > 0 and (a - float(_blocks[i - 1].x1) > 1.0 or absf(top - float(_blocks[i - 1].top)) > 1.0):
			a += 16.0
		if i + 1 < _blocks.size() and (float(_blocks[i + 1].x0) - b > 1.0 or absf(top - float(_blocks[i + 1].top)) > 1.0):
			b -= 16.0
		raw.append({"a": a, "b": maxf(a, b), "y": top})
	for p: Dictionary in w.plats:
		if str(p.kind) in ["raft", "lily", "plank"] and ground_at((float(p.x0) + float(p.x1)) * 0.5) < -900.0:
			raw.append({"a": float(p.x0) + 6.0, "b": float(p.x1) - 6.0, "y": float(p.top)})
	for m: Dictionary in w.movers:
		raw.append({"a": float(m.x0) + 6.0, "b": float(m.x1) - 6.0, "y": float(m.a), "m": m})
	raw.sort_custom(func(l: Dictionary, r: Dictionary) -> bool: return float(l.a) < float(r.a))
	for way in raw:
		if not _ways.is_empty():
			way.a = maxf(float(way.a), float(_ways[-1].b) + 1.0)
		if float(way.b) >= float(way.a):
			_ways.append(way)
	for h: Dictionary in w.hazards:
		var kind := str(h.kind)
		if kind in ["pot", "hedgehog", "ball"]:
			var x := float(h.x) if kind == "pot" else LeashCourse.hazard_x(h, float(h.get("t_col", 0.0)))
			_hops.append(Vector3(x - 34.0, x + 34.0, 40.0))


func _way_y(way: Dictionary) -> float:
	return LeashCourse.mover_top(way.m, _now) if way.has("m") else float(way.y)


## Altura do corredor em `x`: [altura, fração do salto ou -1].
func _path(x: float) -> Vector2:
	_way_i = clampi(_way_i, 0, _ways.size() - 1)
	while _way_i > 0 and x < float(_ways[_way_i].a):
		_way_i -= 1
	while _way_i + 1 < _ways.size() and x >= float(_ways[_way_i + 1].a):
		_way_i += 1
	var way := _ways[_way_i]
	var y := _way_y(way)
	if x > float(way.b) and _way_i + 1 < _ways.size():
		var next := _ways[_way_i + 1]
		var yb := _way_y(next)
		var gap := float(next.a) - float(way.b)
		var f := clampf((x - float(way.b)) / maxf(1.0, gap), 0.0, 1.0)
		var h := minf(22.0 + gap * 0.24 + absf(yb - y) * 0.3, 96.0)
		return Vector2(lerpf(y, yb, f) + 4.0 * f * (1.0 - f) * h, f)
	for hop in _hops:
		if x >= hop.x and x <= hop.y:
			var f := (x - hop.x) / (hop.y - hop.x)
			return Vector2(y + 4.0 * f * (1.0 - f) * hop.z, f)
	return Vector2(y, -1.0)


func _queue_item(x0: float, x1: float, kind: String, data: Variant) -> void:
	_queue.append({"x0": x0, "x1": x1, "kind": kind, "data": data})


func _build_queue() -> void:
	for i in _blocks.size():
		_queue_item(float(_blocks[i].x0) - 20.0, float(_blocks[i].x1) + 20.0, "block", i)
	for water: Dictionary in w.waters:
		_queue_item(float(water.x0) - 20.0, float(water.x1) + 20.0, "water", water)
	for p: Dictionary in w.plats:
		_queue_item(float(p.x0) - 30.0, float(p.x1) + 30.0, "plat", p)
	for m: Dictionary in w.movers:
		_queue_item(float(m.x0) - 30.0, float(m.x1) + 30.0, "mover", m)
	for wind: Dictionary in w.winds:
		_queue_item(float(wind.x0) - 60.0, float(wind.x1) + 60.0, "wind", wind)
	for h: Dictionary in w.hazards:
		var x := float(h.x)
		var moving := float(h.vx) != 0.0
		_queue_item(x - 140.0, x + (520.0 if moving else 80.0), "hazard", h)
	for item: Dictionary in w.treats:
		_queue_item(float(item.x) - 16.0, float(item.x) + 16.0, "treat", item)
	for item: Dictionary in w.puffs:
		_queue_item(float(item.x) - 20.0, float(item.x) + 20.0, "puff", item)
	var trails: Dictionary = {}
	for item: Dictionary in w.puffs:
		if not trails.has(int(item.trail)):
			trails[int(item.trail)] = []
		(trails[int(item.trail)] as Array).append(Vector2(float(item.x), -float(item.y)))
	for dig: Dictionary in w.digs:
		var points: Array = trails.get(int(dig.trail), [])
		points.append(Vector2(float(dig.x), -float(dig.y) - 12.0))
		if points.size() > 1:
			_queue_item((points[0] as Vector2).x, (points[-1] as Vector2).x, "smoke", points)
		_queue_item(float(dig.x) - 30.0, float(dig.x) + 30.0, "dig", dig)
	for item: Dictionary in w.bones:
		_queue_item(float(item.x) - 60.0, float(item.x) + 60.0, "bone", item)
	for item: Dictionary in w.powers:
		_queue_item(float(item.x) - 30.0, float(item.x) + 30.0, "power", item)
	for spot: Dictionary in w.friends:
		_queue_item(float(spot.x) - 40.0, float(spot.x) + 60.0, "friend_spot", spot)
	_queue_scenery()
	var flag_x := float(w.end) - 34.0
	_queue_item(flag_x - 60.0, flag_x + 120.0, "flag", flag_x)
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.x0) < float(b.x0))


## Enfeites determinísticos e baixinhos (moitas de flores na grama, longe de obstáculos): nada que pareça obstáculo.
func _queue_scenery() -> void:
	var x := 40.0
	while x < float(w.end) - 60.0:
		var clear := true
		for h: Dictionary in w.hazards:
			if absf(float(h.x) - x) < 90.0:
				clear = false
		var top := ground_at(x)
		if clear and top > -900.0 and absf(ground_at(x - 24.0) - top) < 1.0 and absf(ground_at(x + 24.0) - top) < 1.0:
			_queue_item(x - 30.0, x + 30.0, "flowers", Vector2(x, top))
			x += 190.0
		else:
			x += 37.0
	var from := float(w.end) - 470.0
	_queue_item(from, float(w.end), "garland", from)


# --- Nascer e sair -------------------------------------------------------------------------------------------------

func _spawn(item: Dictionary) -> void:
	var nodes: Array[Node] = []
	var kind: String = item.kind
	var data: Variant = item.data
	var entry := {"x1": float(item.x1), "nodes": nodes, "kind": kind, "key": -1}
	match kind:
		"block":
			_spawn_block(int(data), nodes)
		"water":
			var water: Dictionary = data
			nodes.append(_painter("water", Vector2(float(water.x0), 0.0), _paint_water.bind(float(water.x1) - float(water.x0))))
			entry["sway"] = float(water.x0)
		"plat":
			_spawn_plat(data, nodes, entry)
		"mover":
			_spawn_mover(data, nodes, entry)
		"hazard":
			_spawn_hazard(data, nodes, entry)
		"wind":
			_spawn_wind(data, nodes)
		"treat":
			var treat: Dictionary = data
			var i := int(treat.i)
			if not _taken.has("t%d" % i):
				var sprite := _sprite(_layers.items, "treat_0", Vector2(float(treat.x), -float(treat.y)), "center", 0.78)
				sprite.set_meta("y", -float(treat.y))
				sprite.set_meta("phase", float(treat.x) * 0.045)
				_treats[i] = sprite
				nodes.append(sprite)
				entry["key"] = i
		"puff":
			var puff: Dictionary = data
			var i := int(puff.i)
			if not _taken.has("p%d" % i):
				var sprite := _sprite(_layers.items, "puff", Vector2(float(puff.x), -float(puff.y)), "center", 0.72)
				sprite.set_meta("phase", float(puff.n) * 0.8)
				_puffs[i] = sprite
				nodes.append(sprite)
				entry["key"] = i
		"smoke":
			var line := Line2D.new()
			var points := PackedVector2Array()
			var path: Array = data
			for k in path.size() - 1:
				var a: Vector2 = path[k]
				var b: Vector2 = path[k + 1]
				for step in 8:
					var f := float(step) / 8.0
					points.append(a.lerp(b, f) + Vector2(0.0, sin(f * TAU) * 5.0))
			points.append(path[-1])
			line.points = points
			line.width = 11.0
			line.default_color = Color(1.0, 0.5, 0.78, 0.34)
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			line.begin_cap_mode = Line2D.LINE_CAP_ROUND
			line.end_cap_mode = Line2D.LINE_CAP_ROUND
			line.antialiased = true
			_layers.items.add_child(line)
			_layers.items.move_child(line, 0)
			nodes.append(line)
		"dig":
			var dig: Dictionary = data
			var sprite := _sprite(_layers.deco, "hole" if _taken.has("d%d" % int(dig.trail)) else "mound", Vector2(float(dig.x), -float(dig.y) + 5.0))
			_digs[int(dig.trail)] = sprite
			nodes.append(sprite)
		"bone":
			_spawn_bone(data, nodes, entry)
		"power":
			var power: Dictionary = data
			var i := int(power.i)
			if not _taken.has("w%d" % i):
				var sprite := _sprite(_layers.items, "power_" + str(power.id), Vector2(float(power.x), -float(power.y)), "center", 0.95)
				sprite.set_meta("y", -float(power.y))
				_powers[i] = sprite
				nodes.append(sprite)
				entry["key"] = i
		"friend_spot":
			var spot: Dictionary = data
			var sit := tex("friend_%s_sit" % str(spot.id))
			if sit != null and str(spot.id) != _friend_id:
				var sprite := Sprite2D.new()
				sprite.texture = sit
				sprite.centered = false
				sprite.offset = Vector2(-sit.get_width() * 0.5, -sit.get_height())
				sprite.scale = Vector2.ONE * (56.0 / sit.get_height())
				sprite.scale.x *= -1.0
				sprite.position = Vector2(float(spot.x), -float(spot.y) + 4.0)
				_layers.friends.add_child(sprite)
				_friend_spots[str(spot.id)] = sprite
				nodes.append(sprite)
		"flowers":
			var at: Vector2 = data
			var lavender := _themed and posmod(int(at.x / 190.0), 2) == 1
			nodes.append(_sprite(_layers.deco, "lavender" if lavender else "flowers", Vector2(at.x, -at.y + 4.0), "foot", 0.5))
		"garland":
			nodes.append(_painter("back", Vector2(float(data), -ground_at(float(data) + 200.0)), _paint_garland))
		"flag":
			var x := float(data)
			var sprite := _sprite(_layers.deco, "flag", Vector2(x, -maxf(ground_at(x), 0.0) + 5.0), "foot", 0.85)
			nodes.append(sprite)
	if not nodes.is_empty():
		_live.append(entry)


func _retire(entry: Dictionary) -> void:
	var key := int(entry.key)
	if key >= 0:
		match str(entry.kind):
			"treat": _treats.erase(key)
			"puff": _puffs.erase(key)
			"bone": _bones.erase(key)
			"power": _powers.erase(key)
			"hazard": _hazards.erase(key)
			"plat": _plats.erase(key)
			"mover": _movers.erase(key)
	for node: Variant in entry.nodes:
		if is_instance_valid(node):
			(node as Node).queue_free()


func _spawn_block(i: int, nodes: Array[Node]) -> void:
	var block: Dictionary = _blocks[i]
	var top := float(block.top)
	var width := float(block.x1) - float(block.x0)
	var left := -9999.0  # altura do vizinho colado (-9999 = lago ou fim)
	var right := -9999.0
	if i > 0 and absf(float(_blocks[i - 1].x1) - float(block.x0)) < 0.01:
		left = float(_blocks[i - 1].top)
	if i + 1 < _blocks.size() and absf(float(_blocks[i + 1].x0) - float(block.x1)) < 0.01:
		right = float(_blocks[i + 1].top)
	var at := Vector2(float(block.x0), -top)
	nodes.append(_painter("soil", at, _paint_soil.bind(width, top, left, right)))
	if left < top - 0.5 or right < top - 0.5:
		nodes.append(_painter("walls", at, _paint_walls.bind(width, top, left, right)))
	var grass := _painter("grass", at, _paint_grass.bind(width, top, left, right))
	nodes.append(grass)


func _fill_soil(node: Node2D, rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var origin := node.position + rect.position
	node.draw_texture_rect_region(tex("soil"), rect, Rect2(fposmod(origin.x * 3.0, 512.0), fposmod(origin.y * 3.0, 512.0), rect.size.x * 3.0, rect.size.y * 3.0))


func _paint_soil(node: Node2D, width: float, top: float, left: float, right: float) -> void:
	var from := 12.0
	var wall_l := left < -9000.0
	var wall_r := right < -9000.0
	var a := 2.7 if wall_l else 0.0
	var b := width - (2.7 if wall_r else 0.0)
	if not wall_l and left < top - 0.5:
		a = 2.7
		_fill_soil(node, Rect2(0.0, top - left + 12.0, 2.7, DEPTH))
	if not wall_r and right < top - 0.5:
		b = width - 2.7
		_fill_soil(node, Rect2(width - 2.7, top - right + 12.0, 2.7, DEPTH))
	_fill_soil(node, Rect2(a, from, b - a, DEPTH))


func _paint_walls(node: Node2D, width: float, top: float, left: float, right: float) -> void:
	if left < top - 0.5:
		var height := DEPTH if left < -9000.0 else top - left + 14.0
		node.draw_texture_rect_region(tex("soil_left"), Rect2(-16.0 / 3.0, 10.0, 24.0, height), Rect2(0.0, 0.0, 72.0, height * 3.0))
	if right < top - 0.5:
		var height := DEPTH if right < -9000.0 else top - right + 14.0
		node.draw_texture_rect_region(tex("soil_right"), Rect2(width - 56.0 / 3.0, 10.0, 24.0, height), Rect2(0.0, 0.0, 72.0, height * 3.0))


func _paint_grass(node: Node2D, width: float, top: float, left: float, right: float) -> void:
	var y := -40.0 / 3.0
	var cap_l := left < top - 0.5
	var cap_r := right < top - 0.5
	var same_l := absf(left - top) < 0.5
	var same_r := absf(right - top) < 0.5
	var start := 0.0 if same_l else -3.0
	if cap_l:
		var piece := minf(88.0, width * 0.5 + 5.33)
		node.draw_texture_rect_region(tex("ground_left"), Rect2(-16.0 / 3.0, y, piece, 50.0), Rect2(0.0, 0.0, piece * 3.0, 150.0))
		start = -16.0 / 3.0 + piece - 1.5
	var stop := width if same_r else width + 5.0
	var right_x := width + 5.0
	if cap_r:
		var full := width - 245.0 / 3.0  # onde a peça direita inteira começaria
		right_x = maxf(start - 10.67, full)
		stop = right_x + 10.67
	if stop > start:
		var x := float(node.position.x) + start
		node.draw_texture_rect_region(tex("ground_mid"), Rect2(start, y + 0.34, stop - start, 49.32), Rect2(fposmod(x * 3.0, 768.0), 1.0, (stop - start) * 3.0, 148.0))
	if cap_r:
		var full := width - 245.0 / 3.0
		var piece := full + 88.0 - right_x
		node.draw_texture_rect_region(tex("ground_right"), Rect2(right_x, y, piece, 50.0), Rect2((right_x - full) * 3.0, 0.0, piece * 3.0, 150.0))


func _paint_water(node: Node2D, width: float) -> void:
	var from := -18.0
	var span := width + 36.0
	var surface := 12.0
	node.draw_texture_rect_region(tex("water"), Rect2(from, surface - 8.0 / 3.0, span, 373.0 / 3.0),
			Rect2(fposmod((node.position.x + from) * 3.0, 687.0), 0.0, span * 3.0, 373.0))
	node.draw_rect(Rect2(from, surface + 120.0, span, DEPTH), DEEP)


## Corda (ou galho fino) com contorno.
func _rope(node: Node2D, a: Vector2, b: Vector2, width: float = 3.0, color: Color = ROPE, edge: Color = ROPE_DARK) -> void:
	node.draw_line(a, b, edge, width + 2.2, true)
	node.draw_line(a, b, color, width, true)


func _vine(node: Node2D, from: Vector2, to: Vector2, width: float) -> void:
	var points := PackedVector2Array([from, from.lerp(to, 0.45), to])
	for pass_data: Array in [[ROPE_DARK, width + 2.2], [WOOD, width]]:
		var color: Color = pass_data[0]
		node.draw_polyline_colors(points, PackedColorArray([color, color, Color(color, 0.0)]), float(pass_data[1]), true)


func _support(x: float, top: float) -> float:
	var ground := ground_at(x)
	if ground < -900.0 or ground > top - 8.0:
		return -34.0 if ground < -900.0 else ground
	return ground


func _spawn_plat(p: Dictionary, nodes: Array[Node], entry: Dictionary) -> void:
	var i := int(p.i)
	var kind := str(p.kind)
	var x0 := float(p.x0)
	var width := float(p.x1) - x0
	var top := float(p.top)
	var middle := x0 + width * 0.5
	var holder := Node2D.new()
	holder.position = Vector2(x0, -top)
	_layers.plats.add_child(holder)
	nodes.append(holder)
	var info := {"node": holder, "p": p, "sink": 0.0, "press": 9.0, "base": -top, "x": x0}
	match kind:
		"bench":
			if _themed:
				var ground := _support(middle, top)
				if top - ground > 44.0:
					_child_painter(holder, _paint_posts.bind(width, top - ground))
				_child_painter(holder, _paint_crates.bind(width, clampf(top - maxf(ground, -34.0) + 2.0, 27.0, 38.0)))
			else:
				var under := _child_painter(holder, _paint_bench_legs.bind(width, top, x0))
				under.name = "Legs"
				_child_painter(holder, _paint_bench.bind(width))
		"plank":
			_child_painter(holder, _paint_balcony.bind(width) if _themed else _paint_plank.bind(width))
			nodes.append(_stakes(middle, width, top))
		"leaf":
			if _themed:
				_child_painter(holder, _paint_roof.bind(width))
				nodes.append(_stakes(middle, width, top))
			else:
				_child_painter(holder, _paint_leaf.bind(width))
				var ground := _support(middle, top)
				var trunk := _painter("back", Vector2(middle, -ground), _paint_trunk.bind(top - 30.0 - ground))
				nodes.append(trunk)
		"awning":
			var ground := _support(middle, top)
			if top - ground > 44.0 or ground < -20.0:
				_child_painter(holder, _paint_posts.bind(width, top - ground))
			var sprite := _sprite(holder, "awning", Vector2(width * 0.5, 0.0), "surface")
			sprite.offset = _top_offset("awning")
			sprite.scale.x *= (width + 14.0) / (float(_size("awning").x) / 3.0)
			info["sprite"] = sprite
		"seesaw":
			var base := _sprite(holder, "seesaw_base", Vector2(width * 0.5, 14.0), "foot", 0.8)
			base.name = "Base"
			var board := _sprite(holder, "seesaw_board", Vector2(width * 0.5, -1.0), "surface")
			board.offset = Vector2(-137.5, -24.0)
			board.scale.x *= (width + 24.0) / (275.0 / 3.0)
			board.rotation = -0.085
			info["sprite"] = board
		"flower":
			# No chão o girassol é baixo e o miolo fica um pouco acima da calçada; no alto pousa-se no miolo.
			var high := top > 20.0
			var tall := 0.62 if high else 0.52
			var name := _only("flower")
			var sprite := _sprite(holder, name, Vector2.ZERO, "surface")
			sprite.offset = _top_offset(name)
			sprite.scale = Vector2((width + 14.0) / (float(_size(name).x) / 3.0) / 3.0, tall / 3.0)
			var lift := (float(_size(name).y) - _anchor(name, "surface").y) * tall / 3.0
			sprite.position = Vector2(width * 0.5, 0.0 if high else 3.0 - lift)
			info["sprite"] = sprite
			info["tall"] = sprite.scale.y
			if high:
				var post_x := middle
				nodes.append(_painter("back", Vector2(post_x, -top), _paint_column.bind(maxf(top - _support(post_x, top) - lift + 8.0, 10.0), lift - 4.0)))
		"cracked":
			_child_painter(holder, _paint_cracked.bind(width))
			nodes.append(_stakes(middle, width, top - 8.0))
		"lily":
			if _themed:
				var sprite := _sprite(holder, "boat", Vector2(width * 0.5, 0.0), "surface")
				sprite.offset = _top_offset("boat")
				sprite.scale.x *= (width + 12.0) / (float(_size("boat").x) / 3.0)
			else:
				var sprite := _sprite(holder, "lily", Vector2(width * 0.5, 0.0), "surface")
				sprite.offset = Vector2(-100.0, -37.0)
				sprite.scale.x *= (width + 10.0) / 67.0
		_:
			if top > 6.0:
				nodes.append(_stakes(middle, width, top))
			var sprite := _sprite(holder, "raft", Vector2(width * 0.5, 0.0), "surface")
			sprite.offset = Vector2(-150.0, -20.0)
			sprite.scale.x *= (width + 8.0) / 100.0
	_plats[i] = info
	entry["key"] = i


func _size(name: String) -> Vector2i:
	var size: Array = _art.get(_res(name), {}).get("size", [3, 3])
	return Vector2i(int(size[0]), int(size[1]))


## Deslocamento do desenho para o topo pisável ficar na origem, centrado.
func _top_offset(name: String) -> Vector2:
	return Vector2(-float(_size(name).x) * 0.5, -_anchor(name, "surface").y)


func _child_painter(parent: Node2D, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	node.draw.connect(painter.bind(node))
	parent.add_child(node)
	return node


func _three(node: Node2D, skin: String, from: float, span: float, y: float, cap: float, mid_px: float, height_px: float, tiled: bool) -> void:
	var h := height_px / 3.0
	var cw := minf(cap / 3.0, span * 0.5)
	node.draw_texture_rect_region(tex(skin + "_left"), Rect2(from, y + 0.34, cw, h - 0.68), Rect2(0.0, 1.0, cw * 3.0, height_px - 2.0))
	var right := from + span - cw
	var middle := right + 10.67 - (from + cw)
	if middle > 0.0:
		var source := middle * 3.0 if tiled else mid_px
		node.draw_texture_rect_region(tex(skin + "_mid"), Rect2(from + cw, y + 0.34, middle, h - 0.68), Rect2(0.0, 1.0, source, height_px - 2.0))
	node.draw_texture_rect_region(tex(skin + "_right"), Rect2(right, y + 0.34, cw, h - 0.68), Rect2(cap - cw * 3.0, 1.0, cw * 3.0, height_px - 2.0))


func _paint_bench(node: Node2D, width: float) -> void:
	_three(node, "bench", -5.0, width + 10.0, -2.0, 91.0, 172.0, 104.0, true)


## Pernas compridas quando o banco está alto: ferro até o chão (ou para dentro do lago).
func _paint_bench_legs(node: Node2D, width: float, top: float, x0: float) -> void:
	for x: float in [9.0, width - 8.0]:
		var ground := _support(x0 + x, top)
		var bottom := top - ground + 3.0
		if bottom > 34.0:
			_rope(node, Vector2(x, 24.0), Vector2(x, bottom), 4.6, IRON, IRON_DARK)
			node.draw_line(Vector2(x - 6.0, bottom - 1.0), Vector2(x + 6.0, bottom - 1.0), IRON_DARK, 4.0, true)
			if bottom > 70.0:
				node.draw_line(Vector2(x - 5.0, bottom * 0.55), Vector2(x + 5.0, bottom * 0.55), IRON_DARK, 3.0, true)


## Estacas de píer sob uma plataforma fixa: descem até o chão ou entram na água (a água desenha por cima).
func _stakes(middle: float, width: float, top: float) -> Node2D:
	var ground := ground_at(middle)
	var length := top - (ground if ground > -900.0 else -34.0) + 6.0
	return _painter("back", Vector2(middle, -top), _paint_stakes.bind(width, maxf(length, 20.0)))


func _paint_stakes(node: Node2D, width: float, length: float) -> void:
	var post := tex("post")
	var size := post.get_size() / 3.0
	for x: float in [-width * 0.5 + 11.0, width * 0.5 - 11.0]:
		var cap := minf(length + 7.0, size.y - 6.0)
		node.draw_texture_rect_region(post, Rect2(x - size.x * 0.5, -7.0, size.x, cap), Rect2(0.0, 0.0, post.get_width(), cap * 3.0))
		var rest := length - (cap - 7.0)
		if rest > 0.0:
			var mid := tex("post_mid")
			node.draw_texture_rect_region(mid, Rect2(x - size.x * 0.5, cap - 7.5, size.x, rest + 0.5), Rect2(0.0, 0.0, mid.get_width(), (rest + 0.5) * 3.0))


## Caixotes: a fileira do topo vai até o chão quando é baixa (nunca parece que dá para passar por dentro).
func _paint_crates(node: Node2D, width: float, height: float) -> void:
	var span := width + 8.0
	var count := maxi(1, roundi(span / 46.0))
	var each := span / float(count)
	for n in count:
		var part := "crates_mid"
		if n == 0:
			part = "crates_left"
		elif n == count - 1:
			part = "crates_right"
		node.draw_texture_rect(tex(part), Rect2(-4.0 + each * n - 0.5, -1.0, each + 1.0, height), false)


func _paint_balcony(node: Node2D, width: float) -> void:
	_three(node, "balcony", -10.0, width + 20.0, -23.0 / 3.0, 122.0, 168.0, 149.0, true)


func _paint_roof(node: Node2D, width: float) -> void:
	_three(node, "roof", -9.0, width + 18.0, -7.0 / 3.0, 90.0, 162.0, 72.0, true)


func _paint_cracked(node: Node2D, width: float) -> void:
	_three(node, "cracked", -6.0, width + 12.0, -26.0 / 3.0, 91.0, 214.0, 95.0, false)


## Coluna simples (pedra na rua, estaca na praça) sob um girassol alto.
func _paint_column(node: Node2D, length: float, from: float) -> void:
	var post := tex("post")
	var size := post.get_size() / 3.0
	var y := from
	var cap := minf(length, size.y)
	node.draw_texture_rect_region(post, Rect2(-size.x * 0.5, y, size.x, cap), Rect2(0.0, 0.0, post.get_width(), cap * 3.0))
	if length > cap:
		var mid := tex("post_mid")
		node.draw_texture_rect_region(mid, Rect2(-size.x * 0.5, y + cap - 0.5, size.x, length - cap + 0.5), Rect2(0.0, 0.0, mid.get_width(), (length - cap + 0.5) * 3.0))


## Braço de madeira num poste que sobe do chão: onde as cestas, o vaso e a placa se penduram (nada pende do céu).
## A origem é o ponto da corda; o poste fica `reach` u à esquerda e desce `drop` u.
func _paint_crane(node: Node2D, reach: float, drop: float) -> void:
	_rope(node, Vector2(-reach, -6.0), Vector2(-reach, drop), 9.0, WOOD)
	_rope(node, Vector2(-reach - 6.0, -6.0), Vector2(14.0, -6.0), 7.0, WOOD)
	_rope(node, Vector2(-reach, 24.0), Vector2(-reach + 26.0, -4.0), 4.0, WOOD)
	node.draw_circle(Vector2(0.0, -2.0), 6.0, IRON_DARK)
	node.draw_circle(Vector2(0.0, -2.0), 3.6, Color("a9adb8"))


func _crane(x: float, y: float, reach: float) -> Node2D:
	var ground := ground_at(x - reach)
	var drop := y - (ground if ground > -900.0 else -40.0) + 4.0
	return _painter("back", Vector2(x, -y), _paint_crane.bind(reach, drop))


func _paint_plank(node: Node2D, width: float) -> void:
	_three(node, "plank", -6.0, width + 12.0, -26.0 / 3.0, 91.0, 214.0, 95.0, false)


func _paint_leaf(node: Node2D, width: float) -> void:
	_three(node, "leaf", -9.0, width + 18.0, -13.0, 133.0, 367.0, 182.0, true)


func _paint_trunk(node: Node2D, length: float) -> void:
	if length > 0.0:
		node.draw_texture_rect_region(tex("trunk"), Rect2(-17.0, -length, 34.0, length), Rect2(0.0, 0.0, 146.0, length * 3.0 * 146.0 / 102.0))
	node.draw_texture_rect(tex("trunk_base"), Rect2(-17.0, -22.0, 34.0, 27.5), false)


func _paint_posts(node: Node2D, width: float, height: float) -> void:
	for x: float in [width * 0.5 - (width + 14.0) * 0.31, width * 0.5 + (width + 14.0) * 0.31]:
		_rope(node, Vector2(x, 36.0), Vector2(x, height + 3.0), 6.0, WOOD)


## Varal de bandeirinhas alto, só enfeite da reta final (bem acima de qualquer obstáculo).
func _paint_garland(node: Node2D) -> void:
	var colors := [Color("e8483f"), Color("f4b62c"), Color("3f9be0"), Color("52b84e"), Color("f0782c")]
	for span in 2:
		var a := Vector2(float(span) * 230.0, -218.0)
		var b := a + Vector2(230.0, 0.0)
		var line := PackedVector2Array()
		for n in 17:
			var f := float(n) / 16.0
			line.append(a.lerp(b, f) + Vector2(0.0, 4.0 * f * (1.0 - f) * 22.0))
		node.draw_polyline(line, ROPE_DARK, 2.4, true)
		for n in range(1, 16, 2):
			var at := line[n]
			var tri := PackedVector2Array([at + Vector2(-9.0, 0.0), at + Vector2(9.0, 0.0), at + Vector2(0.0, 19.0)])
			node.draw_colored_polygon(tri, colors[(n / 2 + span) % colors.size()])
			node.draw_polyline(PackedVector2Array([tri[0], tri[2], tri[1]]), ROPE_DARK, 1.4, true)


func _spawn_mover(m: Dictionary, nodes: Array[Node], entry: Dictionary) -> void:
	var i := int(m.i)
	var x0 := float(m.x0)
	var width := float(m.x1) - x0
	var holder := Node2D.new()
	holder.position = Vector2(x0, -float(m.a))
	_layers.plats.add_child(holder)
	var info := {"node": holder, "m": m}
	if _themed:
		# Cesta de roldana: a corda sobe até o braço de um poste, sempre acima do ponto mais alto da cesta.
		var sprite := _sprite(holder, "basket", Vector2(width * 0.5, 0.0), "surface")
		sprite.offset = _top_offset("basket")
		var tall := 1.2
		sprite.scale = Vector2((width + 16.0) / (float(_size("basket").x) / 3.0) / 3.0, tall / 3.0)
		var knot_u := (_anchor("basket", "surface").y - _anchor("basket", "knot").y) * tall / 3.0
		var high := maxf(float(m.a), float(m.b)) + knot_u + 26.0
		var rope := _child_painter(holder, _paint_basket_rope.bind(width * 0.5, knot_u, high))
		rope.show_behind_parent = true
		info["rope"] = rope
		nodes.append(_crane(x0 + width * 0.5, high, width * 0.5 + 20.0))
	else:
		var sx := (width + 8.0) / 100.0
		var knot := Vector2(width * 0.5, -62.0)
		_child_painter(holder, func(node: Node2D) -> void:
			for x: float in [7.0, width - 7.0]:
				_rope(node, Vector2(x, -1.0), knot, 2.0))
		info["balloons"] = _sprite(holder, "balloons", knot, "knot", 2.1)
		var sprite := _sprite(holder, "raft", Vector2(width * 0.5, 0.0), "surface")
		sprite.offset = Vector2(-150.0, -20.0)
		sprite.scale.x *= sx
	_movers[i] = info
	nodes.append(holder)
	entry["key"] = i


## Da roldana (altura fixa `high`) até o nó da cesta: redesenhada quando a cesta sobe ou desce.
func _paint_basket_rope(node: Node2D, at: float, knot: float, high: float) -> void:
	var holder := node.get_parent() as Node2D
	var from_y := -(high + holder.position.y)
	_rope(node, Vector2(at, from_y), Vector2(at, -knot + 2.0), 3.0)


## Vento de pétalas: a fita clara, pétalas subindo e a saída de ar no chão.
func _spawn_wind(wind: Dictionary, nodes: Array[Node]) -> void:
	var x0 := float(wind.x0)
	var x1 := float(wind.x1)
	var holder := Node2D.new()
	holder.position = Vector2(x0, 0.0)
	_layers.back.add_child(holder)
	nodes.append(holder)
	var span := x1 - x0
	var count := maxi(2, int(span / 90.0))
	var gust := tex(_only("gust"))
	var ribbons: Array[Sprite2D] = []
	for n in count:
		var sprite := Sprite2D.new()
		sprite.texture = gust
		sprite.centered = false
		sprite.offset = Vector2(-gust.get_width() * 0.5, -gust.get_height())
		sprite.scale = Vector2(1.0 / 3.0, (float(wind.top) + 30.0) / gust.get_height())
		sprite.position = Vector2(span * (float(n) + 0.5) / float(count), 24.0)
		holder.add_child(sprite)
		ribbons.append(sprite)
	var petals: Array[Sprite2D] = []
	for n in int(span / 22.0):
		var petal := _sprite(holder, _only("petal_%d" % (n % 5)), Vector2.ZERO, "center", 0.95)
		petal.set_meta("x", fmod(float(n) * 137.0, maxf(span - 16.0, 1.0)) + 8.0)
		petal.set_meta("phase", fmod(float(n) * 0.381, 1.0))
		petals.append(petal)
	for x: float in [x0 - 16.0, x1 + 16.0]:
		var ground := ground_at(x)
		if ground > -900.0:
			nodes.append(_sprite(_layers.deco, _only("vent"), Vector2(x, -ground + 6.0), "foot"))
	holder.set_meta("ribbons", ribbons)
	holder.set_meta("petals", petals)
	holder.set_meta("top", float(wind.top))
	_winds.append(holder)


func _animate_winds() -> void:
	var i := _winds.size() - 1
	while i >= 0:
		if not is_instance_valid(_winds[i]):
			_winds.remove_at(i)
			i -= 1
			continue
		var holder := _winds[i]
		var top: float = holder.get_meta("top")
		var n := 0
		for ribbon: Sprite2D in holder.get_meta("ribbons"):
			ribbon.modulate.a = 0.75 if reduced else 0.6 + 0.3 * sin(_time * 4.0 + float(n) * 1.7)
			n += 1
		for petal: Sprite2D in holder.get_meta("petals"):
			var f := fposmod(float(petal.get_meta("phase")) + (0.0 if reduced else _time * 0.55), 1.0)
			petal.position = Vector2(float(petal.get_meta("x")) + sin(f * TAU * 2.0) * 9.0, 14.0 - f * (top + 14.0))
			petal.rotation = f * 7.0
			petal.modulate.a = clampf((1.0 - f) * 3.0, 0.0, 1.0)
		i -= 1


func _spawn_bone(item: Dictionary, nodes: Array[Node], entry: Dictionary) -> void:
	var i := int(item.i)
	if _taken.has("b%d" % i):
		return
	var holder := Node2D.new()
	holder.position = Vector2(float(item.x), -float(item.y))
	holder.set_meta("y", holder.position.y)
	_layers.items.add_child(holder)
	var glow := Sprite2D.new()
	glow.texture = _dot
	glow.modulate = Color(1.0, 0.9, 0.35, 0.75)
	glow.scale = Vector2.ONE * 1.25
	holder.add_child(glow)
	var rays := _child_painter(holder, func(node: Node2D) -> void:
		for n in 8:
			var angle := TAU * float(n) / 8.0
			var tip := Vector2(cos(angle), sin(angle))
			var side := tip.orthogonal() * 3.2
			node.draw_colored_polygon(PackedVector2Array([tip * 16.0 + side, tip * (38.0 if n % 2 == 0 else 30.0), tip * 16.0 - side]), Color(1.0, 0.95, 0.55, 0.85)))
	rays.name = "Rays"
	_sprite(holder, "bone", Vector2.ZERO, "center", 0.9)
	_bones[i] = holder
	nodes.append(holder)
	entry["key"] = i


func _spawn_hazard(h: Dictionary, nodes: Array[Node], entry: Dictionary) -> void:
	var i := int(h.i)
	var kind := str(h.kind)
	var x := float(h.x)
	var y := float(h.y)
	var skin := str(h.skin)
	var info := {"h": h, "kind": kind}
	var node: Node2D
	match skin:
		"rose_pot":
			node = _sprite(_layers.hazards, "rose_pot", Vector2(x, -y + 4.0), "foot", 0.8)
		"snail":
			node = _sprite(_layers.hazards, "snail_0", Vector2(x, -y + 4.0), "foot", 0.85)
		"barrel":
			node = _sprite(_layers.hazards, "barrel", Vector2(x, -y - 17.0), "center")
		"laundry":
			node = _sprite(_layers.hazards, "laundry", Vector2(x, -y + 3.0))
		"flower_hanging":
			node = _sprite(_layers.hazards, "flower_hanging", Vector2(x, -y - 26.0))
			nodes.append(_crane(x, y + 26.0 + 80.0, 40.0))
		"shop_sign":
			node = _sprite(_layers.hazards, "shop_sign", Vector2(x, -y - 26.0))
			nodes.append(_crane(x, y + 26.0 + 100.0, 40.0))
		"sprinkler":
			node = Node2D.new()
			node.position = Vector2(x, -y)
			_layers.hazards.add_child(node)
			var can := _sprite(node, "sprinkler_0", Vector2(0.0, -86.0), "center")
			info["can"] = can
			info["rain"] = _child_painter(node, _paint_rain)
			node.visible = false
			# O regador anda com o trecho (como os pombos): quem o carrega é um pombo, senão boiaria sozinho.
			info["carrier"] = _sprite(node, "pigeon_0", Vector2(4.0, -128.0), "center", 0.95)
		"thorns":
			node = _sprite(_layers.hazards, "thorns", Vector2(x, -y + 4.0), "foot", 0.9)
		"armadillo":
			node = _sprite(_layers.hazards, "armadillo_0", Vector2(x, -y + 4.0), "foot")
		"log":
			node = _sprite(_layers.hazards, "log", Vector2(x, -y - 17.0), "center")
		"moss":
			node = _sprite(_layers.hazards, "moss", Vector2(x, -y + 3.0))
		"honey":
			node = _sprite(_layers.hazards, "honey", Vector2(x, -y - 26.0))
			nodes.append(_crane(x, y + 26.0 + 78.0, 40.0))
		"house":
			node = _sprite(_layers.hazards, "house", Vector2(x, -y - 26.0))
			nodes.append(_crane(x, y + 26.0 + float(_size("house").y) / 3.0 - 6.0, 40.0))
		"owl":
			node = Node2D.new()
			node.position = Vector2(x, -y)
			_layers.hazards.add_child(node)
			info["owl"] = _sprite(node, "owl_0", Vector2(-6.0, -58.0), "eye", 1.1)
			node.visible = false
		"bee":
			node = _sprite(_layers.hazards, "bee_0", Vector2(x, -y - 12.0), "center", 1.3)
			nodes.append(_painter("back", Vector2(x, -y), _paint_bee_path.bind(float(h.amp))))
		_:
			match kind:
				"pot":
					node = _sprite(_layers.hazards, "pot", Vector2(x, -y + 4.0))
				"hedgehog":
					node = _sprite(_layers.hazards, "hedgehog_0", Vector2(x, -y + 4.0))
				"ball":
					node = _sprite(_layers.hazards, "ball", Vector2(x, -y - 15.0), "size")
					(node as Sprite2D).offset = Vector2(-50.5, -50.0)
				"bunting":
					node = _painter("hazards", Vector2(x, -y), _paint_bunting)
				"branch":
					node = _painter("hazards", Vector2(x, -y - 30.0), _paint_branch)
				"hive":
					node = _painter("hazards", Vector2(x, -y - 30.0), _paint_hive)
				_:
					node = Node2D.new()
					node.position = Vector2(x, -y)
					_layers.hazards.add_child(node)
					var birds: Array[Sprite2D] = []
					for k in 3:
						birds.append(_sprite(node, "pigeon_0", Vector2([0.0, 34.0, 66.0][k], [-42.0, -72.0, -100.0][k]), "center", 0.95 - 0.08 * float(k)))
					info["birds"] = birds
					node.visible = false
	info["node"] = node
	_hazards[i] = info
	nodes.append(node)
	entry["key"] = i
	if bool(h.get("sign", false)) and kind != "bee":
		var up := kind in ["pot", "hedgehog", "ball"]
		var sx := _sign_x(h)
		if sx > -9000.0:
			nodes.append(_sprite(_layers.deco, "sign_up" if up else "sign_down", Vector2(sx, -ground_at(sx) + 5.0), "foot", 0.82))


## Caminho pontilhado do abelhão: de baixo até em cima.
func _paint_bee_path(node: Node2D, amp: float) -> void:
	var y := -4.0
	while y > -amp - 26.0:
		node.draw_circle(Vector2(0.0, y), 3.4, Color(0.35, 0.18, 0.02, 0.55))
		node.draw_circle(Vector2(0.0, y), 2.2, Color(1.0, 0.95, 0.6, 0.95))
		y -= 12.0


## Chuva do regador: um leque de água clara e gotas redondas (recortadas do próprio desenho) que param na altura da
## cabeça do Tiro em pé; embaixo fica livre, é por ali que se passa agachado.
func _paint_rain(node: Node2D) -> void:
	# O pombo segura o regador pela alça com duas cordinhas finas.
	for x: float in [-4.0, 10.0]:
		node.draw_line(Vector2(3.0, -122.0), Vector2(x, -96.0), Color("5a3418"), 1.2, true)
	node.draw_colored_polygon(PackedVector2Array([Vector2(-14.0, -90.0), Vector2(-4.0, -86.0), Vector2(22.0, -28.0),
			Vector2(-36.0, -28.0)]), Color(0.55, 0.84, 1.0, 0.3))
	var drop := tex("sprinkler_0")
	for n in 20:
		var f := fposmod(_time * 1.5 + float(n) * 0.173, 1.0)
		var lane := float(n % 5)
		var at := Vector2(lerpf(-9.0 - lane * 1.2, -34.0 + lane * 13.0, f), lerpf(-86.0, -36.0, f))
		var big := 6.0 + float(n % 3)
		node.draw_texture_rect_region(drop, Rect2(at, Vector2(big, big * 1.55)), RAIN_DROP,
				Color(1, 1, 1, minf(1.0, (1.0 - f) * 4.0)))


## Lugar da placa: ~1 s de corrida antes do ponto do encontro, em chão livre (nunca atrás de banco, toldo ou outro
## obstáculo). -9999 = não há lugar limpo.
func _sign_x(h: Dictionary) -> float:
	var meet := float(h.x) if float(h.vx) == 0.0 else LeashCourse.hazard_x(h, float(h.get("t_col", h.t_start)))
	var ideal := meet - float((w.chunks[0] as Dictionary).speed) * 1.05
	for step: int in [0, -1, 1, -2, 2, -3, 3, -4, 4, -5]:
		var x := ideal + float(step) * 18.0
		var top := ground_at(x)
		if top < -900.0 or absf(ground_at(x - 18.0) - top) > 1.0 or absf(ground_at(x + 18.0) - top) > 1.0:
			continue
		var clear := true
		for p: Dictionary in w.plats:
			if x > float(p.x0) - 22.0 and x < float(p.x1) + 22.0 and float(p.top) - top < 90.0:
				clear = false
		for other: Dictionary in w.hazards:
			if other != h and absf(float(other.x) - x) < 56.0:
				clear = false
		if clear:
			return x
	return -9999.0


## Bandeirinhas entre dois postes: os postes são esticados por código para as bandeiras ficarem na altura de passar agachado.
func _paint_bunting(node: Node2D) -> void:
	var texture := tex("bunting")
	node.draw_texture_rect_region(texture, Rect2(-48.0, -71.0, 96.0, 37.33), Rect2(2.0, 2.0, 288.0, 112.0))
	node.draw_texture_rect_region(texture, Rect2(-48.0, -33.67, 96.0, 25.0), Rect2(2.0, 118.0, 288.0, 16.0))
	node.draw_texture_rect_region(texture, Rect2(-48.0, -8.67, 96.0, 10.0), Rect2(2.0, 131.0, 288.0, 30.0))


func _paint_branch(node: Node2D) -> void:
	var from := Vector2(-35.0, -70.0)
	var bend := Vector2(-58.0, -96.0)
	_vine(node, bend, Vector2(-66.0, -215.0), 9.0)
	_rope(node, from, bend, 10.0, WOOD)
	node.draw_texture_rect(tex("branch"), Rect2(-46.2, -80.7, 92.7, 81.0), false)


func _paint_hive(node: Node2D) -> void:
	_vine(node, Vector2(-3.0, -72.0), Vector2(-3.0, -215.0), 3.2)
	node.draw_texture_rect(tex("hive"), Rect2(-40.7, -79.7, 81.0, 80.0), false)


# --- Personagens ---------------------------------------------------------------------------------------------------

func _build_actors() -> void:
	_lais_shadow = _shadow_sprite(_layers.lais)
	_lais = Node2D.new()
	_lais.name = "LeashLais"
	_layers.lais.add_child(_lais)
	_lais_body = _sprite(_lais, "lais_run_0", Vector2.ZERO)
	_line_edge = _leash_line(4.6, Color("5a130f"))
	_line = _leash_line(2.6, Color("e0362c"))
	_line.name = "LeashLine"
	_points.resize(16)
	_shadow = _shadow_sprite(_layers.tiro)
	_tiro = Node2D.new()
	_tiro.name = "LeashTiro"
	_layers.tiro.add_child(_tiro)
	_body = _sprite(_tiro, "tiro_run_0", Vector2.ZERO)
	_bubble = _sprite(_layers.tiro, "bubble", Vector2.ZERO, "center", 1.05)
	_bubble.name = "LeashBubble"
	_bubble.visible = false
	var buddy: Dictionary = plan.get("buddy", {})
	_buddy_id = str(buddy.get("id", ""))
	if _buddy_id != "":
		_buddy = _dog_sprite(_buddy_id)
		_buddy.name = "LeashBuddyDog"
	for spot: Dictionary in w.friends:
		_friend_names[str(spot.id)] = []


func _leash_line(width: float, color: Color) -> Line2D:
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	_layers.leash.add_child(line)
	return line


func _shadow_sprite(layer: Node) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _soft
	layer.add_child(sprite)
	return sprite


func _dog_frames(id: String) -> Array:
	if not _friend_names.has(id) or (_friend_names[id] as Array).is_empty():
		var names: Array = []
		for n in 4:
			names.append("friend_%s_run_%d" % [id, n])
		_friend_names[id] = names
	return _friend_names[id]


func _dog_sprite(id: String) -> Sprite2D:
	var names := _dog_frames(id)
	var sprite := _sprite(_layers.friends, str(names[0]), Vector2.ZERO, "foot", 0.92)
	return sprite


func tiro_position() -> Vector2:
	return _tiro.position


func frame_name() -> String:
	return _frame


func hand_position() -> Vector2:
	return _points[0] if _points.size() > 0 else Vector2.ZERO


func _set_frame(name: String) -> void:
	if name == _frame:
		return
	_frame = name
	_body.texture = tex(name)
	_body.offset = -_anchor(name, "foot")


func _tiro_name(x: float, vy: float) -> String:
	if run.state == "rescue":
		return "tiro_wet"
	if _hurt_t < 0.42:
		return "tiro_hurt"
	if not run.grounded:
		if run.in_wind:
			return "tiro_fly"
		if _flying and vy > -120.0:
			return "tiro_fly"
		if _flip_t < FLIP:
			return FLIP_POSE
		if _jump_t < 0.07 and vy > 0.0:
			return "tiro_takeoff"
		if vy > 190.0:
			return "tiro_rise"
		if vy > -190.0:
			return "tiro_apex"
		return "tiro_fall"
	if run.ducking:
		if _duck_t < 0.24:
			return "tiro_slide"
		return "tiro_crawl_1" if int(x / 17.0) % 2 == 1 else "tiro_crawl_0"
	if _dig_t < 0.34:
		return "tiro_dig"
	if _land_t < 0.085:
		return "tiro_land"
	if _sniff_t < 0.3:
		return "tiro_sniff"
	return _run_names[int(x / 12.0) % 8]


## Um quadro desenhado: `x`/`y` = posição interpolada do Tiro, `t` = relógio interpolado, `ending` = segundos da chegada.
func sync(x: float, y: float, vy: float, t: float, cam_x: float, delta: float, ending: float) -> void:
	_now = t
	_time += delta
	_flip_t += delta
	_land_t += delta
	_hurt_t += delta
	_dig_t += delta
	_sniff_t += delta
	_jump_t += delta
	_duck_t = _duck_t + delta if run.ducking else 0.0
	var ahead := cam_x + AHEAD
	while _next < _queue.size() and float(_queue[_next].x0) < ahead:
		_spawn(_queue[_next])
		_next += 1
	var behind := cam_x - BEHIND
	var i := 0
	while i < _live.size():
		var entry := _live[i]
		if float(entry.x1) < behind:
			_retire(entry)
			_live[i] = _live[-1]
			_live.pop_back()
			continue
		if entry.has("sway") and not reduced:
			var water: Node2D = entry.nodes[0]
			water.position.x = float(entry.sway) + sin(_time * 1.6 + float(entry.sway)) * 3.0
		i += 1
	_animate(t, cam_x, delta)
	_sync_actors(x, y, vy, delta, ending)
	_tick_anims(delta)
	_tick_particles(delta)


func _animate(t: float, _cam_x: float, delta: float) -> void:
	var bob := 0.0 if reduced else 1.0
	for k: int in _treats:
		var sprite: Sprite2D = _treats[k]
		var phase := float(sprite.get_meta("phase")) - _time * 5.0
		sprite.position.y = float(sprite.get_meta("y")) + sin(phase) * 2.6 * bob
		var turn := cos(phase * 0.55) if not reduced else 1.0
		var side := absf(turn) < 0.55
		var texture := tex("treat_1" if side else "treat_0")
		if sprite.texture != texture:
			sprite.texture = texture
			sprite.offset = Vector2(-31.0 if side else -40.0, -40.0)
	for k: int in _puffs:
		var sprite: Sprite2D = _puffs[k]
		var pulse := 1.0 + sin(_time * 6.0 - float(sprite.get_meta("phase"))) * 0.1 * bob
		sprite.scale = Vector2.ONE * (0.24 * pulse)
	for k: int in _bones:
		var holder: Node2D = _bones[k]
		holder.position.y = float(holder.get_meta("y")) + sin(_time * 3.0) * 4.0 * bob
		(holder.get_child(1) as Node2D).rotation = _time * 0.7 * bob
	for k: int in _powers:
		var sprite: Sprite2D = _powers[k]
		sprite.position.y = float(sprite.get_meta("y")) + sin(_time * 3.4 + float(k)) * 5.0 * bob
	for k: int in _hazards:
		var info: Dictionary = _hazards[k]
		var h: Dictionary = info.h
		var node: Node2D = info.node
		var skin := str(h.skin)
		if skin == "bee":
			node.position.y = -LeashCourse.hazard_y(h, t) - 12.0
			var buzz := tex("bee_%d" % (int(_time * 14.0) % 2))
			if (node as Sprite2D).texture != buzz:
				(node as Sprite2D).texture = buzz
		if float(h.vx) == 0.0:
			continue
		var moving: float = LeashCourse.hazard_x(h, t)
		node.position.x = moving
		match str(info.kind):
			"hedgehog":
				var name := (str({"snail": "snail_%d", "armadillo": "armadillo_%d"}.get(skin, "hedgehog_%d"))) % (int(moving / 7.0) % 2)
				var texture := tex(name)
				if (node as Sprite2D).texture != texture:
					(node as Sprite2D).texture = texture
			"ball":
				if t >= float(h.t_start):
					node.rotation = moving / 17.0
			_:
				node.visible = t >= float(h.t_start)
				if not node.visible:
					continue
				if skin == "owl":
					# A coruja desce num rasante: bate as asas e balança de leve.
					var owl: Sprite2D = info.owl
					var wings := tex("owl_%d" % (int(_time * 7.0) % 2))
					if owl.texture != wings:
						owl.texture = wings
					owl.position.y = -58.0 + sin(_time * 9.0) * 3.0
				elif skin == "sprinkler":
					var can: Sprite2D = info.can
					var texture := tex("sprinkler_%d" % (int(_time * 8.0) % 2))
					if can.texture != texture:
						can.texture = texture
					(info.rain as Node2D).queue_redraw()
					var carrier: Sprite2D = info.carrier
					var flap := tex("pigeon_%d" % (int(_time * 10.0) % 2))
					if carrier.texture != flap:
						carrier.texture = flap
				else:
					var birds: Array[Sprite2D] = info.birds
					for n in birds.size():
						var texture := tex("pigeon_%d" % (int(_time * 10.0 + float(n)) % 2))
						if birds[n].texture != texture:
							birds[n].texture = texture
						birds[n].position.y = [-42.0, -72.0, -100.0][n] + sin(_time * 8.0 + float(n) * 2.0) * 4.0
	for k: int in _plats:
		var info: Dictionary = _plats[k]
		var p: Dictionary = info.p
		var kind := str(p.kind)
		var on: bool = run.grounded and run.on == k
		var depth := 4.5 if kind == "lily" else (3.0 if kind in ["bench", "plank", "raft"] else 0.0)
		info.sink = lerpf(float(info.sink), depth if on else 0.0, minf(1.0, delta * 14.0))
		var sway := sin(_time * 2.2 + float(p.x0)) * 1.6 * bob if kind in ["lily", "raft"] else 0.0
		var node: Node2D = info.node
		node.position.y = float(info.base) + float(info.sink) + sway
		info.press = float(info.press) + delta
		if kind == "cracked":
			var state := run.plat_state(k)
			node.position.x = float(info.x) + (sin(_time * 62.0) * 2.4 * bob if state == "shake" else 0.0)
			if state == "fall":
				var fall := run.plat_fall(k)
				node.position.y += fall
				node.rotation = minf(0.35, fall * 0.0016)
				node.modulate.a = clampf(1.0 - (fall - 220.0) / 200.0, 0.0, 1.0)
		elif kind == "awning" and info.has("sprite") and float(info.press) >= 0.16:
			var sprite: Sprite2D = info.sprite
			if sprite.texture != tex("awning"):
				sprite.texture = tex("awning")
				sprite.offset = _top_offset("awning")
		elif kind == "flower":
			var sprite: Sprite2D = info.sprite
			var tall: float = info.tall
			# Comprime no toque e volta esticando, como mola.
			var press := float(info.press)
			var squash := 1.0
			if press < 0.09:
				squash = 0.55
			elif press < 0.45 and not reduced:
				squash = 1.0 + sin((press - 0.09) * 26.0) * 0.28 * (1.0 - (press - 0.09) / 0.36)
			sprite.scale.y = tall * squash
		elif kind == "seesaw" and float(info.press) < 1.0:
			var board: Sprite2D = info.sprite
			board.rotation = lerpf(board.rotation, 0.16, minf(1.0, delta * 22.0))
	for k: int in _movers:
		var info: Dictionary = _movers[k]
		(info.node as Node2D).position.y = -LeashCourse.mover_top(info.m, t)
		if info.has("balloons"):
			(info.balloons as Node2D).rotation = sin(_time * 1.9 + float(k)) * 0.07 * bob
		else:
			(info.rope as Node2D).queue_redraw()
	_animate_winds()


func _sync_actors(x: float, y: float, vy: float, delta: float, ending: float) -> void:
	# Laís: corre atrás, no chão da altura dela, e pula sozinha degraus, lagos e obstáculos.
	var lx := x - LAIS_BACK
	var path := _path(lx)
	var ly := path.x
	var name := "lais_run_0"
	if ending > 0.45:
		name = "lais_cheer"
		ly = path.x + (absf(sin(ending * 9.0)) * 9.0 if not reduced else 0.0)
	elif path.y >= 0.0:
		name = "lais_jump" if path.y < 0.55 else "lais_fall"
	elif run.state == "rescue":
		name = "lais_pull"
	else:
		name = _lais_names[int(lx / 15.0) % 8]
		ly += absf(sin(lx / 15.0 * PI * 0.25)) * 2.0
	if _lais_body.texture != tex(name):
		_lais_body.texture = tex(name)
		_lais_body.offset = -_anchor(name, "foot")
	_lais.position = Vector2(lx, -ly + 3.0)
	_place_shadow(_lais_shadow, lx, maxf(ground_at(lx), -999.0), ly, 46.0)
	var hand := _lais.position + (_anchor(name, "hand") - _anchor(name, "foot")) / 3.0
	# Tiro.
	var want := _tiro_name(x, vy) if ending <= 0.0 else (_run_names[int(x / 12.0) % 8] if ending < 0.75 else "tiro_land")
	_set_frame(want)
	var hop := 0.0
	if ending >= 0.75 and not reduced:
		hop = absf(sin((ending - 0.75) * 10.0)) * 14.0
		if hop > 4.0:
			_set_frame("tiro_rise")
	_tiro.position = Vector2(x, -y - hop + 3.0)
	var squash := Vector2.ONE
	var tilt := 0.0
	var spinning := _flip_t < FLIP and _frame == FLIP_POSE
	if run.grounded:
		if _land_t < 0.14 and not reduced:
			var k := 1.0 - _land_t / 0.14
			squash = Vector2(1.0 + 0.12 * k, 1.0 - 0.14 * k)
	elif run.state != "rescue":
		if _jump_t < 0.12 and not reduced:
			var k := 1.0 - _jump_t / 0.12
			squash = Vector2(1.0 - 0.07 * k, 1.0 + 0.1 * k)
		if not spinning:
			tilt = clampf(-vy * 0.00028, -0.2, 0.2)
			if run.in_wind and not reduced:
				tilt = -0.14 + sin(_time * 9.0) * 0.05
			var out := (_flip_t - FLIP) / STRETCH
			if out >= 0.0 and out < 1.0 and not reduced:
				squash = Vector2(1.0 - 0.09 * (1.0 - out), 1.0 + 0.12 * (1.0 - out))
	_tiro.scale = squash
	_tiro.rotation = tilt
	if spinning:
		# Uma volta inteira em torno do meio do corpo, rápida na saída e macia no fim.
		var f := _flip_t / FLIP
		var angle := TAU * (1.0 - pow(1.0 - f, 1.25))
		var center := (_anchor(FLIP_POSE, "center") - _anchor(FLIP_POSE, "foot")) / 3.0
		_tiro.scale = Vector2.ONE
		_tiro.rotation = angle
		_tiro.position += center - center.rotated(angle)
	_sync_flip_fx(delta, spinning)
	_body.modulate.a = 0.45 if run.hurt_left > 0.0 and int(_time * 12.0) % 2 == 0 and _hurt_t >= 0.2 else 1.0
	var surface := _surface(x, y)
	_place_shadow(_shadow, x, surface, y, 52.0)
	_bubble.visible = run.state == "rescue"
	if _bubble.visible:
		_bubble.position = Vector2(x + 2.0, -y - 26.0)
		_bubble.scale = Vector2.ONE * (0.34 * (1.0 + sin(_time * 7.0) * 0.03))
	# Guia: da mão até a coleira, macia; estica quando o Tiro se afasta.
	var collar := _tiro.position + ((_anchor(_frame, "collar") - _anchor(_frame, "foot")) / 3.0 * squash).rotated(_tiro.rotation)
	if spinning:  # na cambalhota a guia vai ao meio da bolinha (atrás dela)
		collar = _tiro.position + ((_anchor(FLIP_POSE, "center") - _anchor(FLIP_POSE, "foot")) / 3.0).rotated(_tiro.rotation)
	var sag := clampf(46.0 - hand.distance_to(collar) * 0.4, 3.0, 22.0)
	var control := (hand + collar) * 0.5 + Vector2(sin(_time * 7.0) * 2.0, sag * 2.0)
	for n in _points.size():
		var f := float(n) / float(_points.size() - 1)
		var point := hand.lerp(control, f).lerp(control.lerp(collar, f), f)
		point.y = minf(point.y, maxf(hand.y, collar.y) + 9.0)
		_points[n] = point
	_line.points = _points
	_line_edge.points = _points
	_sync_dogs(x, y, delta)
	# Poeira das patas.
	if run.grounded and ending <= 0.75:
		_dust_clock += delta
		if _dust_clock >= (0.09 if run.ducking else 0.19):
			_dust_clock = 0.0
			puff_dust(Vector2(x - 18.0, -y + 1.0), 1)


## Rastro (três cópias dos últimos quadros) e anel de ar do pulo duplo; nós fixos, nada é criado por quadro.
func _sync_flip_fx(delta: float, spinning: bool) -> void:
	if spinning:
		_spins.push_front(Vector3(_tiro.position.x, _tiro.position.y, _tiro.rotation))
		if _spins.size() > 7:
			_spins.resize(7)
	elif not _spins.is_empty():
		_spins.pop_back()
	for i in _ghosts.size():
		var at := (i + 1) * 2
		var ghost := _ghosts[i]
		ghost.visible = not reduced and at < _spins.size()
		if ghost.visible:
			ghost.position = Vector2(_spins[at].x, _spins[at].y)
			ghost.rotation = _spins[at].z
			ghost.modulate = Color(1.0, 0.88, 0.55, 0.34 - 0.09 * i)
	_ring_t += delta
	_ring.visible = _ring_t < 0.3 and not reduced
	if _ring.visible:
		_ring.queue_redraw()


func _draw_ring() -> void:
	var f := clampf(_ring_t / 0.3, 0.0, 1.0)
	var grow := 1.0 - (1.0 - f) * (1.0 - f)
	_ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	_ring.draw_arc(Vector2.ZERO, 12.0 + 34.0 * grow, 0.0, TAU, 36, Color(1, 1, 1, 0.95 * (1.0 - f)), 6.0 * (1.0 - f) + 1.5, true)
	_ring.draw_set_transform(Vector2.ZERO)


func _build_flip_fx() -> void:
	_ring = Node2D.new()
	_ring.name = "AirRing"
	_ring.visible = false
	_ring.draw.connect(_draw_ring)
	_layers.leash.add_child(_ring)
	var texture := tex(FLIP_POSE)
	for i in 3:
		var ghost := Sprite2D.new()
		ghost.name = "FlipGhost_%d" % i
		ghost.texture = texture
		ghost.centered = false
		ghost.offset = -_anchor(FLIP_POSE, "foot")
		ghost.scale = Vector2.ONE / 3.0
		ghost.visible = false
		_layers.leash.add_child(ghost)
		_ghosts.append(ghost)


func _place_shadow(shadow: Sprite2D, x: float, surface: float, y: float, width: float) -> void:
	shadow.visible = surface > -900.0
	if not shadow.visible:
		return
	var far := clampf(1.0 - (y - surface) / 190.0, 0.35, 1.0)
	shadow.position = Vector2(x, -surface + 2.0)
	shadow.scale = Vector2(width * far / 64.0, width * far * 0.22 / 64.0)
	shadow.modulate.a = far


## O parceiro e o amigo encontrado correm à frente, pelo chão da altura deles (pulando degraus, lagos e obstáculos).
## Ficam atrás dos obstáculos na ordem de desenho: nunca escondem o que é para desviar.
func _sync_dogs(x: float, _y: float, delta: float) -> void:
	if _buddy != null:
		var bx := x + (BUDDY_AHEAD if _friend != null else FRIEND_AHEAD)
		var path := _path(bx)
		_buddy.position = Vector2(bx, -path.x + 3.0)
		_dog_frame(_buddy, _buddy_id, bx, path.y >= 0.0)
	if _friend != null:
		if run.friend_left <= 0.0:
			_friend_offset += delta * 260.0
		else:
			_friend_offset = move_toward(_friend_offset, FRIEND_AHEAD, delta * 90.0)
		var fx := x + _friend_offset
		var path := _path(fx)
		_friend.position = Vector2(fx, -path.x + 3.0)
		_dog_frame(_friend, _friend_id, fx, path.y >= 0.0)
		if _friend_offset > 340.0:
			_friend.queue_free()
			_friend = null
			_friend_gone = true


func _dog_frame(sprite: Sprite2D, id: String, x: float, air: bool) -> void:
	var names := _dog_frames(id)
	var name := str(names[1 if air else int(x / 19.0) % 4])
	var texture := tex(name)
	if sprite.texture != texture:
		sprite.texture = texture
		sprite.offset = -_anchor(name, "foot")


# --- Acontecimentos ------------------------------------------------------------------------------------------------

func on_event(ev: Dictionary) -> void:
	var kind := str(ev.kind)
	var at := Vector2(float(ev.get("x", run.x)), -float(ev.get("y", run.y)))
	match kind:
		"jump":
			_jump_t = 0.0
			_land_t = 9.0
			_flying = false
			puff_dust(at, 3)
		"double":
			_flip_t = 0.0
			_ring_t = 0.0
			_spins.clear()
			_flying = false
			_ring.position = Vector2(at.x, at.y - 4.0)
			burst(at + Vector2(0.0, -4.0), 6, "leaf", _leaf_color)
			burst(Vector2(run.x, -run.y - 16.0), 4, "star", Color.WHITE)
		"land":
			_land_t = 0.0
			_flip_t = 9.0
			_flying = false
			puff_dust(at, 3)
			var on := int(ev.on)
			if _plats.has(on) and str(_plats[on].p.skin) in ["leaf", "cracked"]:
				burst(at, 5, "leaf", Color("8ccf35"))
		"bounce":
			_flying = true
			_flip_t = 9.0
			for k: int in _plats:
				var p: Dictionary = _plats[k].p
				if str(p.kind) in ["awning", "flower"] and run.x >= float(p.x0) - 14.0 and run.x <= float(p.x1) + 14.0 and absf(float(p.top) - run.y) < 30.0:
					if str(p.kind) == "awning":
						var sprite: Sprite2D = _plats[k].sprite
						sprite.texture = tex("awning_down")
						sprite.offset = Vector2(-124.0, 6.0) if not _themed else _top_offset("awning")
					_plats[k].press = 0.0
			burst(at, 6, "star", Color.WHITE)
			if _themed:
				burst(at, 5, "leaf", Color("ffd23f"))
		"crack":
			var i := int(ev.i)
			if _plats.has(i):
				var p: Dictionary = _plats[i].p
				burst(Vector2((float(p.x0) + float(p.x1)) * 0.5, -float(p.top) + 8.0), 8, "leaf", Color("c98a4b"))
		"drop":
			var i := int(ev.i)
			if _plats.has(i):
				var p: Dictionary = _plats[i].p
				for x: float in [float(p.x0) + 12.0, (float(p.x0) + float(p.x1)) * 0.5, float(p.x1) - 12.0]:
					burst(Vector2(x, -float(p.top) + 6.0), 5, "leaf", Color("a5662f"))
		"wind":
			_flying = false
			burst(at + Vector2(0.0, -16.0), 8, "leaf", Color("ff9ac4"))
		"launch":
			_flying = true
			_flip_t = 9.0
			for k: int in _plats:
				var p: Dictionary = _plats[k].p
				if str(p.skin) == "seesaw" and run.x >= float(p.x0) - 30.0 and run.x <= float(p.x1) + 30.0:
					_plats[k].press = 0.0
			burst(at, 10, "star", Color.WHITE)
			puff_dust(at + Vector2(32.0, 0.0), 4)
		"treat":
			var i := int(ev.i)
			_taken["t%d" % i] = true
			_pop_away(_treats, i)
			burst(Vector2(float(ev.x), -float(ev.y)), 3, "star", Color("fff1a8"))
		"puff":
			var i := int(ev.i)
			_taken["p%d" % i] = true
			_sniff_t = 0.0
			_pop_away(_puffs, i)
			burst(Vector2(float(ev.x), -float(ev.y)), 4, "dot", Color("ff86c4"))
		"trail":
			var trail := int(ev.trail)
			_taken["d%d" % trail] = true
			_dig_t = 0.0
			if _digs.has(trail):
				var mound: Sprite2D = _digs[trail]
				mound.texture = tex("hole")
				mound.offset = -_anchor("hole", "foot")
			burst(at + Vector2(0, -8.0), 9, "dot", Color("9a5a2a"))
			burst(at + Vector2(0, -14.0), 7, "star", Color.WHITE)
			_fly_to_tiro("mound", at + Vector2(0, -26.0))
		"bone":
			var i := int(ev.i)
			_taken["b%d" % i] = true
			_pop_away(_bones, i)
			burst(Vector2(float(ev.x), -float(ev.y)), 14, "star", Color("ffe36b"))
		"power":
			var i := int(ev.i)
			_taken["w%d" % i] = true
			_pop_away(_powers, i)
			burst(Vector2(float(ev.x), -float(ev.y)), 10, "star", Color.WHITE)
		"hurt":
			_hurt_t = 0.0
			burst(Vector2(run.x + 10.0, -run.y - 24.0), 7, "star", Color("ffb37a"))
		"shield":
			burst(Vector2(run.x, -run.y - 24.0), 10, "dot", Color("7ec4ff"))
		"splash":
			_flying = false
			var splash := _sprite(_layers.fx, "splash", Vector2(float(ev.x), 8.0), "center", 0.9)
			_anims.append({"node": splash, "kind": "splash", "t": 0.0, "dur": 0.45, "scale": splash.scale, "at": splash.position})
			burst(Vector2(float(ev.x), 8.0), 14, "drop", Color("7fd3ff"))
		"rescued":
			burst(Vector2(run.x, -run.y - 20.0), 12, "drop", Color("9fe0ff"))
		"friend":
			var id := str(ev.id)
			_friend_id = id
			var from := run.x + 20.0
			if _friend_spots.has(id) and is_instance_valid(_friend_spots[id]):
				from = (_friend_spots[id] as Node2D).position.x
				(_friend_spots[id] as Node2D).queue_free()
				_friend_spots.erase(id)
			if _friend == null and not _friend_gone:
				_friend = _dog_sprite(id)
				_friend.name = "FriendRun"
			_friend_offset = from - run.x
			burst(Vector2(from, at.y - 46.0), 6, "dot", Color("ff6f8d"))


## A peça pega cresce e some na hora. Os efeitos curtos andam pelo `sync` (sem Tween): iguais em qualquer ritmo de quadro.
func _pop_away(map: Dictionary, key: int) -> void:
	if not map.has(key):
		return
	var node: Node2D = map[key]
	map.erase(key)
	for entry in _live:
		if (entry.nodes as Array).has(node):
			(entry.nodes as Array).erase(node)
			break
	_anims.append({"node": node, "kind": "pop", "t": 0.0, "dur": 0.16, "scale": node.scale, "at": node.position})


func _fly_to_tiro(name: String, from: Vector2) -> void:
	var sprite := _sprite(_layers.fx, name, from, "size", 0.8)
	sprite.offset = -Vector2(sprite.texture.get_width(), sprite.texture.get_height()) * 0.5
	_anims.append({"node": sprite, "kind": "fly", "t": 0.0, "dur": 0.42, "scale": sprite.scale, "at": from})


func _tick_anims(delta: float) -> void:
	var i := 0
	while i < _anims.size():
		var anim := _anims[i]
		var node: Node2D = anim.node
		anim.t = float(anim.t) + delta
		var f := clampf(float(anim.t) / float(anim.dur), 0.0, 1.0)
		var at: Vector2 = anim.at
		var base: Vector2 = anim.scale
		match str(anim.kind):
			"pop":
				node.scale = base * (1.0 + 0.6 * sin(f * PI * 0.75))
				node.position = at + Vector2(0.0, -22.0 * f)
				node.modulate.a = 1.0 - f * f
			"fly":
				node.position = at.lerp(_tiro.position + Vector2(0.0, -26.0), f) + Vector2(0.0, -sin(f * PI) * 46.0)
				node.scale = base * (1.0 - f * 0.55)
			"splash":
				node.scale = base * (1.0 + 0.45 * sin(f * PI * 0.5))
				node.modulate.a = 1.0 - clampf((f - 0.25) / 0.75, 0.0, 1.0)
		if f >= 1.0:
			node.queue_free()
			_anims.remove_at(i)
			continue
		i += 1


func meet_height() -> float:
	return run.y


# --- Partículas (piscina fixa: nada de criar nós por quadro) -------------------------------------------------------

func _build_pool() -> void:
	for i in 72:
		var sprite := Sprite2D.new()
		sprite.visible = false
		_layers.fx.add_child(sprite)
		_pool.append({"node": sprite, "v": Vector2.ZERO, "life": 1.0, "max": 0.0, "g": 0.0, "spin": 0.0, "s0": 1.0, "s1": 0.0})


func _emit(texture: Texture2D, color: Color, at: Vector2, velocity: Vector2, life: float, gravity: float, s0: float, s1: float, spin: float = 0.0) -> void:
	var p := _pool[_pool_next]
	_pool_next = (_pool_next + 1) % _pool.size()
	var node: Sprite2D = p.node
	node.texture = texture
	node.modulate = color
	node.position = at
	node.scale = Vector2.ONE * s0
	node.rotation = 0.0
	node.visible = true
	p.v = velocity
	p.life = 0.0
	p.max = life
	p.g = gravity
	p.spin = spin
	p.s0 = s0
	p.s1 = s1


func puff_dust(at: Vector2, count: int) -> void:
	if reduced:
		return
	for n in count:
		var side := float(n) - float(count - 1) * 0.5
		_emit(tex("dust"), Color(1, 1, 1, 0.85), at + Vector2(side * 9.0, -3.0), Vector2(-40.0 + side * 30.0, -16.0), 0.34, 0.0, 0.08, 0.2 if count > 1 else 0.15)


func burst(at: Vector2, count: int, kind: String, color: Color) -> void:
	if reduced:
		return
	for n in count:
		var angle := TAU * float(n) / float(count) + float(n) * 0.9
		var speed := 55.0 + float((n * 37) % 70)
		var velocity := Vector2(cos(angle), sin(angle) - 0.5) * speed
		match kind:
			"star":
				_emit(tex("star"), color, at, velocity, 0.5, 90.0, 0.17, 0.02, 3.0)
			"drop":
				_emit(_dot, color, at, velocity * Vector2(1.0, 2.2), 0.6, 420.0, 0.13, 0.05)
			"leaf":
				_emit(_white, color, at, velocity * Vector2(1.0, 0.7), 0.7, 220.0, 0.85, 0.3, 9.0)
			_:
				_emit(_dot, color, at, velocity, 0.55, 140.0, 0.16, 0.03)


## Confete da chegada.
func confetti(at: Vector2) -> void:
	if reduced:
		return
	var colors := [Color("ff5a52"), Color("ffc531"), Color("4aa8f0"), Color("5fcd5a"), Color("f57ac0")]
	for n in 60:
		var spread := float((n * 53) % 100) / 100.0
		_emit(_white, colors[n % colors.size()], at + Vector2(float((n * 71) % 160) - 80.0, -float((n * 29) % 60)),
				Vector2((spread - 0.5) * 190.0, -120.0 - float((n * 17) % 140)), 1.3, 260.0, 0.9, 0.55, 5.0 + float(n % 7))


func _tick_particles(delta: float) -> void:
	for p in _pool:
		var node: Sprite2D = p.node
		if not node.visible:
			continue
		p.life = float(p.life) + delta
		if float(p.life) >= float(p.max):
			node.visible = false
			continue
		var velocity: Vector2 = p.v
		velocity.y += float(p.g) * delta
		p.v = velocity
		node.position += velocity * delta
		var f := float(p.life) / float(p.max)
		node.scale = Vector2.ONE * lerpf(float(p.s0), float(p.s1), f)
		node.rotation += float(p.spin) * delta
		node.modulate.a = 1.0 - f * f
