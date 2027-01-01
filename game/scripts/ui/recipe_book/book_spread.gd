class_name BookSpread
extends RefCounted
## O que está escrito numa folha dupla do Livro de receitas. Três jeitos (`view.kind`):
## "home" = a abertura de um tipo (os cinco títulos à esquerda, os números e as cinco melhores à direita);
## "list" = os pratos, todos do mesmo tamanho; "dish" = uma receita.
## Só desenha e avisa os toques (`acted`): quem age é o `RecipeBookPanel`. Medidas do protótipo aprovado (360 de largura).

signal acted(kind: String, value: Variant)

const W := BookPages.PAGE_W
const HEAD := 25.0  # altura do título da folha
const COLS := 3
const DISH_RATIO := 208.0 / 176.0
const BOWL_RATIO := 210.0 / 180.0
const FOOT := 30.0  # ingredientes e estrelas embaixo de cada pratinho
const TITLE := Color("8a3f1a")
const PALE := Color("b98a5c")
const HOT := Color("c2521a")
const INK := Color("5a2c12")
const SOFT := Color("8a4f24")
const GREEN := Color("4c7d17")
const RED := Color("c23b22")
const OFF := Color(0.72, 0.66, 0.58, 0.45)
const UI := "res://assets/sprites/ui/"
const SUM: Array[int] = [27, 23, 19]
const SUM_LOW: Array[int] = [23, 20, 17]

var view: Dictionary
var tall := 240.0
var sides: Array[Control] = []
var cells: Dictionary = {}  # id do prato -> botão
var rows: Array[TitleRow] = []
var spot: Panel  # o cartão dourado do título de agora
var tube: Tube
var sum: Label
var art: BookDish  # o prato grande da receita
var tag: Label
var go: Button
var stars: Array[TextureRect] = []
var units: Dictionary = {}  # item -> desenho do ingrediente

var _pages: BookPages
var _sways: Array[Control] = []
var _nods: Array[Control] = []
var _spins: Array[Control] = []
var _blooms: Array[Control] = []
var _steam: Steam


# --- Peças ----------------------------------------------------------------------------------------

## O tubo de caldo dos cinco títulos: `level` 0 a 1 da altura, com onda e bolhas.
class Tube:
	extends Control
	var fill := 0.0
	var light := Color("ffbe55")
	var deep := Color("ef8519")
	var t := 0.0

	func _draw() -> void:
		draw_style_box(NotebookKit.paper(Color("f3dcb2"), 9), Rect2(Vector2.ZERO, size))
		draw_rect(Rect2(5, 6, 3, size.y - 12.0), Color(1, 1, 1, 0.6))
		var inner := Rect2(2.0, 2.0, size.x - 4.0, size.y - 4.0)
		var top := inner.end.y - inner.size.y * clampf(fill, 0.0, 1.0)
		if fill > 0.002:
			var body := NotebookKit.paper(deep, 0)
			var round_top := clampi(int(8.0 - (top - inner.position.y)), 0, 7)
			body.corner_radius_top_left = round_top
			body.corner_radius_top_right = round_top
			body.corner_radius_bottom_left = 7
			body.corner_radius_bottom_right = 7
			draw_style_box(body, Rect2(inner.position.x, top, inner.size.x, inner.end.y - top))
			draw_rect(Rect2(inner.position.x + 3.0, top + 5.0, 5.0, maxf(0.0, inner.end.y - 8.0 - top)), light)
			if round_top == 0:  # a onda, em cima do caldo
				var wave: PackedVector2Array = []
				for i in 8:
					wave.append(Vector2(inner.position.x + inner.size.x * i / 7.0, top - 1.5 + sin(i * 0.9 + t * 4.4) * 1.5))
				wave.append(Vector2(inner.end.x, top + 2.0))
				wave.append(Vector2(inner.position.x, top + 2.0))
				draw_colored_polygon(wave, deep)
			for k in 3:
				var p := fmod(t * 0.3 + k * 0.37, 1.0)
				var y := top + 5.0 + (1.0 - p) * 44.0
				if y < inner.end.y - 4.0:
					draw_circle(Vector2(inner.position.x + 4.0 + k * 3.0, y), 1.1 + p, Color(1, 1, 1, sin(p * PI) * 0.75), true, -1.0, true)
		var edge := NotebookKit.paper(Color.TRANSPARENT, 9, NotebookKit.WOOD, 2)
		edge.draw_center = false
		draw_style_box(edge, Rect2(Vector2.ZERO, size))


## Um título na escada: a estrela no tubo, a tigela (a lápis até ganhar) e a frase.
class TitleRow:
	extends RefCounted
	var box: Button
	var stop: Panel
	var star: TextureRect
	var bowl: InkPic
	var title: Label
	var line: Label
	var note: TextureRect  # o papelzinho da receita secreta
	var centre := Vector2.ZERO

	func light(on: bool) -> void:
		stop.add_theme_stylebox_override("panel", NotebookKit.paper(Color("fbc53a") if on else Color("fff6e2"), 12, NotebookKit.WOOD, 2))
		star.modulate = Color.WHITE if on else OFF

	func say(text: String, ink: Color, name_ink: Color) -> void:
		title.position.y = box.size.y / 2.0 - (16.0 if text != "" else 8.0)
		title.theme = HomeUi.theme(title.theme.default_font_size, name_ink)
		HomeText.fit(line, text, 52.0, [12, 11, 10] as Array[int], 1)
		line.theme = HomeUi.theme(line.theme.default_font_size, ink)
		line.position.y = box.size.y / 2.0 - 1.0


## Embaixo de cada pratinho: o que ele leva (o que não se sabe é um buraquinho) e as estrelas. Um desenho só por prato.
class CellInk:
	extends Control
	var items: Array = []  # texturas; null = não se sabe
	var stars := -1
	var rays := false
	var base := 0.0

	func _draw() -> void:
		var x := size.x / 2.0
		if rays:
			var wide := base * 1.36
			draw_texture_rect(KitchenFx.art(UI + "missions/rays.png"), Rect2(x - wide / 2.0, base / 2.0 - wide / 2.0, wide, wide), false, Color(1.0, 0.9, 0.5, 0.75))
		for i in items.size():
			var at := Vector2(x - items.size() * 6.6 + i * 13.2, base + 2.0)
			if items[i] != null:
				var texture: Texture2D = items[i]
				var full := texture.get_size()
				var box := full * (13.0 / maxf(full.x, full.y))
				draw_texture_rect(texture, Rect2(at + (Vector2(13.2, 13.2) - box) / 2.0, box), false)
			else:
				for k in 7:
					draw_arc(at + Vector2(6.6, 6.6), 4.9, k * TAU / 7.0, k * TAU / 7.0 + 0.52, 4, Color("cfa877"), 1.6, true)
		for k in 3 if stars >= 0 else 0:
			draw_texture_rect(KitchenFx.art(UI + "horta/star.png"), Rect2(x - 17.5 + k * 11.8, base + 17.0, 11.5, 11.5), false, Color.WHITE if k < stars else OFF)


## Vapor do prato quente: três fios que sobem e somem.
class Steam:
	extends Control
	var t := 0.0

	func _draw() -> void:
		for k in 3:
			var p := fmod(t * 0.42 + k * 0.37, 1.0)
			var line: PackedVector2Array = []
			for i in 9:
				line.append(Vector2(k * 22.0 + sin(i * 0.8 + t * 2.0 + k) * 3.4, 22.0 - p * 22.0 - i * 3.6))
			draw_polyline(line, Color(1, 1, 1, sin(p * PI) * 0.8), 4.6, true)
			draw_polyline(line, Color(0.82, 0.7, 0.52, sin(p * PI) * 0.55), 1.4, true)


# --- Montagem -------------------------------------------------------------------------------------

func _init(content: Dictionary, pages: BookPages) -> void:
	view = content
	_pages = pages
	tall = pages.tall
	for side in 2:
		var page := Control.new()
		page.name = ["Left", "Right"][side]
		page.size = Vector2(W, tall)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sides.append(page)
	match str(view.kind):
		"home": _home()
		"list":
			_sheet(0)
			_sheet(1)
		"dish":
			_plate()
			_receipt()


static func rows_in(height: float) -> int:
	return maxi(2, floori((height - HEAD) / 66.0))


func drop() -> void:
	for side: Control in sides:
		if side.get_parent() != null:
			side.get_parent().remove_child(side)
		side.queue_free()


func _tap(host: Node, node_name: String, box: Rect2, kind: String, value: Variant) -> Button:
	var button := NotebookKit.tap(host, node_name, box, Callable())
	button.pressed.connect(func() -> void:
		if not _pages.dragged and not _pages.busy():
			acted.emit(kind, value))
	return button


func _words(host: Node, value: String, box: Rect2, sizes: Array[int], color: Color, node_name: String, lines: int = 1, align: int = 0) -> Label:
	return NotebookKit.text(host, value, box, sizes, color, node_name, lines, align)


static func _paper_cell() -> StyleBoxFlat:
	return NotebookKit.paper(Color(1, 1, 1, 0.72), 12, Color("d9b27c"), 2)


static func gold() -> StyleBoxFlat:
	var style := NotebookKit.paper(Color("ffe88a"), 14, Color("f2b41e"), 3)
	style.shadow_color = Color(0.25, 0.1, 0.02, 0.35)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	return style


static func bowl_art(type_id: String, title: int) -> Texture2D:
	return KitchenFx.art(BookPages.DIR + "title_%s_%d.png" % [type_id, clampi(title, 1, 5)])


## Tira os pontinhos do que se mexe sozinho (a tela chama por quadro; nada disso redesenha o papel).
func alive(t: float) -> void:
	for i in _sways.size():
		_sways[i].rotation = sin(t * 1.5 + i * 0.8) * 0.026
	for i in _nods.size():
		_nods[i].rotation = sin(t * 3.0 + i) * 0.1
	for node: Control in _spins:
		node.rotation = t * 0.16
	for node: Control in _blooms:
		node.rotation = t * 0.7
		node.scale = Vector2.ONE * (1.0 + sin(t * 4.0) * 0.08)
	if tube != null:
		tube.t = t
		tube.queue_redraw()
	if _steam != null:
		_steam.t = t
		_steam.queue_redraw()


# --- A abertura: os títulos -----------------------------------------------------------------------

func _home() -> void:
	var type_id := str(view.type)
	var page := sides[0]
	var count := int(view.count)
	var level := RecipeTitles.level(type_id, count)
	_words(page, str(RecipeTitles.of(type_id).name), Rect2(0, -2, W, 22), [19, 18], TITLE, "BookType")
	var step := (tall - HEAD) / 5.0
	spot = NotebookKit.panel(page, Rect2(26, 0, W - 26.0, step - 4.0), gold(), "TitleNow")
	spot.visible = level > 0
	seat(maxi(0, level - 1))
	tube = Tube.new()
	tube.name = "TitleTube"
	tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tube.position = Vector2(2, row_y(4) - 4.0)
	tube.size = Vector2(18, step * 4.0 + step * 0.36 + 8.0)
	var juice: Array = RecipeTitles.of(type_id).juice
	tube.light = Color(str(juice[0]))
	tube.deep = Color(str(juice[1]))
	tube.fill = height_of(count)
	page.add_child(tube)
	for i in 5:
		_title_row(page, type_id, i, count, level, step)
	_stats()


## Meio da linha do título `i` (0 = Aprendiz, embaixo).
func row_y(i: int) -> float:
	return HEAD + (4.5 - i) * (tall - HEAD) / 5.0


## O cartão dourado na altura do título (aceita posição no meio, para subir).
func seat(at: float) -> void:
	spot.position.y = HEAD + (4.5 - at) * (tall - HEAD) / 5.0 - spot.size.y / 2.0 - 1.0


## Até onde o caldo chega com `count` pratos, de 0 a 1.
func height_of(count: int) -> float:
	var type_id := str(view.type)
	var step := (tall - HEAD) / 5.0
	var foot := step * 0.36
	var whole := step * 4.0 + foot + 8.0
	var level := RecipeTitles.level(type_id, count)
	if level >= 5:
		return 1.0
	var part := RecipeTitles.to_next(type_id, count)
	return (foot * part if level == 0 else foot + (level - 1 + part) * step) / whole


func tube_tip(count: int) -> Vector2:
	return tube.position + Vector2(9.0, tube.size.y * (1.0 - height_of(count)))


func _title_row(page: Control, type_id: String, i: int, count: int, level: int, step: float) -> void:
	var row := TitleRow.new()
	row.box = _tap(page, "Title_%d" % (i + 1), Rect2(26, row_y(i) - step / 2.0, W - 26.0, step), "title", i)
	row.centre = Vector2(26.0 + 24.0, row_y(i))
	var wide := minf(43.0, (step - 7.0) * BOWL_RATIO)
	var high := wide / BOWL_RATIO
	row.bowl = InkPic.new(row.box, bowl_art(type_id, i + 1), Rect2(25.0 - wide / 2.0, (step - high) / 2.0, wide, high), 0.0, "TitleBowl")
	row.bowl.pivot_offset = Vector2(wide / 2.0, high * 0.94)
	row.bowl.part = 1.0 if i < level else (RecipeTitles.to_next(type_id, count) if i == level else 0.0)
	_sways.append(row.bowl)
	row.title = _words(row.box, str(RecipeTitles.names()[i]), Rect2(46, 0, 53, 16), [12, 11, 10], INK, "TitleName")
	row.line = _words(row.box, "", Rect2(46, 0, 53, 16), [12, 11, 10], SOFT, "TitleLine")
	row.stop = NotebookKit.panel(page, Rect2(-1, row_y(i) - 12.0, 24, 24), StyleBoxEmpty.new(), "TitleStop")
	row.stop.pivot_offset = Vector2(12, 12)
	row.star = NotebookKit.pic(row.stop, KitchenFx.art(UI + "horta/star.png"), Rect2(4, 3.5, 16, 16), "Star")
	row.light(i < level)
	if i >= level and bool(view.gifts.get(i + 1, false)):
		row.note = NotebookKit.pic(row.box, KitchenFx.art(UI + "missions/note.png"), Rect2(36, 1, 16, 19), "TitleGift")
		_nods.append(row.note)
	rows.append(row)
	say_title(i, count)


func say_title(i: int, count: int) -> void:
	var type_id := str(view.type)
	var level := RecipeTitles.level(type_id, count)
	var name_ink := INK if i < level else Color("8f6238")
	if i == level - 1:
		rows[i].say(BookModel.recipes_word(count), SOFT, name_ink)
	elif i == level:
		rows[i].say(BookModel.missing_word(RecipeTitles.left(type_id, count)), HOT, name_ink)
	elif i > level:
		rows[i].say("com %d" % int(RecipeTitles.goals(type_id)[i]), Color("a98256"), name_ink)
	else:
		rows[i].say("", SOFT, name_ink)


# --- A abertura: os números e as cinco melhores -------------------------------------------------------

func _stats() -> void:
	var type_id := str(view.type)
	var page := sides[1]
	var low := tall < 290.0
	var top := 48.0 if low else 60.0
	var word := str(RecipeTitles.of(type_id).made)
	var number := int(view.total)
	var left := NotebookKit.panel(page, Rect2(0, 3, 56, top), _paper_cell(), "TotalCard")
	sum = _words(left, str(number), Rect2(2, top / 2.0 - (20.0 if low else 25.0), 52, 28), SUM_LOW if low else SUM, HOT, "TotalMade")
	sum.pivot_offset = Vector2(26, 14)
	_words(left, word, Rect2(2, top / 2.0 + (3.0 if low else 5.0), 52, 18), [13, 12], INK, "TotalWord")
	var side := W - 60.0
	var right := NotebookKit.panel(page, Rect2(60, 3, side, top), _paper_cell(), "FavoriteCard")
	var favorite: Dictionary = view.favorite
	if favorite.is_empty():
		InkPic.new(right, bowl_art(type_id, 1), Rect2(side / 2.0 - 20.0, 4, 40, top - 25.0), 0.0)
		_words(right, "ainda sem " + ("nenhuma" if BookModel.feminine(type_id) else "nenhum"), Rect2(2, top - 20.0, side - 4.0, 16), [12, 11, 10, 9], PALE, "FavoriteWord")
	else:
		var button := _tap(right, "Favorite", Rect2(0, 0, side, top), "dish", favorite.id)
		BookDish.new(button, favorite, Rect2(3, 4, 36, top - 25.0))
		_words(button, "×%d" % int(favorite.made), Rect2(38, top / 2.0 - 20.0, side - 40.0, 20), [15, 14, 12], HOT, "FavoriteCount")
		_words(button, "a mais feita" if BookModel.feminine(type_id) else "o mais feito", Rect2(5, top - 21.0, side - 10.0, 17), [12, 11, 10], INK, "FavoriteWord")
	var y0 := top + (6.0 if low else 11.0)
	var step := (tall - y0 - 20.0) / 5.0
	_words(page, "As 5 melhores" if BookModel.feminine(type_id) else "Os 5 melhores", Rect2(0, y0 - 2.0, W, 20), [16, 15], TITLE, "BestTitle")
	var list: Array = view.best
	for i in list.size():
		var dish: Dictionary = list[i]
		var button := _tap(page, "Best_%d" % (i + 1), Rect2(0, y0 + 20.0 + i * step, W, step), "dish", dish.id)
		cells[str(dish.id)] = button
		if i > 0:
			var dots := Dots.new()
			dots.position = Vector2(2, -1)
			dots.size = Vector2(W - 4.0, 2)
			dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(dots)
		var high := minf(step - 3.0, 38.0)
		var wide := high * DISH_RATIO
		var picture := BookDish.new(button, dish, Rect2(25.0 - wide / 2.0, (step - high) / 2.0, wide, high))
		if not bool(dish.known):
			_sways.append(picture)
		for k in 3:
			var star := NotebookKit.pic(button, KitchenFx.art(UI + "horta/star.png"), Rect2(53.0 + k * 15.5, step / 2.0 - 7.5, 15, 15), "Star_%d" % k)
			star.modulate = Color.WHITE if k < int(dish.stars) else OFF
		if bool(dish.known):
			_words(button, "×%d" % int(dish.made), Rect2(100, step / 2.0 - 10.0, 29, 20), [15, 14, 12, 11], SOFT, "Times")


class Dots:
	extends Control

	func _draw() -> void:
		var x := 0.0
		while x < size.x:
			draw_circle(Vector2(x, 1), 0.8, Color("d9b98a"), true, -1.0, true)
			x += 4.0


# --- Os pratos ------------------------------------------------------------------------------------

func _sheet(side: int) -> void:
	var page := sides[side]
	var type_id := str(view.type)
	var filter: Array = view.items
	var count := int(view.count)
	if side == 0:
		_words(page, str(RecipeTitles.of(type_id).name) if filter.is_empty() else BookModel.amount(type_id, count), Rect2(0, -2, W, 22), [19, 18, 17, 16], TITLE, "BookType")
	elif filter.is_empty():
		_words(page, BookModel.recipes_word(count), Rect2(0, -1, W, 20), [17, 16], PALE, "BookCount")
	else:
		var left := W / 2.0 - 21.0 - filter.size() * 16.0
		_words(page, "com", Rect2(left, -2, 42, 22), [19, 18], TITLE, "FilterWord")
		for i in filter.size():
			NotebookKit.pic(page, KitchenPanel.ingredient_art(DishRules.main_item(str(filter[i]))), Rect2(left + 44.0 + i * 32.0, -7, 30, 30), "FilterIcon_%d" % i)
	var list: Array = view.dishes
	var per := rows_in(tall) * COLS * 2
	var step := Vector2(W / COLS, minf(82.0, (tall - HEAD) / rows_in(tall)))
	for i in mini(per, list.size()):
		var column := i % (COLS * 2)
		if column / COLS != side:
			continue
		_cell(page, list[i], Rect2(Vector2((column % COLS) * step.x, HEAD + (i / (COLS * 2)) * step.y), step))


func _cell(page: Control, dish: Dictionary, box: Rect2) -> void:
	var button := _tap(page, "BookDish_" + str(dish.id).replace(":", "_"), box, "dish", dish.id)
	var known := bool(dish.known)
	button.set_meta("known", known)
	button.set_meta("dish", str(dish.id))
	cells[str(dish.id)] = button
	var wide := box.size.x - 2.0
	var high := minf(box.size.y - FOOT, wide / DISH_RATIO)
	var ink := CellInk.new()
	ink.name = "DishInk"
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.size = box.size
	ink.base = high
	ink.rays = known and int(dish.stars) >= 3
	ink.stars = int(dish.stars) if known else -1
	button.add_child(ink)
	var picture := BookDish.new(button, dish, Rect2(1, 1, wide, high), view.items)
	var seen: Array = dish.items if known else picture.shown
	for id: String in dish.items:
		if id in seen:
			ink.items.append(KitchenPanel.ingredient_art(DishRules.main_item(id)))
	while ink.items.size() < (dish.items as Array).size():
		ink.items.append(null)
	if not known:
		_sways.append(picture)
	else:
		var face := str(BookModel.taste(dish)[0])
		if face != "":  # já comeu: o rostinho diz se gostou
			var mood := UiKit.taste_face(face, 20)
			button.add_child(mood)
			mood.position = Vector2(-1, -1)
	if bool(view.fresh.get(str(dish.id), false)) or (not known and (bool(dish.secret) or str(dish.clue) != "")):
		var bloom := Marks.novelty(20)
		button.add_child(bloom)
		bloom.position = Vector2(box.size.x - 19.0, -3)
		bloom.pivot_offset = Vector2(10, 10)
		_blooms.append(bloom)


# --- Uma receita ----------------------------------------------------------------------------------

func _plate() -> void:
	var page := sides[0]
	var dish: Dictionary = view.dish
	var known := bool(dish.known)
	var named := known or bool(dish.open)
	var more := 128.0 if known else 78.0
	var high := minf(116.0, tall - more)
	var top := maxf(0.0, (tall - high - more) / 2.0)
	var label := BookModel.made_word(dish) if known else ("Receita secreta" if bool(dish.secret) else "Falta fazer" if bool(dish.open) else "Falta descobrir")
	if known:
		var rays := NotebookKit.pic(page, KitchenFx.art(UI + "missions/rays.png"), Rect2(W / 2.0 - 78.0, top + 20.0 + high / 2.0 - 78.0, 156, 156), "Rays")
		rays.modulate = Color(1.0, 0.9, 0.5, 0.6)
		_spins.append(rays)
	tag = _words(page, label, Rect2(0, top - 2.0, W, 18), [14, 13], Color("a3703f"), "BookDishMade")
	tag.pivot_offset = tag.size / 2.0
	art = BookDish.new(page, dish, Rect2(1, top + 20.0, W - 2.0, high), view.items, "BookDishBowl")
	if not known:
		_sways.append(art)
	elif str(dish.type) not in ["biscoito", "petisco"]:
		_steam = Steam.new()
		_steam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_steam.position = Vector2(W / 2.0 - 22.0, top + 38.0)
		page.add_child(_steam)
	var y := top + 20.0 + high + 5.0
	_words(page, str(dish.name) if named else "Que prato é esse?", Rect2(0, y, W, 38), [16, 15, 14, 13, 12], INK if known else SOFT, "BookDishName", 2)
	if not known:
		return
	for i in 3:
		var star := NotebookKit.pic(page, KitchenFx.art(UI + "horta/star.png"), Rect2(W / 2.0 - 36.0 + i * 25.0, y + 41.0, 22, 22), "Star_%d" % i)
		star.modulate = Color.WHITE if i < int(dish.stars) else OFF
		stars.append(star)
	var taste := BookModel.taste(dish)
	var face := str(taste[0])
	var wide := NotebookKit.wide(str(taste[1]), 13) + (34.0 if face != "" else 0.0)
	var left := maxf(0.0, (W - wide) / 2.0)
	if face != "":
		_nods.append(NotebookKit.pic(page, KitchenFx.art(UI + "home/taste_%s.png" % face), Rect2(left, y + 67.0, 29, 29), "BookDishFace"))
	_words(page, str(taste[1]), Rect2(left + (32.0 if face != "" else 0.0), y + 72.0, W - (34.0 if face != "" else 0.0), 20), [13, 12], SOFT, "BookDishTaste", 1, -1)


## À direita: o que leva (e quanto tem) e o que dá para fazer agora.
func _receipt() -> void:
	var page := sides[1]
	var dish: Dictionary = view.dish
	if not bool(dish.known) and not bool(dish.open):
		_mystery(page, dish)
		return
	var needs := BookModel.needs(dish)
	var inputs: Dictionary = needs.inputs
	var missing: Array = needs.missing
	var foot := 86.0 if missing.is_empty() else 52.0
	var i := 0
	for item: String in inputs:
		var need := int(inputs[item])
		var have := GameState.inventory.count(item)
		var short := have < need
		var words := "tem %d" % have if not short else ("falta %d" % (need - have))
		if need > 1 and not short:
			words = "leva %d, tem %d" % [need, have]
		_unit(page, i, inputs.size(), foot, item, Database.item_name(item), words, short)
		i += 1
	if not missing.is_empty():
		go = _big_button(page, "BookFetch", "way", _way_words(str(missing[0])), Rect2(1, tall - 47.0, W - 2.0, 44), "fetch", missing[0])
		return
	go = _big_button(page, "BookQueue", "go", "Cozinhar", Rect2(1, tall - 83.0, W - 2.0, 43), "cook", dish.id)
	var side := _big_button(page, "BookCookTogether", "way", "Junto", Rect2(1, tall - 35.0, W - 2.0, 34), "together", dish.id)
	NotebookKit.pic(side, KitchenFx.art(UI + "missions/heart.png"), Rect2(20, 7, 19, 19), "Heart")


## Falta descobrir: só o que já se sabe dele. Descobrir é inventar na cozinha.
func _mystery(page: Control, dish: Dictionary) -> void:
	var known := art.shown
	var size := (dish.items as Array).size()
	var clue := str(dish.clue)
	var foot := 54.0 if clue == "" else 92.0
	for i in size:
		if i < known.size():
			_unit(page, i, size, foot, DishRules.main_item(str(known[i])), str(DishRules.ingredient(str(known[i])).name), "leva este", false)
		else:
			var hole := _unit_box(page, i, size, foot, "Hole_%d" % i)
			hole.add_theme_stylebox_override("panel", NotebookKit.paper(Color(1, 0.98, 0.93, 0.55), 12, Color("c39458"), 2))
			_words(hole, "?", Rect2(0, 0, hole.size.x, hole.size.y - 2.0), [28, 24], Color("c08a4c"), "Ask")
	if clue != "":
		_words(page, str(view.clue_text), Rect2(0, tall - 88.0, W, 34), [13, 12, 11], SOFT, "ClueText", 2)
	go = _big_button(page, "BookClueGo" if clue != "" else "BookInvent", "way", "Ir" if clue != "" else "Inventar", Rect2(1, tall - 49.0, W - 2.0, 46), "clue" if clue != "" else "invent", dish.id)


func _unit_box(page: Control, i: int, count: int, foot: float, node_name: String) -> Panel:
	var room := tall - foot - 4.0
	var high := minf(62.0, (room - 6.0 * (count - 1)) / count)
	var y := 4.0 + (room - count * high - (count - 1) * 6.0) / 2.0 + i * (high + 6.0)
	return NotebookKit.panel(page, Rect2(1, y, W - 2.0, high), _paper_cell(), node_name)


func _unit(page: Control, i: int, count: int, foot: float, item: String, title: String, words: String, short: bool) -> void:
	var box := _unit_box(page, i, count, foot, "BookNeed_" + item)
	if short:
		box.add_theme_stylebox_override("panel", NotebookKit.paper(Color("ffe3da"), 12, Color("d8452b"), 2))
	var px := minf(42.0, box.size.y - 10.0)
	units[item] = NotebookKit.pic(box, KitchenPanel.ingredient_art(item), Rect2(5, (box.size.y - px) / 2.0, px, px), "Icon")
	var left := px + 9.0
	_words(box, title, Rect2(left, box.size.y / 2.0 - 18.0, box.size.x - left - 4.0, 18), [14, 13, 12, 11, 10], INK, "Name", 1, -1)
	_words(box, words, Rect2(left, box.size.y / 2.0 - 1.0, box.size.x - left - 4.0, 18), [13, 12, 11], RED if short else GREEN, "Have", 1, -1)


static func _way_words(item: String) -> String:
	var origin: Dictionary = Database.recipe_book.ingredients.get(DishRules.ingredient_of_item(item), {})
	return "Ir " + str(KitchenPanel.PLACES.get(str((origin.get("go", {}) as Dictionary).get("place", "")), ["", "buscar"])[1])


func _big_button(page: Control, node_name: String, kind: String, words: String, box: Rect2, act: String, value: Variant) -> Button:
	var button := _tap(page, node_name, box, act, value)
	var plate := KitchenRecipe.Plate.new()
	button.add_child(plate)
	plate.dress(KitchenFx.art(UI + "home/%s.png" % ("mission_claim" if kind == "go" else "mission_go")), box.size)
	button.set_meta("wood_primary", kind == "go")
	_words(button, words, Rect2(8, -2, box.size.x - 16.0, box.size.y), [18, 17, 16, 15, 14, 13], Color("fffbe9"), "Caption").theme = null
	var label := button.get_node("Caption") as Label
	label.theme = HomeUi.theme(int((label.get_meta("plan") as Dictionary).px), Color("fffbe9"), Color("2f6a08") if kind == "go" else Color("8a3c02"), 5)
	return button


## O prato que o jogador acabou de descobrir ganha cor em pinceladas.
func paint(panel: RecipeBookPanel) -> void:
	var brush := NotebookKit.pic(sides[0], NotebookKit.art("part_brush.png"), Rect2(0, 0, 58, 58), "Brush")
	brush.pivot_offset = Vector2(9, 50)
	brush.visible = not Motion.reduced
	art.part = 0.0
	panel.move(&"book_paint", 1100, art, func(picture: BookDish, p: float) -> void:
		picture.part = p
		var tip := picture.get_parent().get_node_or_null("Brush") as Control
		if tip == null: return
		var line := minf(p * 4.0, 3.999)
		var u := fmod(line, 1.0)
		var across := 1.0 - u if int(line) % 2 == 1 else u
		tip.position = picture.position + Vector2(across * picture.size.x * 0.9, (line + 0.6) / 4.6 * picture.size.y) - tip.pivot_offset
		tip.rotation = deg_to_rad(-8.0 if int(line) % 2 == 1 else 6.0)
		if p >= 1.0: tip.queue_free(), HomeAnim.EASE_IN_OUT)
