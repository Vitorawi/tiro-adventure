class_name GrowthCeremony
extends CanvasLayer
## Cerimônia de crescimento "Marca na porta": uma animação curta (~7 s) numa sala aconchegante e, no fim, o cartão v2 com
## antes/depois, a régua e o que abriu. O Tiro da fase anterior vai até o batente, a mão com lápis marca a altura dele, um
## brilho o transforma na fase nova e a mão risca a marca mais alta. Tocar em qualquer lugar pula para o cartão; com
## "Menos animação" vai direto ao cartão. Uma revelação por fase, serializada pela casca; o recibo só é visto ao tocar em
## Que lindo! (nenhuma regra mora aqui: `GameState.acknowledge_growth`).
##
## Nós da cena: `CeremonyScene`, `CeremonyBackdrop`, `CeremonyTitle` (placa), `CeremonyDog`, `CeremonyHand`, `CeremonyTag_old`/`_new`,
## `CeremonyHint`. Nós do cartão: `CeremonyHero`, `BeforeAfter`, `HeightMark`, `HeightPhase`, `CeremonySummary`, `CeremonyOpened`,
## `CeremonyPolaroid_<fase>`, `CloseCeremony`.
signal closed

const DIR := "res://assets/sprites/ui/ceremony/"
const DELIVERY_SECONDS := 0.45
const CONCENTRATION_SECONDS := 1.0
const TRANSFORMATION_SECONDS := 2.5
const MAX_SWITCHES_PER_SECOND := 3.0
const SWITCH_INTERVALS := [0.54, 0.48, 0.42, 0.38, 0.34, 0.34]
const REDUCED_SECONDS := 0.4

# Fundo reduzido (720 de largura = 1088 da fonte): coordenadas da fonte para a imagem do jogo.
const BG_SIZE := Vector2(720, 1556)
const SRC_K := 720.0 / 1088.0
const RULER_LEFT := 856.0     # face da régua na fonte (x)
const RULER_RIGHT := 982.0
const ZOOM_WIDTH := 2.1       # largura da sala na tela (em larguras de tela): a régua fica a ~68% da largura
const RULER_AT := 0.68        # onde a régua cai na tela (fração da largura)
const FEET_AT := 0.74         # altura dos pés do Tiro junto ao batente (fração da altura)
const DOOR_FEET_Y := 1600.0             # pés do Tiro junto ao batente (fonte y)
const DOG_BOX := Vector2(200, 220)
const HEIGHT_OLD := 0.22    # altura do Tiro da fase antiga (fração da altura da tela)
const HEIGHT_NEW := 0.29    # e da fase nova (mais alto: a marca sobe)
const HAND_W := 150.0
const HAND_TIP := Vector2(0.0022, 0.388)  # ponta do lápis como fração do recorte da mão
const TAG_W := 150.0
const INK := Color8(76, 38, 14)

var phase: String = ""
var switching := false
var stage_name := ""
var _before: Dictionary
var _after: Dictionary
var _record: Dictionary
var _scene: Control
var _skip := false
var _card_shown := false
var _mark_progress := 1.0
var _sz := Vector2(360, 780)
var _bg_scale := 1.0
var _bg_pos := Vector2.ZERO
var _dog: Control
var _content_old := Rect2()
var _content_new := Rect2()
var _scale_old := 1.0
var _scale_new := 1.0
var _body: Control
var _before_pose: Control
var _after_pose: Control
var _glow: TextureRect
var _fx: Control
var _marks: Control
var _mark_lines: Array[Dictionary] = []
var _hand: TextureRect
var _plate: Control
var _title_label: Label
var _hint: Label
var _tags: Dictionary = {}
var _particles: Array[Dictionary] = []


func _init() -> void:
	name = "GrowthCeremony"
	layer = 32
	visible = false


func open(id: String) -> void:
	if id == "teething" and WeekTutorial.enrolled():
		WeekTutorial.finish("ceremony")
	if visible: return
	_clear()
	phase = id
	_record = GameState.growth.ceremonies.get(id, {}).duplicate(true)
	if bool(_record.get("seen", true)): return
	var index := GameState.growth.phase_index(id)
	_after = Database.growth.phases[index].duplicate(true)
	_before = Database.growth.phases[maxi(0, index - 1)].duplicate(true)
	_before["coat"] = float(_record.get("before_coat", _before.coat))
	_after["coat"] = float(_record.get("after_coat", _after.coat))
	_skip = false
	_card_shown = false
	show()
	await _play()


func _clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_scene = null
	_mark_lines.clear()
	_particles.clear()
	_tags.clear()


static func pose(def: Dictionary, px: int) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, px + 20)
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var target := UiKit.icon(DogLook.pose_texture(str(def.body)), px * 2)
	target.custom_minimum_size = Vector2.ZERO
	target.size = Vector2(px * 2, px * 2.0 * 216.0 / 256.0)
	target.position = Vector2(-px * 0.5, -px * 9.0 / 64.0)
	if str(def.body) == "puppy":
		var bounds := Rect2(target.texture.get_image().get_used_rect())
		var factor := minf((px-8.0)/bounds.size.x, (px+12.0)/bounds.size.y)
		target.size = target.texture.get_size() * factor
		target.position = (Vector2(px, px+20)-bounds.size*factor)*0.5-bounds.position*factor
	else:
		target.material = DogLook.material()
		(target.material as ShaderMaterial).set_shader_parameter("coat", float(def.coat))
	holder.add_child(target)
	return holder


# --- Geometria da sala -----------------------------------------------------------------------------

## Fundo "cover": escala uniforme, ancorado embaixo, centrado (nunca distorce).
func _geometry() -> void:
	_sz = get_viewport().get_visible_rect().size
	var width := maxf(ZOOM_WIDTH * _sz.x, BG_SIZE.x * _sz.y / BG_SIZE.y)
	_bg_scale = width / BG_SIZE.x
	var ruler_x := (RULER_LEFT + RULER_RIGHT) / 2.0 * SRC_K * _bg_scale
	var x := clampf(RULER_AT * _sz.x - ruler_x, _sz.x - width, 0.0)
	var feet_y := DOOR_FEET_Y * SRC_K * _bg_scale
	var y := clampf(FEET_AT * _sz.y - feet_y, _sz.y - BG_SIZE.y * _bg_scale, 0.0)
	_bg_pos = Vector2(x, y)


## Ponto da fonte (1088×2352) na tela.
func _p(source: Vector2) -> Vector2:
	return _bg_pos + source * SRC_K * _bg_scale


func _backdrop(parent: Control) -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "CeremonyBackdrop"
	bg.texture = load(DIR + "door_bg.webp") as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.position = _bg_pos
	bg.size = BG_SIZE * _bg_scale
	parent.add_child(bg)
	return bg


func _picture(file: String, width: float, node_name: String = "") -> TextureRect:
	var texture := load(DIR + file + ".png") as Texture2D
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(width, width * texture.get_height() / texture.get_width())
	rect.pivot_offset = rect.size / 2.0
	if node_name != "":
		rect.name = node_name
	return rect


# --- A cena ------------------------------------------------------------------------------------------

func _build_scene() -> void:
	_geometry()
	_scene = Control.new()
	_scene.name = "CeremonyScene"
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene.mouse_filter = Control.MOUSE_FILTER_STOP
	_scene.modulate.a = 0.0
	add_child(_scene)
	_scene.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_skip = true)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(black)
	_backdrop(_scene)
	# Marcas de lápis na régua (embaixo do Tiro: ele nunca as cobre).
	_marks = Control.new()
	_marks.name = "CeremonyMarks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	_scene.add_child(_marks)
	# Brilho atrás do Tiro, o Tiro (antes e depois) e os efeitos por cima.
	var rug_feet := Vector2(_sz.x * 0.2, _p(Vector2(0, DOOR_FEET_Y)).y + _sz.y * 0.09)
	_glow = _picture("burst", 420.0, "CeremonyGlow")
	_glow.modulate.a = 0.0
	_scene.add_child(_glow)
	_dog = Control.new()
	_dog.name = "CeremonyDog"
	_dog.size = DOG_BOX
	_dog.pivot_offset = Vector2(DOG_BOX.x / 2.0, DOG_BOX.y)
	_dog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dog.position = rug_feet - _dog.pivot_offset
	_dog.modulate.a = 0.0
	_scene.add_child(_dog)
	_body = Control.new()
	_body.size = DOG_BOX
	_body.pivot_offset = Vector2(DOG_BOX.x / 2.0, DOG_BOX.y)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dog.add_child(_body)
	_before_pose = _figure(_before)
	_after_pose = _figure(_after)
	# O conteúdo visível de cada pose encosta os pés no mesmo ponto (base e centro do corpo do Tiro).
	_content_old = _content(_before_pose)
	_content_new = _content(_after_pose)
	_scale_old = _sz.y * HEIGHT_OLD / _content_old.size.y
	_scale_new = _sz.y * HEIGHT_NEW / _content_new.size.y
	for pair: Array in [[_before_pose, _content_old], [_after_pose, _content_new]]:
		var area: Rect2 = pair[1]
		(pair[0] as Control).position = Vector2(DOG_BOX.x / 2.0, DOG_BOX.y) - Vector2(area.position.x + area.size.x / 2.0, area.end.y)
	_dog.scale = Vector2.ONE * _scale_old * 1.08
	_after_pose.hide()
	_body.add_child(_before_pose)
	_body.add_child(_after_pose)
	_fx = Control.new()
	_fx.name = "CeremonyFx"
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene.add_child(_fx)
	_hand = _picture("hand", HAND_W, "CeremonyHand")
	_hand.position = Vector2(_sz.x + 20.0, 0.0)
	_hand.hide()
	_scene.add_child(_hand)
	_build_plate()
	_hint = Label.new()
	_hint.name = "CeremonyHint"
	_hint.theme = HomeUi.theme(15, CookV2.PLAQUE_TEXT, Color8(92, 48, 18), 3)
	_hint.text = "Toque para continuar"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(_sz.x, 24)
	_hint.position = Vector2(0, _sz.y - 40)
	_hint.modulate.a = 0.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_hint)


## O Tiro inteiro de uma fase (sem o corte de retrato do `pose`): o conteúdo visível mede 200 de altura na caixa de 200×220.
static func _figure(def: Dictionary) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = DOG_BOX
	holder.size = DOG_BOX
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texture := DogLook.pose_texture(str(def.body))
	var picture := UiKit.icon(texture, 32)
	picture.custom_minimum_size = Vector2.ZERO
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	var used := Rect2(image.get_used_rect())
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.size = texture.get_size() * (200.0 / used.size.y)
	picture.position = Vector2.ZERO
	if str(def.body) != "puppy":
		picture.material = DogLook.material()
		(picture.material as ShaderMaterial).set_shader_parameter("coat", float(def.coat))
	holder.add_child(picture)
	return holder


## Retângulo dos pixels visíveis de uma pose, nas coordenadas do `holder` (cortado pela caixa dele).
static func _content(holder: Control) -> Rect2:
	var picture := holder.get_child(0) as TextureRect
	var image := picture.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var used := Rect2(image.get_used_rect())
	var ratio := picture.size / picture.texture.get_size()
	var area := Rect2(picture.position + used.position * ratio, used.size * ratio)
	return area.intersection(Rect2(Vector2.ZERO, holder.custom_minimum_size)) if holder.clip_contents else area


func _build_plate() -> void:
	var width := minf(300.0, _sz.x - 40.0)
	_plate = Control.new()
	_plate.name = "CeremonyPlate"
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.size = Vector2(width, width * 96.0 / 302.0)
	_plate.pivot_offset = _plate.size / 2.0
	_plate.position = Vector2((_sz.x - width) / 2.0, 64.0)
	_scene.add_child(_plate)
	# A placa de madeira das janelas v2 (recorte de cv_frame) com uma folhinha em cada ponta.
	var art := _picture("plaque", width, "Plank")
	_plate.add_child(art)
	var leaf_l := _picture("leaf_1", 30.0, "LeafL")
	leaf_l.position = Vector2(-10, -6)
	leaf_l.rotation = -0.5
	_plate.add_child(leaf_l)
	var leaf_r := _picture("leaf_3", 28.0, "LeafR")
	leaf_r.position = Vector2(width - 20, -6)
	leaf_r.rotation = 0.5
	_plate.add_child(leaf_r)
	_set_title("O Tiro está crescendo…", false)


func _set_title(text: String, pop: bool = true) -> void:
	if is_instance_valid(_title_label):
		_title_label.queue_free()
	var inner := Rect2(24, 8, _plate.size.x - 48, _plate.size.y * 0.66)
	_title_label = CookV2.txt(_plate, text, inner, 24, CookV2.PLAQUE_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 14, 2, CookV2.PLAQUE_OUTLINE, 3, "CeremonyTitle")
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if pop:
		Haptics.tap()
		_plate.scale = Vector2(1.08, 1.08)
		_scene.create_tween().tween_property(_plate, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw_marks() -> void:
	for mark: Dictionary in _mark_lines:
		var progress := float(mark.p)
		if progress <= 0.0: continue
		var right := _p(Vector2(RULER_RIGHT, 0)).x
		var left := _p(Vector2(RULER_LEFT, 0)).x
		var y := float(mark.y)
		var end := lerpf(right, left, progress)
		_marks.draw_line(Vector2(right, y), Vector2(end, y + 1.0), INK, 4.0, true)
		_marks.draw_line(Vector2(right - 2.0, y + 2.0), Vector2(end + 3.0, y + 2.5), Color(INK, 0.45), 2.0, true)


## Pés do Tiro junto ao batente e o x do centro dele para uma escala (a borda direita encosta na régua).
func _door_feet(key: String) -> Vector2:
	var left := _p(Vector2(RULER_LEFT, 0)).x
	var half := (_content_new if key == "new" else _content_old).size.x * (_scale_new if key == "new" else _scale_old) / 2.0
	return Vector2(left - half - 4.0, _p(Vector2(0, DOOR_FEET_Y)).y)


## Altura da marca: o topo da cabeça do Tiro da fase.
func _mark_y(key: String) -> float:
	var height := _sz.y * (HEIGHT_NEW if key == "new" else HEIGHT_OLD)
	return _door_feet(key).y - height


# --- Passos da animação ---------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not _skip and Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _play() -> void:
	if Motion.reduced:
		stage_name = "card"
		show_card()
		return
	_build_scene()
	var steps: Array[Callable] = [_step_intro, _step_walk, _step_mark_old, _step_grow, _step_mark_new, _step_hold]
	for step: Callable in steps:
		if _skip or not is_instance_valid(_scene): break
		await step.call()
	stage_name = "card"
	show_card()


func _step_intro() -> void:
	stage_name = "intro"
	var tween := _scene.create_tween().set_parallel()
	tween.tween_property(_scene, "modulate:a", 1.0, 0.45)
	tween.tween_property(_dog, "modulate:a", 1.0, 0.7).set_delay(0.25)
	_plate.position.y = -20.0
	tween.tween_property(_plate, "position:y", 48.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var breathe := _body.create_tween().set_loops()
	breathe.tween_property(_body, "scale", Vector2(1.0, 1.03), 0.6).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(_body, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	var hint := _scene.create_tween()
	hint.tween_property(_hint, "modulate:a", 0.85, 0.6).set_delay(1.2)
	await _wait(0.7)
	# Entregas já consumidas: só a memória visual voa; não há segunda transação.
	var shown := 0
	for item: String in _record.get("delivered", {}):
		if shown >= 3 or _skip: break
		shown += 1
		Haptics.tap()
		var icon := UiKit.icon(Database.item_icon(item), 40)
		_scene.add_child(icon)
		icon.position = _sz * Vector2(0.15, 0.7)
		var fly := _scene.create_tween().set_parallel()
		fly.tween_property(icon, "position", _dog.position + Vector2(DOG_BOX.x * 0.3, 60.0), DELIVERY_SECONDS)
		fly.tween_property(icon, "modulate:a", 0.0, DELIVERY_SECONDS)
		await _wait(DELIVERY_SECONDS)
		icon.queue_free()


## O Tiro anda (pulinhos) do tapete até o batente e se encosta na régua.
func _step_walk() -> void:
	stage_name = "walk"
	var feet := _door_feet("old")
	var move := _scene.create_tween().set_parallel()
	move.tween_property(_dog, "position", feet - _dog.pivot_offset, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_property(_dog, "scale", Vector2.ONE * _scale_old, 1.1)
	var hop := _scene.create_tween()
	for i in 4:
		hop.tween_property(_body, "position:y", -16.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		hop.tween_property(_body, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		hop.tween_callback(Haptics.tap)
	var wobble := _scene.create_tween()
	wobble.tween_property(_dog, "rotation", 0.06, 0.28)
	wobble.tween_property(_dog, "rotation", -0.04, 0.28)
	wobble.tween_property(_dog, "rotation", 0.05, 0.28)
	wobble.tween_property(_dog, "rotation", 0.0, 0.28)
	await _wait(1.1)
	_floating("heart_small", _dog.position + _dog.pivot_offset + Vector2(_content_old.size.x * 0.45 * _scale_old, -_sz.y * HEIGHT_OLD), 28.0)


func _step_mark_old() -> void:
	stage_name = "mark_old"
	await _mark("old", str(_before.name))


func _step_mark_new() -> void:
	stage_name = "mark_new"
	_set_title("Cresceu!")
	await _mark("new", str(_after.name))


## A mão entra pela direita e risca a marca na altura da cabeça; a etiqueta com a patinha aparece ao lado.
func _mark(key: String, label: String) -> void:
	var y := _mark_y(key)
	var right := _p(Vector2(RULER_RIGHT, 0)).x
	var left := _p(Vector2(RULER_LEFT, 0)).x
	var tip_offset := Vector2(HAND_TIP.x * _hand.size.x, HAND_TIP.y * _hand.size.y)
	var line := {"y": y, "p": 0.0}
	_mark_lines.append(line)
	_hand.show()
	_hand.position = Vector2(_sz.x + 10.0, y - tip_offset.y)
	var enter := _scene.create_tween()
	enter.tween_property(_hand, "position", Vector2(right + 6.0, y - tip_offset.y), 0.3).set_trans(Tween.TRANS_SINE)
	await _wait(0.3)
	var draw := _scene.create_tween()
	draw.tween_method(func(value: float) -> void:
		line["p"] = value
		_hand.position = Vector2(lerpf(right + 6.0, left, value), y - tip_offset.y + sin(value * 18.0) * 1.5)
		_marks.queue_redraw(), 0.0, 1.0, 0.4)
	Haptics.tap()
	await _wait(0.4)
	_place_tag(key, label, y)
	Haptics.success()
	var leave := _scene.create_tween()
	leave.tween_property(_hand, "position:x", _sz.x + 10.0, 0.3).set_delay(0.15)
	await _wait(0.4)
	_hand.hide()


func _place_tag(key: String, label: String, mark_y: float) -> void:
	var tag := _picture("tag", TAG_W, "CeremonyTag_" + key)
	var left := _p(Vector2(RULER_LEFT, 0)).x
	tag.position = Vector2(left - TAG_W - 4.0, mark_y - tag.size.y - 4.0)
	CookV2.txt(tag, label, Rect2(26, 6, TAG_W - 46, tag.size.y - 14), 15, Palette.WOOD_INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "CeremonyTagText")
	var paw := _picture("paw", 22.0, "CeremonyPaw")
	paw.position = tag.position + Vector2(-26.0, tag.size.y / 2.0 - 10.0)
	_scene.add_child(tag)
	_scene.add_child(paw)
	_tags[key] = tag
	_tags[key + "_paw"] = paw
	for node: Control in [tag, paw]:
		node.scale = Vector2.ZERO
		_scene.create_tween().tween_property(node, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Brilho: luz dourada atrás do Tiro, folhas/corações/estrelas em espiral e a troca para a fase nova.
func _step_grow() -> void:
	stage_name = "glow"
	_set_title("Ele está crescendo!")
	Haptics.big()
	for node: Control in [_tags.get("old"), _tags.get("old_paw")]:
		if is_instance_valid(node):
			_scene.create_tween().tween_property(node, "modulate:a", 0.0, 0.4)
	var center := _dog.position + _dog.pivot_offset - Vector2(0, _content_old.size.y * 0.5 * _dog.scale.y)
	_glow.position = center - _glow.size / 2.0
	_glow.scale = Vector2(0.4, 0.4)
	var light := _scene.create_tween().set_parallel()
	light.tween_property(_glow, "modulate:a", 0.95, 0.5)
	light.tween_property(_glow, "scale", Vector2(1.5, 1.5), TRANSFORMATION_SECONDS)
	light.tween_property(_glow, "rotation", 0.8, TRANSFORMATION_SECONDS)
	_spawn_particles(center)
	var swirl := _scene.create_tween()
	swirl.tween_method(_swirl.bind(center), 0.0, 1.0, TRANSFORMATION_SECONDS)
	# Troca com silhuetas brancas alternando (no máximo 3 por segundo).
	var white := Shader.new()
	white.code = "shader_type canvas_item; void fragment(){vec4 c=texture(TEXTURE,UV); COLOR=vec4(1.0,0.96,0.78,c.a);}"
	for holder: Control in [_before_pose, _after_pose]:
		var mat := ShaderMaterial.new()
		mat.shader = white
		(holder.get_child(0) as TextureRect).material = mat
	switching = true
	var show_before := true
	for interval: float in SWITCH_INTERVALS:
		await _wait(interval)
		if _skip: break
		show_before = not show_before
		_before_pose.visible = show_before
		_after_pose.visible = not show_before
	switching = false
	# Resultado: a fase nova em cores, com um pulinho de escala e o Tiro cresce até o tamanho novo.
	_before_pose.hide()
	_after_pose.show()
	(_before_pose.get_child(0) as TextureRect).material = null
	(_after_pose.get_child(0) as TextureRect).material = _color_material(_after)
	var feet := _door_feet("new")
	var pop := _scene.create_tween()
	pop.tween_property(_dog, "scale", Vector2.ONE * _scale_new * 1.12, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_dog, "scale", Vector2.ONE * _scale_new, 0.25)
	_scene.create_tween().tween_property(_dog, "position", feet - _dog.pivot_offset, 0.4)
	var fade := _scene.create_tween()
	fade.tween_property(_glow, "modulate:a", 0.0, 0.6)
	Haptics.success()
	await _wait(0.3)


func _color_material(def: Dictionary) -> Material:
	if str(def.body) == "puppy":
		return null
	var material := DogLook.material()
	material.set_shader_parameter("coat", float(def.coat))
	return material


func _step_hold() -> void:
	stage_name = "hold"
	await _wait(0.3)


# --- Folhas, corações e estrelas em espiral -----------------------------------------------------------

func _spawn_particles(center: Vector2) -> void:
	var kinds := [["leaf_1", 38.0], ["leaf_2", 36.0], ["leaf_3", 34.0], ["heart_big", 40.0], ["heart_small", 28.0],
		["spark_big", 40.0], ["spark_small", 28.0]]
	for i in 16:
		var kind: Array = kinds[i % kinds.size()]
		var node := _picture(str(kind[0]), float(kind[1]))
		node.modulate.a = 0.0
		_fx.add_child(node)
		_particles.append({"node": node, "angle": TAU * i / 16.0, "speed": 3.2 + 0.25 * (i % 4), "from": 30.0 + (i % 3) * 14.0,
			"to": 105.0 + (i % 5) * 18.0, "lift": 40.0 + (i % 4) * 22.0, "spin": (i % 2) * 2.0 - 1.0})


func _swirl(t: float, center: Vector2) -> void:
	for p: Dictionary in _particles:
		var node: TextureRect = p.node
		if not is_instance_valid(node): continue
		var radius := lerpf(float(p["from"]), float(p["to"]), t) * (0.6 + 0.4 * _sz.y / 780.0)
		var angle := float(p["angle"]) + t * float(p["speed"])
		node.position = center + Vector2(cos(angle) * radius, sin(angle) * radius * 0.55 - t * float(p["lift"])) - node.size / 2.0
		node.rotation = float(p["spin"]) * t * 4.0
		node.modulate.a = clampf(minf(t * 6.0, (1.0 - t) * 4.0), 0.0, 1.0)
		node.scale = Vector2.ONE * (0.6 + 0.6 * sin(t * PI))


func _floating(file: String, from: Vector2, width: float) -> void:
	var node := _picture(file, width)
	node.position = from
	_fx.add_child(node)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "position:y", from.y - 50.0, 0.9)
	tween.tween_property(node, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(node.queue_free)


# --- O cartão final ------------------------------------------------------------------------------------

## Uma foto instantânea com o Tiro de uma fase (moldura creme levemente inclinada).
func _photo(def: Dictionary, px: int, tilt: float) -> Control:
	var frame := PanelContainer.new()
	frame.name = "CeremonyPolaroid_" + str(def.id)
	var style := StyleBoxFlat.new()
	style.bg_color = Color8(255, 247, 232)
	style.set_corner_radius_all(4)
	style.border_color = Color8(214, 168, 112)
	style.set_border_width_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 4
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 3
	frame.add_theme_stylebox_override("panel", style)
	var column := UiKit.vbox(2)
	column.add_child(pose(def, px))
	var label := UiKit.label(str(def.name), &"SmallLabel")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	frame.add_child(column)
	frame.resized.connect(func() -> void:
		frame.pivot_offset = frame.size / 2.0)
	frame.rotation = tilt
	return frame


func show_card() -> void:
	if _card_shown: return
	_card_shown = true
	var hero := Control.new()
	hero.name = "CeremonyHero"
	hero.custom_minimum_size = Vector2(300, 176)
	hero.clip_contents = true
	var rays := UiKit.icon(load(ModalCard.RAYS_PATH), 256)
	rays.name = "Rays"
	rays.position = Vector2(0, -40)
	rays.modulate.a = 0.25
	hero.add_child(rays)
	var pair := UiKit.hbox(6)
	pair.name = "BeforeAfter"
	pair.alignment = BoxContainer.ALIGNMENT_CENTER
	pair.position = Vector2(0, 0)
	pair.size = Vector2(190, 176)
	hero.add_child(pair)
	var looks := [_after] if phase == "puppy" else [_before, _after]
	var tilts := [-0.05, 0.04]
	for i in looks.size():
		var def: Dictionary = looks[i]
		pair.add_child(_photo(def, 94 if looks.size() == 1 else 76, 0.0 if looks.size() == 1 else tilts[i]))
	var ruler := _vertical_ruler()
	if looks.size() == 1:  # uma foto só: a régua chega perto e o nome da fase cabe inteiro
		pair.size.x = 150
		ruler.position.x = 152
	hero.add_child(ruler)
	var card := ModalCard.open(self, {"title": "Cresceu!", "ribbon": Palette.HONEY,
		"hero": hero, "confetti": not Motion.reduced, "haptic": "big"})
	_confetti_behind(card)
	# A sala da cerimônia continua atrás do fundo escurecido.
	if _bg_scale > 0.0:
		_geometry()
		var bg := _backdrop(card)
		card.move_child(bg, 0)
	_add_unlocks(card)
	card.add_text(str(_after.age) + " · " + str(_after.weight), &"SmallLabel")
	card.add_text(str(_after.facts[0]), &"SmallLabel")
	_add_summary(card)
	card.add_primary("Que lindo!", _close).name = "CloseCeremony"


## Mini régua vertical (`HeightMark`) ao lado das fotos: a marca antiga e a nova (que cresce), cada uma com o nome da fase.
func _vertical_ruler() -> Control:
	var ruler := Control.new()
	ruler.name = "HeightMark"
	ruler.position = Vector2(194, 4)
	ruler.size = Vector2(106, 168)
	ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var index := GameState.growth.phase_index(phase)
	var last := float(maxi(1, Database.growth.phases.size() - 1))
	var base := 160.0
	var span := 140.0
	var old_y := base - float(maxi(0, index - 1)) / last * span
	var new_y := base - float(index) / last * span
	_mark_progress = 1.0 if Motion.reduced else 0.0
	ruler.draw.connect(func() -> void:
		var bar := Rect2(8, 2, 22, 164)
		ruler.draw_rect(bar, Color8(244, 222, 176))
		ruler.draw_rect(bar, Color8(190, 140, 80), false, 2.0)
		for i in 14:
			var y := 160.0 - i * 11.0
			ruler.draw_line(Vector2(8, y), Vector2(20 if i % 5 == 0 else 15, y), Palette.INK_SOFT, 1.5)
		ruler.draw_line(Vector2(8, old_y), Vector2(34, old_y), Color(Palette.INK_SOFT, 0.8), 3)
		ruler.draw_line(Vector2(8, new_y), Vector2(8.0 + 26.0 * _mark_progress, new_y), Palette.HONEY_INK, 4))
	var old_label := UiKit.short_label(str(_before.name), &"SmallLabel", Palette.INK_SOFT)
	old_label.name = "HeightOld"
	old_label.position = Vector2(38, old_y - 9.0)
	ruler.add_child(old_label)
	var phase_label := UiKit.short_label(str(_after.name), &"SmallLabel", Palette.HONEY_INK)
	phase_label.name = "HeightPhase"
	phase_label.position = Vector2(38, new_y - 9.0)
	ruler.add_child(phase_label)
	if not Motion.reduced:
		ruler.create_tween().tween_method(func(value: float) -> void:
			_mark_progress = value
			ruler.queue_redraw(), 0.0, 1.0, Motion.SLIDE)
	return ruler


## O confete sai de trás da janela: só aparece pelas bordas e nunca cobre os rostos das fotos.
func _confetti_behind(card: ModalCard) -> void:
	for i in 4:
		await get_tree().process_frame
		if not is_instance_valid(card): return
		if is_instance_valid(card.confetti):
			card.move_child(card.confetti, card.panel.get_index())
			return


## Resumo da fase (congelado ao crescer) e o que abriu: só as linhas com número maior que zero.
func _add_summary(card: Variant) -> void:
	var summary: Dictionary = _record.get("summary", {})
	var lines: Array[String] = []
	for def: Dictionary in Database.growth.get("week_summary", []):
		var value := int(summary.get(str(def.id), 0))
		if value > 0:
			lines.append(str(def.get("text_one", def.text)) if value == 1 and def.has("text_one") else str(def.text) % value)
	if not lines.is_empty():
		var recap: Control = card.add_text("A fase em resumo: " + " · ".join(lines), &"SmallLabel")
		recap.name = "CeremonySummary"


func _add_unlocks(card: Variant) -> void:
	var unlocked: Array = _after.get("unlocks_text", [])
	if not unlocked.is_empty():
		var opened: Control = card.add_text("Abriu: " + " · ".join(PackedStringArray(unlocked)), &"SmallLabel")
		opened.name = "CeremonyOpened"


func _close() -> void:
	GameState.acknowledge_growth(phase)
	hide()
	_clear()
	closed.emit()
