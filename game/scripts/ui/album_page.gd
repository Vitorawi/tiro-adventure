class_name AlbumPage
extends Control
## Uma folha do caderno do Álbum (`AlbumBook`): a capa com o índice, uma página de fotos ou a folha que ainda não abriu.
## Só desenha e diz o que está debaixo do dedo (`hit`); quem decide o que o toque faz é o `AlbumBook`.
## Medidas do protótipo aprovado, numa coluna de 360 × `k` (os textos já nascem no tamanho final, sem escalar).
##
## Foto que a pessoa tem: polaroide com fita, estrelas e título. Foto nova: o filme escuro com a patinha, balançando.
## Foto que falta: o desenho dela a lápis e, no lugar do título, o que fazer.

const DIR := "res://assets/sprites/ui/album/book/"
const SKETCH := "res://assets/sprites/ui/album/sketch/%s.png"
const COVER := "cover"
const LOCK := "lock"
const TAPES := ["red", "green", "yellow"]
const TILTS := [-1.0, 0.8, 0.7, -0.9, -0.7, 1.0]
const CENTER := 187.0
const BOX := 330.0   ## largura da caixa de madeira da folha
const IN := 13.0     ## folga da madeira em volta dos cartões
const GAP := 9.0
const FOOT := 184.0  ## o que fica embaixo da caixa: a faixa de quem fala, as bolinhas e o pé da folha
const TODO_INK := Color("7c4520")
const GOLD := Color("ffb92e")
const DASH := Color("c79c68")
const WIGGLE := 1.5

var view: Variant = COVER  ## "cover", o índice da página ou "lock"
var k := 1.0
var spots: Dictionary = {}  ## id -> Rect2 (sem a inclinação), nas coordenadas da folha
var _shade: TextureRect
var _tiles: Dictionary = {}  ## id -> Control
var _pips: Array[Panel] = []
var _gift: Control
var _sealed: Array[Control] = []
var _tabs: Array = []  ## [Rect2, view]
var _padlock: Padlock  ## o da página que ainda não abriu
var _clock := 0.0


static func make(new_view: Variant, new_size: Vector2, scale_by: float, chosen: String = "") -> AlbumPage:
	var page := AlbumPage.new()
	page.view = new_view
	page.size = new_size
	page.k = scale_by
	page.name = "AlbumPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page._build(chosen)
	return page


static func art(file: String) -> Texture2D:
	return load(DIR + file + ".png") as Texture2D


## Quantas fotos por linha.
static func rows(count: int) -> Array:
	match count:
		4: return [2, 2]
		5: return [2, 2, 1]
	return [2, 2, 2]


func at(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * k, y * k, w * k, h * k)


func px(value: float) -> int:
	return maxi(12, roundi(value * k))


func _picture(host: Control, texture: Texture2D, rect: Rect2, node_name: String, stretch := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var result := TextureRect.new()
	result.name = node_name
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = stretch
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result


func _box(host: Control, rect: Rect2, node_name: String) -> Control:
	var result := Control.new()
	result.name = node_name
	result.position = rect.position
	result.size = rect.size
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(result)
	return result


static func panel(host: Control, rect: Rect2, color: Color, radius: float, edge := Color(0, 0, 0, 0), edge_w := 0.0, node_name := "Panel") -> Panel:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(radius))
	style.corner_detail = 10
	if edge_w > 0.0:
		style.border_color = edge
		style.set_border_width_all(maxi(1, roundi(edge_w)))
	var result := Panel.new()
	result.name = node_name
	result.add_theme_stylebox_override("panel", style)
	result.position = rect.position
	result.size = rect.size
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(result)
	return result


func _build(chosen: String) -> void:
	_picture(self, art("page"), Rect2(Vector2.ZERO, size), "Paper", TextureRect.STRETCH_SCALE)
	if view is int:
		_photos(int(view), chosen)
	elif str(view) == COVER:
		_cover()
	else:
		_closed()
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(0.27, 0.12, 0.02, 0.75), Color(0.27, 0.12, 0.02, 0.12), Color(0.27, 0.12, 0.02, 0.45)])
	var paint := GradientTexture2D.new()
	paint.gradient = fade
	paint.width = 64
	paint.height = 4
	_shade = _picture(self, paint, Rect2(Vector2.ZERO, size), "Shade", TextureRect.STRETCH_SCALE)
	_shade.visible = false
	set_process(not _sealed.is_empty() or _gift_waits())


## Sombra da virada (0 = nenhuma).
func set_shade(amount: float) -> void:
	_shade.visible = amount > 0.01
	_shade.modulate.a = amount


func _title(value: String, y: float) -> void:
	HomeUi.text(self, value, at(58, y, 254, 32), px(25), Palette.WOOD_INK, Palette.WOOD_INK, 0, "AlbumTitle")


# --- Página de fotos ------------------------------------------------------------------------------

func _photos(index: int, chosen: String) -> void:
	var data: Dictionary = GameState.album_pages()[index]
	_title(str(data.name), 20)
	_trail(index)
	var ids: Array = data.photos
	var boxes := layout(ids.size(), size.y / k)
	_wood(boxes[0].position.y - IN, boxes[-1].end.y + IN)
	for i in ids.size():
		var id := str(ids[i])
		var spot: Rect2 = boxes[i]
		var rect := Rect2(spot.position * k, spot.size * k)
		spots[id] = rect
		_tiles[id] = _tile(id, rect, TILTS[i % TILTS.size()], TAPES[(i + index) % TAPES.size()], id == chosen)


## Onde ficam as fotos de uma página com `count` fotos numa folha de `height` (medidas de 360).
static func layout(count: int, height: float) -> Array[Rect2]:
	var plan := rows(count)
	var top := 102.0 + IN
	var bottom := height - FOOT - IN
	var side := minf((BOX - 2.0 * IN - GAP) / 2.0, (bottom - top - GAP * (plan.size() - 1)) / plan.size())
	var y := top + (bottom - top - side * plan.size() - GAP * (plan.size() - 1)) / 2.0
	# A caixa tem sempre a mesma largura: quando a foto precisa encolher, o espaço se divide igual dos lados e no meio.
	var space := (BOX - side * 2.0) / 3.0
	var result: Array[Rect2] = []
	for i in plan.size():
		for j in int(plan[i]):
			var x := CENTER - side / 2.0
			if int(plan[i]) == 2: x += (1.0 if j == 1 else -1.0) * (side + space) / 2.0
			result.append(Rect2(x, y + i * (side + GAP), side, side))
	return result


## A caixa de madeira onde moram as fotos e o índice, igual às outras caixas do jogo.
func _wood(from: float, to: float) -> Control:
	var box := _box(self, at(CENTER - BOX / 2.0, from, BOX, to - from), "AlbumBox")
	PlayBox.wood(box)
	return box


## A trilha da página: uma bolinha por foto e a caixinha no fim.
func _trail(index: int) -> void:
	var total: int = (GameState.album_pages()[index].photos as Array).size()
	var have := GameState.album_page_have(index)
	var x0 := 188.0 - (26.0 * total + 44.0) / 2.0
	var line := _box(self, at(0, 54, 360, 40), "AlbumTrail")
	line.set_meta("have", have)
	line.set_meta("total", total)
	panel(line, at(x0 + 6, 14, 26 * total + 8, 5), Color("dcbf92"), 3 * k, Color(), 0.0, "Line")
	if have > 0:
		panel(line, at(x0 + 6, 14, (have - 0.5) * 26.0 + (20.0 if have == total else 0.0), 5), GOLD, 3 * k, Color(), 0.0, "LineOn")
	for i in total:
		_pips.append(panel(line, at(x0 + i * 26.0, 7, 19, 19), Color("f1ddb6"), 10 * k, Color("cda978"), 2.5 * k, "Pip_%d" % i))
		set_pip(i, i < have)
	_gift = _box(line, at(x0 + 26.0 * total - 1.0, -7, 44, 48), "PageGift")
	_gift.pivot_offset = Vector2(22, 43) * k
	var paid := GameState.album_page_paid(index)
	_gift.set_meta("paid", paid)
	if paid:
		CookV2.contained(_gift, "check", Vector2(22, 21) * k, 28.0 * k, "Check")
	else:
		_picture(_gift, load("res://assets/sprites/ui/missions/gift.png") as Texture2D, at(3, 0, 38, 47), "Gift")


func set_pip(index: int, on: bool) -> void:
	var style := _pips[index].get_theme_stylebox("panel") as StyleBoxFlat
	style.bg_color = Color("ffcf4d") if on else Color("f1ddb6")
	style.border_color = Color("a35a1c") if on else Color("cda978")


func pip_node(index: int) -> Control:
	return _pips[index] if index >= 0 and index < _pips.size() else null


func gift_node() -> Control:
	return _gift


func tile(id: String) -> Control:
	return _tiles.get(id) as Control


func _gift_waits() -> bool:
	return view is int and GameState.album_page_full(int(view)) and not GameState.album_page_paid(int(view))


# --- Uma foto -------------------------------------------------------------------------------------

func _tile(id: String, rect: Rect2, tilt: float, tape: String, chosen: bool) -> Control:
	var s := rect.size.x
	var root := _box(self, rect, "AlbumCard_" + id)
	root.pivot_offset = rect.size / 2.0
	root.rotation_degrees = tilt
	var level := GameState.photo_shown_rarity(id)
	var state := "missing" if not GameState.album.has_photo(id) else ("sealed" if GameState.photo_rarity(id) <= 0 else "open")
	root.set_meta("photo", id)
	root.set_meta("state", state)
	if state == "missing":
		root.add_child(DashedPaper.make(rect.size, k, 9.0, 0.9))
		if ResourceLoader.exists(SKETCH % id):
			_picture(root, load(SKETCH % id) as Texture2D, Rect2(s * 0.1, s * 0.04, s * 0.8, s * 0.68), "Sketch")
		var words := _caption(root, str(GameState.photo_hint(id).todo), TODO_INK)
		_keep(words, Rect2(s * 0.06, s * 0.72, s * 0.88, s * 0.23))
		if chosen: set_chosen(root, true)
		return root
	var inside := _box(root, Rect2(Vector2.ZERO, rect.size), "Inside")
	inside.pivot_offset = rect.size / 2.0
	var shadow := panel(inside, Rect2(s * 0.03, s * 0.045, s * 0.96, s * 0.985), Color(0.33, 0.15, 0.03, 0.26), 9 * k, Color(), 0.0, "Shadow")
	(shadow.get_theme_stylebox("panel") as StyleBoxFlat).anti_aliasing_size = 5.0
	if state == "sealed":
		_picture(inside, art("film"), Rect2(s * 0.068, s * 0.068, s * 0.864, s * 0.728), "NewFilm", TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		_picture(inside, load(PhotoCard.FRAMES_DIR + "frame_1.png") as Texture2D, Rect2(Vector2.ZERO, rect.size), "CardFrame", TextureRect.STRETCH_SCALE)
		_caption(inside, "Foto nova!")
		Marks.pin_novelty(inside, Vector2(s - 12.0 * k, 8.0 * k), 36.0 * k)
		_sealed.append(inside)
		return root
	inside.add_child(PhotoCard.make(id, s, {"level": level, "effects": false}))
	star_row(inside, GameState.photo_rarity(id), Vector2(s / 2.0, s * 0.735), 17.0 * k)
	_caption(inside, str(Database.photo(id).title))
	var strip := _picture(inside, art("tape_" + tape), Rect2(s * 0.32, -s * 0.06, s * 0.36, s * 0.19), "Tape")
	strip.pivot_offset = strip.size / 2.0
	strip.rotation_degrees = TILTS[(TILTS.find(tilt) + 3) % TILTS.size()] * 1.6
	return root


func _caption(host: Control, value: String, ink := Palette.WOOD_INK) -> Label:
	var s := host.size.x
	var rect := Rect2(s * 0.05, s * 0.8, s * 0.9, s * 0.175)
	var label := HomeUi.text(host, value, rect, px(12.5 if s < 170.0 * k else 14.5), ink, ink, 0, "Caption")
	if HomeText.width_of(value, label.theme.default_font_size) > s * 0.88: _wrap(label, Rect2(s * 0.06, s * 0.79, s * 0.88, s * 0.19))
	else: _keep(label, rect)
	return label


## A folha é montada fora da árvore, onde o rótulo ainda mede a frase com a letra padrão e fica largo demais: ao entrar na
## tela ele volta para a caixa dele.
static func _keep(label: Label, rect: Rect2) -> void:
	label.ready.connect(func() -> void:
		label.size = rect.size
		label.position = rect.position, CONNECT_ONE_SHOT)


## Duas linhas juntinhas dentro de `rect`.
func _wrap(label: Label, rect: Rect2) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", -roundi(4.0 * k))
	label.position = rect.position
	label.size = rect.size
	_keep(label, rect)


## `count` estrelinhas centradas em `center`.
static func star_row(host: Control, count: int, center: Vector2, side: float) -> void:
	var step := side * 0.92
	for i in count:
		var star := TextureRect.new()
		star.name = "TinyStar_%d" % (i + 1)
		star.texture = art("star")
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.size = Vector2.ONE * side
		star.position = center + Vector2((i - (count - 1) / 2.0) * step - side / 2.0, -side / 2.0)
		host.add_child(star)


## A foto que falta escolhida ganha o contorno dourado.
func set_chosen(root: Control, on: bool) -> void:
	var paper := root.get_node_or_null("DashedPaper") as DashedPaper
	if paper != null:
		paper.chosen = on
		paper.queue_redraw()
	root.set_meta("chosen", on)


func choose(id: String) -> void:
	for other: String in _tiles:
		if bool(_tiles[other].get_meta("chosen", false)): set_chosen(_tiles[other], false)
	if _tiles.has(id): set_chosen(_tiles[id], true)


# --- Capa e folha fechada ---------------------------------------------------------------------------

## A foto da Home (ou a mais nova) e o índice: cada página com o que já tem.
func _cover() -> void:
	_title("Álbum do Tiro", 26)
	var pages := GameState.album_pages()
	var open: Array[int] = []
	for i in pages.size():
		if GameState.album_page_open(i): open.append(i)
	var next := next_closed()
	var cells: Array = []
	cells.append_array(open)
	if next >= 0: cells.append(LOCK)
	var columns := 2 if cells.size() <= 4 else 3
	var lines := ceili(cells.size() / float(columns))
	var end := size.y / k - FOOT
	# A foto cede espaço quando o índice cresce: cartão pequeno demais não mostra a figura da página.
	var s := clampf(end - 70.0 - 24.0 - 2.0 * IN - lines * 124.0 - (lines - 1) * GAP, 126.0, 190.0)
	var from := 70.0 + s + 16.0
	var high := minf(132.0, (end - from - 2.0 * IN - (lines - 1) * GAP) / lines)
	from += maxf(0.0, (end - from - 2.0 * IN - lines * high - (lines - 1) * GAP) / 2.0)
	_wood(from, from + 2.0 * IN + lines * high + (lines - 1) * GAP)
	var shown := AlbumButton.shown_id()
	if shown != "":
		var rect := at(CENTER - s / 2.0, 70, s, s)
		spots[shown] = rect
		_tiles[shown] = _tile(shown, rect, TILTS[3], TAPES[0], false)
		if shown in GameState.featured_photos():
			var tag := panel(self, at(CENTER + s / 2.0 - 74.0, 70.0 + s - 11.0, 74, 24), Color("dff0bb"), 12 * k, Color("5d8a2a"), 2 * k, "OnHome")
			HomeUi.text(tag, "Na Home", Rect2(Vector2.ZERO, tag.size), px(13), Color("35600f"))
			tag.rotation_degrees = -2.0
	var wide := (BOX - 2.0 * IN - (columns - 1) * GAP) / columns
	for i in cells.size():
		var rect := at(CENTER - BOX / 2.0 + IN + (i % columns) * (wide + GAP), from + IN + (i / columns) * (high + GAP), wide, high)
		_tabs.append([rect, cells[i]])
		if cells[i] is int: _index_tab(int(cells[i]), rect)
		else: _closed_tab(rect)


## Um cartão do índice: a figura da página, o nome e quantas fotos ela já tem.
func _index_tab(index: int, rect: Rect2) -> void:
	var data: Dictionary = GameState.album_pages()[index]
	var ids: Array = data.photos
	var fresh := ids.any(func(id: Variant) -> bool: return GameState.photo_sealed(str(id)) > 0 and GameState.photo_rarity(str(id)) <= 0)
	var full := GameState.album_page_full(index)
	var hot := fresh or (full and not GameState.album_page_paid(index))
	var card := panel(self, rect, Color("fff8ea"), 13 * k, GOLD if hot else Color("e2c594"), 2.5 * k, "AlbumTab_" + str(data.id))
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_width_bottom = roundi(5.0 * k)
	card.set_meta("hot", hot)
	var words := 34.0 * k
	var art_box := Rect2(6 * k, 6 * k, rect.size.x - 12 * k, rect.size.y - words - 12 * k)
	var best := ""
	for id: Variant in ids:
		if GameState.photo_rarity(str(id)) > (GameState.photo_rarity(best) if best != "" else 0): best = str(id)
	var window := panel(card, art_box, Color("f1ddb6"), 9 * k, Color(), 0.0, "Window")
	window.clip_contents = true
	var full_window := Rect2(Vector2.ZERO, art_box.size)
	if best != "":
		# No jogo publicado a foto chega pela rede: o cartão nasce no papel e ganha a figura quando ela chega.
		var photo: WeakRef = weakref(_picture(window, null, full_window, "Photo", TextureRect.STRETCH_KEEP_ASPECT_COVERED))
		AlbumArt.request(PhotoCard.art_resource_path(best, GameState.photo_shown_rarity(best)), func(texture: Texture2D) -> void:
			if photo.get_ref() != null: (photo.get_ref() as TextureRect).texture = texture)
	elif ResourceLoader.exists(SKETCH % str(ids[0])):
		_picture(window, load(SKETCH % str(ids[0])) as Texture2D, full_window, "Photo", TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	var box := Rect2(5 * k, rect.size.y - words - 4 * k, rect.size.x - 10 * k, words)
	var name_label := HomeUi.text(card, str(data.name), box, px(13), Palette.WOOD_INK, Palette.WOOD_INK, 0, "Name")
	_wrap(name_label, box)
	var corner := Vector2(rect.size.x - 9 * k, rect.size.y - words - 9 * k)
	if full and GameState.album_page_paid(index):
		CookV2.contained(card, "check", corner - Vector2(12, 10) * k, 26.0 * k, "Check")
	else:
		var pill := panel(card, Rect2(corner - Vector2(36, 22) * k, Vector2(36, 21) * k), Color("fff3d6"), 11 * k, Color("a35a1c"), 1.5 * k, "Count")
		HomeUi.text(pill, "%d/%d" % [GameState.album_page_have(index), ids.size()], Rect2(Vector2.ZERO, pill.size), px(13), Color("6a3a16"))
	if hot: Marks.pin_novelty(card, Vector2(rect.size.x - 9.0 * k, 7.0 * k), 30.0 * k)


func _closed_tab(rect: Rect2) -> void:
	var paper := DashedPaper.make(rect.size, k, 13.0)
	paper.name = "AlbumTab_lock"
	paper.position = rect.position
	paper.modulate.a = 0.75
	add_child(paper)
	Padlock.put(paper, rect.size / 2.0, 30.0 * k, "Lock")


## A próxima página que ainda não abriu (-1 = todas abertas).
static func next_closed() -> int:
	for i in GameState.album_pages().size():
		if not GameState.album_page_open(i): return i
	return -1


func _closed() -> void:
	var index := next_closed()
	if index < 0: return
	var data: Dictionary = GameState.album_pages()[index]
	var y := size.y / k * 0.5 - 150.0
	var root := _box(self, at(100, y, 176, 176), "ClosedPhoto")
	root.pivot_offset = root.size / 2.0
	root.rotation_degrees = -2.0
	root.add_child(DashedPaper.make(root.size, k))
	var sketch := SKETCH % str((data.photos as Array)[0])
	if ResourceLoader.exists(sketch):
		_picture(root, load(sketch) as Texture2D, Rect2(root.size * 0.068, Vector2(root.size.x * 0.864, root.size.x * 0.728)), "Sketch")
	_padlock = Padlock.put(root, Vector2(root.size.x / 2.0, root.size.y * 0.885), 25.0 * k, "Lock")
	_padlock.alive = true
	var words := HomeUi.text(self, "Esta página abre\n" + str(data.get("opens", "")), at(34, y + 200, 306, 64), px(20), Palette.WOOD_INK, Palette.WOOD_INK, 0, "OpensWhen")
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# --- Toque e laços ----------------------------------------------------------------------------------

## O que está em `point` (coordenadas da folha): {photo}, {tab}, {gift}, {lock} ou {}.
func hit(point: Vector2) -> Dictionary:
	if _padlock != null and (_padlock.get_parent() as Control).get_rect().has_point(point): return {"lock": _padlock}
	for entry: Array in _tabs:
		if (entry[0] as Rect2).grow(2.0 * k).has_point(point): return {"tab": entry[1]}
	if _gift != null and Rect2(_gift.position + (_gift.get_parent() as Control).position, _gift.size).grow(4.0 * k).has_point(point): return {"gift": true}
	for id: String in spots:
		if (spots[id] as Rect2).grow(2.0 * k).has_point(point): return {"photo": id}
	return {}


## A foto nova balança chamando o dedo; a caixinha da página cheia pula.
func _process(delta: float) -> void:
	if Motion.reduced: return
	_clock += delta
	var p := fmod(_clock, WIGGLE) / WIGGLE
	for inside in _sealed:
		inside.rotation_degrees = float(HomeAnim.keys([0.0, 0.55, 0.62, 0.7, 0.78, 0.86, 1.0], [0.0, 0.0, -3.5, 3.0, -2.0, 1.0, 0.0], p, HomeAnim.EASE_IN_OUT))
		inside.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.55, 0.62, 0.7, 0.86, 1.0], [1.0, 1.0, 1.03, 1.04, 1.02, 1.0], p, HomeAnim.EASE_IN_OUT))
	if _gift != null and _gift_waits():
		var q := fmod(_clock, 1.0)
		var up := float(HomeAnim.keys([0.0, 0.3, 0.6, 1.0], [0.0, 1.0, 0.0, 0.0], q, HomeAnim.EASE_IN_OUT))
		_gift.scale = Vector2.ONE * (1.0 + 0.1 * up)
		_gift.rotation_degrees = -6.0 * up


## O papel em branco da foto que falta: tracejado; escolhido, contorno dourado.
class DashedPaper extends Control:
	var unit := 1.0
	var radius := 9.0
	var paper := 0.62
	var chosen := false

	static func make(new_size: Vector2, scale_by: float, corner := 9.0, fill := 0.62) -> DashedPaper:
		var result := DashedPaper.new()
		result.name = "DashedPaper"
		result.size = new_size
		result.unit = scale_by
		result.radius = corner * scale_by
		result.paper = fill
		result.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return result

	func _draw() -> void:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(roundi(radius))
		style.corner_detail = 8
		if chosen:
			var halo := StyleBoxFlat.new()
			halo.bg_color = Color(1.0, 0.8, 0.31, 0.45)
			halo.set_corner_radius_all(roundi(radius + 4.0 * unit))
			draw_style_box(halo, Rect2(Vector2.ZERO, size).grow(5.0 * unit))
			style.bg_color = Color("fffdf4")
			style.border_color = GOLD
			style.set_border_width_all(maxi(2, roundi(3.5 * unit)))
			draw_style_box(style, Rect2(Vector2.ZERO, size).grow(1.5 * unit))
			return
		style.bg_color = Color(1.0, 0.97, 0.9, paper)
		draw_style_box(style, Rect2(Vector2.ZERO, size))
		var line := _outline(Rect2(Vector2.ZERO, size).grow(-1.2 * unit))
		var dash := 6.0 * unit
		var walked := 0.0
		var piece := PackedVector2Array()
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var length := a.distance_to(b)
			var done := 0.0
			while done < length:
				var phase := fmod(walked, dash * 1.7)
				var on := phase < dash
				var left := (dash if on else dash * 1.7) - phase
				var step := minf(left, length - done) + 0.001
				if on:
					if piece.is_empty(): piece.append(a.lerp(b, done / length))
					piece.append(a.lerp(b, minf(1.0, (done + step) / length)))
				elif piece.size() > 1:
					draw_polyline(piece, DASH, 2.4 * unit, true)
					piece = PackedVector2Array()
				done += step
				walked += step
		if piece.size() > 1: draw_polyline(piece, DASH, 2.4 * unit, true)

	func _outline(rect: Rect2) -> PackedVector2Array:
		var points := PackedVector2Array()
		var centers := [rect.position + Vector2(radius, radius), Vector2(rect.end.x - radius, rect.position.y + radius),
			rect.end - Vector2(radius, radius), Vector2(rect.position.x + radius, rect.end.y - radius)]
		for corner in 4:
			for i in 6:
				points.append((centers[corner] as Vector2) + Vector2.from_angle(PI + corner * PI / 2.0 + i * PI / 10.0) * radius)
		points.append(points[0])
		return points
