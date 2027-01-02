class_name KitchenCard
extends PageCard
## Cartão da caixa da cozinha, com o mesmo papel e os mesmos movimentos do `PageCard`.
## Prato: {id, icon, name, stars (-1 = sem), taste (rostinho de quem já comeu), face (quem pediu), missing: [texturas do que falta], faded, selected, tint}.
## Ingrediente (75 px): {id, icon, name, count, want (serve ao pedido), good (combina com o que está na panela), faded, tint}.

const BOX := Vector2(94.0, 100.0)  # um pouco mais baixo que o da banca, que tem preço
const PAPER := {"card": "card", "gold": "card_want", "shut": "card_lock"}
const FOOT := 76.0  # daqui para baixo, nada de texto
const NEED := Color8(194, 59, 34)

var _paper := NinePatchRect.new()
var _stars: Array[TextureRect] = []
var _miss := Panel.new()
var _miss_pics: Array[TextureRect] = []
var _spark: TextureRect
var _ring: Panel
var _taste: TextureRect  # já comeu: o rostinho diz se gostou


func _build() -> void:
	_paper.name = "Art"
	for side: String in ["left", "right"]:
		_paper.set("patch_margin_" + side, 100)
	_paper.patch_margin_top = 110
	_paper.patch_margin_bottom = 110
	_paper.scale = Vector2.ONE / 3.0
	_paper.position = Vector2(-8, -8)
	_paper.size = Vector2((area.x + 16.0) * 3.0, 116.0 * 3.0)
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_paper)
	_tint = _pic("card_tint", Rect2(area.x / 2.0 - 37.0, 3, 74, 60), "Tint")
	_tint.stretch_mode = TextureRect.STRETCH_SCALE
	picture = _pic("", Rect2(), "Picture")
	_caption = HomeUi.text(inner, "", Rect2(3, 48, area.x - 6.0, 37), 13, INK, INK, 0, "Caption")
	for i in 3:
		_stars.append(SeedBox.pic(inner, null, Rect2(area.x / 2.0 - 20.0 + i * 14.0, 79, 12, 12), "Star_%d" % i))
	_count = _pill(Color("f0d7a8"), "CountPill")
	_count_text = HomeUi.text(_count, "", Rect2(0, 0, 28, 18), 13, INK, INK, 0, "Quantity")
	_miss.name = "Missing"
	_miss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miss.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 228, 216), 10, NEED, 2))
	inner.add_child(_miss)
	for i in 2:
		_miss_pics.append(SeedBox.pic(_miss, null, Rect2(6 + i * 18, 2, 16, 16), "MissingIcon_%d" % i))
	_spark = SeedBox.pic(inner, SeedBox.art("star"), Rect2(-5, -4, 26, 26), "Combines")
	_taste = SeedBox.pic(inner, null, Rect2(area.x - 27.0, 75, 21, 21), "Taste")
	_ring = HomeUi.patch(inner, Rect2(area.x - 31.0, 3, 28, 28), Color.WHITE, 16)
	_ring.name = "Asker"
	_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_ring.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 236, 190), 16, INK, 2))
	_face = SeedBox.pic(_ring, null, Rect2(0, 0, 28, 28), "Face")
	_selected_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_selected_mark)


func dress(content: Dictionary) -> void:
	if picture == null:
		_build()
	if content == data:
		return
	data = content
	id = str(content.id)
	var faded := bool(content.get("faded", false))
	var chosen := bool(content.get("selected", false))
	set_meta("selected", chosen)
	set_meta("ok", not faded)
	_selected_mark.name = "Selected" if chosen else "NotSelected"
	_paper.texture = load(ART + str(PAPER["gold" if chosen or bool(content.get("want", false)) else "card"]) + ".png") as Texture2D
	_tint.modulate = Color(content.get("tint", TINT) as Color, 0.3 if faded else 0.75)
	var art: Texture2D = content.get("icon")
	picture.texture = art
	picture.texture_filter = UiKit.filter_for(art) if art != null else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.modulate = Color(1, 1, 1, 0.5 if faded else 1.0)
	var stars := int(content.get("stars", -1))
	var pantry := content.has("count")
	picture.position = Vector2(8, 11) if pantry else Vector2(20, 6)
	picture.size = Vector2(area.x - 16.0, 58) if pantry else Vector2(area.x - 40.0, 36)
	var words := str(content.get("name", ""))
	var two := pantry and HomeText.width_of(words, 12) > area.x - 6.0  # "Peixe grande"
	if two:
		picture.size.y = 48
	_caption.position = Vector2(3, 61 if two else 72) if pantry else Vector2(4, 42)
	_caption.size = Vector2(area.x - 6.0, 32 if two else 20) if pantry else Vector2(area.x - 8.0, 37)
	var plan := HomeText.fit(_caption, words, area.x - (6.0 if pantry else 8.0), [13, 12] as Array[int], (2 if two else 1) if pantry else 3)
	if not pantry:  # o pé do cartão (estrelas, rostinho, o que falta) é só dele: nome de três linhas sobe e o desenho encolhe
		var tall := HomeText.height_of(int(plan.lines), int(plan.px))
		if int(plan.lines) > 2:
			picture.position.y = 2
			picture.size.y = FOOT - 1.0 - tall
		_caption.position.y = minf(42.0, FOOT - 1.0 - tall) if int(plan.lines) > 2 else 42.0
		_caption.size.y = FOOT - _caption.position.y - 1.0
	_caption.modulate.a = 0.72 if faded else 1.0
	for i in 3:
		_stars[i].visible = stars > 0 and (content.get("missing", []) as Array).is_empty()
		_stars[i].position.x = (10.0 if str(content.get("taste", "")) != "" else area.x / 2.0 - 20.0) + i * 14.0
		_stars[i].texture = KitchenCard.star(i < stars)
	_tag(_count, _count_text, "×%d" % int(content.count) if pantry else "", "Quantity", 13, true)
	if pantry:
		_count.position.x = area.x - 5.0 - _count.size.x
		_count.add_theme_stylebox_override("panel", SeedBox._pill(Color("f0d7a8") if int(content.count) > 0 else NEED, 9, Color.TRANSPARENT, 0))
		_count_text.theme = HomeUi.theme(13, INK if int(content.count) > 0 else Color.WHITE)
	var missing: Array = content.get("missing", [])
	_miss.visible = not missing.is_empty()
	for i in 2:
		_miss_pics[i].visible = i < missing.size()
		_miss_pics[i].texture = missing[i] if i < missing.size() else null
		_miss_pics[i].texture_filter = UiKit.filter_for(_miss_pics[i].texture) if _miss_pics[i].visible else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_miss.size = Vector2(10.0 + 18.0 * mini(2, missing.size()), 20)
	_miss.position = Vector2(8.0 if str(content.get("taste", "")) != "" else (area.x - _miss.size.x) / 2.0, 76)
	var who: Texture2D = content.get("face")
	_ring.visible = who != null
	_face.texture = who
	var taste := str(content.get("taste", ""))
	_taste.visible = taste != ""
	_taste.texture = load(HomeUi.DIR + "taste_%s.png" % taste) as Texture2D if taste != "" else null
	set_meta("taste", taste)
	_spark.visible = bool(content.get("good", false))


static func star(on: bool) -> Texture2D:
	return load("res://assets/sprites/ui/cook_together/v3/star_%s.png" % ("on" if on else "off")) as Texture2D
