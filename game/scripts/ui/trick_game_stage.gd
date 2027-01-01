extends Node2D
## Mundo do jogo de truques "Passe o dedo e ele faz" (docs/plans/truques): quintal/palco, o Tiro e suas animações, a plateia,
## as visitas, os discos (`TrickDisc`) e os efeitos. Só desenha a `TrickPlay.Run` e reage aos eventos dela; nenhuma regra.
## O nó fica em escala `largura/360`; aqui dentro tudo é em u (360 de largura). Coordenadas do motor: `at(x, y)`.
## Telas mais altas (ou baixas) mudam `extra` (altura em u - 780): o céu cresce e o resto desce junto.

const DISC := preload("res://scripts/ui/trick_disc.gd")
const PLAY := "res://assets/sprites/ui/trick/play/"
const HAND := "res://assets/sprites/ui/cook_together/hand.png"
const BOWL := "res://assets/sprites/ui/home/bowl_empty.png"
const CREAM := Color("fff3d6")
const EDGE := Color("8a5a2c")
const GOLD := Color("ffc92e")
const SEQUENCE := {"sit": "sit", "lie_down": "down", "paw": "paw", "roll": "roll", "spin": "spin", "talk": "talk", "jump": "jump"}
const FRAME := 1.0 / 13.0
const HOLD := 0.14
const CHEW := 0.3
const ANTIC := 0.06
## Levantada extra (u) por quadro do Pula!: a arte já traz parte do voo.
const JUMP_LIFT: Array[float] = [0.0, 0.0, 26.0, 36.0, 40.0, 30.0, 0.0, 0.0]
## Altura da vovó e da Laís na plateia (u).
## No show o Tiro é um filhote perto de gente: menor no palco, com a plateia na frente, maior e mais perto da câmera.
const SHOW_UNIT := 0.6
const CROWD_HEIGHT := 250.0
## Pés na grama, na frente dos canteiros de flores (que terminam perto de 498).
const CROWD_FEET := 508.0
## Meio do tapete redondo do palco: as patas da frente ficam no centro dele.
const SHOW_FEET := 423.0
const CLAPS_PER_SECOND := 3.0
const JUMP_SECONDS := 0.54
const JUMP_HEIGHT := 27.0
## No desenho do pulo os pés já estão encolhidos esta altura acima do chão.
const JUMP_TUCK := 15.0
## Palmas entre um pulo e outro.
const JUMP_REST := 0.6
const CROWD_X := 34.0
const COACH_X := 42.0
const COACH_HEIGHT := 236.0

## Camadas do mundo, na ordem de desenho (nós, não z_index: a lição, o aviso e a folha continuam por cima do jogo).
const Z_BG := -20
const Z_LAMP := -12
const Z_CROWD := -6
const Z_CRITTER := -4
const Z_VEIL := 1
const Z_SHADOW := 2
const Z_TIRO := 3
const Z_PROP := 4
const Z_VISIT := 5
const Z_DISC := 8
const Z_FX := 12
const Z_TEXT := 14
const Z_HAND := 16

var run: TrickPlay.Run
var extra := 0.0
var reduced := false
var show_mode := false
var mode := "lesson"
var time := 0.0
var feet_y := 415.0
var unit := 1.0
## A mãozinha aparece na primeira vez do truque e volta depois de 4 s parada.
var hand_wanted := false

var tiro: TiroFigure
var views: Dictionary = {}       # id do disco -> TrickDisc
var butterfly: Sprite2D
var hen: Sprite2D
var veil: ColorRect
var hand: Sprite2D

var _layers: Dictionary = {}
var _cache: Dictionary = {}
var _art: Dictionary = {}
var _shared: Dictionary = {}
var _frames: Dictionary = {}     # nome -> Array[Texture2D]
var _prev_x: Dictionary = {}
var _field_y := 0.0
var _disc_layer: Node2D
var _shadow: Sprite2D
var _meal_item: Texture2D
var _cats: Array[Dictionary] = []   # {node, bone, t, from, dir, caught}
var _rub_left := 0.0
var _heart_wait := 0.0

# Tiro
var _queue: Array[Dictionary] = []
var _step_t := 0.0
var _rock := 0.0
var _lift := 0.0
var _look := 0.0
var _excited := false
var _stay_id := -1
var _last_pose := ""
var _last_squash := Vector2.ZERO
var _trick_busy := false

# Plateia e visitas
var _crowd: Array[Dictionary] = []   # {sprite, who, base, act, t}
var _critters: Array[Dictionary] = []
var _bubble: Node2D
var _bubble_trick := ""
var _bubble_who := ""
var _bubble_pop := 0.0
var _butterfly_t := 0.0
var _butterfly_away := 0.0
var _hen_away := 0.0
var _hen_dir := 1.0

# Efeitos
var _particles: Array[Dictionary] = []
var _next_particle := 0
var _biscuits: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _lamps: Array[Sprite2D] = []
var _flies: Array[Dictionary] = []
var _beams: Array[Sprite2D] = []
var _badge: Node2D
var _badge_label: Label
var _badge_pop := 0.0
var _mult := 1.0
var _dark := 0.0
var _finale := false
var _petal_wait := 0.0
var _tip_wait := 0.0
var _confetti_tex: Texture2D


## Todas as imagens que a partida usa (a tela carrega algumas por quadro antes do `setup`).
static func art_paths(show: bool, hat: String, cats: bool = true) -> Array[String]:
	var out: Array[String] = []
	var images: Dictionary = TiroFigure.art().images
	for name: String in images:
		if name.begins_with("hat_"):
			if name == "hat_" + hat:
				out.append(PLAY + name + ".png")
			continue
		if not show and (name.begins_with("bloblo") or (name.begins_with("lais") and not cats)):
			continue
		# A bandana tem um desenho por pose: só quando ele está com ela. O gatinho só onde pode aparecer.
		if (name.begins_with("neck_") and hat != "bandana") or (name.begins_with("cat_") and not cats):
			continue
		var file := str((images[name] as Dictionary).get("file", name))
		var path := PLAY + file + ".png"
		if not out.has(path):
			out.append(path)
	var field := "field_show" if show else "field_aula"
	out.append(PLAY + field + ".webp")
	out.append(PLAY + field + "_top.webp")
	var shared: Dictionary = TiroFigure.art().shared
	for key: String in shared:
		if not show and key != "butterfly" and key != "treat_bone":
			continue
		for path: String in shared[key]:
			out.append(path)
	if cats:
		out.append(DISC.BALL + "puff.png")
		out.append(DISC.BONE)
		for i in 6:
			out.append(DISC.BALL + "cat_run_%d.png" % i)
	return out


func at(x: float, y: float) -> Vector2:
	return Vector2(x + 180.0, y + extra)


func _tex(path: String) -> Texture2D:
	var found: Texture2D = _cache.get(path)
	if found == null:
		found = load(path) as Texture2D
		_cache[path] = found
	return found


func _put(node: Node, z: int) -> void:
	(_layers[z] as Node2D).add_child(node)


func setup(run_ref: TrickPlay.Run, extra_u: float, hat: String, meal_item: Texture2D = null) -> void:
	run = run_ref
	extra = extra_u
	mode = run.mode
	show_mode = mode == "show"
	_meal_item = meal_item
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art = TiroFigure.art()
	_shared = _art.shared
	for z: int in [Z_BG - 1, Z_BG, Z_LAMP, Z_CROWD, Z_CRITTER, Z_VEIL, Z_SHADOW, Z_TIRO, Z_PROP, Z_VISIT, Z_DISC, Z_FX, Z_TEXT, Z_HAND]:
		var layer := Node2D.new()
		add_child(layer)
		_layers[z] = layer
	feet_y = (SHOW_FEET if show_mode else 415.0) + extra
	unit = SHOW_UNIT if show_mode else 1.0
	_build_field()
	if show_mode:
		_build_show()
	elif mode == "lesson":
		# A Laís treina com ele: bate palma a cada acerto e pula no Perfeito.
		_add_person("lais", Vector2(360.0 - COACH_X, feet_y - 14.0), COACH_HEIGHT)
	_build_tiro(hat)
	_disc_layer = Node2D.new()
	_disc_layer.name = "Discs"
	_put(_disc_layer, Z_DISC)
	butterfly = _sprite(_tex(_shared.butterfly[0]), at(0, float(run.d.butterfly.y)), Z_VISIT, "Butterfly")
	butterfly.scale = Vector2.ONE * (44.0 if show_mode else 62.0) / butterfly.texture.get_width()
	butterfly.visible = false
	if show_mode:
		hen = _sprite(_tex(_shared.hen_walk[0]), at(230, float(run.d.hen.y)), Z_VISIT, "Hen")
		hen.scale = Vector2.ONE * 74.0 / hen.texture.get_width()
		hen.visible = false
	if mode == "single" and meal_item != null:
		var bowl := _sprite(_tex(BOWL), Vector2(180.0, feet_y + 40.0), Z_PROP, "Bowl")
		bowl.scale = Vector2.ONE * 104.0 / bowl.texture.get_width()
		var food := _sprite(meal_item, Vector2(180.0, feet_y + 29.0), Z_PROP, "Food")
		food.scale = Vector2.ONE * 42.0 / maxf(meal_item.get_width(), meal_item.get_height())
	_build_badge()
	hand = _sprite(_tex(HAND), Vector2.ZERO, Z_HAND, "Hand")
	hand.centered = false
	hand.offset = -hand.texture.get_size() * Vector2(0.66, 0.04)
	hand.scale = Vector2.ONE * 100.0 / hand.texture.get_height()
	hand.visible = false
	_build_pools()
	render(1.0, 0.0)


func _sprite(texture: Texture2D, pos: Vector2, z: int, node_name: String = "", parent: Node = null) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = pos
	if node_name != "":
		sprite.name = node_name
	if parent != null:
		parent.add_child(sprite)
	else:
		_put(sprite, z)
	return sprite


func _build_field() -> void:
	var name := "field_show" if show_mode else "field_aula"
	var info: Dictionary = _art.fields[name]
	_field_y = (30.0 if show_mode else 40.0) + extra
	var k := 1.0 / float(info.px_per_unit)
	var sky := Color(str(info.top_color))
	var fill := Polygon2D.new()
	fill.color = sky
	fill.polygon = PackedVector2Array([Vector2(-12, -12), Vector2(372, -12), Vector2(372, maxf(_field_y - 190.0, -12.0)), Vector2(-12, maxf(_field_y - 190.0, -12.0))])
	_put(fill, Z_BG - 1)
	for part: Array in [[PLAY + str(info.top), _field_y - float(info.top_size[1]) * k], [PLAY + str(info.file), _field_y]]:
		var sprite := _sprite(_tex(part[0]), Vector2(0, part[1]), Z_BG)
		sprite.centered = false
		sprite.scale = Vector2.ONE * k


func _add_person(who: String, feet: Vector2, height: float) -> void:
	var ground := _sprite(DISC.soft(), feet - Vector2(0, 3.0), Z_CROWD, "CrowdShadow_" + who)
	ground.modulate = Color(0.05, 0.1, 0.0, 0.95)
	var sprite := _sprite(_tex(PLAY + who + "_0.png"), feet, Z_CROWD, "Crowd_" + who)
	sprite.centered = false
	sprite.scale = Vector2.ONE * height / float(_art.images[who + "_0"].size[1])
	_crowd.append({"sprite": sprite, "who": who, "base": sprite.position, "act": "", "t": 0.0, "pose": "",
			"shadow": ground, "jump": -1.0, "rest": 0.0, "height": height})
	_crowd_pose(_crowd[-1], 0)


func _build_show() -> void:
	var info: Dictionary = _art.fields.field_show
	for i in (info.lamps as Array).size():
		var lamp: Array = info.lamps[i]
		var glow := _sprite(DISC.soft(), Vector2(float(lamp[0]) * 360.0, float(lamp[1]) * 800.0 + _field_y), Z_LAMP)
		glow.material = DISC.add_material()
		glow.scale = Vector2.ONE * 40.0 / 64.0
		glow.modulate = Color(1.0, 0.78, 0.35, 0.6)
		_lamps.append(glow)
	veil = ColorRect.new()
	veil.name = "Veil"
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.position = Vector2(-12, -12)
	veil.size = Vector2(384, 804 + extra)
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\nuniform float amount = 0.0;\nuniform vec2 size = vec2(384.0, 804.0);\nuniform vec2 spot = vec2(192.0, 340.0);\nuniform float radius = 130.0;\nvoid fragment() {\n\tvec2 p = (UV * size - spot) * vec2(1.0, 0.86);\n\tfloat hole = smoothstep(radius * 0.55, radius, length(p));\n\tCOLOR = vec4(0.07, 0.04, 0.17, amount * mix(0.04, 0.82, hole));\n}\n"
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("size", veil.size)
	material.set_shader_parameter("spot", Vector2(192.0, feet_y - 70.0 + 12.0))
	veil.material = material
	veil.visible = false
	_put(veil, Z_VEIL)
	_add_person("bloblo", Vector2(CROWD_X, CROWD_FEET + extra), CROWD_HEIGHT)
	_add_person("lais", Vector2(360.0 - CROWD_X, CROWD_FEET + extra), CROWD_HEIGHT)
	for spec: Array in [["squirrel_cheer", Vector2(122, 424), 40.0, false], ["hen_sit", Vector2(240, 426), 42.0, true], ["cat_watch", Vector2(100, 503), 46.0, false]]:
		var texture := _tex(_shared[spec[0]][0])
		var sprite := _sprite(texture, Vector2(spec[1].x, spec[1].y + extra), Z_CRITTER, "Critter_" + str(spec[0]))
		sprite.centered = false
		sprite.offset = Vector2(-texture.get_width() * 0.5, -texture.get_height())
		sprite.flip_h = bool(spec[3])
		sprite.visible = false
		_critters.append({"sprite": sprite, "k": float(spec[2]) / texture.get_height(), "t": -1.0, "base": sprite.position})
	_bubble = Node2D.new()
	_bubble.name = "Wish"
	_bubble.visible = false
	_bubble.draw.connect(_draw_bubble)
	_put(_bubble, Z_VISIT)
	for i in 14:
		var fly := _sprite(DISC.soft(), Vector2.ZERO, Z_FX)
		fly.material = DISC.add_material()
		var base := Vector2(fposmod(i * 137.0, 340.0) + 10.0, 470.0 + fposmod(i * 89.0, 280.0) + extra)
		if i % 3 == 0:
			base.y = 150.0 + fposmod(i * 61.0, 180.0) + extra
			base.x = 14.0 if i % 2 == 0 else 346.0
		_flies.append({"node": fly, "base": base, "phase": i * 1.7})
	for i in 2:
		var beam := _sprite(DISC.soft(), Vector2.ZERO, Z_CRITTER)
		beam.material = DISC.add_material()
		beam.scale = Vector2(70.0 / 64.0, 620.0 / 64.0)
		beam.modulate = Color(1.0, 0.85, 0.45, 0.0)
		beam.visible = false
		_beams.append(beam)


func _crowd_pose(entry: Dictionary, frame: int) -> void:
	var name: String = str(entry.who) + "_%d" % frame
	if entry.pose == name:
		return
	entry.pose = name
	var sprite: Sprite2D = entry.sprite
	var info: Dictionary = _art.images[name]
	sprite.texture = _tex(PLAY + str(info.get("file", name)) + ".png")
	sprite.offset = -Vector2(float(info.foot[0]), float(info.foot[1]))


func _build_tiro(hat: String) -> void:
	_shadow = _sprite(DISC.soft(), Vector2(180.0, feet_y + (1.0 if show_mode else 0.0)), Z_SHADOW)
	_shadow.modulate = Color(0.2, 0.06, 0.02, 0.5) if show_mode else Color(0.12, 0.2, 0.02, 0.5)
	tiro = TiroFigure.new("sit_0", hat, unit)
	tiro.name = "Tiro"
	tiro.position = Vector2(180.0, feet_y)
	_put(tiro, Z_TIRO)


## A fantasia escolhida no começo do show.
func set_hat(id: String) -> void:
	tiro.set_hat(id)


func _build_badge() -> void:
	_badge = Node2D.new()
	_badge.name = "Chain"
	_badge.visible = false
	# Acima do balão da Laís; na tela baixa não há espaço e ele some enquanto ela pede.
	_badge.position = Vector2(276.0 if show_mode else 62.0, feet_y - (205.0 if _low() else 254.0))
	_badge.draw.connect(func() -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("ffd34d")
		box.border_color = EDGE
		box.set_border_width_all(2)
		box.set_corner_radius_all(15)
		box.shadow_color = Color(0.2, 0.1, 0.0, 0.25)
		box.shadow_size = 3
		_badge.draw_style_box(box, Rect2(-30, -16, 60, 32)))
	_put(_badge, Z_TEXT)
	_badge_label = _label(20, Color("6b3a12"), Color(1, 1, 1, 0.8), 3)
	_badge_label.position = Vector2(-30, -16)
	_badge_label.size = Vector2(60, 32)
	_badge_label.visible = true
	_badge.add_child(_badge_label)


func _label(px: int, color: Color, outline: Color, size_o: int) -> Label:
	var label := Label.new()
	label.theme = HomeUi.theme(px, color, outline, size_o)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(150, 36)
	label.pivot_offset = label.size * 0.5
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	return label


func _build_pools() -> void:
	var image := Image.create(6, 10, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_confetti_tex = ImageTexture.create_from_image(image)
	for i in 110:
		var node := Sprite2D.new()
		node.visible = false
		_put(node, Z_FX)
		_particles.append({"node": node, "life": 0.0})
	for i in 7:
		var label := _label(24, Color.WHITE, Color("6b3a12"), 7)
		_put(label, Z_TEXT)
		_popups.append({"node": label, "life": 0.0, "from": Vector2.ZERO})


# --- Efeitos --------------------------------------------------------------------------------------------------------

func _emit(texture: Texture2D, pos: Vector2, velocity: Vector2, life: float, size_u: float, color: Color, gravity: float = 0.0,
		spin: float = 0.0, home: Vector2 = Vector2.INF) -> void:
	var p: Dictionary = _particles[_next_particle]
	_next_particle = (_next_particle + 1) % _particles.size()
	var node: Sprite2D = p.node
	node.texture = texture
	node.position = pos
	node.rotation = randf() * TAU
	node.scale = Vector2.ONE * size_u / maxf(texture.get_width(), texture.get_height())
	node.modulate = color
	node.visible = true
	p.merge({"v": velocity, "life": life, "max": life, "g": gravity, "spin": spin, "home": home, "color": color}, true)


func burst(pos: Vector2, color: Color, count: int, speed: float, home: Vector2 = Vector2.INF, size_u: float = 18.0) -> void:
	if reduced:
		count = mini(count, 6)
	for i in count:
		var angle := TAU * i / maxf(1.0, count) + randf() * 0.5
		var star := i % 3 == 0
		_emit(DISC.tex("spark") if star else DISC.soft(), pos, Vector2(cos(angle), sin(angle)) * speed * randf_range(0.6, 1.3),
				randf_range(0.4, 0.65), size_u * randf_range(0.7, 1.3), Color.WHITE if star else color.lightened(0.15), 0.0,
				randf_range(-6, 6), home)


func confetti(count: int) -> void:
	if reduced:
		return
	var palette := [Color("ff5a4e"), Color("2f8be6"), Color("ffc61f"), Color("4fb34a"), Color("ec3f9b")]
	for i in count:
		_emit(_confetti_tex, Vector2(randf_range(10, 350), randf_range(-30, 120) + extra), Vector2(randf_range(-50, 50), randf_range(40, 150)),
				randf_range(1.6, 2.6), 11.0, palette[i % palette.size()], 90.0, randf_range(-8, 8))


func popup(text: String, pos: Vector2, color: Color = Color.WHITE) -> void:
	for entry: Dictionary in _popups:
		if float(entry.life) <= 0.0:
			var label: Label = entry.node
			label.text = text
			label.add_theme_color_override("font_color", color)
			# Nunca por baixo das plaquinhas (telas baixas).
			label.position = Vector2(pos.x, maxf(pos.y, 82.0)) - label.size * 0.5
			entry.from = label.position
			entry.life = 0.9
			label.visible = true
			return


func _color_of(trick: String) -> Color:
	return Color(str(TrickPlay.trick_def(trick).color))


# --- Tiro -----------------------------------------------------------------------------------------------------------

func _push(pose: String, seconds: float, squash: Vector2 = Vector2.ONE, squash_to: Vector2 = Vector2.ZERO, lift: float = 0.0,
		lift_to: float = -1.0, rock: float = 0.0, tag: String = "") -> void:
	_queue.append({"p": pose, "d": seconds, "sq": squash, "to": squash if squash_to == Vector2.ZERO else squash_to,
			"l": lift, "lt": lift if lift_to < 0.0 else lift_to, "rock": rock, "tag": tag})


func _clear_queue() -> void:
	_queue.clear()
	_step_t = 0.0


## Um truque novo corta o anterior com um pulinho de passagem.
func _interrupt() -> bool:
	var busy := _trick_busy and not _queue.is_empty()
	_clear_queue()
	if busy and not reduced:
		_push(_last_pose if _last_pose != "" else "sit_0", 0.07, Vector2(0.94, 1.08), Vector2(0.96, 1.04), 0.0, 14.0)
		_push("sit_0", 0.05, Vector2.ONE, Vector2(1.06, 0.95), 14.0, 0.0)
	return busy


## Duração até o fim dos quadros (para o biscoito chegar na hora de mastigar).
func trick_frames_time(trick: String) -> float:
	var count := 6 if trick == "lie_down" else 8
	return ANTIC + count * FRAME + (2.0 * FRAME if trick == "lie_down" else 0.0)


func play_trick(trick: String, chew: bool, limit: int = 8) -> void:
	_interrupt()
	_trick_busy = true
	_stay_id = -1
	var name := str(SEQUENCE.get(trick, "sit"))
	var last := mini(limit, 6 if trick == "lie_down" else 8)
	_push("sit_0", ANTIC, Vector2.ONE, Vector2(1.11, 0.87))
	for i in last:
		var squash := Vector2(0.94, 1.07) if i < 2 else Vector2.ONE
		var lift := 0.0
		var lift_to := 0.0
		if trick == "jump":
			lift = JUMP_LIFT[i]
			lift_to = JUMP_LIFT[mini(i + 1, 7)]
		elif trick == "sit":
			lift = 9.0 * sin(clampf((i - 1) / 4.0, 0.0, 1.0) * PI)
			lift_to = 9.0 * sin(clampf(i / 4.0, 0.0, 1.0) * PI)
			if i == 5:
				squash = Vector2(1.12, 0.86)
		if reduced:
			squash = Vector2.ONE
		_push("%s_%d" % [name, i], FRAME, squash, Vector2.ONE, lift, lift_to)
	if limit < 8:
		return
	var rest := "%s_%d" % [name, last - 1]
	if trick == "sit":
		rest = "sit_6"
	elif trick == "talk":
		rest = "talk_6"
	_push(rest, 0.1, Vector2.ONE if reduced else Vector2(1.09, 0.92), Vector2.ONE)
	_push(rest, HOLD if chew else 0.35, Vector2.ONE, Vector2.ONE, 0.0, -1.0, 0.0, "hold")
	if trick == "lie_down":
		for i in [6, 7]:
			_push("down_%d" % i, FRAME)
	if chew:
		for i in 2:
			_push("chew", CHEW * 0.25, Vector2(1.06, 0.94), Vector2.ONE)
			_push("chew", CHEW * 0.25, Vector2.ONE, Vector2(1.03, 0.97))
	_push("sit_0", 0.1, Vector2(1.07, 0.93), Vector2.ONE)


func play_attempt(trick: String, quality: String) -> void:
	_interrupt()
	_trick_busy = true
	match quality:
		"clumsy":
			_push("sit_0", ANTIC, Vector2.ONE, Vector2(1.11, 0.87))
			_push("%s_2" % SEQUENCE.get(trick, "sit"), FRAME * 2.0)
			_push("clumsy", 0.12, Vector2(1.14, 0.84), Vector2.ONE)
			_push("clumsy", 0.75, Vector2.ONE, Vector2.ONE, 0.0, -1.0, 0.0 if reduced else 0.08)
			_push("puzzled", 0.5)
		"almost":
			play_trick(trick, false, 5)
			_push("puzzled", 0.55, Vector2(1.06, 0.94), Vector2.ONE)
		_:
			play_trick(trick, true)


func puzzled() -> void:
	if _trick_busy and not _queue.is_empty():
		return
	_clear_queue()
	_push("puzzled", 0.12, Vector2(1.07, 0.93), Vector2.ONE)
	_push("puzzled", 0.65)


func bow() -> void:
	_clear_queue()
	_trick_busy = true
	_push("sit_0", 0.12, Vector2.ONE, Vector2(1.1, 0.88))
	_push("sit_4", 0.16, Vector2(0.94, 1.07), Vector2.ONE, 0.0, 24.0)
	_push("sit_4", 0.16, Vector2.ONE, Vector2.ONE, 24.0, 0.0)
	_push("bow", 0.12, Vector2(1.08, 0.92), Vector2.ONE)
	_push("bow", 2.4)


## Cada figura do treino tem a sua graça: [quadro, pulo, balanço, palavra].
const FIGURES := {
	"heart": ["look_up", 0.0, 0.05, "Te amo!"], "star": ["bow", 0.0, 0.0, "Tcharam!"], "bolt": ["clumsy", 0.0, 0.16, "Brrr!"],
	"zigzag": ["clumsy", 0.0, 0.16, "Brrr!"], "mountain": ["sit_4", 46.0, 0.0, "Upa!"], "loop": ["sit_4", 62.0, 0.1, "Iupi!"],
	"fish": ["chew", 0.0, 0.0, "Nham!"], "triangle": ["stay_toss", 8.0, 0.0, "Pizza!"], "eight": ["puzzled", 0.0, 0.14, "Uau!"],
	"wave": ["look_up", 10.0, 0.12, "Lá lá!"], "smile": ["chew", 14.0, 0.0, "Hihi!"]}


## Faz a graça da figura. `false` = não é figura (o Tiro faz o truque).
func play_figure(gesture: String, trick: String) -> bool:
	if show_mode or not FIGURES.has(gesture) or gesture == str(TrickPlay.trick_def(trick).gesture):
		return false
	var act: Array = FIGURES[gesture]
	var pose := str(act[0])
	var height := 0.0 if reduced else float(act[1])
	_interrupt()
	_trick_busy = true
	_stay_id = -1
	_push("sit_0", ANTIC, Vector2.ONE, Vector2(1.13, 0.85))
	if height > 0.0:
		_push(pose, 0.15, Vector2(0.92, 1.1), Vector2.ONE, 0.0, height)
		_push(pose, 0.13, Vector2.ONE, Vector2.ONE, height, 0.0)
	_push(pose, 0.1, Vector2(1.1, 0.9), Vector2.ONE)
	_push(pose, 0.55, Vector2.ONE, Vector2.ONE, 0.0, -1.0, 0.0 if reduced else float(act[2]))
	_push("sit_0", 0.1, Vector2(1.07, 0.93), Vector2.ONE)
	match gesture:
		"heart":
			_hearts(tiro.position + Vector2(0, -196), 10)
		"star":
			confetti(26)
		"bolt", "zigzag":
			burst(chest() + Vector2(0, -40), GOLD, 14, 170.0)
		"loop", "smile":
			confetti(12)
	popup(str(act[3]), tiro.position + Vector2(26, -208), Color("fff0a0"))
	return true


func _stay_toss(good: bool) -> void:
	_clear_queue()
	_stay_id = -1
	_trick_busy = true
	_push("stay_1", 0.08, Vector2(1.08, 0.9), Vector2.ONE)
	_push("stay_toss", 0.3, Vector2(0.95, 1.06), Vector2.ONE, 0.0, 6.0)
	for i in (3 if good else 4):
		_push("chew", 0.09, Vector2(1.06, 0.94), Vector2.ONE)
		_push("chew", 0.09)


func _air(pose: String) -> float:
	var info := TiroFigure.info(pose)
	if info.is_empty():
		return 0.0
	return maxf(0.0, float(info.foot[1]) - float(info.size[1])) / float(_art.px_per_unit) * unit


func _step_tiro(delta: float) -> void:
	var pose := "sit_0"
	var squash := Vector2.ONE
	var x := 0.0
	var rotation_to := 0.0
	_lift = 0.0
	_rock = 0.0
	_step_t += delta
	while not _queue.is_empty() and _step_t >= float(_queue[0].d):
		_step_t -= float(_queue[0].d)
		_queue.pop_front()
	if _queue.is_empty():
		_step_t = 0.0
		_trick_busy = false
		var disc := _stay_disc()
		if _rub_left > 0.0 and disc.is_empty():
			# De olhinho fechado, curtindo a escova.
			pose = "chew"
			if not reduced:
				rotation_to = sin(time * 9.0) * 0.04
		elif not disc.is_empty():
			var hold := float(disc.hold)
			var rate := 2.5 + 9.0 * hold
			pose = "stay_1" if fposmod(time * rate, 1.0) > 0.5 else "stay_0"
			if not reduced:
				x = sin(time * 46.0) * 3.2 * hold
		else:
			if butterfly.visible and _butterfly_away <= 0.0:
				pose = "look_up"
			var breath := 0.0 if reduced else sin(time * 3.1) * 0.018
			squash = Vector2(1.0 - breath * 0.6, 1.0 + breath)
			rotation_to = _look
			if _excited and not reduced:
				# Empolgado, ele balança sem tirar as patas do tapete.
				var beat := sin(time * 13.0)
				rotation_to = beat * 0.02
				squash = Vector2(1.0 + absf(beat) * 0.02, 1.0 - absf(beat) * 0.035)
	else:
		var step: Dictionary = _queue[0]
		var t := clampf(_step_t / float(step.d), 0.0, 1.0)
		pose = str(step.p)
		squash = (step.sq as Vector2).lerp(step.to, t)
		_lift = lerpf(float(step.l), float(step.lt), t)
		if float(step.rock) > 0.0:
			rotation_to = sin(time * 17.0) * float(step.rock)
	tiro.rotation = lerp_angle(tiro.rotation, rotation_to, minf(1.0, delta * 14.0))
	# Na tela baixa o pulo sobe menos, para a cabeça não entrar no placar.
	tiro.position = Vector2(180.0 + x, feet_y - _lift * unit * clampf(1.0 + extra / 300.0, 0.4, 1.0))
	if pose != _last_pose or not squash.is_equal_approx(_last_squash):
		_last_pose = pose
		_last_squash = squash
		tiro.pose = pose
		tiro.squash = squash
		tiro.refresh()
	var up := _air(pose) + _lift * unit
	var width := 150.0 * unit * (1.0 - clampf(up / 140.0, 0.0, 0.45))
	_shadow.scale = Vector2(width / 64.0, width * 0.24 / 64.0)
	_shadow.modulate.a = (0.85 if show_mode else 0.55) * (1.0 - clampf(up / 120.0, 0.0, 0.6))


## Quanto o Tiro está acima do chão (u), para testes e capturas.
func tiro_height() -> float:
	return _air(_last_pose) + _lift * unit


func tiro_pose() -> String:
	return _last_pose


func _stay_disc() -> Dictionary:
	if _stay_id < 0:
		return {}
	for disc: Dictionary in run.discs:
		if int(disc.id) == _stay_id and str(disc.state) in ["in", "live"]:
			return disc
	_stay_id = -1
	return {}


## Ponto onde os efeitos do acerto chegam.
func chest() -> Vector2:
	return Vector2(180.0, feet_y - 80.0 * unit)


func _toss_biscuit(delay: float, from: Vector2 = Vector2.INF) -> void:
	var node := _sprite(_tex(_shared.treat_bone[0]), Vector2.ZERO, Z_VISIT)
	node.scale = Vector2.ONE * 46.0 / node.texture.get_width()
	node.visible = false
	if from == Vector2.INF:
		from = Vector2(322.0 if randf() > 0.5 else 38.0, feet_y - 235.0)
	_biscuits.append({"node": node, "t": -delay, "from": from})


func _step_biscuits(delta: float) -> void:
	for i in range(_biscuits.size() - 1, -1, -1):
		var biscuit: Dictionary = _biscuits[i]
		biscuit.t = float(biscuit.t) + delta
		var node: Sprite2D = biscuit.node
		if float(biscuit.t) < 0.0:
			continue
		var t := clampf(float(biscuit.t) / 0.42, 0.0, 1.0)
		var to := tiro.point("mouth")
		var from: Vector2 = biscuit.from
		node.visible = true
		node.position = from.lerp(to, t) + Vector2(0, -70.0 * sin(t * PI))
		node.rotation = t * TAU * 1.5
		if not reduced and randf() < 0.45:
			_emit(DISC.tex("spark"), node.position + Vector2(randf_range(-12, 12), randf_range(-12, 12)), Vector2.ZERO, 0.3, 12.0, Color.WHITE)
		if t >= 1.0:
			burst(to, GOLD, 5, 70.0, Vector2.INF, 14.0)
			node.queue_free()
			_biscuits.remove_at(i)


# --- Jogadas de toque ------------------------------------------------------------------------------------------------

## Mastiga depois de `delay` segundos (o biscoito do gatinho chegando).
func _chew_after(delay: float) -> void:
	_interrupt()
	_trick_busy = true
	_push("look_up", delay)
	for i in 3:
		_push("chew", CHEW * 0.25, Vector2(1.06, 0.94), Vector2.ONE)
		_push("chew", CHEW * 0.25, Vector2.ONE, Vector2(1.03, 0.97))


## Bate a pata (um toque na mão).
func _pat() -> void:
	_clear_queue()
	_trick_busy = true
	_push("paw_3", 0.05, Vector2(1.06, 0.95), Vector2.ONE)
	_push("paw_4", 0.09)
	_push("paw_5", 0.1, Vector2.ONE, Vector2(1.03, 0.97))


func _bark() -> void:
	_clear_queue()
	_trick_busy = true
	for i in 2:
		_push("talk_3", 0.1, Vector2(0.97, 1.05), Vector2.ONE)
		_push("talk_4", 0.1)
	popup("Au!", tiro.position + Vector2(76, -150) * maxf(unit, 0.8), Color("ffd0c8"))


## Pulinho curto: sai do chão e pousa.
func _hop_up() -> void:
	_clear_queue()
	_trick_busy = true
	var height := 0.0 if reduced else 20.0
	_push("sit_0", 0.04, Vector2.ONE, Vector2(1.09, 0.91))
	_push("sit_4", 0.1, Vector2(0.95, 1.06), Vector2.ONE, 0.0, height)
	_push("sit_4", 0.1, Vector2.ONE, Vector2.ONE, height, 0.0)
	_push("sit_0", 0.06, Vector2(1.08, 0.92), Vector2.ONE)


func _puff(pos: Vector2, size_u: float = 84.0) -> void:
	_emit(_tex(DISC.BALL + "puff.png"), pos, Vector2(0, -12), 0.4, size_u, Color.WHITE)
	burst(pos, Color.WHITE, 7, 90.0)


## O gatinho sai de cena: assustado, sem o osso (pego), ou correndo com ele (escapou).
## Onde o gatinho estava: o susto dele, que some logo na nuvenzinha.
func _hop_ghost(pos: Vector2) -> void:
	var texture := DISC.tex("cat_shock")
	_emit(texture, pos, Vector2(0, -150), 0.22, 96.0, Color.WHITE, 500.0)
	var node: Sprite2D = _particles[posmod(_next_particle - 1, _particles.size())].node
	node.rotation = 0.0


func _cat_exit(pos: Vector2, caught: bool) -> void:
	var dir := -1.0 if pos.x < 180.0 else 1.0
	var node := _sprite(DISC.tex("cat_shock") if caught else DISC.cat_run(0), pos, Z_VISIT, "CatFlee")
	node.flip_h = dir < 0.0
	var height := 112.0 if caught else 92.0
	node.scale = Vector2.ONE * height / node.texture.get_height()
	var bone: Sprite2D = null
	if not caught:
		bone = _sprite(DISC.bone(), pos, Z_VISIT, "CatBone")
		bone.scale = Vector2.ONE * 34.0 / bone.texture.get_width()
	_cats.append({"node": node, "bone": bone, "t": 0.0, "from": pos, "dir": dir, "caught": caught})


func _step_cats(delta: float) -> void:
	for i in range(_cats.size() - 1, -1, -1):
		var cat: Dictionary = _cats[i]
		cat.t = float(cat.t) + delta
		var t := float(cat.t)
		var node: Sprite2D = cat.node
		var from: Vector2 = cat.from
		var dir := float(cat.dir)
		var scare := 0.38 if bool(cat.caught) else 0.0
		if t < scare:
			node.position = from + Vector2(0, -46.0 * sin(t / scare * PI))
		else:
			var run_texture := DISC.cat_run(int(time * 14.0))
			node.texture = run_texture
			node.scale = Vector2.ONE * 92.0 / run_texture.get_height()
			node.position = from + Vector2(dir * 430.0 * (t - scare), 0)
		if cat.bone != null:
			(cat.bone as Sprite2D).position = node.position + Vector2(36.0 * dir, 6)
		if absf(node.position.x - 180.0) > 250.0 or t > 2.0:
			node.queue_free()
			if cat.bone != null:
				(cat.bone as Sprite2D).queue_free()
			_cats.remove_at(i)


func _hearts(pos: Vector2, count: int) -> void:
	for i in count:
		_emit(DISC.heart(), pos + Vector2(randf_range(-30, 30), 0), Vector2(randf_range(-30, 30), randf_range(-90, -40)), 0.8, 20.0,
				Color("ff5f92"))
		(_particles[posmod(_next_particle - 1, _particles.size())].node as Sprite2D).rotation = randf_range(-0.3, 0.3)


# --- Plateia e visitas ----------------------------------------------------------------------------------------------

func _crowd_act(act: String, seconds: float) -> void:
	for entry: Dictionary in _crowd:
		# A comemoração do Perfeito não é cortada por uma palma.
		if act == "clap" and entry.act == "cheer" and float(entry.t) > 0.3:
			continue
		entry.act = act
		entry.t = seconds


func _step_crowd(delta: float) -> void:
	for i in _crowd.size():
		var entry: Dictionary = _crowd[i]
		entry.t = maxf(0.0, float(entry.t) - delta)
		if float(entry.t) <= 0.0:
			entry.act = ""
		var act := "cheer" if _finale else str(entry.act)
		if act == "" and _excited:
			act = "clap"
		# Os pés não saem da grama: a palma só mexe os braços. Quem pula é a Laís; a vovó comemora esticando o corpo.
		var frame := 0
		var hop := 0.0      # quanto o desenho sobe
		var height := 0.0   # pés acima da grama
		entry.rest = maxf(0.0, float(entry.rest) - delta)
		var stretch := sin(time * 2.2 + i * 1.7) * 0.005
		if entry.who == "lais" and act == "cheer" and float(entry.jump) < 0.0 and float(entry.rest) <= 0.0 and not reduced:
			entry.jump = 0.0
		if float(entry.jump) >= 0.0:
			# O pulo começado sempre termina no chão, mesmo que a comemoração acabe antes.
			entry.jump = float(entry.jump) + delta
			var p := float(entry.jump) / JUMP_SECONDS
			if p >= 1.0:
				entry.jump = -1.0
				entry.rest = JUMP_REST
			elif p < 0.28:
				frame = 1
				stretch = -0.05 * sin(p / 0.28 * PI)
			else:
				frame = 2
				height = JUMP_HEIGHT * sin((p - 0.28) / 0.72 * PI)
				hop = height - JUMP_TUCK
		if float(entry.jump) < 0.0:
			if entry.who == "lais" and act == "cheer":
				act = "clap"
			match act:
				"clap":
					var beat := fposmod(time * CLAPS_PER_SECOND + i * 0.4, 1.0)
					frame = 1 if beat < 0.45 else 0
					stretch = -0.012 * sin(clampf(beat / 0.45, 0.0, 1.0) * PI)
				"cheer":
					frame = 2
					stretch = 0.022 * absf(sin(time * 7.0))
				"shy":
					frame = 3
		if reduced:
			stretch = 0.0
		_crowd_pose(entry, frame)
		var sprite: Sprite2D = entry.sprite
		var size_k := float(entry.height) / float(_art.images[str(entry.who) + "_0"].size[1])
		sprite.scale = Vector2(1.0 - stretch * 0.5, 1.0 + stretch) * size_k
		sprite.position = (entry.base as Vector2) + Vector2(0, -hop)
		var near := 1.0 - height / 70.0
		(entry.shadow as Sprite2D).scale = Vector2(132.0, 26.0) * near / 64.0
	for critter: Dictionary in _critters:
		if float(critter.t) < 0.0:
			continue
		critter.t = float(critter.t) + delta
		var sprite: Sprite2D = critter.sprite
		var p := clampf(float(critter.t) / 0.45, 0.0, 1.0)
		var back := 1.0 + 2.70158 * pow(p - 1.0, 3.0) + 1.70158 * pow(p - 1.0, 2.0)
		var bob := absf(sin(time * (9.0 if _excited else 3.0) + float(critter.base.x))) * (7.0 if _excited else 2.0)
		sprite.scale = Vector2.ONE * float(critter.k) * back
		sprite.position = (critter.base as Vector2) + (Vector2.ZERO if reduced else Vector2(0, -sin(p * PI) * 34.0 - bob))
	if _bubble != null and _bubble.visible:
		_bubble_pop = maxf(0.0, _bubble_pop - delta)
		var p := 1.0 - _bubble_pop / 0.25
		_bubble.scale = Vector2.ONE * (1.0 if reduced else clampf(0.4 + 0.6 * p + sin(p * PI) * 0.18, 0.4, 1.2))


func _low() -> bool:
	return extra < -60.0


func _sync_bubble() -> void:
	if _bubble == null:
		return
	_badge.modulate.a = 0.0 if _low() and _bubble.visible and _bubble_who == "lais" else 1.0
	var wish := run.wish
	var open := false
	if not wish.is_empty() and not run.done:
		for disc: Dictionary in run.discs:
			open = open or (int(disc.id) == int(wish.disc) and str(disc.state) in ["in", "live"])
	if not open:
		_bubble.visible = false
		_bubble_trick = ""
		return
	if str(wish.trick) == _bubble_trick and str(wish.who) == _bubble_who and _bubble.visible:
		return
	_bubble_trick = str(wish.trick)
	_bubble_who = str(wish.who)
	_bubble.position = Vector2(84.0 if _bubble_who == "bloblo" else 276.0, 222.0 + extra)
	_bubble.visible = true
	_bubble_pop = 0.25
	_bubble.queue_redraw()


## Balão do pedido: o símbolo do gesto na cor do truque.
func _draw_bubble() -> void:
	if _bubble_trick == "":
		return
	var side := 1.0 if _bubble_who == "bloblo" else -1.0
	var tail := PackedVector2Array([Vector2(-8 * side, 24), Vector2(12 * side, 22), Vector2(-4 * side, 46)])
	_bubble.draw_circle(Vector2.ZERO, 34.0, EDGE, true, -1.0, true)
	_bubble.draw_polyline(PackedVector2Array([tail[0], tail[2], tail[1]]), EDGE, 4.0, true)
	_bubble.draw_colored_polygon(tail, CREAM)
	_bubble.draw_circle(Vector2.ZERO, 31.5, CREAM, true, -1.0, true)
	var color := _color_of(_bubble_trick)
	_bubble.draw_circle(Vector2.ZERO, 25.0, color, true, -1.0, true)
	var path := TrickPlay.path(str(TrickPlay.trick_def(_bubble_trick).gesture))
	var points := PackedVector2Array()
	for p in path:
		points.append(p * 16.0)
	var cut := points.slice(0, points.size() - 4)
	_bubble.draw_polyline(cut, Color.WHITE, 5.0, true)
	_bubble.draw_circle(cut[0], 3.5, Color.WHITE, true, -1.0, true)
	var end := points[points.size() - 1]
	var direction := (end - points[points.size() - 7]).normalized()
	var normal := direction.orthogonal()
	_bubble.draw_colored_polygon(PackedVector2Array([end + direction * 4.0, end - direction * 6.0 + normal * 7.0, end - direction * 6.0 - normal * 7.0]), Color.WHITE)


func _step_butterfly(delta: float) -> void:
	var on: bool = run.butterfly.on
	if on:
		_butterfly_t += delta
		_butterfly_away = 0.0
		var target := at(float(run.butterfly.x), float(run.butterfly.y))
		var come := clampf(float(run.butterfly.t) / 0.45, 0.0, 1.0)
		var from := target + Vector2(130, -90)
		butterfly.visible = true
		butterfly.position = from.lerp(target, 1.0 - pow(1.0 - come, 2.0))
		if not reduced:
			butterfly.position += Vector2(sin(time * 3.0) * 1.5, sin(time * 5.0) * 2.0 + sin(come * PI) * -30.0)
	elif butterfly.visible:
		_butterfly_away += delta
		butterfly.position += Vector2(150.0, -260.0) * delta
		butterfly.modulate.a = 1.0 - clampf(_butterfly_away / 0.6, 0.0, 1.0)
		if _butterfly_away >= 0.6:
			butterfly.visible = false
			butterfly.modulate.a = 1.0
			_butterfly_away = 0.0
	if butterfly.visible:
		var flap := 8.0 if on and float(run.butterfly.t) > 0.5 else 15.0
		butterfly.texture = _tex(_shared.butterfly[int(time * flap) % 2])


func _step_hen(delta: float) -> void:
	if hen == null:
		return
	var y := float(run.d.hen.y) + extra + 2.0
	if run.hen.on:
		_hen_away = 0.0
		var walking := str(run.hen.state) == "walk"
		hen.visible = true
		hen.flip_h = float(run.hen.side) > 0.0
		_hen_dir = float(run.hen.side)
		hen.position = Vector2(float(run.hen.x) + 180.0, y)
		if walking:
			hen.texture = _tex(_shared.hen_walk[int(time * 12.0) % (_shared.hen_walk as Array).size()])
		else:
			hen.texture = _tex(_shared.hen_walk[0])
			hen.position.y += 0.0 if reduced else -absf(sin(time * 6.0)) * 4.0
	elif hen.visible:
		_hen_away += delta
		hen.flip_h = _hen_dir < 0.0
		hen.position += Vector2(_hen_dir * 330.0, -120.0 * cos(_hen_away * 6.0)) * delta
		hen.texture = _tex(_shared.hen_flee[int(time * 12.0) % 2])
		if _hen_away >= 0.7:
			hen.visible = false


# --- Eventos do motor -----------------------------------------------------------------------------------------------

## Guarda onde estavam os discos antes do passo (para interpolar os que passeiam).
func snapshot() -> void:
	for disc: Dictionary in run.discs:
		_prev_x[disc.id] = float(disc.x)


func gesture_of(id: int) -> String:
	for disc: Dictionary in run.discs:
		if int(disc.id) == id:
			return "" if str(disc.kind) in ["double", "stay"] else str(disc.gesture)
	return ""


func _make_view(id: int) -> void:
	for disc: Dictionary in run.discs:
		if int(disc.id) == id:
			var colors: Array[Color] = []
			for trick: String in disc.tricks:
				colors.append(_color_of(trick))
			# No treino cada figura tem a própria cor.
			var tints: Dictionary = run.d.get("shapes", {})
			if not show_mode and colors.size() == 1 and tints.has(str(disc.gesture)):
				colors = [Color(str(tints[str(disc.gesture)]))]
			var view: TrickDisc = DISC.new()
			view.name = "Disc_%d" % id
			view.reduced = reduced
			_disc_layer.add_child(view)
			view.position = at(float(disc.x), float(disc.y))
			view.setup(disc, colors)
			views[id] = view
			_look = clampf(float(disc.x) / 180.0, -1.0, 1.0) * 0.07
			return


func on_event(event: Dictionary) -> void:
	var view: TrickDisc = views.get(int(event.get("disc", -1)))
	match str(event.type):
		"spawn":
			_make_view(int(event.disc))
			if str(event.kind) == "cat":
				var made: TrickDisc = views.get(int(event.disc))
				if made != null:
					_puff(made.position, 100.0)
				_bark()
		"tap":
			_pat()
			if view != null:
				burst(view.position + Vector2(0, -10), GOLD, 6, 110.0, Vector2.INF, 16.0)
		"pop_one":
			var spot := at(float(event.x), float(event.y))
			burst(spot, Color("a8e4ff"), 9, 120.0, Vector2.INF, 14.0)
			popup("Ploc!", spot, Color("d8f4ff"))
			_hop_up()
		"rub":
			_rub_left = 0.3
			_trick_busy = false
			_clear_queue()
			if view != null and run.stroke.size() > 0:
				var finger := run.stroke[run.stroke.size() - 1]
				view.finger = at(finger.x, finger.y) - view.position
		"cat_hop":
			var from := at(float(event.from_x), float(event.from_y))
			_puff(from)
			if view != null:
				_puff(at(float(event.x), float(event.y)), 70.0)
				view.restart(at(float(event.x), float(event.y)))
			_hop_ghost(from)
		"cat_caught":
			var spot := at(float(event.x), float(event.y))
			_puff(spot)
			_cat_exit(spot, true)
			popup("Miau!", spot + Vector2(0, -54), Color("ffe08a"))
		"cat_escape":
			var spot := at(float(event.x), float(event.y))
			if absf(float(event.x)) < 190.0:
				_cat_exit(spot, false)
		"wrong":
			if view != null:
				view.shake()
		"hit":
			_on_hit(event, view)
		"attempt":
			# O Tiro ainda está aprendendo (primeira aula do truque).
			play_attempt(str(run.plan.trick), str(event.quality))
			if str(event.quality) != "good":
				for biscuit: Dictionary in _biscuits:
					(biscuit.node as Node).queue_free()
				_biscuits.clear()
			else:
				confetti(30)
		"miss":
			if view != null:
				view.finish("missed")
			puzzled()
			_crowd_act("shy", 0.9)
		"pop":
			if view != null:
				burst(view.position, Color.WHITE, 6, 90.0)
				view.finish("out")
		"half":
			if view != null:
				burst(view.tip_point(), GOLD, 10, 110.0)
			play_trick(str(event.trick), false)
		"stay_start":
			_stay_id = int(event.disc)
			_clear_queue()
			_trick_busy = false
		"stay_done":
			_stay_toss(true)
		"stay_eat":
			_stay_toss(false)
			if view != null:
				view.finish("missed")
				popup("Nhac!", chest() + Vector2(64, -60), Color("ffe08a"))
			_crowd_act("clap", 0.7)
		"shoo":
			if str(event.who) == "butterfly":
				burst(at(float(run.butterfly.x), float(run.butterfly.y)), Color("7fc4ff"), 10, 90.0)
			elif hen != null:
				popup("Có!", hen.position + Vector2(0, -52), Color("ffe08a"))
				_hen_dir = 1.0 if hen.position.x > 180.0 else -1.0
				burst(hen.position, Color.WHITE, 8, 90.0)
		"crowd":
			var index := int(event.n) - 1
			if index >= 0 and index < _critters.size():
				_critters[index].t = 0.0
				(_critters[index].sprite as Sprite2D).visible = true
				burst((_critters[index].base as Vector2) + Vector2(10, -30), GOLD, 8, 90.0)
		"chain_break":
			_excited = false
			_mult = 1.0
			_badge.visible = false
		"finale":
			if show_mode:
				_finale = true
				confetti(45)
			else:
				confetti(36)
		"act":
			if int(event.n) < 2:
				confetti(20)


func _on_hit(event: Dictionary, view: TrickDisc) -> void:
	var trick := str(event.trick)
	var perfect := int(event.result) == 2
	var color := GOLD if trick == "" else _color_of(trick)
	var from := at(0.0, float(run.d.disc.y))
	if view != null:
		from = view.position
		view.finish("done")
		burst(from, color, 22 if bool(event.gold) else 14, 170.0, Vector2.INF, 24.0)
		burst(from, color, 8, 60.0, chest(), 20.0)
	var kind := str(event.kind)
	var touch := TrickPlay.TOUCH_KINDS.has(kind)
	match kind:
		"rub":
			_hearts(chest() + Vector2(0, -40) if show_mode else tiro.position + Vector2(0, -196), 9)
			_rub_left = 0.7
		"cat":
			_toss_biscuit(0.0, from)
			_chew_after(0.42)
		"pops":
			confetti(8)
	var was_stay := view != null and view.kind == "stay"
	if not was_stay and not touch:
		var figure := view != null and play_figure(gesture_of(int(event.disc)), trick)
		if not figure:
			play_trick(trick, mode != "single")
		if mode != "single" and not figure:
			_toss_biscuit(maxf(0.0, trick_frames_time(trick) + 0.1 - 0.42))
	if trick == "talk" and not touch:
		popup("Au au!", tiro.position + Vector2(76, -150) * maxf(unit, 0.8), Color("ffd0c8"))
	if bool(event.gold):
		confetti(34)
		popup("Dourado!", from + Vector2(0, -44), GOLD)
	_crowd_act("cheer" if perfect or bool(event.gold) else "clap", 0.9 if perfect else 0.6)
	if mode != "single":
		if int(event.points) > 0:
			popup("+%d" % int(event.points), from + Vector2(0, -8), GOLD if perfect else Color.WHITE)
		if bool(event.requested):
			popup("♥ +20", _bubble.position + Vector2(0, -26), Color("ff8fb4"))
			for i in 7:
				_emit(DISC.soft(), _bubble.position, Vector2(randf_range(-50, 50), randf_range(-110, -40)), 0.8, 20.0, Color("ff6f9c"))
		var chain := int(event.chain)
		_excited = chain >= 8
		var mult := run.mult
		if mult > _mult:
			_mult = mult
			_badge_label.text = "×%s" % (str(int(mult)) if is_equal_approx(mult, roundf(mult)) else str(mult).replace(".", ","))
			_badge.visible = true
			_badge_pop = 0.35
			_badge.queue_redraw()
	if perfect and mode != "single":
		popup("Perfeito!", Vector2(180.0 if show_mode else 84.0, feet_y - (176.0 if show_mode else 192.0)), Color("fff0a0"))


# --- Quadro ---------------------------------------------------------------------------------------------------------

func render(alpha: float, delta: float) -> void:
	time += delta
	var live := {}
	for disc: Dictionary in run.discs:
		live[disc.id] = true
		var view: TrickDisc = views.get(int(disc.id))
		if view == null:
			continue
		var x := float(disc.x)
		# O gatinho que pula de canto aparece lá de uma vez (sem deslizar).
		if str(disc.kind) != "cat" or bool(disc.cross):
			x = lerpf(float(_prev_x.get(disc.id, x)), x, alpha)
		view.position = at(x, float(disc.y))
		if view.gone == "":
			match str(disc.state):
				"done":
					view.finish("done")
				"missed":
					view.finish("missed")
				"out":
					view.finish("out")
				_:
					view.sync(disc)
	for id: int in views.keys():
		var view: TrickDisc = views[id]
		if not live.has(id) and view.gone == "":
			view.finish("out")
		view.advance(delta, time)
		if view.finished:
			view.queue_free()
			views.erase(id)
	_rub_left = maxf(0.0, _rub_left - delta)
	_heart_wait -= delta
	if _rub_left > 0.0 and _heart_wait <= 0.0 and not reduced:
		_heart_wait = 0.2
		_hearts(chest() + Vector2(0, -50) if show_mode else tiro.position + Vector2(0, -196), 1)
	if run.stroke.is_empty():
		for id: int in views:
			(views[id] as TrickDisc).finger = Vector2.INF
	_step_cats(delta)
	_step_crowd(delta)
	_step_butterfly(delta)
	_step_hen(delta)
	_sync_bubble()
	_step_tiro(delta)
	_step_biscuits(delta)
	_step_paint_sparks(delta)
	_step_ambient(delta)
	_step_particles(delta)
	_step_hand()


func _step_paint_sparks(delta: float) -> void:
	_tip_wait -= delta
	if _tip_wait > 0.0 or run.stroke.is_empty() or reduced:
		return
	_tip_wait = 0.035
	# Faíscas na ponta da pintura e um rastro no dedo.
	var finger := run.stroke[run.stroke.size() - 1]
	_emit(DISC.soft(), at(finger.x, finger.y), Vector2.ZERO, 0.25, 30.0, Color(1, 1, 0.85, 0.7))
	for id: int in views:
		var view: TrickDisc = views[id]
		if view.gone == "" and view.progress > 0.02 and view.kind != "stay" and not view.trail.is_empty():
			_emit(DISC.tex("spark"), view.tip_point(), Vector2(randf_range(-45, 45), randf_range(-60, 20)), 0.4,
					randf_range(12, 22), Color.WHITE, 120.0, randf_range(-5, 5))


func _step_ambient(delta: float) -> void:
	if _badge.visible:
		_badge_pop = maxf(0.0, _badge_pop - delta)
		_badge.scale = Vector2.ONE * (1.0 + 0.45 * sin(_badge_pop / 0.35 * PI))
	if not show_mode:
		return
	for i in _lamps.size():
		var pulse := 0.5 + 0.5 * sin(time * 2.2 + i * 0.9)
		if _excited or _finale:
			pulse = 1.0 if (int(time * 6.0) + i) % 2 == 0 else 0.25
		_lamps[i].modulate.a = 0.35 + 0.5 * pulse
		_lamps[i].scale = Vector2.ONE * (34.0 + 14.0 * pulse) / 64.0
	for fly: Dictionary in _flies:
		var node: Sprite2D = fly.node
		node.visible = not reduced
		var phase := float(fly.phase)
		node.position = (fly.base as Vector2) + Vector2(sin(time * 0.7 + phase) * 16.0, cos(time * 0.9 + phase * 1.3) * 12.0)
		var glow := 0.5 + 0.5 * sin(time * 3.0 + phase * 2.0)
		node.scale = Vector2.ONE * (8.0 + 7.0 * glow) / 64.0
		node.modulate = Color(1.0, 0.95, 0.45, 0.25 + 0.65 * glow)
	_dark = move_toward(_dark, 1.0 if run.dark else 0.0, delta * 2.2)
	veil.visible = _dark > 0.01
	if veil.visible:
		(veil.material as ShaderMaterial).set_shader_parameter("amount", _dark)
	for i in _beams.size():
		var beam := _beams[i]
		beam.visible = _finale and not reduced
		if beam.visible:
			var swing := sin(time * 1.6 + i * PI)
			beam.position = Vector2(180.0 + swing * 130.0, 260.0 + extra)
			beam.rotation = swing * 0.35
			beam.modulate.a = 0.28
	if (_excited or _finale) and not reduced:
		_petal_wait -= delta
		if _petal_wait <= 0.0:
			_petal_wait = 0.16
			var left := randf() < 0.5
			_emit(DISC.tex("flower"), Vector2(randf_range(0, 110) if left else randf_range(250, 360), 130.0 + extra),
					Vector2(randf_range(-10, 40) if left else randf_range(-40, 10), randf_range(70, 120)), 2.6, randf_range(18, 28),
					Color.WHITE, 20.0, randf_range(-3, 3))


func _step_particles(delta: float) -> void:
	for p: Dictionary in _particles:
		if float(p.life) <= 0.0:
			continue
		p.life = float(p.life) - delta
		var node: Sprite2D = p.node
		if float(p.life) <= 0.0:
			node.visible = false
			continue
		var velocity: Vector2 = p.v
		if (p.home as Vector2) != Vector2.INF:
			var age := 1.0 - float(p.life) / float(p.max)
			velocity = velocity.lerp(((p.home as Vector2) - node.position) / maxf(0.05, float(p.life)) * 1.6, minf(1.0, age * age * 2.2))
		else:
			velocity.y += float(p.g) * delta
			velocity *= 1.0 - 1.4 * delta
		p.v = velocity
		node.position += velocity * delta
		node.rotation += float(p.spin) * delta
		var color: Color = p.color
		node.modulate.a = color.a * clampf(float(p.life) / float(p.max) * 2.5, 0.0, 1.0)
	for entry: Dictionary in _popups:
		if float(entry.life) <= 0.0:
			continue
		entry.life = float(entry.life) - delta
		var label: Label = entry.node
		var age := 0.9 - float(entry.life)
		label.position = (entry.from as Vector2) + Vector2(0, -34.0 * age)
		label.scale = Vector2.ONE * (1.0 if reduced else 0.6 + 0.4 * minf(1.0, age / 0.12) + 0.2 * maxf(0.0, sin(minf(1.0, age / 0.24) * PI)))
		label.modulate.a = clampf(float(entry.life) * 3.0, 0.0, 1.0)
		if float(entry.life) <= 0.0:
			label.visible = false


func _step_hand() -> void:
	hand.visible = false
	if not hand_wanted:
		return
	for id: int in views:
		var view: TrickDisc = views[id]
		if view.gone != "" or (view.progress > 0.02 and not TrickPlay.TOUCH_KINDS.has(view.kind)):
			continue
		var t := fposmod(time, 1.9)
		hand.visible = true
		if view.trail.is_empty() or view.kind == "stay":
			# Sem trilha: a mãozinha dá toquinhos no alvo (a primeira bolha; a escova, de um lado ao outro).
			var spot := view.position + view.target_point()
			if view.kind == "rub":
				spot += Vector2(sin(time * 4.2) * 52.0, 0)
			hand.position = spot + Vector2(14, 14) + Vector2(0, -10.0 * maxf(0.0, sin(time * 7.0)))
		else:
			hand.position = view.position + view.point_at(clampf((t - 0.25) / 1.25, 0.0, 1.0)) * view.scale
		hand.modulate.a = clampf(t * 5.0, 0.0, 1.0) * clampf((1.9 - t) * 4.0, 0.0, 1.0)
		return
