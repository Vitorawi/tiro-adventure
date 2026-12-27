class_name NotebookCard
extends PageCard
## Um cartão da caixa do Caderno: o desenho (a lápis enquanto não conhece, em cor quando conhece) e o nome.
## O escolhido fica dourado; coisa nova leva a flor do jogo. `part` anda sozinho quando o desenho ganha cor.

const DIM := Color("a27a57")
const SMALL: Array[int] = [13, 12]
const EDGE := 6.5  # do nome até a borda do cartão

var _paper := NinePatchRect.new()
var _flower: Control


func _build() -> void:
	_paper.name = "Art"
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
		_paper.set_patch_margin(side, 100)
	for side: Side in [SIDE_TOP, SIDE_BOTTOM]:
		_paper.set_patch_margin(side, 110)
	_paper.scale = Vector2.ONE / 3.0
	_paper.position = Vector2(-8, -8)
	_paper.size = (area + Vector2(16, 16)) * 3.0
	inner.add_child(_paper)
	picture = InkPic.new(inner)
	_caption = HomeUi.text(inner, "", Rect2(EDGE, area.y - 30.0, area.x - 2.0 * EDGE, 25), 13, INK, INK, 0, "Caption")
	_selected_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_selected_mark)


func dress(content: Dictionary) -> void:
	if picture == null:
		_build()
	if content == data:
		return
	var before := data
	data = content
	id = str(content.id)
	var chosen := bool(content.get("selected", false))
	set_meta("selected", chosen)
	_selected_mark.name = "Selected" if chosen else "NotSelected"
	_paper.texture = load(ART + ("card_want" if chosen else "card") + ".png") as Texture2D
	var ink := picture as InkPic
	var part := float(content.get("part", 1.0))
	set_meta("part", part)
	if before.get("texture") != content.get("texture") or ink.texture == null:
		_seat(content)
		ink.turn = absi(hash(id)) % 4
		ink.cols = int(content.get("cols", 1))
		ink.dress(content.get("texture"), part)
	elif not is_equal_approx(float(before.get("part", 1.0)), part):
		_ink_to(part)
	if str(before.get("name", "")) != str(content.name) or before.get("part") != content.get("part"):
		var words := HomeText.fit(_caption, str(content.name), area.x - 2.0 * EDGE, SMALL, 2)
		var two := int(words.lines) > 1
		_caption.size = Vector2(area.x - 2.0 * EDGE, 30.0 if two else 18.0)
		_caption.position = Vector2(EDGE, area.y - (39.5 if two else 26.0))
		_caption.theme = HomeUi.theme(_caption.theme.default_font_size, INK if part > 0.0 or bool(content.get("fresh", false)) else DIM)
	_mark(bool(content.get("fresh", false)))


func _seat(content: Dictionary) -> void:
	var under := 28.0 if HomeText.fit(_caption, str(content.name), area.x - 2.0 * EDGE, SMALL, 2).lines < 2 else 39.0
	var side := minf(area.x - 16.0, area.y - under - 6.0)
	var box := Rect2((area.x - side) / 2.0, (area.y - under - side) / 2.0 + 1.0, side, side)
	if bool(content.get("dog", false)):  # quadro do truque: o Tiro enche o cartão
		box = Rect2((area.x - side) / 2.0 - 6.0, 0, side + 12.0, side + 6.0)
	picture.position = box.position
	picture.size = box.size
	picture.pivot_offset = box.size / 2.0


func _ink_to(part: float) -> void:
	var ink := picture as InkPic
	if Motion.reduced or not is_inside_tree():
		ink.part = part
		return
	create_tween().tween_property(ink, "part", part, 0.7)


func _mark(on: bool) -> void:
	if on and _flower == null:
		_flower = Marks.pin_novelty(inner, Vector2(area.x - 11.0, 7.0), 24.0)
	elif not on and _flower != null:
		var gone := _flower
		_flower = null
		gone.name = "Leaving"
		if Motion.reduced or not is_inside_tree():
			gone.queue_free()
			return
		gone.pivot_offset = gone.size / 2.0
		var tween := gone.create_tween()
		tween.tween_property(gone, "scale", Vector2.ONE * 1.5, 0.18)
		tween.parallel().tween_property(gone, "rotation", 1.0, 0.18)
		tween.tween_property(gone, "scale", Vector2.ZERO, 0.28)
		tween.parallel().tween_property(gone, "rotation", 2.8, 0.28)
		tween.tween_callback(gone.queue_free)


## Um pulinho de vez em quando: a caixa parece viva.
func hop() -> void:
	if Motion.reduced or not is_inside_tree():
		return
	var tween := _fresh()
	picture.pivot_offset = Vector2(picture.size.x / 2.0, picture.size.y)
	tween.tween_property(picture, "scale", Vector2(1.08, 0.9), 0.12)
	tween.tween_property(picture, "scale", Vector2(0.97, 1.08), 0.14)
	tween.parallel().tween_property(inner, "position:y", -6.0, 0.14)
	tween.parallel().tween_property(picture, "rotation", -0.1, 0.14)
	tween.tween_property(picture, "scale", Vector2(1.04, 0.95), 0.14)
	tween.parallel().tween_property(inner, "position:y", 0.0, 0.14)
	tween.parallel().tween_property(picture, "rotation", 0.05, 0.14)
	tween.tween_property(picture, "scale", Vector2.ONE, 0.16)
	tween.parallel().tween_property(picture, "rotation", 0.0, 0.16)
