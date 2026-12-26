class_name BagCell
extends Button
## Uma coisa na prateleira: o desenho em pé, a sombra, quantas tem, o nome escrito na madeira, a estrela de novidade e o rosto
## de quem pediu. O toque é da tela (`BagPage`), que decide se foi toque ou arrasto; `pressed` fica para teclado e testes.

const W := 104.0
const ART_W := 90.0
const NAME_SIDE := 5.0
const COUNT_H := 25.0
const NAMES: Array[int] = [14, 13, 12, 11]

static var _shade: GradientTexture2D
static var _shine: GradientTexture2D

var id := ""
var art_h := 90.0
var swing := Control.new()  # desenho e sombra: balança com a velocidade da estante
var picture := TextureRect.new()
var lean := 1.0
var _jump := Control.new()
var _shadow := TextureRect.new()
var _glow: TextureRect
var _name: Label
var _count: Panel
var _number: Label
var _star: Control
var _face: Panel
var _shown := -1


static func make(item: String, skin: Dictionary, height: float, above: float) -> BagCell:
	var cell := BagCell.new()
	cell.id = item
	cell.name = "Item_" + item
	cell.art_h = height
	cell._build(skin, above)
	return cell


## Nome em até duas linhas na madeira: se nem a menor letra couber, corta no fim com "…" (o nome inteiro está no balão).
func _fit_name(full: String, width: float) -> Dictionary:
	var plan := HomeText.fit(_name, full, width, NAMES, 2)
	var words := full.split(" ")
	while int(plan.lines) > 2 and words.size() > 1:
		words.remove_at(words.size() - 1)
		while words.size() > 1 and words[words.size() - 1] in ["e", "de", "com"]:
			words.remove_at(words.size() - 1)
		plan = HomeText.fit(_name, " ".join(words).trim_suffix(",") + "…", width, NAMES, 2)
	return plan


## Mancha macia (sombra no chão ou brilho atrás), uma textura só para todas.
static func blot(shine: bool) -> GradientTexture2D:
	if (_shine if shine else _shade) == null:
		var ramp := Gradient.new()
		var tone := Color(1.0, 0.86, 0.35) if shine else Color(0.19, 0.08, 0.02)
		ramp.set_color(0, Color(tone, 0.95 if shine else 0.5))
		ramp.set_color(1, Color(tone, 0.0))
		var made := GradientTexture2D.new()
		made.gradient = ramp
		made.fill = GradientTexture2D.FILL_RADIAL
		made.fill_from = Vector2(0.5, 0.5)
		made.fill_to = Vector2(1.0, 0.5)
		made.width = 64
		made.height = 64
		if shine:
			_shine = made
		else:
			_shade = made
	return _shine if shine else _shade


func _build(skin: Dictionary, above: float) -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_text = Database.item_name(id)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	custom_minimum_size = Vector2(W, art_h + float(skin.h) - float(skin.foot))
	size = custom_minimum_size
	lean = 0.7 + float(absi(id.hash()) % 60) / 100.0
	swing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swing.size = Vector2(W, art_h)
	swing.pivot_offset = Vector2(W / 2.0, art_h)
	add_child(swing)
	_jump.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jump.size = swing.size
	_jump.pivot_offset = swing.pivot_offset
	var texture := BagModel.picture(id)
	var shown := BagModel.fit(texture, Vector2(ART_W, art_h))
	var wide := minf(92.0, shown.x * 0.94)
	MissionBalloon._picture(_shadow, swing, "Shadow")
	_shadow.texture = blot(false)
	_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_shadow.position = Vector2((W - wide) / 2.0, art_h - 6.0)
	_shadow.size = Vector2(wide, 11.0)
	swing.add_child(_jump)
	MissionBalloon._picture(picture, _jump, "Picture")
	picture.texture = texture
	picture.texture_filter = UiKit.filter_for(texture)
	picture.size = shown
	picture.position = Vector2((W - shown.x) / 2.0, art_h - shown.y)
	var ink: Color = skin.ink
	var edge: Color = skin.edge
	_name = HomeUi.text(self, "", Rect2(NAME_SIDE, art_h - float(skin.foot) + float(skin.name_y), W - NAME_SIDE * 2.0, float(skin.name_h)),
		14, ink, edge, 3 if edge.a > 0.0 else 0, "ItemName")
	var box := Rect2(_name.position, _name.size)
	var plan := _fit_name(Database.item_name(id), box.size.x)
	# Em duas linhas, letra menor: as duas ficam dentro da madeira.
	_name.theme = HomeUi.theme(mini(12, int(plan.px)) if int(plan.lines) > 1 else int(plan.px), ink, edge, 3 if edge.a > 0.0 else 0)
	_name.position = box.position
	_name.size = box.size
	_name.add_theme_constant_override("line_spacing", -5)
	var badge := UiKit.surface(Palette.WOOD_INK, 13)
	badge.border_color = Palette.WOOD_CREAM
	badge.set_border_width_all(2)
	_count = Panel.new()
	_count.name = "QuantityPill"
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count.add_theme_stylebox_override("panel", badge)
	add_child(_count)
	_number = HomeUi.text(_count, "", Rect2(), 15, Color("ffd668"), Palette.WOOD_INK, 0, "Quantity")
	set_meta("above", above)
	recount()


## Quantas tem agora (uma só não precisa de número). Devolve true se mudou.
func recount() -> bool:
	var now := GameState.inventory.count(id)
	if now == _shown:
		return false
	_shown = now
	_count.visible = now > 1
	_number.text = str(now)
	var width := maxf(COUNT_H, ceilf(HomeText.width_of(_number.text, 15)) + 14.0)
	_count.size = Vector2(width, COUNT_H)
	_count.position = Vector2(W - 5.0 - width, art_h - 19.0)
	_count.pivot_offset = _count.size / 2.0
	_number.size = _count.size
	return true


func set_fresh(on: bool) -> void:
	if on and _star == null:
		_star = Marks.novelty(30.0)
		add_child(_star)
		_star.position = Vector2(9.0, art_h - float(get_meta("above")) + 1.0)
		_star.pivot_offset = _star.size / 2.0
	elif not on and _star != null:
		_star.queue_free()
		_star = null


## O rosto de quem pediu e o brilho atrás da coisa.
func set_asked(npc: String) -> void:
	if npc == "":
		for node: Node in [_face, _glow]:
			if node != null:
				node.queue_free()
		_face = null
		_glow = null
		return
	if _face != null:
		return
	_glow = MissionBalloon._picture(TextureRect.new(), swing, "Glow")
	swing.move_child(_glow, 0)
	_glow.texture = blot(true)
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.position = Vector2(4.0, -6.0)
	_glow.size = Vector2(W - 8.0, art_h + 10.0)
	var ring := UiKit.surface(Color("dcebad"), 17)
	ring.border_color = Palette.WOOD_INK
	ring.set_border_width_all(2)
	ring.shadow_color = Color("ffd23f")
	ring.shadow_size = 3
	_face = Panel.new()
	_face.name = "AskedBy"
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_theme_stylebox_override("panel", ring)
	_face.size = Vector2(34.0, 34.0)
	_face.pivot_offset = _face.size / 2.0
	_face.position = Vector2(6.0, art_h - float(get_meta("above")))
	add_child(_face)
	var art := MissionBalloon._picture(TextureRect.new(), _face, "Face")
	art.texture = BagModel.face(npc)
	art.position = Vector2(2.0, 1.0)
	art.size = Vector2(30.0, 30.0)


## O chão do desenho, na tela, e quanto ele mede: de onde a coisa salta para a frente.
func foot() -> Vector2:
	return picture.get_global_rect().get_center() * Vector2(1.0, 0.0) + Vector2(0.0, picture.get_global_rect().end.y)


func art_width() -> float:
	return picture.size.x


func parts() -> Array[Control]:
	var result: Array[Control] = []
	for node: Control in [_count, _star, _face]:
		if node != null and (node != _count or _count.visible):
			result.append(node)
	return result


## A coisa saiu do lugar (está na frente, no balão): fica só o nome.
func set_away(on: bool) -> void:
	swing.visible = not on
	for node: Control in [_star, _face]:
		if node != null:
			node.visible = not on
	_count.visible = not on and _shown > 1


# --- Movimento (as contas são do protótipo) --------------------------------------------------------------------

func fall(anim: HomeAnim, delay: float) -> void:
	anim.run(swing, 430.0, func(p: float) -> void:
		var at := [0.0, 0.5, 0.64, 0.82, 1.0]
		swing.position.y = float(HomeAnim.keys([0.0, 0.5, 1.0], [-62.0, 0.0, 0.0], p, HomeAnim.EASE_IN))
		swing.scale = HomeAnim.keys(at, [Vector2(0.96, 1.06), Vector2.ONE, Vector2(1.14, 0.84), Vector2(0.95, 1.06), Vector2.ONE], p)
		swing.modulate.a = minf(1.0, p / 0.3), HomeAnim.LINEAR, delay)
	anim.run(_name, 160.0, func(p: float) -> void: _name.modulate.a = p, HomeAnim.EASE, delay + 120.0)
	for node: Control in parts():
		anim.run(node, 260.0, func(p: float) -> void:
			if is_instance_valid(node):
				node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.25, 1.0], p)), HomeAnim.EASE_OUT, delay + 250.0)


func jelly(anim: HomeAnim, ms: float = 400.0) -> void:
	anim.run(_jump, ms, func(p: float) -> void: _jump.scale = squash(p), HomeAnim.EASE_OUT)


static func squash(p: float) -> Vector2:
	return HomeAnim.keys([0.0, 0.22, 0.48, 0.74, 1.0], [Vector2.ONE, Vector2(1.18, 0.8), Vector2(0.88, 1.14), Vector2(1.05, 0.95), Vector2.ONE], p)


## De vez em quando uma coisa dá um pulinho.
func hop(anim: HomeAnim) -> void:
	anim.run(_jump, 560.0, func(p: float) -> void:
		var at := [0.0, 0.18, 0.45, 0.72, 1.0]
		_jump.position.y = float(HomeAnim.keys(at, [0.0, 0.0, -13.0, 0.0, 0.0], p))
		_jump.scale = HomeAnim.keys(at, [Vector2.ONE, Vector2(1.1, 0.88), Vector2(0.95, 1.07), Vector2(1.08, 0.92), Vector2.ONE], p), HomeAnim.EASE_IN_OUT)


func pop_count(anim: HomeAnim) -> void:
	anim.run(_count, 280.0, func(p: float) -> void:
		_count.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.35, 0.94, 1.0], p)))


## O dedo encostou.
func press(anim: HomeAnim, on: bool) -> void:
	anim.to(_jump, ^"scale", Vector2.ONE * (0.93 if on else 1.0), 90.0)


## Brilho e estrela respiram; só quando há um dos dois.
func breathe(clock: float) -> void:
	if _glow != null:
		_glow.modulate.a = 0.75 + 0.25 * sin(clock * TAU / 1.5)
	if _star != null:
		var wave := sin(clock * TAU / 1.6)
		_star.scale = Vector2.ONE * (1.08 + 0.08 * wave)


func lively() -> bool:
	return _glow != null or _star != null
