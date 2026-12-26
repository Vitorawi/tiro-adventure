class_name CodexUi
extends RefCounted
## Quadradinhos ilustrados que várias telas usam: `tile` (figura + legenda + marcas) e a abinha de filtro. As imagens
## `codex_*.png` vêm de `tools/codex_art.gd`. O Caderninho é a `NotebookScreen`.

const FILTER_H := 44.0         # abinha de filtro (nome escrito)
const TASTE_FACE := 26.0  # carinha do Paladar no canto do quadradinho
const FILTER_GAP := 4.0
const TILE_MARGINS := Vector4i(62, 62, 62, 75)
const CAPTION_H := 30.0


static func tex(file: String) -> Texture2D:
	return load(HomeUi.DIR + "codex_" + file + ".png") as Texture2D


static func _font(px: int) -> Font:
	return HomeUi.theme(px).default_font


static func _text_w(text: String, px: int) -> float:
	return _font(px).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func _longest_word(text: String, px: int) -> float:
	var widest := 0.0
	for word: String in text.split(" "):
		widest = maxf(widest, _text_w(word, px))
	return widest


static func _new_dot(at: Vector2) -> Control:
	var dot := Marks.novelty(22.0)
	dot.position = at - Vector2(3.0, 3.0)
	return dot


static func filter_width(text: String, px: int, pad: float = 20.0) -> float:
	return maxf(ceilf(_text_w(text, px)) + pad, 48.0)


static func _filter_tile(entry: Dictionary, picked: bool, size: Vector2, px: int, on_pressed: Callable) -> Button:
	var id := str(entry.id)
	var button := BagUi.plain_button(on_pressed)
	button.name = "NotebookTab_" + id  # mesmo nome do `UiKit.segmented` (testes e atalhos)
	button.tooltip_text = str(entry.text)
	button.custom_minimum_size = size
	button.size = size
	button.set_meta("picked", picked)
	# Moldura em 1/4 (não 1/3): os cantos cabem na abinha baixa sem se sobrepor.
	var art := Control.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var patch := NinePatchRect.new()
	patch.name = "Frame"
	patch.texture = tex("tab_orange" if picked else "tile")
	patch.patch_margin_left = TILE_MARGINS.x
	patch.patch_margin_top = TILE_MARGINS.y
	patch.patch_margin_right = TILE_MARGINS.z
	patch.patch_margin_bottom = TILE_MARGINS.w
	patch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patch.scale = Vector2.ONE / 4.0
	patch.size = size * 4.0
	art.add_child(patch)
	art.size = size
	button.add_child(art)
	var label := MissionUi.text(str(entry.text), px, Palette.WOOD_CREAM if picked else Palette.WOOD_INK, 3 if picked else 0)
	label.name = "Caption"
	label.size = Vector2(size.x, size.y - 3.0)  # a borda de baixo da moldura é mais grossa
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)
	if bool(entry.get("alert", false)):
		button.add_child(_new_dot(Vector2(size.x - 12.0, -4.0)))
	return button


## Linhas que `text` ocupa em `width` com a fonte `px`.
static func _line_count(text: String, px: int, width: float) -> int:
	var paragraph := TextParagraph.new()
	paragraph.add_string(text, _font(px), px)
	paragraph.width = width
	return paragraph.get_line_count()


## Maior fonte (11 a 8) em que a legenda cabe em duas linhas de `width`.
static func caption_px(text: String, width: float) -> int:
	for px in range(11, 8, -1):
		if _longest_word(text, px) > width:
			continue
		var paragraph := TextParagraph.new()
		paragraph.add_string(text, _font(px), px)
		paragraph.width = width
		if paragraph.get_line_count() <= 2:
			return px
	return 8


## Quadradinho: ícone grande (pixel em escala inteira, ilustração em escala uniforme), "×N" no canto, legenda opcional
## (até duas linhas) e marcas. `dim` = apagado (cinza). Opções: name, icon, count, caption, dim, selected, mark, badge, card,
## on_tap, tooltip.
static func tile(opts: Dictionary, w: float, h: float) -> Button:
	var dim := bool(opts.get("dim", false))
	var caption := str(opts.get("caption", ""))
	var tap: Callable = opts.get("on_tap", Callable())
	var result := BagUi.plain_button(tap if tap.is_valid() else func() -> void: pass)
	result.name = str(opts.get("name", "Tile"))
	result.custom_minimum_size = Vector2(w, h)
	result.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	result.tooltip_text = str(opts.get("tooltip", ""))
	var art_file := "tile_off" if dim else ("tab_orange" if bool(opts.get("selected", false)) else "tile")
	var dots_need := int(opts.get("dots_need", 0))
	var dots_h := 12.0 if dots_need > 0 else 0.0
	# Com legenda o creme fica quadrado (só o ícone) e o nome mora embaixo, fora dele: nada esticado.
	var art_h := minf(w, h - CAPTION_H - dots_h) if caption != "" or dots_need > 0 else h
	var art := SellUi.nine(art_file, TILE_MARGINS, "Art", null, "codex_")
	result.add_child(art)
	art.position = Vector2((w - art_h) / 2.0, 0.0) if art_h < w else Vector2.ZERO
	art.size = Vector2(art_h if art_h < w else w, art_h)
	(art.get_node("Frame") as Control).size = art.size * 3.0  # fora da árvore o `resized` não chega
	var box := Rect2(art.position + Vector2(4.0, 4.0), art.size - Vector2(8.0, 10.0))
	var card: Callable = opts.get("card", Callable())
	if card.is_valid():
		var shown: Control = card.call(box.size.x)
		if shown.custom_minimum_size.y > box.size.y:  # a foto em pé não pode passar do creme: refaz menor, na mesma proporção
			var width := floorf(box.size.x * box.size.y / shown.custom_minimum_size.y)
			shown.free()
			shown = card.call(width)
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		result.add_child(shown)
		shown.position = box.position + (box.size - shown.custom_minimum_size) / 2.0
	else:
		var texture := opts.get("icon") as Texture2D
		if texture != null:
			var picture := TextureRect.new()
			picture.name = "Picture"
			picture.texture = texture
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var side := minf(box.size.x, box.size.y)
			var size := Vector2.ZERO
			if texture.get_width() <= 32:
				picture.texture_filter = UiKit.filter_for(picture.texture)
				var factor := 2.0 if side >= 62.0 else 1.0
				size = Vector2(texture.get_width(), texture.get_height()) * factor
			else:
				picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				size = Vector2(side, side) * 0.84
			picture.size = size
			picture.position = box.position + (box.size - size) / 2.0
			if dim:
				picture.modulate = Color(1, 1, 1, 0.5)
			result.add_child(picture)
	var count := str(opts.get("count", ""))
	if count != "":
		var label := MissionUi.text(count, 13, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_RIGHT)
		label.name = "Quantity"
		label.size = Vector2(w - 12.0, 16.0)
		label.position = Vector2(6.0, 6.0) if caption != "" else Vector2(6.0, h - 25.0)
		result.add_child(label)
	if caption != "":
		var text := MissionUi.text(caption, 11, Palette.WOOD_INK if not dim else Color(Palette.WOOD_INK, 0.6), 0)
		text.name = "Caption"
		var px := caption_px(caption, w - 8.0)
		HomeUi.resize(text, px)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.max_lines_visible = 2
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.add_theme_constant_override("line_spacing", -3)
		# Palavra comprida demais ("Liquidificador"): encolhe a legenda por igual em vez de partir a palavra.
		var fit := minf(1.0, (w - 8.0) / (_longest_word(caption, px) + 2.0))
		# Nome comprido demais para duas linhas (ex.: "Mochilinha de explorador"): encolhe mais um pouco.
		while fit > 0.6 and _line_count(caption, px, (w - 8.0) / fit) > 2:
			fit -= 0.04
		text.size = Vector2(w - 8.0, CAPTION_H - 4.0) / fit
		text.scale = Vector2(fit, fit)
		text.position = Vector2(4.0, art_h + dots_h + 1.0 + (CAPTION_H - 4.0) * (1.0 - fit) / 2.0)
		result.add_child(text)
	if dots_need > 0:
		var row := HBoxContainer.new()
		row.name = "Dots"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 3)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in dots_need:
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(8, 8)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := UiKit.surface(Palette.HONEY if i < int(opts.get("dots_have", 0)) else Palette.SUNKEN, 4)
			style.border_color = Palette.WOOD_INK
			style.set_border_width_all(1)
			dot.add_theme_stylebox_override("panel", style)
			row.add_child(dot)
		result.add_child(row)
		row.size = Vector2(w - 8.0, 8.0)
		row.position = Vector2(4.0, art_h + 3.0)
	var mark := str(opts.get("mark", ""))
	if mark == "check":
		var medal := StepCardUi.done_medal(22.0, "EquippedCheck")
		result.add_child(medal)
		medal.position = Vector2(w - 28.0, 5.0)
	elif mark == "lock":
		var lock := SellUi.soft(TextureRect.new())
		lock.name = "ClothingLock"
		lock.texture = load(HomeUi.DIR + "farm_lock.png") as Texture2D
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.size = Vector2(22, 22)
		result.add_child(lock)
		lock.position = Vector2(w - 28.0, 5.0)
	elif mark == "star":
		var star := TextureRect.new()
		star.name = "GiantStar"
		star.texture = UiKit.ui_icon("rare_star")
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.texture_filter = UiKit.filter_for(star.texture)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.size = Vector2(22, 22)
		result.add_child(star)
		star.position = Vector2(4.0, 5.0)
	elif mark == "heart" or mark.begins_with("face_"):
		var face := _taste_face(mark.trim_prefix("face_"))
		result.add_child(face)
		face.position = Vector2(w - face.size.x - 1.0, 1.0)
	if bool(opts.get("badge", false)):
		result.add_child(_new_dot(Vector2(w - 12.0, -4.0)))
	return result


## Carinha da reação do Tiro a uma comida: função única em `UiKit.taste_face` (usa a arte `taste_<reação>.png` quando
## existe, senão o vetor). Verde feliz (liked), amarela média (odd), vermelha triste (grimace), coração na favorita ("heart").
static func _taste_face(reaction: String) -> Control:
	return UiKit.taste_face(reaction, TASTE_FACE)
