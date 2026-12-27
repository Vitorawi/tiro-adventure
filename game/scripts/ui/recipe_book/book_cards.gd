class_name BookCards
extends RefCounted
## As duas famílias de botões embaixo do Livro de receitas, propositalmente diferentes: as tigelas dos tipos de prato na prateleira e
## os ingredientes na caixa. As duas usam o `CardPager`: tipo ou ingrediente novo ganha lugar sozinho (outra página, com bolinhas).


## Um tipo de prato na prateleira: a tigela do título de agora, o nome e quantos já fez.
## {id, name, title (0 = nenhum ainda), count, selected, fresh}
class Bowl:
	extends PageCard
	var glow: TextureRect
	var paper: Panel
	var bowl: InkPic
	var number: Label
	var bloom: Control

	func _build() -> void:
		var x := area.x / 2.0
		glow = NotebookKit.glow(inner, Rect2(x - 46.0, -24, 92, 92), Color(1.0, 0.9, 0.55, 0.95))
		picture = NotebookKit.glow(inner, Rect2(x - 27.0, 2, 54, 46), Color(1.0, 0.95, 0.85, 0.9), "Paper")
		paper = NotebookKit.panel(inner, Rect2(2, 50, area.x - 4.0, 36), BookSpread.gold(), "Selected")
		bowl = InkPic.new(inner, null, Rect2(x - 30.0, -2, 60, 51), 0.0, "Bowl")
		bowl.pivot_offset = Vector2(30, 49)
		_caption = NotebookKit.text(inner, "", Rect2(1, 51, area.x - 2.0, 18), [14, 13, 12], INK, "Caption")
		number = NotebookKit.text(inner, "", Rect2(1, 67, area.x - 2.0, 18), [14, 13], INK, "TypeCount")
		bloom = Marks.novelty(20)
		inner.add_child(bloom)
		bloom.position = Vector2(x + 14.0, -4)

	func dress(content: Dictionary) -> void:
		if bowl == null:
			_build()
		if content == data:
			return
		data = content
		id = str(content.id)
		var on := bool(content.selected)
		var title := int(content.title)
		set_meta("selected", on)
		set_meta("title", title)
		glow.visible = on
		paper.visible = on
		picture.visible = title < 1
		bowl.dress(BookSpread.bowl_art(id, title), 1.0 if title > 0 else 0.0)
		bloom.visible = bool(content.fresh)
		for pair: Array in [[_caption, str(content.name), Color.WHITE], [number, str(content.count) if int(content.count) > 0 else "", Color("ffe7a6")]]:
			var label: Label = pair[0]
			var plan := HomeText.fit(label, pair[1], area.x - 2.0, [14, 13, 12, 11] as Array[int], 1)
			label.theme = HomeUi.theme(int(plan.px), INK, INK, 0) if on else HomeUi.theme(int(plan.px), pair[2], Color("3c1604"), 5)


## Um ingrediente na caixa: a lápis no começo, ganha cor com os pratos feitos com ele. {id, name, part, selected, faded}
class Good:
	extends PageCard
	var paper: Panel
	var art: InkPic

	func _build() -> void:
		var style := NotebookKit.paper(Color("fff8e8"), 14)
		style.shadow_color = Color(0.23, 0.09, 0.01, 0.45)
		style.shadow_size = 3
		style.shadow_offset = Vector2(0, 2)
		NotebookKit.panel(inner, Rect2(0, 0, area.x, area.y), style, "Paper")
		paper = NotebookKit.panel(inner, Rect2(0, 0, area.x, area.y), BookSpread.gold(), "Selected")
		art = InkPic.new(inner, null, Rect2(area.x / 2.0 - 19.0, 1, 38, 31), 0.0, "Picture")
		art.pivot_offset = Vector2(19, 28)
		picture = art
		_caption = NotebookKit.text(inner, "", Rect2(1, 30, area.x - 2.0, 17), [12, 11, 10], INK, "Caption")

	func dress(content: Dictionary) -> void:
		if art == null:
			_build()
		if content == data:
			return
		var fresh := str(data.get("id", "")) != str(content.id)
		data = content
		id = str(content.id)
		set_meta("selected", bool(content.selected))
		paper.visible = bool(content.selected)
		inner.modulate.a = 0.36 if bool(content.faded) else 1.0
		if fresh:
			art.dress(KitchenPanel.ingredient_art(DishRules.main_item(id)), float(content.part))
			var plan := HomeText.fit(_caption, str(content.name), area.x - 3.0, [12, 11, 10] as Array[int], 1)
			_caption.theme = HomeUi.theme(int(plan.px), INK)
		elif is_equal_approx(art.part, float(content.part)) or Motion.reduced or not is_inside_tree():
			art.part = float(content.part)
		else:
			create_tween().tween_property(art, "part", float(content.part), 0.5)
