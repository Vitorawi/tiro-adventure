class_name DishCard
extends PageCard
## Um prato pronto na banca do Feirante: o prato, o nome e do que ele é feito. Escolhido, o nome dá lugar ao
## botão "Dar". Conteúdo a mais que o do `PageCard`: {parts: [Texture2D], give: bool}.

var _row := Control.new()
var _give: Control


func dress(content: Dictionary) -> void:
	if content == data:
		return
	super.dress(content)
	if _give == null:
		_row.name = "Parts"
		_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(_row)
		_give = Control.new()
		_give.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_give.position = Vector2(8, 68)
		_give.size = Vector2(78, 34)
		inner.add_child(_give)
		var art := NinePatchRect.new()
		art.texture = HomeUi.tex_plain("mission_claim")
		for side: String in ["left", "top", "right", "bottom"]:
			art.set("patch_margin_" + side, 54)
		art.scale = Vector2.ONE * 0.25
		art.size = _give.size * 4.0
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_give.add_child(art)
		HomeUi.text(_give, "Dar", Rect2(0, 0, 78, 31), 18, Color.WHITE, MarketStall.GREEN_INK, 5, "Text")
	var give := bool(content.get("give", false))
	_give.visible = give
	_give.name = "DeliverOrder" if give else "GiveOff"
	for old: Node in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	var parts: Array = content.get("parts", [])
	var px := (22.0 if give else 24.0) if parts.size() < 4 else 20.0
	var top := 45.0 if give else 72.0
	var left := (SIZE.x - parts.size() * (px + 1.0)) / 2.0
	for i in parts.size():
		SeedBox.pic(_row, parts[i] as Texture2D, Rect2(left + i * (px + 1.0), top, px, px), "Part_%d" % i)
