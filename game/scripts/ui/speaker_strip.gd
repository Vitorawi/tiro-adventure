class_name SpeakerStrip
extends Control
## Desenho da faixa "o jogo fala" (dentro do `NextStep`): balão, cor e busto de quem fala saindo por cima, plaquinha
## com o nome, frase, contagem e um botão. Só mostra: quem decide o conteúdo é o `NextStep`, por `set_content`.
## Os nós são montados uma vez; o conteúdo só troca quando muda, e várias mudanças no mesmo quadro viram uma troca só.
##
## Conteúdo: {key, tag, tint: [claro, escuro], bust | disc | item (Texture2D), text, fallback, pips, have, need,
## btn: "" | "go" | "claim" | "give" | "open" | "help" | "next", btn_text, tone: "" | "bad" | "gold", notice: bool}
## - pips: uma Texture2D (um por unidade até 5; mais que isso o desenho e "3/8") ou [{icon, done}], um por passo;
## - gold: a faixa dourada que espera o toque (many: várias prontas); cheer: a festa na chegada;
## - prizes (de `QuestArt.prizes`): a linha de prêmios na dourada, a plaquinha no pedido comum;
## - picture: o desenho da novidade ou do presente no lugar do busto;
## - tiro: quem fala é o Tiro (cabeça atual; vale também com key "tiro").

signal action_pressed(kind: String)
signal height_changed(height: float)

const BASE_HEIGHT := 58.0
const WORDS_X := 109.0
# Com uma pessoa a frase começa depois do braço dela: o do Feirante vai até 110 e encostava na letra.
const BUST_X := 120.0
# Com desenhos embaixo da frase a faixa cresce e eles se afastam do cotovelo de quem fala e da borda de baixo.
const PRIZE_HEIGHT := 68.0
const PRIZE_X := 120.0
const PIPS_HEIGHT := 64.0
const PIPS_X := 115.0
const BUTTON_NAMES := {"go": "StepGo", "claim": "StepClaim", "give": "StepGive", "open": "StepOpen", "help": "StepHelp", "next": "VoiceNext"}
const GREEN_BUTTONS := ["claim", "give", "open", "next"]
const SIZES: Array[int] = [17, 16, 15, 14]
const NOTICE_SIZES: Array[int] = [17, 16, 15, 14, 13]
const BALLOON_PAD := 12.0
const BALLOON_MARGIN := 114
const SPARKS := 7
const PARTY_SPARKS := 9
const MAX_PIPS := 6
const UNIT_PIPS := 5  # acima disso é o desenho e o número
const MAX_PRIZES := 4
const GOLD_SIZES: Array[int] = [19, 18, 17, 16]
const GOLD_WRAP_SIZES: Array[int] = [16, 15, 14]
const PRIZE_ROW := 24.0
const PLATE := preload("res://assets/sprites/ui/missions/ui_plate_small.png")
const PLATE_ICON := 17.0
const PLATE_PX := 14
const RAYS := preload("res://assets/sprites/ui/missions/rays.png")
const CHEER_TIME := 1.0
const BEAT_TIME := 1.05
const SHINE_TIME := 2.4
const RAYS_TIME := 15.0
const SHINE_CODE := """
shader_type canvas_item;
uniform vec2 area = vec2(338.0, 52.0);
uniform float radius = 18.0;
uniform float center = -60.0;
void fragment() {
	vec2 at = UV * area;
	float x = at.x - center + 0.325 * (at.y - area.y * 0.5);
	float band = clamp(1.0 - abs(x) / 32.0, 0.0, 1.0);
	vec2 q = abs(at - area * 0.5) - area * 0.5 + vec2(radius);
	float inside = clamp(0.5 - (length(max(q, vec2(0.0))) - radius), 0.0, 1.0);
	COLOR = vec4(1.0, 1.0, 1.0, 0.9 * band * inside);
}
"""

const WHO_Y := -69.0
const FEET := 9.0  # quanto do busto (128) fica escondido atrás da borda de baixo da faixa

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
var _side_sparks: Array[TextureRect] = []
var _rays: TextureRect
var _glow: Panel  # o aro claro em volta da dourada
var _shine: ColorRect
var _shine_paint := ShaderMaterial.new()
var _prize_row: Control
var _prize_icons: Array[TextureRect] = []
var _prize_numbers: Array[Label] = []
var _plate: Control
var _plate_art: NinePatchRect
var _plate_icons: Array[TextureRect] = []
var _plate_numbers: Array[Label] = []
var _clock := 0.0  # laços da dourada: pulo, botão, brilho e raios
var _button_gone := false

var _content: Dictionary = {}  # o que está desenhado
var _latest: Dictionary = {}
var _applying := false
var _shown := false
var _unfold := false   # o balão já estava no lugar (era a trilha): só as peças entram
var _landing := false  # quem fala (ou o desenho da novidade) vem voando: o lugar dele espera vazio
var _sway := 0.0
var _height := BASE_HEIGHT
var _words_x := WORDS_X


func _init() -> void:
	name = "SpeakerStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(344.0, BASE_HEIGHT)
	pivot_offset = Vector2(52.0, 34.8)
	add_child(_anim)
	_rays = _image(self, "StripRays")
	_rays.texture = RAYS
	_rays.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rays.position = Vector2(-43.0, -84.0)
	_rays.size = Vector2(206.0, 206.0)
	_rays.pivot_offset = _rays.size / 2.0
	_rays.visible = false
	_holder = _box(self, Rect2(), "BalloonHolder")
	_glow = Panel.new()
	_glow.name = "StripGlow"
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.add_theme_stylebox_override("panel", _flat(Color(1.0, 0.85, 0.36, 0.65), 24))
	_glow.position = -Vector2.ONE * 3.0
	_glow.visible = false
	_holder.add_child(_glow)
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
	var shine := Shader.new()
	shine.code = SHINE_CODE
	_shine_paint.shader = shine
	_shine = ColorRect.new()
	_shine.name = "StripShine"
	_shine.material = _shine_paint
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine.position = Vector2(3.0, 3.0)
	_shine.visible = false
	_holder.add_child(_shine)
	_tint = HomeUi.pic(self, "nova_tint", Rect2(3.0, 3.0, 93.0, 52.0), "StripTint")
	_tint.stretch_mode = TextureRect.STRETCH_SCALE
	_tint_paint.shader = preload("res://assets/shaders/home_tint.gdshader")
	_tint.material = _tint_paint
	_gray.shader = preload("res://assets/shaders/home_gray.gdshader")
	_who = _box(self, Rect2(3.0, WHO_Y, 112.0, 124.0), "StripWho")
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
	for i in MAX_PIPS:
		var pip := _image(row, "Pip_%d" % i)
		pip.size = Vector2(20.0, 20.0)
		pip.pivot_offset = Vector2(10.0, 10.0)
		_pips.append(pip)
	_prize_row = _box(_words, Rect2(), "StepPrizes")
	for i in MAX_PRIZES:
		_prize_icons.append(_image(_prize_row, "Prize_%d" % i))
		_prize_numbers.append(_number(_prize_row, "PrizeCount_%d" % i, 17))
	_plate = _box(self, Rect2(), "StripPrize")
	_plate_art = NinePatchRect.new()
	_plate_art.name = "Art"
	_plate_art.texture = PLATE
	_plate_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for side: String in ["left", "right", "top", "bottom"]:
		_plate_art.set("patch_margin_" + side, 39)  # 3x: margem de 2 + canto de 11
	_plate_art.scale = Vector2.ONE / 3.0
	_plate_art.position = -Vector2.ONE * 2.0
	_plate_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(_plate_art)
	for i in MAX_PRIZES:
		_plate_icons.append(_image(_plate, "PlateIcon_%d" % i))
		_plate_numbers.append(_number(_plate, "PlateCount_%d" % i, PLATE_PX))
	_prize_row.visible = false
	_plate.visible = false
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


func _number(parent: Control, node_name: String, px: int) -> Label:
	var result := HomeUi.text(parent, "", Rect2(0.0, 0.0, 20.0, 20.0), px, Palette.WOOD_INK, Palette.WOOD_INK, 0, node_name)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return result


static func _flat(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	return style


## Botão do protótipo (72×38) num alvo de 72×48: laranja leva a algum lugar ou mostra como, verde pega, dá, abre ou
## diz "Entendi". Na dourada ele cresce (`_put_button`).
func _button(kind: String) -> Button:
	var button := Button.new()
	button.name = BUTTON_NAMES[kind]
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(72.0, 48.0)
	button.pivot_offset = button.size / 2.0
	for style_name: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	var art := HomeUi.pic(button, "nova_strip", Rect2(0.0, 4.0, 72.0, 38.0), "Art")
	var claim := kind in GREEN_BUTTONS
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
	return str([content.get("key", ""), content.get("text", ""), content.get("btn", ""), content.get("btn_text", ""),
		content.get("need", 0), content.get("tone", ""), content.get("tag", ""), content.get("pips"), content.get("prizes"),
		content.get("picture"), content.get("gold", false), content.get("many", false)])


func _enter() -> void:
	var content := _content
	if _unfold:
		_unfold = false
		_rise(0.0)
		_talk(110.0)
		_puff()
		_tone_effect(content, 0.0)
		return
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
	_plate.visible = false
	_rays.visible = false
	_glow.visible = false
	_shine.visible = false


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
		_puff()
		_tone_effect(_content, 0.0))


## O balão respira na troca.
func _puff() -> void:
	_anim.run(&"balloon", 220, func(p: float) -> void:
		_holder.scale = HomeAnim.keys([0.0, 0.5, 1.0], [Vector2.ONE, Vector2(1.025, 1.05), Vector2.ONE], p))


## Põe o conteúdo nos nós, já no estado final (as animações partem daí).
func _put(content: Dictionary) -> void:
	_content = content
	_words.modulate.a = 1.0
	_bust.position.y = 0.0
	_bust.scale = Vector2.ONE
	_bust.rotation_degrees = 0.0
	_tag.scale = Vector2.ONE
	_tag.modulate.a = 1.0
	_plate.modulate.a = 1.0
	_who.visible = not _landing
	_button_gone = false
	modulate.a = 1.0
	position = Vector2.ZERO
	scale = Vector2.ONE
	var tone := str(content.get("tone", ""))
	var gold := _is_gold(content)
	if gold:
		tone = "gold"
	_balloon.texture = HomeUi.tex("nova_strip" + ("" if tone == "" else "_" + tone))
	_tint.visible = not gold
	_rays.visible = gold
	_glow.visible = gold
	_shine.visible = gold and not Motion.reduced
	_shine_paint.set_shader_parameter("center", -60.0)
	var tint: Array = content.get("tint", ["#fff3cd", "#ffd57c"])
	_tint_paint.set_shader_parameter("light_color", Color(str(tint[0])))
	_tint_paint.set_shader_parameter("dark_color", Color(str(tint[1])))
	_put_picture(content)
	_put_tag(str(content.get("tag", "")))
	_put_words(content)
	_put_plate(content)


static func _is_gold(content: Dictionary) -> bool:
	return bool(content.get("gold", false))


static func _is_tiro(content: Dictionary) -> bool:
	return bool(content.get("tiro", false)) or str(content.get("key", "")) == "tiro"


func _put_tag(tag: String) -> void:
	_tag.visible = tag != ""
	_tag_text.text = tag
	var tag_width := HomeText.width_of(tag, 13) + 18.0
	_tag.size = Vector2(tag_width, 19.0)
	_tag.pivot_offset = _tag.size / 2.0
	_tag_text.size = _tag.size


func _put_picture(content: Dictionary) -> void:
	var bust := content.get("bust") as Texture2D
	var item := content.get("item") as Texture2D
	var disc := content.get("disc") as Texture2D
	var picture := content.get("picture") as Texture2D
	var tiro := _is_tiro(content) and item == null and picture == null
	if tiro and bust == null:
		bust = HomeUi.head_texture()
	_picture.visible = bust != null or item != null or picture != null
	_picture_shadow.visible = item != null or picture != null
	_disc.visible = not _picture.visible and disc != null
	if item != null:
		# Aviso: o ícone grande no lugar do busto (pixel em dobro exato, ilustração suave).
		var px := 64.0 if UiKit.is_pixel(item) else 66.0
		_set_picture(_picture, item, Rect2(47.0 - px / 2.0, 120.0 - px, px, px))
		_set_picture(_picture_shadow, item, Rect2(47.0 - px / 2.0, 123.0 - px, px, px))
	elif picture != null:
		_set_picture(_picture, picture, Rect2(10.0, 49.0, 72.0, 72.0))
		_set_picture(_picture_shadow, picture, Rect2(10.0, 52.0, 72.0, 72.0))
	elif tiro:
		# 92 de altura, sem passar da coluna da frase.
		var aspect := float(bust.get_width()) / bust.get_height()
		var wide := minf(92.0 * aspect, 96.0)
		_set_picture(_picture, bust, Rect2(4.0, 138.0 - wide / aspect, wide, wide / aspect))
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


## Os desenhos do pedido: {icons, done} (vazio = nenhum).
func _pip_plan(content: Dictionary) -> Dictionary:
	var pips: Variant = content.get("pips")
	var icons: Array = []
	var done: Array = []
	if pips is Array:
		for step: Dictionary in (pips as Array).slice(0, MAX_PIPS):
			icons.append(step.get("icon"))
			done.append(bool(step.get("done", false)))
	elif pips is Texture2D:
		var need := int(content.get("need", 0))
		var have := int(content.get("have", 0))
		for i in (need if need >= 2 and need <= UNIT_PIPS else (1 if need > UNIT_PIPS else 0)):
			icons.append(pips)
			done.append(i < have or need > UNIT_PIPS)
	return {"icons": icons, "done": done}


func _put_words(content: Dictionary) -> void:
	var notice := bool(content.get("notice", false))
	var gold := _is_gold(content)
	var btn := str(content.get("btn", ""))
	var right := float(content.get("right", 12.0))  # quem põe algo na ponta da faixa pede o espaço
	if gold:
		right = 116.0 if bool(content.get("many", false)) else (101.0 if btn != "" else 16.0)
	elif btn != "":
		right = 86.0
	var prizes: Array = content.get("prizes", []) if gold else []
	var start := BUST_X if content.get("bust") is Texture2D else WORDS_X
	_words_x = start if prizes.is_empty() else PRIZE_X
	var width := size.x - _words_x - right
	var need := int(content.get("need", 0))
	var text := str(content.get("text", ""))
	var fallback := str(content.get("fallback", ""))
	var pips := {"icons": [], "done": []} if gold else _pip_plan(content)
	var drawn: bool = not (pips.icons as Array).is_empty()
	var sizes: Array[int] = NOTICE_SIZES if notice else SIZES
	var plan: Dictionary = {}
	if gold:
		plan = HomeText.fit(_line, text, width, GOLD_SIZES, 1)
		if int(plan.lines) > 1 or HomeText.width_of(str(plan.text), int(plan.px)) > width:
			plan = HomeText.fit(_line, text, width, GOLD_WRAP_SIZES)
	elif drawn:
		# Com desenhos a frase fica numa linha só; se nem mais perto de quem fala ela couber, eles saem.
		drawn = false
		for x: float in [maxf(start, PIPS_X), start - 5.0]:
			_words_x = x
			width = size.x - x - right
			plan = HomeText.fit(_line, text, width, SIZES, 1)
			if int(plan.lines) == 1 and HomeText.width_of(str(plan.text), int(plan.px)) <= width:
				drawn = true
				break
	var counted := need > UNIT_PIPS and not gold and not content.get("pips") is Array
	if not gold and not drawn:
		plan = HomeText.fit(_line, text, width, sizes)
		if int(plan.lines) > 2 and fallback != "":
			plan = HomeText.fit(_line, fallback, width, sizes)
		if counted and int(plan.lines) == 2 and HomeText.height_of(2, int(plan.px)) + 17.0 > 52.0:
			plan = HomeText.fit(_line, str(plan.text).replace("\n", " "), width, [14] as Array[int])
	var lines := int(plan.lines)
	var text_height := HomeText.height_of(lines, int(plan.px))
	var extra := 0.0
	if not prizes.is_empty():
		extra = PRIZE_ROW + 1.0
	elif drawn:
		extra = 21.0
	elif counted:
		extra = 17.0
	var total := text_height + extra
	# Texto comprido: o balão cresce para baixo (só quando nem no menor tamanho cabe).
	var height := maxf(BASE_HEIGHT, total + 12.0) if total > 52.0 else BASE_HEIGHT
	# Três linhas e plaquinha (que entra por baixo): o balão cresce para as duas não se encostarem.
	if lines > 2 and not gold and not (content.get("prizes", []) as Array).is_empty():
		height = maxf(height, total + 20.0)
	if not prizes.is_empty():
		height = maxf(height, PRIZE_HEIGHT)
	elif drawn:
		height = maxf(height, PIPS_HEIGHT)
	_resize(height)
	var top := (height - 9.0 - total) / 2.0
	_words.position = Vector2(_words_x, 3.0)
	_words.size = Vector2(width, height - 9.0)
	_line.position = Vector2(0.0, roundf(top))
	_line.size = Vector2(width, ceilf(text_height))
	var row := _pips[0].get_parent() as Control
	row.visible = drawn
	row.position = Vector2(0.0, roundf(top + text_height))
	var shown: int = (pips.icons as Array).size() if drawn else 0
	row.set_meta("have", int(content.get("have", 0)) if shown > 1 else 0)
	row.set_meta("need", need if shown > 1 else 0)
	for i in _pips.size():
		var target := _pips[i]
		target.visible = i < shown and pips.icons[i] != null
		if not target.visible:
			continue
		_set_picture(target, pips.icons[i], Rect2(i * 23.0, 0.0, 20.0, 20.0))
		target.pivot_offset = Vector2.ONE * 10.0
		target.scale = Vector2.ONE
		target.material = null if pips.done[i] else _gray
	_count.visible = counted
	if counted:
		_count.text = "%d/%d" % [int(content.get("have", 0)), need]
		_count.position = Vector2(23.0, roundf(top + text_height) + 1.0) if drawn else Vector2(0.0, roundf(top + text_height) - 1.0)
		_count.size = Vector2(minf(60.0, width - _count.position.x), 18.0)
	_put_prizes(prizes, Vector2(0.0, roundf(top + text_height) + 1.0), width, bool(content.get("many", false)))
	_put_button(content, height)


## Só o que é moeda, ou mais de um, leva número.
static func _amount(entry: Dictionary) -> String:
	return str(int(entry.amount)) if str(entry.kind) == "coin" or int(entry.amount) > 1 else ""


## A linha de prêmios da dourada; se não couber ao lado do botão, encolhe inteira.
func _put_prizes(prizes: Array, at: Vector2, width: float, many: bool) -> void:
	var shown := mini(prizes.size(), MAX_PRIZES)
	_prize_row.visible = shown > 0
	_prize_row.position = at
	var kinds := shown > 3
	var icon := 18.0 if kinds else (21.0 if many else 23.0)
	var px := 14 if kinds else 17
	var x := 0.0
	for i in MAX_PRIZES:
		_prize_icons[i].visible = i < shown
		_prize_numbers[i].visible = i < shown and _amount(prizes[i]) != ""
		if i >= shown:
			continue
		_set_picture(_prize_icons[i], prizes[i].icon, Rect2(x, (PRIZE_ROW - icon) / 2.0, icon, icon))
		_prize_icons[i].pivot_offset = Vector2.ONE * icon / 2.0
		x += icon + 3.0
		if _prize_numbers[i].visible:
			var label := _prize_numbers[i]
			HomeUi.resize(label, px)
			label.text = _amount(prizes[i])
			var wide := ceilf(HomeText.width_of(label.text, px))
			label.position = Vector2(x, 0.0)
			label.size = Vector2(wide, PRIZE_ROW)
			x += wide + (4.0 if kinds else 7.0)
	_prize_row.size = Vector2(x, PRIZE_ROW)
	_prize_row.scale = Vector2.ONE * minf(1.0, width / maxf(1.0, x - 3.0))


## A plaquinha do que o pedido comum dá, na base da faixa: à esquerda do botão (nada em cima de nada: ali em volta
## estão o Caderninho e os rostos); sem botão, encostada na direita. O que não couber depois da etiqueta fica de fora.
func _put_plate(content: Dictionary) -> void:
	var prizes: Array = [] if _is_gold(content) else content.get("prizes", [])
	var shown := mini(prizes.size(), MAX_PRIZES)
	_plate.visible = shown > 0
	var right := size.x - (89.0 if str(content.get("btn", "")) != "" else 14.0)
	var left := _tag.position.x + _tag.size.x + 6.0 if _tag.visible else _words_x
	while shown > 1 and _lay_plate(prizes, shown) > right - left:
		shown -= 1
	var width := _lay_plate(prizes, shown)
	_plate.size = Vector2(width, 22.0)
	_plate.pivot_offset = _plate.size / 2.0
	_plate.scale = Vector2.ONE
	_plate.position = Vector2(right - width, size.y + 12.0 - 22.0)
	_plate_art.size = Vector2(width + 4.0, 26.0) * 3.0


## Arruma os `shown` primeiros prêmios dentro da plaquinha e devolve a largura dela.
func _lay_plate(prizes: Array, shown: int) -> float:
	var x := 7.0
	for i in MAX_PRIZES:
		_plate_icons[i].visible = i < shown
		_plate_numbers[i].visible = i < shown and _amount(prizes[i]) != ""
		if i >= shown:
			continue
		if i > 0:
			x += 3.0
		_set_picture(_plate_icons[i], prizes[i].icon, Rect2(x, (22.0 - PLATE_ICON) / 2.0, PLATE_ICON, PLATE_ICON))
		x += PLATE_ICON
		if _plate_numbers[i].visible:
			var label := _plate_numbers[i]
			label.text = _amount(prizes[i])
			var wide := ceilf(HomeText.width_of(label.text, PLATE_PX))
			label.position = Vector2(x + 3.0, 0.0)
			label.size = Vector2(wide, 21.0)
			x += wide + 3.0
	return x + 10.0


func _put_button(content: Dictionary, height: float) -> void:
	var btn := str(content.get("btn", ""))
	var gold := _is_gold(content)
	var many := bool(content.get("many", false))
	var wide := (104.0 if many else 89.0) if gold else 72.0
	var art_rect := Rect2(0.0, 1.0, wide, 46.0) if gold else Rect2(0.0, 4.0, wide, 38.0)
	for kind: String in _buttons:
		var button: Button = _buttons[kind]
		button.visible = kind == btn
		button.modulate.a = 1.0
		button.scale = Vector2.ONE
		if not button.visible:
			continue
		button.size = Vector2(wide, 48.0)
		button.pivot_offset = button.size / 2.0
		button.position = Vector2(size.x - wide - (7.0 if gold else 9.0), 5.0 + (height - BASE_HEIGHT) / 2.0)
		var art := button.get_node("Art") as TextureRect
		art.position = art_rect.position
		art.size = art_rect.size
		var caption := button.get_node("Caption") as Label
		var sizes: Array[int] = [18, 17, 16, 15, 14]
		if gold and many:
			sizes = [17, 16, 15, 14]
		elif gold:
			sizes = [19, 18, 17, 16, 15]
		HomeText.fit(caption, str(content.get("btn_text", "")), wide - 8.0, sizes, 1)
		caption.position = art_rect.position
		# Na dourada o texto vai no meio da arte inteira; o pequeno, 2 px acima, como sempre foi.
		caption.size = Vector2(wide, art_rect.size.y - (0.0 if gold else 4.0))


func _resize(height: float) -> void:
	_height = height
	size.y = height
	_balloon.size = (size + Vector2.ONE * BALLOON_PAD * 2.0) * 3.0
	_holder.size = size
	_holder.pivot_offset = size / 2.0
	_tint.size = Vector2(93.0, height - 6.0)
	_glow.size = size + Vector2.ONE * 6.0
	_shine.size = size - Vector2.ONE * 6.0
	_shine_paint.set_shader_parameter("area", _shine.size)
	# Quem fala e a etiqueta acompanham a borda de baixo.
	_who.position.y = WHO_Y + _drop()
	_tag.position = Vector2(15.0, 48.0 + _drop())
	_rays.position.y = -84.0 + _drop()
	height_changed.emit(height)


## Quanto a faixa cresceu para baixo.
func _drop() -> float:
	return _height - BASE_HEIGHT


func _rise(delay: float, ms: float = 440.0) -> void:
	if not _landing:
		_anim.run(&"bust", ms, func(p: float) -> void:
			_bust.position.y = 128.0 * float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [1.05, -0.06, 0.01, 0.0], p))
			_bust.rotation_degrees = float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [0.0, -3.0, 2.0, -0.9], p))
			_bust.scale = Vector2.ONE
			if p >= 1.0:
				_sway = 0.0, HomeAnim.EASE_OUT, delay)
	_anim.run(&"tag", 240, func(p: float) -> void:
		_tag.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.15, 1.0], p)), HomeAnim.EASE_OUT, 290.0 if _landing else delay + 240.0)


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


func _talk_words(delay: float) -> void:
	var words_y := 3.0
	_anim.run(&"words", 200, func(p: float) -> void:
		_words.position.y = words_y + 9.0 * (1.0 - p)
		_words.modulate.a = p, HomeAnim.EASE_OUT, delay)


func _talk(delay: float) -> void:
	_talk_words(delay)
	for i in _pips.size():
		var pip := _pips[i]
		if pip.visible:
			_pop(pip, 1.25, 240.0, delay + 140.0 + i * 55.0)
	for button: Button in _buttons.values():
		if button.visible:
			_pop(button, 1.12, 280.0, delay + 200.0)
	for icon: TextureRect in _prize_icons:
		if _prize_row.visible and icon.visible:
			_pop(icon, 1.25, 240.0, delay + 140.0 + _prize_icons.find(icon) * 55.0)
	if _plate.visible:
		_pop(_plate, 1.12, 280.0, delay + 260.0)


## O desenho que a próxima coisa colhida enche, na tela (`skip` = as que já estão a caminho). Conta comprida ("3/12")
## tem um desenho só.
func _next_pip(skip: int) -> TextureRect:
	if not _shown or _is_gold(_content):
		return null
	var at := 0
	if _content.get("pips") is Array:
		var done: Array = (_content.pips as Array).map(func(step: Dictionary) -> bool: return bool(step.get("done", false)))
		at = done.find(false) if skip == 0 else -1
	elif int(_content.get("need", 0)) <= UNIT_PIPS:
		at = int(_content.get("have", 0)) + skip
	var pip := _pips[at] if at >= 0 and at < _pips.size() else null
	return pip if pip != null and pip.is_visible_in_tree() else null


func next_pip(skip: int = 0) -> Vector2:
	var pip := _next_pip(skip)
	return Vector2.INF if pip == null else pip.get_global_rect().get_center()


## Chegou: o desenho ganha cor e salta.
func fill_pip() -> void:
	for skip in MAX_PIPS:
		var pip := _next_pip(skip)
		if pip == null:
			return
		if pip.material == null and int(_content.get("need", 0)) <= UNIT_PIPS:
			continue
		pip.material = null
		_anim.run(pip, 300, func(p: float) -> void:
			pip.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [1.0, 1.7, 1.0], p)))
		return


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
	if content.get("picture") != null:
		sparks(self, _anim, _sparks, Vector2(49.0, 16.0), 54.0, delay)
	if bool(content.get("cheer", false)):
		cheer()


## Faíscas em roda (protótipo `sparks`): os nós são criados uma vez e reaproveitados.
static func sparks(host: Control, anim: HomeAnim, pool: Array[TextureRect], centre: Vector2, far: float, delay: float = 0.0,
		count: int = SPARKS) -> void:
	if Motion.reduced:
		return
	while pool.size() < count:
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
	for i in count:
		var spark := pool[i]
		var way := Vector2.from_angle(TAU * i / count) * far
		anim.run(spark, 650, func(p: float) -> void:
			spark.visible = p > 0.0 and p < 1.0
			spark.position = centre - spark.size / 2.0 + way * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 0.78, 1.0], p))
			spark.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.2, 1.0, 0.0], p)), HomeAnim.EASE_OUT, delay)


# --- ganchos de quem liga a faixa ao jogo -------------------------------------------

## A festa de "completou": faíscas no busto e perto do botão, o pulo grande, a faixa pulsa e vibra.
func cheer() -> void:
	Haptics.success()
	if Motion.reduced:
		return
	sparks(self, _anim, _sparks, Vector2(54.0, -8.0), 64.0, 0.0, PARTY_SPARKS)
	sparks(self, _anim, _side_sparks, Vector2(size.x - 52.0, 29.0), 44.0)
	joy(720.0)
	_anim.run(&"party", 380, func(p: float) -> void:
		scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.055, 0.99, 1.0], p)))


## O pulo de alegria.
func joy(ms: float = 540.0) -> void:
	_anim.run(&"bust", ms, func(p: float) -> void:
		var at := [0.0, 0.28, 0.54, 0.78, 1.0]
		_bust.position.y = float(HomeAnim.keys(at, [0.0, -15.0, 0.0, -7.0, 0.0], p))
		_bust.rotation_degrees = float(HomeAnim.keys(at, [0.0, -4.0, 0.0, 3.0, 0.0], p))
		_bust.scale = HomeAnim.keys(at, [Vector2.ONE, Vector2.ONE, Vector2(1.04, 0.95), Vector2.ONE, Vector2.ONE], p)
		if p >= 1.0:
			_clock = 0.0, HomeAnim.EASE_OUT)


## O carimbo bateu: a faixa afunda e volta.
func push() -> void:
	_anim.run(&"push", 230, func(p: float) -> void:
		var at := [0.0, 0.25, 0.6, 1.0]
		position.y = float(HomeAnim.keys(at, [0.0, 5.0, -2.0, 0.0], p))
		scale = Vector2.ONE * float(HomeAnim.keys(at, [1.0, 0.985, 1.0, 1.0], p)))


## Quem está na faixa ("lais", "tiro"...); "" em aviso, presente e novidade.
func speaker() -> String:
	var who := str(_content.get("key", ""))
	return who if who == "tiro" or Database.npcs.has(who) else ""


## O busto de quem fala (null: o Tiro, quem só tem rosto, aviso).
func speaker_art() -> Texture2D:
	return null if _is_tiro(_content) or not _shown else _content.get("bust") as Texture2D


## Onde o busto de alguém fica com a faixa parada, na tela: é de lá que ele voa, ou onde pousa.
func person_home(art: Texture2D) -> Rect2:
	return get_global_transform() * Rect2(3.0, -64.0 + _drop(), 128.0 * art.get_width() / art.get_height(), 128.0)


## Onde fica o desenho da novidade.
func picture_home() -> Rect2:
	return get_global_transform() * Rect2(13.0, -20.0 + _drop(), 72.0, 72.0)


## As peças somem e o balão fica: ele vira a trilha, ou a próxima fala entra nele.
func fold() -> void:
	if not _shown:
		return
	var words_y := _words.position.y
	var parts: Array[Control] = [_words, _plate, _tag]
	for button: Button in _buttons.values():
		if button.visible:
			parts.append(button)
	_rays.visible = false
	_anim.run(&"out", 150, func(p: float) -> void:
		var fade := HomeAnim.bezier(HomeAnim.EASE_IN, minf(1.0, p * 150.0 / 110.0))
		for part: Control in parts:
			part.modulate.a = minf(part.modulate.a, 1.0 - fade)
		_words.position.y = words_y - 8.0 * fade
		_bust.position.y = 1.05 * 128.0 * HomeAnim.bezier(HomeAnim.EASE_IN, p), HomeAnim.LINEAR, 0.0, func() -> void:
		var changed := _latest != _content
		reopen()
		if changed:
			set_content(_latest))


## A próxima fala entra no balão que já está aberto.
func reopen() -> void:
	_shown = false
	_unfold = true


## Quem vai falar vem voando: o lugar dele espera vazio até `landed`.
func expect_landing() -> void:
	_landing = true
	if not is_visible_in_tree():
		reopen()


func landed() -> void:
	if not _landing:
		return
	_landing = false
	_anim.stop(&"bust")
	_bust.position.y = 0.0
	_bust.rotation = 0.0
	_bust.scale = Vector2.ONE
	_sway = 1.1  # o meio do balanço: ele pousa reto
	_who.visible = true


func _on_screen(node: Control) -> Rect2:
	return node.get_global_transform() * Rect2(Vector2.ZERO, node.size) if _shown and node.is_visible_in_tree() else Rect2()


func person_rect() -> Rect2:
	return _on_screen(_disc if _disc.visible else _picture)


## "go", "claim", "give"... ("" = sem botão).
func button_kind() -> String:
	return str(_content.get("btn", "")) if _shown else ""


func button_rect() -> Rect2:
	for button: Button in _buttons.values():
		if button.visible:
			return _on_screen(button.get_node("Art") as Control)
	return Rect2()


func prize_rect(index: int) -> Rect2:
	var icons := _prize_icons if _prize_row.visible else _plate_icons
	return _on_screen(icons[index]) if index >= 0 and index < icons.size() else Rect2()


func pip_rect(index: int) -> Rect2:
	return _on_screen(_pips[index]) if index >= 0 and index < _pips.size() else Rect2()


## O botão foi tocado: some (1 → 0,84 → 0,3) até o próximo conteúdo.
func take_button_away() -> void:
	_button_gone = true
	for button: Button in _buttons.values():
		if not button.visible:
			continue
		if Motion.reduced:
			button.visible = false
			continue
		_anim.run(button, 170, func(p: float) -> void:
			button.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [1.0, 0.84, 0.3], p))
			button.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void: button.visible = false)


## Só a frase, no meio da dança ("Obrigada!", "Valeu!"): `right` é o espaço que fica livre à direita.
func say(text: String, right: float) -> void:
	var width := maxf(40.0, size.x - _words_x - right)
	var plan := HomeText.fit(_line, text, width, GOLD_SIZES)
	var height := HomeText.height_of(int(plan.lines), int(plan.px))
	(_pips[0].get_parent() as Control).visible = false
	_prize_row.visible = false
	_count.visible = false
	_words.size.x = width
	_words.modulate.a = 1.0
	_line.position = Vector2(0.0, roundf((_height - 9.0 - height) / 2.0))
	_line.size = Vector2(width, ceilf(height))
	if not Motion.reduced:
		_talk_words(0.0)


## Só a pessoa e a etiqueta trocam (várias esperando). `quick`: o ritmo da fila de carimbos.
func turn_to(content: Dictionary, quick: bool = false) -> void:
	var next := _content.duplicate()
	for field: String in ["key", "tag", "bust", "disc", "picture", "tint", "tiro"]:
		next.erase(field)
		if content.has(field):
			next[field] = content[field]
	_content = next
	_latest = next
	var swap := func() -> void:
		var tint: Array = next.get("tint", ["#fff3cd", "#ffd57c"])
		_tint_paint.set_shader_parameter("light_color", Color(str(tint[0])))
		_tint_paint.set_shader_parameter("dark_color", Color(str(tint[1])))
		_put_picture(next)
		_put_tag(str(next.get("tag", "")))
		_bust.position.y = 0.0
	if Motion.reduced or not is_visible_in_tree():
		swap.call()
		return
	_anim.run(&"bust", 90.0 if quick else 150.0, func(p: float) -> void:
		_bust.position.y = 1.05 * 128.0 * p, HomeAnim.EASE_IN, 0.0, func() -> void:
		swap.call()
		_rise(0.0, 300.0 if quick else 440.0))


## Parte do busto que sobe acima da faixa: o toque nela também vale (coordenadas da faixa).
func bust_rect() -> Rect2:
	return Rect2(3.0, -64.0 + _drop(), 100.0, 64.0 - _drop()) if _shown else Rect2()


## Balanço parado do busto (o ícone de aviso fica quieto). Na dourada: a pessoa pula, o botão pulsa, o brilho
## atravessa e os raios giram.
func _process(delta: float) -> void:
	if not _shown or Motion.reduced or not is_visible_in_tree():
		return
	var gold := _is_gold(_content)
	if gold:
		_clock += delta
		_gold_loop()
	if _anim.busy(&"bust") or _anim.busy(&"out") or _content.get("item") != null:
		return
	if gold:
		var t := fmod(_clock, CHEER_TIME) / CHEER_TIME
		var at := [0.0, 0.25, 0.5, 0.75, 1.0]
		_bust.position.y = float(HomeAnim.keys(at, [0.0, -6.0, 0.0, -4.0, 0.0], t, HomeAnim.EASE_IN_OUT))
		_bust.rotation_degrees = float(HomeAnim.keys(at, [-2.0, 0.6, 2.0, -0.6, -2.0], t, HomeAnim.EASE_IN_OUT))
		_bust.scale = Vector2.ONE
		return
	_sway = fmod(_sway + delta, 4.4)
	var p := _sway / 4.4
	_bust.rotation_degrees = float(HomeAnim.keys([0.0, 0.5, 1.0], [-0.9, 1.1, -0.9], p, HomeAnim.EASE_IN_OUT))
	_bust.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [1.0, 1.008, 1.0], p, HomeAnim.EASE_IN_OUT))


func _gold_loop() -> void:
	_rays.rotation = TAU * fmod(_clock, RAYS_TIME) / RAYS_TIME
	var t := fmod(_clock, SHINE_TIME) / SHINE_TIME
	_shine_paint.set_shader_parameter("center",
		float(HomeAnim.keys([0.0, 0.3, 0.8, 1.0], [-58.0, -58.0, size.x + 78.0, size.x + 78.0], t, HomeAnim.EASE_IN_OUT)))
	for button: Button in _buttons.values():
		if button.visible and not _button_gone and not button.button_pressed and not _anim.busy(button):
			button.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [1.0, 1.07, 1.0],
				fmod(_clock, BEAT_TIME) / BEAT_TIME, HomeAnim.EASE_IN_OUT))
