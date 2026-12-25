class_name SpeakerStrip
extends Control
## Desenho da faixa "o jogo fala" (dentro do `NextStep`): balão, cor e busto de quem fala saindo por cima, plaquinha
## com o nome, frase, contagem e um botão. Só mostra: quem decide o conteúdo é o `NextStep`, por `set_content`.
## Os nós são montados uma vez; o conteúdo só troca quando muda, e várias mudanças no mesmo quadro viram uma troca só.
##
## Conteúdo: {key, tag, tint: [claro, escuro], bust | disc | item (Texture2D), text, fallback, pips (Texture2D), have,
## need, btn: "" | "go" | "claim" | "space" | "next", btn_text, tone: "" | "bad" | "gold", notice: bool}

signal action_pressed(kind: String)
signal height_changed(height: float)

const BASE_HEIGHT := 58.0
const WORDS_X := 109.0
const BUTTON_NAMES := {"go": "StepGo", "claim": "StepClaim", "space": "StepSpace", "next": "VoiceNext"}
const SIZES: Array[int] = [17, 16, 15, 14]
const PIP_SIZES: Array[int] = [15, 14]
const NOTICE_SIZES: Array[int] = [17, 16, 15, 14, 13]
const BALLOON_PAD := 12.0
const BALLOON_MARGIN := 114
const SPARKS := 7

var _anim := HomeAnim.new()
var _holder: Control  # escala o balão em torno do meio
var _balloon: NinePatchRect
var _tint: TextureRect
var _tint_paint := ShaderMaterial.new()
var _gray := ShaderMaterial.new()
var _who: Control
var _bust: Control
var _picture: TextureRect
var _picture_shadow: TextureRect
var _disc: TextureRect
var _disc_face: TextureRect
var _tag: Panel
var _tag_text: Label
var _words: Control
var _line: Label
var _count: Label
var _pips: Array[TextureRect] = []
var _buttons: Dictionary = {}  # tipo → Button
var _sparks: Array[TextureRect] = []

var _content: Dictionary = {}  # o que está desenhado
var _latest: Dictionary = {}
var _applying := false
var _shown := false
var _sway := 0.0
var _height := BASE_HEIGHT


func _init() -> void:
	name = "SpeakerStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(344.0, BASE_HEIGHT)
	pivot_offset = Vector2(52.0, 34.8)
	add_child(_anim)
	_holder = _box(self, Rect2(), "BalloonHolder")
	_balloon = NinePatchRect.new()
	_balloon.name = "StripBalloon"
	_balloon.texture = HomeUi.tex("nova_strip")
	_balloon.patch_margin_left = BALLOON_MARGIN
	_balloon.patch_margin_right = BALLOON_MARGIN
	_balloon.patch_margin_top = BALLOON_MARGIN
	_balloon.patch_margin_bottom = BALLOON_MARGIN
	_balloon.scale = Vector2.ONE / 3.0
	_balloon.position = -Vector2.ONE * BALLOON_PAD
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(_balloon)
	_tint = HomeUi.pic(self, "nova_tint", Rect2(3.0, 3.0, 93.0, 52.0), "StripTint")
	_tint.stretch_mode = TextureRect.STRETCH_SCALE
	_tint_paint.shader = preload("res://assets/shaders/home_tint.gdshader")
	_tint.material = _tint_paint
	_gray.shader = preload("res://assets/shaders/home_gray.gdshader")
	_who = _box(self, Rect2(3.0, -69.0, 112.0, 124.0), "StripWho")
	_who.clip_contents = true
	_bust = _box(_who, Rect2(0.0, 0.0, 112.0, 124.0), "StepBust")
	_bust.pivot_offset = Vector2(50.0, 124.0)
	_picture_shadow = _image(_bust, "StepShadow")
	_picture_shadow.self_modulate = Color(0.27, 0.11, 0.02, 0.3)
	_picture = _image(_bust, "StepPicture")
	_disc = HomeUi.pic(_bust, "nova_disc", Rect2(8.0, 44.0, 80.0, 80.0), "StepDisc")
	_disc_face = _image(_disc, "StepDiscFace")
	_disc_face.position = Vector2(12.0, 10.0)
	_disc_face.size = Vector2(56.0, 56.0)
	_tag = Panel.new()
	_tag.name = "StripTag"
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.add_theme_stylebox_override("panel", _flat(Palette.WOOD_INK, 10))
	_tag.position = Vector2(15.0, 48.0)
	add_child(_tag)
	_tag_text = HomeUi.text(_tag, "", Rect2(0.0, 0.0, 40.0, 19.0), 13, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "StepName")
	_words = _box(self, Rect2(WORDS_X, 3.0, 149.0, 49.0), "StripWords")
	_line = HomeUi.text(_words, "", Rect2(0.0, 0.0, 149.0, 20.0), 17, Palette.WOOD_INK, Palette.WOOD_INK, 0, "StepText")
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_count = HomeUi.text(_words, "", Rect2(0.0, 0.0, 60.0, 18.0), 14, Color(Palette.WOOD_INK, 0.8), Palette.WOOD_INK, 0, "StepCount")
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var row := _box(_words, Rect2(), "StepPips")
	for i in 6:
		var pip := _image(row, "Pip_%d" % i)
		pip.size = Vector2(20.0, 20.0)
		pip.pivot_offset = Vector2(10.0, 10.0)
		_pips.append(pip)
	for kind: String in BUTTON_NAMES:
		_buttons[kind] = _button(kind)


func _box(parent: Control, rect: Rect2, node_name: String) -> Control:
	var result := Control.new()
	result.name = node_name
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	parent.add_child(result)
	return result


func _image(parent: Control, node_name: String) -> TextureRect:
	var result := TextureRect.new()
	result.name = node_name
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result


static func _flat(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	return style


## Botão do protótipo (72×38) num alvo de 72×48: laranja leva a algum lugar, verde pega o prêmio ou diz "Entendi".
func _button(kind: String) -> Button:
	var button := Button.new()
	button.name = BUTTON_NAMES[kind]
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(72.0, 48.0)
	button.pivot_offset = button.size / 2.0
	for style_name: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	var art := HomeUi.pic(button, "nova_strip", Rect2(0.0, 4.0, 72.0, 38.0), "Art")
	var claim := kind in ["claim", "next"]
	art.texture = load(HomeUi.DIR + ("mission_claim.png" if claim else "mission_go.png"))
	art.stretch_mode = TextureRect.STRETCH_SCALE
	HomeUi.text(button, "", Rect2(0.0, 4.0, 72.0, 34.0), 18, Color.WHITE, Color("2f6a08") if claim else Color("8a3f00"), 3, "Caption")
	button.pressed.connect(func() -> void: action_pressed.emit(kind))
	button.visible = false
	Motion.press(button)
	add_child(button)
	return button


func set_width(width: float) -> void:
	if is_equal_approx(width, size.x):
		return
	size.x = width
	if _shown:
		_put(_content)
	else:
		_resize(BASE_HEIGHT)


## O que a faixa deve mostrar. Vazio = nada (quem chama esconde).
func set_content(content: Dictionary) -> void:
	_latest = content
	if not _applying:
		_applying = true
		_apply.call_deferred()


func _apply() -> void:
	_applying = false
	if _latest.is_empty():
		reset()
		return
	var next := _latest
	if not _shown:
		_shown = true
		_put(next)
		if is_visible_in_tree():
			_enter()
		return
	if _anim.busy(&"out"):
		return  # a troca em andamento já vai pegar o conteúdo mais novo
	var same := _signature(next) == _signature(_content)
	if same and int(next.get("have", 0)) == int(_content.get("have", 0)):
		return
	if same:
		var before := int(_content.get("have", 0))
		_put(next)
		if int(next.get("have", 0)) > before and is_visible_in_tree():
			_pop_counted(before)
		return
	if not is_visible_in_tree() or Motion.reduced:
		_put(next)
		return
	_swap(str(next.get("key", "")) != str(_content.get("key", "")))


func _signature(content: Dictionary) -> String:
	var pips: Variant = content.get("pips")
	return str([content.get("key", ""), content.get("text", ""), content.get("btn", ""), content.get("btn_text", ""),
		content.get("need", 0), content.get("tone", ""), "" if pips == null else str((pips as Texture2D).get_rid())])


func _enter() -> void:
	var content := _content
	_anim.run(&"in", 320, func(p: float) -> void:
		position.y = float(HomeAnim.keys([0.0, 0.7, 1.0], [-10.0, 0.0, 0.0], p))
		scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.6, 1.04, 1.0], p))
		modulate.a = float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.0, 1.0], p)))
	_rise(170.0)
	_talk(250.0)
	_tone_effect(content, 200.0)


## Sai para cima (um aviso mostrado sem passo ativo).
func leave(done: Callable) -> void:
	_anim.stop(&"in")
	_anim.run(&"leave", 250, func(p: float) -> void:
		modulate.a = 1.0 - p
		position.y = -16.0 * p, HomeAnim.EASE, 0.0, done)


## A faixa estava fora da tela: se a frase é outra, ela entra já com a nova, em vez de trocar a antiga à vista.
func arriving(next: Dictionary) -> void:
	if _shown and _signature(next) != _signature(_content):
		reset()


func staying() -> void:
	_anim.stop(&"leave")
	if _shown:
		modulate.a = 1.0
		position.y = 0.0


func reset() -> void:
	_shown = false
	_content = {}
	for button: Button in _buttons.values():
		button.visible = false


## Troca: a frase e o botão sobem e somem; quem muda de pessoa se abaixa, o outro sobe.
func _swap(new_speaker: bool) -> void:
	var total := 150.0 if new_speaker else 110.0
	var bases := {}
	for button: Button in _buttons.values():
		bases[button] = button.position.y
	var words_y := _words.position.y
	_anim.run(&"out", total, func(p: float) -> void:
		var fade := HomeAnim.bezier(HomeAnim.EASE_IN, minf(1.0, p * total / 110.0))
		_words.modulate.a = 1.0 - fade
		_words.position.y = words_y - 8.0 * fade
		for button: Button in bases:
			button.modulate.a = 1.0 - fade
			button.position.y = float(bases[button]) - 8.0 * fade
		if new_speaker:
			_bust.position.y = 1.05 * 128.0 * HomeAnim.bezier(HomeAnim.EASE_IN, p), HomeAnim.LINEAR, 0.0, func() -> void:
		if _latest.is_empty():
			return
		var speaker_changed := str(_latest.get("key", "")) != str(_content.get("key", ""))
		_put(_latest)
		if speaker_changed:
			_rise(0.0)
		else:
			_hop()
		_talk(110.0 if speaker_changed else 0.0)
		_anim.run(&"balloon", 220, func(p: float) -> void:
			_holder.scale = HomeAnim.keys([0.0, 0.5, 1.0], [Vector2.ONE, Vector2(1.025, 1.05), Vector2.ONE], p))
		_tone_effect(_content, 0.0))


## Põe o conteúdo nos nós, já no estado final (as animações partem daí).
func _put(content: Dictionary) -> void:
	_content = content
	_words.modulate.a = 1.0
	_bust.position.y = 0.0
	_bust.scale = Vector2.ONE
	_bust.rotation_degrees = 0.0
	_tag.scale = Vector2.ONE
	modulate.a = 1.0
	position = Vector2.ZERO
	scale = Vector2.ONE
	var tone := str(content.get("tone", ""))
	_balloon.texture = HomeUi.tex("nova_strip" + ("" if tone == "" else "_" + tone))
	var tint: Array = content.get("tint", ["#fff3cd", "#ffd57c"])
	_tint_paint.set_shader_parameter("light_color", Color(str(tint[0])))
	_tint_paint.set_shader_parameter("dark_color", Color(str(tint[1])))
	_put_picture(content)
	var tag := str(content.get("tag", ""))
	_tag.visible = tag != ""
	_tag_text.text = tag
	var tag_width := HomeText.width_of(tag, 13) + 18.0
	_tag.size = Vector2(tag_width, 19.0)
	_tag.pivot_offset = _tag.size / 2.0
	_tag_text.size = _tag.size
	_put_words(content)


func _put_picture(content: Dictionary) -> void:
	var bust := content.get("bust") as Texture2D
	var item := content.get("item") as Texture2D
	var disc := content.get("disc") as Texture2D
	_picture.visible = bust != null or item != null
	_picture_shadow.visible = item != null
	_disc.visible = bust == null and item == null and disc != null
	if item != null:
		# Aviso: o ícone grande no lugar do busto (pixel em dobro exato, ilustração suave).
		var px := 64.0 if UiKit.is_pixel(item) else 66.0
		_set_picture(_picture, item, Rect2(47.0 - px / 2.0, 120.0 - px, px, px))
		_set_picture(_picture_shadow, item, Rect2(47.0 - px / 2.0, 123.0 - px, px, px))
	elif bust != null:
		_set_picture(_picture, bust, Rect2(0.0, 5.0, 128.0 * bust.get_width() / bust.get_height(), 128.0))
	elif disc != null:
		_disc_face.texture = disc
		_disc_face.texture_filter = UiKit.filter_for(disc)


func _set_picture(target: TextureRect, texture: Texture2D, rect: Rect2) -> void:
	target.texture = texture
	target.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if UiKit.is_pixel(texture) else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	target.position = rect.position
	target.size = rect.size


func _put_words(content: Dictionary) -> void:
	var notice := bool(content.get("notice", false))
	var btn := str(content.get("btn", ""))
	var width := size.x - WORDS_X - (86.0 if btn != "" else 12.0)
	var need := int(content.get("need", 0))
	var drawn := need >= 2 and need <= 6 and content.get("pips") != null
	var counted := need >= 7
	var sizes: Array[int] = NOTICE_SIZES if notice else SIZES
	var plan := HomeText.fit(_line, str(content.get("text", "")), width, sizes)
	if drawn and int(plan.lines) > 1:
		plan = HomeText.fit(_line, str(content.get("text", "")), width, PIP_SIZES)
	var fallback := str(content.get("fallback", ""))
	if int(plan.lines) > 2 and fallback != "":
		plan = HomeText.fit(_line, fallback, width, PIP_SIZES if drawn else sizes)
	if (drawn or counted) and int(plan.lines) == 2 and HomeText.height_of(2, int(plan.px)) + (16.0 if drawn else 17.0) > 52.0:
		plan = HomeText.fit(_line, str(plan.text).replace("\n", " "), width, [14] as Array[int])
	var lines := int(plan.lines)
	var text_height := HomeText.height_of(lines, int(plan.px))
	var pip := 20.0 if lines == 1 else 15.0
	var extra := pip + 1.0 if drawn else (17.0 if counted else 0.0)
	var total := text_height + extra
	# Texto comprido: o balão cresce para baixo (só quando nem no menor tamanho cabe).
	var height := maxf(BASE_HEIGHT, total + 12.0) if total > 52.0 else BASE_HEIGHT
	_resize(height)
	var top := (height - 9.0 - total) / 2.0
	_words.position = Vector2(WORDS_X, 3.0)
	_words.size = Vector2(width, height - 9.0)
	_line.position = Vector2(0.0, roundf(top))
	_line.size = Vector2(width, ceilf(text_height))
	_count.visible = counted
	if counted:
		_count.text = "%d/%d" % [int(content.get("have", 0)), need]
		_count.position = Vector2(0.0, roundf(top + text_height) - 1.0)
	var row := _pips[0].get_parent() as Control
	row.visible = drawn
	row.position = Vector2(0.0, roundf(top + text_height) + 1.0)
	row.set_meta("have", int(content.get("have", 0)) if drawn else 0)
	row.set_meta("need", need if drawn else 0)
	for i in _pips.size():
		var target := _pips[i]
		target.visible = drawn and i < need
		if not target.visible:
			continue
		_set_picture(target, content.pips, Rect2(i * (pip + 3.0), 0.0, pip, pip))
		target.pivot_offset = Vector2.ONE * pip / 2.0
		target.scale = Vector2.ONE
		target.material = null if i < int(content.get("have", 0)) else _gray
	for kind: String in _buttons:
		var button: Button = _buttons[kind]
		button.visible = kind == btn
		button.position = Vector2(size.x - 81.0, 5.0 + (height - BASE_HEIGHT) / 2.0)
		button.modulate.a = 1.0
		button.scale = Vector2.ONE
		if button.visible:
			var caption := button.get_node("Caption") as Label
			HomeText.fit(caption, str(content.get("btn_text", "")), 64.0, [18, 17, 16, 15, 14] as Array[int], 1)


func _resize(height: float) -> void:
	_height = height
	size.y = height
	_balloon.size = (size + Vector2.ONE * BALLOON_PAD * 2.0) * 3.0
	_holder.size = size
	_holder.pivot_offset = size / 2.0
	_tint.size = Vector2(93.0, height - 6.0)
	_tag.position = Vector2(15.0, 48.0)
	height_changed.emit(height)


func _rise(delay: float) -> void:
	_anim.run(&"bust", 440, func(p: float) -> void:
		_bust.position.y = 128.0 * float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [1.05, -0.06, 0.01, 0.0], p))
		_bust.rotation_degrees = float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [0.0, -3.0, 2.0, -0.9], p))
		_bust.scale = Vector2.ONE
		if p >= 1.0:
			_sway = 0.0, HomeAnim.EASE_OUT, delay)
	_anim.run(&"tag", 240, func(p: float) -> void:
		_tag.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.15, 1.0], p)), HomeAnim.EASE_OUT, delay + 240.0)


## Mesma pessoa, frase nova: um pulinho.
func _hop() -> void:
	_anim.run(&"bust", 300, func(p: float) -> void:
		_bust.position.y = float(HomeAnim.keys([0.0, 0.4, 0.75, 1.0], [0.0, -5.0, 0.0, 0.0], p))
		_bust.scale = HomeAnim.keys([0.0, 0.4, 0.75, 1.0], [Vector2.ONE, Vector2(1.02, 1.03), Vector2(1.02, 0.98), Vector2.ONE], p))


func bounce() -> void:
	if not Motion.reduced:
		_hop()


## Faíscas em volta do busto (passo concluído).
func celebrate() -> void:
	sparks(self, _anim, _sparks, Vector2(50.0, 2.0), 54.0)


func _talk(delay: float) -> void:
	var words_y := 3.0
	_anim.run(&"words", 200, func(p: float) -> void:
		_words.position.y = words_y + 9.0 * (1.0 - p)
		_words.modulate.a = p, HomeAnim.EASE_OUT, delay)
	for i in _pips.size():
		var pip := _pips[i]
		if pip.visible:
			_pop(pip, 1.25, 240.0, delay + 140.0 + i * 55.0)
	for button: Button in _buttons.values():
		if button.visible:
			_pop(button, 1.12, 280.0, delay + 200.0)


## Só a contagem mudou: apenas o desenho novo salta.
func _pop_counted(before: int) -> void:
	for i in range(before, mini(int(_content.get("have", 0)), _pips.size())):
		if _pips[i].visible:
			_pop(_pips[i], 1.25, 240.0, (i - before) * 55.0)
	if _count.visible:
		_count.pivot_offset = Vector2(0.0, _count.size.y / 2.0)
		_pop(_count, 1.25, 240.0, 0.0)


func _pop(target: Control, peak: float, ms: float, delay: float) -> void:
	_anim.run(target, ms, func(p: float) -> void:
		target.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, peak, 1.0], p)), HomeAnim.EASE_OUT, delay)


## Erro treme de leve; conquista solta faíscas.
func _tone_effect(content: Dictionary, delay: float) -> void:
	match str(content.get("tone", "")):
		"bad":
			_anim.run(&"shake", 360, func(p: float) -> void:
				position.x = float(HomeAnim.keys([0.0, 0.2, 0.4, 0.6, 0.8, 1.0], [0.0, -6.0, 5.0, -3.0, 2.0, 0.0], p)), HomeAnim.LINEAR, delay)
		"gold":
			sparks(self, _anim, _sparks, Vector2(50.0, 2.0), 54.0, delay)


## Sete faíscas em roda (protótipo `sparks`): os nós são criados uma vez e reaproveitados.
static func sparks(host: Control, anim: HomeAnim, pool: Array[TextureRect], centre: Vector2, far: float, delay: float = 0.0) -> void:
	if Motion.reduced:
		return
	while pool.size() < SPARKS:
		var spark := TextureRect.new()
		spark.name = "Spark_%d" % pool.size()
		spark.texture = load(HomeUi.DIR + "step_sparkle.png")
		spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spark.size = Vector2(14.0, 14.0)
		spark.pivot_offset = Vector2(7.0, 7.0)
		spark.z_index = 3
		spark.visible = false
		host.add_child(spark)
		pool.append(spark)
	for i in pool.size():
		var spark := pool[i]
		var way := Vector2.from_angle(TAU * i / SPARKS) * far
		anim.run(spark, 650, func(p: float) -> void:
			spark.visible = p > 0.0 and p < 1.0
			spark.position = centre - spark.size / 2.0 + way * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 0.78, 1.0], p))
			spark.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.2, 1.0, 0.0], p)), HomeAnim.EASE_OUT, delay)


## Parte do busto que sobe acima da faixa: o toque nela também vale (coordenadas da faixa).
func bust_rect() -> Rect2:
	return Rect2(3.0, -64.0, 100.0, 64.0) if _shown else Rect2()


## Balanço parado do busto (o ícone de aviso fica quieto).
func _process(delta: float) -> void:
	if not _shown or Motion.reduced or not is_visible_in_tree() or _anim.busy(&"bust") or _anim.busy(&"out") or _content.get("item") != null:
		return
	_sway = fmod(_sway + delta, 4.4)
	var p := _sway / 4.4
	_bust.rotation_degrees = float(HomeAnim.keys([0.0, 0.5, 1.0], [-0.9, 1.1, -0.9], p, HomeAnim.EASE_IN_OUT))
	_bust.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [1.0, 1.008, 1.0], p, HomeAnim.EASE_IN_OUT))
