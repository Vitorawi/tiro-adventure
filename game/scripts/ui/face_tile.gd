class_name FaceTile
extends CareTile
## Um rosto da fileira de baixo das Missões: o mesmo cartão dos cuidados da home (tanque, onda, moldura, halo e
## pulinho), com o rosto dentro do tanque por cima do nível, o selo do passo da vez, a conta de pedidos e o prazo.

const DONE := HomeUi.DIR + "step_done.png"
const TANK_PAINT := Color("f3e6cf")  # a cor da arte do tanque (o tom claro da pessoa é pintado por cima)
const SELECT := [0.3, 1.6, 0.5, 1.0]
const RING := Color("5a2c12")
const TAG_PAPER := Color("fffaf0")

var npc := ""
var selected := false
var _face: TextureRect
var _tag: Panel
var _tag_icon: TextureRect
var _done: TextureRect
var _bubble: Panel
var _number: Label
var _clock_disc: Panel


static func create(anim: HomeAnim, who: String) -> FaceTile:
	var look := QuestArt.look(who)
	var tile := FaceTile.new()
	tile.name = "Face_" + who
	tile.npc = who
	tile._anim = anim
	tile.color = look.level
	tile._build(null, false)
	tile._dress(Color(str(look.tint[0])))
	return tile


func _dress(light: Color) -> void:
	var art := _inner.get_child(1) as TextureRect  # a arte do tanque, logo depois do brilho
	art.self_modulate = Color(light.r / TANK_PAINT.r, light.g / TANK_PAINT.g, light.b / TANK_PAINT.b)
	(_inner.get_node("CareIcon") as Control).visible = false
	var tank := _fill.get_parent() as Control
	_face = TextureRect.new()
	_face.name = "Face"
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tank.add_child(_face)
	_tag = Panel.new()
	_tag.name = "Tag"
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.position = Vector2(SIZE.x + 6.0 - 27.0, -7.0)
	_tag.size = Vector2(27.0, 27.0)
	var ring := UiKit.surface(TAG_PAPER, 14)
	ring.set_border_width_all(2)
	ring.border_color = RING
	_tag.add_theme_stylebox_override("panel", ring)
	_inner.add_child(_tag)
	_tag_icon = _piece(_tag, "Icon", Rect2(4.0, 4.0, 19.0, 19.0))
	_done = _piece(_inner, "Done", Rect2(_tag.position, _tag.size))
	_done.texture = load(DONE)
	_bubble = HomeUi.patch(_inner, Rect2(-5.0, SIZE.y + 5.0 - 24.0, 24.0, 24.0), RING, 12)
	_bubble.name = "Count"
	var style := _bubble.get_theme_stylebox("panel") as StyleBoxFlat
	style.set_border_width_all(2)
	style.border_color = Palette.WOOD_CREAM
	_number = HomeUi.text(_bubble, "", Rect2(0.0, 0.0, 24.0, 24.0), 14, Color("ffcf6b"), RING, 0, "Number")
	_clock_disc = HomeUi.patch(_inner, Rect2(SIZE.x - 14.0, SIZE.y - 14.0, 18.0, 18.0), TAG_PAPER, 9)
	_clock_disc.name = "Clock"
	var clock := _piece(_clock_disc, "Icon", Rect2(1.0, 1.0, 16.0, 16.0))
	clock.texture = load("res://assets/sprites/ui/ctl/clock.svg")
	clock.self_modulate = RING


func _piece(host: Control, node_name: String, rect: Rect2) -> TextureRect:
	var result := TextureRect.new()
	result.name = node_name
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result


## {level (0 a 1), icon, ready, count, clock}
func put(data: Dictionary) -> void:
	_put_face(QuestArt.face(npc))
	set_level(float(data.get("level", 0.0)) * 100.0)
	var ready := bool(data.get("ready", false))
	_tag_icon.texture = data.get("icon") as Texture2D
	if _tag_icon.texture != null:
		_tag_icon.texture_filter = UiKit.filter_for(_tag_icon.texture)
	_tag.visible = not ready and _tag_icon.texture != null
	_done.visible = ready
	var count := int(data.get("count", 1))
	_bubble.visible = count > 1
	_number.text = str(count)
	_clock_disc.visible = not ready and int(data.get("clock", 0)) > 0
	set_meta("ready", ready)
	_pulse()


func _put_face(texture: Texture2D) -> void:
	_face.texture = texture
	if texture == null:
		return
	_face.texture_filter = UiKit.filter_for(texture)
	var rect := Rect2(Vector2.ZERO, TANK)
	var native := texture.get_size()
	if npc == "tiro":
		rect = Rect2(-1.0, 3.0, 53.0 * native.x / native.y, 53.0)
	elif UiKit.is_pixel(texture):
		var times := maxf(1.0, floorf(minf(TANK.x / native.x, TANK.y / native.y)))
		rect = Rect2(((TANK - native * times) / 2.0).round(), native * times)
	_face.position = rect.position
	_face.size = rect.size


## Escolhido: sobe 5 px, 112%, halo aceso e sem pulinho.
func select(value: bool) -> void:
	if value == selected:
		return
	selected = value
	_pulse()
	_anim.to(_inner, ^"position:y", -5.0 if value else 0.0, 250, SELECT)
	_anim.to(_inner, ^"scale", Vector2.ONE * (1.12 if value else 1.0), 250, SELECT)


func _pulse() -> void:
	var want := bool(get_meta("ready", false)) and not selected
	if want != hot:
		set_hot(want)
	if selected:
		_halo.modulate.a = 1.0
	elif not want:
		_halo.modulate.a = 0.0


func set_hot(value: bool) -> void:
	hot = value
	if not hot:
		_halo.modulate.a = 1.0 if selected else 0.0
		if not down and not selected:
			_rest()


func set_down(value: bool) -> void:
	down = value
	var rest := 1.12 if selected else 1.0
	_inner.position.y = -5.0 if selected else 0.0
	_anim.to(_inner, ^"scale", Vector2.ONE * (0.9 if value else rest), 120)
