extends Node2D
## Mundo da Chuva de petiscos "A torre do Tiro": só desenha a `YardRain.Run`, com interpolação entre os passos de 1/60.
## O nó fica em escala `largura/360`; aqui dentro tudo é em px de uma tela de 360 ("px360"). O motor fala em `u`
## (440 u de largura): `sx/sy` convertem. O `sy` é por trechos para a boca do motor (688) cair exatamente na boca do cesto
## desenhado e o chão (782) nas patas; telas mais altas ganham céu (`extra`), o campo desce junto.

## Folgas da pose do Tiro (px de uma tela de 360): quanto anda para sair correndo, quanto volta para virar, e quando parou.
const START_PX := 9.0
const TURN_PX := 12.0
const STOP_SPEED := 22.0
const STOP_SECONDS := 0.12
const STAY_PX := 6.0
const STAY_SECONDS := 0.25
const DIR := "res://assets/sprites/ui/yard/rain/"
const ART := "res://data/yard_rain_art.json"
const A := 360.0 / 440.0          # px360 por u, de lado
const TIRO_K := 0.88 / 3.0
const BASKET_K := 1.12 / 3.0
const THING_K := 1.0 / 3.0
const ITEM_K := 0.375             # as coisas (na queda, nas mãos e na torre): grandes o bastante para ler a torre
const SQUIRREL_K := 1.0 / 3.0
const WAGON_K := 0.72 / 3.0
const JAR_K := 0.80 / 3.0
const FEET_GAP := 107.0           # das patas à boca do cesto (px360)
const SINK := 9.0                 # o cesto afunda no pelo (a âncora é o alto dos fios)
const POT_INSET := 9.0            # o carrinho desenhado um pouco para dentro da beirada
const JAR_MAX := 14
const CORAL := Color("ff5a4e")
const CREAM := Color("fff3d6")
const EDGE := Color("8a5a2c")
const GOLD := Color("ffc61f")
const HAZARDS := ["pinecone", "boot", "bee"]
const SILHOUETTE := "shader_type canvas_item;\nrender_mode unshaded;\nvarying vec4 tint;\nvoid vertex() {\n\ttint = COLOR;\n}\nvoid fragment() {\n\tCOLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a);\n}\n"

const Z_FIELD := -20
const Z_SKY := -18
const Z_COLUMN := -5
const Z_BRANCH := 0
const Z_SIGNS := 1                # frases: sempre atrás de quem cai e dos avisos
const HELD_UP := Vector2(0, -17.0)  # a coisa fica nas patinhas, acima da cabeça do esquilo
const Z_SQUIRREL := 2
const Z_SHADOW := 3
const Z_POT := 5
const Z_GROUND := 14
const Z_TIRO := 20
const Z_BASKET := 24
const Z_TOWER := 26              # 26..36
const Z_FRONT := 40
const Z_FALL := 50
const Z_MAGPIE := 55
const Z_FX := 80
const Z_TEXT := 90

var run: YardRain.Run
## Lampiõezinhos da cerca da fase noturna, em px360 da pintura.
const LAMPS: Array[Vector2] = [Vector2(12, 424), Vector2(54, 414), Vector2(92, 412), Vector2(130, 416), Vector2(169, 414), Vector2(200, 418),
		Vector2(239, 416), Vector2(278, 416), Vector2(328, 418)]
var look := ""   # cenário da fase: "" quintal, "autumn" pomar de outono
var extra := 0.0
var reduced := false
var skin := "wicker"
var time := 0.0
## Deslocamento só do desenho (a aula mostra o Tiro indo junto com a mãozinha).
var demo_x := 0.0
var finished := false
## Para onde a soma da entrega voa (px360); infinito = só sobe.
var score_point := Vector2.INF
## Camada (px360) onde a tela põe as frases.
var signs: Control
var _saved := {"entry": -1, "count": 0}

var _art: Dictionary = {}
var _tex: Dictionary = {}
var _silhouette: ShaderMaterial
var _soft: Texture2D
var _dot: Texture2D
var _white: Texture2D
var _warm: Node2D
var _warm_frames := 3
static var _outline_shader: Shader   # compilado uma vez por sessão

var _branch: Sprite2D
var _branch_line: Array = []
var _branch_top := 85.0
var _branch_amp := 0.0
var _apart := 0.0
var _squirrels: Array[Dictionary] = []
var _things: Dictionary = {}       # id -> {node, sprite, kind, rest, land, born, from, outline}
var _origin: Dictionary = {}       # id -> ponto (px360) de onde a queda começa a ser desenhada
var _stack: Array = []             # ids desenhados na cabeça, de baixo para cima
var _flights: Array[Dictionary] = []

var _tiro: Node2D
var _tiro_sprite: Sprite2D
var _tiro_shadow: Sprite2D
var _basket: Sprite2D
var _basket_front: Sprite2D
var _umbrella: Sprite2D
var _glow: Sprite2D
var _badge: Node2D
var _badge_text := ""
var _badge_pop := 0.0
var _badge_side := 0.0
var _badge_at := 0.0
var _badge_full := false
var _pose := "tiro_idle_0"
var _face := 1.0
var _turn_left := 0.0
var _phase := 0.0
var _running := false
var _rest_px := 180.0               # onde ele parou: só sai correndo ao passar de START_PX dali
var _turn_from := 180.0             # ponto mais adiantado no sentido em que olha: só vira ao voltar TURN_PX dali
var _turn_wait := 0.0
var _slow := 0.0
var _stay := 0.0
var _stay_px := 180.0
var _gait := 0.0
var _pouring := false
var _open_left := 0.0
var _last_px := 180.0
var _speed := 0.0
var _tilt := 0.0
var _head := 0.0                   # altura da cabeça desenhada acima das patas (px360), suavizada
var _basket_x := 180.0
var _basket_y := 0.0
var _lean := 0.0
var _ouch := 0.0
var _joy := 0.0
var _bump := 9.0
var _dust_wait := 0.0

var _pot: Node2D
var _wagon: Node2D
var _jar: Node2D
var _jar_items: Node2D
var _wheels: Array[Sprite2D] = []
var _jar_punch := 0.0
var _jar_sum := 0
var _sum_label: Label
var _sum_left := 0.0
var _sum_total := 0
var _sum_count := 0         # quantos petiscos desta entrega
var _sum_words := ""
var _pot_prev := 0.0
var _pot_last_px := 0.0
var _pot_side := 1.0

var _magpie: Sprite2D
var _magpie_boot: Sprite2D
var _magpie_loot: Array[Sprite2D] = []
var _magpie_shock := 0.0

var _back_paint: Node2D
var _mid_paint: Node2D
var _front_paint: Node2D
var _sky_paint: Node2D
var _marks: Array[Dictionary] = []
var _wind_left := 0.0
var _wind_dir := 1.0
var _wind_wait := 0.0
var _leaf_wait := 1.0

var _particles: Array[Dictionary] = []
var _particle_next := 0
var _popups: Array[Dictionary] = []
var _popup_next := 0


func setup(run_ref: YardRain.Run, extra_px: float, skin_id: String) -> void:
	run = run_ref
	extra = extra_px
	skin = skin_id
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	load_art()
	for name: String in art_names():
		tex(name)
	if not _art.has("basket_" + skin):
		skin = "wicker"
	_branch_line = _art.branch.line
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = SILHOUETTE
	_silhouette = ShaderMaterial.new()
	_silhouette.shader = _outline_shader
	_soft = _radial(Color(1, 0.93, 0.55, 0.9), Color(1, 0.88, 0.4, 0.0))
	_dot = _radial(Color(1, 1, 1, 1), Color(1, 1, 1, 0.0))
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(image)
	_build_field()
	signs = Control.new()
	signs.name = "RainSigns"
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signs.size = Vector2(360.0, 780.0 + extra)
	signs.z_index = Z_SIGNS
	add_child(signs)
	_sky_paint = _painter(_paint_sky, Z_SKY)
	_back_paint = _painter(_paint_back, Z_COLUMN)
	_mid_paint = _painter(_paint_shadows, Z_SHADOW)
	_front_paint = _painter(_paint_front, Z_FX)
	_branch = _sprite(self, "branch", Vector2.ZERO, "top", THING_K, Z_BRANCH)
	_place_branch()
	_build_pot()
	_build_tiro()
	_build_magpie()
	for thrower: Dictionary in run.throwers:
		_squirrels.append(_new_squirrel(thrower))
	_build_pools()
	_pot_prev = float(run.pot.x)
	_last_px = sx(run.x)
	_rest_px = _last_px
	_turn_from = _last_px
	_basket_x = _last_px
	_pot_last_px = _pot_px(float(run.pot.x), float(run.pot.side))
	snapshot()
	render(1.0, 0.0)


## A lista de imagens, sem carregar nenhuma (a tela carrega uma por vez antes do `setup`).
func load_art() -> void:
	if _art.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART))
		_art = (parsed as Dictionary).get("images", {})
		DogArt.dress("rain", _art)


func art_names() -> Array[String]:
	var names: Array[String] = []
	for name: String in _art:
		if not (_art[name] as Dictionary).has("strips"):
			names.append(name)
	return names


# --- Coordenadas ----------------------------------------------------------------------------------------------------

func sx(x: float) -> float:
	return 180.0 + x * A


func mouth_px() -> float:
	return 563.0 + extra


func release_px() -> float:
	return maxf(160.0 + extra, 150.0)


func ground_px() -> float:
	return mouth_px() + FEET_GAP


func sy(y: float) -> float:
	var release := float(run.d.lines.release)
	var mouth := float(run.d.lines.mouth)
	var ground := float(run.d.lines.ground)
	if y <= release:
		return release_px() + (y - release) * A
	if y <= mouth:
		return lerpf(release_px(), mouth_px(), (y - release) / (mouth - release))
	return mouth_px() + (y - mouth) * FEET_GAP / (ground - mouth)


## Troca o cestinho antes da partida.
func set_skin(id: String) -> void:
	if not _art.has("basket_" + id):
		return
	skin = id
	_set_tex(_basket, "basket_" + skin, "bottom")
	_set_tex(_basket_front, "basket_" + skin + "_front", "bottom")


## Onde o Tiro está desenhado (patas).
func tiro_point() -> Vector2:
	return Vector2(_last_px, ground_px())


func basket_point() -> Vector2:
	return Vector2(_basket_x, _basket_y - (_anchor("basket_" + skin, "bottom").y - _anchor("basket_" + skin, "mouth").y) * BASKET_K)


func jar_point() -> Vector2:
	return _pot.position + _jar.position + Vector2(0, -60.0)


# --- Construção -----------------------------------------------------------------------------------------------------

func tex(name: String) -> Texture2D:
	var found: Variant = _tex.get(name)
	if found == null:
		var entry: Dictionary = _art.get(name, {})
		var file := str(entry.get("file", name + ".png"))
		found = load(file if file.begins_with("res://") else DIR + file) as Texture2D
		_tex[name] = found
	return found


func _anchor(name: String, key: String) -> Vector2:
	var entry: Dictionary = _art.get(name, {})
	if entry.has(key):
		return Vector2(float(entry[key][0]), float(entry[key][1]))
	var size_px: Array = entry.get("size", [0, 0])
	return Vector2(float(size_px[0]) * 0.5, float(size_px[1]) * 0.5)


func _radial(inner: Color, outer: Color) -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, inner)
	gradient.set_color(1, outer)
	gradient.add_point(0.55, inner.lerp(outer, 0.35))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _painter(callable: Callable, z: int) -> Node2D:
	var node := Node2D.new()
	node.z_index = z
	node.draw.connect(callable.bind(node))
	add_child(node)
	return node


func _sprite(parent: Node, name: String, at: Vector2, key: String, k: float, z: int = 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex(name)
	sprite.centered = false
	sprite.offset = -_anchor(name, key)
	sprite.scale = Vector2.ONE * k
	sprite.position = at
	sprite.z_index = z
	sprite.set_meta("art", name)
	parent.add_child(sprite)
	return sprite


func _set_tex(sprite: Sprite2D, name: String, key: String) -> void:
	if str(sprite.get_meta("art", "")) != name:
		sprite.set_meta("art", name)
		sprite.texture = tex(name)
		sprite.offset = -_anchor(name, key)


## A folha sem cor (só luz e sombra), para tingir com os tons do outono.
func _leaf_white() -> Texture2D:
	if _tex.get("leaf_white") == null:
		var image := tex("leaf_0").get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.adjust_bcs(1.75, 1.0, 0.0)
		_tex["leaf_white"] = ImageTexture.create_from_image(image)
	return _tex["leaf_white"]


func _build_field() -> void:
	look = str(YardRain.level_cfg(run.level).get("look", ""))
	var strip := "field_" if look == "" else "field_%s_" % look
	var top_name := "field_top" if look == "" else "field_top_" + look
	if look != "":
		for i in 4:
			_art[strip + str(i)] = {"size": [1152, 640], "bottom": [576, 640], "file": "%s%d.webp" % [strip, i]}
		_art[top_name] = {"size": [1152, 640], "bottom": [576, 640], "file": top_name + ".webp"}
	var bottom := Vector2(180.0, 780.0 + extra)
	for i in 4:   # quatro faixas de 200 px360, de cima para baixo
		_sprite(self, strip + str(i), bottom - Vector2(0, 200.0 * (3 - i)), "bottom", 1.0 / 3.2, Z_FIELD)
	# O chão continua embaixo (espelhado) para quando o campo sobe, na escolha do cestinho.
	for i in 2:
		var below := _sprite(self, strip + str(3 - i), bottom + Vector2(0, 199.5 * i - 0.5), "bottom", 1.0 / 3.2, Z_FIELD - 1)
		below.scale.y = -below.scale.y
	if extra > -20.0:
		_sprite(self, top_name, bottom - Vector2(0, 799.7), "bottom", 1.0 / 3.2, Z_FIELD)


func _line_at(px: float) -> float:
	var x0 := float(_art.branch.line_x0)
	var step := float(_art.branch.line_step)
	var at := clampf((px - 180.0 - x0) / step, 0.0, float(_branch_line.size() - 1))
	var i := mini(int(at), _branch_line.size() - 2)
	return lerpf(float(_branch_line[i]), float(_branch_line[i + 1]), at - i)


func _place_branch() -> void:
	_branch_top = release_px() - 75.0
	_branch.position = Vector2(180.0, _branch_top)


func _new_squirrel(thrower: Dictionary) -> Dictionary:
	var node := Node2D.new()
	node.z_index = Z_SQUIRREL
	add_child(node)
	var body := _sprite(node, "squirrel_wave", Vector2.ZERO, "foot", SQUIRREL_K)
	var held := Node2D.new()
	node.add_child(held)
	var items: Array = []
	for i in 2:
		var holder := Node2D.new()
		held.add_child(holder)
		var item := _sprite(holder, "treat_bone", Vector2.ZERO, "center", ITEM_K)
		item.visible = false
		items.append({"holder": holder, "sprite": item, "outline": []})
	return {"id": int(thrower.id), "node": node, "body": body, "items": items, "phase": 0.0, "last": sx(float(thrower.x)),
			"face": 1.0, "drop": 0.0, "laugh": 0.0, "cheer": 0.0, "wave": 1.4}


func _build_pot() -> void:
	_pot = Node2D.new()
	_pot.z_index = Z_POT
	add_child(_pot)
	_wagon = Node2D.new()
	_pot.add_child(_wagon)
	_sprite(_wagon, "wagon", Vector2.ZERO, "ground", WAGON_K)
	var ground := _anchor("wagon", "ground")
	_jar = Node2D.new()
	_jar.position = (_anchor("wagon", "seat") - ground) * WAGON_K
	_pot.add_child(_jar)
	_sprite(_jar, "jar", Vector2.ZERO, "bottom", JAR_K)
	_jar_items = Node2D.new()
	_jar.add_child(_jar_items)
	_sprite(_jar, "jar_front", Vector2.ZERO, "bottom", JAR_K)
	_sprite(_jar, "label", Vector2(0, -30), "center", JAR_K * 0.9)
	var front := Node2D.new()
	front.name = "WagonFront"
	_pot.add_child(front)
	_sprite(front, "wagon_front", Vector2.ZERO, "ground", WAGON_K)
	for key: String in ["axle_l", "axle_r"]:
		_wheels.append(_sprite(front, "wheel", (_anchor("wagon", key) - ground) * WAGON_K, "center", WAGON_K))
	_sum_label = _new_label(20, Color("ffd84a"))
	add_child(_sum_label)


func _build_tiro() -> void:
	_tiro_shadow = _sprite(self, "shadow", Vector2.ZERO, "center", THING_K, Z_SHADOW)
	_tiro = Node2D.new()
	_tiro.z_index = Z_TIRO
	add_child(_tiro)
	_tiro_sprite = _sprite(_tiro, "tiro_idle_0", Vector2.ZERO, "foot", _tiro_k("tiro_idle_0"))
	_head = _head_height("tiro_idle_0")
	_glow = Sprite2D.new()
	_glow.texture = _soft
	_glow.z_index = Z_BASKET - 1
	_glow.visible = false
	add_child(_glow)
	_basket = _sprite(self, "basket_" + skin, Vector2.ZERO, "bottom", BASKET_K, Z_BASKET)
	_basket_front = _sprite(self, "basket_" + skin + "_front", Vector2.ZERO, "bottom", BASKET_K, Z_FRONT)
	_umbrella = _sprite(self, "umbrella", Vector2.ZERO, "handle", THING_K * 0.72, Z_FRONT + 2)
	_umbrella.visible = false
	_badge = _painter(_paint_badge, Z_FX - 1)
	_badge.visible = false


func _head_height(pose: String) -> float:
	return (_anchor(pose, "foot").y - _anchor(pose, "head").y) * _tiro_k(pose)


## Escala dele nesta pose (cada desenho diz o próprio tamanho).
func _tiro_k(pose: String) -> float:
	return TIRO_K * float((_art.get(pose, {}) as Dictionary).get("k", 1.0))


func _build_magpie() -> void:
	_magpie = _sprite(self, "magpie_fly_0", Vector2.ZERO, "eye", THING_K, Z_MAGPIE)
	_magpie.visible = false
	var feet := _anchor("magpie_fly_0", "feet") - _anchor("magpie_fly_0", "eye")
	_magpie_boot = _sprite(_magpie, "bad_boot", feet + Vector2(0, 34), "center", 1.0, -1)
	_magpie_boot.visible = false
	var beak := _anchor("magpie_fly_0", "beak") - _anchor("magpie_fly_0", "eye")
	for i in 2:
		var loot := _sprite(_magpie, "treat_bone", beak + Vector2(14 + 22 * i, 14 + 30 * i), "center", 0.85, 1)
		loot.visible = false
		_magpie_loot.append(loot)


func _new_label(px: int, color: Color) -> Label:
	var label := Label.new()
	label.theme = HomeUi.theme(px, color, Color("6b3a12"), 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(120, 32)
	label.pivot_offset = label.size * 0.5
	label.z_index = Z_TEXT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	return label


func _build_pools() -> void:
	for i in 70:
		var sprite := Sprite2D.new()
		sprite.z_index = Z_FX
		sprite.visible = false
		add_child(sprite)
		_particles.append({"node": sprite, "life": 0.0})
	for i in 8:
		var label := _new_label(22, Color.WHITE)
		add_child(label)
		_popups.append({"node": label, "life": 0.0, "px": 22, "color": Color.WHITE})


const WARM_BATCH := 20
## Só o que cada tamanho usa de verdade (cada letra com contorno custa caro na Web).
const WARM_FONTS := [[15, "x0123456789"], [18, "Torre cheia!"], [20, "+0123456789"], [22, "Salvou!"], [24, "Protegeu!"],
		[26, "Ops!"], [28, "+0123456789"], [30, "Ops!"]]


## Na abertura desenha uma vez, escondido atrás do fundo, o que só apareceria no meio da partida: sem isso o primeiro uso
## engasga (textura subindo, programa do contorno, fonte rasterizando). A tela chama um passo por quadro.
func warm_steps() -> Array[Callable]:
	var steps: Array[Callable] = []
	var names := art_names()
	for start in range(0, names.size(), WARM_BATCH):
		steps.append(_warm_textures.bind(names.slice(start, start + WARM_BATCH)))
	steps.append(_warm_shapes)
	for font: Array in WARM_FONTS:
		steps.append(_warm_text.bind(int(font[0]), str(font[1])))
	return steps


func _warm_node() -> Node2D:
	if _warm == null:
		_warm = Node2D.new()
		_warm.z_index = Z_FIELD - 1
		_warm.position = Vector2(180, 400)
		add_child(_warm)
	_warm_frames = 3
	return _warm


func _warm_textures(names: Array) -> void:
	var node := Node2D.new()
	node.draw.connect(func() -> void:
		for i in names.size():
			node.draw_texture_rect(tex(str(names[i])), Rect2(float(i % 12) * 14.0 - 80.0, float(i / 12) * 14.0, 12, 12), false))
	_warm_node().add_child(node)


func _warm_shapes() -> void:
	var node := Node2D.new()
	node.draw.connect(func() -> void:
		for texture: Texture2D in [_soft, _dot, _white]:
			node.draw_texture_rect(texture, Rect2(-20, -40, 40, 40), false, Color(1, 1, 1, 0.5))
		node.draw_circle(Vector2.ZERO, 20.0, GOLD, true, -1.0, true)
		node.draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 48, CORAL, 4.0, true))
	_warm_node().add_child(node)
	var tinted := Sprite2D.new()
	tinted.texture = tex("bad_pinecone")
	tinted.material = _silhouette
	tinted.scale = Vector2.ONE * 0.1
	_warm_node().add_child(tinted)


func _warm_text(px: int, text: String) -> void:
	var label := Label.new()
	label.theme = HomeUi.theme(px, Color.WHITE, Color("6b3a12"), 6)
	label.text = text
	_warm_node().add_child(label)


# --- Passo e eventos ------------------------------------------------------------------------------------------------

## A tela chama antes de cada passo do motor (o motor já guarda o anterior do resto).
func snapshot() -> void:
	_pot_prev = float(run.pot.x)


## De onde a queda começa a ser desenhada: nas patas baixas da pose de soltar, abaixo da cara do esquilo.
func _drop_point(view: Dictionary, x: float) -> Vector2:
	var px := sx(x)
	var feet := Vector2(px, _branch_top + _line_at(px))
	var hand := (_anchor("squirrel_drop", "hands") - _anchor("squirrel_drop", "foot")) * SQUIRREL_K
	return feet + Vector2(hand.x * float(view.face), hand.y + 3.0)


func _magpie_feet() -> Vector2:
	return _magpie.position + (_anchor("magpie_fly_0", "feet") - _anchor("magpie_fly_0", "eye")) * THING_K


func on_event(event: Dictionary) -> void:
	match str(event.type):
		"throw":
			var thrower := int(event.thrower)
			var id := int(event.id)
			if thrower >= 0 and thrower < _squirrels.size():
				var view := _squirrels[thrower]
				view.drop = 0.3
				_origin[id] = _drop_point(view, float(event.x)) + (Vector2(14.0, 0) if bool(event.pair) else Vector2.ZERO)
			elif str(event.kind) != "boot":
				_origin[id] = Vector2(sx(float(event.x)), release_px() - 130.0)
		"warn":
			var what := str(event.what)
			if what == "wind":
				_wind_dir = float(event.side)
				_wind_left = float(run.d.wind.warn) + float(run.d.wind.seconds)
				_marks.append({"kind": "wind", "x": float(event.x), "t": 0.0, "life": float(run.d.wind.warn)})
			else:
				var life := float(run.d.thief.warn) if what == "thief" else float(run.d.hazard.warn)
				_marks.append({"kind": what, "x": float(event.x), "t": 0.0, "life": life})
		"land_on_tower":
			var id := int(event.id)
			if _things.has(id):
				_things[id].land = 0.14
			_bump = 0.0
			var at := basket_point() + Vector2(0, -float(int(event.index)) * 10.0)
			sparkle(at, 4, 12.0)
			burst(at, "crumb", 3, 9.0, 70.0)
			if bool(event.saved):
				sparkle(at, 10, 16.0)
				_popup_saved(at + Vector2(0, -26))
		"full":
			# Ao lado do selo, fora do caminho do que cai.
			var side := -1.0 if _basket_x > 180.0 else 1.0
			popup(_tower_point(int(run.d.lines.max_tower) - 1) + Vector2(side * 104.0, 14.0), "Torre cheia!", 18, GOLD, Vector2.INF, 0.8)
			_joy = 0.8
			sparkle(basket_point() + Vector2(0, -60), 14, 18.0)
			for view: Dictionary in _squirrels:
				view.cheer = 1.1
		"topple":
			_ouch = 0.7
			for view: Dictionary in _squirrels:
				view.laugh = 1.2
			var at := Vector2(sx(float(event.x)), sy(float(event.y)) + 40.0)
			burst(at, "crumb", 10, 11.0, 160.0)
			popup(at + Vector2(0, -60), "Ops!", 30, Color("ff8a7a"))
		"stun":
			_ouch = 0.5
			burst(basket_point(), "crumb", 6, 10.0, 110.0)
		"block":
			_umbrella.visible = false
			if str(event.kind) == "thief":
				_magpie_shock = 0.6
			popup(basket_point() + Vector2(0, -110), "Protegeu!", 24, Color("8fe0ff"))
			sparkle(basket_point() + Vector2(0, -70), 12, 16.0)
		"steal":
			var items: Array = event.items
			for i in _magpie_loot.size():
				_magpie_loot[i].visible = i < items.size()
				if i < items.size():
					_set_tex(_magpie_loot[i], "treat_" + str(items[i].kind), "center")
			for item: Dictionary in items:
				_drop_thing(int(item.id))
				_stack.erase(int(item.id))
			popup(basket_point() + Vector2(0, -90), "Ops!", 26, Color("ff8a7a"))
		"ground":
			burst(Vector2(sx(float(event.x)), ground_px()), "crumb", 3, 8.0, 60.0)
		"deliver_item":
			_drop_popup("Torre cheia!")
			if _sum_left > 0.0:
				_fly_sum()
			_jar_sum += int(event.points)
			_sum_count += 1
			_sum_label.text = "+%d" % _jar_sum if _goal_kind() == "" else str(_sum_count)
			_sum_label.visible = true
			_fly_to_jar(str(event.kind))
		"deliver_end":
			_sum_total = int(event.points)
			_sum_words = "+%d" % _sum_total
			if _goal_kind() == "pot":
				_sum_words = "+%d" % int(event.count)
			elif _goal_kind() == "tower":   # diz logo se a torre valeu ou quanto faltou
				var short := 7 - int(event.count)
				_sum_words = "Torre alta!" if short <= 0 else ("Faltou 1!" if short == 1 else "Faltaram %d!" % short)
			_sum_left = 0.45
		"wish_done":
			_joy = 0.9
			burst(Vector2(sx(run.x), ground_px() - 120.0), "spark", 14, 18.0, 170.0)
		"power":
			var at := Vector2(sx(float(event.x)), sy(float(event.y)))
			sparkle(at, 10, 16.0)
		"party":
			confetti(50)
			for view: Dictionary in _squirrels:
				view.cheer = 0.9
			while _squirrels.size() < run.throwers.size():
				_squirrels.append(_new_squirrel(run.throwers[_squirrels.size()]))
		"wave":
			confetti(14)
		"done":
			happy()


func happy() -> void:
	finished = true
	for view: Dictionary in _squirrels:
		view.cheer = 99.0


func _drop_thing(id: int) -> void:
	if _things.has(id):
		(_things[id].node as Node).queue_free()
		_things.erase(id)


func _jar_slot(index: int) -> Vector2:
	var bottom := _anchor("jar", "bottom")
	var inside: Array = _art.jar.inside
	var left := (float(inside[0]) - bottom.x) * JAR_K
	var width := float(inside[2]) * JAR_K
	var floor_y := (float(inside[1]) + float(inside[3]) - bottom.y) * JAR_K
	var row := index / 4
	var column := index % 4
	var x := left + 8.0 + (width - 16.0) * (float(column) + (0.5 if row % 2 == 1 else 0.0)) / 3.5
	return Vector2(x, floor_y - 7.0 - row * 10.0)


func _fly_to_jar(kind: String) -> void:
	var id: int = -1 if _stack.is_empty() else int(_stack.pop_back())
	var from := basket_point()
	var node: Node2D = null
	if _things.has(id):
		node = _things[id].node
		from = node.position
		_things.erase(id)
	if node == null:
		node = Node2D.new()
		add_child(node)
		_sprite(node, "treat_" + kind, Vector2.ZERO, "center", ITEM_K)
	node.z_index = Z_FRONT + 4
	_flights.append({"node": node, "kind": kind, "from": from, "t": 0.0, "spin": node.rotation})


func _land_in_jar(flight: Dictionary) -> void:
	(flight.node as Node).queue_free()
	_jar_punch = 0.14
	if _jar_items.get_child_count() >= JAR_MAX:
		var old := _jar_items.get_child(0)
		_jar_items.remove_child(old)
		old.queue_free()
		for i in _jar_items.get_child_count():
			(_jar_items.get_child(i) as Sprite2D).position = _jar_slot(i)
	var index := _jar_items.get_child_count()
	var item := _sprite(_jar_items, "treat_" + str(flight.kind), _jar_slot(index), "center", THING_K * 0.55)
	item.rotation = sin(index * 2.3) * 0.5
	sparkle(jar_point() + Vector2(randf_range(-20, 20), 0), 2, 12.0)


## O objetivo da fase ("" quando valem os pontos).
func _goal_kind() -> String:
	return "" if bool(run.plan.get("tutorial", false)) else str(YardRain.goal(run.level).get("kind", ""))


## A soma da entrega (já com o multiplicador) sai do pote e voa até o placar.
func _fly_sum() -> void:
	_sum_left = 0.0
	_jar_sum = 0
	_sum_label.visible = false
	if _sum_total > 0:
		popup(_sum_label.position + _sum_label.size * 0.5, _sum_words, 28, GOLD, score_point if not _sum_words.begins_with("Falt") else Vector2.INF)
	_sum_total = 0
	_sum_count = 0


# --- Desenho por quadro ---------------------------------------------------------------------------------------------

func render(alpha: float, delta: float) -> void:
	time += delta
	if _warm != null:
		_warm_frames -= 1
		if _warm_frames <= 0:
			_warm.queue_free()
			_warm = null
	_bump += delta
	_ouch = maxf(0.0, _ouch - delta)
	_joy = maxf(0.0, _joy - delta)
	_render_tiro(alpha, delta)
	_render_squirrels(alpha, delta)
	_render_things(alpha, delta)
	_render_pot(alpha, delta)
	_render_magpie(alpha, delta)
	_render_extras(delta)
	_update_fx(delta)
	_back_paint.queue_redraw()
	_mid_paint.queue_redraw()
	_front_paint.queue_redraw()
	if not reduced:
		_sky_paint.queue_redraw()


func _catching_soon() -> bool:
	var line := run.top_y()
	for item: Dictionary in run.falls:
		if not bool(item.good) or str(item.state) == "ground":
			continue
		var above := line - float(item.y)
		if above > 0.0 and above < 110.0 and absf(float(item.x) - run.top_x()) < run.half() * 1.3:
			return true
	return false


## Despejando: entra perto do pote e segue até acabar (ou ele se afastar de verdade), mesmo com o dedo tremendo ali.
func _pour_now() -> bool:
	if run.delivering.is_empty() or str(run.pot.state) != "in":
		return false
	return absf(run.x - float(run.pot.x)) < float(run.d.pot.reach) + (60.0 if _pouring else 25.0)


## Correndo ou parado, e para que lado: só movimento de verdade troca a pose. Sem estas folgas, um dedo quase parado
## fazia o Tiro virar para lá e para cá a cada quadro. A posição na tela não passa por aqui: segue o dedo na hora.
func _update_gait(px: float, delta: float) -> void:
	_turn_left = maxf(0.0, _turn_left - delta)
	_turn_wait = maxf(0.0, _turn_wait - delta)
	if not _running:
		_rest_px = move_toward(_rest_px, px, 12.0 * delta)
		if absf(px - _rest_px) < START_PX:
			return
		_running = true
		_slow = 0.0
		_stay = 0.0
		_stay_px = px
		_turn_from = px
		var side := signf(px - _rest_px)
		if side != _face:
			_turn_to(side, px)
		else:
			_dust(px - _face * 24.0, 2)
		return
	if (px - _turn_from) * _face > 0.0:
		_turn_from = px
	elif absf(px - _turn_from) >= TURN_PX and _turn_wait <= 0.0:
		_turn_to(-_face, px)
	_slow = _slow + delta if absf(_gait) < STOP_SPEED else 0.0
	# Tremendo no mesmo lugar também é estar parado, por mais rápido que o dedo trema.
	_stay = _stay + delta
	if absf(px - _stay_px) > STAY_PX:
		_stay_px = px
		_stay = 0.0
	if _slow >= STOP_SECONDS or _stay >= STAY_SECONDS:
		_running = false
		_rest_px = px


func _turn_to(side: float, px: float) -> void:
	_face = side
	_turn_from = px
	_turn_left = 0.08
	_turn_wait = 0.12
	_dust(px - _face * 20.0, 3)


func _render_tiro(alpha: float, delta: float) -> void:
	var px := sx(lerpf(run.prev_x, run.x, alpha) + demo_x)
	var moved := px - _last_px
	_last_px = px
	var velocity := moved / delta if delta > 0.0 else 0.0
	var before := _speed
	_speed = velocity if reduced else lerpf(_speed, velocity, 1.0 - exp(-30.0 * delta))
	_gait = lerpf(_gait, velocity, 1.0 - exp(-12.0 * delta))
	_update_gait(px, delta)
	_pouring = _pour_now()
	_open_left = 0.15 if _catching_soon() else maxf(0.0, _open_left - delta)
	var pose := "tiro_idle_0"
	var front := true
	var squash := Vector2.ONE
	if run.stun > 0.0:
		pose = "tiro_dizzy"
	elif _ouch > 0.0:
		pose = "tiro_ouch"
	elif _pouring:
		pose = "tiro_pour"
		front = false
		_face = signf(float(run.pot.side))
		_turn_from = px
		_rest_px = px
	elif _turn_left > 0.0 and not reduced:
		pose = "tiro_turn"
		front = false
	elif _running:
		# Quadro pela distância andada (as patas não patinam), com teto para não virar borrão.
		_phase += minf(absf(_speed) * delta / 12.0, delta * 17.0)
		pose = "tiro_run_%d" % (int(_phase) % 8)
		front = false
		_dust_wait -= delta
		if absf(_speed) > 300.0 and _dust_wait <= 0.0:
			_dust_wait = 0.14
			_dust(px - _face * 28.0, 1)
	elif _joy > 0.0 or finished:
		pose = "tiro_joy"
	elif _open_left > 0.0:
		pose = "tiro_open"
	else:
		pose = "tiro_idle_%d" % (int(time / 1.1) % 2)
	if pose.begins_with("tiro_idle") or pose == "tiro_open":
		var breath := 0.0 if reduced else sin(time * 3.2) * 0.014
		squash = Vector2(1.0 - breath * 0.6, 1.0 + breath)
	var hop := 0.0
	if pose == "tiro_joy" and not reduced:
		hop = absf(sin(time * 9.0)) * 10.0
	_pose = pose
	_set_tex(_tiro_sprite, pose, "foot")
	_tiro_sprite.scale = Vector2(_tiro_k(pose) * (1.0 if front else _face) * squash.x, _tiro_k(pose) * squash.y)
	# Freando, o corpo inclina de leve para a frente.
	var brake := clampf((absf(before) - absf(_speed)) / 500.0, 0.0, 1.0)
	var want_tilt := 0.0 if reduced or front else brake * 0.07 * signf(before)
	_tilt = lerpf(_tilt, want_tilt, 1.0 - exp(-14.0 * delta)) if delta > 0.0 else 0.0
	_tiro.position = Vector2(px, ground_px() - hop)
	_tiro.rotation = _tilt
	var body := (_anchor(pose, "body").x - _anchor(pose, "foot").x) * _tiro_k(pose) * (1.0 if front else _face)
	_tiro_shadow.position = Vector2(px + body, ground_px() - 2.0)
	_tiro_shadow.scale = Vector2(THING_K * 1.55, THING_K * 1.4) * (1.0 - hop * 0.015)

	# Cabeça sempre nivelada: o cesto só acompanha devagar a mudança de pose.
	var head := _head_height(pose) * squash.y
	_head = head if delta <= 0.0 else lerpf(_head, head, 1.0 - exp(-18.0 * delta))
	_basket_x = px
	_basket_y = ground_px() - hop - _head + SINK
	_basket.position = Vector2(_basket_x, _basket_y)
	_basket_front.position = _basket.position
	_lean = lerpf(run.prev_sway, run.sway, alpha)


## Onde a coisa `i` da torre é desenhada.
func _tower_point(i: int) -> Vector2:
	var item_px := float(run.d.lines.item_h) * (mouth_px() - release_px()) / (float(run.d.lines.mouth) - float(run.d.lines.release))
	var bob := 0.0
	var t := _bump - i * 0.022
	if t > 0.0 and t < 0.12 and not reduced:
		bob = sin(t / 0.12 * PI) * 3.5
	var mouth_above := (_anchor("basket_" + skin, "bottom").y - _anchor("basket_" + skin, "mouth").y) * BASKET_K
	# O assento (`lines.seat`, acima da boca) deixa a primeira bem à vista.
	var seat := float(run.d.lines.seat) * item_px / float(run.d.lines.item_h)
	return Vector2(_basket_x + run.tower_offset(i, _lean) * A, _basket_y - mouth_above - seat - i * item_px - bob)


func _thing(id: int, kind: String) -> Dictionary:
	if _things.has(id):
		return _things[id]
	var node := Node2D.new()
	add_child(node)
	var art := _art_name(kind)
	var sprite := _sprite(node, art, Vector2.ZERO, "center", ITEM_K * (0.56 if kind == "umbrella" else 1.0))
	var lean := deg_to_rad(4.0 + 8.0 * fposmod(id * 0.618, 1.0)) * (1.0 if id % 2 == 0 else -1.0)
	var entry := {"node": node, "sprite": sprite, "kind": kind, "rest": lean, "land": 0.0, "age": 0.0, "outline": []}
	if kind in HAZARDS:
		for i in 8:
			var copy := Sprite2D.new()
			copy.centered = false
			copy.show_behind_parent = true
			copy.material = _silhouette
			sprite.add_child(copy)
			entry.outline.append(copy)
	_things[id] = entry
	return entry


func _art_name(kind: String) -> String:
	if kind in ["pinecone", "boot"]:
		return "bad_" + kind
	if kind == "bee":
		return "bee_0"
	if kind in ["magnet", "umbrella"]:
		return kind
	return "treat_" + kind


func _sync_outline(sprite: Sprite2D, copies: Array) -> void:
	var pulse := 0.0 if reduced else sin(time * 8.0)
	var spread := (2.6 + pulse * 1.0) / maxf(0.05, absf(sprite.scale.x))
	for i in copies.size():
		var copy: Sprite2D = copies[i]
		copy.texture = sprite.texture
		copy.offset = sprite.offset
		copy.position = Vector2.from_angle(TAU * i / 8.0) * spread
		copy.modulate = Color(CORAL, 0.85 + 0.15 * pulse)


func _render_things(alpha: float, delta: float) -> void:
	var alive := {}
	# Na cabeça: o que está indo para o pote e, por cima, o que foi pego de novo no meio da entrega.
	_stack.clear()
	for item: Dictionary in (run.delivering if not run.delivering.is_empty() else run.tower):
		_stack.append(int(item.id))
	for list: Array in [run.delivering, run.tower]:
		for i in list.size():
			var item: Dictionary = list[i]
			var id := int(item.id)
			alive[id] = true
			var entry := _thing(id, str(item.kind))
			var node: Node2D = entry.node
			var index := mini(i, int(run.d.lines.max_tower) - 1)
			node.z_index = Z_TOWER + index
			node.position = _tower_point(index)
			var settle := 1.0 - exp(-22.0 * delta)
			node.rotation = lerp_angle(node.rotation, float(entry.rest) + run.sway * 0.012 * float(index + 1) / 10.0, settle)
			entry.land = maxf(0.0, float(entry.land) - delta)
			var k := sin(float(entry.land) / 0.14 * PI) * 0.22 if not reduced else 0.0
			node.scale = Vector2(1.0 + k, 1.0 - k)
			node.modulate.a = 1.0
			_origin.erase(id)
	for item: Dictionary in run.falls:
		var id := int(item.id)
		alive[id] = true
		var kind := str(item.kind)
		var entry := _thing(id, kind)
		var node: Node2D = entry.node
		var sprite: Sprite2D = entry.sprite
		entry.age = float(entry.age) + delta
		var prev: Vector2 = item.prev
		var x := lerpf(prev.x, float(item.x), alpha)
		var y := lerpf(prev.y, float(item.y), alpha)
		var at := Vector2(sx(x), sy(y))
		var state := str(item.state)
		node.z_index = Z_GROUND if state == "ground" else Z_FALL
		node.scale = Vector2.ONE
		node.modulate.a = 1.0
		if _origin.has(id) and state == "fall":
			# Sai da mão (ou das garras) e encontra a queda do motor em um instante.
			var age := float(item.age)
			var k := 1.0 - smoothstep(0.0, 1.0, clampf(age / 0.2, 0.0, 1.0))
			if not entry.has("off"):
				entry.off = (_origin[id] as Vector2) - at
			at += (entry.off as Vector2) * k
			if age > 0.25:
				_origin.erase(id)
		if state == "ground":
			var life := float(run.d.fall.ground_life)
			var t := clampf(float(item.age) / life, 0.0, 1.0)
			at.y = ground_px() - 10.0 - absf(sin(t * PI * 2.0)) * 16.0 * (1.0 - t)
			node.modulate.a = 1.0 - clampf((t - 0.2) / 0.8, 0.0, 1.0)
			node.rotation = lerp_angle(node.rotation, float(entry.rest), 1.0 - exp(-12.0 * delta))
		elif kind == "bee":
			_set_tex(sprite, "bee_%d" % (int(time * 16.0) % 2), "center")
			var side := signf(float(item.x) - prev.x)
			if side != 0.0:
				sprite.scale.x = ITEM_K * side
			node.rotation = sin(time * 9.0) * 0.08
		elif kind in ["magnet", "umbrella"]:
			node.rotation = sin(time * 3.0 + id) * 0.2
		else:
			node.rotation = float(entry.rest) + float(item.spin) * (0.7 if state == "fall" else 1.6) * (1.0 if id % 2 == 0 else -1.0)
		node.position = at
		if not (entry.outline as Array).is_empty():
			var on := state != "ground"
			for copy: Sprite2D in entry.outline:
				copy.visible = on
			if on:
				_sync_outline(sprite, entry.outline)
	for id: int in _things.keys():
		if not alive.has(id):
			_drop_thing(id)
	for i in range(_flights.size() - 1, -1, -1):
		var flight := _flights[i]
		flight.t = float(flight.t) + delta
		var p := clampf(float(flight.t) / 0.3, 0.0, 1.0)
		var node: Node2D = flight.node
		var to := jar_point() + Vector2(0, -4.0)
		node.position = (flight.from as Vector2).lerp(to, p) + Vector2(0, -sin(p * PI) * 62.0)
		node.rotation = float(flight.spin) + p * TAU * 0.6
		# Tamanho cheio no ar; só encolhe entrando no pote.
		node.scale = Vector2.ONE * lerpf(1.0, 0.6, clampf((p - 0.667) * 3.0, 0.0, 1.0))
		if p >= 1.0:
			_flights.remove_at(i)
			_land_in_jar(flight)


func _pot_px(x: float, side: float) -> float:
	return sx(x) - side * POT_INSET


func _render_pot(alpha: float, delta: float) -> void:
	var x := float(run.pot.x)
	if absf(x - _pot_prev) < 80.0:
		x = lerpf(_pot_prev, x, alpha)
	var side := float(run.pot.side)
	var px := _pot_px(x, side)
	var moved := px - _pot_last_px
	_pot_last_px = px
	_pot.position = Vector2(px, ground_px() + 1.0)
	_wagon.scale.x = side
	_jar.position.x = (_anchor("wagon", "seat").x - _anchor("wagon", "ground").x) * WAGON_K * side
	var front := _pot.get_node("WagonFront") as Node2D
	front.scale.x = side
	if absf(moved) < 80.0:
		for wheel: Sprite2D in _wheels:
			wheel.rotation += moved * side / (13.0 * 3.0 * WAGON_K)
	_jar_punch = maxf(0.0, _jar_punch - delta)
	var k := sin(_jar_punch / 0.14 * PI) * 0.12 if not reduced else 0.0
	_jar.scale = Vector2(1.0 + k, 1.0 - k)
	_jar.rotation = 0.0 if reduced or str(run.pot.state) == "in" else sin(time * 16.0) * 0.07
	if _sum_left > 0.0:
		_sum_left -= delta
		if _sum_left <= 0.0:
			_fly_sum()
	if _sum_label.visible:
		# Debaixo do carrinho, na grama livre: não cruza o arco das coisas, o cesto nem a seta.
		_sum_label.position = Vector2(clampf(px - side * 20.0 - _sum_label.size.x * 0.5, -20.0, 260.0), ground_px() + 6.0)
		_sum_label.scale = Vector2.ONE * (1.0 + k * 1.6)


func _render_squirrels(alpha: float, delta: float) -> void:
	while _squirrels.size() < run.throwers.size():
		_squirrels.append(_new_squirrel(run.throwers[_squirrels.size()]))
	var stir := 0.0
	for i in _squirrels.size():
		var view := _squirrels[i]
		var thrower: Dictionary = run.throwers[i]
		var px := sx(lerpf(float(thrower.prev_x), float(thrower.x), alpha))
		var moved := px - float(view.last)
		view.last = px
		stir += absf(moved)
		for key: String in ["drop", "laugh", "cheer", "wave"]:
			view[key] = maxf(0.0, float(view[key]) - delta)
		var pose := "squirrel_ready"
		var front := true
		if float(view.drop) > 0.0:
			pose = "squirrel_drop"
		elif float(view.cheer) > 0.0:
			pose = "squirrel_cheer"
		elif float(view.laugh) > 0.0:
			pose = "squirrel_laugh"
		elif float(view.wave) > 0.0 and str(thrower.held) == "":
			pose = "squirrel_wave"
		elif run.magpie.get("kind", "") == "thief" and str(thrower.held) == "":
			pose = "squirrel_scared"
		elif str(thrower.pose) == "ready":
			pose = "squirrel_ready"
		elif absf(moved) > 0.2:
			view.phase = float(view.phase) + minf(absf(moved) / 8.0, delta * 16.0)
			pose = "squirrel_run_%d" % (int(view.phase) % 8)
			front = false
			view.face = signf(moved)
		var body: Sprite2D = view.body
		_set_tex(body, pose, "foot")
		body.scale = Vector2(SQUIRREL_K * (float(view.face) if not front else 1.0), SQUIRREL_K)
		var hop := absf(sin(time * 10.0)) * 7.0 if pose == "squirrel_cheer" and not reduced else 0.0
		var node: Node2D = view.node
		node.position = Vector2(px, _branch.position.y + _line_at(px) - hop + 1.0)
		var holds := str(thrower.held) != "" and float(thrower.at) >= 0.0 and (not front or pose == "squirrel_ready")
		var hands := (_anchor(pose, "hands") - _anchor(pose, "foot")) * SQUIRREL_K
		if not front:
			hands.x *= float(view.face)
		var kinds: Array = [str(thrower.held), str(thrower.held2) if float(thrower.pair) != 0.0 else ""]
		for n in 2:
			var item: Dictionary = view.items[n]
			var sprite: Sprite2D = item.sprite
			var kind := str(kinds[n])
			sprite.visible = holds and kind != ""
			if not sprite.visible:
				continue
			_set_tex(sprite, _art_name(kind), "center")
			var spread := 0.0 if str(kinds[1]) == "" else (-13.0 if n == 0 else 13.0)
			(item.holder as Node2D).position = hands + HELD_UP + Vector2(spread, 0)
			var outline: Array = item.outline
			if kind in HAZARDS:
				if outline.is_empty():
					for c in 8:
						var copy := Sprite2D.new()
						copy.centered = false
						copy.show_behind_parent = true
						copy.material = _silhouette
						sprite.add_child(copy)
						outline.append(copy)
				for copy: Sprite2D in outline:
					copy.visible = true
				_sync_outline(sprite, outline)
			else:
				for copy: Sprite2D in outline:
					copy.visible = false
	# Dois esquilos nunca um em cima do outro: cada um cede um pouco, sem salto.
	if _squirrels.size() > 1:
		var first: Node2D = _squirrels[0].node
		var second: Node2D = _squirrels[1].node
		var gap := second.position.x - first.position.x
		var push := maxf(0.0, 62.0 - absf(gap)) * 0.5
		_apart = lerpf(_apart, push, 1.0 - exp(-10.0 * delta))
		var side := 1.0 if gap >= 0.0 else -1.0
		first.position.x = clampf(first.position.x - side * _apart, 30.0, 330.0)
		second.position.x = clampf(second.position.x + side * _apart, 30.0, 330.0)
	# O galho balança quando o esquilo corre.
	_branch_amp = 0.0 if reduced else clampf(_branch_amp + stir * 0.012 - delta * 3.0 * _branch_amp, 0.0, 2.2)
	_branch.position.y = _branch_top + sin(time * 17.0) * _branch_amp


func _render_magpie(alpha: float, delta: float) -> void:
	_magpie_shock = maxf(0.0, _magpie_shock - delta)
	var bird: Dictionary = run.magpie
	if bird.is_empty():
		_magpie.visible = false
		_magpie_boot.visible = false
		for loot: Sprite2D in _magpie_loot:
			loot.visible = false
		return
	var thief := str(bird.kind) == "thief"
	_magpie.visible = not (thief and str(bird.state) == "warn")
	var x := lerpf(float(bird.prev_x), float(bird.x), alpha)
	var name := "magpie_fly_%d" % (int(time * 13.0) % 4)
	if _magpie_shock > 0.0:
		name = "magpie_shock"
	elif thief and str(bird.state) == "fly" and absf(x - run.top_x()) < 110.0:
		name = "magpie_dive"
	_set_tex(_magpie, name, "eye")
	var dir := float(bird.dir)
	_magpie.scale = Vector2(THING_K * dir, THING_K)
	_magpie.position = Vector2(sx(x), sy(float(bird.y)) + (0.0 if reduced else sin(time * 8.0) * 3.0))
	_magpie_boot.visible = not thief and str(bird.state) == "warn"
	_magpie_boot.scale = Vector2(dir, 1.0)


func _render_extras(delta: float) -> void:
	var count := run.tower.size()
	var top := _tower_point(maxi(0, count - 1))
	_umbrella.visible = run.umbrella
	if run.umbrella:
		_umbrella.position = (top if count > 0 else basket_point()) + Vector2(14.0, 14.0)
		_umbrella.rotation = 0.0 if reduced else sin(time * 2.4) * 0.06 - _lean * 0.006
	var full := count >= int(run.d.lines.max_tower)
	_glow.visible = full
	if full:
		_glow.position = (_tower_point(4) + _tower_point(5)) * 0.5
		var pulse := 0.0 if reduced else sin(time * 6.0) * 0.08
		_glow.scale = Vector2(1.5, 2.6) * (1.0 + pulse)
		_glow.modulate = Color(1, 1, 1, 0.75)
		if not reduced and randf() < delta * 7.0:
			sparkle(_tower_point(randi() % 10) + Vector2(randf_range(-20, 20), 0), 1, 13.0)
	# Selo do valor ao lado do topo (do lado do meio da tela).
	var mult := YardRain.mult_for(count)
	_badge.visible = mult > 1.0
	_badge_pop = maxf(0.0, _badge_pop - delta)
	if _badge.visible:
		var text := "x%s" % String.num(mult, 1).trim_suffix(".0").replace(".", ",")
		if text != _badge_text or full != _badge_full:
			_badge_full = full
			_badge_text = text
			_badge_pop = 0.3
			_badge.queue_redraw()
		# Troca de lado com folga (não fica pulando no meio) e acompanha o topo sem atraso.
		if absf(_basket_x - 180.0) > 40.0 or _badge_side == 0.0:
			_badge_side = -1.0 if _basket_x > 180.0 else 1.0
		_badge_at = 34.0 * _badge_side if delta <= 0.0 or _badge_text == "" else lerpf(_badge_at, 34.0 * _badge_side, 1.0 - exp(-18.0 * delta))
		_badge.position = top + Vector2(_badge_at, -2.0)
		_badge.scale = Vector2.ONE * (1.0 + (0.0 if reduced else 0.45 * sin(_badge_pop / 0.3 * PI)))
	else:
		_badge_text = ""
	for i in range(_marks.size() - 1, -1, -1):
		_marks[i].t = float(_marks[i].t) + delta
		if float(_marks[i].t) >= float(_marks[i].life):
			_marks.remove_at(i)
	# Ventania: folhas voando na direção do vento.
	_wind_left = maxf(0.0, _wind_left - delta)
	if str(run.wind.state) == "":
		_wind_left = minf(_wind_left, 0.2)
	_wind_wait -= delta
	if _wind_left > 0.0 and _wind_wait <= 0.0 and not reduced:
		_wind_wait = 0.07
		var from := Vector2(-20.0 if _wind_dir > 0.0 else 380.0, randf_range(release_px(), mouth_px() + 40.0))
		particle(from, tex("leaf_%d" % (randi() % 3)), Color.WHITE, randf_range(14.0, 22.0), Vector2(_wind_dir * randf_range(300.0, 440.0), randf_range(-20.0, 50.0)), 1.4, 0.0, randf_range(-7.0, 7.0))
	_leaf_wait -= delta
	if _leaf_wait <= 0.0 and not reduced:
		_leaf_wait = randf_range(1.2, 2.4)
		if look == "autumn":   # folhas do pomar, coloridas e mais frequentes, só pelos lados
			_leaf_wait = randf_range(0.45, 0.9)
			var warm: Color = [Color("ffb52e"), Color("ff8a3c"), Color("ffd95a")][randi() % 3]
			var edge := randf_range(8.0, 66.0)
			particle(Vector2(edge if randf() < 0.5 else 360.0 - edge, release_px() + 60.0), _leaf_white(), warm, randf_range(12.0, 17.0),
					Vector2(randf_range(-12.0, 12.0), randf_range(52.0, 78.0)), 6.0, 0.0, randf_range(-1.8, 1.8))
			return
		if look in ["berry", "rainbow"]:   # pétalas da cerejeira e da glicínia, só pelos lados
			_leaf_wait = randf_range(0.35, 0.75)
			var tint: Color = ([Color("ffb7cf"), Color("ffd3e0"), Color("ff9dbd")] if look == "berry" else [Color("cdb2ff"), Color("e3d2ff"), Color("ffc4e4")])[randi() % 3]
			var from_side := randf_range(8.0, 66.0)
			particle(Vector2(from_side if randf() < 0.5 else 360.0 - from_side, release_px() + 60.0), _leaf_white(), tint, randf_range(9.0, 13.0),
					Vector2(randf_range(-16.0, 16.0), randf_range(34.0, 54.0)), 7.0, 0.0, randf_range(-1.4, 1.4))
			return
		var side := 20.0 if randf() < 0.5 else 340.0
		particle(Vector2(side + randf_range(-15, 15), _branch_top + 50.0), tex("leaf_%d" % (randi() % 3)), Color.WHITE, 14.0,
				Vector2(randf_range(-16.0, 16.0), randf_range(26.0, 40.0)), 5.0, 0.0, randf_range(-1.5, 1.5))


# --- Pintores -------------------------------------------------------------------------------------------------------

func _spot(x: float, y: float) -> Vector2:
	return Vector2(x, y - 20.0 + extra)


## Noite: estrelas que piscam, as lâmpadas da cerca respirando e vaga-lumes sobre a grama.
func _paint_night(node: Node2D) -> void:
	for i in 16:
		var at := _spot(44.0 + fposmod(i * 83.7, 272.0), 40.0 + fposmod(i * 47.3, 170.0))
		if at.distance_to(_spot(268.0, 90.0)) < 48.0:
			continue
		var beat := maxf(0.0, sin(time * (0.8 + 0.13 * (i % 5)) + i * 2.4))
		var arm := 1.6 + 3.2 * beat
		var light := Color(1.0, 0.98, 0.86, 0.25 + 0.7 * beat)
		node.draw_line(at - Vector2(arm, 0), at + Vector2(arm, 0), light, 1.3, true)
		node.draw_line(at - Vector2(0, arm), at + Vector2(0, arm), light, 1.3, true)
	for lamp: Vector2 in LAMPS:
		var beat := 0.5 + 0.5 * sin(time * 1.5 + lamp.x)
		var size_px := 24.0 + 9.0 * beat
		node.draw_texture_rect(_dot, Rect2(_spot(lamp.x, lamp.y) - Vector2.ONE * size_px * 0.5, Vector2.ONE * size_px), false, Color(1.0, 0.8, 0.4, 0.3 + 0.3 * beat))
	for i in 10:
		var t := time * (0.15 + 0.02 * (i % 3)) + i * 2.1
		var at := Vector2(180.0 + sin(t * 1.3 + i) * 165.0, _spot(0, 455.0 + 27.0 * i).y + cos(t * 2.1) * 15.0)
		var beat := maxf(0.0, sin(time * 1.3 + i * 1.7))
		node.draw_texture_rect(_dot, Rect2(at - Vector2(9, 9), Vector2(18, 18)), false, Color(1.0, 0.93, 0.5, 0.45 * beat))
		node.draw_circle(at, 1.7, Color(1.0, 1.0, 0.8, 0.95 * beat))


func _paint_sky(node: Node2D) -> void:
	if look == "night":
		_paint_night(node)
		return
	for i in 2:
		var x := fposmod(time * (4.0 + 2.0 * i) + 250.0 * i + 30.0, 500.0) - 80.0
		var y := release_px() + 55.0 + 85.0 * i
		for puff: Array in [[0.0, 0.0, 62.0], [30.0, -10.0, 54.0], [58.0, 2.0, 46.0]]:
			var size_px := float(puff[2]) * (1.0 - 0.2 * i)
			node.draw_texture_rect(_dot, Rect2(x + float(puff[0]) - size_px * 0.5, y + float(puff[1]) - size_px * 0.3, size_px, size_px * 0.6), false, Color(1, 1, 1, 0.7))


## Onde ficam os "!" (sem o pulinho). Dois nunca se empilham: o segundo vai para o lado.
func mark_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for mark: Dictionary in _marks:
		var kind := str(mark.kind)
		var at := Vector2(clampf(sx(float(mark.x)), 20.0, 340.0), release_px() + 42.0)
		if kind == "boot":
			at.y = _column_top(true) + 44.0
		elif kind == "thief":
			at.y = _tower_point(maxi(0, run.tower.size() - 1)).y
		elif kind == "wind":
			at.y = release_px() + 90.0
		var side := 1.0 if at.x < 180.0 else -1.0
		for step in 3:
			var free := true
			for other: Vector2 in points:
				if absf(other.x - at.x) < 34.0 and absf(other.y - at.y) < 120.0:
					at.x = other.x + side * 36.0
					free = false
			if free:
				break
		points.append(at)
	return points


## Altura (px360) para uma frase de tamanho `box` no meio da tela que não fica em cima de nenhum "!".
func clear_sign_y(y: float, box: Vector2) -> float:
	var points := mark_points()
	for step in points.size():
		var area := Rect2(180.0 - box.x * 0.5, y, box.x, box.y)
		for at: Vector2 in points:
			if area.intersects(Rect2(at - Vector2(17, 22), Vector2(34, 40))):
				y = at.y + 24.0
	return y


## A coluna clara antes da bota (e da abelha): estreita, sai de quem solta e some para baixo.
func _paint_back(node: Node2D) -> void:
	for mark: Dictionary in _marks:
		if not str(mark.kind) in ["boot", "bee"]:
			continue
		var x := sx(float(mark.x))
		var fade := clampf(float(mark.t) * 8.0, 0.0, 1.0)
		var boot := str(mark.kind) == "boot"
		var wide := 15.0 if boot else 12.0
		var top := _column_top(boot)
		var low := lerpf(top, ground_px(), 0.85)
		var color := Color(CORAL, (0.13 if boot else 0.07) * fade)
		var clear := Color(CORAL, 0.0)
		node.draw_polygon(PackedVector2Array([Vector2(x - wide, top), Vector2(x + wide, top), Vector2(x + wide, low), Vector2(x - wide, low)]),
				PackedColorArray([color, color, clear, clear]))


func _column_top(boot: bool) -> float:
	if boot and str(run.magpie.get("kind", "")) == "boot":
		return sy(float(run.magpie.y)) + 14.0
	return release_px()


func _paint_shadows(node: Node2D) -> void:
	var shadow := tex("shadow")
	var line := ground_px() - 3.0
	for item: Dictionary in run.falls:
		if str(item.state) != "fall":
			continue
		var near := clampf((float(item.y) - float(run.d.lines.release)) / (float(run.d.lines.ground) - float(run.d.lines.release)), 0.0, 1.0)
		var size_px := Vector2(20.0 + 30.0 * near, 6.0 + 9.0 * near)
		var bad := str(item.kind) in HAZARDS
		var at := Vector2(sx(float(item.x)), line)
		node.draw_texture_rect(shadow, Rect2(at - size_px * 0.5, size_px), false, Color(1, 1, 1, 0.35 + 0.5 * near))
		if bad:
			node.draw_set_transform(at, 0.0, Vector2(1.0, 0.32))
			node.draw_arc(Vector2.ZERO, size_px.x * 0.6, 0.0, TAU, 28, Color(CORAL, 0.35 + 0.55 * near), 5.0, true)
			node.draw_set_transform(Vector2.ZERO)
	var pot := Vector2(_pot.position.x, line + 4.0)
	node.draw_texture_rect(shadow, Rect2(pot - Vector2(52, 11), Vector2(104, 22)), false, Color(1, 1, 1, 0.8))


func _mark_sign(node: Node2D, at: Vector2) -> void:
	node.draw_circle(at, 15.0, Color("6b3f16"), true, -1.0, true)
	node.draw_circle(at, 13.0, CORAL, true, -1.0, true)
	node.draw_line(at + Vector2(0, -7.0), at + Vector2(0, 2.0), Color.WHITE, 4.0, true)
	node.draw_circle(at + Vector2(0, 7.0), 2.4, Color.WHITE, true, -1.0, true)


func _paint_front(node: Node2D) -> void:
	var bounce := 0.0 if reduced else absf(sin(time * 7.0)) * 5.0
	for at: Vector2 in mark_points():
		_mark_sign(node, at - Vector2(0, bounce))
	# Rastro curto e claro de quem cai.
	if not reduced:
		for item: Dictionary in run.falls:
			if str(item.state) != "fall" or float(item.age) < 0.25:
				continue
			var at := Vector2(sx(float(item.x)), sy(float(item.y)))
			if str(item.kind) == "bee":
				continue
			var color := Color(CORAL if str(item.kind) in HAZARDS else Color.WHITE, 0.55)
			for n in 2:
				var x := at.x + (-6.0 if n == 0 else 7.0)
				var from := at.y - 21.0 - 4.0 * n
				node.draw_line(Vector2(x, from), Vector2(x, from - 9.0), color, 2.6, true)
				node.draw_line(Vector2(x, from - 9.0), Vector2(x, from - 20.0 - 5.0 * n), Color(color, 0.25), 1.8, true)
			if str(item.kind) == "gold":
				node.draw_texture_rect(tex("spark"), Rect2(at + Vector2(12, -18) + Vector2(sin(time * 7.0) * 3.0, 0), Vector2(13, 13)), false)
				node.draw_texture_rect(tex("spark"), Rect2(at + Vector2(-24, 6), Vector2(10, 10) * (1.0 + 0.3 * sin(time * 9.0))), false)
	# Ímã ligado: aros puxando para o cesto.
	if run.magnet > 0.0:
		var mouth := basket_point()
		for n in 3:
			var p := fposmod(time * 1.4 + n / 3.0, 1.0)
			node.draw_arc(mouth, 56.0 * (1.0 - p) + 14.0, PI, TAU, 24, Color("ff6f6f", 0.7 * p), 3.0, true)
		node.draw_texture_rect(tex("magnet"), Rect2(_tiro.position + Vector2(-48.0 if _basket_x > 180.0 else 22.0, -34.0), Vector2(26, 26)), false)
	# Seta dourada apontando o pote quando a torre já vale.
	var guide := run.tower.size() >= 4 or (str(run.phase) == "lesson" and str(run.lesson.get("step", "")) == "deliver")
	if guide and str(run.pot.state) == "in" and run.delivering.is_empty() and _flights.is_empty() and not _sum_label.visible and not finished:
		var side := float(run.pot.side)
		var wave := 0.0 if reduced else sin(time * 5.0) * 4.0
		# Aponta para baixo, em cima do pote.
		var at := Vector2(clampf(jar_point().x - side * 2.0, 18.0, 342.0), jar_point().y - 26.0 + wave)
		var points := PackedVector2Array([Vector2(0, 15.0), Vector2(-13.0, 0), Vector2(-6.0, 0), Vector2(-6.0, -14.0),
				Vector2(6.0, -14.0), Vector2(6.0, 0), Vector2(13.0, 0)])
		for i in points.size():
			points[i] += at
		node.draw_colored_polygon(points, GOLD)
		points.append(points[0])
		node.draw_polyline(points, Color("9a5b10"), 2.0, true)


func _paint_badge(node: Node2D) -> void:
	if _badge_text == "":
		return
	var full := run.tower.size() >= int(run.d.lines.max_tower)
	node.draw_circle(Vector2.ZERO, 16.0, Color("8a4a12"), true, -1.0, true)
	node.draw_circle(Vector2.ZERO, 14.0, Color("ffb21f") if full else Color("f9822a"), true, -1.0, true)
	var font := HomeUi.theme(15).default_font
	node.draw_string_outline(font, Vector2(-20, 5), _badge_text, HORIZONTAL_ALIGNMENT_CENTER, 40, 15, 4, Color("7a3a08"))
	node.draw_string(font, Vector2(-20, 5), _badge_text, HORIZONTAL_ALIGNMENT_CENTER, 40, 15, Color.WHITE)


# --- Efeitos --------------------------------------------------------------------------------------------------------

func particle(at: Vector2, texture: Texture2D, color: Color, size_px: float, velocity: Vector2, life: float, gravity: float = 0.0, spin: float = 0.0) -> void:
	var entry := _particles[_particle_next]
	_particle_next = (_particle_next + 1) % _particles.size()
	var node: Sprite2D = entry.node
	node.texture = texture
	node.modulate = color
	node.position = at
	node.rotation = randf() * TAU
	node.scale = Vector2.ONE * size_px / maxf(1.0, float(texture.get_width()))
	node.visible = true
	entry.life = life
	entry.total = life
	entry.velocity = velocity
	entry.gravity = gravity
	entry.spin = spin
	entry.alpha = color.a


func sparkle(at: Vector2, count: int, size_px: float = 16.0) -> void:
	if reduced:
		return
	for i in count:
		var dir := Vector2.from_angle(TAU * float(i) / maxi(1, count) + randf() * 0.8)
		particle(at + dir * 8.0, tex("spark"), Color.WHITE, size_px * randf_range(0.7, 1.2), dir * randf_range(50.0, 130.0), randf_range(0.35, 0.6), 90.0, randf_range(-6.0, 6.0))


func burst(at: Vector2, name: String, count: int, size_px: float, speed: float) -> void:
	if reduced:
		return
	for i in count:
		particle(at + Vector2(randf_range(-12, 12), randf_range(-6, 6)), tex(name), Color.WHITE, size_px * randf_range(0.7, 1.3),
				Vector2(randf_range(-speed, speed), randf_range(-speed * 1.3, -speed * 0.2)), randf_range(0.45, 0.8), 420.0, randf_range(-9.0, 9.0))


func confetti(count: int) -> void:
	if reduced:
		return
	var colors := [Color("ff6f91"), Color("ffc93c"), Color("6fd3ff"), Color("7be07b"), Color("c49bff")]
	for i in count:
		particle(Vector2(randf() * 360.0, -20.0 - randf() * 120.0), _white, colors[i % colors.size()], randf_range(5.0, 8.0),
				Vector2(randf_range(-40, 40), randf_range(130.0, 260.0)), randf_range(1.6, 2.6), 90.0, randf_range(-9.0, 9.0))


func _dust(x: float, count: int) -> void:
	if reduced:
		return
	for i in count:
		particle(Vector2(x + randf_range(-10, 10), ground_px() - randf_range(2, 8)), _dot, Color(1.0, 0.97, 0.82, 0.85), randf_range(10.0, 18.0),
				Vector2(randf_range(-30, 30), randf_range(-34, -8)), randf_range(0.25, 0.45))


## Palavra que sobe do acerto; `to` finito = depois de um instante voa até lá (o placar).
func popup(at: Vector2, text: String, size_px: int, color: Color, to: Vector2 = Vector2.INF, life: float = 1.0) -> int:
	# A mesma palavra ainda na tela não se escreve por cima de si mesma.
	for live: Dictionary in _popups:
		if float(live.life) > 0.55 and (live.node as Label).text == text:
			live.life = life
			return _popups.find(live)
	var index := _popup_next
	var entry := _popups[_popup_next]
	_popup_next = (_popup_next + 1) % _popups.size()
	var label: Label = entry.node
	label.text = text
	if int(entry.px) != size_px or entry.color != color:
		entry.px = size_px
		entry.color = color
		label.theme = HomeUi.theme(size_px, color, Color("6b3a12"), 6)
	label.size = Vector2(180, 36)
	label.pivot_offset = label.size * 0.5
	var wide: float = label.theme.default_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var half := minf(wide * 0.5 + 10.0, 175.0)
	at.x = clampf(at.x, half, 360.0 - half)
	entry.from = at
	entry.to = to
	entry.total = life
	entry.life = life
	label.position = at - label.size * 0.5
	label.modulate.a = 1.0
	label.visible = true
	return index


func _drop_popup(text: String) -> void:
	for entry: Dictionary in _popups:
		if float(entry.life) > 0.0 and (entry.node as Label).text == text:
			entry.life = 0.0
			(entry.node as Label).visible = false


## Um "Salvou!" só, contando enquanto se salva.
func _popup_saved(at: Vector2) -> void:
	var index := int(_saved.entry)
	if index >= 0 and float(_popups[index].life) > 0.1 and (_popups[index].node as Label).text.begins_with("Salvou"):
		_saved.count = int(_saved.count) + 1
		var entry := _popups[index]
		(entry.node as Label).text = "Salvou %d!" % int(_saved.count)
		entry.life = float(entry.total)
		entry.from = Vector2(clampf(at.x, 70.0, 290.0), at.y)
		return
	_saved.count = 1
	_saved.entry = popup(at, "Salvou!", 22, Color("b8f27a"))


func _update_fx(delta: float) -> void:
	for entry: Dictionary in _particles:
		if float(entry.life) <= 0.0:
			continue
		entry.life = float(entry.life) - delta
		var node: Sprite2D = entry.node
		if float(entry.life) <= 0.0:
			node.visible = false
			continue
		var velocity: Vector2 = entry.velocity
		velocity.y += float(entry.gravity) * delta
		entry.velocity = velocity
		node.position += velocity * delta
		node.rotation += float(entry.spin) * delta
		node.modulate.a = float(entry.alpha) * clampf(float(entry.life) / float(entry.total) * 3.0, 0.0, 1.0)
	for entry: Dictionary in _popups:
		if float(entry.life) <= 0.0:
			continue
		entry.life = float(entry.life) - delta
		var label: Label = entry.node
		if float(entry.life) <= 0.0:
			label.visible = false
			continue
		var p := 1.0 - float(entry.life) / float(entry.total)
		var at: Vector2 = entry.from
		var to: Vector2 = entry.to
		var rise := Vector2(0, -34.0 * (1.0 - (1.0 - p) * (1.0 - p)))
		if to.is_finite():
			var go := smoothstep(0.0, 1.0, clampf((p - 0.35) / 0.65, 0.0, 1.0))
			at = (at + rise).lerp(to, go)
		else:
			at += rise
		label.position = at - label.size * 0.5
		label.scale = Vector2.ONE * (1.0 + (0.0 if reduced else 0.4 * maxf(0.0, 1.0 - p * 6.0)))
		label.modulate.a = clampf(float(entry.life) * 4.0, 0.0, 1.0)
