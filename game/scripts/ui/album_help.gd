class_name AlbumHelp
extends Control
## "Como funciona" (o "?" da foto grande): a mesma foto com 1, 2, 3 e 4 estrelas e uma linha para cada botão.
## Fecha no X ou tocando fora.

const ROWS := [
	["star", "Melhorar", "Encha a estrela e ela voa\npara a foto. Nunca falha!"],
	["clover", "Sorte", "Cada folha acesa é 1 estrela.\nNunca tira as que já tem."],
	["", "Pôr na Home", "Fica no quadro da parede,\nno quarto dele."],
]


static func open(host: Control, photo: String, left: float, k: float) -> AlbumHelp:
	var result := AlbumHelp.new()
	result.name = "AlbumHelp"
	result.mouse_filter = Control.MOUSE_FILTER_STOP
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(result)
	result._build(photo, left, k)
	return result


func close() -> void:
	queue_free()


func _gui_input(event: InputEvent) -> void:
	accept_event()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed: close()


func _build(photo: String, left: float, k: float) -> void:
	var veil := ColorRect.new()
	veil.color = Color(0.38, 0.18, 0.05, 0.3)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var box := Control.new()
	box.name = "Box"
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.position = Vector2(left + 10.0 * k, 58.0 * k)
	box.size = Vector2(340, 474) * k
	box.pivot_offset = box.size / 2.0
	add_child(box)
	AlbumCard.balloon(box, false)
	HomeUi.text(box, "Como funciona", Rect2(0, 14 * k, box.size.x, 28 * k), roundi(22.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Title")
	for level in range(1, 5): _level(box, photo, level, Rect2((10.0 + (level - 1) * 80.0) * k, 54 * k, 80 * k, 124 * k), k)
	for i in ROWS.size(): _row(box, ROWS[i], photo, Rect2(16 * k, (190.0 + i * 90.0) * k, 308 * k, 82 * k), k)
	var shut := AlbumCard.tap_button(close, "CloseHelp", Vector2.ONE * 48.0 * k)
	shut.position = Vector2(288, 2) * k
	CookV2.contained(shut, "close", shut.size / 2.0, 40.0 * k, "Art")
	box.add_child(shut)
	if not Motion.reduced:
		box.scale = Vector2.ONE * 0.9
		modulate.a = 0.0
		var tween := create_tween().set_parallel()
		tween.tween_property(box, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "modulate:a", 1.0, 0.16)


func _level(host: Control, photo: String, level: int, rect: Rect2, k: float) -> void:
	var cell := Control.new()
	cell.name = "Level_%d" % level
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.position = rect.position
	cell.size = rect.size
	host.add_child(cell)
	var card := PhotoCard.make(photo, 70.0 * k, {"level": level, "effects": false, "caption": false})
	card.position = Vector2(5, 0) * k
	cell.add_child(card)
	AlbumPage.star_row(cell, level, Vector2(40, 83) * k, 17.0 * k)
	HomeUi.text(cell, AlbumCard.LEVELS[level], Rect2(0, 94 * k, 80 * k, 18 * k), roundi(13.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Name")


func _row(host: Control, row: Array, photo: String, rect: Rect2, k: float) -> void:
	var card := AlbumPage.panel(host, rect, Color("fff7e4"), 18.0 * k, Color("e4c594"), 2.5 * k, "Row")
	if str(row[0]) != "":
		var art := TextureRect.new()
		AlbumCard._dress(art, card, "Icon", AlbumPage.art(str(row[0])))
		art.size = Vector2.ONE * 50.0 * k
		art.position = Vector2(13, 16) * k
	else:
		var mini := AlbumCard.mini_photo(card, photo, k * 1.25)
		mini.position = Vector2(20, 21) * k
	var title := HomeUi.text(card, str(row[1]), Rect2(76 * k, 9 * k, 224 * k, 24 * k), roundi(18.5 * k), Palette.WOOD_INK, Color.WHITE, 0, "Title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var words := HomeUi.text(card, str(row[2]), Rect2(76 * k, 33 * k, 228 * k, 42 * k), roundi(15.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Words")
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.add_theme_constant_override("line_spacing", -roundi(1.0 * k))
