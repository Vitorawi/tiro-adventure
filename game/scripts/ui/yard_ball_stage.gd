extends Node2D
## Mundo desenhado da Bolinha "Vai buscar!" (tela `YardBallGame`, docs/plans/bolinha). Unidades `u` (1 px numa tela de 360
## de largura) com a projeção do motor (`YardBall.project`); a tela só muda a escala deste nó. Cada peça nasce uma vez
## (quando o motor a cria), depois só muda posição, escala, rotação e textura. Nada é lido do disco durante a partida.

const DIR := "res://assets/sprites/ui/yard/ball/"
const COURSE_DIR := "res://assets/sprites/ui/leash/course/"
const LEASH_DIR := "res://assets/sprites/ui/leash/"
const HAND := "res://assets/sprites/ui/cook_together/hand.png"
const ART := "res://data/yard_ball_art.json"
const PPU := 3.0              # pixels por u das peças
const TIRO_SCALE := 1.05
const SKINS := ["red", "tennis", "watermelon", "rainbow", "star", "ladybug", "gold", "galaxy"]
## A folha das bolinhas tem o dobro da resolução do resto (156 px para 26 u).
const BALL_FIT := 0.5
## Rastro de cada bolinha no ar: cor da fita e o enfeite que vai nela.
const TRAILS := {"red": Color(1, 1, 1, 0.5), "tennis": Color(0.8, 1.0, 0.2, 0.8), "watermelon": Color(0.55, 0.85, 0.35, 0.4),
	"rainbow": Color(1, 1, 1, 0.0), "star": Color(1.0, 0.86, 0.3, 0.55), "ladybug": Color(1, 0.45, 0.4, 0.3),
	"gold": Color(1.0, 0.76, 0.15, 0.8), "galaxy": Color(0.62, 0.35, 1.0, 0.75)}
const RAINBOW := [Color("ff5252"), Color("ff9f2e"), Color("ffe23a"), Color("58d86a"), Color("45a6ff"), Color("a368ff")]
const TRAIL_POINTS := 11
const BALLOONS := ["balloon_pink", "balloon_blue", "balloon_yellow"]
const CLOTHES := ["cloth_blue", "cloth_pink", "cloth_yellow"]
const BLOCKS := ["block_arch", "block_heart", "block_star", "block_roof"]
## Balança de leve as bandeirinhas e as folhas dos cantos do fundo desenhado (parado em "Menos animação").
const LAMPS: Array[Vector2] = [Vector2(40, 530), Vector2(97, 520), Vector2(157, 512), Vector2(227, 506), Vector2(292, 519),
		Vector2(350, 519), Vector2(413, 511), Vector2(447, 503), Vector2(507, 516), Vector2(557, 516), Vector2(645, 503),
		Vector2(687, 516), Vector2(740, 521), Vector2(778, 518), Vector2(812, 516), Vector2(843, 508)]
## Lagoa: a água ondula devagar e os ramos do salgueiro balançam.
const WATER := """shader_type canvas_item;
void fragment() {
	vec2 px = UV * vec2(1152.0, 2560.0);
	float water = smoothstep(745.0, 860.0, px.y) * (1.0 - smoothstep(1690.0, 1770.0, px.y));
	water *= smoothstep(90.0, 230.0, px.x) * (1.0 - smoothstep(930.0, 1060.0, px.x));
	float leaves = (1.0 - smoothstep(300.0, 460.0, px.y)) * max(1.0 - smoothstep(330.0, 420.0, px.x), smoothstep(880.0, 960.0, px.x));
	float near = mix(0.5, 1.5, clamp((px.y - 745.0) / 1000.0, 0.0, 1.0));
	vec2 move = vec2(sin(TIME * 1.1 + px.y * 0.045) + sin(TIME * 0.7 + px.y * 0.021 + px.x * 0.006), 0.5 * sin(TIME * 0.9 + px.x * 0.012)) * 5.0 * near * water;
	move += vec2(sin(TIME * 0.9 + px.y * 0.006 + px.x * 0.01) * 5.0 * clamp(px.y / 200.0, 0.2, 1.0), 0.0) * leaves;
	COLOR = texture(TEXTURE, UV + move / vec2(1152.0, 2560.0));
}
"""
const BREEZE := """shader_type canvas_item;
void fragment() {
	vec2 px = UV * vec2(1152.0, 2560.0);
	float flags = smoothstep(606.0, 632.0, px.y) * (1.0 - smoothstep(726.0, 752.0, px.y));
	float leaves = (1.0 - smoothstep(280.0, 350.0, px.y)) * max(1.0 - smoothstep(250.0, 380.0, px.x + px.y * 0.35), smoothstep(880.0, 960.0, px.x));
	vec2 move = vec2(sin(TIME * 2.1 + px.x * 0.045) * 3.0 * flags, cos(TIME * 1.7 + px.x * 0.03) * 1.2 * flags);
	move += vec2(sin(TIME * 1.3 + px.y * 0.021 + px.x * 0.012), cos(TIME * 1.1 + px.x * 0.017)) * 3.2 * leaves;
	COLOR = texture(TEXTURE, UV + move / vec2(1152.0, 2560.0));
}
"""
## Passos do galope: u percorridas (na escala 1) por quadro, com teto e piso de quadros por segundo.
const GALLOP_STEP := 27.0
const POUCH_W := 27.0           # meia largura do berço do elástico
const POUCH_Y := 7.0
const SQUASH_TIME := 0.3
const SHAKE_TIME := 0.55
const GOLD_RIM := Color("ffc400")      # alvo dourado (vale o dobro)
const GOLD_EDGE := Color("7a4a00")
const GOLD_TEXT := 17                  # "×2" em u (>= 14 px nos celulares)
const KICK_TIME := 0.34       # o quique para o lado depois de bater no alto
const KICK_SIDE := 34.0
## Ritmo das patas (quadros por segundo): o galope segue o chão percorrido, sem passar do teto; freando, vira trote.
const GALLOP_FPS := 12.0
const TROT_FPS := 10.0
const TROT_STEP := 17.0        # passada curta do trote (u de chão por quadro)
const ROPE := Color("a9713f")
const ROPE_DARK := Color("5a3418")
const Z_AIM := 960           # a mira fica por cima de tudo do campo
const CAMERA_DOWN := 20.0    # a câmera desce um pouco: menos tapete, mais céu
const GOLD := Color("ffc61f")
const CREAM := Color("fff3d6")
const CORAL := Color("ff5a4e")
const DANGERS := ["hen", "cat", "cloth", "wind"]
const SILHOUETTE := "shader_type canvas_item;\nrender_mode unshaded;\nvoid fragment() {\n\tCOLOR = vec4(COLOR.rgb, texture(TEXTURE, UV).a * COLOR.a);\n}\n"
## Contorno claro: a cor é só a do `modulate` (a silhueta comum multiplica pela cor do desenho e o claro sumia).
const SILHOUETTE_LIGHT := "shader_type canvas_item;\nrender_mode unshaded;\nvarying vec4 tint;\nvoid vertex() {\n\ttint = COLOR;\n}\nvoid fragment() {\n\tCOLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a);\n}\n"
const DOT_EDGE := Color("6b3f16")
const Z_CUSHION := 900
const Z_HAND := 910
const Z_FX := 980
const Z_TEXT := 1000

var run: YardBall.Run
var look := ""   # cenário da fase: "" quintal, "pond" lagoa, "fair" noite de festa
var extra := 0.0
var reduced := false
var duo := ""
var squeak := false
## Bolinha escolhida na coleção (vazio = a do save). Só enfeite: não muda nada da partida.
var skin := ""
var time := 0.0

var _art: Dictionary = {}
var _tex: Dictionary = {}
var _objects: Dictionary = {}    # id -> {node, o, parts, kind, seen}
var _balls: Dictionary = {}      # id -> {node, shadow, glow, trail}
var _prev_balls: Dictionary = {}
var _prev_objects: Dictionary = {}
var _prev_fetch: Dictionary = {}
var _dog: Dictionary = {}
var _friend: Dictionary = {}
var _cushion: Sprite2D
var _cushion_shadow: Sprite2D
var _dent: Sprite2D
var _trail_fx: Node2D
var _drop := {"t": 9.0, "from": Vector2.ZERO, "seconds": 0.28}
var _ready_aim := true
var _aim_layer: Node2D
var _rope_layer: Node2D
var _path: Dictionary = {}
var _drag := Vector2.ZERO
var _aiming := false
var _release := Vector2.ZERO    # puxada que acabou de soltar: o elástico volta em 0,12 s
var _release_left := 0.0
const TWANG := 0.25            # s que o elástico balança depois de solto
var _hold_left := 0.0          # pausa só de desenho no acerto (o motor segue)
var _hold_blend := 0.0         # alcançando o motor depois da pausa
var _held: Dictionary = {}     # nó -> posição segurada
const CATCH_UP := 0.09
var _band: Node2D
var _halo: Node2D
var _silhouette_light: ShaderMaterial
## Área do recado no alto (coordenadas do mundo): nenhum número passa por cima dele.
var text_block := Rect2()
## Chamada do pedido novo: por este tempo os alvos pulam juntos, com um anel dourado.
var _call_left := 0.0
var _call_time := 0.0
var _text_rects: Array[Rect2] = []
var _popup_born := 0
const TEXT_EDGE := 8.0
var _soft: Texture2D
var _white: Texture2D
var _particles: Array[Dictionary] = []
var _particle_next := 0
var _popups: Array[Dictionary] = []
var _popup_next := 0
var _rings: Array[Dictionary] = []
var _rings_layer: Node2D
var _combo: PanelContainer
var _combo_label: Label
var _combo_left := 0.0
var _wind_boost := 0.0
var _wind_angle := 0.0
var _spring: Dictionary = {}     # id do trampolim -> tempo desde o amassão
var _hen_scare := 9.0
var _happy := false
var _silhouette: ShaderMaterial
var _marks: Node2D
var _sky: Node2D
var _wind_layer: Node2D
var _last_popup := Vector2(-999, -999)
var _popup_at := -9.0
var _red_leg := 0
var _red_at := 0.0
var _warm: Node2D
var _warm_frames := 3


func setup(run_ref: YardBall.Run, extra_u: float, duo_id: String, has_squeak: bool) -> void:
	run = run_ref
	extra = extra_u
	duo = duo_id
	squeak = has_squeak
	if skin == "" and GameState.has_method("ball_skin"):
		skin = str(GameState.call("ball_skin"))
	if not SKINS.has(skin):
		skin = "red"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART))
	_art = (parsed as Dictionary).get("images", {})
	DogArt.dress("ball", _art)
	for name: String in _art:
		tex(name)
	_tex["hand"] = load(HAND)
	if duo != "":
		for n in 4:
			_tex["friend_%d" % n] = load(COURSE_DIR + "friend_%s_run_%d.png" % [duo, n])
		_tex["friend_sit"] = load(LEASH_DIR + "friend_%s_sit.png" % duo)
	_soft = _radial([Color(0, 0, 0, 0.36), Color(0, 0, 0, 0.0)])
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(image)
	_tex["glow"] = _radial([Color(1, 0.95, 0.6, 0.85), Color(1, 0.9, 0.4, 0.0)])
	_tex["dot"] = _radial([Color(1, 1, 1, 1), Color(1, 1, 1, 0.0)])
	_build_field()
	var shader := Shader.new()
	shader.code = SILHOUETTE
	_silhouette = ShaderMaterial.new()
	_silhouette.shader = shader
	_wind_layer = _painter(_paint_wind, 0)
	_marks = _painter(_paint_marks, Z_AIM - 5)
	_rope_layer = _painter(_paint_cloth_line, 0)
	_aim_layer = _painter(_paint_aim, Z_AIM)
	_rings_layer = _painter(_paint_rings, Z_FX)
	_trail_fx = _painter(_paint_trails, Z_FX - 1)
	_band = _painter(_paint_band, Z_HAND - 1)
	_halo = _painter(_paint_halo, 1)
	_build_home()
	_dog = _new_fetcher("tiro")
	if duo != "":
		_friend = _new_fetcher(duo)
	_build_pools()
	_warm_up()


## Na abertura desenha uma vez, escondido atrás do gramado, tudo o que só apareceria no meio da partida (formas com
## suavização, caixa com sombra, rastro, texturas das partículas e os textos): sem isso o primeiro uso engasga.
func _warm_up() -> void:
	_warm = Node2D.new()
	_warm.z_index = -30
	_warm.position = Vector2(180, 400)
	add_child(_warm)
	var names: Array = _art.keys()
	var warm := _warm
	warm.draw.connect(func() -> void:
		for i in names.size():
			warm.draw_texture_rect(tex(str(names[i])), Rect2(float(i % 12) * 14.0 - 80.0, float(i / 12) * 14.0, 12, 12), false, Color(1, 1, 1, 0.99))
		for n: String in ["glow", "dot"]:
			warm.draw_texture_rect(tex(n), Rect2(-20, -40, 40, 40), false, Color(1, 1, 1, 0.5))
		warm.draw_texture_rect(_white, Rect2(30, -30, 8, 8), false, Color("ff6f91"))
		warm.draw_circle(Vector2(0, 0), 20.0, Color(GOLD, 0.5), true, -1.0, true)
		warm.draw_arc(Vector2(0, 0), 30.0, 0.0, TAU, 48, GOLD, 4.0, true)
		warm.draw_polyline(PackedVector2Array([Vector2(-20, 0), Vector2(0, -20), Vector2(20, 0)]), ROPE, 4.0, true)
		warm.draw_colored_polygon(PackedVector2Array([Vector2(-7, 19), Vector2(7, 19), Vector2(0, 30)]), CREAM)
		var box := StyleBoxFlat.new()
		box.bg_color = CREAM
		box.set_corner_radius_all(20)
		box.set_border_width_all(2)
		box.shadow_size = 3
		box.shadow_color = Color(0.2, 0.1, 0.0, 0.22)
		warm.draw_style_box(box, Rect2(-60, -20, 120, 40)))
	var tinted := Sprite2D.new()
	tinted.texture = tex("hen_walk_0")
	tinted.material = _silhouette
	tinted.modulate = CORAL
	tinted.scale = Vector2(0.1, 0.1)
	_warm.add_child(tinted)
	var lit := tinted.duplicate() as Sprite2D
	lit.material = _light_material()   # o programa do contorno claro é montado agora, não no primeiro alvo
	_warm.add_child(lit)
	var trail := Line2D.new()
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	trail.width = 8.0
	trail.points = PackedVector2Array([Vector2(-30, 0), Vector2(0, 20), Vector2(30, 0)])
	_warm.add_child(trail)
	for pair: Array in [[22, "Bolona! Pegou no ar! Pedido do Tiro! Festa! Vem! Muito bem!"], [17, "×1.52.53"], [30, "×!"]]:
		var label := Label.new()
		label.theme = HomeUi.theme(int(pair[0]), Color("ffffff"), Color("6b3a12"), 4 if int(pair[0]) < 22 else 0)
		label.text = str(pair[1])
		_warm.add_child(label)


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


func _painter(callable: Callable, z: int) -> Node2D:
	var node := Node2D.new()
	node.z_index = z
	node.draw.connect(callable.bind(node))
	add_child(node)
	return node


func _sprite(parent: Node, name: String, at: Vector2, key: String = "foot", z: int = 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex(name)
	sprite.centered = false
	sprite.offset = -_anchor(name, key)
	sprite.scale = Vector2.ONE / PPU
	sprite.position = at
	sprite.z_index = z
	parent.add_child(sprite)
	return sprite


## Troca o desenho mantendo a âncora.
func _set_tex(sprite: Sprite2D, name: String, key: String = "foot") -> void:
	var texture := tex(name)
	if sprite.texture != texture:
		sprite.texture = texture
		sprite.offset = -_anchor(name, key)


func _shadow(parent: Node, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _soft
	sprite.z_index = z
	parent.add_child(sprite)
	return sprite


func _place_shadow(sprite: Sprite2D, at: Vector2, width: float, alpha: float = 1.0) -> void:
	sprite.position = at
	sprite.scale = Vector2(width, width * 0.34) / 64.0
	sprite.modulate.a = alpha


func depth(z: float) -> int:
	return int(clampf((3.2 - z) / 3.2, 0.0, 1.0) * 780.0) + 40


func project(x: float, z: float, h: float) -> Vector2:
	return YardBall.project(x, z, h, extra)


# --- Cenário fixo ---------------------------------------------------------------------------------------------------

func _build_field() -> void:
	look = str(YardBall.level_cfg(run.level).get("look", ""))
	var name := "field" if look == "" else "field_" + look
	var top_name := "field_top" if look == "" else "field_top_" + look
	if look != "":
		_art[name] = {"size": [1152, 2560], "bottom": [576, 2560], "file": name + ".webp"}
		_art[top_name] = {"size": [1152, 640], "bottom": [576, 640], "file": top_name + ".webp"}
	var bottom := Vector2(180.0, 780.0 + extra)
	var field := _sprite(self, name, bottom, "bottom", -20)
	field.offset = -Vector2(576, 2560)
	field.scale = Vector2.ONE / 3.2
	# O chão continua embaixo (espelhado) para quando o campo sobe, na escolha da bolinha.
	var below := _sprite(self, name, bottom + Vector2(0, -0.5), "bottom", -21)
	below.offset = -Vector2(576, 2560)
	below.scale = Vector2(1, -1) / 3.2
	var top := _sprite(self, top_name, bottom - Vector2(0, 799.7), "bottom", -20)
	top.offset = -Vector2(576, 640)
	top.scale = Vector2.ONE / 3.2
	if not reduced:
		var breeze := Shader.new()
		breeze.code = WATER if look == "pond" else BREEZE
		var material_field := ShaderMaterial.new()
		material_field.shader = breeze
		field.material = material_field
	_sky = _painter(_paint_sky, -19)


## Ponto do cenário: medida em px360 contada de cima da pintura.
func _spot(x: float, y: float) -> Vector2:
	return Vector2(x, y - 20.0 + extra)


## Noite de festa: as lâmpadas do varal respiram e uns vaga-lumes passeiam sobre a grama.
func _paint_fair(node: Node2D) -> void:
	var glow := tex("dot")
	for i in LAMPS.size():
		var at := _spot(LAMPS[i].x * 0.4, LAMPS[i].y * 0.4)
		var beat := 0.5 + 0.5 * sin(time * 1.6 + i * 1.9)
		var size_px := 26.0 + 10.0 * beat
		node.draw_texture_rect(glow, Rect2(at - Vector2.ONE * size_px * 0.5, Vector2.ONE * size_px), false, Color(1.0, 0.86, 0.45, 0.25 + 0.4 * beat))
	for i in 9:
		var t := time * (0.16 + 0.02 * (i % 3)) + i * 2.1
		var at := Vector2(180.0 + sin(t * 1.3 + i) * 165.0, _spot(0, 262.0 + 32.0 * i).y + cos(t * 2.1) * 16.0)
		var beat := maxf(0.0, sin(time * 1.4 + i * 1.7))
		node.draw_texture_rect(glow, Rect2(at - Vector2(9, 9), Vector2(18, 18)), false, Color(1.0, 0.93, 0.5, 0.45 * beat))
		node.draw_circle(at, 1.7, Color(1.0, 1.0, 0.8, 0.95 * beat))


## Lagoa: brilhinhos de sol que piscam na água.
func _paint_pond(node: Node2D) -> void:
	for i in 14:
		var turn := time * 0.35 + i * 0.37
		var k := fposmod(turn, 1.0)
		var seed_at := int(floor(turn)) * 7 + i * 13
		var at := _spot(48.0 + fposmod(seed_at * 61.7, 264.0), 262.0 + fposmod(seed_at * 37.3, 285.0))
		var glow := sin(k * PI)
		var wide := (7.0 + (i % 3) * 4.0) * (0.5 + 0.5 * glow)
		node.draw_line(at - Vector2(wide, 0), at + Vector2(wide, 0), Color(1, 1, 1, 0.7 * glow), 1.8, true)


## Bosque: os raios de sol respiram entre as copas e um pozinho dourado flutua na clareira.
func _paint_forest(node: Node2D) -> void:
	for i in 4:
		var beat := 0.5 + 0.5 * sin(time * 0.55 + i * 1.7)
		var from := _spot(214.0 + i * 19.0, 18.0)
		var to := _spot(96.0 + i * 46.0, 250.0)
		var wide := 7.0 + i * 1.5
		var light := Color(1.0, 0.95, 0.66, 0.05 + 0.13 * beat)
		node.draw_polygon(PackedVector2Array([from - Vector2(wide * 0.5, 0), from + Vector2(wide * 0.5, 0), to + Vector2(wide * 1.7, 0), to - Vector2(wide * 1.7, 0)]),
				PackedColorArray([light, light, Color(light, 0.0), Color(light, 0.0)]))
	var glow := tex("dot")
	for i in 12:
		var t := time * (0.1 + 0.015 * (i % 4)) + i * 1.9
		var at := Vector2(180.0 + sin(t * 1.4 + i) * 160.0, _spot(0, 215.0 + 26.0 * i).y + cos(t * 1.8) * 20.0)
		var beat := 0.35 + 0.65 * maxf(0.0, sin(time * 0.9 + i * 2.3))
		var size_px := 7.0 + (i % 3) * 2.5
		node.draw_texture_rect(glow, Rect2(at - Vector2.ONE * size_px * 0.5, Vector2.ONE * size_px), false, Color(1.0, 0.96, 0.7, 0.85 * beat))


## Estação: a chaminé da casinha solta fumaça e as penugens do trigo passam com o vento.
func _paint_station(node: Node2D) -> void:
	var soft := tex("dot")
	for i in 6:
		var k := fposmod(time * 0.16 + i / 6.0, 1.0)
		var at := _spot(320.0 - 34.0 * k * k - 6.0 * k, 126.0 - 58.0 * k)
		var size_px := 9.0 + 24.0 * k
		node.draw_texture_rect(soft, Rect2(at - Vector2.ONE * size_px * 0.5, Vector2.ONE * size_px), false, Color(1, 1, 1, 0.75 * sin(k * PI)))
	for i in 9:
		var x := fposmod(time * (16.0 + 3.0 * (i % 4)) + i * 71.0, 400.0) - 20.0
		var y := _spot(0, 268.0 + 31.0 * i).y + sin(time * 0.9 + i * 1.6) * 11.0
		var size_px := 5.0 + (i % 3) * 1.8
		node.draw_texture_rect(soft, Rect2(x - size_px * 0.5, y - size_px * 0.5, size_px, size_px), false, Color(1.0, 0.99, 0.9, 0.9))


## Fundo vivo: duas nuvens bem leves passando devagar e duas borboletas sobre o gramado.
func _paint_sky(node: Node2D) -> void:
	if look == "fair":
		_paint_fair(node)
		return
	if look == "pond":
		_paint_pond(node)
	elif look == "forest":
		_paint_forest(node)
	elif look == "station":
		_paint_station(node)
	if look != "forest":   # no bosque o céu é das copas
		_paint_clouds(node)
	_paint_butterflies(node)


func _paint_clouds(node: Node2D) -> void:
	var soft := tex("dot")
	for i in 2:
		var x := fposmod(time * (5.0 + 2.5 * i) + 230.0 * i, 520.0) - 80.0
		var y := 46.0 + 46.0 * i + extra * 0.25
		for puff: Array in [[0.0, 0.0, 62.0], [30.0, -9.0, 54.0], [58.0, 2.0, 46.0]]:
			var size_px := float(puff[2]) * (1.0 - 0.2 * i)
			node.draw_texture_rect(soft, Rect2(x + float(puff[0]) - size_px * 0.5, y + float(puff[1]) - size_px * 0.3, size_px, size_px * 0.6), false, Color(1, 1, 1, 0.75))


func _paint_butterflies(node: Node2D) -> void:
	for i in 2:
		var t := time * 0.23 + i * 2.6
		var at := Vector2(180.0 + sin(t) * 150.0 + sin(t * 2.7) * 14.0, YardBall.lane_y(3.0, extra) - 22.0 + cos(t * 1.9) * 26.0 + i * 12.0)
		var wing := tex("butterfly_%d" % (int(time * 9.0 + i) % 2))
		var size_px := wing.get_size() / PPU * 0.55
		node.draw_texture_rect(wing, Rect2(at - size_px * 0.5, size_px), false)


## Onde o Tiro está desenhado agora (com o desvio da espera), `h` u acima das patas.
func dog_point(h: float) -> Vector2:
	var node: Node2D = _dog.node
	return node.position + Vector2(0.0, -h * node.scale.x)


func seat() -> Vector2:
	return project(0.0, 0.0, 30.0)


func _build_home() -> void:
	_cushion_shadow = _shadow(self, Z_CUSHION - 1)
	var foot := seat() + Vector2(0.0, 50.0)
	_place_shadow(_cushion_shadow, foot + Vector2(0, -6), 118.0)
	_cushion = _sprite(self, "cushion", foot, "foot", Z_CUSHION)
	_cushion.scale = Vector2.ONE * 1.3 / PPU
	# Marca funda da bolinha: a almofada fica vazia até o Tiro trazer de volta.
	_dent = _shadow(self, Z_CUSHION + 1)
	_place_shadow(_dent, seat() + Vector2(0.0, 17.0), 62.0, 0.0)


func _new_fetcher(who: String) -> Dictionary:
	var shadow := _shadow(self, 0)
	var holder := Node2D.new()
	add_child(holder)
	var body := Sprite2D.new()
	body.centered = false
	holder.add_child(body)
	var ball := _sprite(holder, ball_art(), Vector2.ZERO, "center")
	ball.visible = false
	var bubble := Node2D.new()
	bubble.z_index = Z_FX
	bubble.visible = false
	add_child(bubble)
	bubble.draw.connect(func() -> void:
		bubble.draw_circle(Vector2(0, 0), 23.0, Color("8a5a2c"), true, -1.0, true)
		bubble.draw_circle(Vector2(0, 0), 20.5, Color("fff3d6"), true, -1.0, true)
		bubble.draw_colored_polygon(PackedVector2Array([Vector2(-7, 19), Vector2(7, 19), Vector2(0, 30)]), Color("fff3d6"))
		bubble.draw_texture_rect(tex("hand"), Rect2(-14, -16, 28, 30), false))
	var butterfly := _sprite(self, "butterfly_0", Vector2.ZERO, "center", Z_FX)
	butterfly.visible = false
	return {"who": who, "shadow": shadow, "node": holder, "body": body, "ball": ball, "bubble": bubble, "butterfly": butterfly,
			"phase": 0.0, "flip": false, "shift": 0.0, "present": 0.0, "cheer": 0.0}


func _build_pools() -> void:
	for i in 90:
		var sprite := Sprite2D.new()
		sprite.z_index = Z_FX
		sprite.visible = false
		add_child(sprite)
		_particles.append({"node": sprite, "life": 0.0})
	for i in 10:
		var label := Label.new()
		label.theme = HomeUi.theme(22, Color("ffffff"), Color("6b3a12"), 7)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(160, 40)
		label.z_index = Z_TEXT
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.pivot_offset = label.size * 0.5
		label.visible = false
		add_child(label)
		_popups.append({"node": label, "life": 0.0})
	# Desenha os números uma vez fora da tela: a primeira explosão de pontos não engasga rasterizando a fonte.
	for px: int in [GOLD_TEXT, 24, 26, 30, 31, 32, 34, 38, 40]:
		var warm := Label.new()
		warm.theme = HomeUi.theme(px, Color("ffffff"), Color("6b3a12"), 7)
		warm.text = "+0123456789×.! Trampolim! Boa! Ops! Dourado vale o dobro!"
		warm.position = Vector2(-600, -600)
		warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(warm)
	_combo = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f59a22")
	box.border_color = Color("fff3d6")
	box.set_border_width_all(2)
	box.set_corner_radius_all(16)
	box.content_margin_left = 9
	box.content_margin_right = 9
	_combo.add_theme_stylebox_override("panel", box)
	_combo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo.z_index = Z_TEXT - 1
	_combo_label = Label.new()
	_combo_label.name = "ComboValue"
	_combo_label.theme = HomeUi.theme(17, Color("ffffff"), Color("6b3a12"), 4)
	_combo.add_child(_combo_label)
	_combo.visible = false
	add_child(_combo)


# --- Interpolação ---------------------------------------------------------------------------------------------------

## Guardar as posições de antes do passo (a tela chama antes de cada `run.step()`).
func snapshot() -> void:
	for ball: Dictionary in run.balls:
		var at: Vector3 = _prev_balls.get(ball.id, Vector3.ZERO)
		at.x = ball.x
		at.y = ball.z
		at.z = ball.h
		_prev_balls[ball.id] = at
	for o: Dictionary in run.objects:
		_prev_objects[o.id] = Vector2(o.x, o.h)
	for fetcher: Dictionary in [run.dog, run.friend]:
		if not fetcher.is_empty():
			_prev_fetch[fetcher.who] = Vector2(fetcher.x, fetcher.z)


# --- Desenho por quadro ---------------------------------------------------------------------------------------------

func render(alpha: float, delta: float) -> void:
	time += delta
	if _warm != null:
		_warm_frames -= 1
		if _warm_frames <= 0:
			_warm.queue_free()
			_warm = null
	_call_left = maxf(0.0, _call_left - delta)
	_call_time += delta
	_render_objects(alpha, delta)
	_render_fetcher(_dog, run.dog, alpha, delta)
	if not _friend.is_empty():
		_render_fetcher(_friend, run.friend, alpha, delta)
	_render_balls(alpha, delta)
	_marks.queue_redraw()
	_band.queue_redraw()
	_halo.queue_redraw()
	_release_left = maxf(0.0, _release_left - delta)
	if not reduced:
		_sky.queue_redraw()
	_wind_layer.queue_redraw()
	_hold_frame(delta)
	_update_fx(delta)


## Peso do acerto: segura o desenho do que se mexe por um instante e depois alcança o motor sem pulo.
func punch(seconds: float) -> void:
	if reduced:
		return
	_held.clear()
	var nodes: Array = []
	for entry: Dictionary in _objects.values():
		nodes.append(entry.node)
	for view: Dictionary in [_dog, _friend]:
		if not view.is_empty():
			nodes.append(view.node)
	# Só as bolinhas no ar: a da mão segue o dedo, sem atraso.
	for ball: Dictionary in run.balls:
		if str(ball.state) in ["fly", "roll", "ground"] and _balls.has(int(ball.id)):
			var view: Dictionary = _balls[int(ball.id)]
			nodes.append_array([view.node, view.shadow, view.glow])
	for node: Node2D in nodes:
		_held[node] = node.position
	_hold_left = seconds
	_hold_blend = CATCH_UP


func _hold_frame(delta: float) -> void:
	if _held.is_empty():
		return
	var k := 0.0
	if _hold_left > 0.0:
		_hold_left -= delta
	else:
		_hold_blend -= delta
		k = 1.0 - clampf(_hold_blend / CATCH_UP, 0.0, 1.0)
	for node: Variant in _held:
		if is_instance_valid(node):
			(node as Node2D).position = (_held[node] as Vector2).lerp((node as Node2D).position, k)
	if _hold_left <= 0.0 and _hold_blend <= 0.0:
		_held.clear()


## Perigo: o motor marca (`danger`); sem a marca, valem os quatro tipos que atrapalham.
func is_danger(o: Dictionary) -> bool:
	return bool(o.get("danger", str(o.kind) in DANGERS))


## Contorno coral: a silhueta do desenho, tingida e um pouco para cada lado, atrás dele.
func _outline(sprite: Sprite2D) -> Array:
	var copies: Array = []
	for i in 8:
		var copy := Sprite2D.new()
		copy.centered = false
		copy.show_behind_parent = true
		copy.material = _silhouette
		sprite.add_child(copy)
		copies.append(copy)
	return copies


## É do tipo que o Tiro está pedindo agora?
func _wished(o: Dictionary) -> bool:
	var wish: Dictionary = run.wish
	if wish.is_empty() or wish.has("goal") or bool(wish.get("done", false)):
		return false
	var kind := str(o.get("kind", ""))
	return ("balloon" if kind == "party" else kind) == str(wish.kind)


func call_wish(seconds: float) -> void:
	_call_left = seconds
	_call_time = 0.0


## O desenho do alvo acertado, para o lugar da placa: a cor do balão ou a peça do bloco que caiu.
## Chamar antes de desenhar o quadro do acerto (as peças da torre ainda estão todas à vista).
func hit_art(id: int, kind: String) -> String:
	var entry: Dictionary = _objects.get(id, {})
	match kind:
		"balloon", "party":
			return str(entry.get("skin", BALLOONS[maxi(0, id) % 3]))
		"blocks":
			var shown := 0
			for part: Sprite2D in entry.get("parts", []):
				shown += 1 if part.visible else 0
			return str(BLOCKS[clampi(shown - 1, 0, BLOCKS.size() - 1)])
		"ducks":
			return "duck"
	return kind


## A bolinha bateu no alto: quica um tico para o lado enquanto cai (só o desenho).
func kick_ball(id: int) -> void:
	if reduced or not _balls.has(id):
		return
	var view: Dictionary = _balls[id]
	for ball: Dictionary in run.balls:
		if int(ball.id) == id:
			view["kick_side"] = -1.0 if float(ball.x) > 100.0 or (float(ball.x) >= -100.0 and id % 2 == 0) else 1.0
	view["kick"] = 0.0


## A locomotiva não cai: balança, apita uma fumacinha e segue.
func loco_hit(id: int) -> void:
	if not _objects.has(id):
		return
	var entry: Dictionary = _objects[id]
	entry["shake"] = 0.0 if reduced else SHAKE_TIME
	var node: Node2D = entry.node
	var s := node.scale.x
	var chimney := node.position + Vector2(-16.0 if bool(entry.flip) else 16.0, -72.0) * s
	for i in 4:
		particle(chimney, tex("puff"), Color.WHITE, (22.0 + 6.0 * i) * s, Vector2(randf_range(-30, 30), -50.0 - 24.0 * i), 0.7, -20.0)


func _light_material() -> ShaderMaterial:
	if _silhouette_light == null:
		var shader := Shader.new()
		shader.code = SILHOUETTE_LIGHT
		_silhouette_light = ShaderMaterial.new()
		_silhouette_light.shader = shader
	return _silhouette_light


## Contorno claro em volta do alvo inteiro (a torre de blocos toda): as cópias ficam atrás de todas as peças dele.
## `pace` maior = pulsa mais devagar.
func _sync_light(entry: Dictionary, parts: Array, color: Color, pace: float, width: float = 4.4) -> void:
	var node: Node2D = entry.node
	if not entry.has("light"):
		var copies: Array = []
		for i in parts.size() * 8:
			var copy := Sprite2D.new()
			copy.centered = false
			copy.material = _light_material()
			node.add_child(copy)
			node.move_child(copy, 0)
			copies.append(copy)
		entry["light"] = copies
	var pulse := 0.0 if reduced else sin(time * 6.0 / pace)
	var spread := (width + pulse * 1.4) / maxf(0.05, node.scale.x)
	var all: Array = entry.light
	for i in all.size():
		var copy: Sprite2D = all[i]
		var part: Sprite2D = parts[i / 8] if i / 8 < parts.size() else null
		copy.visible = part != null and part.visible
		if part == null:
			continue
		copy.texture = part.texture
		copy.offset = part.offset
		copy.flip_h = part.flip_h
		copy.scale = part.scale
		copy.rotation = part.rotation
		copy.position = part.position + Vector2.from_angle(TAU * float(i % 8) / 8.0) * spread
		copy.modulate = Color(color, 0.82 + 0.18 * pulse)


## Contorno dourado grosso, com beirada escura, colado no desenho (parado: não pulsa, para não parecer o brilho do pedido).
## Só há um dourado por vez; as cópias são criadas na primeira vez dele.
func _sync_gold(entry: Dictionary, parts: Array, on: bool) -> void:
	if not on:
		for copy: Sprite2D in entry.get("gold_rim", []):
			copy.visible = false
		return
	var node: Node2D = entry.node
	if not entry.has("gold_rim"):
		var copies: Array = []
		for i in parts.size() * 20:
			var copy := Sprite2D.new()
			copy.centered = false
			copy.material = _light_material()
			node.add_child(copy)
			node.move_child(copy, (parts[0] as Sprite2D).get_index())
			copies.append(copy)
		entry["gold_rim"] = copies
	var all: Array = entry.gold_rim
	var unit := 1.0 / maxf(0.05, node.scale.x)
	# Cada cópia entra logo antes da peça, por cima das anteriores: as primeiras (beirada escura) ficam atrás.
	for i in all.size():
		var copy: Sprite2D = all[i]
		var part: Sprite2D = parts[i / 20]
		var n := i % 20
		var edge := n < 10
		copy.visible = part.visible
		copy.texture = part.texture
		copy.offset = part.offset
		copy.flip_h = part.flip_h
		copy.scale = part.scale
		copy.rotation = part.rotation
		copy.position = part.position + Vector2.from_angle(TAU * float(n % 10) / 10.0) * (6.8 if edge else 4.8) * unit
		copy.modulate = GOLD_EDGE if edge else GOLD_RIM


## Estrelinhas girando em volta do dourado e a plaquinha "×2" em cima.
func _paint_gold(node: Node2D) -> void:
	for entry: Dictionary in _objects.values():
		var o: Dictionary = entry.o
		if not bool(o.get("gold", false)) or str(o.state) in ["hit", "leave", "fallen", "hide"] or float(entry.get("sink", 0.0)) > 0.5:
			continue
		var holder: Node2D = entry.node
		var s := YardBall.scale_at(float(o.z))
		var shape: Dictionary = run.body(o, run.time)
		var top := (float(shape.hi) - float(o.h)) * s
		var bottom := (float(shape.lo) - float(o.h)) * s
		var middle := holder.position - Vector2(0.0, (top + bottom) * 0.5)
		var rx := float(shape.half) * s + 11.0
		var ry := (top - bottom) * 0.5 + 6.0
		for i in 3:
			var turn := (0.0 if reduced else time * 2.6) + TAU * float(i) / 3.0 + 0.5
			var at := middle + Vector2(cos(turn) * rx, sin(turn) * ry)
			var radius := 7.0 if i == 0 else 5.6
			node.draw_colored_polygon(_star(at, radius + 2.6, turn), GOLD_EDGE)
			node.draw_colored_polygon(_star(at, radius, turn), Color("fff06a"))
		var box := Rect2(holder.position + Vector2(-17.0, -top - 27.0), Vector2(34.0, 21.0))
		node.draw_style_box(_gold_plate(), box)
		node.draw_string(_font(), box.position + Vector2(0.0, 16.0), "×2", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, GOLD_TEXT, Color("5a3300"))


var _gold_box: StyleBoxFlat
var _house_font: Font


func _gold_plate() -> StyleBoxFlat:
	if _gold_box == null:
		_gold_box = StyleBoxFlat.new()
		_gold_box.bg_color = Color("ffd838")
		_gold_box.border_color = GOLD_EDGE
		_gold_box.set_border_width_all(2)
		_gold_box.set_corner_radius_all(10)
		_gold_box.anti_aliasing = true
	return _gold_box


func _font() -> Font:
	if _house_font == null:
		_house_font = load(HomeUi.FONT) as Font
	return _house_font


## Estouro dourado do acerto no dourado.
func gold_burst(at: Vector2, size_px: float) -> void:
	sparkle(at, 18, 24.0, GOLD_RIM)
	ring(at, size_px, 1.0)
	ring(at, size_px * 0.55, 1.0)
	for i in 10:
		var dir := Vector2.from_angle(TAU * float(i) / 10.0)
		particle(at + dir * 12.0, tex("star"), GOLD_RIM.lerp(Color.WHITE, 0.25 * float(i % 2)), 17.0, dir * 150.0 + Vector2(0, -60), 0.65, 300.0, randf_range(-6.0, 6.0))


## `pace` menor = pulsa mais depressa.
func _sync_outline(entry: Dictionary, sprite: Sprite2D, color: Color = CORAL, pace: float = 1.0) -> void:
	if not entry.has("outline"):
		entry["outline"] = _outline(sprite)
	var pulse := 0.0 if reduced else sin(time * 6.0 / pace)
	var spread := (3.2 + pulse * 0.9) / maxf(0.05, absf(sprite.scale.x) * (entry.node as Node2D).scale.x)
	var copies: Array = entry.outline
	for i in 8:
		var copy: Sprite2D = copies[i]
		copy.texture = sprite.texture
		copy.offset = sprite.offset
		copy.flip_h = sprite.flip_h
		copy.position = Vector2.from_angle(TAU * i / 8.0) * spread
		copy.modulate = Color(color, 0.82 + 0.18 * pulse)


## Plaquinhas "!" dos perigos que acabaram de entrar ou vão agir.
func _paint_marks(node: Node2D) -> void:
	if _call_left > 0.0:
		_paint_call(node)
	_paint_gold(node)
	for entry: Dictionary in _objects.values():
		var o: Dictionary = entry.o
		if not is_danger(o) or str(o.state) in ["hit", "leave", "off", "flee", "fallen"]:
			continue
		# O varal inteiro ganha uma plaquinha só, no meio.
		if str(entry.kind) == "cloth" and int(o.index) != _marked_cloth():
			continue
		var warning: Variant = o.get("warn", str(o.state) == "warn")
		var on := (warning is bool and bool(warning)) or (not warning is bool and float(warning) > 0.0)
		if not on and float(entry.get("age", 9.0)) > 1.6:
			continue
		var holder: Node2D = entry.node
		var height := float(o.get("height", 60.0)) * YardBall.scale_at(float(o.z))
		var at := holder.position + Vector2(0, -height - 16.0)
		if str(entry.kind) == "cloth":
			at = holder.position + Vector2(0, -16.0)
		at.y -= absf(sin(time * 7.0)) * (0.0 if reduced else 5.0)
		node.draw_circle(at, 13.0, DOT_EDGE, true, -1.0, true)
		node.draw_circle(at, 11.4, CORAL, true, -1.0, true)
		node.draw_line(at + Vector2(0, -6.0), at + Vector2(0, 1.5), Color.WHITE, 3.6, true)
		node.draw_circle(at + Vector2(0, 6.0), 2.1, Color.WHITE, true, -1.0, true)


## Anel dourado em volta de cada alvo que vale para o pedido que acabou de entrar.
func _paint_call(node: Node2D) -> void:
	for entry: Dictionary in _objects.values():
		var o: Dictionary = entry.o
		if not _wished(o) or str(o.state) in ["hit", "leave", "fallen"]:
			continue
		var holder: Node2D = entry.node
		var s := YardBall.scale_at(float(o.z))
		var height := float(o.get("height", 60.0))
		var middle := holder.position
		if not str(entry.kind) in ["balloon", "party"]:
			middle.y -= height * 0.5 * s
		var radius := maxf(float(o.get("width", 60.0)), height) * 0.6 * s + 5.0
		if not reduced:
			radius *= 1.0 + 0.08 * sin(_call_time * 10.0)
		node.draw_arc(middle, radius, 0.0, TAU, 48, Color("8a5a12"), 6.5, true)
		node.draw_arc(middle, radius, 0.0, TAU, 48, Color("ffd34d"), 4.0, true)


## A peça do varal que leva a plaquinha: a do meio, ou a primeira que ainda está presa.
func _marked_cloth() -> int:
	var first := -1
	for o: Dictionary in run.objects:
		if str(o.kind) != "cloth" or str(o.state) in ["leave", "fallen"]:
			continue
		if int(o.index) == 1:
			return 1
		if first < 0:
			first = int(o.index)
	return first


## Vento do cata-vento: faixas brancas curvas indo para o lado que empurra.
func _paint_wind(node: Node2D) -> void:
	for entry: Dictionary in _objects.values():
		if str(entry.kind) != "wind" or str(entry.o.state) == "leave":
			continue
		var holder: Node2D = entry.node
		var s := holder.scale.x
		var side := float(entry.o.get("side", 1.0))
		var hub := holder.position + Vector2(0, -float(entry.o.h) * s)
		_wind_layer.z_index = holder.z_index - 2
		for n in 3:
			var p := fposmod(time * (0.0 if reduced else 1.1) + n / 3.0, 1.0)
			var start := hub + Vector2(side * (14.0 + 58.0 * p) * s, (float(n) - 1.0) * 17.0 * s)
			var points := PackedVector2Array()
			for i in 9:
				var f := i / 8.0
				points.append(start + Vector2(side * 30.0 * f * s, (-sin(f * PI) * 7.0 + f * f * 5.0) * s))
			node.draw_polyline(points, Color(0.36, 0.5, 0.62, 0.45 * sin(p * PI)), 5.0 * s + 1.0, true)
			node.draw_polyline(points, Color(1, 1, 1, 0.95 * sin(p * PI)), 3.0 * s + 0.6, true)


## A pastilha do combo quebra em pedacinhos.
func break_combo(at: Vector2) -> void:
	if _combo.visible:
		at = _combo.position + _combo.size * 0.5
	_combo.visible = false
	_combo_left = 0.0
	for i in 9:
		var dir := Vector2.from_angle(TAU * i / 9.0 + randf())
		particle(at + dir * 7.0, _white, Color("f59a22") if i % 3 else Color("fff3d6"), randf_range(7.0, 11.0),
				dir * randf_range(60.0, 140.0) + Vector2(0, -60), 0.7, 420.0, randf_range(-9.0, 9.0))


## Roupa derrubada do varal (o motor diz qual pelo `index`; ela volta sozinha).
func cloth_fall(index: int) -> void:
	for entry: Dictionary in _objects.values():
		if str(entry.kind) == "cloth" and int(entry.o.get("index", -1)) == index:
			var node: Node2D = entry.node
			debris(node.position + Vector2(0, 26.0 * node.scale.x), CLOTHES[int(entry.o.id) % 3], 42.0 * node.scale.x,
					Vector2(randf_range(-40, 40), -60.0), node.position.y + 80.0 * node.scale.x)


func _render_objects(alpha: float, delta: float) -> void:
	_wind_boost = maxf(0.0, _wind_boost - delta * 1.2)
	_hen_scare += delta
	var alive := {}
	var cloth := false
	for o: Dictionary in run.objects:
		alive[o.id] = true
		if not _objects.has(o.id):
			_objects[o.id] = _build_object(o)
		var entry: Dictionary = _objects[o.id]
		entry.o = o
		entry["age"] = float(entry.get("age", 0.0)) + delta
		var prev: Vector2 = _prev_objects.get(o.id, Vector2(o.x, o.h))
		var x := lerpf(prev.x, float(o.x), alpha) if absf(float(o.x) - prev.x) < 60.0 else float(o.x)
		var h := lerpf(prev.y, float(o.h), alpha)
		cloth = cloth or str(o.kind) == "cloth"
		_render_object(entry, o, x, h, delta)
	for id: int in _objects.keys():
		if not alive.has(id):
			(_objects[id].node as Node).queue_free()
			if _objects[id].has("shadow"):
				(_objects[id].shadow as Node).queue_free()
			_objects.erase(id)
			_prev_objects.erase(id)
	if cloth or _rope_layer.visible:
		_rope_layer.visible = cloth
		_rope_layer.z_index = depth(2.0) - 3
		_rope_layer.queue_redraw()


func _build_object(o: Dictionary) -> Dictionary:
	var kind := str(o.kind)
	var node := Node2D.new()
	add_child(node)
	var entry := {"node": node, "kind": kind, "o": o, "parts": [], "hit": false, "flip": false, "walk": randf()}
	match kind:
		"trampoline":
			(entry.parts as Array).append(_sprite(node, "tramp", Vector2.ZERO))
		"blocks":
			var y := 0.0
			for i in BLOCKS.size():
				var part := _sprite(node, BLOCKS[i], Vector2(0, y))
				(entry.parts as Array).append(part)
				y -= float(_art[BLOCKS[i]].get("stack", 80)) / PPU
		"bear", "gift":
			(entry.parts as Array).append(_sprite(node, kind, Vector2.ZERO))
		"ducks":
			(entry.parts as Array).append(_sprite(node, "duck", Vector2.ZERO))
			if look == "pond":   # na lagoa ele boia: nada de carrinho, e uma ondinha clara no lugar das rodas
				entry["wheels"] = []
				entry["wheel_size"] = 1.0
				var ripple := Sprite2D.new()
				ripple.texture = _radial([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0)])
				ripple.position.y = -3.0
				node.add_child(ripple)
				node.move_child(ripple, 0)
				entry["ripple"] = ripple
			else:
				_add_wheels(entry, node, 17.0, 0.72)
		"loco":
			(entry.parts as Array).append(_sprite(node, "loco", Vector2.ZERO))
			_add_wheels(entry, node, 24.0, 1.0)
		"train":
			var name := "wagon_blue" if int(o.id) % 2 == 0 else "wagon_pink"
			entry["cargo"] = name
			if name == "wagon_blue":
				entry["rider"] = _sprite(node, "rider_down", Vector2(0.0, -12.0))
			(entry.parts as Array).append(_sprite(node, name, Vector2.ZERO))
			_add_wheels(entry, node, 19.0, 1.0)
		"balloon", "party":
			var name: String = BALLOONS[int(o.id) % 3]
			entry["skin"] = name
			(entry.parts as Array).append(_sprite(node, name, Vector2.ZERO, "center"))
		"star":
			var glow := Sprite2D.new()
			glow.texture = tex("glow")
			node.add_child(glow)
			(entry.parts as Array).append(_sprite(node, "star", Vector2.ZERO, "center"))
			entry["glow"] = glow
		"cloth":
			(entry.parts as Array).append(_sprite(node, CLOTHES[int(o.id) % 3], Vector2.ZERO, "top"))
		"wind":
			(entry.parts as Array).append(_sprite(node, "stick", Vector2.ZERO))
			(entry.parts as Array).append(_sprite(node, "pinwheel", Vector2.ZERO, "center"))
		"hen":
			(entry.parts as Array).append(_sprite(node, "hen_walk_0", Vector2.ZERO))
		"cat":
			(entry.parts as Array).append(_sprite(node, "cat_peek", Vector2.ZERO))
	if kind not in ["star", "cloth"]:
		entry["shadow"] = _shadow(self, 0)
	return entry


## Rodinhas soltas: giram pela distância andada; o corpo balança por cima delas.
func _add_wheels(entry: Dictionary, node: Node2D, half: float, size_fit: float) -> void:
	var wheels: Array = []
	for side: float in [-1.0, 1.0]:
		var wheel := _sprite(node, "wheel", Vector2(side * half, -11.0 * size_fit), "center")
		wheel.scale = Vector2.ONE * size_fit / PPU
		wheels.append(wheel)
	entry["wheels"] = wheels
	entry["wheel_size"] = 11.0 * size_fit


## Achata, estica e volta com mola nos primeiros 0,22 s de um acerto.
func _squash(t: float) -> Vector2:
	if t < 0.08:
		return Vector2(1.28, 0.72)
	if t < 0.22:
		var p := (t - 0.08) / 0.14
		return Vector2(1.28, 0.72).lerp(Vector2(0.86, 1.18), minf(1.0, p * 1.6))
	var back := clampf((t - 0.22) / 0.2, 0.0, 1.0)
	return Vector2(0.86, 1.18).lerp(Vector2.ONE, back)


func _render_object(entry: Dictionary, o: Dictionary, x: float, h: float, delta: float) -> void:
	var node: Node2D = entry.node
	var kind := str(entry.kind)
	var lane := float(o.z)
	var s := YardBall.scale_at(lane)
	var t := float(o.t)
	var state := str(o.state)
	var alpha := 1.0
	var shift := 0.0
	var enter := float(run.d.match.enter)
	var side := -1.0 if float(o.get("base_x", x)) < 0.0 else 1.0
	if state == "enter" and kind not in ["trampoline", "cat", "hen"]:
		var p := clampf(t / enter, 0.0, 1.0)
		shift = side * (1.0 - p) * (1.0 - p) * 260.0
	elif state == "leave":
		var p := clampf(t / enter, 0.0, 1.0)
		shift = side * p * p * 280.0
		alpha = 1.0 - p
	var fade := 0.0
	if kind == "trampoline":
		# Usado: some encolhendo e volta do mesmo jeito.
		var target := 1.0 if state == "hide" else 0.0
		fade = target if reduced else move_toward(float(entry.get("gone", target)), target, delta * 2.2)
		entry["gone"] = fade
		alpha *= 1.0 - fade
		node.visible = fade < 0.99
	var at := project(x + shift / maxf(s, 0.3), lane, 0.0)
	var up := project(x, lane, h).y - project(x, lane, 0.0).y
	node.position = at + Vector2(0, up)
	# `size` encolhe o desenho inteiro (rodas, bonequinho, brilho e contorno são filhos), com o pé no mesmo chão.
	var shrink := float(o.get("size", 1.0))
	node.scale = Vector2(s, s) * (1.0 - 0.45 * smoothstep(0.0, 1.0, fade)) * shrink
	# Atingido: achata e volta de mola.
	var squashed := float(entry.get("squash", 0.0))
	if squashed > 0.0:
		entry["squash"] = squashed - delta
		var since_hit := SQUASH_TIME - squashed
		var k := exp(-14.0 * since_hit) * cos(30.0 * since_hit) * clampf(squashed / 0.05, 0.0, 1.0)
		node.scale *= Vector2(1.0 + 0.3 * k, 1.0 - 0.3 * k)
	node.z_index = depth(lane)
	if _call_left > 0.0 and not reduced and _wished(o) and state not in ["hit", "leave", "fallen"]:
		node.position.y -= absf(sin(_call_time * PI * 2.5)) * 18.0 * s
	var shake := float(entry.get("shake", 0.0))
	if shake > 0.0:
		entry["shake"] = shake - delta
		node.rotation = sin((SHAKE_TIME - shake) * 38.0) * 0.16 * (shake / SHAKE_TIME)
	elif kind == "loco":
		node.rotation = 0.0
	var parts: Array = entry.parts
	var hit := state == "hit"
	if hit and not bool(entry.hit):
		entry.hit = true
		if not reduced:
			entry["squash"] = SQUASH_TIME
		_burst_for(entry, o)
	var shadow_width := float(o.width) * s * 1.1   # width/height do motor já vêm encolhidos
	match kind:
		"trampoline":
			node.z_index = depth(lane) - 30
			var sprite: Sprite2D = parts[0]
			var fit := float(o.width) / (334.0 / PPU)
			var name := "tramp"
			var blocked := is_blocked(o)
			sprite.self_modulate = Color(0.72, 0.72, 0.76) if blocked else Color.WHITE
			if blocked:
				name = "tramp_down"
			if state == "squash":
				name = "tramp_down" if t < 0.06 else "tramp_up"
				_spring[o.id] = 0.0
			_set_tex(sprite, name)
			var wobble := 0.0
			var since := float(_spring.get(o.id, 9.0))
			if since < 0.5 and state != "squash":
				wobble = sin(since * 34.0) * 0.14 * (1.0 - since / 0.5)
			_spring[o.id] = since + delta
			sprite.scale = Vector2(fit * (1.0 - wobble * 0.5), fit * (1.0 + wobble)) / PPU
			shadow_width = float(o.width) * s * 1.15
		"blocks":
			var hp := 4 if int(o.hp) >= 3 else int(o.hp) + 1
			if hit:
				hp = 0
			for i in parts.size():
				(parts[i] as Sprite2D).visible = i < hp
			node.rotation = 0.0 if reduced else sin(time * 2.0 + float(o.id)) * 0.012
		"bear":
			var sprite: Sprite2D = parts[0]
			sprite.rotation = 0.0 if reduced else sin(time * 2.6 + float(o.id)) * 0.05
			var hide := 1.0 if state == "hide" else 0.0
			entry["sink"] = move_toward(float(entry.get("sink", 0.0)), hide, delta * 4.0)
			var sink := float(entry.sink)
			sprite.position.y = sink * 26.0
			sprite.scale = Vector2(1.0, 1.0 - sink * 0.45) / PPU
			sprite.modulate.a = 1.0 - sink * 0.75
			if hit:
				var p := clampf((t - 0.2) / 0.5, 0.0, 1.0)
				var face := "bear_squash" if t < 0.09 else "bear_tall" if t < 0.3 else "bear"
				_set_tex(sprite, face, "center")
				sprite.position = Vector2(0, -34.0 - sin(p * PI) * 60.0)
				sprite.scale = _squash(t) / PPU
				sprite.rotation = TAU * p
				alpha *= 1.0 - clampf((p - 0.7) / 0.3, 0.0, 1.0)
		"ducks", "loco", "train":
			var sprite: Sprite2D = parts[0]
			var prev: Vector2 = _prev_objects.get(o.id, Vector2(o.x, o.h))
			var dx := float(o.x) - prev.x
			if state == "enter":
				entry.flip = side > 0.0
			elif absf(dx) > 0.05:
				entry.flip = dx < 0.0
			sprite.flip_h = bool(entry.flip)
			var rolled := 0.0 if absf(dx) > 40.0 else dx
			for wheel: Sprite2D in entry.wheels:
				wheel.rotation += rolled / float(entry.wheel_size) + (shift - float(entry.get("shift", shift))) / float(entry.wheel_size)
			entry["shift"] = shift
			var rolling := float(o.get("speed", 0.0)) > 0.0 or state != "idle" or absf(dx) > 0.05
			var beat := time * 11.0 + float(o.id) * 2.0
			var lift := 7.0 if kind == "ducks" else 6.0
			var bob := -absf(sin(beat)) * 2.2 if rolling and not reduced else 0.0
			sprite.position.y = -lift + bob
			sprite.rotation = sin(beat) * (0.055 if kind == "ducks" else 0.022) if rolling and not reduced \
					else (0.0 if reduced else sin(time * 2.2 + float(o.id)) * 0.02)
			var face := str(entry.cargo) if kind == "train" else "loco"
			if kind == "ducks":
				face = "duck_quack" if not reduced and fposmod(time + float(o.id) * 0.9, 3.1) < 0.22 else "duck"
			if hit:
				var p := clampf((t - 0.1) / 0.55, 0.0, 1.0)
				if kind == "ducks":
					face = "duck_squash" if t < 0.1 else "duck_quack"
				sprite.scale = _squash(t) / PPU
				sprite.rotation = (PI * 0.55 if sprite.flip_h else -PI * 0.55) * p
				sprite.position.y = -lift - sin(p * PI) * 30.0
				alpha *= 1.0 - clampf((p - 0.55) / 0.45, 0.0, 1.0)
				for wheel: Sprite2D in entry.wheels:
					wheel.visible = p <= 0.0
			_set_tex(sprite, face)
			var a := _anchor(face, "foot")
			if entry.has("ripple"):   # só o corpo, da linha da água para cima
				var full := sprite.texture.get_size()
				a.y = floorf(full.y * 0.77)
				sprite.region_enabled = true
				sprite.region_rect = Rect2(0, 0, full.x, a.y)
				sprite.position.y += lift - 1.0
				var ripple: Sprite2D = entry.ripple
				var breath := 0.0 if reduced else sin(time * 3.0 + float(o.id)) * 0.06
				ripple.scale = Vector2(1.0 + breath, 0.26) * 84.0 / ripple.texture.get_width()
				ripple.visible = not hit
			sprite.offset = -Vector2(float(sprite.texture.get_width()) - a.x if sprite.flip_h else a.x, a.y)
			if entry.has("rider"):
				var rider: Sprite2D = entry.rider
				_set_tex(rider, "rider_up" if not reduced and fposmod(time * 1.6 + float(o.id), 2.0) < 1.0 else "rider_down")
				rider.position.y = -18.0 + bob * 1.6
				rider.visible = not hit
		"balloon", "party":
			var sprite: Sprite2D = parts[0]
			var size_fit := 1.0 if kind == "balloon" else 0.95
			sprite.scale = Vector2.ONE * size_fit / PPU
			sprite.rotation = sin(time * 1.8 + float(o.id)) * 0.09
			if kind == "party":
				node.position.y -= 46.0 * s
			if hit:
				if t < 0.08:
					_set_tex(sprite, str(entry.skin) + "_squash", "center")
				else:
					_set_tex(sprite, str(entry.skin) + "_burst", "center")
					var p := clampf((t - 0.08) / 0.32, 0.0, 1.0)
					sprite.scale = Vector2.ONE * (0.85 + p * 0.55) * size_fit / PPU
					alpha *= 1.0 - p * p
		"gift":
			var sprite: Sprite2D = parts[0]
			sprite.rotation = 0.0 if reduced else sin(time * 3.4 + float(o.id)) * 0.06
			if hit:
				var p := clampf(t / 0.5, 0.0, 1.0)
				sprite.scale = Vector2(1.0 + p * 0.45, 1.0 - p * 0.35) / PPU
				alpha *= 1.0 - p
		"star":
			var sprite: Sprite2D = parts[0]
			var glow: Sprite2D = entry.glow
			var pulse := 1.0 + (0.0 if reduced else 0.07 * sin(time * 4.0))
			sprite.scale = Vector2.ONE * pulse / PPU
			sprite.rotation = sin(time * 1.3) * 0.08
			glow.scale = Vector2.ONE * (2.0 + 0.25 * sin(time * 4.0))
			if hit:
				var p := clampf(t / 0.5, 0.0, 1.0)
				sprite.scale = Vector2.ONE * (1.0 + p * 1.2) / PPU
				glow.scale = Vector2.ONE * (2.0 + p * 4.0)
				alpha *= 1.0 - p
		"cloth":
			var sprite: Sprite2D = parts[0]
			node.position = project(x + shift / maxf(s, 0.3), lane, 104.0)
			sprite.rotation = sin(time * 2.4 + float(o.id)) * 0.08
			sprite.visible = state != "fallen"
			node.z_index = depth(lane) - 2
		"wind":
			var stick: Sprite2D = parts[0]
			var wheel: Sprite2D = parts[1]
			node.position = at
			stick.scale = Vector2(1.0, float(o.h) / (208.0 / PPU)) / PPU
			wheel.position = Vector2(0, -float(o.h))
			wheel.scale = Vector2.ONE * float(o.width) / (256.0 / PPU) / PPU
			_wind_angle += delta * float(o.get("side", 1.0)) * (2.4 + _wind_boost * 14.0)
			wheel.rotation = _wind_angle
			shadow_width = 40.0 * s
		"hen":
			var sprite: Sprite2D = parts[0]
			var prev: Vector2 = _prev_objects.get(o.id, Vector2(o.x, o.h))
			var dx := float(o.x) - prev.x
			if absf(dx) < 40.0:
				entry.walk = float(entry.walk) + absf(dx) / 11.0
			var name := "hen_walk_%d" % (int(entry.walk) % 6)
			var facing := float(o.get("side", 1.0)) < 0.0
			if _hen_scare < 0.45:
				name = "hen_scare_%d" % (int(time * 12.0) % 2)
			elif state == "off":
				name = "hen_flee_%d" % (int(entry.walk) % 2)
				if absf(dx) > 0.05:
					facing = dx < 0.0
			elif state == "sit":
				name = "hen_sit_%d" % (1 if fposmod(time, 2.4) > 2.1 else 0)
			_set_tex(sprite, name)
			sprite.flip_h = facing
			var a := _anchor(name, "foot")
			sprite.offset = -Vector2(float(sprite.texture.get_width()) - a.x if sprite.flip_h else a.x, a.y)
			var step := 0.0 if reduced or absf(dx) < 0.05 else -absf(sin(float(entry.walk) * PI / 3.0)) * 2.5
			sprite.position.y = step
			sprite.scale = Vector2.ONE / PPU
			if state == "sit":
				var breath := 0.0 if reduced else sin(time * 3.0) * 0.03
				sprite.position.y = -13.0
				sprite.scale = Vector2(1.0 - breath, 1.0 + breath) / PPU
				node.z_index = depth(float(o.z)) - 20
			_sync_loot(entry, sprite, int(o.get("ball", -1)) >= 0, Vector2(30.0, -46.0))
		"cat":
			var sprite: Sprite2D = parts[0]
			var ground := project(float(o.x), float(o.z), 0.0)
			node.position = ground
			var cs := YardBall.scale_at(float(o.z))
			node.scale = Vector2(cs, cs)
			node.z_index = depth(float(o.z)) + 5
			var gone := ground.distance_to(entry.get("last", ground) as Vector2)
			entry["last"] = ground
			if gone < 60.0:
				entry.walk = float(entry.walk) + gone / (15.0 * cs)
			var name := "cat_peek"
			if state in ["run", "carry", "flee"]:
				name = "cat_run_%d" % (int(entry.walk) % 6)
			_set_tex(sprite, name)
			sprite.position.y = 0.0
			sprite.flip_h = float(o.get("side", 1.0)) * (-1.0 if state in ["warn", "run"] else 1.0) < 0.0
			var a := _anchor(name, "foot")
			sprite.offset = -Vector2(float(sprite.texture.get_width()) - a.x if sprite.flip_h else a.x, a.y)
			_sync_loot(entry, sprite, state == "carry", Vector2(28.0, -26.0))
			shadow_width = 60.0 * cs
			at = ground
	node.modulate.a = alpha
	var aimed := _aiming and int(_path.get("target", -1)) == int(o.get("id", -2))
	var wished := _wished(o) and state not in ["hit", "leave", "fallen"]
	var gold := bool(o.get("gold", false)) and state not in ["hit", "leave", "fallen", "hide"]
	_sync_gold(entry, parts, gold)
	if is_danger(o) and state not in ["hit", "leave", "fallen"]:
		_sync_outline(entry, parts[parts.size() - 1])
	if (aimed or wished) and not (is_danger(o) and state not in ["hit", "leave", "fallen"]):
		# No dourado o brilho do pedido fica branco e por fora do contorno: os dois aparecem.
		_sync_light(entry, parts, Color.WHITE if aimed or gold else Color(1.0, 0.98, 0.72), 1.0 if aimed else 2.4, 11.5 if gold else 4.4)
	elif entry.has("light"):
		for copy: Sprite2D in entry.light:
			copy.visible = false
	# Ar: o que está lá no fundo fica um tico mais claro.
	if lane >= 2.5 and kind not in ["balloon", "party"] and not entry.has("air"):
		entry["air"] = true
		for part: Sprite2D in parts:
			part.self_modulate = Color(1.07, 1.08, 1.12)
	if entry.has("shadow"):
		var shadow: Sprite2D = entry.shadow
		shadow.z_index = node.z_index - 1
		var floating := kind in ["balloon", "party"]
		if floating:
			shadow_width *= clampf(1.0 - h / 260.0, 0.3, 0.8)
		_place_shadow(shadow, at + Vector2(0, -2), shadow_width, alpha * (0.0 if hit else 0.55 if floating else 1.0) if kind != "trampoline" else alpha * 0.9)


## A galinha está sentada neste trampolim (lona funda, aro cinza, não quica).
func is_blocked(tramp: Dictionary) -> bool:
	if str(tramp.get("blocked_by", "")) not in ["", "-1", "false", "0"]:
		return true
	for o: Dictionary in run.objects:
		if str(o.kind) == "hen" and str(o.state) == "sit" and int(o.get("lane", 1)) == int(tramp.lane):
			return true
	return false


## Troca a bolinha antes da partida: a da almofada, a da boca e a cor do rastro.
func set_skin(id: String) -> void:
	if not SKINS.has(id) or id == skin:
		return
	var old := tex(ball_art())
	skin = id
	for node: Node in find_children("*", "Sprite2D", true, false):
		if (node as Sprite2D).texture == old:
			(node as Sprite2D).texture = tex(ball_art())
	for view: Dictionary in _balls.values():
		var trail: Line2D = view.trail
		trail.gradient.set_color(0, Color(TRAILS[skin], 0.0))
		trail.gradient.set_color(1, TRAILS[skin])


func ball_art() -> String:
	return "ball_" + skin


## Bolinha roubada: bem visível e maior que o normal no bico ou na boca.
func _sync_loot(entry: Dictionary, sprite: Sprite2D, on: bool, mouth: Vector2) -> void:
	if not on and not entry.has("loot"):
		return
	if not entry.has("loot"):
		entry["loot"] = _sprite(entry.node, ball_art(), Vector2.ZERO, "center")
	var ball: Sprite2D = entry.loot
	ball.visible = on
	ball.scale = Vector2.ONE * 1.35 * BALL_FIT / PPU
	ball.position = Vector2(mouth.x * (-1.0 if sprite.flip_h else 1.0), mouth.y + sprite.position.y)


func _render_fetcher(view: Dictionary, fetcher: Dictionary, alpha: float, delta: float) -> void:
	var friend := str(view.who) != "tiro"
	var wait_shift := 0.0
	var prev: Vector2 = _prev_fetch.get(fetcher.who, Vector2(fetcher.x, fetcher.z))
	var x := lerpf(prev.x, float(fetcher.x), alpha)
	var z := lerpf(prev.y, float(fetcher.z), alpha)
	view.present = maxf(0.0, float(view.present) - delta)
	view.cheer = maxf(0.0, float(view.cheer) - delta)
	if str(fetcher.distract) == "":
		var home: Vector2 = fetcher.home
		var near := 1.0 - smoothstep(4.0, 90.0, Vector2(x - home.x, (z - home.y) * 140.0).length())
		# Trazendo (ou acabando de largar): desvia para chegar pela frente da almofada.
		if str(fetcher.pose) == "carry" or float(view.present) > 0.0:
			# Fica de lado da almofada; com a bolona, bem mais para o lado.
			wait_shift = -home.x * near * (0.2 if bool(run.get("giant_ready")) or bool(run.get("_giant_next")) else 0.45)
	view.shift = lerpf(float(view.shift), wait_shift, 1.0 - exp(-14.0 * delta))
	wait_shift = float(view.shift)
	var at := project(x, z, 0.0) + Vector2(wait_shift, 0.0)
	var s := YardBall.scale_at(z) * TIRO_SCALE
	var node: Node2D = view.node
	var body: Sprite2D = view.body
	var move := project(float(fetcher.x), float(fetcher.z), 0.0) - project(prev.x, prev.y, 0.0)
	var pose := str(fetcher.pose)
	var moving := move.length() > 0.15
	# Pegou, a bolinha aparece na boca até largar (nunca de costas).
	var carrying := false
	for ball: Dictionary in run.balls:
		carrying = carrying or (int(ball.id) == int(fetcher.ball) and str(ball.state) == "carry")
	# Quadro pelo chão percorrido: a pata não patina. Parado, a fase segue o relógio.
	var ground_move := (move.length() / maxf(0.2, s)) if move.length() < 80.0 else 0.0
	if moving:
		var trot := float(fetcher.get("speed", 999.0)) < float(YardBall.data().run.trot) * 1.9
		view.phase = float(view.phase) + clampf(ground_move / (TROT_STEP if trot else GALLOP_STEP),
				7.0 * delta, (TROT_FPS if trot else GALLOP_FPS) * delta)
	else:
		view.phase = float(view.phase) + delta * (20.0 if float(view.cheer) > 0.0 else 10.0)
	if moving != bool(view.get("was_moving", false)):
		view["was_moving"] = moving
		view["punch"] = 1.0
		view["punch_start"] = moving
	view["punch"] = maxf(0.0, float(view.get("punch", 0.0)) - delta * 6.0)
	# De lado, vindo ou indo: só troca quando o outro movimento domina com folga (mesma fase nos três).
	var way := str(view.get("way", "front"))
	if moving:
		var side_wins := absf(move.x) > absf(move.y) * (0.9 if way == "side" else 1.5)
		way = "side" if side_wins else ("back" if move.y < 0.0 else "front")
		view["way"] = way
	var cycle := int(view.phase)
	var name := ""
	var flip := bool(view.flip)
	var hop := 0.0
	var head_ball: Sprite2D = view.ball
	head_ball.visible = false
	(view.bubble as Node2D).visible = str(fetcher.distract) != ""
	(view.butterfly as Sprite2D).visible = str(fetcher.distract) == "butterfly"
	if moving and way == "side":
		flip = move.x < 0.0
	elif not moving:
		flip = false
	if friend:
		if moving:
			flip = move.x < 0.0 if absf(move.x) > 0.1 else bool(view.flip)
			name = "friend_%d" % (cycle % 4)
		else:
			name = "friend_sit"
		if carrying:
			head_ball.visible = true
	elif str(fetcher.distract) != "":
		match str(fetcher.distract):
			"trip":
				name = "tiro_flop"
			"itch":
				name = "tiro_scratch_%d" % (0 if reduced else int(time * 9.0) % 2)
			_:
				name = "tiro_butterfly"
		flip = false
	elif float(fetcher.jump) > 0.0:
		var p := clampf(1.0 - float(fetcher.jump) / 0.3, 0.0, 0.99)
		name = "tiro_jump_%d" % int(p * 4.0)
		hop = -sin(p * PI) * 40.0
		flip = false
		if carrying:
			head_ball.visible = true
	elif float(view.present) > 0.0 and not moving:
		# Larga na almofada e faz a reverência de brincar, olhando para você.
		name = "tiro_ready_%d" % (int(time * 7.0) % 2)
		flip = false
	elif _happy and not moving:
		name = "tiro_happy"
		hop = -absf(sin(time * 6.0)) * 10.0
	elif moving:
		if way == "side":
			name = "tiro_side_%d" % (cycle % 8)
			head_ball.visible = carrying
		elif carrying or way == "front":
			name = "tiro_front_%d" % (cycle % 8)
			if not carrying:
				name = "tiro_side_%d" % (cycle % 8)
				flip = move.x < 0.0
		else:
			name = "tiro_back_%d" % (cycle % 8)
	elif carrying:
		name = "tiro_front_3"
	elif pose == "pick":
		name = "tiro_ready_0"
	else:
		var flying := {}
		for ball: Dictionary in run.balls:
			if ball.state in ["fly", "ground"]:
				flying = ball
				break
		if flying.is_empty():
			# Sentado de costas, abanando o rabo, de olho na bolinha.
			name = "tiro_watch_%d" % [0, 1, 2, 1, 0, 3][int(view.phase * 0.6) % 6]
		else:
			name = "tiro_watch_%d" % (int(time * 12.0) % 3)
			hop = -absf(sin(time * 8.0)) * 2.0
	if _happy and name == "tiro_happy":
		hop = -absf(sin(time * 6.0)) * 10.0
	view.flip = flip
	var texture: Texture2D = _tex.get(name) if name.begins_with("friend") else tex(name)
	if body.texture != texture:
		body.texture = texture
	var foot := _anchor(name, "foot") if not friend else Vector2(texture.get_width() * 0.5, texture.get_height() - 4)
	body.offset = -Vector2(float(texture.get_width()) - foot.x if flip else foot.x, foot.y)
	body.flip_h = flip
	body.scale = Vector2.ONE / PPU * float((_art.get(name, {}) as Dictionary).get("k", 1.0))
	if friend:
		body.scale = Vector2.ONE * (78.0 / float(texture.get_height()))
	# Um achatadinho ao arrancar e ao frear.
	var punch := 0.0 if reduced else sin(float(view.get("punch", 0.0)) * PI) * (0.1 if bool(view.get("punch_start", false)) else 0.13)
	body.scale *= Vector2(1.0 + punch, 1.0 - punch)
	node.position = at + Vector2(0, hop * s)
	node.scale = Vector2(s, s)
	node.z_index = depth(z) + 8
	if friend and head_ball.visible:
		head_ball.position = Vector2(-30.0 if flip else 30.0, -40.0)
	body.rotation = 0.0
	# A próxima bolinha que ele entrega é a bolona: já vem enorme na boca.
	var big := carrying and bool(run.get("_giant_next"))
	var unit := body.scale.y * PPU
	# De frente a boca é um furo no quadro: a bolinha vai ATRÁS dele, um pouco maior que o furo.
	var behind := not friend and name.begins_with("tiro_front")
	head_ball.z_index = -1 if behind else 1
	if behind:
		head_ball.visible = true
	var mouth := Vector2(0.0, -40.0)
	if not friend and (behind or name.begins_with("tiro_side") or name.begins_with("tiro_jump")):
		mouth = (_anchor(name, "mouth") - foot) / PPU
		if flip:
			mouth.x = -mouth.x
		mouth *= unit
	if big:
		# A bolona na boca: enorme, e ele vem cambaleando.
		head_ball.visible = true
		head_ball.z_index = 1
		head_ball.scale = Vector2.ONE * 2.1 * BALL_FIT / PPU
		var side := mouth.x + (-9.0 if flip else 9.0) if name.begins_with("tiro_side") else (mouth.x if behind else (-42.0 if flip else 42.0))
		head_ball.position = Vector2(side, (mouth.y - 8.0 if behind else -52.0) + sin(time * 14.0) * 3.0)
		head_ball.rotation = time * 0.6
		body.rotation = sin(time * 9.0) * (0.04 if reduced else 0.13)
	else:
		head_ball.rotation = 0.0
		head_ball.scale = Vector2.ONE * BALL_FIT / PPU
		if behind:
			var hole := float((_art.get(name, {}) as Dictionary).get("hole_d", 54.0))
			head_ball.scale = Vector2.ONE * hole * 1.14 / float(tex(ball_art()).get_width()) * unit / PPU
		if not friend:
			head_ball.position = mouth
	if head_ball.visible:
		view["mouth_at"] = node.position + head_ball.position * node.scale
	var shadow: Sprite2D = view.shadow
	shadow.z_index = node.z_index - 1
	_place_shadow(shadow, at + Vector2(0, -3), 76.0 * s, 0.9)
	if (view.bubble as Node2D).visible:
		(view.bubble as Node2D).position = at + Vector2(0, -122.0 * s - absf(sin(time * 5.0)) * 5.0)
	if (view.butterfly as Sprite2D).visible:
		var butterfly: Sprite2D = view.butterfly
		_set_tex(butterfly, "butterfly_%d" % (int(time * 8.0) % 2), "center")
		butterfly.position = at + Vector2(36.0 + sin(time * 3.0) * 14.0, -88.0 * s + cos(time * 4.0) * 9.0)


func _ball_scale(z: float, giant: bool) -> float:
	return YardBall.scale_at(z) * (1.0 + 0.55 * clampf(1.0 - z, 0.0, 1.0)) * (2.0 if giant else 1.0)


func _render_balls(alpha: float, delta: float) -> void:
	var alive := {}
	var first_hand := -1
	for ball: Dictionary in run.balls:
		if ball.state == "hand" and first_hand < 0:
			first_hand = int(ball.id)
	for ball: Dictionary in run.balls:
		var id := int(ball.id)
		alive[id] = true
		var born := not _balls.has(id)
		if born:
			_balls[id] = _build_ball_node()
		var view: Dictionary = _balls[id]
		var was := str(view.get("state", ""))
		view["state"] = str(ball.state)
		if id == first_hand and was != "hand":
			if was == "drop":
				_drop = {"t": 0.0, "from": seat(), "seconds": 0.0}   # só o quiquinho (o motor faz a queda)
			elif was != "" and was != "fly":
				var node_dog: Node2D = _dog.node
				_drop = {"t": 0.0, "from": _dog.get("mouth_at", node_dog.position + Vector2(6.0, -26.0 * node_dog.scale.x)), "seconds": 0.3}
		var node: Sprite2D = view.node
		var shadow: Sprite2D = view.shadow
		var glow: Sprite2D = view.glow
		var state := str(ball.state)
		var prev: Vector3 = _prev_balls.get(id, Vector3(ball.x, ball.z, ball.h))
		var x := float(ball.x)
		var z := float(ball.z)
		var h := float(ball.h)
		if state in ["fly", "roll", "ground"] and absf(prev.x - x) < 90.0:
			x = lerpf(prev.x, x, alpha)
			z = lerpf(prev.y, z, alpha)
			h = lerpf(prev.z, h, alpha)
		var visible_ball := state in ["fly", "ground", "roll", "drop"] or id == first_hand
		var giant := bool(ball.giant)
		var radius_h := 0.0
		var at := Vector2.ZERO
		if id == first_hand:
			giant = run.giant_ready
			at = seat()
			var pull := pull_offset()
			at += pull
			at.y -= absf(sin(time * 3.2)) * (0.0 if _aiming or reduced else 3.0)
			var size_fit := _ball_scale(0.0, giant)
			var squash := Vector2.ONE
			var t := float(_drop.t)
			var seconds := float(_drop.seconds)
			if t < seconds:
				var p := t / seconds
				# Sai da boca, pela frente dele, num arquinho baixo; cresce até o tamanho da almofada.
				at = (_drop.from as Vector2).lerp(seat() + pull, p) - Vector2(0, sin(p * PI) * 9.0)
				squash = Vector2.ONE * lerpf(0.55 if giant else 0.85, 1.0, p * p)
			elif t < seconds + 0.3 and not reduced:
				# Quiquinho ao pousar.
				var p := (t - seconds) / 0.3
				at.y -= sin(p * PI) * 13.0
				squash = Vector2(1.0 + 0.18 * (1.0 - p) * cos(p * PI), 1.0 - 0.18 * (1.0 - p) * cos(p * PI))
			_drop.t = t + delta
			node.position = at
			node.scale = squash * size_fit * BALL_FIT / PPU
			node.rotation = pull.x * 0.02
			node.z_index = Z_HAND
			shadow.visible = false
		elif state == "drop":
			# Festa: caindo do céu direto na almofada.
			node.position = seat() - Vector2(0.0, lerpf(prev.z, float(ball.h), alpha) * 1.35)
			node.scale = Vector2.ONE * _ball_scale(0.0, giant) * BALL_FIT / PPU
			node.rotation = time * 7.0
			node.z_index = Z_HAND
			shadow.visible = false
		elif visible_ball:
			var size_fit := _ball_scale(z, giant)
			radius_h = 13.0 * size_fit / YardBall.scale_at(z)
			at = project(x, z, h + radius_h * 0.8)
			# Logo depois de soltar, sai de onde o elástico estava.
			if state == "fly" and float(ball.get("age", 1.0)) < 0.12:
				at += _release * (1.0 - float(ball.get("age", 1.0)) / 0.12)
			var aside := 0.0
			if state in ["ground", "hen", "cat"] and view.has("kick"):
				view["kick"] = float(view.kick) + delta
				var p := clampf(float(view.kick) / KICK_TIME, 0.0, 1.0)
				aside = float(view.get("kick_side", 1.0)) * KICK_SIDE * YardBall.scale_at(z) * (1.0 - (1.0 - p) * (1.0 - p))
				at += Vector2(aside, -sin(p * PI) * 24.0 * YardBall.scale_at(z))
				view["spin"] = float(view.get("spin", 0.0)) + delta * 14.0 * float(view.get("kick_side", 1.0)) * (1.0 - p)
			elif state != "ground":
				view.erase("kick")
			if state == "roll" and not reduced:
				view["spin"] = float(view.get("spin", 0.0)) + delta * 9.0
			node.position = at
			node.scale = Vector2.ONE * size_fit * BALL_FIT / PPU
			node.rotation = float(ball.spin) + float(view.get("spin", 0.0))
			node.z_index = depth(z) + 16
			shadow.visible = true
			shadow.z_index = depth(z) - 2
			var height_fade := clampf(1.0 - h / 170.0, 0.25, 1.0)
			_place_shadow(shadow, project(x, z, 0.0) + Vector2(aside, 0.0), 30.0 * size_fit * (0.55 + 0.45 * height_fade), height_fade)
		node.visible = visible_ball
		if not visible_ball:
			shadow.visible = false
		glow.visible = visible_ball and giant
		if glow.visible:
			glow.position = node.position
			glow.z_index = node.z_index - 1
			glow.scale = Vector2.ONE * node.scale.x / BALL_FIT * PPU * (1.0 + 0.12 * sin(time * 8.0))
		var trail: Line2D = view.trail
		var golden := bool(view.get("golden", false))
		if golden and (state == "hand" or state == "back"):
			golden = false
			view["golden"] = false
			trail.gradient.set_color(0, Color(TRAILS[skin], 0.0))
			trail.gradient.set_color(1, TRAILS[skin])
		if golden and state == "fly" and not reduced:
			particle(node.position, tex("star"), GOLD.lerp(Color.WHITE, randf() * 0.4), randf_range(9.0, 15.0),
					Vector2(randf_range(-30, 30), randf_range(-10, 40)), 0.45, 60.0, randf_range(-6.0, 6.0))
		if state == "fly" and not reduced:
			trail.z_index = node.z_index - 1
			trail.width = 15.0 * node.scale.x / BALL_FIT * PPU * 0.75
			trail.add_point(node.position)
			while trail.get_point_count() > TRAIL_POINTS:
				trail.remove_point(0)
		elif trail.get_point_count() > 0:
			trail.remove_point(0)
	for id: int in _balls.keys():
		if not alive.has(id):
			for key: String in ["node", "shadow", "glow", "trail"]:
				(_balls[id][key] as Node).queue_free()
			_balls.erase(id)
			_prev_balls.erase(id)
	_trail_fx.z_index = Z_FX - 1
	_trail_fx.queue_redraw()
	_dent.modulate.a = move_toward(_dent.modulate.a, 0.0 if first_hand >= 0 and float(_drop.t) >= float(_drop.seconds) else 0.75, delta * 5.0)
	_cushion.scale = Vector2(1.3, 1.3) / PPU
	if _aiming:
		var pull := pull_power()
		_cushion.scale = Vector2(1.3 + pull * 0.14, 1.3 - pull * 0.22) / PPU


func _build_ball_node() -> Dictionary:
	var trail := Line2D.new()
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.1))
	curve.add_point(Vector2(1, 1))
	trail.width_curve = curve
	var gradient := Gradient.new()
	var color: Color = TRAILS[skin]
	gradient.set_color(0, Color(color, 0.0))
	gradient.set_color(1, color)
	trail.gradient = gradient
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(trail)
	var shadow := _shadow(self, 0)
	var glow := Sprite2D.new()
	glow.texture = tex("glow")
	glow.visible = false
	add_child(glow)
	var node := _sprite(self, ball_art(), Vector2.ZERO, "center")
	node.visible = false
	return {"node": node, "shadow": shadow, "glow": glow, "trail": trail}


## Os enfeites do rastro, desenhados sobre os pontos da fita (o mais novo é o último).
func _paint_trails(node: Node2D) -> void:
	if skin == "red" or skin == "tennis":
		return
	for view: Dictionary in _balls.values():
		var trail: Line2D = view.trail
		var count := trail.get_point_count()
		if count < 3:
			continue
		var points := trail.points
		var unit := trail.width / 11.0
		if skin == "rainbow":
			for band in RAINBOW.size():
				var line := PackedVector2Array()
				var colors := PackedColorArray()
				for i in count:
					var way := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
					var fade := float(i) / float(count - 1)
					line.append(points[i] + way.orthogonal() * (float(band) - 2.5) * unit * 2.0 * (0.35 + 0.65 * fade))
					colors.append(Color(RAINBOW[band], fade * 0.9))
				node.draw_polyline_colors(line, colors, unit * 1.9, true)
			continue
		# Um enfeite a cada dois pontos, alternando de lado; o mais velho é o menor e mais apagado.
		for i in range(count - 3, -1, -2):
			var fade := float(i + 2) / float(count)
			var way := (points[i + 1] - points[i]).normalized()
			var side := 1.0 if posmod(i / 2, 2) == 0 else -1.0
			var at := points[i] + way.orthogonal() * side * unit * 4.0
			var size_px := unit * (2.2 + 4.0 * fade)
			match skin:
				"watermelon":
					var tip := way * size_px * 1.1
					var wide := way.orthogonal() * size_px * 0.6
					node.draw_colored_polygon(PackedVector2Array([at + tip, at + wide * 0.8, at - tip * 0.4 + wide * 0.7,
							at - tip * 0.7, at - tip * 0.4 - wide * 0.7, at - wide * 0.8]), Color(0.2, 0.08, 0.05, fade))
					node.draw_circle(at - tip * 0.2 + wide * 0.2, size_px * 0.16, Color(1, 0.9, 0.85, fade), true, -1.0, true)
				"star":
					var star := _star(at, size_px * 1.5, float(i) * 0.5 + time * 3.0)
					node.draw_colored_polygon(star, Color(1.0, 0.87, 0.2, fade))
					star.append(star[0])
					node.draw_polyline(star, Color(0.75, 0.45, 0.05, fade), unit * 0.6, true)
				"ladybug":
					var red := side > 0.0
					node.draw_circle(at, size_px * 0.95, Color(1, 1, 1, fade * 0.8), true, -1.0, true)
					node.draw_circle(at, size_px * 0.75, Color("e53935", fade) if red else Color(0.12, 0.08, 0.08, fade), true, -1.0, true)
				"gold":
					var twinkle := 0.75 + 0.25 * sin(time * 12.0 + float(i))
					node.draw_colored_polygon(_sparkle_shape(at, size_px * 1.9 * twinkle), Color(1.0, 0.8, 0.2, fade))
					node.draw_colored_polygon(_sparkle_shape(at, size_px * 0.9 * twinkle), Color(1.0, 0.98, 0.85, fade))
				"galaxy":
					if side > 0.0:
						node.draw_circle(at, size_px * 0.8, Color("ffb45e", fade) if posmod(i, 4) == 0 else Color("6fd6ff", fade), true, -1.0, true)
						node.draw_set_transform(at, -0.4, Vector2(1.0, 0.35))
						node.draw_arc(Vector2.ZERO, size_px * 1.45, 0.0, TAU, 20, Color(1.0, 0.92, 0.75, fade), unit * 1.3, true)
						node.draw_set_transform(Vector2.ZERO)
					else:
						node.draw_colored_polygon(_sparkle_shape(at, size_px * 1.4), Color(0.93, 0.85, 1.0, fade))


func _star(at: Vector2, radius: float, turn: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(turn + TAU * float(i) / 10.0) * radius * (1.0 if i % 2 == 0 else 0.48))
	return points


func _sparkle_shape(at: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(TAU * float(i) / 8.0) * radius * (1.0 if i % 2 == 0 else 0.22))
	return points


# --- Mira -----------------------------------------------------------------------------------------------------------

## Sem bolinha ainda (`ready` falso) a mira já aparece, a 45%; quando o Tiro larga, acende inteira.
func aim(path: Dictionary, drag: Vector2) -> void:
	_ready_aim = bool(path.get("ready", run.can_throw()))
	_aim_layer.modulate.a = 1.0 if _ready_aim else 0.45
	if path.is_empty() and _aiming:
		_release = pull_offset()
		_release_left = TWANG
	_aiming = not path.is_empty()
	_drag = drag
	_path = path if bool(path.get("ok", false)) else {}
	_aim_layer.queue_redraw()


## Onde a bolinha está no elástico: segue o dedo (até os 130 u) e volta num instante quando solta.
func pull_offset() -> Vector2:
	if _aiming:
		var at := _drag.limit_length(130.0)
		at.y = maxf(at.y, -8.0)
		return at
	if _release_left <= 0.0:
		return Vector2.ZERO
	# Volta de mola: passa do ponto e amortece.
	var t := TWANG - _release_left
	return _release * exp(-13.0 * t) * cos(42.0 * t) * clampf(_release_left / 0.06, 0.0, 1.0)


## Força da puxada, 0 a 1 (a do motor quando ele informa).
func pull_power() -> float:
	return clampf(float(_path.get("power", (_drag.length() - 14.0) / 116.0)), 0.0, 1.0)


## O elástico: duas tiras da borda da boia até a bolinha, mais grossas e quentes com a força.
func _paint_band(node: Node2D) -> void:
	var pull := pull_offset()
	var twanging := not _aiming and _release_left > 0.0
	if pull.length() < 4.0 and not twanging:
		return
	var start := seat()
	var ball_at := start + pull
	var power := pull_power() if _aiming else 0.3
	var width := lerpf(4.0, 9.0, power)
	var color := Color("fff0c4").lerp(Color("ff8a2e"), power)
	# Solto, o berço volta vazio (a bolinha já saiu) e as tiras balançam.
	for side: float in [-1.0, 1.0]:
		var anchor := start + Vector2(36.0 * side, 16.0)
		var grip := ball_at + Vector2(POUCH_W * side, POUCH_Y + 3.0)
		node.draw_line(anchor, grip, DOT_EDGE, width + 3.4, true)
		node.draw_line(anchor, grip, color.darkened(0.18), width, true)
		node.draw_line(anchor, grip, color, width * 0.68, true)
		var lift := (grip - anchor).orthogonal().normalized() * width * 0.2
		if lift.y > 0.0:
			lift = -lift
		node.draw_line(anchor.lerp(grip, 0.08) + lift, anchor.lerp(grip, 0.92) + lift, Color(1, 1, 1, 0.65), 1.4, true)
		node.draw_circle(anchor, width * 0.5 + 3.0, DOT_EDGE, true, -1.0, true)
		node.draw_circle(anchor, width * 0.5 + 1.0, color, true, -1.0, true)
		node.draw_circle(anchor + Vector2(-1.2, -1.4), width * 0.18, Color(1, 1, 1, 0.8), true, -1.0, true)
	_paint_pouch(node, ball_at)
	# Onde começou: um ponto na boia, para ver o quanto já puxou.
	if _aiming:
		node.draw_circle(start, 5.0, Color(1, 1, 1, 0.75), true, -1.0, true)


## Berço de couro curvo, que abraça a bolinha por baixo: contorno escuro, costura e um fio de luz.
func _paint_pouch(node: Node2D, at: Vector2) -> void:
	const STEPS := 14
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var stitch := PackedVector2Array()
	var shine := PackedVector2Array()
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var x := lerpf(-POUCH_W, POUCH_W, t)
		var bend := sin(t * PI)
		var upper := at + Vector2(x, POUCH_Y + 16.0 * bend)
		var lower := at + Vector2(x, POUCH_Y + 7.0 + 27.0 * bend)
		top.append(upper)
		bottom.append(lower)
		if i > 0 and i < STEPS:
			stitch.append(upper.lerp(lower, 0.62))
			shine.append(upper.lerp(lower, 0.24))
	var shape := top.duplicate()
	for i in range(STEPS, -1, -1):
		shape.append(bottom[i])
	node.draw_colored_polygon(shape, Color("b06a36"))
	node.draw_polyline(shine, Color("d9995c"), 3.0, true)
	for i in range(0, stitch.size() - 1, 2):
		node.draw_line(stitch[i], stitch[i].lerp(stitch[i + 1], 0.75), Color("ffe7c2"), 1.5, true)
	shape.append(shape[0])
	node.draw_polyline(shape, DOT_EDGE, 2.2, true)
	# Pontas costuradas, onde as tiras prendem.
	for side: float in [-1.0, 1.0]:
		var tip := at + Vector2(POUCH_W * side, POUCH_Y + 3.5)
		node.draw_circle(tip, 5.6, DOT_EDGE, true, -1.0, true)
		node.draw_circle(tip, 4.0, Color("8d5028"), true, -1.0, true)
		node.draw_line(tip + Vector2(-2.2, -2.2), tip + Vector2(2.2, 2.2), Color("ffe7c2"), 1.3, true)
		node.draw_line(tip + Vector2(-2.2, 2.2), tip + Vector2(2.2, -2.2), Color("ffe7c2"), 1.3, true)


## Trampolim de bônus: um brilho dourado pulsando embaixo dele chama o olho.
func _paint_halo(node: Node2D) -> void:
	# Luz suave atrás de cada alvo do pedido.
	for entry: Dictionary in _objects.values():
		var wanted: Dictionary = entry.o
		if not _wished(wanted) or str(wanted.state) in ["hit", "leave", "fallen"]:
			continue
		var holder: Node2D = entry.node
		var far := YardBall.scale_at(float(wanted.z))
		var side := (maxf(46.0, float(wanted.get("height", 60.0))) + 34.0) * far * (1.0 if reduced else 1.0 + 0.1 * sin(time * 3.0))
		var middle := holder.position - Vector2(0.0, 0.0 if str(entry.kind).begins_with("balloon") else float(wanted.get("height", 60.0)) * 0.45 * far)
		node.draw_texture_rect(tex("glow"), Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(1.0, 1.0, 0.85, 0.85))
	for o: Dictionary in run.objects:
		if str(o.kind) != "trampoline" or str(o.state) in ["leave", "hide"]:
			continue
		var at := project(float(o.x), float(o.z), 0.0)
		var s := YardBall.scale_at(float(o.z))
		var pulse := 0.0 if reduced else 0.5 + 0.5 * sin(time * 4.0)
		var soft := tex("glow")
		var box := Vector2(float(o.width) * 1.25, float(o.width) * 0.62) * s * (1.0 + 0.08 * pulse)
		node.draw_texture_rect(soft, Rect2(at + Vector2(0, -16.0 * s) - box * 0.5, box), false, Color(1.0, 0.85, 0.25, 0.5 + 0.2 * pulse))
		if reduced:
			continue
		for i in 4:
			var turn := time * 1.6 + TAU * float(i) / 4.0
			var spot := at + Vector2(cos(turn) * float(o.width) * 0.6 * s, sin(turn) * float(o.width) * 0.2 * s - 22.0 * s)
			node.draw_colored_polygon(_sparkle_shape(spot, (5.0 + 3.0 * pulse) * s), Color(1.0, 0.95, 0.6, 0.95))


## A bolinha que bateu no trampolim sobe com rastro dourado.
func bonus_ball(id: int) -> void:
	if not _balls.has(id):
		return
	var view: Dictionary = _balls[id]
	view["golden"] = true
	var trail: Line2D = view.trail
	trail.gradient.set_color(0, Color(GOLD, 0.0))
	trail.gradient.set_color(1, Color(GOLD, 0.95))


## Aceita o ponto do rolar do motor como Vector3 (x, z, h), Vector2 (x, z) ou {x, z}.
func _spot_of(value: Variant) -> Vector3:
	if value is Vector3:
		return value
	if value is Vector2:
		return Vector3((value as Vector2).x, (value as Vector2).y, 0.0)
	var d: Dictionary = value
	return Vector3(float(d.get("x", 0.0)), float(d.get("z", 1.0)), 0.0)


## Quanto do caminho a mira mostra depois do primeiro toque no chão.
func _preview_share() -> float:
	if bool(run.plan.tutorial) or run.level <= 2:
		return 1.0
	return 0.5 if run.level <= 5 else 0.24


func _paint_aim(node: Node2D) -> void:
	if _path.is_empty():
		return
	var legs: Array = _path.legs
	var bounced := bool(_path.get("bonus", _path.get("hits_trampoline", false)))
	var bad: Variant = _path.get("danger", null)
	if not (bad is Dictionary) or (bad as Dictionary).is_empty():
		bad = null
	var red := false
	var cross := Vector2.ZERO
	if bad != null:
		# Onde o caminho bate (perna e fração dadas pelo motor): dali para a frente tudo fica vermelho.
		_red_leg = clampi(int(bad.get("leg", legs.size() - 1)), 0, legs.size() - 1)
		_red_at = float(bad.get("s", 1.0))
		var p := YardBall.Run.arc(legs[_red_leg], _red_at)
		cross = project(float(bad.get("x", p.x)), float(bad.get("z", p.y)), float(bad.get("h", p.z)) + 10.0)
	var tramp_target := {}
	for i in legs.size():
		# Até o perigo a mira aparece inteira, mesmo nos níveis que mostram pouco.
		var share := 1.0 if i == 0 or bounced or (bad != null and i <= _red_leg) else _preview_share()
		if i > 1 and not bounced and run.level > 2 and not bool(run.plan.tutorial) and (bad == null or i > _red_leg):
			break
		var leg: Dictionary = legs[i]
		var from := project((leg.from as Vector3).x, (leg.from as Vector3).y, (leg.from as Vector3).z)
		var to := project((leg.to as Vector3).x, (leg.to as Vector3).y, (leg.to as Vector3).z)
		var length := from.distance_to(to) + float(leg.peak) * 1.2
		var count := maxi(5, int(length / 19.0))
		var drift := fposmod(time * 1.4, 1.0) / float(count)
		for n in count:
			var f := float(n + 1) / float(count + 1) + (drift if not reduced else 0.0)
			if f > share or (i == 0 and f < 0.1):
				continue
			var p := YardBall.Run.arc(leg, f)
			red = bad != null and (i > _red_leg or (i == _red_leg and f >= _red_at - 0.65))
			var s := YardBall.scale_at(p.y)
			var golden := bounced and i > 0
			var radius := maxf(2.6 + 3.6 * s, 5.2 if golden else 4.0)
			var at := project(p.x, p.y, p.z + 10.0)
			var fade := 1.0 if i == 0 or golden else 0.95 - 0.35 * f
			node.draw_circle(at, radius + 1.7, Color(DOT_EDGE, 0.9 * fade), true, -1.0, true)
			node.draw_circle(at, radius, Color(CORAL if red else GOLD if golden else Color.WHITE, fade), true, -1.0, true)
	var deflect: Variant = _path.get("deflect", null)
	if deflect is Dictionary and not (deflect as Dictionary).is_empty():
		var z := float(deflect.get("z", 2.0))
		var from := project(float(deflect.x), z, float(run.d.obstacles.wind.h))
		var to := project(float(deflect.to_x), z, float(run.d.obstacles.wind.h))
		var dir := (to - from).normalized()
		for pass_n: Array in [[DOT_EDGE, 8.0], [Color("8fd8ff"), 4.5]]:
			node.draw_line(from, to, pass_n[0], pass_n[1], true)
			node.draw_polyline(PackedVector2Array([to - dir.rotated(0.6) * 13.0, to, to - dir.rotated(-0.6) * 13.0]), pass_n[0], pass_n[1], true)
	# Cai e rola: pontinhos no chão até onde a bolinha ainda vai.
	var roll: Variant = _path.get("roll", null)
	if roll is Dictionary and not (roll as Dictionary).is_empty():
		var from3 := _spot_of((roll as Dictionary).get("from"))
		var to3 := _spot_of((roll as Dictionary).get("to"))
		var from := project(from3.x, from3.y, 4.0)
		var to := project(to3.x, to3.y, 4.0)
		for n in 4:
			var at := from.lerp(to, float(n + 1) / 4.0)
			node.draw_circle(at, 4.6 - 0.5 * n, Color(DOT_EDGE, 0.8), true, -1.0, true)
			node.draw_circle(at, 3.0 - 0.4 * n, Color(1, 1, 1, 0.95), true, -1.0, true)
	var first: Vector3 = legs[0].to
	var color := CORAL if bad != null else GOLD if bounced else Color("52e04a") if int(_path.target) >= 0 else Color(1, 1, 1, 0.95)
	var touch := int(_path.get("contact_lane", 0)) > 0 and not bounced
	if touch:
		# Vai encostar em algo: o anel fica no ponto e na altura do contato, de frente.
		_ring_touch(node, Vector3(float(_path.end_x), float(_path.end_z), float(_path.end_h)), color)
	else:
		_ring_at(node, first, color, 1.35 if bounced else 1.0)
		if legs.size() > 1 and (bounced or _preview_share() >= 1.0):
			var last: Vector3 = legs[-1].to
			_ring_at(node, last, CORAL if bad != null else GOLD if bounced else Color(1, 1, 1, 0.9))
	if touch and bad == null:
		_worth_tag(node)
	if bad != null:
		for pass_n: Array in [[Color.WHITE, 14.0], [DOT_EDGE, 11.0], [CORAL, 6.5]]:
			node.draw_line(cross + Vector2(-12, -12), cross + Vector2(12, 12), pass_n[0], pass_n[1], true)
			node.draw_line(cross + Vector2(12, -12), cross + Vector2(-12, 12), pass_n[0], pass_n[1], true)
	if bounced:
		for o: Dictionary in run.objects:
			if o.kind == "trampoline" and o.state != "leave" and int(o.lane) == roundi(first.y):
				tramp_target = o
		if not tramp_target.is_empty():
			var at := project(float(tramp_target.x), float(tramp_target.z), 0.0)
			var s := YardBall.scale_at(float(tramp_target.z))
			var bob := absf(sin(time * 7.0)) * 7.0
			for n in 2:
				var y := at.y - 82.0 * s - bob - float(n) * 11.0
				node.draw_polyline(PackedVector2Array([Vector2(at.x - 13.0 * s, y + 9.0 * s), Vector2(at.x, y), Vector2(at.x + 13.0 * s, y + 9.0 * s)]),
						Color("8a5a10", 0.7), 8.0 * s, true)
				node.draw_polyline(PackedVector2Array([Vector2(at.x - 13.0 * s, y + 9.0 * s), Vector2(at.x, y), Vector2(at.x + 13.0 * s, y + 9.0 * s)]),
						Color("ffe25a"), 4.5 * s, true)


## Na fase com objetivo, a mira já diz quanto vale acertar ali.
func _worth_tag(node: Node2D) -> void:
	for o: Dictionary in run.objects:
		if int(o.id) != int(_path.target):
			continue
		var worth := YardBall.worth(run.level, str(o.kind), int(o.lane))
		if worth <= 0:
			return
		var font := load(HomeUi.FONT) as Font
		var px := 22 + 4 * worth
		var text := "+%d" % worth
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := project(float(_path.end_x), float(_path.end_z), float(_path.end_h)) + Vector2(24.0, -12.0)
		at.x = minf(at.x, 352.0 - wide)
		node.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color("6b3a12"))
		node.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("ffd84a"))
		return


## Anel redondo em volta de onde a bolinha vai encostar (o mesmo centro em que ela é desenhada).
func _ring_touch(node: Node2D, spot: Vector3, color: Color) -> void:
	var at := project(spot.x, spot.y, spot.z + 13.0 * _ball_scale(spot.y, run.giant_ready) / YardBall.scale_at(spot.y) * 0.8)
	var s := YardBall.scale_at(spot.y)
	var radius := maxf(19.0 * s, 13.0) * (1.0 + (0.0 if reduced else 0.1 * sin(time * 9.0)))
	node.draw_circle(at, radius, Color(color, 0.28), true, -1.0, true)
	node.draw_arc(at, radius, 0.0, TAU, 40, Color(DOT_EDGE, 0.85), maxf(7.0 * s, 5.5), true)
	node.draw_arc(at, radius, 0.0, TAU, 40, color, maxf(3.8 * s, 3.0), true)


## Anel achatado no chão (ou no alto, para alvos voando), onde a bolinha cai.
func _ring_at(node: Node2D, spot: Vector3, color: Color, grow: float = 1.0) -> void:
	var at := project(spot.x, spot.y, spot.z)
	var s := YardBall.scale_at(spot.y)
	var pulse := 1.0 + (0.0 if reduced else 0.1 * sin(time * 9.0))
	node.draw_set_transform(at, 0.0, Vector2(1.0, 0.42))
	var radius := maxf(22.0 * s, 15.0) * pulse * grow
	node.draw_circle(Vector2.ZERO, radius, Color(color, 0.34), true, -1.0, true)
	node.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(DOT_EDGE, 0.85), maxf(7.5 * s, 6.0) * grow, true)
	node.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color, maxf(4.2 * s, 3.4) * grow, true)
	node.draw_set_transform(Vector2.ZERO)


## Corda e postes do varal (as roupas são peças à parte).
func _paint_cloth_line(node: Node2D) -> void:
	var w: Dictionary = run.plan.waves[run.wave]
	if not w.has("cloth"):
		return
	var reach := float(run.d.obstacles.cloth.pole) + 30.0
	var center := float(w.cloth)
	var s := YardBall.scale_at(2.0)
	var post := tex("post")
	var a := _anchor("post", "foot")
	var height := 108.0 * s
	var fit := height / (303.0)
	for side: float in [-1.0, 1.0]:
		var foot := project(center + side * reach, 2.0, 0.0)
		node.draw_set_transform(foot, 0.0, Vector2(-fit if side < 0.0 else fit, fit))
		node.draw_texture(post, -a)
	node.draw_set_transform(Vector2.ZERO)
	var left := project(center - reach, 2.0, 104.0)
	var right := project(center + reach, 2.0, 104.0)
	var points := PackedVector2Array()
	for i in 13:
		var f := float(i) / 12.0
		points.append(left.lerp(right, f) + Vector2(0.0, sin(f * PI) * 3.0))
	node.draw_polyline(points, ROPE_DARK, 3.6, true)
	node.draw_polyline(points, ROPE, 1.8, true)


func _paint_rings(node: Node2D) -> void:
	for ring: Dictionary in _rings:
		var p := 1.0 - float(ring.life) / 0.35
		node.draw_set_transform(ring.at, 0.0, Vector2(1.0, float(ring.flat)))
		node.draw_arc(Vector2.ZERO, float(ring.radius) * (0.35 + p), 0.0, TAU, 40, Color(1, 1, 1, 0.95 * (1.0 - p)), 5.0 * (1.0 - p) + 1.0, true)
	node.draw_set_transform(Vector2.ZERO)


# --- Efeitos --------------------------------------------------------------------------------------------------------

func particle(at: Vector2, texture: Texture2D, color: Color, size_px: float, velocity: Vector2, life: float, gravity: float = 0.0, spin: float = 0.0, floor_y: float = INF) -> void:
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
	entry.floor = floor_y
	entry.alpha = color.a


func sparkle(at: Vector2, count: int, size_px: float = 16.0, color: Color = Color("ffe25a")) -> void:
	if reduced:
		return
	for i in count:
		var dir := Vector2.from_angle(TAU * float(i) / count + randf() * 0.6)
		particle(at + dir * 8.0, tex("star"), color.lerp(Color.WHITE, randf() * 0.5), size_px * randf_range(0.7, 1.2),
				dir * randf_range(70.0, 170.0), randf_range(0.35, 0.6), 130.0, randf_range(-8.0, 8.0))


func confetti(count: int) -> void:
	if reduced:
		return
	var colors := [Color("ff6f91"), Color("ffc93c"), Color("6fd3ff"), Color("7be07b"), Color("c49bff")]
	for i in count:
		particle(Vector2(randf() * 360.0, -20.0 - randf() * 120.0), _white, colors[i % colors.size()], randf_range(6.0, 9.0),
				Vector2(randf_range(-40, 40), randf_range(120.0, 240.0)), randf_range(1.6, 2.6), 90.0, randf_range(-9.0, 9.0))


func dust(at: Vector2, count: int = 3, size_px: float = 22.0) -> void:
	if look == "pond" and at.y < _spot(0, 560.0).y:   # na água: anel e gotinhas no lugar da poeira
		ring(at, size_px * 0.9, 0.36)
		for i in count + 2:
			particle(at + Vector2(randf_range(-8, 8), 0), tex("dot"), Color(0.93, 0.99, 1.0, 0.95), size_px * randf_range(0.2, 0.36),
					Vector2(randf_range(-55, 55), randf_range(-150, -70)), randf_range(0.35, 0.5), 460.0)
		return
	for i in count:
		particle(at + Vector2(randf_range(-14, 14), randf_range(-4, 4)), tex("puff"), Color(1, 1, 1, 0.85), size_px * randf_range(0.7, 1.2),
				Vector2(randf_range(-40, 40), randf_range(-40, -5)), randf_range(0.25, 0.45))


func ring(at: Vector2, radius: float, flat: float = 0.45) -> void:
	_rings.append({"at": at, "radius": radius, "life": 0.35, "flat": flat})


## Número ou palavra que sobe do acerto. `fly_to` finito = depois de um instante, voa até lá (o placar).
func popup(at: Vector2, text: String, size_px: int, color: Color, fly_to: Vector2 = Vector2.INF) -> void:
	var entry := _popups[_popup_next]
	_popup_next = (_popup_next + 1) % _popups.size()
	var label: Label = entry.node
	label.text = text
	label.theme = HomeUi.theme(size_px, color, Color("6b3a12"), 7)
	at.x = clampf(at.x, 60.0, 300.0)
	at = _clear_above(at, Vector2(70, 34))
	if time - _popup_at > 0.05 or at.y < _last_popup.y:
		_last_popup = at
	_popup_at = time
	_popup_born += 1
	var font := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	entry.box = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px) + Vector2(14.0, 0.0)
	entry.from = at
	entry.born = _popup_born
	entry.push = 0.0
	entry.fly = fly_to
	entry.total = 0.95 if fly_to.is_finite() else 0.9
	entry.life = entry.total
	label.visible = true
	_layout_texts(0.0)


## Onde cada número está agora: presos à tela com folga e um abaixo do outro, nunca por cima. O mais velho fica onde está.
func _layout_texts(delta: float) -> void:
	_text_rects.clear()
	if text_block.size.x > 0.0:
		_text_rects.append(text_block)
	var fixed := _text_rects.size()
	var view_w := float(YardBall.data().screen.width)
	if _combo_left > 0.0:
		var box := _combo.get_combined_minimum_size()
		_combo.position.x = clampf(_combo.position.x, TEXT_EDGE, view_w - TEXT_EDGE - box.x)
		_text_rects.append(Rect2(_combo.position, box))
	var live := _popups.filter(func(e: Dictionary) -> bool: return float(e.life) > 0.0)
	live.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.born) < int(b.born))
	for entry: Dictionary in live:
		var label: Label = entry.node
		var total := float(entry.total)
		var p := 1.0 - float(entry.life) / total
		var scale_now := 1.0 + 0.45 * maxf(0.0, 1.0 - p * 5.0) if not reduced else 1.0
		var at: Vector2 = entry.from
		var fly: Vector2 = entry.fly
		if fly.is_finite():
			var go := smoothstep(0.0, 1.0, clampf((total - float(entry.life) - 0.35) / 0.55, 0.0, 1.0))
			at = (at - Vector2(0, 30.0 * minf(1.0, p * 3.0))).lerp(fly, go)
		else:
			at -= Vector2(0, 44.0 * (1.0 - (1.0 - p) * (1.0 - p)))
		var half: Vector2 = (entry.box as Vector2) * scale_now * 0.5
		at.x = clampf(at.x, TEXT_EDGE + half.x, view_w - TEXT_EDGE - half.x)
		at.y += float(entry.push)
		var moved := true
		var guard := 0
		while moved and guard < 12:
			moved = false
			guard += 1
			for other: Rect2 in _text_rects:
				if other.intersects(Rect2(at - half, half * 2.0)):
					var down := other.end.y + half.y + 1.0 - at.y
					at.y += down
					entry.push = float(entry.push) + down
					moved = true
		_text_rects.append(Rect2(at - half, half * 2.0))
		label.scale = Vector2.ONE * scale_now
		label.position = at - label.size * 0.5
		label.modulate.a = 1.0 if fly.is_finite() and float(entry.life) > 0.12 else clampf(float(entry.life) * 3.0, 0.0, 1.0)


## Retângulos dos textos flutuantes agora (para o teste).
func text_rects() -> Array[Rect2]:
	return _text_rects.slice(1 if text_block.size.x > 0.0 else 0)


## Pastilha do multiplicador junto do último acerto.
func combo_badge(at: Vector2, text: String) -> void:
	_combo_label.text = text
	_combo.reset_size()
	# Acima do "+N" do mesmo acerto (que sobe 44 u), nunca em cima dele.
	var spot := at + Vector2(0.0, -80.0)
	if time - _popup_at < 0.2:
		spot = _last_popup + Vector2(0.0, -76.0)
	_combo.position = Vector2(clampf(spot.x - _combo.size.x * 0.5, 10.0, 350.0 - _combo.size.x), spot.y - 15.0)
	_combo.visible = true
	_combo.modulate.a = 1.0
	_combo_left = 1.3
	# Só o quique sobe o combo: a pastilha estoura em brilho.
	var middle := _combo.position + _combo.size * 0.5
	sparkle(middle, 10, 15.0)
	ring(middle, 34.0, 1.0)
	if not reduced:
		_combo.pivot_offset = _combo.size * 0.5
		_combo.scale = Vector2(1.7, 1.7)
		_combo.create_tween().tween_property(_combo, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Sobe o número ou a pastilha até não cobrir o Tiro, o amigo nem o trampolim.
func _clear_above(at: Vector2, box: Vector2) -> Vector2:
	var taken: Array[Rect2] = []
	for view: Dictionary in [_dog, _friend]:
		if not view.is_empty():
			var node: Node2D = view.node
			var s := node.scale.x
			taken.append(Rect2(node.position + Vector2(-46, -96) * s, Vector2(92, 96) * s))
	for entry: Dictionary in _objects.values():
		if entry.kind == "trampoline":
			var node: Node2D = entry.node
			var half := float(entry.o.width) * 0.5 * YardBall.scale_at(float(entry.o.z))
			taken.append(Rect2(node.position + Vector2(-half, -44.0 * node.scale.x), Vector2(half * 2.0, 46.0 * node.scale.x)))
	for i in 3:
		for rect: Rect2 in taken:
			if rect.intersects(Rect2(at - box * 0.5, box)):
				at.y = rect.position.y - box.y * 0.5 - 2.0
	return at


func wind_kick() -> void:
	_wind_boost = 1.0


func hen_scared() -> void:
	_hen_scare = 0.0


## Larga a bolinha na almofada (evento `return`): ele olha para você um instante.
func present(who: String) -> void:
	var view := _friend if who != "tiro" and who == duo else _dog
	view.present = 0.7


## "Vem!": coração e arrancada.
func cheer(heart: Texture2D) -> void:
	_dog.cheer = 0.9
	var at := dog_point(96.0)
	for i in 3:
		particle(at + Vector2(float(i - 1) * 20.0, absf(float(i - 1)) * 8.0), heart, Color.WHITE, 24.0 - absf(float(i - 1)) * 6.0,
				Vector2(float(i - 1) * 24.0, -70.0), 0.8)
		_particles[(_particle_next + _particles.size() - 1) % _particles.size()].node.rotation = 0.0
	dust((_dog.node as Node2D).position, 4)


## Toque no Tiro desenhado (ele pode estar deslocado do ponto do motor): devolve o ponto que o motor conhece.
func tap_point(u: Vector2) -> Vector2:
	var node: Node2D = _dog.node
	var s := node.scale.x
	if Rect2(node.position + Vector2(-48, -100) * s, Vector2(96, 104) * s).has_point(u):
		return project(float(run.dog.x), float(run.dog.z), 30.0)
	return u


func happy() -> void:
	_happy = true


func feathers(at: Vector2) -> void:
	for i in 5:
		particle(at + Vector2(randf_range(-16, 16), randf_range(-30, 0)), tex("feathers"), Color.WHITE, randf_range(20.0, 30.0),
				Vector2(randf_range(-70, 70), randf_range(-90, -30)), randf_range(0.6, 1.0), 120.0, randf_range(-4.0, 4.0))


## Pedaço que voa, gira e quica no chão.
func debris(at: Vector2, name: String, size_px: float, velocity: Vector2, floor_y: float) -> void:
	particle(at, tex(name), Color.WHITE, size_px, velocity, 0.9, 620.0, randf_range(-9.0, 9.0), floor_y)


func _burst_for(entry: Dictionary, o: Dictionary) -> void:
	var node: Node2D = entry.node
	var s := node.scale.x
	var ground := node.position
	var mid := ground + Vector2(0, -float(o.height) * 0.5 * YardBall.scale_at(float(o.z)))
	match str(entry.kind):
		"train":
			var cargo := "bear" if str(entry.cargo) == "wagon_blue" else ""
			if cargo != "":
				debris(mid - Vector2(0, 20 * s), cargo, 34.0 * s, Vector2(randf_range(-80, 80), -260.0), ground.y)
			else:
				for name: String in ["block_star", "block_heart", "block_moon"]:
					debris(mid - Vector2(0, 16 * s), name, 24.0 * s, Vector2(randf_range(-130, 130), randf_range(-300, -180)), ground.y)
			sparkle(mid, 8)
		"gift":
			for i in 3:
				debris(mid, "star", 26.0 * s, Vector2(float(i - 1) * 120.0, -300.0), ground.y)
			sparkle(mid, 12)
		"star":
			sparkle(node.position, 18, 22.0)
			ring(node.position, 70.0, 1.0)
		"balloon", "party":
			sparkle(node.position, 7, 13.0, Color("ff9ec4"))
			ring(node.position, 36.0 * s + 12.0, 1.0)
		_:
			sparkle(mid, 8)


## Blocos que caem da torre (o motor avisa quantos ficam).
func block_fall(id: int, left: int) -> void:
	if not _objects.has(id):
		return
	var entry: Dictionary = _objects[id]
	var node: Node2D = entry.node
	var parts: Array = entry.parts
	var shown := 0
	for part: Sprite2D in parts:
		shown += 1 if part.visible else 0
	var keep := left + 1 if left > 0 else 0
	var s := node.scale.x
	for i in range(keep, shown):
		var part: Sprite2D = parts[i]
		var half := float(part.texture.get_height()) / PPU * 0.5
		var at := node.position + (part.position + Vector2(0, -half)) * s
		var width := float(part.texture.get_width()) / PPU * s
		particle(at, part.texture, Color.WHITE, width, Vector2(randf_range(-110, 110), -150.0 - float(i) * 55.0), 0.95, 640.0,
				randf_range(-8.0, 8.0), node.position.y - half * s)
	dust(node.position, 4)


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
		node.position += velocity * delta
		if node.position.y > float(entry.floor) and velocity.y > 0.0:
			node.position.y = float(entry.floor)
			velocity = Vector2(velocity.x * 0.6, -velocity.y * 0.42)
			entry.spin = float(entry.spin) * 0.5
		entry.velocity = velocity
		node.rotation += float(entry.spin) * delta
		node.modulate.a = float(entry.alpha) * clampf(float(entry.life) / float(entry.total) * 3.0, 0.0, 1.0)
	for entry: Dictionary in _popups:
		if float(entry.life) <= 0.0:
			continue
		entry.life = float(entry.life) - delta
		if float(entry.life) <= 0.0:
			(entry.node as Label).visible = false
	if not _rings.is_empty():
		for i in range(_rings.size() - 1, -1, -1):
			_rings[i].life = float(_rings[i].life) - delta
			if float(_rings[i].life) <= 0.0:
				_rings.remove_at(i)
		_rings_layer.queue_redraw()
	if _combo_left > 0.0:
		_combo_left -= delta
		_combo.modulate.a = clampf(_combo_left * 3.0, 0.0, 1.0)
		if _combo_left <= 0.0:
			_combo.visible = false
	_layout_texts(delta)
	if _aiming:
		_aim_layer.queue_redraw()
