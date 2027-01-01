class_name PageCard
extends Button
## Um cartão creme das telas com páginas (banca, carroça). Quem recebe o dedo é o `CardPager`; o cartão só mostra e se mexe:
## `inner` é o que encolhe e pula. `dress(data)` põe o conteúdo e pode ser chamado de novo a qualquer hora.
##
## Conteúdo: {id, icon: Texture2D, name, price (-1 = sem), poor, count, count_name, seal, seal_name, small: Texture2D,
## face: Texture2D, locked, note, selected, faded, done}

const SIZE := Vector2(94.0, 104.0)
const ART := "res://assets/sprites/ui/horta/"
const INK := Color("5a2c12")
const SOFT := Color("8a4f24")
const POOR := Color("c23b22")
const LOCK_INK := Color("ffe9c4")
const TINT := Color("ffe391")
const NAMES: Array[int] = [14, 13]
const NAMES_LONG: Array[int] = [13, 12]
const PRICE_Y := 73.0  # o preço fica longe da borda de baixo: colado nela o cartão parecia apertado (pedido do Vitor)
const PIC := Rect2(17.0, 5.0, 60.0, 47.0)
const PIC_SHORT := Rect2(19.0, 4.0, 56.0, 38.0)  # nome em duas linhas: o desenho encolhe um pouco

var id := ""
var data: Dictionary = {}
var area := SIZE
var inner := Control.new()
var picture: TextureRect

var _art: TextureRect
var _tint: TextureRect
var _shade: TextureRect
var _small: TextureRect
var _caption: Label
var _coin: TextureRect
var _price: Label
var _note: Label
var _count: Panel
var _count_text: Label
var _seal: Panel
var _seal_text: Label
var _lock: TextureRect
var _face: TextureRect
var _done: TextureRect
var _selected_mark := Control.new()
var _tween: Tween


func _init(box: Vector2 = SIZE) -> void:
	area = box
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	size = area
	custom_minimum_size = area
	inner.name = "In"
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.size = area
	inner.pivot_offset = area / 2.0
	add_child(inner)


func _build() -> void:
	_art = _pic("card", Rect2(Vector2(-8, -8), SIZE + Vector2(16, 16)), "Art")
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_tint = _pic("card_tint", Rect2(9, 2, 76, 58), "Tint")
	_tint.stretch_mode = TextureRect.STRETCH_SCALE
	_tint.modulate = TINT
	_shade = _pic("", PIC, "Shade")
	_shade.modulate = Color(0.27, 0.12, 0.02, 0.28)
	picture = _pic("", PIC, "Picture")
	_small = _pic("", Rect2(56, 25, 28, 28), "WithIcon")
	_lock = _pic("lock", Rect2(35, 19, 24, 30), "LockIcon")
	_done = SeedBox.pic(inner, load(CookV2.DIR + "cv_check.png") as Texture2D, Rect2(66, 4, 24, 24), "DoneCheck")
	_caption = HomeUi.text(inner, "", Rect2(4, 52, SIZE.x - 8.0, 18), 14, INK, INK, 0, "Caption")
	_coin = SeedBox.pic(inner, QuestArt.icon("coin"), Rect2(24, PRICE_Y + 1.0, 17, 17), "Coin")
	_price = HomeUi.text(inner, "", Rect2(43, PRICE_Y, 40, 18), 15, INK, INK, 0, "Price")
	_note = HomeUi.text(inner, "", Rect2(5, PRICE_Y, SIZE.x - 10.0, 18), 12, LOCK_INK, INK, 0, "LockText")
	_count = _pill(Color("f0d7a8"), "CountPill")
	_count_text = HomeUi.text(_count, "", Rect2(0, 0, 28, 18), 13, INK, INK, 0, "Text")
	_seal = _pill(Color("ffc02e"), "SealPill")
	_seal_text = HomeUi.text(_seal, "", Rect2(0, 0, 40, 18), 12, INK, INK, 0, "Text")
	_face = SeedBox.pic(inner, null, Rect2(-7, -8, 32, 32), "Face")
	_selected_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_selected_mark)


func _pic(file: String, rect: Rect2, node_name: String) -> TextureRect:
	return SeedBox.pic(inner, load(ART + file + ".png") as Texture2D if file != "" else null, rect, node_name)


func _pill(color: Color, node_name: String) -> Panel:
	var pill := HomeUi.patch(inner, Rect2(0, 5, 28, 18), color, 9)
	pill.name = node_name
	return pill


func dress(content: Dictionary) -> void:
	if _art == null:
		_build()
	if content == data:
		return
	data = content
	id = str(content.id)
	var locked := bool(content.get("locked", false))
	var faded := bool(content.get("faded", false))
	var chosen := bool(content.get("selected", false))
	set_meta("selected", chosen)
	set_meta("locked", locked)
	_selected_mark.name = "Selected" if chosen else "NotSelected"
	_art.texture = load(ART + ("card_lock" if locked else ("card_want" if chosen else "card")) + ".png") as Texture2D
	_tint.visible = not locked and not faded
	var words := HomeText.fit(_caption, str(content.get("name", "")), SIZE.x - 9.0, NAMES, 1)
	if int(words.lines) > 1 or float(words.width) > SIZE.x - 9.0:
		words = HomeText.fit(_caption, str(content.get("name", "")), SIZE.x - 9.0, NAMES_LONG, 2)
	var two: bool = int(words.lines) > 1
	var box := PIC_SHORT if two else PIC
	var art: Texture2D = content.get("icon")
	for node: TextureRect in [_shade, picture]:
		node.texture = art
		node.texture_filter = UiKit.filter_for(art) if art != null else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.position = box.position + (Vector2(0, 2) if node == _shade else Vector2.ZERO)
		node.size = box.size
	picture.modulate = Color(0, 0, 0, 0.42) if locked else Color(1, 1, 1, 0.45 if faded else 1.0)
	_shade.visible = not locked and not faded
	_lock.visible = locked
	# Nome em duas linhas sobe: o cadeado sobe junto, para não tapar as letras.
	_lock.position.y = 9.0 if two else 19.0
	_caption.position = Vector2(4, 41.0 if two else 52.0)
	_caption.size = Vector2(SIZE.x - 8.0, 30.0 if two else 18.0)
	_caption.modulate.a = 0.6 if faded else 1.0
	_ink(_caption, LOCK_INK if locked else INK)
	var price := int(content.get("price", -1))
	_price.visible = price >= 0 and not locked
	_coin.visible = _price.visible
	if _price.visible:
		_price.text = str(price)
		_ink(_price, POOR if bool(content.get("poor", false)) else INK)
		var wide := HomeText.width_of(_price.text, 15)
		var left := (SIZE.x - 17.0 - 3.0 - wide) / 2.0
		_coin.position = Vector2(left, PRICE_Y + 1.0)
		_price.position = Vector2(left + 20.0 - 2.0, PRICE_Y)
		_price.size = Vector2(wide + 4.0, 18)
	# O motivo comprido não cabe aqui: quem vende fala ele inteiro no toque.
	var note := str(content.get("note", ""))
	_note.visible = note != "" and HomeText.width_of(note, 12) <= SIZE.x - 8.0
	_note.text = note
	_ink(_note, LOCK_INK if locked else SOFT)
	var small: Texture2D = content.get("small")
	_small.visible = small != null
	_small.texture = small
	_tag(_count, _count_text, str(content.get("count", "")), str(content.get("count_name", "Have")), 13, true)
	_tag(_seal, _seal_text, str(content.get("seal", "")), str(content.get("seal_name", "Seal")), 12, false)
	var who: Texture2D = content.get("face")
	_face.visible = who != null
	_face.texture = who
	_done.visible = bool(content.get("done", false))


func _ink(label: Label, color: Color) -> void:
	label.theme = HomeUi.theme(label.theme.default_font_size, color)


## Pílula do canto: à direita (quantos tem) ou à esquerda ("Hoje", "Especial"). O nome do rótulo é o do conteúdo.
func _tag(pill: Panel, label: Label, text: String, node_name: String, px: int, right: bool) -> void:
	pill.visible = text != ""
	label.name = node_name
	label.text = text
	if text == "":
		return
	var wide := HomeText.width_of(text, px) + 12.0
	pill.size = Vector2(wide, 18)
	pill.position = Vector2(SIZE.x - 5.0 - wide if right else 5.0, 5)
	label.size = pill.size


# --- Movimento ----------------------------------------------------------------------

func _fresh() -> Tween:
	if is_instance_valid(_tween):
		_tween.kill()
	inner.position = Vector2.ZERO
	inner.scale = Vector2.ONE
	inner.rotation = 0.0
	modulate.a = 1.0
	_tween = create_tween()
	return _tween


func press(down: bool) -> void:
	if Motion.reduced or not is_inside_tree():
		return
	if is_instance_valid(_tween):
		_tween.kill()
	modulate.a = 1.0
	inner.rotation = 0.0
	_tween = create_tween().set_parallel()
	var seconds := 0.07 if down else 0.22
	var trans := Tween.TRANS_SINE if down else Tween.TRANS_BACK
	_tween.tween_property(inner, "position:y", 3.0 if down else 0.0, seconds).set_trans(trans).set_ease(Tween.EASE_OUT)
	_tween.tween_property(inner, "scale", Vector2.ONE * (0.94 if down else 1.0), seconds).set_trans(trans).set_ease(Tween.EASE_OUT)


## Toque que valeu: amassa e estica (260 ms).
func squash() -> void:
	if Motion.reduced or not is_inside_tree():
		return
	var tween := _fresh()
	tween.tween_property(inner, "scale", Vector2(1.07, 0.93), 0.08)
	tween.tween_property(inner, "scale", Vector2(0.97, 1.04), 0.08)
	tween.tween_property(inner, "scale", Vector2.ONE, 0.10)


## Toque que não vale (trancado, acabou): balança.
func wiggle() -> void:
	if Motion.reduced or not is_inside_tree():
		return
	var tween := _fresh()
	tween.tween_property(inner, "position:y", -7.0, 0.14)
	tween.parallel().tween_property(inner, "rotation", deg_to_rad(-5.0), 0.14)
	tween.tween_property(inner, "rotation", deg_to_rad(5.0), 0.14)
	tween.tween_property(inner, "position:y", 0.0, 0.14)
	tween.parallel().tween_property(inner, "rotation", 0.0, 0.14)


## Entrada: sobe de baixo com um pulinho (330 ms).
func enter(delay: float) -> void:
	if Motion.reduced or not is_inside_tree():
		return
	var tween := _fresh()
	modulate.a = 0.0
	inner.position.y = 46.0
	inner.scale = Vector2.ONE * 0.7
	tween.tween_interval(delay)
	tween.tween_property(inner, "position:y", -5.0, 0.23).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(inner, "scale", Vector2.ONE * 1.04, 0.23).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 1.0, 0.18)
	tween.tween_property(inner, "position:y", 0.0, 0.10)
	tween.parallel().tween_property(inner, "scale", Vector2.ONE, 0.10)


## Saída: encolhe no lugar e vai embora.
func leave(delay: float = 0.0) -> void:
	if Motion.reduced or not is_inside_tree():
		queue_free()
		return
	var tween := _fresh()
	tween.tween_interval(delay)
	tween.tween_property(inner, "scale", Vector2.ONE * 0.5, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.14)
	tween.tween_callback(queue_free)
