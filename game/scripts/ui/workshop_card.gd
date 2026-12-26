class_name WorkshopCard
extends PageCard
## Cartão da gaveta da oficina, com o mesmo papel do `PageCard`: o desenho do projeto (a parte que já tem material ganha
## cor), o nome, quantos já estão guardados e um visto quando dá para fazer agora.
## Conteúdo: {id, icon, name, part (0 a 1), count, can, locked, selected, face}.

const BOX := Vector2(104.0, 100.0)

var _paper := NinePatchRect.new()
var _sketch: SketchPic
var _check: TextureRect
var _padlock: Padlock
var _ring: Panel


func _init(box: Vector2 = BOX) -> void:
	super(box)


func _build() -> void:
	_paper.name = "Art"
	for side: String in ["left", "right"]:
		_paper.set("patch_margin_" + side, 100)
	_paper.patch_margin_top = 110
	_paper.patch_margin_bottom = 110
	_paper.scale = Vector2.ONE / 3.0
	_paper.position = Vector2(-8, -8)
	_paper.size = (area + Vector2(16, 16)) * 3.0
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_paper)
	_sketch = SketchPic.new(inner, Rect2(16, 8, area.x - 32.0, area.y - 38.0))
	picture = _sketch
	_caption = HomeUi.text(inner, "", Rect2(4, area.y - 27.0, area.x - 8.0, 20), 14, INK, INK, 0, "Caption")
	_check = SeedBox.pic(inner, CookV2.tex("check"), Rect2(3, 3, 21, 21), "CanCheck")
	_count = _pill(Color("6a3214"), "CountPill")
	_count_text = HomeUi.text(_count, "", Rect2(0, 0, 28, 18), 13, LOCK_INK, INK, 0, "Have")
	_ring = HomeUi.patch(inner, Rect2(area.x - 26.0, -6, 31, 31), Color.WHITE, 16)
	_ring.name = "Asker"
	_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_ring.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 236, 190), 16, INK, 2))
	_face = SeedBox.pic(_ring, null, Rect2(0, 0, 31, 31), "Face")
	_selected_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_selected_mark)


func dress(content: Dictionary) -> void:
	if picture == null:
		_build()
	if content == data:
		return
	var fresh := data.is_empty()
	data = content
	id = str(content.id)
	var locked := bool(content.get("locked", false))
	var chosen := bool(content.get("selected", false))
	set_meta("selected", chosen)
	set_meta("locked", locked)
	set_meta("ok", bool(content.get("can", false)))
	_selected_mark.name = "Selected" if chosen else "NotSelected"
	_paper.texture = load(ART + ("card_want" if chosen else "card") + ".png") as Texture2D
	_paper.modulate = Color(0.86, 0.79, 0.69) if locked else Color.WHITE
	_sketch.dress(content.get("icon"), 0.0 if locked else float(content.get("part", 0.0)), not fresh)
	_sketch.modulate.a = 0.55 if locked else 1.0
	var words := str(content.get("name", ""))
	var two := HomeText.width_of(words, 12) > area.x - 9.0  # "Brinquedo trançado": duas linhas, e o desenho encolhe um pouco
	_caption.position.y = area.y - (38.0 if two else 27.0)
	_caption.size.y = 32.0 if two else 20.0
	_sketch.size.y = area.y - (48.0 if two else 38.0)
	var sizes: Array[int] = [14, 13, 12]
	if two:
		sizes = [13, 12]
	HomeText.fit(_caption, words, area.x - 9.0, sizes, 2 if two else 1)
	_check.visible = bool(content.get("can", false)) and not locked
	if locked and _padlock == null:
		_padlock = Padlock.put(inner, Vector2(area.x / 2.0, 38.0), 32.0)
	elif not locked and _padlock != null:
		_padlock.queue_free()
		_padlock = null
	var who: Texture2D = content.get("face")
	_ring.visible = who != null
	_face.texture = who
	var count := int(content.get("count", 0))
	_tag(_count, _count_text, "×%d" % count if count > 0 else "", "Have", 13, true)
	_count.position = Vector2(area.x - 5.0 - _count.size.x, area.y - 46.0 if who != null else 5.0)


func wiggle() -> void:
	super()
	if _padlock != null:
		_padlock.rattle()
